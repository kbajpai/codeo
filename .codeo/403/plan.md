# Issue #403 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/403 |
| Branch | `feat/403-auto-fast-forward-home-checkout` |
| Updated | 2026-12-17 |

## Where this stands

Nothing is open. Q1-Q10 are answered, the plan is approved and written to `docs/plans/2026-12-17-home-checkout-auto-fast-forward-403.md` (unstaged, for the engineer's review), and the footprint is recorded with `beside #433` and `beside #452`. The next step is `/codeo:implement`.

## Questions

### Q1 — How do the home skills reach the sync: through the project's overlays, or through the skills themselves?

**Why it matters:** it decides which files change, whether four `skill:<name>` leases are taken, and whether a project gets the behaviour from the container files alone or needs a plugin release. In every option the sync itself is one new managed script, `.devcontainer/scripts/home-sync.sh`, that the launcher and the skills both call.

**Options:**
- **(a) recommended** — the `## role-guard` section of each home overlay (`.codeo/overlays/init.md`, `triage.md`, `wiki.md`, `cleanup.md`, and their seeds under `templates/containers/.codeo/overlays/`) gains one sentence: after the role check exits 0, run `bash .devcontainer/scripts/home-sync.sh`, relay the one line it prints, and go on whatever it exits. No `skills/**` file changes and no lease is taken. The cost: overlays are seed files, written only when absent, so a project that already has them adds the sentence by hand (the docs and the changelog say so), and `wiki` has no seed at all.
- (b) each of the four `SKILL.md` files runs the script itself, when the project has it, right after the role guard. Every project gets it with the next plugin release and no overlay edit; it changes four skills (four exclusive `skill:` leases, the inventory pin, four `*-skill.test.sh` files) and the skill would name a file under `.devcontainer/`, which the skills do not do today.
- (c) `role.sh --check <home skill>` runs the sync itself before it answers. No overlay or skill text changes, but a check gains a network call and a write to the checkout, and `hooks/home-guard.sh` runs `role.sh` on every tool call (without `--check`, so it would stay read-only, but the two modes would then differ in kind).

**Answer:**
(a). Each home overlay's `## role-guard` section gets one sentence that runs `home-sync.sh` after the role check exits 0; no `SKILL.md` changes.

### Q2 — Are `/codeo:issue` and `codeo open home` in scope?

**Why it matters:** the issue lists four home skills and four commands. `/codeo:issue` is the fifth home skill (`role.sh` guards it as home-only) and `codeo open home` is the fifth way into the home container; neither is named. Each is one more call site and one more test case.

**Options:**
- **(a) recommended** — both in: `/codeo:issue`'s overlay gets the same sentence as the other four, and `codeo open home` syncs before it opens VS Code, through the same `ready_container` path as `codeo shell home`.
- (b) `/codeo:issue` in, `codeo open home` out.
- (c) neither: exactly the four skills and four commands the issue names.

**Answer:**
(a). `/codeo:issue` and `codeo open home` are in scope too.

### Q3 — May the remote-tracking ref `origin/<baseBranch>` move when the checkout turns out to be ahead or diverged?

**Why it matters:** the third acceptance criterion says "no files or refs are modified" for a dirty, ahead or diverged checkout. A dirty tree is detected before any network call, so nothing at all changes there. Ahead and diverged can only be told apart from behind by asking origin, and a plain `git fetch origin <baseBranch>` moves `refs/remotes/origin/<baseBranch>`. The tests assert whichever reading you choose.

**Options:**
- **(a) recommended** — "refs" means the local branch, `HEAD`, the index and the working tree: none of them changes. `origin/<baseBranch>` may move, as it does on any `git fetch` (`codeo done` already fetches in the home). The sync is then `fetch`, compare, and `git merge --ff-only` only when the branch is strictly behind.
- (b) strictly nothing: the sync reads the remote commit with `git ls-remote`, fetches only when the local branch is an ancestor of it, and otherwise leaves every ref, `origin/<baseBranch>` included, as it was. Diverged and "remote commit unknown locally" look the same before a fetch, so this needs a fetch into a temporary ref that is deleted afterwards; more code and one more network round trip on every entry.

**Answer:**
(a). `origin/<baseBranch>` may move on the fetch; the local branch, `HEAD`, the index and the working tree never change unless the branch is strictly behind.

### Q4 — What happens on a machine with neither `timeout` nor `gtimeout`?

**Why it matters:** the issue asks for the `timeout` → `gtimeout` fallback, and a stock macOS host has neither. The home container always has `timeout`, so this only concerns a host clone (`CODEO_HOME_CLONE`, or `codeo go`/`done` run from one). `upd_git` in `codeo` runs unbounded in that case; here an unbounded fetch could hang `codeo go` offline.

**Options:**
- **(a) recommended** — no sync, and the one notice says why: `home: not synced: neither timeout nor gtimeout is installed (brew install coreutils)`. The bound is never given up.
- (b) the script bounds the fetch itself with a background watchdog in plain bash 3.2 (`sleep` and `kill`). No dependency and always bounded; it is the fiddliest code in the change (a leftover `sleep` to reap, covered with the sleep ledger in the tests).
- (c) run unbounded, as `upd_git` does.

**Answer:**
(a). With neither `timeout` nor `gtimeout`, no sync and one notice saying why.

### Q5 — The bound, and the switches

**Why it matters:** every `codeo shell home` gains one fetch (well under a second online, the whole bound when origin does not answer), so the bound is how long an offline entry waits. The tests need to shorten it, and someone will want it off.

**Options:**
- **(a) recommended** — 10 seconds for the fetch; `CODEO_HOME_SYNC_TIMEOUT=<seconds>` changes it and `CODEO_HOME_SYNC=off` skips the sync silently. Environment only, read by `home-sync.sh`; no new key in `.codeo/config.json` (so no config-keys, doctor or schema work). `plugins.sh`, when a moved pin triggers it, keeps its own 20-second bounds and is not inside the 10.
- (b) as (a), plus a `home.sync` key in `.codeo/config.json` so a project can turn it off for everyone.
- (c) a fixed bound and no switch.

**Answer:**
(a), plus: `codeo-container.sh` forwards `CODEO_HOME_SYNC` and `CODEO_HOME_SYNC_TIMEOUT` from the host environment into the container execs it runs (the sync, the start script, `shell`, `exec`), so host overrides apply to container entry commands too.

### Q6 — A home clone that predates this change has no `home-sync.sh` to run. What does the launcher do then?

**Why it matters:** the script lives in the clone, and the clone that most needs the sync is the stale one that does not have it yet. After one pull the script is there and keeps itself current, so this is about the first entry after upgrading only, and about a project that has not yet run `containers.sh --force`.

**Options:**
- **(a) recommended** — `codeo home`, `shell home`, `go` and `done` print one notice, `home: not synced: this clone has no .devcontainer/scripts/home-sync.sh; run git pull in it once`, and go on. One code path, and the launcher never runs git writes of its own in the clone.
- (b) the launcher carries a minimal fallback of its own (a bounded `git pull --ff-only` when the script is missing), so the first entry self-heals. The rules then live in two places (the script and `codeo-container.sh`), and the fallback is the copy that will drift.

**Answer:**
(a). One notice that names `git pull`, and go on.

### Q7 — For `codeo home`, does the sync run in the launcher before the start script, or inside `devcontainer-start.sh`?

**Why it matters:** the issue's reference list names `devcontainer-start.sh`, but where the sync runs decides whether the start script that then runs is the fresh one, and whether VS Code's "create container" route syncs too.

**Options:**
- **(a) recommended** — in `codeo-container.sh`, after the clone is ensured and before `devcontainer-start.sh` runs, with the plugin refresh left out of the sync (`home-sync.sh --no-plugins`), because the start script's own step 3 runs `plugins.sh` next anyway. The start script that runs is the one just pulled, the plugin is installed once, and `devcontainer-start.sh` does not change. VS Code's route does not sync (it clones fresh at creation, so there is nothing to pull).
- (b) inside `devcontainer-start.sh`, before its plugins step, for the home role only. Also covers a start script re-run by hand, but the script updates itself while it is running, so the rest of that run is the old version working on new files.

**Answer:**
(a). In `codeo-container.sh` before the start script, with `--no-plugins`; `devcontainer-start.sh` does not change.

### Q8 — #433 also changes `docs/troubleshooting.md`: proceed alongside it, or wait?

**Why it matters:** #433 (`fix/433-redact-generic-credential-forms-api`, assignee kbajpai, at `plan`, its plan written and waiting for `/codeo:implement`, container live) lists `docs/troubleshooting.md` in its footprint; so does this plan (Task 5 adds one row per `home: not synced:` reason). Two branches adding rows to the same page merge cleanly unless they touch the same lines, so a conflict, if any, is small and lands on whichever closes second.
**Overlap:** `glob:docs/troubleshooting.md`.
**Options:** proceed and coordinate (recommended: Task 5 appends a new section at the end of the page's existing structure, and `/codeo:implement` and `/codeo:qc` merge `main` each round) · sequence after #433 · re-scope (drop the troubleshooting rows; `docs/home-checkout.md` already carries the same table).

**Answer:**
Proceed and coordinate. #433 edits the unusable-output entry while #403 adds home-sync rows, so the sections are disjoint.

### Q9 — #433 also changes `templates/containers.manifest`: proceed alongside it, or wait?

**Why it matters:** #433 edits `codeo-track.sh`, so its stamp step rewrites `templates/containers.manifest`; this plan's Task 6 rewrites the same file (new revisions for `codeo`, `codeo-container.sh`, `codeo.1` and the new `home-sync.sh` line). The manifest is generated, so a textual conflict has one fix: take `main`'s side and run `bash scripts/containers.sh --stamp` again, but the revision numbers of the two branches must not collide on one file, and they do not (different managed files).
**Overlap:** `glob:templates/containers.manifest` (`#433`, branch `fix/433-redact-generic-credential-forms-api`, kbajpai, step `plan`).
**Options:** proceed and coordinate (recommended: the stamp runs last in Task 6, after merging `main`, so it regenerates the file) · sequence after #433 · re-scope (not possible: the new script needs a manifest line).

**Answer:**
Proceed and coordinate. `templates/containers.manifest` is regenerated by `scripts/containers.sh --stamp` after merging `main`, and the edited template files are disjoint.

### Q10 — #452 also changes `.devcontainer/README.md`: proceed alongside it, or wait?

**Why it matters:** #452 (`fix/452-stop-install-sh-replacing-another`, assignee kbajpai, at `plan`, waiting on its own Q6, container live) lists `.devcontainer/README.md` in its footprint, about the install launcher guard; this plan's Task 5 adds the home-sync paragraph to the home container section of the same file. Different sections, so a conflict is unlikely and small.
**Overlap:** `glob:.devcontainer/README.md` (`#452`).
**Options:** proceed and coordinate (recommended: Task 5 adds a new paragraph in the home container section and merges `main` before it) · sequence after #452 · re-scope (drop the README paragraph; `docs/home-checkout.md` carries the full text).

**Answer:**
Proceed and coordinate.

## Notes

- My calls, stated so they can be corrected at the draft: one pull request; the script is bash 3.2 and BSD safe, wraps its body in a function so pulling a new copy of itself mid-run is harmless, always exits 0 (2 on a usage error), and acts only when `role.sh` answers `home`, so an issue checkout, a stray clone and a hosted session are never touched; a home folder off the base branch (`stale:?`) gets one notice and no pull; untracked files do not count as dirty, as the issue says; everything the sync prints from `codeo go` and `codeo done` goes to stderr, so `go`'s stdout stays its three lines.
- Overlap: #421, #433, #451 and #452 are at `init` with no footprint and no changed files, so there is nothing to compare yet.


## Outcome

Plan: `docs/plans/2026-12-17-home-checkout-auto-fast-forward-403.md` (unstaged, for the engineer's review and commit). Shape: an executable plan under `docs/plans/` in six tasks; no separate reference doc, because the decisions fit the plan's decision record.

**Decisions** (Q1-Q10): one managed script, `.devcontainer/scripts/home-sync.sh`, owns every rule and is called from the launcher and from the home overlays' `## role-guard` sections (no `SKILL.md` change, so no `skill:` lease); `/codeo:issue` and `codeo open home` are in scope; `origin/<base>` may move on the fetch while the local branch, index and tree never change unless strictly behind; no `timeout`/`gtimeout` means no sync and a notice; 10 s bound with `CODEO_HOME_SYNC_TIMEOUT` and `CODEO_HOME_SYNC=off`, both forwarded by `codeo-container.sh` into the container execs, no config key; a clone without the script gets one notice; `codeo home` syncs in `codeo-container.sh` with `--no-plugins`; `devcontainer-start.sh` unchanged. Overlaps with #433 (`docs/troubleshooting.md`, `templates/containers.manifest`) and #452 (`.devcontainer/README.md`): proceed and coordinate.
**Rejected:** four `SKILL.md` edits, the sync inside `role.sh --check`, a fallback `git pull` in the launcher, a `home.sync` config key, an unbounded fetch.
**Documentation the plan changes:** `docs/home-checkout.md`, `.devcontainer/README.md`, `docs/troubleshooting.md`, the `codeo` help text and `codeo.1`, `changelog.d/403.md`. No wiki module. No intake question was resolved here and no issue was filed.

### Footprint

```
files:      .devcontainer/scripts/home-sync.sh, .devcontainer/codeo, .devcontainer/codeo-container.sh, .devcontainer/codeo.1, .devcontainer/README.md, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, templates/containers/.codeo/overlays/init.md, templates/containers/.codeo/overlays/triage.md, templates/containers/.codeo/overlays/cleanup.md, templates/containers/.codeo/overlays/issue.md, .codeo/overlays/init.md, .codeo/overlays/triage.md, .codeo/overlays/wiki.md, .codeo/overlays/cleanup.md, .codeo/overlays/issue.md, tests/home-sync.test.sh, tests/home-sync-overlays.test.sh, tests/cmd-mode.test.sh, tests/codeo-command-go-done-serve.test.sh, docs/home-checkout.md, docs/troubleshooting.md, docs/plans/2026-12-17-home-checkout-auto-fast-forward-403.md, changelog.d/403.md
wiki:       none
exclusive:  none
sequenced:  beside #433 — docs/troubleshooting.md, disjoint entries (Q8); beside #433 — templates/containers.manifest, regenerated by --stamp after merging main (Q9); beside #452 — .devcontainer/README.md, different sections (Q10)
```


## Log

- 2026-12-17 — Q1-Q7 raised · cost: codeo 1.3.0 · 3m · fable-5-2 151k in + 1.2M cached / 16k out · time: model 2m49s · tools 0m08s · network 0m01s · engineer 0m00s · idle 0m00s · wall 2m58s · on linux-x86_64
- 2026-12-17 — plan approved and written; Q8-Q9 raised (overlap with #433) · cost: codeo 1.3.0 · 30m · fable-5-2 157k in + 1.4M cached / 17k out · sonnet-5-5 179k in + 1.5M cached / 26k out · time: model 5m55s · tools 0m17s · network 0m06s · engineer 23m39s · idle 0m00s · wall 29m57s · on linux-x86_64
- 2026-12-17 — Q8-Q9 answered; footprint committed; Q10 raised (overlap with #452) · cost: codeo 1.3.0 · 31m · fable-5-2 157k in + 1.4M cached / 17k out · sonnet-5-5 182k in + 2.1M cached / 27k out · time: model 6m13s · tools 0m22s · network 0m14s · engineer 24m23s · idle 0m00s · wall 31m12s · on linux-x86_64
- 2026-12-17 — planned: docs/plans/2026-12-17-home-checkout-auto-fast-forward-403.md · cost: codeo 1.3.0 · 32m · fable-5-2 157k in + 1.4M cached / 17k out · sonnet-5-5 185k in + 3.1M cached / 31k out · time: model 6m30s · tools 0m31s · network 0m19s · engineer 25m08s · idle 0m00s · wall 32m28s · on linux-x86_64
