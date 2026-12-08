# Issue #291 — issue

Filed from `/codeo:triage` 2026-12-06 (consolidated from several questions; the engineer chose "go with your picks & file them"), no question pass beyond that. Body:

### Description

Fix the findings left open by the host launch service (#267) and the host pool (#268): bugs in key handling, ownership and lookup, a possible indefinite hang, and wrong docs.

### Motivation / Context

#267's last QC round (7) carries findings "never fixed" since round 1; #268's `close.md` says "Later work, no issue yet … the non-blocking findings F2–F44 listed in `qc.md`". Two were rated Important by the reviewer: #267 F34 (no automated test that a caller without the key is refused) and the hang in #268 F39.

### Key Requirements

**#267 host service**
- `drop_line` keeps a symlinked `authorized_keys` a symlink and keeps its mode (F20).
- Two installs with the same codename and owner but different `CODEO_HOME` do not share a volume or overwrite each other's key (F25).
- Concurrent `start` requests for one issue do not race at the container-name conflict (F31, e.g. a per-issue lock).
- A test shows a caller without the key is refused (F34).
- The WSL message is right (`uname -s` is `Linux` there) (F41); a network or credential failure of `git ls-remote` or the fetch is not reported as a refusal (F22); a timed-out first start that is still building does not read as "missing" (F42); `status` finds a legacy `codeo-<N>` (F44); a failed download of `codeo-serve.sh` does not hard-fail commands that do not use it (F45).
- Decide the key line's `from=<docker bridge subnet>` restriction (F4), the hard-coded `chown 1000:1000` against `USER_UID` (round 1 F8), and `lock_taken` checking that `.codeo/active` names issue N (round 1 F9).
- Doc corrections: README:362 (legacy rebuild image is `codeo-dev:codeo-home`), `codeo serve` help and man page ("run `codeo home --rebuild`" for a home container without the mount), `docs/updating.md` size totals (6 files = 199.7 kB, not 184.5 kB), README on `gh` working under `sshd` before the first start, and the "not on origin" message for a private repo failing under `sshd` (F46–F50).

**#268 host pool**
- A pool host whose sshd answers but whose Docker hangs does not hold `/codeo:init`'s start or `codeo shell|rm` indefinitely; the exit-5 message names the `--sandbox` way forward (F39, F42).
- One host answering `serve: refused` does not end the whole start (F22); one host whose `serve.conf` fails validation is skipped, not fatal (F16).
- Owner and legacy lookups agree: `local_has` and `codeo` derive the owner the same way; a legacy `codeo-<N>` of another owner is not counted as held here; `holds` and `local_has` look for the same names (F4, F26, F30, F32, F34).
- Remote `codeo rm` finds `docker` when its directory is set only in the login shell's profile (OrbStack, Colima) (F43).
- `codeo update --version <older tag>` does not die for a tag with no `codeo-pool.sh` (F10/F44); the README says what it does.
- `cmd_add` refuses an address and port already in the pool under another name (F33); `deauthorize` removes the host's pool name from `serve.conf`, `add` guards the missing trailing newline (F23); a WSL2 host enrolled with `authorize` gets the Docker Desktop warning (F24); `platform()` stops reporting WSL1 as `wsl2` (F9); every new `install` no longer writes a `local` line that forces the pool path (F2).
- README corrections F16, F36, F37, F38 (holder flowchart omits the local sandbox; `--force` only removes a leftover with `--container`; a tracking comment can name the holder).
- Tests: `tests/serve.test.sh` passes where `hostname` is absent (F40); `serve-portable.test.sh` does not pass unchecked when `pgrep` is absent; `codeo-pool.test.sh:393`'s name matches its assertion; the temp file `.holder-err.XXXXXX` is cleaned on interrupt (F41, F42).

### Acceptance Criteria

- [ ] A pool host whose Docker never answers is abandoned within a stated timeout, and the start continues with the next host.
- [ ] A test refuses a caller without the key.
- [ ] `drop_line` on a symlinked `authorized_keys` leaves the symlink in place.
- [ ] Two same-codename installs with different `CODEO_HOME` keep separate keys.
- [ ] `codeo rm N` for a container held here and for one on a pool host reaches the right holder, including a legacy-named one.
- [ ] The doc corrections listed are made and `bash tests/run.sh` passes on a host without `hostname` and `pgrep`.

### Out of Scope

The live checks on a real Linux, macOS and WSL2 host (tracked in the live-checks issue filed alongside this one). Non-atomic `write_conf`, no lock on concurrent `add`, and sequential `status` calls (deliberately left in #268's task reviews).

### Reference

Surfaced by `/codeo:triage` 2026-12-06 Q4, Q5. Sources: `origin/main:.codeo/done/267/{qc,implement}.md` and `.codeo/done/268/{qc,implement,close}.md`. Large: `/codeo:plan` may split it into the #267 half and the #268 half.

## Outcome

Filed as #291, board Backlog.
