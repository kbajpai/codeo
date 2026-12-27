# Plan: Fix remote Linux worker gate failures (#681)

## Problem

When `codeo gate` offloads Linux suites to a remote worker (`scripts/gate.sh` -> `scripts/gate-linux.sh`), four defects cause `tests/run.sh` to fail on both `main` and pull requests and corrupt the gate failure report:

1. **`SIGINT` and `SIGQUIT` are ignored in remote Linux suites.**
   `linux_remote_cmd` (`scripts/gate.sh`) launches `sh "$d/gate-linux.sh" ... &` as an asynchronous job of a non-interactive POSIX shell (`dash`/`sh`). POSIX mandates that asynchronous jobs of non-interactive shells inherit `SIG_IGN` for `SIGINT` and `SIGQUIT`, and forbids non-interactive shells from resetting an inherited `SIG_IGN` with `trap -`. Consequently every host suite (and every interrupt test in `gate.test.sh`, `intake-lease.test.sh`, `gnu-free-intake-lease.test.sh`) runs with `SIGINT` ignored and gets exit 0 instead of 130.

2. **Missing `origin/<base>` ref in worker checkouts.**
   `unpack_ref` (and container suite checkout setup) in `scripts/gate-linux.sh` initializes a bare checkout with `git init`, `git fetch "$dir/repo.bundle" <ref>`, and `git checkout --detach FETCH_HEAD`, leaving no `refs/remotes/origin/<base>` or `refs/remotes/origin/HEAD`. `scripts/overlay.sh` therefore fails with `cannot read .codeo/overlays/<skill>.md from origin/main`, failing `docs-skill`, `home-sync-overlays`, `init-overlay`, and `role-guard`.

