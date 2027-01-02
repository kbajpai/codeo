> **REQUIRED SUB-SKILL:** Use `superpowers:subagent-driven-development` (or `superpowers:executing-plans`) to execute this plan task-by-task.

# Issue #766 — Meta Host/Agy Diagnostics and `codeo meta` CLI Command

## Goal

Improve `scripts/meta.sh` and `skills/meta/SKILL.md` for host checkouts, Antigravity (`agy`), SSH commit signing, and agent terminal sandboxes (`agy` auth presence + active host mode, host uptime on Linux/macOS, `codeo` CLI version + root `plugin.json` fallback, `(SSH sign on)` vs `(GPG sign on)`, unambiguous host-checkout banner and closing-block rule, and restricted terminal sandbox note), expose `codeo meta [--verbose|--full] [record-path]` on the host CLI (`templates/containers/.devcontainer/codeo`, `codeo help`, completions, `codeo.1`), update docs, and add comprehensive offline tests.

## Architecture

```mermaid
flowchart TD
    A["codeo meta [-p <proj>] [--verbose|--full] [record-path]"] --> B{"-p/--project given?"}
    B -- "yes" --> C["project_resolve + cd proj_path"]
    B -- "no" --> D["stay in PWD (works from anywhere)"]
    C --> E["upd_plugin_root -> $root/scripts/meta.sh"]
    D --> E
    E -->|missing| F["exit 4 (actionable error)"]
    E -->|found| G["exec bash $root/scripts/meta.sh args"]
    G --> H["live table: Host mode, codeo (with root plugin.json fallback), verbose (host uptime, SSH/GPG sign, agy auth, codeo CLI)"]
    G --> I["host checkout: Host checkout banner (no No host record:) + sandbox masking note when detected"]
```

1. **Engine and `agy` auth visibility (`scripts/meta.sh`):**
   - Source `$plugin_root/lib/engine.sh` and resolve active host mode via `codeo_host_mode 2>/dev/null || echo claude`, rendering a `Host mode` row in `render_live` (`claude` or `agy`).
   - Extend `live_auth_wiring` (under `--verbose`) to include `agy` config/auth presence (`agy: configured` when `${HOME:-}/.gemini/antigravity-cli` or `${HOME:-}/.gemini` is non-empty, else `agy: not configured`; strictly presence-only, offline, never reading/printing secret values) alongside `gh`, `claude`, and `SSH agent`.
2. **Host uptime on host checkouts (`scripts/meta.sh`):**
   - Extend `live_uptime_tz` so when `noun == checkout`:
     - On Linux, read the integer seconds field from `${CODEO_PROC_UPTIME:-/proc/uptime}` and format `up $(duration_text "$secs")`.
     - On macOS/BSD (when `/proc/uptime` is absent/unreadable), read `sysctl -n kern.boottime`, parse `sec = <epoch>`, compute `${CODEO_NOW:-$(date +%s)} - boot_sec`, and format `up $(duration_text "$diff")`.
     - Fall back cleanly to `TZ <tz>` when neither OS interface answers.
   - Document `CODEO_PROC_UPTIME` as a test seam in `tests/env-allow.tsv`.
3. **`codeo` CLI version and root `plugin.json` fallback (`scripts/meta.sh`):**
   - Include `codeo` in `live_core_clis` (`codeo claude agy gh git jq`, plus `bash`), extracting its version from `codeo --version`.
   - In `live_codeo`, fall back to `$plugin_root/plugin.json` when `$plugin_root/.claude-plugin/plugin.json` is absent or yields no version.
4. **Accurate commit-signing label (`scripts/meta.sh`):**
   - In `live_git_identity`, when `commit.gpgsign == true`, inspect `git config gpg.format`: `ssh` -> `(SSH sign on)`, `x509` -> `(X.509 sign on)`, default/openpgp -> `(GPG sign on)`.
