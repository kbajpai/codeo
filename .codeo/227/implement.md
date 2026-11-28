# Issue #227 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/227 |
| Branch | `chore/227-close-223-qc-leftovers-untrue` |
| Updated | 2026-11-28 |

## Where this stands

Round 1, finished. All eleven tasks of the plan are done: Tasks 1-9 built and reviewed, Task 10 (the real-Mac check) run by the engineer and its one finding fixed, Task 11's checks run. The build passes and the whole `shell` suite passes. Nothing is open. Next: `/codeo:qc`.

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
Run, with outputs pasted in the conversation (the engineer, 2026-11-28; the Mac is a Mac Studio, `kbajpai@studio`, over a terminal).

1. `curl … -o codeo-host-227.sh …` printed nothing (done).
2. `/bin/bash codeo-host-227.sh capture --name probe --image probe --source host-command` (macOS `/bin/bash`, 3.2) printed the comment line and 13 keys: `captured=2026-11-28T23:41:40Z`, `source=host-command`, `container=probe`, `image=probe`, `host_name=studio`, `host_user=kbajpai`, `host_os=macOS 27.2.1`, `host_arch=arm64`, `host_cpus=18`, `host_memory=64 GiB`, `engine=Docker Desktop 4.100.1 (247138) 29.9.3`, `lan_ip=192.168.86.50` (bare: the default route named its interface), `wifi=unknown: macOS did not report a Wi-Fi network name (not connected, or the name is withheld without Location Services permission)`. Every value is consistent with the Mac; no parser was contradicted.
3. `sbx version` printed a blank line, then `  sbx version v0.54.1 3df896d5784200e8dfe6dca28ebd7102fe064169` (two leading spaces). **This contradicts the launcher's parser**: `ensure_record` keeps only the text before the first newline (`.sbx/codeo-sandbox.sh:213`), which is empty here, so the engine would be recorded as `sbx` with no version. Fixed in this round with a test whose stub reproduces the real output (leading blank line and indentation).

### Q3 — #220 overlaps on `glob:tests/cmd-mode.test.sh`, `glob:tests/devcontainer.test.sh` and `tests/devcontainer.test.sh`: how to proceed?

**Why it matters:** `overlap.sh 227` printed those three for #220 (branch `fix/220-make-shell-tests-deterministic-under`, assignee kbajpai, step plan, waiting for `/codeo:implement`) after it pushed its footprint. This round changed `tests/devcontainer.test.sh` (Task 8's placeholder cases) and `tests/cmd-mode.test.sh` is in this plan's footprint but unchanged. #220 rewrites `| grep -q` pipelines in both files and recorded *beside #227* in its own plan (its Q5). *Proceed and coordinate* leaves both as they are; the second to merge rebases over edits in different parts of the files. *Sequence after #220* holds the hand-off until #220 merges. *Re-scope* drops Task 8's test changes.

**Options:** proceed and coordinate (recommended) · sequence after #220 · re-scope.

**Answer:**
Proceed and coordinate. (The engineer, through the question tool, 2026-11-28.)

## Notes

- Deviations and deferrals, for the outcome: `tests/meta-skill.test.sh` (one pin, commit `0b852fe`) is **outside the plan's footprint** — the plan's Task 9 ran only the readme, skills-doc, changelog and containers tests, and the whole suite showed this pin stale after Task 4 added the tunnel interfaces to the skip list; `/codeo:qc`'s verdict check will flag it and the fix is one path added to `files:` by `/codeo:plan`. `tests/cmd-mode.test.sh` is in the footprint and was not changed. Deferred minors the final review judged fine to defer: the duplicated footer suffix in `meta.sh`; a tunnel address picked through `hostname -I` or on macOS carries no caveat (stated in the docs as Linux with `ip` only); the `unreadable_record_says_so` case returns early as root; the `codeo-host.sh` curl line sits under the tracker heading in `.sbx/README.md`; no test feeds `sbx version` text containing `*`. (The unquoted `set -- $rec_engine` glob minor is fixed in `550e46a`.)
- `overlap.sh 227` (2026-11-28): `193	glob:README.md` (Q1) and, after #220 pushed its footprint, `220	glob:tests/cmd-mode.test.sh`, `220	glob:tests/devcontainer.test.sh`, `220	tests/devcontainer.test.sh` (Q3). `overlap.sh --outside 227` prints `tests/meta-skill.test.sh` only.
- No invariants, no shared environment, no `wiki` module; the `shell` suite's build is `true`.

## Outcome

