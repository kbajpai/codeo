# Issue #416 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/416 |
| Branch | `feat/416-improve-codeo-meta-pool-role` |
| Updated | 2026-12-15 |

## Where this stands

Round 1 is written. Verdict: back to `/codeo:implement` for two blocking findings (F1 WSL2 `wifi=none`, F2 a stale paragraph in `docs/skills.md`). Nothing is open.

## Questions

None.

## Notes

- `README.md:72` says `/codeo:meta` "reads one file and writes nothing", which the code no longer does. The page is outside the plan's footprint, so it is a plan gap (F3), non-blocking on a first-round plan. It goes to `/codeo:issue`, or into a plan round if the engineer wants it in this change.
- The `skill:meta` lease is held and stays held.

## Outcome

### Round 1 — 2026-12-15

Sync: `sync-main: the branch already contains origin/main` (exit 0).

Graded base: e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad

Overlap: `overlap.sh 416` printed nothing. `overlap.sh --outside 416` printed nothing (no file outside the footprint).

`scope.sh origin/main HEAD`:

```
scope: suite shell needed for unclassified paths:
  .codeo/416/implement.md
  .codeo/416/init.md
  .codeo/416/plan.md
  changelog.d/416.md
  templates/containers.manifest
  templates/containers/.devcontainer/codeo-host.sh
suite.shell=true
```

#### Build

Suite `shell`: `build` is `true`, exit 0.

#### Suites

`bash tests/run.sh` (suite `shell`, whole): `1 case(s) failed`, `failed: wiki-fingerprint.test.sh`, with
`FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`. Every other file passed. The diff touches no wiki or fingerprint file (`git diff origin/main...HEAD --stat` has none), and the case is a timing check ("fast") that ran while an Opus reviewer and several test files ran in parallel. `bash tests/wiki-fingerprint.test.sh` run alone printed `all cases passed`. Recorded as a load-dependent flake, F4, non-blocking. The implement round's own full run of the same suite, with the final code, ended `all cases passed`, exit 0.

Direct checks: `bash tools/shellcheck.sh` exit 0 with no output; `bash scripts/containers.sh --check` exit 0; `bash scripts/meta.sh --help` and `-h` exit 0; `cmp .devcontainer/codeo-host.sh templates/containers/.devcontainer/codeo-host.sh` identical; `skills/meta/SKILL.md` line 4 is `model: haiku`; the only `source` in `scripts/meta.sh` is the plugin's own `lib/mdcell.sh` (line 118), and the record is read with a line loop (line 128), never evaled or sourced.

#### Acceptance criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Pool role and host name recorded and shown; old records render cleanly | met | `tests/host.test.sh` pool cases, `tests/meta.test.sh` `pool_rows` cases, reviewer's partial-record run (`unknown: not recorded`, exit 0) |
| 2 | Live container context (memory limit when capped, checkout, version, image freshness) beside the snapshot | met | `render_live` in `scripts/meta.sh`; `tests/meta.test.sh` live-table cases; real run in this container showed Memory limit, Checkout, codeo, Image freshness |
| 3 | Host checkout prints local info; a container or sandbox with no record still prints its hint | met | `render_host_checkout` in `scripts/meta.sh`; `tests/meta.test.sh` host-checkout and hint cases; reviewer ran it with `CODEO_HOST=/nope` and an unwritable TMPDIR |
| 4 | `source=sandbox` says "this sandbox" in heading, late note, footer | met | `tests/meta.test.sh` sandbox cases |
| 5 | `--help` and `-h` print help and exit 0 | met | `bash scripts/meta.sh --help` exit 0, `-h` prints `NAME`; `tests/script-help.test.sh` |
| 6 | ⚠️ not on `unknown:`/`none`; wired Linux host without Wi-Fi reports a clean value | met | `tests/host.test.sh` wired-only cases, `tests/meta.test.sh` mark cases. See F1: the same `wifi=none` rule is untrue on WSL2 |
| 7 | `/codeo:meta` no longer loads `docs/handoff.md` on sonnet for the closing block | met | `skills/meta/SKILL.md` `model: haiku`, closing block inline, handoff cited as "not to be read"; `tests/meta-skill.test.sh`, `tests/closing-block.test.sh` |
| 8 | shellcheck clean; `containers.sh --check` and `tests/run.sh` pass | met | shellcheck and `--check` exit 0 above; the full suite failed only in an unrelated timing case that passes alone (F4) |

