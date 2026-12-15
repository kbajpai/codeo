# Issue #420 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/420 |
| Branch | `fix/420-fix-flaky-8-second-timing` |
| Owner | kbajpai |
| Updated | 2026-12-15 |

## Where this stands

Planned and approved: `docs/plans/2026-12-15-deterministic-fingerprint-walk-bound-420.md`, unstaged for review. Nothing is open; the next step is `/codeo:implement`.

## Questions

None.

## Notes

- 2026-12-15 — The issue left one choice to this step: a deterministic call-count check or a load-resilient bound. Chosen: the call count. Wrappers first on `PATH` log every run of fourteen tools (`sha256sum shasum find git dirname basename cat stat readlink awk sed sort cut tr`) and every path given to a hash tool during the one `fingerprint` call; the case asserts at most 4000 runs and 0 ignored content files hashed by name.
- 2026-12-15 — Measured with a prototype against the test's own tree (8000 ignored files, 301 ignored `.gitignore` files), `main` at `e10ce4b`: 1021 runs and 0 ignored files hashed today, 2 s. With `ignored_dir_files`' name filter removed (everything hashed in batches): 1025 runs, 8000 ignored files hashed, 3 s, so the old 8-second bound would not have caught it. With one `file_hash` per ignored file: 17623 runs, 37 s.
- 2026-12-15 — Rejected: a larger time bound and CPU time (both machine-dependent, both blind to the batched regression); `strace`/`dtruss` (not portable, not in the tool list).
- 2026-12-15 — Decision shown at the gate, the engineer's to overrule: the sibling case `fingerprint_with_thousands_of_ignored_files_is_fast_and_blind_to_them` (same file, line 493) has its own `fast` assertion from a 15-second bound. The issue's title names only the 8-second one, but its third criterion asks for zero `fast: want [yes] got [no]` lines under heavy load, and that case prints the same label. The draft replaces it too (Task 2, at most 1000 runs; 119 measured with 2000 ignored files and with none). Leaving it out would make Task 2 disappear and leave criterion 3 depending on a 15-second bound.
- 2026-12-15 — Wall-clock assertions in other test files (`tests/doctor.test.sh:905`, `tests/codeo-command-update.test.sh:567`, `tests/devcontainer.test.sh:1661`) are not known to flake and are left alone; nothing is promised for them here.
- 2026-12-15 — No documentation page moves: `docs/wiki.md` describes what the test file proves about detection and never its timing. The written record is `changelog.d/420.md`.
- 2026-12-15 — Other workflows in flight (#359, #402, #416) are at `init` with no footprint and no changed paths, so no overlap question arises yet; checked again with `overlap.sh` at the footprint step.
- 2026-12-15 — The `engineering` plugin's `system-design` and `architecture` skills are not installed; the change has no new component or boundary, and the options table in the draft carries the architecture structure directly.

- 2026-12-15 — Plan approved by the engineer ("Approved"), including replacing the sibling 15-second assertion; written to `docs/plans/2026-12-15-deterministic-fingerprint-walk-bound-420.md`, unstaged.


## Outcome

**Plan:** `docs/plans/2026-12-15-deterministic-fingerprint-walk-bound-420.md` (a plan under `docs/plans`, three tasks, left unstaged). No separate reference doc and no documentation page moves; the written record is `changelog.d/420.md`.

**Shape and decision.** The assertion becomes a call count: logging wrappers first on `PATH` for fourteen tools during the one `fingerprint` run, asserting at most 4000 tool runs and 0 ignored content files hashed by name (1021 and 0 today). Measured on `main`: a regression that hashes all 8000 ignored files in batches finishes in 3 s, under the old 8 s bound, and shows as 8000 hashed paths; one process per file shows as 17623 runs. Rejected: a larger time bound, CPU time (both load- or machine-dependent and blind to the batched regression) and `strace`/`dtruss` (not portable). The sibling case `fingerprint_with_thousands_of_ignored_files_is_fast_and_blind_to_them` is converted too (at most 1000 runs; 119 measured), approved with the plan, since it prints the same `fast` label. `scripts/wiki.sh` is not changed; the plan edits it temporarily to see each assertion fail and restores it.

**Documentation pages the plan changes:** none under `docs/`; fragment `changelog.d/420.md`. No wiki module.

**Intake questions resolved here:** the open choice at intake (call count or load-resilient bound) is resolved above.

### Footprint

```
files:      tests/wiki-fingerprint.test.sh, changelog.d/420.md, docs/plans/2026-12-15-deterministic-fingerprint-walk-bound-420.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-15 — draft written, awaiting approval (engineering skills unavailable) · cost: codeo 1.1.1 · 5m · fable-5-2 116k in + 1.2M cached / 21k out · time: model 3m36s · tools 1m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 4m43s · on linux-x86_64
- 2026-12-15 — planned: docs/plans/2026-12-15-deterministic-fingerprint-walk-bound-420.md · cost: codeo 1.1.1 · 17m · fable-5-2 126k in + 1.6M cached / 25k out · sonnet-5-5 121k in + 159k cached / 2k out · time: model 4m17s · tools 1m24s · network 0m00s · engineer 11m18s · idle 0m00s · wall 16m59s · on linux-x86_64
