# Self-contained checkout for local container suites (#704) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A local `"runner": "container"` suite gets a complete git repository in the directory the gate mounts, so `git` works inside the container.

**Architecture:** `gate_run_container_suite` (`scripts/gate.sh`) replaces `git worktree add` with `git init` plus a `git fetch` from the gatekeeper's own repository, producing the same shape `scripts/gate-linux.sh` (lines 482-488) builds: the trial merge detached, `origin/<base>` at the run's base commit, `origin/HEAD` pointing to it. One removal helper takes away both these checkouts and linked worktrees. A committed opt-in script proves the three Linux suites pass under real Docker on a gatekeeper.

**Tech Stack:** bash, git, jq, Docker (gatekeeper only); tests in `tests/*.test.sh`.

**Spec:** https://github.com/kbajpai/codeo/issues/704 (decisions: `.codeo/704/plan.md`, Q1-Q2 and `## Notes`)

## Flow

```mermaid
flowchart TD
    A[trial merge: BASE_SHA, TRIAL_SHA] --> B[set refs/codeo-gate/base and trial]
    B --> C[git init trial-PR-suite]
    C --> D[fetch both refs from the gatekeeper's git dir]
    D --> E[origin/HEAD, detached checkout of TRIAL_SHA]
    E --> F[remove .git/logs and FETCH_HEAD]
    C & D & E -- any failure --> X[exit 4, label kept, suite named]
    F --> G[docker run, mounting only this directory]
    G --> H[teardown: container, Compose, rm -rf checkout]
```

## Global Constraints

