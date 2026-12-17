# Issue #457 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/457 |
| Branch | `feat/457-add-codeo-gate-local-serialized` |
| Updated | 2026-12-17 |

## Where this stands

Round 2, updated: the plan is approved and written (`docs/plans/2026-12-17-codeo-gate-local-merge-queue-457.md`, unstaged), but the hand-off waits on Q13, the overlap check's new finding: #463 overlaps on four files, and #455 and #456 need the printed tokens quoted. Earlier this round: Q1-Q10 are answered and the plan is drafted (`.codeo/457/plan-draft.md`, not committed, not yet presented for approval). #455 and #456 have since published footprints that overlap this plan, so two overlap questions, Q11 and Q12, are open and the approval gate waits for them. Round 1: Explored the host command (`templates/containers/.devcontainer/codeo` and its rendered copy), `scripts/doctor.sh`, `lib/config-keys.tsv`, `scripts/qc-verdict.sh`, `scripts/review.sh`, `tests/run.sh`, `tests/mac-check.sh`, `tools/shellcheck.sh`, the inventory-style tests and the locking prior art. Ten things are open before a draft is worth writing, Q1-Q10 below; Q3 and Q4 are about trust and about which copy of each gate runs, and the issue's wording leaves both ambiguous. Nothing is drafted past them. #455 and #456 are in flight at `init` with no footprint and no changed files (their plan dossiers are at their own question stops), so `overlap.sh` has nothing to compare yet; it runs again at the hand-off.

## Questions

### Q1 — Is `codeo gate` a subcommand of the host command, or only `scripts/gate.sh`?

**Why it matters:** the issue writes `codeo gate …` everywhere and names only `scripts/gate.sh` as a file. The host command is a separate artifact: its template (`templates/containers/.devcontainer/codeo`, 3543 lines) has its own dispatch, help text, man page and completions, and any edit to it needs `man-embed.sh`, `containers.sh --stamp` and `--force`, and touches `tests/codeo-help.test.sh`, `tests/manpage.test.sh` and one of the six `codeo-command*.test.sh` files. It is also the file #456 will edit heavily (`fetch_curl`, `upd_git`, `ensure_clone`), so it is where a merge conflict between the two issues would land. The host command is self-contained today and runs plugin scripts only through `home_exec` (inside the home container) or `upd_plugin_root`.
**Options:**
- **(a) A thin `cmd_gate` in the host command that finds the plugin root (`$CODEO_ROOT`, else `installed_plugins.json`, as `upd_plugin_root` does) and execs `bash <root>/scripts/gate.sh "$@"` on the host, in the current checkout (recommended).** All logic stays in `scripts/gate.sh`, testable with `tests/gate.test.sh` alone; the host-command part is one function, one dispatch line, a help entry, a man-page section and one test case. The criteria's `codeo gate run <PR#>` works as written.
- **(b) `scripts/gate.sh` only now; document `bash scripts/gate.sh …`, and wire `codeo gate` in a follow-up issue.** Nothing under the container templates changes, so no conflict with #456, but the criteria's command name is not literally delivered.
- **(c) As (a), but sequence this issue after #456 merges.** Same result as (a) without a conflict, at the cost of waiting.

**Answer:** **Option (a).** A thin `cmd_gate` in the host command that finds the plugin root and execs `scripts/gate.sh`. The small overlap in `codeo` / `containers.manifest` with #456 is reconciled at merge time.

### Q2 — What does `gate.prReview` do while `review.sh run pr` (#455) is unmerged?

**Why it matters:** `scripts/review.sh` accepts `qc plan issue triage wiki map tests` today; there is no `pr` point, and #455's own plan has Q1-Q4 open, so it will not be merged soon. The criteria's test list does not name the agy review, but the requirements section does (`gate.prReview` `off` | `advisory` | `required`, posting findings on the PR, blocking when `required` and a blocking finding exists).
**Options:**
- **(a) Build the gate side now against #455's contract, with default `off` (recommended).** The gate calls `review.sh manifest pr` / `run pr` only when `gate.prReview` is not `off`; until the point exists the call exits 2 and the gate reports `agy review unavailable: review.sh has no pr point` and, in `required`, fails the PR, in `advisory`, notes it and goes on. Tests use a stub `review.sh` that prints a findings document. #455's final argument shape (its Q1: self-staging `run pr [--base <ref>]` or explicit files) is isolated in one function.
- **(b) Sequence this issue after #455.** The real call is then tested end to end, but the whole of #457 waits on #455's four open questions.
- **(c) Leave `gate.prReview` out of this issue** and file a follow-up through `/codeo:issue`. Smaller; drops requirement 3 from here.

