# Issue #297 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/297 |
| Updated | 2026-12-06 |

## Where this stands

Filed as #297 on 2026-12-06 after the engineer approved the draft (and Q1).

## Questions

### Q1 — File this now, while the Backlog is still not clear?

**Why it matters:** the standing rule (2026-12-02) is to file no new issues until Backlog and In
progress are finished. Filing it goes against that rule; leaving it unfiled keeps this draft here.
**Options:** file now · keep as a draft.
**Answer:** file now (approved 2026-12-06).

## Notes

Reproduced on 2026-12-06 in the dev container by putting a placeholder `/usr/bin/sbx` in place for one
run of `bash tests/sandbox.test.sh` and then removing it. Nine cases failed: no_sbx_is_one_line,
no_sbx_on_macos_names_the_brew_install, no_sbx_off_macos_keeps_the_wsl2_message,
a_failing_uname_is_not_macos, sbx_is_preferred_over_sbx_exe, issue_adds_the_windows_trust_line_once,
issue_without_git_exe_prints_the_trust_command, issue_without_wsl_distro_name_prints_the_trust_todo,
end_with_sbx_exe_fetches_with_git_exe_from_the_clone.

## Draft

**Title:** tests/sandbox.test.sh fails on any host with a real sbx on /usr/bin or /bin
**Type:** none (repository has no Issue Types)
**Labels:** bug, priority: medium (has a workaround: the suite passes in the dev container, which has no sbx)

(body as presented in the conversation; see body.md)
