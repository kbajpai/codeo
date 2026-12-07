# Issue #307 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/307 |
| Branch | `fix/307-make-tests-init-test-sh` |
| Updated | 2026-12-07 |

## Where this stands

Explored and reproduced on the branch (base `ecbe9ce`). Two findings shape the plan, and Q1-Q2 wait on them; nothing is drafted yet.

1. **The `image` row fails in every codeo-built container, rebuilt or not.** This container's image *was* built from the current Dockerfile (`CODEO_IMAGE_DOCKERFILE_SHA256` = `c1c0c012e039…`, the hash of `.devcontainer/Dockerfile` here), and the case still fails. Doctor runs in the test's scratch project `shop`, which `codeo-init --env containers` gave its own rendered Dockerfile (hash `84049f81bdbb`, the same value the issue quotes from `c075be9`); `image-check.sh` compares the container's recorded hash with *that* file, so they never match. A rebuild cannot make the case pass, so acceptance criterion 2 fails at base as well, not only criterion 1. Outside a container doctor prints no `image` row and the case passes.
2. **`bash tests/run.sh` has a second failing file.** At base it ends `failed: init.test.sh manpage.test.sh` (9m17s). `manpage.test.sh` fails `case_renders_when_a_renderer_exists`: `mandoc: .devcontainer/codeo.1:191:2: WARNING: skipping paragraph macro: PP empty` — a `.PP` directly before a `.TP` in the ENVIRONMENT section, last touched by #292 (`ecbe9ce`). No open issue covers it.

Checked: with `CODEO_DOCKERENV` and `CODEO_CONTAINERENV` pointed at files that do not exist, `bash tests/init.test.sh` prints `all cases passed` in this container.

## Questions

### Q1 — How should the case stop depending on the container it runs in?

**Why it matters:** decides what the one task changes in `tests/init.test.sh`, and how strict the case stays (criterion 3).
**Options:**
- **Mask the container markers for the whole file (recommended).** Near the top, as `tests/doctor.test.sh:101-102` already does: `export CODEO_DOCKERENV="$work/no-dockerenv" CODEO_CONTAINERENV="$work/no-containerenv" CODEO_SANDBOX_MARK="$work/no-sandbox-mark"`. Doctor then prints no `image` row anywhere the file runs; the case keeps its exact count of 8, and gains an assertion that no `image` row appears, so the masking itself is tested. The `image` row keeps its own coverage in `tests/doctor.test.sh` (seven cases) and `tests/image-check.test.sh`.
- **Tolerate the row.** Leave the environment alone and accept 8 or 9 fail lines when the ninth is `image`. Smaller diff, but the case's result still varies by host, and a real `image` regression in the wizard's doctor run would pass.
- **Mask for the one case only.** The same variables on the one `bash "$init"` call. Other cases in the file that run doctor would still see the host.

**Answer:**

### Q2 — `tests/manpage.test.sh` also fails at base: fix it here, or file it?

**Why it matters:** criterion 4 allows either ("ends `all cases passed` in the dev container, or any remaining failure is listed in the issue"). Fixing here adds a task and `.devcontainer/codeo.1` (and whatever generates it) to this branch's footprint; filing keeps #307 to `tests/init.test.sh`, leaves the suite red until the new issue lands, and I list it in #307 through `/codeo:issue`.
**Options:**
- **File it as its own issue (recommended)** — #307 is titled and scoped to `init.test.sh`, and the manpage fault is in a shipped file, not a test's expectation.
- **Fix it here** — the suite goes green in one pull request; the fix looks like dropping one `.PP` line, to be confirmed against how `codeo.1` is produced.

**Answer:**

## Notes

- The issue's description says the row appears "on a host whose image was built from a different Dockerfile than the clone's". Finding 1 above is the precise cause; the fix under Q1's recommended option satisfies all four criteria as written either way.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-07 — Q1-Q2 raised · cost: codeo 1.1.0 · 11m · fable-5-2 65k in + 560k cached / 4k out
