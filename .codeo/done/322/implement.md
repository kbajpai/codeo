# Issue #322 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/322 |
| Branch | `docs/322-add-user-facing-github-wiki` |
| Updated | 2026-12-09 |

## Where this stands

Round 3 answered `qc.md` round 2: G1-G13 are fixed and reviewed. Round 2 answered round 1 (F1-F12). Task 10 stays the engineer's: it needs the merged skill and a run in the home checkout. Nothing is open. The next step is `/codeo:qc`.

## Questions

None. The overlaps with #294, #325 and #326 were answered at plan time (Q9-Q12); `overlap.sh` still lists #326's `tests/fixtures/agy/*` and `tests/review.test.sh`, which Q12 covers.

## Notes

- Rebased/merged: `sync-main.sh` merged origin/main twice with no conflict. It also changed on main: `docs/setting-up.md` (#294); this branch's one-clause edit there merged cleanly.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-09-user-facing-wiki-322.md` |
| Tasks | 1-9 complete; 10 is engineer-only |
| Build | suite `shell` build is `true`: ran, exit 0 |

**Built:**
- `scripts/wiki.sh` (verbs settings, status, stage, generate, check, clone, diff, publish, clean, touched), the `wiki` point of `scripts/review.sh` plus `review.sh refuses`, `github.sh pr files`, `lib/wiki/*`.
- `/codeo:wiki` (`skills/wiki/SKILL.md`, rules wiki-01..05), step 13a of `/codeo:close` (rule close-19), the `wiki` doctor row, config keys `wiki` and `wiki.publish`, extension points `wiki/role-guard` and `wiki/pages`, `wiki` as a home-only role entry (container files restamped), this repository's overlay and `"wiki": {"publish": true}`.
- Tests: `tests/wiki.test.sh`, `review-wiki`, `wiki-skill`, `agy-fixtures`, additions to `close-skill`, `agy-cue`, `role`, `role-guard`, `doctor`, `github`, `readme`, `inventory`.

**Documentation changed:** `docs/wiki.md`, `skills.md`, `skills-inventory.md`, `review-engine.md`, `handoff.md`, `home-checkout.md`, `setting-up.md`, `troubleshooting.md`, `extension-points.md`, `configuration.md`, `README.md`, `changelog.d/322.md`.

**Deviations from the plan:**
- Extra rule `wiki-05` (the role-guard refusal has no override).
- `wiki.sh check` stops reading `pages.md` at a `## Guidance` heading so regeneration notes cannot allow a page name.
- The final review found that `review.agy.repoContext: true` would export the committed tree for the wiki point; the point now forces it off (test added).
- A `**wiki.**` entry in `docs/troubleshooting.md` and a twenty-sixth check in `tests/readme.test.sh`.
- `skills/wiki/SKILL.md` step 9 ends with the closing block, as `tests/closing-block.test.sh` requires.

**Left for the engineer (Task 10):** save a first page in the wiki editor so `<repo>.wiki.git` exists; sign agy in on their machine; run `/codeo:wiki` once and answer its offer. Not run here: a live agy call on the finished skill and any push to the wiki.

**Checks run:** whole `bash tests/run.sh` after the final merge: all cases passed. Minors the task reviews left (see the SDD ledger) are non-blocking.

### Round 2 — 2026-12-10

(send-back from qc.md round 1)

| | |
|---|---|
| Commit | `37c970b` fix(wiki): fix the QC round 1 findings in the wiki scripts, skills and docs |
| Build | suite `shell` build is `true`: ran, exit 0 |
| Review | task review: spec ✅ for F1-F12 and every minor, no Critical or Important finding |

**Fixed** (each with a test written first):
- F1: step 13a of `/codeo:close` reads `${CLAUDE_PLUGIN_ROOT}/skills/wiki/SKILL.md`.
- F2: `<clone>`, `<stage>` and `<scratch>` are three sibling `mktemp -d` directories in `skills/wiki/SKILL.md`; step 9 and close 13a clean all three.
- F3: `wiki.sh manifest <stage>` builds the list `generate` sends (one shared list-builder); the skill's step 3 calls it, so `--fresh` shows its manifest.
- F4: `wiki: no change` is exit 3 in `diff` and `publish`; a failed commit stays exit 1; `diff` no longer reads an unexpected git failure as no change.
- F5: `check` refuses an answer that lacks a listed page; `stage` refuses a page list over eight names.
- F6: `touched` excludes the configured plansDir.
- F8: `require_clone` refuses a local `pushurl`, `core.hooksPath` or a non-sample hook.
- F9-F12: four documentation sentences corrected.
- Minors: nested skill files, missing `iconv`, the manifest printed once, folded YAML descriptions, `clean`'s message.

**Deviations:** `tests/agy-cue.test.sh` changed to pin `wiki.sh manifest <stage>` in the wiki skill's step 3; `touched` in the root-as-docs case still excludes a literal `plans/`. F7 (three files outside the footprint) is the plan's to record, not changed here.

**Deferred minors from the task review:** an empty-string `plansDir` makes `touched` never fire; `require_clone` is a deny-list and does not refuse other local-config keys (`core.fsmonitor`, `core.sshCommand`, `url.*.insteadOf`); `diff_with_nothing_changed_exits_one` keeps its old name; docs say "outside `plans/`" for the root-as-docs case; one `touched` combination is untested.

**Checks run:** whole `bash tests/run.sh` by the implementer after the last change: all cases passed, exit 0.

### Round 3 — 2026-12-10

(send-back from qc.md round 2)

| | |
|---|---|
| Commits | `6356699` (G1-G13), `c658fbd` (branch and non-page changes), `d9344dd` (`-z` parsing) |
| Build | suite `shell` build is `true`: ran, exit 0 |
| Review | task review of `6356699`: all of G1-G13 ✅; scoped re-reviews of the two follow-ups |

**Fixed** (each with a test written first):
- G1: `diff` and `publish` ask the remote for its head (`ls-remote --symref origin HEAD`) and require the clone's `HEAD` to equal it and the clone to be on the branch the remote's `HEAD` names; the clone's config is read with `--includes` and accepted only from an allow-list; `publish` pushes `HEAD:refs/heads/<that branch>`; a clone with changes beyond top-level `*.md` pages (both sides of a rename, read from `git status -z`) is refused; `diff` prints page text whatever the clone's attributes say.
- G2: a stub agy commits into a sibling `tmp.*` clone during a real `generate`, and `diff` and `publish` then refuse with the remote unchanged; direct tests for a planted commit, `pushInsteadOf`, `include.path`, another branch, and non-page files.
- G3: `clone` exits 20 only when git says the repository was not found; other failures exit 1 with git's line; `status` reports `unknown` for them. G4: `codeo:` lines for failed `git archive` and `git add`. G5, G6, G10, G11: documentation corrected. G7: `_Sidebar` counts toward the cap of eight. G8: an empty plans directory guard. G9: control characters in page content other than tab and newline are refused. G12: test renamed. G13: skill steps 0 and 1 name step 9.

**Deviations:** `tests/doctor.test.sh` changed because it relied on any `ls-remote` failure reading as missing. The G8 test passes without the fix (the plans-directory lookup falls back to `docs/plans` for an empty value); the guard is fixed regardless.

**Deferred minors:** CRLF in page content is refused instead of normalised; a remote that moves between the head check and the push is rejected by the push (exit 21) and the commit undone; `clone` of an empty remote reports a generic line; from round 2, the empty-plansDir test does not discriminate.

**Checks run:** whole `bash tests/run.sh` by the implementer after each commit: all cases passed, exit 0.

### Round 4 — 2026-12-10

(send-back from qc.md round 3)

| | |
|---|---|
| Commits | `6deb017` (H1-H12), `1f7ac3c` (worktree config, the guarantee's wording) |
| Build | suite `shell` build is `true`: ran, exit 0 |
| Review | task review of `6deb017`: all of H1-H12 ✅, two Important found and fixed in `1f7ac3c` (read directly, not re-reviewed) |

**Fixed** (each with a test written first):
- H1: the skill clones the wiki again after `generate` and runs `diff` and `publish` on that fresh clone, so nothing agy planted in the old clone is pushed. Every git call on a clone runs with `GIT_NO_REPLACE_OBJECTS=1`; `require_clone` refuses any ref other than the wiki's own branch and `refs/remotes/origin/*`, `info/grafts`, `objects/info/alternates` and `.git/config.worktree`, and its config allow-list names `extensions.objectformat` and `extensions.refstorage` only.
- H3: agy's environment drops every `CODEO_*` variable and `OLDPWD`; the containment test asserts that, the scratch directory's contents, and that a commit and a replace ref planted in the old clone never reach the remote through the documented sequence. The docs say agy is not confined and state what the checks cover (the pages in the fresh clone's diff) and what they do not (global git config, the staged page list, the plugin files; `CLAUDE_PROJECT_DIR` and `CLAUDE_PLUGIN_ROOT` still reach agy).
- H2: `clone` passes `--template=` and `--no-tags`. H4: troubleshooting and wiki.md say only "Repository not found" reads as missing, including for a private wiki. H5: `diff --out <file>` writes the full diff; the skill shows the whole file. H6: `stage` refuses a list without `Home`. H7: fenced and inline code is stripped before the link scan. H8: bidirectional controls are refused. H9: `touched` checks both directory reads. H10: `core.symlinks` is allowed. H11: a failed commit reports git's own line. H12: the agy failure line prints once.

**Deviations:** `remote.origin.tagopt` joined the allow-list because `clone` passes `--no-tags`. Two existing tests create `.git/hooks` and `.git/info` themselves because `clone --template=` leaves them out. `touched` prints two `codeo:` lines when the config is unreadable (the reader's and its own).

**Deferred minors:** agy can still write into the repository's working tree (documented, not prevented); a wiki tag made by hand in a clone is refused with the ref line; the real agy CLI's need for `CODEO_*` or `OLDPWD` is untested (the stub does not need them).

**Checks run:** whole `bash tests/run.sh` by the implementer after each commit: all cases passed, exit 0.

### Round 5 — 2026-12-10

(send-back from qc.md round 4)

| | |
|---|---|
| Commits | `774f2e6` (I1-I12), `a1c334b` (the fingerprint's coverage) |
| Build | suite `shell` build is `true`: ran, exit 0 |
| Review | task review of `774f2e6`: all of I1-I12 ✅; two Important gaps (plugin hash coverage, the repository's own git config and hooks) and Minors found and fixed in `a1c334b` (not re-reviewed) |

**Fixed** (each with a test written first):
- I1 (Q2: detect and refuse): `wiki.sh fingerprint <out> <stage>` and `fingerprint-check <before> <stage>` record and compare the project's `HEAD` with its symbolic ref, refs, working-tree status and `git diff HEAD`, the stash, the global, XDG and system git config, the repository's `.git/config`, non-sample hooks and `info/attributes` and `info/exclude`, the whole plugin root (path, mode and content or link target of every entry) and every file in the stage. A difference prints one `codeo:` line naming what changed and exits 22; the skill takes the fingerprint right before `generate` and checks it right after, goes to step 9 and publishes nothing; close step 13a treats it as a failure that never fails the close. The stub agy has a `pages-touch` mode, and a test changes each target in turn.
- I2: `diff` prints `tree: <id>` last and writes `<out>.tree`, built in a temporary index with `add -A`; `publish --tree <id>` is required with `--confirmed`, refuses a missing or different id with exit 2, re-reads the tree after its own `add -A`, commits and pushes with `--no-verify -c core.hooksPath=/dev/null`; `require_clone` refuses a push URL that differs from the fetch URL.
- I3-I12: docs and the test comment corrected, `clone --origin origin`, `stage` reads `ls-tree -z`, `touched` exits 2 on a config failure, `--no-color`, a push the remote accepted before a timeout is kept, the published count is the changed pages (`--no-renames`), the docs for `CODEO_*` and the `stage` fetch corrected, a `note:` for a page of another format beside a generated one.

**Deviations:** `fingerprint` takes the stage directory as a second argument. The tree recheck after `add -A` in `publish` has no test of its own (the window is not reachable from a test).

**Deferred minors:** a global `url.*.insteadOf` for fetch only stays allowed (a change to it by agy is caught by the fingerprint); anything the engineer changes in the checkout during the agy run, up to about ten minutes, reads as agy's change and stops the step with exit 22 (the skill and docs say so); a plugin installed where something else writes during the run fails closed.

**Checks run:** whole `bash tests/run.sh` by the implementer after each commit: all cases passed, exit 0.

### Round 6 — 2026-12-10

(send-back from qc.md round 5)

| | |
|---|---|
| Commits | `a8da3cd` (J1-J11), `ccab2e9` (the docs and tests for the push-URL rule) |
| Build | suite `shell` build is `true`: ran, exit 0 |
| Review | task review of `a8da3cd`: all of J1-J11 ✅, one Important (a stale docs sentence) fixed in `ccab2e9` (read directly, not re-reviewed) |

**Fixed** (each with a test written first):
- J1: `fingerprint` hashes `HEAD` and its symbolic ref and the refs under `refs/heads`, `refs/tags`, `refs/stash` and `refs/replace` only, so a remote-tracking ref or a `refs/codeo/*` ref updated by the live-signal beat, a fetch or an autofetch no longer stops a refresh; a branch, tag, stash or replace-ref change still exits 22.
- J2: the clone check accepts a push URL that is the fetch URL, or the same `owner/name.wiki` on github.com over `https://`, `git@github.com:` or `ssh://git@github.com/` (a `push-url-ok` subcommand carries the comparison); a different host, repository, port, trailing slash or user, `http://`, `file://` and local paths are refused.
- J3: `fingerprint` also prints its lines; `fingerprint-check` takes the baseline from a file, stdin or `--baseline-text`; the skill keeps the printed baseline and compares a `sha256sum` of `scripts/wiki.sh`, `scripts/review.sh` and `lib/env.sh` before and after `generate`; docs/wiki.md says the detection assumes agy does not target the detector.
- J4: `publish` compares the real index's `write-tree` with `--tree`. J5: config, hooks and info come from the common git directory, and included, global and system config files are followed, honouring `GIT_CONFIG_GLOBAL` and `GIT_CONFIG_SYSTEM`. J6: `fingerprint` fails with one `codeo:` line when git cannot read the project. J7: `pr files` also lists `previous_filename`. J8: the untrue statements corrected (docs/handoff.md, docs/wiki.md, the `diff` header) and `stage` prints a `left out:` line for symlinks and whitespace names. J9: close step 13a names the workflow preamble. J10: `stage` refuses a page name outside `[A-Za-z0-9_.-]`. J11: troubleshooting entries for exit 22 and the push-URL refusal.

**Deviations:** the untrue "writes nothing in the repository" sentence was in docs/handoff.md, not docs/home-checkout.md. The skill's `sha256sum` line needed an exact-form allowance in `tests/wiki-skill.test.sh` and `tests/skills.test.sh` check 3.

**Deferred minors:** the include-following part of the fingerprint needs git 2.26 or later and is empty on older git without failing (untested); the sha256 comparison is made by the model following the skill, not enforced by a script.

**Checks run:** whole `bash tests/run.sh` by the implementer after each commit: all cases passed, exit 0.

### Round 7 — 2026-12-10

(send-back from qc.md round 6)

| | |
|---|---|
| Commits | `063b8a6` (merge of origin/main), `b14c319` (K1-K7), `51f5eb7` (the review's follow-up on exit 21 and step 6) |
| Build | suite `shell` build is `true`: ran, exit 0 |
| Review | task review of `b14c319`: K1-K7 all ✅, one Important and one Minor in skills/wiki/SKILL.md, fixed in `51f5eb7` (read directly, not re-reviewed) |

**Merge from the base branch.** `sync-main.sh` merged `origin/main` (#325, the agy read-only boundary) and stopped on two conflicts, resolved against both changes' intent: `docs/review-engine.md` (the status paragraph keeps main's "No read-only boundary around agy is built either; the recorded boundary findings are under Limits" and this branch's sentence on the `wiki` point) and `tests/fixtures/agy/README.md` (the table keeps this branch's two pages rows and main's five boundary rows). Also changed on main and re-checked against this branch: `.devcontainer/scripts/role.sh`, `README.md`, `docs/configuration.md`, `docs/extension-points.md`, `docs/handoff.md`, `docs/home-checkout.md`, `docs/setting-up.md`, `docs/skills-inventory.md`, `docs/skills.md`, `docs/troubleshooting.md`, `tests/agy-fixtures.test.sh`, `tests/review-docs.test.sh` — each merged without conflict; `bash tests/run.sh review-docs`, `agy-fixtures` pass.

**Fixed** (each with a test written first, except the two pins in `51f5eb7`):
- K1 (blocking, Q3 answered): step 13a of `/codeo:close` follows the wiki skill's workflow preamble except its role check, and steps 1-9; the wiki skill's role check stays for `/codeo:wiki` run by hand, with one sentence beside it saying the close's own check stands in when the close runs the steps in place; docs/skills.md and docs/wiki.md say which checkout runs which.
- K2 (blocking): `fingerprint` ends with a `digest` line over the others, and `fingerprint-check` exits 2 on a baseline that lacks a key, repeats one, holds an unknown key, has a non-64-hex value or a digest that does not match; any run of spaces or tabs separates a key from its value; missing config files are hashed so every value is 64 hex.
- K3: a push that failed with the remote unreachable afterwards keeps the commit and exits 21 with "outcome unknown"; step 8 of the skill tells the engineer to check the wiki and stops instead of offering a retry (`51f5eb7`). K4: `stage` prints `left out:` for a file whose staged name another file took. K5: the skill names `shasum -a 256` for `sha256sum`, in the same three paths. K6: the status item excludes `.claude/settings.local.json` and nothing else. K7: the `diff` header describes the temporary index; `require_clone` surfaces an invalid `wiki.publish`; four messages no longer carry "run /codeo:wiki again" and the skill appends it (step 6 now does too, `51f5eb7`).

**Deviations:** none from the plan. **Deferred minors:** `require_clone` accepts a literal `publish=false`; uppercase hex in a retyped baseline is refused; the digest line is optional so a baseline from an older run still works; `docs/handoff.md` and `docs/home-checkout.md` still say the on-demand skill is home-only, which holds.

**Checks run:** the implementer's whole `bash tests/run.sh` on the final tree (`51f5eb7`): all cases passed, exit 0.

### Round 8 — 2026-12-10

(send-back from qc.md round 7)

| | |
|---|---|
| Commits | `46f2771` (L1-L7) |
| Build | suite `shell` build is `true`: ran, exit 0 |
| Review | task review of `46f2771`: L1-L7 all ✅, no Critical or Important finding, four Minor |

`sync-main.sh` reported that the branch already contains `origin/main`; nothing to merge or re-check.

**Fixed** (each with a test written first and seen failing):
- L1 (blocking): step 4 of the wiki skill is a numbered order, each item its own call — the fingerprint, then the direct hash, then `generate` in the background, then the wait, then the hash again and the comparison, then `fingerprint-check` — and opens by saying both baselines are taken before agy starts. `tests/wiki-skill.test.sh` compares the line positions of the verbs in step 4 and fails when the order is swapped.
- L2: `fingerprint` gains an `untracked` item (the contents of untracked, non-ignored files, `.claude/settings.local.json` left out) and a `state` item (every file under `.codeo/`, by name and content); both are required keys of a baseline and covered by the digest, so a baseline from an earlier run now exits 2. docs/wiki.md, docs/troubleshooting.md and the header comment list both, and docs/wiki.md says the engineer must not edit the checkout during the generate window.
- L3: docs/wiki.md and docs/troubleshooting.md state the push-URL rule as the code applies it (equal to the fetch URL, or the same wiki over the three github.com forms; a fetch URL the engineer's own config points at another host is accepted when the push URL equals it).
- L4: `check` maps spaces to `-` and strips `#…` in links, so `[[Getting started]]`, `[[Troubleshooting#Some section]]` and `[[Text|Page#x]]` are accepted; unknown pages and control characters are still refused.
- L5: the close's failure lines end "run /codeo:wiki from the home checkout to retry"; the wiki skill says which suffix applies when. L6: step 13a states that the refresh holds any lease and the lock while it runs; no reordering. L7: the plugin root comes from `CODEO_PLUGIN_ROOT`, the script's own location, and the plugin-copy tests run the copy's own script.

**Deviations:** none. `lib/wiki/prompt.txt` is unchanged because it only asks for `[[Page]]` links and restricts nothing.

**Deferred minors:** a `.codeo` that is itself a symlink, and symlinks inside `.codeo`, are not followed by the `state` item; hashing costs about 3 ms per untracked file (3000 files take about 10 s, run twice per refresh); a file something else appends to during the generate window now trips the check on a content change, not only on appearing or disappearing. The first whole-suite run of this round failed once in `live-signal.test.sh` (`hook_two_simultaneous_hooks_take_once`), which the implementer reads as a timing race under load unrelated to this change (3 of 3 alone, and the rerun passed).

**Checks run:** the implementer's whole `bash tests/run.sh` on the final tree: all cases passed, exit 0.

### Round 9 — 2026-12-10

(send-back from qc.md round 8)

| | |
|---|---|
| Commits | `e3d08b5` (M1-M11), `bfea24a` (the review's follow-up: every git call on the clone hook-free, doctor's credentials row, a bounded `tree_hash`) |
| Build | suite `shell` build is `true`: ran, exit 0 |
| Review | task review of `e3d08b5`: M1 and M3-M11 ✅; M2 partly (other git calls on the clone ran the engineer's global hooks) and doctor's credentials row, both fixed in `bfea24a` (the wrapper diff read directly, not re-reviewed) |

`sync-main.sh` reported that the branch already contains `origin/main`; nothing to merge or re-check.

**Fixed** (each with a test written first and seen failing, except the 2000-file timing test):
- M1 (blocking): a `gitignore` fingerprint item hashes `core.excludesFile`, `core.attributesFile` and the XDG `git/ignore` and `git/attributes` defaults; a stub agy that plants a file and hides it through the global ignore file exits 22.
- M2 (blocking): `repohooks` hashes the directory `git rev-parse --git-path hooks` names (so `core.hooksPath` is followed), a `globalhooks` item hashes a global `core.hooksPath` directory, and every git call on the wiki clone or its temporary index goes through `clone_git` / `clone_net_git` (`-c core.hooksPath=/dev/null`), `clone` included; a marker test with eight global hooks (`post-index-change`, `reference-transaction`, `post-commit`, `pre-commit`, `commit-msg`, `pre-push`, `post-checkout`, `post-merge`) over a full clone, diff, publish and refused-push undo leaves no marker, and failed against the earlier script. docs/wiki.md lists the watched places once as the whole of what is detected, and says a place outside the list is the documented limit.
- M3: a missing wiki read without https credentials exits 20 from `clone` with the bootstrap line and both remedies; `status` adds `reason=credentials` and doctor's row says "no wiki found, or not reachable without credentials". M4: `check` skips link targets that contain `/` or end in an image or `.pdf` extension. M5: the exit-22 sentence names a tag a fetch follows. M6: `core.quotePath=false` on the stat and diff the engineer reads. M7: a failed `git add -N` dies. M8: symlinks under `.codeo` (and a symlinked `.codeo`) are in the `state` item. M9: with the plugin root holding the project, `tree_hash` drops ignored entries and `.claude/settings.local.json` in one awk pass (2000 ignored files in about 3 s). M10: `usage` and the changelog list `fingerprint`, `fingerprint-check` and `push-url-ok`. M11: docs/wiki.md says a refresh deletes hand-made `_Footer.md` and `_Header.md`.

**Deviations:** none from the plan.

**Deferred minors:** an empty `.claude` directory made after the baseline is not seen when the plugin root is the project; the list of ignored paths still costs time proportional to the number of ignored entries in that case; the 2000-file timing test was not run against the old pruning, so it has no failing run.

**Environment note.** The implementer's last whole-suite run exited 1 with four failures in `intake.test.sh`. The cause was a stray line in the engineer's real global git config, `[core] hooksPath = /tmp/tmp.PEEuc38qFU/h/hk`, written at 17:54 during the implementer's manual hook experiments with `GIT_CONFIG_GLOBAL` pointing at the real file; the path no longer held a usable hooks directory and disabled every global hook. The line was removed from `/home/dev/.config/git/config` (a backup is at `/tmp/claude-1000/gitconfig.backup-before-hookspath-removal`), `intake.test.sh` passed, and the whole suite on `bfea24a` passed again with the global config unchanged afterwards, so no test writes it.

**Checks run:** whole `bash tests/run.sh` on the final tree (`bfea24a`): all cases passed, exit 0.

### Round 10 — 2026-12-10

(send-back from qc.md round 9)

| | |
|---|---|
| Commits | `c8f6ac6` (N1-N9), `4514cd6` (the review's follow-up: the ignored-ignore-file walk bounded, links in list continuations read, the XDG global config read) |
| Build | suite `shell` build is `true`: ran, exit 0 |
| Review | task review of `c8f6ac6`: N1, N2, N4, N5, N6, N8, N9 ✅; two Important items, N3 (the walk of a directory holding an ignored `.gitignore` took 17 s for a 5000-file `.venv` and tripped on a change inside it) and N7 (every 4-space-indented line was skipped, so a broken link in a list continuation published), both fixed in `4514cd6` (the diff read directly, not re-reviewed) |

`sync-main.sh` reported that the branch already contains `origin/main`; nothing to merge or re-check.

**Fixed** (each with a test written first and seen failing):
- N1 (blocking): an `index` fingerprint item hashes `git ls-files -v -s` and the content of tracked files flagged `skip-worktree` or `assume-unchanged`, so an edit hidden by either flag, set before or after the baseline, exits 22.
- N2 (blocking): the global `core.hooksPath` read follows `include.path` and `includeIf`; the follow-up reads it with `config --show-scope --includes --get-regexp` because `git config --global --get` reads only `~/.gitconfig` when that file exists, which missed a value in the XDG config. Stub cases cover a global include, an `includeIf` and an XDG include of `core.hooksPath`, and an include of `core.excludesFile`.
- N3: the ignored `.gitignore` and `.gitattributes` files are hashed, and in their directories one bounded `find` hashes only `CLAUDE.md`, `AGENTS.md`, `GEMINI.md`, `.mcp.json`, anything under `.claude/` and executables in a `hooks` or `.githooks` directory, not the directory's content; a 5000-file `.venv` no longer slows `fingerprint` or trips the check. docs/wiki.md says an ignored directory is watched by those files, not by its content.
- N4: files inside an untracked nested repository are hashed. N5: docs/wiki.md and docs/troubleshooting.md say a commit or `push -u` in another linked worktree during the run gives exit 22. N6: `-c core.fsmonitor=false` in `clone_git` and `clone_net_git`. N7: an indented line is code only after a blank line or another code line and outside an open list item; fenced, double-backtick and indented code are skipped. N8: the right-hand side of `[[A|B]]` must name a page, the left is only text. N9: docs/troubleshooting.md separates the credentials case from "no wiki repository yet" and its nested backticks are fixed.

**Deviations:** none from the plan.

**Deferred minors:** the `index` content hash loops over flagged files in bash (1.3 s with 300 flagged files); the `hooks` rule in `ignored_dir_files` matches `*/hooks/*`, so an ignored directory whose own path contains `/hooks/` may hash a few more files; `.codeo` itself is unchanged.

**Checks run:** whole `bash tests/run.sh` on the final tree (`4514cd6`): all cases passed, exit 0; shellcheck clean; the engineer's global git config was identical after the run (`core.hooksPath` unset).

## Log

- 2026-12-09 — implemented plan Tasks 1-9; Task 10 left to the engineer · cost: codeo 1.1.0 · 0m · sonnet-5-5 15k in + 608k cached / 3k out
- 2026-12-10 — round 2: QC round 1 findings fixed · cost: codeo 1.1.0 · 20m · sonnet-5-5 249k in + 7.5M cached / 45k out
- 2026-12-10 — round 3: QC round 2 findings fixed · cost: codeo 1.1.0 · 53m · sonnet-5-5 315k in + 16.2M cached / 83k out
- 2026-12-10 — round 4: QC round 3 findings fixed · cost: codeo 1.1.0 · 31m · sonnet-5-5 279k in + 9.5M cached / 76k out
- 2026-12-10 — round 5: QC round 4 findings fixed · cost: codeo 1.1.0 · 36m · sonnet-5-5 488k in + 12.5M cached / 85k out
- 2026-12-10 — round 6: QC round 5 findings fixed · cost: codeo 1.1.0 · 44m · sonnet-5-5 281k in + 13.6M cached / 75k out
- 2026-12-10 — round 7: merged origin/main, QC round 6 findings fixed · cost: codeo 1.1.0 · 29m · sonnet-5-5 283k in + 14.8M cached / 64k out
- 2026-12-10 — round 8: QC round 7 findings fixed · cost: codeo 1.1.0 · 31m · opus-5-5 245k in + 289k cached / 732 out · sonnet-5-5 279k in + 10M cached / 51k out
- 2026-12-10 — round 9: QC round 8 findings fixed · cost: codeo 1.1.0 · 59m · sonnet-5-5 659k in + 18.7M cached / 95k out
- 2026-12-10 — round 10: QC round 9 findings fixed · cost: codeo 1.1.0 · 53m · sonnet-5-5 565k in + 14.1M cached / 91k out
