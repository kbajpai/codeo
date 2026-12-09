# Issue #308 — issue

Filed as #308 on 2026-12-07 from triage run 2026-12-07.kbajpai Q2/Q3; body as filed:

### Description

#297 stopped `tests/sandbox.test.sh` finding a real `sbx` in `/usr/bin` or `/bin` by building its PATH from a mirror of those directories. Eight other test files still write `/usr/bin:/bin` into a PATH or a lookup themselves, so a tool of the same name installed on a developer's host can change their result. Two weak spots in #297's own guard and comments are fixed together with it.

Where `/usr/bin:/bin` appears (counts from `main` at `c075be9`):

- Builds the PATH a case runs with: `tests/host-launch.test.sh` (4, two inside stubs, one in a comment), `tests/home-launch.test.sh` (3), `tests/codeo-help.test.sh` (6), `tests/completion.test.sh` (1), `tests/serve.test.sh` (1, `PATH="$scratch/bin:/usr/bin:/bin"`).
- A `PATH=/usr/bin:/bin command -v "$t"` tool lookup: `tests/host.test.sh:37`, `tests/codeo-command.test.sh:41`, `tests/meta.test.sh:252`. These find real tools to link into a stub directory; whether that can leak a host-only tool is for `/codeo:plan` to read.

Two notes on `tests/sandbox.test.sh` from #297's QC:

- F2: the comment at lines 44-45 calls `sandbox_hidden` "the names a case may stub or delete", but cases also stub `git`, `gh`, `ssh`, `uname` and `date`; the rule is "names a case deletes or needs absent". The header comment (lines 5-6) says the mirror leaves out "the programs the script looks for", yet `git` is looked for and kept.
- F3: `no_path_is_built_from_the_system_directories` (line 1677) greps only the literal `/usr/bin:/bin`, while `CONTRIBUTING.md` says no case writes the system directories into a PATH itself. `PATH="$sb_dir/bin:/usr/bin"` would pass it.

### Motivation / Context

The same host leak broke nine `sbx` cases in #297. It stays latent in the eight files above only because nothing of the same name is installed on the machines they run on today. Nothing is broken now.

### Key Requirements

- Each case in the files named above that builds a PATH leads with its stubs and then something that cannot supply a program the case needs absent, the way `sandbox.test.sh` does; or the plan records why a file does not need it.
- The `command -v` lookups are checked, and each is changed or left with a recorded reason.
- The guard against writing the system directories into a PATH covers more than the one literal string, and `CONTRIBUTING.md` and the guard say the same thing.
- The two `sandbox.test.sh` comments say what the code does.

### Acceptance Criteria

- [ ] Each of the eight files passes on a host with a real `sbx`, `docker` or `code` in `/usr/bin`, or is listed with the reason it cannot be affected.
- [ ] A PATH written as `"$dir/bin:/usr/bin"` in a test fails the guard, not only `/usr/bin:/bin`.
- [ ] The comments at `tests/sandbox.test.sh:44-45` and `:5-6` match the code.
- [ ] `CONTRIBUTING.md`'s Tests section and the guard state the same rule.
- [ ] `bash tests/run.sh` passes apart from failures already tracked (#307).

### Out of Scope

- Changing how the scripts under test choose their programs at runtime.
- `tests/init.test.sh` failing on host state (#307).

### Reference

- `.codeo/done/297/qc.md` F2, F3, F4 and `.codeo/done/297/implement.md` ("later work, no issue number").
- Triage run `.codeo/intake/triage/2026-12-07.kbajpai.md`, Q2 and Q3.
- Related: #297, #307.
