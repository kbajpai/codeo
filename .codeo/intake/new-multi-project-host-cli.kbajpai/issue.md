# Issue #draft — issue

| | |
|---|---|
| Draft | `new-multi-project-host-cli.kbajpai` |
| Updated | 2026-12-24 |

## Where this stands

Round 1 Q&A for Phase 1 (multi-project host CLI, multi-repo `serve`/`gate`, and `codeo-init.sh` onboarding fixes). Waiting on engineer answers to Q1–Q3 before drafting the issue body.

## Questions

### Q1 — How should `codeo` resolve the target project when run outside a git checkout?

**Why it matters:** Today every adopted project overwrites `~/.local/bin/codeo` with its own hardcoded `@CODENAME@` and `@REPO_SLUG@`. Moving to one project-aware `codeo` CLI requires a clear lookup rule when the engineer runs `codeo home`, `codeo ls`, or `codeo go <N>` from `~` instead of inside a repo clone.
**Options:**
- (a) (Recommended) Detect from cwd `.codeo/config.json` first; outside a repo, use `--project <codename>`, else a saved default (`codeo project use <codename>`), else the sole registered project; error clearly if multiple projects are registered with no default set.
- (b) Always require `--project <codename>` whenever outside a project checkout (no saved default).
- (c) Keep one wrapper command per project (`~/.local/bin/<codename>`) instead of a single `codeo` binary.

**Answer:**

### Q2 — How far should Phase 1 go on multi-project `codeo serve` and `codeo gate`?

**Why it matters:** Sharing one controller and pool workers (`studio.lan`, `spark.lan`) across `codeo`, `backend`, and `frontend` changes how `serve.conf`/`pool.conf` and `gate watch` are structured.
**Options:**
- (a) (Recommended) One host `codeo` binary with per-project isolated state (`$CODEO_HOME/<codename>`), plus a shared host service / `pool.conf` so one `codeo serve install` + `codeo serve add` serves all registered projects without re-installing per repo; run `codeo gate` per project (`--project <codename>`, compatible with systemd template units `codeo-gate@<codename>.timer`) and leave a unified single-process `codeo gate watch --all` daemon to a follow-up.
- (b) Keep `codeo serve` and `codeo gate` strictly per-project (separate service setup per project), only solving `~/.local/bin/codeo` multiplexing here.
- (c) Include a unified multi-repo `codeo gate watch --all` daemon in Phase 1 as well.

**Answer:**

### Q3 — Should Phase 1 also include the `codeo-init.sh` onboarding fixes (`--engine` flag and removing the stale private-repo failure note)?

**Why it matters:** `scripts/codeo-init.sh` still prints a stale note claiming private repos fail with containers and does not accept `--engine claude|agy|both` (causing `--scope project` to fail on `agy`-only hosts). Fixing both here unblocks onboarding new private repos cleanly.
**Options:**
- (a) (Recommended) Include both `codeo-init.sh` fixes in Phase 1.
- (b) File `codeo-init.sh` fixes as a separate issue.

**Answer:**

## Notes

- Phase 1 of 4 for using `codeo` across `kbajpai/codeo` plus external `backend` (.NET/Python on GCP) and `frontend` (iOS/Android) monorepos on the same hosts.
- Related docs/code: `docs/container-templates.md`, `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo-serve.sh`, `templates/containers/.devcontainer/codeo-pool.sh`, `scripts/codeo-init.sh`.

## Outcome

_Pending — written at filing._

## Log

- 2026-12-24 — Q1-Q3 raised · cost: codeo 1.8.0 · 1m · gemini-4-neon-high 19k in + 922k cached / 2k out
