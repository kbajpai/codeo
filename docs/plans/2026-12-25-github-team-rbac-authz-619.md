# Issue #619 Implementation Plan: GitHub-Backed Team RBAC, `scripts/authz.sh`, `doctor --team`, and Override Audit Comments

**Issue:** [#619](https://github.com/kbajpai/codeo/issues/619)  
**Branch:** `feat/619-add-github-backed-team-rbac`

## Goals & Design Decisions

1. **Declarative `team` schema in `.codeo/config.json` (read strictly from `origin/<baseBranch>`):**
   - Keys added to `lib/config-keys.tsv`, `lib/env.sh`, `docs/configuration.md`, and `tests/readme.test.sh`:
     - `team.org` — GitHub Organization login (optional; omitting it allows personal-repo `users[]` fallback with a `doctor.sh` warning).
     - `team.roles.{owner,sde,sdet,stakeholder}.team` — GitHub Org team slug (`<slug>` or `<org>/<slug>`).
     - `team.roles.{owner,sde,sdet,stakeholder}.users[]` — explicit GitHub login list fallback for non-org personal repos (still verified against live GitHub repository permissions).
     - `team.guards.readyApprovers[]` — roles allowed to move issues to `Ready` (default `["owner"]`).
     - `team.guards.releaseApprovers[]` — roles allowed to run `/codeo:release` / `scripts/release.sh` / `codeo release` (default `["owner"]`).
     - `team.guards.qaSignoffRoles[]` — optional roles (e.g. `["sdet"]`) required to hold a fresh `APPROVED` review on the release PR before `scripts/release.sh` merges/publishes.
     - `team.guards.envLeases.*` — map from resource name (or parameterised prefix, or `*`) to allowed role arrays (default non-stakeholder roles `["owner", "sde", "sdet"]` for unmapped resources).
   - **Strict trust boundary:** When an `origin` remote exists, `scripts/authz.sh` reads `.codeo/config.json` strictly from `origin/<baseBranch>` (falling back to local `.codeo/config.json` only in local-only repos without an `origin` remote) and fails closed if `origin/<baseBranch>:.codeo/config.json` cannot be read.
   - **Backward compatibility:** When `.team` is absent or null, `scripts/authz.sh` exits 0 immediately without making GitHub API calls, preserving zero breaking changes for single-developer / unconfigured repositories.

2. **`scripts/authz.sh` — GitHub-verified RBAC helper (Bash 3.2 + BSD/macOS portable):**
   - Subcommands:
     - `authz.sh whoami [--json] [--no-cache]` — resolves caller's verified GitHub login (`codeo_whoami`, requiring `type == User`; unverified hosted-web logins fail closed), live repository permission (`repos/<owner>/<repo>/collaborators/<login>/permission`), and matched roles via GitHub Org Team membership (`orgs/<org>/teams/<slug>/memberships/<login>` with `.state == "active"`) or `users[]` fallback, enforcing minimum repo permission per role (`owner` -> `admin`, `sde`/`sdet` -> `write|maintain|admin`, `stakeholder` -> `read|triage|write|maintain|admin`).
     - `authz.sh check <action> [target] [--json] [--no-cache]` — enforces:
       - `skill <name>`: `stakeholder` blocked from `init`, `plan`, `implement`, `qc`, `close`, `cleanup`, `docs`, `setup`; `release` gated by `releaseApprovers`; `issue`, `triage`, `doctor` allowed for any recognized role; users with no role fail closed.
       - `board-set <logical-or-status>` / `board-ready`: `ready` gated by `team.guards.readyApprovers` (default `["owner"]`); `backlog` allowed for any recognized role; other transitions (`inProgress`, `inReview`, `done`) require non-stakeholder engineering/QA roles.
       - `lease <resource>`: resolves `team.guards.envLeases` (exact resource -> parameterised prefix -> `*` -> default `owner/sde/sdet`).
       - `release`: gated by `team.guards.releaseApprovers` (default `["owner"]`).
     - `authz.sh qa-signoff <pr-number>` — when `team.guards.qaSignoffRoles` is non-empty, checks paginated PR reviews for a non-stale `APPROVED` review (matching current PR head SHA when `commit_id` is present) from a GitHub user who holds at least one listed QA sign-off role.
     - `authz.sh validate-config [<config-file>]` — validates `.team` schema structure (exit 0 valid, 1 invalid, 2 absent).
     - `authz.sh audit <kind> <issue> <actor> <target-or-detail> <reason>` — posts a structured, timestamped tamper-evident audit comment (`<!-- codeo-audit: <kind> -->`) to GitHub issue `#<issue>` via `scripts/github.sh issue comment` (best-effort warning on stderr if offline/stubbed).
   - **Short-lived per-session cache:** Always resolves verified caller login (`codeo_whoami`), then caches `(login, base_config_hash)` team/permission resolution under `<git-dir>/codeo-authz-cache/` for `CODEO_AUTHZ_CACHE_TTL` seconds (default `60`, `0` disables, `--no-cache` bypasses; never caches failures). Uses `git hash-object --stdin` for portable hashing.

3. **Wiring into scripts and skills:**
   - `scripts/board.sh`: gate `set <N> <status>` via `authz.sh check board-set <logical-status>` (detecting both logical `ready` and literal configured ready option name).
   - `scripts/intake.sh`: gate `lease take` and `lease steal` via `authz.sh check lease <resource>` before acquiring/stealing; post audit comment via `authz.sh audit lease-steal` after a successful `lease steal`.
   - `scripts/lock.sh`: post audit comment via `authz.sh audit lock-override` after a successful `verify --override`.
   - `scripts/release.sh`: gate execution via `authz.sh check release` before mutations, show QA sign-off status in `--prepare-only` summary, and enforce `authz.sh qa-signoff <pr>` before interactive approval/merge/publish.
   - `templates/containers/.devcontainer/codeo`: in `commit_override`, after `codeo-track.sh override` succeeds, post a standalone timestamped GitHub audit comment (`<!-- codeo-audit: cli-override -->`) on the issue via `gh api -X POST` (best-effort warning on failure), then sync `.devcontainer/codeo` and `templates/containers.manifest` via `scripts/containers.sh --stamp && scripts/containers.sh --force && scripts/containers.sh --check`.
   - `skills/{init,plan,implement,qc,close,triage,issue,release}/SKILL.md`: add `bash "${CLAUDE_PLUGIN_ROOT}/scripts/authz.sh" check skill <skill>` immediately after `role-guard`.
   - `skills/doctor/SKILL.md`: document `--team` flag forwarding to `doctor.sh --team --markdown`.

4. **Server-side drift verification (`scripts/doctor.sh --team`):**
   - Accept `--team` (combinable with `--markdown`).
   - Run `team-config` whenever `.team` is present (or when `--team` is passed), flagging schema errors and warning (`unverified`) when `users[]` fallback is used without `team.org`.
   - When `--team` is passed and `.team` is valid, run:
     - `team-org-2fa`: check `orgs/<org>` `.two_factor_requirement_enabled` (`ok` if true, `fail` if false, `unverified` if 403/null/no org).
     - `team-members`: compare GitHub Org teams (`orgs/<org>/teams/<slug>/repos/<repo>`, `members`) and repo collaborators (`repos/<repo>/collaborators?affiliation=all`) against expected role permission tiers (`owner`: `admin`, `sde`/`sdet`: `write`, `stakeholder`: `triage`/`read`), failing on missing teams or permission drift (e.g. `stakeholder` with `write`, `sde` with `admin`, `owner` without `admin`).
     - `team-codeowners`: verify base-branch `CODEOWNERS` maps protected/config paths (`/.github/`, `/.codeo/config.json`, plus existing `/.codeo/overlays/`, `/.devcontainer/`, `/.claude/settings.json`) to `@<org>/<owner-team>` (or owner `users[]`) and QA/test paths to `@<org>/<sdet-team>` when `sdet` is configured.
     - `team-token-scopes`: inspect `x-oauth-scopes` from `gh api -i user` and warn (`unverified`) if a non-owner caller's token carries overly broad scopes (`workflow`/`workflows`, `admin:*`, `delete_repo`, `site_admin`).
   - Document all five checks in `docs/troubleshooting.md` and register them in `tests/readme.test.sh`.

## Task Breakdown & Verification

1. **Config keys & docs schema:** Update `lib/config-keys.tsv`, `lib/env.sh`, `docs/configuration.md`, `docs/troubleshooting.md`, `tests/readme.test.sh`, `tests/env-allow.tsv`.
2. **`scripts/authz.sh` + `tests/authz.test.sh`:** Implement `scripts/authz.sh` and comprehensive offline unit/integration tests covering role resolution, permission enforcement, base-branch trust boundary, caching, fail-closed API errors, `users[]` fallback, `qa-signoff`, `validate-config`, and `audit`.
3. **Wire RBAC & audit comments into scripts and container CLI:** Update `scripts/board.sh`, `scripts/intake.sh`, `scripts/lock.sh`, `scripts/release.sh`, `templates/containers/.devcontainer/codeo`, stamp/sync containers, and extend `tests/board.test.sh`, `tests/intake-lease-steal.test.sh`, `tests/lock-verify.test.sh`, `tests/release-runner.test.sh`, and `tests/codeo-command-rm.test.sh`.
4. **Implement `scripts/doctor.sh --team` + tests:** Add `--team` flag and the 5 team checks, update `skills/doctor/SKILL.md`, add tests in `tests/authz.test.sh` and `tests/doctor-3.test.sh`.
5. **Wire skills + changelog:** Update `skills/{init,plan,implement,qc,close,triage,issue,release}/SKILL.md` and add `changelog.d/619.md`.
6. **Full verification:** Run all targeted test suites, `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, `bash scripts/overlap.sh --outside 619 --base origin/main`, and `bash scripts/dossier-check.sh .codeo/619`.
