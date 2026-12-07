# Issue #312 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/312 |
| Branch | `feat/312-add-agy-antigravity-cli-opt` |
| Updated | 2026-12-07 |

## Where this stands

Round 1, done. Every question is answered, the plan is approved and written to `docs/plans/2026-12-07-agy-second-reviewer-312.md` (unstaged, for the engineer to review and commit), and all eleven skill leases are held (#293 merged and released `skill:doctor`). Next step: `/codeo:implement`. Task 1 stops for the engineer to sign in to agy (`! agy`, in the container).

## Questions

### Q1 — Does codeo have to provision agy inside the issue's container?

**Why it matters:** this workflow's lock says `host: container`, but the spike ran agy 1.5.25 on the engineer's own host. A review run from `/codeo:qc` executes in the container, where agy is neither installed nor signed in. Provisioning means changes to the container templates (`templates/containers/**`, `templates/containers.manifest`, the rendered `.devcontainer/` copies) plus restamping, which #289 and #293 are also editing. Leaving it out keeps this plan to the helper, the four skills, doctor and the docs.
**Options:** *out of scope: the engineer installs and signs in to agy in whatever environment runs the skill, documented in the new section and in troubleshooting, with provisioning filed as a follow-up through `/codeo:issue`* (my recommendation) · *in scope: add agy to the container templates and say how its sign-in reaches the container*.

**Answer:**
In scope (answered in the conversation, 2026-12-07): "Yes, like we do for Claude, we should be able to login to agy. Also, it should be optional. If engineer choses to not do that at the begining, they can mid flight. If agy is not logged-in, skill would just give a warning & ask if agy is needed or not, and based on the answer proceed."

### Q2 — What does agy print and exit with, in the cases the failure messages must tell apart?

**Why it matters:** the issue requires a distinct, named message for not installed, not signed in, timed out, agy's own error and unusable output. The spike gives exit 0 (success), 1 (invalid model, `status: ERROR`) and 3 (`--print-timeout`). The not-signed-in case is unknown, and so is how to detect a sign-in without spending a model call, which `doctor` needs. If a signed-out agy shares exit 1 with an invalid model, the helper must tell them apart from the output text. If a cheap status check does not exist, `doctor` reports "installed; sign-in is checked on first use".
Please run these where agy is installed and paste the results:
1. `agy --version` and `agy --help` (the flag names for model, effort, timeout and sandbox, and any `status`, `whoami` or `auth` subcommand).
2. A signed-out call, for example `HOME=$(mktemp -d) agy --output-format json --print='hi'`, with its exit code (`echo $?`) and full output.
3. A call with a nonexistent model name, with its exit code and full `status`, `response` and `structured_output` fields, so the invalid-model and signed-out outputs can be compared.
4. Where agy keeps its sign-in (the directory under `~/.gemini/antigravity-cli/`, if that is it).

**Answer:**
Go with your picks (said in the conversation, 2026-12-07). Not supplied from the host, so the plan goes on the spike's facts (exit 0 success, 1 invalid model, 3 print timeout, `--print='…'`, `--output-format json --json-schema`) and the public documentation (https://antigravity.google/docs/cli/install: install with `curl -fsSL https://antigravity.google/cli/install.sh | bash`, binary in `~/.local/bin/agy`, first run of `agy` starts a Google sign-in that prints a URL over SSH, credentials in the OS keyring, an API key as the headless alternative). What stays unknown is the signed-out output and exit code, any cheap status command, and the flag names for effort and sandbox: the plan's first task captures them from a real agy run and pins them in fixtures, the helper keeps its classification in one function, and until then an unrecognised failure is reported as "agy's own error" with agy's output quoted, never as another cause.

### Q3 — Does `doctor` print an agy line always, or only when agy matters?

**Why it matters:** `doctor.sh` has only `ok` and `fail`, and its always-printed line count (20) is pinned in `tests/doctor.test.sh` at five places, in `tests/readme.test.sh`'s check-name list, in the "twenty" and "twenty-four" statements of `docs/skills.md`, `docs/setting-up.md` and `docs/troubleshooting.md`, and #293 edits the same counts. A line that prints only when agy is on `PATH` or `review.agy.*` is set (the way `tools` and `containers` print only in some places) leaves the 20-line baseline alone, but then a project without agy sees no "not installed" line. A line that always prints reports presence in every project, at the cost of moving every count above. Either way it prints `ok`, never `fail`, and a Claude-model warning is part of its detail text.
**Options:** *conditional: prints when agy is on `PATH` or any `review.agy.*` key is set* (my recommendation) · *always prints, "not installed (optional)" included*.

**Answer:**
Go with your picks (said in the conversation, 2026-12-07). Conditional: the line prints when agy is on `PATH` or any `review.agy.*` key is set; always `ok`.

### Q4 — #293 overlaps this plan on `skill:doctor` and on several doctor files. How do we proceed?

**Why it matters:** #293 (`fix/293-fix-open-doctor-ruleset-documentation`, assignee kbajpai, step `qc`, last verdict back to `/codeo:implement`) holds the exclusive lease `exclusive:skill:doctor` and lists `skills/doctor/SKILL.md`, `scripts/doctor.sh`, `tests/doctor.test.sh`, `tests/readme.test.sh`, `docs/configuration.md`, `docs/setting-up.md`, `docs/troubleshooting.md` and `docs/skills.md` among its files. This plan needs the same files for the agy `doctor` line, the new config-key table row and `known_keys` entry, and the refusal line "agy said to a skill without a review point stops with one line", which has to reach every skill, `skills/doctor/SKILL.md` included. Two changes to one exclusive resource on parallel branches do not merge cleanly, so `exclusive:skill:doctor` cannot be shared; only the shared files can.
**Options:** *sequence after #293: the doctor task goes last in the plan and `/codeo:plan` takes the `skill:doctor` lease only when #293 releases it* (my recommendation; the lease replaces *sequence after* for the exclusive part) · *proceed and coordinate on the shared files, with the doctor skill's refusal line dropped* (the criterion is then unmet for `doctor`, so this needs your say-so) · *re-scope: leave the refusal off `doctor`, `setup` and `meta`, the three thin skills, and file it as a follow-up*.

**Answer:**
Go with your picks (said in the conversation, 2026-12-07). Sequence after #293: the `skill:doctor` lease is taken when #293 releases it, and the doctor task goes last.

### Q5 — One pull request, or the helper and `/codeo:qc` first?

**Why it matters:** the work touches a new helper, the config keys, four skills for the review points, the refusal line in the other seven skills, `doctor`, and roughly a dozen documentation pages. Each skill edit takes its `skill:<name>` lease for the life of the branch, so a long branch holds `skill:plan`, `skill:issue`, `skill:triage` and `skill:qc` away from every other workflow. Splitting cuts that, but the acceptance criteria include a documentation review that is only checkable against the whole behaviour, and a split leaves a release where `/codeo:plan` says nothing about agy while the config keys exist.
**Options:** *one plan, one pull request, with the tasks ordered so the helper and `qc` land first and the docs last* (my recommendation) · *two issues: this one narrowed to helper, config, `qc` and `doctor`, and a follow-up for `plan`, `issue`, `triage` and the refusal line*.

**Answer:**
Go with your picks (said in the conversation, 2026-12-07). One plan, one pull request, ordered so the helper and `qc` land first and the documentation last.

### Q6 — How is agy installed in the container, and how does the engineer sign in to it from there?

**Why it matters:** Q1's answer puts provisioning in scope, and it should work as Claude's does. Claude is installed in `templates/containers/.devcontainer/Dockerfile` (`curl -fsSL https://claude.ai/install.sh | bash`, then `claude --version` to fail the build if nothing installed), its state lives on the issue's volume (`CLAUDE_CONFIG_DIR=/workspaces/.claude` at run time), and `.devcontainer/scripts/devcontainer-start.sh` ends by printing a TODO list that names the logins still to do. Three things decide the tasks, and only you can answer them:
1. **The install method.** I do not know agy's installer. Is it a one-line installer URL, a package, or a download? Does its first run write state into the home directory that should not be baked into the image (as Claude's does)?
2. **Whether the image carries it for everyone.** Baking agy into every image makes it optional only at sign-in time. The alternative is an opt-in, so an engineer who never wants agy pays nothing in image size or build time.
3. **The sign-in itself.** What is the sign-in command, and does it work in a container with no browser (a device-code or paste-a-code flow, as `sbx login` uses), or does it need a browser on the same machine? The answer decides whether `! agy <login command>` typed in the session works, which is how a mid-flight sign-in would be done.
Also: where agy keeps its sign-in (Q2 item 4) decides whether it must be pointed at the volume the way `CLAUDE_CONFIG_DIR` points Claude's, so a rebuilt container does not lose it.
**Options for 2:** *baked into the image like Claude, sign-in optional, with an "agy: not signed in (optional)" TODO shown only when agy is installed and not signed in* (my recommendation, subject to the size of the install) · *an opt-in build argument or `devcontainer.json` setting, so the default image does not carry agy* · *installed on demand by the first review that needs it, with the engineer's yes*.

