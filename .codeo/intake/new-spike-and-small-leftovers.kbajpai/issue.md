# Issue (draft) — issue

| | |
|---|---|
| Draft | `new-spike-and-small-leftovers.kbajpai` |
| Updated | 2026-12-20 |

## Where this stands

Drafted from /codeo:triage run 2026-12-20, Q3 with Q4 folded in (the recommended answer: three issues, not four). Waiting for approval at the review gate.

## Questions

None. Labels `bug`, `documentation`, `priority: low`; no Issue Types.

## Outcome

Draft body:

    ### Description
    
    Close the non-blocking leftovers that `/codeo:qc` recorded and nobody filed from four finished issues: the agy spike capture script and its fixture record (#362), plus one test-strength gap each in the example image check (#392) and the doctor tests (#495), and one misleading sentence in `docs/troubleshooting.md` (#500).
    
    ### Motivation / Context
    
    Each finding below is in the named `qc.md` on `main` (`.codeo/done/<N>/qc.md`), classified non-blocking and left without an issue. The finding ids are those files'. Check each against `main` before changing it. The #362 findings matter most: its capture script feeds the held multi-model agy drafts, and the next live capture will hit F27 and F29.
    
    **#362: `tests/fixtures/agy/spike-capture.sh` and its record**
    - **F27 (round 3's F24, widened).** Run directly under `set -euo pipefail`, a plain assignment whose command-substitution pipeline ends in a command that fails on no match exits the script: lines 291, 812, 990 and 1022 are `grep` pipelines, and line 1528 (`label=$(jq -r 'select(.type == "result") | .result // empty' "$out" … | flat | …)`) exits when a failed `claude -p` call wrote plain text, before the plain-text fallback. The failure is loud (non-zero exit, no result file), so no wrong value is recorded; the committed fixtures came from the success path.
    - **F29.** `run_all` runs its items in the one work directory, and `item_env`'s fallback (`mode=workspace`, `ISO_SIGNIN=no`) writes `$work/.agents/` and never removes it, so a later item under `all` can inherit that workspace hook and skill.
    - **F25, F28, F16.** The findings table cites the wrong fixture or count: A5 says "five have a key list" where four events have one; row A6 cites only `spike-hooks-stdin-preinvocation.json` though `events-offered` comes from `spike-hooks-result.txt`; acceptance criterion 3 names three verdicts while the findings add `not recorded`.
    - **F6, F7, F9, F21, F26.** Fixed text in result lines (A16's plan-mode Write, some `cleanup:` values, the interactive line inheriting the transcripts run's `agy-version:` and `date:`), `events-offered`, `stdin-pretooluse` and `installed-metadata` cut at 300 characters, and the README's "real `HOME`" sentence over-stating the set of runs that use it.
    
    **#392: `tools/pins.sh check` on the example Dockerfile**
    - **F4.** `check` is a text lint: replacing the Docker key's fingerprint compare with an `echo` of the name still passes (`gpg --show-keys` counts as the check, and any `${NAME}` counts as a use). Only `tests/example.test.sh` `the_key_is_compared_before_it_is_installed` guards the compare for the two new keys; the same hole exists for the gh key.
    
    **#495: doctor tests**
    - **F2.** No test pins a committed `gate.mode` that is neither `github` nor `local` combined with a user `local` (the rulesets are read, as before). The behaviour is correct; a regression guard only.
    
    **#500: `docs/troubleshooting.md`**
    - **F6.** The Fix (line ~172) says `/codeo:init #<N>` in `codeo shell home` is "where a refused call can be answered". That holds for a tool outside the allow-list, not for a call a hook or deny rule refused: `hooks/home-guard.sh` returns `permissionDecision: "deny"`, and line ~170 names that hook as a cause, so a user who reruns interactively meets the same denial.
    
    ### Key Requirements
    
    - A failed probe in the spike capture script is recorded as a failed probe, never a script abort, and one item of an `all` run cannot inherit another's workspace.
    - The spike findings and README say only what the fixtures record.
    - `pins.sh check` cannot be satisfied by a compare that was replaced with an `echo`, or the limit is documented.
    - The troubleshooting Fix does not send a user to the same denial.
    
    ### Acceptance Criteria
    - [ ] Each substitution named in F27 (lines 291, 812, 990, 1022 and 1528 of `spike-capture.sh`, or their successors) is guarded so a no-match or plain-text input records the failed probe and the script goes on, with a stub-based test.
    - [ ] An `all` run leaves no `$work/.agents/` behind between items (F29), with a test.
    - [ ] The findings rows and the README match the fixtures: A5's count, A6's fixture cell, criterion 3's verdicts and the "real `HOME`" sentence (F25, F28, F16, F26), and the fixed-text result lines either record what ran or are marked as fixed (F6, F7, F9, F21).
    - [ ] A Docker key whose fingerprint compare is replaced with an `echo` fails `tests/example.test.sh` for the gh key as it does for the two new keys, or `docs/installing.md` states the limit (F4).
    - [ ] A doctor test pins a committed `gate.mode` that is neither `github` nor `local` with a user `local` (#495 F2).
    - [ ] `docs/troubleshooting.md` says a hook- or rule-denied call is not answered by rerunning interactively (#500 F6).
    - [ ] `bash tests/run.sh` passes apart from the known container-only `review.test.sh` rm-guard case.
    
    ### Out of Scope
    
    - #392 F7 (`tests/image-verify.test.sh` outside the plan's footprint: the edit is needed and right), #495 F1 (the `not checked, gate.mode is local` skip reason: not a defect), #500 F3 and F4 (recorded plan decisions) and #500 F5 (the container-only `rm` shim failure, already dismissed under `qc:428:rm-shim`, `qc:403:F10` and `qc:451:F4`).
    - Re-running the spike capture with a live agy: this issue changes the script and the record, not their findings.
    
    ### Reference
    
    - Surfaced by `/codeo:triage` run 2026-12-20, questions Q3 and Q4; findings in `.codeo/done/362/qc.md` (rounds 1 to 4), `.codeo/done/392/qc.md`, `.codeo/done/495/qc.md` and `.codeo/done/500/qc.md`.
