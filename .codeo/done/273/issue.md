# Issue #273 — issue

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/273 |
| Updated | 2026-12-02 |

## Where this stands

Filed as a follow-up to #271. No open questions.

## Draft

### Description

`codeo-container.sh` builds from `<repo_url>#main:.devcontainer`, the remote, unless `CODEO_CONTEXT` is set. So a rebuild can use a Dockerfile other than the one in the checkout the engineer is looking at. That is one of the paths that left `codeo-home` without `python3`.

### Motivation / Context

The Dockerfile the engineer reads and edits should be the one a rebuild uses. Today, which Dockerfile a build uses depends on the remote, the ref and the environment.

### Key Requirements

- When the script runs from, or is pointed at, a codeo clone that has `.devcontainer/Dockerfile`, that directory is the default build context.
- Without such a clone, the remote is used as before.
- `CODEO_CONTEXT` still overrides both.
- The build says which source it used.

### Acceptance Criteria

- [ ] Rebuilding inside a clone with an edited Dockerfile uses the edited file.
- [ ] With no clone, the build uses the remote and the output says so.
- [ ] `CODEO_CONTEXT` wins when set.
- [ ] README and `--help` describe the order of the three sources.

### Out of Scope

- Labels and drift checks (#271).
- Changing which ref the remote default points at.

### Reference

- #271, #252, `.devcontainer/codeo-container.sh`

## Outcome

Filed as #273.

## Log

- 2026-12-02 — drafted and filed
