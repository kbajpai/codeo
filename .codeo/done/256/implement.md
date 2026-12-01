# Issue #256 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/256 |
| Branch | `fix/256-close-239-243-code-test` |
| Updated | 2026-11-30 |

## Where this stands

Round 2 built: the changelog line `qc.md` F1 called untrue is narrowed (706a4af). Round 1's plan Tasks 1-4 stand. Nothing is open. Next: `/codeo:qc`.

## Questions

None.

## Notes

- The plan file was uncommitted at the start; the engineer confirmed it final and it was committed as 51286a0 (`docs(codeo): plan for #256`).
- Rulings: Task 5 Step 1 (the full `bash tests/run.sh`) is `/codeo:qc`'s, not run here; Task 5 Step 2 (the pull request says the `wslinfo` read was stub-tested only) belongs to `/codeo:close`. No separate whole-branch review was dispatched; `/codeo:qc`'s independent review covers it.
- Minor review findings left as they are: `tests/live-signal.test.sh` `run_settings` could `rm -f "$scratch_root/rc"` at its top so a failed `jq` cannot leave a stale read (unreachable with a valid `$s`); `scripts/meta.sh` has two consecutive `[[ $after == yes ]] &&` lines that could share an `if`; the READMEs say `wslinfo` "prints `mirrored`" where the code also needs exit 0 (the changelog says both).

## Outcome

**Built** (plan `docs/plans/2026-11-30-close-code-test-qc-leftovers-256.md`, sync-main: branch already contained `origin/main`; overlap: none):

| Task | Commit | What |
|---|---|---|
| 1 | ab67bc8 | `wsl_mirrored` in both `codeo-host.sh` copies (byte-identical); `fact_lan` drops the `(WSL2 VM, <distro>)` note only when `wslinfo --networking-mode` exits 0 and prints `mirrored`; `tests/host.test.sh` case with mirrored, nat, failing and absent `wslinfo`. `bash tests/host.test.sh` ends `all cases passed`. |
| 2 | 26ca2fb | `scripts/meta.sh` prints an empty line under a late record's heading; `tests/meta.test.sh` asserts lines 2-4. `tests/meta.test.sh` and `tests/meta-skill.test.sh` pass. |
| 3 | ad11207 | `run_settings` writes its status to `$scratch_root/rc`; all four call sites (`tests/live-signal.test.sh` 318, 327, 337, 368) read it before `assert_eq "exit"`. A forced non-zero exit at the `:333` case now prints `FAIL …: exit: want [0] got [3]`; `bash tests/live-signal.test.sh` passes. |
| 4 | 287508e | The mirrored clause in `README.md`, `.devcontainer/README.md` and `.sbx/README.md`; `changelog.d/256.md`. `tests/changelog.test.sh` and `tests/readme.test.sh` pass. |
| 5 | — | Left to `/codeo:qc` and `/codeo:close`, see Notes. |

**Criterion 5** is met by `tests/install.test.sh:550`, untouched.
**Documentation pages changed:** the three READMEs; no other page. **Build:** the `shell` suite's `build` is `true`; exit 0. **Environment:** none configured; no lease, no deploy. **Deviations from the plan:** Task 5 as above; Task 4 replaced the whole parenthetical of the mirrored sentence rather than only "(not checked)", so the NAT-mode phrase stays consistent.

### Round 2 — 2026-12-01

(send-back from qc.md round 1)

sync-main: the branch already contained `origin/main`; overlap: none; `overlap.sh --outside 256` printed nothing.

- **F1 held** (checked against `tests/live-signal.test.sh:96-101`: `hook` sets `rc`, `out` and `err` inside `( … )`, and eleven call sites read them afterwards). Fixed by narrowing the claim, not by widening the code: 706a4af rewrites the third bullet of `changelog.d/256.md` to "The four live-signal cases that run `run_settings` in a subshell read that run's own exit code, so a non-zero exit there now fails the test (#256)." The plan's scope was the four `run_settings` sites and no criterion asks for `hook`; extending the fix would be new scope.
- **F2, F3, F4** are non-blocking and were not acted on (they stay parked with the round 1 minors).
- **Promised later work** (no issue filed here; file with `/codeo:issue`): the `hook` helper in `tests/live-signal.test.sh` has the same stale `rc`, `out` and `err` at eleven call sites (lines 383, 401, 415, 425, 445, 458, 480, 497, 510, 518, 550), and the reviewer proved one by mutation.
- **Build:** the `shell` suite's `build` is `true`; exit 0. `bash tests/changelog.test.sh` ends `all cases passed`. No documentation page other than the changelog fragment changed. Environment: none configured.

## Log

- 2026-11-30 — implemented plan Tasks 1-4 (ab67bc8..287508e); build ok · cost: codeo 1.0.14 · 7m · sonnet-5-5 302k in + 6.8M cached / 32k out
- 2026-12-01 — round 2: narrowed the changelog line (706a4af) after qc.md F1; build ok · cost: codeo 1.0.14 · 0m · sonnet-5-5 137k in + 503k cached / 2k out
