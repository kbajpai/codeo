# Issue new-posix-help-and-quickstart — issue

| | |
|---|---|
| Issue | _not filed yet_ |
| Branch | _none — /codeo:issue cuts no branch_ |
| Updated | 2026-11-29 |

## Where this stands

Round 1. Request restated, duplicates checked (none open; #133, #143, #149 and #170 are closed and touched `codeo help` or its docs only in passing). The current help behaviour has been observed (Notes). Q1-Q6 are open, and nothing is drafted until they are answered.

**Request as restated:** codeo's command-line tools do not behave the way Linux/POSIX tools do when you ask them for help. `codeo help` prints one flat list. `codeo <command> --help` is treated as a usage error: it exits 2 and prints the full command list to stderr. `codeo help <command>` ignores the command it was given. `codeo-container.sh --help` and `codeo-sandbox.sh --help` exit 2 as usage errors. No tool has a man page or help laid out in NAME / SYNOPSIS / DESCRIPTION / OPTIONS / EXIT STATUS / ENVIRONMENT / EXAMPLES sections, so the meaning of each flag, the exit codes and the `CODEO_*` environment variables can only be found in the long `.devcontainer/README.md`. The engineer wants that help made POSIX-like, the documentation improved, and a quick-start guide added if one is needed. The engineer will take this issue next and wants a new release to ship it.

## Questions

### Q1 — One issue, or this issue plus a separate release issue?

**Why it matters:** earlier releases were filed as their own issues, gated on the work they ship (#146 for v1.0.8, #100 for v1.0.7), each with its own PR, tag, GitHub Release and pin PR. Folding the release into this issue would make the tag and the pin acceptance criteria of a documentation change.
**Options:** two issues, this one and a release issue gated on it (the precedent) · one issue whose acceptance criteria include the release · no preference, you pick.

**Answer:**
Two issues: this one, and a release issue gated on it (the precedent). "Go with your picks."

### Q2 — Which commands are in scope?

**Why it matters:** it decides how many entry points get the new help, and how many test files pin output that will change.
**Options:** (a) the `codeo` host command only · (b) (a) plus the host scripts it wraps (`codeo-container.sh`, `codeo-sandbox.sh`, `codeo-host.sh`, `codeo-track.sh`) and `install.sh` · (c) (b) plus the plugin's `scripts/*.sh` (`config.sh`, `board.sh`, `intake.sh` …), which skills call rather than people · you pick.

**Answer:**
No pick was stated in the question, so the engineer's "go with your picks" is taken as (b): `codeo`, the host scripts it wraps, and `install.sh`. The plugin's `scripts/*.sh` are out of scope (skills call them, people do not).

### Q3 — What does "POSIX/Linux-like" have to include?

**Why it matters:** each item is a separate acceptance criterion, and a real man page needs an install location and a file format of its own.
**Options (pick any):** `-h`/`--help` on every command and subcommand, printing to stdout and exiting 0 · `codeo help <command>` showing that command's help · help laid out in NAME / SYNOPSIS / DESCRIPTION / OPTIONS / EXIT STATUS / ENVIRONMENT / EXAMPLES sections · usage errors kept on stderr with exit 2, printing a short usage line and "try `codeo --help`" instead of the full list · an installed man page, so `man codeo` works (for example under `~/.local/share/man/man1`, installed by the same line that installs `codeo`, or by `codeo update`) · GNU-style `--` to end option parsing.

**Answer:**
All six: `-h`/`--help` everywhere to stdout with exit 0; `codeo help <command>`; sectioned help; short usage plus "try `codeo --help`" on usage errors (stderr, exit 2); an installed man page; `--` ends option parsing.

### Q4 — What should the quick start cover, and where should it live?

**Why it matters:** the README already opens with a six-step "Start here" for the plugin, but nothing takes a new user from a bare macOS or Linux host to a running `codeo home`. The setup in this session tripped on a stale `CODEO_CONTEXT` alias, bash 3.2 and `flock`, and none of that is in one place.
**Options:** a new `docs/quickstart.md` covering host prerequisites per OS (macOS: Homebrew bash, flock and jq, and the zsh vs bash profile), plugin install, `codeo` install, the first `codeo home` and first issue, linked from the top of the README · the same content as an expanded "Start here" in the README · both, with the README section short and linking to the guide · you pick.

**Answer:**
Both: a new `docs/quickstart.md` from a bare host to a running `codeo home`, plus a short README section that links to it.

### Q5 — Can the existing output change?

**Why it matters:** `codeo help`'s text is quoted in `.devcontainer/README.md` and pinned by tests, and scripts may parse a usage error's exit code. Keeping the old output exactly limits what the new help can look like.
**Options:** the help text may change freely; only exit codes for real usage errors (2) and the commands' behaviour must stay · keep `codeo help`'s current list as the first part of the output and add to it · you pick.

**Answer:**
The help text may change freely; exit 2 for real usage errors and every command's behaviour stay.

### Q6 — Which version, and what does the release wait for?

**Why it matters:** the release issue (or criterion) names its version and its gating list up front, and that list is fixed once filed (#146's rule).
**Options:** v1.0.13, a patch bump as before, gated only on this issue · v1.0.13 gated on this issue and on whatever else is open and Ready now · a minor bump (v1.1.0), because the CLI's help interface changes · you pick.

**Answer:**
v1.0.13, a patch bump, gated only on this issue.

## Notes

Observed on `main` at ca8683f (v1.0.12):

- `codeo help` and `codeo --help` exit 0 and print the flat list to stdout.
- `codeo issue --help` exits 2 and prints `usage: codeo <command> [args]` and the full list to stderr, with nothing on stdout.
- `codeo help rm` prints the full usage, not help for `rm`.
- `bash .devcontainer/codeo-container.sh --help` exits 2 (a usage error).
- `bash .sbx/codeo-sandbox.sh --help` prints a one-line usage.
- `bash install.sh --help` exits 0 with a one-line usage, and is the closest of the tools to POSIX behaviour.
- No man page exists anywhere in the repository.
- The meaning of each flag, the exit codes and the `CODEO_*` variables are documented only in `.devcontainer/README.md` prose and its environment table.

Issue Types: `github.sh issue-types` printed nothing (a user-owned repository), so no type is proposed. Labels that fit: `documentation`, `enhancement`. Priority is on (`issue.priority` is true). The rubric line likely to apply is `medium`: worth doing, and there is a workaround (the README). It gets proposed at the gate.

## Draft (awaiting approval)

**Issue A — title:** Make the `codeo` command's help POSIX-like (`--help`, `help <command>`, sectioned help, a man page) and add a quick-start guide
**Labels:** `documentation`, `enhancement`, `priority: medium` (rubric: worth doing; the README is the workaround)

**Issue B — title:** Release v1.0.13 once #A closes, and pin codeo to it
**Labels:** `documentation`, `priority: medium`

Bodies are presented in the conversation; Issue B's number is filled in after A is filed.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-11-29 — round 1: request restated, duplicates checked, current help behaviour observed, Q1-Q6 raised
