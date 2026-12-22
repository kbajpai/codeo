# Issue #554 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/554 |
| Branch | `fix/554-skip-host-only-gate-probes` |
| Updated | 2026-12-22 |

## Where this stands

Round 1 sent back to `/codeo:implement`: the full suite fails in two files (`doctor-cases.test.sh`, `pipefail-safe.test.sh`), both caused by the new test code. The behaviour, the docs and the independent review are otherwise sound.

## Questions

None.

## Notes

- The implement round ran only `bash tests/run.sh doctor-3`; the two failures live in the suite's meta-tests, which read `tests/doctor-3.test.sh`.

## Outcome

### Round 1 — 2026-12-22

Graded base: 7ec2cf5b876726cb0b16dd57329830cc6242fcef

**Scope.** `scope.sh origin/main HEAD` printed `suite.shell=true` (the unclassified paths were the `.codeo/554/*` dossiers and `changelog.d/554.md`). No `deploy=` line: no environment is configured. The branch already contained `origin/main`, so there was no merge and no `Behind:` line. `overlap.sh 554` printed nothing; `overlap.sh --outside 554` printed nothing.

**Build.** Suite `shell`: `build` is `true`, exit 0.

**Tests.** `bash tests/run.sh` (the suite's `test`, whole): exit 1 in 2m45s, `failed: doctor-cases.test.sh pipefail-safe.test.sh`. Real output:

```
=== FAIL: doctor-cases.test.sh
FAIL every_function_is_a_case_or_a_declared_helper: doctor-3.test.sh: gate_marked is defined but in neither its cases nor its helpers array
=== FAIL: pipefail-safe.test.sh
FAIL pipefail-safe doctor-3.test.sh:1171:     awk '/^## doctor$/{f=1;next} /^## meta$/{f=0} f' "$plugin_root/docs/skills.md" | grep -q 'host-only checks skipped inside a container' || fail "docs/skills.md doctor section does not describe the gate row inside a container" — stop the early-exiting reader: read the file directly, use <(producer) or a here-string, or let it read to the end
FAIL pipefail-safe doctor-3.test.sh:1172:     sed -n 1,70p "$plugin_root/scripts/doctor.sh" | grep -q 'host-only checks skipped inside a container' || fail "doctor.sh header does not describe the gate row inside a container" — stop the early-exiting reader: read the file directly, use <(producer) or a here-string, or let it read to the end
```

`bash tools/shellcheck.sh`: exit 0. Every other test file passed, `doctor-3.test.sh` included.

**Acceptance criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | In a container with `local` / `required` / unreachable host, no `ssh`, row `ok`/⚠️ saying the host-only check was skipped, exit 0 | met | `doctor_gate_in_a_container_skips_the_host_probes` (all three markers, plain and markdown; the `ssh` stub log stays empty); `scripts/doctor.sh:1033-1035` |
| 2 | In a container, an invalid mode, invalid `gate.*` setting or unusable user `gate.json` still `fail gate` | met | `doctor_gate_in_a_container_still_validates_the_settings`; the new `elif` follows the user-file, mode and `gate.sh settings` branches |
| 3 | On the host the full check, `ssh` probe included, still runs and fails a required Mac that does not answer | met | `doctor_gate_on_the_host_still_probes_ssh` (log holds `build-mac true`) and the unchanged `doctor_gate_row_required_mac_unreachable_fails` |
| 4 | The docs and the `doctor.sh` header describe container versus host | met | `docs/gate.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, `docs/skills.md`, `docs/configuration.md` and the header, all with the phrase; two wording defects are non-blocking (F3, F4) |
| 5 | Tests cover valid and invalid configs in a container and the host; `bash tests/run.sh` and `bash tools/shellcheck.sh` pass | not met | `bash tests/run.sh` exits 1 (F1, F2); shellcheck exits 0 |

**Documentation check.** Every page the plan named is changed and says what the code does, in the present tense, with no issue number outside `changelog.d/554.md`. `changelog.d/554.md` exists and `tools/changelog.sh cat` prints the bullet. No diagram changes, as the plan said; `docs/gate.md`'s diagram (how `macHost` resolves) is untouched by the change. Two sentences are not exactly true: F3 and F4.

**Findings.**

- **F1 — blocking, `/codeo:implement`'s.** `tests/doctor-3.test.sh` defines the helper `gate_marked`, which `tests/doctor-cases.test.sh` (`every_function_is_a_case_or_a_declared_helper`) requires to be a listed case or named in the file's `helpers=( … )` array. Root cause: the plan's Task 1 added a function without declaring it, and the implement round ran `doctor-3` alone, so the meta-test never ran. The code does what the plan says; the plan did not mention the array, so the fix is the implementer's: declare the helper.
- **F2 — blocking, `/codeo:implement`'s.** `tests/pipefail-safe.test.sh` rejects `doctor-3.test.sh:1171` and `:1172` (`doctor_gate_docs_describe_the_container_skip`): `awk … | grep -q …` and `sed -n 1,70p … | grep -q …` are pipelines whose reader exits early, which fails under `set -o pipefail`. Root cause: the Task 3 code (plan text and the controller's ruling for the header range) used a producer piped into `grep -q`; the repository's rule is to read the file directly, use `<(producer)` (as `doctor_gate_docs_name_the_row` does) or a here-string. Implementer's: the plan said what to assert, not how to read it.
- **F3 — non-blocking, `/codeo:implement`'s (source: claude).** `docs/skills.md` (doctor section, the list of rows that can be ⚠️): `gate` (an advisory Mac that does not answer, or any gate row inside a container) is untrue: inside a container an invalid mode, invalid setting or unusable user file is still ❌. It should say a gate row with valid settings inside a container.
- **F4 — non-blocking, `/codeo:implement`'s (source: claude).** `docs/troubleshooting.md` (**gate.**): `is ⚠️ (plain text ok) and exits 0` reads as if all of doctor exits 0; it should say the row does not fail doctor.
- **F5 — non-blocking, `/codeo:implement`'s (source: claude).** The `scripts/doctor.sh` header names `CODEO_DOCKERENV`, `CODEO_CONTAINERENV` and `CODEO_SANDBOX_MARK` as if setting the variable were the test; what is tested is that the file each points at exists (defaults `/.dockerenv`, `/run/.containerenv`, `${HOME}/.codeo-sandbox`). Cosmetic.
- **F6 — non-blocking, no owner action required (source: claude).** Minor review notes on the tests: the missing-`flock` case's comment says it covers the `setsid --wait` and pin probes, which it covers only by structure; the default `${HOME}/.codeo-sandbox` path is never exercised because every case overrides the marker. Recorded, not routed.

An earlier transient `doctor-3` failure reported by the implement round did not reproduce: `doctor-3.test.sh` passed in this pass's full suite and in the reviewer's direct run.

**Review (independent, opus, one reviewer, no agy).** Reviewed the diff against the criteria and invariants (none configured), read-only. No Critical and no Important finding; Minor findings F3, F4, F5 and F6 above. It confirmed the ordering (`gate.sh settings` needs no host tool, so a container missing `flock` is not failed early), that the marker defaults match the `host-service`, `tools` and `image` rows, that a user whose own mode is `github` still gets no row, that the existing host cases are not affected by the suite itself running in a container (the fixture points all three markers at absent paths), and that each container test fails without the `elif`. Its verdict in plain text: ready to merge with fixes (minor documentation wording). It declined to judge: a gatekeeper that is itself a container (out of scope: running `codeo gate` in a container), `~/.ssh` mounting and `scripts/gate.sh` (out of scope), and the changelog's wording.

**Routing.** Two blocking findings, both the implementer's: declare `gate_marked` as a helper in `doctor-3.test.sh`'s `helpers` array, and rewrite the two docs-case pipelines without an early-exiting reader. Fix F3-F5 in the same round. Then run the whole `bash tests/run.sh` before handing back, since the two failing files only show there.

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-22

Graded base: 7ec2cf5b876726cb0b16dd57329830cc6242fcef

**Scope.** `scope.sh origin/main HEAD` printed `suite.shell=true` (unclassified paths: the `.codeo/554/*` dossiers and `changelog.d/554.md`); no `deploy=` line, no environment configured. The branch already contained `origin/main` (no merge, no `Behind:` line). `overlap.sh 554` and `overlap.sh --outside 554` printed nothing. The diff against `origin/main` is 14 files (`git diff origin/main...HEAD --stat`: 630 insertions, 8 deletions), the same footprint as round 1 plus nothing new.

**Build.** Suite `shell`: `build` is `true`, exit 0.

**Tests.** `bash tests/run.sh` (the suite's `test`, whole): exit 0 in 2m47s, output `all cases passed`. `bash tools/shellcheck.sh`: exit 0.

**Acceptance criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | In a container with `local` / `required` / unreachable host, no `ssh`, row `ok`/⚠️ saying the host-only check was skipped, exit 0 | met | `doctor_gate_in_a_container_skips_the_host_probes` (all three markers, plain and markdown, `ssh` stub log empty); `scripts/doctor.sh:1033-1035` |
| 2 | In a container, an invalid mode, invalid `gate.*` setting or unusable user `gate.json` still `fail gate` | met | `doctor_gate_in_a_container_still_validates_the_settings`; the new `elif` follows the user-file, mode and `gate.sh settings` branches |
| 3 | On the host the full check, `ssh` probe included, still runs and fails a required Mac that does not answer | met | `doctor_gate_on_the_host_still_probes_ssh` and the unchanged `doctor_gate_row_required_mac_unreachable_fails` |
| 4 | The docs and the `doctor.sh` header describe container versus host | met | `doctor_gate_docs_describe_the_container_skip` and reading each page; every edit checked against the code by the reviewer and by me |
| 5 | Tests cover valid and invalid configs in a container and the host; `bash tests/run.sh` and `bash tools/shellcheck.sh` pass | met | the five new `doctor-3` cases; whole suite exit 0; shellcheck exit 0 |

**Documentation check.** Every page the plan named is changed and says what the code does, in the present tense; none carries an issue number or "now" outside `changelog.d/554.md`. Round 1's wording defects (F3, F4, F5) are fixed in the tree: `docs/skills.md` now reads "valid settings inside a container, where the host probes are skipped", `docs/troubleshooting.md` says the row "does not make doctor fail", and the header names the files the variables point at. No diagram changes, as the plan said. `overlay.sh qc wiki-rules` and `invariants-extra` printed nothing (exit 3: no project rules).

**Findings.**

- F1 (blocking in round 1) — fixed by `6683036` (`gate_marked` declared in `helpers`).
- F2 (blocking in round 1) — fixed by `6683036` (`<(producer)` instead of a pipe into `grep -q`).
- F3, F4, F5 (non-blocking in round 1) — fixed by `e4e7440`.
- F7 — non-blocking, `/codeo:implement`'s (source: claude). `changelog.d/554.md:5`: "failing inside every dev container and sandbox when `gate.macMode` is `required`" overstates the old behaviour; the row failed only when the Mac did not answer ssh (and, whatever `macMode`, when a gatekeeper tool or the pinned `shellcheck` was missing in the container). Wording only.
- F8 — non-blocking, `/codeo:implement`'s (source: claude). `docs/troubleshooting.md:443`: the list of messages that "appear only on the host" omits the `warning: no timeout or gtimeout on PATH` suffix and `ssh is not installed (macMode …)`, which are host-only too. The sentence is not false (the list is not claimed complete).
- F6 from round 1 stands unchanged (test-comment precision; default sandbox marker path untested), recorded and not routed.

**Review (independent, opus, one reviewer, no agy).** No Critical and no Important finding. Minor: F7 and F8. It confirmed: the new branch sits after the user-file, mode and `gate.sh settings` checks and before every host probe; `gate.sh settings` needs no host tool; the marker defaults match the `host-service`, `tools` and `image` rows; the suite running inside a container does not affect the host cases because `tests/fixtures/doctor-lib.sh:146` points all three markers at absent paths; each container test fails without the `elif`; `gate_marked` is in `helpers`, all new cases are in `cases`, and nothing pipes into `grep -q`; every documentation edit is true of the code. Its verdict in plain text: ready to merge. It declined to judge: other rows that use ssh in a container (`host-service`), the sandbox marker alone counting as a container for this row (the issue's intent covers it), and the out-of-scope items (mounting `~/.ssh`, running `codeo gate` in a container, `gate.sh` runtime behaviour).

**Routing.** No blocking finding. F7 and F8 are polish and, on their own, send nothing back; they are recorded for the pull request. No issue was filed by this pass. No shared environment is configured, so there is no lease to release.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-22 — round 1: back to implement (2 blocking) · cost: codeo 1.6.0 · 4m · opus-5-5 288k in + 1.8M cached / 10k out · sonnet-5-5 32k in + 882k cached / 745 out · time: model 3m36s · tools 0m18s · network 0m03s · engineer 0m00s · idle 0m00s · wall 3m57s · on macos-arm64
- 2026-12-22 — round 2: clear · cost: codeo 1.6.0 · 4m · opus-5-5 351k in + 1.6M cached / 11k out · sonnet-5-5 30k in + 852k cached / 257 out · time: model 3m39s · tools 0m03s · network 0m01s · engineer 0m00s · idle 0m00s · wall 3m43s · on macos-arm64
