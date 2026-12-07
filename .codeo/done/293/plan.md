# Issue #293 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/293 |
| Branch | `fix/293-fix-open-doctor-ruleset-documentation` |
| Updated | 2026-12-07 |

## Where this stands

Complete. Q1-Q6 answered, the plan approved and written to `docs/plans/2026-12-07-open-doctor-ruleset-doc-findings-293.md` (unstaged), the footprint checked (no overlap) and the `skill:doctor` lease taken. The next step is `/codeo:implement`. One piece of later work has no issue yet: see `## Notes`.

## Questions

### Q1 — The standalone `qc-verdict` workflow fails at startup on every run. How should the cutover be staged?

**Why it matters:** the first acceptance criterion needs the head-run `qc-verdict` job gone from `ci.yml`. But `.github/workflows/qc-verdict.yml` has 26 runs on live pull requests since #282 merged and all 26 ended `startup_failure` ("This run likely failed because of a workflow file issue"); the `qc-verdict` check that passes on pull requests today comes from `ci.yml` alone. A `pull_request_target` workflow runs the base branch's copy, so a fix made in this pull request is not exercised until it is on `main`. If the job is removed in the same pull request and the fix is wrong, every later pull request waits on a required check nobody reports, and `main-checks` has no bypass actor.

The API does not give the reason for a startup failure. Please open https://github.com/kbajpai/codeo/actions/runs/47828310743 and paste the error it shows at the top (or say that I may fetch that public page myself).

