# Issue — Close the #193, #224 and #227 QC leftovers

## Questions

### Q1 — scope and shape
Delegated by `/codeo:triage` run 2026-11-29 (Q1-Q3). The engineer's answer: file one consolidated issue, priority low, leave in the Backlog, no new features.
**Answer:** one issue covering all three dossiers; fix or record as accepted; Backlog.

## Draft

**Title:** Close the #193, #224 and #227 QC leftovers: README and doctor wording, release-docs caveats, meta advice and test gaps
**Type:** none (user-owned repository has no Issue Types) · **Labels:** documentation, priority: low (a rubric `low` line: a follow-up nobody is waiting on)

### Description

Close the non-blocking findings that `/codeo:qc` and `/codeo:implement` left on #193 (doctor/README guards), #224 (the v1.0.12 release documentation) and #227 (the `/codeo:meta` leftovers) and that no issue carries. They are wording slips in README and changelog pages, two untrue caveats or advice lines in `/codeo:meta`, and a few test gaps. Each is fixed or recorded as accepted in one pull request, as #185, #205, #219, #226 and #227 do for earlier workflows.

### Motivation / Context

`/codeo:triage` collected them on 2026-11-29 (run 1, Q1-Q3) and the engineer chose to file them as one issue. Each dossier ended with "Nothing was filed with `/codeo:issue`" and sits on `main` under `.codeo/done/`. None blocks anything; a reader of the README or of `/codeo:meta` can meet a statement that is not true.

### Key Requirements

From #193 (`.codeo/done/193/qc.md` F1-F5):
- `README.md:173` no longer says "the checks that read the config also fail" when `priority-labels` prints nothing and `schema` can report `ok` with an unusable config; the page says what a reader sees (F1).
- `README.md:562` says `skipped: baseBranch is not set` only for a `TODO-set-me` `baseBranch`, and says what a missing `.baseBranch` key prints (F2).
- `tests/fixtures/pipefail-safe/hits.awk` handles, or its header comment states it cannot handle, multi-line quoted strings and heredoc bodies, `|&`, `| command grep -q`, `| sudo grep -q` and `grep -e -q x` (F3).
- `README.md:27` makes clear whose background watch it names, and that it is unavailable when the lock's `host` is `web` (F4); `changelog.d/193.md` or the changelog entry lists the `doctor-skips` check and the new assertions (F5).

From #224 (`.codeo/done/224/qc.md` F6-F9 and `implement.md`'s plan gap):
- `.devcontainer/README.md:106` lists every command that stops at the home directory, including `go` and a sandbox's `done`, or stops saying "every command" (F6).
- `README.md:542-544` names the symptom a host without `jq` meets first (`codeo-root: no installed codeo@codeo … install it or set CODEO_ROOT`), not only the later stop (F7).
- The changelog line for #224 says the error was listing `open` unqualified (F8). The wording on a container's `rm`, `open` and `done` says that a container's `open` always fails with "is a container; open works on sandboxes only" (F9).

From #227 (`.codeo/done/227/qc.md` F2-F5, `implement.md`'s deferred minors):
- The WSL2 LAN-address caveat in `fact_lan`, `README.md` and `.devcontainer/README.md` (~line 198) is true under `networkingMode=mirrored`, or says it holds in NAT mode only (F2).
- `scripts/meta.sh`'s no-record container advice says `devcontainer-start.sh` runs from the clone's root (F3).
- `tests/meta.test.sh` `unreadable_record_says_so` proves something under uid 0, or the gap is recorded as accepted (F4); a test feeds `sbx version` text containing `*` to `ensure_record` in `.sbx/codeo-sandbox.sh`, or the gap is accepted (F5).
- The duplicated footer suffix in `meta.sh`, the `codeo-host.sh` curl line under the tracker heading in `.sbx/README.md`, and the missing caveat on a tunnel address picked through `hostname -I` or on macOS are fixed or recorded as accepted. `tests/meta-skill.test.sh:109`, outside #227's footprint, is noted (F1).

### Acceptance Criteria
- [ ] `README.md:173`, `:562`, `:27` and `:542-544`, `.devcontainer/README.md:106` and the WSL2 sentence match what the code prints, each read against the code.
- [ ] Each finding listed above is fixed or recorded as accepted in the pull request description.
- [ ] `/codeo:meta`'s advice for a container with no record says where to run `devcontainer-start.sh`; a test covers it.
- [ ] `hits.awk`'s header states what it cannot detect, or a test covers each form named in F3.
- [ ] `bash tests/readme.test.sh` and `bash tests/run.sh` pass.

### Out of Scope
- Container ownership and naming (#199), the #207 and #217 leftovers (#226), the #204, #206, #195, #181 and #213 leftovers (#219), CI flakes (#220).
- New `/codeo:meta` facts or new host probes.

### Reference
`.codeo/intake/triage/2026-11-29.md` Q1-Q3 on `codeo/intake`; `.codeo/done/193/qc.md`, `.codeo/done/224/qc.md` and `implement.md`, `.codeo/done/227/qc.md` and `implement.md` on `main`. Siblings: #185, #205, #219, #226, #227.

## Outcome

## Log

- 2026-11-29 — draft written, awaiting approval at the review gate
