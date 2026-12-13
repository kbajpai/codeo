# Run `qc-verdict` from the base branch: allow `pull_request_target`, fetch the event's SHA, drop the head-run job — Implementation Plan (#364)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every pull request gets its required `qc-verdict` check from `.github/workflows/qc-verdict.yml`, run from the base branch under `pull_request_target`, and from nothing else. A pull request that edits `scripts/qc-verdict.sh` then cannot grade itself. The workflow starts (an Actions policy allows the event), fetches the event's head SHA instead of `refs/pull/<N>/head`, re-runs when a pull request is edited, and the head-run `qc-verdict` job is gone from `ci.yml`.

**Architecture:** The `startup_failure` has one cause, found on the run page of a failed run (run 49049645101): *"GitHub restricts `pull_request_target` on public repositories by default. To allow the event trigger, configure an Actions policy."* This repository is public and has no policy (`gh api repos/kbajpai/codeo/actions/policies` returns `total_count: 0`), so every `pull_request_target` run since #282 was refused before a job existed. The workflow file is valid (#293's `push` probe ran it). No edit to it fixes the failure; a repository-level Actions policy does. The policy is a checked-in request body scoped to this one workflow file and allowing this one event, so every other workflow stays under GitHub's default block.

```mermaid
flowchart TD
    PR[pull request opened, pushed, reopened or edited] --> EV{pull_request_target allowed for qc-verdict.yml?}
    EV -->|no policy: today| SF[startup_failure, no job, no check]
    EV -->|policy: this plan| RUN[runs main's copy of qc-verdict.yml]
    RUN --> CO[checkout of the base branch, fetch-depth 0]
    CO --> FE[fetch the head by its SHA, read as data only]
    FE --> SC[main's scripts/qc-verdict.sh origin/base head-sha]
    SC --> CK[required check qc-verdict, from GitHub Actions]
    CI[ci.yml head-run qc-verdict job] -.->|removed by this plan| X[no second source for the check]
```

The cutover is staged inside one pull request (Q2): the policy first, the workflow edits proved on a throwaway `push` probe, and the `ci.yml` job last, only after the probe is green.

**Tech Stack:** GitHub Actions workflow YAML, the Actions policies REST API (`gh api`), Bash and `jq` in the repository's shell suite (`tests/rulesets.test.sh`, which already pins `qc-verdict.yml`).

**Spec:** none — a bug fix; the reasoning is in this document and in `.codeo/364/plan.md` (Q1-Q3).

**Decisions.**

