# Issue #233 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/233 |
| Branch | `docs/233-make-codeo-command-s-help` |
| Updated | 2026-11-29 |

## Where this stands

Round 3, clear. The build passes, `bash tests/run.sh` ends `all cases passed`, criteria 1-7 are met (the rendered man page is not checkable here) and the independent review found no Critical or Important issue. Next step: `/codeo:close`.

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

### Round 2 — 2026-11-29

Graded base: 04fc6f0a7d75dd1fe1e40e14d32925c63eaeab4b

The branch already contained `origin/main` (`sync-main.sh`: "the branch already contains origin/main"), so no `Behind:` line. `overlap.sh 233` printed nothing and `overlap.sh --outside 233` printed nothing. Graded at `8cf37eb`. No `qc/invariants-extra` or `qc/wiki-rules` overlay exists (exit 3 each), and no invariants file or environment is configured.

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true` (same unclassified paths as round 1).

**Build.** The `shell` suite's build is `true`: exit 0.

**Suites.** `bash tests/run.sh`, run whole on the graded tree: ends `all cases passed`, exit 0, no `FAIL` line. `bash scripts/containers.sh --check`: `ok` for all 14 managed files, `.devcontainer/codeo.1` included. `bash tests/pipefail-safe.test.sh`: `all cases passed`.

**Round 1's blocking findings, recapped**

- F1 (blocking in round 1) — fixed by `4ecfada`; the lint passes and the full suite ends `all cases passed`.
- F2 (blocking in round 1) — fixed by `6d11369`; `codeo update --help` and the `codeo.1` entry now cover the man page and say what a failed install names.
- F3 (blocking in round 1) — fixed by `76885c2`; the README usage sentence and the flowchart match the tools (`codeo --help rm` exits 2, verified).
- F4 (blocking in round 1) — fixed by `df2048b`; `codeo open --help` EXIT STATUS adds "otherwise the status of the script that ran".
- F5 (`25f9cdb`), F6 (`c661c20`) and F7 (`10b98c5`) are fixed. F8 (no `man` renderer here) and F9 (the man page `mv` can cross filesystems) stand as non-blocking.

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `codeo --help`, `<command> --help`, `help <command>` print help to stdout, exit 0, every listed command | `tests/codeo-help.test.sh` `case_every_command_three_ways` (passes); by hand, 24 invocations (the overview and the 11 commands, `--help` and `help` forms) with `CODEO_HOME=/nonexistent`: exit 0, empty stderr, the seven headings in order | met |
| 2 | That help has the seven sections | same cases; the same 24 outputs | met |
| 3 | `codeo-container.sh`, `codeo-sandbox.sh`, `install.sh` take `-h`/`--help`, exit 0 | `tests/script-help.test.sh` `case_help_forms` (passes); by hand, all five scripts and `install.sh`, both flags: exit 0, seven sections, empty stderr | met |
| 4 | Unknown command or flag exits 2, short usage on stderr, nothing on stdout | `case_usage_is_short`, `case_usage_errors`; by hand `codeo frob`, `--frob`, `rm --frob`, `list -x`, and `--frob` on the three scripts: exit 2, empty stdout, usage plus a `Try '<tool> --help'` line | met |
| 5 | `man codeo` shows the page after the documented install line, and `codeo update` refreshes it | structure and drift: `tests/manpage.test.sh` (passes); update: `tests/codeo-command.test.sh` (passes); no renderer here (`man` is the minimized-system stub, so `man codeo` and `man -l` print only its notice). Two defects in the documented path: F10 and F11 | not met |
| 6 | `docs/quickstart.md` exists, is linked from the README, each command in it is accepted | `tests/quickstart.test.sh` `case_every_codeo_command_is_accepted`, `case_links_resolve` (pass); `README.md` links it twice | met |
| 7 | `bash tests/run.sh` ends `all cases passed`, with help, exit codes and man page pinned | `bash tests/run.sh` exit 0, `all cases passed` | met |

**Documentation check.** Every page the plan named is changed, and the behaviour text matches the code on the checks made (the usage sentences, the flowchart, the update progress lines, the exit-status lists). No added doc line uses "now", "no longer" or an issue number outside the plan and the changelog fragment. Two doc statements are untrue (F10's install line, F11's *Updating*); the Mermaid diagram was not rendered here (no renderer), and its edges were checked against the tool's behaviour by hand.

**Independent review** (`QC review:`, model `opus`, given the acceptance criteria and the diff only): "Ready to merge? With fixes" — no Critical issue, two Important (F10, F11), ten Minor. It ran about 27 argument forms on `codeo` and the host scripts and found the dispatch, the usage errors and the template equality correct.

**Findings**

- **F10 — blocking — `/codeo:implement`'s.** The documented install line is `mkdir … && curl … -o ~/.local/bin/codeo … && curl … -o ~/.local/share/man/man1/codeo.1 … && chmod +x ~/.local/bin/codeo` (`README.md:305`, `.devcontainer/README.md:107` and `:321`, `docs/quickstart.md:75`). `curl -f` exits non-zero on a 404, so when the page cannot be fetched `chmod +x` never runs and `~/.local/bin/codeo` is left without the execute bit. That is the case `docs/container-templates.md` names (an adopting project whose base branch has no `codeo.1` yet), and it is also codeo's own `main` until this merges. `codeo update` treats a missing page as a note, so the install line fails where the tool does not. The plan's Task 9 gives the line in this order; the fix is a different order (`chmod +x` before the page `curl`, or the page `curl` ending `|| :`), which the implementer records as a deviation. Cause is in the line's order, not in any test: no test runs the line.
- **F11 — blocking — `/codeo:implement`'s.** `README.md` *Updating* (line 666) and the quick start say `codeo update` downloads the page and prints `updated codeo, its four scripts and its man page`. On an existing install the first `codeo update` is run by the old `codeo`, which downloads five files and no page, so `man codeo` exists only after a second run. Only `changelog.d/233.md` says so. State it in `README.md` *Updating* and in the `codeo update` paragraph of `.devcontainer/README.md` (and the quick start's update line if it makes the same claim).
- **F12 — non-blocking.** The reviewer's minors, recorded and not re-litigated: (1) `.devcontainer/README.md:114` and `:184` say the man page is "the same text" as the help, though `codeo.1` is a separately written summary with COMMANDS, FILES and SEE ALSO; (2) the `codeo.1` progress lines print after the page is installed, and `README.md:666` reads as if at download time; (3) `docs/quickstart.md:161` says an sbx sandbox runs "the same flow without Docker", though `codeo home` is a Docker container; (4) `docs/quickstart.md:118-121` says "your project" and clones codeo's own repository; (5) the `MANPATH` export in the quick start is shown as a one-off while the `PATH` line above it is put in the profile; (6) `codeo rm 42 --frob` prints `rm`'s usage but a `Try 'codeo --help'` line, and `codeo help frob` prints the generic usage; (7) the overview EXIT STATUS leaves out "otherwise the script's status", and `codeo go --help` lists the keychain refusal's exit 1 only as `codeo: go: <step>: …`; (8) one stray indent at `.devcontainer/codeo:325` (the "otherwise the status of the script that ran" line, 5 spaces, which reads as a continuation of the line for 2: seen); (9) `.devcontainer/README.md:139` says `codeo-track.sh` prints a `kinds:` line for every subcommand; (10) `install.sh`'s help says "Every output line starts with `install: `", which its own help lines do not.
- F8 and F9 from round 1 stand, non-blocking.

No `/codeo:issue` was filed for this pass.

**Routing.** F10 and F11 are the documented install and update path not matching what the commands do; the code and its tests are otherwise as the plan says. Both are `/codeo:implement`'s: the fix for F10 is the order of one line, which the plan's text did not forbid.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-11-29

Graded base: 04fc6f0a7d75dd1fe1e40e14d32925c63eaeab4b

The branch already contained `origin/main` (`sync-main.sh`: "the branch already contains origin/main"), so no `Behind:` line. `overlap.sh 233` and `overlap.sh --outside 233` printed nothing. Graded at `2ade417`. No invariants file, no overlay rules and no environment are configured.

**Scope.** `scope.sh origin/main HEAD`: `suite.shell=true`.

**Build.** The `shell` suite's build is `true`: exit 0.

**Suites.** `bash tests/run.sh`, run whole on the graded tree: ends `all cases passed`, exit 0, no `FAIL` line. `bash scripts/containers.sh --check`: every line `ok`. `bash tests/pipefail-safe.test.sh`: `all cases passed`.

**Round 2's blocking findings, recapped**

- F10 (blocking in round 2) — fixed by `17572af`. Run by hand in a temporary `HOME` with `curl` failing for `codeo.1`, `docs/quickstart.md` line 75 exits 22 and leaves `codeo` `-rwxr-xr-x`; the same line is in `README.md:305` and `.devcontainer/README.md:107` and `:321`, and `tests/readme.test.sh` and `tests/quickstart.test.sh` pin the order.
- F11 (blocking in round 2) — fixed by `9d38ee1`; `README.md` *Updating*, `.devcontainer/README.md` and `docs/quickstart.md` say an installed `codeo` that predates the man page needs a second `codeo update`.
- F12's minors (1), (3), (4), (5), (8), (9), (10) are fixed by `cdc6424`; F8 and F9 from round 1 and F12 (2), (6), (7) stand as non-blocking.

**Acceptance criteria**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `codeo --help`, `<command> --help`, `help <command>` print help to stdout, exit 0, every listed command | `tests/codeo-help.test.sh` `case_every_command_three_ways` (passes); by hand, 24 invocations with `CODEO_HOME=/nonexistent`: exit 0, empty stderr, the seven headings in order | met |
| 2 | That help has the seven sections | same cases; the same 24 outputs | met |
| 3 | `codeo-container.sh`, `codeo-sandbox.sh`, `install.sh` take `-h`/`--help`, exit 0 | `tests/script-help.test.sh` `case_help_forms` (passes); by hand, the three scripts, both flags: exit 0, seven sections, empty stderr | met |
| 4 | Unknown command or flag exits 2, short usage on stderr, nothing on stdout | `case_usage_is_short`, `case_usage_errors`; by hand `codeo frob`, `--frob`, `rm --frob`, `issue --bogus` and `--frob` on the three scripts: exit 2, empty stdout, usage and a `Try '<tool> --help'` line | met |
| 5 | `man codeo` shows the page after the documented install line, and `codeo update` refreshes it | install line: run by hand as above; page structure and drift: `tests/manpage.test.sh`; install and refresh: `tests/codeo-command.test.sh` (all pass). The rendered page and the `man` lookup are not run here: `man` is the minimized-system stub and no `groff`, `nroff` or `mandoc` exists, so Task 17 (`man .devcontainer/codeo.1` on the engineer's host) and the post-release `man codeo` check stand | met — rendering is not checkable here |
| 6 | `docs/quickstart.md` exists, is linked from the README, each command in it is accepted | `tests/quickstart.test.sh` `case_every_codeo_command_is_accepted`, `case_links_resolve` (pass); `README.md` links it | met |
| 7 | `bash tests/run.sh` ends `all cases passed`, with help, exit codes and man page pinned | `bash tests/run.sh` exit 0, `all cases passed` | met |

**Documentation check.** Every page the plan named is changed. The behaviour text matches the code on the checks made (usage lines, flowchart edges, update progress lines and failure messages, exit-status lists, the install line). The one untrue statement found is F13 below. The `/codeo:issue` section of `README.md`, which #198 also edits, is untouched by this branch. The Mermaid diagram was not rendered (no renderer here); its edges were checked against the tool by hand.

**Independent review** (`QC review:`, model `opus`, given the acceptance criteria and the diff only): "Ready to merge? Yes" — no Critical or Important issue; five Minor. It ran about 30 argument forms on `codeo` and all five scripts under `env -i`, and confirmed the template equality, the bash 3.2 syntax and the man page's best-effort path.

**Findings**

- **F13 — non-blocking — `/codeo:implement`'s.** `.devcontainer/README.md:170` says `codeo --help` lists every `CODEO_*` variable of the table above it under ENVIRONMENT and each command's help lists the ones it reads, but `CODEO_CODE` is in neither the overview's ENVIRONMENT (0 matches in `codeo --help`) nor `codeo open --help`'s ENVIRONMENT (it appears only in that page's DESCRIPTION); the man page lists it. Add it to both, or reword the sentence.
- **F14 — non-blocking.** The reviewer's other minors: `.devcontainer/README.md:139` says "nothing else runs and nothing is checked first" while `codeo -h extra` exits 2 (verified) and `install.sh -h x` prints help and exits 0 (verified); `codeo help rm --help` and `codeo help -- rm` exit 2; the `codeo.1` progress lines print after the page is installed (documented); `codeo open --help` EXIT STATUS leaves out two exit-1 causes (`detect_kind` and `ensure_home` failures).
- F8, F9 and F12 (2), (6), (7) from earlier rounds stand, non-blocking.

No blocking finding. No `/codeo:issue` was filed for this pass; F8, F9, F13 and F14 are for `/codeo:triage` to collect.

**Routing.** The help, the exit codes, the man page, the quick start and the install and update path meet the seven criteria, and the full suite is green. The open items are wording that does not change what a reader runs.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-11-29 — round 1: build and suites run, 7 criteria checked, independent review, 4 blocking findings, back to implement · cost: 8m · opus-5-5 584k in + 7.2M cached / 28k out · sonnet-5-5 427k in + 28k cached / 1k out
- 2026-11-29 — round 2: build and suites run, 7 criteria checked, independent review, 2 blocking findings, back to implement · cost: 6m · opus-5-5 289k in + 5.5M cached / 28k out · sonnet-5-5 142k in + 517k cached / 2k out
- 2026-11-29 — round 3: build and suites run, 7 criteria checked, independent review, no blocking finding, clear · cost: 5m · opus-5-5 346k in + 4.6M cached / 23k out · sonnet-5-5 27k in + 873k cached / 808 out
