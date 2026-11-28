# Issue #227 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/227 |
| Branch | `chore/227-close-223-qc-leftovers-untrue` |
| Updated | 2026-11-28 |

## Where this stands

Round 1. Tasks 1-9 are built, reviewed and pushed (head `0b852fe`); Task 9 took two fix rounds. The final whole-branch review found nothing Critical or Important. `bash tests/run.sh` passes at head and `bash scripts/containers.sh --check` is clean. Task 10 (the real-Mac check) runs on the engineer's host and is open as Q2; Task 11's checks were run (below). Next: the engineer answers Q2, then `/codeo:implement` again to settle it and write the outcome.

## Questions

### Q1 — #193 overlaps on `glob:README.md`: how to proceed?

**Why it matters:** #193 (branch `docs/193-close-179-182-qc-leftovers`, assignee kbajpai, at step plan, waiting for `/codeo:implement`) now has a footprint, and it lists `README.md`; so does this plan (Task 9 rewrites the "The host record" paragraph, ~line 294). #193's own plan already answered *beside #227 — README.md, in different passages* (its Q2) and says its README edits are at `:27`, `:173`, `:524`, `:562` and `:658`, none in the host-record paragraph. *Proceed and coordinate* builds as planned and the second to merge rebases over edits in different passages. *Sequence after #193* holds Task 9's README edit (and so the hand-off) until #193 merges. *Re-scope* drops the `README.md` half of Task 9, which leaves the host-record paragraph untrue, so it is not recommended.

**Options:** proceed and coordinate (recommended) · sequence after #193 · re-scope.

**Answer:**
Proceed and coordinate. (The engineer's reply in the conversation, 2026-11-28: "Go with your pick", taking the recommended option.)

### Q2 — Task 10: the real-Mac check, three commands on your Mac

**Why it matters:** the macOS parsers (`scutil`, `sw_vers`, `sysctl`, `route -n get default`, `ipconfig getifaddr`, `networksetup`), bash 3.2 and `sbx version` have only run against stubs. If the real output contradicts a parser, this round fixes it with a test before the pull request; otherwise the output is recorded and the outcome says the check passed. The end-to-end route (`codeo update`, `codeo home --rebuild`, `/codeo:meta`) needs a release that carries these scripts, so it stays a post-release check named in the pull request.

Run these three, one at a time, in a folder on your Mac (the branch is pushed; each is one line that bash, zsh, PowerShell or cmd passes through unchanged):

1. `curl -fsSL -o codeo-host-227.sh https://raw.githubusercontent.com/kbajpai/codeo/chore/227-close-223-qc-leftovers-untrue/.devcontainer/codeo-host.sh` — expected: no output.
2. `/bin/bash codeo-host-227.sh capture --name probe --image probe --source host-command` — expected: exit 0 and 13 `key=value` lines under a `#` comment, read against the Mac: `host_name` is its computer name, `host_os` starts `macOS`, `host_memory` is the installed GiB, `lan_ip` is the Wi-Fi or Ethernet address (bare when `route -n get default` names its interface), `wifi` is the network name or an `unknown:` that does not claim the Mac is offline.
3. `sbx version` — expected: a line shaped `sbx version v<x.y.z> <hash>`, which the launcher records as `sbx v<x.y.z>`.

Paste the three outputs under **Answer:** (or say "skip" to record the gap as accepted).

**Options:** run and paste the outputs (recommended) · skip, record the gap as accepted.

**Answer:**

## Notes

- Deviations and deferrals so far, for the outcome: `tests/meta-skill.test.sh` (one pin, commit `0b852fe`) is **outside the plan's footprint** — the plan's Task 9 ran only the readme, skills-doc, changelog and containers tests, and the whole suite showed this pin stale after Task 4 added the tunnel interfaces to the skip list; `/codeo:qc`'s verdict check will flag it and the fix is one path added to `files:` by `/codeo:plan`. `tests/cmd-mode.test.sh` is in the footprint and was not changed. Deferred minors the final review judged fine to defer: the duplicated footer suffix in `meta.sh`; an unquoted `set -- $rec_engine` in `ensure_record` (a `*` in `sbx version` text could glob); a tunnel address picked through `hostname -I` or on macOS carries no caveat (stated in the docs as Linux with `ip` only); the `unreadable_record_says_so` case returns early as root; the `codeo-host.sh` curl line sits under the tracker heading in `.sbx/README.md`.
- `overlap.sh 227` (2026-11-28) (2026-11-28): `193	glob:README.md`. #220 has no footprint and no changed path.
- No invariants, no shared environment, no `wiki` module; the `shell` suite's build is `true`.

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-11-28 — Q1 raised · cost: 0m · sonnet-5-5 14k in + 829k cached / 2k out
- 2026-11-28 — implemented tasks 1-9 (Task 9: two fix rounds), final review clean; Task 10 (real Mac) open as Q2 · cost: 28m · sonnet-5-5 906k in + 27.1M cached / 148k out
