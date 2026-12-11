# Issue #340 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/340 |
| Branch | `chore/340-release-v1-1-1-main` |
| Owner | kbajpai |
| Updated | 2026-12-11 |

## Where this stands

Round 2 graded Part 1 again after round 1's five findings were fixed. The build and the full suite pass. One new blocking finding (F6: the changelog's `Shared state:` line omits the dossier forms #312 added) and four non-blocking ones (F7-F10); sent back to `/codeo:implement`. Part 2 (the release pull request, `publish`, the proofs, the rebuild) does not exist yet, so its criteria are not yet checkable.

## Questions

None.

## Notes

No `environment.resource` is configured, so there is no environment block, lease check or release. The invariants file is unset and the `qc/invariants-extra` and `qc/wiki-rules` overlay points are absent (exit 3).

## Outcome

### Round 1 — 2026-12-11

Graded base: 7a909fac2e51b13ee9a230ac1d237411c88d1879

Sync: `sync-main: the branch already contains origin/main` (exit 0, no `Behind:` line). `overlap.sh 340`: no output, exit 0. `overlap.sh --outside 340`: no output, exit 0.

**Scope.** `git diff origin/main...HEAD --stat`: 24 files, 492 insertions, 39 deletions. `scope.sh origin/main HEAD`:

```
scope: suite shell needed for unclassified paths:
  .codeo/340/implement.md  .codeo/340/init.md  .codeo/340/issue.md  .codeo/340/plan.md
  README.md  changelog.d/244.md  changelog.d/293.md  changelog.d/312.md  changelog.d/314.md  changelog.d/326.md
suite.shell=true
```

**Build.** The `shell` suite's build is `true`; it exited 0.

