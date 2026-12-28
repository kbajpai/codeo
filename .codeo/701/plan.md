# Issue #701 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/701 |
| Branch | `chore/701-chore-gate-run-linux-suites` |
| Updated | 2026-12-28 |

## Where this stands

Round 2 planned and approved: Task 6 of `docs/plans/701-gate-run-linux-suites-in-container.md`
(`CONTRIBUTING.md`). Tasks 1-5 are done. The plan file edit awaits its commit.

## Questions

### Q1 — The local gate's container runner gives a suite no usable git repository, so all three suites fail in it today. Where does that fix go?

**Why it matters:** `gate_run_container_suite` (`scripts/gate.sh:2040-2055`) mounts a *linked*
worktree (`git worktree add … trial-<PR>-<suite>`) at `/workspaces/codeo`. A linked worktree's
`.git` is a file naming a `gitdir:` path on the gatekeeper, which is not mounted, so every `git`
call inside the container fails. Reproduced in this dev container (the same image the gate builds)
on a copy of `HEAD` whose `.git` points at an unmounted path:

- `bash tools/shellcheck.sh` → exit 2 (its scope is `git ls-files`)
- `bash scripts/containers.sh --check` → exit 1, `codeo: not inside a git repository`
- `bash tests/run.sh` → exit 1, with many test files failing (several on `fatal: not a git repository`;
  a control run in a self-contained checkout separates those from the rest, see `## Notes`)

So flipping the three suites to `"runner": "container"` in `.codeo/config.json` alone makes every
later pull request fail its local gate. The remote worker does not have the defect:
`scripts/gate-linux.sh:482-487` builds each container suite a self-contained checkout (`git init`
plus a fetch of the bundle), which is the pattern a fix in `gate.sh` would copy.

The fix is plugin code, and the gatekeeper runs its *installed* codeo (pinned `v1.13.1`), not the
pull request's `scripts/gate.sh`. So the order has to be: gate fix merged → released → gatekeeper on
`spark.lan` updated → only then the config flip merged. One pull request cannot carry both safely:
the moment it merges, `main`'s config says `container` while the installed gate still mounts a
linked worktree.

**Options:**
- **(a) file the gate fix as its own issue (via `/codeo:issue`) and sequence #701 after its
  release** — recommended. #701 stays the config-and-ruleset chore it was filed as; the fix gets its
  own tests in `tests/gate.test.sh`; #701's plan carries a first task "installed codeo on the
  gatekeeper is ≥ the release with the fix".
- **(b) widen #701 to include the `gate.sh` fix**, and split it into two pull requests from this
  branch's work (fix + release first, config flip second). Same order, one issue; the issue's title
  and acceptance criteria then understate what it did.
- **(c) no plugin change: give each suite a `build` step that makes its own repository in the
  container** (`rm .git && git init -q && git add -A`, roughly). Lands in one pull request and needs
  no release, but it is a workaround in this repository's config for a defect every codeo project
  with `runner: "container"` and a git-using suite would hit, and tests that read history or
  `origin/main` would still fail.
- **(d) move the Linux suites to a remote worker instead** (`gate.linuxMode: "required"`), which
  also clears the doctor warning — the issue lists this as out of scope, named here only because
  it is the one path that works with today's release.

**Answer:**
Agree — file the local scripts/gate.sh container-runner worktree mount fix as its own issue (matching how scripts/gate-linux.sh creates a self-contained clone from a bundle instead of a linked worktree) and sequence #701 after its release. (Note: linux currently runs codeo gate with linuxHost=pool / linuxMode=required, so remote pool runs use gate-linux.sh, but local gate.sh still needs to work.)

### Q2 — `required_signatures` is not in live ruleset `25344511`; it is in a separate live ruleset. What should `default-branch.json` say?

