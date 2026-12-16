# Issue #450 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/450 |
| Branch | `chore/450-release-v1-2-0-once` |
| Owner | kbajpai |
| Updated | 2026-12-16 |

## Where this stands

Planned and approved. All five questions answered, no overlap with any other workflow, no exclusive resource. Next: review and commit `docs/plans/2026-12-16-release-v1-2-0-450.md`, then `/codeo:implement`.

## Questions

### Q1 — How does this branch relate to the `release/v1.2.0` pull request?

**Why it matters:** `release.sh publish` tags the tip of `origin/main`, and the release pull request carries no dossier (`docs/release-checklist.md` step 6). This branch holds the dossier, so the fixes found below either merge first on this branch's own pull request, or ride in the release pull request beside `prepare`'s output. It sets how many tasks sit before the release and what `/codeo:close` opens (`Refs #450`, so the merge does not close the issue before `publish`).
**Options:**
- (a) *fixes first*: this branch's PR carries the changelog-fragment and documentation fixes (Q2-Q5) and the dossier, graded by `/codeo:qc`, and merges; then `release/v1.2.0` is cut from that `main` in a worktree. Same shape as #286 and #340. Recommended.
- (b) *fixes in the release PR*: one PR, but larger, and the fixes are not graded.
- (c) *no fixes*: this branch carries only the dossier and the release PR is cut from today's `main`; Q2-Q5 are then checked only.

**Answer:**
(a) fixes first: this branch's PR carries the fragment and documentation fixes and the dossier, then `release/v1.2.0` is cut from the merged `main`. (Engineer: "Go with all five picks (Q1: a, Q2: A + B, Q3: a, Q4: a, Q5: a)", 2026-12-16.)

### Q2 — Which documentation findings are fixed before the release?

**Why it matters:** the acceptance criterion is that `README.md` and `docs/` match what v1.2.0 does. An audit of `README.md`, `docs/*.md` and `.devcontainer/README.md` against the changes since v1.1.1 (33 fragments) found most pages already current, and these items, each checked against the code by opening both lines:

