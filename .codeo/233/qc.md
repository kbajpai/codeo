# Issue #233 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/233 |
| Branch | `docs/233-make-codeo-command-s-help` |
| Updated | 2026-11-29 |

## Where this stands

Round 1, sent back. The build passes and ten of the eleven checks pass, but the full suite does not end `all cases passed`: `tests/pipefail-safe.test.sh`, which arrived on `main` with #220 after this branch was built, rejects six new test statements. The independent review also found three wrong documented facts (`codeo update`'s help and man page, the README's usage sentence, `codeo open`'s exit status). Next step: `/codeo:implement`.

## Questions

None.

## Notes

- The sync merged one commit from `origin/main` (#220, `04fc6f0`). `also changed on main:` `tests/codeo-command.test.sh`, `tests/install.test.sh`, `tests/sandbox.test.sh` — the three files this branch also edits. The merge was clean; the three test files pass on the merged tree (see round 1).
- `overlap.sh 233` printed nothing; `overlap.sh --outside 233` printed nothing (every changed path is inside the footprint).

## Outcome

### Round 1 — 2026-11-29

Graded base: 04fc6f0a7d75dd1fe1e40e14d32925c63eaeab4b
Behind: merged 1 commit(s) from origin/main before grading

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true` (the paths it lists — `README.md`, `install.sh`, `changelog.d/233.md`, the `templates/containers/` copies and the dossiers — are unclassified, so the `shell` suite is needed, as are the `scripts/**`, `tests/**`, `docs/**`, `.devcontainer/**` and `.sbx/**` paths the diff touches). No `deploy=` line and no `.environment.resource`: no shared environment, nothing about one applies.

**Build.** The `shell` suite's build is `true`: exit 0.

**Suites.** `bash tests/run.sh` (the `shell` suite's `test`), run whole on the merged tree: exit 1, `failed: pipefail-safe.test.sh`, every other file passed. The six lines it prints:

```
FAIL pipefail-safe codeo-help.test.sh:250 … grep -E '^  CODEO_SBX_IMAGE' <<<"$h_out" | grep -q …
FAIL pipefail-safe codeo-help.test.sh:258 … page_section … | grep -q '^  1' …
FAIL pipefail-safe manpage.test.sh:85 … section "$page" OPTIONS | grep -qF -- "$f" …
FAIL pipefail-safe manpage.test.sh:92 … section "$page" ENVIRONMENT | grep -qF "$v" …
FAIL pipefail-safe manpage.test.sh:120 … ! section "$f" "SEE ALSO" | grep -q quickstart …
FAIL pipefail-safe quickstart.test.sh:132 … tail -n +"$h" "$readme" | grep -qxF '```mermaid' …
```

Run one by one, each ended `all cases passed`: `codeo-help`, `script-help`, `manpage`, `quickstart`, `codeo-command`, `install`, `sandbox`, `cmd-mode`, `readme`, `containers`, `host`, `track`. `bash tests/pipefail-safe.test.sh` printed the `quickstart.test.sh:132` line and failed. `bash scripts/containers.sh --check` exit 0, every line `containers: ok`.

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `codeo --help`, `<command> --help`, `help <command>` print help to stdout, exit 0, every listed command | `tests/codeo-help.test.sh` `case_every_command_three_ways` (passes); by hand, all 11 commands in both forms: exit 0, empty stderr | met |
| 2 | That help has the seven sections | `case_every_command_three_ways`, `case_overview_forms_agree`; by hand, seven headings in each of the 22 outputs | met |
| 3 | `codeo-container.sh`, `codeo-sandbox.sh`, `install.sh` take `-h`/`--help`, exit 0 | `tests/script-help.test.sh` `case_help_forms` (passes); by hand, six invocations: exit 0, seven sections, empty stderr | met |
| 4 | Unknown command or flag exits 2, short usage on stderr, nothing on stdout | `case_usage_is_short`, `case_usage_errors`; by hand `codeo frob`, `codeo issue --bogus`, `codeo rm 5 6`: exit 2, empty stdout, two-line stderr | met |
| 5 | `man codeo` shows the page after the install line, and `codeo update` refreshes it | install and refresh: `t_update_installs_the_man_page` and the note cases in `tests/codeo-command.test.sh` (pass); structure and drift: `tests/manpage.test.sh` (passes); the render itself: `case_renders_when_a_renderer_exists` printed `skip: no man renderer` | not yet checkable — no man renderer in this container, so `man codeo` was never rendered (the plan's Task 17 is the engineer's host); what `codeo update` does is pinned, but its help and the page describe it wrongly (F2) |
| 6 | `docs/quickstart.md` exists, is linked from the README, each command in it is accepted | `tests/quickstart.test.sh` `case_every_codeo_command_is_accepted`, `case_links_resolve` (pass); `README.md` has `](docs/quickstart.md)` twice | met |
| 7 | `bash tests/run.sh` ends `all cases passed`, with help, exit codes and man page pinned | `bash tests/run.sh` exit 1 (F1); the pins themselves exist and pass | not met |

**Documentation check.** The pages the plan named were all changed (`docs/quickstart.md` new; `README.md`, `.devcontainer/README.md`, `.sbx/README.md`, `docs/container-templates.md`, `docs/home-checkout.md`, `docs/release-checklist.md`, `changelog.d/233.md`). No added line carries an issue number, "now", "no longer" or "previously" (grepped on the added lines). Three statements are untrue of the code: F2, F4, F5. The README's `codeo update` text and the install lines agree with each other. No wiki module; no diagram rules overlay (exit 3), so the page conventions are the existing pages'; the two Mermaid blocks were read, not rendered.

**Independent review** (`QC review:`, model `opus`, given the acceptance criteria and the diff only): "Ready to merge? With fixes" — no Critical issue; two Important (the six `pipefail-safe` statements, which it ran and confirmed; `codeo update`'s help and man page), seven Minor. It confirmed every command's `--help` in both forms, the usage errors, that valid invocations behave as before, the `codeo update` man page step's fail-soft design, and that the tests do not touch the real `$HOME` or the network.

**Findings**

- **F1 — blocking — `/codeo:implement`'s.** The suite fails: `tests/pipefail-safe.test.sh` (from #220, merged to `main` as `04fc6f0` after this branch was built; the sync brought it in) bans `producer | grep -q` in test files, and six statements this branch added do it (listed above). Root cause: those statements were written before the lint existed; under `set -euo pipefail` `grep -q` can exit at the first match and the producer is killed by SIGPIPE. `manpage.test.sh:120` is the worst: with `!`, a SIGPIPE turns the failure it guards (SEE ALSO naming the quickstart) into a pass. Fix: `grep -q … <(producer)` or a here-string, then `bash tests/run.sh` must end `all cases passed`.
- **F2 — blocking — `/codeo:implement`'s.** `codeo update`'s help and man page describe the command wrongly. `bash .devcontainer/codeo update --help`: EXIT STATUS 1 reads "a failed download or install; nothing changed, and the message names the state", which is untrue of a failure part-way through the moves (the code's own messages say "… is new, … still old"); DESCRIPTION says "Download codeo and its four scripts … codeo last" and never mentions the man page, the behaviour this change adds. The `codeo update` entry in `.devcontainer/codeo.1` (lines 76-78) has the same omission. Fix: exit 1 = "a failed download or check (nothing changed), or a failed install, named part-way"; add the man page and that its failure is only a note; the same in the man page and both template copies.
- **F3 — blocking — `/codeo:implement`'s.** `.devcontainer/README.md` line 141 says of every tool that "the usage is the one SYNOPSIS line of the command being run". That holds for `codeo` and `codeo-track.sh`; `codeo-container.sh` prints its three synopsis lines, `codeo-sandbox.sh` one combined line, `install.sh` its `install: usage:` line. The same section's flowchart sends `help | -h | --help` to "exit 0", but `codeo --help rm` exits 2 (verified). Fix: narrow the sentence to `codeo`, and make the flowchart node say the form that exits 0 is the first word alone.
- **F4 — blocking — `/codeo:implement`'s.** `codeo open --help` EXIT STATUS lists only 0, 1, 2 (verified); `cmd_open` ends in `run_script codeo-sandbox.sh open`, which `exec`s, so the status is the script's, as the README table says and as the `home`, `issue` and `shell` pages say. Fix: add "otherwise the status of the script that ran".
- **F5 — non-blocking.** `codeo update --help` ENVIRONMENT omits `HOME`, which fixes where the man page goes (`man_dir=${HOME:-}/.local/share/man/man1`). `case_every_variable_is_in_some_page` checks only `CODEO_*`.
- **F6 — non-blocking.** `downloading codeo.1` and `downloaded codeo.1` print together after the download succeeded, and still when the install later fails; `.devcontainer/README.md` says they appear "when the man page is updated". The part-way message for a failed final `mv` does not say the man page is already new.
- **F7 — non-blocking.** "so `man codeo` works" is unconditional in the READMEs; it holds where `man` derives its path from `PATH`. The quick start has the `MANPATH` fallback; the READMEs could point to it.
- **F8 — non-blocking.** No test installs the page into a scratch `HOME` and runs `man codeo` (no renderer here), so criterion 5's render rests on text checks and the plan's Task 17.
- **F9 — non-blocking.** The man page `mv` can cross filesystems (copy then unlink); a torn page is harmless.
- Deferred minors already ruled on in `implement.md` (R6, R7) are not re-raised.

No `/codeo:issue` was filed for this pass.

**Routing.** F1 is the lint arriving after the tests were written; F2-F4 are documented facts the code does not bear out. Each is the code and its tests not matching what the plan asks (`bash tests/run.sh` clean, help that says what the commands do), so each is `/codeo:implement`'s. None is a plan error. F5-F9 are recorded and may ride along; on their own they do not send the change back.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-11-29 — round 1: build and suites run, 7 criteria checked, independent review, 4 blocking findings, back to implement · cost: 8m · opus-5-5 584k in + 7.2M cached / 28k out · sonnet-5-5 427k in + 28k cached / 1k out
