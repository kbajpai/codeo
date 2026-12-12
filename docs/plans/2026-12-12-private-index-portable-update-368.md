# Private wiki index, portable `codeo update` and macOS worker count (#368) — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `scripts/wiki.sh` builds its temporary git index inside a private directory that is always removed, `codeo update` finds its own file without `readlink -f`, and `tests/run.sh` counts CPUs on macOS with `sysctl -n hw.ncpu`.

**Architecture:** Three independent edits, each with its own test file. `clone_tree` runs its three git calls in the command substitution that already captures the tree id, with the index in a `mktemp -d` directory that the subshell's own `EXIT` trap removes. The template `codeo` gains a copy of `codeo-serve.sh`'s `resolve_link` and a small `upd_self` that makes the result absolute, and is re-stamped. `tests/run.sh` gains a `cpu_count` function.

```mermaid
flowchart LR
    A[clone_tree clone] --> B["subshell: dir = mktemp -d wiki-index.XXXXXX"]
    B --> C[trap EXIT: rm -rf dir; INT exits 130, TERM exits 143]
    C --> D["GIT_INDEX_FILE=dir/index: read-tree, add -A, write-tree"]
    D -->|all three succeed| E[tree id on stdout, dir removed]
    D -->|one fails| F["codeo_die: one codeo: line, exit 1, dir removed"]
    D -->|signal| G[exit 130 or 143, dir removed]
```

**Tech Stack:** bash (4.3+ for `.devcontainer/codeo`, as its header says), git, `shellcheck`; tests are `tests/*.test.sh` run by `bash tests/run.sh`.

**Spec:** none; the issue (`.codeo/368/init.md`, Outcome) is the design. The decisions it left to the plan are under Global Constraints.

## Global Constraints

- **The index directory is cleaned up by a trap in a subshell (decided).** Options considered: (a) `mktemp -d`, then an explicit `rm -rf` on the success path and before `codeo_die`: smallest, but an interrupt between the two leaks the directory, which the issue names as the fault; (b) an `EXIT` trap in `wiki.sh`'s main shell: bash has one `EXIT` trap per shell, and `stage` already sets one (`scripts/wiki.sh:238`), so a second would have to chain; (c) the trap inside the command substitution that captures the tree id: its own shell, its own trap, removed on success, failure, `INT` and `TERM`. (c) is chosen. A scratch prototype gave: success → tree id, nothing left; a failing `add -A` → `codeo: cannot stage the pages in the wiki clone`, exit 1, nothing left; `TERM` during `write-tree` → exit 143, nothing left.
- **`clone_tree`'s messages and exit status do not change.** `cannot read the tree of the wiki clone <clone>` for `read-tree` and `write-tree`, `cannot stage the pages in the wiki clone` for `add -A`, each one `codeo:` line, exit 1. `tests/wiki.test.sh` `publish_names_a_failed_add` pins the second and must stay green untouched. A signal exits 130 or 143 with no line.
- **`readlink -f` did two jobs; both are kept (decided).** It followed the link chain and it made the path absolute. `resolve_link` (copied as it stands from `.devcontainer/codeo-serve.sh:624`) does the first; `cd -P` and `pwd -P` on the result's directory do the second. Without the second, `bash codeo update` run from the script's own directory would give `self_dir=codeo` (`${self%/*}` of a name with no slash). Options rejected: `realpath` (absent on macOS before 13) and `python`/`perl` (`CONTRIBUTING.md`, *Committed code stays plain bash*).
- **Only `cmd_update` changes in `codeo`.** The `readlink -f` calls in `.devcontainer/scripts/devcontainer-start.sh` and `window-title.sh` run inside the Linux container and are not in the issue.
- **The template is the source.** Edit `templates/containers/.devcontainer/codeo`, never `.devcontainer/codeo` directly; then `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force` (`CONTRIBUTING.md`, *Editing a container template*). The template's revision goes from 88 to 89.
- **`cpu_count` accepts only a positive integer.** `nproc`, then `sysctl -n hw.ncpu`, then `2`; a command that is absent, fails, or prints anything but `^[1-9][0-9]*$` falls through to the next. On Linux `sysctl -n hw.ncpu` fails, which is the fall-through to 2.
- **Test rules that apply** (`CONTRIBUTING.md`, *Tests*): no test writes a system directory into a `PATH` (use `tests/fixtures/path-without.sh`); no test pipeline ends in `grep -q` (use `grep -q X <<<"$v"` or `hit=$(… | grep …) || hit=''`); the `run.sh` cases run the runner under `env -u CODEO_TEST_JOBS`, because the load check runs the suite with `CODEO_TEST_JOBS=8`.
- **Documentation.** No page under `docs/`, no README and no man page describes the temporary index, `readlink -f` or the worker fallback (searched: `readlink`, `12.3`, `nproc`, `CODEO_TEST_JOBS`; the one hit, `CONTRIBUTING.md:47`, stays true). The change moves no page; the only documentation is the `changelog.d/368.md` fragment (Task 4) and the comment in `tests/run.sh`. No wiki module.
- **Invariants:** none configured, so no check applies. **Environment:** none configured; no task carries `Needs lease:` or `Runs on:`. **Exclusive resources:** no file falls under the `skill` resource's paths.
- **macOS is not proven on a Mac.** The suite proves each fallback with stubs (a `readlink` that refuses `-f`, a `PATH` without `nproc`). No task runs on a real Mac.
- **Proof form.** Suite `shell` has no single-test filter, so a task's proof is `bash tests/run.sh <pattern>` ending `all cases passed` with exit 0.

