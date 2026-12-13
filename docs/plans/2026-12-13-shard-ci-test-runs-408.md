# Shard CI test runs, schedule largest-first, split gnu-free — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** CI's required check `tests` drops from about 22 minutes to under 8: `tests/run.sh` dispatches files largest-first and can run one shard of the suite, `tests/gnu-free.test.sh` stops re-running five heavy suites in one slot, and `.github/workflows/ci.yml` runs six shards in parallel behind an aggregator still named `tests` (#408).

**Architecture:** `tests/run.sh` gains `--shard <k>/<N>` and `--list`. A file's weight is the seconds listed for it in a new `tests/weights.tsv`, else its size in bytes divided by 1000. Matched files are sorted by weight, largest first; a shard is the files a greedy deal to the lightest of N bins gives bin k, so every file lands in exactly one shard. The BSD-stub pass of `gnu-free.test.sh` becomes five wrapper tests that `run.sh` schedules like any file. `ci.yml` becomes three jobs: `containers`, a six-way `shard` matrix, and `tests`, which needs both and fails unless both succeeded.

**Tech Stack:** bash 3.2-compatible scripts (no `mapfile`, no associative arrays, no `${v,,}`), awk and sort, GitHub Actions YAML, Markdown, bash tests run as `bash tests/run.sh [pattern]`.

