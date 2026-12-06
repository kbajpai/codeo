### Description

Several cases in `tests/sandbox.test.sh` only pass when no real `sbx` is installed on the host. The tests run `.sbx/codeo-sandbox.sh` with `PATH=<stub dir>:/usr/bin:/bin`. Some cases delete the stub `sbx` (or both `sbx` and `sbx.exe`) so that they can test the `sbx.exe` fallback or the "sbx is not installed" message. On a host where `sbx` is installed in `/usr/bin` or `/bin`, `pick_sbx` (`.sbx/codeo-sandbox.sh:189-196`) finds that real `sbx` first, so these cases run against the real program instead of the path they are meant to test.

**Steps to reproduce**
1. On a Linux host, put any executable `sbx` in `/usr/bin` (a real install, or a placeholder script).
2. Run `bash tests/sandbox.test.sh`.

**Observed:** the suite fails (exit 1) and these nine cases report FAIL:
- `no_sbx_is_one_line`
- `no_sbx_on_macos_names_the_brew_install`
- `no_sbx_off_macos_keeps_the_wsl2_message`
- `a_failing_uname_is_not_macos`
- `sbx_is_preferred_over_sbx_exe` ("with only sbx.exe, picked: sbx 0")
- `issue_adds_the_windows_trust_line_once`
- `issue_without_git_exe_prints_the_trust_command`
- `issue_without_wsl_distro_name_prints_the_trust_todo`
- `end_with_sbx_exe_fetches_with_git_exe_from_the_clone` (`git.exe` is never called)

**Expected:** the suite gives the same result whether or not a real `sbx` is installed on the host.

The suite passes in the dev container because no `sbx` is installed there.

### Motivation / Context

Found while running `release.sh publish v1.1.0`: its clean-clone suite failed on a Linux host that had `/usr/bin/sbx` installed. A release check that depends on what is installed on the host can block a release for no real reason, or hide a real failure.

### Key Requirements

- The sandbox tests must not be able to find a real `sbx` or `sbx.exe` installed on the host, while the system tools they need (`git`, `bash`, coreutils and so on) stay reachable.
- This covers every case in `tests/sandbox.test.sh` that builds a PATH from `/usr/bin:/bin`, not just the nine that fail today. That includes `sb_run`, `sb_pick`, and the direct `PATH=…` calls (for example lines 241-267, 707, 1285 and 1586).
- No test may lose what it currently checks.

### Acceptance Criteria
- [ ] `bash tests/sandbox.test.sh` passes on a host with an executable `sbx` in `/usr/bin`.
- [ ] `bash tests/sandbox.test.sh` passes on a host with an executable `sbx.exe` in `/usr/bin`.
- [ ] `bash tests/sandbox.test.sh` still passes in the dev container, where no `sbx` is installed.
- [ ] The release clean-clone suite (`release.sh publish`) no longer fails because a real `sbx` is installed.

### Out of Scope

- Changing how `pick_sbx` chooses its program at runtime (`CODEO_SBX`, then `sbx`, then `sbx.exe`). That order is correct; only the tests are at fault.
- Checking other test files for the same host leak. If any are found, they belong in a follow-up issue.

### Reference

- `tests/sandbox.test.sh:124` (`sb_run`'s default PATH), `:219` (`sb_pick`), `:1060` (`end_with_sbx_exe_fetches_with_git_exe_from_the_clone`)
- `.sbx/codeo-sandbox.sh:189-196` (`pick_sbx`)
- Surfaced by `release.sh publish v1.1.0` (#286, #296)