## Review Focus

- A `codeo` reached through a chain of relative symlinks: `upd_self` must end at the real file (Task 2, case 2).
- `bash codeo update` from the script's own directory, a name with no slash: `self_dir` must be that directory, not `codeo` (Task 2, case 3).
- A `TMPDIR` shared with other users: the index must sit in a `0700` directory, never directly in `TMPDIR` (Task 1, case 1).
- `nproc` present but printing nothing or `0`: `xargs -P 0` means "as many as possible", so the count must fall through (Task 3, case 5).
- `CODEO_TEST_JOBS` set in the caller's environment must still win over every probe (Task 3, case 4).

## File Structure

| File | Change |
|---|---|
| `scripts/wiki.sh` | `clone_tree` uses a private `mktemp -d` directory and a subshell trap |
| `tests/wiki.test.sh` | three new cases |
| `templates/containers/.devcontainer/codeo` | `resolve_link`, `upd_self`; `cmd_update` calls `upd_self`; revision 89 |
| `.devcontainer/codeo` | regenerated from the template by `containers.sh --force` |
| `templates/containers.manifest` | rewritten by `containers.sh --stamp` |
| `tests/codeo-command.test.sh` | four new cases |
| `tests/run.sh` | `cpu_count` |
| `tests/run.test.sh` | five new checks |
| `changelog.d/368.md` | new fragment |
| `docs/plans/2026-12-12-private-index-portable-update-368.md` | this plan |

---

## Task 1: `clone_tree` keeps its index in a private directory

**Files:**
- Modify: `scripts/wiki.sh` (`clone_tree`, lines 711-722)
- Test: `tests/wiki.test.sh`

**Interfaces:** Produces: `clone_tree <clone>` still sets the global `clone_tree_id` or dies; callers (`diff_pages`, `publish`) do not change.

