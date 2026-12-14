# Issue #417 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/417 |
| Branch | `fix/417-fix-codeo-doctor-bugs-claude` |
| Updated | 2026-12-14 |

## Where this stands

Q1-Q5 answered (all option (a)). The plan is drafted at `.codeo/417/plan-draft.md` (not committed) and waits for the engineer's approval at the review gate; then it is written to `docs/plans/2026-12-14-fix-doctor-bugs-417.md`, the footprint is committed and checked with `overlap.sh`, and the `skill:doctor` lease is taken. Nothing is open.

## Questions

### Q1 — Which mark do rows that proved nothing get in the `--markdown` table?

**Why it matters:** left open at intake. Today a row that says `cannot verify` shows the same ✅ as a verified pass; that is how the missing `superpowers` plugin went unseen. Two kinds of row are affected, and they are not the same thing. *Unverified* rows are checks that could not judge: `superpowers: cannot verify`, `plugin-pin: cannot verify …`, `plugin-allow: … cannot verify plugin.sha`, `gh-scopes: cannot verify scopes …`, `ruleset-bypass: cannot verify …`, `image: cannot verify …`, `agy: … sign-in not verified`, `wiki: not verified`. *Informational* rows judged and have nothing to require: `plugin-pin: not pinned`, `codename: not set`, `board: no board configured`, `ruleset-tags: not checked, plugin.repo … is another repository`, and the `agy` and `wiki` rows when they do answer. The answer decides how many statuses `report` carries, the table's legend in the skill, and the wording in `docs/skills.md` and `docs/troubleshooting.md`. In every option the plain-text form still prints `ok <check>: …` for these rows and the exit status stays 0, so anything that reads `ok <check>:` is unaffected.
**Options:**
- **(a) ⚠️ for unverified rows only; informational rows keep ✅ (recommended).** One new status (`unverified`). A ⚠️ always means "this check proved nothing here, look at the detail", which is the gap the issue found; a row such as `codename: not set` is a real answer and stays a pass. `agy` and `wiki` show ⚠️ only when their probe could not answer.
- **(b) ⚠️ for unverified rows and ℹ️ for informational rows.** Two new statuses. Nothing that is not a verified requirement shows ✅, at the cost of a table with four marks and a judgement per row about which kind it is.
- **(c) ℹ️ for both kinds.** One new status and a quieter table, but an unverified `superpowers` row reads as a note, not as something to look at.
- **(d) ⚠️ for both kinds.** One new status; a project with no board or no codename then shows warnings it can do nothing about.

**Answer:**
(a) `⚠️` for unverified rows only (`cannot verify` / `not verified`); informational rows with a real answer (`codename: not set`, `no board configured`) keep `✅`. Plain-text `ok <check>:` and exit 0 stay unchanged.

### Q2 — Does `/codeo:doctor` move to `model: haiku`, and does it stop reading `docs/handoff.md`?

**Why it matters:** left open at intake, to be aligned with #416 (`/codeo:meta`, not started). The skill's cost is almost all the mandatory read of `docs/handoff.md` (about 780 lines) to format a three-label closing block around a table the script already wrote. Two tests pin today's text: `tests/closing-block.test.sh` requires every skill to cite `docs/handoff.md → Closing block` and requires `doctor` and `setup` to say "Read the template with the Read tool, not with a Bash command."; no test pins doctor's model. The answer decides the skill's text, that test's change, and what #416 can copy.
**Options:**
- **(a) `haiku`, with the closing block's three labels and its rules written in the skill itself; the citation of `docs/handoff.md → Closing block` stays as a pointer, with "do not read it" (recommended).** The script does all the judging; the skill relays a table and turns each `fail` line into one step, which the failure messages already spell out. `tests/closing-block.test.sh` drops `doctor` from the "Read the template" loop and gains a check that the skill carries the three labels. The cheapest and fastest option.
- **(b) Stay on `sonnet`, block inlined as in (a).** Removes the large read and keeps the stronger model for wording the steps after a failure. Costs more per run than (a) for a relay job.
- **(c) `haiku`, still reading `docs/handoff.md`.** No test or skill-text change beyond the model line, but the read stays and so does most of the token cost.

**Answer:**
(a) `model: haiku`; the closing block's three labels and rules are written into `skills/doctor/SKILL.md`, which keeps the `docs/handoff.md → Closing block` pointer with "do not read it"; `tests/closing-block.test.sh` is updated.

