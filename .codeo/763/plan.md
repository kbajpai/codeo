# Issue #763 — Plan

| Field | Value |
|---|---|
| Issue | #763 |
| Branch | `fix/763-fix-install-single-engine-agy` |
| Step | plan |
| Status | complete |

## Where this stands

Plan written to `docs/plans/2027-01-02-763-install-agy-spinner-leak.md` and footprint checked against in-flight workflows (none).

## Questions

None.

## Notes

- No documentation pages under `docs/` change (internal spinner lifecycle fix).

## Outcome

### Round 1

- **Plan:** `docs/plans/2027-01-02-763-install-agy-spinner-leak.md`
- **Summary:** Convert `clone_and_install_agy_superpowers` and `clone_and_install_agy` from subshells to regular functions with tracked `agy_clone_tmp` cleanup in `cli_cleanup` and the dual-engine `agy` subshell trap; guard `say()` and `run_step()` with `${BASH_SUBSHELL:-0} == ${inst_spin_owner:-0}`; add PTY regression tests in `tests/spinner-stops.test.sh` and `changelog.d/763.md`.

### Footprint

- files:
  - `install.sh`
  - `tests/spinner-stops.test.sh`
  - `changelog.d/763.md`
  - `docs/plans/2027-01-02-763-install-agy-spinner-leak.md`
- wiki: none
- exclusive: none
- sequenced: none

## Log

- 2027-01-02 — plan written and footprint verified (no other workflows in flight) · cost: codeo 1.15.0 · 1m · gemini-4-neon-high 50k in + 1.1M cached / 7k out ·  · time: model 0m28s · tools 0m49s · network 0m11s · engineer 0m00s · idle 0m00s · wall 1m28s · on unrecorded
