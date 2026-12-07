# Correct the stale doc statements left after the #286 README pass — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every statement the #286 pass left wrong in the docs, the man page and the cleanup overlay matches what the code does (#298), with no behaviour change.

**Architecture:** One task per page or concern, in this order: the overlay (a test pins it), the troubleshooting page, the template and installing pages, the README sample, the setup page, the "not verified" wording, then the man page last because it is the one file #301 also stamps (Q1). Where a sentence is pinned by a test the test changes first and fails; where a statement is a fact about the code the task reads the code before it writes.

**Tech Stack:** Markdown, roff (the man page), bash tests (`bash tests/run.sh [pattern]`).

**Spec:** none; the issue (`.codeo/298/issue.md`) and the answers to Q1-Q4 in `.codeo/298/plan.md` are the design.

## Global Constraints

- Docs, the man page, the cleanup overlay and its template seed only. No script's behaviour changes; `.sbx/codeo-sandbox.sh`, `.devcontainer/codeo-*.sh` and `scripts/` are read, never edited.
- No issue numbers and no "now", "no longer", "yet" or "still" wording in any sentence written into a page: the pages say what the system does.
- The man page is edited in `templates/containers/.devcontainer/codeo.1` only. Then `bash tools/man-embed.sh` (copies it into the template `codeo`), `bash scripts/containers.sh --stamp` (next revision and `templates/containers.manifest`) and `bash scripts/containers.sh --force` (this repository's own `.devcontainer/codeo`, `codeo.1`) follow, in that order (`CONTRIBUTING.md`). `SHA256SUMS` is rewritten by `tools/release.sh prepare`, not here.
- The overlay seed `templates/containers/.codeo/overlays/cleanup.md` and `.codeo/overlays/cleanup.md` are edited by hand and kept identical but for their placeholders (`@CODENAME@`, `@REPO_SLUG@`). The issue's `templates/overlays` path does not exist; the seed lives under `templates/containers/.codeo/overlays/`.
- Items found already correct are reported, not edited: the #199 `CODEO_OWNER` wording (`CHANGELOG.md:18` is right) and the `.devcontainer/README.md` "not verified on a real Mac / real host" sentences (lines 374-375, which state the fact without "yet"). The v1.1.0 changelog line "the six files" (`CHANGELOG.md:68`) is left as released (Q4).
- #301 changes the same man page, `codeo` template, manifest, `docs/setting-up.md` and `.devcontainer/README.md` in other sentences. Proceed beside it (Q1): the man page task is last; whichever pull request merges second rebases, re-runs the three commands above, and takes the higher stamp.
- Out of scope: `codeo serve authorize` and the README's pool-host paragraph (#299); `.devcontainer/README.md:362` and the other items #291 and #293 list.
- Tests run under `set -euo pipefail`: no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`).
- Changelog: the fragment `changelog.d/298.md`, never `CHANGELOG.md`, with the headline `Safe to bump mid-workflow: yes` (the form of `changelog.d/297.md`).
- Documentation moved: the pages are the deliverable. No wiki module is configured. The *why* is in this plan and the issue; the pages say what the system does.
- No shared environment is configured, so no task carries a lease marker, and no task runs on the engineer's host. The `skill` exclusive resource is not touched (no path under `skills/**`).
- **Proof of done, every task:** the task's named check, then `bash tests/run.sh` exits 0 and ends with `all cases passed` (the `shell` suite has no single-test filter, so its whole `test` command is the proof). The pattern form `bash tests/run.sh <pattern>` is used inside a task for the red and green steps only.

## Review Focus

- A re-render that overwrites a hand edit: Task 7 edits only the template and runs the render; its check compares `.devcontainer/codeo.1` with the template.
- A man page list that is right in the page and wrong in the copy embedded in `codeo`: Task 7's new case reads both, and `tests/man-embed.test.sh` guards the embed.
- A corrected sentence that a test pins under its old words: Tasks 1 and 6 search `tests/` for the old words before they edit (`grep -rn '<old words>' tests/`).

---

### Task 1: The cleanup overlay stops naming `CODEO_OWNER`

**Files:**
- Modify: `.codeo/overlays/cleanup.md:12`, `templates/containers/.codeo/overlays/cleanup.md:12`
- Test: `tests/close-removal.test.sh:157`

- [ ] **Step 1: Failing test.** In the `for needle in …` list at line 157, replace `'the lowercase slug of your login or of CODEO_OWNER'` with `'the lowercase slug of your login'`, and directly after that loop add `[[ "$pre" != *CODEO_OWNER* ]] || fail "$f fallback still names CODEO_OWNER"`.
- [ ] **Step 2: Run** `bash tests/run.sh close-removal`. Expected: FAIL with `fallback still names CODEO_OWNER` for each overlay file.
- [ ] **Step 3: Edit both overlay files, line 12.** "the lowercase slug of your login or of CODEO_OWNER" becomes "the lowercase slug of your login"; "(the label holds your login or CODEO_OWNER as written, not the slug)" becomes "(the label holds your login as written, not the slug)". Nothing else on the line changes.
- [ ] **Step 4: Proof.** `grep -rn CODEO_OWNER .codeo/overlays templates/containers/.codeo/overlays` prints nothing and exits 1; `bash tests/run.sh close-removal` passes; `bash tests/run.sh` exits 0, `all cases passed`.
- [ ] **Step 5: Commit** `docs: cleanup overlay no longer names CODEO_OWNER` — stage the three files by name.

### Task 2: `docs/troubleshooting.md`: sandbox refusals and the claim Fix line

**Files:**
- Modify: `docs/troubleshooting.md` (a new entry after the "container that `codeo` will not touch" entry, line 44-48; the Fix line at line 98)

**Interfaces:**
- Reads: `.sbx/codeo-sandbox.sh` `check_name` and `repo_matches` (lines 415-440) and `.sbx/README.md:98-106`, which already state the refusals.

- [ ] **Step 1: Add the entry** `**A sandbox that `codeo-sandbox.sh issue` refuses after the start script ran.** This applies to a project with sandboxes.` in the form of its neighbours (Symptom, Cause, Fix bullets). Symptom: one `codeo-sandbox:` line, exit 1, one of four: `could not read the sandbox's lock in codeo-<N>: …`; `the sandbox is codeo-<N> but its clone holds no workflow lock: …`; `the sandbox is codeo-<N> but its lock is for codeo-<M>: end it and run issue <M> <branch>`; `the sandbox codeo-<N> does not hold <repository> (its origin is <origin or unreadable>): end it with codeo-sandbox.sh end <N>, then run issue <N> <branch> again`. Copy each message from `check_name`, not from this plan. Cause: after the start script, `issue` proves the sandbox is the issue's and the project's before it reports success; the origin is compared as host and path, with `CODEO_REPO_URL` replacing the project's repository when set. Fix: per message — read the lock with the command the first message prints; run `/codeo:init #<N>` on the branch in the sandbox's clone, then `issue <N> <branch>`; end the sandbox and start the issue it names; end the sandbox when the origin is another repository. Link `.sbx/README.md` for the details.
- [ ] **Step 2: Correct the claim Fix line (line 98).** "resume on the named branch with `/codeo:init #<N>`" becomes: run `/codeo:init #<N>` in the claimant's own container or checkout, the one the named branch is checked out in; run from any other checkout it is refused by the same claim. Before writing, read `skills/init/SKILL.md` steps 5-6 (claim check and resume) and keep the sentence true to them; the start-over half of the line is unchanged.
- [ ] **Step 3: Proof.** `grep -c 'holds no workflow lock' docs/troubleshooting.md` prints `1`; the Fix line no longer reads "resume on the named branch with"; `bash tests/run.sh` exits 0, `all cases passed`.
- [ ] **Step 4: Commit** `docs: troubleshooting names the sandbox refusals and where a claim resumes`.

### Task 3: `docs/container-templates.md` rows and `docs/installing.md` completions

**Files:**
- Modify: `docs/container-templates.md` (the placeholder table rows at lines 28 and 31); `docs/installing.md:54`

- [ ] **Step 1: Table.** Read the placeholders in `templates/containers/.devcontainer/codeo-serve.sh` and `codeo-pool.sh` (`grep -n '@[A-Z_]*@'`). Add `.devcontainer/codeo-serve.sh` and `.devcontainer/codeo-pool.sh` to the `@REPO_SLUG@` row (line 28: the repository whose issue comments `CODEO_REPO_URL` defaults to) and to the `@CODENAME@` row (line 31: `~/<codename>`, the `<codename>-serve-<owner>` volume, the `<codename>-<owner>-N` container names, the `<codename>-dev:<codename>-<owner>-home` image and the `<codename>-home` legacy name). Keep the file-name row (line 32) as it is.
- [ ] **Step 2: Installing.** In `docs/installing.md:54`, after "with its man page `codeo(1)`" add ", and its bash and zsh shell completions", keeping the quick-start link.
- [ ] **Step 3: Proof.** `grep -n 'codeo-serve.sh' docs/container-templates.md` lists the two rows as well as line 32 and the file list; `grep -c completions docs/installing.md` prints `1` or more; `bash tests/run.sh` exits 0, `all cases passed`.
- [ ] **Step 4: Commit** `docs: placeholder table covers serve and pool; installing names the completions`.

### Task 4: `.devcontainer/README.md` sample output

**Files:**
- Modify: `.devcontainer/README.md:140`

- [ ] **Step 1: Edit** `codeo-container: building codeo-dev:codeo-home from /home/me/codeo/.devcontainer (the local checkout)` to `codeo-container: building codeo-dev:codeo-me-home from …` (the home image is `codeo-dev:codeo-<owner slug>-home`, `codeo-container.sh` `init_names`; the sample's user is `me`). Keep the rest of the line.
- [ ] **Step 2: Proof.** `grep -n 'codeo-dev:codeo-home' .devcontainer/README.md` prints nothing and exits 1 (line 365's `codeo-home` is a container name, not that string); `bash tests/run.sh` exits 0, `all cases passed`.
- [ ] **Step 3: Commit** `docs: README sample shows the home image the code builds`.

### Task 5: `docs/setting-up.md` step 3 lists what `codeo serve check` reports

**Files:**
- Modify: `docs/setting-up.md:98`

- [ ] **Step 1: Read** `cmd_check` in `.devcontainer/codeo-serve.sh` (`awk '/^cmd_check\(\)/,/^}/'`), and `.devcontainer/README.md:368`, which already lists its output.
- [ ] **Step 2: Rewrite step 3** after "then `codeo serve check`," so it says: it prints the host platform; whether the `authorized_keys` line and `serve.conf` are present; whether `serve.conf` records the login `gh` answers; whether the `<codename>-serve-<owner>` volume (`codeo-serve-<owner>` for codeo itself) is present; and, when `docker` is there, whether the home container mounts that volume (`mounts`, `does not mount … run codeo home --rebuild`, or `not found`). It exits 1 when a part is missing, the recorded login is absent or differs, or the home container lacks the mount; it needs `gh` signed in on the host; it does not contact `sshd`. Do not touch step 2's sentence that `check` "does not look inside the container": it stays true (it inspects the mounts only).
- [ ] **Step 3: Proof.** `grep -n 'serve.conf. records\|platform' docs/setting-up.md` shows the new sentence; the statement lists every `echo` line of `cmd_check`; `bash tests/run.sh` exits 0, `all cases passed`.
- [ ] **Step 4: Commit** `docs: setting-up lists everything codeo serve check reports`.

### Task 6: "not verified on real machines yet" in setting-up and quick start

**Files:**
- Modify: `docs/setting-up.md:102`, `docs/quickstart.md:168`

- [ ] **Step 1: Search for pins.** `grep -rn 'real machines' tests/` prints nothing (the only test pin is `not verified` in `tests/host-launch.test.sh:514`, which the README lines 374-375 satisfy and which stays).
- [ ] **Step 2: Reword both** "macOS and WSL2 hosts are not verified on real machines yet." to "macOS and WSL2 hosts are tested with stubs only; `tests/serve-live.sh` has run on a Linux host alone." (Q2). Leave the rest of each paragraph.
- [ ] **Step 3: Proof.** `grep -rn 'real machines' docs README.md .devcontainer/README.md` prints nothing and exits 1; `bash tests/run.sh host-launch` passes; `bash tests/run.sh` exits 0, `all cases passed`.
- [ ] **Step 4: Commit** `docs: say how macOS and WSL2 hosts are tested`.

### Task 7: The `cannot tell who you are` list: man page, README, quick start

**Files:**
- Test: `tests/manpage.test.sh` (new case, entry in `cases=( … )`)
- Modify: `templates/containers/.devcontainer/codeo.1:197`; `.devcontainer/README.md:621`; `docs/quickstart.md:62`; generated: `templates/containers/.devcontainer/codeo`, `templates/containers.manifest`, `.devcontainer/codeo`, `.devcontainer/codeo.1`
- Create: `changelog.d/298.md`

**Interfaces:**
- Reads: every `owner_raw` and `need_login` caller in `.devcontainer/codeo` (`grep -n 'need_login\|owner_raw' .devcontainer/codeo`), `codeo-serve.sh` and `codeo-pool.sh`. `docs/troubleshooting.md:52` is already right and is the model: `list`, `rm`, `shell`, `home`, `issue` and `serve`, and `serve add` and `remove` with the `pool:` prefix because there is no `codeo pool` command.

- [ ] **Step 1: Decide the list from the code**, not from this plan: for each command in `commands=` of `tests/manpage.test.sh`, say whether it reaches `owner_raw` with no login. If `go` or `done` do, they join the list on all three pages.
- [ ] **Step 2: Failing test** `case_cannot_tell_list_matches_the_code` in `tests/manpage.test.sh`: for each of `$page` and `$tpl`, take the `CODEO_OWNER` entry (the lines of `section "$f" ENVIRONMENT` from `CODEO_OWNER` to the next `.TP`), then assert it names each command decided in Step 1 and does not contain `pool`. Add it to `cases=( … )`.
- [ ] **Step 3: Run** `bash tests/run.sh manpage`. Expected: FAIL naming the live page, with the missing `home` and the stray `pool`.
- [ ] **Step 4: Edit `templates/containers/.devcontainer/codeo.1:197`** so the list is the Step 1 list (roff `\fBname\fR` form, `pool` removed). Edit `.devcontainer/README.md:621` ("`codeo serve` and `codeo pool`" becomes the same list, `serve add` and `serve remove` for the pool subcommands; leave the pool-host paragraph alone, #299) and `docs/quickstart.md:62` (add `serve`, and any command Step 1 added).
- [ ] **Step 5: Refresh the generated files**, in order: `bash tools/man-embed.sh`; `bash scripts/containers.sh --stamp`; `bash scripts/containers.sh --force`.
- [ ] **Step 6: Changelog.** Create `changelog.d/298.md`: first line `Safe to bump mid-workflow: yes`, a blank line, then one bullet per page family (the man page's and README's `cannot tell who you are` list; the troubleshooting, templates, installing, setup, quick start and README sample corrections; the cleanup overlay), ending `(#298)`. Read `changelog.d/297.md` for the form.
- [ ] **Step 7: Proof.** `bash tests/run.sh manpage` and `bash tests/run.sh man-embed` pass; `bash scripts/containers.sh --check` exits 0; `diff templates/containers/.devcontainer/codeo.1 .devcontainer/codeo.1` shows only the `@CODENAME@` fills; `grep -c 'pool' <the CODEO_OWNER entry>` is 0; `bash tests/run.sh` exits 0, `all cases passed`.
- [ ] **Step 8: Commit** `docs: the man page, README and quick start list the commands that print cannot tell who you are` — stage by name: the test, the template page and `codeo`, the manifest, the two rendered files, the README, the quick start and the fragment.

## Self-review

- Spec coverage: the issue's nine items map to Tasks 2 (items 1 and 7), 3 (item 2), 1 (item 3), 4 (item 4), 5 (item 5), 7 (item 6), 6 (item 8); item 9 is reported moot or left as released (Q4). The four acceptance greps are the proofs of Tasks 1, 4 and 7; the suite is every task's proof.
- Q3's two extra pages are in Task 7; Q2's README lines are reported already correct.
