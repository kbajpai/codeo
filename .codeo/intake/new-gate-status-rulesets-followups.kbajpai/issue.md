# Issue — draft (`new-gate-status-rulesets-followups.kbajpai`)

| | |
|---|---|
| Issue | _not yet filed_ |
| Branch | _none — intake only_ |
| Owner | kbajpai |
| Updated | 2026-12-23 |

## Where this stands

Drafted from `/codeo:triage` run 3 (`Q1`, `Q2`, `Q5` from `#566`). At the Step 6 review gate awaiting explicit approval from the engineer before filing on GitHub.

**Restated problem.** Three follow-up defects remain from `#566` (`codeo/gate` commit status and `codeo-gate` ruleset): (1) a signal arriving while `merge_pr()` lands a merge causes `gate_cleanup()` to overwrite `codeo/gate` with `error` (`"run stopped before the merge; not merged"`) on an already-merged commit; (2) `tools/rulesets.sh check`'s `covers()` helper ignores extra live keys/elements, so a hand-edited `codeo-gate` ruleset pinning a non-null `integration_id` or requiring another context still passes `check`; and (3) a token lacking commit-status write permission only warns on the initial `pending` write, wasting a full 10–15 minute Linux + Mac test cycle before failing closed with exit 4 at `success`.

**Verified:**
- `scripts/gate.sh:333-336` (`gate_cleanup`) posts `error` whenever `gate_status_last == success && rc != 0` without checking whether the PR is already `MERGED`; `gate_status_sha` is only cleared after `merge_pr` returns (`scripts/gate.sh:1218-1230`).
- `tools/rulesets.sh:98-107` (`covers` / `rules_ok`) checks subset coverage only, so extra keys (`integration_id`) or extra elements in `required_status_checks` pass `do_check()`.
- `scripts/gate.sh:1171-1172` calls `gate_status_warn pending "validating"`, while `scripts/gate.sh:1218-1221` fails closed only at `gate_status success`.
- Searched open issues (`codeo/gate`, `rulesets.sh`): no duplicate (`#578` covers live progress and phase descriptions, not these three defects).

## Questions

None — scope settled by `#566` QC findings F1–F3 and triage run 3 (`Q1`, `Q2`, `Q5`). Design choices on HTTP error-class filtering and `main-checks` scope are recorded under `### Open Questions` for `/codeo:plan`.

## Draft

- **Title:** `Harden codeo/gate status cleanup, permission fail-fast, and rulesets.sh check strictness (#566 follow-ups)`
- **Issue Type:** _none (user-owned repository has no Issue Types)_
- **Labels:** `bug`, `priority: medium`
- **Priority rubric reason:** `priority: medium` — "worth doing; there is a workaround, or the effect is limited, and the default when neither `blocker`, `high` nor `low` fits" (nothing unsafe merges, `apply` repairs ruleset drift, and a valid token avoids the retry loop).

### Description

Three follow-up defects left by #566 (`codeo/gate` commit status and `codeo-gate` ruleset):

1. **False `error` status after a merge lands (`scripts/gate.sh`):** In `run_pr()`, `gate_status success "all gates passed"` runs right before `merge_pr()`, and `gate_status_sha` is only cleared after `merge_pr()` returns (`scripts/gate.sh:1218-1230`). If a signal (`HUP`, `INT`, or `TERM`) arrives after `gh pr merge` has already merged the PR on GitHub but before `gate_status_sha` is cleared, `gate_cleanup()` (`scripts/gate.sh:333-336`) sees `gate_status_last == success` and `rc != 0` and overwrites `codeo/gate` on the merged head commit with `error` (`"run stopped before the merge; not merged"`). This contradicts `docs/gate.md`, and `tests/gate.test.sh` has no test covering a signal during a merge that succeeds.
2. **`tools/rulesets.sh check` misses extra live keys/elements on `codeo-gate` (`tools/rulesets.sh`):** `covers($l; $f)` (`tools/rulesets.sh:98-107`) only verifies that every key and array element present in the checked-in JSON file is covered by the live ruleset; it ignores extra keys and elements. Because `.github/rulesets/codeo-gate.json` omits `integration_id` on `{"context": "codeo/gate"}`, a live `codeo-gate` ruleset edited by hand to pin a non-null `integration_id` or to require an extra status check context still passes `tools/rulesets.sh check`, even though that drift can block merges on `main`.
3. **Late failure when the `gh` token cannot write commit statuses (`scripts/gate.sh`):** At the start of `run_pr()` (`scripts/gate.sh:1171-1172`), `gate_status_warn pending "validating"` only logs a warning if the `gh` token lacks permission to write commit statuses. The gate then runs the entire 10–15 minute Linux + Mac suite before `gate_status success` fails closed with exit 4 (`EX_INFRA`), and `codeo gate watch` repeats the full cycle on every retry.

