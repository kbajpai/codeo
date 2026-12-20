# Issue (draft) — issue

| | |
|---|---|
| Draft | `new-installer-leftovers-452.kbajpai` |
| Updated | 2026-12-20 |

## Where this stands

Drafted from /codeo:triage run 2026-12-20, Q2. Waiting for approval at the review gate.

## Questions

None. Scope from the triage answer ("recommended"): all seventeen #452 findings, still open and non-blocking in round 4. No Issue Types; labels `bug`, `documentation`, `priority: low`.

## Outcome

Draft body:

    ### Description
    
    Close the installer leftovers that `/codeo:qc` recorded as non-blocking in #452 and left unfiled: wrong or missing messages on the failure paths of `install.sh`, a missing prerequisite check, and wording in `docs/installing.md`, `--help` and `changelog.d/452.md` that says more than the code does.
    
    ### Motivation / Context
    
    #452 shipped the guarded launcher and the #402 installer fixes. Its `qc.md` (rounds 1 to 4) on `main` ends with "No issue was filed from this pass. The non-blocking findings F4 to F7 and F10 to F13 and F15 to F23 are recorded here for `/codeo:triage` to collect." The finding ids are those of `.codeo/done/452/qc.md`; check each against `main` before changing it. None loses data; every one is a wrong message, a missed hint or a sentence the code does not back.
    
    **Wrong or misleading messages**
    - **F4.** `cli_blocked` (`install.sh:228`) ignores the hash tool, so with `jq` missing and no `sha256sum` or `shasum` the advice names `--cli-only`, which then fails from v1.1.0 on.
    - **F5, F11, F21.** A dangling link at the command path, and codeo's own launcher that cannot be read (mode 000), are refused as "not codeo's own command" and the message suggests `--replace-command`; for the unreadable own launcher that is untrue, and a dangling link is not called broken.
    - **F7, F17.** The part-way failure message (`install.sh` ~772-775) reads "`codeo.1 are new`" for one file, names stage names (`completion.bash`, a bare `codeo`) instead of the user's paths, calls a link whose `ln -s` failed after the `rm` "new", and a failed `readlink` makes the undo create a link to `?`.
    - **F12.** The `--scope project` refusal says to install the tools "with your system's package manager" when `claude` is the only thing missing.
    - **F19.** On a PATH without `grep`, codeo's own launcher is refused as foreign (`cli_launcher_own` treats any `grep` failure as "not own"), and the prerequisite check does not name `grep`.
    
    **Behaviour that differs from what is said**
    - **F6.** A rollback after a failed move leaves the directories `mkdir -p` created, while the run says "nothing changed".
    - **F10, F20.** The up-front refusal (`install.sh:586`) comes after `resolve_release`, so `git ls-remote` runs and `install: release v1.0.11` prints before it; and a plain directory or a link to a directory at the command path passes `cli_guard_launcher` and is refused later, after the release lookup. `docs/installing.md` (lines 24 and 138), `changelog.d/452.md:5` and `--help` say "before anything is fetched" / "before the release is looked up".
    - **F22.** A regular destination that cannot be read now stops the run at the backup (`could not back up … nothing changed`, ~748-752), where the base replaced it; no page mentions it.
    - **F23.** A dangling link at the man page counts as already present (~721), so a first-time man page written over it, with the completions already there, prints no set-up hint.
    
    **Docs and tests**
    - **F13, F18.** `t_plugin_only_ignores_a_foreign_launcher` asserts no exit code, and the rollback-failure message is in the changelog and chart but not in `docs/installing.md`'s list of messages.
    - **F15, F16.** `docs/installing.md:49` says the `wrote` lines come "in install order" but `codeo` is moved last while its line prints first; `docs/installing.md:136` leaves out that a bash older than 4.3 also ends the run with "then run this again".
    
    ### Key Requirements
    
    - A refusal or failure message names the real cause and the user's own paths, and never advises a step that fails.
    - "Nothing changed" is true when it is said, or the message says what was left.
    - `docs/installing.md`, `--help` and `changelog.d/452.md` say only what the code does, including the order of the release lookup and the refusals.
    
    ### Acceptance Criteria
    - [ ] With `jq` and every hash tool missing, the advice does not name `--cli-only` (F4), with a test.
    - [ ] A dangling link and an unreadable own launcher at the command path each get a message that says what they are, and the own-launcher case does not suggest `--replace-command` (F5, F11, F21), with a test for each.
    - [ ] The part-way failure message names the user's paths, is correct for one file, and the undo never creates a link to `?` (F7, F17), with a test.
    - [ ] A rollback either removes the directories it created or the message says which were left (F6).
    - [ ] The prerequisite check names `grep`, and a missing `grep` does not make codeo's own launcher read as foreign (F19), with a test.
    - [ ] The `--scope project` refusal names only the tool that is missing (F12).
    - [ ] The order of the release lookup and the refusals matches `docs/installing.md`, `--help` and `changelog.d/452.md`, for a release below v1.0.12 and for a directory or link-to-directory at the command path (F10, F20).
    - [ ] An unreadable regular destination (F22) and a dangling man-page link (F23) are handled or documented, and `t_plugin_only_ignores_a_foreign_launcher` asserts the exit code (F13, F18).
    - [ ] `docs/installing.md` is correct on the `wrote` order, the bash-older-than-4.3 ending and the rollback-failure message (F13, F15, F16).
    - [ ] `bash tests/run.sh` passes apart from the known container-only `review.test.sh` rm-guard case.
    
    ### Out of Scope
    
    - Refusing the whole run without `claude` for `--scope project` and refusing a fork whose codename is `codeo`: both were declined in #452 as the engineer's decisions.
    - Token handling and private-repository leftovers of #456 (#475) and documentation wording from #487 (#490).
    
    ### Reference
    
    - Surfaced by `/codeo:triage` run 2026-12-20, question Q2; findings in `.codeo/done/452/qc.md` rounds 1 to 4 and `.codeo/done/452/implement.md`.
    - Code: `install.sh` (`cli_blocked`, `cli_guard_launcher`, `cli_launcher_own`, `cli_stage`); docs: `docs/installing.md`, `changelog.d/452.md`.
