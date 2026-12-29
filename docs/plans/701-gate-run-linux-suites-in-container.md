# Plan #701 — Run the Linux Suites in the Container Runner and Sync the Default-Branch Ruleset

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** No suite in this repository runs as the gatekeeper's OS user, and `default-branch.json` matches live ruleset `25344511`.

**Architecture:** Two configuration edits, each pinned by a test, plus the sentences in `docs/gate.md` and `CONTRIBUTING.md` they make wrong. No plugin code changes: the `gate.sh` fix this depends on is its own issue.

**Tech Stack:** bash, jq, Docker, GitHub rulesets.

**Spec:** https://github.com/kbajpai/codeo/issues/701 and the answers in `.codeo/701/plan.md` (moved to `.codeo/done/701/` at close).

## Global Constraints

- **Do not start Task 2 until Task 1 passes.** The gatekeeper runs its installed codeo, so the config must not reach `main` before that codeo builds a self-contained checkout for local container suites.
- The `mac` suite, `gate.macMode`, `gate.linuxHost` / `gate.linuxMode` and pool scheduling do not change.
- `default-branch.json` gains only `require_extra_approval_for_unattributed_changes: true` and `allowed_merge_methods: ["merge", "squash", "rebase"]`. No `required_signatures`: it lives in ruleset `30644173`. This replaces the issue's wording on that point (plan.md Q2).
- No `tools/rulesets.sh apply`: the file follows the live ruleset, not the other way round.
- `templates/rulesets/default-branch.json` does not change.
- `CONTRIBUTING.md` changes only in the two paragraphs Task 6 names. `docs/release-checklist.md` does not change.

## Review Focus

1. Gatekeeper still on a codeo without the fix: every local container suite fails. Task 1 pins it.
2. A suite that needs the network: it passes on the host and fails under `--network=none`. Task 5 pins it.
3. aarch64 (`spark.lan`) and x86_64 (`linux`, `ubuntu.lan`) images differ. Task 5 is run on one of each.
4. A gatekeeper user whose UID is not 1000 cannot write the checkout. All three hosts are 1000 (Q3); no test.
5. A later edit puts `"runner": "host"` back, or omits `runner` (which means `host`). Task 2's test pins both.

---

### Task 1: Confirm the gate fix is released and pinned

**Files:** none changed here (merging `main` may bring in a new pin).

Prerequisite outside this plan: the follow-up in `plan.md` `## Notes` ("give local container suites a self-contained git checkout") is filed, merged and released, and `main` pins that release.

- [ ] **Step 1:** `git fetch origin && git merge origin/main`
- [ ] **Step 2: Prove the pinned release has the fix.** Run `bash -c 'git show "$(jq -r .plugin.sha .codeo/config.json):scripts/gate.sh" | grep -c "git worktree add -q --detach \"\$suite_wt\""'`
  Expected: `0` (exit 1). Then read `gate_run_container_suite` at that SHA and confirm it builds its own repository with `origin/main` set. A `1` means stop: the fix is not released.
- [ ] **Step 3: On each host that runs `codeo gate`.**
  Runs on: the engineer's host
  `claude plugin list`
  Expected: `codeo` at the version of that release or newer.

### Task 2: Move the three Linux suites to the container runner

**Files:**
- Create: `tests/repo-config.test.sh`, `changelog.d/701.md`
- Modify: `.codeo/config.json` (`suites`)

- [ ] **Step 1: Write the failing test.** `tests/repo-config.test.sh`, in the style of the other test files (header comment, `set -euo pipefail`, `source git-env.sh`, one `FAIL <case>: <detail>` line per problem, `all cases passed`), asserting on `$plugin_root/.codeo/config.json`:

```bash
# case no_suite_runs_on_the_host (an absent runner means host)
jq -e 'all(.suites[]; (.runner // "host") != "host")' "$cfg"
# case linux_suites_run_in_containers
jq -e '[.suites[] | select(.name == "containers" or .name == "shellcheck" or .name == "tests") | .runner]
       == ["container", "container", "container"]' "$cfg"
# case shellcheck_has_no_host_preflight
jq -e '.suites[] | select(.name == "shellcheck") | has("preflight") | not' "$cfg"
```

- [ ] **Step 2:** `bash tests/run.sh repo-config` — expected: exit 1 with all three cases failing.
- [ ] **Step 3:** In `.codeo/config.json` set `"runner": "container"` on `containers`, `shellcheck` and `tests`, and delete `shellcheck`'s `preflight` line. Leave `mac` as it is.
- [ ] **Step 4:** Add `changelog.d/701.md`, one line: this repository's Linux suites now run in the container runner, and its `default-branch.json` matches the live ruleset (#701).
- [ ] **Step 5: Proof of done.** `bash tests/run.sh` — exit 0.
- [ ] **Step 6:** Commit the three files.

### Task 3: Sync `default-branch.json` with ruleset `25344511`

**Files:**
- Modify: `.github/rulesets/default-branch.json` (`pull_request` parameters), `tests/rulesets.test.sh` (`rulesets_files_enforce_hardening_defaults`)

- [ ] **Step 1: Extend the failing test.** Add to the first `jq -e` of that function:

```
and .[0].require_extra_approval_for_unattributed_changes == true
and .[0].allowed_merge_methods == ["merge", "squash", "rebase"]
```

- [ ] **Step 2:** `bash tests/run.sh rulesets` — expected: FAIL `default-branch.json does not enable PR hardening defaults`.
- [ ] **Step 3:** Add the two parameters after `required_review_thread_resolution`.
- [ ] **Step 4: Proof of done.** `bash tests/run.sh` — exit 0. `bash tools/rulesets.sh check` — exit 0, no output.
- [ ] **Step 5:** Commit both files.

