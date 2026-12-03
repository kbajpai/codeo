# Issue #257 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/257 |
| Branch | `docs/257-correct-wording-leftovers-239-243` |
| Updated | 2026-12-03 |

## Where this stands

Round 1 done: the verdict is clear, with three non-blocking wording findings. Q1-Q3 (overlaps with #262, #263, #264) were answered *proceed and coordinate*. Next: `/codeo:close`.

## Questions

### Q1 — #262 also edits `.devcontainer/README.md` and `docs/container-templates.md`: proceed, sequence, or re-scope?

**What overlaps** (as `overlap.sh 257` printed it): #262 `.devcontainer/README.md`, `docs/container-templates.md`, `glob:.devcontainer/README.md`, `glob:docs/container-templates.md`. #262 is on branch `feat/262-add-codeo-update-dry-run`, assignee kbajpai, step `plan` finished and waiting on `/codeo:implement`. So far it has changed only its plan. Its own Q5 already chose *proceed and coordinate* with #257 (`sequenced: beside #257`).
**Why it matters:** #257 changes `.devcontainer/README.md` at the meta paragraph (line 256) and *Your toolchain* (line 308), and `docs/container-templates.md` at lines 48, 128 and 132 (the `containers` check). #262 edits the `codeo update` paragraph and the `CODEO_RAW_URL` sentences. Those are different paragraphs, so a merge is likely clean, and whichever branch merges second resolves any textual conflict. *Sequence after #262* would hold this branch, which is ready, until #262 merges.
**Options:** proceed and coordinate (recommended: the edits are in different paragraphs, and #262 chose the same) · sequence after #262 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03: "Proceed & Coordinate"; recorded by the skill.)
### Q2 — #263 also edits `.devcontainer/README.md` and `docs/container-templates.md`: proceed, sequence, or re-scope?

**What overlaps** (as `overlap.sh 257` printed it): #263 `.devcontainer/README.md`, `docs/container-templates.md`, `glob:.devcontainer/README.md`, `glob:docs/container-templates.md`. #263 is on branch `feat/263-ship-bash-zsh-completions-codeo`, assignee kbajpai, step `plan` finished and waiting on `/codeo:implement`. So far it has changed only its plan. Its own Q5 already chose *proceed and coordinate* with #257 (`sequenced: beside #257`).
**Why it matters:** as in Q1. #257's lines are the meta and toolchain paragraphs and the `containers` check sentences. #263's plan says its edits are on different lines (the install and completion text).
**Options:** proceed and coordinate (recommended) · sequence after #263 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03: "Proceed & Coordinate"; recorded by the skill.)
### Q3 — #264 also edits `.devcontainer/README.md` and `CONTRIBUTING.md`: proceed, sequence, or re-scope?

**What overlaps** (as `overlap.sh 257` printed it): #264 `.devcontainer/README.md`, `CONTRIBUTING.md`, `glob:.devcontainer/README.md`, `glob:CONTRIBUTING.md`. #264 is on branch `fix/264-one-codeo-update-should-install`, assignee kbajpai, step `plan` finished and waiting on `/codeo:implement`. So far it has changed only its plan. Its own Q4 already chose *proceed and coordinate* with #257 (`sequenced: beside #257`).
**Why it matters:** #264 edits `.devcontainer/README.md` at the `codeo update` paragraph (~116) and the `man codeo` paragraph (~184), and adds two sentences to `CONTRIBUTING.md`'s *Editing a container template*. #257 edits README lines 256 and 308 and `CONTRIBUTING.md`'s *Committed code stays plain bash* (line 13), which is a different section. A conflict, if any, would be textual.
**Options:** proceed and coordinate (recommended) · sequence after #264 · re-scope.

**Answer:**
Proceed and coordinate. (Engineer, 2026-12-03: "Proceed & Coordinate"; recorded by the skill.)
## Notes

- `sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0).
- Graded base: c702cea74f783454b72fefe5ecc55337cfe9b1bc
- `overlap.sh 257` printed (exit 0):
  ```
  262	.devcontainer/README.md
  262	docs/container-templates.md
  262	glob:.devcontainer/README.md
  262	glob:docs/container-templates.md
  263	.devcontainer/README.md
  263	docs/container-templates.md
  263	glob:.devcontainer/README.md
  263	glob:docs/container-templates.md
  264	.devcontainer/README.md
  264	CONTRIBUTING.md
  264	glob:.devcontainer/README.md
  264	glob:CONTRIBUTING.md
  ```

## Outcome

### Round 1 — 2026-12-03

Graded base: c702cea74f783454b72fefe5ecc55337cfe9b1bc

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0), so no `Behind:` line. `overlap.sh 257` first printed overlaps with #262, #263 and #264; the engineer answered Q1-Q3 *proceed and coordinate* ("Proceed & Coordinate", 2026-12-03), and the re-run prints nothing (exit 0). `overlap.sh --outside 257` printed nothing (exit 0): no file outside the footprint.

**Scope.** `scope.sh origin/main HEAD` (exit 0): `scope: suite shell needed for unclassified paths:` `.codeo/257/*.md`, `CONTRIBUTING.md`, `changelog.d/257.md`; `suite.shell=true`. No `deploy=` line: no environment is configured, and step 9 does not apply.

**Build.** `shell` build is `true`: exit 0.

**Suite.** `bash tests/run.sh` (the `shell` suite, whole, no filter): exit 0, last line `all cases passed`.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| `README.md`, `docs/container-templates.md` and `.devcontainer/README.md` describe `/codeo:doctor` as rows or checks, not lines, and say the meta output marks the engine, LAN IP, Wi-Fi name and OS version through its ⚠️ column | met | `docs/troubleshooting.md:7` ("covers each check"), `docs/container-templates.md:48` and `:128` ("its `containers` check"), the `newer` bullet at `:132`, and `.devcontainer/README.md:256` (a `Likely stale` column whose ⚠️ marks the `Engine`, `LAN IP`, `Wi-Fi` and `Host OS` rows; `scripts/meta.sh:87,95-101`). `README.md` is not in the diff: it says "check" at `:34`, `:52`, `:72` and no longer mentions the meta output, so it meets the criterion as it stands (plan Global Constraints) |
| `.devcontainer/README.md:308` says the shipped template's Dockerfile has no language runtime, and that this repository's own image adds `python3` as a tool | met | `.devcontainer/README.md:308`; `.devcontainer/Dockerfile:39-43` installs `python3`, `templates/containers/.devcontainer/Dockerfile:2` says no language runtimes |
| `CONTRIBUTING.md`'s plain-bash rule says what it covers (codeo's scripts, hooks and tests) and that the example projects are out of it | met | `CONTRIBUTING.md:13` |
| `scripts/intake.sh` and `docs/dossier.md` name which commands add every file in a directory and which add only the caller's run files | met | `scripts/intake.sh:173-178` and `docs/dossier.md:143-148` against `commit()` (`paths=("$base/$dir")`, and `run_paths` for `triage` and `cleanup`) |
| `scripts/inflight.sh` and `docs/handoff.md` say the `/codeo:close` wait ends when `close` writes the pull request record | met | `scripts/inflight.sh:19-22`, `:276-277` and `docs/handoff.md:280-282` against `skills/close/SKILL.md` steps 5-6 (`pr create` at 295, the record at 301-311) |
| `bash tests/run.sh` ends `all cases passed` | met | the suite run above |

**Diff against the rules.** No invariants file and no overlay rules (`invariants-extra`: exit 3). `git diff -U0 origin/main..HEAD -- scripts` has 0 changed lines that are not comments, and `bash -n` passes on both scripts. The diff touches no test.

**Documentation.** The plan's documentation tasks are the change. Every page it names is edited: `docs/troubleshooting.md`, `docs/container-templates.md`, `.devcontainer/README.md`, `CONTRIBUTING.md`, `docs/dossier.md`, `docs/handoff.md`. The edited sentences are present tense and carry no issue number or "now". The reviewer found no copy of the old wording elsewhere that contradicts the diff: the remaining "lines" are `doctor.sh`'s plain output (`docs/setting-up.md:108,112`), which really is lines.

**Independent review** (opus, `QC review:`, given the criteria and the diff, not the implementer's account). Its summary, quoted: "The acceptance criteria are met, and none of the findings blocks the change." No Critical or Important finding.

**Findings.**
- F1 non-blocking, `/codeo:implement`'s — `scripts/intake.sh:176-178` ends "so neither puts back another engineer's file", broader than `commit cleanup` does: `run_paths` adds the whole `cleanup/removed/` directory from the local clone, and any engineer can write `removed/<N>.md`. `docs/dossier.md` says the exact version ("another engineer's run file"). Saying "run file" in the comment would make the two match.
- F2 non-blocking, `/codeo:implement`'s — `CONTRIBUTING.md:13` says "everything under" `templates/`, `.devcontainer/` and `.sbx/` is plain bash, but those directories also hold JSON, a Dockerfile, a man page and markdown. The sentence's subject ("scripts, hooks and tests") makes the intent clear and nothing there needs Python; "the scripts under …" would be exact.
- F3 non-blocking, `/codeo:implement`'s — `scripts/inflight.sh:20` and `docs/handoff.md:280` say the wait ends when `close` "writes" the record; `inflight.sh` reads the pushed branch, so it ends when the record is pushed. `docs/handoff.md` says right beside it that the line is read from the pushed branch, and the acceptance criterion says "writes".

No finding is blocking, and none was filed as an issue; the three are polish that a later wording pass can take.

Other workflows: #262, #263 and #264 share `.devcontainer/README.md`, and each of #262 and #263 `docs/container-templates.md` and #264 `CONTRIBUTING.md`, in other paragraphs; the engineer chose *proceed and coordinate* for all three (Q1-Q3), so whichever merges second rebases. #257's own `plan.md` footprint says `sequenced: none`; `/codeo:qc` does not edit another skill's dossier, so the overlap is recorded here.

No shared environment is configured: nothing to release.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-03 — Q1-Q3 raised (overlaps with #262, #263, #264) · cost: codeo 1.0.14 · 0m · opus-5-5 148k in + 194k cached / 697 out
- 2026-12-03 — qc round 1: clear, 3 non-blocking findings · cost: codeo 1.0.14 · 17m · opus-5-5 223k in + 1.6M cached / 9k out · sonnet-5-5 82k in + 1.6M cached / 5k out
