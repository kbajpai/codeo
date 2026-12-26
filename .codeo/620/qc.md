# Issue #620 — qc

| | |
|---|---|
| Issue | [#620](https://github.com/kbajpai/codeo/issues/620) — Add non-tech no-git intake workflow, GitHub Issue Forms, offboard.sh, and team security guide |
| Branch | `docs/620-add-non-tech-no-git` |
| Updated | 2026-12-26 |

## Where this stands

Round 1 QC complete and clear. Ready to forward to `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

#### Acceptance Criteria

| Criterion | Verdict | Evidence |
|---|---|---|
| `/codeo:setup --github` installs structured `.github/ISSUE_TEMPLATE/{bug,feature}.yml` forms. | Met | `templates/issue-templates/{bug,feature}.yml` and `.github/ISSUE_TEMPLATE/{bug,feature}.yml` added; `scripts/setup.sh` (`run_github`) installs both without overwriting existing files; verified by `tests/rulesets-portable.test.sh` and `tests/init.test.sh` (10 written / 10 kept). |
| A `triage`-role user without `git push` access can file a structured issue via `/codeo:issue` (no-git mode) and run read/advisory `/codeo:triage` without failing on `intake.sh commit`. | Met | `scripts/authz.sh check git-push` added (allows `owner`/`sde`/`sdet`, denies `stakeholder`/`triage`/`read`); `skills/issue/SKILL.md` (no-git mode posting collapsed `<!-- codeo-intake-qa -->` `<details>` comment), `skills/triage/SKILL.md` (no-git read/advisory mode skipping `intake.sh commit`), and `skills/init/SKILL.md` (adopting `<!-- codeo-intake-qa -->` comments) updated; verified by `tests/authz.test.sh`, `tests/issue-skill.test.sh`, `tests/triage-skill.test.sh`, `tests/skills.test.sh`, and `tests/skills-doc.test.sh`. |
| `scripts/offboard.sh <login>` reports open claims, active leases, assigned issues, and pool keys for `<login>`, and `--apply` safely cleans owned workflow refs/leases with confirmation. | Met | Bash 3.2 + BSD/macOS portable `scripts/offboard.sh` audits open `codeo-claim/*` refs, active `codeo/intake` held leases and waiting entries, open assigned GitHub issues, and local/pool `~/.ssh/authorized_keys`, prints a 5-point Owner revocation checklist, and with `--apply` requires confirmation (unless `--yes`), enforces Owner RBAC when `.team` is configured, deletes claims via `--force-with-lease`, and removes owned intake entries via plumbing CAS retry; verified by `tests/offboard.test.sh`, `tests/gnu-free.test.sh`, and `tests/mac-check.sh`. |
| `docs/team-security.md` is added, linked from `README.md` / `docs/setting-up.md`, and passes `tests/links.test.sh`. | Met | `docs/team-security.md` covers ~10-person team Org/Team prerequisites, role matrix, fine-grained PAT templates (excluding `Workflows: write` for non-owners), no-git intake, GCP WIF/impersonated SAs, per-seat AI AuthN, single-tenant policy, `offboard.sh`, and 2-user live red-team Phases A–D; linked from `README.md` and `docs/setting-up.md`; `tests/links.test.sh` and `tests/readme.test.sh` passed. |
| `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass. | Met | Verified in a clean detached environment: `bash scripts/containers.sh --check` (0), `bash tools/shellcheck.sh` (0 warnings), `bash tests/links.test.sh` (all cases passed), `bash tests/readme.test.sh` (all cases passed), `bash tests/mac-check.sh` (31/31 suites ok), and full `bash tests/run.sh` (all cases passed). |

#### Verification Commands

- `bash scripts/containers.sh --check` — passed (exit 0)
- `bash tools/shellcheck.sh` — passed (exit 0, 0 warnings)
- `bash tests/links.test.sh` — `all cases passed`
- `bash tests/readme.test.sh` — `all cases passed`
- `bash tests/mac-check.sh` — `mac-check: suites ok (228s)` (31/31 suites including `offboard.test.sh`)
- `bash tests/run.sh` — `all cases passed` (full repository test suite)

#### Findings

- Blocking findings: none.
- Non-blocking findings: none.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-26 — qc round 1 clear: all acceptance criteria met and full test suite, shellcheck, mac-check, links, and readme checks passed · cost: unavailable · time: unavailable