### Task 4: Correct `docs/gate.md`

**Files:**
- Modify: `docs/gate.md` (the `suites[].preflight` bullet in the prerequisites list; the exit code 4 row)

Both say `kbajpai/codeo` checks `shellcheck` through a host preflight.

- [ ] **Step 1:** Prerequisites bullet: keep "any host suite's declared `suites[].preflight` prerequisite", with `bash tools/shellcheck.sh --check-host` only as an example of one, saying a failure exits 4 without touching the PR. Remove "in `kbajpai/codeo`". Add that `kbajpai/codeo` runs its Linux suites in the container runner, so its gatekeeper needs `docker` and no host `shellcheck`.
- [ ] **Step 2:** Exit code 4 row: delete "(in codeo's own repository, `shellcheck` missing or other than the pin)".
- [ ] **Step 3: Proof of done.** `grep -rn "in codeo's own repository, .shellcheck\|--check-host. in .kbajpai/codeo" docs/gate.md` — no match (exit 1). `bash tests/run.sh` — exit 0.
- [ ] **Step 4:** Commit.

`docs/configuration.md` and `docs/troubleshooting.md` use the shellcheck command as a generic preflight example and stay true.

### Task 5: Prove the suites pass in the gate's container, then doctor

**Files:** none. Push the branch first. Run Steps 1-6 once on `spark.lan` and once on `linux`.

`codeo gate run --dry-run` on this pull request cannot prove this: the gate reads `suites` from `main`, where they are still `host`. These commands use the gate's own container flags instead.

- [ ] **Step 1:** Runs on: the engineer's host
  `git clone --branch chore/701-chore-gate-run-linux-suites https://github.com/kbajpai/codeo.git /tmp/codeo-701-proof`
- [ ] **Step 2:** Runs on: the engineer's host
  `docker build -t codeo-701-proof /tmp/codeo-701-proof/.devcontainer`
- [ ] **Step 3:** Runs on: the engineer's host
  `docker run --rm --init --network=none --cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512 --memory=4g -v /tmp/codeo-701-proof:/workspaces/codeo -w /workspaces/codeo codeo-701-proof bash scripts/containers.sh --check`
  Expected: exit 0.
- [ ] **Step 4:** Runs on: the engineer's host
  `docker run --rm --init --network=none --cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512 --memory=4g -v /tmp/codeo-701-proof:/workspaces/codeo -w /workspaces/codeo codeo-701-proof bash tools/shellcheck.sh`
  Expected: exit 0.
- [ ] **Step 5:** Runs on: the engineer's host
  `docker run --rm --init --network=none --cap-drop=ALL --security-opt=no-new-privileges --pids-limit=512 --memory=4g -v /tmp/codeo-701-proof:/workspaces/codeo -w /workspaces/codeo codeo-701-proof bash tests/run.sh`
  Expected: exit 0.
- [ ] **Step 6:** In Claude Code opened in `/tmp/codeo-701-proof`, run `/codeo:doctor --run-probes`.
  Runs on: the engineer's host
  Expected: `gate` ✅ with no `gate.appId` + `runner "host"` warning, and `commit-signing` ✅.
- [ ] **Step 7:** Runs on: the engineer's host
  `docker image rm codeo-701-proof` then `rm -rf /tmp/codeo-701-proof`

### Task 6: Correct `CONTRIBUTING.md`

**Files:**
- Modify: `CONTRIBUTING.md` (the paragraph beginning "The version is pinned to 0.11.0"; the paragraph under `## The local merge queue here`)

The second paragraph says the doctor `gate` row fails without the pinned `shellcheck`, omits
`docker` and `openssl`, and says `default branch` requires 0 approvals. `scripts/doctor.sh` and
`.github/rulesets/default-branch.json` say otherwise.

- [ ] **Step 1: Gate row sentence.** Under `## The local merge queue here`, replace the sentence
  that begins "The row fails when any of" with exactly:

  > The row fails when any of `flock`, `setsid`, `git`, `gh` or `jq` is not on `PATH`; `openssl`, because `gate.appId` is set; `docker`, because the Linux suites run in the container runner, unless that checkout's `gate.linuxMode` is `required`; or `tar` when `macMode` is not `off`; or when `setsid` has no `--wait`. It does not look for `shellcheck`: the `shellcheck` suite runs inside the container.

- [ ] **Step 2: Approvals clause.** In the same paragraph, replace "`default branch` requires 0
  approvals and no code-owner review" with "`default branch` requires 1 approval and code-owner
  review, which the admin role bypasses in `pull_request` mode".
- [ ] **Step 3: Pin paragraph.** After the sentence ending "otherwise it prints a skip note and
  passes." add exactly:

  > The local gate's `shellcheck` suite runs `bash tools/shellcheck.sh` inside the dev container image with the `shellcheck` that image installs from the Ubuntu archive; the image's base is pinned by digest, and nothing in the gate compares that version with the pin.

- [ ] **Step 4: Proof of done.**
  `grep -c "or .shellcheck. is not on .PATH.\|is not the pinned version\|requires 0 approvals" CONTRIBUTING.md` — prints `0` (exit 1).
  `grep -o "It does not look for .shellcheck.\|requires 1 approval and code-owner review\|nothing in the gate compares that version" CONTRIBUTING.md | wc -l` — prints `3`.
  `bash tests/run.sh` — exit 0.
- [ ] **Step 5:** Commit `CONTRIBUTING.md`.

**After merge (not a task):** `codeo gate run <next PR#> --dry-run` shows the three suites passing in containers.