#### Documentation

`docs/skills.md`, `docs/setting-up.md`, `.devcontainer/README.md`, `.sbx/README.md` and `changelog.d/416.md` describe the new behaviour, and the plan's named pages are all touched. Two statements are untrue: `docs/skills.md:401` (F2) and `README.md:72` (F3).

#### Review

Independent review by an Opus reviewer given the acceptance criteria and the diff only. Verdict from the reviewer, in plain text: ready to merge with fixes. Strengths it noted: line-loop record parsing, cell escaping, bash-only age and cgroup arithmetic, hermetic tests, template sync.

#### Findings

- **F1 — blocking, `/codeo:implement`'s.** `.devcontainer/codeo-host.sh` `wired_only` (about line 439) and its use in `fact_wifi` (line 470, mirrored in the template): on WSL2 `/sys/class/net` shows the VM's virtual `eth0` (or Windows adapters without a `wireless` directory in mirrored mode), so `wired_only` succeeds and the record says `wifi=none` for a host that may be on Wi-Fi. With ⚠️ suppressed on `none`, the wrong value reads as authoritative. Before this change the value was `unknown: neither iwgetid nor nmcli is available`. Verified in the code: nothing in `wired_only` or its caller consults `wsl_version`. Cause: the plan's wired-only rule has no WSL exception, and the code does what the plan says; but the plan's own invariant is that values are recorded only on positive evidence, so this is the code's gap under that invariant. Fix wanted: skip `wired_only` when `wsl_version` prints anything, keep the old honest `unknown:` text, copy the script to the template, re-stamp, and add a `tests/host.test.sh` case with `WSL_DISTRO_NAME` set and a wired-only `CODEO_SYS_NET`.
- **F2 — blocking, `/codeo:implement`'s.** `docs/skills.md:401` still lists "neither marker was found (it does not look like a codeo container or sandbox)" as a `No host record` hint and says the live table follows "each of those hints"; that case is now the host checkout. Fix: remove the third alternative from the hint list, state that the neither-marker case is the host checkout described at the end of the paragraph, and say the live table follows the container and sandbox hints only.
- **F3 — non-blocking, `/codeo:plan`'s.** `README.md:72` (see Notes). The plan did not name that page.
- **F4 — non-blocking.** `wiki-fingerprint.test.sh` timing case, see Suites.
- **F5 — non-blocking, `/codeo:implement`'s.** `scripts/meta.sh:351-359`: a sandbox that was never marked is told it is a host checkout, and the earlier recovery hint for it is gone. Narrow: the launcher dies if marking fails.
- **F6 — non-blocking, `/codeo:implement`'s.** `scripts/meta.sh:323-327`: when `mktemp` fails, the message blames the host script ("was not found, did not run or printed nothing").
- **F7 — non-blocking.** `scripts/meta.sh:270-279`: no CPU limit row on cgroup v1; the docs do not say v2 only.
- **F8 — non-blocking.** `scripts/meta.sh:278`: Image freshness from a non-repo cwd reports `no-dockerfile`.
- **F9 — non-blocking.** `scripts/meta.sh:257`: with an explicit record path on a host, the live table is titled "This container, now".
- **F10 — non-blocking.** `fact_pool` trims whitespace where `machine_role` does not.

Routing: F1 and F2 are blocking and go back to implement; the rest are recorded and need no round of their own.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-15 — round 1: back to implement · cost: codeo 1.1.1 · 31m · opus-5-5 278k in + 3.5M cached / 21k out · sonnet-5-5 185k in + 2.8M cached / 7k out · time: model 21m52s · tools 8m41s · network 0m00s · engineer 0m00s · idle 0m00s · wall 30m33s · on linux-x86_64
