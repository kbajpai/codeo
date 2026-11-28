# Issue #227 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/227 |
| Branch | `chore/227-close-223-qc-leftovers-untrue` |
| Updated | 2026-11-28 |

## Where this stands

Round 1, finished: clear. The build passes, the whole `shell` suite passes, all eight acceptance criteria are met and no finding is blocking. Five non-blocking findings (F1-F5) are recorded; none is open as a question.

## Questions

None.

## Notes

Reviewer: opus (`models.reviewer`), description `QC review: …`, handed the acceptance criteria and the issue's requirement list only, not `implement.md`. No `.invariants`, no shared environment, no `wiki` module and no overlay rules (`invariants-extra`, `wiki-rules` both exit 3), so step 9 and the rules half of step 6 do not apply.

## Outcome

### Round 1 — 2026-11-28

Graded base: ca8683f9c24fba677f5f05ecdc2979f5fcf893f1

**Commands run, real output.**
- `sync-main.sh --abort-on-conflict` → `sync-main: the branch already contains origin/main` (exit 0); `overlap.sh 227` → nothing (exit 0), after #193 (`README.md`) and #220 (`tests/cmd-mode.test.sh`, `tests/devcontainer.test.sh`) were answered *proceed and coordinate* in `implement.md` Q1 and Q3.
- `git diff origin/main...HEAD --stat` → 24 files changed, 1019 insertions(+), 81 deletions(-).
- `scope.sh origin/main HEAD` → `scope: suite shell needed for unclassified paths:` (`.codeo/227/*`, `README.md`, `changelog.d/227.md`, the three `templates/containers/...` files) then `suite.shell=true` (exit 0). No `deploy=` line: no environment is configured.
- Build: the `shell` suite's build is `true` → exit 0 (`build rc=0`).
- Test: `bash tests/run.sh` (the `shell` suite's whole `test`, run whole) → `all cases passed`, `suite rc=0`, real 1m9.124s, at head `ac6606e`. `bash scripts/containers.sh --check` → no line other than `containers: ok …`; `cmp` of `.devcontainer/codeo-host.sh` and its template → identical.
- By hand: `meta.sh` on a late record (`after_creation=yes`) → first line `Host record, written after this container was created`, `Recorded by: the codeo host command`, last line `This is a snapshot taken when the record was written, after the container was created, not a live reading. Most likely stale: LAN IP, Wi-Fi, …`. `meta.sh` with no record and no marker → `No host record: no record, sandbox marker, /.dockerenv or /run/.containerenv was found here, so this does not look like a codeo container or sandbox. … codeo issue <N> --sandbox on the host writes its record.`; with a `/.dockerenv` and no record → `No host record: this container has none. If a codeo command started it, run codeo shell <N> (an issue container) or codeo home (the home container) on the host to write one (…); if VS Code started it, run bash .devcontainer/scripts/devcontainer-start.sh in it.`
- Scan of the lines the diff added to `README.md`, `.devcontainer/README.md`, `.sbx/README.md` and `docs/skills.md` for `now`, `no longer` and issue numbers → none (the changelog fragment names `#227` and "no longer", as a fragment does).
- `overlap.sh --outside 227` → `tests/meta-skill.test.sh` (exit 0). `plan.md` has no `### Round 2`, so this is not blocking by rule.

**Criteria.**

| Criterion | Verdict | Settled by |
|---|---|---|
| `/codeo:meta` on a record with `after_creation=yes` prints a heading and footer that say it was recorded after the container was created; a test covers it | met | `tests/meta.test.sh` `late_record_heading_and_footer_say_after_creation`, `timely_record_still_says_created_by`; the by-hand run above |
| A host with `nmcli` and no active Wi-Fi network, and a macOS "not associated" reply, each record a true reason; a test covers each | met | `tests/host.test.sh` `t_nmcli_lists_networks_but_none_active`, `t_nmcli_with_iwgetid_silent_names_both`; `t_not_associated_asserts_nothing`, `t_wifi_not_associated_reads_not_connected` (the macOS reason was already true at the base) |
| A public address, a `172.18.x` bridge address and a WSL1 host are not recorded as a LAN IP or as WSL2 without a caveat; a test covers each | met | `tests/host.test.sh` `t_public_address_is_not_recorded`; `t_hostname_i_bridge_range_pick_has_a_caveat`, `t_no_route_skips_bridge_interfaces`; `t_wsl1_is_not_called_wsl2`, `t_wsl2_address_and_memory_carry_the_vm_caveat` |
| `meta.sh`'s advice and "not a container" text are right for an sbx sandbox and for a VS Code container whose placeholder write failed | met | `tests/meta.test.sh` `no_record_in_a_sandbox_names_issue_sandbox`, `no_record_text_never_claims_a_sandbox_is_not_a_container`, `no_record_in_a_container_says_created_before`; the by-hand run above |
| A test runs a real `codeo-host.sh capture` into `meta.sh` and passes | met | `tests/meta.test.sh` `real_capture_round_trips_through_the_display`, which also proves its own guard |
| The role-guard comment, `containers.sh` header and `docs/skills.md` statements listed above match the code | met | `.devcontainer/scripts/role.sh:29` ("doctor, meta and setup are not guarded"), `scripts/containers.sh:13` (lists `codeo-host.sh`), `docs/skills.md` (`meta` section and flowchart), each read against `meta.sh` and the scripts |
| Each finding listed above is fixed or recorded as accepted in the pull request description, including the real-Mac check | met — the plan's ledger (`docs/plans/2026-11-28-close-223-qc-leftovers-227.md`) and `implement.md`'s outcome give every finding F1-F27 and the minors a disposition, and `implement.md` Q2 holds the real-Mac check; the pull request description that must carry them does not exist yet and is `/codeo:close`'s to write | the plan's findings ledger; `implement.md` `## Outcome`; the reviewer checked each disposition against `.codeo/done/223/qc.md` |
| `bash tests/readme.test.sh` and `bash tests/run.sh` pass | met | `bash tests/run.sh` printed `all cases passed` (rc 0), which includes `readme.test.sh`; `bash tests/readme.test.sh` printed `all cases passed` |

**Documentation.** The pages the plan named were changed and read against the code: `README.md` (the host-record paragraph only), `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md` (the `meta` section; the flowchart lost its two bare nodes), `changelog.d/227.md`, and `scripts/containers.sh`'s header. They are present tense with no issue numbers in prose. The Opus reviewer read each rewritten sentence against the code and found none the code contradicts; one sentence is true only in NAT mode (F2).

**Findings.**
- **F1 — non-blocking — `/codeo:plan`'s.** `tests/meta-skill.test.sh` (one needle at `:109`, commit `0b852fe`) is outside the plan's footprint: `overlap.sh --outside 227` prints it. The work needs the file — a pin there checked the README sentence that Task 4's tunnel-interface skip made untrue — and the footprint left it out, so only a plan round can add the path to `files:`. The plan is on its first round, so this does not block.
- **F2 — non-blocking — `/codeo:implement`'s.** Under WSL2 `networkingMode=mirrored` (WSL 2.0 and later) the recorded address is the Windows machine's own, yet `fact_lan` appends `(WSL2 VM, <distro>)` to every WSL2 address and `README.md` and `.devcontainer/README.md` (~line 198) say the address "is the WSL VM's, not the Windows machine's". Memory is still the VM's, so that caveat is right. Cause: the plan fixed the caveat per WSL2 without reading the networking mode; the code does what the plan says, so the fix is a wording change ("in NAT mode") or a softer caveat.
- **F3 — non-blocking — `/codeo:implement`'s.** `scripts/meta.sh`'s no-record container line says to "run bash .devcontainer/scripts/devcontainer-start.sh in it", a path relative to the clone's root, while `meta.sh` runs from anywhere; a user in another folder gets "no such file". Saying "from the clone's root" would be true.
- **F4 — non-blocking.** `tests/meta.test.sh` `unreadable_record_says_so` returns early under uid 0, so in a root container it proves nothing; `implement.md` records it as deferred. It belongs in the pull request's accepted list.
- **F5 — non-blocking.** No test feeds `sbx version` text containing `*`, so the new no-glob split in `.sbx/codeo-sandbox.sh` `ensure_record` is correct by reading only; `implement.md` records it as deferred.
- Declined to judge by the reviewer, and agreed: WSL2 CPU count carries no caveat; a Docker bridge in 192.168/16 or 10/8 gets no `hostname -I` caveat; Podman bridges are not in the skip list; `nmcli` under a non-English locale predates the change; a tunnel address picked on macOS or through `hostname -I` has no caveat (the docs say Linux with `ip`); `sed -i` in `tests/meta.test.sh` is GNU-only, as `base-moved.test.sh` already is.
- Nothing was filed with `/codeo:issue`.

**Routing.** No finding is blocking. All eight acceptance criteria are met on this pass's evidence, the build and the whole suite pass, and the real-Mac check was run by the engineer and its one contradiction fixed. For the pull request: it should list as accepted the four leftovers of `plan.md` Q3 and the CRLF-edited placeholder, the minors deferred in `implement.md` plus F2-F5 above, and name `codeo update`, then `codeo home --rebuild`, then `/codeo:meta` as the post-release check; F1 means the plan's footprint is one path short, which `/codeo:close` may carry as a known note.

**Verdict: clear — forward to `/codeo:close`.**

## Log
- 2026-11-28 — qc round 1: build and suite clear, no blocking finding, forward to /codeo:close · cost: 6m · opus-5-5 463k in + 5.1M cached / 22k out · sonnet-5-5 373k in + 424k cached / 6k out