5. **Unambiguous host-checkout banner and `skills/meta/SKILL.md` closing-block rule (`scripts/meta.sh`, `skills/meta/SKILL.md`, `docs/skills.md`):**
   - Change `render_host_checkout`'s leading line from `No host record: ...` to an informational `Host checkout: no container or sandbox markers found, so the facts below were read live from this machine. (If you expected an sbx sandbox whose start script has not run yet, run codeo issue <N> --sandbox on the host.)`.
   - Keep container and sandbox missing-record `No host record:` recovery messages verbatim.
   - Clarify `skills/meta/SKILL.md` so a healthy host checkout (`Host checkout:`) always closes with `Next goal: nothing further`, while a container/sandbox `No host record:` or `Image freshness` `❌` still sets the recovery/rebuild command as the goal and step 1.
6. **Agent terminal sandbox awareness (`scripts/meta.sh`, `skills/meta/SKILL.md`):**
   - In `render_host_checkout`, after parsing the host capture, detect restricted agent terminal sandbox signals (`host_name` equal to `sandbox` case-insensitively, or `engine` and `lan_ip` both `unknown:*` while `ANTIGRAVITY_*` is set) and print a concise `Note:` explaining that host/auth/Docker/network facts may reflect the terminal sandbox rather than the underlying host (suggesting `codeo meta --verbose` in a regular host terminal).
   - Document sandbox-masked readings in `skills/meta/SKILL.md` (keeping `skills/meta/SKILL.md` free of `role-guard`, `point:`, and `rule:` per `tests/meta-skill.test.sh`).
7. **`codeo meta` CLI subcommand (`templates/containers/.devcontainer/codeo`, `codeo.1`, template sync):**
   - Add `cmd_meta` (works from anywhere when `-p`/`--project` is omitted; switches to the registered checkout when `-p`/`--project` is given; resolves `$root/scripts/meta.sh` via `upd_plugin_root`, exits 4 if missing, passes through args and exit status).
   - Wire into `main` (resolving project ONLY when `proj_flag` is set), `help_text overview`, `help_text meta`, `comp_single_value`, and `codeo.1` (all lines <= 80 bytes, valid roff).
   - Run `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.

## Tech Stack

- Plain Bash 4.3+ (`scripts/meta.sh`, `.devcontainer/codeo`) and BSD-portable tools
- `tools/man-embed.sh` and `scripts/containers.sh`
- `tests/meta.test.sh`, `tests/meta-skill.test.sh`, `tests/codeo-meta-cli.test.sh`, `tests/codeo-help.test.sh`, `tests/codeo-command.test.sh`, `tests/manpage.test.sh`, `tests/man-embed.test.sh`, `tests/env-docs.test.sh`

## Global Constraints

- Plain bash only; no Python in committed files.
- Keep `scripts/meta.sh` strictly read-only, offline, no eval/source of records or config, and never print secrets.
- `skills/meta/SKILL.md` must NOT contain `role-guard`, `point:`, or `rule:` (`tests/meta-skill.test.sh`).
- Keep all comment lines in `templates/containers/.devcontainer/codeo` <= 120 columns (`tests/codeo-command.test.sh`) and all text lines in `codeo.1` <= 80 bytes (`tests/manpage.test.sh`).
- Take the exclusive `skill:meta` lease before editing `skills/meta/SKILL.md` / `tests/meta-skill.test.sh`.
- Run `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check` after editing `codeo` or `codeo.1`.

## File Structure

- `scripts/meta.sh` — implement all six diagnostic improvements (`Host mode`, `agy` auth presence, host uptime on Linux & macOS/BSD, `codeo` CLI version & root `plugin.json` fallback, SSH vs GPG signing label, `Host checkout:` informational banner, terminal sandbox masking note).
- `skills/meta/SKILL.md` — clarify closing-block rule for healthy host checkout vs container/sandbox `No host record:` and document restricted terminal sandbox masking.
- `docs/skills.md` — update `## meta` section to document all new rows, host-checkout wording, sandbox note, and `codeo meta`.
- `templates/containers/.devcontainer/codeo`, `templates/containers/.devcontainer/codeo.1`, `templates/containers.manifest`, `.devcontainer/codeo`, `.devcontainer/codeo.1` — add `codeo meta` CLI subcommand, help, completions, man page, and synced copies.
- `tests/env-allow.tsv` — register `CODEO_PROC_UPTIME` test seam (sorted `LC_ALL=C`).
- `tests/meta.test.sh`, `tests/meta-skill.test.sh`, `tests/codeo-meta-cli.test.sh`, `tests/codeo-help.test.sh`, `tests/manpage.test.sh` — update existing tests and add full offline coverage for all 6 `meta.sh` features and `codeo meta`.
- `changelog.d/766.md` — single-line changelog entry.