**Why it matters:** the acceptance criterion says `.github/rulesets/default-branch.json` must match
`25344511` *including* `{"type": "required_signatures"}`. Read live today (`gh api
repos/kbajpai/codeo/rulesets/25344511`, updated 2026-12-27T18:10:13Z), `25344511` has only
`pull_request`, `non_fast_forward` and `deletion`. The signing rule lives in its own ruleset,
`30644173` `require-signed-commits` (updated one second earlier), which has no file under
`.github/rulesets/`. The two halves of the criterion cannot both hold. The other two differences
are as the issue says: live `pull_request` parameters add
`require_extra_approval_for_unattributed_changes: true` and
`allowed_merge_methods: ["merge", "squash", "rebase"]`. (Live also returns
`required_reviewers: []`; I will leave that empty default out of the file — `tools/rulesets.sh
check` compares parameters by cover, so it does not count as drift. Say so if you want it in.)

**Options:**
- **(a) match `25344511` as it really is** — add the two `pull_request` parameters, no
  `required_signatures`; the criterion is read as "matches the live ruleset" and the signing
  ruleset stays unmanaged by a file. Recommended: `tools/rulesets.sh check` is then clean with no
  `apply`, and `commit-signing` is already ✅ from `30644173`.
- **(b) (a), plus a new `.github/rulesets/require-signed-commits.json` mirroring `30644173`** so
  the signing rule is under version control too. The issue lists "any GitHub ruleset other than
  `default-branch.json`" as out of scope, so I would file this through `/codeo:issue` rather than
  add it here — say if you want that issue filed.
- **(c) follow the criterion to the letter** — put `required_signatures` in `default-branch.json`.
  The file then differs from live until someone runs `tools/rulesets.sh apply`, which writes a
  second, duplicate signing rule into `25344511`.

**Answer:**
Agree — update .github/rulesets/default-branch.json to match live ruleset 25344511 accurately (only the two pull_request parameters: require_extra_approval_for_unattributed_changes: true and allowed_merge_methods: ["merge", "squash", "rebase"]), without adding required_signatures to it since that lives in separate ruleset 30644173 (require-signed-commits).

### Q3 — On the gatekeeper (`spark.lan`), what does `id -u` print for the user that runs `codeo gate`, and does `docker info` succeed for that user?

**Why it matters:** the container runs as `dev`, UID 1000 (`.devcontainer/Dockerfile`), with
`--cap-drop=ALL`, against a checkout the gatekeeper user owns. With a matching UID 1000 the suites
can write their scratch files and git accepts the directory. With any other UID, git refuses the
checkout as "dubious ownership" and `tests/run.sh` cannot write, and the plan then needs a task for
it (a `--user` mapping is plugin code and belongs with Q1's fix; a `safe.directory` setting alone
does not fix the writes). `docker info` failing means the plan starts with installing or granting
docker on the gatekeeper, since a container suite stops the gate with exit 4 without it. I cannot
see either from inside the issue's container.

**Answer:**
On spark.lan, the user is kbajpai, id -u prints 1000 (id -g is 1000), and docker info succeeds (Docker 29.6.2, linux/aarch64). Same UID (1000) and working Docker (29.10.2, linux/x86_64) on linux and ubuntu.lan.

## Notes

- The plan will follow the house form under `docs/plans/` (`<N>-<slug>.md`, `# Plan #<N> — …`,
  Summary / Design), not the dated generic one: every existing plan there uses it.
- Proof of acceptance criterion 4 cannot be `codeo gate run <this PR> --dry-run`: the gate reads
  `suites` from `main`'s config (`$main_wt/.codeo/config.json`), so on #701's own pull request the
  suites still run as `host`. The plan will name an equivalent container run on the gatekeeper for
  the pre-merge proof and a dry-run on the next pull request for the post-merge one; its exact form
  depends on Q1.
- `--network=none` inside the container could not be simulated here (`unshare` is not permitted);
  the on-gatekeeper proof task is where a test that needs the network would show.
- `templates/rulesets/default-branch.json` (what `/codeo:setup --github` seeds into other projects)
  is left as it is: the issue scopes the sync to this repository's own file.
- No other workflow is in flight (`inflight.sh --except 701`), so no overlap question is raised.