**Answer:**
Go with your picks (said in the conversation, 2026-12-07). Baked into the image like Claude, sign-in optional, the TODO shown only when agy is installed and not signed in. Install with the documented installer, and the build fails if `agy --version` does not run. Sign-in is `agy`'s own first-run flow, typed mid-flight as `! agy`. Whether the keyring survives in a container and where agy keeps its sign-in is not known: a plan task checks it in a real container and records the result in the documentation, and a Gemini API key is not used.

### Q7 — #289 and #293 overlap the container template files this now touches. How do we proceed?

**Why it matters:** with provisioning in scope the plan edits `templates/containers/.devcontainer/Dockerfile`, `.devcontainer/scripts/devcontainer-start.sh`, `docs/container-templates.md` and the stamps in `templates/containers.manifest` (every change to a template file is restamped with `scripts/containers.sh --stamp`, which rewrites that manifest). #289 (`fix/289-harden-codeo-update-refuse-any`, assignee kbajpai, step `implement`) lists `templates/containers.manifest`; #293 (`fix/293-fix-open-doctor-ruleset-documentation`, assignee kbajpai, step `qc`) lists `templates/containers.manifest`, `.devcontainer/scripts/devcontainer-start.sh` and `docs/container-templates.md`. The manifest is one line per file, so three branches each restamping it conflict textually even when no two changed the same template file. This is separate from Q4, which is about `skill:doctor`.
**Options:** *proceed and coordinate: the container tasks sit last in the plan, and the manifest is restamped from a fresh rebase after #289 and #293 merge, never merged by hand* (my recommendation) · *sequence after #289 and #293: nothing is implemented until both merge* · *re-scope: leave provisioning to a follow-up issue* (this reverses Q1's answer, so it needs your say-so).