- [ ] **Step 1: Write three failing cases** in `tests/wiki.test.sh`, and add their names to the `for c in …` list at the end of the file. Each sets up as `publish_names_a_failed_add` does (`new_repo`, `new_wiki`, `cl=$(mktemp -d)`, `run_wiki clone "$cl"`, `new_answer <dir>`), makes `t=$(mktemp -d -p "$scratch")` and calls `run_wiki` with `TMPDIR="$t"` in front. A case that needs a shim writes its own `git` into a `mktemp -d -p "$scratch"` directory, in the form `git_shim` uses (`case " $* " in … esac`, then `exec <real git> "$@"`).

  1. `diff_keeps_its_index_in_a_private_directory`: the shim, on `*" read-tree "*`, appends `$GIT_INDEX_FILE` and the output of `ls -ld "$(dirname "$GIT_INDEX_FILE")"` to `$t/seen`, then execs the real git. Run `diff`. Assert: exit 0; the recorded path matches `"$t"/wiki-index.*/index`; the recorded `ls -ld` line starts `drwx------`; after the run `"$t"/wiki-index.*` matches nothing.
  2. `diff_removes_its_index_when_git_fails`: `git_shim "add -A" "fatal: add broke" 128`. Run `diff` with the shim on `PATH`. Assert: exit 1; last stderr line `codeo: cannot stage the pages in the wiki clone`; `"$t"/wiki-index.*` matches nothing.
  3. `diff_removes_its_index_when_interrupted`: the shim, on `*" write-tree "*`, runs `kill -TERM "$PPID"` and exits 1. Run `diff`. Assert: exit 143; `"$t"/wiki-index.*` matches nothing; no `tree:` line on stdout.

  Add a fourth assertion to case 1: `grep -c 'mktemp -u' "$script"` prints `0`.

  Note for cases 2 and 3: `diff_pages` calls `clone_git … add -N` before `clone_tree`; `" add -A "` does not match it. Test "matches nothing" with `compgen -G "$t/wiki-index.*"` failing.

- [ ] **Step 2: Run and see them fail**

Run: `bash tests/run.sh wiki.test`
Expected: FAIL. Case 1 fails (the index path is `$t/wiki-index.XXXXXX`, directly in `TMPDIR`, and `mktemp -u` is counted once); case 3 fails (exit 1, not 143). Case 2 may already pass: it guards the failure path.

- [ ] **Step 3: Rewrite `clone_tree`** in `scripts/wiki.sh`. This body is the design (the prototype named under Global Constraints); keep the comment above it and add one sentence saying the index lives in a private directory removed by the subshell's trap:

```bash
clone_tree() {
    clone_tree_id=$(
        dir=$(mktemp -d "${TMPDIR:-/tmp}/wiki-index.XXXXXX") || codeo_die "cannot create a temporary directory in ${TMPDIR:-/tmp}"
        trap 'rm -rf -- "$dir"' EXIT
        trap 'exit 130' INT
        trap 'exit 143' TERM
        export GIT_INDEX_FILE=$dir/index
        clone_git "$1" read-tree HEAD > /dev/null 2>&1 || codeo_die "cannot read the tree of the wiki clone $1"
        clone_git "$1" add -A -- . > /dev/null 2>&1 || codeo_die "cannot stage the pages in the wiki clone"
        clone_git "$1" write-tree 2> /dev/null || codeo_die "cannot read the tree of the wiki clone $1"
    ) || exit $?
    [[ -n "$clone_tree_id" ]] || codeo_die "cannot read the tree of the wiki clone $1"
}
```

- [ ] **Step 4: Run and see them pass**

Run: `bash tests/run.sh wiki`
Expected: `all cases passed`, exit 0 (this also runs `wiki-skill` and `review-wiki`).

- [ ] **Step 5: Commit** `scripts/wiki.sh` and `tests/wiki.test.sh`: `fix: keep wiki.sh's temporary git index in a private directory (#368)`.

**Proof of done:** `bash tests/run.sh wiki` prints `all cases passed` and exits 0, and `shellcheck scripts/wiki.sh tests/wiki.test.sh` prints nothing.

## Task 2: `codeo update` resolves its own path without `readlink -f`

**Files:**
- Modify: `templates/containers/.devcontainer/codeo` (above `cmd_update`, and line 2567)
- Regenerated: `.devcontainer/codeo`, `templates/containers.manifest`
- Test: `tests/codeo-command.test.sh`

