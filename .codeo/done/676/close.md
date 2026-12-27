# Issue #676 — close

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/676 |
| Branch | `fix/676-doctor-do-not-fail-ruleset` |
| Updated | 2026-12-26 |

## Where this stands

The local gate failed `containers` on PR #678; sent back to `/codeo:implement` (Round 2).

## Questions

### Q1 — How does #676 proceed beside #665, which now changes `changelog.d/665.md`?

#665: branch `fix/665-close-codeo-docs-docs-branch`, assignee kbajpai, at implement (waiting for `/codeo:qc`).

**Why it matters:** sequencing or re-scoping holds the pull request.
**Options:** proceed and coordinate · sequence after #665 · re-scope.

**Answer:**
Proceed and coordinate (asked in the conversation, 2026-12-26).

## Outcome

### Round 1 — pull request opened

2026-12-26

#678 https://github.com/kbajpai/codeo/pull/678

Went out on `qc.md` round 2: clear.

### Round 2 — gate failure

2026-12-26

Local `codeo gate` failed gate `containers` on PR head `3dda6895` (not stale).
Comment: https://github.com/kbajpai/codeo/pull/678#issuecomment-8105369610

<untrusted-pr-comment>
<!-- codeo-gate -->
**codeo gate: `containers` failed** for PR #678. The PR stays out of the queue until the label is put back.

- base (`main`): `a624fb84d01cf99a61970b5455cde831dc79bdc4`
- PR head: `3dda6895c853540e66a014cf7d8908159067e333`
- trial merge: `440076c4200c015d59fd18fa7f199d077aef2494`

gate containers failed on ubuntu (kbajpai@ubuntu.lan) (exit 1)

| gate | result | time |
|---|---|---|
| qc-verdict | pass | 4s |
| containers | fail | 767s |
| shellcheck | pass | 61s |
| tests | skip | 0s |
| mac | skip | 0s |

Last lines of the `containers` log:

```
FAIL overlay.sh docs man failed: codeo: cannot read .codeo/overlays/docs.md from origin/main (ref missing; fetch origin or pass --allow-working-tree / CODEO_ALLOW_WORKING_TREE_OVERLAYS=1 to test local edits)
FAIL the man overlay lacks: templates/containers/.devcontainer/codeo.1
FAIL the man overlay lacks: codeo-template
FAIL the man overlay lacks: tools/man-embed.sh
FAIL the man overlay lacks: containers.sh --stamp
FAIL the man overlay lacks: containers.sh --force
FAIL the man overlay lacks: .devcontainer/codeo.1
=== FAIL: gate.test.sh
FAIL: t_gate_exec_gives_the_tests_default_sigint — the test saw its own SIGINT: want [130] got [0]
1 failure(s)
=== FAIL: gnu-free-intake-lease.test.sh
FAIL tests/intake-lease.test.sh exited 1 under BSD-style tools: FAIL: interrupted_take_removes_the_lease (INT during activate) — exit: want [130] got [0]
=== FAIL: home-sync-overlays.test.sh
FAIL init: overlay.sh init role-guard exited 1
FAIL triage: overlay.sh triage role-guard exited 1
FAIL docs: overlay.sh docs role-guard exited 1
FAIL cleanup: overlay.sh cleanup role-guard exited 1
FAIL issue: overlay.sh issue role-guard exited 1
FAIL release: overlay.sh release role-guard exited 1
=== FAIL: init-overlay.test.sh
FAIL: overlay.sh init host-workflow exited 1
=== FAIL: intake-lease.test.sh
FAIL: interrupted_take_removes_the_lease (INT during activate) — exit: want [130] got [0]
FAIL: interrupted_take_removes_the_lease (INT during activate) — revoked: want [start preflight activate revoke] got [start preflight activate]
FAIL: interrupted_take_removes_the_lease (INT during activate) — the lease is removed: want [] got [.codeo/intake/leases/dev.md]
3 case(s) failed
=== FAIL: role-guard.test.sh
FAIL issue: overlay.sh issue role-guard exited 1
FAIL init: overlay.sh init role-guard exited 1
FAIL triage: overlay.sh triage role-guard exited 1
FAIL plan: overlay.sh plan role-guard exited 1
FAIL implement: overlay.sh implement role-guard exited 1
FAIL qc: overlay.sh qc role-guard exited 1
FAIL close: overlay.sh close role-guard exited 1
FAIL cleanup: overlay.sh cleanup role-guard exited 1
FAIL docs: overlay.sh docs role-guard exited 1
FAIL release: overlay.sh release role-guard exited 1
=== FAIL: serve-multiproject.test.sh
FAIL t_pool_add_auto_registers_projects_and_holder_forwards_codename: pool add: rc=0 out='pool: warning: could not update pool on volume backend-serve-tester-9bba5c53
pool: added spark (linux)'
```
</untrusted-pr-comment>

qc round at review: 2

### Round 3 — pull request updated

2026-12-27
(send-back from close.md round 2)

#678 https://github.com/kbajpai/codeo/pull/678

Cleared by `qc.md` round 3: clear. No code or documentation changed since the gate run.


## Log

- 2026-12-26 — archived the dossier and opened PR #678 · board: In review on #676 · cost: codeo 1.12.0 · 1m · sonnet-5-6 228k in + 991k cached / 5k out · time: model 0m30s · tools 0m02s · network 0m11s · engineer 0m04s · idle 0m00s · wall 0m47s · on linux-x86_64
- 2026-12-26 — gate `containers` failed on PR #678, sent back to /codeo:implement · board: In progress on #676 · cost: codeo 1.12.0 · 1m · sonnet-5-6 186k in + 804k cached / 3k out · time: model 0m20s · tools 0m02s · network 0m11s · engineer 0m00s · idle 0m00s · wall 0m33s · on linux-x86_64
- 2026-12-27 — re-archived after the gate send-back, PR #678 updated · board: In review on #676 · cost: codeo 1.12.0 · 0m · sonnet-5-6 222k in + 504k cached / 3k out · time: model 0m17s · tools 0m00s · network 0m11s · engineer 0m00s · idle 0m00s · wall 0m28s · on linux-x86_64