*Group A, wrong or stale:*
1. `docs/setting-up.md:82` says "Six more checks print only in some places" and lists six; `scripts/doctor.sh:263` also prints `host-service` inside a dev container (#417). `docs/skills.md:377` already says seven.
2. `docs/setting-up.md` has no `git-identity` row in its doctor table (around line 72) or in the init transcript (line 139, "29-line output"); `scripts/doctor.sh:935-948` prints it between `deps` and `overlays` (#417), so the transcript is 30 lines. The "28 written, 1 kept" counts are right.
3. `docs/setting-up.md:82` calls the `agy` check "informational, always `ok`"; since #417 an invalid `review.agy.*` setting fails it (`docs/skills.md:377` and `docs/troubleshooting.md:448` say so).

*Group B, omissions on pages a new engineer starts from:*
4. `codeo open home|<N>` (#379) is on no start-here page: `docs/quickstart.md`, `docs/setting-up.md` (host-commands paragraph) and `docs/first-workflow.md` give only `codeo shell`. Also not said there: a project's own `devcontainer.json` is a seed and needs `Google.google-antigravity` added by hand.
5. `docs/uninstalling.md:53-55` says the host files stay "when you ran the `codeo` command there"; since #402, `install.sh` itself writes the command, man page, completions and helpers, and `install.sh --cli-only` leaves them.

*Group C, minor (proposed: promised under `## Notes` for `/codeo:triage`, not fixed):* `docs/setting-up.md` omits `doctor.sh -h`; `.devcontainer/README.md:447` does not point to `codeo open <N>`; `docs/skills-inventory.md:3` says "the nine skills" (a historical note).

Everything else the audit checked is consistent: the doctor counts in `docs/skills.md`, the nine-file `SHA256SUMS` list, the skill lists, the guarded-skill count, the pins, and the #405, #382, #416, #359, #373 and #377 text. No page needs a Mermaid change. None of the fixes touches `skills/**`, so no `skill` lease is taken.
**Options:** A + B · A only · none (Q1 c) · other.
**My recommendation:** A + B.

**Answer:**
A + B: the three stale `docs/setting-up.md` statements, `codeo open` on the start-here pages and `docs/uninstalling.md`; group C is promised under `## Notes` for `/codeo:triage`. (Engineer: same words, 2026-12-16.)

### Q3 — What should the changelog's `Config schema:` line say?

**Why it matters:** `publish` refuses a section that does not open with `Config schema:`, and the checklist says to read it against the release's real schema. `changelog.d/377.md` says `Config schema: unchanged`, but #377 adds the optional config key `prune.keep` (default 25; `docs/configuration.md` lists it). Today 24 fragments say `Config schema: unchanged`, and `tools/changelog.sh` refuses fragments whose `Config schema:` lines differ, so one fragment cannot carry the correct text while the rest say `unchanged`. Rehearsal assembled `Config schema: unchanged`, which is wrong for `prune.keep`.
**Options:**
- (a) delete the `Config schema: unchanged` line from the 24 fragments that carry it (a line that says nothing) and give `377.md` `Config schema: 1 (adds the optional prune.keep key; a config without it is unchanged)`. The section then opens with that line. Recommended.
- (b) change all 24 lines to the same new text. Same result, noisier diff.
- (c) leave `unchanged` and say nothing about `prune.keep`.

**Answer:**
(a) delete the `Config schema: unchanged` line from the 24 fragments that carry it; `377.md` says `1 (adds the optional prune.keep key; a config without it is unchanged)`. (Engineer: same words, 2026-12-16.)

### Q4 — What should the `Shared state:` line say?

**Why it matters:** `docs/release-checklist.md` wants it to name every convention a script or a skill reads back. Assembled as it stands it is `unchanged; unchanged; new record file under the git common directory; unchanged; …` (18 `unchanged`), which hides the four real entries (the `agy-runs.jsonl` record file #359; `docker-config/config.json` on macOS #381; `serve.conf` `role=` #382; and, by fragment text, nothing for #377 though `scripts/prune.sh` and `triage-scan.sh` read and write a `scan:<N>` row of the triage ledger on `origin/codeo/intake`, and #416 adds `pool_role` and `pool_name` keys to the host record, both said as `unchanged`).
**Options:**
- (a) delete the `Shared state: unchanged` lines from the fragments that carry them; correct `377.md` (the ledger `scan:<N>` row, which `/codeo:triage` writes and `prune.sh` reads, older ledgers read as before) and `416.md` (the host record's two keys; a record without them is read as before). The line then lists only real entries. Recommended.
- (b) only delete the `unchanged` lines; leave 377 and 416 saying nothing.
- (c) leave as assembled.

**Answer:**
(a) delete the `Shared state: unchanged` lines; correct `377.md` and `416.md`. (Engineer: same words, 2026-12-16.)

### Q5 — What should the `Safe to bump mid-workflow:` line say?

**Why it matters:** every value beginning with `yes` is a yes, and a `yes` with a note keeps its note, so the assembled line repeats the same instruction eight times with only the template revision numbers differing (`codeo-track.sh template revision 7`, `10`, `12`; `codeo template revision 90`), which a reader cannot use after the revisions move again. Same fix as #340's Q3: identical wording makes `assemble` drop the repeats. The distinct steps to keep are: `containers.sh --force` (all of them); `codeo update` on every pool host (#382, #405); `codeo update` then `codeo serve install` on every Mac pool host (#381); add `Google.google-antigravity` to a project's own `devcontainer.json` by hand (#379); `go` reads `home-launch.sh` from the home container's clone, so pull it there (#405).
**Options:**
- (a) one identical generic clause in `336`, `368`, `371`, `387` and `382` (`yes, with a step: run `containers.sh --force` to refresh the managed container files, and `codeo update` on every pool host`) with the revision numbers dropped, keeping the specific tails on `379`, `381` and `405`. The line reads the generic step once and the three specifics once each. Recommended.
- (b) leave as assembled.

**Answer:**
(a) one identical generic clause in `336`, `368`, `371`, `387` and `382`, revision numbers dropped, the specific tails of `379`, `381` and `405` kept. (Engineer: same words, 2026-12-16.)

## Notes

## Outcome

- **Plan:** `docs/plans/2026-12-16-release-v1-2-0-450.md` (left unstaged for the engineer's review).
- **Shape:** an executable plan under `docs/plans/`, in two parts (13 tasks); no standing reference doc.
- **Decisions:** two pull requests, fixes first, then `release/v1.2.0` cut from the merged `main` (Q1 a); documentation groups A and B fixed, group C promised for `/codeo:triage` (Q2); `Config schema:` reads `1 (adds the optional prune.keep key; …)` with the 24 `unchanged` lines deleted (Q3 a); `Shared state:` lists only real entries, with the ledger `scan:<N>` row (#377) and host-record keys (#416) added (Q4 a); one identical `containers.sh --force` clause in five fragments and the specific steps of 379, 381 and 405 kept, each with a leading `yes`, revision numbers dropped (Q5 a). The engineer approved the draft with two notes, both written into Tasks 3 and 4: keep the leading `yes` on 379, 381 and 405, and put the `git-identity` line inside the `<details>` init transcript.
- **Found while planning:** the rehearsal of `prepare v1.2.0` on `origin/main` passed `sha256sum -c`, but the full suite on it failed four assertions in `tests/host-launch.test.sh` (`t_serve_live_header_names_gh_and_sshd`, `t_readme_gives_one_answer_per_setup`), which read `changelog.d/335.md` and `334.md` that the release deletes; `publish`'s clean-clone suite would have refused. Task 7 fixes them; no question was needed (the changelog test's own "fragment is gone" pattern applies).
- **Rejected:** fixes inside the release PR, a release with no fixes, rewriting all 24 `Config schema:` lines instead of deleting them, leaving the assembled header lines as they were.
- **Documentation pages changed:** `docs/setting-up.md`, `docs/quickstart.md`, `docs/first-workflow.md`, `docs/uninstalling.md`. No wiki module.
- **Intake questions resolved here:** none open at intake. The issue's note that this branch relates to `release/v1.2.0` (a worktree branch with no dossier) is settled by Q1.
- **Evidence:** pins check exits 0; `prepare v1.2.0` on a scratch clone exits 0 and `SHA256SUMS` verifies; the suite there ended `failed: host-launch.test.sh` for the four assertions above and nothing else.

### Footprint

```
files:      changelog.d/334.md, changelog.d/336.md, changelog.d/359.md, changelog.d/364.md, changelog.d/365.md, changelog.d/366.md, changelog.d/368.md, changelog.d/371.md, changelog.d/372.md, changelog.d/373.md, changelog.d/377.md, changelog.d/379.md, changelog.d/381.md, changelog.d/382.md, changelog.d/387.md, changelog.d/402.md, changelog.d/405.md, changelog.d/408.md, changelog.d/409.md, changelog.d/416.md, changelog.d/417.md, changelog.d/420.md, changelog.d/427.md, changelog.d/439.md, docs/setting-up.md, docs/quickstart.md, docs/first-workflow.md, docs/uninstalling.md, tests/host-launch.test.sh, docs/plans/2026-12-16-release-v1-2-0-450.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-16 — Q1-Q5 raised · cost: codeo 1.1.1 · 4m · fable-5-2 101k in + 1.5M cached / 10k out · sonnet-5-5 244k in + 4.6M cached / 22k out · time: model 3m53s · tools 0m12s · network 0m00s · engineer 0m00s · idle 0m00s · wall 4m05s · on linux-x86_64
- 2026-12-16 — planned: docs/plans/2026-12-16-release-v1-2-0-450.md · cost: codeo 1.1.1 · 11m · fable-5-2 101k in + 1.5M cached / 10k out · sonnet-5-5 290k in + 7.9M cached / 52k out · time: model 7m17s · tools 0m46s · network 0m00s · engineer 2m30s · idle 0m00s · wall 10m33s · on linux-x86_64
