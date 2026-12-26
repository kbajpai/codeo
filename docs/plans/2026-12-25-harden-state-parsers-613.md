# Issue #613 Implementation Plan — Harden `intake.sh` leases, `live.sh` ref binding, `claim.sh`, and fence-aware dossier parsers

**Issue:** [#613](https://github.com/kbajpai/codeo/issues/613) (`S5`, Phase 2 — Workflow Guards & Lease/Identity Integrity)
**Branch:** `fix/613-harden-intake-sh-leases-live`

## Goals

Eliminate authorization, path-integrity, concurrency, and Markdown-parsing flaws across shared state scripts and libraries so concurrent developers cannot jump shared-environment queues, overwrite `codeo/intake` state, spoof live signals or overrides, or poison dossier parsers with quoted examples inside fenced code blocks.

## Design Decisions

### 1. Shared Fence-Aware Markdown Section Parser (`lib/markdown.sh`)

Create a Bash 3.2 + BSD/macOS-portable `lib/markdown.sh` helper using POSIX `awk` and `tr -d '\r'`:

- `codeo_md_strip_fences`: strips `\r`, tracks CommonMark fenced code blocks (0–3 leading spaces, 3+ `` ` `` or `~`, backtick info strings without backticks, closing fence with `>=` opening length and only trailing whitespace; unclosed fence hides remaining lines), and outputs all non-fenced lines.
- `codeo_md_preamble`: outputs non-fenced lines before the first `^## ` heading (header tables).
- `codeo_md_section <heading>`: outputs non-fenced lines inside the first `## <heading>` section up to the next `^# ` or `^## ` heading.
- `codeo_md_section_or_all <heading>`: if `## <heading>` exists outside fences, outputs only that section's non-fenced lines; otherwise outputs all non-fenced lines (preserving compatibility with minimal synthetic test fixtures that omit `## Outcome` or `## Log` while still stripping all fenced blocks).

Wire `lib/markdown.sh` into:
- `lib/identity.sh`: `codeo_owner_of_init` and `codeo_owner_date_of_init` read resume lines from `codeo_md_section_or_all Log` and fallback `| Owner |` row from `codeo_md_preamble`.
- `lib/version.sh`: `codeo_stamps_of` delegates section/fence extraction to `codeo_md_section Log`.
- `scripts/claim.sh`: `count_lines`, `last_resume`, `last_park`, `park_date`, and `carries` read `close.md` parks via `codeo_md_section_or_all Outcome`, `init.md` resumes via `codeo_md_section_or_all Log`, and `| Issue |` via `codeo_md_preamble`. `park_date` compares fence-aware park counts across commits instead of raw diff grep.
- `scripts/lock.sh`: `is_parked` uses `codeo_md_section_or_all Outcome` / `Log`; `recorded_override` uses strict `codeo_md_section Notes`; `record_override` ignores fenced headings when locating `## Notes` and `## Outcome`; `find_issue` and `take` read `| Branch |` from `codeo_md_preamble`.
- `scripts/qc-verdict.sh`: reads `## Outcome` for both `qc.md` verdict and `plan.md` round number via `codeo_md_section Outcome`.
- `scripts/base-moved.sh`: reads `Graded base:` via `codeo_md_section_or_all Outcome`.
- `scripts/inflight.sh`: `verdict_of` reads `qc.md` `## Outcome` via `codeo_md_section Outcome`.

### 2. Harden `scripts/intake.sh` and `scripts/triage-scan.sh`

- **Unconditional `own_issue_or_die`:** enforce `own_issue_or_die "$issue"` unconditionally in `lease take`, `lease steal`, and `lease release` (in addition to `wait` and `release-all`), closing queue jumping and cross-issue lease manipulation by verified callers.
- **Strict `commit` / `--drop` path allowlist:** add `validate_intake_dir` enforcing the single-component allowlist `triage`, `cleanup`, `^[0-9]+$`, and `^new-[a-z0-9-]+\.[A-Za-z0-9-]+$` (preserving the ownerless `new-<slug>` rename hint), rejecting `/`, `..`, `.`, `leases`, and any nested or unrecognized path. Also validate `restore <dir>` against path traversal.
- **Verify `who_type` before `commit` of drafts/runs:** require verified `who_type == User` in `guard_draft` (for `commit` and `--drop` of `new-*`) and in `commit triage|cleanup`, refusing unverified hosted-session logins (`CODEO_GITHUB_LOGIN`) from mutating drafts or shared triage/cleanup runs. (`commit <N>` keeps its existing no-`gh` behavior as documented.)
- **Private ref in `sign_of_life`:** fetch into `refs/codeo/intake-life/$$` with `--no-write-fetch-head` (when supported), read `%ct` from that private ref, and delete it afterwards — eliminating `FETCH_HEAD` races.
- **Harden `lease steal`:** add `take:` nonce to stolen lease files (recognizing landed pushes whose response was lost), clean up local `$waiting` after publish, and re-fetch origin after `granted_hooks` to verify ownership (`took_lease`-style post-hook check, aborting/revoking if lost).
- **Sanitize `purpose` and `override`:** collapse CR/LF/TAB to spaces and trim in `lease take` before writing lease files or exporting `CODEO_OVERRIDE`; reject empty sanitized values.
- **Retry backoff (6 attempts with jitter):** raise `attempts=6` and add randomized sub-second jitter backoff (`retry_backoff`, bypassable with `CODEO_INTAKE_BACKOFF=0`) between rejected push retries across `commit`, `take`, `steal`, `wait`, `release`, `release-all`, and `abort_take`.
- **Never wedge local `refs/heads/codeo/intake` on failed `commit` pushes:** remove pre-push `git update-ref "refs/heads/$branch" "$new"` in `commit()`; advance local `refs/heads/codeo/intake` only inside `publish()` once origin accepts the push, leaving working-tree files intact for safe retry.
- **Escape/reject `|` and newlines in `triage/ledger.md` writers:** validate `CODEO_TODAY` (`YYYY-MM-DD`, no `|` or newlines) in `triage-scan.sh settle`, add `triage-scan.sh row <fp> <item> <decision> [date]` using `lib/mdcell.sh` (`codeo_md_cell`) while rejecting `|` and newlines in fingerprint/date, and teach `intake.sh` `merge_ledger` and `triage-scan.sh` `open_numbers` to preserve escaped `\|` while staying conservative on legacy unescaped `|`.

### 3. Harden `live.sh`, `claim.sh`, `lock.sh`, `github.sh`, and `lib/machine.sh`

- **`scripts/live.sh`:** in `list()`, parse the ref path relative to `refs/codeo/live/` or `refs/codeo/live-web/` into exact 3-segment `<issue>/<login>/<machine>`; skip any ref whose path does not have 3 segments or does not match the commit message's `issue`, `codeo_ref_label(user)` (case-insensitively), and `codeo_ref_label(machine)`. Clamp acceptable future clock skew to `min(ttl, 60)` seconds (ignoring timestamps >60s in the future).
- **`scripts/claim.sh`:**
  - Validate `<login>` (`^[A-Za-z0-9][A-Za-z0-9-]{0,38}$`) on fresh claim, `--resume`, and `--resume-line`.
  - On `--release [--force] <issue> <repo> <branch>`, verify `codeo_whoami` matches `claim_claimant` (case-insensitively) unless `--force` is passed or `github.sh pr list-for-branch <branch>` confirms a merged PR (`merged_at != null`). Refuse with exit 1 and leave the claim ref untouched otherwise.
  - On `--resume`, when `codeo-claim/<N>` already exists for `<branch>` with a different `Claimant:`, atomically update both `<branch>` (`--force-with-lease=refs/heads/<branch>:<seen>`) and `codeo-claim/<N>` (`--force-with-lease=<claim_ref>:<seen_claim_sha>`) with the new `Claimant: <login>`.
- **`scripts/lock.sh`:**
  - Read `--recorded-override` from the fetched `origin/<branch>` ref (`refs/codeo/verify/<branch>`) when `origin` has the branch (never solely local uncommitted `init.md`), and enforce bounded expiry (`CODEO_OVERRIDE_TTL_DAYS`, default 7, using `CODEO_TODAY` or UTC today; reject future or expired dates).
  - Write `.codeo/active` atomically via `mktemp "$CODEO_STATE_DIR/.active.tmp.XXXXXX"` + `mv -f` on both initial lock creation and web session-id refresh.
  - Store an epoch timestamp as the 4th column of `codeo-live-confirmed` (`<N>\t<user>\t<machine>\t<epoch>`) and expire entries older than `${CODEO_LIVE_CONFIRMED_TTL_SECONDS:-86400}` (treating legacy 3-column entries without timestamps as expired).
  - Emit a stderr warning when `version_skew` is skipped because this plugin's version is unreadable or not `X.Y.Z`.
  - Replace Bash 4 `${var,,}` with Bash 3.2-portable lowercase comparison (`tr '[:upper:]' '[:lower:]'`).
- **`scripts/github.sh`:** make `user_login()` check `type == User` from `GET /user` (rejecting Bot/Organization/non-User tokens identically to `codeo_whoami`), and replace `${var,,}` in `ref` verification with portable lowercase comparison.
- **`lib/machine.sh`:** for `local` host (when `CODEO_MACHINE` is unset), compute an 8-character physical-path hash (`pwd -P` of repo root, hashed with portable `shasum -a 256` / `sha256sum` / `openssl` / `cksum`) and append `-<hash>` to the truncated hostname label so distinct local checkouts/worktrees on the same host never collide.

### 4. Config/Overlay Overlap Detection & `sync-main.sh` Plugin Pin Detection

- **`scripts/overlap.sh` & `scripts/inflight.sh`:** replace blanket exclusion of `.codeo/` (`:!$state_rel`, `grep -v "^$state_re/"`, `e == "$state_rel"/*`) with targeted dossier-only exclusion (`^$state_re/([0-9]+(/|$)|done(/|$)|intake(/|$)|active$)`) so concurrent edits to `.codeo/config.json` and `.codeo/overlays/**` are detected in diffs, footprints, universes, and `inflight.sh` `changed:` output.
- **`scripts/sync-main.sh`:** after a clean merge of `origin/<base>`, compare `.plugin.ref` and `.plugin.sha` between `$before:$state_rel/config.json` and `HEAD:$state_rel/config.json` and print a `sync-main: plugin pin changed on $base (...)` notice on stdout when either changed.

## Verification Plan

- Add `tests/markdown.test.sh` (sourcing `tests/git-env.sh`) testing CommonMark fences (backtick, tilde, nested, unclosed, CRLF) and cross-script fence poisoning (`identity.sh`, `claim.sh`, `lock.sh`, `qc-verdict.sh`, `base-moved.sh`).
- Extend existing suites (`intake`, `intake-lease`, `intake-lease-steal`, `live`, `claim`, `lock`, `lock-verify`, `github`, `overlap`, `inflight`, `base-moved`, `sync-main`, `triage-scan`, `identity`, `qc-verdict`, `context-map-inert`) to cover every new guard, concurrency retry, ref binding, ownership check, expiry bound, overlap case, and plugin pin bump.
- Run all relevant test suites, `tests/git-env.test.sh`, `tests/gnu-free*.test.sh`, `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, and `bash scripts/dossier-check.sh .codeo/613`.
