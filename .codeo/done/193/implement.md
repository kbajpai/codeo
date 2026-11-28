# Issue #193 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/193 |
| Branch | `docs/193-close-179-182-qc-leftovers` |
| Updated | 2026-11-28 |

## Where this stands

All eight tasks of `docs/plans/2026-11-28-close-179-182-qc-leftovers-193.md` are built, reviewed and committed; the build passes. Next: `/codeo:qc`.

## Questions

None.

## Notes

The base branch was already merged in (`sync-main.sh`: nothing to merge), and `overlap.sh 193` printed nothing at the start of the round.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-11-28-close-179-182-qc-leftovers-193.md` |
| Build | `shell` suite `build` (`true`) exits 0; `bash tests/run.sh` also ended `all cases passed` after every task (the full suites are `/codeo:qc`'s to grade) |
| Environment | none configured: no lease, no deploy |

**Built**, one commit per task, each reviewed by a fresh reviewer before the next started, then one whole-branch review (Ready to merge: yes):
- Task 1 (`2063d52`): the stuck-lock entry says "the branch `HEAD` is on" and "more than one `init.md` names the branch (…archived…)"; the `lock-entry` check splits sentences with `awk` (`sentences`, `sentence_with`) and its `/codeo:init #<N>` pin is scoped to the `found 0` sentence.
- Task 2 (`2c97f9e`): Start here step 6 covers a review send-back and the background watch.
- Task 3 (`eaee217`): the README's *Updating* superpowers sentence says to restart; `docs/home-checkout.md` reads "on any exit other than 0 and 1"; both pinned.
- Task 4 (`20e4b52`): `README.md` names all six checks doctor skips on an unusable config (`codename`, `gh-scopes`, `board`, `ruleset`, `suites`, `containers`); a new `doctor-skips` check reads the names out of `scripts/doctor.sh`.
- Task 5 (`a6eb7f3`): `setup_layout_problems` catches tab-indented and lazy-continuation lines, with a self-check.
- Task 6 (`cae6820`): `pipefail_hits` (an `awk` in `tests/fixtures/pipefail-safe/hits.awk`) catches the split pipeline, `-F -q`, `--quiet`, `head` and `-m`, and spares `||`, quoted text and comments; proved against `flagged.sh` (6 hits) and `clean.sh` (0), and `tests/readme.test.sh` itself has none.
- Task 7 (`5e772e4`): `t_latest_installed_without_version` uses v1.0.11 and v1.0.12.
- Task 8 (`5875edc`): `changelog.d/193.md`, with F3's omitted items; `CHANGELOG.md` untouched (Q1).
- `44c099b`: a header-comment wording fix from the final review (the `config.` entry in backticks).

**Documentation pages changed:** `README.md` (Start here step 6, the `/codeo:setup` paragraph, the stuck-lock entry, the `config.` entry, the *Updating* superpowers sentence) and `docs/home-checkout.md` (the exit sentence), as the plan's tasks named them. No unplanned page.

**Deviations from the plan, and why:**
- Task 6's `awk` program is a file, `tests/fixtures/pipefail-safe/hits.awk`, not inline: the plan allowed it in a ruling made before the round, because lines inside a multi-line quote are read as code and would trip the guard on its own file. The file is inside the footprint's `tests/fixtures/pipefail-safe/**`.
- Task 6's red step: the old guard found 1 of the 6 flagged forms and flagged 4 clean lines, not the "two of the six" the plan said; the self-check failed for both fixtures, as it should.
- Task 7's proof used a sharper check than the plan's fuzzy count: the function holds no `v1.0.9`.
- Minors accepted from the reviews, none blocking: only the first lazy-continuation line is flagged and the self-check has no numbered, `*` or `+` lazy case; `|&` pipelines and `VAR=x grep -q` are not modelled by the guard; `sentence_with` returns every sentence holding the needle (each current needle matches one); the latest-release install test lists its tags in ascending order, as it did before, so it cannot tell the highest from the last.

No script changed: `git diff --stat origin/main -- scripts lib hooks skills .sbx .devcontainer CHANGELOG.md` prints nothing.

## Log

- 2026-11-28 — implemented: 8 tasks, build passes · cost: 24m · sonnet-5-5 606k in + 19.1M cached / 85k out
