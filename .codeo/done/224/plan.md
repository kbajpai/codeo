# Issue #224 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/224 |
| Branch | `feat/224-release-v1-0-12-main` |
| Updated | 2026-11-28 |

## Where this stands

**Round 2 is planned and approved: `docs/plans/2026-11-28-release-v1-0-12-round-2.md` (unstaged). Q3 is answered, nothing is open, `overlap.sh 224` printed nothing, and the `skill:meta` lease is released. The next step is `/codeo:implement`, once the plan is reviewed and committed.** Round 1 below stays as written; its M3 row is the one QC found wrong (F1).

Planned and approved: `docs/plans/2026-11-28-release-v1-0-12.md` (unstaged). Q1-Q2 are answered, nothing is open, `overlap.sh 224` printed nothing and the `skill:meta` lease is held. The next step is `/codeo:implement`, once the plan is reviewed and committed.

What exploration found:
- **The gate is met.** #223 is closed (2026-11-28T20:39:37Z). `origin/main` is at `3c30e5c`, 5 commits past `v1.0.11`: #216 (the v1.0.11 pin), #218 (#181), #221 (#217), #222 (#207), #225 (#223). `inflight.sh --except 224` printed `no other workflow in flight`.
- **The release PR keeps the v1.0.11 shape, with more files.** It is cut from `origin/main` in a worktree on `release/v1.0.12`, because `qc-verdict` fails a head that carries a live dossier. This branch carries the pin (`.codeo/config.json`), the plan and the dossier, and `/codeo:close` opens its PR after the tag exists. New since v1.0.11: `CODEO_VERSION` in `.devcontainer/codeo` and `templates/containers/.devcontainer/codeo` moves with the plugin version (checklist step 6), and the changelog is assembled from fragments.
- **The version moves dry-run clean.** In a scratch worktree on `3c30e5c`: `plugin.json` and both `CODEO_VERSION` lines to `1.0.12`; in `README.md` and `docs/updating.md` every `1.0.11` to `1.0.12` and then every `1.0.10` to `1.0.11`; the same on `tests/install.test.sh` with `t_latest_installed_without_version` and `t_bad_version_usage` skipped and the ordering stub in `t_latest_is_highest_release` taken from `v1.0.12` to `v1.0.13` (the release being cut is that stub, so it takes the next higher version). `bash tests/run.sh` then ended `all cases passed`.
- **The changelog needs a fold before it assembles.** `CHANGELOG.md` on `main` has a `## Unreleased` section (the #217 and #181 bullets, written before #207 brought in fragments), and `tools/changelog.sh assemble` refuses it. Dry-run: moving the two bullets into `changelog.d/217.md` and `changelog.d/181.md` with the header lines split between them, deleting the `## Unreleased` section, and running `bash tools/changelog.sh assemble v1.0.12 2026-11-28` exits 0 and writes a `## v1.0.12` section with 10 bullets (#181 one, #207 four, #217 one, #223 four), `Config schema: 1 (unchanged)` and `Safe to bump mid-workflow: yes, run `codeo update``.
- **Assembly breaks one test (Q2).** After it, `bash tests/run.sh` ends `failed: meta-skill.test.sh`: that test reads `changelog.d/223.md` directly, and `assemble` deletes it.
- **README audit.** Three read-only agents compared all 729 lines with the code, and I re-read the code behind each mismatch below. `bash tests/readme.test.sh` passes on `main` today; it pins the headings, the Troubleshooting leads and some strings, not the sentences below.

**The mismatches (a statement the code contradicts):**

| | README | What the code does |
|---|---|---|
| M1 | l.246: a clone at `~/<codename>` "makes every `codeo` command stop" with "is a git checkout; set CODEO_HOME" | only the commands that call `home_dir` stop (`.devcontainer/codeo:52-63`); `help`, `--version` and a container's `rm` and `done` do not (`track_mark`, line 593, swallows the refusal on purpose) |
| M2 | l.263 and l.273: `init: ok containers: 22 written, 1 kept`, and a project with no Dockerfile gets "all 23 written" | #223 added `codeo-host.sh`, so `scripts/containers.sh` walks 24 files (16 under `templates/containers/`, 8 under `.devcontainer/scripts/`): 23 written and 1 kept, or all 24 |
| M3 | l.304: `codeo go` and `codeo done` "Both need `claude` and `jq` on the host" | only `cmd_go` checks `jq` and runs `claude -p`; `cmd_done` calls neither (`.devcontainer/codeo`). `.devcontainer/README.md:148` has the same sentence |
| M4 | l.385: `/codeo:close` runs `scripts/base-moved.sh <N>` "When the pull request is behind the base branch" | rule close-18 in `skills/close/SKILL.md` step 9 runs it on every pass, "whether or not the branch is `BEHIND`"; the same README paragraph later says so itself, and the merge it describes happens only when the branch is behind and merges cleanly |
| M5 | l.592: "`setup` and `doctor` have none" (extension points) | `meta` has none either: `lib/extension-points.tsv` has rows for issue, init, plan, implement, qc, close, triage and cleanup only |

**The omissions the unreleased work introduced** (true statements the README leaves out):
- #217: `codeo go` is missing from the private-repository bullet (l.244) and the one-project-per-machine bullet (l.247); *Running on the host* does not say `go` and `done` run from the home clone; step 2 does not name `/codeo:init <N> --approved`; Troubleshooting has nothing for `codeo go`'s card stop (`the card of #N is X, not Ready or Backlog`), a failed headless init, or `codeo done`'s refusal (`#N is not finished: <proof> failed; nothing removed`); *Updating* never names `codeo update`.
- #207: the `/codeo:close` row of the skills table names review feedback only, not a conflict or a moved base; *More documentation* lacks `docs/skills-inventory.md`; *Contributing* does not name the changelog fragments.
- #223 and #181: nothing found. The README already has four scripts, the host record and the `/codeo:meta` row.

## Questions

### Q1 — The README audit found five mismatches and the omissions listed above. What does the release PR fix?

**Why it matters:** acceptance criterion 2 says "every mismatch", and a mismatch is a statement the code contradicts. An omission is a true README that says less than the code does. Each omission fixed is prose no test guards, in a release PR that is otherwise mechanical. Against that, `codeo go` and `codeo done` are new in this release, and a reader whose `codeo go` stops on the card or whose `codeo done` refuses finds no line for it in Troubleshooting.

**Options:**
- **Mismatches only (M1-M5).** The omissions go into one issue for a later release.
- **Mismatches plus the omissions the unreleased work introduced** (the #217 and #207 lists above), as #213 did for v1.0.11.
- **Mismatches plus every omission**, older ones included. That needs a second audit pass for the older ones, which this one did not collect.

*Recommendation:* the second, the same answer as v1.0.11. Whichever you pick, I would also correct M3's twin sentence in `.devcontainer/README.md:148`: it is the same false statement, and leaving it means the release ships a known one.

**Answer:**
Go with the recommendation: M1-M5 plus the omissions the unreleased work introduced (the #217 and #207 lists), and M3's twin sentence in `.devcontainer/README.md:148`; older omissions go to one later issue (engineer, in the conversation, 2026-11-28: "Go with your picks"; recorded here by the skill).

### Q2 — Assembling the changelog deletes `changelog.d/223.md`, and `tests/meta-skill.test.sh` reads that file. How does the release PR keep the suite passing?

**Why it matters:** acceptance criterion 4 needs `bash tests/run.sh` to end `all cases passed` on the merged commit. The dry-run ended `failed: meta-skill.test.sh`. The test checks #223's bullets in the fragment (four of them, each ending `(#223).`, and six phrases), and the fragment is gone once it is folded into `CHANGELOG.md`. Any fix is a test change in the release PR, which the v1.0.11 release did not have, and it puts `tests/meta-skill.test.sh` in the footprint, so the plan takes the `skill:meta` lease.

**Options:**
- **Point the test at `bash tools/changelog.sh cat`.** It prints `CHANGELOG.md` and then every fragment, so the same assertions pass before and after assembly. `CONTRIBUTING.md` already says "A test that looks for an entry reads `bash tools/changelog.sh cat`". The four-bullet count becomes a count of lines ending `(#223).` in that output.
- **Point the test at `CHANGELOG.md`.** Passes after assembly only, which is all `main` needs from here on.
- **Drop the changelog assertions from the test.** The entry is then unguarded.

*Recommendation:* the first. It is the form the contributing guide names and it holds in both states. Why #223 shipped a test that breaks at release is a QC leftover for #227, not this plan's to fix further.

**Answer:**
Go with the recommendation: point `tests/meta-skill.test.sh` at `bash tools/changelog.sh cat` (engineer, in the conversation, 2026-11-28: "Go with your picks"; recorded here by the skill).

### Q3 — QC found two false statements the release PR put in the README, and `v1.0.12` is tagged. How does the correction ship?

**Why it matters:** `/codeo:qc` round 1 sent the work back here. F1: `README.md:306` and `.devcontainer/README.md:148` say `codeo done` needs neither `claude` nor `jq`; it needs `jq` (`home_clone` runs `.devcontainer/scripts/role.sh`, which reads `baseBranch` with `jq` at line 53, `plugin_root` runs `codeo-root.sh`, `jq` at line 36, and `cleanup.sh prove` uses it), and without `jq` it stops with `is not a codeo home checkout`. My round-1 M3 row read `cmd_done`'s body alone and was wrong. F2: `README.md:248` leads "The project's clone **is at** `~/<codename>`" in a list of conditions that must hold; it was "is not at", and my own restoring edit inverted it. Acceptance criterion 2 says every mismatch is fixed "in the release PR", and that PR is merged and tagged; a pushed tag is never moved. So the criterion cannot be met as written any more, and the choice is where the fix goes and whether a release follows it now.

**Options:**
- **Fix on this branch; it reaches `main` with the pin PR and ships in the next release.** A round-2 plan corrects F1 and F2 plus the three non-blocking findings (F3: the old "makes every `codeo` command stop" sentence in `.devcontainer/README.md:290` and `docs/container-templates.md:164`; F4: `open` listed unqualified at `README.md:248`; F5: the `codeo go` troubleshooting Cause), and adds `changelog.d/224.md` so the next release's notes say the v1.0.12 README was corrected. `main`'s README is right within the day; the `v1.0.12` tag's copy stays wrong until a v1.0.13 exists. Criterion 2 is then met on `main`, not in the tag, and `/codeo:qc` records it that way.
- **The same fix, then cut v1.0.13 straight away.** A second release PR, tag, GitHub Release and pin, so the newest tag's README is right. That is a new issue (this one is v1.0.12, and waiting for other issues is out of its scope), and roughly this workflow again for five sentences of documentation.
- **Leave `v1.0.12` and `main` as they are and file the corrections as an issue.** The pin PR then merges with criterion 2 not met.

*Recommendation:* the first. The plugin's behaviour is unaffected; the false statements are in prose an adopter reads on GitHub's default branch, which is `main`, and that is corrected at once. A fragment makes the correction visible in the next release without spending a release on it. If you would rather have a clean tag, say so and I will note v1.0.13 as a follow-up issue for you to file in the home checkout.

**Answer:**
Go with the recommendation: fix on this branch, so the correction reaches `main` with the pin PR and ships in the next release, with a `changelog.d/224.md` fragment; criterion 2 is then met on `main`, not in the `v1.0.12` tag, and no v1.0.13 is cut now (engineer, in the conversation, 2026-11-28: "Go with your picks"; recorded here by the skill).

## Notes

`superpowers:brainstorming` ran before these questions. The role check (`role.sh --check plan`) exited 0 and `lock.sh verify` printed `lock: verified #224 as kbajpai`. The overlays `plan-shape`, `proof-of-done` and `wiki-rules` are not set (exit 3), so the generic shape and the default proof apply. No invariants document, no shared environment and no `wiki` module are configured, so no task carries `Needs lease:`. One exclusive resource is configured, `skill` (`skills/**`, `tests/*-skill.test.sh`); whether the footprint names `skill:meta` depends on Q2. The lock's host is `container`, so the engineer-host tasks (merges, tag push, rebuild) need no shell question: each command is a single neutral command. Steps 6 and 7 (`engineering:system-design`, `engineering:architecture`) do not apply: no new component and no technology choice.

Calls I made without a question:
- **Two pull requests**, as for v1.0.11 and as the issue says: the release PR from `release/v1.0.12` in a worktree cut from `origin/main`, then the pin from this branch once the tag exists. The tag is lightweight and the engineer's own action; the agent publishes the Release only after being told it is pushed.
- **The fold** is two fragments, `changelog.d/181.md` and `changelog.d/217.md`, each with its own bullet. The `Shared state:` line of `## Unreleased` is split by which issue each clause belongs to (the session counter to #181, the rest to #217), and `Safe to bump mid-workflow: yes, run `codeo update`` goes to #217, whose change it describes. Both fragments are created and consumed inside the release PR. Bullets come out in issue order: #181, #207, #217, #223.
- **No changelog entry for #224 itself.** The criterion names four issues, and #213 had none.
- **The release date** is the UTC date the release PR opens (`gh pr view --json createdAt`), corrected before merge if it merges on a later day.
- `tests/replay.test.sh` is not run: no golden directory.
- `main` may move before the release branch is cut: the first task re-reads `## Unreleased` and `changelog.d/`, and re-runs the README comparison for any file the new commits touched.
- Changing `docs/release-checklist.md` is out of scope (issue). Its step 6 wording on a leftover `## Unreleased` is F18 of #207, filed in #226.


## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-11-28-release-v1-0-12.md` (approved 2026-11-28, unstaged) |
| Shape | Plan under `docs/plans/`, 12 tasks; no reference doc, since nothing is a standing decision |

**Decisions.** Q1: the release PR fixes the five README mismatches M1-M5, M3's twin in `.devcontainer/README.md`, and the omissions the unreleased work introduced (#217 and #207); older omissions go to one later issue. Q2: `tests/meta-skill.test.sh` reads `bash tools/changelog.sh cat`, so it passes before and after the assembly. Two PRs, as for v1.0.11: the release PR from `release/v1.0.12` cut from `origin/main` in a worktree (11 files), this branch carrying the pin, plan and dossier. `## Unreleased` is folded into `changelog.d/181.md` and `changelog.d/217.md`, then `tools/changelog.sh assemble v1.0.12` runs. You merge both PRs and tag (lightweight, `git tag v1.0.12 <SHA>`); the agent runs the clean-clone test and publishes the Release on your say-so.

**Rejected.** Mismatches only, and mismatches plus every omission (Q1); reading `CHANGELOG.md` alone and dropping the changelog assertions (Q2); one PR from this branch, which `qc-verdict` fails, and pinning before the tag exists.

**Documentation pages the plan changes:** `README.md` (Tasks 3-4), `.devcontainer/README.md` (one sentence) and `docs/updating.md` (version numbers only). No wiki module. No intake question was resolved by this skill; no issue was filed; the `engineering` skills were not used (no new component, no technology choice).

**Risk for `/codeo:qc`.** Criteria 3-8 depend on your merge, tag and rebuild; criterion 7 is met when `/codeo:close`'s PR merges. README edits must be checked against the cited code, not the plan summary. `main` may move before Task 1.


### Round 2

2026-11-28
(send-back from qc.md round 1)

| | |
|---|---|
| Plan | `docs/plans/2026-11-28-release-v1-0-12-round-2.md` (approved 2026-11-28, unstaged) |
| Shape | Plan under `docs/plans/`, 5 tasks; no reference doc |

**Decisions.** Q3: the correction ships on this branch, so it reaches `main` with the pin pull request and the next release, with a `changelog.d/224.md` fragment; no v1.0.13 is cut now. Criterion 2 is met on `main`, not in the `v1.0.12` tag (a pushed tag is never moved), and `/codeo:qc` records it that way. The five QC findings are answered: F1 (`codeo done` needs `jq`; the round-1 M3 row read `cmd_done`'s body alone and was wrong), F2 and F4 (`README.md`'s condition and its command list), F3 (the same sentence in `.devcontainer/README.md` and `docs/container-templates.md`, which the footprint now names) and F5 (the `codeo go` troubleshooting cause). The `skill:meta` lease is released: this round changes no skill file.

**Rejected.** Cutting v1.0.13 straight away, and filing the corrections as an issue with the pin PR merged over a missing fix (Q3).

**Documentation pages the plan changes:** `README.md`, `.devcontainer/README.md` and `docs/container-templates.md`. No wiki module. No intake question was resolved by this skill; no issue was filed; the `engineering` skills were not used (no new component, no technology choice).

**Risk for `/codeo:qc`.** Each edit must come from the code: re-check F1 against `home_clone`, `plugin_root`, `role.sh` and `cleanup.sh prove` rather than this plan, which was wrong about it once. The three pages must agree on which commands stop at the home directory.

### Footprint

```
files:      .codeo/config.json, .codeo/224/**, docs/plans/2026-11-28-release-v1-0-12.md, docs/plans/2026-11-28-release-v1-0-12-round-2.md, README.md, .devcontainer/README.md, docs/container-templates.md, changelog.d/224.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-11-28 — Q1-Q2 raised · cost: 8m · fable-5-2 116k in + 1.2M cached / 16k out · sonnet-5-5 377k in + 7.1M cached / 43k out
- 2026-11-28 — Q1-Q2 answered; draft written to plan-draft.md for review · cost: unavailable
- 2026-11-28 — planned: docs/plans/2026-11-28-release-v1-0-12.md · cost: 3m · sonnet-5-5 147k in + 1.6M cached / 21k out
- 2026-11-28 — round 2 (send-back from qc.md round 1): Q3 raised · cost: 0m · fable-5-2 295k in + 28k cached / 1k out
- 2026-11-28 — planned (round 2, send-back from qc.md round 1): docs/plans/2026-11-28-release-v1-0-12-round-2.md; the `skill:meta` lease released · cost: 3m · fable-5-2 305k in + 683k cached / 4k out · sonnet-5-5 41k in + 2.7M cached / 13k out