- No invariants document and no shared environment are configured.
- Container isolation is unchanged: no added mount; `--cap-drop=ALL`, `--security-opt=no-new-privileges`, `--pids-limit=512`, limits and network rules stay as they are.
- `scripts/gate-linux.sh` and local `"runner": "host"` suites do not change. `.codeo/config.json` does not change (#701).
- The gate never runs `git` inside a suite checkout once a container has had it mounted: its content is pull-request-controlled.
- A container suite that fails on a gatekeeper for a reason other than the checkout is filed with `/codeo:issue`, not fixed here.
- The one documentation page that moves is `docs/gate.md`. #701 also changes it; #704 lands first and #701 rebases.
- No suite has a `filter`, so each proof is the suite's whole command. `bash tests/run.sh gate-suites` is the shorter red/green loop, not the proof.

## Review Focus

- A repository using Git LFS (or any required smudge filter): the new checkout has no local LFS store, so preparation fails; expected exit 4 with git's own message, never a silent half-checkout. This is a limit the linked worktree did not have. Pinned by Task 1's failure test (same path).
- A suite that leaves a read-only directory behind: still removed. Task 2.
- A crashed run of the old code (linked worktree `trial-*`) meeting the new code: swept, and `git worktree list` is clean. Task 2.
- A base branch other than `main`: `origin/<base>` and `origin/HEAD` follow it. Task 1.
- A shallow gatekeeper clone: preparation still works (`--update-shallow`). No test; stated in Task 1's code.

## File Structure

| File | Change |
|---|---|
| `scripts/gate.sh` | new `gate_suite_checkout`, new `gate_remove_tree`; container runner, teardown and sweep use them |
| `tests/gate-suites.test.sh` | container-view docker stub and three cases |
| `tests/gate-container-real.sh` | new, opt-in, real Docker |
| `docs/gate.md` | what a container suite's checkout is |
| `changelog.d/704.md` | entry |

---

### Task 1: Build the suite checkout as a repository of its own

**Files:**
- Modify: `scripts/gate.sh` (new function above `gate_run_container_suite`; its worktree block, about lines 2040-2048)
- Test: `tests/gate-suites.test.sh`

**Interfaces:**
- Consumes: globals `BASE_SHA`, `TRIAL_SHA`, `PR_BASE_REF`, `gate_state` (`<git-common-dir>/codeo/gate`).
- Produces: `gate_suite_checkout <dir>` (returns non-zero, git's message on stderr). Test helpers `container_setup <base-branch>` and a docker stub that runs `$CONTAINER_PROBE` inside the mounted directory.

- [ ] **Step 1: Write the failing tests.** Add to `tests/gate-suites.test.sh`, and add both case names to its `cases=( … )` array.

```bash
# docker stub: "run" executes $CONTAINER_PROBE in the mounted directory, seeing what a container would:
# a .git file (a linked worktree) points outside the mount, so there is no repository.
container_docker_stub() {
    cat >"$stubs/docker" <<'DSTUB'
#!/usr/bin/env bash
[[ $1 == run ]] || exit 0
src=
while (($#)); do
    [[ $1 == -v ]] && src=${2%%:*}
    shift
done
if [[ -f $src/.git ]]; then
    echo "fatal: not a git repository" >&2
    exit 128
fi
cd "$src" && GIT_CEILING_DIRECTORIES=${src%/*} bash "$CONTAINER_PROBE"
DSTUB
    chmod +x "$stubs/docker"
}

container_setup() { # <base branch>
    local base=$1 suites='[{"name":"api","paths":["api/**"],"build":"true","test":"true","runner":"container"}]'
    gate_setup '{"mode":"local"}' "$suites"
    mkdir -p "$work/.devcontainer"
    printf 'FROM ubuntu:24.04\n' >"$work/.devcontainer/Dockerfile"
    jq --arg b "$base" '.baseBranch = $b' "$work/.codeo/config.json" >"$work/.codeo/config.tmp"
    mv "$work/.codeo/config.tmp" "$work/.codeo/config.json"
    git -C "$work" add -A
    git -C "$work" commit -q -m "container suite on $base"
    git -C "$work" push -q origin "HEAD:$base" 2>/dev/null
    container_docker_stub
}

t_container_suite_has_a_self_contained_checkout() {
    local base base_sha pr_sha made
    for base in main develop; do
        container_setup "$base"
        gate_pr 7 "api/main.py=ok"
        gh_pr_edit 7 ".baseRefName=\"$base\""
        base_sha=$(git -C "$scratch/origin.git" rev-parse "refs/heads/$base")
        pr_sha=$(jq -r .headRefOid "$GH_STATE/pr-7.json")
        cat >"$scratch/probe.sh" <<'PROBE'
set -e
git status --porcelain >/dev/null
git ls-files >/dev/null
{
    echo "parents=$(git rev-parse HEAD^1) $(git rev-parse HEAD^2)"
    echo "subject=$(git log -1 --format=%s)"
    echo "branch=$(git symbolic-ref -q HEAD || echo detached)"
    echo "base=$(git rev-parse "origin/$PROBE_BASE")"
    echo "originhead=$(git symbolic-ref refs/remotes/origin/HEAD) $(git rev-parse origin/HEAD)"
    echo "outside=$(grep -rIl "$PROBE_SCRATCH" .git; test ! -e .git/objects/info/alternates || echo alternates)"
    git commit -q --allow-empty -m from-suite
    git update-ref refs/heads/from-suite HEAD
    echo "made=$(git rev-parse HEAD)"
} >"$PROBE_OUT"
PROBE
        CONTAINER_PROBE=$scratch/probe.sh PROBE_OUT=$scratch/probe.out PROBE_BASE=$base \
            PROBE_SCRATCH=$scratch gate_run run 7 --dry-run
        assert_eq "$base: rc ($err)" 0 "$rc"
        local got
        got=$(cat "$scratch/probe.out" 2>/dev/null)
        assert_contains "$base: trial merge parents" "parents=$base_sha $pr_sha" "$got"
        assert_contains "$base: trial merge subject" "subject=codeo gate: trial merge of PR #7" "$got"
        assert_contains "$base: detached" "branch=detached" "$got"
        assert_contains "$base: origin base" "base=$base_sha" "$got"
        assert_contains "$base: origin/HEAD" "originhead=refs/remotes/origin/$base $base_sha" "$got"
        assert_contains "$base: nothing outside the mount" $'outside=\nmade=' "$got"
        made=${got##*made=}
        assert_eq "$base: suite commit stays in its checkout" no \
            "$(git -C "$work" cat-file -e "$made" 2>/dev/null && echo yes || echo no)"
        assert_lacks "$base: suite ref stays in its checkout" from-suite "$(git -C "$work" for-each-ref)"
        rm -f "$scratch/probe.out"
    done
}

t_container_checkout_failure_is_infrastructure() {
    container_setup main
    gate_pr 7 "api/main.py=ok"
    local real_git
    real_git=$(PATH=$gate_path command -v git)
    cat >"$stubs/git" <<EOF
#!/usr/bin/env bash
if [[ \$1 == init && \$* == *trial-7-api* ]]; then
    echo "fatal: simulated init failure" >&2
    exit 128
fi
exec "$real_git" "\$@"
EOF
    chmod +x "$stubs/git"
    echo true >"$scratch/probe.sh"
    CONTAINER_PROBE=$scratch/probe.sh gate_run run 7
    rm -f "$stubs/git"
    assert_eq "rc" 4 "$rc"
    assert_contains "names the suite" 'cannot prepare isolated checkout for container suite "api"' "$err"
    assert_contains "shows git's reason" "simulated init failure" "$err"
    assert_lacks "label kept" "--remove-label" "$(gh_writes)"
    assert_lacks "not merged" "pr merge" "$(gh_writes)"
}
```

- [ ] **Step 2: See them fail.** Run `bash tests/run.sh gate-suites`. Expected: FAIL; the first case reports `rc` `want [0] got [1]` with `fatal: not a git repository`, the second `want [4]`.

- [ ] **Step 3: Implement.** Add above `gate_run_container_suite`:

```bash
# gate_suite_checkout <dir>: a complete repository of its own at <dir>, shaped as gate-linux.sh shapes one:
# TRIAL_SHA detached, origin/<base> at BASE_SHA, origin/HEAD on it. Fetched, never linked or cloned --local,
# so <dir>/.git names nothing outside <dir>; FETCH_HEAD and the reflogs would name the source, so they go.
gate_suite_checkout() {
    local dir=$1 fmt
    fmt=$(git rev-parse --show-object-format) &&
        git update-ref refs/codeo-gate/base "$BASE_SHA" &&
        git update-ref refs/codeo-gate/trial "$TRIAL_SHA" &&
        git init -q --template= --object-format="$fmt" "$dir" 9>&- &&
        mkdir -p "$dir/.git/info" &&
        git -C "$dir" fetch -q --no-tags --update-shallow "${gate_state%/codeo/gate}" \
            "+refs/codeo-gate/base:refs/remotes/origin/$PR_BASE_REF" refs/codeo-gate/trial 9>&- &&
        git -C "$dir" symbolic-ref refs/remotes/origin/HEAD "refs/remotes/origin/$PR_BASE_REF" &&
        git -C "$dir" -c core.hooksPath=/dev/null checkout -q --detach "$TRIAL_SHA" 9>&- &&
        rm -rf "$dir/.git/logs" "$dir/.git/FETCH_HEAD"
}
```

In `gate_run_container_suite`, set `gate_active_suite_wt=$suite_wt` **before** preparing (so an interrupt mid-way is cleaned), then on `! why=$(gate_suite_checkout "$suite_wt" 2>&1 > /dev/null)`: call `gate_container_teardown`, print `codeo gate: cannot prepare isolated checkout for container suite "$name": $why` to stderr, `exit "$EX_INFRA"`. Update the two comments that say "worktree" for this directory.

- [ ] **Step 4: Proof of done.** `bash tests/run.sh` → `all cases passed`, exit 0. `bash tools/shellcheck.sh` → exit 0.

- [ ] **Step 5: Commit** `scripts/gate.sh tests/gate-suites.test.sh` — `fix(gate): give local container suites a self-contained checkout (#704)`.

### Task 2: Remove suite checkouts and legacy worktrees on every path

**Files:**
- Modify: `scripts/gate.sh` (`gate_container_teardown`, `wt_cleanup`, the pre-create `rm -rf` in `gate_run_container_suite`)
- Test: `tests/gate-suites.test.sh`

**Interfaces:**
- Consumes: `container_setup`, the probe stub (Task 1).
- Produces: `gate_remove_tree <dir>` (always returns 0).

- [ ] **Step 1: Write the failing test** and add it to `cases`.

```bash
assert_no_leftovers() { # <label>
    assert_eq "$1: no checkouts" "" "$(compgen -G "$work/.git/codeo/gate/trial-*"; compgen -G "$work/.git/codeo/gate/main-*")"
    assert_eq "$1: no gate refs" "" "$(git -C "$work" for-each-ref refs/codeo-gate)"
    assert_eq "$1: one worktree" 1 "$(git -C "$work" worktree list | wc -l | tr -d ' ')"
}

t_container_checkouts_are_removed() {
    container_setup main
    gate_pr 7 "api/main.py=ok"
    export CONTAINER_PROBE=$scratch/probe.sh
    local state=$work/.git/codeo/gate

    echo 'mkdir ro && : >ro/f && chmod a-w ro' >"$CONTAINER_PROBE"
    gate_run run 7 --dry-run
    assert_eq "pass rc" 0 "$rc"
    assert_no_leftovers "pass with a read-only directory"

    echo 'exit 1' >"$CONTAINER_PROBE"
    gate_run run 7 --dry-run
    assert_eq "fail rc" 1 "$rc"
    assert_no_leftovers "failure"

    printf ': >"%s"\nfor _ in $(seq 1 300); do read -r -t 0.1 _ <> <(:) || true; done\n' "$scratch/running" >"$CONTAINER_PROBE"
    (cd "$work" && PATH="$gate_path" exec bash "$gate_bin" run 7 --dry-run >/dev/null 2>&1) &
    local gpid=$! wrc=0
    for _ in $(seq 1 200); do
        [[ -e $scratch/running ]] && break
        read -r -t 0.05 _ <> <(:) || true
    done
    kill -TERM "$gpid"
    wait "$gpid" || wrc=$?
    assert_eq "interrupted rc" 143 "$wrc"
    assert_no_leftovers "interrupted"

    # what a crashed run leaves: an old linked worktree, a standalone checkout, a ref
    mkdir -p "$state"
    git -C "$work" worktree add -q --detach "$state/trial-99-api" HEAD
    git init -q "$state/trial-98-api"
    mkdir "$state/trial-98-api/ro"
    : >"$state/trial-98-api/ro/f"
    chmod a-w "$state/trial-98-api/ro"
    git -C "$work" update-ref refs/codeo-gate/trial HEAD
    echo true >"$CONTAINER_PROBE"
    gate_run run 7 --dry-run
    assert_eq "sweep rc" 0 "$rc"
    assert_no_leftovers "crashed-run sweep"
    unset CONTAINER_PROBE
}
```

- [ ] **Step 2: See it fail.** `bash tests/run.sh gate-suites` → FAIL on `pass with a read-only directory: no checkouts`.

- [ ] **Step 3: Implement** beside `gate_container_teardown`:

```bash
# gate_remove_tree <dir>: removes a suite checkout or a linked worktree. A checkout is a repository of its
# own, so rm does it; git is asked first only for a linked worktree (.git is a file), and never inside <dir>.
gate_remove_tree() {
    [[ -e $1 ]] || return 0
    if [[ -f $1/.git ]]; then
        git worktree remove --force "$1" > /dev/null 2>&1 9>&- || true
    fi
    rm -rf "$1" 2> /dev/null || { chmod -R u+rwX "$1" 2> /dev/null; rm -rf "$1"; } || true
}
```

Use it for `gate_active_suite_wt` in teardown, for the `main-*`/`trial-*` loop in `wt_cleanup` (keep `git worktree prune` and the ref deletion), and in place of `rm -rf "$suite_wt"` before preparing.

- [ ] **Step 4: Proof of done.** `bash tests/run.sh` → `all cases passed`. `bash tools/shellcheck.sh` → exit 0.

- [ ] **Step 5: Commit** — `fix(gate): remove suite checkouts and legacy worktrees on every exit (#704)`.

### Task 3: Opt-in real-Docker check

**Files:**
- Create: `tests/gate-container-real.sh` (not `*.test.sh`, so `tests/run.sh` never runs it)

**Interfaces:**
- Consumes: `tests/fixtures/gate-lib.sh` (`gate_setup`, `gate_pr`, `gate_run`), this checkout's `HEAD`.
- Produces: one `PASS <suite>` / `FAIL <suite>` line each; exit 0 all pass, 1 any fail, 2 cannot run.

- [ ] **Step 1: Write the script.**

```bash
#!/usr/bin/env bash
# Opt-in, not run by tests/run.sh: proves that codeo's Linux suites pass in the checkout the gate prepares,
# under the gate's real docker run flags. Run on a gatekeeper: bash tests/gate-container-real.sh
# Uses this checkout's committed HEAD; GitHub is a stub, nothing is pushed or written outside a temp directory.
set -uo pipefail
plugin_root=$(cd "$(dirname "$0")/.." && pwd)
docker info >/dev/null 2>&1 || { echo "gate-container-real: docker is required and must be reachable" >&2; exit 2; }
docker_bin=$(command -v docker)
scratch=$(mktemp -d) || exit 2
# shellcheck source=fixtures/gate-lib.sh
source "$plugin_root/tests/fixtures/gate-lib.sh"
result=0
for suite in containers shellcheck tests; do
    gate_setup '{"mode":"local","macMode":"off"}'
    ln -s "$docker_bin" "$stubs/docker"
    rm -rf "$work" "$scratch/origin.git"
    git init -q --bare -b main "$scratch/origin.git"
    git -C "$plugin_root" push -q "$scratch/origin.git" HEAD:refs/heads/main || exit 2
    git clone -q "$scratch/origin.git" "$work" || exit 2
    jq --arg s "$suite" '.repo = {owner: "o", name: "r"} | .gate = {mode: "local", macMode: "off"}
        | .suites = [.suites[] | select(.name == $s) | .runner = "container" | .paths = ["**"]]' \
        "$work/.codeo/config.json" >"$scratch/config.json" && cp "$scratch/config.json" "$work/.codeo/config.json"
    git -C "$work" commit -qam "run $suite in a container" && git -C "$work" push -q origin main 2>/dev/null || exit 2
    gate_pr 1 # one new text file; the paths above select the suite
    gate_run run 1 --dry-run
    log=$work/.git/codeo/gate/logs/1/$suite.log
    if ((rc == 0)) && [[ -f $log ]]; then
        echo "PASS $suite"
    else
        result=1
        echo "FAIL $suite (gate exit $rc)"
        printf '%s\n' "$err"
        [[ ! -f $log ]] || tail -n 60 "$log"
    fi
done
rm -rf "$scratch"
exit "$result"
```

`[[ -f $log ]]` makes a suite that was never selected a FAIL, not a pass.

- [ ] **Step 2: Proof of done** (no Docker here): `bash tests/gate-container-real.sh` → exit 2, `gate-container-real: docker is required and must be reachable`. After `git add`, `bash tools/shellcheck.sh` → exit 0.

- [ ] **Step 3: Commit** — `test(gate): opt-in real-Docker check of the container checkout (#704)`.

### Task 4: Documentation and changelog

**Files:**
- Modify: `docs/gate.md` ("What runs from where", and the exit-4 row under "Exit codes")
- Create: `changelog.d/704.md`

- [ ] **Step 1: `docs/gate.md`.** In "What runs from where": change "against a dedicated per-suite worktree (`trial-<PR>-<suite>`)" to "against a dedicated per-suite checkout (`trial-<PR>-<suite>`)", and "all worktrees, containers" to "all worktrees, suite checkouts, containers", and "sweeps any worktrees and refs" to "sweeps any worktrees, suite checkouts and refs". Add this paragraph after it:

> A container suite's checkout is a git repository of its own, not a linked worktree, so `git` works inside the container, which sees only that directory. `HEAD` is the trial merge, detached; `origin/<base branch>` and `origin/HEAD` are the base commit the run validated against; there is no remote and there are no tags. The gate fetches it from your repository, so a suite's commits and refs never reach yours. `scripts/gate-linux.sh` builds the same shape. A checkout that cannot be prepared stops the run with exit 4. Git LFS content is not available in it. `bash tests/gate-container-real.sh`, on a gatekeeper, runs codeo's Linux suites this way with real Docker.

In the exit-4 row, after "`docker` is missing or unreachable for a container suite," add "a container suite's checkout cannot be prepared,".

- [ ] **Step 2: `changelog.d/704.md`:**

```markdown
Shared state: none
Safe to bump mid-workflow: yes

- fix(gate): a local `"runner": "container"` suite now gets a git repository of its own, so `git` works inside the container; before, any suite that called it failed (#704).
```

- [ ] **Step 3: Proof of done.** `bash tests/run.sh` → `all cases passed`. `bash tools/changelog.sh cat` prints the #704 bullet.

- [ ] **Step 4: Commit** — `docs(gate): describe the container suite checkout (#704)`.

### Task 5: Run the real-Docker check on a gatekeeper

Runs on: the engineer's host

**Files:** none. The output is recorded in the issue's dossier.

- [ ] **Step 1:** After the branch is pushed, in the codeo clone on spark.lan, linux or ubuntu.lan: `git fetch origin`
- [ ] **Step 2:** `git worktree add ../codeo-704-real origin/fix/704-fix-gate-give-local-container` (a separate worktree, so the gatekeeper's own checkout does not move)
- [ ] **Step 3:** In `../codeo-704-real`: `bash tests/gate-container-real.sh`
- [ ] **Proof of done:** `PASS containers`, `PASS shellcheck`, `PASS tests`, exit 0. A `FAIL` caused by the checkout comes back to Task 1; any other cause is filed with `/codeo:issue`, and this criterion is then reported as not met for that suite.
