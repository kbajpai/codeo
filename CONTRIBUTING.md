# Contributing

## Dev container

The home container and the per-issue containers, how to open each and the folder names Docker accepts: [`.devcontainer/README.md`](.devcontainer/README.md).

## Editing a container template

The managed container files under `templates/containers/` and `.devcontainer/scripts/` carry a revision stamp and are listed in `templates/containers.manifest`. After editing one, run `bash tools/man-embed.sh` and then `bash scripts/containers.sh --stamp` to give it its next revision and rewrite the manifest, then `bash scripts/containers.sh --force` to refresh this repository's own copies. The suite fails otherwise: `tests/template-manifest.test.sh` fails a template changed without a new revision, and the own-files case in `tests/containers.test.sh` fails a copy that differs from its template. CI runs `scripts/containers.sh --check` before the suite. The template `codeo` carries a copy of the man page, so editing `codeo.1` means running `bash tools/man-embed.sh`; `tests/man-embed.test.sh` fails otherwise.

## Committed code stays plain bash

codeo's own scripts, hooks and tests (everything under `scripts/`, `lib/`, `hooks/`, `tools/`, `tests/`, `templates/`, `.devcontainer/` and `.sbx/`, and `install.sh`) are plain bash and do not require Python, because a project that adopts codeo may not have it. The example projects under `examples/` are outside this rule: each is written in the languages of the stack it shows. This repository's dev container has `python3` as a tool for a session, such as for a bulk edit: a session may use it, but no committed file may require it.

## Hosted sessions

This repository's `.claude/settings.json` runs `.claude/hooks/session-start.sh` at `SessionStart`. It runs only in a hosted session (`CLAUDE_CODE_REMOTE=true`) and only when a session starts, resumes or forks, not on `clear` or `compact`.

The hook runs `install.sh` (the latest release, at user scope) unless `codeo@codeo` and a `superpowers` plugin from any marketplace are both installed and enabled at user scope. A disabled one is enabled by `install.sh`.

A failed install does not stop the session (the command ends `|| true`) and is bounded at 300 seconds.

If the `/codeo:*` commands are not listed after the hook ran, start a new session; [Installing](docs/installing.md) says sessions that are already open need a restart to load the plugins.

`tests/session-start-hook.test.sh` covers the skip rule.

## Tests

```bash
bash tests/run.sh [pattern...]   # runs tests/*.test.sh whose name contains any pattern
```

Several patterns select the union of their files, and a file runs once however many patterns match it. A pattern that matches no file makes the run exit 1 and names it. A pattern that starts with `^` matches only the start of the file name (`^inflight` leaves out `gnu-free-inflight.test.sh`). With `CODEO_TEST_TIMES=1` the run prints, before the success line, `run.sh: slowest files:` (up to ten lines, `<secs>s <name>`) and a line giving the file count, the worker count and the total seconds. Each test file is bounded by `CODEO_TEST_TIMEOUT` seconds (default `600`, unset before each test file runs); a file that exceeds the limit is terminated, logged with a timeout message, and fails the run. Both `tests/run.sh` and `tests/git-env.sh` export `GIT_SSH_COMMAND=false` and `GIT_TERMINAL_PROMPT=0` alongside `GIT_CONFIG_GLOBAL=/dev/null` and `GIT_CONFIG_NOSYSTEM=1` so SSH that `git` starts never contacts a real host unless a test explicitly overrides `GIT_SSH_COMMAND` or clears the environment (`env -i`), which drops the export. The guard does not cover a direct `ssh` call.

`bash tests/run.sh --shard <k>/<N> [pattern...]` runs the k-th of N balanced shards of the matching files (CI runs six), and `bash tests/run.sh --list [pattern...]` prints the files that would run, in dispatch order, without running them.

Files are dispatched largest first by weight: the seconds `tests/weights.tsv` lists for a file, or else its size in bytes divided by 1000. A stale or missing entry is harmless, and a new test that takes a long time belongs in the table. `tests/gnu-free-<suite>.test.sh` are the BSD-stub runs of the six suites `tests/gnu-free.test.sh` names, one file each.

