# `codeo gate`: a local serialized merge queue (#457) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `codeo gate run|next|watch|status` validates a pull request against a fresh trial merge with `origin/main` on the engineer's own Linux machine, optionally on a stateless Mac over SSH, and merges it with `gh pr merge --squash --delete-branch --match-head-commit`, one PR at a time; `gate.mode: "local"` is a documented config value that `/codeo:doctor` accepts.

**Architecture:** One new script, `scripts/gate.sh`, holds all the logic (subcommands `run`, `next`, `watch`, `status`, `settings`), and a second, `scripts/gate-mac.sh`, is the only thing that runs on the Mac. `codeo gate` in the host command is a thin wrapper that finds the plugin root and execs `gate.sh`. A run takes a `flock` lock, makes two temporary worktrees of the current repository (`main-<sha>`, the trusted copy; `trial-<PR>`, the trial merge), runs the gates in them, and always removes both. Every GitHub write goes through `gh`; the Mac gets a complete `git bundle` of the trial commit in one tar stream over `ssh` and never holds a credential.

**Tech Stack:** bash 4.3, `git` (worktrees, bundles), `gh`, `jq`, `flock`, `ssh`, `tar`; tests are plain bash files with `gh`, `ssh` and `sleep` stubs on a scratch `PATH`, run with `bash tests/run.sh <pattern>`.

**Spec:** issue #457; decisions in `.codeo/457/plan.md` (Q1-Q10, table below). No separate reference doc: the user-facing description is the new page `docs/gate.md` (Task 10), which is a documentation task of this plan.

## Decisions (from the dossier)

| Q | Decision | Rejected |
|---|---|---|
| Q1 | `cmd_gate` in the host command is a thin wrapper: find the plugin root (`upd_plugin_root`), `exec bash <root>/scripts/gate.sh "$@"`. The overlap with #456 in `codeo` / `containers.manifest` is reconciled at merge time. | `gate.sh` only; wait for #456 |
| Q2 | `gate.prReview` (default `off`) is built now against #455's contract, `review.sh run pr --base <base_sha>` exiting 0 with `findings: []` on an empty diff; tests use a stub `review.sh`. | wait for #455; leave it out |
| Q3 | Refuse a fork PR or an author without write/maintain/admin permission: exit 2; fail closed when the API read fails. | allow-list key; no check |
| Q4 | Two temporary worktrees under `<git-common-dir>/codeo/gate/`: `main-<sha>` and `trial-<PR>`. `qc-verdict.sh` runs from the first against the second with exact SHAs. | dedicated clone; all gates from `origin/main` |
| Q5 | `flock -n` on `<state>/gate.lock`: busy is exit 75; no `flock` is exit 2; pid/PR/start time are written only after the lock is held. | `mkdir` lock |
| Q6 | A complete bundle of the trial commit, in one tar stream with `gate-mac.sh`, over `ssh`; `mktemp -d` on the Mac; `/opt/homebrew/bin:/usr/local/bin` prepended; `bash tests/mac-check.sh`; cleanup on `EXIT`. | `git archive`; Mac fetches from the gatekeeper |
| Q7 | Keys `gate.mode`, `gate.macHost`, `gate.macMode`, `gate.prReview`, `gate.queueLabel`, and `CODEO_GATE_MAC_HOST`; merging subcommands refuse unless `gate.mode` is `local`. | doctor-only mode; fixed label |
| Q8 | Under `gate.mode: "local"` doctor starts no rulesets read, prints `ok` on all seven ruleset rows, and adds a conditional `gate` row (only for `local`). | skip rows only on a failed read |
| Q9 | Exit codes 0, 1, 2, 3, 4, 75; `origin/main` is re-fetched before the merge. | label removal on every failure; two codes only |
| Q10 | `watch` loops `next` (`--interval`, default 60; `--once`); no unit files shipped; the systemd snippet is documented. | ship unit files |

**Consequences.** Easier: a private repository on GitHub Free needs no Actions minutes and no ruleset to keep `main` green. Harder: the gatekeeper machine now runs a PR's own test code (Q3 limits who can queue one), and `gate.mode: "local"` projects have no server-side protection of `main`: a human merging by hand bypasses the queue (Q9's re-fetch catches the race, not the bypass). To revisit: the Mac bundle is the whole history, which is slow on a very large repository; a shallow bundle can follow.

## Global Constraints

