# Issue #372 — issue

## Questions

None open: the engineer supplied a complete draft with requirements, acceptance criteria and scope.

## Notes

Working title: agy auto-denies run_command; review.sh must name staged paths
Proposed: labels bug, agy; priority per rubric (shown at the gate). No Issue Types in this repository.

## Draft

### Description

`scripts/review.sh run` repeatedly fails with exit 14 (`unusable output`) across plan and other review points (seen on #336 and #344).

Reproducing the exact `review.sh` invocation against `agy` (`--output-format json --json-schema ... --mode plan --print=...`, traced with `--output-format stream-json`) shows this is **not** a JSON output-shape change between `agy 1.5.25` and `1.5.30`:

1. The model inside `agy` has `read_file` (which rejects directories with `"path is a directory, not a file"`) and `run_command`, with no directory-listing/glob tool.
2. `scripts/review.sh` copies staged files into `$scratch/input/<base>` (and optionally `$scratch/repo/` and `$scratch/repos/<name>/`) and passes only a static prompt (`lib/review/prompt-*.txt`) that refers to `input/` without naming the files inside it.
3. Because `agy` cannot list `input/` with `read_file` and does not know the filenames, its first tool call is `run_command` (`ls -la input/ && (test -d repo && ls -la repo/ || echo "no repo dir")`).
4. Because `review.sh` runs `agy` headlessly in `--mode plan` (`permission_mode: "request-review"`), `agy` cannot prompt for the `"command"` permission, auto-denies it, and aborts the turn immediately with exit `0`, `"status": "SUCCESS"`, `"response": ""`, no `structured_output`, `"denied_actions": [{"action":"command","display_name":"Bash"}]`, and stderr: `jetski: no output produced — a tool required the "command" permission that headless mode cannot prompt for, so it was auto-denied...`.

Verified locally:
- Adding only `"do not run shell commands"` (without listing filenames) avoids `denied_actions` and returns valid JSON, but `agy` reports a blocking finding that it cannot inspect `input/` because it has no listing tool.
- Passing `--settings '{"permissions":{"deny":["command(*)"]}}'` alone causes `agy` to spin until `--print-timeout` (exit `3`).
- Providing the exact relative file paths under `input/` alongside an explicit instruction to use the file-reading tool and not run shell commands succeeds cleanly (`rc=0`, valid `structured_output`, no `denied_actions`).

### Motivation / Context

This exact auto-denial behavior was already encountered on `agy 1.5.27` during the wiki spike (`tests/fixtures/agy/pages-spike.txt`, runs `b` and `c`), which led `lib/wiki/prompt.txt` to add *"read the input files with your file-viewing tool, and do not run shell commands"*. None of the six `lib/review/prompt-*.txt` prompts received that rule, and none of the review points (including `wiki` with `source-*`/`current-*` globs, `repoContext`, and `map`) tell `agy` the exact relative paths staged in its working directory.

### Key Requirements

- Every `scripts/review.sh run` point (`qc`, `plan`, `issue`, `triage`, `wiki`, `map`, `tests`) must tell `agy` the exact relative paths of the staged files it should read under `input/`, and — when `repo/` or `repos/<name>/` is exported (`repoContext: true` or `map`) — a listing of the exported repository file paths, so `agy` can read files with `read_file` without running shell commands.
- Every review prompt (`lib/review/prompt-*.txt`, alongside `lib/wiki/prompt.txt`) must explicitly instruct `agy` to read files with its file-reading tool and not run shell commands.
- Existing input guards, scratch-directory isolation, manifest output, and dossier-stripping guarantees must remain intact; no paths outside the scratch directory (e.g. host paths or repository absolute paths) may be revealed to `agy`.

### Acceptance Criteria

- [ ] Every prompt under `lib/review/prompt-*.txt` instructs `agy` to use its file-reading tool and not run shell commands.
- [ ] `scripts/review.sh run` supplies `agy` with the exact relative paths of all staged files in `input/` (and the file paths under `repo/` and `repos/<name>/` when exported) without leaking host or repository absolute paths.
- [ ] Unit tests in `tests/review.test.sh` (using the stub) verify that `agy` receives the staged relative file listing for `input/`, `repoContext`, and `map` (including `mapRepos`), and that stripped/refused files do not appear in the listing.
- [ ] A real signed-in `agy` run through `scripts/review.sh run plan` (and at least one `repoContext`/`map` run) succeeds with exit `0`, valid `structured_output`, and no `denied_actions`.

### Out of Scope

- Changing `agy`'s failure classification or logging unusable answers on exit 14 (tracked in a separate issue).
- Changing `--mode plan`, adding `--dangerously-skip-permissions`, or allowing shell commands in `agy` reviews.

### Reference

- `scripts/review.sh` (lines 617–649)
- `lib/review/prompt-plan.txt`, `lib/review/prompt-qc.txt`, `lib/review/prompt-issue.txt`, `lib/review/prompt-triage.txt`, `lib/review/prompt-map.txt`, `lib/review/prompt-tests.txt`
- `lib/wiki/prompt.txt`
- `tests/fixtures/agy/pages-spike.txt` (lines 14–44)
- `.codeo/done/336/plan.md` (line 55), `.codeo/done/344/plan.md` (line 179)