- **Fix the cause, not the file (Q1, the engineer's choice: option A).** The policy is `.github/actions-policies/qc-verdict.json` plus one `gh api` command. Rejected: only a browser step (nothing checked in, a fork or a new clone cannot see what was set); a full `check`/`apply` tool like `tools/rulesets.sh` (three more tasks for one policy).
- **Scope the policy to the workflow.** `conditions.workflow_path.include` is `.github/workflows/qc-verdict.yml` and nothing else, and the one allowed event is `pull_request_target`. Rejected: allowing the event repository-wide, which would let any future workflow use the privileged event without a decision.
- **Fetch the event's SHA.** The step fetches `github.event.pull_request.head.sha` (through `HEAD_SHA` in the step's env), the commit the event describes, instead of `refs/pull/<N>/head`, which moves if the pull request is pushed again between the event and the fetch. The verdict step already judges that SHA, so both steps now name the same commit.
- **`edited` joins the trigger.** Changing a pull request's base branch fires only `edited`, and the verdict is read against `origin/<base>`. The job runs in full on every `edited` event, title and body edits included; no `if:` skips it, because a skipped job reports as passing and would replace a failing verdict on the same commit.
- **One pull request (Q2, the engineer's choice).** Proof order inside it: policy → a re-run of the failed #394 run starts a job → a `push` probe proves the SHA fetch → the `ci.yml` job is removed → this pull request's own `qc-verdict` check comes only from `main`'s copy of the workflow, which is the live proof the second criterion asks for. The risk that stays: the edited `qc-verdict.yml` first runs under `pull_request_target` after it merges (see Global Constraints for the recovery).
- **Rejected for the probe:** a `pull_request` probe (needs a pull request, which does not exist until `/codeo:close`) and a probe that fetches the branch's own `GITHUB_SHA` (already in the clone, so it proves nothing). The probe fetches the head SHA of a merged pull request (#394), a commit reachable only through `refs/pull/394/head`, which is the production case.
- **Out of scope:** a `/codeo:doctor` row for the policy (Q3: its own follow-up issue, to be filed with `/codeo:issue` in the home checkout, because this checkout's role check refuses that skill; this plan names no number for it); `scripts/qc-verdict.sh` (the issue says so); running `tests` under `pull_request_target`.

## Global Constraints

- **Invariants:** none configured for this project (`.invariants` is absent), so there is no document to check against.
- **Never run the head's code.** `qc-verdict.yml` keeps `permissions: contents: read`, checks out the base (no `ref:`, no `head_ref`), `persist-credentials: false`, passes every `${{ }}` value through `env`, and reads the fetched head only through git. The existing cases `qc_workflow_never_checks_out_the_head`, `qc_workflow_passes_untrusted_values_through_env` and `qc_workflow_job_is_named_qc_verdict` stay as they are and must keep passing.
- **The job keeps its name.** The required check is `qc-verdict` from GitHub Actions (integration 15368): workflow `qc-verdict`, job `qc-verdict`, one job. `.github/rulesets/main-checks.json` and `/codeo:doctor`'s `ruleset` row do not change.
- **Order of the work.** Policy, then the workflow edits and their probe, then the `ci.yml` removal. `main-checks` has no bypass actor and requires `qc-verdict`, so the `ci.yml` job goes only once the base branch's workflow is shown to start.
- **Recovery, stated up front.** The edited `qc-verdict.yml` runs under `pull_request_target` only after it is merged. If that copy turned out broken after the `ci.yml` job is gone, no pull request could pass `qc-verdict`, the fixing one included. The way out: the owner sets `main-checks` to `disabled` in Settings → Rules, merges the fix, and sets it back to `active`. The probe (Task 3) is what makes this unlikely.
- **The policy needs admin rights.** The token in this container has `admin` on the repository (`gh api repos/kbajpai/codeo --jq .permissions`). Whether a repository under a personal account may create a policy through the API is not stated in GitHub's documentation; Task 2 finds out, and has a fallback.
- **Environment.** No shared environment is configured, so no task needs a lease. There is no wiki module: no wiki page changes.
- **Documentation moved by the change** (Task 5): `docs/handoff.md` (the "`qc-verdict` from the base branch" bullet, which says the head-run job stays, and a diagram of the flow), `docs/troubleshooting.md` (a new entry for the `startup_failure`), `docs/release-checklist.md` (the policy beside the rulesets), `docs/setting-up.md` (one sentence in the ruleset paragraph), and `changelog.d/364.md`. `grep -rn "head-run" docs` finds only `docs/handoff.md:628`; `docs/setting-up.md` has no mention of the job.
- **Proof of done** is a command of the `shell` suite or a named check. The suite has no single-test filter: `bash tests/run.sh rulesets` runs the file `tests/rulesets.test.sh` and `bash tests/run.sh` runs all of it. A task with a live step names the `gh` command and the output it must give.

## Review Focus

- That no step lets the pull request's code run: the head is fetched and handed to `qc-verdict.sh` as a SHA argument only.
- That the policy allows one event for one file, and that its file and `tests/rulesets.test.sh` say the same.
- That the `ci.yml` job is removed only in the task after the probe, and that `tests` is untouched.

## File Structure

| Path | Change |
|---|---|
| `.github/actions-policies/qc-verdict.json` | new: the policy body (Task 1) |
| `.github/workflows/qc-verdict.yml` | `edited` trigger, fetch by `HEAD_SHA`, comment (Task 3) |
| `.github/workflows/qc-verdict-probe.yml` | temporary, created and deleted inside Task 3; not in the final diff |
| `.github/workflows/ci.yml` | the `qc-verdict` job removed (Task 4) |
| `tests/rulesets.test.sh` | one case changed, one added per task 1, 3, 4 |
| `docs/handoff.md`, `docs/troubleshooting.md`, `docs/release-checklist.md`, `docs/setting-up.md` | Task 5 |
| `changelog.d/364.md` | the changelog fragment (Task 5) |

---

### Task 1: The policy file and its test (failing test first)

Runs in this checkout. Files: `tests/rulesets.test.sh`, `.github/actions-policies/qc-verdict.json`.

**Interfaces:** the body of `POST /repos/{owner}/{repo}/actions/policies`: `name`, `enforcement`, `conditions.workflow_path.include`, and one `restrict_action_events` rule.

- [ ] **Step 1: Write the failing case** in `tests/rulesets.test.sh`, after `qc_workflow_job_is_named_qc_verdict`, and add its name to the `for c in …` list:

  ```bash
  actions_policy_file_allows_only_pull_request_target_for_the_qc_workflow() {
      local f="$plugin_root/.github/actions-policies/qc-verdict.json"
      [[ -f "$f" ]] || fail "$f is missing"
      jq -e '.enforcement == "active" and (.name | length > 0)
          and .conditions.workflow_path.include == [".github/workflows/qc-verdict.yml"]
          and (.conditions.workflow_path | has("exclude") | not)
          and (.rules | length) == 1 and .rules[0].type == "restrict_action_events"
          and .rules[0].parameters.allowed_events == ["pull_request_target"]' "$f" >/dev/null \
          || fail "the policy is not active, scoped to qc-verdict.yml and allowing only pull_request_target"
  }
  ```
- [ ] **Step 2: Run, expect failure.** `bash tests/run.sh rulesets` — expected: FAIL naming `.github/actions-policies/qc-verdict.json is missing`, nothing else.
- [ ] **Step 3: Create** `.github/actions-policies/qc-verdict.json`:

  ```json
  {
    "name": "Allow pull_request_target for qc-verdict",
    "enforcement": "active",
    "conditions": {
      "workflow_path": {
        "include": [".github/workflows/qc-verdict.yml"]
      }
    },
    "rules": [
      {
        "type": "restrict_action_events",
        "parameters": {
          "allowed_events": ["pull_request_target"]
        }
      }
    ]
  }
  ```
- [ ] **Step 4: Run, expect pass.** `bash tests/run.sh rulesets`.
- [ ] **Step 5: Commit** `fix: add the Actions policy that lets qc-verdict.yml start under pull_request_target (#364)`.

**Proof of done:** `bash tests/run.sh rulesets` exits 0 and ends `all cases passed`; `shellcheck tests/rulesets.test.sh` prints nothing and exits 0.

---

### Task 2: Create the policy and show the failed run now starts

Runs in this session's shell. It is a live change to the repository's Actions settings, so show the engineer the body (Task 1's file) and wait for a yes before step 1. No environment lease.

- [ ] **Step 1: Create the policy.**

  ```
  gh api --method POST repos/kbajpai/codeo/actions/policies --input .github/actions-policies/qc-verdict.json
  ```

  Expected: HTTP 201 and a JSON body with `"enforcement":"active"`.
  **If `gh` refuses** (a 403, a 404 or a 422 that says the endpoint is unavailable for this account): stop and say so. Runs on: the engineer's host. The fallback is by hand in the browser, because the checked-in file stays the record of what is set: Settings → Actions → Policies → new policy, name `Allow pull_request_target for qc-verdict`, enforcement Active, target workflow `.github/workflows/qc-verdict.yml`, protection Restrict events, allow `pull_request_target` only. Note in `.codeo/364/implement.md` which way it was done. A 422 that names a field (for example `allowed_events` needing other events) is fixed in the file and in Task 1's test first, then retried.
- [ ] **Step 2: Re-run the failed run** that the issue cites, a `pull_request_target` run of #394 (`qc-verdict` workflow, run 49049645101):

  ```
  gh run rerun 49049645101
  ```

  Wait for it to finish (`gh run watch 49049645101 --exit-status`; a red conclusion of the verdict step is not a failure of this task, a missing job is).
- [ ] **Step 3: Commit** nothing; this task changes no file.

**Proof of done:** `gh api repos/kbajpai/codeo/actions/policies --jq .total_count` prints `1`, and `gh run view 49049645101 --json jobs --jq ".jobs | length"` prints `1` (before the policy it was `0`: no job existed).

---

### Task 3: `qc-verdict.yml` fetches the event's SHA and re-runs on `edited` (failing tests first), proved by a probe

Runs in this checkout, then one live step. Files: `tests/rulesets.test.sh`, `.github/workflows/qc-verdict.yml`, `.github/workflows/qc-verdict-probe.yml` (temporary).

**Interfaces:** the `Fetch the pull request head as data` step takes `HEAD_SHA` and `GH_TOKEN` from `env`; the next step reads `BASE_REF` and `HEAD_SHA` as before.

- [ ] **Step 1: Change two cases and add nothing else** in `tests/rulesets.test.sh`:
  - in `qc_workflow_triggers_on_pull_request_target` the types line becomes
    `grep -Eq 'types: \[opened, synchronize, reopened, edited\]' "$qc_wf" || fail "trigger types are not opened, synchronize, reopened, edited"`;
  - in `qc_workflow_fetch_step_gets_its_token_through_env` the line that expects `refs/pull/${PR_NUMBER}/head` is replaced by

    ```bash
    grep -q 'fetch --no-tags origin "\$HEAD_SHA"' "$qc_wf" || fail "head fetch by SHA missing"
    ! grep -q 'refs/pull' "$qc_wf" || fail "workflow fetches a pull ref"
    ! grep -q 'PR_NUMBER' "$qc_wf" || fail "workflow still reads the pull request number"
    [[ $(grep -c 'HEAD_SHA: \${{ github.event.pull_request.head.sha }}' "$qc_wf") -eq 2 ]] || fail "HEAD_SHA is not bound in both steps"
    ```
- [ ] **Step 2: Run, expect failure.** `bash tests/run.sh rulesets` — expected: FAIL on `trigger types are not opened, synchronize, reopened, edited` first (the loop stops at the first failing case; the fetch case fails next after step 3's first edit).
- [ ] **Step 3: Edit** `.github/workflows/qc-verdict.yml`: `types: [opened, synchronize, reopened, edited]`, and the fetch step becomes

  ```yaml
        - name: Fetch the pull request head as data
          env:
            HEAD_SHA: ${{ github.event.pull_request.head.sha }}
            GH_TOKEN: ${{ github.token }}
          run: >
            git -c "http.https://github.com/.extraheader=AUTHORIZATION: basic $(printf 'x-access-token:%s' "$GH_TOKEN" | base64 -w0)"
            fetch --no-tags origin "$HEAD_SHA"
  ```

  The header comment gains one sentence: the head is fetched by the SHA the event names, so a later push cannot change which commit is read, and an `edited` event re-runs the check when the base branch changes.
- [ ] **Step 4: Run, expect pass.** `bash tests/run.sh rulesets`.
- [ ] **Step 5: Probe the fetch.** Create `.github/workflows/qc-verdict-probe.yml` (a different workflow and job name, so it can never report the required check):

  ```yaml
  name: qc-verdict-probe

  on:
    push:
      branches: ["fix/364-**"]

  permissions:
    contents: read

  jobs:
    probe:
      runs-on: ubuntu-latest
      steps:
        - uses: actions/checkout@v7
          with:
            fetch-depth: 0
            persist-credentials: false
        - name: Fetch the pull request head as data
          env:
            GH_TOKEN: ${{ github.token }}
          run: |
            HEAD_SHA=$(git ls-remote origin refs/pull/394/head | cut -f1)
            git -c "http.https://github.com/.extraheader=AUTHORIZATION: basic $(printf 'x-access-token:%s' "$GH_TOKEN" | base64 -w0)" \
              fetch --no-tags origin "$HEAD_SHA"
            git cat-file -e "$HEAD_SHA^{commit}"
  ```

  Commit it with the workflow edit, push the branch, and wait: `gh run list --workflow qc-verdict-probe.yml --branch fix/364-fix-github-workflows-qc-verdict -L 1 --json databaseId --jq ".[0].databaseId"` gives the run id, `gh run watch <id> --exit-status` waits for it. The commit #394's head is reachable only through `refs/pull/394/head`, so a green run shows that a fetch by SHA with the token header gets such a commit. **If the fetch is refused**, fix the step (for example fetching `refs/pull/<N>/head` and then checking that it equals `$HEAD_SHA`), update the case in Step 1 to match, and say so in `implement.md`; the acceptance criterion's words are the event's head SHA, which the check still names.
- [ ] **Step 6: Delete the probe** (`git rm .github/workflows/qc-verdict-probe.yml`) and commit `fix: fetch the event's head SHA in qc-verdict.yml and re-run it when a pull request is edited (#364)`.

**Proof of done:** `bash tests/run.sh rulesets` exits 0; `gh run view <probe run id> --json conclusion --jq .conclusion` printed `success` before step 6; `ls .github/workflows` lists `ci.yml` and `qc-verdict.yml` only.

---

### Task 4: Remove the head-run `qc-verdict` job from `ci.yml` (failing test first)

Runs in this checkout. Files: `tests/rulesets.test.sh`, `.github/workflows/ci.yml`. Starts only when Tasks 2 and 3's proofs are in `implement.md`.

- [ ] **Step 1: Write the failing case** in `tests/rulesets.test.sh`, after the case of Task 1, and add its name to the `for c in …` list:

  ```bash
  ci_workflow_has_no_head_run_qc_verdict_job() {
      local ci="$plugin_root/.github/workflows/ci.yml"
      [[ -f "$ci" ]] || fail "$ci is missing"
      ! grep -q 'qc-verdict' "$ci" || fail "ci.yml still mentions qc-verdict"
      grep -q '^  tests:$' "$ci" || fail "ci.yml lost its tests job"
  }
  ```
- [ ] **Step 2: Run, expect failure.** `bash tests/run.sh rulesets` — expected: FAIL `ci.yml still mentions qc-verdict`.
- [ ] **Step 3: Edit** `.github/workflows/ci.yml`: delete the `qc-verdict` job and the comment above it (lines 27-40); the `tests` job, the triggers and the concurrency block stay untouched.
- [ ] **Step 4: Run, expect pass.** `bash tests/run.sh rulesets`.
- [ ] **Step 5: Commit** `fix: remove the head-run qc-verdict job from ci.yml so a pull request cannot grade itself (#364)`.

**Proof of done:** `bash tests/run.sh rulesets` exits 0; `grep -c qc-verdict .github/workflows/ci.yml` prints `0`.

---

### Task 5: Documentation and the changelog fragment

Runs in this checkout. Files: `docs/handoff.md`, `docs/troubleshooting.md`, `docs/release-checklist.md`, `docs/setting-up.md`, `changelog.d/364.md`.

- [ ] **Step 1: `docs/handoff.md`, the "`qc-verdict` from the base branch" bullet (line 626).** Say what the system does now: the workflow runs on `pull_request_target` (opened, synchronize, reopened, edited) from the base branch's copy; it fetches the head by the event's SHA and reads it as data; nothing in the pull request runs; no job named `qc-verdict` exists in `ci.yml`; on a public repository GitHub runs `pull_request_target` only when an Actions policy allows it (`.github/actions-policies/qc-verdict.json`), see Troubleshooting. Delete the sentences about the head-run job staying. Add the flow as a Mermaid `flowchart TD` under the bullet (the diagram of this plan's Architecture, without the removed-job edge).
- [ ] **Step 2: `docs/troubleshooting.md`, "During a workflow".** A new entry, `**A \`qc-verdict\` run that ends \`startup_failure\`.**`, saying: this applies to a public repository whose `qc-verdict` workflow runs on `pull_request_target`; the run has no job and no log, and the reason is only the annotation on the run's page ("GitHub restricts `pull_request_target` on public repositories by default…"); `gh api repos/<owner>/<name>/actions/policies` listing none confirms it; the fix is the policy, created with `gh api --method POST repos/<owner>/<name>/actions/policies --input .github/actions-policies/qc-verdict.json`, or in Settings → Actions → Policies; a pull request cannot pass `qc-verdict` until a run starts. Put a code block with the annotation text and the two commands.
- [ ] **Step 3: `docs/release-checklist.md`, step 4's list** (after the four rulesets): one bullet naming the policy, its file, the command from Task 2 and that `tools/rulesets.sh check` does not read it. `docs/setting-up.md`, the paragraph that begins "That is what a project sees": one sentence that a public repository running `qc-verdict` from `pull_request_target` also needs an Actions policy allowing the event for that workflow, linking `troubleshooting.md`.
- [ ] **Step 4: `changelog.d/364.md`** (`CONTRIBUTING.md`: one file per issue): the three header lines `Config schema: unchanged`, `Shared state: unchanged`, `Safe to bump mid-workflow: yes`, a blank line, and one bullet: `qc-verdict.yml` now starts under `pull_request_target` (an Actions policy allows it), fetches the event's head SHA and re-runs on `edited`, and the head-run `qc-verdict` job is gone from `ci.yml` (#364).
- [ ] **Step 5: Commit** `docs: describe the base-branch qc-verdict workflow and its Actions policy (#364)`.

**Proof of done:** `grep -c "head-run" docs/handoff.md` prints `0`; `grep -c "startup_failure" docs/troubleshooting.md` prints at least `1`; `bash tools/changelog.sh cat` prints the #364 bullet; the Mermaid block in `docs/handoff.md` is fenced and opens with `flowchart TD`.

---

### Task 6: The whole suite

Runs in this checkout. No file changes.

- [ ] **Step 1:** `bash tests/run.sh` — expected: ends `all cases passed`.
- [ ] **Step 2:** `shellcheck tests/rulesets.test.sh` — expected: no output, exit 0.
- [ ] **Step 3:** `bash tools/rulesets.sh check` — expected: unchanged from before this plan (it reads the four rulesets, not the policy).

**Proof of done:** all three commands give the output above.

---

### After the plan: the live proof of the second criterion

`/codeo:close` opens the pull request. Its `qc-verdict` check then comes only from `main`'s copy of `qc-verdict.yml`, because Task 4 removed the other source. `/codeo:qc` and `/codeo:close` confirm it with `gh run list --workflow qc-verdict.yml --event pull_request_target --branch fix/364-fix-github-workflows-qc-verdict -L 1 --json conclusion,event --jq ".[0]"`, which must print `"conclusion":"success"`. A `startup_failure` there means the policy is not in force, and the pull request is not merged until it is.