**Interfaces:** Produces, in `codeo`:
- `resolve_link <path>`: prints the file a symlink chain ends at; the same body and comment as `.devcontainer/codeo-serve.sh:622-632`.
- `upd_self`: prints the absolute, symlink-free path of the running script; returns 1 when its directory cannot be entered.

- [ ] **Step 1: Write four failing cases** in `tests/codeo-command.test.sh`, registered next to `t_update_through_symlink` (line 5773). A helper `bsd_readlink` writes `$cm_dir/bin/readlink`: when `$1` is `-f` it prints `readlink: illegal option -- f` to stderr and exits 1, otherwise it execs `$cm_dir/sys/readlink "$@"`. Call it after `update_setup`.

  1. `t_update_through_symlink_without_readlink_f`: `update_setup`, `bsd_readlink`, then exactly `t_update_through_symlink`'s body and assertions.
  2. `t_update_through_relative_symlink_chain`: `bsd_readlink`; `mkdir "$cm_dir/a"`; `ln -s ../inst/codeo "$cm_dir/a/link"`; `ln -s a/link "$cm_dir/link2"`; `cm_script="$cm_dir/link2"`. Assert: exit 0; both links are still links; `grep -q 'new codeo$' "$cm_dir/inst/codeo"`; `ls -A "$cm_dir/inst"` is `codeo`.
  3. `t_update_run_by_bare_name`: `bsd_readlink`; `cm_cwd="$cm_dir/inst"`; `cm_script=codeo`. Assert: exit 0; `inst/codeo` ends `new codeo`; `ls -A "$cm_dir/inst"` is `codeo` (no `.codeo.*` left, none written elsewhere).
  4. `t_codeo_has_no_readlink_f`: with whole-line comments dropped (`grep -vE '^[[:space:]]*#'`), neither `$script` nor `$(repo_root)/templates/containers/.devcontainer/codeo` contains the fixed string `readlink -f`. Collect the hit with `hit=$(… | grep -nF 'readlink -f') || hit=''`.

- [ ] **Step 2: Run and see them fail**

Run: `bash tests/run.sh codeo-command`
Expected: FAIL in cases 1, 2, 3 (the stub `readlink` refuses `-f`, so `cmd_update` stops) and in case 4. If case 3 fails for a reason other than `readlink` (the fixture needing its own working directory), keep `cm_cwd="$cm_dir/inst"` and fix the fixture use, not the assertion.

- [ ] **Step 3: Add the two functions and use them.** In `templates/containers/.devcontainer/codeo`, directly above the comment block of `cmd_update`: `resolve_link`, copied from `codeo-serve.sh` with its comment, then

```bash
# upd_self: print the absolute path of this script with every symlink followed. resolve_link follows the chain;
# cd -P and pwd -P then give its directory without links, so a relative or bare name still yields a full path.
upd_self() {
    local p d
    p=$(resolve_link "${BASH_SOURCE[0]}")
    d=$(cd -P -- "$(dirname -- "$p")" 2>/dev/null && pwd -P) || return 1
    [[ "$d" != / ]] || d=""
    printf '%s/%s\n' "$d" "${p##*/}"
}
```

  and in `cmd_update` replace `self=$(readlink -f "${BASH_SOURCE[0]}")` with `self=$(upd_self) || die "could not resolve the path of ${BASH_SOURCE[0]}; nothing changed"`.

- [ ] **Step 4: Stamp and regenerate**

Run, in order: `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`, `bash scripts/containers.sh --check`
Expected: line 2 of both `codeo` files reads `# codeo-template: 89`; `templates/containers.manifest` line 1 starts `89 `; `--check` prints `containers: ok` for all 18 files and exits 0.

- [ ] **Step 5: Run and see them pass**

Run: `bash tests/run.sh codeo-command` then `bash tests/run.sh template-manifest` then `bash tests/run.sh containers`
Expected: each ends `all cases passed`, exit 0.

- [ ] **Step 6: Commit** the template, `.devcontainer/codeo`, `templates/containers.manifest` and `tests/codeo-command.test.sh`: `fix: resolve codeo's own path in codeo update without readlink -f (#368)`.

