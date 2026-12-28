# Issue #704 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/704 |
| Branch | `fix/704-fix-gate-give-local-container` |
| Updated | 2026-12-27 |

## Where this stands

Plan tasks 1-4 are built and reviewed; `containers` and `shellcheck` pass under real Docker. The
network-dependent and environment-dependent tests are filed as #708, and #704's criterion points
there for `tests/run.sh`. Next step: `/codeo:qc`.

## Questions

None.

## Notes

- The first full-suite run during Task 2 failed in `pool-scheduling.test.sh` and `ui.test.sh` with
  download errors from raw.githubusercontent.com; both passed alone and in the next full run. Under
  the container runner's `--network=none` a download cannot succeed, so watch these in Task 5.

- Task 5, first run (engineer, spark, at `546c9b31`): PASS containers, PASS shellcheck, FAIL tests in
  eight files. Reproduced in this container:
  - no network: `container-runtime`, `pool-scheduling`, `ui`, `worktree-pool` download
    `.sbx/codeo-sandbox.sh`; they pass in a gate-shaped checkout with the network, so the checkout is
    not the cause. To be filed as its own issue (plan Q1).
  - the script's `paths: ["**"]` rewrite reached the tree under test: `codeo-command`,
    `devcontainer`, `sandbox`. Fixed in `43645859`; all three suites then passed with a stand-in
    `docker` that does not block the network.
  - `meta.test.sh`: not reproduced; the script had truncated the message and removed the log.
    `43645859` keeps failed logs.

- Later work, not yet filed (`/codeo:issue` refused in this container; file it from a home checkout):
  `container-runtime`, `pool-scheduling`, `ui` and `worktree-pool` tests download
  `.sbx/codeo-sandbox.sh` from GitHub, so `tests/run.sh` fails under the container runner's
  `--network=none`. Blocks this issue's three-suites criterion for `tests`, and #701.

- Task 5, second run (engineer, spark): `meta.test.sh`'s failure is `claude: not configured`. The image
  sets `CLAUDE_CONFIG_DIR`, the case overrides only `HOME`, and in a fresh container that directory
  holds nothing for it to find. Reproduced here with an empty directory. To be filed with the
  network-dependent tests.

- 2026-12-28 — engineer's decision ("Yes" to moving it): `tests/run.sh` under the gate's `docker run`
  flags moves out of #704's criterion to the new issue. So Task 5's `PASS tests` is not required here.

- 2026-12-28 — filed as #708 (`priority: high`); #704's criterion edited to match. This supersedes the
  "not yet filed" line above.

## Outcome

**Built** (`7c5ee8c0..7bd57221`)

- A local container suite gets a repository of its own (`gate_suite_checkout`, `scripts/gate.sh`);
  a checkout that cannot be prepared exits 4, keeps the label and names the suite.
- `gate_remove_tree` removes checkouts and legacy linked worktrees.
- `tests/gate-container-real.sh`, the opt-in real-Docker check.

**Documentation:** `docs/gate.md`; `changelog.d/704.md`.

**Build:** every configured suite's `build` command passed (all are `true`, so this builds nothing).
The last fix round ran `bash tests/run.sh` and `bash tools/shellcheck.sh`, both exit 0, as its report
says; grading is `/codeo:qc`'s.

**Not done:** Task 5, `bash tests/gate-container-real.sh` on a gatekeeper. The acceptance criterion on
the three suites passing under the gate's `docker run` flags is not met until it passes.

**Deviations from the plan**

- The gate refuses to prepare over an old checkout it could not remove (exit 4): reusing it would run
  `git` inside content a container had written.
- The fetch lets upload-pack fetch missing objects (`GIT_NO_LAZY_FETCH=0`), so a partial-clone
  gatekeeper still works. It needs the gatekeeper's remote reachable at that point.
- The real-Docker script keeps the repository's name instead of `o/r`, because
  `containers.sh --check` renders the name into managed files. It therefore shares the image name with
  the live gate, and a build in it removes the gate's other tags of that name.
- Every line of git's error is prefixed `codeo gate: `.
- `docs/gate.md` also says that filters set only in `.git/config` do not apply in the checkout.

**Limits**

- A repository that needs Git LFS normally fails preparation with exit 4, which stops its queue, for
  suites that never call `git` too.

**Deferred minor findings**

- A failed removal prints raw `rm:` lines, without the `codeo gate: ` prefix or a summary.
- No test with hostile checkout content (a symlink pointing out, `.git` replaced by a gitdir file).
- A dangling symlink at a checkout path is refused on every run; that half of the check is untested.
- The real-Docker script's shared image name (matters once #701 moves the suites to containers), its
  temporary directory left after exit 2 or Ctrl-C, and its header saying it uses committed `HEAD`
  while the gate scripts come from the working tree.
- `docs/gate.md`: the exit-4 sentence reads as covering the remote worker, and the LFS sentence is
  too absolute for a repository with `.lfsconfig`.

## Log

- 2026-12-27 — built plan tasks 1-4; task 5 left to the engineer · cost: codeo 1.13.1 · 53m · sonnet-5-6 937k in + 16.3M cached / 116k out · time: model 41m30s · tools 0m09s · network 0m01s · engineer 11m34s · idle 0m00s · wall 53m14s · on linux-aarch64
- 2026-12-27 — diagnosed the first real-Docker run and fixed the check script; network-dependent tests to be filed · cost: codeo 1.13.1 · 92m · sonnet-5-6 1.1M in + 20.8M cached / 142k out · time: model 57m54s · tools 4m08s · network 2m14s · engineer 27m33s · idle 0m00s · wall 91m49s · on linux-aarch64
