# Issue draft — Make tests/init.test.sh independent of host state

| | |
|---|---|
| Draft | init-test-host-state |
| Updated | 2026-12-07 |

## Where this stands

Reproduced 2026-12-07 on `main` at `c075be9`: `bash tests/init.test.sh` fails one case. Draft complete; no open questions. Waiting on approval at the review gate (priority `low`... see below).

## Questions

None.

## Draft

**Title:** Make `tests/init.test.sh` pass regardless of host state: the doctor `image` and `ruleset-*` rows

**Labels:** `bug` · **Priority:** `priority: medium` (there is a workaround: ignore the one failing file; but it leaves the full suite red on every host that has not rebuilt its image) · **Type:** none

### Description

`bash tests/init.test.sh` fails the case "doctor's fail lines are not just the ruleset rows, plugin-pin and plugin-allow". Run in the dev container on `main`, the extra `fail` lines are:

- `image: the image was built from a different Dockerfile than this clone's (image 39f275956c94, built from 2d78fd4…; clone 84049f81bdbb): rebuild it with codeo home --rebuild`
- `ruleset-bypass: no active ruleset targets main`
- `ruleset-branches: no active ruleset blocks deletion and force-push on: chore/** docs/** feat/** fix/**`
- `ruleset-tags: no active tag ruleset restricts creation, update and deletion of v* tags`

(`plugin-pin`, `plugin-allow`, `ruleset`, `ruleset-base` and `ruleset-review` are the rows the test already allows.) The failure is there at the base commit too, with or without a real `sbx`.

### Motivation / Context

Three QC passes (#297 F1, #297's `implement.md`, #298 F4) reported the full suite red on this host and could not show it green, so none of them could say `all cases passed`. A test that depends on the host image's Dockerfile hash and on live ruleset reads for a fictional repository (`acme-co/shop`) passes or fails by where it runs, and hides real regressions when it is red for other reasons.

### Key Requirements

- The case's result depends only on what the test sets up, not on the image the machine was built from, nor on rulesets read from a remote.
- Doctor's `image` check and `ruleset-*` checks keep their own coverage elsewhere; this issue is about the test's expectation, not the checks.
- The case still fails when doctor reports a fail line it should not.

### Acceptance Criteria

- [ ] `bash tests/init.test.sh` passes in the dev container on `main` with no `codeo home --rebuild` and no network access to `acme-co/shop`.
- [ ] `bash tests/init.test.sh` passes on a host whose image was built from the current Dockerfile.
- [ ] A fail line outside the intended set still fails the case.
- [ ] `bash tests/run.sh` ends `all cases passed` in the dev container, or any remaining failure is listed in the issue.

### Out of Scope

- Changing what doctor's `image`, `ruleset` or `plugin-pin` rows check or report (#293 covers doctor and ruleset findings).
- Rebuilding anyone's image.

### Reference

- `.codeo/done/297/qc.md` F1; `.codeo/done/297/implement.md` ("later work, no issue yet"); `.codeo/done/298/qc.md` F4.
- `tests/init.test.sh`, case "doctor's fail lines are not just the ruleset rows, plugin-pin and plugin-allow".
- Triage run `.codeo/intake/triage/2026-12-07.kbajpai.md`, Q1.
- Related: #293.

## Outcome

_Pending — written at the hand-off._
