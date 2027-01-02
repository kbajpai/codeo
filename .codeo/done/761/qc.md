# Issue #761 — qc

| | |
|---|---|
| Issue | #761 |
| Branch | `fix/761-fix-go-home-pick-misses` |
| Step | qc |
| Status | clear |

## Where this stands

Round 2 verified PR #779 gate-failure fixes (`3023804a`); independent `pro` review returned `Ready to merge: Yes` (0 Critical / 0 Important); forward to `/codeo:close`.

## Questions

None.

## Outcome

### Round 1

Graded base: 5172f696e6fcf751e01258a26bd5bf706a28cab6

**Scope (`scope.sh origin/main HEAD`):** `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.
**Build & suites run:**
- `bash tools/shellcheck.sh` — pass (0 warnings)
- `bash scripts/containers.sh --check` — pass (all 22 files ok)
- `bash tests/codeo-command-go-done-serve.test.sh` — pass (`all cases passed`)
- `bash tests/man-embed.test.sh`, `bash tests/env-docs.test.sh`, `bash tests/template-manifest.test.sh`, `bash tests/containers.test.sh`, `bash tests/gnu-free.test.sh`, `bash tests/pipefail-safe.test.sh`, `bash tests/system-path.test.sh`, `bash tests/changelog.test.sh` — all passed
- `overlap.sh 761` and `overlap.sh --outside 761` — empty
- Documentation: `templates/containers/.devcontainer/codeo.1` (and embedded man page) updated for internal `CODEO_ISSUE_HOST_FILE`; `changelog.d/761.md` added; no pages under `docs/` move.

**Acceptance criteria:**
| Criterion | Verdict | Evidence |
|---|---|---|
| Caller-owned `codeo-<legacy_owner_slug>-home` selected by `home_pick` (when `CODEO_HOME_CLONE` is unset) | met | `.devcontainer/codeo:7185-7197`; `t_home_pick_legacy_owner_slug_home_container` (`mine` subcase beats host clone) |
| Foreign-owned `codeo-<legacy_owner_slug>-home` not selected by `home_pick` | met | `.devcontainer/codeo:7191-7195`; `t_home_pick_legacy_owner_slug_home_container` (`foreign` & `unlabelled` subcases) |
| `codeo go <N> --host <worker>` / `--caps` / fallback scheduling reports `<worker>` on `[7/7] container` and stdout `host:` | met | `.devcontainer/codeo:4111-4116,7554-7599,7843,7852`; `t_go_fallback_reports_remote_pool_host` (`host-container`, `host-worktree`, `caps`) |
| Local fallback and sandbox continue to report `local` | met | `.devcontainer/codeo:4070,4101,7576-7599`; `t_go_fallback_reports_remote_pool_host` (`local`, `sandbox`) |
| Automated tests cover both areas | met | `tests/codeo-command-go-done-serve.test.sh:2289-2366` |

**Independent review (`pro`, `QC review: #761`):**
- Summary verdict: `Ready to merge: Yes` — 0 Critical / 0 Important.

**Findings:**
- None blocking.
- Non-blocking minor notes from independent review: `ctrl_fallback` intentionally stays gated by `CODEO_ISSUE_QUIET_POOL_NOTE` (pinned by `t_go_fallback_prints_no_pool_note`); `home_pick` comment at line 7163 could mention legacy owner-slug; `CODEO_ISSUE_HOST_FILE` write/read guards could use `|| true` / `|| started_host=""`.

**Verdict: clear — forward to `/codeo:close`.**

### Round 2

Graded base: 5172f696e6fcf751e01258a26bd5bf706a28cab6

**Scope (`scope.sh origin/main HEAD`):** `suite.containers=true`, `suite.shellcheck=true`, `suite.tests=true`, `suite.mac=true`.
**Build & suites run:**
- `bash tools/shellcheck.sh .devcontainer/codeo` — pass (0 warnings)
- `bash scripts/containers.sh --check` — pass (all 22 files ok)
- `bash tests/codeo-command.test.sh` — pass (`all cases passed`)
- `bash tests/codeo-help.test.sh` — pass (`all cases passed`)
- `bash tests/man-embed.test.sh`, `bash tests/env-docs.test.sh`, `bash tests/template-manifest.test.sh` — all passed
- `overlap.sh 761` and `overlap.sh --outside 761` — empty

**Acceptance criteria:**
| Criterion | Verdict | Evidence |
|---|---|---|
| Caller-owned `codeo-<legacy_owner_slug>-home` selected by `home_pick` (when `CODEO_HOME_CLONE` is unset) | met | `.devcontainer/codeo:7185-7197`; `t_home_pick_legacy_owner_slug_home_container` |
| Foreign-owned `codeo-<legacy_owner_slug>-home` not selected by `home_pick` | met | `.devcontainer/codeo:7191-7195`; `t_home_pick_legacy_owner_slug_home_container` |
| `codeo go <N> --host <worker>` / `--caps` / fallback scheduling reports `<worker>` on `[7/7] container` and stdout `host:` | met | `.devcontainer/codeo:4111-4116,7554-7599,7843,7852`; `t_go_fallback_reports_remote_pool_host` |
| Local fallback and sandbox continue to report `local` | met | `.devcontainer/codeo:4070,4101,7576-7599`; `t_go_fallback_reports_remote_pool_host` |
| Automated tests cover both areas | met | `tests/codeo-command-go-done-serve.test.sh:2289-2366`, `tests/codeo-command.test.sh`, `tests/codeo-help.test.sh` |

**Independent review (`pro`, `QC review: #761` Round 2):**
- Summary verdict: `Ready to merge: Yes` — 0 Critical / 0 Important.

**Findings:**
- Gate failure in `close.md` Round 2 (122-column comment + `CODEO_ISSUE_HOST_FILE` internal var in `codeo-help.test.sh`) — fixed by `3023804a`.
- None blocking.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2027-01-02 — qc round 2 clear (gate fixes in 3023804a; pro review: Ready to merge: Yes) · cost: codeo 1.15.0 · 64m · gemini-4-neon-high 358k in + 27.2M cached / 93k out · gemini-helium-tiered-xhigh 296k in + 4.9M cached / 81k out ·  · time: model 9m08s · tools 9m08s · network 2m50s · engineer 0m00s · idle 42m39s · wall 63m45s · on unrecorded

- 2027-01-02 — qc round 1 clear (pro review: Ready to merge: Yes) · cost: codeo 1.15.0 · 48m · gemini-4-neon-high 313k in + 21.6M cached / 84k out · gemini-helium-tiered-xhigh 275k in + 3.9M cached / 77k out ·  · time: model 7m58s · tools 8m08s · network 2m18s · engineer 0m00s · idle 29m41s · wall 48m05s · on unrecorded