- Follow-up filed as #704 (from `codeo-home`, confirmed 2026-12-27; the role check had refused
  `/codeo:issue` in this container): **fix(gate): give local container suites a self-contained git
  checkout.** `gate_run_container_suite` (`scripts/gate.sh`) mounts a linked worktree whose `.git`
  names an unmounted gatekeeper path, so `git` fails inside the container. Build the checkout as
  `scripts/gate-linux.sh` does (`git init`, fetch base and trial, set `origin/<base>`), with tests
  in `tests/gate.test.sh`. #701's config change waits for the release that contains this fix.
- Control for Q1 (2026-12-27): in a self-contained checkout in this dev container,
  `containers`, `shellcheck` and `tests` all exit 0, so the unmounted `.git` accounts for the
  failures. Not covered there: `--network=none` and the dropped capabilities.

## Outcome

**Plan:** `docs/plans/701-gate-run-linux-suites-in-container.md` (scoped task plan, house form; no
separate reference doc). Approved by the engineer on 2026-12-27.

**Decisions**
- The local gate's missing git repository in container suites is its own issue, built like
  `gate-linux.sh`'s checkout; #701 follows its release (Q1). Still to be filed from `codeo-home`:
  the role check refused `/codeo:issue` here (see `## Notes`).
  Rejected: widening #701 · a `build`-step workaround · moving suites to remote workers only.
- `default-branch.json` matches ruleset `25344511` as it is: the two `pull_request` parameters,
  no `required_signatures` (that is ruleset `30644173`) (Q2). Rejected: a new signing-ruleset file ·
  adding the rule to `default-branch.json`. The issue's acceptance criterion still names
  `required_signatures` and needs editing.
- Gatekeepers `spark.lan`, `linux` and `ubuntu.lan` run as UID 1000 with working Docker (Q3).
- Pre-merge proof is a `docker run` with the gate's flags, since the gate reads `suites` from `main`.

**Documentation:** `docs/gate.md` (the preflight prerequisite bullet and the exit code 4 row).

### Round 2

2026-12-28
(send-back from qc.md round 1)

**Plan:** `docs/plans/701-gate-run-linux-suites-in-container.md`, one task added (Task 6). Approved by
the engineer on 2026-12-28.

**Decisions**
- `CONTRIBUTING.md`: the doctor `gate` row's requirements drop `shellcheck` and name `docker` and
  `openssl` (qc F1); the approvals clause in the same paragraph states the live ruleset's 1 approval
  and code-owner review; the pin paragraph says the gate does not compare the image's `shellcheck`
  version with the pin (qc F2). Rejected: restoring a version check in the suite · changing
  `docs/release-checklist.md`, which has the same "0 approvals" wording in its bootstrap section.
- Task 6's second proof command counts matches (`grep -o … | wc -l`), not the draft's `grep -c`,
  which counts lines and would print 2.

**Documentation:** `CONTRIBUTING.md` (the two paragraphs Task 6 names).

### Footprint

```
files:      .codeo/config.json, .github/rulesets/default-branch.json, tests/repo-config.test.sh, tests/rulesets.test.sh, docs/gate.md, changelog.d/701.md, docs/plans/701-gate-run-linux-suites-in-container.md, CONTRIBUTING.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-27 — planned: docs/plans/701-gate-run-linux-suites-in-container.md (Q1-Q3 raised and answered; `/codeo:issue` refused by the role check, nothing filed) · cost: codeo 1.13.1 · 15m · fable-5-2 116k in + 1.7M cached / 14k out · sonnet-5-6 156k in + 2.3M cached / 19k out ·  · time: model 10m58s · tools 0m55s · network 0m20s · engineer 2m53s · idle 0m00s · wall 15m06s · on linux-x86_64
- 2026-12-28 — planned: docs/plans/701-gate-run-linux-suites-in-container.md (round 2, Task 6) · cost: codeo 1.13.2 · 2m · fable-5-2 191k in + 823k cached / 8k out · sonnet-5-6 40k in + 379k cached / 3k out ·  · time: model 1m38s · tools 0m03s · network 0m07s · engineer 0m09s · idle 0m00s · wall 1m57s · on linux-x86_64