**Suite.** `bash tests/run.sh` on HEAD `b5c0ac1`, run alone: `all cases passed`, exit 0. (An earlier run of two suites at once failed three sleep-counting tests, the failure #338 describes; they pass alone and are not a finding here.)

| Criterion | Verdict | Settled by |
|---|---|---|
| The release pull request is merged to `main`: version 1.1.1, `plugin.ref` v1.1.1, a `## v1.1.1 — <date>` section built from the fragments, fragments removed | not yet checkable — the release pull request does not exist yet (plan Task 8) | — |
| The changelog section's `Safe to bump mid-workflow` line names the `containers.sh --force` step | met — on a scratch assembly of the fragments the line names the step once; the merged release is checked at plan Task 8 | `tools/changelog.sh assemble v1.1.1 2026-12-11` on a copy; reviewer's check of the same |
| The README and `docs/` match what v1.1.1 does | not met — F1 to F5 below | independent review, each finding checked here against the file |
| `bash tools/release.sh publish v1.1.1` completes | not yet checkable — before the merge, `publish` cannot run (plan Task 10) | — |
| `git ls-remote --tags origin` lists `v1.1.1` at the release commit | not yet checkable — no tag yet (plan Task 11) | — |
| `gh release view v1.1.1` shows a release built from the changelog section, with `SHA256SUMS` | not yet checkable — no release yet (plan Task 11) | — |
| After a rebuild the installed codeo plugin reports v1.1.1 | not yet checkable — after the release (plan Task 12) | — |

**Documentation check.** Every page the plan named was touched; the plan's claim that no wiki module exists holds. The changelog's `Config schema:` line is true against `lib/config-keys.tsv` (since v1.1.0 only `review`, `review.agy.*` and `wiki.publish` were added) and its `Shared state:` line is true apart from F3. The independent review (opus, a `QC review:` dispatch) checked each added sentence against the code; most hold, including the 20+6 doctor checks, the 39 and 26 entry counts, the WSL1 refusals, the serve-login refusal text and the `-<8 hex>` volume suffix.

**Findings** (each checked against the file in this pass):

- **F1 — blocking — `/codeo:implement`'s.** `docs/troubleshooting.md:233`: the new entry's bold title `**\`codeo: spec tests refused — <path>: <why>\`.**` follows the previous entry's `- **Fix.**` bullet with no blank line, so Markdown renders it inside that bullet, not as an entry; the entry count of 39 then reads wrong on the rendered page. Every other entry has a blank line before its title. The plan's Task 5 asked for an entry "in the page's existing form"; the code does not follow it.
- **F2 — non-blocking — `/codeo:implement`'s.** `docs/home-checkout.md:118` says each of the nine guarded skills has a `## role-guard` section in `.codeo/overlays/<skill>.md`, which contradicts lines 114 and 116 (eight seeds ship; a `--containers` project has none for `wiki`).
- **F3 — non-blocking — `/codeo:implement`'s.** `changelog.d/326.md` (its `Shared state:` line) says `agy spec tests landed:` is a Notes line; `skills/implement/SKILL.md:210-211` writes it under `## Where this stands` of `implement.md` (`docs/dossier.md` has it right).
- **F4 — non-blocking — `/codeo:implement`'s.** `docs/dossier.md:393-399` (the "agy map and tests notes" item) and the same `Shared state:` line leave out `agy map declined by the engineer` (`skills/init/SKILL.md:444`) and `agy tests declined by the engineer` (`skills/implement/SKILL.md:178,200`), both written under `## Notes`.
- **F5 — non-blocking — `/codeo:implement`'s.** `docs/updating.md:221` and the sentence added to `.devcontainer/README.md` list `update`, `home`, `issue` and `open` for the 10 second connect and 60 second total limits; every download `codeo` makes goes through `fetch_curl` (`.devcontainer/codeo:22-25`), so the list reads as exhaustive and is not.

No issue was filed by this pass. Declined to judge (the reviewer's list, adopted): that `tools/changelog.sh` joins the `no —` and `yes, with a step` clauses into one line is the tool's behaviour and changing it is out of scope; whether the `agy:` / `agy not run:` lines from #312 belong in `Shared state:` (no script reads them).

**Verdict: back to `/codeo:implement`.**

### Round 2 — 2026-12-11

Graded base: 7a909fac2e51b13ee9a230ac1d237411c88d1879

Sync: `sync-main: the branch already contains origin/main` (exit 0, no `Behind:` line). `overlap.sh 340` and `overlap.sh --outside 340`: no output, exit 0. `scope.sh origin/main HEAD`: `suite.shell=true`. `git diff origin/main...HEAD --shortstat`: 25 files changed, 580 insertions, 39 deletions.

**Build.** The `shell` suite's build is `true`; it exited 0.

**Suite.** `bash tests/run.sh` on HEAD `bde5d53`, run alone: `all cases passed`, exit 0.

| Criterion | Verdict | Settled by |
|---|---|---|
| The release pull request is merged to `main`: version 1.1.1, `plugin.ref` v1.1.1, a `## v1.1.1 — <date>` section built from the fragments, fragments removed | not yet checkable — the release pull request does not exist yet (plan Task 8) | — |
| The changelog section's `Safe to bump mid-workflow` line names the `containers.sh --force` step | met — on a scratch assembly the line names the step once (F10 below is about how it reads) | `tools/changelog.sh assemble v1.1.1 2026-12-11` on a copy, run by the reviewer and this pass |
| The README and `docs/` match what v1.1.1 does | not met — F6 to F9 below | independent review, each finding checked here against the file |
| `bash tools/release.sh publish v1.1.1` completes | not yet checkable — `publish` runs after the merge (plan Task 10) | — |
| `git ls-remote --tags origin` lists `v1.1.1` at the release commit | not yet checkable — no tag yet (plan Task 11) | — |
| `gh release view v1.1.1` shows a release built from the changelog section, with `SHA256SUMS` | not yet checkable — no release yet (plan Task 11) | — |
| After a rebuild the installed codeo plugin reports v1.1.1 | not yet checkable — after the release (plan Task 12) | — |

**Round 1 recap.** F1 (blocking in round 1) — fixed by `25f1131`: the `spec tests refused` entry now renders as its own entry. F2 to F5 of round 1 — fixed by `25f1131`; the reviewer re-read each and found them true.

**Documentation check.** The independent review (opus, a `QC review:` dispatch) checked every added sentence against the code; the 20 + 6 doctor checks, the 39 and 26 entry counts, the WSL1 refusals, the serve-login refusal text, the `review.sh` and `spec-tests.sh` limits and refusals, the `release.sh` single-key check, the cleanup layout, the anchors and the `Config schema:` line all hold.

**Findings** (each checked against the file in this pass):

- **F6 — blocking — `/codeo:implement`'s.** The assembled `Shared state:` line omits the dossier forms #312 added. `skills/qc/SKILL.md:285-286,521-522` write the finding `No independent review: no reviewer ran (<cause>)` and the decision span `**Verdict: not clear — no independent review; re-run /codeo:qc.**`; `scripts/dossier-check.sh:448-467` gained a `rerun` route to read them, so the v1.1.0 checker fails such a round (`git diff v1.1.0..HEAD -- scripts/dossier-check.sh`). `skills/plan/SKILL.md:313,322`, and the issue and triage skills, write `agy declined by the engineer` and `agy not run: <cause>` under Notes. `docs/release-checklist.md` says the line names every dossier convention a script or a skill reads back, and a published release's notes are not repairable (a pushed tag is never moved). `changelog.d/312.md` has no `Shared state:` header.
- **F7 — non-blocking — `/codeo:implement`'s.** `docs/container-templates.md:227`, `docs/setting-up.md:88,118` and `.devcontainer/README.md:629` say `/codeo:wiki`, among the home skills, is refused in a stray clone of a `--containers` project; `docs/container-templates.md:69` and `docs/home-checkout.md:116` (and `skills/wiki/SKILL.md:34-37`, exit 3 runs the step) say such a project has no overlay that calls the check, so `/codeo:wiki` runs wherever it is invoked. The added `/codeo:wiki` needs a qualifier: refused once the project adds the overlay.
- **F8 — non-blocking — `/codeo:implement`'s.** `docs/container-templates.md:31`, `docs/setting-up.md:98` and `docs/uninstalling.md:56` say the serve volume gets `-<8 hex>` when the serve home is not `~/codeo`; for the generic `<codename>` volume the default home is `~/<codename>` (`templates/containers/.devcontainer/codeo-serve.sh:510-520`, `serve_suffix`).
- **F9 — non-blocking — `/codeo:implement`'s.** `docs/updating.md:221` and `.devcontainer/README.md:230` say every download `codeo` makes waits at most 10 seconds to connect and 60 in all; only `fetch_curl` is bounded so (`.devcontainer/codeo:17-25`). The blob-less `git clone --bare --filter=blob:none` (`codeo:976`) has no such limit and `upd_git` uses `timeout 20`. "Every file download" is true.
- **F10 — non-blocking — `/codeo:implement`'s.** The assembled `Safe to bump mid-workflow:` line reads `no — …; yes, with a step: run containers.sh --force …`, because `tools/changelog.sh:136-145` appends the yes-notes after the no-reasons verbatim. The line names the step, so the criterion holds; dropping the leading `yes, ` from the same clause in `293.md`, `312.md` and `314.md` (it is then a note, not a yes) reads better. The tool is out of scope.

No issue was filed by this pass. Declined to judge (the reviewer's list, adopted): the #290 `Shared state` and `Safe to bump: no` text (an earlier fragment, not this branch's diff); whether `#### Review — agy` labels in `qc.md` are read by any script (none found); `docs/handoff.md:736`, which predates this branch.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-11 — graded round 1: back to implement, 1 blocking and 4 non-blocking findings · cost: codeo 1.1.0 · 8m · opus-5-5 372k in + 5M cached / 19k out · sonnet-5-5 31k in + 1.6M cached / 2k out
- 2026-12-11 — graded round 2: back to implement, 1 blocking and 4 non-blocking findings · cost: codeo 1.1.0 · 8m · opus-5-5 409k in + 4.7M cached / 21k out · sonnet-5-5 29k in + 1.3M cached / 6k out