Tests run under `set -euo pipefail`, so a producer piped into `grep -q` dies of SIGPIPE when the match comes early, and the pipeline fails on a loaded machine. A test writes `grep -q X <(producer)` or `grep -q X <<<"$v"`, and `tests/pipefail-safe.test.sh` fails a test statement whose pipeline ends in `grep -q`, `--quiet` or `--silent`, in `awk '… exit …'` or in `sed '…q'`. The same hazard holds for `producer | awk '… exit …'` and `producer | sed '…q'`, because the reader leaves while the producer is still writing; write the reader over a here-string or a file (`awk '…' <<<"$v"`), or let it read to the end (`awk '$1=="x" && !f { print; f = 1 }'`). The test also reads a pipe inside a double-quoted `"$(…)"`; backtick substitutions are not read. `| head` and `grep -m` are not scanned, and are safe only while the producer's output fits one pipe write (4 kB) or the statement ends in `|| true`. A test that bounds elapsed time uses a bound well above its idle time and well below the stall it catches, so load cannot trip it.

A test that feeds a hook which may exit without reading its input (the no-`jq` path, `CODEO_HOME_EDITS=allow`) passes the JSON as a here-string, `( … bash "$hook") <<<"$json"`, never `producer | ( … )`, because the producer is killed by SIGPIPE when the hook exits first and `pipefail` reports 141.

A test that checks a run left no process behind counts the processes that run started, never the machine's: `tests/run.sh` runs files in parallel, so another file's `sleep` is always in the process table. The test writes the stub from `tests/fixtures/sleep-ledger.sh` with `sleep_ledger_install <bin-dir> <ledger>`, puts that directory on the `PATH` of the script under test ahead of the system programs, and reads the ledger with `sleep_ledger_left`; `tests/home-launch.test.sh` is the example.

A case that must not see a host `agy` (or another program) builds its `PATH` with `tests/fixtures/path-without.sh`, which hides the named programs from the host's real directories without writing a system path into the test; no test calls a real `agy`. It is the form for a program the caller's own `PATH` supplies.

`tests/sandbox.test.sh` sets its own `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_NOSYSTEM` and `XDG_CONFIG_HOME`, so the machine's git configuration cannot change a result. A new test that runs real `git` against a scratch repository sets the same three variables.

No test writes a system directory (`/usr/bin`, `/bin`, `/usr/sbin`, `/sbin`, `/usr/local/bin` or `/opt/homebrew/bin`) into a `PATH`, alone or as one element, and `tests/system-path.test.sh` fails a line of `tests/*.sh` or `tests/fixtures/*.sh` that does (the guard skips the fixture `tests/fixtures/system-mirror.sh`, which builds the mirror from the system directories, and itself). It reads one line at a time, so a directory held in a variable on another line (`sys=/usr/bin:/bin`, then `PATH="$s:$sys"`) is outside the scan. A case that needs the system's tools builds `PATH="$stubs:$mirror"` from `system_mirror` in `tests/fixtures/system-mirror.sh`, a directory of links to everything in `/usr/bin` and `/bin` except the `system_hidden` names (`sbx`, `sbx.exe`, `git.exe`, `code`, `docker`, `xcode-select`, `ssh.exe` and `cmd.exe`), so a program installed on the machine cannot change a result. A test that needs another program to be absent appends its name to `system_hidden` before it builds its mirror (for a single case, it builds its own mirror with the name appended).

The isolation covers the system, global and XDG configuration: with the three variables set, git reads neither `~/.gitconfig` nor `~/.config/git/ignore`, whatever `HOME` is. `tests/live.test.sh` and `tests/sync-main.test.sh` additionally point `HOME` at a scratch directory; `tests/devcontainer.test.sh` leaves `HOME` as it is.