**Proof of done:** `bash tests/run.sh codeo-command` prints `all cases passed` and exits 0, and `bash scripts/containers.sh --check` exits 0.

## Task 3: `tests/run.sh` counts CPUs with `sysctl` when `nproc` is absent

**Files:**
- Modify: `tests/run.sh` (line 18 and the comment above it)
- Test: `tests/run.test.sh`

**Interfaces:** Produces, in `tests/run.sh`: `cpu_count`, which prints the first positive integer among `nproc`, `sysctl -n hw.ncpu` and `2`; `jobs="${CODEO_TEST_JOBS:-$(cpu_count)}"`.

- [ ] **Step 1: Write five failing checks** in `tests/run.test.sh`, before the final `echo`. Source `tests/fixtures/path-without.sh`; build `mirror=$(path_without "$scratch/mirror" nproc sysctl)` once; a `stubs` directory holds an `xargs` that writes the argument after `-P` to `$scratch/jobs` and execs the mirror's `xargs`, plus per-check `nproc` and `sysctl` stubs (the `sysctl` stub prints its number only for the arguments `-n hw.ncpu` and exits 1 otherwise). Each check runs `env -u CODEO_TEST_JOBS PATH="$stubs:$mirror" bash "$runner" alpha` and compares `$(cat "$scratch/jobs")`:

  1. no `nproc`, `sysctl` prints `6` → `6`
  2. no `nproc`, no `sysctl` → `2`
  3. `nproc` prints `3`, `sysctl` prints `6` → `3`
  4. as 3 with `CODEO_TEST_JOBS=5` in place of `-u CODEO_TEST_JOBS` → `5`
  5. `nproc` prints `0`, `sysctl` exits 1 → `2`

- [ ] **Step 2: Run and see them fail**

Run: `bash tests/run.sh run.test`
Expected: FAIL at check 1 (`2`, not `6`).

- [ ] **Step 3: Add `cpu_count`** above the `jobs=` line of `tests/run.sh`, use it as the default, and extend the comment to "default one per CPU: nproc, else sysctl -n hw.ncpu on macOS, else 2".

- [ ] **Step 4: Run and see them pass**

Run: `bash tests/run.sh run.test`
Expected: `all cases passed`, exit 0.

- [ ] **Step 5: Commit** `tests/run.sh` and `tests/run.test.sh`: `fix: count CPUs with sysctl in tests/run.sh when nproc is absent (#368)`.

**Proof of done:** `bash tests/run.sh run.test` prints `all cases passed` and exits 0.

## Task 4: Changelog fragment and the whole suite

**Files:**
- Create: `changelog.d/368.md`

- [ ] **Step 1: Write `changelog.d/368.md`**

```markdown
Config schema: unchanged
Shared state: unchanged
Safe to bump mid-workflow: yes — run containers.sh --force to refresh the managed container files; codeo template revision 89

- `scripts/wiki.sh` builds its temporary git index in a private directory and removes it on success, on failure and when interrupted (#368).
- `codeo update` no longer needs `readlink -f`, so it runs on macOS before 12.3 (#368).
- `tests/run.sh` uses `sysctl -n hw.ncpu` for its worker count when `nproc` is absent (#368).
```

- [ ] **Step 2: Run every check the issue names**

Run: `shellcheck scripts/wiki.sh tests/run.sh tests/run.test.sh tests/wiki.test.sh tests/codeo-command.test.sh templates/containers/.devcontainer/codeo .devcontainer/codeo`
Expected: no output, exit 0.

Run: `grep -c 'mktemp -u' scripts/wiki.sh`
Expected: `0`.

Run: `bash scripts/containers.sh --check`
Expected: 18 `containers: ok` lines, exit 0.

Run: `bash tests/run.sh`
Expected: `all cases passed`, exit 0.

- [ ] **Step 3: Commit** `changelog.d/368.md`: `docs: changelog fragment for #368`.

**Proof of done:** `bash tests/run.sh` prints `all cases passed` and exits 0.
