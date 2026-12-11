# Issue #340 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/340 |
| Branch | `chore/340-release-v1-1-1-main` |
| Owner | kbajpai |
| Updated | 2026-12-11 |

## Where this stands

Part 1 of the plan (Tasks 1-7) is built and builds. Part 2 (Tasks 8-12: the release PR, the merge, `publish`, the proofs, the rebuild) runs after this branch's pull request merges. Round 2 fixed the five findings of `qc.md` round 1. Next: `/codeo:qc`.

## Questions

None.

## Notes

- 2026-12-11 — promised, not filed (the engineer's Q2 pick; for `/codeo:triage`): the agy paragraphs of `docs/setting-up.md` and `docs/quickstart.md` name only qc, plan, issue and triage and say nothing of the init, implement and wiki roles; `docs/extension-points.md` says a skill follows an overlay point's text but `issue/start-section` text is copied as data; `docs/clock.md` internals (bucket rules, compare skip messages) were only spot-checked against `clock.sh`.
- 2026-12-11 — promised, not filed: `tests/home-launch.test.sh`, `codeo-pool.test.sh` and `home-guard.test.sh` fail with "sleep process(es) left behind" when two suites share the machine; this is #338's failure and it is #338's to fix.

## Outcome

- **Built (Tasks 1-7, plan `docs/plans/2026-12-11-release-v1-1-1-340.md`):**
  - Task 1: `changelog.d/293.md`, `312.md`, `314.md` carry one identical `containers.sh --force` clause; `326.md` widens `Config schema:`; `244.md` and `326.md` gain `Shared state:` lines. Assembled on a copy, the v1.1.1 section has each header once.
  - Task 2: `docs/skills.md` (cleanup reads no one-segment branches), `docs/home-checkout.md` (nine guarded skills), `/codeo:wiki` added to the home-skill lists in `.devcontainer/README.md`, `docs/setting-up.md`, `docs/container-templates.md` and `docs/troubleshooting.md`, the `-<8 hex>` serve-volume suffix, and `prepare`'s single-key refusal in `docs/release-checklist.md`.
  - Task 3: `docs/skills.md` and `skills/doctor/SKILL.md` say twenty checks plus six (`wiki` added).
  - Task 4: `docs/first-workflow.md` (time tables, agy cue at issue and plan, `agy map`, `agy tests`, the wiki offer at close) and `README.md` (init and implement rows, `docs/wiki.md` link; 79 lines).
  - Task 5: `docs/setting-up.md` (WSL1, `CODEO_POOL_TIMEOUT`), `docs/troubleshooting.md` (host that records another login, `spec tests refused` entry, exit 14/15 causes, entry counts 39 and 26), `docs/updating.md` and `.devcontainer/README.md` (the download time limits).
  - Task 6: `docs/dossier.md` (agy map and tests notes), `docs/handoff.md` (`review.sh` callers), `docs/home-checkout.md` and `docs/container-templates.md` (no `wiki` role-guard seed).
  - Task 7: the dry run, below.
- **Documentation pages changed:** the pages above; no wiki module.
- **Build result:** `.suites[].build` for the `shell` suite is `true`; it passes.
- **Task 7 results:**
  1. `release.sh prepare v1.1.1` on a clone of the branch tip exited 0, and `bash tests/run.sh` on that release commit ended `all cases passed`.
  2. `bash tests/run.sh` on the branch first failed `release.test.sh` (`publish_notes_are_the_changelog_section`): the 326 `Shared state:` line held the text `## Context map`, which the test rejects in release notes. Fixed in `5d8749c` by writing `Context map`; `release.test.sh` and `changelog.test.sh` then pass. The same run failed three sleep-counting tests (`home-launch`, `codeo-pool`, `home-guard`) because two suites ran at once; each passes alone. The whole branch suite was not re-run after the fix; the suite on the prepared release copy of the fixed tip passed in full.
- **Deviations from the plan:** Task 1's `Shared state:` wording for `244.md` names `clock.sh run` and the `time: unavailable` form (checked against `clock.sh`); `.devcontainer/README.md:637` got the `/codeo:wiki` addition too (the same list); Task 5 corrected the doctor-section entry count to 26, which the page's own entries give; the 326 line lost its `## ` marker (above). The `skill:doctor` lease is held by #340 and is released with the lock at close.
- **Not environment work:** no `environment.resource` is configured; no deploy.

### Round 2

2026-12-11
(send-back from qc.md round 1)

Each of the five findings was checked against the file and the code, and each held.

- **F1 (blocking):** `docs/troubleshooting.md` — a blank line before the `spec tests refused` entry, so it renders as an entry and not inside the previous Fix bullet; no count changed.
- **F2:** `docs/home-checkout.md` — eight of the nine guarded skills, all but `wiki`, have a seed `## role-guard` section a `--containers` project gets; this repository's own overlays also carry `wiki`.
- **F3:** `changelog.d/326.md` — the `Shared state:` line puts the `agy map` and `agy tests` not-run and declined lines under Notes of `init.md` and `implement.md`, and `agy spec tests landed:` under `Where this stands` of `implement.md`; it carries no heading marker.
- **F4:** `docs/dossier.md` — the "agy map and tests notes" item adds `agy map declined by the engineer` and `agy tests declined by the engineer` (written on a declined manifest and, for tests, on a rejected diff), checked against `skills/init/SKILL.md` and `skills/implement/SKILL.md`; the same lines are in the `326.md` line.
- **F5:** `docs/updating.md` and `.devcontainer/README.md` — "every download `codeo` makes" waits at most 10 seconds to connect and 60 in all (`fetch_curl`); `.devcontainer/codeo.1` already says so.
- **Build result:** the `shell` suite's build is `true`; it exits 0. The tests for the changed pages (`readme`, `links`, `changelog`, `release`, `dossier-check`, `review-docs`) each ended `all cases passed`; the full suite is `/codeo:qc`'s.
- **Deviations from the plan:** none. No environment work.

## Log

- 2026-12-11 — built: Tasks 1-7 of docs/plans/2026-12-11-release-v1-1-1-340.md · cost: codeo 1.1.0 · 40m · sonnet-5-5 346k in + 12.9M cached / 48k out
- 2026-12-11 — round 2: fixed qc.md round 1 findings F1-F5 · cost: codeo 1.1.0 · 4m · sonnet-5-5 73k in + 1.4M cached / 6k out