Plan: `docs/plans/2026-11-28-close-223-qc-leftovers-227.md` (committed in f33cd1a). The base branch was already merged in (`sync-main.sh`: nothing to merge). Q1 (#193) and Q3 (#220) were answered *proceed and coordinate*.

**Built (every task test-first; each reviewed by a fresh reviewer on `models.subagent`, sonnet).**
- Task 1 `scripts/meta.sh`: a late record's heading and footer say it was written after the container was created; the container no-record line gives both the codeo-command and the VS Code advice; the neither-marker line no longer says "not a container" flatly and names `codeo issue <N> --sandbox`; CRLF records print clean; an unreadable record has its own line. (`89875fa`)
- Task 2 `codeo-host.sh`: `probe` treats a non-zero exit with output as `unknown: <cmd> failed`; macOS memory rounds like Linux; the empty-PATH comment is true. (`c2cc36f`)
- Task 3: `nmcli` listing networks with none active reads `nmcli reported no active Wi-Fi network` (only when `iwgetid` is absent). (`1e4d9e1`)
- Task 4: the LAN address carries a parenthesised caveat — tunnel default route (Linux with `ip`), a `hostname -I` pick in 172.16/12, the macOS en0/en1 fallback; tunnel interfaces are skipped in the `ip -o -4 addr` pass; `lan_note` is the one helper. (`00d30cc`)
- Task 5: WSL1 is labelled `(WSL1, <distro>)`; a WSL2 address and memory carry `(WSL2 VM, <distro>)`, last in the stack. (`d4e8e6a`)
- Task 6 `.sbx/codeo-sandbox.sh` (+ template): the engine reads `sbx v0.54.1`. The real-Mac check later found that real `sbx version` prints a blank first line and indents the text, which the first fix lost; `550e46a` takes the first non-blank line and splits with globbing off. (`be39b6e`, `550e46a`)
- Task 7 `codeo-container.sh` (+ template): a late record's image is read with `docker inspect`, else `unknown: the image was not read from the container`; the test stubs no longer save a record on a failed write. (`cebd408`)
- Task 8 `devcontainer-start.sh`: the VS Code placeholder's `container=` is `unknown: not known inside the container (clone folder <name>)`; the 3b' comment is three paragraphs. (`f554e8f`)
- Task 9 documentation and comments (below). (`c2e12de`, `e33c0f0`, `0b852fe`)
- Task 10 the real-Mac check: run by the engineer on a Mac Studio (macOS 27.2.1, `/bin/bash` 3.2): the capture printed all 13 keys with true values and a bare `lan_ip`; `sbx version`'s blank first line was the one contradiction, fixed. Recorded in Q2.
- Task 11: `bash scripts/containers.sh --check` prints only `ok` lines; `bash tests/readme.test.sh` passes; `bash tests/run.sh` passes at `550e46a`.

**Documentation changed.** `README.md` (only "The host record" paragraph), `.devcontainer/README.md`, `.sbx/README.md`, `docs/skills.md` (the `meta` section; the flowchart lost its two bare nodes), `changelog.d/227.md`, and the header comment of `scripts/containers.sh`. No wiki module. The Mermaid diagram in `.devcontainer/README.md` is unchanged (call order did not move).

**Build.** The `shell` suite's build command is `true`: exit 0. For the engineer's information, at head `550e46a` the whole `bash tests/run.sh` printed `all cases passed`; grading it is `/codeo:qc`'s.

**Deviations from the plan.**
- `tests/meta-skill.test.sh` is **not in the plan's footprint**: one needle (`:109`) pinned the old README skip-list sentence and went stale when Task 4 added the tunnel interfaces; `overlap.sh --outside 227` prints it. The footprint is `plan.md`'s, so it is left as is here; `/codeo:qc`'s verdict check will flag it, and the fix is one path added to `files:` by `/codeo:plan`.
- Task 9 took two fix rounds: the first reworded two sentences the code contradicted (the `nmcli` reason holds only without `iwgetid`; the tunnel caveat is Linux-with-`ip` only; the code stays as planned, a ruling); the second fixed the stale pin above.
- Task 6 changed twice (see above); the second change came from real hardware, not from review.
- Left alone on purpose, per the plan: an IPv4-mapped IPv6 address, a leading-zero octet, a Wi-Fi name containing "redacted", an unmarked sandbox (reworded only), a CRLF-edited placeholder. The deferred minors are listed under `## Notes`.
- Not verified here: `codeo update`, `codeo home --rebuild` and `/codeo:meta` end to end (they need a release carrying these scripts, so the pull request names them as the post-release check); a real Linux `nmcli`, WSL1 and WSL2, a real `docker inspect` of a late container; on the Mac the Wi-Fi name read unknown (the Mac may be on Ethernet, or macOS withheld the name) and `host_name` read `studio` (the hostname; the ComputerName was not compared).

## Log

- 2026-11-28 — Q1 raised · cost: 0m · sonnet-5-5 14k in + 829k cached / 2k out
- 2026-11-28 — implemented tasks 1-9 (Task 9: two fix rounds), final review clean; Task 10 (real Mac) open as Q2 · cost: 28m · sonnet-5-5 906k in + 27.1M cached / 148k out
- 2026-11-28 — implemented: all eleven tasks (Task 6 fixed after the real-Mac check, Task 9 two fix rounds), final review clean · cost: 56m · sonnet-5-5 1M in + 33.2M cached / 167k out
