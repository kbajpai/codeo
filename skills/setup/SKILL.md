---
name: setup
description: Set up codeo in this project — create .codeo/ with a starter config.json and docs/plans/, with --containers the dev container and sbx sandbox files, and with --github the portable GitHub workflows, CODEOWNERS, Actions policy, structured Issue Forms, and starter rulesets. Trigger on "set up codeo", "setup codeo", "initialise codeo", "install codeo in this repo".
model: sonnet
---

Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

**Engine cue.** This skill has no review point, so it never runs on agy. If the engineer's words ask for agy, print `codeo: /codeo:setup has no review point; say "claude" or leave the cue out` and stop, before anything else is done.

**Host runtime & plugin root.** This skill runs natively on both Claude Code (`claude` mode) and Antigravity (`agy` mode). On Claude Code, `${CLAUDE_PLUGIN_ROOT}` is set by the host; on `agy`, shell commands do not export `CLAUDE_PLUGIN_ROOT` or `PLUGIN_ROOT`, so resolve the plugin root from the directory two levels above this `SKILL.md` (default `${HOME}/.gemini/config/plugins/codeo`, or via `agy plugin list --json`) and substitute it (or prefix `CLAUDE_PLUGIN_ROOT="<path>"`) wherever `${CLAUDE_PLUGIN_ROOT}` appears below. On `agy`, use native tools (`read_file`, `edit_file`, `write_file`, `run_command`, `invoke_subagent`) in place of Claude tool names (`Read`, `Edit`, `Write`, `Bash`, `Agent`), follow chained skills (including `superpowers:*`) by reading their `SKILL.md` directly instead of calling a `Skill` tool, use `run_command` with `WaitMsBeforeAsync` instead of `run_in_background`, and read host-adapted subagent models from `bash "${CLAUDE_PLUGIN_ROOT}/scripts/host.sh" models`. Single-engine isolation is the default: in `claude` mode, cross-engine `agy` calls require explicit opt-in (`CODEO_CROSS_ENGINE=1` or `"review": {"crossEngine": true}` in `.codeo/config.json`; otherwise `review.sh` exits 16 with the single-engine message), and in `agy` mode `claude` is never invoked or required.

# Setup

Run `bash "${CLAUDE_PLUGIN_ROOT}/scripts/setup.sh"` from the project root. Pass through any `--stack <name>`, `--codename <name>`, `--containers`, or `--github` the engineer gave (`--containers` writes the dev container and sbx sandbox files named from the config; `--github` installs the portable GitHub workflows `ci.yml` and `qc-verdict.yml`, `CODEOWNERS`, `.github/actions-policies/qc-verdict.json`, structured `.github/ISSUE_TEMPLATE/{bug,feature}.yml` forms, and starter `.github/rulesets/*.json`, which can be checked or applied with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/rulesets.sh" --check` / `apply`). The GitHub repository and its `origin` remote must already exist: setup never creates a repository.
Report its output verbatim, then end with the closing block (`${CLAUDE_PLUGIN_ROOT}/docs/handoff.md → Closing block`) and nothing else: the next goal is `/codeo:doctor`. Read the template with the Read tool, not with a Bash command. If it exits non-zero, say so, give the block with the failure as the goal and its fix as the steps, and stop.