The host command's tests are six files, `tests/codeo-command.test.sh` (core), `tests/codeo-command-rm.test.sh`, `tests/codeo-command-check.test.sh`, `tests/codeo-command-go-done-serve.test.sh`, `tests/codeo-command-update.test.sh` and `tests/codeo-command-update-2.test.sh`, which share `tests/fixtures/codeo-command-lib.sh` (not a `*.test.sh`, so `tests/run.sh` does not run it); `bash tests/run.sh codeo-command` runs all six and the guard `tests/codeo-command-cases.test.sh`. A new case goes in the file of its command and in that file's `cases=( … )` array, and the guard fails a `t_*` case that is defined but listed in no array, listed twice, or listed in two files. A helper that two files use goes in the library. The library builds a shared directory of tool links once, from the system-tool mirror, and each case's `cm_setup` copies it with `cp -a` into its own `sys/`, so a case may remove a tool from its own copy, and a second setup under the same name starts from a whole copy again.

The wiki tests are two files, `tests/wiki.test.sh` and `tests/wiki-fingerprint.test.sh` (the `fingerprint_*` cases), sharing `tests/fixtures/wiki-lib.sh`; `bash tests/run.sh wiki` runs both and `tests/review-wiki.test.sh`. The tests of `/codeo:docs` are `tests/docs-skill.test.sh` and `tests/docs-branch.test.sh`; `bash tests/run.sh docs-` runs both. Both wiki files and `tests/release.test.sh` copy a template repository, built once per file, instead of running `git init`, commit and push per case, except the two release cases that seed a hook, which still build their repository from scratch; a case never writes to the template.

