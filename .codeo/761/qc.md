# Issue #761 — qc

| | |
|---|---|
| Issue | #761 |
| Branch | `fix/761-fix-go-home-pick-misses` |
| Step | qc |
| Status | clear |

## Where this stands

Round 1 verified all checks and acceptance criteria; independent `pro` review returned `Ready to merge: Yes` (0 Critical / 0 Important); forward to `/codeo:close`.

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

## Log

- 2027-01-02 — qc round 1 clear (pro review: Ready to merge: Yes) · cost: codeo 1.15.0 · 48m · gemini-4-neon-high 313k in + 21.6M cached / 84k out · gemini-helium-tiered-xhigh 275k in + 3.9M cached / 77k out ·  · time: model 7m58s · tools 8m08s · network 2m18s · engineer 0m00s · idle 29m41s · wall 48m05s · on unrecorded