- **Out of scope, kept out:** no web UI or multi-tenant server; `.github/workflows/ci.yml` and `qc-verdict.yml` are not removed or edited; no Windows/WSL2 worker; no shipped systemd unit files; no `gate.macPath` key; no change to `scripts/review.sh` (#455 owns the `pr` point); no change to `install.sh` (the wrapper lives inside `codeo`, and `gate.sh` is plugin content).
- **Invariants:** the repository has no invariants document (`.invariants` is unset), so there is no check to make.
- **Exit codes of `gate.sh`:** `0` merged, or `--dry-run`/`--no-merge` green, or nothing queued · `1` a gate failed or the trial merge conflicted · `2` usage, an invalid setting, a missing prerequisite (`flock`, `gh`, `git`, `jq`), a refused PR (closed, draft, wrong base, fork, author without write access, or the permission read failed) or `gate.mode` is not `local` for a merging run · `3` the PR head, or `origin/main`, moved during the run (nothing merged) · `4` infrastructure: `gh` or the network failed, `shellcheck` is not installed, a required Mac is unreachable or lacks bash 4.3, a required review did not run, the merge call itself failed · `75` another run holds the lock. `watch` exits 0 on `INT`/`TERM` between cycles.
- **What each outcome does on GitHub:** green and merging: merge, then one proof comment. `1`: remove the queue label, one failure comment, exit 1. `3`: keep the label, one comment saying the PR will be re-validated. `4` and `75` and `2`: keep the label, no comment. `--dry-run` performs no GitHub write at all, whatever the outcome; `--no-merge` behaves as a merging run except that it never calls `gh pr merge` (its proof comment says "validated, not merged").
- **Which copy runs:** `scripts/qc-verdict.sh` runs from the `main-<sha>` worktree against the trial worktree, as `(cd "$trial_wt" && env -u CODEO_PROJECT_ROOT bash "$main_wt/scripts/qc-verdict.sh" "$base_sha" "$head_sha")` (exact SHAs). `scripts/containers.sh --check`, `tools/shellcheck.sh` and `tests/run.sh` run in the trial worktree, because they judge its content. `gate-mac.sh` and `review.sh` are the gatekeeper's own installed copies, resolved from `gate.sh`'s location, never from a PR.
- **The queue is not a merge lock on GitHub:** the trial merge and the squash merge are the same tree only while `origin/main` and the PR head are unchanged, so the run re-reads both immediately before `gh pr merge` and exits 3 if either moved; `--match-head-commit` covers the rest.
- **Temp state:** under `$(git rev-parse --git-common-dir)/codeo/gate/` (`gate.lock`, `gate.run`, `main-*`, `trial-*`, `logs/`); an `EXIT` trap removes both worktrees, the temporary refs `refs/codeo-gate/*` and the Mac bundle on every path, including `INT` and `TERM`; a run that takes the lock first sweeps leftovers of a crashed one.
- **Git identity:** the trial merge commit is made with `-c user.name=codeo-gate -c user.email=gate@codeo.invalid`, never the engineer's configuration.
- **Consent for agy:** setting `gate.prReview` to `advisory` or `required` is the standing consent to send the trial tree to Google (what `review.sh run pr` does); `docs/gate.md` says so. `--dry-run` still runs the review.
- **Portability:** `gate.sh` is Linux-primary and plain bash, but keeps clear of `sed -i`, `date -d`, `readlink -f` and bare `sha256sum`. `gate-mac.sh` is POSIX `sh`-safe where the remote shell is zsh, and must run under macOS's bash 3.2 for its own syntax (it needs bash 4.3 only to start `tests/mac-check.sh`).
- **Messages:** every line `gate.sh` prints starts `codeo gate: `.
- **Documentation (moves):** `docs/gate.md` (new), `docs/configuration.md` (five rows and the env variable), `docs/skills.md` (`## doctor`), `docs/troubleshooting.md` (the `gate` row), `README.md` (the "More:" line), `.devcontainer/README.md` (the host command), the man page `codeo.1`, and the help text. No wiki module is configured, so no wiki page.
- **Verification:** the `shell` suite has no `filter`, so a task's proof is the suite's own runner with the task's test file as pattern (`bash tests/run.sh <pattern>`, prints `all cases passed`); the last task's proof is the whole `bash tests/run.sh`. No task needs the shared environment (`.environment.resource` is unset) and none runs on the engineer's own host: a real Mac is not exercised by any test (see Review Focus).
- **Order of work:** every task is proved by the `shell` suite; Tasks 1-7 build `gate.sh` in dependency order, Task 8 is config and doctor, Task 9 the host command (it touches the managed container template, the part #456 also edits, so it comes late), Task 10 the documentation.

## Review Focus

- A PR that rewrites `scripts/qc-verdict.sh` to `exit 0`: the gate still runs `main`'s copy and fails the PR (Task 3).
- The PR head or `origin/main` moves while the suite runs, and `gh pr merge` itself reports a head mismatch: no merge, exit 3, label kept (Task 4).
- A Mac that is asleep (`ssh` exit 255) with `macMode: required`: exit 4, label kept, no comment; with `advisory`: noted, merge proceeds (Task 6).
- `gate run` killed with `TERM` mid-suite: no `main-*`/`trial-*` worktree, `refs/codeo-gate/*` ref or Mac temp directory is left, and the lock is free (Tasks 2 and 6).
- `gate.mode: "github"` (or unset) with `codeo gate run 7`: refused with exit 2 and no `gh` call, while `--dry-run` and `status` still work (Task 1).

---

## File structure

- Create `scripts/gate.sh` (mode 755): `run`, `next`, `watch`, `status`, `settings`.
- Create `scripts/gate-mac.sh` (mode 755): the Mac-side runner, shipped to the Mac inside the tar stream.
- Create `tests/fixtures/gate-lib.sh`: the scratch repositories (bare origin, work clone, PR refs), the `gh`, `ssh` and `sleep` stubs, `gate_run`, assertions.
- Create `tests/gate.test.sh` (Tasks 1-5, 7) and `tests/gate-mac.test.sh` (Task 6).
- Modify `scripts/doctor.sh`, `tests/doctor.test.sh`, `lib/config-keys.tsv`, `lib/env.sh` (header only), `tests/readme.test.sh` (`known_keys`, page list), `docs/configuration.md`, `docs/skills.md`, `docs/troubleshooting.md` (Task 8).
- Modify `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, and regenerate `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers.manifest`; modify `tests/codeo-help.test.sh`, `tests/manpage.test.sh`, `tests/codeo-command.test.sh`, `.devcontainer/README.md` (Task 9).
- Create `docs/gate.md`; modify `README.md`; create `changelog.d/457.md` (Task 10).

```mermaid
flowchart TD
  A["gate.sh run N"] --> B{"gate.mode local, or --dry-run?"}
  B -- no --> X2["exit 2"]
  B -- yes --> C{"flock -n"}
  C -- busy --> X75["exit 75"]
  C -- held --> D["gh pr view; trust check"]
  D -- refused --> X2
  D --> E["fetch origin main and the PR head; two worktrees; trial merge"]
  E -- conflict --> F["exit 1: label off, comment"]
  E --> G["qc-verdict (main copy), containers --check, shellcheck: first failure stops"]
  G -- fail --> F
  G --> H["tests/run.sh  ||  Mac: bundle over ssh, tests/mac-check.sh"]
  H --> I["agy review if gate.prReview is not off"]
  I -- fail --> F
  I --> J{"head or origin/main moved?"}
  J -- yes --> X3["exit 3: label kept"]
  J -- no --> K["gh pr merge --squash --delete-branch --match-head-commit"]
  K --> L["proof comment; exit 0"]
```

---

### Task 1: Skeleton, settings, lock and the mode refusal

**Files:**
- Create: `scripts/gate.sh` (mode 755), `tests/fixtures/gate-lib.sh`, `tests/gate.test.sh`

**Interfaces:**
- Produces: `gate.sh settings` prints `mode=`, `macHost=`, `macMode=`, `prReview=`, `label=` (effective values, one `key=value` per line) and exits 2 with `codeo gate: <why>` on an invalid value; functions `gate_state_dir`, `gate_lock_take <pr>` (opens fd 9, writes `gate.run`; returns 75 and prints the holder when busy), `gate_prereqs`; exit-code names `EX_FAIL=1 EX_USAGE=2 EX_MOVED=3 EX_INFRA=4 EX_BUSY=75`; `run_pr <pr> <mode>` (empty until Task 2).
- Produces for tests: `gate_setup` (scratch bare `origin`, a work clone with `.codeo/config.json`, PATH with stubs), `gate_run <args…>` (sets `out`, `err`, `rc`), `assert_eq`, `assert_contains`, `assert_lacks`, `gh_calls` (the stub's log).

- [ ] **Step 1: Write the failing tests** in `tests/gate.test.sh` (a `cases=( … )` array of `t_` functions, `all cases passed` at the end), using `tests/fixtures/system-mirror.sh` for the PATH (never a system directory) and the three git isolation variables:
  - `t_no_args_and_unknown_subcommand_exit_2`, `t_help_lists_the_five_subcommands` (`-h`, `--help`: exit 0, usage on stdout).
  - `t_settings_defaults`: no `gate` key gives `mode=github`, `macHost=`, `macMode=off`, `prReview=off`, `label=ready-to-merge`.
  - `t_settings_mac_host_from_env_and_default_mode`: `CODEO_GATE_MAC_HOST=studio` beats `gate.macHost`, and `macMode` defaults to `required` once a host is set.
  - `t_settings_invalid_values_exit_2`: `gate.mode: "foo"`, `gate.macMode: "bar"`, `gate.prReview: "baz"`, and `macMode: "required"` with no host each exit 2 with a line naming the key.
  - `t_merging_run_refused_unless_local`: `run 7` and `next` with `gate.mode` github or unset exit 2 with `gate.mode is "github"; set it to "local"`, and `gh_calls` is empty; `run 7 --dry-run` and `status` are not refused.
  - `t_flock_missing_exit_2` (PATH without `flock`, via `tests/fixtures/path-without.sh`), `t_second_run_is_busy_75`: a background `flock` holder on `gate.lock` plus a `gate.run` it wrote; `run 7 --dry-run` exits 75 and prints `busy: PR #<M> by pid <p>`; `t_busy_run_leaves_the_holders_run_file_alone`; `t_lock_info_written_after_the_lock_and_removed_on_exit`.
- [ ] **Step 2: Run to verify it fails**
  Run: `bash tests/gate.test.sh`
  Expected: FAIL on the first case (`scripts/gate.sh` does not exist).
- [ ] **Step 3: Implement `scripts/gate.sh`** with `set -uo pipefail`, sourcing `lib/env.sh`; a `case` on the first argument; argument parsing for `run <PR#> [--dry-run|--no-merge]` (PR# a positive integer, the two flags exclusive), `next`, `watch`, `status`, `settings`, `-h|--help`. `settings` reads `gate.*` through `codeo_cfg`, lets `CODEO_GATE_MAC_HOST` win over `gate.macHost`, and validates. The lock is `exec 9>"$state/gate.lock"; flock -n 9`; `gate.run` (`pid=`, `pr=`, `started=<epoch>`) is written only after `flock` succeeds; an `EXIT` trap removes it. `run`'s body calls `run_pr`, an empty function that returns 0 until Task 2.
- [ ] **Step 4: Run to verify it passes**
  Run: `bash tests/gate.test.sh`
  Expected: `all cases passed`
- [ ] **Step 5: Commit**
  ```bash
  chmod +x scripts/gate.sh
  git add scripts/gate.sh tests/gate.test.sh tests/fixtures/gate-lib.sh
  git commit -m "feat(gate): add the gate.sh skeleton, settings and lock (#457)"
  ```

**Proof of done:** `bash tests/run.sh ^gate.test` prints `all cases passed`.

---

### Task 2: Reading the PR, the trust check, the worktrees and the trial merge

**Files:**
- Modify: `scripts/gate.sh`, `tests/gate.test.sh`, `tests/fixtures/gate-lib.sh`

**Interfaces:**
- Consumes: Task 1's `gate_state_dir`, `gate_lock_take`, `run_pr`, exit-code names, `gate_setup`.
- Produces: `pr_load <pr>` (one `gh pr view <pr> --repo <o>/<n> --json number,state,isDraft,baseRefName,headRefOid,isCrossRepository,author,labels`; sets `PR_HEAD`, `PR_BASE_REF`, `PR_AUTHOR`); `pr_trust` (refuses closed, draft, wrong base, `isCrossRepository`, author permission not in `write|maintain|admin` read with `gh api repos/<o>/<n>/collaborators/<login>/permission --jq .permission`, a failed read; all exit 2); `wt_setup` (fetches `origin <base>` and `refs/pull/<N>/head` into `refs/codeo-gate/pr-<N>`; verifies the fetched SHA equals `PR_HEAD`, else exit 3; sets `BASE_SHA`, makes `main_wt` and `trial_wt` with `git worktree add --detach`); `trial_merge` (merge of `PR_HEAD` into `trial_wt`; sets `TRIAL_SHA`; a conflict is `git merge --abort`, the conflicting paths in `FAIL_TEXT`, and `gate_fail conflict`); `wt_cleanup` (the `EXIT` trap); `gate_fail <gate> <logfile|-> ` (prints `codeo gate: <gate> failed` and a log tail on stderr, returns 1; Task 3 adds the GitHub side).

- [ ] **Step 1: Write the failing tests** (in `tests/gate.test.sh`; the fixture adds a `gh` stub that answers `pr view`, `api …/permission`, `pr list`, `pr edit`, `pr comment`, `pr merge` from files under `$GH_STATE` and logs every call, and a helper `gate_pr <n> [file=content…]` that commits a PR branch and pushes it to `refs/pull/<n>/head` of the scratch origin):
  - `t_refused_prs_exit_2`: closed, draft, base other than `baseBranch`, `isCrossRepository: true`, author `read` permission; each with no worktree made and no `gh` write call.
  - `t_permission_read_failure_fails_closed` (stub `gh api` exits 1: exit 2, not 0).
  - `t_head_differs_between_api_and_fetch_exit_3`.
  - `t_trial_merge_conflict_exit_1_and_main_untouched`: `origin/main` SHA unchanged; the printed text names the conflicting file.
  - `t_dry_run_builds_the_trial_merge_and_cleans_up`: while a stub gate sleeps, `git worktree list` shows `main-*` and `trial-*` under `<git-common-dir>/codeo/gate/`; afterwards neither exists, `git for-each-ref refs/codeo-gate` is empty, `git worktree list` shows only the work clone.
  - `t_term_mid_run_cleans_up` (send `TERM` to the run; same assertions), `t_stale_worktrees_of_a_crashed_run_are_swept`.
- [ ] **Step 2: Run to verify it fails**
  Run: `bash tests/gate.test.sh`
  Expected: the new cases FAIL (`run_pr` does nothing).
- [ ] **Step 3: Implement** `pr_load`, `pr_trust`, `wt_setup`, `trial_merge`, `wt_cleanup` and `gate_fail` in `scripts/gate.sh` and call them from `run_pr` in that order; `--repo` goes on every `gh` call, from `repo.owner`/`repo.name`. The sweep (on taking the lock) removes any `main-*`, `trial-*` under the state directory with `git worktree remove --force` and then `git worktree prune`.
- [ ] **Step 4: Run to verify it passes**
  Run: `bash tests/gate.test.sh`
  Expected: `all cases passed`
- [ ] **Step 5: Commit**
  ```bash
  git add scripts/gate.sh tests/gate.test.sh tests/fixtures/gate-lib.sh
  git commit -m "feat(gate): read and vet the PR, build the trial merge in temporary worktrees (#457)"
  ```

**Proof of done:** `bash tests/run.sh ^gate.test` prints `all cases passed`.

---

### Task 3: The four Linux gates and the failure report

**Files:**
- Modify: `scripts/gate.sh`, `tests/gate.test.sh`, `tests/fixtures/gate-lib.sh`

**Interfaces:**
- Consumes: Task 2's `main_wt`, `trial_wt`, `BASE_SHA`, `PR_HEAD`, `TRIAL_SHA`, `gate_fail`.
- Produces: `gate_exec <name> <dir> <cmd…>` (runs in `<dir>`, output to `<state>/logs/<pr>/<name>.log`, records `RES_<name>=pass|fail|skip|advisory` and seconds; returns the command's status); `run_gates` (qc-verdict, containers, shellcheck in order, first failure stops and marks the rest `skip`; then `tests/run.sh`); `gate_fail` now also, unless `--dry-run`, runs `gh pr edit <pr> --remove-label <label>` and `gh pr comment <pr> --body-file <file>` (the body: marker `<!-- codeo-gate -->`, the failing gate, both SHAs, a table of results, the last 40 lines of its log in a fence); an infrastructure result (shellcheck exit 2) maps to exit 4 and neither label nor comment is touched.

- [ ] **Step 1: Write the failing tests.** The fixture repository's history holds stub `scripts/qc-verdict.sh`, `scripts/containers.sh`, `tools/shellcheck.sh` and `tests/run.sh` (each appends its name and `$PWD` to `$GATE_LOG` and fails when a marker file named `FAIL_<GATE>` exists in its working directory), so a PR makes a gate fail by adding the marker:
  - `t_dry_run_green_runs_the_gates_in_order`: the log shows qc-verdict, containers, shellcheck, tests in that order; qc-verdict's script path is under `main-<sha>` and its `$PWD` under `trial-<N>`, its two arguments are `BASE_SHA` and the PR head; the others run in `trial-<N>`; exit 0; no `gh` write call.
  - `t_qc_verdict_failure_stops_the_rest`: exit 1, label removed, one comment containing the log tail, containers/shellcheck/tests not run.
  - `t_containers_check_failure`, `t_suite_failure` (the comment holds at most 40 log lines), `t_shellcheck_not_installed_is_infra_exit_4` (stub exits 2: exit 4, no `pr edit`, no `pr comment`).
  - `t_a_pr_cannot_replace_the_qc_verdict_script`: the PR commit changes `scripts/qc-verdict.sh` to `exit 0` and adds `FAIL_QC_VERDICT`; the gate still exits 1.
  - `t_dry_run_failure_makes_no_github_write`, `t_conflict_now_removes_the_label_and_comments` (extends Task 2's conflict case).
- [ ] **Step 2: Run to verify it fails**
  Run: `bash tests/gate.test.sh`
  Expected: the new cases FAIL (no gate runs).
- [ ] **Step 3: Implement** `gate_exec`, `run_gates` and the extended `gate_fail`; the qc-verdict call is exactly the line in Global Constraints. Logs live under the state directory and are removed with it on the next run for the same PR.
- [ ] **Step 4: Run to verify it passes**
  Run: `bash tests/gate.test.sh`
  Expected: `all cases passed`
- [ ] **Step 5: Commit**
  ```bash
  git add scripts/gate.sh tests/gate.test.sh tests/fixtures/gate-lib.sh
  git commit -m "feat(gate): run qc-verdict, containers, shellcheck and the suite; report failures on the PR (#457)"
  ```

**Proof of done:** `bash tests/run.sh ^gate.test` prints `all cases passed`.

---

### Task 4: The merge, the proof comment and the races

**Files:**
- Modify: `scripts/gate.sh`, `tests/gate.test.sh`, `tests/fixtures/gate-lib.sh`

**Interfaces:**
- Consumes: Task 3's results table and `gate_fail`.
- Produces: `recheck_moved` (re-runs `git fetch origin <base>` and `gh pr view --json headRefOid`; returns 3 when `PR_HEAD` or `BASE_SHA` differ), `merge_pr` (`gh pr merge <pr> --squash --delete-branch --match-head-commit <PR_HEAD> --repo …`; on failure re-reads the head: changed gives exit 3, else exit 4), `proof_comment` (marker, PR head SHA, base SHA, wall time from `$SECONDS`, one line per gate with seconds, Mac and review lines when run); the comment is posted after the merge, and a failure to post it is a warning, exit 0; `--no-merge`.

- [ ] **Step 1: Write the failing tests** (the stub `gh pr merge` fails with `head branch was modified` when `--match-head-commit` differs from `$GH_STATE/head`; a fixture hook lets a gate stub change `$GH_STATE/head` or push a commit to the scratch origin's `main` while it runs):
  - `t_green_run_merges_with_match_head_commit`: `gh_calls` holds `pr merge 7 --squash --delete-branch --match-head-commit <head>`; the proof comment, posted after the merge, contains both SHAs, `wall`, and each gate; exit 0.
  - `t_no_merge_comments_but_never_merges`, `t_dry_run_never_merges_or_comments`.
  - `t_head_moved_during_validation_exit_3` (no merge call, label kept, one comment saying it will be re-validated), `t_origin_main_moved_during_validation_exit_3`, `t_github_reports_a_head_mismatch_exit_3`, `t_any_other_merge_failure_exit_4_label_kept`.
  - `t_comment_failure_after_a_merge_is_a_warning` (exit 0).
  - `t_origin_main_is_never_pushed_by_the_gate` (origin `main` SHA is the same after every failure path above).
- [ ] **Step 2: Run to verify it fails**
  Run: `bash tests/gate.test.sh`
  Expected: the new cases FAIL (the run stops after the gates).
- [ ] **Step 3: Implement** `recheck_moved`, `merge_pr`, `proof_comment` and the two flags in `run_pr`; no step of `gate.sh` pushes anything to origin.
- [ ] **Step 4: Run to verify it passes**
  Run: `bash tests/gate.test.sh`
  Expected: `all cases passed`
- [ ] **Step 5: Commit**
  ```bash
  git add scripts/gate.sh tests/gate.test.sh tests/fixtures/gate-lib.sh
  git commit -m "feat(gate): merge with --match-head-commit, post the proof, refuse on a moved head or base (#457)"
  ```

**Proof of done:** `bash tests/run.sh ^gate.test` prints `all cases passed`.

---

### Task 5: `next`, `watch` and `status`

**Files:**
- Modify: `scripts/gate.sh`, `tests/gate.test.sh`, `tests/fixtures/gate-lib.sh`

**Interfaces:**
- Consumes: Task 1's lock and settings, Task 4's `run_pr`.
- Produces: `queued_pr` (`gh pr list --repo … --label <label> --state open --base <base> --json number,createdAt`, oldest `createdAt` first, prints the number or nothing; a failed read returns 4); `cmd_next`, `cmd_watch [--interval <s>] [--once]` (a positive integer; default 60), `cmd_status`.

- [ ] **Step 1: Write the failing tests** (the `sleep` stub is `tests/fixtures/sleep-ledger.sh`; one stub records the interval and, after a set count, sends `TERM` to its parent):
  - `t_next_runs_the_oldest_labelled_pr`, `t_next_with_nothing_queued_exits_0` (`codeo gate: nothing queued`), `t_next_is_refused_unless_local`, `t_next_busy_75`, `t_next_read_failure_exit_4`.
  - `t_watch_once_is_next`, `t_watch_sleeps_the_interval_when_idle`, `t_watch_sleeps_after_exits_3_4_75_but_not_after_0_or_1`, `t_watch_rejects_a_bad_interval` (`0`, `abc`: exit 2), `t_watch_stops_with_exit_0_on_term_after_cleanup`.
  - `t_status_prints_settings_lock_and_queue` (`mode`, label, Mac host and mode, review mode, `lock: free` or `busy: PR #<M>, pid <p>, since <time>`, one line per queued PR), `t_status_when_gh_fails_exit_4`.
- [ ] **Step 2: Run to verify it fails**
  Run: `bash tests/gate.test.sh`
  Expected: the new cases FAIL.
- [ ] **Step 3: Implement** the three commands; `status` probes the lock by opening `gate.lock` and trying `flock -n` on a second descriptor, then releasing it; `watch` is a loop over `(run_pr_cycle)` subshells so one run's `exit` does not end the loop, and traps `INT` and `TERM`.
- [ ] **Step 4: Run to verify it passes**
  Run: `bash tests/gate.test.sh`
  Expected: `all cases passed`
- [ ] **Step 5: Commit**
  ```bash
  git add scripts/gate.sh tests/gate.test.sh tests/fixtures/gate-lib.sh
  git commit -m "feat(gate): add next, watch and status (#457)"
  ```

**Proof of done:** `bash tests/run.sh ^gate.test` prints `all cases passed`.

---

### Task 6: The Mac worker

**Files:**
- Create: `scripts/gate-mac.sh` (mode 755), `tests/gate-mac.test.sh`
- Modify: `scripts/gate.sh`, `tests/fixtures/gate-lib.sh` (an `ssh` stub: logs its arguments, runs the last argument with `sh -c` in a scratch `$HOME` and `TMPDIR`, with stdin passed through, and exits with `$SSH_EXIT` when set)

**Interfaces:**
- Consumes: Task 3's `gate_exec` and results table, Task 4's `run_pr`.
- Produces: `mac_start` (runs in the background beside `tests/run.sh`) and `mac_wait`; `gate-mac.sh <dir> <sha>` (on the Mac: puts `/opt/homebrew/bin:/usr/local/bin` first on `PATH`; exits 3 with `bash 4.3 or later not found` when no such bash; `git init -q "$dir/repo"`, `git -C "$dir/repo" fetch -q "$dir/repo.bundle" refs/codeo-gate/trial`, `git checkout -q --detach FETCH_HEAD`, then `bash tests/mac-check.sh` there; its exit status is the result; exit 1 is a test failure). The bundle is a complete one: `git bundle create <file> refs/codeo-gate/trial` after `git update-ref refs/codeo-gate/trial <TRIAL_SHA>`. The transport is `tar -c -f - -C <local dir> gate-mac.sh repo.bundle | ssh -o BatchMode=yes -o ConnectTimeout=10 <host> 'd=$(mktemp -d "${TMPDIR:-/tmp}/codeo-gate.XXXXXX") || exit 3; trap '"'"'rm -rf "$d"'"'"' EXIT; tar -x -f - -C "$d" || exit 3; sh "$d/gate-mac.sh" "$d" <sha>'`, bounded by `codeo_timeout_bin` at 1800 s when available. Mapping: `macMode: required`: 0 pass, 1 gate failure (`gate_fail mac`), `ssh` 255 or 3 or 124 infrastructure (exit 4); `advisory`: any non-zero is noted in the proof and the result table, never blocks; `off`: no `ssh` call.

- [ ] **Step 1: Write the failing tests** in `tests/gate-mac.test.sh` (real `git`; the fixture's `tests/mac-check.sh` writes a marker file into the directory it runs in and fails when `FAIL_MAC` exists):
  - `t_mac_required_pass`: exactly one `ssh` call whose arguments hold `BatchMode=yes` and the host; the tar stream names exactly `gate-mac.sh` and `repo.bundle`; `tests/mac-check.sh` ran and no other script did; the remote temporary directory is gone afterwards.
  - `t_mac_required_failure_exit_1`, `t_mac_advisory_failure_is_noted_and_merges`, `t_mac_off_makes_no_ssh_call`, `t_mac_unreachable_required_exit_4_label_kept` (`SSH_EXIT=255`), `t_mac_unreachable_advisory_is_noted`, `t_mac_without_bash_43_is_infra` (exit 3), `t_mac_timeout_is_infra` (exit 124).
  - `t_mac_runs_beside_the_linux_suite`: the Linux `tests/run.sh` stub and the Mac stub each wait (at most 20 s) for the other's marker file; both pass only when they overlap.
  - `t_mac_temp_files_removed_after_term`, `t_the_local_bundle_is_removed_on_every_path`, `t_the_bundle_is_complete` (a `git clone` of it, without the gatekeeper's repository, succeeds).
- [ ] **Step 2: Run to verify it fails**
  Run: `bash tests/gate-mac.test.sh`
  Expected: FAIL (`scripts/gate-mac.sh` is missing).
- [ ] **Step 3: Implement** `gate-mac.sh`, `mac_start` and `mac_wait`, and call them in `run_gates` around `tests/run.sh`.
- [ ] **Step 4: Run to verify it passes**
  Run: `bash tests/gate-mac.test.sh && bash tests/gate.test.sh`
  Expected: `all cases passed` twice
- [ ] **Step 5: Commit**
  ```bash
  chmod +x scripts/gate-mac.sh
  git add scripts/gate-mac.sh scripts/gate.sh tests/gate-mac.test.sh tests/fixtures/gate-lib.sh
  git commit -m "feat(gate): dispatch tests/mac-check.sh to a stateless Mac over ssh (#457)"
  ```

**Proof of done:** `bash tests/run.sh ^gate` prints `all cases passed`.

---

### Task 7: The optional agy review

**Files:**
- Modify: `scripts/gate.sh`, `tests/gate.test.sh`, `tests/fixtures/gate-lib.sh`

**Interfaces:**
- Consumes: Task 3's `gate_exec`, Task 4's `proof_comment`.
- Produces: `review_pr` (when `prReview` is not `off`, runs `bash "$GATE_ROOT/scripts/review.sh" run pr --base <BASE_SHA>` with `trial_wt` as the working directory, after every other gate passed; stdout is the findings document `{"summary", "findings":[{"title","severity","where","detail"}]}`; `GATE_ROOT` is the plugin root above `gate.sh`); the summary and findings go in the proof comment; `blocking` severity under `required` is `gate_fail review`.

- [ ] **Step 1: Write the failing tests** (the test's plugin root is a scratch copy of `scripts/` and `lib/` with a stub `review.sh` that prints a fixture findings document, exits with `$REVIEW_EXIT`, and logs its arguments and `$PWD`):
  - `t_review_off_never_calls_review_sh`, `t_review_runs_last_with_the_documented_arguments` (`run pr --base <BASE_SHA>`, working directory `trial-<N>`).
  - `t_advisory_blocking_finding_is_posted_and_merges`, `t_required_blocking_finding_exit_1`, `t_required_non_blocking_only_merges`, `t_empty_findings_list_is_clear`.
  - `t_advisory_review_not_run_is_noted` (`REVIEW_EXIT=10`), `t_required_review_not_run_exit_4_label_kept` (10-14), `t_malformed_findings_count_as_not_run`, `t_dry_run_runs_the_review_but_posts_nothing`.
- [ ] **Step 2: Run to verify it fails**
  Run: `bash tests/gate.test.sh`
  Expected: the new cases FAIL.
- [ ] **Step 3: Implement** `review_pr`; the findings document is validated with `jq -e '.findings | type == "array"'`.
- [ ] **Step 4: Run to verify it passes**
  Run: `bash tests/gate.test.sh`
  Expected: `all cases passed`
- [ ] **Step 5: Commit**
  ```bash
  git add scripts/gate.sh tests/gate.test.sh tests/fixtures/gate-lib.sh
  git commit -m "feat(gate): add the optional agy PR review (#457)"
  ```

**Proof of done:** `bash tests/run.sh ^gate` prints `all cases passed`.

---

### Task 8: The config keys and `gate.mode: "local"` in doctor

**Files:**
- Modify: `lib/config-keys.tsv`, `lib/env.sh` (header comment only), `scripts/doctor.sh`, `tests/doctor.test.sh`, `tests/readme.test.sh`, `docs/configuration.md`, `docs/skills.md`, `docs/troubleshooting.md`

**Interfaces:**
- Consumes: Task 1's `gate.sh settings`.
- Produces: rows `gate`, `gate.mode`, `gate.macHost`, `gate.macMode`, `gate.prReview`, `gate.queueLabel` in `lib/config-keys.tsv`; in doctor, `gate_mode=$(cfg '.gate.mode // empty')` before the fetch phase; with `local` the two rulesets reads are not started and the ruleset block's new branch (after the "config is unusable" branch, before the `gh is not installed` one) prints `ok ruleset: not checked, gate.mode is local` and the same for the six `ruleset_rows`; a conditional `gate` row, printed after `ruleset-claims`, only for `local` (and `fail` for any value other than `github` or `local`).

- [ ] **Step 1: Write the failing tests** in `tests/doctor.test.sh` (cases appended to its closing `for` loop) and `tests/readme.test.sh`:
  - `doctor_gate_local_skips_the_ruleset_reads`: with `{"gate":{"mode":"local"}}` the `gh` log has no `rules/branches` and no `rulesets` call, and the seven rows print `ok … not checked, gate.mode is local` even with `GH_RULESET_LIST_FAIL` set.
  - `doctor_gate_row_ok` (`git`, `jq`, `gh`, `flock` found; `shellcheck` found when `tools/shellcheck.sh` exists; with a Mac, `ssh -o BatchMode=yes -o ConnectTimeout=5 <host> true` answers), `doctor_gate_row_fails_without_flock`, `doctor_gate_row_required_mac_unreachable_fails`, `doctor_gate_row_advisory_mac_unreachable_is_unverified`, `doctor_gate_row_required_mode_without_host_fails`, `doctor_gate_row_invalid_mode_fails`.
  - `doctor_gate_github_mode_changes_nothing`: `gate.mode: "github"` prints no `gate` row and the ruleset rows as today; the existing row-count and order cases pass unchanged.
  - `doctor_config_keys_accepts_the_gate_keys`.
  - In `tests/readme.test.sh`: `known_keys` gains the six `gate*` keys and `docs/gate.md` joins the page list (the file itself arrives in Task 10, so the `pages` existence line is added there; this task adds the keys only).
- [ ] **Step 2: Run to verify it fails**
  Run: `bash tests/run.sh ^doctor.test ^readme.test`
  Expected: the new doctor cases FAIL; `readme.test` FAILS on the unlisted `gate` keys once `known_keys` is edited first.
- [ ] **Step 3: Implement** the TSV rows, the `lib/env.sh` header bullet (`gate{mode,macHost,macMode,prReview,queueLabel}`), the doctor changes, the five rows in `docs/configuration.md` under "Models and checks" (after row 34's neighbours, so `tests/review-docs.test.sh`'s `sed -n 34p` still lands on its row) plus `CODEO_GATE_MAC_HOST`, one sentence in `docs/skills.md` `## doctor` (the conditional rows now number eight and one is `gate`) and a `**gate.**` entry in `docs/troubleshooting.md` beside the other per-row entries.
- [ ] **Step 4: Run to verify it passes**
  Run: `bash tests/run.sh ^doctor.test ^readme.test ^env-docs ^review-docs ^links`
  Expected: `all cases passed`
- [ ] **Step 5: Commit**
  ```bash
  git add lib/config-keys.tsv lib/env.sh scripts/doctor.sh tests/doctor.test.sh tests/readme.test.sh docs/configuration.md docs/skills.md docs/troubleshooting.md
  git commit -m "feat(doctor): accept gate.mode local, skip the ruleset rows, add the gate row (#457)"
  ```

**Proof of done:** `bash tests/run.sh ^doctor.test ^readme.test ^env-docs ^review-docs ^links` prints `all cases passed`.

---

### Task 9: `codeo gate` in the host command

**Files:**
- Modify: `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `.devcontainer/README.md`, `tests/codeo-help.test.sh`, `tests/manpage.test.sh`, `tests/codeo-command.test.sh`
- Regenerate: `.devcontainer/codeo`, `.devcontainer/codeo.1`, `templates/containers.manifest`

**Interfaces:**
- Consumes: `scripts/gate.sh` (Task 1) and the existing `upd_plugin_root`.
- Produces: `cmd_gate()` (needs at least one argument, else `short_usage`; `root=$(upd_plugin_root)`; when empty or without `scripts/gate.sh`, `codeo: gate: cannot find the codeo plugin; install it, or set CODEO_ROOT to its directory` on stderr and exit 1; else `exec bash "$root/scripts/gate.sh" "$@"`); a `gate)` dispatch line; a `gate)` branch of `help_text` with the seven headings (NAME `  codeo gate - …`; EXAMPLES `codeo gate status`, `codeo gate run 12 --dry-run`; ENVIRONMENT `CODEO_ROOT`, `CODEO_GATE_MAC_HOST`); a row `gate        validate and merge pull requests on this machine` in the overview's command list; the man page's COMMANDS entry and EXIT STATUS lines for `3`, `4`, `75`.

- [ ] **Step 1: Write the failing tests:** add `gate` to the `commands=` string in `tests/codeo-help.test.sh` (line 15) and `tests/manpage.test.sh` (line 18) and to the file's per-command list (renaming `tencommands` to `hostcommands`), with its `want` entry in `case_every_variable_is_in_some_page`; in `tests/codeo-command.test.sh`, list in `cases=( … )`: `t_gate_without_args_usage`, `t_gate_execs_the_plugin_gate_sh` (a scratch `CODEO_ROOT` holding `scripts/lock.sh` and a `scripts/gate.sh` that prints its arguments and exits 7: the arguments arrive unchanged and the exit status is 7), `t_gate_without_a_plugin_exits_1`.
- [ ] **Step 2: Run to verify it fails**
  Run: `bash tests/run.sh ^codeo-help ^manpage ^codeo-command.test`
  Expected: FAIL (`gate` is an unknown command).
- [ ] **Step 3: Implement** in the template, then, in CONTRIBUTING's order: `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp`, `bash scripts/containers.sh --force`. Do not edit `SHA256SUMS` (the release writes it). Add the `codeo gate` paragraph to `.devcontainer/README.md`.
- [ ] **Step 4: Run to verify it passes**
  Run: `bash tests/run.sh ^codeo-help ^manpage ^codeo-command ^completion ^man-embed ^template-manifest ^containers.test ^env-docs && bash tools/man-embed.sh --check && bash scripts/containers.sh --check`
  Expected: `all cases passed`, then exit 0 from the two checks
- [ ] **Step 5: Commit**
  ```bash
  git add templates/containers/.devcontainer/codeo templates/containers/.devcontainer/codeo.1 templates/containers.manifest .devcontainer/codeo .devcontainer/codeo.1 .devcontainer/README.md tests/codeo-help.test.sh tests/manpage.test.sh tests/codeo-command.test.sh
  git commit -m "feat: add codeo gate to the host command (#457)"
  ```

**Proof of done:** the Step 4 command exits 0.

---

### Task 10: Documentation, the changelog fragment and the whole suite

**Files:**
- Create: `docs/gate.md`, `changelog.d/457.md`
- Modify: `README.md`, `tests/readme.test.sh` (the page list)

**Interfaces:**
- Consumes: every earlier task's names and exit codes.
- Produces: `docs/gate.md`, with a status banner and `## Contents`, sections: *What it is and why* (the private-repository cost, the serialized trial merge); *Requirements* (Linux gatekeeper with `git`, `gh` logged in, `jq`, `flock`, `ssh`, `shellcheck`; a Mac with `git`, Homebrew bash 4.3+ and an SSH key, no GitHub credentials); *Setting it up* (`gate.mode: "local"`, the five keys, `CODEO_GATE_MAC_HOST`, `codeo gate status`, `/codeo:doctor`'s `gate` row); *Running it* (each subcommand and flag, the exit-code table, what each outcome does on the PR); *What runs from where* (the trust paragraph: `qc-verdict` from `main`, the rest on the trial merge, and that a queued PR's tests run on your hardware; who may queue one); *The agy review* (the standing consent); *Running it under systemd* (a `.service` and a `.timer` snippet for `codeo gate next`); *Turning off the GitHub workflows* (a pointer: not done by this change); a Mermaid flowchart of a run (the one in this plan). `README.md`'s "More:" line names `docs/gate.md`.

- [ ] **Step 1: Write the failing check:** add `docs/gate.md` to the `pages` list at `tests/readme.test.sh:96` (existence and links) and write `changelog.d/457.md` in the form of `git show 9c30fbf:changelog.d/402.md`: header lines `Config schema: 1 (adds the optional gate.* keys)`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes`, a blank line, and bullets each ending `(#457)`. Do not touch `CHANGELOG.md`.
- [ ] **Step 2: Run to verify it fails**
  Run: `bash tests/run.sh ^readme.test`
  Expected: FAIL (`docs/gate.md is missing`).
- [ ] **Step 3: Write `docs/gate.md`** and the README line; the Mermaid and the systemd snippet are fenced.
- [ ] **Step 4: Run to verify it passes, then the whole suite and the lints**
  Run: `bash tests/run.sh ^readme.test ^links ^env-docs && bash tests/run.sh && bash tools/shellcheck.sh && bash scripts/containers.sh --check && bash tools/man-embed.sh --check`
  Expected: `all cases passed` twice, then three exits of 0
- [ ] **Step 5: Commit**
  ```bash
  git add docs/gate.md README.md tests/readme.test.sh changelog.d/457.md
  git commit -m "docs: document codeo gate and add the changelog fragment (#457)"
  ```

**Proof of done:** the Step 4 command exits 0.

---

## Self-review

- **Coverage of the criteria.** Dry run builds the trial merge, runs the four gates and the Mac, cleans up, merges nothing: Tasks 2, 3, 6. Merge with `--match-head-commit`, proof comment, refuse on a moved head: Task 4. Failure and conflict remove the label, post the summary, leave `main` alone, clean up (Linux and Mac), exit non-zero: Tasks 2, 3, 6. Serialized by lock: Task 1. Mac dispatch runs only `tests/mac-check.sh`, cleans up, honours the three modes: Task 6. `gate.mode: "local"` documented and accepted by doctor: Tasks 8, 10. Tests named by the issue: conflict (2), `qc-verdict` failure (3), suite failure (3), head race (4), lock contention (1), Mac `required` and `advisory` (6), doctor `local` (8); whole suite and `shellcheck` (10).
- **Names.** `gate_fail`, `gate_exec`, `run_gates`, `run_pr`, `recheck_moved`, `merge_pr`, `proof_comment`, `mac_start`/`mac_wait`, `review_pr`, `queued_pr`, `main_wt`, `trial_wt`, `BASE_SHA`, `PR_HEAD`, `TRIAL_SHA` are defined once (Tasks 1-7) and used under those names later; the exit codes are the table in Global Constraints.
- **Documentation moved:** listed in Global Constraints and owned by Tasks 8, 9 and 10. No wiki module.
- **Calls made without a question (say if any is wrong):** a draft PR is refused (exit 2); `--dry-run` writes nothing to GitHub and still runs the agy review; `--no-merge` comments but never merges; a required review that did not run is exit 4 (label kept), not 1; `watch` also sleeps after exits 3 and 75; the proof comment is posted after the merge; the Mac step has a 1800 s bound when `timeout`/`gtimeout` exists and none otherwise; per-task proofs use `bash tests/run.sh <pattern>` because the `shell` suite has no `filter`.