**Answer:**
Go with your picks (said in the conversation, 2026-12-07). Proceed and coordinate: the container tasks sit last, and the manifest is restamped from a fresh rebase after #289 and #293 merge.

### Q8 — #289 also changes `glob:templates/containers.manifest`. How do we proceed?

**Why it matters:** `overlap.sh` found #289 (`fix/289-harden-codeo-update-refuse-any`, assignee kbajpai, step `implement`) and this plan both changing `glob:templates/containers.manifest`. Task 9 restamps that file after editing `templates/containers/.devcontainer/Dockerfile` and `.devcontainer/scripts/devcontainer-start.sh`; #289 restamps it for its own template edits. The manifest has one line per file, so the two branches conflict textually even though no template file is shared. This repeats Q7 for the exact printed token.
**Options:** *proceed and coordinate: Task 9 restamps from a fresh rebase after #289 merges* (my recommendation, and Q7's answer) · *sequence after #289* · *re-scope: drop the container tasks*.

**Answer:**
Go with your picks (said in the conversation, 2026-12-07). Proceed and coordinate: Task 9 restamps from a fresh rebase after #289 merges.

### Q9 — #293 shares these paths with this plan. How do we proceed?

**Why it matters:** `overlap.sh` found #293 (`fix/293-fix-open-doctor-ruleset-documentation`, assignee kbajpai, step `qc`, last verdict back to `/codeo:implement`) and this plan both changing: `glob:.devcontainer/scripts/devcontainer-start.sh`, `glob:docs/configuration.md`, `glob:docs/container-templates.md`, `glob:docs/setting-up.md`, `glob:docs/troubleshooting.md`, `glob:scripts/doctor.sh`, `glob:skills/doctor/SKILL.md`, `glob:templates/containers.manifest`, `glob:tests/devcontainer.test.sh`, `glob:tests/doctor.test.sh`, `glob:tests/readme.test.sh` and `tests/devcontainer.test.sh`. `skill:doctor` is also an exclusive lease #293 holds, which this plan needs (Q4). Q4 and Q7 settled the approach in outline; this question records it against the printed tokens. The plan already orders the work for it: Tasks 10 and 11 (every page and file above except the container ones) start from a rebase on `main` after #293 merges, and Task 11 takes the `skill:doctor` lease when #293 releases it.
**Options:** *sequence after #293, as Q4 answered: Tasks 10 and 11 and the `skill:doctor` lease wait for it; Task 9's container edits are coordinated at the rebase (Q7)* (my recommendation) · *proceed and coordinate on the shared files, with `skill:doctor` still locked behind #293* · *re-scope: drop `doctor` and the shared pages from this issue*.

