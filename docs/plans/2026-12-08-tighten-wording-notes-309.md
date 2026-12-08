# Tighten the wording notes left over from the #298 doc corrections — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The seven sentences #298's QC left as wording notes (F13, F16-F21) say what the code does (#309), with no behaviour change.

**Architecture:** One task per page, the man page last because it is the one edit that restamps managed files. Every sentence is a fact about the code, so each task reads the named code lines before it writes and stops if they disagree with the plan. The man page sentence is pinned by a test, so that test changes first and fails.

**Tech Stack:** Markdown, roff (the man page), bash tests (`bash tests/run.sh [pattern]`).

**Spec:** none; the issue (`.codeo/309/issue.md`) and Q1 and the Notes of `.codeo/309/plan.md` are the design.

## Global Constraints

- Docs, the man page and one test only. No script's behaviour changes: `.devcontainer/codeo-*.sh`, `skills/` and `scripts/` are read, never edited by hand. `.devcontainer/codeo` and `templates/containers/.devcontainer/codeo` change only through the man page embed and the stamp (Task 5).
- Each sentence is written from the code, not from the issue's wording. Where they differ the code wins; two differences are already known and decided (`.codeo/309/plan.md`, Notes): `shell <N>` prints the `codeo:` or `pool:` prefix, not `codeo-container:`; and "leaves only the volume" is in `docs/troubleshooting.md` and `.devcontainer/README.md`, not in the root `README.md` or `docs/quickstart.md`.
- A task whose named code lines do not say what its step claims stops and reports the difference; it does not write the sentence anyway.
- No issue numbers and no "now", "no longer", "yet" or "still" in any sentence written into a page: the pages say what the system does.
- F17 is made exact everywhere the sentence sits, the man page included (Q1).
- The man page is edited in `templates/containers/.devcontainer/codeo.1` only. Then `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force` follow, in that order (`CONTRIBUTING.md`). `SHA256SUMS` is rewritten by `tools/release.sh prepare`, not here.
- `.devcontainer/README.md` has no template copy and is edited directly.
- Tests run under `set -euo pipefail`: no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`).
- Changelog: the fragment `changelog.d/309.md`, never `CHANGELOG.md`, with the headline `Safe to bump mid-workflow: yes` (the form of `changelog.d/298.md`).
- Documentation moved: the pages are the deliverable. No wiki module is configured. The *why* is in this plan and the issue.
- No invariants document and no shared environment are configured: no task carries a lease marker and none runs on the engineer's host. The `skill` exclusive resource is not touched (no path under `skills/**` or `tests/*-skill.test.sh`).
- #291 and #310 are in flight at `init` with nothing changed and no footprint. If #291 restamps the same managed files, whichever pull request merges second rebases, re-runs the three commands above and takes the higher stamp.
- **Proof of done, every task:** the task's named check, then `bash tests/run.sh` exits 0 and ends with `all cases passed`, apart from failures that exist on the base commit `0cded90` (the `shell` suite has no single-test filter, so its whole `test` command is the proof). On the base commit the one failure is `manpage.test.sh`'s `case_renders_when_a_renderer_exists` (`mandoc: …/codeo.1:196:2: WARNING: skipping paragraph macro: PP empty`); `tests/run.sh manpage` therefore still fails in that one case after Task 5 and is not a regression, and the red and green checks in Task 5 read the named case's own line, not the exit status. This plan does not touch line 196 (the empty `.PP` is out of scope, as it was for #307).

## Review Focus

- A sentence that follows the issue's wording where the code differs: each task names the code lines to read first.
- A man page that is right in the template and wrong in the copy embedded in `codeo` or in `.devcontainer/codeo.1`: Task 5's assertion reads both the page and the template, `tests/man-embed.test.sh` guards the embed, and `scripts/containers.sh --check` guards the copies.
- A corrected sentence that a test pins under its old words: every task greps `tests/` for the old words before it edits.
- An edit that reaches past its sentence on a long one-paragraph line: each task's proof counts the new words and checks the old ones are gone, and `git diff --stat` shows one line changed per sentence.

---

### Task 1: `docs/troubleshooting.md`: the message prefixes and what `serve uninstall` leaves (F13, F16, F21)

**Files:**
- Modify: `docs/troubleshooting.md:58` (the Symptom bullet of the entry headed `cannot tell who you are: sign in with gh auth login`)

**Interfaces:**
- Reads: the four `die` functions (`.devcontainer/codeo:28`, `codeo-container.sh:35`, `codeo-serve.sh:16`, `codeo-pool.sh:15`); the launcher's `need_login` calls (`.devcontainer/codeo:1586`, `1632`, `1840`) and `container_name` (`1055`); `codeo-container.sh` `cmd_home`, `cmd_issue`, `cmd_shell` (lines 765-840); `cmd_serve` (`.devcontainer/codeo:1345-1371`: `add`, `remove` and `hosts` run `codeo-pool.sh`, the rest `codeo-serve.sh`); `pool_holder` (`.devcontainer/codeo:1259-1295`) with `cmd_holder` and `local_has` (`codeo-pool.sh:417-427`, `450-457`); `cmd_uninstall` (`codeo-serve.sh:691-709`).

- [ ] **Step 1: Read the code above and confirm five facts.** (a) `list`, `open`, `rm <N>` and `shell <N>` ask `gh` in the launcher, whose `die` prints `codeo:`. (b) `home`, `issue` and `shell home` ask in `codeo-container.sh` (`codeo-container:`). (c) `serve install`, `check` and `uninstall` ask in `codeo-serve.sh` (`serve:`); `serve add` and `remove` in `codeo-pool.sh` (`pool:`). (d) `rm <N>` and `shell <N>` call `pool_holder` before `need_login`; when `pool.conf` lists a host and `docker` is installed, `codeo-pool.sh holder` reaches `local_has`, which asks `gh` and dies with `pool:`, and `pool_holder` prints that line and exits 1. (e) `cmd_uninstall` removes the key line, `serve.conf` and `docker-config/config.json` before it asks `gh`, and no line of it removes `serve.known_hosts`, `pool.conf` or `pool.known_hosts`.
- [ ] **Step 2: Search for pins.** `grep -rn 'since there is no\|leaves only the volume' tests/` prints nothing.
- [ ] **Step 3: Rewrite the Symptom bullet.** The command list and the quoted message are unchanged. Replace everything from ` (from `codeo serve`, with the `serve:` prefix;` to the end of the bullet with:

  ```
   and exits 1 with nothing touched, except that `serve uninstall` has already removed its `authorized_keys` line, `serve.conf` and `docker-config/config.json`; the volume is left, as are `serve.known_hosts`, `pool.conf` and `pool.known_hosts`, which `serve uninstall` never removes. The line's prefix names the script that asked: `codeo:` from `list`, `open`, `rm <N>` and `shell <N>`; `codeo-container:` from `home`, `issue` and `shell home`; `serve:` from `serve install`, `serve check` and `serve uninstall`; `pool:` from `serve add` and `serve remove` (there is no `codeo pool` command), and from `rm <N>` and `shell <N>` when `pool.conf` lists a host and `docker` is installed, because the pool is asked which host holds the container first.
  ```

- [ ] **Step 4: Proof.** `grep -c 'leaves only the volume' docs/troubleshooting.md` prints `0`; `grep -c 'codeo-container:. from .home., .issue. and .shell home.' docs/troubleshooting.md` prints `1`; `grep -c 'which .serve uninstall. never removes' docs/troubleshooting.md` prints `1`; `bash tests/run.sh` as under Global Constraints.
- [ ] **Step 5: Commit** `docs: troubleshooting names every prefix of the login message and what serve uninstall leaves` — stage `docs/troubleshooting.md` by name.

### Task 2: `docs/troubleshooting.md`: who a second `/codeo:init` stops, and where (F18, F19)

**Files:**
- Modify: `docs/troubleshooting.md:105-106` (the two sub-bullets under **Fix.** of the entry `A second /codeo:init refused by the claim`)

**Interfaces:**
- Reads: `skills/init/SKILL.md:98-104` (step 3, "Check nobody else has it": an assignee other than the caller's login stops the skill, naming the person) and `:235-241` (step 6: exit 3 is a lost-checkout resume only when the issue's assignee is the caller's login).

- [ ] **Step 1: Read the two passages** and confirm both statements in parentheses above.
- [ ] **Step 2: Search for pins.** `grep -rn 'whoever runs it\|records a lost-container line' tests/` prints nothing.
- [ ] **Step 3: Race bullet (line 105).** Replace `it finds no stash, reads the run as a lost-checkout resume, records a lost-container line and opens a second checkout of the live workflow.` with `run by the issue's assignee, it finds no stash, reads the run as a lost-checkout resume, records a lost-container line and opens a second checkout of the live workflow; run by anyone else, it stops at its assignee check (step 3), naming the assignee.` The rest of the bullet is unchanged.
- [ ] **Step 4: `--claimed` bullet (line 106).** Replace `so a second `/codeo:init #<N>` stops at the same line, whoever runs it.` with `so a second `/codeo:init #<N>` stops: at the same line, or, when the issue is assigned to someone else, at its assignee check (step 3) with a line naming the assignee.` The rest of the bullet is unchanged.
- [ ] **Step 5: Proof.** `grep -c 'whoever runs it' docs/troubleshooting.md` prints `0`; `grep -c 'assignee check (step 3)' docs/troubleshooting.md` prints `2`; `bash tests/run.sh` as under Global Constraints.
- [ ] **Step 6: Commit** `docs: troubleshooting says who a second init stops and where` — stage `docs/troubleshooting.md` by name.

### Task 3: `docs/setting-up.md`: when `serve check` prints a login line (F20)

**Files:**
- Modify: `docs/setting-up.md:98` (step 3 of the host-service list)

**Interfaces:**
- Reads: `cmd_check`, `.devcontainer/codeo-serve.sh:710-747`: the `serve.conf login:` line is printed only inside `if [[ -f "$conf" ]]`, and only when the recorded login is empty or differs from the one `gh` answered.

- [ ] **Step 1: Read `cmd_check`** and confirm no line is printed when the logins match.
- [ ] **Step 2: Search for pins.** `grep -rn 'records the login .gh. answers' tests/` prints nothing.
- [ ] **Step 3: Edit.** Replace `whether `serve.conf` records the login `gh` answers;` with `a `serve.conf login:` line only when `serve.conf` records no login or one other than the login `gh` answers;`. The next sentence ("It exits 1 when a part is missing, the recorded login is absent or differs, …") is already right and stays.
- [ ] **Step 4: Proof.** `grep -c 'whether .serve.conf. records the login' docs/setting-up.md` prints `0`; `grep -c 'a .serve.conf login:. line only when' docs/setting-up.md` prints `1`; `bash tests/run.sh` as under Global Constraints.
- [ ] **Step 5: Commit** `docs: setting-up says when serve check prints a login line` — stage `docs/setting-up.md` by name.

### Task 4: `docs/quickstart.md` and `.devcontainer/README.md`: the `issue` qualifier, Docker first, and what `serve uninstall` leaves (F17, F21)

**Files:**
- Modify: `docs/quickstart.md:62`
- Modify: `.devcontainer/README.md:632` (the paragraph **The ownership gate.**)

**Interfaces:**
- Reads: the launcher's `cmd_issue` (`.devcontainer/codeo:1521-1527`: `kind` is the flag when one is given, else the saved default, so `--container` overrides a saved sandbox); `codeo-container.sh` `require_docker` (`754-762`, message `Docker is not available: …`) and its place before `owner_raw` in `cmd_home` (772-773), `cmd_issue` (812-813) and `cmd_shell` (837-838); `cmd_uninstall` as in Task 1.
- Produces: the two phrases Task 5 repeats in roff: `and `--container` is not given` and the sentence beginning `` `home`, `issue` and `shell home` stop with `Docker is not available` ``.

- [ ] **Step 1: Read the code above** and confirm: `codeo issue <N> --container` asks `gh` whatever the saved default; `home`, `issue` (as a container) and `shell home` run `require_docker` before they ask `gh`; `shell <N>` and `rm <N>` ask in the launcher before any Docker check, so they are not in the Docker sentence.
- [ ] **Step 2: Search for pins.** `grep -rn 'saved the sandbox as the default\|leaves only the volume' tests/` prints nothing.
- [ ] **Step 3: `docs/quickstart.md:62`.** Replace `or when `codeo default sandbox` saved the sandbox as the default).` with `or when `codeo default sandbox` saved the sandbox as the default and `--container` is not given). `home`, `issue` and `shell home` stop with `Docker is not available` before they ask, when Docker is missing or does not answer.` Nothing else on the line changes (it does not say what `serve uninstall` leaves, and is left so).
- [ ] **Step 4: `.devcontainer/README.md:632`, two edits on the one line.** (a) `` `issue` also except when `codeo default sandbox` saved the sandbox as the default) `` becomes `` `issue` also except when `codeo default sandbox` saved the sandbox as the default and `--container` is not given) ``. (b) `` and `docker-config/config.json` and leaves only the volume; `` becomes `` and `docker-config/config.json`, and leaves the volume, and `serve.known_hosts`, `pool.conf` and `pool.known_hosts`, which it never removes; `home`, `issue` and `shell home` stop with `Docker is not available` before they ask, when Docker is missing or does not answer; ``.
- [ ] **Step 5: Proof.** `grep -c 'and .--container. is not given' docs/quickstart.md .devcontainer/README.md` prints `1` for each file; `grep -c 'Docker is not available. before they ask' docs/quickstart.md .devcontainer/README.md` prints `1` for each; `grep -c 'leaves only the volume' .devcontainer/README.md` prints `0`; `bash tests/run.sh` as under Global Constraints.
- [ ] **Step 6: Commit** `docs: quick start and container README make the issue qualifier exact and say what serve uninstall leaves` — stage the two files by name.

### Task 5: The man page's `CODEO_OWNER` entry, and the changelog fragment (F17)

**Files:**
- Test: `tests/manpage.test.sh` (`case_cannot_tell_list_matches_the_code`, line 187)
- Modify: `templates/containers/.devcontainer/codeo.1:202`
- Written by the three commands, not by hand: `templates/containers/.devcontainer/codeo` (the embedded page and its stamp), `templates/containers.manifest`, `.devcontainer/codeo`, `.devcontainer/codeo.1`
- Create: `changelog.d/309.md`

**Interfaces:**
- Consumes: Task 4's two phrases, in roff.

- [ ] **Step 1: Failing test.** In `case_cannot_tell_list_matches_the_code`, inside the `for f in "$page" "$tpl"` loop, after the line that fails on `pool`, add:

  ```bash
  grep -qF -- 'and \fB\-\-container\fR is not given' <<<"$entry" || fail "$f: the CODEO_OWNER entry does not qualify the saved default with --container"
  grep -qF -- '\fBDocker is not available\fR' <<<"$entry" || fail "$f: the CODEO_OWNER entry does not say Docker is checked first"
  ```

- [ ] **Step 2: Run** `bash tests/run.sh manpage`. Expected: a `FAIL case_cannot_tell_list_matches_the_code` line saying `does not qualify the saved default with --container`.
- [ ] **Step 3: Edit `templates/containers/.devcontainer/codeo.1:202`.** `saved the sandbox as the default). The other serve verbs` becomes `saved the sandbox as the default and \fB\-\-container\fR is not given). \fBhome\fR, \fBissue\fR and \fBshell home\fR print \fBDocker is not available\fR before they ask, when Docker is missing or does not answer. The other serve verbs`. Nothing else on the line changes.
- [ ] **Step 4: Render and stamp**, in this order: `bash tools/man-embed.sh`, then `bash scripts/containers.sh --stamp`, then `bash scripts/containers.sh --force`.
- [ ] **Step 5: Write `changelog.d/309.md`:**

  ```markdown
  Safe to bump mid-workflow: yes

  - The troubleshooting page names the prefix of `cannot tell who you are` for every command that prints it, says what `serve uninstall` leaves behind, and says who a second `/codeo:init` stops and where (#309).
  - The man page, the container README and the quick start say that `codeo issue --container` asks for the login whatever the saved default, and that `home`, `issue` and `shell home` check Docker first; the setting-up page says when `serve check` prints a login line (#309).
  ```

- [ ] **Step 6: Proof.** `bash tests/run.sh manpage` prints no FAIL line for `case_cannot_tell_list_matches_the_code` (the base failure above may remain); `bash tools/man-embed.sh --check` exits 0; `bash scripts/containers.sh --check` exits 0; `git status --short` lists, besides the test and the fragment, only the five files named above; `bash tests/run.sh` as under Global Constraints.
- [ ] **Step 7: Commit** `docs: man page makes the issue qualifier exact and names the Docker check` — stage the seven files by name.
