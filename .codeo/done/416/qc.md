# Issue #416 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/416 |
| Branch | `feat/416-improve-codeo-meta-pool-role` |
| Updated | 2026-12-15 |

## Where this stands

Round 3 is written. Verdict: clear, forward to `/codeo:close`. Nothing is open.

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

### Round 2 — 2026-12-15

(after implement.md round 2)

Sync: `sync-main: the branch already contains origin/main` (exit 0).

Graded base: e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad

Overlap: `overlap.sh 416` printed nothing. `overlap.sh --outside 416` printed nothing.

`scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the four `.codeo/416` dossiers, `changelog.d/416.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo-host.sh`).

#### Build

Suite `shell`: `build` is `true`, exit 0.

#### Suites

`bash tests/run.sh` (suite `shell`, whole): `failed: doctor.test.sh wiki-fingerprint.test.sh`, with
`FAIL: expected exit 0, got 1` in `doctor.test.sh` (its output shows `fail git-identity: user.name is not set …`) and
`FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]` in `wiki-fingerprint.test.sh`. Every other file passed. Run alone, `bash tests/doctor.test.sh` and `bash tests/wiki-fingerprint.test.sh` each printed `all cases passed` (exit 0); `git config user.name` here is `tester`. The branch touches neither file, nor the doctor script or the wiki fingerprint code (`git diff origin/main...HEAD --stat`). Recorded as F4 (the wiki case failed the same way in round 1) and F11: environment- and load-dependent failures in the full run, non-blocking, not this change's. A maintainer may want them in `/codeo:triage`.

Direct checks, this pass: `bash tools/shellcheck.sh` exit 0, no output; `bash scripts/containers.sh --check` exit 0; `bash scripts/meta.sh --help` and `-h` exit 0; `cmp .devcontainer/codeo-host.sh templates/containers/.devcontainer/codeo-host.sh` identical; `skills/meta/SKILL.md` line 4 is `model: haiku`; `grep -n 'neither marker\|does not look like a codeo' docs/*.md .devcontainer/README.md .sbx/README.md scripts/meta.sh` finds nothing.

#### Acceptance criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Pool role and host name recorded and shown; old records render cleanly | not met — only where the project's codename is `codeo` | `fact_pool` reads `serve.conf` under `${CODEO_SERVE_HOME:-${CODEO_HOME:-${HOME:-}/codeo}}` (`.devcontainer/codeo-host.sh:184`); the sibling managed scripts use `@CODENAME@` (`codeo-container.sh:235`). For a project with another codename the controller's record says `pool_role=none`. Old records render `unknown: not recorded` cleanly (`tests/meta.test.sh`). See F1. Tests pass because they set `CODEO_SERVE_HOME` |
| 2 | Live container context beside the snapshot | met | `render_live` in `scripts/meta.sh`; `tests/meta.test.sh` live-table cases; reviewer's runs with cgroup v2 `memory.max` and `cpu.max` |
| 3 | Host checkout prints local info; a container or sandbox with no record still prints its hint | met | `render_host_checkout`; `tests/meta.test.sh` host-checkout and hint cases |
| 4 | `source=sandbox` says "this sandbox" in heading, late note, footer | met | `tests/meta.test.sh` sandbox cases; reviewer ran a late sandbox record |
| 5 | `--help` and `-h` print help and exit 0 | met | exit 0 above; `tests/script-help.test.sh` |
| 6 | ⚠️ not on `unknown:`/`none`; a wired Linux host reports a clean value | met | `tests/host.test.sh` wired-only cases (WSL now excluded, `t_wired_wsl_host_does_not_record_wifi_none`); `tests/meta.test.sh` mark cases |
| 7 | `/codeo:meta` no longer loads `docs/handoff.md` on sonnet | met | `skills/meta/SKILL.md` `model: haiku`, closing block inline; `tests/meta-skill.test.sh`, `tests/closing-block.test.sh` |
| 8 | shellcheck clean; `containers.sh --check` and `tests/run.sh` pass | not met — `tests/run.sh` failed in two files unrelated to the change; both pass alone | shellcheck and `--check` exit 0 above; full suite output above (F4, F11) |

#### Documentation

The pages the plan named describe the new behaviour. Untrue or stale statements remain: `README.md:72` (F3, outside the plan's footprint); `scripts/meta.sh --help` and `docs/skills.md` (F12, F13); `docs/setting-up.md` and `.devcontainer/README.md` say "a Linux host" for `wifi=none` without the WSL exception (F18). The `CODEO_*` variables the code reads are all documented (`env-docs.test.sh` passes).

#### Review

Independent review by an Opus reviewer given the acceptance criteria and the diff only. The reviewer's verdict, in plain text: ready to merge with fixes. Its manual runs covered cgroup v2 and v1 values, a CRLF sandbox record with `|` and `\` in values, the record age at several offsets, `-h`, `--help`, `-x`, two paths, `-- -h`, and the host checkout.

#### Findings

- **F1 — blocking, `/codeo:plan`'s.** `.devcontainer/codeo-host.sh:184` and the template copy hardcode the serve home as `${HOME:-}/codeo`. Every sibling managed script writes `@CODENAME@` there (`codeo-container.sh:235`, `codeo-serve.sh`, the `codeo` wrapper). `codeo-host.sh` has no `@CODENAME@` at all, and the `codeo` wrapper does not export `CODEO_HOME` to the launchers that run the capture. Effect: on a pool controller in any project whose codename is not `codeo`, a container started with `codeo issue <N>` or `codeo home` records `pool_role=none` although `~/<codename>/serve.conf` exists; workers are fine because `codeo-serve.sh` passes `CODEO_SERVE_HOME`. Reproduced by the reviewer: with `HOME=<tmp>` and `<tmp>/myproj/serve.conf` holding `name=local`, `capture --source host` gives `pool_role=none`; with `CODEO_HOME=<tmp>/myproj` it gives `controller`. I read the code and the plan: the code does what the plan says (the plan's Task 2 text names `${HOME:-}/codeo`), and the plan was wrong, which makes the finding the plan's. `scripts/meta.sh`'s host-checkout path runs the plugin's own copy, so it has the same blind spot for another project's serve home. What the plan must settle: the codename placeholder in the managed template (this repository's rendered copy keeps `codeo`), how `meta.sh` on a host checkout learns the project's serve home, and the test (a serve.conf under a non-`codeo` home with only `HOME` set).
- **F3 — non-blocking, `/codeo:plan`'s.** `README.md:72` still says `/codeo:meta` "reads one file and writes nothing". The plan did not name the page. Carry it into the new plan round's footprint.
- **F4 — non-blocking.** `wiki-fingerprint.test.sh` timing case failed in both full runs and passes alone.
- **F11 — non-blocking.** `doctor.test.sh` failed in the full run on its `git-identity` check and passes alone; the identity is set here. Not this change's.
- **F5 — non-blocking, `/codeo:implement`'s.** `scripts/meta.sh:351-359`: a sandbox with no marker is told "this is a host checkout" and loses the `codeo issue <N> --sandbox` hint (also reviewer item 3).
- **F6 — non-blocking, `/codeo:implement`'s.** `scripts/meta.sh:323-327`: a `mktemp` failure is reported as "the host script was not found, did not run or printed nothing".
- **F7 — non-blocking.** No CPU limit row on cgroup v1; the help, header comment and `docs/skills.md` say "the cgroup limits" without "v2 only".
- **F8 — non-blocking.** Image freshness from a directory that is not a clone reports `no-dockerfile: this clone has no .devcontainer/Dockerfile`.
- **F9 — non-blocking.** An explicit record path on a host gets a live table titled "This container, now".
- **F10 — non-blocking.** `fact_pool` trims whitespace where `machine_role` does not.
- **F12 — non-blocking, `/codeo:implement`'s.** `scripts/meta.sh --help` says the stale column's mark covers Host OS, Engine, LAN IP and Wi-Fi without the `none`/`unknown:` exemption, and says that without a readable record it prints one line "then the live table" although an unreadable record prints the line and exits with no live table (`scripts/meta.sh:345-348`).
- **F13 — non-blocking, `/codeo:implement`'s.** `docs/skills.md` "Reads and writes": it still says the markers are read "to word its one-line answer"; the sentence "says whether it is a sandbox (…), a container (…)." is left dangling after the third alternative was removed; the host-checkout sentence omits the leading `No host record: … so this is a host checkout` line.
- **F14 — non-blocking.** `skills/meta/SKILL.md`: the closing block has one step where `docs/handoff.md` asks for two to five.
- **F18 — non-blocking, `/codeo:implement`'s.** `docs/setting-up.md` and `.devcontainer/README.md` say `wifi=none` for "a Linux host" and omit that WSL records an `unknown:` value.

Routing: F1 is blocking and the plan's, so the plan needs a new round; F3 goes into the same round's footprint. The non-blocking `/codeo:implement` items ride the next implement round and need no round of their own.

**Verdict: back to `/codeo:plan`.**

### Round 3 — 2026-12-15

(after implement.md round 3)

Sync: `sync-main: merged origin/main (1 commit(s))` (exit 0); the merge brought #439's pipefail fixture and test changes, `CONTRIBUTING.md`, `tests/cleanup-skill.test.sh`, `tests/image-verify.test.sh`, `tests/pins.test.sh` and `tests/readme.test.sh`, none of which this branch touches.

Behind: merged 1 commit(s) from origin/main before grading

Graded base: 3a444d6ff53c9c0185684fae5ece9e8f79c34c43

Overlap: `overlap.sh 416` printed nothing. `overlap.sh --outside 416` printed nothing.

`scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths: the four `.codeo/416` dossiers, `README.md`, `changelog.d/416.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo-host.sh`).

#### Build

Suite `shell`: `build` is `true`, exit 0.

#### Suites

`bash tests/run.sh` (suite `shell`, whole, on the merged tree): `all cases passed`, exit 0.

Direct checks, this pass: `bash tools/shellcheck.sh` exit 0, no output; `bash scripts/containers.sh --check` exit 0; `bash scripts/meta.sh --help` and `-h` exit 0; `sed 's|@CODENAME@|codeo|g' templates/containers/.devcontainer/codeo-host.sh` is byte-identical to `.devcontainer/codeo-host.sh`; `skills/meta/SKILL.md` has `model: haiku`.

#### Acceptance criteria

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Pool role and host name recorded and shown; old records render cleanly | met | `fact_pool` reads `serve.conf` under `${HOME:-}/@CODENAME@` in the template (rendered per project); `tests/host.test.sh` `t_pool_controller_from_the_default_home`; `tests/containers.test.sh` pins `/shop}` and no `/codeo}` in a `shop` project; `tests/meta.test.sh` `pool_rows_of_an_old_record`, `pool_none_is_a_clean_value`; reviewer's run of a `shop` host checkout shows Pool role `controller`, Pool host `local` |
| 2 | Live container context beside the snapshot | met | `render_live` in `scripts/meta.sh`; `tests/meta.test.sh` live-table cases; reviewer's run in a container |
| 3 | Host checkout prints local facts; container or sandbox without a record keeps its hint | met | `render_host_checkout` and `tests/meta.test.sh` `host_checkout_prints_local_facts`, `no_record_in_a_sandbox_names_issue_sandbox`, `host_checkout_passes_the_project_serve_home` |
| 4 | `source=sandbox` says "this sandbox" in heading, late note and footer | met | `tests/meta.test.sh` `sandbox_source_says_sandbox`, `sandbox_heading_for_a_sandbox_record`; reviewer's run of a late sandbox record |
| 5 | `--help` and `-h` print help, exit 0, not a record file | met | `help_exits_zero_and_is_not_a_record`; both exit 0 in this pass |
| 6 | No ⚠️ on `unknown:` or `none`; wired Linux host without Wi-Fi clean | met | `no_warning_on_none_or_unknown`; `fact_wifi` gives `none` only when `WSL_DISTRO_NAME` is unset and the host is wired-only (`t_wired_wsl_host_does_not_record_wifi_none`) |
| 7 | `/codeo:meta` no longer loads `docs/handoff.md` on `sonnet` for the closing block | met | `skills/meta/SKILL.md` is `model: haiku` with the block written out; `tests/meta-skill.test.sh`; `docs/skills.md` |
| 8 | shellcheck clean, `containers.sh --check` and `tests/run.sh` pass | met | shellcheck exit 0, `--check` exit 0, `tests/run.sh` `all cases passed` in this pass |

#### Documentation check

`docs/skills.md` (meta), `docs/setting-up.md`, `.devcontainer/README.md` and `README.md` (the `/codeo:meta` row) describe what the code does: markers choose the answer, the host-checkout line, the serve home from the project's codename, the WSL rule for `wifi=none` (never `none` on WSL; the network name or an `unknown:` value). No page carries an issue number or "no longer"; the one "now" in the meta page means the live state at the time of the run. `README.md` changes only the `/codeo:meta` row.

#### Review

The Opus reviewer (a fresh dispatch on the criteria and the diff) found no Critical or Important defect. Its four Minor items are findings F19-F22 below.

#### Findings

Every blocking finding from earlier rounds is closed: F1 (blocking in round 1) — fixed by `cdfe087`; F2 (blocking in round 1) — fixed by `ec09b38`; F1 (blocking in round 2) — fixed by `4875303` and `6cdbfb1`. F3, F5, F6, F12, F13 and F18 from round 2 are fixed by `6cdbfb1`, `34355aa` and `26e857a`.

- **F19 — non-blocking, `/codeo:implement`'s.** `scripts/meta.sh:67-68` (the `--help` DESCRIPTION) says "It only reads files, plus that one host script …", but every run also executes the plugin's `role.sh` and `image-check.sh`, runs `git rev-parse`, and a host checkout runs `config.sh get .codename`. Scenario: `meta.sh --help` says files only while a run executes four helpers.
- **F20 — non-blocking, `/codeo:implement`'s.** `scripts/meta.sh:331-335`: outside a checkout with a codename (`cd ~ && meta.sh` on a `shop` controller) no `CODEO_SERVE_HOME` is passed, the plugin's `codeo-host.sh` (rendered for `codeo`) reads `~/codeo/serve.conf`, and the table shows `Pool role | none`. The help and `docs/skills.md` say the serve home "is ~/<codename> from the project's config" without the fallback.
- **F21 — non-blocking.** `fact_pool` trims whitespace from `serve.conf` values and `machine_role` in `codeo-pool.sh` does not (the same item as F10 of round 2).
- **F22 — non-blocking, `/codeo:implement`'s.** `.devcontainer/README.md` (the `Likely stale` paragraph) lists the marked rows without saying the mark is skipped on `none` and `unknown:` values, which `docs/skills.md` and the `--help` text do say.
- **Carried from round 2, unchanged and non-blocking:** F7 (no CPU limit row on cgroup v1; docs do not say v2 only), F8 (Image freshness outside a clone), F9 (an explicit record path on a host is titled "This container, now"), F10 (as F21), F14 (the closing block has one step), and the load-dependent test failures F4/F11, which did not recur in this pass.

Routing: no blocking finding. F19-F22 and the carried items go to `/codeo:triage`; none is a reason to open another round.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-15 — round 1: back to implement · cost: codeo 1.1.1 · 31m · opus-5-5 278k in + 3.5M cached / 21k out · sonnet-5-5 185k in + 2.8M cached / 7k out · time: model 21m52s · tools 8m41s · network 0m00s · engineer 0m00s · idle 0m00s · wall 30m33s · on linux-x86_64
- 2026-12-15 — round 2: back to plan · cost: codeo 1.1.1 · 32m · opus-5-5 353k in + 3.3M cached / 23k out · sonnet-5-5 40k in + 3.9M cached / 9k out · time: model 13m22s · tools 3m24s · network 0m00s · engineer 15m46s · idle 0m00s · wall 32m32s · on linux-x86_64
- 2026-12-15 — round 3: clear, forward to close · cost: codeo 1.1.1 · 10m · opus-5-5 335k in + 4.9M cached / 20k out · sonnet-5-5 238k in + 1.1M cached / 5k out · time: model 9m47s · tools 0m42s · network 0m00s · engineer 0m00s · idle 0m00s · wall 10m29s · on linux-x86_64
