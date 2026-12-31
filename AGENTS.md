# Agent Pass-1 Guide (`kbajpai/codeo`)

Read [CONTRIBUTING.md](CONTRIBUTING.md) for full details. Apply these rules on the first pass to avoid preventable QC and gate round trips:

## 1. Plain bash only (no Python in committed files)
- Everything under `scripts/`, `lib/`, `hooks/`, `tools/`, `tests/`, `templates/`, `.devcontainer/`, `.sbx/`, and `install.sh` must be plain bash and must not require Python. (Only `examples/` is outside this rule.)

## 2. Container templates & embedded man page
- After editing any managed file under `templates/containers/` or `.devcontainer/scripts/`, always run in order:
  1. `bash tools/man-embed.sh` (whenever `codeo.1` changed; `tests/man-embed.test.sh` enforces this)
  2. `bash scripts/containers.sh --stamp` (bumps revision stamps and rewrites `templates/containers.manifest`)
  3. `bash scripts/containers.sh --force` (syncs this repository's `.devcontainer/` and `.sbx/` copies)
  4. `bash scripts/containers.sh --check` (verifies zero drift)

## 3. Bash 3.2 & macOS/BSD portability
- The seven `.devcontainer/` helper scripts checked by `tests/mac-check.sh` (`codeo-serve.sh`, `codeo-pool.sh`, `codeo-container.sh`, `codeo-track.sh`, `codeo-host.sh`, `codeo-worktree.sh`, and `.devcontainer/scripts/home-launch.sh`), plus `lib/ui.sh` and `install.sh`, must run on macOS `/bin/bash` (Bash 3.2) and BSD tools (`.devcontainer/codeo` requires Bash 4.3+ but still runs on BSD tools):
  - Avoid Bash 4+ forms (`declare -A`, `declare -n`, `local -n`, `mapfile`, `readarray`, `coproc`, `${var,,}`, `${var^^}`, `$EPOCHSECONDS`, `$BASHPID`, quoted `[[ =~ "..." ]]`).
  - Avoid GNU-only flags (`sed -i`, `date -d`, `stat -c`, `readlink -f`, `xargs -r`, `grep -P`, `find -printf`, `tail --pid`, bare `sha256sum`); use `tests/portable-helpers.sh` in tests.
  - Never hardcode system directories (`/usr/bin`, `/bin`, `/usr/sbin`, `/sbin`, `/usr/local/bin`, `/opt/homebrew/bin`) in test `PATH` assignments (`tests/system-path.test.sh`); use `system_mirror` from `tests/fixtures/system-mirror.sh` or `tests/fixtures/path-without.sh`.

## 4. `set -euo pipefail` safety
- Under `pipefail`, piping a producer into an early-exiting reader (`grep -q`, `awk '... exit ...'`, `sed '...q'`) causes `SIGPIPE` (141) failures under load (`tests/pipefail-safe.test.sh`). Prefer `grep -q X <<<"$v"`, `grep -q X <(producer)`, or letting `awk` read to EOF.
- Feed hooks that may exit early via here-strings (`bash "$hook" <<<"$json"`), not pipes.

## 5. Dossiers, footprints & `qc-verdict`
- Keep `plan.md`'s `### Footprint` complete: run `bash scripts/overlap.sh --outside <N>` before handing off to `/codeo:qc` (`scripts/qc-verdict.sh` fails any delivered archive, round >= 1, whose footprint omits a changed path).
- Run `bash scripts/dossier-check.sh .codeo/<N>` before archiving and `bash scripts/qc-verdict.sh origin/main HEAD` after archiving.
- Every `## Log` line in every dossier must carry ` · cost: ...` (checked by `dossier-check.sh`), plus ` · time: ...` on clocked `init`/`plan`/`implement`/`qc`/`close` exit lines.
- Every `qc.md` round lives under `## Outcome` as `### Round <n> ...` and carries a bold `**Verdict: clear**` (or `**Verdict: ...**` / `**Routing: ...**`) span.
- Record changelog items in `changelog.d/<issue>.md` (never edit `CHANGELOG.md` by hand).

## 6. Linting, tests & skills inventory
- Lint shell files with `bash tools/shellcheck.sh` (pinned `shellcheck` 0.11.0; silence deliberate exceptions with `# shellcheck disable=SCnnnn # reason`).
- If adding, removing, moving, or rewording a `- [<id>]` rule bullet in `docs/skills-inventory.md` (paired with `<!-- rule: <id> -->` markers in `skills/*/SKILL.md`), update the fixture with `bash tests/inventory.test.sh --update`.
- During `/codeo:qc`, independent reviewers must **not** run full `bash tests/run.sh` concurrently with QC step 4.
