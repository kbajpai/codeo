# Issue #240 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/240 |
| Branch | `fix/240-close-medium-priority-qc-leftovers` |
| Updated | 2026-11-29 |

## Where this stands

Round 1. Exploration is done: six read-only passes re-checked every finding in the issue against `main` at `dfb75d2` (baseline `bash tests/run.sh` ends `all cases passed`, 72 s). Most findings are still present; several are already fixed and the plan will record them as such instead of redoing them (#190: J7, N4, M3-M5, L2-L4, K4-K6; #207: CRLF, existing-version refusal, header blank lines, version shape, close step 9 remedy, the *Update branch* test; #217: the "both need `claude`" statement; #233: F8 test gap, F12 (2)). Nothing is drafted until the questions below are answered, because six of them change what gets built or which behaviour ships.

Questions Q1-Q8 were all answered "take the recommendations" by the engineer in the conversation. Each states my recommendation; "take the recommendations" is a valid answer for any question, or for all of them.

## Questions

### Q1 — Home-checkout guard: refuse or only list an unresolvable `cd`/`-C` target (`~`, `$VAR`, bare `cd`)? (#192 F16)

**Why it matters:** the quoted-target-with-a-space case is a plain bug and gets fixed either way. A target the hook cannot resolve (`cd ~/x && git commit`, `cd $VAR/x && git commit`) either (a) is refused, which also refuses a legitimate `cd $VAR/sub && git commit` from an issue checkout, or (b) stays allowed and the page keeps naming it as not seen (`docs/home-checkout.md:64` already lists `~` and `$VAR`). (a) adds code and a false-refusal mode to the hook; (b) is a docs line plus the space fix.
**Options:** refuse · keep allowing and list on the page · no preference, you pick.
**My recommendation:** keep allowing and list it (b). The page's contract is already "a guard against slips, not a sandbox".

**Answer:**
Take my recommendation. (Engineer, in the conversation, 2026-11-29: "go with your picks".)

### Q2 — Home-checkout guard: which of the writes F18 names get refused, and which are only listed?

**Why it matters:** each refusal is new user-visible policy and needs a deny test; each listing is a line on `docs/home-checkout.md`. Current state at HEAD, all reproduced as allowed: `git stage` (an alias of `add`), `update-index`, `update-ref`, `notes`, `sparse-checkout`, `checkout -- <path>` / `checkout .`, `config`, `gc`, `replace`; also `sudo`/`env`/`exec`/`nohup git …`, a backtick before `git`, and an attached `git -C<dir>`.
**Options:** (1) refuse `stage` only (it is `add` by another name) and list everything else · (2) refuse `stage`, `update-index`, `update-ref`, `notes`, `sparse-checkout` and an attached `-C<dir>` (it is the same slip as the separated `-C`), list the rest · (3) list everything, refuse nothing new.
**My recommendation:** (2). The home skills go through scripts the guard never sees, so refusing plumbing writes is low-risk, and the rest (prefix wrappers, `checkout -- path`, `config`, `gc`) are listed.

**Answer:**
Take my recommendation. (Engineer, in the conversation, 2026-11-29: "go with your picks".)

### Q3 — `git clean -fdx` and `git branch -f` in the home guard: still out of scope?

**Why it matters:** this is the open question from intake (#205 round 1 F5, round 2 F13). Until you decide, the plan leaves the page saying both are allowed (`branch` is allowed wholesale; `clean` is not named, and I will add one sentence naming it). If you say they belong in the guard, they join Q2's refused list and get deny tests.
**Options:** keep out, name `clean` on the page · refuse both · refuse `clean -fdx` only.
**My recommendation:** keep out and name `clean` on the page; both are recoverable or deliberate, and the guard is for slips into `main`'s tree.

**Answer:**
Take my recommendation. (Engineer, in the conversation, 2026-11-29: "go with your picks".)

### Q4 — Triage run file: what wins when origin has the finished run and the local stale `_Pending` copy has new unsaved edits? (#198 F8)

**Why it matters:** the reproduced loss is: machine A holds a `_Pending` run file, machine B finishes the run and pushes, A's next `commit triage` writes A's stale copy back over origin's. The fix tells a *stale* copy (the local blob equals some earlier version in origin's history of that path, so origin wins and the local file is refreshed) from an *edited* copy (not in history, so local still wins, per the "local first for unsaved answers" rule you kept in scope). The one case the rule does not settle is edited local plus finished origin.
**Options:** local wins (today's behaviour, edits survive, the finished outcome on origin is overwritten) · origin wins (the unsaved edits are lost silently) · stop with one `intake:` line naming the file and let the engineer resolve it.
**My recommendation:** stop with one `intake:` line. It is the only option that loses neither side, and it is a rare case. Design: ancestry comparison with `git hash-object` against `git rev-list <tip> -- <path>`; mtime is rejected because `restore` and clone write fresh mtimes.

**Answer:**
Take my recommendation. (Engineer, in the conversation, 2026-11-29: "go with your picks".)

### Q5 — Login comparison and abandoned runs (#198 F13)

**Why it matters:** (a) GitHub logins are case-insensitive; `scripts/intake.sh:175` and `:365` compare exactly, so a hand-typed `CODEO_GITHUB_LOGIN=ALICE` in a web session cannot resume `alice`'s run. The fix compares lowercased at those two sites (as `scripts/lock.sh:76` already does) and leaves generated file names untouched, so `me_accepts_a_hyphenated_login` (which pins `Bob-Smith`) is unchanged. Lowercasing generated names is the alternative, but it changes that test and renames existing files. (b) Giving up an abandoned open run today means hand-editing the local file (write any text under `## Outcome` or drop the `### Q`); a `--abandon` verb is a new `intake.sh` feature, which the issue puts out of scope.
**Options (a):** compare case-insensitively only · also lowercase generated names. **(b):** accept and document the hand-edit · add a verb.
**My recommendation:** case-insensitive compare only; accept (b) and document the hand-edit in `skills/triage/SKILL.md` step 0's neighbour and `docs/dossier.md`.

**Answer:**
Take my recommendation. (Engineer, in the conversation, 2026-11-29: "go with your picks".)

### Q6 — Wizard and container-template choices (#190 N2, N3, K2, K8, L8, M6)

**Why it matters:** each is an either/or with a cheap and a dearer side; "take the recommendations" covers all six.
- **N2 (codename change after adoption):** docs sentence on the `codename` row and in `docs/container-templates.md` ("run `containers.sh --force`, delete the seeds and rerun") — *or* a doctor check. A doctor check needs a heuristic that false-positives on edited seeds and moves the check-name pins in `tests/readme.test.sh` and the counts in the README and `docs/skills.md`. **Recommend the docs sentence.**
- **N3 (`perl`):** replace `perl` at `scripts/containers.sh:71` with `sed` (values are regex-validated, `--check` plus the byte-parity tests prove it) — *or* list `perl` as a host requirement. Four tests also use `perl`; they can stay (perl then a test-only dependency). **Recommend `sed`**; if BSD `sed` turns out to differ on a missing final newline, fall back to listing `perl`.
- **K2 (which codename wins):** kept `codename`, then config `repo.name`, then origin. **Recommend this order.**
- **K8 (`--force` through a symlink):** remove the link and write a regular file — *or* refuse. **Recommend replace**: `--force` already means overwrite.
- **L8 (no `origin/HEAD`):** refuse before writing only for `setup.sh --containers`; the fresh wizard path keeps writing a config and reporting `fail` (pinned by `tests/init.test.sh:227` and quoted in the README). **Recommend this.**
- **M6 (the refresh hint under `curl | bash` names a temporary path):** one docs sentence — *or* an env var from the wizard that doctor reads. **Recommend the docs sentence.**

**Answer:**
Take my recommendation. (Engineer, in the conversation, 2026-11-29: "go with your picks".)

### Q7 — Changelog and release docs (#207)

**Why it matters:**
- **Released text.** The "merge without a conflict" sentence is now released text at `CHANGELOG.md:27`, and `CONTRIBUTING.md:31` says `CHANGELOG.md` is "edited only by `assemble`". `changelog.d/` does not exist at HEAD (v1.0.12/v1.0.13 consumed it), so this PR creates `changelog.d/240.md`. Options: correct `CONTRIBUTING.md:39` and state the correction in the new fragment, leaving `CHANGELOG.md:27` as released · also hand-edit `CHANGELOG.md:27`. **Recommend the first.**
- **F13 (`yes, with one step: …` mixed with `no — …`):** append the notes to the caution, or refuse the mix. Appending loses nothing and needs no new message. **Recommend append.**
- **Config schema:** "from the previous section" already works; the gap is a newest value like `1 → 2`, which today still reads as `1 (unchanged)`. **Recommend refusing** a newest value that is not `^[0-9]+( \(unchanged\))?$`, and `assemble` also refusing text between `# Changelog` and the first `## ` heading (so a leftover `## Unreleased` heading removal cannot orphan entries).
- **F21 (`holds`/`waits for` lines under `codeo go`):** fix (on an `--approved` run `init` writes the printed lines under `## Notes` of `init.md`) or record as accepted in the PR and in `docs/skills.md:67` / `README.md:350`. A fix changes what `init` writes on a headless run and touches `skills/init/SKILL.md`. **Recommend accept.**
- **F12 (moved-base check "on every pass"):** reword to say it runs on every pass of `/codeo:close`'s waiting phase (step 9) — *or* also run it in step 3, which means new rule text, a test and an inventory-pin update. **Recommend the wording.**

**Answer:**
Take my recommendation. (Engineer, in the conversation, 2026-11-29: "go with your picks".)

### Q8 — Test margins, the Try line, and how "20 of 20 under load" is proved (#220 F7; #233 F12 (6); acceptance)

**Why it matters:**
- **F7 bounds** (`tests/devcontainer.test.sh:1355-1364`, `tests/live.test.sh:358-366`): to catch a fall-back to the script's default (10 s and 8 s) the bounds drop to `< 9` and `<= 7`, 3x and 7x the idle time, thinner than `CONTRIBUTING.md`'s "well above idle" rule — *or* a structural proof (count the polls through the `stat` stub), which is more code. **Recommend the structural count for `live`, where the stub already exists, and the `< 9` bound for `devcontainer`** — say if you would rather have one approach for both.
- **F12 (6):** `codeo rm 42 --frob` and `codeo help frob` already print the right usage line; only the "Try" line is the hard-coded overview pointer (`.devcontainer/codeo:32`), and its format is pinned (`tests/codeo-help.test.sh:177`) and documented (`.devcontainer/README.md:135`). Options: `Try 'codeo rm --help'` (the command's own help) · keep the overview pointer and document that. **Recommend naming the command's own help** where one exists.
- **"Touched tests pass 20 of 20 runs under load":** the recipe in `.codeo/done/220/plan.md:71` is 20 runs of `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh`, about 25-35 minutes. Options: run that recipe on the touched test files only (pattern argument to `tests/run.sh`) plus one full-suite run at the end · the full suite 20 times. **Recommend the touched files 20 times and the full suite once**, with the recipe written into `CONTRIBUTING.md` `## Tests` so the next reader has it.

**Answer:**
Take my recommendation. (Engineer, in the conversation, 2026-11-29: "go with your picks".)

## Notes

Settled without a question (each is a default the plan takes; object in the answers if you disagree):

- **One pull request, defects first.** Task order: (1) the two reproduced guard bypasses and the rename check, (2) F8 stale run file with its test failing on the base commit, (3) the release-checklist and `assemble` fixes, (4) the `go` ordering and `update` wording, (5) wizard/containers, (6) test isolation, margins and determinism, (7) help/man page/doc wording, (8) the whole suite and the PR description's findings ledger. Every finding gets a row in that ledger: fixed, already fixed (naming the commit or test), or accepted.
- **#217:** `codeo update` compares each downloaded file with `cmp` before installing and prints one of three lines — `version: X -> Y`, `version: X (same version; the files differ from the installed ones)`, `version: X (same version; the files are identical to the installed ones)` — a missing `cmp` must not fail the update; `go` checks `jq` and `claude` inside its `home` step (messages `go: home: jq is not installed`, `go: home: claude is not installed`); F20's line becomes `codeo: note: go: board: not configured, skipped`; F18's note reads `approved in advance by the command that started this run`; custom Backlog name is already tested and the headless call's missing timeout stays documented as accepted.
- **#198:** F9 tests rewritten to take names from `run-file triage` / `draft-dir fix-it` under each login and demonstrated to fail on `1f6053d`, with a stale-copy seed so the failure is about the whole-directory commit and not only the missing verb; F10-F12 are text edits with scoped guards in `tests/close-skill.test.sh`.
- **#220:** isolation is the three-variable pattern (`isolate_git_config`, `tests/sandbox.test.sh:35-42`) at the top of `tests/live.test.sh`, `tests/sync-main.test.sh`, `tests/devcontainer.test.sh`; F8/F9/F10 and the age bounds as the report found them. F11's second half (pinning the user's own `.gitconfig`) is recorded as accepted.
- **#233:** F8 accepted (no man renderer in CI; the scratch-`HOME` install is already tested by `t_update_installs_the_man_page`), F9 recorded harmless (the `mv` is the same cross-filesystem move the other files use; a failure leaves the old page in place), F12 (7) and F13 get the code fix (add `CODEO_CODE` to both ENVIRONMENT blocks, extend `open --help` EXIT STATUS), F14 (a) rewords `.devcontainer/README.md:139`.
- **#192 F19 (per-call cost):** one `jq`, `pwd -P` after the `git` test, and an early return when the project has no `role.sh`; measured cost today is small (0.13 s for a 1500-line command), so if that proves invasive the fallback is to accept in writing on the page.
- **Locks and overlap.** The plan edits `skills/close/**`, `skills/init/**`, `skills/triage/**` (and `tests/*-skill.test.sh`), so its footprint lists `exclusive: skill:close, skill:init, skill:triage`, and the leases are taken at the hand-off. `inflight.sh --except 240` reports no other workflow in flight, so there is no overlap question; #234 has merged (v1.0.13 is on `main`).
- **Host tasks.** The lock's `host` is `container`: no task runs on the engineer's own machine, and `.codeo/config.json` configures no shared environment, so no task carries `Runs on:` or `Needs lease:`.
- **Invariants:** none configured. **Wiki module:** not configured. Documentation pages the change moves: `docs/home-checkout.md`, `docs/dossier.md`, `docs/skills.md`, `docs/release-checklist.md`, `docs/container-templates.md`, `README.md`, `.devcontainer/README.md`, `CONTRIBUTING.md`.
- The six exploration reports are in the session scratchpad only; their findings are summarised above and will be folded into the plan's ledger.

## Outcome

**Plan:** `docs/plans/2026-11-29-close-medium-qc-leftovers-240.md` (committed at the engineer's request). Shape: a `$PLANS` implementation plan, 11 test-first tasks, no reference doc (nothing here is a standing decision).

**Decisions (Q1-Q8, all "take the recommendation" — engineer: "go with your picks"):** guard refuses `stage`, `update-index`, `update-ref`, `notes`, `sparse-checkout`, attached `-C<dir>`, `--am` and rename sources; lists `~`/`$VAR`/bare `cd`, `checkout --`, `config`, `gc`, wrapper prefixes; `clean` and `branch -f` stay out and are named on the page. Stale-vs-edited triage run by blob ancestry; edited local + finished origin stops with one `intake:` line. Logins compared case-insensitively, no `--abandon` verb. Wizard: kept codename first, `sed` replaces `perl`, `--force` replaces a symlink, `--containers` refuses a `TODO-set-me` base before writing, docs sentences for N2 and M6. Changelog: append, refuse `1 → 2` and orphan text, released text untouched, F21 accepted, F12 reworded. Tests: poll count for `live`, `< 9` for `devcontainer`, per-command Try line, touched files 20x under load plus one full run.

**Options rejected:** mtime for stale runs; a doctor check for N2; an env var for M6; hand-editing released `CHANGELOG.md:27`; running the moved-base check in close step 3; refusing unresolvable `cd` targets.

**Documentation pages the plan changes:** `docs/home-checkout.md`, `docs/dossier.md`, `docs/skills.md`, `docs/release-checklist.md`, `docs/container-templates.md`, `README.md`, `.devcontainer/README.md`, `CONTRIBUTING.md`, `changelog.d/240.md`.

**Intake questions resolved:** none; the open intake question (`git clean -fdx`, `git branch -f`) is kept out of scope and named on the page.

**Leases taken:** `skill:close`, `skill:init`, `skill:triage`.

### Footprint

```
files:      hooks/home-guard.sh, scripts/intake.sh, scripts/codeo-init.sh, scripts/setup.sh, scripts/containers.sh, scripts/base-moved.sh, lib/codename.sh, tools/changelog.sh, skills/close/SKILL.md, skills/init/SKILL.md, skills/triage/SKILL.md, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/Dockerfile, tests/*.test.sh, docs/home-checkout.md, docs/dossier.md, docs/skills.md, docs/release-checklist.md, docs/container-templates.md, docs/plans/2026-11-29-close-medium-qc-leftovers-240.md, README.md, CONTRIBUTING.md, changelog.d/240.md
wiki:       none
exclusive:  skill:close, skill:init, skill:triage
sequenced:  none
```

## Log

- 2026-11-29 — Q1-Q8 raised · cost: unavailable until usage.sh runs at the hand-off
- 2026-11-29 — planned: docs/plans/2026-11-29-close-medium-qc-leftovers-240.md · cost: 20m · fable-5-2 94k in + 607k cached / 14k out · sonnet-5-5 850k in + 12.1M cached / 130k out
