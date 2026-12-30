# Issue #735 — qc

| | |
|---|---|
| Issue | [#735](https://github.com/kbajpai/codeo/issues/735) |
| Branch | `docs/735-docs-complete-doctor-warning-rows` |
| Updated | 2026-12-30 |

## Where this stands

Round 1 is clear. Next: `/codeo:close`.

## Questions

None.

## Notes

- The pre-existing gaps the reviewer named (`plugin.sha` documented as optional, the `## doctor` check counts, the `git-identity` troubleshooting entry) are already recorded as follow-ups under the Notes of `plan.md` and `implement.md`; they are not findings against this diff.

## Outcome

### Round 1 — 2026-12-30

Reviewed `154349b41707670276fb2be3f65718b718c496e5`.

Graded base: 8443b60dcc5d6e584153c216af8453a624e1eb38

- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main`.
- `overlap.sh 735` and `overlap.sh --outside 735`: exit 0, no output.
- `scope.sh origin/main HEAD`: `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true` (each "needed for unclassified paths": the dossier files, `CONTRIBUTING.md`, `changelog.d/735.md`). No `deploy=` line; no environment is configured.

#### Commands

| Command | Result |
|---|---|
| each suite's `build` (`true`) | exit 0 |
| `bash scripts/containers.sh --check` | exit 0, `containers: ok …` lines |
| `bash tools/shellcheck.sh --check-host && bash tools/shellcheck.sh` | exit 0 (29s) |
| `bash tests/run.sh` | exit 0 (243s), `all cases passed` |
| `bash tests/mac-check.sh` | exit 0 (89s), `run.sh: files 31`, `all cases passed`, `mac-check: suites ok (89s)` |

#### Acceptance criteria

| Criterion | Verdict | Settled by |
|---|---|---|
| The ⚠️ list in `docs/skills.md` names every row `scripts/doctor.sh` can report as unverified. | met | every `report unverified <row>` and variable-status `report` name checked against the list's sentence: 23 rows, 23 `ok`, none `MISSING` |
| The **plugin-allow** entry in `docs/troubleshooting.md` covers the timed-out or unanswered lookup. | met | the entry quotes both messages of `scripts/doctor.sh` lines 571 and 575 |
| The sentence in `CONTRIBUTING.md` says the guard covers SSH started by `git`. | met | "so SSH that `git` starts never contacts a real host … The guard does not cover a direct `ssh` call." |
| The existing test suites pass. | met | the four suite commands above, each exit 0 |

#### Documentation check

The diff changes no behavior. The three pages are the change; `troubleshooting.md#checks-from-codeodoctor` resolves to the heading at line 357; the added lines carry no "now", "no longer" or issue number. `changelog.d/735.md` appears in `tools/changelog.sh cat`. No invariants file, overlay rules or wiki module.

#### Review

- F1 — non-blocking, `/codeo:plan`'s. `docs/skills.md` `## doctor`, the `ruleset` entry: only the third condition names a gate mode. The missing-integration-id warning occurs only under a local `gate.mode` with no `gate.appId`, and the strict-policy warning only under a non-local one (`scripts/doctor.sh` 1017-1078). The entry says what the plan says.
- F2 — non-blocking, `/codeo:implement`'s. `CONTRIBUTING.md` `## Tests`: the exceptions name overriding and `env -i` but not unsetting `GIT_SSH_COMMAND` alone, which `tests/doctor-3.test.sh`, `tests/cmd-mode.test.sh` and `tests/wiki.test.sh` do.

The reviewer (opus) reported no Critical or Important finding. No `/codeo:issue` call was made.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-30 — round 1: clear, 2 non-blocking findings · cost: codeo 1.14.0 · 7m · opus-5-6 382k in + 1.4M cached / 11k out · sonnet-5-6 39k in + 831k cached / 3k out · time: model 6m33s · tools 0m05s · network 0m00s · engineer 0m00s · idle 0m00s · wall 6m38s · on macos-arm64
