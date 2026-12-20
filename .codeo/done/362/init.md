# Issue #362 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/362 |
| Branch | `feat/362-spike-record-how-antigravity-agy` |
| Owner | kbajpai |
| Updated | 2026-12-19 |

## Where this stands

Branch `feat/362-spike-record-how-antigravity-agy` cut off `main` at `545109a2f5f17a669183470104032e1a54bbec7a`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-19 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/362 — Spike: record how Antigravity (agy) handles plugins, hooks and transcripts before filing whole-skills-on-agy work |
| State | open · labels `enhancement`, `priority: low`, `agy` |
| Branch | `feat/362-spike-record-how-antigravity-agy` off `main` at `545109a` |
| Board | Ready → In progress |

**Problem.** A review of the agy integration proposed running whole `/codeo:*` skills inside `agy` (a native plugin, a hook adapter for the three guards, host-neutral skills, `agy` transcripts in `usage.sh` and `clock.sh`, a `claude` backend for `review.sh`). Each rests on how `agy` behaves, and most of it is unverified: manifest and `hooks.json` formats, hook payloads, lifecycle events, tool names, the plugin-root variable, the transcript format, how `superpowers` installs. This is a time-boxed spike: it records what a real, signed-in `agy` (and `claude`) does, as fixtures under `tests/fixtures/agy/` with a capture script and a findings document in `docs/plans/`, so the on-hold work can be filed against facts. It builds no adapter, package or backend.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] Every item in Key Requirements has a recorded fixture, or a stated reason it could not be recorded (including any time-boxed or `--print`-unrecordable items).
- [ ] The capture script runs from the repository root, refuses to run when `agy usage` does not exit 0 or when required tools (`timeout`/`gtimeout`, `jq`) are missing, sends no repository content, isolates global plugin-install probes from the engineer's real `~/.gemini/config/`, and removes what it created.
- [ ] The findings document marks every earlier assumption as confirmed, different or not possible, and cites the fixture and the exact `agy` / `claude` version for it.
- [ ] The findings document recommends, for each on-hold item, one of file as written, rewrite or drop, with the reason.
- [ ] The test suite pins the shape of the new fixtures the way it does for the existing ones, and `bash tests/run.sh` passes with no live `agy` or `claude` call.
- [ ] No product code, plugin package or backend is added.

**Out of scope.** Building a hook adapter, an Antigravity plugin package, host-neutral skills, transcript parsing or a `claude` backend; kernel-enforced confinement of `agy` (#342) and the boundary canary's hardening (#346); filing the Phase 2 to 4 issues themselves (the spike only says whether and how).

**Open at intake.** The issue leaves two questions in its own text, frozen as history: how long the spike should run (a suggested box is a single working session, in the priority order of Key Requirements, with anything unfinished listed as not recorded), and that `agy` updated itself between earlier recordings, so each fixture records the exact observed `agy --version` and `claude --version` and the date rather than a version range.

## Log

- 2026-12-19 — initialized: branch feat/362-spike-record-how-antigravity-agy off main at 545109a2f5f17a669183470104032e1a54bbec7a · cost: codeo 1.4.0 · 0m · sonnet-5-5 25k in + 842k cached / 3k out · time: model 0m17s · tools 0m00s · network 0m08s · engineer 0m00s · idle 0m00s · wall 0m25s · on linux-x86_64
