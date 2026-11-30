# Issue #243 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/243 |
| Branch | `feat/243-show-codeo-meta-s-host` |
| Owner | kbajpai |
| Updated | 2026-11-29 |

## Where this stands

Branch `feat/243-show-codeo-meta-s-host` cut off `main` at `0d9592f25c560b4080a61926cadc03aefca4f75a`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/243 — Show /codeo:meta's host record and /codeo:doctor's checks as Markdown tables |
| State | open · labels `enhancement`, `priority: low` |
| Branch | `feat/243-show-codeo-meta-s-host` off `main` at `0d9592f` |
| Board | Ready → In progress |

**Problem.** `scripts/meta.sh` prints 13 host facts as `Label: value` lines plus a staleness paragraph, and `scripts/doctor.sh` prints one `ok|fail <check>: <detail>` line per check. Both are reported verbatim in chat, where a Markdown table is quicker to read. `/codeo:meta` becomes a table `Fact | Value | Likely stale`; `/codeo:doctor` becomes `Check | Status | Detail` with ✅/❌, behind a new opt-in flag because `scripts/codeo-init.sh:252` and the tests read doctor's plain lines. Display only: the `~/.codeo-host` record is unchanged.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `/codeo:meta` on a normal record shows a three-column Markdown table `Fact | Value | Likely stale` with all 13 facts, in today's order.
- [ ] LAN IP, Wi-Fi, Host OS and Engine are marked in `Likely stale`, and no other row is.
- [ ] The meta staleness paragraph is gone, and a one-line "snapshot, not a live reading" note remains.
- [ ] A late record (`after_creation=yes`) keeps its heading and warning outside the table and shows `Recorded by` as a row.
- [ ] The no-record and unreadable-record cases of `/codeo:meta` print their current messages unchanged, with no table.
- [ ] `/codeo:doctor` shows a `Check | Status | Detail` table with one row per check, ✅ for each passing check and ❌ for each failing one.
- [ ] `doctor.sh` run without the flag prints the same `ok|fail` lines as today, and `scripts/codeo-init.sh` output is unchanged.
- [ ] `doctor.sh` exits non-zero when a check fails, with or without the flag.
- [ ] A meta value or a doctor detail containing `|` renders as one cell.
- [ ] `tests/meta.test.sh`, `tests/meta-skill.test.sh` and `tests/doctor.test.sh` pass with the new formats, and `docs/skills.md`, `README.md` and the changelog describe the tables where they describe the output.

**Out of scope.** The host record file `~/.codeo-host`, `codeo-host.sh` and the launchers that write it; a plain-text or alternate output mode for `meta.sh`; new facts or new checks, or changes to how they are captured or decided; any other skill's output, including `/codeo:setup`'s.

**Open at intake.** The exact wording, the "likely stale" marker and column widths are left to `/codeo:plan` (the issue's example output is illustrative only).

## Log

- 2026-11-29 — initialized: branch feat/243-show-codeo-meta-s-host off main at 0d9592f · cost: 1m · sonnet-5-5 47k in + 509k cached / 4k out
