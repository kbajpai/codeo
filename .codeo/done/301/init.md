# Issue #301 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/301 |
| Branch | `docs/301-document-every-codeo-variable-code` |
| Owner | kbajpai |
| Updated | 2026-12-07 |

## Where this stands



## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/301 — Document every `CODEO_*` variable the code reads, and add a test that catches a missing one |
| State | open · labels `documentation`, `priority: low` |
| Branch | `docs/301-document-every-codeo-variable-code` off `main` at `472c62d` |
| Board | Ready → In progress |

**Problem.** Several `CODEO_*` variables the code reads are missing from the places a user looks: `CODEO_SERVE_HOME` and `CODEO_SERVE_PORT` from `codeo serve --help` and `codeo.1`, `CODEO_SERVE_DIR` from `docs/` and `.devcontainer/README.md`, and five more (`CODEO_PLUGIN_URL`, `CODEO_PLUGIN_BASE`, `CODEO_ASSUME_YES`, `CODEO_NO_MAN_PAGE`, `CODEO_INIT_FETCHED`) from docs and README. `tests/manpage.test.sh` checks the man page only against `--help`, so nothing catches it. Fix the docs, classify each leftover variable as user-facing or internal, and add a test that fails on an undocumented, non-allowlisted variable.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] `codeo serve --help` lists `CODEO_SERVE_HOME` and `CODEO_SERVE_PORT` under ENVIRONMENT.
- [ ] `codeo.1` lists the same two variables, and `tests/manpage.test.sh` passes.
- [ ] `CODEO_SERVE_DIR` appears in `docs/` and `.devcontainer/README.md`.
- [ ] Each of `CODEO_PLUGIN_URL`, `CODEO_PLUGIN_BASE`, `CODEO_ASSUME_YES`, `CODEO_NO_MAN_PAGE` and `CODEO_INIT_FETCHED` is either documented or on the allowlist with a reason.
- [ ] A new test fails when a `CODEO_*` variable read in the code is in neither the docs nor the allowlist. It passes on the fixed tree. A temporarily added undocumented variable makes it fail.
- [ ] The existing doc-drift tests still pass.

**Out of scope.** Rewriting or restructuring the docs beyond these variables; documenting variables that code only sets and never reads.

**Open at intake.** Which of the five leftover variables are user-facing (document) and which internal (allowlist) — for `/codeo:plan`.

## Log

- 2026-12-07 — initialized: branch docs/301-document-every-codeo-variable-code off main at 472c62d · cost: unavailable