The `doctor` tests are three files, `tests/doctor.test.sh`, `tests/doctor-2.test.sh` and `tests/doctor-3.test.sh`, that source one helper library, `tests/fixtures/doctor-lib.sh`, and the `intake-lease` tests are two, `tests/intake-lease.test.sh` and `tests/intake-lease-steal.test.sh`, that source `tests/fixtures/intake-lease-lib.sh` (#421), so no file of either takes more than about 90 s alone. A new `doctor` case goes in the part its name fits and in that part's `cases=( … )` array, and `tests/doctor-cases.test.sh` fails a function that is in neither `cases=( … )` nor `helpers=( … )` of its part, or that two parts list; a new `intake-lease` case goes in the part of its section, and `tests/intake-lease-cases.test.sh` fails a `case_desc=` text in two parts or a library function a part redefines. A helper two parts use belongs in the library, which defines functions and variables and runs no case. Each `intake-lease` part has its own `tests/gnu-free-<part>.test.sh`, and `tests/gnu-free.test.sh` scans the library for GNU forms too, so the lines moved out of the test files stay checked.

A change to a test's timing is checked under load: `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh <pattern>` for each touched test file, 20 times, and one full-suite run the same way. Each run ends `all cases passed`.

## Shellcheck and the macOS job

```bash
bash tools/shellcheck.sh [--list | --pin | <file>...]
```

`bash tools/shellcheck.sh` runs `shellcheck --severity=warning` over every tracked shell file under `scripts/`, `lib/`, `hooks/`, `tools/`, `install.sh`, `.devcontainer/`, `.sbx/` and `templates/containers/`: a file whose name ends `.sh`, or whose first line is a bash or sh shebang (so the extensionless `codeo` in `.devcontainer/` is in). A new shell file in one of those places is picked up with no list to edit. `tests/`, `examples/`, `.claude/hooks/` and files that are not shell (`hooks/hooks.json`, `lib/clock.jq`) are out. `--list` prints the scope, one path per line; `--pin` prints the pinned version; with files named, it checks exactly those. It exits 0 clean, 1 on a finding (printed as `file:line:col`) and 2 on a usage error or when `shellcheck` is not installed (`shellcheck`'s own non-zero exit codes, 1 to 4, pass through unchanged).

Severity `warning` means errors and warnings fail and `info` and `style` do not. `.shellcheckrc` sets `external-sources=true`, so no `-x` flag is needed, and disables SC1007 once: the empty assignments `local a= b=` and `CDPATH= cd` are deliberate, not a missing value. Any other warning is fixed, or, where the code is right and the tool is wrong, silenced on the line above it with `# shellcheck disable=SCnnnn # reason`, the reason always given.

The version is pinned to 0.11.0, so a newer release cannot fail a pull request on a check nobody changed. `tests/shellcheck.test.sh` runs the gate only when the installed `shellcheck` reports exactly 0.11.0; otherwise it prints a skip note and passes. The local gate's `shellcheck` suite runs `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` inside the dev container image: it checks that the container's `shellcheck` matches `tools/shellcheck.sh --pin` (failing with a message naming both versions if an image rebuild ever changes it) before linting. The `shellcheck` job in `.github/workflows/ci.yml` never skips: it installs the pinned release tarball, checks it against its SHA-256 and runs `bash tools/shellcheck.sh`. It is part of the required `tests` check, which fails unless it succeeds, so there is no separate required check to configure.

The `macos` job runs `bash tests/mac-check.sh` under Homebrew bash (4.3 or later, the version the repository requires): a `/bin/bash -n` syntax check of six host scripts under `.devcontainer/` with the system bash, which is 3.2 on a Mac, then one parallel call, `CODEO_TEST_TIMES=1 bash tests/run.sh "${patterns[@]}"`, over the `patterns` array in the file, and it prints `mac-check: suites ok` or `mac-check: suites FAILED` with the suite seconds. The patterns include `^codeo-command`, the suites of the `codeo` command (`.devcontainer/codeo`); they need `flock`, which macOS does not ship (`brew install flock`; the job installs it when it is missing), and `jq`. The job's wall time was measured at 341 s to 679 s over three runs, depending on the runner's CPU count (341 s with 5 workers, suites 324 s; 662 s and 679 s with 3 workers, suites 632 s and 653 s, 1847 s and 1909 s of total file time; all measured before the `codeo-command` suites joined the patterns), against a 30-minute timeout; the bar the project uses is at most 900 s, and runner speed varies about twofold between runs. The `tests/gnu-free-<suite>.test.sh` wrappers are left out of the list on purpose: they rerun each suite under Linux-side BSD stubs, which the real BSD tools on a Mac make redundant, and they still run in the Linux CI shards; only the static scan `tests/gnu-free.test.sh` stays. A case that is taken out of the list keeps its reason in a comment beside its entry. The runner image carries tools a stock Mac lacks (its `sha256sum` runs), so a green job does not by itself prove stock macOS: `tests/gnu-free.test.sh` also scans the macOS test suites (`cmd-mode`, `codeo-command`, `codeo-command-cases`, `codeo-command-check`, `codeo-command-go-done-serve`, `codeo-command-rm`, `codeo-command-update`, `codeo-command-update-2`, `serve`, `serve-portable`, `host`, `install`, `intake`, `portable-time`) and the harness the `codeo-command` suites source, `tests/fixtures/codeo-command-lib.sh`, for `sed -i`, `date -d`, bare `sha256sum`, `stat -c`, `find -printf` and `script -c`. In place of those forms, `cmd-mode.test.sh`, `serve.test.sh` and the `codeo-command` suites use the helpers in `tests/portable-helpers.sh`, such as `edit_in_place`, `sha256_of`, `mode_of` and `make_pty_run`. The job is visible on pull requests and on `main` but is not required and `tests` does not wait for it. A suite that fails there for a reason outside the change is removed from `mac-check.sh` and filed as an issue of its own; a failure the change caused is fixed in the change.

## The local merge queue here

This repository sets `gate.mode` to `"local"` with a Mac worker (`gate.macMode` `"required"`) and `gate.prReview` `"off"`, so the gate sends no pull request to Google and a Mac failure stops the merge: the gate reports it on the pull request and takes the label off, and a Mac that gives no verdict (unreachable, or an ssh failure) stops the run with exit 4 and keeps the label. On `kbajpai/codeo`, the GitHub Actions workflows (`ci`, `qc-verdict`) are disabled, `main-checks` is disabled and `default branch` requires 1 approval and code-owner review, which the admin role bypasses in `pull_request` mode, so local `codeo gate` (polled under a `systemd` user timer on the Linux gatekeeper) is the active merge gate: it runs `qc-verdict`, `containers`, `shellcheck`, the full test suite, and the required Mac check, posts the [`codeo/gate` status](docs/gate.md#the-codeogate-status-and-ruleset) that the `codeo-gate` ruleset requires, and squash-merges. Under `local`, `/codeo:doctor` runs all seven ruleset rows (`ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches`, `ruleset-tags` and `ruleset-claims`), with `ruleset` checking `codeo/gate` (and optional `gate.appId`), while `bash tools/rulesets.sh check` compares the live rulesets against `.github/rulesets/` following the committed `gate.mode`. Once `codeo-gate` has been turned on by the [one-time step](docs/release-checklist.md#turning-codeo-gate-on), it is active, the gate is the only way into `main` and `check` passes; until then `check` reports `codeo-gate: not found live`. Once `codeo-gate` is active, a fork pull request cannot be merged until its commits are on a branch of this repository. Because the config is shared, `/codeo:doctor` prints its `gate` row in every checkout, unless that checkout's user sets their own mode: a checkout that is not the gatekeeper (a macOS host, a container) can run `codeo gate config set mode github` so its doctor stops printing `fail gate`. The row fails when any of `flock`, `setsid`, `git`, `gh` or `jq` is not on `PATH`; `openssl`, because `gate.appId` is set; `docker`, because the Linux suites run in the container runner, unless that checkout's `gate.linuxMode` is `required`; or `tar` when `macMode` is not `off`; or when `setsid` has no `--wait`. It does not look for `shellcheck`: the `shellcheck` suite runs inside the container. Stock macOS has neither `flock` nor `setsid`, so a macOS host checkout gets `fail gate` and `doctor` exits 1 there unless its user has set their own mode to `github` as above; otherwise run `doctor` on the Linux gatekeeper or in a dev container. Only when `macMode` is not `off` does `doctor` look at `ssh`: a missing `ssh` command and a Mac host that does not answer are alike, failing the row under `required` and noted as `unverified` (printed as `ok`) under `advisory`, so a missing `ssh` is not among the commands that always fail the row. On the gatekeeper, run a pull request through the gate with `codeo gate run <PR#> --dry-run`, then with `--no-merge`. See [docs/gate.md](docs/gate.md) for the setup and the exit codes.

## Changelog entries

An issue's entry is the file `changelog.d/<issue>.md`: optional header lines `Config schema:`, `Shared state:` and `Safe to bump mid-workflow:` before the first blank line, then the bullets. `CHANGELOG.md` is edited only by `tools/changelog.sh assemble`, which folds the fragments into a release section at release time. A test that looks for an entry reads `bash tools/changelog.sh cat`.

In the assembled `Safe to bump mid-workflow:` line a value beginning with the whole word `yes` is a yes and anything else is a caution; any caution beats every yes, and the cautions are joined with `; ` (a leading `no`, then any run of em dashes, hyphens, colons, commas, full stops or semicolons written together, is dropped from each, and a caution that is then empty is just `no`, otherwise the value starts `no — `; an en dash is kept, and so is a second run after a space), followed by the notes of any `yes` values. When every value is a yes, each `yes` value that carries a note is kept and the notes are joined with `; `. `Shared state:` values are joined with `; ` (a `none` value is dropped when another fragment gives a real one), and fragments that disagree on `Config schema:` are refused. When no fragment names a `Config schema:`, the assembled line is the newest `CHANGELOG.md` section's number followed by ` (unchanged)`, and `assemble` refuses when the newest section's value is not a bare number, optionally followed by `(unchanged)`, such as `1 → 2`; a fragment that changes the schema says so in its own `Config schema:` line. `assemble` takes a `vX.Y.Z` version and a `YYYY-MM-DD` date and exits 2 on any other call, including a month outside 01-12 or a day outside 01-31. `assemble` also refuses any text between `# Changelog` and the first `## ` heading.

A plan's changelog documentation task writes `changelog.d/<issue>.md`, never `CHANGELOG.md`, and its footprint lists `changelog.d/**`.

## Cutting a release

A release is cut by the engineer, in two commands of `tools/release.sh`: `prepare vX.Y.Z` on a `release/vX.Y.Z` branch, which moves the versions, assembles the changelog and writes `SHA256SUMS`, and, once that pull request merges, `publish vX.Y.Z`, which tests a clean clone, tags, creates the GitHub Release and checks the published files.
`bash tools/release.sh publish vX.Y.Z --dry-run` runs every check without tagging.
`docs/release-checklist.md` has the steps in order, with what each command changes and refuses.
`tests/release.test.sh` is the script's test; `bash tests/run.sh release` runs it.
Its nested run (`release_tests_survive_a_release`) prepares a release in a scratch repository and runs the file again there; the nested invocation sets `CODEO_RELEASE_TEST_STOP_AT_PUBLISH`, which stops it before the `# ---- publish` section with `nested: stopped before publish` (`CODEO_RELEASE_TEST_NESTED` alone, as `tests/gnu-free-release.test.sh` sets it, skips only the nested run and still runs the publish cases under the BSD-style tools), so the publish cases run once, on the checkout under test, and are not run again on a freshly prepared release; the release pull request's own CI covers that checkout.
The example versions in `README.md`, `docs/updating.md` and `tests/install.test.sh` are not moved at release time.

## The skills inventory pin

`tests/inventory.test.sh` pins `docs/skills-inventory.md` to the rules in the skills, one line per rule, each followed by a blank line. The pin covers only the `- [<id>]` rule bullets (each hashed with its wrapped lines joined), so a change to any other text of the page needs no `--update`; adding, removing, moving or rewording a rule bullet does, and `bash tests/inventory.test.sh --update` overwrites the fixture whole. Rules in the page are separated by a blank line (the test fails a rule that follows another directly), so two changes to different rules merge without a conflict, except that a rule appended after a skill's last rule beside a reworded first rule of the next skill conflicts in the fixture alone, where `bash tests/inventory.test.sh --update` resolves it. Two changes to the same rule, or two rules appended after the same rule, conflict in `docs/skills-inventory.md`: resolve the page, run `bash tests/inventory.test.sh --update` and commit the fixture.

## Checking a dossier

```bash
bash scripts/dossier-check.sh <dossier-dir>
```

The checker reads one finished or live dossier directory (`.codeo/<issue>/`, an archived copy, or any
other directory holding some of `issue.md`, `init.md`, `plan.md`, `implement.md`, `qc.md` and `close.md`)
and checks its structure against the forms `docs/dossier.md` (see *What a finished dossier looks like*)
and `docs/handoff.md` state, except the date line, which is not checked. It judges shape only, never whether a finding, plan or answer is right. It
prints one line per finding, in file order and then check order, and no summary:

```
<FAIL|drift> <file> [<check-id>] <text>
```

`FAIL` is a promise the protocol documents make about every dossier the skills write; `drift` is a
deviation that is reported but not failed on. A check's severity never depends on its input. Exit codes:
0 when no `FAIL` printed, 1 when any did, 2 on a usage error (no directory, or a directory holding none of
the six files). The header of `scripts/dossier-check.sh` lists every check id and is its documentation.

```
drift init.md [header-table] no "| | |" header table after the title
FAIL plan.md [log-cost] line 42: no " · cost: "
```

## Replaying finished dossiers

`tests/replay.test.sh` runs the checker over a project's finished dossiers and compares what it prints
with the findings the project recorded as expected, so a change to the checker or to the skills' forms
shows up against real dossiers. Point `CODEO_GOLDEN_DIR` at a directory of dossier directories plus an
`expected.tsv`:

```bash
CODEO_GOLDEN_DIR=<the project's golden directory> bash tests/replay.test.sh
```

`expected.tsv` has one finding per row with the tab-separated columns `dossier`, `severity` (`FAIL` or
`drift`), `file` and `check-id`; blank lines and lines starting with `#` are ignored. Free text is never
compared, so rewording a finding breaks nothing, while a new finding, a moved or re-graded one, or a
recorded one that no longer occurs does. The success line counts every `expected.tsv` row, `FAIL` rows
included.

With `CODEO_GOLDEN_DIR` unset (how `tests/run.sh` runs it) the replay prints a skip line for the real data
and still exercises the harness on the synthetic directory `tests/fixtures/golden/`. Exit codes: 0 when all
findings are as expected, 1 on a mismatch, 2 when the replay cannot be judged (the variable set but empty, a
nonexistent or empty directory, the checker exiting 2, or a malformed `expected.tsv` row). The golden data
stays in the project's own repository; codeo carries none.