**Spec:** none; the issue (restated in `.codeo/408/init.md`'s outcome) and the answers to Q1-Q4 in `.codeo/408/plan.md` are the design: Q1 weights table with a size fallback that silently ignores stale entries; Q2 five `gnu-free-<suite>` wrappers; Q3 six shards, a `containers` job and an `if: always()` aggregator; Q4 proceed beside #409.

```mermaid
flowchart LR
    PR[pull request / push to main] --> C[containers: scripts/containers.sh --check]
    PR --> S1[shard 1/6: tests/run.sh --shard 1/6]
    PR --> S2[shard 2/6]
    PR --> S3[shard 3/6]
    PR --> S4[shard 4/6]
    PR --> S5[shard 5/6]
    PR --> S6[shard 6/6]
    C --> T{{tests: needs containers + shard, if always}}
    S1 --> T
    S2 --> T
    S3 --> T
    S4 --> T
    S5 --> T
    S6 --> T
    T -->|every result is success| OK[required check tests passes]
    T -->|failure, cancelled or skipped| NO[required check tests fails]
```

```mermaid
flowchart TD
    A[tests/*.test.sh matching the pattern] --> B[weight: weights.tsv seconds, else bytes/1000]
    B --> C[sort largest first, ties by name]
    C --> D{--shard k/N?}
    D -->|no| F[dispatch all, in this order]
    D -->|yes| E[deal each file to the lightest of N bins, keep bin k]
    E --> F
```

## Global Constraints

- **Measured, not guessed.** Per-file seconds (8 files at once on 8 cores, 117 files, 3,345 s of CPU): `gnu-free` 519, `codeo-command` 377, `release` 337, `doctor` 209, `wiki` 197, `intake-lease` 180, `devcontainer` 131, `dossier-check` 111, `review` 89, `inflight` 88, `serve` 77, `serve-portable` 77, `replay` 55, `containers` 52, `install` 50; `qc-verdict` 10. File size does not predict it (`gnu-free` is 3 KB), which is why a table exists.
- **Stale or missing table entries never matter (Q1).** A line in `tests/weights.tsv` for a file that no longer exists, a comment, a line without an integer weight, or a missing `weights.tsv` is silently ignored; a file with no usable entry falls back to size. There is no test that every entry names an existing file. #409 splits `codeo-command.test.sh`, `release.test.sh` and `wiki.test.sh`, and nothing here may break when it does.
- **Existing `run.sh [pattern]` behaviour is unchanged:** the substring filter, `CODEO_TEST_JOBS`, `CODEO_GOLDEN_DIR` unset, the replay of each failing file's log, `failed: <names>` on stderr and exit 1, `all cases passed` on success, and `no tests matched '<pattern>'` with exit 1 for a pattern that matches nothing. Failing files are still reported in alphabetical order. New: an invalid `--shard` exits 2 with a one-line usage message and runs nothing; a valid shard that is left with no file exits 0 with `all cases passed`.
- **Shell rules for everything under `tests/` and `scripts/`:** bash 3.2 and BSD tools (`CONTRIBUTING.md`): no `mapfile`, no `${v,,}`, no GNU-only `sed -i`, `date -d` or `sha256sum`; an empty array is expanded as `${a[@]+"${a[@]}"}`. Tests run under `set -euo pipefail`: no statement ends in `grep -q`, `--quiet` or `--silent` after a pipe (`tests/pipefail-safe.test.sh`), and no test writes a system directory into a `PATH` (`tests/system-path.test.sh`). The two new GNU-free scans (`tests/gnu-free.test.sh`) cover only the five named scripts, but the new code holds to the same forms.
- **Invariants.** No invariants document is configured, so there is nothing to check the plan against beyond the issue. No shared environment is configured: no task carries a lease marker and every task is proved in this checkout. No `wiki` module is configured. The footprint names no `exclusive` resource (`skill` covers `skills/**` and `tests/*-skill.test.sh`; no file here matches).
- **Documentation:** `CONTRIBUTING.md` (the Tests section) is the one page that moves: it gains `--shard`, `--list`, the largest-first order and `tests/weights.tsv`. No page under `docs/` describes the CI layout or the runner. `changelog.d/408.md` is added (never `CHANGELOG.md`).
- **#409 (Q4, proceed and coordinate).** #409 is at `init` with no footprint yet. If it lands first, its split files simply have no table entry and schedule by size; the one coordination is that whoever lands second refreshes `tests/weights.tsv` and re-checks `ci.yml`'s shard count. #366 (shellcheck and macOS jobs) also edits `ci.yml`; whoever lands second rebases.
- **Order.** No task needs the environment. Task 8 is the whole-suite run and the only one that takes more than about two minutes.
- **The CI-time criterion** ("under 8 minutes on `ubuntu-latest`") cannot be proved inside the container; it is read from the first CI run on this change's pull request. `/codeo:qc` records that run's duration; Task 8 states the expectation from the measured numbers (3,345 s over six 4-core shards, floor the slowest file, `codeo-command` at about 377 s until #409 lands).

## File Structure

| File | Change |
|---|---|
| `tests/run.sh` | modify: argument parsing, `schedule`, shard selection, `--list` |
| `tests/run.test.sh` | modify: cases for order, weights, shards, `--list`, invalid arguments, the real tree |
| `tests/weights.tsv` | create: measured seconds for the files that take 20 s or more, plus the five wrappers |
| `tests/gnu-free-run.sh` | create: sourced helper, runs one suite under `bsd_path` (not `*.test.sh`, so `run.sh` skips it) |
| `tests/gnu-free-inflight.test.sh`, `tests/gnu-free-intake-lease.test.sh`, `tests/gnu-free-qc-verdict.test.sh`, `tests/gnu-free-dossier-check.test.sh`, `tests/gnu-free-release.test.sh` | create: one wrapper per covered suite |
| `tests/gnu-free.test.sh` | modify: keep the scan, drop the serial loop, add a wrapper-coverage case |
| `tests/ci-workflow.test.sh` | create: structural checks on `ci.yml` |
| `.github/workflows/ci.yml` | modify: `containers`, `shard` matrix, `tests` aggregator |
| `CONTRIBUTING.md` | modify: Tests section |
| `changelog.d/408.md` | create |

---

### Task 1: `run.sh` dispatches largest-first, by weight (tests first)

**Files:** `tests/run.test.sh`, `tests/run.sh`.

- [ ] **Step 1: Write the failing cases.** In `tests/run.test.sh`, before the final `echo "all cases passed"`, add a second scratch directory whose stubs have chosen sizes and log their own name, and the ordering cases. `--list` does not exist yet, so every case below fails.

```bash
# ---- ordering and sharding: a second scratch tests/ whose stubs have chosen sizes and log their name -------
sdir="$scratch/shardtests"
mkdir -p "$sdir/tests"
cp "$repo_root/tests/run.sh" "$sdir/tests/run.sh"
# mkstub <name> <kb>: <name>.test.sh of about <kb> KB that appends its own file name to $RAN_LOG.
mkstub() {
    {
        printf '#!/usr/bin/env bash\nbasename "$0" >> "${RAN_LOG:?}"\n# '
        head -c "$(($2 * 1000))" /dev/zero | tr '\0' x
        printf '\n'
    } > "$sdir/tests/$1.test.sh"
}
mkstub a-small 1
mkstub b-big 30
mkstub c-mid 10
mkstub d-mid 10
# lst <run.sh arguments>: the files run.sh would run, in dispatch order, one per line (nothing is run).
lst() { bash "$sdir/tests/run.sh" --list "$@"; }
joined() { tr '\n' ' '; }

# Size is the fallback weight, so the biggest file comes first and ties go by name.
got=$(lst | joined)
[[ "$got" == "b-big.test.sh c-mid.test.sh d-mid.test.sh a-small.test.sh " ]] || fail "largest-first by size, got '$got'"

# What is dispatched is what --list says, in that order (one worker, so the log is the dispatch order).
RAN_LOG="$scratch/ran-order"
export RAN_LOG
rm -f "$RAN_LOG"
CODEO_TEST_JOBS=1 bash "$sdir/tests/run.sh" >/dev/null 2>&1 || fail "the ordered stubs should pass"
got=$(joined < "$RAN_LOG")
[[ "$got" == "b-big.test.sh c-mid.test.sh d-mid.test.sh a-small.test.sh " ]] || fail "dispatch order, got '$got'"

# A table entry overrides size. A stale name, a comment, a non-integer weight are ignored without a word.
printf 'a-small.test.sh\t99\ngone.test.sh\t5000\nb-big.test.sh\tnotanumber\n# c-mid.test.sh\t500\nnoise without a tab\n' > "$sdir/tests/weights.tsv"
err=$(lst 2>&1 >/dev/null) || fail "a stale weights table must not fail the run"
[[ -z "$err" ]] || fail "a stale weights table must be silent, got '$err'"
got=$(lst | joined)
[[ "$got" == "a-small.test.sh b-big.test.sh c-mid.test.sh d-mid.test.sh " ]] || fail "weights.tsv ordering, got '$got'"
rm -f "$sdir/tests/weights.tsv"
got=$(lst | joined)
[[ "$got" == "b-big.test.sh c-mid.test.sh d-mid.test.sh a-small.test.sh " ]] || fail "no weights.tsv falls back to size, got '$got'"

# The pattern still filters, and a pattern that matches nothing is still an error.
got=$(lst mid | joined)
[[ "$got" == "c-mid.test.sh d-mid.test.sh " ]] || fail "pattern filter with --list, got '$got'"
rc=0
bash "$sdir/tests/run.sh" nothing-matches >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 1 ]] || fail "a pattern that matches nothing should exit 1, got $rc"
```

- [ ] **Step 2: Run it and see it fail.** `bash tests/run.sh run.test` must end `failed: run.test.sh`, with `FAIL: largest-first by size` or a `--list` error in the replayed log.

- [ ] **Step 3: Implement.** In `tests/run.sh`: replace `pattern="${1:-}"` with the argument loop below (the `--shard` branches are written in Task 2; add only `--list` and the positional pattern now), add `schedule` after the file glob, move the "no tests matched" check before the run, and dispatch the scheduled order. `files` (alphabetical) stays what the failure replay loops over.

```bash
pattern=''
list_only=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --list) list_only=1; shift ;;
        *) [[ -n "$pattern" ]] || pattern="$1"; shift ;;
    esac
done
```

```bash
matched="${#files[@]}"
# A pattern that matches nothing is a mistake, not a pass.
if [[ "$matched" -eq 0 ]]; then
    echo "no tests matched '$pattern'" >&2
    exit 1
fi

# schedule: the matched files as "<weight>TAB<name>", largest first, ties by name. A weight is the seconds
# tests/weights.tsv lists for the name, else the file's size in bytes divided by 1000. Table lines for a
# file that is gone, comments and lines without an integer weight are skipped without a word, as is a
# missing table, so renaming or splitting a test never breaks the run.
schedule() {
    local file
    for file in "${files[@]}"; do
        printf '%s\t%s\n' "$(basename "$file")" "$(wc -c <"$file" | tr -d ' ')"
    done | awk -F'\t' -v OFS='\t' -v wf="$dir/weights.tsv" '
        BEGIN { while ((getline line < wf) > 0) { split(line, f, "\t"); if (f[1] !~ /^#/ && f[2] ~ /^[0-9]+$/) w[f[1]] = f[2] } }
        { print ($1 in w ? w[$1] : int($2 / 1000)), $1 }' |
        LC_ALL=C sort -t "$(printf '\t')" -k1,1nr -k2,2
}

selected=$(schedule)
ordered=()
while IFS= read -r name; do
    if [[ -n "$name" ]]; then ordered+=("$dir/${name#*$'\t'}"); fi
done <<<"$selected"

if [[ "$list_only" -eq 1 ]]; then
    for file in ${ordered[@]+"${ordered[@]}"}; do basename "$file"; done
    exit 0
fi
ran="${#ordered[@]}"
```

and dispatch `"${ordered[@]}"` instead of `"${files[@]}"` in the `printf '%s\0' … | xargs` line, guarded by `if [[ "$ran" -gt 0 ]]`. Delete the old "no tests matched" block at the end. Update the header comment: `run.sh [--shard <k>/<N>] [--list] [pattern]` and a paragraph on the order and `tests/weights.tsv`.

- [ ] **Step 4: Proof of done.** `bash tests/run.sh run.test` ends `all cases passed`. The suite is `shell` (no `filter`); this is its `test` command narrowed by a name.

### Task 2: `--shard <k>/<N>` (tests first)

**Files:** `tests/run.test.sh`, `tests/run.sh`.

- [ ] **Step 1: Write the failing cases** after Task 1's, still before the final `echo`:

```bash
# Every shard count: the shards are disjoint and their union is every matching file.
all=$(lst | LC_ALL=C sort)
for n in 1 2 3 4 7 10; do
    union=$(for ((k = 1; k <= n; k++)); do lst --shard "$k/$n"; done | LC_ALL=C sort)
    [[ "$union" == "$all" ]] || fail "shards of $n do not partition the files: got '$(printf '%s' "$union" | joined)'"
done
got=$(lst --shard=2/2 | joined)
[[ "$got" == "$(lst --shard 2/2 | joined)" ]] || fail "--shard=k/N and --shard k/N should agree"

# The deal is greedy by weight (30, 10, 10, 1): bin 1 takes the 30; the others go to the lighter bin.
got=$(lst --shard 1/2 | joined)
[[ "$got" == "b-big.test.sh " ]] || fail "shard 1/2, got '$got'"
got=$(lst --shard 2/2 | joined)
[[ "$got" == "c-mid.test.sh d-mid.test.sh a-small.test.sh " ]] || fail "shard 2/2 keeps the largest-first order, got '$got'"

# A pattern narrows the files first, then they are dealt.
got=$(lst --shard 1/2 mid | joined)
[[ "$got" == "c-mid.test.sh " ]] || fail "shard of a pattern, got '$got'"

# A shard with no file passes and runs nothing; a shard dispatches only its own files.
rm -f "$RAN_LOG"
out=$(bash "$sdir/tests/run.sh" --shard 6/6 2>&1) || fail "an empty shard should exit 0: $out"
[[ "$out" == *"all cases passed"* ]] || fail "an empty shard should print 'all cases passed'"
[[ ! -e "$RAN_LOG" ]] || fail "an empty shard must run nothing"
CODEO_TEST_JOBS=1 bash "$sdir/tests/run.sh" --shard 2/2 >/dev/null 2>&1 || fail "shard 2/2 should pass"
got=$(joined < "$RAN_LOG")
[[ "$got" == "c-mid.test.sh d-mid.test.sh a-small.test.sh " ]] || fail "shard 2/2 dispatch, got '$got'"

# An invalid shard exits 2, says why on stderr and runs nothing.
for bad in 0/4 5/4 a/b 1/0 1 '' 1/ /4 -1/4 1/2/3; do
    rm -f "$RAN_LOG"
    rc=0
    err=$(bash "$sdir/tests/run.sh" --shard "$bad" 2>&1 >/dev/null) || rc=$?
    [[ "$rc" -eq 2 ]] || fail "--shard '$bad' should exit 2, got $rc"
    [[ "$err" == *"--shard"* ]] || fail "--shard '$bad' should say what is wrong, got '$err'"
    [[ ! -e "$RAN_LOG" ]] || fail "--shard '$bad' must run nothing"
done
rc=0
bash "$sdir/tests/run.sh" --shard >/dev/null 2>&1 || rc=$?
[[ "$rc" -eq 2 ]] || fail "--shard with no value should exit 2, got $rc"

# The real tree: six shards partition every tests/*.test.sh, and none is empty. Nothing runs (--list).
real_all=$(bash "$repo_root/tests/run.sh" --list | LC_ALL=C sort)
real_files=$(cd "$repo_root/tests" && for f in *.test.sh; do printf '%s\n' "$f"; done | LC_ALL=C sort)
[[ "$real_all" == "$real_files" ]] || fail "--list should name every test file"
union=''
for k in 1 2 3 4 5 6; do
    part=$(bash "$repo_root/tests/run.sh" --shard "$k/6" --list)
    [[ -n "$part" ]] || fail "real shard $k/6 is empty"
    union=$(printf '%s\n%s\n' "$union" "$part")
done
union=$(printf '%s\n' "$union" | sed '/^$/d' | LC_ALL=C sort)
[[ "$union" == "$real_files" ]] || fail "the six real shards are not a partition of tests/*.test.sh"
```

- [ ] **Step 2: Run it and see it fail.** `bash tests/run.sh run.test` ends `failed: run.test.sh` with `FAIL: shards of 2 do not partition the files` (without `--shard`, every shard lists every file).

- [ ] **Step 3: Implement.** Extend the argument loop and add the selection after `selected=$(schedule)`:

```bash
shard_set=0
shard=''
…
        --shard)
            [[ $# -ge 2 ]] || { echo "run.sh: --shard takes <k>/<N>, with 1 <= k <= N" >&2; exit 2; }
            shard_set=1 shard="$2"; shift 2 ;;
        --shard=*) shard_set=1 shard="${1#--shard=}"; shift ;;
```

```bash
shard_k=1 shard_n=1
if [[ "$shard_set" -eq 1 ]]; then
    if [[ "$shard" =~ ^([1-9][0-9]*)/([1-9][0-9]*)$ ]] && [[ "${BASH_REMATCH[1]}" -le "${BASH_REMATCH[2]}" ]]; then
        shard_k="${BASH_REMATCH[1]}" shard_n="${BASH_REMATCH[2]}"
    else
        echo "run.sh: --shard takes <k>/<N>, with 1 <= k <= N; got '$shard'" >&2
        exit 2
    fi
fi
```

Validation runs before the file glob (move the parse and this block above it), so an invalid shard exits 2 before the pattern check. Then, replacing `selected=$(schedule)`:

```bash
# A shard is the files a greedy deal gives bin k: each file, largest first, goes to the lightest of the N bins
# (the lowest-numbered on a tie); a weight under 1 counts as 1, so equal weights still spread out.
selected=$(schedule | awk -F'\t' -v k="$shard_k" -v n="$shard_n" '
    BEGIN { for (i = 1; i <= n; i++) load[i] = 0 }
    { best = 1; for (i = 2; i <= n; i++) if (load[i] < load[best]) best = i
      load[best] += ($1 < 1 ? 1 : $1); if (best == k) print }')
```

When `ran` is 0 after a valid shard, skip the dispatch and fall through to `all cases passed`.

- [ ] **Step 4: Proof of done.** `bash tests/run.sh run.test` ends `all cases passed`. Then `bash tests/run.sh --shard 1/6 --list | head -3` prints three file names, the first the shard's heaviest.

### Task 3: `tests/weights.tsv`

**Files:** `tests/weights.tsv`.

- [ ] **Step 1: Write the table** from the measurement under Global Constraints. Tab-separated, `#` lines are comments. The five wrappers (Task 4) are listed at their plain-suite times, without the nested release run (`release` about 130 s under stubs); Task 8 re-measures.

```
# <test file> TAB <seconds>: how long the file takes (8 files at once on 8 cores, 2026-12-13). run.sh
# dispatches largest-first and deals shards by it; a file not listed weighs its size in bytes / 1000.
# A name that no longer exists, or a line that is not "<name> TAB <integer>", is ignored.
codeo-command.test.sh	377
doctor.test.sh	209
wiki.test.sh	197
gnu-free-intake-lease.test.sh	180
gnu-free-release.test.sh	130
devcontainer.test.sh	131
gnu-free-dossier-check.test.sh	111
release.test.sh	337
intake-lease.test.sh	180
dossier-check.test.sh	111
review.test.sh	89
inflight.test.sh	88
gnu-free-inflight.test.sh	88
serve.test.sh	77
serve-portable.test.sh	77
replay.test.sh	55
containers.test.sh	52
install.test.sh	50
init.test.sh	45
outcome-heading.test.sh	44
codeo-help.test.sh	43
host.test.sh	39
live.test.sh	38
cleanup.test.sh	35
live-signal.test.sh	34
sandbox.test.sh	32
home-launch.test.sh	30
inventory-pin.test.sh	25
intake.test.sh	25
lock-verify.test.sh	23
claim.test.sh	23
overlap.test.sh	20
gnu-free-qc-verdict.test.sh	10
```

(The file must use real TAB characters between name and number.)

- [ ] **Step 2: Proof of done.** `bash tests/run.sh --shard 1/6 --list` prints `codeo-command.test.sh` first, and `bash tests/run.sh run.test` still ends `all cases passed` (its scratch directories have no table, and the real-tree case now reads this one). Check the real tree's shards are balanced: `for k in 1 2 3 4 5 6; do bash tests/run.sh --shard $k/6 --list | wc -l; done` prints six positive counts.

### Task 4: `gnu-free.test.sh` becomes a scan plus five scheduled wrappers (test first)

**Files:** `tests/gnu-free.test.sh`, `tests/gnu-free-run.sh`, five `tests/gnu-free-<suite>.test.sh`.

- [ ] **Step 1: Write the failing case.** In `tests/gnu-free.test.sh`, replace `covered_tests_pass_without_gnu_tools` with a case that every covered suite has a wrapper that names it, and list it in `cases=( … )` (the header's "two cases" becomes "the scan, and a check that each covered suite has its wrapper"):

```bash
# every_covered_suite_has_a_wrapper: the BSD-stub run of each covered suite is its own test file, so
# tests/run.sh schedules it like any other; this fails when a suite is covered with no wrapper to run it.
every_covered_suite_has_a_wrapper() {
    local name wrapper
    for name in "${covered[@]}"; do
        wrapper="$repo/tests/gnu-free-$name.test.sh"
        if [[ ! -f "$wrapper" ]]; then
            fail "tests/gnu-free-$name.test.sh is missing"
        elif ! grep -Fq "gnu_free_run $name" "$wrapper"; then
            fail "tests/gnu-free-$name.test.sh does not run $name under gnu_free_run"
        fi
    done
}
```

Remove `bash_abs`, `source …/portable-helpers.sh` and the `scratch` directory from this file if nothing else in it uses them (`shellcheck tests/gnu-free.test.sh` finds unused variables).

- [ ] **Step 2: Run it and see it fail.** `bash tests/gnu-free.test.sh` prints five `FAIL every_covered_suite_has_a_wrapper: tests/gnu-free-<name>.test.sh is missing` lines (inflight, intake-lease, qc-verdict, dossier-check, release) and exits 1.

- [ ] **Step 3: Implement.** `tests/gnu-free-run.sh` (sourced; named without `.test.sh`, so `run.sh` does not run it):

```bash
#!/usr/bin/env bash
# Sourced by tests/gnu-free-<suite>.test.sh (not run by tests/run.sh: the name is not *.test.sh).
#
#   gnu_free_run <suite> [VAR=value ...]
#
# Runs tests/<suite>.test.sh with a `date` and a `sed` that refuse the GNU flags and with sha256sum hidden
# (make_bsd_stubs in tests/portable-helpers.sh), the BSD-style check issue #365 added and issue #408 moved out
# of tests/gnu-free.test.sh's serial loop. Any VAR=value is set for that run. Prints "all cases passed" and
# returns 0 when the suite does; otherwise prints one FAIL line and returns 1.
repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=tests/portable-helpers.sh
source "$repo/tests/portable-helpers.sh"

gnu_free_run() {
    local name=$1 stubs rc=0 out
    shift
    stubs=$(mktemp -d)
    make_bsd_stubs "$stubs"
    out=$(cd "$repo" && env "$@" PATH="$(bsd_path "$stubs")" "$(command -v bash)" "tests/$name.test.sh" 2>&1) || rc=$?
    rm -rf "$stubs"
    if ((rc != 0)); then
        printf 'FAIL tests/%s.test.sh exited %s under BSD-style tools: %s\n' "$name" "$rc" \
            "$(printf '%s\n' "$out" | grep -m1 -E 'FAIL|illegal|not found' || printf '%s\n' "$out" | tail -n 1)"
        return 1
    fi
    echo "all cases passed"
}
```

(`env` with no `VAR=value` before `PATH=…` is fine.) Each wrapper, for example `tests/gnu-free-inflight.test.sh`:

```bash
#!/usr/bin/env bash
# tests/inflight.test.sh under BSD-style tools (a date and a sed that refuse the GNU flags, no sha256sum): issue #365's
# check, one file per suite so tests/run.sh schedules and shards it (issue #408). See tests/gnu-free-run.sh.
set -euo pipefail
# shellcheck source=tests/gnu-free-run.sh
source "$(dirname "${BASH_SOURCE[0]}")/gnu-free-run.sh"
gnu_free_run inflight
```

`gnu-free-intake-lease`, `gnu-free-qc-verdict` and `gnu-free-dossier-check` are the same with their suite name. `gnu-free-release.test.sh` ends `gnu_free_run release CODEO_RELEASE_TEST_NESTED=1`, with a comment that the nested self-run (`release_tests_survive_a_release`, about a minute) is skipped because `tests/release.test.sh` runs it once, on the real tools, and repeating it under stubs adds nothing the plain pass does not cover.

- [ ] **Step 4: Proof of done.** `bash tests/run.sh gnu-free` ends `all cases passed` (six files: the scan and five wrappers) and takes about 3 minutes of one machine instead of 10 in one slot. To prove a wrapper can fail: temporarily put `date -d '1 day ago' >/dev/null` at the top of `tests/inflight.test.sh`, run `bash tests/gnu-free-inflight.test.sh` and see `FAIL tests/inflight.test.sh exited 1 under BSD-style tools`, then remove the line (do not commit it).

### Task 5: `ci.yml` runs six shards behind `tests` (test first)

**Files:** `tests/ci-workflow.test.sh`, `.github/workflows/ci.yml`.

- [ ] **Step 1: Write the failing test.** `tests/ci-workflow.test.sh` reads the workflow as text (no YAML parser is a requirement of this repository) and checks, each case a function listed in a final `cases=( … )` array in the style of `tests/gnu-free.test.sh`: (1) a job `tests:` exists, `needs: [containers, shard]`, has `if: always()` and no `continue-on-error`; (2) that job reads both `needs.containers.result` and `needs.shard.result` and requires `success`; (3) a job `containers:` runs `bash scripts/containers.sh --check`; (4) a job `shard:` has `fail-fast: false`, a matrix `shard: [1, 2, …, N]` and a run line `bash tests/run.sh --shard ${{ matrix.shard }}/N` with the same N, and N is 6; (5) every shard number is listed once; (6) `.github/rulesets/main-checks.json` still requires the context `tests`.

```bash
job_block() { awk -v job="$1" '$0 == "  " job ":" { on = 1; next } on && /^  [A-Za-z_-]+:/ { exit } on { print }' "$ci"; }
```

- [ ] **Step 2: Run it and see it fail.** `bash tests/run.sh ci-workflow` ends `failed: ci-workflow.test.sh` with `FAIL …: ci.yml has no job named containers` (and the other cases) against today's single `tests` job.

- [ ] **Step 3: Implement** `.github/workflows/ci.yml`, keeping its header, `permissions` and `concurrency` as they are:

```yaml
jobs:
  # The rendered container files match the templates.
  containers:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
      - name: Check the rendered container files against the templates
        run: bash scripts/containers.sh --check

  # The suite, split into six shards by tests/run.sh: every tests/*.test.sh runs in exactly one.
  shard:
    name: shard ${{ matrix.shard }}/6
    runs-on: ubuntu-latest
    strategy:
      fail-fast: false
      matrix:
        shard: [1, 2, 3, 4, 5, 6]
    steps:
      - uses: actions/checkout@v7
      - name: Run test shard ${{ matrix.shard }} of 6
        run: bash tests/run.sh --shard ${{ matrix.shard }}/6

  # The required check `tests`: the suite `.codeo/config.json` names for every path. It passes only when the
  # container check and every shard succeeded; a failed, cancelled or skipped job fails it.
  tests:
    if: always()
    needs: [containers, shard]
    runs-on: ubuntu-latest
    steps:
      - name: Require the container check and every shard to have succeeded
        env:
          CONTAINERS: ${{ needs.containers.result }}
          SHARDS: ${{ needs.shard.result }}
        run: |
          echo "containers: $CONTAINERS, shards: $SHARDS"
          [[ "$CONTAINERS" == success && "$SHARDS" == success ]]
```

- [ ] **Step 4: Proof of done.** `bash tests/run.sh ci-workflow` ends `all cases passed`, and `bash tests/run.sh rulesets` still ends `all cases passed` (it needs a `tests:` job, no `qc-verdict` in `ci.yml`).

### Task 6: Documentation and changelog

**Files:** `CONTRIBUTING.md`, `changelog.d/408.md`.

- [ ] **Step 1:** In `CONTRIBUTING.md`'s Tests section, after the `bash tests/run.sh [pattern]` block, document: `bash tests/run.sh --shard <k>/<N> [pattern]` runs the k-th of N balanced shards (CI uses six); `--list` prints what would run, in dispatch order, without running it; files are dispatched largest-first by weight, the seconds in `tests/weights.tsv` or else size/1000, a stale or missing entry is harmless, and a slow new test belongs in the table; and one sentence that `tests/gnu-free-<suite>.test.sh` are the BSD-stub runs of the five suites `tests/gnu-free.test.sh` names, one file each.
- [ ] **Step 2:** `changelog.d/408.md`:

```
Config schema: unchanged
Shared state: unchanged
Safe to bump mid-workflow: yes

- `tests/run.sh` dispatches test files largest-first by the seconds in the new `tests/weights.tsv` (size is the fallback), takes `--shard <k>/<N>` to run one balanced shard and `--list` to print what it would run; CI runs six shards in parallel behind the same required check `tests`, and `tests/gnu-free.test.sh`'s BSD-stub pass is five scheduled files, `tests/gnu-free-<suite>.test.sh`.
```

- [ ] **Step 3: Proof of done.** `bash tests/run.sh changelog` ends `all cases passed`, and `grep -c -e '--shard' -e 'weights.tsv' CONTRIBUTING.md` prints a number of 2 or more.

### Task 7: Static checks

- [ ] **Step 1:** `shellcheck tests/run.sh tests/run.test.sh tests/gnu-free.test.sh tests/gnu-free-run.sh tests/gnu-free-*.test.sh tests/ci-workflow.test.sh` prints nothing (the `tools` list in `.codeo/config.json` names `shellcheck`).
- [ ] **Step 2:** `bash tests/run.sh pipefail-safe` and `bash tests/run.sh system-path` end `all cases passed`: the new files hold to the test conventions.

### Task 8: The whole suite, and the shard timing

- [ ] **Step 1:** `bash tests/run.sh` (the `shell` suite's `test`) ends `all cases passed`. Note its wall time: before this change it took 11m 18s on 8 cores.
- [ ] **Step 2:** For each `k` in 1 to 6, `bash tests/run.sh --shard $k/6` ends `all cases passed`. Record each shard's wall time in the implement dossier; with 4 vCPU runners the expectation is the longest shard near the floor of the slowest file (`codeo-command`, about 377 s until #409).
- [ ] **Step 3:** Under load, as `CONTRIBUTING.md` asks of a change to timing: `taskset -c 0-3 env CODEO_TEST_JOBS=8 bash tests/run.sh --shard 1/6` ends `all cases passed`.
- [ ] **Step 4 (for `/codeo:qc`):** the first CI run on the pull request shows the check `tests` green with `containers` and six `shard` jobs, and its duration under 8 minutes; a deliberately failing shard (not committed) turns `tests` red.