**Answer:**
Go with your picks (said in the conversation, 2026-12-07). Sequence after #293: Tasks 10 and 11 and the `skill:doctor` lease wait for it; Task 9's container edits are coordinated at the rebase.

## Notes

Q1 was answered in the conversation, so Q1's scope grew: the plan now covers the container image, the start script's sign-in reminder and the documentation for both (Q6, Q7, and a bigger bearing on Q5).

How a missing sign-in is handled at run time, following Q1's answer (my reading; correct me): when agy is installed but not signed in, the skill says so as a warning, names the choice, and asks whether agy is wanted. The same thing happens for a missing install (named as such). The answer decides the next step, and nothing is run on agy until the engineer says yes:
- `qc` with "agy" only: *sign in now and retry* (the engineer signs in mid-flight, e.g. `! agy <login command>`) · *switch to Claude* · *stop*. Skipping the review is not offered, because a round whose only requested reviewer is missing has had no independent review and does not pass (an acceptance criterion).
- `qc` with "agy & claude": *sign in now and retry* · *go on with Claude's review alone*, recorded in `qc.md` as agy's block "not run: <cause>".
- `plan`, `issue` and `triage`: *sign in now and retry* · *go on without agy*, recorded in the dossier as "agy not run: <cause>".
The same question is asked for the other failure causes (timeout, agy's own error, unusable output), with "retry" in place of "sign in now". Nothing falls back silently.

Calls I am making unless you say otherwise (they decide nothing the questions above do not already cover):
- **Helper.** One script, `scripts/review.sh`, owns the whole agy call: it builds the scratch directory outside the repository, copies in only the files the skill names, refuses any path under `.codeo/`, prints the files and byte counts before the call, runs `agy` under `timeout` with `--print='…'`, `--output-format json --json-schema`, removes the scratch directory on every exit, and prints findings JSON or one `codeo: agy: <cause>` line with a distinct exit code per cause. The skills never build an agy command line themselves.
- **Config.** `review.agy.command` (default `agy`), `.model`, `.effort`, `.timeout`, `.repoContext` (default false), added together to `lib/config-keys.tsv`, the key list in `lib/env.sh`'s header, `docs/configuration.md`'s table and `tests/readme.test.sh`'s `known_keys`. No key turns agy on; only the engineer's words do.
- **Repo context** applies at all four review points when on, and exports `git ls-files` content at `HEAD` without `.codeo/`.
- **Tests** stub `agy` through `review.agy.command` pointing at a file in the test's scratch directory, so no test resolves `agy` from `PATH`. The doctor cases build their `PATH` the way `tests/sandbox.test.sh` does (a mirror without the hidden name), with `agy` added to the hidden names.
- **Rules inventory.** New skill rules are added to `docs/skills-inventory.md`, and `bash tests/inventory.test.sh --update` regenerates the pinned fixture.
- **Not touched:** `hooks/subagent-model.sh` (it only sees Claude `Agent` dispatches; an external CLI called from a script is outside it, which the documentation says), the man page and `--help` of `codeo` (no review wording there), `SHA256SUMS`, `CHANGELOG.md` (the change goes in `changelog.d/312.md`).

Other workflows in flight when this was written: #289 (`implement`) shares no file with this change so far; #307 is at `init` with no footprint yet.

## Outcome

**Plan:** `docs/plans/2026-12-07-agy-second-reviewer-312.md` (12 tasks; unstaged, awaiting the engineer's review and commit). Its reference doc, `docs/review-engine.md`, is created in Task 10.

**Shape:** one script, `scripts/review.sh` (`settings`, `status`, `run <point> <file>...`), owns every agy call. It refuses dossier files, runs agy from a scratch directory outside the repository (removed on every exit), prints a manifest of files and bytes before the call, and gives each failure a distinct exit code and a `codeo: agy not run: <cause>` line. The cue (`agy`, `agy & claude`) is read from the engineer's words in `qc`, `plan`, `issue` and `triage`; no cue means today's behaviour. A missing sign-in is a warning that asks (sign in and retry, switch to Claude, stop, or go on without agy); `qc` with agy alone never skips, and a round with no independent review fails `qc-verdict`.

**Decisions (Q1-Q9):** agy is provisioned in the container and optional, with a mid-flight sign-in (Q1, Q6); `doctor` prints an agy line only when it matters, always `ok` (Q3); `doctor` is in this issue, sequenced after #293 (Q4, Q9); one pull request (Q5); the container files proceed beside #289 (Q7, Q8).

**Rejected:** per-skill commands, a Claude subagent wrapper, per-engine skills, and agy running whole skills (a follow-up: the hooks do not enforce under agy).

**Documentation:** `docs/review-engine.md` (new), `docs/configuration.md`, `docs/skills.md`, `docs/skills-inventory.md`, `docs/handoff.md`, `docs/dossier.md`, `docs/extension-points.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/troubleshooting.md`, `docs/quickstart.md`, `docs/first-workflow.md`, `README.md`, `CONTRIBUTING.md`, `changelog.d/312.md`.

**Hand-off:** run `/codeo:implement`. Task 9 waits for #289 to merge before it restamps `templates/containers.manifest`.

### Footprint

```
files:      scripts/review.sh, scripts/doctor.sh, lib/review/**, lib/config-keys.tsv, lib/env.sh, skills/qc/SKILL.md, skills/plan/SKILL.md, skills/issue/SKILL.md, skills/triage/SKILL.md, skills/init/SKILL.md, skills/implement/SKILL.md, skills/close/SKILL.md, skills/cleanup/SKILL.md, skills/setup/SKILL.md, skills/meta/SKILL.md, skills/doctor/SKILL.md, templates/containers/.devcontainer/Dockerfile, templates/containers.manifest, .devcontainer/Dockerfile, .devcontainer/scripts/devcontainer-start.sh, tests/review.test.sh, tests/agy-cue.test.sh, tests/agy-image.test.sh, tests/agy-fixtures.test.sh, tests/review-docs.test.sh, tests/fixtures/agy/**, tests/fixtures/path-without.sh, tests/fixtures/dossiers/**, tests/fixtures/skills-inventory.rules.sha256, tests/doctor.test.sh, tests/readme.test.sh, tests/devcontainer.test.sh, tests/qc-verdict.test.sh, tests/qc-skill.test.sh, tests/plan-skill.test.sh, tests/issue-skill.test.sh, tests/triage-skill.test.sh, docs/review-engine.md, docs/configuration.md, docs/skills.md, docs/skills-inventory.md, docs/handoff.md, docs/dossier.md, docs/extension-points.md, docs/setting-up.md, docs/container-templates.md, docs/troubleshooting.md, docs/quickstart.md, docs/first-workflow.md, README.md, CONTRIBUTING.md, changelog.d/312.md, docs/plans/2026-12-07-agy-second-reviewer-312.md
wiki:       none
exclusive:  skill:qc, skill:plan, skill:issue, skill:triage, skill:init, skill:implement, skill:close, skill:cleanup, skill:setup, skill:meta, skill:doctor
sequenced:  beside #289 — templates/containers.manifest (Q8): restamp from a fresh rebase once #289 (PR #317) merges; #293 merged (Q4, Q9) and its files are now on this branch
```

## Log

- 2026-12-07 — Q1-Q5 raised · cost: codeo 1.1.0 · 6m · fable-5-2 81k in + 558k cached / 5k out · sonnet-5-5 310k in + 4.2M cached / 35k out
- 2026-12-07 — Q1 answered in the conversation and recorded; Q6-Q7 raised · cost: codeo 1.1.0 · 12m · fable-5-2 81k in + 558k cached / 5k out · sonnet-5-5 327k in + 5.1M cached / 44k out
- 2026-12-07 — Q2-Q7 answered ("go with your picks"); draft written to plan-draft.md, awaiting the gate; engineering:system-design and engineering:architecture unavailable, their structure applied directly · cost: codeo 1.1.0 · 20m · fable-5-2 81k in + 558k cached / 5k out · sonnet-5-5 354k in + 6.1M cached / 94k out
- 2026-12-07 — plan approved; written to docs/plans/2026-12-07-agy-second-reviewer-312.md; footprint committed; overlap.sh found #289 and #293 paths, Q8-Q9 raised, leases not yet taken · cost: codeo 1.1.0 · 25m · fable-5-2 81k in + 558k cached / 5k out · sonnet-5-5 398k in + 7.1M cached / 100k out
- 2026-12-07 — Q8-Q9 answered ("go with your picks"); took ten skill leases; skill:doctor refused (held by #293), wait recorded; outcome pending · cost: codeo 1.1.0 · 41m · fable-5-2 81k in + 558k cached / 5k out · sonnet-5-5 405k in + 7.7M cached / 103k out
- 2026-12-07 — #293 merged (PR #316); took skill:doctor, all eleven leases held; overlap.sh clean, rebased on main; footprint sequenced line trimmed to #289; outcome written, handed off to /codeo:implement · cost: codeo 1.1.0 · 3m · sonnet-5-5 40k in + 600k cached / 6k out