**Options:**
- **A — two pull requests, the second under its own issue (my pick).** This issue fixes the workflow (the startup failure, the `edited` trigger, fetching the event's SHA) and keeps the `ci.yml` job. I file a follow-up issue through `/codeo:issue` for removing the job once a live pull request shows the workflow reporting `qc-verdict` as success. Safe, but this issue's first criterion is then met only when the follow-up merges, and the issue text would need to say so.
- **B — one pull request, both changes.** Fix the workflow and remove the job together. Meets the criterion in one step. If the workflow still fails after the merge, you repair it by editing the live ruleset by hand, since no pull request can pass.
- **C — prove the fix first in a scratch repository, then B.** You (on your host) push the fixed workflow to a throwaway repository and open a pull request there; once it reports success, this pull request carries both changes. Costs a manual step now, removes most of B's risk.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A, two pull requests. This issue fixes the workflow and keeps the `ci.yml` job; the removal goes to a follow-up issue filed through `/codeo:issue`. The startup-failure reason was not supplied, so the plan finds it itself.

### Q2 — Should the default branch's `plugin.sha` bind a checkout's pin?

**Why it matters:** today a branch can pin an older `vN.N.N` tag of an allowed repo and omit `plugin.sha`; the allow-list limits the repo, not the tag. The answer decides whether `plugins.sh` (a container template, so a stamp bump), `doctor`'s `plugin-allow` and `tests/plugin-allow.tsv` gain a rule, or only the docs change. Under every option `scripts/codeo-init.sh` writes `plugin.sha` beside the `plugin.ref` it writes, as `/codeo:setup --containers` already does.
**Options:**
- **A — not binding; say so in the docs (my pick).** The pin on a branch only decides which codeo that branch's own container installs; the checks that gate a merge run from the base branch. `docs/configuration.md` states that `plugin.sha` guards a moved tag and that a branch may choose its own tag.
- **B — no downgrade.** `plugins.sh` and `doctor` refuse a `plugin.ref` older than the default branch's. A pin-move branch (newer tag) still works; an older tag is refused.
- **C — fully binding.** The checkout's `plugin.ref` and `plugin.sha` must equal the default branch's. A release-bump branch then cannot install its own pin until it merges.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A, not binding; the docs say so.

### Q3 — Should `ruleset-tags` fail in a project that only consumes codeo?

**Why it matters:** the row fails in every project without a `v*` tag ruleset, and `docs/troubleshooting.md` justifies it by the release pin. In a consumer project the pin points at codeo's tags, not the project's own, so the row fails for a reason that does not apply there.
**Options:**
- **A — only where the pin names this repository (my pick).** When `plugin.repo` equals `repo.owner/repo.name`, the row works as now. Elsewhere it is `ok ruleset-tags: not checked, plugin.repo is another repository`. The docs say why.
- **B — keep it everywhere, fix the justification.** The docs say a project's own `v*` tags deserve the same protection, whatever the pin.
- **C — drop the row outside this repository.** Nothing is printed elsewhere; the row count then varies by project.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A, checked only where the pin names this repository.

### Q4 — What should the `ruleset` row do with a required check that is not from GitHub Actions?

**Why it matters:** the row fails any `ci.requiredChecks` entry whose integration id is not 15368 (GitHub Actions), so a project whose `tests` check comes from another CI app can never pass, and no page describes the message.
**Options:**
- **A — Actions only for `qc-verdict`; any pinned app for the rest (my pick).** `qc-verdict` must come from GitHub Actions, since codeo's workflow reports it. Every other required check must be pinned to some integration id; only an absent id fails, because anyone's status can then satisfy it. No new config key. The message and both doc pages say this.
- **B — keep it as it is, and document it.** Every required check must come from GitHub Actions. The message and the docs say so and what to do.
- **C — a config key.** `ci.requiredChecksApp` names the integration id to expect (default 15368). One more key in `lib/config-keys.tsv` and the docs.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A, Actions only for `qc-verdict`; any pinned app for the rest.

### Q5 — May `doctor` use the network to find the default branch's config?

**Why it matters:** `plugins.sh` asks origin for the default branch when `origin/HEAD` is unset and fetches it before reading the config; `doctor` does neither, so the two can disagree. The issue asks for "the same `origin/HEAD` fallback"; #201 parked whether `doctor` may fetch.
**Options:**
- **A — the fallback, no fetch (my pick).** When `origin/HEAD` is unset, `doctor` asks origin for the branch name (`git ls-remote --symref`, 20-second limit) and reads the local `origin/<branch>` copy. `doctor` never changes the repository. A stale local copy remains possible and `docs/troubleshooting.md` says to `git fetch`.
- **B — the fallback and the fetch.** `doctor` does exactly what `plugins.sh` does. They always agree, but `doctor` then updates `origin/<branch>` and can take up to 40 seconds offline.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A, the fallback without a fetch.

### Q6 — One pull request for everything else, or split by area?

**Why it matters:** apart from Q1, the issue holds four areas: ruleset matching (`doctor`, `tools/rulesets.sh`), the base-config and `plugin.sha` rules, the #272 `tools` findings (which touch a container template), and the documentation and message corrections. The answer decides whether the plan is one task list or several issues.
**Options:**
- **A — one pull request (my pick).** The areas share `scripts/doctor.sh`, `tests/doctor.test.sh` and the same doc pages, so separate branches would conflict with each other. Roughly twelve tasks, code first, pages last.
- **B — split.** This issue keeps the ruleset and workflow work; I file one issue for the `tools` findings and one for the documentation corrections.

**Answer:**
Go with your picks (the engineer, in the session on 2026-12-07): option A, one pull request.

## Notes

- 2026-12-07 — `gh api repos/kbajpai/codeo/actions/workflows/qc-verdict.yml/runs`: 26 runs, all `pull_request_target`, all `startup_failure`; the first on 2026-12-04. `gh api …/commits/<head of #306>/check-runs` shows `qc-verdict` and `tests`, both from the `ci` run.
- 2026-12-07 — `bash tools/rulesets.sh check` here reports the live rulesets differ from the files (`default branch` rules and bypass actors differ; `issue branches` not found live). Applying them is the post-merge host step the issue puts out of scope.
- 2026-12-07 — later work, no issue number (the role check refuses `/codeo:issue` in this container; file it in the home checkout): remove the head-run `qc-verdict` job from `.github/workflows/ci.yml` once the fixed `.github/workflows/qc-verdict.yml` is on `main` and a live pull request shows it reporting `qc-verdict` as success; check it on that pull request (the first acceptance criterion of #293 is met when this merges).

## Outcome

**Plan file:** `docs/plans/2026-12-07-open-doctor-ruleset-doc-findings-293.md` (left unstaged for the engineer's review).

**Shape:** an executable plan under `$PLANS` (ten tasks, one pull request, each task failing test first with its named pattern run and the whole suite as proof). No separate reference doc: there is no standing decision beyond the six answers, which the plan carries in a Decisions table. A Mermaid flowchart shows how a ruleset is judged to apply to a ref.

**Decisions (Q1-Q6, all "go with your picks", engineer, 2026-12-07):**
- Q1 — two pull requests: this one fixes `qc-verdict.yml` (startup failure found by a probe branch, `edited` trigger, fetch the event's SHA) and keeps `ci.yml`'s head-run job; the job's removal is later work, recorded under `## Notes` with no issue number because the role check refuses `/codeo:issue` here. Rejected: one pull request for both; a scratch-repository proof first.
- Q2 — the default branch's `plugin.sha` is not binding; the docs say so; `codeo-init.sh` writes `plugin.sha`. Rejected: no downgrade; fully binding.
- Q3 — `ruleset-tags` is judged only when `plugin.repo` names this repository. Rejected: keep everywhere; drop outside this repository.
- Q4 — `qc-verdict` must come from GitHub Actions, any other required check needs some integration id. Rejected: Actions for all; a config key.
- Q5 — `doctor` asks origin for the default branch when `origin/HEAD` is unset and never fetches. Rejected: fetch as `plugins.sh` does.
- Q6 — one pull request. Rejected: split by area.

**Found already correct, not edited:** the "29-line output" summary in `docs/setting-up.md` (the block holds 29 lines) and `docs/skills.md:320` (it names `tools`).

**Documentation pages the plan changes:** `docs/troubleshooting.md`, `docs/configuration.md`, `docs/setting-up.md`, `docs/container-templates.md`, `skills/doctor/SKILL.md`. No wiki module.

**Intake questions resolved here:** none. The `skill:doctor` lease is held for #293. No overlap was raised: #289, #292 and #299 were at `init` with no footprint.

### Footprint

```
files:      lib/refmatch.jq, scripts/doctor.sh, scripts/codeo-init.sh, tools/rulesets.sh, .devcontainer/scripts/devcontainer-start.sh, templates/containers.manifest, .github/workflows/qc-verdict.yml, skills/doctor/SKILL.md, tests/refmatch.test.sh, tests/doctor.test.sh, tests/rulesets.test.sh, tests/devcontainer.test.sh, tests/init.test.sh, tests/plugin-allow.tsv, tests/readme.test.sh, docs/troubleshooting.md, docs/configuration.md, docs/setting-up.md, docs/container-templates.md, changelog.d/293.md
wiki:       none
exclusive:  skill:doctor
sequenced:  none
```

## Log

- 2026-12-07 — Q1-Q6 raised · cost: codeo 1.1.0 · 4m · fable-5-2 140k in + 2.1M cached / 16k out
- 2026-12-07 — Q1-Q6 answered; plan drafted at .codeo/293/plan-draft.md, awaiting approval · cost: codeo 1.1.0 · 12m · fable-5-2 + sonnet-5-5 (see usage.sh)
- 2026-12-07 — planned: docs/plans/2026-12-07-open-doctor-ruleset-doc-findings-293.md · cost: codeo 1.1.0 · 4m · sonnet-5-5 189k in + 2.1M cached / 31k out