## Tasks

- [ ] **Task 1 — Implement all six diagnostic improvements in `scripts/meta.sh` and register `CODEO_PROC_UPTIME` in `tests/env-allow.tsv`**
  - Update `scripts/meta.sh` (`Host mode`, `agy` auth presence, host uptime for Linux + macOS/BSD, `codeo` CLI + root `plugin.json` fallback, SSH vs GPG signing label, `Host checkout:` banner, terminal sandbox masking note, updated `help_text`).
  - Add `CODEO_PROC_UPTIME` to `tests/env-allow.tsv`.
  - Proof of done: `bash tools/shellcheck.sh scripts/meta.sh && bash tests/env-docs.test.sh` exits 0.

- [ ] **Task 2 — Update `skills/meta/SKILL.md` and `docs/skills.md` (Needs lease: `skill:meta`)**
  - Clarify `skills/meta/SKILL.md` closing-block rule for healthy host checkout vs missing container/sandbox record, and add agent terminal sandbox guidance (without `role-guard`/`point:`/`rule:`).
  - Update `docs/skills.md` `## meta` section.
  - Proof of done: `bash tests/meta-skill.test.sh` passes once Task 4 updates its updated host-checkout assertion.

- [ ] **Task 3 — Add `codeo meta` host CLI subcommand, help, completions, and `codeo.1`, then sync templates**
  - Implement `cmd_meta`, `help_text meta`, overview entry, completion wiring, `main` dispatch (optional project resolution only when `-p`/`--project` is given), and `codeo.1` entries (all lines <= 80 bytes).
  - Run `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force && bash scripts/containers.sh --check`.
  - Proof of done: `bash scripts/containers.sh --check && bash tests/man-embed.test.sh && bash tools/shellcheck.sh .devcontainer/codeo` exits 0.

- [ ] **Task 4 — Update tests, create `tests/codeo-meta-cli.test.sh`, and write `changelog.d/766.md`**
  - Update `tests/meta.test.sh`, `tests/meta-skill.test.sh`, `tests/codeo-help.test.sh`, `tests/manpage.test.sh`.
  - Create `tests/codeo-meta-cli.test.sh` covering `codeo meta` from outside any project checkout, with `-p`/`--project <codename>`, flag/exit passthrough (`--verbose`, `--full`, `--help`, record path), exit 4 when plugin missing, and help/completions.
  - Write `changelog.d/766.md`.
  - Proof of done: `bash tests/meta.test.sh && bash tests/meta-skill.test.sh && bash tests/codeo-meta-cli.test.sh && bash tests/codeo-help.test.sh && bash tests/codeo-command.test.sh && bash tests/manpage.test.sh && bash tests/man-embed.test.sh && bash tests/env-docs.test.sh && bash tests/template-manifest.test.sh && bash tests/gnu-free.test.sh && bash tests/pipefail-safe.test.sh && bash tests/system-path.test.sh && bash tests/changelog.test.sh && bash tests/readme.test.sh && bash tools/shellcheck.sh` all exit 0.
