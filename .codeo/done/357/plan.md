# Issue #357 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/357 |
| Branch | `feat/357-strip-host-credentials-agy-s` |
| Updated | 2026-12-12 |

## Where this stands

Planned and approved. No question was raised. The plan is `docs/plans/2026-12-12-strip-agy-environment-357.md` (unstaged, awaiting the engineer's commit). Next: `/codeo:implement`.

## Questions

None.

## Notes

- 2026-12-12 — explored read-only: `scripts/review.sh` (`status` line 129 runs `timeout 20 "$command" usage` with the whole environment; `run` lines 633-640 strip only `CODEO_*` and `OLDPWD`; the argument list at 617-620 has no `--disable-slash-commands`), `tests/fixtures/agy/help.txt` (lists the flag), `tests/fixtures/agy/stub-agy.sh` (`AGY_STUB_ENV_DUMP` is written only on a print run, so `status` cannot be observed yet), `tests/review-docs.test.sh` (requires the page to say `inherits the session`, which the change makes false).
- 2026-12-12 — checked against today's script: the seven points (qc, plan, issue, triage, wiki, map, tests) all run to exit 0 with the stub invocations the plan's Task 2 test uses.
- 2026-12-12 — decisions taken without a question, each open to the engineer at the gate: prefixes `CODEO_`, `CLAUDE_`, `ANTHROPIC_` plus the four exact GitHub token names plus `OLDPWD`; `CLAUDECODE` and other lookalikes stay; no config key for extra names; `status` still runs agy in the caller's working directory (not in the criteria; #355 owns `status`'s other defect).
- 2026-12-12 — skills: `superpowers:brainstorming` and `superpowers:writing-plans` used; `engineering:system-design` and `engineering:architecture` not called (no new component and no technology choice: the strip-or-allow-list choice was made at intake).
- 2026-12-12 — other workflows in flight: #363 (`fix/363-make-no-jq-cases-tests`, kbajpai) is at `init` with no footprint and no changed files, so there is nothing to compare yet; `overlap.sh` runs once this plan's footprint is written. Draft footprint: `scripts/review.sh`, `tests/review.test.sh`, `tests/review-docs.test.sh`, `tests/fixtures/agy/stub-agy.sh`, `docs/review-engine.md`, `changelog.d/357.md`, the plan file; no wiki page; no exclusive resource (nothing under `skills/**` or `tests/*-skill.test.sh`).
- 2026-12-12 — no agy review asked for in this invocation.

- 2026-12-12 — plan approved by the engineer.


## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-12-strip-agy-environment-357.md` (unstaged, awaiting the engineer's commit) |
| Shape | an executable plan under `docs/plans/`, three checkbox tasks each with its proof command; no reference doc (`docs/review-engine.md` is updated by Task 3) |

**Decisions.** One helper, `agy_env_strip`, in `scripts/review.sh` is the only list of what agy is not handed; `run` and `status` both start agy through `env "${agy_strip[@]}"`. Named strip (intake Q1): every `CODEO_*`, `CLAUDE_*` and `ANTHROPIC_*` variable, `GH_TOKEN`, `GITHUB_TOKEN`, `GH_ENTERPRISE_TOKEN`, `GITHUB_ENTERPRISE_TOKEN` and `OLDPWD`; lookalikes such as `CLAUDECODE` and `GH_TOKEN_EXTRA` stay. `--disable-slash-commands` is one fixed element of `run`'s argument list. The stub's `AGY_STUB_ENV_DUMP` now also writes on the `usage` probe so `status` can be tested.

**Rejected.** A strict allow-list (out of scope, may drop a variable agy needs, #342 may make it moot); a second inline strip in `status` (two lists to keep equal); a config key for extra names (YAGNI).

**Documentation the plan changes.** `docs/review-engine.md` (flow diagram, scratch directory, Privacy, Limits incl. line 215), `tests/review-docs.test.sh` (pins the new wording), and the fragment `changelog.d/357.md`. No wiki module.

**Open.** Nothing. No intake question was resolved here, no `/codeo:issue` filed; `engineering:system-design` and `engineering:architecture` were not called (no new component, no technology choice). No agy review was requested. `status` still runs agy in the caller's working directory (not in the criteria; #355).


### Footprint

```
files:      scripts/review.sh, tests/review.test.sh, tests/review-docs.test.sh, tests/fixtures/agy/stub-agy.sh, docs/review-engine.md, changelog.d/357.md, docs/plans/2026-12-12-strip-agy-environment-357.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-12 — draft at the review gate, no questions raised · cost: codeo 1.1.1 · 4m · fable-5-2 139k in + 1.8M cached / 24k out · time: model 3m54s · tools 0m15s · network 0m00s · engineer 0m00s · idle 0m00s · wall 4m09s · on linux-x86_64
- 2026-12-12 — planned: docs/plans/2026-12-12-strip-agy-environment-357.md · cost: codeo 1.1.1 · 15m · fable-5-2 143k in + 2.1M cached / 26k out · sonnet-5-5 139k in + 178k cached / 2k out · time: model 4m27s · tools 0m22s · network 0m00s · engineer 10m35s · idle 0m00s · wall 15m24s · on linux-x86_64
