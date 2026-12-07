# Issue #293 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/293 |
| Branch | `fix/293-fix-open-doctor-ruleset-documentation` |
| Updated | 2026-12-07 |

## Where this stands

Explored `scripts/doctor.sh`, `tools/rulesets.sh`, `.devcontainer/scripts/plugins.sh`, both workflows, the ruleset files, and the #201 and #272 dossiers the issue cites. Nothing is drafted yet: Q1-Q6 are open. Q1 comes from a finding the issue does not know about: the standalone `qc-verdict.yml` workflow has never run successfully, so removing the head-run job today would leave the required check with no reporter.

Checked against the tree and found already correct, so the plan will report them and not edit them: the "27-line output" (`docs/setting-up.md:138` says 29 and the block holds 29 lines) and the count and naming of doctor's conditional checks in `docs/skills.md:320` (it names four, `tools` among them). Still open as the issue lists them: the `skipped:` row lists (they omit `ruleset-tags`, and also `ruleset-claims`, which was added since), the `labelTypes` claim, the `plugin.sha` row, the integration-id comment, the `plugin-pin` "behind" message, `skills/doctor/SKILL.md`, and every #272 item.

Calls I made that need no answer unless you disagree:
- Ruleset matching in `doctor` is done by testing sample refs (`refs/heads/<base>`, `refs/heads/feat/1-x`, `refs/tags/v1.2.3`, `refs/heads/codeo-claim/1`, …) against each ruleset: it applies when an `include` pattern matches (`~ALL`, `~DEFAULT_BRANCH`, or a glob where `*` stops at `/` and `**` does not) and no `exclude` pattern does. One matcher serves every ruleset row.
- `tools/rulesets.sh check` compares `conditions` for equality and requires each rule in the file to exist live with the same values (GitHub's extra default fields are allowed); no string is matched by substring.
- "Checks the CODEOWNERS owner" means each required path's line names `@<repo.owner>` from the config.
- `ruleset-bypass` fails `exempt` as it fails `always`; ruleset lists are read with pagination.
- An empty `plugin.sha` counts as unset in `doctor`, as in `plugins.sh`.
- A `tools` entry with an embedded newline is read as one entry by the start script (and so skipped as not a command name; `doctor` reports it).

Other workflows in flight: #289, #292 and #299 are each at `init` with no footprint and no changed files, so there is nothing to compare yet and no overlap question is raised.

## Questions

### Q1 — The standalone `qc-verdict` workflow fails at startup on every run. How should the cutover be staged?

**Why it matters:** the first acceptance criterion needs the head-run `qc-verdict` job gone from `ci.yml`. But `.github/workflows/qc-verdict.yml` has 26 runs on live pull requests since #282 merged and all 26 ended `startup_failure` ("This run likely failed because of a workflow file issue"); the `qc-verdict` check that passes on pull requests today comes from `ci.yml` alone. A `pull_request_target` workflow runs the base branch's copy, so a fix made in this pull request is not exercised until it is on `main`. If the job is removed in the same pull request and the fix is wrong, every later pull request waits on a required check nobody reports, and `main-checks` has no bypass actor.

The API does not give the reason for a startup failure. Please open https://github.com/kbajpai/codeo/actions/runs/47828310743 and paste the error it shows at the top (or say that I may fetch that public page myself).

**Options:**
- **A — two pull requests, the second under its own issue (my pick).** This issue fixes the workflow (the startup failure, the `edited` trigger, fetching the event's SHA) and keeps the `ci.yml` job. I file a follow-up issue through `/codeo:issue` for removing the job once a live pull request shows the workflow reporting `qc-verdict` as success. Safe, but this issue's first criterion is then met only when the follow-up merges, and the issue text would need to say so.
- **B — one pull request, both changes.** Fix the workflow and remove the job together. Meets the criterion in one step. If the workflow still fails after the merge, you repair it by editing the live ruleset by hand, since no pull request can pass.
- **C — prove the fix first in a scratch repository, then B.** You (on your host) push the fixed workflow to a throwaway repository and open a pull request there; once it reports success, this pull request carries both changes. Costs a manual step now, removes most of B's risk.

**Answer:**

### Q2 — Should the default branch's `plugin.sha` bind a checkout's pin?

**Why it matters:** today a branch can pin an older `vN.N.N` tag of an allowed repo and omit `plugin.sha`; the allow-list limits the repo, not the tag. The answer decides whether `plugins.sh` (a container template, so a stamp bump), `doctor`'s `plugin-allow` and `tests/plugin-allow.tsv` gain a rule, or only the docs change. Under every option `scripts/codeo-init.sh` writes `plugin.sha` beside the `plugin.ref` it writes, as `/codeo:setup --containers` already does.
**Options:**
- **A — not binding; say so in the docs (my pick).** The pin on a branch only decides which codeo that branch's own container installs; the checks that gate a merge run from the base branch. `docs/configuration.md` states that `plugin.sha` guards a moved tag and that a branch may choose its own tag.
- **B — no downgrade.** `plugins.sh` and `doctor` refuse a `plugin.ref` older than the default branch's. A pin-move branch (newer tag) still works; an older tag is refused.
- **C — fully binding.** The checkout's `plugin.ref` and `plugin.sha` must equal the default branch's. A release-bump branch then cannot install its own pin until it merges.

**Answer:**

### Q3 — Should `ruleset-tags` fail in a project that only consumes codeo?

**Why it matters:** the row fails in every project without a `v*` tag ruleset, and `docs/troubleshooting.md` justifies it by the release pin. In a consumer project the pin points at codeo's tags, not the project's own, so the row fails for a reason that does not apply there.
**Options:**
- **A — only where the pin names this repository (my pick).** When `plugin.repo` equals `repo.owner/repo.name`, the row works as now. Elsewhere it is `ok ruleset-tags: not checked, plugin.repo is another repository`. The docs say why.
- **B — keep it everywhere, fix the justification.** The docs say a project's own `v*` tags deserve the same protection, whatever the pin.
- **C — drop the row outside this repository.** Nothing is printed elsewhere; the row count then varies by project.

**Answer:**

### Q4 — What should the `ruleset` row do with a required check that is not from GitHub Actions?

**Why it matters:** the row fails any `ci.requiredChecks` entry whose integration id is not 15368 (GitHub Actions), so a project whose `tests` check comes from another CI app can never pass, and no page describes the message.
**Options:**
- **A — Actions only for `qc-verdict`; any pinned app for the rest (my pick).** `qc-verdict` must come from GitHub Actions, since codeo's workflow reports it. Every other required check must be pinned to some integration id; only an absent id fails, because anyone's status can then satisfy it. No new config key. The message and both doc pages say this.
- **B — keep it as it is, and document it.** Every required check must come from GitHub Actions. The message and the docs say so and what to do.
- **C — a config key.** `ci.requiredChecksApp` names the integration id to expect (default 15368). One more key in `lib/config-keys.tsv` and the docs.

**Answer:**

### Q5 — May `doctor` use the network to find the default branch's config?

**Why it matters:** `plugins.sh` asks origin for the default branch when `origin/HEAD` is unset and fetches it before reading the config; `doctor` does neither, so the two can disagree. The issue asks for "the same `origin/HEAD` fallback"; #201 parked whether `doctor` may fetch.
**Options:**
- **A — the fallback, no fetch (my pick).** When `origin/HEAD` is unset, `doctor` asks origin for the branch name (`git ls-remote --symref`, 20-second limit) and reads the local `origin/<branch>` copy. `doctor` never changes the repository. A stale local copy remains possible and `docs/troubleshooting.md` says to `git fetch`.
- **B — the fallback and the fetch.** `doctor` does exactly what `plugins.sh` does. They always agree, but `doctor` then updates `origin/<branch>` and can take up to 40 seconds offline.

**Answer:**

### Q6 — One pull request for everything else, or split by area?

**Why it matters:** apart from Q1, the issue holds four areas: ruleset matching (`doctor`, `tools/rulesets.sh`), the base-config and `plugin.sha` rules, the #272 `tools` findings (which touch a container template), and the documentation and message corrections. The answer decides whether the plan is one task list or several issues.
**Options:**
- **A — one pull request (my pick).** The areas share `scripts/doctor.sh`, `tests/doctor.test.sh` and the same doc pages, so separate branches would conflict with each other. Roughly twelve tasks, code first, pages last.
- **B — split.** This issue keeps the ruleset and workflow work; I file one issue for the `tools` findings and one for the documentation corrections.

**Answer:**

## Notes

- 2026-12-07 — `gh api repos/kbajpai/codeo/actions/workflows/qc-verdict.yml/runs`: 26 runs, all `pull_request_target`, all `startup_failure`; the first on 2026-12-04. `gh api …/commits/<head of #306>/check-runs` shows `qc-verdict` and `tests`, both from the `ci` run.
- 2026-12-07 — `bash tools/rulesets.sh check` here reports the live rulesets differ from the files (`default branch` rules and bypass actors differ; `issue branches` not found live). Applying them is the post-merge host step the issue puts out of scope.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-07 — Q1-Q6 raised · cost: codeo 1.1.0 · 4m · fable-5-2 140k in + 2.1M cached / 16k out