### Motivation / Context

#566 makes `codeo/gate` the enforced merge gate on `main`. Leaving these three edge cases open means an interrupted merge can mislabel a merged commit as failed, manual ruleset drift can silently pass `rulesets.sh check`, and a misconfigured token wastes full test cycles in `codeo gate watch`.

### Key Requirements

- **Signal-safe merge cleanup (`scripts/gate.sh`):** When `gate_cleanup()` runs after `success` was posted and `merge_pr()` was interrupted, do not overwrite `codeo/gate` with `error` `"run stopped before the merge; not merged"` if the PR is already `MERGED` on GitHub. Keep failing closed (overwriting `success` with `error`) when the PR was *not* merged or its merged state cannot be confirmed. Add a test in `tests/gate.test.sh` covering a signal during a merge that lands.
- **Strict `codeo-gate` check in `tools/rulesets.sh`:** `tools/rulesets.sh check` must flag manual drift on `codeo-gate` — specifically an extra required status check context or a pinned (non-null) `integration_id` on `codeo/gate` — instead of passing silently.
- **Fail fast on status-write permission errors (`scripts/gate.sh`):** When posting the initial `pending` status fails due to a non-transient permission/auth error (such as HTTP 403 / missing `statuses` permission), stop early with exit 4 (`EX_INFRA`) rather than running all gates first, while keeping `--dry-run` free of GitHub writes.

### Acceptance Criteria

- [ ] A signal (`HUP`/`INT`/`TERM`) arriving during `merge_pr()` after the PR has already merged on GitHub does not post `codeo/gate` `error` ("not merged") onto the merged head SHA; a test in `tests/gate.test.sh` proves both the landed-merge and unmerged-signal cases.
- [ ] `tools/rulesets.sh check` fails when the live `codeo-gate` ruleset pins a non-null `integration_id` on `codeo/gate` or requires an extra status check context not in `.github/rulesets/codeo-gate.json`; covered by `tests/rulesets.test.sh`.
- [ ] `codeo gate run` / `next` / `watch` stops with exit 4 before running the test suites when the initial `pending` `codeo/gate` write is refused for lack of permission, and `--dry-run` still makes no status writes; covered by `tests/gate.test.sh`.
- [ ] `docs/gate.md` matches the updated behaviour if any documented detail changes.
- [ ] `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.

### Out of Scope

- Adding a `/codeo:doctor` `ruleset-gate` check row (dismissed in triage; `tools/rulesets.sh check` remains the check).
- Changing `tools/rulesets.sh` `covers()` semantics for unrelated GitHub API response fields that GitHub always populates on live rulesets (for example default/server-added metadata keys).
- Rewriting `codeo gate` progress or phase status descriptions (tracked in #578).

### Open Questions

For `/codeo:plan`:
- On the initial `pending` status write failure, should `scripts/gate.sh` fail fast only on HTTP 401/403/404 permission errors (keeping a warning for transient 5xx/network hiccups so a brief GitHub blip does not abort a run), or fail fast on any `pending` write error?
- In `tools/rulesets.sh check`, should strict checking of required status checks (`required_status_checks` array length/exact contexts and null/absent `integration_id`) apply to all `required_status_checks` rulesets (`codeo-gate` and `main-checks`), or only `codeo-gate`?

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- #566 (`qc.md` findings F1, F2, F3; `implement.md` `## Notes`).
- `scripts/gate.sh`: `gate_cleanup()` (line 321), `gate_status()` (line 526), `merge_pr()` (line 1105), `run_pr()` (line 1153).
- `tools/rulesets.sh`: `covers()` / `rules_ok()` (lines 98–107), `do_check()` (lines 118–140).
- `.github/rulesets/codeo-gate.json`.

## Notes

- Engine cue: none typed; `CODEO_REVIEW_DEFAULT` unset → no agy review.

## Outcome

_Pending — at the review gate._

## Log

- 2026-12-23 — drafted from triage run 3 (Q1, Q2, Q5), at the review gate