### Q3 — How do the network checks get faster: parallel reads, `--offline`, or both?

**Why it matters:** the issue leaves it to the plan, and its criterion accepts either. A run here took 10 s: `gh api -i user`, the board's `gh project view` and `field-list` per project, the labels, the effective rules, the CODEOWNERS read, the rulesets list and one read per ruleset, `review.sh status`, `wiki.sh status`, and the tag lookup, each waiting for the one before. The answer decides whether the script gains a fetch phase, a flag, or both, and how many rows need an offline wording.
**Options:**
- **(a) Parallel only (recommended).** A fetch phase starts every independent read in the background, each writing its output and exit status to a file in a `mktemp -d` directory, and waits; the checks then run in today's order and read the files instead of calling out, so the rows and their order do not change. The reads that depend on another (each ruleset by id after the list, CODEOWNERS after the rules) run as a second wave. Every run gets faster and no interface is added.
- **(b) `--offline` only.** The network rows print `ok <check>: not checked (--offline)` (with Q1's unverified mark) and the script makes no network call. Simple, but the ordinary run is as slow as today, and the skill's run is the ordinary one.
- **(c) Both.** (a), plus `--offline` skips the fetch phase. Most complete; adds a flag, about fifteen offline row wordings, their tests and their documentation for a case nobody has asked for.

**Answer:**
(a) Parallel reads only: a fetch phase into a `mktemp -d` directory in two waves, the checks then run in today's order. No `--offline` flag.

### Q4 — In a home container, does a host service that does not answer fail doctor?

**Why it matters:** the criterion says doctor "reports host-service/pool reachability under a bounded timeout" and does not say whether silence is a failure. The check would be a new row, `host-service`, printed only inside a container that has `~/.config/codeo-serve` (or `CODEO_SERVE_DIR`), and it would run `.devcontainer/scripts/home-launch.sh ping` under `timeout`. That script already tells three cases apart: exit 0 (a host answered), exit 3 (no service: nothing answered, or ssh is missing), exit 1 (a malformed `client.conf` or `pool.conf`, or the service refused). `/codeo:init` treats exit 3 as "fall back to the manual way", not as an error. The answer decides the row's status per case and so doctor's exit status on a laptop whose host is asleep.
**Options:**
- **(a) Answered is ✅ (naming each host's line); no answer or the bound reached is unverified, exit 0, with the manual fallback named; a malformed or refused configuration fails (recommended).** Matches what `/codeo:init` does with the same three exits: silence costs convenience, not correctness, while a broken `pool.conf` is something to fix.
- **(b) Anything but an answer fails.** Strict: a home container with the service installed is expected to reach it. A sleeping worker then turns the whole table red.
- **(c) Never fails; every case but an answer is unverified.** Fully informational, like `agy` and `wiki` today; a malformed `pool.conf` would pass.

In each option, in a pool, hosts that did not answer are named in the detail while one that answered keeps the row ✅.

**Answer:**
(a) `host-service`: `✅` when a host answers; unverified (`⚠️`, exit 0, naming the manual fallback) when silent or the bound is reached; fails only on a malformed or refused configuration (exit 1).

### Q5 — Which row fails for a malformed `review.agy.*` setting?

**Why it matters:** the criterion asks for a failure that names `review.sh settings`'s diagnostic (for `"timeout": "90"`: `review.agy.timeout must be a positive integer`). Today the `agy` row is documented as "informational and always ok", and a test, `doctor_agy_invalid_settings_never_fail_doctor`, pins exactly the behaviour the issue calls a bug, so that test is rewritten either way. The answer decides which row turns red and what the `agy` entries in `docs/skills.md` and `docs/troubleshooting.md` say.
**Options:**
- **(a) The `agy` row fails, for an invalid setting only (recommended).** `fail agy: review.agy.timeout must be a positive integer` (the diagnostic as `review.sh settings` printed it, without the `codeo: ` prefix). An absent, signed-out or unanswering agy stays as it is today and never fails doctor. The row already prints whenever any `review.agy.*` key is set, so no row is added; the docs change "always ok" to "fails only for an invalid `review.agy.*` setting".
- **(b) A new row, `agy-settings`, printed when any `review.agy.*` key is set; `agy` stays always ok.** Keeps "agy never fails doctor" literally true, at the cost of one more conditional row, a troubleshooting entry and a second row about one optional tool.
- **(c) The `config` row fails.** Puts it with the other config faults, but `config.sh validate` does not judge `review.agy.*` today, so every later row would then print `skipped: config is unusable` over an optional reviewer's setting.

**Answer:**
(a) The existing `agy` row fails for an invalid `review.agy.*` setting only (the diagnostic from `review.sh settings`); an absent, signed-out or unanswering agy never fails. `doctor_agy_invalid_settings_never_fail_doctor` is rewritten.

## Notes

- 2026-12-14 — explored read-only: `scripts/doctor.sh` (915 lines, one sequential pass; `report` at 34-41 knows only `ok` and anything else; the argument check at 19-25 accepts only `--markdown`; `superpowers` at 764 reads `${CODEO_PLUGINS_FILE:-$HOME/.claude/plugins/installed_plugins.json}`; `suites` at 655 takes `${cmd%% *}`; the `agy` block at 779 runs `review.sh settings 2>/dev/null`), `skills/doctor/SKILL.md` (14 lines, `model: sonnet`, "twenty checks … and six"), `scripts/review.sh` (`settings` at 96-116 exits non-zero with one `codeo:` line per bad value), `.devcontainer/scripts/home-launch.sh` (`ping`, bounded per pool host by `CODEO_POOL_TIMEOUT`, unbounded beyond ssh's `ConnectTimeout=5` for a single host), `tests/doctor.test.sh` (1881 lines, a stubbed `gh`; the always-printed line count 20 is pinned at ten places), `tests/readme.test.sh` (the list of the twenty-six row names and the troubleshooting leads), `tests/closing-block.test.sh`, `tests/meta-skill.test.sh` (the doctor section of `docs/skills.md`), `docs/skills.md:371-377`, `docs/troubleshooting.md:299-304`.
- 2026-12-14 — the second criterion already holds on this branch: `shellcheck -S warning scripts/doctor.sh` prints nothing and exits 0 (shellcheck 0.11.0, the pinned version). #366 (`35e07b3`, merged after the audit) renamed the colliding names (`bad` → `bypass_bad`, `files` → `nfiles`, `known` → `known_pts`), and `tools/shellcheck.sh` now gates the file in CI. The plan adds no rename task; its tasks keep the file clean, and the final task runs the gate.
- 2026-12-14 — the first bug is visible here: this container sets `CLAUDE_CONFIG_DIR=/workspaces/.claude`, and `bash scripts/doctor.sh` prints `ok superpowers: cannot verify` although the plugin is installed.
- 2026-12-14 — decisions taken without a question, each open to the engineer at the gate:
  - `superpowers` reads `${CODEO_PLUGINS_FILE:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json}`, the lookup `codeo-root.sh`, `plugins.sh` and `install.sh` already use.
  - `--help` and `-h` print a short usage text on stdout and exit 0; any other unknown argument stays a usage error on stderr with exit 2. Doctor is not added to `tests/script-help.test.sh`, whose tools carry the seven-section manual form.
  - `suites` skips leading words of the form `NAME=value` (`^[A-Za-z_][A-Za-z0-9_]*=`) and resolves the first word after them; a command that is only assignments reads as `(no command)`.
  - A new row `git-identity`, always printed, after `deps`: it fails when `git config user.name` or `git config user.email` (as the project's checkout resolves them) is empty, naming the missing one and the `git config` command, because every dossier commit needs both. The always-printed rows go from twenty to twenty-one.
  - `host-service` is a conditional row (Q4), bounded by `timeout` or `gtimeout`; with neither on the PATH the row is unverified and nothing is run, since the criterion requires a bound. #367 and #386 stay out of scope.
  - `skills/doctor/SKILL.md` names no row counts and no list of conditional rows; `docs/skills.md` keeps the list of rows (it is the reference) and `tests/readme.test.sh` keeps pinning the row names, both updated for the new rows; `docs/troubleshooting.md` gains an entry per new row.
  - One pull request, one plan under `docs/plans/`; no reference document, since nothing here is a standing architectural decision.
- 2026-12-14 — out of scope, from the issue: the `qc-verdict` Actions policy row (#410), `codeo_timeout_bin` and a pure-bash timeout (#367, #386), CI-wide shellcheck (#366).
- 2026-12-14 — skills: `superpowers:brainstorming` used. `engineering:system-design` and `engineering:architecture` are not installed here; no new component or technology choice calls for them so far.
- 2026-12-14 — other workflows in flight (`inflight.sh --except 417`): #391 (`feat/391-close-pin-check-image-verification`, kbajpai, at `plan` with Q1-Q7 open), #405 (`feat/405-make-codeo-home-single-home`, kbajpai, at `init`) and #427 (`fix/427-fix-red-macos-ci-job`, kbajpai, at `init`). None has a footprint or a changed file yet, so there is nothing to compare; that is not the same as touching nothing. #391's title names an image check, which may reach doctor's `image` row; the footprint check at the hand-off decides. The plan's files fall under the exclusive resource `skill:doctor` (`skills/doctor/SKILL.md`).
- 2026-12-14 — no agy review asked for in this invocation.
- 2026-12-14 — Q1-Q5 answered, all option (a); every decision listed above taken without a question was accepted as written. The engineer's reply also notes #391 touches only `tools/pins.sh`, the Dockerfiles and `docs/installing.md`; `inflight.sh` shows no changed files for it yet, so this is rechecked at the footprint step.

- 2026-12-14 — plan approved by the engineer; written to `docs/plans/2026-12-14-fix-doctor-bugs-417.md` (unstaged).

## Outcome

**Plan:** `docs/plans/2026-12-14-fix-doctor-bugs-417.md` (unstaged, awaiting the engineer's commit). Shape: an executable plan under `docs/plans/`, twelve tasks, each with a runnable proof; no separate reference document, since nothing here is a standing architectural decision.

**Decisions.** Q1-Q5 all option (a): ⚠️ for unverified rows only; `/codeo:doctor` on `haiku` with the closing block written into the skill; parallel fetch phase, no `--offline`; `host-service` row (answered ✅, silent ⚠️, malformed or refused ❌); the `agy` row fails for an invalid `review.agy.*` setting. Plan calls: `superpowers` reads `${CODEO_PLUGINS_FILE:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}/plugins/installed_plugins.json}`; `git-identity` is an always-printed row after `deps` (the line count goes from twenty to twenty-one); a leading `KEY=VAL` is skipped in a suite command, a value with a space is unsupported.

**Rejected.** ℹ️ as a fourth mark; `sonnet` or a `haiku` that still reads `docs/handoff.md`; `--offline` (alone or with parallel reads); failing on a silent host service, or never failing; a separate `agy-settings` row or failing `config`.

**Already met.** The shellcheck criterion holds on this branch (#366 renamed the colliding variables); the plan adds no rename task and gates it in Task 12.

**Documentation moved.** `docs/skills.md` (doctor section, Task 10) and `docs/troubleshooting.md` (*Checks from /codeo:doctor*, Task 11, with `tests/readme.test.sh`). No wiki module.

**Overlap.** `overlap.sh 417` printed nothing; #391, #405 and #427 had no footprint or changed files. The lease `skill:doctor` is held. No `/codeo:issue` was filed; the engineering skills (`system-design`, `architecture`) were not installed and no technology choice called for them.

### Footprint

```
files:      scripts/doctor.sh, skills/doctor/SKILL.md, tests/doctor.test.sh, tests/closing-block.test.sh, tests/readme.test.sh, docs/skills.md, docs/troubleshooting.md, changelog.d/417.md, docs/plans/2026-12-14-fix-doctor-bugs-417.md
wiki:       none
exclusive:  skill:doctor
sequenced:  none
```

## Log

- 2026-12-14 — Q1-Q5 raised · cost: codeo 1.1.1 · 3m · fable-5-2 137k in + 1.5M cached / 15k out · time: model 2m33s · tools 0m27s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m00s · on linux-x86_64
- 2026-12-14 — planned: docs/plans/2026-12-14-fix-doctor-bugs-417.md · cost: codeo 1.1.1 · 102m · fable-5-2 144k in + 1.6M cached / 17k out · sonnet-5-5 371k in + 1.3M cached / 30k out · time: model 6m39s · tools 0m45s · network 0m00s · engineer 94m07s · idle 0m00s · wall 101m31s · on linux-x86_64