3. **Gate failure table blames the wrong suite (`containers` fail / `tests` skip) and discards stderr.**
   Every `exec 8>&- 2>/dev/null || true` in `scripts/gate-linux.sh` applies `2>/dev/null` to the `exec` builtin itself, permanently redirecting fd 2 (`stderr`) of the entire `gate-linux.sh` shell process to `/dev/null` as soon as the first suite finishes (or fails). All subsequent suite stderr (including `tests/run.sh`'s `failed:` summary) and `gate-linux.sh`'s own `gate-linux: suite <name> FAIL ... >&2` marker are silently dropped. When `scripts/gate.sh` parses the log, `failed_suite` stays empty and falls back to `failed_suite=${lnames[0]:-linux}` (`containers`), overwriting `RES_containers=pass` with `fail` and marking `tests` as `skip`.

4. **Flaky `tests/serve-multiproject.test.sh` under parallel load ("could not update pool on volume").**
   In `t_pool_add_auto_registers_projects_and_holder_forwards_codename`, the `docker` stub exits 0 on `docker run` without draining piped stdin (unlike the other two pool tests in the same file, which run `cat >/dev/null`). Under parallel CPU load, `codeo-pool.sh`'s `{ printf ...; } | docker run --rm -i ...` hits SIGPIPE (exit 141 under `set -euo pipefail`), emitting `pool: warning: could not update pool on volume ...`.

## Architecture & Changes

```mermaid
flowchart LR
    gate["scripts/gate.sh\n(linux_remote_cmd + gate_run_linux_remote)"]
    worker["scripts/gate-linux.sh\n(POSIX sh -> perl/python3 -> bash -m)"]
    checkout["$dir/main, $dir/repo, $dir/suite-*"]
    suites["Host / Container suites"]

    gate -->|"passes base_branch (arg 6)\nin tar+SSH stream"| worker
    worker -->|"unpack_ref: refs/remotes/origin/<base>\n+ refs/remotes/origin/HEAD -> base_sha"| checkout
    worker -->|"perl/python3 resets INT & QUIT to SIG_DFL\nbefore exec bash -c 'set -m ...'"| suites
    worker -->|"exec 8>&- (keeps stderr intact)\nemits per-suite ok/FAIL (Ns) markers"| gate
    gate -->|"parses known lnames markers;\nfallback picks first unpassed suite"| gate
```

### 1. Restore default `SIGINT` and `SIGQUIT` (`scripts/gate-linux.sh`)

- Before entering the inner `bash -c 'set -m ...'` supervisor in `scripts/gate-linux.sh`, restore `SIGINT` and `SIGQUIT` to `SIG_DFL` using `perl -e '$SIG{INT} = $SIG{QUIT} = "DEFAULT"; exec @ARGV or die "gate-linux: exec: $!\n"' -- bash -c ...` (mirroring `tests/mac-check.sh`), falling back to `python3` (`signal.SIG_DFL`) when `perl` is unavailable, and finally plain `exec bash -c ...`.
- Inside the inner `bash`, also run `trap - INT QUIT` before `exec env "${linux_env[@]}" bash -c "$cmd"` (and before host preflight) so child processes always start with default `SIGINT`/`SIGQUIT`, while `gate-linux.sh` itself catches `HUP INT TERM` via `cleanup_sig`.
- This guarantees default `SIGINT`/`SIGQUIT` both when invoked via `linux_remote_cmd` over SSH (even when the remote `/bin/sh` is `dash`) and when `gate-linux.sh` is invoked directly with `SIGINT`/`SIGQUIT` ignored.

### 2. Populate `origin/<base>` and `origin/HEAD` in worker checkouts (`scripts/gate.sh`, `scripts/gate-linux.sh`)

- `scripts/gate.sh`: pass `$gate_base_branch` as the 6th argument to `gate-linux.sh` via `linux_remote_cmd` (defaulting to `main`).
- `scripts/gate-linux.sh`: accept 4 to 6 arguments (`<dir> <trial-sha> <base-sha> <repo-slug> [<allow-pr-dockerfile>] [<base-branch>]`) for backward compatibility. When arg 6 is omitted, read `.baseBranch` from `$dir/trusted-config.json` (via `jq` if present), else default to `main`. Validate `<base-branch>` strictly (starts with `[A-Za-z0-9]`, only `[A-Za-z0-9._/-]`, no `..`, no `//`, no trailing `/`, no `.lock` suffix; invalid exits 3).
- In `unpack_ref` (for both `$dir/main` and `$dir/repo`) and in container suite isolated checkout `$suite_wt`: fetch `+refs/codeo-gate/base:refs/remotes/origin/$base_branch`, verify its commit matches `$base_sha`, and set `refs/remotes/origin/HEAD` symbolically to `refs/remotes/origin/$base_branch`. `scripts/overlay.sh` then resolves committed base-branch overlays securely without trusting working-tree edits.

### 3. Preserve stderr and accurately attribute remote suite failures (`scripts/gate-linux.sh`, `scripts/gate.sh`)

- In `scripts/gate-linux.sh`, replace every `exec 8>&- 2>/dev/null || true` with `exec 8>&- || true` so fd 2 (`stderr`) is never redirected to `/dev/null`.
- Emit a leading newline before `gate-linux: suite $sname ok (${s_secs}s)` and `gate-linux: suite $sname FAIL (exit $rc) (${s_secs}s)` (and on all other `FAIL` paths) so markers always start at column 0 even if a test omitted a trailing newline, and carry per-suite elapsed seconds.
- In `scripts/gate.sh` (`gate_run_linux_remote`):
  - Only accept `ok`/`FAIL` markers whose suite name is in `lnames`.
  - Parse optional `(<N>s)` duration from `FAIL` markers so the failing suite's time reflects its own duration rather than cumulative remote wall time.
  - If `failed_suite` is still empty (defense-in-depth), select the first suite in `lnames` whose `RES_<k>` is empty rather than unconditionally overwriting `lnames[0]`.
  - Preserve parsed `SECS_<k>` for `failed_suite` (falling back to total `$secs` only if unset) and set `SECS_<k>=0` alongside `RES_<k>=skip` for subsequent unrun suites.

### 4. Eliminate SIGPIPE flake in `tests/serve-multiproject.test.sh`

- In `t_pool_add_auto_registers_projects_and_holder_forwards_codename`, drain stdin (`else cat >/dev/null; fi`) in the `docker` stub's `run` branch so piped `codeo-pool.sh` volume syncs never race on closed pipe stdin.

## Verification & Regression Tests

- Add tests in `tests/gate-linux.test.sh`:
  - `t_remote_linux_gives_suites_default_sigint_and_sigquit` (both through `gate.sh` SSH dispatch and invoking `gate-linux.sh` directly under `trap '' INT QUIT`).
  - `t_remote_linux_sets_origin_base_for_overlay` (verifying `overlay.sh` reads committed base-branch overlays for both `main` and custom `baseBranch`, ignoring unmerged PR overlay edits).
  - `t_remote_linux_failure_table_names_failing_suite` (verifying that when `containers` and `shellcheck` pass and `tests` fails on the remote Linux worker, stderr is preserved and the gate comment and table mark `containers` pass, `shellcheck` pass, and `tests` fail).
- Run `bash scripts/containers.sh --check`, `bash tools/shellcheck.sh`, `bash scripts/dossier-check.sh .codeo/681`, `bash scripts/overlap.sh --outside 681 --base origin/main`, `bash tests/mac-check.sh`, and full `bash tests/run.sh` in a clean detached environment.
