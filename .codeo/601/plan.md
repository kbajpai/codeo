# Plan — Issue #601

## Outcome

Approved plan saved at `docs/plans/601-serve-hosts-status-table.md` (autonomous `/goal` execution).
Adds read-only `info` request to `codeo-serve.sh` (with `ping` fallback for older workers), parallel serve-key probing and aligned status table in `codeo-pool.sh hosts` (plus `--plain`), `--plain` dispatch in `codeo`, #597-style TTY stderr spinner, docs/man page updates, and full bash 3.2 + Linux/macOS tests.