**Answer:** **Option (a).** Build the gate side now with `gate.prReview` default `off` and stubbed tests, wired to #455's settled contract: `review.sh run pr --base <base_sha>`, exiting 0 with `findings: []` on an empty diff.

### Q3 — Whose pull requests may the gate run, given that validating one executes its code on the gatekeeper?

**Why it matters:** `bash tests/run.sh`, `tools/shellcheck.sh` and `scripts/containers.sh --check` run from the trial merge, so a pull request can change what they do: its tests execute on the Linux server and, over SSH, on the Mac. The issue's tamper-resistance paragraph covers only `qc-verdict.sh`. On a private personal repository the only authors are the owner and collaborators, but `gh pr merge` authority sits on the same machine, and a public repository, or a collaborator's compromised token, makes this an arbitrary-code path onto LAN hardware.
**Options:**
- **(a) Refuse a pull request that comes from a fork (`headRepositoryOwner` differs from the base repository's) or whose author lacks write/maintain/admin permission, with exit 2 and one `codeo gate:` line; document that the gate runs the PR's own test code and is meant for repositories whose writers are trusted (recommended).** Two `gh` reads, no new key.
- **(b) The same, plus an allow-list key `gate.trustedAuthors`.** More control; a new key, docs row and doctor line.
- **(c) No check; document the risk only.** Smallest; leaves the hole to the engineer.

**Answer:** **Option (a).** Refuse fork PRs and authors without write/maintain/admin permission: exit 2, and fail closed on an API error.

### Q4 — Which copy of each gate runs, and against what?

**Why it matters:** the issue says "run trusted gates from the `origin/main` copy (never from the PR's modified copy)" and then lists four commands, but `tests/run.sh`, `tools/shellcheck.sh` and `containers.sh --check` judge the *content* of the trial merge, so they necessarily run in the merged tree (otherwise a PR's new tests would never run). Only `qc-verdict.sh` has a trust boundary like `pull_request_target`: it must be `origin/main`'s copy run against the trial merge's commits. The plan has to say this exactly, since "trusted" is what a reviewer will hold it to.
**Options:**
- **(a) Two worktrees under a gate state directory in the repository's git common directory (`<git-common-dir>/codeo/gate/`): `main-<sha>` (detached `origin/main`) and `trial-<PR>` (the trial merge). `qc-verdict.sh` runs from `main-<sha>` as `bash scripts/qc-verdict.sh origin/main <H>` with `CODEO_PROJECT_ROOT` set to the trial worktree's repository; the other three run from `trial-<PR>` (recommended).** Uses the current checkout's object store, no extra clone, both worktrees removed on every exit path.
- **(b) A dedicated clone owned by the gate (`~/.codeo-gate/<owner>-<repo>`), created on first use with `gh repo clone`.** Isolated from the engineer's working checkout, one more thing to keep fresh and to authenticate.
- **(c) Run all four from `origin/main`'s copy against the trial merge's tree.** Reads the criteria literally, but `tests/run.sh` would then test main's tests, so a PR's own tests would never run; I do not recommend it.

**Answer:** **Option (a).** Two temporary worktrees under `<git-common-dir>/codeo/gate/` (`main-<sha>` and `trial-<PR>`, cleaned up on `EXIT`). Invoke `qc-verdict.sh` as `(cd "$trial_wt" && bash "$main_wt/scripts/qc-verdict.sh" "$base_sha" "$head_sha")` with exact SHAs, rather than relying on `CODEO_PROJECT_ROOT` surviving `lib/env.sh`.

### Q5 — Which lock serializes concurrent runs?

**Why it matters:** the criteria need "concurrent invocations serialize cleanly via lock without corrupting worktrees". The issue says `flock`. In this repository `flock` is a stated host requirement of the host command only (`brew install flock` on macOS), `session-title.sh` degrades without it, and `codeo-serve.sh` has a portable `mkdir` lock with pid and stale takeover. The gate is Linux-primary (the Mac is a worker only), and `tests/gnu-free.test.sh` does not ban `flock`.
**Options:**
- **(a) `flock` on `<state>/gate.lock`, non-blocking by default (`flock -n`: a second `run` or `next` prints `codeo gate: busy: PR #<M> by pid <p>` and exits 75), `watch` waits; `gate.sh` exits 2 with a clear line when `flock` is missing (recommended).** Kernel-released on crash, so no stale-lock code; the lock file also carries `pid`, PR and start time for `status`.
- **(b) `mkdir` lock with pid and stale takeover, copied from `codeo-serve.sh`.** Portable to a macOS gatekeeper, about 40 lines more to write and test.
- **(c) `flock` when available, `mkdir` otherwise.** Both code paths and both tests; I would not pay for it while the gatekeeper is Linux.

**Answer:** **Option (a).** `flock` on `<state>/gate.lock`: `flock -n` busy gives exit 75 for `run`/`next`; exit 2 if `flock` is missing. Write pid/PR/start time only after the lock is acquired.

### Q6 — How does the Mac worker get the trial merge without GitHub credentials?

**Why it matters:** the worker is stateless, with "no daemon, no GitHub credentials, no merge authority", and runs `tests/mac-check.sh` in a temporary detached worktree. The trial-merge commit exists only on the gatekeeper, and `mac-check.sh` runs real tests that want a git repository (`tests/run.sh`, tests using the checkout's `git ls-files`). The Mac also needs a bash of 4.3 or later on PATH, which a non-interactive SSH session on macOS usually lacks (Homebrew's bash is not on the default PATH).
**Options:**
- **(a) `git bundle create - <base>..<trial>` streamed over `ssh <macHost> 'bash -s'`, which makes `mktemp -d`, `git clone` from the bundle on stdin, checks out the commit detached, runs `bash tests/mac-check.sh`, and removes the directory in an `EXIT` trap (recommended).** One SSH session, nothing persists, no credentials and no inbound access to the Linux box. The remote script is a small file in the repository (`scripts/gate-mac.sh`, piped on stdin) so the command in the plan stays neutral.
- **(b) `git archive` of the trial tree piped to `tar -x` on the Mac.** Smaller, but there is no `.git`, so tests that need one fail.
- **(c) The Mac fetches from the gatekeeper over SSH (`git fetch ssh://…`).** Needs the Mac to reach the Linux box and hold a key for it.

For the PATH problem, my call is a key `gate.macPath` is not added; the remote script prepends `/opt/homebrew/bin:/usr/local/bin` itself and fails with `bash 4.3 or later not found on <macHost>` otherwise. Say if you would rather have a key.

**Answer:** **Option (a)**, with three fixes to the streaming mechanic: (1) create a complete bundle (`git bundle create - <trial_ref>`), not an incremental `<base>..<trial>` range, which `git clone` refuses; (2) do not pipe both `gate-mac.sh` and the bundle on the same stdin (use an inline SSH remote command reading the bundle from stdin, or one tar stream holding both); (3) write stdin to `"$tmp/repo.bundle"` first, then `git clone` it. `mktemp -d` on the Mac, prepend `/opt/homebrew/bin:/usr/local/bin` (no `gate.macPath` key), run `bash tests/mac-check.sh`, clean up on `EXIT`.

### Q7 — Which config keys does the gate add, and what does `gate.mode` change for the gate itself?

**Why it matters:** the issue names `gate.mode`, `gate.macHost`, `gate.macMode`, `gate.prReview` and a queue label with a default but no key for it. Each key costs a row in `lib/config-keys.tsv`, a bullet in the `lib/env.sh` header, a row in `docs/configuration.md` and an entry in `tests/readme.test.sh`'s `known_keys`; each new `CODEO_*` variable needs documenting (`tests/env-docs.test.sh`). The issue also says `gate.macHost` may come from "`.codeo/config.json` or env var".
**Options:**
- **(a) Five keys: `gate.mode` (`github` default | `local`), `gate.macHost`, `gate.macMode` (`required` | `advisory` | `off`; default `off` when no host is set, `required` when one is), `gate.prReview` (default `off`), `gate.queueLabel` (default `ready-to-merge`). One env override, `CODEO_GATE_MAC_HOST`, for the host (recommended).** `gate.mode` gates behaviour: `run <PR#> --dry-run` and `status` work in any mode, while a merging `run`, `next` and `watch` refuse unless it is `local` (exit 2, `codeo gate: gate.mode is "github"; set it to "local" to let this machine merge`), so a project on GitHub-hosted CI cannot be merged by accident.
- **(b) As (a), but `gate.mode` only affects doctor; every subcommand works in either mode.** Fewer refusals; nothing stops a merge by a gate on a project that still relies on rulesets.
- **(c) Four keys (no `gate.queueLabel`; the label is fixed).** Smaller; the issue says "default", which implies it can be changed.

**Answer:** **Option (a).** Five keys (`gate.mode`, `gate.macHost`, `gate.macMode`, `gate.prReview`, `gate.queueLabel`) plus `CODEO_GATE_MAC_HOST`; merging subcommands refuse unless `gate.mode` is `local`.

### Q8 — What does doctor do under `gate.mode: "local"`?

**Why it matters:** doctor has no "private repository without Pro" path: an unreadable rulesets API makes `ruleset`, `ruleset-base`, `ruleset-review`, `ruleset-bypass`, `ruleset-branches` and `ruleset-claims` fail, and `ruleset-tags` too when `plugin.repo` names this repository. The fetch phase starts those `gh api` reads in the background before any check runs. Several tests pin the row count (twenty-one) and order, and `docs/skills.md` and `docs/troubleshooting.md` describe each row.
**Options:**
- **(a) With `gate.mode: "local"`, the fetch phase does not start the rulesets reads, the seven `ruleset*` rows print `ok ruleset: not checked, gate.mode is local` (modelled on `tags_unjudged`), and one new conditional row `gate` is printed only when `gate.mode` is set: `git`, `jq`, `gh`, `flock` and `ssh` (when `gate.macMode` is not `off`) exist; with a Mac configured, `ssh -o BatchMode=yes -o ConnectTimeout=5 <macHost> true` answers (an unreachable Mac is `fail` when `required`, `unverified` when `advisory`) (recommended).** The row is conditional, so the fixed count and order in the existing tests stay as they are; `docs/skills.md` and `docs/troubleshooting.md` each get a paragraph.
- **(b) As (a), but without the SSH probe;** doctor then never touches the network for this, and an unreachable Mac shows up at the first `gate run`.
- **(c) Skip only the failing rows when the read fails, whatever `gate.mode` says.** Quietest; hides a real missing ruleset on a project that is not in local mode.

**Answer:** **Option (a).** Under `gate.mode: "local"`, skip the ruleset API reads, print `ok ruleset*: not checked, gate.mode is local` on all seven rows, and add the conditional `gate` row (only when `gate.mode` is `local`, not when it is `github`).

### Q9 — What happens when the run is not a plain pass or fail: head moved, `main` moved, infrastructure down, lock busy?

**Why it matters:** the criteria fix three outcomes (green merges; a gate failure or conflict removes the label, comments, leaves `main` alone, exits non-zero; a moved head refuses to merge) but leave the rest open, and the label decides whether a watcher hot-loops. One gap not in the issue: `--match-head-commit` protects the PR's head, not `main`: if someone merges directly while the gate validates, GitHub squashes onto a `main` the gate never tested.
**Options:**
- **(a) A distinct exit code per cause (recommended):** `0` merged, or dry-run green · `1` a gate failed or the merge conflicted (label removed, failure summary commented) · `2` usage or setting, or an untrusted PR (Q3) · `3` the PR head moved, **or `origin/main` moved before the merge** (nothing merged, label kept, one comment, the next `next` revalidates) · `4` infrastructure (a required Mac unreachable, `gh` or the network down; label kept, no comment, since the PR did nothing wrong) · `75` lock busy (Q5). Before merging, the gate re-fetches `origin/main` and compares it with the base it tested.
- **(b) As (a), but infrastructure failures also remove the label and comment.** Simplest rule, one outcome per failure; punishes the PR for a Mac that was asleep.
- **(c) Only `0` and `1`:** every non-merge exits 1 and removes the label. Smallest, but a moved head costs the author a re-label.

**Answer:** **Option (a).** Distinct exit codes (0, 1, 2, 3, 4, 75); re-fetch `origin/main` before the merge to catch a moved base (exit 3, label kept).

### Q10 — What is `watch`, and does this issue ship a systemd unit?

**Why it matters:** the issue calls `watch` "or systemd-timer-friendly single-shot `next` loop", and out-of-scope says "CLI plus an optional systemd unit/timer is sufficient". Shipped unit files would be new managed files with their own tests and docs (and `templates/` entries would enter the container manifest).
**Options:**
- **(a) `watch` loops `next` with `--interval <s>` (default 60) until interrupted, and `--once` makes it a single `next` (the same as `next`); no unit files shipped, and a documented `codeo-gate.service` / `.timer` snippet in the docs page (recommended).** Nothing in `templates/` changes.
- **(b) `watch` is exactly `next` in a loop and nothing more,** with a fixed interval and no `--once`. Fewer options.
- **(c) Ship the unit and timer under `examples/systemd/`.** Convenient; two more files to keep in step with the command, outside the criteria.

**Answer:** **Option (a).** `watch` loops `next` with `--interval <s>` (default 60) and `--once`, sleeping `--interval` on idle and on infrastructure errors; the systemd `.service`/`.timer` snippet is documented in `docs/gate.md` and no unit files are shipped.

### Q11 — #456 (`feat/456-support-authenticated-github-fetches-clones`, kbajpai, at `plan`) overlaps this plan on ten paths. How do the two proceed?

**Why it matters:** the drafted footprint of this plan and the one #456 has published share `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `templates/containers.manifest`, `.devcontainer/codeo`, `.devcontainer/codeo.1`, `.devcontainer/README.md`, `scripts/doctor.sh`, `docs/troubleshooting.md`, `tests/codeo-command.test.sh` and `tests/doctor.test.sh`. The first five are one managed file and its rendered copy: both branches bump the stamp (`108` to `109`) and rewrite the manifest line and the embedded man page, so whichever merges second regenerates them (`man-embed.sh`, `containers.sh --stamp`, `--force`) rather than merging text. Your answer to Q1 already accepts reconciling `codeo` and `containers.manifest` at merge time; this question covers the rest and asks you to confirm the whole set. #456 touches `scripts/doctor.sh` at its `plugin-pin` remedy line (about 306) and this plan at the ruleset block and fetch phase (about 205 and 640), so a textual conflict there is unlikely.
**Options:**
- **(a) Proceed and coordinate (recommended).** Task 9, the only task in the managed container files, is last but one; when the second branch rebases it regenerates the three derived files and re-runs `tests/codeo-command.test.sh`, `tests/doctor.test.sh` and the two help tests. `sequenced:` records `beside #456 — the host command template, its man page and manifest, doctor.sh, troubleshooting, two test files (Q11)`.
- **(b) Sequence after #456.** No regeneration conflict, at the cost of waiting for #456's plan, implementation and merge.
- **(c) Re-scope: drop Task 9 and the host-command wrapper from this issue** and file it as its own issue to follow #456. Removes nine of the ten paths; reverses your answer to Q1, so I would not do it without your word.

**Answer:** **Option (a).** Proceed and coordinate with #456; the second branch to merge regenerates the derived container files.

### Q12 — #455 (`feat/455-add-cross-cutting-agy-pr`, kbajpai, at `plan`) overlaps on `docs/configuration.md`. How do the two proceed?

**Why it matters:** #455's footprint lists `docs/configuration.md` (and `scripts/review.sh`, which this plan only calls). This plan adds five `gate.*` rows and a `CODEO_GATE_MAC_HOST` mention in the "Models and checks" group; `tests/review-docs.test.sh` reads line 34 of that file and `tests/readme.test.sh` ties the table to its `known_keys`, so whoever merges second must re-check both. The rows land in different places, so a text conflict is unlikely, and #455's `pr` point is only a contract this plan builds against (your Q2 answer).
**Options:**
- **(a) Proceed and coordinate (recommended).** `sequenced:` records `beside #455 — docs/configuration.md rows; review.sh pr is a contract only (Q12)`.
- **(b) Sequence after #455.** Removes the doc overlap and lets the real `review.sh run pr` be exercised, but #457 then waits on #455's merge.
- **(c) Re-scope:** move the `gate.*` configuration rows into `docs/gate.md` only. Loses the `docs/configuration.md` entries that `tests/readme.test.sh` requires for the keys, so it is not possible without changing that test.

**Answer:** **Option (a).** Proceed and coordinate with #455.

### Q13 — The footprint as written overlaps #455, #456 and, new since the draft, #463 on 15 paths. Proceed alongside all three?

**Why it matters:** `overlap.sh` compares the committed footprint with every other workflow's and recognises a pair as raised only when a question names `#M` and the printed token. You answered Q11 and Q12 *proceed and coordinate*; those questions spelled the paths without the `glob:` form the script prints, so it lists them again, and #463 (`feat/463-make-clock-performance-token-output`, kbajpai, at `plan`, waiting on `/codeo:implement`) is a third workflow that published its footprint after the draft. The overlaps, as printed:
- **#455** (`feat/455-add-cross-cutting-agy-pr`, kbajpai, `plan`): `glob:docs/configuration.md`.
- **#456** (`feat/456-support-authenticated-github-fetches-clones`, kbajpai, `plan`): `glob:.devcontainer/README.md`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo.1`, `glob:docs/troubleshooting.md`, `glob:scripts/doctor.sh`, `glob:templates/containers.manifest`, `glob:templates/containers/.devcontainer/codeo`, `glob:templates/containers/.devcontainer/codeo.1`, `glob:tests/codeo-command.test.sh`, `glob:tests/doctor.test.sh`.
- **#463** (`feat/463-make-clock-performance-token-output`, kbajpai, `plan`): `glob:docs/configuration.md`, `glob:lib/config-keys.tsv`, `glob:lib/env.sh`, `glob:tests/readme.test.sh`. #463's footprint already says `beside #455 — docs/configuration.md; the clock.* rows go after the ci.requiredChecks row (Q4)`.

The #455 and #456 lines are your Q11 and Q12 answers, recorded here with the printed tokens; they stand unless you say otherwise. The new part is #463: it adds `clock.*` keys, so the same four files take rows from both branches. Both append at the end of the same lists, which is where a textual conflict would come from. Nothing in #463's `exclusive:` (`skill:init`, `skill:plan`, `skill:implement`, `skill:qc`, `skill:close`) is in this plan's footprint, which touches no skill.
**Options:**
- **(a) Proceed and coordinate (recommended).** To keep the edits apart from #463's, this plan puts its rows *before* theirs: the five `gate.*` rows in `docs/configuration.md` go immediately before the `ci.requiredChecks` row (theirs go after it), the `gate*` lines in `lib/config-keys.tsv` go after the `review.agy.mapRepos` line rather than at the end, the `gate{…}` bullet in `lib/env.sh`'s header goes after the `review{…}` bullet, and the `gate*` keys go in the middle of `known_keys` in `tests/readme.test.sh`, not at its end. `sequenced:` records `beside #463 — docs/configuration.md, lib/config-keys.tsv, lib/env.sh, tests/readme.test.sh; gate rows placed before the clock rows (Q13)`.
- **(b) Sequence after #463.** Removes the four-file overlap; #457 waits on #463's implementation and merge.
- **(c) Re-scope:** none worth it; the key files are what `tests/readme.test.sh` requires for any new config key.

**Answer:** **Option (a).** Proceed and coordinate with #455, #456 and #463; the `gate` rows go before #463's, at the placements named above.

## Notes

What the change touches, as read from the code (the subagent's report is not kept):

- New: `scripts/gate.sh` (mode 755), `scripts/gate-mac.sh` if Q6 is (a), `tests/gate.test.sh`, `docs/gate.md`, `changelog.d/457.md`. A `docs/gate.md` page needs adding to the page list at `tests/readme.test.sh:96` and a link from the README's Documentation section.
- Config and doctor: `lib/config-keys.tsv`, the key list in `lib/env.sh`'s header, `docs/configuration.md` (table rows; `tests/review-docs.test.sh` greps line 34 of that file, so rows are added after it), `tests/readme.test.sh` `known_keys`, `scripts/doctor.sh` and `tests/doctor.test.sh` (cases listed in its closing `for` loop), `docs/skills.md` (`## doctor`), `docs/troubleshooting.md`.
- Host command (Q1 (a) or (c)): the template `codeo` and `codeo.1`, `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` then `--force`, `tests/codeo-help.test.sh`, `tests/manpage.test.sh`, `tests/codeo-command.test.sh` (and its `cases=( … )` array), `.devcontainer/README.md`.
- Test constraints found: no system directory in a test's PATH (`tests/system-path.test.sh`; `ssh` is not hidden by `system_mirror`, so the SSH stub goes first on PATH); `grep -q <<<` rather than `producer | grep -q` (`tests/pipefail-safe.test.sh`); a test that runs real git sets `GIT_CONFIG_GLOBAL`, `GIT_CONFIG_NOSYSTEM`, `XDG_CONFIG_HOME`; any `CODEO_*` read needs documenting or a row in `tests/env-allow.tsv`. The `gnu-free` suite is opt-in; my call is to leave `gate.sh` out of it (the gatekeeper is Linux) and keep it free of `sed -i`, `date -d` and bare `sha256sum` anyway.
- Calls I made myself; say so at the approval gate if any is wrong: the gate acts on committed work only; the proof comment names the PR head SHA, the `origin/main` base SHA, wall time and one line per gate; the failure comment carries the last 40 lines of the failing gate's output; the temporary worktrees are removed by an `EXIT` trap on every path, including a signal; the gate never edits `.github/workflows/*` (out of scope, per the issue).
- Exclusive resource: the plan's files fall under `skills/**` or `tests/*-skill.test.sh` only if it touches a skill; as it stands it touches none, so `exclusive:` will be `none`.
- Possible overlap, to be confirmed at the hand-off once #456 has a footprint: `templates/containers/.devcontainer/codeo`, `.devcontainer/codeo`, `templates/containers.manifest` (Q1), and `docs/configuration.md`, `docs/skills.md`, `docs/troubleshooting.md` and `lib/config-keys.tsv` with #455 and #456.

Out of scope and not filed: nothing found so far.


## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-17-codeo-gate-local-merge-queue-457.md` (unstaged, awaiting the engineer's commit) |
| Shape | an executable plan under `docs/plans/`, ten tasks; no separate reference doc (the user-facing description is the new page `docs/gate.md`, a task of the plan) |
| Approved | by the engineer at the review gate; no agy review was asked for |

**Decisions** (Q1-Q13, options rejected in brackets):
- `codeo gate` is a thin `cmd_gate` in the host command that finds the plugin root and execs `scripts/gate.sh` [gate.sh only; wait for #456]. `gate.prReview` (default `off`) is built now against #455's contract, with a stubbed `review.sh` in tests [wait for #455; leave it out].
- Trust: refuse fork PRs and authors without write/maintain/admin, fail closed on an API error [allow-list key; no check]. Worktrees: `main-<sha>` and `trial-<PR>` under `<git-common-dir>/codeo/gate/`; `qc-verdict.sh` runs from the first against the second with exact SHAs, the other gates on the trial merge [dedicated clone; every gate from `origin/main`].
- Lock: `flock -n`, busy is exit 75 [`mkdir` lock]. Mac: a complete `git bundle` and `gate-mac.sh` in one tar stream over `ssh`, `mktemp -d`, Homebrew paths prepended, no `gate.macPath` [`git archive`; the Mac fetching from the gatekeeper].
- Config: `gate.mode`, `gate.macHost`, `gate.macMode`, `gate.prReview`, `gate.queueLabel`, `CODEO_GATE_MAC_HOST`; merging subcommands refuse unless `gate.mode` is `local` [doctor-only mode; fixed label]. Doctor: under `local` no rulesets read, seven `ok` ruleset rows, one conditional `gate` row [skip only on a failed read].
- Exit codes 0, 1, 2, 3, 4, 75, with `origin/main` re-fetched before the merge [two codes only; label removal on every failure]. `watch` loops `next` with `--interval` and `--once`, no unit files shipped [ship unit files].
- Overlaps: proceed and coordinate with #456 (Q11), #455 (Q12) and #463 (Q13); the `gate` rows go before #463's.

**Documentation the plan changes:** `docs/gate.md` (new), `docs/configuration.md`, `docs/skills.md` (`## doctor`), `docs/troubleshooting.md`, `README.md`, `.devcontainer/README.md`, the man page and help text of the host command. No wiki module.

**Intake question resolved:** init asked whether the agy PR review and private-repo fetches depend on #455 and #456 being merged first. They do not: the review is built against #455's contract with a stub, and the gate uses the gatekeeper's own `gh` and git credentials, so it needs none of #456's curl work.

**Not proved by any test:** a real Mac (the SSH worker is stubbed); the engineer's Mac passed `tests/mac-check.sh` in 253 s with bash 5.3.20, so its prerequisites hold.

### Footprint

```
files:      scripts/gate.sh, scripts/gate-mac.sh, scripts/doctor.sh, lib/config-keys.tsv, lib/env.sh, tests/gate.test.sh, tests/gate-mac.test.sh, tests/fixtures/gate-lib.sh, tests/doctor.test.sh, tests/readme.test.sh, tests/codeo-help.test.sh, tests/manpage.test.sh, tests/codeo-command.test.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, docs/gate.md, docs/configuration.md, docs/skills.md, docs/troubleshooting.md, README.md, changelog.d/457.md, docs/plans/2026-12-17-codeo-gate-local-merge-queue-457.md
wiki:       none
exclusive:  none
sequenced:  beside #456 — the host command template, its man page and manifest, their rendered copies, .devcontainer/README.md, doctor.sh, troubleshooting.md, two test files (Q11); beside #455 — docs/configuration.md rows; review.sh pr is a contract only (Q12); beside #463 — docs/configuration.md, lib/config-keys.tsv, lib/env.sh, tests/readme.test.sh; gate rows placed before the clock rows (Q13)
```

## Log

- 2026-12-17 — Q1-Q10 raised · cost: codeo 1.2.0 · 5m · fable-5-2 74k in + 392k cached / 4k out · sonnet-5-5 278k in + 4M cached / 35k out · time: model 5m03s · tools 0m03s · network 0m07s · engineer 0m00s · idle 0m00s · wall 5m13s · on linux-x86_64
- 2026-12-17 — Q11-Q12 raised (overlap with #456 and #455) · cost: codeo 1.2.0 · 20m · fable-5-2 74k in + 392k cached / 4k out · sonnet-5-5 367k in + 6M cached / 91k out · time: model 11m14s · tools 0m23s · network 0m10s · engineer 8m13s · idle 0m00s · wall 20m00s · on linux-x86_64
- 2026-12-17 — plan approved and written; Q13 raised (overlap with #455, #456, #463 on 15 paths) · cost: codeo 1.2.0 · 51m · fable-5-2 74k in + 392k cached / 4k out · sonnet-5-5 380k in + 8.1M cached / 100k out · time: model 12m31s · tools 0m20s · network 0m27s · engineer 37m31s · idle 0m00s · wall 50m49s · on linux-x86_64
- 2026-12-17 — planned: docs/plans/2026-12-17-codeo-gate-local-merge-queue-457.md · cost: codeo 1.2.0 · 1m · sonnet-5-5 4k in + 673k cached / 4k out · time: model 0m18s · tools 0m01s · network 0m12s · engineer 0m00s · idle 0m00s · wall 0m31s · on linux-x86_64
