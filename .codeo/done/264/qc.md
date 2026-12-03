# Issue #264 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/264 |
| Branch | `fix/264-one-codeo-update-should-install` |
| Updated | 2026-12-03 |

## Where this stands

Round 1 is written and the verdict is clear. The build and the full suite pass and both acceptance criteria are met. Four non-blocking findings (F1-F4) remain: two documented promises (`--version`, an unknown command) that the bootstrap now bends slightly, a wording overreach, and a cosmetic temp file. Next is `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-03 — `sync-main.sh` merged one commit from `origin/main` (#276, the #257 wording fixes) into the branch before grading; it touched `.devcontainer/README.md` and `CONTRIBUTING.md`, which this branch also edits, and merged without a conflict. Both edits of this branch are intact (`CONTRIBUTING.md` line 9, `.devcontainer/README.md` lines 116 and 184).
- 2026-12-03 — the non-blocking findings F1-F4 are loose ends for `/codeo:triage` unless the engineer sends the change back.

## Outcome

### Round 1 — 2026-12-03

(first round; no earlier round)

Graded base: c1c2808eb54595f921d775bc6a61a6c0dd4fba57

Behind: merged 1 commit(s) from origin/main before grading

**Sync and overlap.** `sync-main.sh --abort-on-conflict`: `sync-main: merged origin/main (1 commit(s))`, exit 0, with `also changed on main: .devcontainer/README.md` and `also changed on main: CONTRIBUTING.md`; re-checked against this branch's work, both of its edits survived. `overlap.sh 264` printed nothing (exit 0); `overlap.sh --outside 264` printed nothing (exit 0), so no changed path lies outside the footprint. #262 is at `plan` and #263 at `qc`, both beside this workflow as Q3-Q6 settled.

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true` ("suite shell needed for unclassified paths": `.codeo/264/*`, `CONTRIBUTING.md`, `changelog.d/264.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `tools/man-embed.sh`, `tools/release.sh`), exit 0. No `deploy=` line: no shared environment is configured.

**Build.** The `shell` suite's `build` is `true`: exit 0.

**Tests.** `bash tests/run.sh`, the whole suite (the diff changes the `codeo` command that every acceptance criterion rests on): exit 0, last lines `all cases passed` and `exit=0 seconds=310`. `bash scripts/containers.sh --check` and `bash tools/man-embed.sh --check` were run by the independent reviewer and both exit 0.

**The bootstrap, exercised in a scratch home** (`env -i HOME=<scratch> PATH=/usr/bin:/bin bash .devcontainer/codeo <args>`; real output):

```
args=[bogus]         exit=2 page=written
args=[--version]     exit=0 page=written
args=[]              exit=2 page=absent
args=[update --help] exit=0 page=absent
help: exit=0 stderr_bytes=0 mode=644; page byte-identical to codeo.1 minus its stamp line
```

**Criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | From a `codeo` that predates the man page, one `update` installs it. | `t_one_update_from_a_codeo_without_the_man_page_installs_it` (`tests/codeo-command.test.sh`): the frozen v1.0.12 `codeo` (byte-identical to `git show v1.0.12:.devcontainer/codeo`, no `codeo.1` in it) runs `update`, no page exists, `inst/codeo` is now the current script; one `help` writes the page byte-for-byte and a second leaves it unchanged. The reviewer checked every released `codeo` with an update (v1.0.8-v1.0.12): each downloads `.devcontainer/codeo` from `main` and installs it, so the claim holds for all of them once this merges. "One `update`" means one update followed by any ordinary command, as the plan and `plan.md` Q1 record. | met |
| 2 | The README's "run it a second time" line is removed. | `README.md` carries no such sentence at the base (#261 moved it); the sentence lived in `docs/updating.md`, `docs/quickstart.md` and `.devcontainer/README.md` and is gone from all three (`grep` for `a second time to install` finds only plan and dossier text); `case_docs_do_not_ask_for_a_second_update` (`tests/quickstart.test.sh`) guards it and passes. | met |

**Documentation.** `docs/updating.md`, `docs/quickstart.md` and `.devcontainer/README.md` (the `update` paragraph and the `man codeo` paragraph) describe the behaviour in present tense, with no issue number, "now" or "no longer"; `CONTRIBUTING.md` and `docs/release-checklist.md` give the command order `man-embed.sh`, `--stamp`, `--force`, and `prepare`'s new step; the man page's ENVIRONMENT entry says the bootstrap. Two statements the diff leaves in place are now untrue in a corner: see F1 and F2. No diagram changes (none describes this flow), and no wiki module.

**Invariants and overlay rules.** None configured: `.invariants` is unset, and `overlay.sh qc invariants-extra` and `qc wiki-rules` exit 3.

**Independent review** (opus, `QC review:`, given the criteria and the diff only): no Critical and no Important findings; four Minor (F1-F4 below); its verdict in its words, "Ready to merge: Yes, with optional minor fixes". It reproduced the bootstrap under an unset `HOME`, an unwritable `~/.local/share/man`, an unknown command and 8 concurrent runs: every run kept its exit status and printed nothing new on stderr, and the concurrent runs left exactly one `codeo.1` and no temporary file. It set aside, with reasons: recreating a page a user deleted on purpose (the criterion asks for the page to be present; the docs say "when it is missing"), the template revision jumping from 1 to 3, the size of the embedded page, and projects that have not re-rendered `codeo.1`.

**Findings.**

- **F1 — non-blocking — `/codeo:plan`'s.** `codeo --version` and `-v` write the page when it is missing (the scratch run above), though `.devcontainer/README.md:116` says `codeo --version` (or `-v`) prints the version "without a call to any other program". The code does what the plan says (the plan's own call: the bootstrap runs for any command, `--version` included); the plan did not reconcile that with the promise. `t_version_flags_print_the_constant` does not catch it because its call log records only stubbed programs. Fix: skip `ensure_man_page` for `--version` and `-v`, or reword the sentence.
- **F2 — non-blocking — `/codeo:plan`'s.** An unknown command exits 2 but first writes the page (the scratch run above), while the help overview, the man page's DESCRIPTION and `.devcontainer/README.md:135,141` say a usage error "runs nothing". The promise is about running docker, sbx, git and the scripts, which nothing here does, so the harm is a small directory and a file; the documented words are looser than the behaviour. Fix: call `ensure_man_page` only after the command is recognised, or qualify the sentence.
- **F3 — non-blocking — implement's.** "Any command except `update`" (`docs/updating.md`, `docs/quickstart.md`, `.devcontainer/README.md:116,184`) is broader than the code: a bare `codeo` and `codeo update --help` exit before the call and write nothing (the scratch run above). Harmless; fix by rewording to "any command given" or moving the call.
- **F4 — non-blocking — implement's.** `ensure_man_page` has no trap for its temporary file: SIGINT or SIGTERM between `mktemp` and `mv` leaves a `.codeo.1.XXXXXX` dotfile in `~/.local/share/man/man1`, invisible to `man`. Cosmetic.

Parked minors from `implement.md` (`tools/man-embed.sh` `--check` makes a temp file beside the target and does not guard a page line that looks like a marker; the existing-page, update-skip and unwritable test cases cover less than they could; `tests/quickstart.test.sh` guards one exact phrase and its positive check skips `quickstart.md`) stay non-blocking and unchanged. No issue was filed by this pass.

Where it goes: forward. Both criteria are met on evidence from this pass, the build and the whole suite pass, and nothing blocks. F1-F3 are one small follow-up (decide where the call sits in `main`, and say so in four pages); the engineer can send the change back to `/codeo:plan` for it, or leave F1-F4 to `/codeo:triage`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-03 — qc round 1: build and full suite pass (310 s); both criteria met; independent review (opus) no blocking findings; four non-blocking (F1-F4); clear · cost: codeo 1.0.14 · 6m · opus-5-5 364k in + 3.5M cached / 16k out · sonnet-5-5 280k in + 2.1M cached / 4k out
