# Issue #701 — init

| | |
|---|---|
| Issue | [#701](https://github.com/kbajpai/codeo/issues/701) — chore(gate): run Linux suites in container runner and sync default-branch ruleset |
| Branch | `chore/701-chore-gate-run-linux-suites` |
| Owner | kbajpai |
| Updated | 2026-12-27 |

## Where this stands

Branch `chore/701-chore-gate-run-linux-suites` cut from `origin/main` at `88e55c49`. `/codeo:plan` is next, in the issue's container.

## Questions

None.

## Notes

- 2026-12-27 — approved in advance by the command that started this run
- Adopted intake dossier `.codeo/intake/701/issue.md` into `.codeo/701/issue.md`.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/701 — chore(gate): run Linux suites in container runner and sync default-branch ruleset |
| State | open · labels `priority: medium`, `chore` |
| Branch | `chore/701-chore-gate-run-linux-suites` off `main` at `88e55c49` |
| Board | Ready → In progress |

**Problem.** Since #698 pinned `gate.appId`, `codeo/gate` statuses are posted as a GitHub App, but the
`containers`, `shellcheck` and `tests` suites still run with `runner: "host"`, so untrusted PR suite
code runs as the OS user that can read the App's private key; `/codeo:doctor` warns about it.
Separately, `.github/rulesets/default-branch.json` has drifted from the live `main` ruleset `25344511`
(`required_signatures` and two pull-request parameters).

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `.codeo/config.json` sets `"runner": "container"` on `containers`, `shellcheck`, and `tests`, and no suite uses `"runner": "host"`.
- [ ] `shellcheck` in `.codeo/config.json` no longer declares a host `preflight` command.
- [ ] `/codeo:doctor --run-probes` reports `gate` as ✅ (no `gate.appId` + `runner: "host"` warning) and `commit-signing` as ✅.
- [ ] `codeo gate run --dry-run` (or equivalent container-runner execution) passes `containers`, `shellcheck`, and `tests` inside containers.
- [ ] `.github/rulesets/default-branch.json` matches the active GitHub `main` ruleset (`25344511`), including `require_extra_approval_for_unattributed_changes: true` and `allowed_merge_methods: ["merge", "squash", "rebase"]` (`required_signatures` stays in ruleset `30644173`).
- [ ] All existing repository tests (`tests/run.sh`, `tools/shellcheck.sh`, `scripts/containers.sh --check`) pass.

**Out of scope.** Changing the `mac` suite runner or `gate.macMode`; remote Linux worker offloading
(`gate.linuxHost` / `gate.linuxMode`) or pool scheduling; any GitHub ruleset other than
`default-branch.json`.

**Open at intake.** Nothing; Q1 and Q2 in `issue.md` were answered before filing.

## Log

- 2026-12-27 — initialized: branch chore/701-chore-gate-run-linux-suites off main at 88e55c49 · cost: codeo 1.13.1 · 1m · sonnet-5-6 82k in + 849k cached / 9k out · time: model 0m50s · tools 0m02s · network 0m04s · engineer 0m00s · idle 0m00s · wall 0m56s · on unrecorded
