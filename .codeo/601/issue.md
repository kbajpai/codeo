# Issue #601: Show a status table of pool hosts in `codeo serve hosts`

- URL: https://github.com/kbajpai/codeo/issues/601
- Goal:
  - Default `codeo serve hosts` on a controller prints an aligned status table (`HOST`, `TARGET`, `ROLE`, `STATUS`, `DOCKER`, `CONTAINERS`, `PLATFORM`, `CODEO`) with `local` first.
  - `codeo serve hosts --plain` prints today's plain lines without probing.
  - Probe all hosts in parallel via the `codeo-serve` key on the controller's serve volume (never calling `gh`, never using the engineer's own SSH login), each bounded by `CODEO_POOL_TIMEOUT`.
  - Add read-only `info` request to `codeo-serve.sh request` with automatic fallback to `ping` for older workers.
  - Graceful fallback when controller cannot use the serve key (lists every configured host as `unprobed` with the reason, exits 0).
  - #597-style spinner on TTY stderr while probing (`NO_COLOR`, `CODEO_PROGRESS=0|1`, clean non-TTY stderr, stdout holds only table or plain lines).
  - Bash 3.2-compatible `codeo-pool.sh` and `codeo-serve.sh`; refused on worker; empty on unconfigured host; never calls `gh` or mutates pool.
