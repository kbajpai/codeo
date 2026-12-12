# Issue #351 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/351 |
| Branch | `fix/351-fix-leftovers-clock-time-buckets` |
| Owner | kbajpai |
| Updated | 2026-12-12 |

## Where this stands

Round 1 is clear. Six non-blocking findings are recorded below. The next step is `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-12 — the classifier unquotes a quoted `…github.sh` before blanking quotes, so a quoted string holding a separator and ending in `github.sh` (a commit message, say) counts as network; `compare`'s hint is appended to every `github.sh` failure, its temp file has no trap and its reason can span lines; `$( )` inside double quotes and local MCP servers are not in Limits; worth a follow-up issue.

## Outcome

### Round 1 — 2026-12-12

Graded base: 31386b5632dd4339ba947b16a0a669307966df8b
Behind: merged 2 commit(s) from origin/main before grading

**Scope.** `git diff origin/main...HEAD --stat`: 23 files changed, 319 insertions(+), 28 deletions(-), of which `.codeo/351/*` are dossiers. `overlap.sh 351` printed nothing (exit 0), and `overlap.sh --outside 351` printed nothing (exit 0): no file outside the footprint. `scope.sh origin/main HEAD` printed `suite.shell=true` (it named `.codeo/351/*` and `changelog.d/351.md` as unclassified paths). No shared environment is configured.

**Build.** The `shell` suite's build command is `true`: exit 0.

**Tests.** `bash tests/run.sh` on the merged tree (after `sync-main` brought in #336 and #338): `all cases passed`, exit 0.

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | A chained command with a `git`, `gh` or `curl` segment adds that segment's time to the network bucket; a test covers it | met | `lib/clock.jq` `network($c)` splits at `&&`, `||`, `;`, `|`, `&`, newline, `$( )` and backticks; fixtures `network-chain-fetch`, `network-chain-pipe`, `tools-chain`, `tools-quoted-semicolon` in `tests/fixtures/clock/expected.tsv`, run by `tests/clock.test.sh`. The whole call is attributed to network, written down as an over-count limit |
| 2 | `docs/clock.md` and the five `SKILL.md` table steps agree on which exits take a snapshot | met | `docs/clock.md:180` states one rule; each `SKILL.md` table step now reads "the same snapshot the exit's Log line used, taken right before that line"; the lists of exits without a clock match (init's wider list, role-guard or lock stops in the other four); `tests/clock-skills.test.sh` asserts the old clause is gone |
| 3 | `compare` run without `--file` outside a configured project prints why it cannot read the issue | met | `scripts/clock.sh` `compare` prints `github.sh`'s own reason and a hint naming `.codeo/config.json` and `--file`; `tests/clock.test.sh` runs it in a no-project scratch directory |
| 4 | `docs/clock.md` and `docs/benchmark-issue.md` no longer say `compare` works from anywhere | met | `grep -n -i anywhere docs/clock.md docs/benchmark-issue.md` prints nothing; both pages say `compare` without `--file` needs `.codeo/config.json` |
| 5 | The moved-machines behaviour for same-tag hosts is fixed with a test or written down as a limit | met | `docs/clock.md` Limits: hosts sharing an `<os>-<arch>` tag are not told apart, and hostless runs share the `unrecorded` column |
| 6 | `bash tests/run.sh` passes | met | the run above: `all cases passed`, exit 0 |

**Documentation.** `docs/clock.md` (the Network row and bullet, the benchmark paragraph, the exits-without-a-clock rule, the Limits) and `docs/benchmark-issue.md` describe what the system does; none carries an issue number or "now"/"no longer". The plan named no wiki page and none exists. No overlay documentation rules are configured.

#### Review

Claude only (no cue), on opus. Its verdict, quoted: ready to merge with fixes, no Critical or Important findings.

- F1 (non-blocking) — `lib/clock.jq:46`: the unquote of a quoted `…github.sh` runs before quotes are blanked, and `[^"]*` spans separators, so `git commit -m "docs: tidy; scripts/github.sh"` and `echo "see x; github.sh"` count as network. Verified here by running the classifier: both print `true`. It makes `docs/clock.md`'s "separators inside quotes do not split" untrue for that shape. `/codeo:implement`'s: the code does not do what the doc says. Fix to consider: limit the unquote to a path with no blanks or separators, with a tools fixture.
- F2 (non-blocking) — `lib/clock.jq:46-47`: `$( )` inside double quotes (`N="$(gh pr view …)"`) is blanked with the quote and counts as tools, though the doc lists `$( )` as a split point. Not a regression, and no `SKILL.md` uses the form. `/codeo:implement`'s: handle it or add a Limits line.
- F3 (non-blocking) — `docs/clock.md:34,42`: every `mcp__*` call counts as network, local MCP servers included, and `WebSearch` is left out; Limits does not say so. `/codeo:implement`'s: add a Limits line and decide on `WebSearch`.
- F4 (non-blocking) — `scripts/clock.sh:369-371`: the config hint is appended to every `github.sh` failure, including auth and network failures. The real reason comes first. `/codeo:implement`'s.
- F5 (non-blocking) — `scripts/clock.sh:369-385`: the `gh_err` temp file is not removed on other exits under `set -euo pipefail` or on a signal; add `trap 'rm -f "$gh_err"' EXIT`. `/codeo:implement`'s.
- F6 (non-blocking) — `scripts/clock.sh:371`: `$reason` is the whole stderr, so a multi-line `gh` error prints several lines; the renamed test dropped its line-count check. `/codeo:implement`'s.
- Nit — `docs/benchmark-issue.md:29` still opens "On any machine"; the next paragraph adds the config requirement, so it does not contradict. Not a finding.

Set aside by the reviewer, not findings: commands that start with an env prefix, `timeout`, `if`, `(`, `{` or `sudo` (unchanged from before); a heredoc body line starting like a network command (written down in Limits); `<<-` heredocs and escaped quotes in double quotes (limits shared with the old code); init's step-11 `lock already taken` exit against the "lock stop" wording (unchanged by this diff).

**Routing.** No blocking finding: the change meets all six criteria. The six non-blocking findings are recorded and go to `/codeo:triage` after the merge; they do not send the change back.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-12 — qc round 1: clear, 6 non-blocking · cost: codeo 1.1.1 · 13m · opus-5-5 236k in + 3M cached / 19k out · sonnet-5-5 145k in + 855k cached / 5k out · time: model 12m38s · tools 0m08s · network 0m00s · engineer 0m06s · idle 0m00s · wall 12m52s · on linux-x86_64
