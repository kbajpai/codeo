# Issue #416 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/416 |
| Branch | `feat/416-improve-codeo-meta-pool-role` |
| Owner | kbajpai |
| Updated | 2026-12-15 |

## Where this stands

Branch `feat/416-improve-codeo-meta-pool-role` cut off `main` at `e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-15 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/416 — Improve /codeo:meta with pool role, live container context, lower token cost, and polish fixes |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/416-improve-codeo-meta-pool-role` off `main` at `e10ce4b` |
| Board | Ready → In progress |

**Problem.** `/codeo:meta` (`skills/meta/SKILL.md`, `scripts/meta.sh`, `.devcontainer/codeo-host.sh`) shows only a static creation-time host snapshot. It omits the pool host name and role, the live container context (cgroup limits, checkout role/issue/branch, plugin version, image freshness, snapshot age), and dead-ends with `No host record` on a host checkout. The skill is costly for a read-only lookup (sonnet, reads all of `docs/handoff.md` for a "nothing further" closing block). `meta.sh` and `codeo-host.sh` also have polish bugs: hardcoded "container" wording for sandboxes, no `--help`, a stale `⚠️` on `unknown:` rows plus a noisy Wi-Fi probe, and ShellCheck `SC1007` at `scripts/meta.sh:41`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A container started on a pool controller or worker records and displays its pool role and host name in `scripts/meta.sh` (and older records without those keys render cleanly without error).
- [ ] Inside a container, `scripts/meta.sh` reports live container-side context (cgroup memory limit when capped, checkout role/branch when in a repo, `codeo` version, and image freshness) alongside the host snapshot.
- [ ] On a host checkout (not a container or sandbox), `scripts/meta.sh` prints useful local host/checkout info rather than only a dead-end `No host record` message, while a container or sandbox missing its record still prints its recovery hint.
- [ ] When `source=sandbox`, `scripts/meta.sh` refers to `"this sandbox"` rather than `"this container"` in its heading, late-record note, and footer.
- [ ] `bash scripts/meta.sh --help` and `-h` print help and exit 0 without treating `--help` as a record file.
- [ ] `⚠️` is not shown on `unknown:` or `none` cells, and a wired Linux host without Wi-Fi reports a clean non-error value.
- [ ] `/codeo:meta` no longer loads the full `docs/handoff.md` on `sonnet` solely to print a "nothing further" closing block (updated cleanly in `skills/meta/SKILL.md`, `tests/meta-skill.test.sh`, and `docs/skills.md`).
- [ ] `shellcheck` is clean on `scripts/meta.sh` and `.devcontainer/codeo-host.sh`, and `scripts/containers.sh --check` and `bash tests/run.sh` (including `tests/meta.test.sh`, `tests/meta-skill.test.sh`, `tests/host.test.sh`, `tests/script-help.test.sh`) pass.

**Out of scope.** Network calls or public IP addresses. Refreshing or rewriting `~/.codeo-host` from inside `/codeo:meta` (it stays read-only). Adding an agy review point to `/codeo:meta`. Invariants kept: no `eval` or `source` of the record, Markdown cells escaped, `codeo-host.sh` bash 3.2 portable, `templates/containers/` and `templates/containers.manifest` in sync.

**Open at intake.** Whether `/codeo:meta` switches to `model: haiku` (updating `tests/meta-skill.test.sh` and `tests/skills.test.sh` as needed) or stays on sonnet with the closing block inlined; and whether the live container context is a second compact table below the host snapshot or rows in the existing table. `/codeo:plan` settles both.

## Log

- 2026-12-15 — initialized: branch feat/416-improve-codeo-meta-pool-role off main at e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad · cost: codeo 1.1.1 · 0m · sonnet-5-5 24k in + 354k cached / 862 out · time: model 0m06s · tools 0m07s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m13s · on linux-x86_64
