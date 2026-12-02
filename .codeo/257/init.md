# Issue #257 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/257 |
| Branch | `docs/257-correct-wording-leftovers-239-243` |
| Owner | kbajpai |
| Updated | 2026-12-02 |

## Where this stands

Branch `docs/257-correct-wording-leftovers-239-243` cut off `main` at c702cea and pushed. Approved in advance by the engineer's request to mark Ready and init this issue. Next step: `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2026-12-02 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/257 — Correct the wording leftovers from #239, #243 and #249: doctor and meta docs, the no-language-runtime line, the plain-bash scope, two comments |
| State | open · labels `documentation`, `priority: low` |
| Branch | `docs/257-correct-wording-leftovers-239-243` off `main` at c702cea |
| Board | Ready → In progress |

**Problem.** Non-blocking QC findings on #239, #243 and #249 were accepted and never filed. Five sentences in docs and comments no longer say what the code does: the doctor and meta wording, the no-language-runtime line, the plain-bash rule's scope, the intake commit comment and the close wait window. Correct them together, wording only.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `README.md`, `docs/container-templates.md` and `.devcontainer/README.md` describe `/codeo:doctor` as rows or checks, not lines, and say the meta output marks the engine, LAN IP, Wi-Fi name and OS version through its ⚠️ column.
- [ ] `.devcontainer/README.md:308` says the shipped template's Dockerfile has no language runtime, and that this repository's own image adds `python3` as a tool.
- [ ] `CONTRIBUTING.md`'s plain-bash rule says what it covers (codeo's scripts, hooks and tests) and that the example projects are out of it.
- [ ] `scripts/intake.sh` and `docs/dossier.md` name which commands add every file in a directory and which add only the caller's run files.
- [ ] `scripts/inflight.sh` and `docs/handoff.md` say the `/codeo:close` wait ends when `close` writes the pull request record.
- [ ] `bash tests/run.sh` ends `all cases passed`.

**Out of scope.** Code, output and test-assertion changes (issue #256 holds the code and test leftovers). Wording already released in `CHANGELOG.md`.

**Open at intake.** None.

## Log

- 2026-12-02 — initialized: branch docs/257-correct-wording-leftovers-239-243 off main at c702cea · cost: unavailable (usage.sh not run in a multi-issue batch)
