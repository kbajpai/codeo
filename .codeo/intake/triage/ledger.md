| Fingerprint | Item | Decision | Date |
|---|---|---|---|
| `branch:claude/optimistic-sagan-liihyr` | Pushed, no PR, last commit 2026-11-07 (1c98bdb, skills lint pipe-timing fix; partly overlaps #30) | resume | 2026-11-07 |
| `doc:README.md:six-steps-vs-seven-skills` | fixed on `main` | already #34 | 2026-11-08 |
| `doc:README.md:setup-docs-plans` | fixed on `main` | already #34 | 2026-11-08 |
| `doc:README.md:doctor-checks` | fixed on `main` | already #34 | 2026-11-08 |
| `issue:36` | Open, no branch or PR, not on the board (Status `none`): "Add a dev container so codeo is developed inside its own image" | ready | 2026-11-07 |
| `triage:2026-11-07-4:board-ready-key` | `board.sh set <N> ready` rejects the lowercase key without `board.statuses` | filed #39 | 2026-11-08 |
| `qc:36:N2` | `plugins.sh` compares only `plugin.ref`, not `plugin.repo` | filed #40 | 2026-11-08 |
| `qc:36:N1-N3-N5-N6` | Small `devcontainer-start.sh` / `devcontainer.json` fixes | filed #40 | 2026-11-08 |
| `qc:36:N7` | Re-planned footprint should be the union, not the replacement | filed #39 | 2026-11-08 |
| `qc:36:F4` | `plugin` config key missing from `lib/env.sh` key reference | filed #40 | 2026-11-08 |
| `qc:36:F3` | Claude login and plugins don't survive a container rebuild | filed #40 (optional requirement) | 2026-11-08 |
| `qc:34:F2-F5` | `docs/skills.md` inaccuracies and guard nits | filed #41 | 2026-11-08 |
| `issue:39` | Filed 2026-11-08, no branch, board Status `Ready` | ready | 2026-11-08 |
| `issue:40` | Filed 2026-11-08, no branch, board Status `Backlog` | leave in the backlog | 2026-11-08 |
| `issue:41` | Filed 2026-11-08, no branch, board Status `Backlog` | leave in the backlog | 2026-11-08 |
| `qc:39:F1-F3` | Re-planned footprint rule has no mechanical check; plan skill sub-steps 2/4 contradict | filed #43 | 2026-11-08 |
| `qc:39:F4-F5-F7` | `board.sh set` messages, test gaps, 50-item lookup limit | filed #43 | 2026-11-08 |
| `qc:39:F2-F6-F8` | Stale wording in CHANGELOG, `lib/env.sh`, triage skill, handoff/dossier docs | filed #43 | 2026-11-08 |
| `issue:43` | Filed 2026-11-08, no branch, board Status `Backlog` | leave in the backlog | 2026-11-08 |
| `issue:44` | Filed 2026-11-08, no branch, board Status `none` | ready | 2026-11-08 |
| `issue:45` | Filed 2026-11-08, no branch, board Status `none`; depends on #44 | ready | 2026-11-08 |
| `qc:44:F1-F7` | Misleading `claude auth login` TODO when an auth env var is set; plus six edge cases in `devcontainer-start.sh` / `window-title.sh` | filed #47 | 2026-11-08 |
| `implement:44:left-unfixed-minors` | Temp file mode, stray `.tmp`, missing stdout assertion | filed #47 | 2026-11-08 |
| `issue:47` | Filed 2026-11-08, no branch, board Status `none` | ready | 2026-11-08 |
| `doc:issue-bodies:private-name-44-45` | #44 and #45 bodies still name the private reference project | engineer will edit | 2026-11-08 |
| `qc:45:F1-F2` | Hook command unguarded against a missing `session-title.sh`; changelog says "every" session | folded into #47 | 2026-11-09 |
| `implement:45:test-minors` | `read -r` first line only; `wc -l <<<` assertion cannot fail; relies on jq key order | folded into #47 | 2026-11-09 |
| `implement:45:title-after-lock` | Window and session titles do not follow the lock taken mid-session | folded into #47 | 2026-11-09 |
| `implement:45:filemode` | Container has `core.fileMode=false`, new scripts commit as 100644 | folded into #47 | 2026-11-09 |
| `issue:50` | Filed 2026-11-09, no branch, board Status `unset` | ready | 2026-11-09 |
| `qc:47:F24` | `core.fileMode` flip leaves silent mode changes | filed #54 | 2026-11-10 |
| `qc:47:F25-F29` | Small `window-title.sh` / `devcontainer-start.sh` edges and `implement:47` deferred minors (F26, F20, F21, F23 recorded, not done; F29 left to #40) | filed #54 | 2026-11-10 |
| `qc:50:F1-F2` | Container name from a folder Docker rejects; looser `runArgs` test | filed #54 | 2026-11-10 |
| `issue:51` | Filed 2026-11-09, no branch, board Status `unset` | ready | 2026-11-10 |
| `issue:52` | Filed 2026-11-10, no branch, board Status `none` | ready | 2026-11-10 |
| `issue:54` | Filed 2026-11-10, no branch, board Status `unset` | leave in the backlog | 2026-11-10 |
| `issue:55` | Filed 2026-11-10, no branch, board Status `none` | ready | 2026-11-10 |
| `qc:50:F3` | `tests/devcontainer.test.sh:6-8` header comment leaves "It also checks .devcontainer/Dockerfile" alone on a line (cosmetic) | dismissed — cosmetic, nothing breaks | 2026-11-11 |
| `qc:55:F4` | Two checkouts sharing a folder name cannot run at once | filed #57 | 2026-11-11 |
| `qc:55:F3` | `codeo-root.sh` takes plugin registry entry `[0]` | filed #57 | 2026-11-11 |
| `qc:55:F6` | Empty `.codeo/active` gives neither a lock nor a TODO | filed #57 | 2026-11-11 |
| `qc:55:F2` | `folder-check.sh` hard-codes `main` | filed #57 | 2026-11-11 |
| `qc:55:F5-F7` | Untrue wording in `container-name.sh`, CHANGELOG and the README path | filed #57 | 2026-11-11 |
| `qc:55:F8` | Reworded path `/workspaces/the reference project` in archived records | dismissed — archived records only, harms nothing | 2026-11-11 |
| `implement:55:deferred-minors` | Reviewers' deferred minors (header wording, `2>&1`, bare `-home` test, repeated crash output, weak needle) | filed #57 | 2026-11-11 |
| `qc:55:host-checks` | Docker criteria 1-5, 7 and 8 never run | filed #58 | 2026-11-11 |
| `doc:issue-bodies:private-name-55` | #55's GitHub body still names the private reference project | engineer will edit | 2026-11-11 |
| `issue:57` | Filed 2026-11-11, no branch, board Status `unset` | ready | 2026-11-13 |
| `issue:58` | Filed 2026-11-11, no branch, board Status unset | ready | 2026-11-11 |
| `issue:59` | Throwaway target for #58 host checks; filed 2026-11-11, no branch, board Status unset | ready | 2026-11-11 |
| `qc:58:F1` | Host checks for #55 have attestation only, no captured output for criteria 2-5, 7, 8 | dismissed — engineer accepted attestation at plan Q1 = A | 2026-11-13 |
| `doc:triage-2026-11-11-4:board-ready-name` | `board.sh set <N> ready` rejected the lowercase name | already #39 (fixed on main; installed plugin is pinned at v1.0.3 without it) | 2026-11-13 |
| `qc:58:F8-F10` | Stale and overclaiming lines in archived `.codeo/done/58/plan.md`, small record gaps | dismissed — archived record only, nothing runs from it | 2026-11-13 |
| `issue:61` | Release v1.0.4 from main; filed 2026-11-13, no branch, board Status `none` | ready | 2026-11-13 |
| `issue:67` | Move the dev container image to Ubuntu 26.04 LTS; filed 2026-11-14, no branch, board Status `none` | ready | 2026-11-14 |
| `review:64:4573610395` | `/codeo:close` closing block after a failed cleanup that keeps the lock names checkout removal | filed #69 | 2026-11-14 |
| `review:64:4573610407` | Closing block after an interrupted stash names `/codeo:init`, which stops on the kept lock | filed #69 | 2026-11-14 |
| `review:64:4573610423` | `/codeo:init` closing block names `/codeo:plan` after `lock: TODO` left no lock | filed #69 | 2026-11-14 |
| `review:64:4573610449` | `/codeo:issue` closing block names `/codeo:init` where the board Ready gate refuses a new issue | filed #69 | 2026-11-14 |
| `implement:67:host-commands-shell` | Plan's host-run `docker run` command failed in the engineer's PowerShell | filed #69 | 2026-11-14 |
| `qc:67:F5-F7` | Three wording notes on the #67 changelog entry and dev container README | filed #69 | 2026-11-14 |
| `qc:61:F1-F3` | Stale lines in archived `.codeo/done/61/plan.md`; local-only tag `v1.0.4` | filed #69 — listed there as known and left (out of scope) | 2026-11-14 |
| `issue:69` | Closing blocks, plan host commands and #67 wording; filed 2026-11-14, no branch, board Status `none` | ready | 2026-11-14 |
| `issue:70` | Home-only skill guard, close-time removal commands, print-only /codeo:cleanup; filed 2026-11-14, no branch, board Status `none` | ready | 2026-11-14 |
| `qc:69:G1` | `/codeo:close`'s abandon exit has no closing block and borrows the stash blocks | filed #74 | 2026-11-14 |
| `qc:69:G2` | `tests/closing-exits.test.sh` misses old sentences restored beside the labelled paragraphs | filed #74 | 2026-11-14 |
| `qc:69:G3-G4` | `docs/handoff.md` exceptions table: over-general `init — no lock` row, no "Status unreadable" row | filed #74 | 2026-11-14 |
| `qc:69:G5-G7` | Plan skill host-task paragraph contradictions, incomplete "neutral" list, changelog omits the ask-and-label branch | filed #74 | 2026-11-14 |
| `implement:69:left-minors` | Minors left by the #69 implementers and reviewers | filed #74 | 2026-11-14 |
| `issue:71` | File new issues straight into Backlog; board Status `Backlog` | leave in the backlog | 2026-11-14 |
| `issue:73` | Evaluate Docker Sandboxes; filed 2026-11-14, no branch; left in the backlog in run 6, then moved to Ready by hand by the engineer (board unreadable from the web session) | ready | 2026-11-14 |
| `issue:74` | Follow-ups #69 left; filed 2026-11-14, no branch, board Status `none` | leave in the backlog | 2026-11-14 |
| `issue:75` | Release v1.0.6 from main and pin codeo to it; filed 2026-11-14, no branch, board Status `none` | ready | 2026-11-14 |
| `issue:76` | Trial `doctor` and `setup` on Haiku 5.5; filed 2026-11-14, no branch, board Status `none` | ready | 2026-11-14 |
| `qc:51:F4-F6` | Host `~/.gitconfig` wait stops at existence not content; `[include]` / `[includeIf]` not followed | filed #81 | 2026-11-14 |
| `qc:52:F1-F3` | Plan quotes old model names; changelog clause omits the replay `sed`; plan's `gh --comments --json` command | filed #81 (F2 as a requirement; F1, F3 in Reference only) | 2026-11-14 |
| `qc:75:F1` | v1.0.6 Release body has auto-generated notes appended, unlike v1.0.5's | filed #81 | 2026-11-14 |
| `issue:81` | Small follow-ups from #51, #52 and #75; filed 2026-11-14, no branch, board Status `none` | leave in the backlog | 2026-11-14 |
| `implement:76:haiku-follow-up` | Re-run the Haiku 5.5 trial with the closing-block template read through Read (#76 kept both skills on Sonnet on one item-1 miss) | filed #83 | 2026-11-15 |
| `qc:76:F5-F6` | #76 comment lists three of four scorer corrections; understates one second Bash call | engineer will edit | 2026-11-15 |
| `qc:76:F4` | Plan's `gh issue view --comments --json` command does not run (same command as `qc:52:F1-F3`) | already #81 | 2026-11-15 |
| `issue:83` | Re-run the Haiku trial; filed 2026-11-15, no branch, board Status `none` | leave in the backlog | 2026-11-15 |
| `qc:57:F2` | A `.codeo/active` with content but no `issue:` line still counts as a held lock in the dev container start script | filed #87 | 2026-11-15 |
| `qc:57:F1-F7` | Tests added by #57 that prove less than their names say (stub `lock.sh`, trivially true assertion, loose grep, untested detached-HEAD, failed-`rm` and `window-title.sh` failure paths) | filed #88 | 2026-11-15 |
| `qc:57:F8` | README and CHANGELOG say same-named containers "cannot run at once"; "cannot both exist" is exact | filed #88 | 2026-11-15 |
| `qc:57:F4` | `codeo-root.sh` matches a registry `projectPath` by exact string (symlink, trailing slash, null `installPath`) | filed #88 | 2026-11-15 |
| `qc:57:F5` | One over-long comment line in `devcontainer-start.sh`'s step 3a header | dismissed — cosmetic, nothing breaks | 2026-11-15 |
| `issue:85` | Start an sbx issue sandbox; filed 2026-11-15, no branch, board Status `none`; depends on #73's evaluation | leave in the backlog | 2026-11-15 |
| `issue:86` | Work in and end an sbx issue sandbox; filed 2026-11-15, no branch, board Status `none`; depends on #73's evaluation | leave in the backlog | 2026-11-15 |
| `issue:87` | Dev container start script reports a `.codeo/active` that names no issue; filed 2026-11-15, board Status `none` | ready | 2026-11-15 |
| `issue:88` | Dev container follow-ups from #57; filed 2026-11-15, board Status `none` | leave in the backlog | 2026-11-15 |
| `qc:87:F1` | An unreadable non-empty `.codeo/active` is reported as naming no issue (`grep` exits 2, the `!` fires the TODO) | filed #91 | 2026-11-15 |
| `qc:87:F2-F3` | Step 3a comment misorders "spaces, tabs or `#`"; `start_hash_issue_line_is_a_held_lock` relies on `DS_REPO` and the `-f &&` in the arm are unexplained | filed #91 (one issue for F1-F3, related to #88) | 2026-11-15 |
| `issue:91` | Report an unreadable `.codeo/active` truthfully, and clarify two spots from #87; filed 2026-11-15, board Status `none`; touches the same files as #88 | leave in the backlog | 2026-11-15 |
| `implement:83:sync-main-comm` | `sync-main.sh` exits 1 after a clean merge when `sort` and `comm` order paths differently (`comm: … not in sorted order`) | filed #92 | 2026-11-15 |
| `issue:92` | sync-main.sh exits 1 after a clean merge (sort/comm order); filed 2026-11-15, no branch, board Status `none` | leave in the backlog | 2026-11-15 |
| `qc:73:F32-F36` | sbx evaluation page and #86: image-digest wording (F32), doubled naming sentence (F34), missing follow-up rows and trial range (F35), inferred and leftover wording (F36) | filed #94 | 2026-11-15 |
| `qc:73:F33` | Page cites "credentials stay outside the VM" while T6 shows `GH_TOKEN` in the sandbox; real token or placeholder untested | filed #94 | 2026-11-15 |
| `qc:73:F12` | `/codeo:plan` writes a `### Footprint` with no `sequenced:` line, which `dossier-check.sh` rejects | filed #95 | 2026-11-15 |
| `qc:73:F23` | `sync-main.sh` exits 1 after a clean merge (`comm … not in sorted order`) | already #92 | 2026-11-15 |
| `issue:94` | Correct the sbx evaluation page and #86; filed 2026-11-15, board Status `none` | leave in the backlog | 2026-11-15 |
| `issue:95` | `/codeo:plan` writes `sequenced:  none`; filed 2026-11-15, board Status `none` | leave in the backlog | 2026-11-15 |
| `issue:97` | Docs, skill wording and test-guard follow-ups from #34, #39, #69; filed 2026-11-15, no branch, board Status `Backlog` | leave in the backlog | 2026-11-15 |
| `issue:99` | Make the sbx issue sandbox usable (consolidates #94, #85, #86, #114); board Status `Backlog` | ready | 2026-11-17 |
| `qc:98:F1-F2` | #98 non-blocking minors: "step 10 fills it in" wording at `skills/plan/SKILL.md:232-233` (F1), `comm` shim inert under uutils (F2), ragged wrap at `:275-277` | dismissed — cosmetic, nothing breaks | 2026-11-15 |
| `issue:100` | Release v1.0.7 once #70, #71, #96, #97, #98 close (all closed); board Status `Backlog` | ready | 2026-11-17 |
| `issue:102` | `/codeo:issue` priority labels; marked Ready on the engineer's request to schedule more issues | ready | 2026-11-18 |
| `issue:103` | Let triage judge in-flight workflows from evidence; board Status `Backlog` | ready | 2026-11-17 |
| `issue:104` | Publish a live-session signal for in-flight workflows; filed 2026-11-15, no branch, board Status `none` | leave in the backlog | 2026-11-15 |
| `qc:96:F16` | Changelog docs test reads only `## Unreleased`, so it fails on the release commit | filed #107 | 2026-11-15 |
| `qc:96:F3-F7-F17` | Start-script and `codeo-root.sh` message and edge defects | filed #107 | 2026-11-15 |
| `qc:96:F5-F6-F10-F13-F14-F15-F18` | Test weaknesses, timing, cosmetics and #96's wording gaps (F11-F12) | filed #107 | 2026-11-15 |
| `qc:96:F8` | A folder named `my project` or `_x` still cannot start a dev container | dismissed — the documented limit (plan Q1) is enough | 2026-11-15 |
| `qc:97:F8-F21` | #97's non-blocking findings: `overlap.sh`, `qc-verdict.sh`, test guards, wording | filed #108 | 2026-11-15 |
| `implement:96:login-persistence` | Claude's login does not survive a container rebuild | dismissed — nothing is lost, only a re-login | 2026-11-15 |
| `issue:107` | Dev container follow-ups from #96; filed 2026-11-15, no branch, board Status `none` | leave in the backlog | 2026-11-15 |
| `issue:108` | Follow-ups #97 left; marked Ready on the engineer's request to schedule more issues | ready | 2026-11-18 |
| `qc:70:F9-F11-F12-J8` | #70's findings left for triage: Podman not detected by the role guard, `CODEO_CLEANUP_REMOVAL` in the production path, generic "home container only" wording, cleanup lists every archived issue | filed #116 | 2026-11-16 |
| `qc:104:F10-F13-F14-F15-F16` | #104's findings left for triage (and F5, F7): lock-issue pattern mismatch, push-timeout wording, `ref delete` treats any Not Found as deleted, signal lingers after close, same-volume-name collision, future-dated beat, hook timeout | filed #116 | 2026-11-16 |
| `qc:104:F3` | Web-session live signal's user label is the harness's git identity | filed #116 (referenced to #112; no requirement here) | 2026-11-16 |
| `qc:71:F7-F9` | `board.sh set` prints one line per project; a board with no Backlog option fails every filing with no fix named; CHANGELOG omits the `issue:<N>` fingerprint change | filed #116 | 2026-11-16 |
| `qc:107:F1-F3` | `rm -f -- ""` check unrecorded, CHANGELOG bullet overstates `codeo-root.sh`, weak title test | filed #116 | 2026-11-16 |
| `issue:112` | Verify the live-session signal in a hosted web session; marked Ready (needs a real hosted web session; best after #118 merges) | ready | 2026-11-18 |
| `issue:114` | Dev container trusts the workspace folder in Claude Code; folded into #99 | already #99 — closed as superseded | 2026-11-17 |
| `issue:116` | Follow-ups #70, #71, #104 and #107 left; filed 2026-11-16, board Status `none` | ready | 2026-11-16 |
| `qc:113:G1-G2` | #113's container-first order in `codeo-container.sh` leaves a half-made container after a branch mismatch or failed clone | filed — folded into #99 | 2026-11-17 |
| `qc:113:G3-G7-R7-R8` | #113's remaining wording, documentation and test gaps | filed — folded into #99 with Q1 | 2026-11-17 |
| `implement:104:polish` | #104's refresh label, header line, ref-lock collision and F2 | filed #118 | 2026-11-17 |
| `issue:118` | Live-signal leftovers from #104, now with #116's F8-F9; board Status `Backlog` | ready | 2026-11-18 |
| `qc:116:F7-F10-F11` | #116's leftovers: criterion 13 unchecked on #107, Podman marker test name, stash/abandon pins searching the whole section | filed #121 | 2026-11-18 |
| `qc:116:F8-F9` | `live.sh` timeout comment wording; the 20 s `SessionEnd` figure assumes the default push timeout | folded into #118 | 2026-11-18 |
| `qc:103:F13-F14-F18-F23` | Triage in-flight judging: resume with no step to name, unstable `parked:` fingerprint, resume through Ready, wrong `waits:` for a resumed stash, doc and comment gaps | filed #122 | 2026-11-18 |
| `issue:121` | #116 QC leftovers (tests, criterion 13); consolidated with #130 into #132 | already #132 — consolidated, engineer closes as superseded | 2026-11-18 |
| `issue:122` | Triage in-flight judging leftovers from #103; marked Ready (shares docs/handoff.md with #108: run one at a time) | ready | 2026-11-18 |
| `qc:99:F19-F21` | `.sbx/codeo-sandbox.sh`: no next step after a failed start-script exec, rerun needs a valid pin, `end` fetch failure names no way out | filed #125 | 2026-11-18 |
| `qc:99:F24-minors` | #99's test gaps: devcontainer test fails inside an sbx sandbox, CHANGELOG read by line number, missing `run -d` and short-row tests | filed #125 | 2026-11-18 |
| `qc:99:F17-F18-F22` | #99's evaluation-page wording contradictions | dismissed — the page records trials as they were (accepted recommendation) | 2026-11-18 |
| `issue:123` | sbx lock records a sandbox, not a volume; consolidated with #125 into #131 | already #131 — consolidated, engineer closes as superseded | 2026-11-18 |
| `issue:125` | #99 sbx follow-ups; consolidated with #123 into #131 | already #131 — consolidated, engineer closes as superseded | 2026-11-18 |
| `issue:126` | Issue number in the branch name; filed 2026-11-18, board Status `none` | ready | 2026-11-18 |
| `qc:100:live-test-git-path` | `tests/live.test.sh` tests a relative `--git-path` result against the current directory, so the suite fails in a checkout with its own `.git/codeo-live-beat` | filed #130 | 2026-11-18 |
| `qc:100:F2` | Archived `.codeo/100/plan.md` / `issue.md` stale status lines, two off-by-one changelog line numbers | dismissed — archived record only, nothing runs from it | 2026-11-18 |
| `issue:130` | tests/live.test.sh stamp check against the cwd; consolidated with #121 into #132 | already #132 — consolidated, engineer closes as superseded | 2026-11-18 |
| `issue:131` | sbx lock and #99 follow-ups (consolidates #123, #125); filed 2026-11-18, board Status `Backlog` | ready | 2026-11-18 |
| `issue:132` | Test-suite fixes from #116 and #100 (consolidates #121, #130); board Status `Backlog`, held for #118 which has merged (PR #129) | ready | 2026-11-18 |
| `issue:133` | A `codeo` host command for containers and sandboxes (Linux, bash); filed 2026-11-18, board Status `Backlog` | ready | 2026-11-18 |
| `qc:133:code-leftovers` | #133's `codeo` host command: F19, F25, F29, F30 and the smaller QC findings, with the unresolved PR #136 threads | filed #143 | 2026-11-20 |
| `review:136:4629636234` | PR #136 thread: prune stale origin refs before the volume safety check | filed #143 | 2026-11-20 |
| `review:136:4629636301` | PR #136 thread: request untracked files explicitly in the safety check | filed #143 | 2026-11-20 |
| `review:136:4629636350` | PR #136 thread: refuse an incomplete kind lookup before removal | filed #143 | 2026-11-20 |
| `review:136:4629636391` | PR #136 thread: write between the check and `docker rm -f` | filed #143 | 2026-11-20 |
| `review:136:4629636455` | PR #136 thread: bind-mounted container vs a same-named volume | filed #143 | 2026-11-20 |
| `review:136:4629636491` | PR #136 thread: concurrent first-use commands share one `.part` | filed #143 | 2026-11-20 |
| `review:136:4629636540` | PR #136 thread: concurrent first-time lookups share `.lookup.git.part` | filed #143 | 2026-11-20 |
| `review:136:4629636595` | PR #136 thread: honour `CODEO_REPO_URL` for the lookup cache (appears fixed on main) | filed #143 | 2026-11-20 |
| `review:136:4629636654` | PR #136 thread: resolve the tree entry, not `cat-file -e` (appears fixed on main) | filed #143 | 2026-11-20 |
| `review:136:4629636698` | PR #136 thread: relative `CODEO_CONTEXT` / `CODEO_SBX_IMAGE` overrides | filed #143 | 2026-11-20 |
| `review:136:4629636750` | PR #136 thread: honour `CODEO_SBX` for discovery (appears fixed on main) | filed #143 | 2026-11-20 |
| `qc:133:wording-leftovers` | #133's README, help-text, comment and changelog wording findings; folded into #143 at the engineer's request | filed #143 | 2026-11-20 |
| `qc:108:F4-F6-F10` | #108: overlap.sh failure read as "no overlap", unanchored `## Outcome` heading, init closing block with no next command | filed #144 | 2026-11-20 |
| `qc:108:nits-F2-F3-F5-F8-F9` | #108's test-name, comment and wording nits | dismissed — nits, only F4/F6/F10 were worth an issue (engineer) | 2026-11-20 |
| `issue:138` | Live-session signal in hosted web sessions; filed 2026-11-20, previously left in the backlog; engineer asked about it again | ready | 2026-11-21 |
| `qc:132:F1` | `paragraph_contains_flat` whitespace-only line hardening | dismissed — nothing in today's skill triggers it | 2026-11-20 |
| `qc:112:F7-F12` | #112's approximate refusal texts and one changelog verb | dismissed — #138 carries the substance | 2026-11-20 |
| `qc:102:F1-F2-F5` | #102 priority setting: `"true"` string vs doctor, second priority label, unquoted path | filed #145 | 2026-11-21 |
| `qc:102:F3-F4` | #102 wording findings | filed #145 (F3-F4 listed out of scope) | 2026-11-21 |
| `qc:126:F1-F4` | #126 stale `claim.sh` text; F1-F3 filed, F4 transition gap dismissed | filed #145 | 2026-11-21 |
| `qc:126:F5` | #126 hard-coded `.codeo/<N>` in step 6 | dismissed — cosmetic | 2026-11-21 |
| `qc:122:F1-F5` | #122 triage/inflight wording, `unassigned:<N>` re-asked each run | filed #145 | 2026-11-21 |
| `qc:131:F1-F4` | #131 sandbox-lock leftovers | dismissed — engineer's call, run 11 | 2026-11-21 |
| `unclosed:132` | `fix/fix-test-suite-gaps-left` no longer on origin; close finished | dismissed — branch deleted from origin | 2026-11-21 |
| `issue:143` | `codeo` host command leftovers from #133; filed 2026-11-20 | ready | 2026-11-20 |
| `issue:144` | #108 leftovers (overlap.sh failures, heading rule, init closing block); filed 2026-11-20 | ready | 2026-11-20 |
| `issue:145` | #102, #126 and #122 leftovers; filed 2026-11-21 | ready | 2026-11-21 |
| `qc:143:F12-F16` | #143 non-blocking QC findings: sandbox hint after removal, relative `CODEO_HOME`, README and help wording | filed #149 | 2026-11-21 |
| `qc:143:F6-F9-parked` | #143 round 1 parked: restart before mount check, flowchart gaps | filed #149 | 2026-11-21 |
| `qc:144:F3-F5` | #144 non-blocking QC findings: pronoun in implement/close skills, test pin claim, nits | filed #149 | 2026-11-21 |
| `issue:146` | Release v1.0.8; board Status `Backlog` though ledgered ready 2026-11-21; all six gating issues now closed | ready | 2026-11-22 |
| `issue:149` | #143 and #144 leftovers; filed 2026-11-21 | ready | 2026-11-21 |
| `issue:151` | One-command install and developer README; filed 2026-11-21, board Status `Backlog` | ready | 2026-11-21 |
| `qc:149:F7-F12-F18` | #149 non-blocking QC findings: `codeo rm` remedies, F7 refused `rm` leaves a stopped container running, README/CHANGELOG wording, test pin | filed #154 | 2026-11-21 |
| `qc:145:F1-F3` | #145 non-blocking QC findings: triage step reference, inflight test date, inflight comments | filed #154 | 2026-11-21 |
| `qc:118:F1-F6` | #118 non-blocking QC findings (test label, concurrent-beats case, handoff/live.sh wording) | already #138 | 2026-11-21 |
| `issue:154` | #149 and #145 leftovers; board Status `Backlog` → Ready on the engineer's say-so, run 19 | ready | 2026-11-22 |
| `issue:152` | Run the home role on the host with a strict role guard and issue tracking comment (rewritten 2026-11-22 from an evaluation) | ready | 2026-11-22 |
| `qc:138:F22-F23-F25` | #138's live-signal leftovers: fetch collision on equal labels, leftover `codeo-live/*` branches, label changing with the session id | filed #157 | 2026-11-22 |
| `issue:157` | Live-session signal leftovers from #138; in Backlog, engineer asked about it again (`/codeo:triage #157`) | ready | 2026-11-23 |
| `qc:151:installer-F12-F20-F22-F26-F27` | #151 installer failure-path findings: recovery line names no tag, unusable restore command, undetected dropped installs | dismissed — engineer's call, run 17 | 2026-11-22 |
| `qc:151:nits-F4-F5-F6-F8-F9-F13-F14-F17-F25` | #151 README/CHANGELOG wording and test-strength nits | dismissed — engineer's call, run 17 | 2026-11-22 |
| `qc:151:F7-F15` | "Latest release" is the highest `vX.Y.Z` tag; idempotence compares `plugin.json` with the tag | dismissed — already documented as accepted limits in README Updating/Installing (engineer accepted recommendation) | 2026-11-22 |
| `parked:146:2026-11-22` | #146 In progress, live session on codeo-146; v1.0.8 shipped via release/v1.0.8 (#158), feat/release-v1-0-8-once has no PR | deferred | 2026-11-22 |
| `qc:154:F1-F6` | #154 non-blocking README flowchart and paragraph findings (F1-F5 filed, F6 cosmetics listed out of scope) | filed #161 | 2026-11-23 |
| `qc:146:F1-F3` | #146 v1.0.8 `Shared state:` line omission, release checklist step 6 gap (F1-F2 filed, F3 archived-dossier text out of scope) | filed #161 | 2026-11-23 |
| `issue:161` | Documentation leftovers from #154 and #146; filed 2026-11-23, board Status `Backlog` → `Ready` on the engineer's say-so | ready | 2026-11-23 |
| `qc:152:F13-F20` | #152 non-blocking QC findings and `docs/skills.md` plan gap: cleanup overlay `{N}`, by-hand fallback, `codeo-track.sh` temp-file leak, README wording (F13-F19 filed, F20 reviewer minors out of scope) | filed #163 | 2026-11-23 |
| `issue:163` | Close the #152 leftovers; filed 2026-11-23, board Status `Backlog` → `Ready` on the engineer's say-so | ready | 2026-11-23 |
| `qc:157:F8-F10-F11-F12-F13` | #157 non-blocking QC findings: web close says "nothing to remove" though the branch stays, sweep wording without the web exception, cleanup drops the leftover command on a failed name proof (F8, F12, F13 filed, F10-F11 out of scope) | filed #166 | 2026-11-24 |
| `issue:166` | Close the #157 leftovers; filed 2026-11-24, board Status `Backlog` → `Ready` on the engineer's say-so | ready | 2026-11-24 |
| `qc:161:F4-F7-preexisting` | #161 non-blocking findings F4, F7 and four pre-existing README/CHANGELOG/`stop_started` gaps | filed #173 | 2026-11-25 |
| `qc:161:F5-F6-F8` | #161 `SessionStart` hook: skip check, undocumented, restart wording | filed #173 | 2026-11-25 |
| `unclosed:161` | `origin/claude/ecstatic-mendel-n3qyzl` and `origin/docs/documentation-leftovers-154-146-removal` still on origin though #161 merged (PR #167) | fix named — `/codeo:close` in #161's checkout; the branch delete is by hand | 2026-11-26 |
| `issue:168` | Release v1.0.9; filed 2026-11-25 or earlier, board Status `Backlog` → `Ready` on the engineer's say-so | ready | 2026-11-25 |
| `issue:170` | Docs: host command installs separately, macOS flock and keychain; board Status `Backlog` → `Ready` | ready | 2026-11-25 |
| `issue:171` | README complete guide; board Status `Backlog` → `Ready` | ready | 2026-11-25 |
| `qc:163:F1-F6` | #163 doc inaccuracies and two parked minors | filed #177 | 2026-11-25 |
| `qc:166:F2-F5` | #166 cleanup closing block, `<machine>`, "stays on origin", repeated changelog clause | filed #177 | 2026-11-25 |
| `qc:168:F1-F4` | #168 stale plan lines and UTC changelog date | filed #177 | 2026-11-25 |
| `issue:177` | Close the #163, #166 and #168 leftovers; filed 2026-11-25, board Status Backlog | backlog | 2026-11-25 |
| `qc:171:H1-H6` | #171 non-blocking findings H1-H6 plus the plan's promised items (handoff skill count, role-guard adoption docs, README indentation) | filed #179 | 2026-11-25 |
| `issue:173` | Close the #161 leftovers; board Status `Backlog` → `Ready` on the engineer's say-so | ready | 2026-11-25 |
| `issue:176` | Support the sbx issue sandbox on macOS; board Status `Backlog` → `Ready` on the engineer's say-so | ready | 2026-11-25 |
| `qc:170:F1` | #170 F1: `docs/home-checkout.md:22` says `install.sh` needs `flock`; only `codeo` does | filed #185 | 2026-11-26 |
| `issue:179` | Close the #171 leftovers; board Status `Backlog` → `Ready` on the engineer's say-so | ready | 2026-11-25 |
| `qc:173:R2-F1-F5` | #173 R2-F1 to R2-F5 (hook skip check, stop-failure sentence, release-checklist step 6, hook comment, hosted-session claim) | filed #185 | 2026-11-26 |
| `qc:176:F9-F18` | #176 F9-F18 (.sbx/README.md, T14, sandbox test gaps, CHANGELOG, CLT hint, codeo open check) | filed #185 | 2026-11-26 |
| `issue:181` | Session title hex sequence number; board Status `Backlog` → `Ready` on the engineer's say-so | ready | 2026-11-28 |
| `issue:182` | Release v1.0.10, gate #173/#176/#177/#179 closed; board Status `Backlog` → `Ready` on the engineer's say-so | ready | 2026-11-26 |
| `qc:177:F2-F6` | #177 QC round 2 F2-F6 (UTC-date wording, `ls-remote` allowlist, tracker condition, assignee lookup, cleanup `leftover` line, CHANGELOG comma) | filed #188 | 2026-11-26 |
| `issue:185` | Close the #173, #176 and #170 QC leftovers; board Status Backlog | backlog | 2026-11-26 |
| `issue:188` | #177 QC leftovers (wording); engineer asked for a low-hanging fruit; board Backlog → Ready | ready | 2026-11-27 |
| `issue:190` | One-command setup / reusable containers; filed, board Status `Backlog` → `Ready` on the engineer's say-so | ready | 2026-11-26 |
| `branch:feat/190-one-command-setup` | Pushed 2026-11-26, no PR, no dossier; same workflow as #190 | ready | 2026-11-26 |
| `issue:192` | Guard the home checkout; filed 2026-11-26, not on the board → `Ready` on the engineer's say-so | ready | 2026-11-26 |
| `qc:182:F1-F3` | #182 QC round 1 F1-F3 (README doctor-skip wording, install test still uses v1.0.9 as latest, changelog bullet omits qc/doctor changes) | filed #193 | 2026-11-26 |
| `qc:179:G4-H1-H3-I1-I2-J1-J3` | #179 QC rounds 2-5 non-blocking notes (lock-entry wording, README:27, test guards, Updating restart line, home-checkout:49) | filed #193 | 2026-11-26 |
| `issue:193` | Close the #179 and #182 QC leftovers; board Status Backlog → Ready on the engineer's say-so; init waits for #224 | ready | 2026-11-28 |
| `issue:194` | Tracker: make codeo safe for several engineers; board Status Backlog | backlog | 2026-11-27 |
| `issue:195` | Identify the acting user strictly and verify ownership; board Status `Backlog` → `Ready` on the engineer's say-so | ready | 2026-11-27 |
| `issue:196` | Own and expire shared-environment leases and live signals, with an audited takeover; board Status `Backlog` | ready | 2026-11-30 |
| `issue:197` | multi-user audit issue #197; board Status Backlog | backlog | 2026-11-27 |
| `issue:198` | Stop run files, intake drafts, the triage ledger and the archive colliding between engineers; board Status Backlog → Ready, chosen as the one backlog issue touching no file #193, #220 or #227 works on (`scripts/intake.sh` and its tests) | ready | 2026-11-28 |
| `issue:199` | multi-user audit issue #199; board Status Backlog | backlog | 2026-11-27 |
| `issue:200` | Detect and report codeo version skew between engineers and the repository state; filed earlier, no branch, board Status `Backlog` | ready | 2026-11-29 |
| `issue:201` | multi-user audit issue #201; board Status Backlog | backlog | 2026-11-27 |
| `qc:192:F15-F19` | #192 non-blocking guard gaps: `--am` abbreviation, quoted `-C`/`cd` targets, rename sources, unlisted writes, per-call cost (F5/F13 left as an open question) | filed #205 | 2026-11-27 |
| `qc:190:N1-N5-K-L-M-leftovers` | #190 non-blocking fixes and doc slips: codename on rerun, rename re-seed, `perl` requirement, refusals before writes, symlink on `--force`, wording | filed #205 | 2026-11-27 |
| `qc:190:promised` | #190 promised design work | dismissed — aged out / superseded by subsequent work (engineer: "Go with your picks") | 2026-12-14 |
| `issue:204` | /codeo:close opens the PR before archiving the dossier; not on the board → `Ready` on the engineer's say-so | ready | 2026-11-27 |
| `issue:205` | Close the #190 and #192 QC leftovers; filed 2026-11-27, board Status Backlog | backlog | 2026-11-27 |
| `issue:206` | /codeo:cleanup prints `codeo rm {N}` unexpanded and lists issues again after removal; board Status Backlog → `Ready` on the engineer's say-so | ready | 2026-11-27 |
| `qc:83:F1-F2` | #83 `CHANGELOG.md:13` wording; the line is no longer on `origin/main` | already fixed on main | 2026-11-27 |
| `triage:2026-11-27-6:parallel-collisions` | #204, #195, #188 and #206 all change `CHANGELOG.md`, the close skill, shared docs and the inventory hash; plans say `exclusive: none` | filed #207 | 2026-11-27 |
| `issue:207` | Parallel issues collide on shared files; filed 2026-11-27, board Status Backlog → `Ready` on the engineer's say-so | ready | 2026-11-27 |
| `issue:213` | Release v1.0.11 from main, check the README, and pin codeo to it; filed 2026-11-27, board Status Backlog → `Ready` on the engineer's say-so | ready | 2026-11-27 |
| `qc:204:F5-G6` | #204 `inflight.sh` labels the archive-to-`pr create` window `(PR open)` | filed #219 | 2026-11-28 |
| `qc:206:G1-G2-G6` | #206 intake-reason docs, `cleanup.sh` placeholder pattern, removal-record delete, `restore`/`record` gaps | filed #219 | 2026-11-28 |
| `qc:195:deferred-minors` | #195 stale verify ref message, test and flowchart gaps, "the assignee" wording | filed #219 | 2026-11-28 |
| `qc:188:N-jq` | #188 without `jq` a web session always reaches `assignee_label`; fallback is by design | dismissed — nothing breaks, `assignee_label` is the designed fallback | 2026-11-28 |
| `qc:181:F1-F4` | #181 session-title hook: `seq_file`, README/changelog/header wording, test gaps | filed #219 | 2026-11-28 |
| `qc:213:F1-F3-F5` | #213 shipped v1.0.11 README and changelog inaccuracies | filed #219 | 2026-11-28 |
| `qc:213:F4-F6` | CI flakes (`pipefail` SIGPIPE, `live.test.sh` race) and `sandbox.test.sh` global gitignore | filed #220 | 2026-11-28 |
| `issue:219` | Close the #204, #206, #195, #181 and #213 QC leftovers; board Status Backlog | backlog | 2026-11-28 |
| `issue:220` | Make the shell tests deterministic under CI load; board Status Backlog → Ready on the engineer's say-so; init waits for #224 | ready | 2026-11-28 |
| `issue:223` | Record the host a container runs on and show it with /codeo:meta; filed this session, board Status Backlog | ready | 2026-11-28 |
| `issue:224` | Release v1.0.12 from main once #223 is closed; filed this session, board Status Backlog | ready | 2026-11-28 |
| `qc:207:F10-F11-F13-F14-F18` | #207 changelog tool and release-checklist leftovers (F18 `## Unreleased` sentence, F13, F14, F10, F11, minors) | filed #226 | 2026-11-28 |
| `qc:207:F12-F16-F17-F19-F20-F21` | #207 close, init and inventory-pin leftovers (F20 init vs init-12, F21 `codeo go` drops holds/waits, F12 wording, F19 pin conflict, minors) | filed #226 | 2026-11-28 |
| `qc:217:F13-F20` | #217 `codeo go`/`done`/`update` leftovers (F13 "already the newest", F14-F18 inexact docs and board-before-checks, F19-F20 nits) | filed #226 | 2026-11-28 |
| `issue:226` | Close the #207 and #217 QC leftovers; filed this run, board Status Backlog | backlog | 2026-11-28 |
| `qc:223:F2-F27` | #223 `/codeo:meta` and host-capture leftovers (F18/F20 untrue lines, F2-F27 unusual-host facts, doc and test gaps, unrun real-Mac check) | filed #227 | 2026-11-28 |
| `issue:227` | Close the #223 QC leftovers; board Status Backlog → Ready on the engineer's say-so; init waits for #224 | ready | 2026-11-28 |
| `qc:193:F1-F5` | #193 README `:173`/`:562`/`:27` wording, `hits.awk` coverage, changelog completeness | filed #232 | 2026-11-29 |
| `qc:224:F6-F9` | #224 `.devcontainer/README.md:106` "every command", `jq` symptom, two wording slips | filed #232 | 2026-11-29 |
| `qc:227:F2-F5` | #227 WSL2 mirrored caveat, `meta.sh` advice path, uid-0 and `sbx version` `*` test gaps, deferred minors | filed #232 | 2026-11-29 |
| `branch:release/v1.0.12` | Merged via #228, still on origin | dismissed — engineer deletes it by hand | 2026-11-29 |
| `issue:232` | Close the #193, #224 and #227 QC leftovers; filed this run, board Status Backlog | backlog | 2026-11-29 |
| `qc:198:F8-F13` | #198 run-file overwrite from a second machine (F8), naming-test strength, doc/header wording, login case and abandoned runs | filed #238 | 2026-11-29 |
| `qc:220:F5-F11` | #220 git-config isolation in three tests, timeout bounds, CI margins, `skills.test.sh:31` early-exit `awk` | filed #238 | 2026-11-29 |
| `qc:233:F8-F14` | #233 man-page install test, help/README wording, `CODEO_CODE`, exit-status gaps | filed #238 | 2026-11-29 |
| `issue:238` | Close the #198, #220 and #233 QC leftovers; filed this run, board Status Backlog | backlog | 2026-11-29 |
| `issue:239` | Low-priority QC leftovers; consolidates #185, #219, #232; board Status Backlog → `Ready` on the engineer's say-so; #240 is in progress with overlapping docs and test files | ready | 2026-11-29 |
| `issue:240` | Medium-priority QC leftovers; consolidates #205, #226, #238; board Status Backlog → `Ready` on the engineer's say-so; start after #234 merges (shared files) | ready | 2026-11-29 |
| `qc:234:F1` | v1.0.13 `Shared state:` line omits that an older `intake.sh` can let a `deferred` row replace a firmer ledger decision | already #240 (consolidated; engineer adds it to #240's scope, no new issue) | 2026-11-29 |
| `qc:234:F2` | README says `archive.sh --undo` runs on send-back or stash, omits abandon | already #239 | 2026-11-29 |
| `branch:release/v1.0.13` | Merged via #241, still on origin | dismissed — engineer deletes it by hand | 2026-11-29 |
| `issue:243` | Show /codeo:meta host record as a Markdown table with a Likely stale column; filed 2026-11-29, no branch, board Status `Backlog` | ready | 2026-11-29 |
| `issue:246` | Move CI actions/checkout off Node.js 20; filed 2026-11-29, no branch, board Status `Backlog` | ready | 2026-11-29 |
| `issue:249` | Add Python to this repo's dev container as tooling, and document that codeo stays plain bash; filed 2026-11-29, no branch, board Status `Backlog` | ready | 2026-11-29 |
| `issue:244` | Lined up to start: clock codeo runs in time buckets | ready | 2026-12-08 |
| `issue:251` | Release v1.0.14 from main, check the README, and pin codeo to it; filed 2026-11-30, no branch, board Status `Backlog` | ready | 2026-11-30 |
| `qc:239:F3` | `fact_lan` labels every WSL2 `lan_ip` as the VM's, even under mirrored networking | filed #256 | 2026-11-30 |
| `qc:243:F5` | `/codeo:meta` late record: heading and `Captured after creation` line adjacent, merge into one paragraph | filed #256 | 2026-11-30 |
| `qc:239:F4` | `tests/live-signal.test.sh:333-334` asserts exit from a stale `rc` | filed #256 | 2026-11-30 |
| `qc:239:F8` | `session-start.sh` comment's "install enables the first" half has no test | filed #256 | 2026-11-30 |
| `qc:243:F6` | README says `/codeo:doctor` prints "lines"; the skill shows rows | filed #257 | 2026-11-30 |
| `qc:243:F8` | container-templates.md:47 and .devcontainer/README.md:256 describe the old doctor and meta output | filed #257 | 2026-11-30 |
| `qc:243:F7` | README doctor examples are plain `fail` lines; the intro already says so | already fixed on main (README intro line) | 2026-11-30 |
| `qc:249:F3` | .devcontainer/README.md:308 "no language runtime" untrue for this repo's own image | filed #257 | 2026-11-30 |
| `qc:249:F6` | CONTRIBUTING.md plain-bash rule reads as covering examples/ | filed #257 | 2026-11-30 |
| `qc:249:F2` | container-templates.md:121 "exactly that" | already fixed on main | 2026-11-30 |
| `qc:249:F5` | CONTRIBUTING.md repeated "so" | already fixed on main | 2026-11-30 |
| `qc:239:J1` | intake.sh comment and dossier.md say a commit adds every file in the directory | filed #257 | 2026-11-30 |
| `qc:239:J2` | inflight.sh and handoff.md say the close wait ends at `pr create` | filed #257 | 2026-11-30 |
| `qc:239:J3` | changelog.d/239.md Command Line Tools wording | dismissed — already in the released v1.0.13 changelog | 2026-11-30 |
| `branch:release/v1.0.14` | Merged via #254, still on origin | dismissed — engineer deletes it by hand | 2026-11-30 |
| `issue:256` | Code and test QC leftovers from #239 and #243; filed 2026-11-30, board Status `Backlog` | ready | 2026-11-30 |
| `issue:259` | Filed 2026-11-30, no branch, board Status `Backlog` | ready | 2026-12-01 |
| `issue:265` | Filed 2026-11-30, no branch, board Status `Backlog` | ready | 2026-12-01 |
| `issue:261` | Filed 2026-11-30, no branch, board Status `Backlog` | ready | 2026-12-01 |
| `issue:267` | Filed 2026-12-01, no branch, board Status `Backlog`; shares skills/init/SKILL.md with in-flight #196 (round 5) | backlog | 2026-12-01 |
| `issue:286` | Release v1.1.0 gate #194, #267, #268 all closed now; #286 in progress | already in progress | 2026-12-06 |
| `qc:262:F2` | #262 `codeo update` can install unverified or run untrusted code | filed #289 | 2026-12-06 |
| `qc:262:F3` | #262 `codeo update` can install unverified or run untrusted code | filed #289 | 2026-12-06 |
| `qc:262:F8` | #262 `codeo update` can install unverified or run untrusted code | filed #289 | 2026-12-06 |
| `qc:262:F9` | #262 `codeo update` can install unverified or run untrusted code | filed #289 | 2026-12-06 |
| `qc:262:F15` | #262 `codeo update` can install unverified or run untrusted code | filed #289 | 2026-12-06 |
| `qc:262:F16` | #262 `codeo update` can install unverified or run untrusted code | filed #289 | 2026-12-06 |
| `qc:262:F17` | #262 `codeo update` can install unverified or run untrusted code | filed #289 | 2026-12-06 |
| `qc:262:F18` | #262 `codeo update` can install unverified or run untrusted code | filed #289 | 2026-12-06 |
| `qc:262:F19` | #262 `codeo update` can install unverified or run untrusted code | filed #289 | 2026-12-06 |
| `qc:262:wording` | #262 `codeo update` can install unverified or run untrusted code | filed #289 | 2026-12-06 |
| `qc:194:G1` | #194 authorization gaps left from the multi-engineer work | filed #290 | 2026-12-06 |
| `qc:194:G2` | #194 authorization gaps left from the multi-engineer work | filed #290 | 2026-12-06 |
| `qc:194:G3` | #194 authorization gaps left from the multi-engineer work | filed #290 | 2026-12-06 |
| `qc:194:G4` | #194 authorization gaps left from the multi-engineer work | filed #290 | 2026-12-06 |
| `qc:194:G5` | #194 authorization gaps left from the multi-engineer work | filed #290 | 2026-12-06 |
| `qc:194:G6` | #194 authorization gaps left from the multi-engineer work | filed #290 | 2026-12-06 |
| `implement:194:legacy-fallbacks` | #194 authorization gaps left from the multi-engineer work | filed #290 | 2026-12-06 |
| `implement:194:child-deferred` | #194 authorization gaps left from the multi-engineer work | filed #290 | 2026-12-06 |
| `qc:273:F1` | #273 `codeo home --rebuild` builds from whatever branch the clone is on | filed #292 | 2026-12-06 |
| `qc:273:F2` | #273 `codeo home --rebuild` builds from whatever branch the clone is on | filed #292 | 2026-12-06 |
| `qc:273:F3` | #273 `codeo home --rebuild` builds from whatever branch the clone is on | filed #292 | 2026-12-06 |
| `qc:273:F4` | #273 `codeo home --rebuild` builds from whatever branch the clone is on | filed #292 | 2026-12-06 |
| `qc:273:F5` | #273 `codeo home --rebuild` builds from whatever branch the clone is on | filed #292 | 2026-12-06 |
| `qc:273:F6` | #273 `codeo home --rebuild` builds from whatever branch the clone is on | filed #292 | 2026-12-06 |
| `qc:273:F7` | #273 `codeo home --rebuild` builds from whatever branch the clone is on | filed #292 | 2026-12-06 |
| `implement:273:not-done` | #273 `codeo home --rebuild` builds from whatever branch the clone is on | filed #292 | 2026-12-06 |
| `qc:267:F4` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:F5` | Plan footprints that missed files (#199, #201, #267, #268, #271, #272) | filed #294 | 2026-12-06 |
| `qc:267:F20` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:F22` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:F25` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:F31` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:F34` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:F41` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:F42` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:F44` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:F45` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:F46` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:F47` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:F48` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:F49` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:F50` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:r1F8` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:267:r1F9` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `implement:267:minors` | #267 host launch service: open findings, never fixed | filed #291 | 2026-12-06 |
| `qc:268:F2` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F4` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F8` | Plan footprints that missed files (#199, #201, #267, #268, #271, #272) | filed #294 | 2026-12-06 |
| `qc:268:F9` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F10` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F16` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F21` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F22` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F23` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F24` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F26` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F30` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F32` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F33` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F34` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F35` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F36` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F37` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F38` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F39` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F40` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F41` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F42` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F43` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `qc:268:F44` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `implement:268:minors` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `implement:268:live-check` | #268 host pool: open findings and the live check | filed #291 | 2026-12-06 |
| `implement:199:C9` | #199 audit findings C9, C10, C14 were never filed | filed #290 | 2026-12-06 |
| `implement:199:C10` | #199 audit findings C9, C10, C14 were never filed | filed #290 | 2026-12-06 |
| `implement:199:C14` | #199 audit findings C9, C10, C14 were never filed | filed #290 | 2026-12-06 |
| `qc:199:F4` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F8` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F9` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F10` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F11` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F15` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F17` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F22` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F23` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F25` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F27` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F28` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F29` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F31` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F32` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F33` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:199:F34` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `implement:199:notes` | #199 owner/label findings from QC | filed #290 | 2026-12-06 |
| `qc:201:r3F1` | #201 doctor/ruleset findings and post-merge follow-ups | filed #293 | 2026-12-06 |
| `qc:201:r3F2` | #201 doctor/ruleset findings and post-merge follow-ups | filed #293 | 2026-12-06 |
| `qc:201:r3F3` | #201 doctor/ruleset findings and post-merge follow-ups | filed #293 | 2026-12-06 |
| `qc:201:r3F4` | #201 doctor/ruleset findings and post-merge follow-ups | filed #293 | 2026-12-06 |
| `qc:201:r3F5` | #201 doctor/ruleset findings and post-merge follow-ups | filed #293 | 2026-12-06 |
| `qc:201:r4F6` | #201 doctor/ruleset findings and post-merge follow-ups | filed #293 | 2026-12-06 |
| `qc:201:r4F8` | #201 doctor/ruleset findings and post-merge follow-ups | filed #293 | 2026-12-06 |
| `qc:201:r4F9` | #201 doctor/ruleset findings and post-merge follow-ups | filed #293 | 2026-12-06 |
| `qc:201:r4F10` | #201 doctor/ruleset findings and post-merge follow-ups | filed #293 | 2026-12-06 |
| `qc:201:r4F11` | #201 doctor/ruleset findings and post-merge follow-ups | filed #293 | 2026-12-06 |
| `qc:201:r4F12` | #201 doctor/ruleset findings and post-merge follow-ups | filed #293 | 2026-12-06 |
| `qc:201:r4F13` | #201 doctor/ruleset findings and post-merge follow-ups | filed #293 | 2026-12-06 |
| `qc:201:skills-gap` | #201 doctor/ruleset findings and post-merge follow-ups | filed #293 | 2026-12-06 |
| `implement:201:minors` | #201 doctor/ruleset findings and post-merge follow-ups | filed #293 | 2026-12-06 |
| `qc:271:F3` | #271 image drift check: unfixed findings | filed #292 | 2026-12-06 |
| `qc:271:F4` | #271 image drift check: unfixed findings | filed #292 | 2026-12-06 |
| `qc:271:F5` | #271 image drift check: unfixed findings | filed #292 | 2026-12-06 |
| `qc:271:F6` | #271 image drift check: unfixed findings | filed #292 | 2026-12-06 |
| `qc:271:F7` | #271 image drift check: unfixed findings | filed #292 | 2026-12-06 |
| `qc:271:F8` | #271 image drift check: unfixed findings | filed #292 | 2026-12-06 |
| `qc:271:F9` | #271 image drift check: unfixed findings | filed #292 | 2026-12-06 |
| `qc:271:F10` | #271 image drift check: unfixed findings | filed #292 | 2026-12-06 |
| `implement:271:minors` | #271 image drift check: unfixed findings | filed #292 | 2026-12-06 |
| `qc:272:F1` | #272 tools check: four small findings | filed #293 | 2026-12-06 |
| `qc:272:F2` | #272 tools check: four small findings | filed #293 | 2026-12-06 |
| `qc:272:F3` | #272 tools check: four small findings | filed #293 | 2026-12-06 |
| `qc:272:F4` | #272 tools check: four small findings | filed #293 | 2026-12-06 |
| `implement:272:minors` | #272 tools check: four small findings | filed #293 | 2026-12-06 |
| `implement:194:task15` | Live checks and post-merge steps owed to the engineer | filed #294 | 2026-12-06 |
| `implement:201:task9` | Live checks and post-merge steps owed to the engineer | filed #294 | 2026-12-06 |
| `implement:267:task10` | Live checks and post-merge steps owed to the engineer | filed #294 | 2026-12-06 |
| `implement:268:task12` | Live checks and post-merge steps owed to the engineer | filed #294 | 2026-12-06 |
| `implement:271:task8` | Live checks and post-merge steps owed to the engineer | filed #294 | 2026-12-06 |
| `qc:199:F16` | Plan footprints that missed files (#199, #201, #267, #268, #271, #272) | filed #294 | 2026-12-06 |
| `qc:272:F5` | Plan footprints that missed files (#199, #201, #267, #268, #271, #272) | filed #294 | 2026-12-06 |
| `implement:271:footprint` | Plan footprints that missed files (#199, #201, #267, #268, #271, #272) | filed #294 | 2026-12-06 |
| `qc:263:N1` | #263 shell completion follow-ups | dismissed — engineer's call, no reason given | 2026-12-06 |
| `qc:263:N2` | #263 shell completion follow-ups | dismissed — engineer's call, no reason given | 2026-12-06 |
| `qc:263:N3` | #263 shell completion follow-ups | dismissed — engineer's call, no reason given | 2026-12-06 |
| `qc:263:N4` | #263 shell completion follow-ups | dismissed — engineer's call, no reason given | 2026-12-06 |
| `qc:263:N6` | #263 shell completion follow-ups | dismissed — engineer's call, no reason given | 2026-12-06 |
| `qc:264:F1` | #264 man-page bootstrap wording and temp-file trap | dismissed — engineer's call, no reason given | 2026-12-06 |
| `qc:264:F2` | #264 man-page bootstrap wording and temp-file trap | dismissed — engineer's call, no reason given | 2026-12-06 |
| `qc:264:F3` | #264 man-page bootstrap wording and temp-file trap | dismissed — engineer's call, no reason given | 2026-12-06 |
| `qc:264:F4` | #264 man-page bootstrap wording and temp-file trap | dismissed — engineer's call, no reason given | 2026-12-06 |
| `implement:264:minors` | #264 man-page bootstrap wording and temp-file trap | dismissed — engineer's call, no reason given | 2026-12-06 |
| `implement:286:notes` | #286 stale docs after the README pass | filed #298 | 2026-12-06 |
| `qc:286:docs` | #286 stale docs after the README pass | filed #298 | 2026-12-06 |
| `qc:286:authorize` | serve authorize refuses a pool host with no login | filed #299 | 2026-12-06 |
| `issue:297` | tests/sandbox.test.sh fails with a real sbx on PATH | ready | 2026-12-06 |
| `issue:301` | docs: every CODEO_* variable plus a drift test | ready | 2026-12-07 |
| `issue:302` | Lined up to start: "How to start this issue" section | ready | 2026-12-08 |
| `qc:259:F3` | #259 container-stamp findings | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:259:F4` | #259 container-stamp findings | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:259:F5` | #259 container-stamp findings | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:259:F6` | #259 container-stamp findings | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:259:F7` | #259 container-stamp findings | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:261:F3` | #261 docs wording and test gaps | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:261:F4` | #261 docs wording and test gaps | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:261:F5` | #261 docs wording and test gaps | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:261:F6` | #261 docs wording and test gaps | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:261:F7` | #261 docs wording and test gaps | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:261:F9` | #261 docs wording and test gaps | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:261:F10` | #261 docs wording and test gaps | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:261:F11` | #261 docs wording and test gaps | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:261:F12` | #261 docs wording and test gaps | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:265:F3` | CODEO_RELEASE_TEST_CMD silently skips the suite gate | dismissed — already fixed (warning at tools/release.sh:276-277, pinned by tests/release.test.sh:767-768) | 2026-12-07 |
| `qc:265:F4` | #265 release checklist and tooling findings | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:265:F5` | #265 release checklist and tooling findings | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:265:F6` | #265 release checklist and tooling findings | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:265:F9` | #265 release checklist and tooling findings | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:265:F10` | #265 release checklist and tooling findings | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:265:F7` | tools/release.sh pattern matches too loose | filed #303 | 2026-12-07 |
| `qc:265:F8` | tools/release.sh pattern matches too loose | filed #303 | 2026-12-07 |
| `issue:298` | stale doc statements after the #286 README pass | ready | 2026-12-07 |
| `issue:303` | tools/release.sh F7/F8 | ready | 2026-12-07 |
| `issue:299` | serve authorize refuses a pool host with no login | ready | 2026-12-07 |
| `issue:294` | Lined up to start: live checks and post-merge steps left to the engineer | ready | 2026-12-08 |
| `issue:293` | doctor, ruleset and docs findings of #201 and #272 | ready | 2026-12-07 |
| `issue:292` | local build context and image drift findings | ready | 2026-12-07 |
| `issue:291` | host launch service and host pool findings | ready | 2026-12-07 |
| `issue:290` | Lined up to start: authorization and audit gaps (#194, #199); oldest of the four, largest | ready | 2026-12-08 |
| `issue:289` | harden codeo update | ready | 2026-12-07 |
| `qc:297:F1` | tests/init.test.sh fails on host image state | filed #307 | 2026-12-07 |
| `implement:297:init-test` | tests/init.test.sh fails on host image state | filed #307 | 2026-12-07 |
| `qc:298:F4` | tests/init.test.sh fails on host image state | filed #307 | 2026-12-07 |
| `qc:297:F4` | #297 PATH leak in eight test files; test wording notes | filed #308 | 2026-12-07 |
| `implement:297:pathleak` | #297 PATH leak in eight test files; test wording notes | filed #308 | 2026-12-07 |
| `qc:297:F2` | #297 PATH leak in eight test files; test wording notes | filed #308 | 2026-12-07 |
| `qc:297:F3` | #297 PATH leak in eight test files; test wording notes | filed #308 | 2026-12-07 |
| `qc:301:F4` | #301 CODEO_* docs notes | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:301:F7` | #301 CODEO_* docs notes | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:301:F8` | #301 CODEO_* docs notes | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:303:F4` | #303 release-tool notes | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:303:F6` | #303 release-tool notes | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:303:F7` | #303 release-tool notes | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:303:F8` | #303 release-tool notes | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:303:F9` | #303 release-tool notes | dismissed — aged out / superseded (engineer: "Go with your picks") | 2026-12-14 |
| `qc:298:F13` | #298 wording notes | filed #309 | 2026-12-07 |
| `qc:298:F16` | #298 wording notes | filed #309 | 2026-12-07 |
| `qc:298:F17` | #298 wording notes | filed #309 | 2026-12-07 |
| `qc:298:F18` | #298 wording notes | filed #309 | 2026-12-07 |
| `qc:298:F19` | #298 wording notes | filed #309 | 2026-12-07 |
| `qc:298:F20` | #298 wording notes | filed #309 | 2026-12-07 |
| `qc:298:F21` | #298 wording notes | filed #309 | 2026-12-07 |
| `intake:new-containers-check-drift.kbajpai` | unfiled draft of 2026-11-30: containers check vs newer repo files | dismissed — engineer's pick: moot after #259 and v1.1.0 | 2026-12-07 |
| `issue:307` | tests/init.test.sh host state | ready | 2026-12-07 |
| `issue:308` | Lined up to start: PATH leak in eight test files | ready | 2026-12-08 |
| `issue:309` | #298 wording notes | ready | 2026-12-07 |
| `issue:312` | agy as an opt-in second reviewer (qc, plan, issue, triage) | ready | 2026-12-07 |
| `issue:314` | empty .PP in the codeo man page (manpage.test.sh) | ready | 2026-12-07 |
| `issue:310` | apply the checked-in rulesets | ready | 2026-12-07 |
| `issue:324` | Lined up to start: agy reviews in plan mode | ready | 2026-12-08 |
| `issue:322` | Lined up to start: user-facing GitHub Wiki generated by agy | ready | 2026-12-08 |
| `issue:325` | Lined up to start: real read-only boundary for agy | ready | 2026-12-08 |
| `issue:334` | Filed 2026-12-09, no branch, board Status `Backlog` | backlog | 2026-12-09 |
| `issue:335` | Filed 2026-12-09, no branch, board Status `Backlog` | backlog | 2026-12-09 |
| `issue:336` | codeo-track.sh fails to update tracking comment on resume | ready | 2026-12-11 |
| `issue:337` | Filed 2026-12-09, no branch, board Status `Backlog` | backlog | 2026-12-09 |
| `issue:338` | home-launch.test.sh counts foreign sleep processes | ready | 2026-12-11 |
| `branch:copilot/run-live-checks-and-post-merge-steps` | Pushed, PR #331 closed unmerged, last commit 2026-12-09 | dismissed — abandoned attempt at #294, which is in flight on its own branch | 2026-12-09 |
| `issue:340` | Release v1.1.1 from main | ready | 2026-12-09 |
| `implement:290:pin-downloads` | Pin and verify the image downloads | filed #344 | 2026-12-10 |
| `implement:290:subagent-model-jq` | subagent-model.sh fails open without jq | filed #514 (consolidated from #345) | 2026-12-20 |
| `implement:290:legacy-named-hidden` | Legacy-named codeo-N hidden from list and rm | filed #514 (consolidated from #345) | 2026-12-20 |
| `qc:290:F1` | cmd_rm gate order, F8 lease wording; F2 not filed | filed #514 (consolidated from #345) | 2026-12-20 |
| `qc:308:F3` | Wording and test-hygiene findings F3-F8 | dismissed — #347 closed not_planned (backlog consolidation) | 2026-12-20 |
| `qc:324:F3` | Canary and test hardening, doc wording | filed #512 (consolidated from #346) | 2026-12-20 |
| `unfiled:325:canary-leftovers` | F26-F30, Copilot's comments, re-record | filed #512 (consolidated from #346) | 2026-12-20 |
| `qc:294:F4` | README wording F4, F5, G3; G2 line on #339 is the engineer's | dismissed — #347 closed not_planned (backlog consolidation) | 2026-12-20 |
| `issue:339` | Filed 2026-12-09, no branch, board Status `Backlog` | backlog | 2026-12-10 |
| `issue:342` | Run agy as a throwaway second OS user | ready | 2026-12-10 |
| `issue:344` | Pin and verify image downloads; Dockerfile, installing.md, release-checklist.md | ready | 2026-12-11 |
| `issue:345` | Filed 2026-12-10, board Status `Backlog` | dismissed — consolidated into #514 (closed not_planned, board Done) | 2026-12-20 |
| `issue:346` | Filed 2026-12-10, board Status `Backlog` | dismissed — consolidated into #512 (closed not_planned, board Done) | 2026-12-20 |
| `issue:347` | Filed 2026-12-10, board Status `Backlog` | dismissed — closed not_planned, board Done (backlog consolidation) | 2026-12-20 |
| `qc:244:K1` | Network bucket always 0m00s; K2-K4, K6 wording and compare | filed #351 | 2026-12-11 |
| `qc:322:N10` | Wiki check, prose and wording leftovers N10-N13, F7 | filed #512 (consolidated from #352) | 2026-12-20 |
| `qc:326:F22` | Agy-roles wording and lock.sh leftovers F21, F22 | filed #512 (consolidated from #352) | 2026-12-20 |
| `issue:351` | Clock leftovers: network bucket, docs, compare | ready | 2026-12-11 |
| `qc:338:home-guard-flake` | home-guard.test.sh SIGPIPE race, about 2 full runs in 5 | filed #363 | 2026-12-12 |
| `qc:336:F1` | Token redaction in codeo-track.sh misses `token <x>`, bare 40-hex and `user:pass@` | filed #371 | 2026-12-12 |
| `qc:336:test-wording` | Small test-fixture and wording leftovers from #336 and #338 | dismissed — minor test-fixture/wording leftovers (engineer: "Go with your picks") | 2026-12-14 |
| `qc:340:docs-accuracy` | Docs-accuracy leftovers from #340 (F2-F5, F7-F10, F12-F14) | dismissed — swept by #407 docs consolidation (engineer: "Go with your picks") | 2026-12-14 |
| `issue:352` | Leftovers from the wiki and agy-roles work | dismissed — consolidated into #512 (closed not_planned, board Done) | 2026-12-20 |
| `issue:355` | review.sh status reports sign-in=unknown on macOS | ready | 2026-12-12 |
| `issue:357` | Strip host credentials from agy's environment | ready | 2026-12-12 |
| `issue:358` | Persist agy sign-in on a Docker volume | backlog | 2026-12-12 |
| `issue:359` | Record agy tokens and duration in usage.sh and clock.sh | backlog | 2026-12-12 |
| `issue:360` | Per-point agy model/effort and CODEO_REVIEW_DEFAULT | backlog | 2026-12-12 |
| `issue:362` | Spike: how Antigravity handles plugins, hooks and transcripts | backlog | 2026-12-12 |
| `issue:363` | home-guard flake | backlog | 2026-12-12 |
| `issue:371` | Redact token, 40-hex and user:pass@ in codeo-track.sh cause text | backlog | 2026-12-12 |
| `qc:355:doctor-unbounded` | /codeo:doctor can hang with neither timeout nor gtimeout | filed #512 (consolidated from #386) | 2026-12-20 |
| `qc:371:redaction-edges` | Redaction gaps left by #371 (JSON Authorization, quoted token, `/` in URL password, over-redaction) | filed #387 | 2026-12-12 |
| `qc:357:wording-leftovers` | wiki.md env list, serve-live Remote Login hint, second start after failed ping (#357, #335, #334) | dismissed — #388 closed not_planned (backlog consolidation) | 2026-12-20 |
| `issue:373` | review.sh: surface the cause of exit 14 and keep a redacted diagnostic log | ready | 2026-12-12 |
| `issue:367` | gtimeout fallback across the remaining timeout-guarded scripts | ready | 2026-12-12 |
| `issue:366` | shellcheck in CI and macOS portability coverage | ready | 2026-12-12 |
| `issue:381` | Preserve Docker Desktop CLI plugins in macOS docker-config | ready | 2026-12-12 |
| `issue:382` | Enforce single-controller and worker-only roles in the host pool | ready | 2026-12-12 |
| `issue:383` | Make codeo list pool-aware on the controller | backlog — let #382 land first | 2026-12-12 |
| `issue:386` | Bound the agy sign-in probe in review.sh status | dismissed — consolidated into #512 (closed not_planned, board Done) | 2026-12-20 |
| `issue:387` | Close the remaining gaps in gh_cause redaction | ready | 2026-12-12 |
| `issue:388` | Three small wording and test leftovers from #357, #335 and #334 | dismissed — closed not_planned, board Done (backlog consolidation) | 2026-12-20 |
| `branch:release/v1.1.0` | Merged via #296, still on origin | dismissed — engineer deletes merged release branches by hand | 2026-12-12 |
| `qc:368:leftovers` | #368 leftovers: HUP trap and temp-dir window in wiki.sh, weak interrupt and CDPATH tests, deferred minors | dismissed — #390 closed not_planned (backlog consolidation) | 2026-12-20 |
| `issue:390` | Signal-handling and test-strength leftovers from #368 | dismissed — closed not_planned, board Done (backlog consolidation) | 2026-12-20 |
| `issue:385` | Configure Antigravity permission defaults and sandbox posture in devcontainers | backlog | 2026-12-12 |
| `qc:344:pins-gaps` | #344 pin-check gaps, minors and deferred tests | filed #391 | 2026-12-13 |
| `implement:344:example-toolchain-downloads` | The example's own toolchain downloads are unpinned | filed #392 | 2026-12-13 |
| `qc:351:F1-F6` | Clock classifier and compare edge cases | dismissed — #393 closed not_planned (backlog consolidation) | 2026-12-20 |
| `qc:363:F1-F2` | home-guard test-style nit and equivalent mutant | dismissed — pure test-style nit with no race risk; the mutant is recorded in implement.md | 2026-12-13 |
| `issue:391` | Pin-check and image-verification gaps from #344 | backlog | 2026-12-13 |
| `issue:392` | Example Dockerfile toolchain downloads | backlog | 2026-12-13 |
| `issue:393` | Clock classifier and compare edge cases from #351 | dismissed — closed not_planned, board Done (backlog consolidation) | 2026-12-20 |
| `qc:365:release-checklist-sums` | `docs/release-checklist.md:202-204` describes a `prepare` command that no longer exists | filed #407 (consolidated from #397) | 2026-12-20 |
| `implement:365:wc-pins-leftovers` | `tools/pins.sh` has no `shasum` fallback; unpadded `wc` in five more files | filed #513 (consolidated from #398) | 2026-12-20 |
| `qc:365:F5-minors` | #365's deferred minors | dismissed — nothing breaks today; pre-1970 refusal unreachable, rest cosmetic (engineer: "go with your picks") | 2026-12-13 |
| `issue:397` | Correct the stale prepare sentence in docs/release-checklist.md | dismissed — consolidated into #407 (closed not_planned, board Done) | 2026-12-20 |
| `issue:398` | Fix the macOS leftovers #365 left | dismissed — consolidated into #513 (closed not_planned, board Done) | 2026-12-20 |
| `qc:364:F4` | #364: no doctor check that the live Actions policy matches the file | filed #410 | 2026-12-13 |
| `qc:364:F2` | #364: no concurrency group on qc-verdict.yml | filed #410 | 2026-12-13 |
| `qc:372:F1-F8` | #372: eight review.sh and doc leftovers | filed #512 (consolidated from #411) | 2026-12-20 |
| `qc:377:round3-leftovers` | #377: triage-scan, prune and plansDir leftovers | filed #412 | 2026-12-13 |
| `qc:382:round5-leftovers` | #382: pool role and codeo serve leftovers | filed #413 | 2026-12-13 |
| `issue:410` | Guard the qc-verdict Actions policy and add a concurrency group | backlog | 2026-12-13 |
| `issue:411` | Close the eight review.sh and doc leftovers from #372 | dismissed — consolidated into #512 (closed not_planned, board Done) | 2026-12-20 |
| `issue:412` | Close the triage-scan, prune and plansDir leftovers from #377 | backlog | 2026-12-13 |
| `issue:413` | Close the pool role and codeo serve leftovers from #382 | backlog | 2026-12-13 |
| `qc:387:F6` | #387: recurring tests/wiki-fingerprint.test.sh 8s fast timing flake under parallel load | filed #420 | 2026-12-14 |
| `implement:409:doctor-intake-lease-speedup` | #409 plan Q2 promised follow-up to speed up tests/doctor.test.sh and tests/intake-lease.test.sh | filed #421 | 2026-12-14 |
| `qc:387:F5-F10` | #387: non-blocking redaction wording, comment, and = form minors | dismissed — low-risk wording/comment precision and pre-existing = edge case (engineer: "Go with your picks") | 2026-12-14 |
| `qc:409:F2-F6` | #409: non-blocking doc/comment slips and template-sentinel note | dismissed — minor doc/comment precision and unhit loud-failing edge case (engineer: "Go with your picks") | 2026-12-14 |
| `qc:408:F1-F4` | #408: non-blocking sharding doc and test-harness notes | dismissed — harmless test-harness polish and minor doc precision (engineer: "Go with your picks") | 2026-12-14 |
| `issue:420` | Fix flaky 8-second timing assertion in tests/wiki-fingerprint.test.sh under load | backlog | 2026-12-14 |
| `issue:421` | Speed up or split tests/doctor.test.sh and tests/intake-lease.test.sh | backlog | 2026-12-14 |
| `issue:402` | Install the codeo host command, man page and completions in install.sh | backlog | 2026-12-14 |
| `issue:403` | Auto-fast-forward the home checkout on entry and home skills | backlog | 2026-12-14 |
| `issue:404` | Move internal codeo host state from ~/codeo to ~/.local/share/codeo with seamless fallback | backlog | 2026-12-14 |
| `issue:406` | Make codeo update a single-command updater with host plugin sync and drift summary | backlog | 2026-12-14 |
| `issue:407` | Consolidate user documentation and refresh the GitHub Wiki after #402-#406 (folded #397, #400, #461) | backlog | 2026-12-20 |
| `issue:415` | Fix codeo shell completion bugs and close man page (codeo.1) gaps | backlog | 2026-12-14 |
| `issue:416` | Improve /codeo:meta with pool role, live container context, lower token cost, and polish fixes | backlog | 2026-12-14 |
| `issue:400` | Add a wiki page dedicated to the codeo command | dismissed — consolidated into #407 (closed not_planned, board Done) | 2026-12-20 |
| `scan:387` | every item decided | scanned | 2026-12-14 |
| `scan:408` | every item decided | scanned | 2026-12-14 |
| `scan:409` | every item decided | scanned | 2026-12-14 |
| `qc:366:N1` | The new `macos` CI job is red on `main` (serve-portable, cmd-mode, 30-minute cancel) | filed #427 | 2026-12-14 |
| `qc:381:F2` | `t_install_macos_writes_a_credential_free_docker_config` is not isolated from the host's Docker plugin directories | filed #428 | 2026-12-14 |
| `qc:381:F1+F3` | Changelog, man page and README wording about `serve install` and `check` | dismissed — the refusal names the right path; #413, #415 and #407 sweep codeo serve, codeo.1 and the docs | 2026-12-14 |
| `qc:366:N2-N5` | shellcheck test that cannot fail, two scripts outside the bash -n loop, tools/shellcheck.sh mode and header, stale comment | filed #513 (consolidated from #429) | 2026-12-20 |
| `qc:381:heuristics` | `check_gh_token` heuristic and the `docker info` error line | dismissed — accepted by the plan | 2026-12-14 |
| `qc:367:F4+F8` | No neither-binary case for doctor's wiki check; 60-second bound caveat | dismissed — low value | 2026-12-14 |
| `unclosed:381` | #381 merged (PR #425), branch and claim ref still on origin | fix named — `/codeo:close` in #381's checkout | 2026-12-14 |
| `qc:366:N6` | The wiki-fingerprint 8-second timing flake | already #420 | 2026-12-14 |
| `qc:367:F6` | The wiki-fingerprint 8-second timing flake | already #420 | 2026-12-14 |
| `qc:381:F8` | The wiki-fingerprint 8-second timing flake | already #420 | 2026-12-14 |
| `issue:427` | Fix the red macos CI job on main | backlog | 2026-12-14 |
| `issue:428` | Isolate HOME and CODEO_HOST_ROOT in the macOS docker-config install test | backlog | 2026-12-14 |
| `issue:429` | Close the shellcheck test-strength and macOS portability leftovers from #366 | dismissed — consolidated into #513 (closed not_planned, board Done) | 2026-12-20 |
| `scan:366` | every item decided | scanned | 2026-12-14 |
| `scan:367` | every item decided | scanned | 2026-12-14 |
| `scan:381` | every item decided | scanned | 2026-12-14 |
| `implement:379:stale-container-script-usage` | A stale ~/codeo/codeo-container.sh answers a new verb with only its usage line | filed #430 | 2026-12-14 |
| `qc:379:macos-cancel` | The macos job is cancelled at its 30-minute limit | already #427 | 2026-12-14 |
| `qc:379:F7` | The wiki-fingerprint 8-second timing flake | already #420 | 2026-12-14 |
| `implement:379:task8-hand-check` | Plan Task 8, the real VS Code attach, was never run | filed #431 | 2026-12-14 |
| `qc:379:F14-F24` | codeo open's misleading run-time notes (rebuild hint, docker inspect, CODEO_CODE, remoteUser) | filed #514 (consolidated from #432) | 2026-12-20 |
| `qc:379:F22-F28` | Documentation and help slips around codeo open | dismissed — #407 and #415 sweep these pages | 2026-12-14 |
| `issue:430` | Tell the engineer when codeo-container.sh is out of date | backlog | 2026-12-14 |
| `issue:431` | Run and record the real VS Code attach check | backlog | 2026-12-14 |
| `issue:432` | Fix the misleading run-time notes of codeo open | dismissed — consolidated into #514 (closed not_planned, board Done) | 2026-12-20 |
| `scan:379` | every item decided | scanned | 2026-12-14 |
| `qc:373:F1` | The exit-14 diagnostic log leaves generic credential forms unredacted | filed #433 | 2026-12-14 |
| `qc:373:F4+F8` | BSD sed may reject review.sh's HOME escape; review.test.sh is not in the macOS job | filed #512 (consolidated from #434) | 2026-12-20 |
| `qc:373:F2-F7` | Narrow review.sh log leftovers (signal window, Authorization over-redaction, stream size, footprint) | dismissed — narrow edge cases, fail-safe over-redaction, no leaks | 2026-12-14 |
| `issue:433` | Redact generic credential forms in the review.sh exit-14 log | backlog | 2026-12-14 |
| `issue:434` | Make review.sh's HOME escape BSD-sed safe and run review.test.sh in the macOS job | dismissed — consolidated into #512 (closed not_planned, board Done) | 2026-12-20 |
| `scan:373` | every item decided | scanned | 2026-12-14 |
| `qc:ci:image-verify-tac-sigpipe` | `main` red: image-verify.test.sh `tac | awk` SIGPIPE race | filed #439 | 2026-12-15 |
| `review:438:4928622339` | Copilot: GNU `sed -i` in tests/codeo-command-go-done-serve.test.sh:775 | filed #440 (as a line in it) | 2026-12-15 |
| `qc:405:leftovers` | #405 non-blocking findings F4-F22 and `codeo rm {N}` | filed #440 | 2026-12-15 |
| `qc:391:F29-F33` | tools/pins.sh check lint gaps (F27-F33, F8, minors) | filed #441 | 2026-12-15 |
| `qc:417:H1-G7` | /codeo:doctor leftovers: H1, G1-G7, wording | filed #442 | 2026-12-15 |
| `qc:417:bash32-ahead-of-deps` | doctor.sh bash 4 constructs ahead of the deps row | dismissed — #443 closed not_planned (backlog consolidation) | 2026-12-20 |
| `qc:427:F7-F11` | #427 test-strength and doc leftovers | filed #513 (consolidated from #444) | 2026-12-20 |
| `qc:391:F23` | The wiki-fingerprint 8-second timing flake (also seen in #405, #417, #427) | already #420 | 2026-12-15 |
| `issue:439` | image-verify SIGPIPE race on main | ready | 2026-12-15 |
| `issue:440` | #405 leftovers | backlog | 2026-12-15 |
| `issue:441` | pins.sh lint gaps | backlog | 2026-12-15 |
| `issue:442` | doctor leftovers from #417 | backlog | 2026-12-15 |
| `issue:443` | doctor bash 3.2 | dismissed — closed not_planned, board Done (backlog consolidation) | 2026-12-20 |
| `issue:444` | #427 leftovers | dismissed — consolidated into #513 (closed not_planned, board Done) | 2026-12-20 |
| `scan:391` | every item decided | scanned | 2026-12-15 |
| `scan:405` | every item decided | scanned | 2026-12-15 |
| `scan:417` | every item decided | scanned | 2026-12-15 |
| `scan:427` | every item decided | scanned | 2026-12-15 |
| `qc:359:F1-F4` | #359: usage.sh aborts on a non-ISO --since or an offset ts; fixture, doc and comment leftovers | filed #451 | 2026-12-16 |
| `review:447:4938144380` | Copilot: cache.sh fixture reports yes for cache-excluded usage | filed #451 | 2026-12-16 |
| `qc:402:install-leftovers` | #402 installer findings F4-F6, G3-G5, H2-H5, J1-J4 and the launcher-replacement guard (J3 and F4's URL half dropped: fixed in 9c30fbf) | filed #452 | 2026-12-16 |
| `review:449:4947232651` | Copilot: install.sh replaces an adopted project's rendered launcher | filed #452 | 2026-12-16 |
| `review:449:4948005852` | Copilot: install.sh replaces an adopted project's rendered launcher (second thread) | filed #452 | 2026-12-16 |
| `qc:416:leftovers` | #416 /codeo:meta findings F3, F5-F10, F12-F14, F18 | dismissed — #453 closed not_planned (backlog consolidation) | 2026-12-20 |
| `review:448:4938651734` | Copilot: meta.sh accepts impossible calendar dates | dismissed — #453 closed not_planned (backlog consolidation) | 2026-12-20 |
| `review:448:4938651806` | Copilot: meta.test.sh run helper returns sed's status | dismissed — #453 closed not_planned (backlog consolidation) | 2026-12-20 |
| `qc:420:F1-F3` | #420 hashed-ignored can pass vacuously; tree_hash comment | dismissed — #454 closed not_planned (backlog consolidation) | 2026-12-20 |
| `qc:439:hits-awk-gaps` | #439 hits.awk scanner gaps F1-F6 and Limits wording | dismissed — #454 closed not_planned (backlog consolidation) | 2026-12-20 |
| `review:446:4936957902` | Copilot: hits.awk scanner gap on PR #446 | dismissed — #454 closed not_planned (backlog consolidation) | 2026-12-20 |
| `review:446:4937287317` | Copilot: hits.awk scanner gap on PR #446 | dismissed — #454 closed not_planned (backlog consolidation) | 2026-12-20 |
| `review:446:4937610419` | Copilot: hits.awk scanner gap on PR #446 | dismissed — #454 closed not_planned (backlog consolidation) | 2026-12-20 |
| `review:446:4937610474` | Copilot: hits.awk scanner gap on PR #446 | dismissed — #454 closed not_planned (backlog consolidation) | 2026-12-20 |
| `review:446:4937610530` | Copilot: hits.awk scanner gap on PR #446 | dismissed — #454 closed not_planned (backlog consolidation) | 2026-12-20 |
| `review:446:4937833506` | Copilot: hits.awk scanner gap on PR #446 | dismissed — #454 closed not_planned (backlog consolidation) | 2026-12-20 |
| `review:446:4937833593` | Copilot: hits.awk scanner gap on PR #446 | dismissed — #454 closed not_planned (backlog consolidation) | 2026-12-20 |
| `unclosed:359` | #359 merged (PR #447), `feat/359-record-agy-tokens-duration-review` still on origin | fix named — `/codeo:close` in #359's checkout; the branch delete is by hand | 2026-12-16 |
| `issue:450` | Release v1.2.0 once #402 is closed; board Status `none` | ready | 2026-12-16 |
| `issue:451` | filed 2026-12-16 by this run | backlog | 2026-12-16 |
| `issue:452` | filed 2026-12-16 by this run | backlog | 2026-12-16 |
| `issue:453` | filed 2026-12-16 by this run | dismissed — closed not_planned, board Done (backlog consolidation) | 2026-12-20 |
| `issue:454` | filed 2026-12-16 by this run | dismissed — closed not_planned, board Done (backlog consolidation) | 2026-12-20 |
| `scan:359` | every item decided | scanned | 2026-12-16 |
| `scan:402` | every item decided | scanned | 2026-12-16 |
| `scan:416` | every item decided | scanned | 2026-12-16 |
| `scan:420` | every item decided | scanned | 2026-12-16 |
| `scan:439` | every item decided | scanned | 2026-12-16 |
| `issue:455` | Add cross-cutting agy PR-diff review point (pr) to scripts/review.sh; board Status `Ready` when triaged, no branch | ready | 2026-12-16 |
| `issue:456` | Support authenticated GitHub fetches and clones for private repositories; board Status `Ready` when triaged, no branch | ready | 2026-12-16 |
| `issue:457` | Add codeo gate local serialized merge-queue orchestrator (Linux primary, Mac Studio worker; board Status `Ready` when triaged, no branch | ready | 2026-12-16 |
| `issue:463` | Make clock performance/token output configurable and move the per-model token table to the close summary; board Status `Backlog` when triaged, no branch | ready | 2026-12-17 |
| `issue:467` | Release v1.3.0 from main once #456 closes; board Status `Backlog` when triaged, no branch | ready | 2026-12-17 |
| `branch:release/v1.2.0` | Still on origin after PR #459 merged | dismissed — PR #459 merged and v1.2.0 tagged; engineer deletes the branch themself | 2026-12-17 |
| `implement:344:claude-install-unverified-binary` | `claude install` may fetch an unchecked binary | dismissed — already fixed by #391; remaining pins.sh gaps in #441 | 2026-12-17 |
| `qc:344:claude-install-unverified-binary` | `claude install` may fetch an unchecked binary | dismissed — already fixed by #391; remaining pins.sh gaps in #441 | 2026-12-17 |
| `qc:344:docs-m3-m4-n4` | #344 docs minors (installing.md wording) | dismissed — covered with the #344 dismissal: fixed by #391, rest in #441 | 2026-12-17 |
| `qc:365:shellcheck-criterion-unmet` | Legacy shellcheck findings from #365 | dismissed — fixed by #366 (CI enforces clean shellcheck); test leftovers in #429 | 2026-12-17 |
| `qc:365:lib-time-minors` | `lib/time.sh` minors from #365 | dismissed — lib/time.sh already accepts negative epochs (#366); rest in #429 | 2026-12-17 |
| `qc:371:url-redaction-edges` | Two gh_cause redaction gaps | dismissed — unencoded / in a URL password is invalid syntax; over-redaction leaks nothing | 2026-12-17 |
| `qc:340:docs-say-less-than-code` | Docs understate what goes to Google and omit behaviour | already #461 | 2026-12-17 |
| `implement:340:changelog-safe-line-merge` | changelog.sh repeats the "yes, with a step:" prefix | already #462 | 2026-12-17 |
| `implement:450:changelog-fragment-gaps` | v1.2.0 changelog fragments incomplete | dismissed — v1.2.0 already released; real #405 leftovers in #440 | 2026-12-17 |
| `implement:450:doc-wording-leftovers` | Small doc and test wording leftovers from #450 | dismissed — wording only; #407 doc consolidation will sweep them | 2026-12-17 |
| `qc:355:review-engine-wording-and-sc1091` | review-engine.md wording and SC1091 note | dismissed — cosmetic only | 2026-12-17 |
| `qc:363:mutant-equivalent-and-printf-pipes` | Equivalent mutant and printf pipes in home-guard tests | dismissed — cosmetic only | 2026-12-17 |
| `scan:340` | every item decided | scanned | 2026-12-17 |
| `scan:344` | every item decided | scanned | 2026-12-17 |
| `scan:351` | every item decided | scanned | 2026-12-17 |
| `scan:355` | every item decided | scanned | 2026-12-17 |
| `scan:357` | every item decided | scanned | 2026-12-17 |
| `scan:363` | every item decided | scanned | 2026-12-17 |
| `scan:364` | every item decided | scanned | 2026-12-17 |
| `scan:365` | every item decided | scanned | 2026-12-17 |
| `scan:368` | every item decided | scanned | 2026-12-17 |
| `scan:371` | every item decided | scanned | 2026-12-17 |
| `scan:372` | every item decided | scanned | 2026-12-17 |
| `scan:377` | every item decided | scanned | 2026-12-17 |
| `scan:382` | every item decided | scanned | 2026-12-17 |
| `scan:450` | every item decided | scanned | 2026-12-17 |
| `qc:34:F1` | F1 non-blocking — `README.md:27`: the `doctor` list reads as exhaustive but omits `schema` | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:36:N4` | N4 — non-blocking, implement's. `devcontainer-start.sh:15`: the comment about equal mount  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:36:carried-round-2-review-minors` | Carried from the reviews of round 2, all non-blocking and fail-safe: the unquoted `for wor | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:36:private-companion-repo` | A private companion repo for golden replay data and shadow-run notes was suggested as a se | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:45:manual-checks` | Manual checks (engineer, not yet made): the picker (`claude --resume`) and claude.ai/code  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:51:F3` | F3 (non-blocking, unchanged) — an engineer with no host `~/.gitconfig` and no `GIT_AUTHOR_ | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:58:F4` | F4 — non-blocking. The branch's existence on 2026-11-12 is from planning-time observation  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:70:K2` | `role.sh:132`: the finished refusal says \"/codeo:cleanup in the home container prints how | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:70:K3` | `role.sh:163-172`: in the folder `codeo-home` holding a lock, a home-only skill is told \" | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:70:K4` | `role.sh:96-108`: finished is judged from `origin/<base>` without a fetch, so a clone that | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:70:K5` | `docs/handoff.md:387`: the `cleanup` row gives one of its two endings ... with nothing pro | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:70:K6` | `skills/cleanup/SKILL.md:3`: the frontmatter description lists four proofs and omits the l | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:70:K8` | `skills/close/SKILL.md:3` and `skills/cleanup/SKILL.md:3` share a trigger phrase (\"clean  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:70:own-note` | `role.sh:98-102` reads a clone with both a live `.codeo/<N>` and a base-carried `done/<N>` | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:70:plugin-pin-overlay-points` | the installed, pinned plugin (v1.0.6) does not know the `<skill>/role-guard` or `cleanup/r | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:75:F2` | F2 (non-blocking, no action) — `.codeo/75/issue.md:10` says the only release issue, #61, i | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:99:F23` | F23 — non-blocking — note for `/codeo:close`. ... On the consolidated branch, `.devcontain | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:103:F15` | `waits_of` calls `claim.sh --stash-live \"$n\" \"$branch\" .` ... In a project kept in a s | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:103:F16` | For a close send-back round with no `qc round at review:` line, `waits:` stays `/codeo:qc` | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:103:inherited-minors` | A verdict naming both `/codeo:plan` and `/codeo:implement` routes to implement. This order | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:104:F17` | `scripts/live.sh:9` says the signal is \"one parentless commit on the empty tree\", but th | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:104:F18` | `tests/live-signal.test.sh:148-152`: the last case starts detached beats against an unreac | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:104:F19` | `tests/live.test.sh:308-311` asserts a hung login lookup takes at most 3 whole seconds aga | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:104:F20` | A crashed session's ref is never deleted and `inflight.sh` fetches every ref, so origin ga | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:118:F7` | `docs/handoff.md:173` is 285 characters where its neighbours wrap at about 100; the 100-co | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:118:F8` | `tests/live-signal.test.sh:181` uses the awk interval `/^# {10,}/`. ... mawk 1.3.3 (older  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:118:F9` | \"at 10 or more the hook can end `clear` during the REST delete\" is imprecise: at 20 or m | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:138:F24` | `hooks/live-signal.sh:44-46` bounds the whole `lock.sh take web` by `timeout 8`, including | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:138:F9` | `lock.sh take web` prints `lock: …` lines on `SessionStart` stdout (`.claude/settings.json | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:143:F11` | The minors parked in `implement.md` (an interrupt leaving `.<name>.XXXXXX`/`.lookup.XXXXXX | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:188:F4` | Three changed sentences have no test pin: `docs/release-checklist.md:92`, `docs/home-check | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:188:F6` | `skills/cleanup/SKILL.md:84`: "a validly named" is not defined anywhere in the skill; the  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:188:F7` | `skills/close/SKILL.md:550`: "drop the `refs/heads/` prefix first" follows "Each line it p | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:188:F11` | The tracker is `CODEO_TRACK` when set" is slightly loose, since the scripts use `${CODEO_T | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:188:cleanup-skill-line-52` | `skills/cleanup/SKILL.md:52` says an issue whose only failed proof is `name` "still gets i | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:194:G7` | `codeo-container.sh --login-from-serve` is accepted from any local caller, who can point ` | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:194:round2-deferred-minors` | the recorded-override matcher does not track code fences inside `## Notes`; … `doctor`'s C | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:195:F1` | a `CODEO_GITHUB_LOGIN` that *matches* the pushed owner passes `verify` and `take` (with th | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:195:F2` | `README.md:339` (init, "It writes") still says "A failed assignment is reported in the clo | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:195:F3-F5` | `close-16` says to remove "the login `user whoami` prints", which is `<login><TAB><type>`; | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:196:F6` | A failing first take loses the issue's place in the queue; documented. Restoring the wait  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:196:F7` | `README.md` (about lines 460-466, hook order and `hooks.onLeaseChange` wording) … Known ga | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:196:F10` | `user_label` in `scripts/live.sh:121-127` falls back to `git config user.name` or the assi | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:196:F11` | `clear` and `sweep` never delete the old-layout `refs/codeo/live/<N>/<machine>`; where the | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:196:F12` | The skills' exit-3 text does not say that a step 0 that needed `--override` must pass it a | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:196:F36` | `release-all <M>` removes `waiting/*-<M>.md` without checking the login or checkout, so an | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:196:F39` | An owner's steal is guarded by the live signal only, not by the lease's age, so a second c | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:196:stash-card-ready` | In `/codeo:close`'s stash path, after `release-all` exits 1 the assignee is still removed  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:196:round3-followups` | `clear` with no cached login makes one bounded lookup and up to two deletes (24 s at the d | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:196:deferred-minors` | SIGKILL and SIGHUP between publish and the end of the hooks leave the lease for a manual ` | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:197:F7-F9` | `skills/plan/SKILL.md:264` (`inflight.sh --except <N>`) states no stop on exit 1 … The sev | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:197:F12` | The tracker recognises its comment only by author association (decision Q4-a); a login who | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:197:F20` | `README.md:578` says … "the move to In progress is refused with `board: skipped`". In a ho | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:197:F21-F27` | (F23) `skills/init/SKILL.md` steps 6.5 and 9: the assignee re-read does not exempt the act | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:197:hosted-proxy-push-untested` | the atomic push through a hosted-session proxy could not be tested here (`init` fails clos | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:197:resume-skipped-assignee` | 'Resume skipped when the stash left an assignee' … is conservative, not unsafe; left as is | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:197:review-minors` | `mark` verify treats a row erased entirely as success and matches any active row of that k | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:198:later-work-round1` | `skills/triage/SKILL.md` lines 84 and 199 still describe a draft as `new-<slug>/` and say  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:198:later-work-round2` | the triage `must_lack` guards cover four of the ten sites that moved from `## Outcome` to  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:199:F21` | Credentials in `CODEO_REPO_URL` (`https://user:TOKEN@github.com/o/n.git`) reach the `codeo | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:199:F24` | The sandbox's repository check runs after the sandbox is created and its start script has  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:199:F26` | `volume_labels` joins three labels with `$'\001'` in the launcher, which must run on bash  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:199:F30` | `codeo rm --force` with `/workspaces` mounted from another volume or an unreadable mount r | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:200:F4` | `/codeo:init`'s resume of a stashed dossier written by a newer codeo has no skew check; `l | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:200:F9` | `doctor` reads `plugin.ref` from `.codeo/config.json`, which only the container scripts re | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:200:F5-F8-F11` | the footprint in `plan.md` omits `lib/env.sh`, `tests/init.test.sh` and `tests/readme.test | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:200:F23` | One stray newer stamp (a pre-release run once on a project pinned to an older release) lea | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:200:F25` | The refusal for an unreadable stamp ends "update this codeo", while the docs say updating  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:200:F29` | A non-string `plugin.ref` reads as `not pinned`; `plugin.repo` goes into the install URL w | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:200:F24-F26-F27-F28-F30-F31` | `config-keys` shows an array element as `suites.[].paralel` without an index or name, and  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:200:F14-F15-F16` | The fence skip in `lib/version.sh` toggles only on a line starting with three backticks; a | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:204:G4` | the send-back waits for the next run's step 9. This is the design ruled in round 2 of impl | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:204:G7` | The push-before-`pr create` check joins the two steps' text, so any `git push` in step 4 p | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:204:G8` | On a return from review the staged rename waits for step 7; a run interrupted before it co | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:204:J1` | a pull request merged in that window leaves no record of its number, `/codeo:close` stops  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:204:J2` | \"step 3 sends nothing back there and the run goes on to steps 6-7\" sits in the first con | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:204:J3` | \"the two resumed rows\" is ambiguous with three rows named \"resumed\". | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:204:J4` | The comment says \"the live dossier on the base side of the move still fails\" but only th | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:204:J5` | `lock.sh verify --override` writes its `override:` line into the local `init.md` | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:204:deferred-minors` | Open and left as deferred minors: step 3's sentence for the resumed-after-`pr create` row  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:206:G3` | `docs/extension-points.md` (the `cleanup/removal-command` section) says `{{N}}` \"prints a | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:206:G4` | The README skills-table row says \"it stops listing them\", and the stderr note says recor | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:206:G5` | The `scripts/intake.sh` header says `commit` puts the directory \"as it stands in the work | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:207:F15` | main's `## Unreleased` section (#181) stays in `CHANGELOG.md`, so the first `assemble` aft | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:217:F12` | `tests/inventory.test.sh` changed (the init rule count 11 → 12) and is not in `plan.md`'s  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:224:readme-omissions` | Later work: the README omissions Q1 left out (the older ones; the #217 and #207 ones are i | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:227:F1` | `tests/meta-skill.test.sh` (one needle at `:109`, commit `0b852fe`) is outside the plan's  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:239:deferred-minors` | No linked-worktree test for `seq_file` was added (accepted gap: the plan's Review Focus as | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:240:r5F1` | `docs/home-checkout.md:66`: \"the hook returns early\" is wrong for a `git -C <worktree>`  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:240:r5F2` | state the refusal of a newest `Config schema:` that is not a number as unconditional; `too | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:240:r5F3` | `.devcontainer/codeo.1:65` and `go --help` say an init or verify failure is followed by th | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:240:parked-minors` | Parked minors from the task reviews, none blocking: the schema-refusal message could name  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:243:F4` | `overlap.sh --outside 243` prints `.sbx/README.md` and `tests/devcontainer.test.sh`, which | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:244:K5` | A merged close can post a second total comment when step 16 keeps the lock and the re-run  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:244:F9` | `tests/clock-skills.test.sh` is outside the footprint; `plan.md` has no round 2, so it is  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:244:deferred-minors` | Minor findings deferred, none blocking: the exact-60 s boundary has no fixture; `FOO=1 gh  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:249:F7` | `tests/containers.test.sh:390-394` checks that the template Dockerfile and `templates/cont | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:256:F2` | `tests/live-signal.test.sh:305-312` — the `rc` file is never reset (reviewer: unreachable  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:256:F3` | the `wslinfo` stub in `tests/host.test.sh:94` ignores its arguments. | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:256:F4` | no test for `mirrored\r`. | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:256:F5-F6` | `README.md:304`, `.devcontainer/README.md:230` and `.sbx/README.md:171` say `wslinfo` \"pr | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:257:F1` | `scripts/intake.sh:176-178` ends \"so neither puts back another engineer's file\", broader | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:257:F2` | `CONTRIBUTING.md:13` says \"everything under\" `templates/`, `.devcontainer/` and `.sbx/`  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:257:F3` | `scripts/inflight.sh:20` and `docs/handoff.md:280` say the wait ends when `close` \"writes | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:259:F8` | In codeo's own checkout, doctor's `containers` line for a `newer` copy says \"the plugin i | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:259:F10` | `.devcontainer/README.md:308` lists only older, edited and missing as the causes of `--che | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:259:deferred-minors` | `--stamp`'s awk replacement regex is not bounded to nine digits like the reader, so a hand | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:262:deferred-minors` | a project that adopts codeo with the codename `codeo` is read as codeo's own repository (T | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:263:N9` | The zsh `_codeo` returns the status of its last `_describe`, so `codeo h<Tab>` returns 1 a | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:263:N10` | For bash-completion 1.x the pages say to add the `source` line to `~/.bashrc` and then \"o | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:265:F15` | `prepare` does not check that `release/vX.Y.Z` was cut from `origin/<base>`; the checklist | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:265:F19` | failures after the push exit 1 with the tag public, a failing `git tag` exits 128 under `s | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:265:F20` | `--commit` accepts any ancestor of `origin/<base>` that carries the right version, not onl | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:265:F25` | `tests/install.test.sh:236-239` (`t_latest_is_highest_release`): the change replaced the h | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:265:F26-F28` | `tests/release.test.sh:758` fails whenever `tests/install.test.sh` contains `v1.0.15`; a l | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:265:deferred-minors` | `usage()` is unused; several assertions could name their message (`not higher`, `does not  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:286:F58` | `Config schema: 1 (adds …)` does not match the regex at `tools/changelog.sh:126`, so the r | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:286:F56` | the `close.md` overlay matches the lock's `volume:` against `^@CODENAME@-[0-9]+$`, which o | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:289:F5` | `t_update_hung_fetch_ends_within_the_timeout` exercises the curl stub's `--max-time`, whic | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:289:F8` | The `else` branch at `templates/containers/.devcontainer/codeo` line 2537 ... can never ru | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:289:F13` | `docs/updating.md`'s flowchart puts \"verify every file\" before \"download the eight file | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:289:F14` | An interrupt during the `--version` tag lookup is swallowed ... bash carries on and instal | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:289:F15` | The `update` help's ENVIRONMENT omits `CODEO_ROOT` and `CLAUDE_CONFIG_DIR` (both read for  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:289:F16` | The completion-only `--check` output ... is not described as such, and the prose still def | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:289:F17` | `changelog.d/289.md` lists four commands whose downloads got timeouts; `shell`, `serve`, ` | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:289:codeo-root-help` | `CODEO_ROOT` help and man entries (Task 3) and the `awk` link in the test sandbox (Task 5) | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:290:F3` | `.devcontainer/README.md:748` (and its template) says a volume of another owner, repositor | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:290:F4` | `codeo.1:63` and the `codeo list` help ... write `\fBcodeo\-\fIN\fR` where the rest of the | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:290:accepted-minors` | the `ruleset-review` page does not say a final `/*` owns direct children only; ... no comm | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:291:F4` | README:471 and the init overlay quote the skip line as `skipped <name>: refused`; `home-la | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:291:F5` | `cmd_authorize` in `codeo-serve.sh` writes the key line and `serve.conf` on WSL1 and only  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:291:F6` | Criterion 2's test skips without `sshd`; confirm on this branch's CI log that it passes an | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:291:F7` | The holder flowchart in `.devcontainer/README.md:478-500` sends `T -- yes` straight to `R` | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:291:F9` | `tests/codeo-pool.test.sh:37`, `tests/host-launch.test.sh:468` and `tests/serve.test.sh:41 | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:291:F10` | `do_status` in `codeo-serve.sh` prints `serve: <name> missing` while a first start is stil | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:291:F11` | `cmd_install` after the volume-suffix upgrade calls `drop_line` with no key and removes ev | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:291:F12` | `home-launch.sh:223-227` counts a timed-out `ping` or `status` as answered and labels it ` | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:291:F13` | `take_start_lock` (`codeo-serve.sh:275-277`): when the moved lock proves live, a third req | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:291:F14` | `lock_taken` (`codeo-serve.sh:334`) needs at least one space and at most one `#` | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:291:F15` | the \"same rule\" comments on `label_is_mine` and `local_has` overstate the match with `co | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:292:F7` | `tests/init.test.sh` (`an_unattended_run_adopts_another_project`) fails inside any codeo c | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:292:F9` | `changelog.d/292.md:1` says `Safe to bump mid-workflow: yes`, but the change bumps three m | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:292:F10` | `docs/setting-up.md:116` attaches \"and its `origin` is this repository\" to both the scri | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:292:F11` | The comment above `remote_ref` (`codeo-container.sh:463-466`) says git runs with prompts o | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:292:F12` | `tests/doctor.test.sh:717-726` repeats `image-check.sh`'s folder-to-command mapping, so a  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:292:F13` | SIGHUP is not trapped. bash 5 removes the export directory on HUP through the EXIT trap; b | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:292:parked-minors` | Parked Minors, none blocking: the stub kill relies on the script being docker's direct par | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:293:F1` | Criterion 1 is unmet ... file the follow-up first, and either change the PR to `Refs #293` | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:293:F9` | `docs/skills.md` and `docs/updating.md` changed outside the plan's footprint; they are nee | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:293:F10` | `ruleset-claims` probes only `refs/heads/codeo-live/1/a/b`; codeo also writes `codeo-live/ | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:293:F12` | `tools/rulesets.sh` compares the CODEOWNERS owner case-sensitively (GitHub logins are not) | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:293:F14` | a partial live `exclude` such as `refs/tags/v0*` makes doctor fail `ruleset-tags` where `c | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:293:F15` | The `ruleset` ok line ... counts every required check in the rules, including ones not in  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:293:F16` | On a jq error, `ruleset-bypass`, `ruleset-branches` and `ruleset-tags` fail with `no activ | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:293:F17` | The pages say a ruleset written with `**/` is not matched; `refs/heads/**/x` is matched, o | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:293:F18` | `scripts/codeo-init.sh` runs `git ls-remote https://github.com/<repo>.git` whenever it wri | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:294:F6` | `/codeo:doctor` was replaced by `scripts/doctor.sh` and `image-check.sh` and `sshd` was in | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:294:wsl2-plugin-mismatch` | A WSL2 note: the Claude Code plugin there is v1.0.11 against a v1.1.0 host command and `pl | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:294:keychain-partial` | The Mac's keychain check ran for the locked case only; `codeo done` and the unlocked `code | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:298:serve-live-owner-header` | the stale `CODEO_OWNER` owner-slug text in the `tests/serve-live.sh` header | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:299:F3` | `docs/troubleshooting.md:32-36` and `:59` call the recorded login the one `codeo serve ins | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:299:troubleshooting-30` | `docs/troubleshooting.md:30` sends a reader to `codeo serve check` and `codeo serve instal | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:299:F4` | `docs/uninstalling.md:56` says to run `codeo serve uninstall` on a pool host \"when it ran | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:299:F5` | The mismatch refusal's way out, `codeo serve install` there, does not work on a pool host  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:299:F6` | Comments at `codeo-serve.sh:163` and `:636` and `codeo-container.sh:781`, and `request_log | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:299:F7` | `tests/codeo-help.test.sh` is outside the plan's footprint (round 1's F6; first-round plan | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:301:F6` | the suite's `paths` in `.codeo/config.json` do not list `README.md`, `install.sh` or `tool | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:301:parked-minors` | \"at the same URL\" is exact for `setup` and `doctor` only when `CODEO_PLUGIN_URL` is set. | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:302:F1` | with an unwritable `TMPDIR`, `fill` exits 1 with mktemp's raw message and not one `codeo:` | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:302:F2` | `docs/skills.md` (purpose paragraph) and `docs/first-workflow.md` (step 1) say the issue \ | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:302:F3` | `lib/issue-start.md` path 5 reads as a standalone start, but `codeo issue <N>` looks the b | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:302:F4` | `skills/issue/SKILL.md` step 6 does not say what to do when `add` exits non-zero | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:302:F5` | `skills/issue/SKILL.md` step 6 does not say to re-run `add` after a change requested at th | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:302:cosmetic-left` | Left alone as cosmetic: no blank line before `### Reference` in a body that has none, and  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:307:F1` | `tests/init.test.sh:33-34`: the comment says the container's image \"never matches\" the s | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:307:F2` | `tests/manpage.test.sh` fails at base and on this branch (`mandoc: .devcontainer/codeo.1:1 | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:308:F9` | `tests/home-launch.test.sh` (four hung-host cases) and `tests/codeo-pool.test.sh` ... fail | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:308:G1` | `changelog.d/308.md:3` says the eight files no longer find a real `sbx`, `docker` or `code | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:308:G2` | the guard still lets through `PATH=\"${PATH:+$PATH:}/usr/bin\"` (a `}` before the director | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:308:G3` | the comment at `tests/serve.test.sh:202-204` says \"a host tool cannot change a result\";  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:308:G4` | `tests/codeo-command.test.sh:1936` (`cm_tty`) appends `$mirror`, which holds a real `git`  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:308:G5` | the guard's skip of `tests/fixtures/system-mirror.sh` (`tests/system-path.test.sh:93`) is  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:308:G6` | the headers at `tests/home-launch.test.sh:5` (\"only a stub ssh\") and `tests/serve.test.s | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:309:F2` | `docs/quickstart.md:62` still says nothing about what `serve uninstall` leaves, so the iss | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:309:F3` | `docs/troubleshooting.md:105` says anyone but the assignee \"stops at its assignee check ( | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:309:F4` | `changelog.d/309.md:4` says `home`, `issue` and `shell home` \"check Docker first\", witho | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:309:F5` | `docs/setting-up.md:98` ... could be read as covering a missing `serve.conf`; ... no line  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:310:F2` | the committed plan's Task 3 step 1 and the Q3 text in `plan.md` assert `current_user_can_b | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:310:F3` | the plan's last Review Focus bullet says Task 3 reads that the admin bypasses the issue-br | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:310:F4` | the \"Built\" row of `implement.md` says `apply` updated `main-checks` and `release tags`; | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:312:F8` | `strip_dossiers` runs `tr` and `grep` twice per file, so `manifest` and `run` are slow on  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:312:F13` | the Dockerfiles' `curl … / bash && agy --version` fails the image build when the installer | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:312:F25` | a plain question about agy to a skill without a review point (\"/codeo:doctor — is agy sig | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:312:F40` | `scripts/review.sh:221` reads exit 3 as a timeout; only the stub produces it, and the fixt | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:312:F56` | the seven no-review-point skills say \"if the engineer's words ask for agy\" and do not na | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:312:F65` | `guard_path` calls `realpath`, absent on macOS 12 and older (set -e exits 127, no document | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:312:F67` | `header_re` needs `#<digits>`, so a pre-number intake draft's header or one after a byte-o | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:312:F68` | \"the same criteria and diff\" is not exact (Claude's reviewer diffs by SHA, which include | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:312:F69` | `scripts/review.sh:91`, `(.review.agy // {}) / type` turns `\"agy\": false` into `{}`, so  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:312:F70` | `docs/dossier.md:377` says that when agy was asked for the round records \"two labels, `## | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:312:F71` | `agy_failure_cause` (`scripts/review.sh:244`) looks for \"Authentication required\" in the | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:312:F72` | `header_re` allows leading whitespace, so an unchanged diff context line such as ` # Issue | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:312:F73` | `sign-in no` means \"`agy usage` reported no sign-in\", but `status` maps every non-zero e | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:312:F74` | the exit-15 row in `docs/review-engine.md:111` (\"at `qc`, or *stop*\") does not say that  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:312:F75` | the Engine-cue line in the seven no-review-point skills has no \"ask when ambiguous\" sent | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:312:known-minors` | `scripts/review.sh settings` swallows a missing config (`codeo_cfg // true`); the containe | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:312:plan-contradicts-sign-in` | The approved plan, `docs/plans/2026-12-07-agy-second-reviewer-312.md`, still says `! agy`  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:312:fixture-older-wording` | The fixture `tests/fixtures/dossiers/good-qc-no-independent-review` and `tests/qc-verdict. | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:314:F1` | `tests/manpage.test.sh:142-152`: the renderer-free check does not flag every empty paragra | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:314:F2` | `tests/manpage.test.sh:3-4`: the header comment says the page \"is read as text … not rend | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:314:F3` | without a renderer the render case prints `skip: no man renderer` once per copy, so twice. | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:322:deferred-minors` | an empty-string `plansDir` makes `touched` never fire; `require_clone` is a deny-list and  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:322:first-wiki-publish` | save a first page in the wiki editor so `<repo>.wiki.git` exists; sign agy in on their mac | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:324:env-test-failures` | the `codeo-pool` and `home-launch` tests count the VS Code server's own `sleep 1` watcher  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:325:F13` | `home-launch.test.sh` fails in the full suite on `main` too (see Suite); `/codeo:triage` m | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:325:F31` | #342's Description says writes \"outside the tree were denied\"; the probe target `outside | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:326:F5` | a dedicated test-location setting for landed spec tests (for example `suites[].testPaths`) | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:326:F6` | The branch changed two files outside its footprint: `tests/readme.test.sh` ... and `tests/ | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:326:F9` | In `scripts/review.sh` `run()`, the spec-test guard runs `real=$(realpath -- \"$f\")` unde | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:326:F10` | Landed spec tests are still untracked when step 5's deploy-hook clean-tree check runs. Tha | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:326:F11` | the signal window after `ln` in `land`; umask 002 is untested; no direct test hands a host | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:326:F20-residual` | the two F20 items round 4 of `implement.md` did not take: the temp-name collision and the  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:326:reviewer-minors-left` | `docs/review-engine.md:115` says \"one of the six named causes\" while step 4a now also re | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:334:pool-flag` | without `--pool` on a host that has a pool, `tests/serve-live.sh`'s real start can land on | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:334:F2` | `tests/host-launch.test.sh:632-673`: five new `source \"$f\"` lines raise shellcheck SC109 | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:334:F3` | `case_` not `local` and `c` reused as an exit code in the Task 1 cases; `second_wording` a | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:335:deferred-minors` | an untested whitespace/control-character login, a host key that is not a regular file | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:403:F1` | a `merge --ff-only` that fails on a strict fast-forward ... prints the `diverged from orig | filed #514 (consolidated from #477) | 2026-12-20 |
| `qc:403:F2` | with neither `timeout` nor `gtimeout` (stock macOS host clone) every run prints the \"brew | filed #514 (consolidated from #477) | 2026-12-20 |
| `qc:403:F3` | the help text says `CODEO_HOME_SYNC_TIMEOUT` \"bounds its network steps\"; it bounds only | filed #514 (consolidated from #477) | 2026-12-20 |
| `qc:403:F4` | the `plugins.sh` refresh is unbounded and silent before `shell home`/`open home` opens, so | filed #514 (consolidated from #477) | 2026-12-20 |
| `qc:403:F5` | on a freshly cloned private-repo home container the sync fetches before `gh auth setup-git | filed #514 (consolidated from #477) | 2026-12-20 |
| `qc:403:F6` | no `wiki.md` seed overlay, so a `--containers` project's `/codeo:wiki` does not run the sy | filed #514 (consolidated from #477) | 2026-12-20 |
| `qc:403:F7` | `docs/troubleshooting.md` says the sync \"never changes a checkout it does not fast-forwar | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:403:F8` | `case_bounded_under_load` uses a stub that exits 124 at once; no test lets a real fetch ha | filed #514 (consolidated from #477) | 2026-12-20 |
| `qc:403:F9` | `.devcontainer/README.md` says the sync prints \"one line starting `home:`\", but a pin mo | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:403:F10` | `review.test.sh` `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fail | dismissed — container-only rm-guard harness artefact, passes on native Linux | 2026-12-18 |
| `qc:451:F1` | `docs/handoff.md:544-545` and the `scripts/usage.sh` header say the zone is `Z` or `±HH:MM | dismissed — F4 is the same container-only rm-guard artefact; F3 speculative for an unparsed field; F1, F2 wording | 2026-12-18 |
| `qc:451:F2` | `docs/clock.md:265`: the new sentence sits between \"needs `--since`\" and \"Without it, i | dismissed — F4 is the same container-only rm-guard artefact; F3 speculative for an unparsed field; F1, F2 wording | 2026-12-18 |
| `qc:451:F3` | no test runs `clock.sh snap` with an offset `ts` in the agy record; it passes today becaus | dismissed — F4 is the same container-only rm-guard artefact; F3 speculative for an unparsed field; F1, F2 wording | 2026-12-18 |
| `qc:451:F4` | `tests/review.test.sh` case `run_repo_context_fails_closed_when_a_header_file_cannot_be_re | dismissed — F4 is the same container-only rm-guard artefact; F3 speculative for an unparsed field; F1, F2 wording | 2026-12-18 |
| `qc:455:F1` | `:(exclude,literal)<path>` (`scripts/review.sh:596-614`) also matches everything below a d | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:455:F2` | `docs/review-engine.md:148` says the diff leaves out \"a symbolic link, a submodule or a d | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:455:F3` | `pr_defaults_to_origin_baseBranch_and_honours_base` (`tests/review-pr.test.sh:202-216`) po | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:455:F4` | The header guard runs on the cut `diff.patch`; a context line ` # Issue #5 — foo.bar` cut  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:455:F5` | Any `git diff` failure after the base resolved (for example \"Argument list too long\" fro | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:455:F6` | `CODEO_REVIEW_PR_DIFF_MAX` with 20 or more digits passes `^[1-9][0-9]*$` and overflows the | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:455:F7` | `run pr -- <file>` exits 2 (`unknown option for pr: --`); the usage text does not promise  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:455:minors` | the `plansDir` exclusion is a git glob pathspec ... stderr of `git diff` is dropped ... `h | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:456:R2-3` | `proof_fetch` ... and `ensure_clone` ... place the host's `GH_TOKEN` in the environment of | filed #475 | 2026-12-18 |
| `qc:456:R2-7` | git older than 2.31 ignores `GIT_CONFIG_COUNT`, so the scoped helper silently does nothing | filed #475 | 2026-12-18 |
| `qc:456:R3-4` | With a token held, a curl failure or API 5xx has no public fallback (only 401/403 retry). | filed #475 | 2026-12-18 |
| `qc:456:R3-6` | On a fresh container with no `gh` login, the in-container plugin install has no credential | filed #475 | 2026-12-18 |
| `qc:456:R3-7` | `install.sh claude_at` puts `GH_TOKEN` in the whole `claude` process environment, broader | filed #475 | 2026-12-18 |
| `qc:456:R4-6` | `proof_fetch` in `codeo rm` replaces the container's own git credentials with the host tok | filed #475 | 2026-12-18 |
| `qc:456:R5-1` | `docs/setting-up.md` says that for a private codeo repository you fetch `codeo-init.sh` wi | filed #475 | 2026-12-18 |
| `qc:456:R5-2` | The `codeo serve`, `open` and `done` help pages name neither `GH_TOKEN, GITHUB_TOKEN` nor | filed #475 | 2026-12-18 |
| `qc:456:R5-3` | `upd_git ls-remote ... >/dev/null 2>&1` runs `gh_token_load` in the main shell with stderr | filed #475 | 2026-12-18 |
| `qc:456:R5-4` | inside the container `devcontainer-start.sh` still runs `gh auth setup-git` before `plugin | filed #475 | 2026-12-18 |
| `qc:456:R5-5` | `docs/updating.md` says a rejected token \"still fails, with a hint at the token, for a fi | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:456:F9` | `overlap.sh --outside 456` prints `docs/container-templates.md`, `tests/cmd-mode.test.sh`  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:456:branch-mode-5xx` | branch mode cannot tell a public 404 from a public 5xx or timeout after a rejection, so th | filed #475 | 2026-12-18 |
| `qc:457:N4` | a PR's own `mac-check` exiting 3, 124 or 255 reads as infrastructure (exit 4, label kept, | filed #476 | 2026-12-18 |
| `qc:457:N8` | the 60000-byte cut in `gate_compose_comment` can split a multibyte character. | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:457:N9` | the man page and host help say \"the latest main of origin\" where the gate uses the confi | filed #476 | 2026-12-18 |
| `qc:457:N10` | the host command exits 1 both for \"plugin not found\" and for \"a gate failed\", so a tim | filed #476 | 2026-12-18 |
| `qc:457:N11` | the `tests/doctor.test.sh` shared `GIT_CONFIG_GLOBAL` flake predates this change (commit ` | filed #476 | 2026-12-18 |
| `qc:457:N17` | A PR whose head or base keeps moving gets a fresh \"will be re-validated\" comment on ever | filed #476 | 2026-12-18 |
| `qc:457:kill-escalation` | the lack of a KILL escalation when a PR's `mac-check.sh` ignores TERM. | filed #476 | 2026-12-18 |
| `qc:457:gitattributes-stage-pr` | a pull request's `.gitattributes` can still shape `review.sh`'s `stage_pr` input (#455's c | filed #476 | 2026-12-18 |
| `qc:457:N19` | The gate assumes codeo's own repository layout: `scripts/qc-verdict.sh`, `scripts/containe | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:457:N20` | `docs/configuration.md:106` ... and `docs/troubleshooting.md:420` ... still say a pull req | filed #476 | 2026-12-18 |
| `qc:457:N21` | `scripts/gate.sh --help` still prints a planning note, \"validate one PR (the later tasks | filed #476 | 2026-12-18 |
| `qc:457:N22` | a gh or network failure on the permission read is a refusal ... so the oldest queued PR is | filed #476 | 2026-12-18 |
| `qc:457:N23` | A remote run ended by a signal from the Mac's side (a shutdown, an sshd restart) exits 143 | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:457:N24` | `gate-mac.sh:60-63` installs its HUP/INT/TERM trap only after `mac-check.sh` starts, and a | filed #476 | 2026-12-18 |
| `qc:457:N25` | A SIGKILL'd gatekeeper leaves its `setsid` children running ... which contradicts \"On eve | filed #476 | 2026-12-18 |
| `qc:457:N26` | `gate status` probes the lock by briefly taking it, so a `run` or `next` started at that i | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:457:N27` | The exit-1 row of `docs/gate.md` says the label is removed, but under a plain `run` the ex | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:457:deferred-minors` | multi-line failure text lacks the `codeo gate: ` prefix after its first line on stderr; `d | filed #476 | 2026-12-18 |
| `implement:467:promised-doc-gaps` | the `codeo gate status` wording in `codeo.1` and `codeo gate --help` (it also prints the q | filed #475 and #476 | 2026-12-18 |
| `qc:463:F11` | `scripts/clock.sh` ~395-398 (the `table` token block) drops the All models row only when t | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:463:F12` | the comment's Tokens-by-model block is skipped only when the record has no `models` key, s | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:463:F13` | Both `changelog.d/455.md` (on `main`) and `changelog.d/463.md` now say `Config schema: unc | dismissed — v1.3.0 already shipped | 2026-12-18 |
| `implement:463:docs-skills-md-untrue` | `docs/skills.md` lines 83, 121, 158 and 193 still say each step prints its time and token  | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `implement:463:parked-minors` | the footnote-before-block order is not asserted in a test; the `Log line(s)` footnote coun | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:467:F7` | `changelog.d/455.md` says it \"runs once, on demand, and no skill calls it yet\"; in the s | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:467:F8` | `docs/skills.md:377` reads \"`gate`, printed only when `gate.mode` is `local`\" and then t | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:467:F9` | `changelog.d/457.md` line 1 credits `clock.*` keys to #457's fragment (they are #463's); t | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:467:F10` | `docs/review-engine.md:56`: the paragraph opens \"Only the engineer's words in the invocat | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:467:F11` | `docs/gate.md:85`: \"any other invalid `gate.mode` value (any value but `github` or `local | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `qc:467:F12` | An empty-string `gate.mode` makes `doctor.sh` print no `gate` row (`doctor.sh:196,877`) | filed #476 | 2026-12-18 |
| `scan:39` | every item decided | scanned | 2026-12-18 |
| `scan:44` | every item decided | scanned | 2026-12-18 |
| `scan:47` | every item decided | scanned | 2026-12-18 |
| `scan:50` | every item decided | scanned | 2026-12-18 |
| `scan:52` | every item decided | scanned | 2026-12-18 |
| `scan:55` | every item decided | scanned | 2026-12-18 |
| `scan:57` | every item decided | scanned | 2026-12-18 |
| `scan:61` | every item decided | scanned | 2026-12-18 |
| `scan:67` | every item decided | scanned | 2026-12-18 |
| `scan:69` | every item decided | scanned | 2026-12-18 |
| `scan:71` | every item decided | scanned | 2026-12-18 |
| `scan:73` | every item decided | scanned | 2026-12-18 |
| `scan:76` | every item decided | scanned | 2026-12-18 |
| `scan:83` | every item decided | scanned | 2026-12-18 |
| `scan:87` | every item decided | scanned | 2026-12-18 |
| `scan:96` | every item decided | scanned | 2026-12-18 |
| `scan:97` | every item decided | scanned | 2026-12-18 |
| `scan:98` | every item decided | scanned | 2026-12-18 |
| `scan:100` | every item decided | scanned | 2026-12-18 |
| `scan:102` | every item decided | scanned | 2026-12-18 |
| `scan:107` | every item decided | scanned | 2026-12-18 |
| `scan:108` | every item decided | scanned | 2026-12-18 |
| `scan:112` | every item decided | scanned | 2026-12-18 |
| `scan:113` | every item decided | scanned | 2026-12-18 |
| `scan:116` | every item decided | scanned | 2026-12-18 |
| `scan:122` | every item decided | scanned | 2026-12-18 |
| `scan:126` | every item decided | scanned | 2026-12-18 |
| `scan:131` | every item decided | scanned | 2026-12-18 |
| `scan:132` | every item decided | scanned | 2026-12-18 |
| `scan:133` | every item decided | scanned | 2026-12-18 |
| `scan:144` | every item decided | scanned | 2026-12-18 |
| `scan:145` | every item decided | scanned | 2026-12-18 |
| `scan:146` | every item decided | scanned | 2026-12-18 |
| `scan:149` | every item decided | scanned | 2026-12-18 |
| `scan:151` | every item decided | scanned | 2026-12-18 |
| `scan:152` | every item decided | scanned | 2026-12-18 |
| `scan:154` | every item decided | scanned | 2026-12-18 |
| `scan:157` | every item decided | scanned | 2026-12-18 |
| `scan:161` | every item decided | scanned | 2026-12-18 |
| `scan:163` | every item decided | scanned | 2026-12-18 |
| `scan:166` | every item decided | scanned | 2026-12-18 |
| `scan:168` | every item decided | scanned | 2026-12-18 |
| `scan:170` | every item decided | scanned | 2026-12-18 |
| `scan:171` | every item decided | scanned | 2026-12-18 |
| `scan:173` | every item decided | scanned | 2026-12-18 |
| `scan:176` | every item decided | scanned | 2026-12-18 |
| `scan:177` | every item decided | scanned | 2026-12-18 |
| `scan:179` | every item decided | scanned | 2026-12-18 |
| `scan:181` | every item decided | scanned | 2026-12-18 |
| `scan:182` | every item decided | scanned | 2026-12-18 |
| `scan:190` | every item decided | scanned | 2026-12-18 |
| `scan:192` | every item decided | scanned | 2026-12-18 |
| `scan:193` | every item decided | scanned | 2026-12-18 |
| `scan:201` | every item decided | scanned | 2026-12-18 |
| `scan:213` | every item decided | scanned | 2026-12-18 |
| `scan:220` | every item decided | scanned | 2026-12-18 |
| `scan:223` | every item decided | scanned | 2026-12-18 |
| `scan:233` | every item decided | scanned | 2026-12-18 |
| `scan:234` | every item decided | scanned | 2026-12-18 |
| `scan:246` | every item decided | scanned | 2026-12-18 |
| `scan:251` | every item decided | scanned | 2026-12-18 |
| `scan:261` | every item decided | scanned | 2026-12-18 |
| `scan:264` | every item decided | scanned | 2026-12-18 |
| `scan:267` | every item decided | scanned | 2026-12-18 |
| `scan:268` | every item decided | scanned | 2026-12-18 |
| `scan:271` | every item decided | scanned | 2026-12-18 |
| `scan:272` | every item decided | scanned | 2026-12-18 |
| `scan:273` | every item decided | scanned | 2026-12-18 |
| `scan:297` | every item decided | scanned | 2026-12-18 |
| `scan:303` | every item decided | scanned | 2026-12-18 |
| `scan:336` | every item decided | scanned | 2026-12-18 |
| `scan:338` | every item decided | scanned | 2026-12-18 |
| `scan:451` | every item decided | scanned | 2026-12-18 |
| `qc:421:F1` | doctor-cases `defined_names` matches only `name() …` | dismissed — #478 closed not_planned (backlog consolidation) | 2026-12-20 |
| `qc:421:F2` | CONTRIBUTING.md guard sentence overstates "two parts list" | dismissed — #478 closed not_planned (backlog consolidation) | 2026-12-20 |
| `qc:421:F3` | plugin-allow.tsv:3 comment names the wrong test file | dismissed — #478 closed not_planned (backlog consolidation) | 2026-12-20 |
| `qc:421:F4` | rulesets.test.sh:192-193 comment names the wrong stub location | dismissed — #478 closed not_planned (backlog consolidation) | 2026-12-20 |
| `qc:421:F5` | changelog fragment "finishes sooner" unmeasured | dismissed — minor changelog wording | 2026-12-18 |
| `qc:421:F6` | doctor-3 margin 8s under the 90s target | dismissed — not a defect today; revisit only if CI exceeds 90s | 2026-12-18 |
| `issue:461` | Docs that say less than the code does, Backlog | dismissed — consolidated into #407 (closed not_planned, board Done) | 2026-12-20 |
| `issue:462` | changelog.sh mixed Safe-to-bump notes, Backlog | dismissed — closed not_planned, board Done (backlog consolidation) | 2026-12-20 |
| `issue:475` | #456 token-handling leftovers, Backlog | ready | 2026-12-18 |
| `issue:476` | #457 queue leftovers; #473 closed, overlap gone | ready | 2026-12-18 |
| `issue:477` | #403 home-checkout sync leftovers, Backlog | dismissed — consolidated into #514 (closed not_planned, board Done) | 2026-12-20 |
| `scan:421` | every item decided | scanned | 2026-12-18 |
| `qc:473:F1` | `tests/fixtures/doctor-lib.sh` unsets only `CODEO_GATE_MAC_HOST`; `changelog.d/473.md:7` says the fixtures stop reading host `CODEO_*` | dismissed — #482 closed not_planned (backlog consolidation) | 2026-12-20 |
| `qc:473:F5` | `docs/gate.md:58` does not say a pin that is not a version is not checked | dismissed — #482 closed not_planned (backlog consolidation) | 2026-12-20 |
| `implement:473:deferred-minors` | the test gaps `implement.md` lists (TZ case, `CODEO_TEST_TIMES`/`GH_TOKEN_EXTRA` asserts, stub `tools/` leak, pin cases) | dismissed — #482 closed not_planned (backlog consolidation) | 2026-12-20 |
| `qc:473:F2` | `doctor.sh:918-920` pin-mismatch `elif` hides the timeout and ssh results | dismissed — cosmetic; matches the existing fail-fast `elif` chain | 2026-12-18 |
| `qc:473:F3` | `doctor.sh:100-109` runs the checkout's `tools/shellcheck.sh --pin`, up to 10 s | dismissed — already bounded to 10 s and gives the right result | 2026-12-18 |
| `qc:473:F4` | plan footprint left out three test files the work needed | dismissed — plan-level note on an already-merged branch | 2026-12-18 |
| `qc:473:F6` | `review.test.sh` header-file case fails (127, want 15) on `origin/main` | dismissed — container-only rm-guard harness artefact, same as `qc:403:F10` and `qc:451:F4`; passes on native Linux and in CI | 2026-12-18 |
| `issue:478` | #421 case-guard and stale-comment leftovers, Backlog | dismissed — closed not_planned, board Done (backlog consolidation) | 2026-12-20 |
| `scan:473` | every item decided | scanned | 2026-12-18 |
| `issue:483` | Release v1.4.0 and enable local codeo gate with Mac Studio testing, Backlog, priority: high | ready | 2026-12-18 |
| `qc:483:F7` | CONTRIBUTING.md does not say macOS host checkouts fail doctor's `gate` row | filed #487 | 2026-12-18 |
| `qc:483:F8` | docs/gate.md "four things have not been run" goes stale after Part 2 | filed #487 | 2026-12-18 |
| `implement:483:doc-promises` | five documentation promises (installer lines, overlay pointer, usage.sh line, clock.sh comment, release-checklist step 5) | filed #487 | 2026-12-18 |
| `implement:483:minor-parked` | clock.md `±HHMM` and CONTRIBUTING `macMode off` ssh probe | filed #487 | 2026-12-18 |
| `issue:482` | #473 test-fixture, docs and test-hygiene leftovers, Backlog, priority: low | dismissed — closed not_planned, board Done (backlog consolidation) | 2026-12-20 |
| `branch:release/v1.4.0` | Merged via #485, still on origin | dismissed — engineer deletes merged release branches by hand | 2026-12-20 |
| `scan:483` | every item decided | scanned | 2026-12-18 |
| `issue:487` | Close the documentation leftovers from #483, Backlog, priority: low | ready | 2026-12-18 |
| `issue:489` | Support a reversible, per-user switch between GitHub CI and local (+ macOS) testing, not on the board, priority: medium | ready | 2026-12-19 |
| `qc:487:F1-F9` | Wording notes F1-F9 in the pages #487 wrote (installing, CONTRIBUTING, setting-up, release-checklist, clock, devcontainer README, 487 plan) | dismissed — #490 closed not_planned (backlog consolidation) | 2026-12-20 |
| `implement:487:parked-minors` | Two long release-checklist lines, long `ssh` sentence, `clock.sh:11` comment | dismissed — #490 closed not_planned (backlog consolidation) | 2026-12-20 |
| `implement:487:promises` | `ruleset-claims` unchecked under `gate.mode: local`; `plugin-pin` misses an older plugin on a direct `doctor.sh` run | filed #491 | 2026-12-19 |
| `issue:490` | Close the documentation wording leftovers from #487, Backlog, priority: low | dismissed — closed not_planned, board Done (backlog consolidation) | 2026-12-20 |
| `issue:491` | Check ruleset-claims under gate.mode local and fix the plugin-pin miss, Backlog, priority: medium | backlog | 2026-12-19 |
| `scan:487` | every item decided | scanned | 2026-12-19 |
| `qc:489:F1` | `review.test.sh` fails in this container (exit 127 from the `rm` shim) on the base as well | dismissed — container-only rm-guard harness artefact, same as `qc:403:F10`, `qc:451:F4` and `qc:473:F6` | 2026-12-19 |
| `qc:489:F2` | relative `XDG_CONFIG_HOME` used as given; symlinked `gate.json` replaced; 0700 claim | filed #493 | 2026-12-19 |
| `qc:489:F3` | docs say an effective `local` mode means nothing server-side protects the base branch | filed #495 | 2026-12-19 |
| `qc:489:F4` | CONTRIBUTING says a switched checkout stops `fail gate`, then that every macOS checkout fails it | filed #513 (consolidated from #494) | 2026-12-20 |
| `qc:489:F5` | weak assertions in `t_two_users_coexist_on_one_repository` and the doctor macMode/host test | filed #513 (consolidated from #494) | 2026-12-20 |
| `qc:489:F6` | invalid user `"mode":"bogus"` error does not name the user file | filed #493 | 2026-12-19 |
| `qc:489:F7` | troubleshooting `invalid JSON` for both bad JSON and wrong shape; man page synopsis `--sources` | filed #513 (consolidated from #494) | 2026-12-20 |
| `qc:489:F8` | `docs/setting-up.md` missing from the merged plan's footprint | dismissed — plan-level note on an already-merged branch, same as `qc:473:F4` | 2026-12-19 |
| `qc:489:F9` | running `codeo gate watch` keeps its mode after `config unset mode` | filed #493 | 2026-12-19 |
| `implement:489:parked-minors` | null/false/empty root message, missing repo.* "absent", GNU-only `stat -c`, missing tests, merged stderr in doctor | filed #513 (consolidated from #494) | 2026-12-20 |
| `implement:489:promise-ruleset-skip` | doctor's over-wide ruleset skip under a user-local mode | filed #495 | 2026-12-19 |
| `implement:489:promise-default-github` | move the committed `gate.mode` default to `github` once the switch has shipped | dismissed — old unverified non-blocking minors from archived dossiers, too broad to plan cleanly; resurface when the area is touched | 2026-12-20 |
| `issue:493` | Fix three behaviour defects left by the per-user gate-mode switch, Backlog, priority: medium | backlog | 2026-12-19 |
| `issue:494` | Close the documentation wording and test-strength leftovers from #489, Backlog, priority: low | dismissed — consolidated into #513 (closed not_planned, board Done) | 2026-12-20 |
| `issue:495` | Stop doctor skipping the base-branch ruleset checks for a local user, Backlog, priority: medium | backlog | 2026-12-19 |
| `issue:500` | Filed, no branch, board Status `Backlog`: codeo go aborts on a recovered hook denial | ready | 2026-12-19 |
| `qc:428:F1` | Plan Task 1 Step 3 names the wrong FAIL line (guard's name); deviation already in implement.md | dismissed — nothing goes wrong, plan already merged and archived | 2026-12-19 |
| `qc:428:rm-shim` | review.test.sh rm-shim case fails under the session rm wrapper at the merge base | dismissed — same container-only rm-guard harness artefact as qc:403:F10 and qc:451:F4 | 2026-12-19 |
| `scan:428` | every item decided | scanned | 2026-12-19 |
| `qc:433:F14` | #433 redaction gap, non-blocking | filed #508 | 2026-12-20 |
| `qc:433:F15` | #433 redaction gap, non-blocking | filed #508 | 2026-12-20 |
| `qc:433:F19` | #433 redaction gap, non-blocking | filed #508 | 2026-12-20 |
| `qc:433:F20` | #433 redaction gap, non-blocking | filed #508 | 2026-12-20 |
| `qc:433:F21` | #433 redaction gap, non-blocking | filed #508 | 2026-12-20 |
| `qc:433:F13` | #433 finding | dismissed — already fixed in #433 round 4/5 (qc.md round 5) | 2026-12-20 |
| `qc:433:F17` | #433 finding | dismissed — already fixed in #433 round 4/5 (qc.md round 5) | 2026-12-20 |
| `qc:433:F18` | #433 finding | dismissed — already fixed in #433 round 4/5 (qc.md round 5) | 2026-12-20 |
| `qc:433:F22` | #433 prose over-redacted into a misleading line | dismissed — accepted trade-off (redaction on the safe side) | 2026-12-20 |
| `qc:452:F4` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F5` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F6` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F7` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F10` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F11` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F12` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F13` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F15` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F16` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F17` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F18` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F19` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F20` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F21` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F22` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:452:F23` | #452 installer leftover, non-blocking | filed #509 | 2026-12-20 |
| `qc:362:F6` | #362 spike capture/record leftover, non-blocking | filed #510 | 2026-12-20 |
| `qc:362:F7` | #362 spike capture/record leftover, non-blocking | filed #510 | 2026-12-20 |
| `qc:362:F9` | #362 spike capture/record leftover, non-blocking | filed #510 | 2026-12-20 |
| `qc:362:F16` | #362 spike capture/record leftover, non-blocking | filed #510 | 2026-12-20 |
| `qc:362:F21` | #362 spike capture/record leftover, non-blocking | filed #510 | 2026-12-20 |
| `qc:362:F25` | #362 spike capture/record leftover, non-blocking | filed #510 | 2026-12-20 |
| `qc:362:F26` | #362 spike capture/record leftover, non-blocking | filed #510 | 2026-12-20 |
| `qc:362:F27` | #362 spike capture/record leftover, non-blocking | filed #510 | 2026-12-20 |
| `qc:362:F28` | #362 spike capture/record leftover, non-blocking | filed #510 | 2026-12-20 |
| `qc:362:F29` | #362 spike capture/record leftover, non-blocking | filed #510 | 2026-12-20 |
| `qc:392:F4` | pins.sh check is a text lint for the key compare | filed #510 | 2026-12-20 |
| `qc:392:F7` | tests/image-verify.test.sh outside the plan footprint | dismissed — the edit is needed and right | 2026-12-20 |
| `qc:495:F1` | doctor skip reason wording, not a defect | dismissed — not a defect | 2026-12-20 |
| `qc:495:F2` | no test for a non-github/local committed gate.mode with user local | filed #510 | 2026-12-20 |
| `qc:500:F3` | lookup-failure and multi-branch denial output | dismissed — recorded plan decision (Q2) | 2026-12-20 |
| `qc:500:F4` | empty tool_name denial prints no note | dismissed — unlikely, recorded plan decision | 2026-12-20 |
| `qc:500:F5` | review.test.sh rm-shim vs rm-guard wrapper | dismissed — container-only rm-guard artefact, as qc:428:rm-shim | 2026-12-20 |
| `qc:500:F6` | troubleshooting Fix sends a user to the same hook denial | filed #510 | 2026-12-20 |
| `issue:508` | filed 2026-12-20 by this run, Backlog, priority: low | backlog | 2026-12-20 |
| `issue:509` | filed 2026-12-20 by this run, Backlog, priority: low | backlog | 2026-12-20 |
| `issue:510` | filed 2026-12-20 by this run, Backlog, priority: low | backlog | 2026-12-20 |
| `scan:362` | every item decided | scanned | 2026-12-20 |
| `scan:392` | every item decided | scanned | 2026-12-20 |
| `scan:433` | every item decided | scanned | 2026-12-20 |
| `scan:452` | every item decided | scanned | 2026-12-20 |
| `scan:495` | every item decided | scanned | 2026-12-20 |
| `scan:500` | every item decided | scanned | 2026-12-20 |
| `issue:511` | Improve agy isolation, cleanup, and review quality (boundary wiring, DB cleanup, QC prompt, dual-review summary), Backlog, priority: medium | backlog | 2026-12-20 |
| `issue:512` | Fix agy, review.sh, and wiki.sh bug leftovers (consolidated #346, #352, #386, #411, #434), Backlog, priority: medium | backlog | 2026-12-20 |
| `issue:513` | Fix macOS portability and CI lint-guard leftovers (consolidated #398, #429, #444, #494), Backlog, priority: low | backlog | 2026-12-20 |
| `issue:514` | Fix codeo CLI error-handling, codeo open notes, and home-sync leftovers (consolidated #345, #432, #477), Backlog, priority: low | backlog | 2026-12-20 |
| `qc:342:F2` | Scratch-path symlink hand-back, fail-open world-writable scan, exec --cwd order | filed #515 | 2026-12-20 |
| `qc:342:F4` | Plan text still says 120 s in two lines | filed #515 | 2026-12-20 |
| `implement:342:deferred-minors` | Deferred minors in implement.md rounds 7 and 8 | filed #515 | 2026-12-20 |
| `qc:493:F1` | gate.test.sh:1084 uses GNU sed -i | filed #515 | 2026-12-20 |
| `qc:493:F2` | watch-follows-setting test does not show adoption of the new prReview | filed #515 | 2026-12-20 |
| `qc:493:F3` | gate.sh header on a relative XDG_CONFIG_HOME | filed #515 | 2026-12-20 |
| `qc:493:F4` | codeo, codeo.1 and README omit the relative XDG_CONFIG_HOME rule | filed #515 | 2026-12-20 |
| `qc:499:F2` | .sbx/README.md:78 says a sandbox's TREE is read from its clone | filed #515 | 2026-12-20 |
| `qc:499:F3` | list_lock_text skips a last line with no newline | filed #515 | 2026-12-20 |
| `qc:342:F1` | Finding fixed by efc57ec | dismissed — fixed by efc57ec | 2026-12-20 |
| `qc:342:F3` | The engineer's own rewording of #342's criteria | dismissed — the engineer's own rewording of #342's criteria | 2026-12-20 |
| `qc:342:F5` | Container-only rm-guard review.test.sh case | dismissed — already dismissed as qc:428:rm-shim | 2026-12-20 |
| `qc:499:F4` | Container-only rm-guard review.test.sh case | dismissed — already dismissed as qc:428:rm-shim | 2026-12-20 |
| `qc:499:F5` | Recorded for the engineer | dismissed — recorded for the engineer, not a defect | 2026-12-20 |
| `issue:515` | Close the non-blocking leftovers from #342, #493 and #499, Backlog, priority: low | backlog | 2026-12-20 |
| `scan:34` | every item decided | scanned | 2026-12-20 |
| `scan:36` | every item decided | scanned | 2026-12-20 |
| `scan:45` | every item decided | scanned | 2026-12-20 |
| `scan:51` | every item decided | scanned | 2026-12-20 |
| `scan:58` | every item decided | scanned | 2026-12-20 |
| `scan:70` | every item decided | scanned | 2026-12-20 |
| `scan:75` | every item decided | scanned | 2026-12-20 |
| `scan:99` | every item decided | scanned | 2026-12-20 |
| `scan:103` | every item decided | scanned | 2026-12-20 |
| `scan:104` | every item decided | scanned | 2026-12-20 |
| `scan:118` | every item decided | scanned | 2026-12-20 |
| `scan:138` | every item decided | scanned | 2026-12-20 |
| `scan:143` | every item decided | scanned | 2026-12-20 |
| `scan:188` | every item decided | scanned | 2026-12-20 |
| `scan:194` | every item decided | scanned | 2026-12-20 |
| `scan:195` | every item decided | scanned | 2026-12-20 |
| `scan:196` | every item decided | scanned | 2026-12-20 |
| `scan:197` | every item decided | scanned | 2026-12-20 |
| `scan:198` | every item decided | scanned | 2026-12-20 |
| `scan:199` | every item decided | scanned | 2026-12-20 |
| `scan:200` | every item decided | scanned | 2026-12-20 |
| `scan:204` | every item decided | scanned | 2026-12-20 |
| `scan:206` | every item decided | scanned | 2026-12-20 |
| `scan:207` | every item decided | scanned | 2026-12-20 |
| `scan:217` | every item decided | scanned | 2026-12-20 |
| `scan:224` | every item decided | scanned | 2026-12-20 |
| `scan:227` | every item decided | scanned | 2026-12-20 |
| `scan:239` | every item decided | scanned | 2026-12-20 |
| `scan:240` | every item decided | scanned | 2026-12-20 |
| `scan:243` | every item decided | scanned | 2026-12-20 |
| `scan:244` | every item decided | scanned | 2026-12-20 |
| `scan:249` | every item decided | scanned | 2026-12-20 |
| `scan:256` | every item decided | scanned | 2026-12-20 |
| `scan:257` | every item decided | scanned | 2026-12-20 |
| `scan:259` | every item decided | scanned | 2026-12-20 |
| `scan:262` | every item decided | scanned | 2026-12-20 |
| `scan:263` | every item decided | scanned | 2026-12-20 |
| `scan:265` | every item decided | scanned | 2026-12-20 |
| `scan:286` | every item decided | scanned | 2026-12-20 |
| `scan:289` | every item decided | scanned | 2026-12-20 |
| `scan:290` | every item decided | scanned | 2026-12-20 |
| `scan:291` | every item decided | scanned | 2026-12-20 |
| `scan:292` | every item decided | scanned | 2026-12-20 |
| `scan:293` | every item decided | scanned | 2026-12-20 |
| `scan:294` | every item decided | scanned | 2026-12-20 |
| `scan:298` | every item decided | scanned | 2026-12-20 |
| `scan:299` | every item decided | scanned | 2026-12-20 |
| `scan:301` | every item decided | scanned | 2026-12-20 |
| `scan:302` | every item decided | scanned | 2026-12-20 |
| `scan:307` | every item decided | scanned | 2026-12-20 |
| `scan:308` | every item decided | scanned | 2026-12-20 |
| `scan:309` | every item decided | scanned | 2026-12-20 |
| `scan:310` | every item decided | scanned | 2026-12-20 |
| `scan:312` | every item decided | scanned | 2026-12-20 |
| `scan:314` | every item decided | scanned | 2026-12-20 |
| `scan:322` | every item decided | scanned | 2026-12-20 |
| `scan:324` | every item decided | scanned | 2026-12-20 |
| `scan:325` | every item decided | scanned | 2026-12-20 |
| `scan:326` | every item decided | scanned | 2026-12-20 |
| `scan:334` | every item decided | scanned | 2026-12-20 |
| `scan:335` | every item decided | scanned | 2026-12-20 |
| `scan:342` | every item decided | scanned | 2026-12-20 |
| `scan:403` | every item decided | scanned | 2026-12-20 |
| `scan:455` | every item decided | scanned | 2026-12-20 |
| `scan:456` | every item decided | scanned | 2026-12-20 |
| `scan:457` | every item decided | scanned | 2026-12-20 |
| `scan:463` | every item decided | scanned | 2026-12-20 |
| `scan:467` | every item decided | scanned | 2026-12-20 |
| `scan:489` | every item decided | scanned | 2026-12-20 |
| `scan:493` | every item decided | scanned | 2026-12-20 |
| `scan:499` | every item decided | scanned | 2026-12-20 |
| `issue:516` | Release v1.5.0 from main, board Backlog | ready | 2026-12-20 |
| `unclosed:412` | #412 merged (PR #517), `fix/412-close-triage-scan-prune-plansdir` still on origin | fix named — `/codeo:close` in #412's checkout (`codeo-kbajpai-412`); the branch delete is by hand | 2026-12-20 |
| `lease:skill:triage:412` | `skill:triage` lease still held by merged #412 | fix named — `/codeo:close` in #412's checkout releases it | 2026-12-20 |
| `qc:491:F3-F4-A2` | #491 non-blocking leftovers: skills.md and release-checklist wording, projectPath null hardening, pin_installed test gap | dismissed — low-priority polish and doc/comment wording with no runtime defect today | 2026-12-20 |
| `implement:491:minors` | #491 implement minors: doctor-2 -dev version assumption, gate.md anchor, plugin-pin comment width | dismissed — low-priority polish and doc/comment wording with no runtime defect today | 2026-12-20 |
| `qc:491:F2` | review.test.sh rm-shim case fails under the container rm guard | filed #519 | 2026-12-20 |
| `issue:519` | Make the review.test.sh rm-shim case pass in a container shell, filed 2026-12-20 | ready | 2026-12-20 |
| `scan:491` | every item decided | scanned | 2026-12-20 |
| `qc:441:fail-open-gaps` | #441 tools/pins.sh lint fail-open gaps | already #521 | 2026-12-20 |
| `implement:441:phantom-group` | #441 phantom group from a bare if/for/while/until or quoted bracket | already #521 | 2026-12-20 |
| `qc:441:false-refusals-minors` | #441 false refusals and minors in tools/pins.sh | already #521 | 2026-12-20 |
| `qc:441:F5` | review.test.sh rm-shim case, noted in #441 | already #519 | 2026-12-20 |
| `qc:412:F2-F3` | #412 prune.sh unquoted plan loop and two prune: lines | already #522 | 2026-12-20 |
| `implement:412:deferred-minors` | #412 deferred minors for triage | already #522 | 2026-12-20 |
| `qc:412:F1` | review.test.sh rm-shim case, noted in #412 | already #519 | 2026-12-20 |
| `scan:412` | every item decided | scanned | 2026-12-20 |
| `scan:441` | every item decided | scanned | 2026-12-20 |
| `qc:516:F1` | #516 plan Task 3 proof text out of date after a wording fix | dismissed — finished plan record; CONTRIBUTING.md has the accurate wording and implement.md already logged the deviation | 2026-12-20 |
| `implement:516:lagging-summaries` | #516 five lagging summaries in codeo.1 and .devcontainer/README.md | filed #526 | 2026-12-20 |
| `issue:526` | Close the five lagging summaries in codeo.1 and .devcontainer/README.md, filed 2026-12-20, Backlog, priority: low | backlog | 2026-12-20 |
| `issue:521` | tools/pins.sh lint fail-open gaps left by #441, Backlog | backlog | 2026-12-20 |
| `issue:522` | prune.sh leftovers from #412, Backlog | backlog | 2026-12-20 |
| `issue:523` | Live progress feedback for codeo go and other long-running commands, Backlog | backlog | 2026-12-20 |
| `scan:516` | every item decided | scanned | 2026-12-20 |
| `implement:531:gate-exit4-row` | #531 docs/gate.md:167 exit-4 row misses a failed gate whose queue label could not be removed | dismissed — already documented in docs/gate.md's exit-4 row ("or (next and watch) a gate failed and gh could not take the label off") | 2026-12-22 |
| `implement:531:lagging-summaries` | #531 lagging summaries left out by plan Q2 option A: origin/main wording, empty gate.mode wording, git 2.31 floor | dismissed — minor wording polish; docs/configuration.md already covers invalid gate.mode values, and origin/main holds for the default base branch | 2026-12-22 |
| `qc:531:F1` | #531 plan file backtick code span renders badly | dismissed — cosmetic rendering nit in a finished archived plan file | 2026-12-22 |
| `qc:531:F2` | #531 plan file Mermaid label renders wrongly | dismissed — cosmetic Mermaid label nit in a finished archived plan file | 2026-12-22 |
| `scan:531` | every item decided | scanned | 2026-12-22 |
| `issue:554` | Filed, no branch or PR, board Status `Backlog`: skip host-only gate probes in /codeo:doctor inside a container | ready | 2026-12-22 |
| `issue:556` | Filed, no branch or PR, board Status `Backlog`: keep codeo progress output quiet on success | ready | 2026-12-22 |
| `issue:555` | Filed, no branch or PR, board Status `Backlog`: only require an unlocked macOS login keychain in codeo go and codeo done when host keychain access is needed | ready | 2026-12-22 |
| `qc:554:F7-F8` | #554 changelog fragment overstates old behaviour, and troubleshooting host-only list omits two messages | dismissed — cosmetic wording only; nothing is false or broken | 2026-12-22 |
| `qc:554:F6` | #554 test comment overstates the missing-flock case, and the default sandbox-marker path is untested | dismissed — default sandbox-marker path verified against doctor.sh:321/1034/1107/1402; test comment is cosmetic | 2026-12-22 |
| `implement:554:doctor-3-flake` | #554 doctor-3 failed once and did not reproduce | dismissed — did not reproduce in 5 reruns or full QC; likely checkout interference during review; file if it flakes in an isolated run | 2026-12-22 |
| `issue:558` | Port codeo plugin, hooks, and skills to Antigravity (agy), filed, no branch, board Status Backlog | ready | 2026-12-22 |
| `scan:554` | every item decided | scanned | 2026-12-22 |
| `qc:556:H7` | #556 failed start can end on a build log line | filed #570 | 2026-12-23 |
| `qc:556:H4` | #556 fix-what-it-printed TODO points at hidden output | filed #570 | 2026-12-23 |
| `qc:555:F4-flaky` | Timing-sensitive codeo go tests | filed #571 | 2026-12-23 |
| `qc:556:G8` | Timing-sensitive codeo go tests | filed #571 | 2026-12-23 |
| `qc:556:H5` | Timing-sensitive codeo go tests | filed #571 | 2026-12-23 |
| `qc:555:F8` | mac-check runs no codeo-command suites | filed #572 | 2026-12-23 |
| `qc:556:F5` | Standalone codeo issue and home silent during a slow build | filed #573 | 2026-12-23 |
| `qc:555:minors` | Remaining polish from #555 and #556 | dismissed — unverified non-blocking minors; revisit only if observed | 2026-12-23 |
| `implement:555:deferred-minors` | Remaining polish from #555 and #556 | dismissed — unverified non-blocking minors; revisit only if observed | 2026-12-23 |
| `qc:556:minors` | Remaining polish from #555 and #556 | dismissed — unverified non-blocking minors; revisit only if observed | 2026-12-23 |
| `implement:556:deferred-minors` | Remaining polish from #555 and #556 | dismissed — unverified non-blocking minors; revisit only if observed | 2026-12-23 |
| `issue:566` | Require the local gate before merge | ready | 2026-12-23 |
| `issue:567` | Parse agy transcripts | backlog | 2026-12-23 |
| `issue:568` | Wire single-engine host modes | ready | 2026-12-23 |
| `issue:569` | claude -p review backend | backlog | 2026-12-23 |
| `issue:570` | Filed by this triage run | ready | 2026-12-23 |
| `issue:571` | Filed by this triage run | ready | 2026-12-23 |
| `issue:572` | Filed by this triage run | ready | 2026-12-23 |
| `issue:573` | Filed by this triage run | backlog | 2026-12-23 |
| `scan:555` | every item decided | scanned | 2026-12-23 |
| `scan:556` | every item decided | scanned | 2026-12-23 |
| `qc:570:G4` | URL redaction can cross spaces | filed #576 | 2026-12-23 |
| `implement:570:redaction-pattern` | URL redaction can cross spaces | filed #576 | 2026-12-23 |
| `implement:570:run-failed-no-output` | Run failed with no output | already #571 | 2026-12-23 |
| `qc:570:G1` | Minor edge case from #570 | dismissed — unobserved minor edge cases | 2026-12-23 |
| `qc:570:G2` | Minor edge case from #570 | dismissed — unobserved minor edge cases | 2026-12-23 |
| `qc:570:G3` | Minor edge case from #570 | dismissed — unobserved minor edge cases | 2026-12-23 |
| `qc:570:G5` | Minor edge case from #570 | dismissed — unobserved minor edge cases | 2026-12-23 |
| `implement:570:deferred-minors` | Minor edge case from #570 | dismissed — unobserved minor edge cases | 2026-12-23 |
| `issue:576` | Filed by this triage run | backlog | 2026-12-23 |
| `scan:570` | every item decided | scanned | 2026-12-23 |
| `qc:566:F1` | Signal during succeeding gh pr merge posts error not merged on merged head | filed #579 | 2026-12-23 |
| `implement:566:signal-during-merge` | Signal during succeeding gh pr merge posts error not merged on merged head | filed #579 | 2026-12-23 |
| `qc:566:F2` | tools/rulesets.sh check accepts extra live keys and elements on codeo-gate | filed #579 | 2026-12-23 |
| `qc:566:F3` | Token lacking commit-status write permission only warns at pending and fails after all gates | filed #579 | 2026-12-23 |
| `qc:572:F2` | tests/gnu-free.test.sh bsd_re misses script -q -c, script --command, stat --format/--printf, and stat -f skips whole check | filed #580 | 2026-12-23 |
| `qc:572:F8` | tests/gnu-free.test.sh macos_tests hard-codes the seven codeo-command suites | filed #580 | 2026-12-23 |
| `qc:572:F9` | tests/mac-check.sh exits 1 on missing flock, blamed on PR instead of infrastructure | filed #580 | 2026-12-23 |
| `implement:566:doctor-ruleset-gate` | Optional /codeo:doctor ruleset-gate row under gate.mode local | dismissed — tools/rulesets.sh check already verifies codeo-gate directly | 2026-12-23 |
| `qc:572:F1` | go_pty_setup BSD script EOF race in t_go_quiet_prompt_is_not_held_back | already #571 | 2026-12-23 |
| `qc:566:F4` | docs/gate.md Known limit omits post-revert reuse of a success SHA | dismissed — minor doc note; exercised when turning codeo-gate on after release | 2026-12-23 |
| `implement:566:untested-runbook-commands` | Hand gh api commands in Turning codeo-gate on runbook section not run against GitHub | dismissed — one-time runbook commands exercised when turning codeo-gate on after release | 2026-12-23 |
| `qc:572:F3` | cm_sys_shared comment in codeo-command-lib.sh says every link comes from mirror | dismissed — minor comment, doc phrasing, and test-assertion polish | 2026-12-23 |
| `qc:572:F4` | CONTRIBUTING.md gives no macOS timing that includes added codeo-command suites | dismissed — minor comment, doc phrasing, and test-assertion polish | 2026-12-23 |
| `qc:572:F5` | Minor implementation points from #572 (harness skip, perl alarm child kill, redundant make_pty_run) | dismissed — minor comment, doc phrasing, and test-assertion polish | 2026-12-23 |
| `qc:572:F6` | docs/gate.md does not note that tests/mac-check.sh resets SIGINT and SIGQUIT | dismissed — minor comment, doc phrasing, and test-assertion polish | 2026-12-23 |
| `qc:572:F7` | CONTRIBUTING.md quotes macos suites call without perl wrapper | dismissed — minor comment, doc phrasing, and test-assertion polish | 2026-12-23 |
| `qc:572:F10` | tests/ci-workflow.test.sh signal case minors (exit status only, CODEO_TEST_TIMES, temp dir trap) | dismissed — minor comment, doc phrasing, and test-assertion polish | 2026-12-23 |
| `implement:572:signal-case-minors` | tests/ci-workflow.test.sh signal case minors from implement round 2 review | dismissed — minor comment, doc phrasing, and test-assertion polish | 2026-12-23 |
| `issue:578` | Show live test counts, early failure notices and the current phase in codeo gate | ready | 2026-12-23 |
| `issue:579` | Filed by this triage run (#566 gate and rulesets follow-ups) | ready | 2026-12-23 |
| `issue:580` | Filed by this triage run (#572 gnu-free and gate-mac flock follow-ups) | ready | 2026-12-23 |
| `scan:566` | every item decided | scanned | 2026-12-23 |
| `scan:572` | every item decided | scanned | 2026-12-23 |
| `issue:606` | Filed 2026-12-25: codeo(1) man page overhaul | ready | 2026-12-25 |
| `issue:607` | Filed 2026-12-25: remove wiki refresh from /codeo:close and replace /codeo:wiki with /codeo:docs | ready | 2026-12-25 |
| `issue:608` | Filed 2026-12-25: add /codeo:release skill and codeo release command | backlog | 2026-12-25 |
| `implement:606:pool-rm-container` | codeo rm --container removes a pool host worktree | filed #623 | 2026-12-25 |
| `qc:606:wiki-progress-git-config` | Test suite depends on caller git settings | filed #624 | 2026-12-25 |
| `implement:606:pool-start-drops-flags` | Pool start drops flags | filed #625 | 2026-12-25 |
| `implement:568:pool-start-engine` | Pool start drops flags | filed #625 | 2026-12-25 |
| `qc:568:F7` | Claude failure stops the agy install or update | filed #626 | 2026-12-25 |
| `implement:571:gate-term-pgrep` | Tests fail when suite runs overlap | filed #627 | 2026-12-25 |
| `implement:571:agy-boundary-overlap` | Tests fail when suite runs overlap | filed #627 | 2026-12-25 |
| `implement:606:cmd-mode-label-flake` | Tests fail when suite runs overlap | filed #627 | 2026-12-25 |
| `implement:606:list-drops-worktree-rows` | codeo list drops worktree rows | filed #628 | 2026-12-25 |
| `implement:606:rm-sandbox-hint` | codeo rm sandbox hint overstates what is kept | filed #629 | 2026-12-25 |
| `intake:new-prefer-fast-workers-load-aware-pool-and-gate.kbajpai` | Unfiled draft on pool scheduling and gate offload | already #622 | 2026-12-25 |
| `qc:594:worktree-script-provisioning` | codeo-worktree.sh not installed or refreshed | already #609 | 2026-12-25 |
| `implement:606:update-worktree-script` | codeo-worktree.sh not installed or refreshed | already #609 | 2026-12-25 |
| `qc:594:pool-pick-unreachable` | Pool pick skipping unreachable hosts | already #622 | 2026-12-25 |
| `qc:594:client-conf-capabilities` | Single-host client.conf capabilities= propagation | dismissed — engineer pick: optional single-host edge case; multi-host pools already use pool.conf caps= | 2026-12-26 |
| `qc:592:cache-owner-override` | Container runtime leftovers | filed #630 | 2026-12-25 |
| `qc:592:sidecars-after-clone-fail` | Container runtime leftovers | filed #630 | 2026-12-25 |
| `qc:592:sidecar-name-hint` | Container runtime leftovers | filed #630 | 2026-12-25 |
| `qc:568:F11` | Engine-mode leftovers | filed #631 | 2026-12-25 |
| `qc:568:F12` | Engine-mode leftovers | filed #631 | 2026-12-25 |
| `qc:568:F14` | Engine-mode leftovers | filed #631 | 2026-12-25 |
| `qc:568:F15` | Engine-mode leftovers | filed #631 | 2026-12-25 |
| `qc:568:F17` | Engine-mode leftovers | filed #631 | 2026-12-25 |
| `qc:568:F18` | Engine-mode leftovers | filed #631 | 2026-12-25 |
| `implement:568:service-other-home` | Engine-mode leftovers | filed #631 | 2026-12-25 |
| `qc:568:F16` | Wrong sentence about ANTIGRAVITY variables in the 568 changelog entry | dismissed — the entry is already released | 2026-12-25 |
| `implement:568:agy-live-unproven` | codeo go under agy never run for real | already #339 | 2026-12-25 |
| `qc:606:gate-tab-completion` | Man page, help and completion gaps | filed #632 | 2026-12-25 |
| `qc:606:man-help-polish` | Man page, help and completion gaps | filed #632 | 2026-12-25 |
| `qc:571:F3` | Minor test and code notes | dismissed — engineer picked dismiss (triage suggestion: very little effect) | 2026-12-25 |
| `qc:571:F4` | Minor test and code notes | dismissed — engineer picked dismiss (triage suggestion: very little effect) | 2026-12-25 |
| `qc:571:F5` | Minor test and code notes | dismissed — engineer picked dismiss (triage suggestion: very little effect) | 2026-12-25 |
| `qc:571:F6` | Minor test and code notes | dismissed — engineer picked dismiss (triage suggestion: very little effect) | 2026-12-25 |
| `qc:571:F7` | Minor test and code notes | dismissed — engineer picked dismiss (triage suggestion: very little effect) | 2026-12-25 |
| `qc:593:seen-keys-underscore` | Minor test and code notes | dismissed — engineer picked dismiss (triage suggestion: very little effect) | 2026-12-25 |
| `issue:623` | Filed by this triage run | ready | 2026-12-25 |
| `issue:624` | Filed by this triage run | backlog | 2026-12-25 |
| `issue:625` | Filed by this triage run | backlog | 2026-12-25 |
| `issue:626` | Filed by this triage run | backlog | 2026-12-25 |
| `issue:627` | Filed by this triage run | backlog | 2026-12-25 |
| `issue:628` | Filed by this triage run | backlog | 2026-12-25 |
| `issue:629` | Filed by this triage run | backlog | 2026-12-25 |
| `issue:630` | Filed by this triage run | backlog | 2026-12-25 |
| `issue:631` | Filed by this triage run | backlog | 2026-12-25 |
| `issue:632` | Filed by this triage run | backlog | 2026-12-25 |
| `scan:567` | every item decided | scanned | 2026-12-25 |
| `scan:568` | every item decided | scanned | 2026-12-25 |
| `scan:569` | every item decided | scanned | 2026-12-25 |
| `scan:571` | every item decided | scanned | 2026-12-25 |
| `scan:573` | every item decided | scanned | 2026-12-25 |
| `scan:576` | every item decided | scanned | 2026-12-25 |
| `scan:578` | every item decided | scanned | 2026-12-25 |
| `scan:579` | every item decided | scanned | 2026-12-25 |
| `scan:580` | every item decided | scanned | 2026-12-25 |
| `scan:591` | every item decided | scanned | 2026-12-25 |
| `scan:592` | every item decided | scanned | 2026-12-25 |
| `scan:593` | every item decided | scanned | 2026-12-25 |
| `scan:597` | every item decided | scanned | 2026-12-25 |
| `scan:598` | every item decided | scanned | 2026-12-25 |
| `scan:601` | every item decided | scanned | 2026-12-25 |
| `scan:606` | every item decided | scanned | 2026-12-25 |
| `qc:607:F12` | /codeo:docs advises /codeo:docs wiki when wiki.publish is off or only docs/man requested | filed #665 | 2026-12-26 |
| `qc:607:F13` | docs-branch.sh open leaves orphan worktree and branch on post-checkout hook failure | filed #665 | 2026-12-26 |
| `qc:607:F14` | Reverting edits after exit 22 in /codeo:docs leaves pushed branch orphaned on origin | filed #665 | 2026-12-26 |
| `qc:607:F15` | skills/docs/SKILL.md misstates commit-hook exit codes (exit 1 vs exit 2) | filed #665 | 2026-12-26 |
| `qc:607:F16` | Minor /codeo:docs wording and test-assertion leftovers | filed #665 | 2026-12-26 |
| `implement:607:github-pr-files-unused` | scripts/github.sh pr files has no production caller left | dismissed — engineer pick: harmless tested read helper; revisit only if github.sh is pruned | 2026-12-26 |
| `qc:607:F4` | tests/script-progress.test.sh (t_wiki_progress) fails when GIT_CONFIG_GLOBAL is set | already #624 | 2026-12-26 |
| `issue:665` | Filed by this triage run | backlog | 2026-12-26 |
| `scan:594` | every item decided | scanned | 2026-12-26 |
| `scan:607` | every item decided | scanned | 2026-12-26 |
| `scan:608` | every item decided | scanned | 2026-12-26 |
| `scan:609` | every item decided | scanned | 2026-12-26 |
| `scan:610` | every item decided | scanned | 2026-12-26 |
| `scan:611` | every item decided | scanned | 2026-12-26 |
| `scan:612` | every item decided | scanned | 2026-12-26 |
| `scan:613` | every item decided | scanned | 2026-12-26 |
| `scan:614` | every item decided | scanned | 2026-12-26 |
| `scan:615` | every item decided | scanned | 2026-12-26 |
| `scan:616` | every item decided | scanned | 2026-12-26 |
| `scan:617` | every item decided | scanned | 2026-12-26 |
| `scan:618` | every item decided | scanned | 2026-12-26 |
| `scan:619` | every item decided | scanned | 2026-12-26 |
| `scan:620` | every item decided | scanned | 2026-12-26 |
| `scan:622` | every item decided | scanned | 2026-12-26 |
| `scan:623` | every item decided | scanned | 2026-12-26 |
| `scan:624` | every item decided | scanned | 2026-12-26 |
| `scan:625` | every item decided | scanned | 2026-12-26 |
| `scan:626` | every item decided | scanned | 2026-12-26 |
| `scan:627` | every item decided | scanned | 2026-12-26 |
| `scan:628` | every item decided | scanned | 2026-12-26 |
| `scan:629` | every item decided | scanned | 2026-12-26 |
| `scan:630` | every item decided | scanned | 2026-12-26 |
| `scan:631` | every item decided | scanned | 2026-12-26 |
| `scan:632` | every item decided | scanned | 2026-12-26 |
| `scan:635` | every item decided | scanned | 2026-12-26 |
| `scan:642` | every item decided | scanned | 2026-12-26 |
| `issue:676` | doctor ruleset-review fails for a solo repository under the local gate | ready | 2026-12-26 |
| `qc:667:F1` | Empty serve volume left by v1.11.0 is not recovered on the pool and container fast path | dismissed — engineer took the pick: only hits a controller that ran codeo home on v1.11.0, and codeo serve install recovers it | 2026-12-26 |
| `implement:670:macos-boundary-backend` | macOS has no sandbox boundary backend | dismissed — engineer took the pick: nothing that works today breaks | 2026-12-26 |
| `scan:667` | every item decided | scanned | 2026-12-26 |
| `scan:670` | every item decided | scanned | 2026-12-26 |
| `issue:677` | gate cannot merge on a solo repository whose base branch requires a review | ready | 2026-12-26 |
| `intake:new-fix-failing-test-files.kbajpai` | Three test files fail on main | filed #680 | 2026-12-27 |
| `qc:677:failing-tests` | Three test files fail on main | filed #680 | 2026-12-27 |
| `intake:new-gate-linux-worker-fails-tests.kbajpai` | Gate fails tests on a remote Linux worker | filed #681 | 2026-12-27 |
| `qc:677:F10` | Admin merge can land over an unvalidated commit | filed #682 | 2026-12-27 |
| `qc:677:F14` | Admin merge can land over an unvalidated commit | filed #682 | 2026-12-27 |
| `qc:677:F11` | Bypass check refuses or misjudges edge cases | filed #682 | 2026-12-27 |
| `qc:677:F12` | Bypass check refuses or misjudges edge cases | filed #682 | 2026-12-27 |
| `qc:677:F13` | Bypass check refuses or misjudges edge cases | filed #682 | 2026-12-27 |
| `intake:new-controller-fallback-default.kbajpai` | codeo issue ignores the controller implicit fallback tier | filed #684 | 2026-12-27 |
| `qc:677:F15` | queued_base_check leaves its temporary directory and ref behind | dismissed — little effect, each needs a rare failure and the guards refuse | 2026-12-27 |
| `implement:677:release-status-left-wrong` | codeo/gate can stay success when release retries run out | dismissed — little effect, each needs a rare failure and the guards refuse | 2026-12-27 |
| `implement:677:untested-guards` | Two bypass guards have no test | dismissed — little effect, each needs a rare failure and the guards refuse | 2026-12-27 |
| `scan:677` | every item decided | scanned | 2026-12-27 |
| `qc:681:gate-mac-stderr` | Mac worker discards stderr | filed #705 | 2026-12-27 |
| `implement:681:gate-mac-stderr` | Mac worker discards stderr | filed #705 | 2026-12-27 |
| `implement:676:contributing-stale` | Docs out of date about rulesets and doctor | filed #706 | 2026-12-27 |
| `qc:676:F2` | Docs out of date about rulesets and doctor | filed #706 | 2026-12-27 |
| `qc:676:G1` | Docs out of date about rulesets and doctor | filed #706 | 2026-12-27 |
| `qc:676:G2` | Docs out of date about rulesets and doctor | filed #706 | 2026-12-27 |
| `qc:676:H3` | Docs out of date about rulesets and doctor | filed #706 | 2026-12-27 |
| `qc:676:H4` | Docs out of date about rulesets and doctor | filed #706 | 2026-12-27 |
| `qc:676:H5` | Docs out of date about rulesets and doctor | filed #706 | 2026-12-27 |
| `qc:676:G4` | Docs out of date about rulesets and doctor | filed #706 | 2026-12-27 |
| `qc:665:F14` | Docs out of date about rulesets and doctor | filed #706 | 2026-12-27 |
| `qc:665:F3` | codeo docs and docs-branch.sh leftovers | dismissed — minor, rare hook, push URL or killed-run cases | 2026-12-27 |
| `qc:665:F5` | codeo docs and docs-branch.sh leftovers | dismissed — minor, rare hook, push URL or killed-run cases | 2026-12-27 |
| `qc:665:F6` | codeo docs and docs-branch.sh leftovers | dismissed — minor, rare hook, push URL or killed-run cases | 2026-12-27 |
| `qc:665:F7` | codeo docs and docs-branch.sh leftovers | dismissed — minor, rare hook, push URL or killed-run cases | 2026-12-27 |
| `qc:665:F10` | codeo docs and docs-branch.sh leftovers | dismissed — minor, rare hook, push URL or killed-run cases | 2026-12-27 |
| `qc:665:F11` | codeo docs and docs-branch.sh leftovers | dismissed — minor, rare hook, push URL or killed-run cases | 2026-12-27 |
| `qc:665:F12` | codeo docs and docs-branch.sh leftovers | dismissed — minor, rare hook, push URL or killed-run cases | 2026-12-27 |
| `qc:665:F13` | codeo docs and docs-branch.sh leftovers | dismissed — minor, rare hook, push URL or killed-run cases | 2026-12-27 |
| `qc:665:F15` | codeo docs and docs-branch.sh leftovers | dismissed — minor, rare hook, push URL or killed-run cases | 2026-12-27 |
| `qc:665:F16` | codeo docs and docs-branch.sh leftovers | dismissed — minor, rare hook, push URL or killed-run cases | 2026-12-27 |
| `implement:665:review-minors` | codeo docs and docs-branch.sh leftovers | dismissed — minor, rare hook, push URL or killed-run cases | 2026-12-27 |
| `qc:676:F4` | Small doctor ruleset-review gaps | dismissed — little effect, the row still fails when it should | 2026-12-27 |
| `qc:676:G3` | Small doctor ruleset-review gaps | dismissed — little effect, the row still fails when it should | 2026-12-27 |
| `qc:676:G5` | Small doctor ruleset-review gaps | dismissed — little effect, the row still fails when it should | 2026-12-27 |
| `qc:676:H1` | Small doctor ruleset-review gaps | dismissed — little effect, the row still fails when it should | 2026-12-27 |
| `qc:676:H2` | Small doctor ruleset-review gaps | dismissed — little effect, the row still fails when it should | 2026-12-27 |
| `implement:676:code-owner-test` | Small doctor ruleset-review gaps | dismissed — little effect, the row still fails when it should | 2026-12-27 |
| `implement:676:checkout-vs-base-config` | Small doctor ruleset-review gaps | dismissed — little effect, the row still fails when it should | 2026-12-27 |
| `implement:665:flaky-go-done-serve` | A Mac test failed once | dismissed — single unreproduced flake; will file if it recurs | 2026-12-28 |
| `implement:665:failing-tests` | Three test files failed on the base | already #680 | 2026-12-27 |
| `implement:676:failing-tests` | Three test files failed on the base | already #680 | 2026-12-27 |
| `qc:676:F3` | doctor requireApproval handling | dismissed — handled on main | 2026-12-27 |
| `implement:676:non-boolean-require-approval` | doctor requireApproval handling | dismissed — handled on main | 2026-12-27 |
| `implement:676:derived-require-approval` | doctor requireApproval handling | dismissed — handled on main | 2026-12-27 |
| `implement:676:app-id` | Set gate.appId | already #689 | 2026-12-27 |
| `implement:676:signed-commits` | Require signed commits | dismissed — handled, required on main | 2026-12-27 |
| `implement:676:git-email` | Verifiable git email | dismissed — handled, noreply address in use | 2026-12-27 |
| `implement:676:host-doctor` | Run doctor on the host | dismissed — handled, engineer ran it | 2026-12-27 |
| `implement:676:one-approval` | Merge blocked by required approval | already #677 | 2026-12-27 |
| `issue:704` | Local container suites lack a git checkout | ready | 2026-12-27 |
| `scan:676` | every item decided | scanned | 2026-12-27 |
| `scan:680` | every item decided | scanned | 2026-12-27 |
| `scan:681` | every item decided | scanned | 2026-12-27 |
| `scan:682` | every item decided | scanned | 2026-12-27 |
| `scan:684` | every item decided | scanned | 2026-12-27 |
| `scan:687` | every item decided | scanned | 2026-12-27 |
| `scan:689` | every item decided | scanned | 2026-12-27 |
| `scan:699` | every item decided | scanned | 2026-12-27 |
| `issue:708` | tests/run.sh fails under the gate container runner | ready | 2026-12-28 |
| `issue:711` | Tests fail on the spark pool worker | ready | 2026-12-28 |
| `issue:705` | Mac worker discards standard error | ready | 2026-12-28 |
| `issue:706` | Out-of-date ruleset and doctor docs | backlog | 2026-12-28 |
| `issue:707` | Pool spillover and gate host visibility | backlog | 2026-12-28 |
| `qc:704:F1` | Dubious ownership when container user ID differs | filed #713 | 2026-12-28 |
| `issue:713` | Dubious ownership when container user ID differs | backlog | 2026-12-28 |
| `implement:704:real-docker-script` | Real-Docker check shares the gate image name | dismissed — engineer's pick: opt-in script, cost is a rebuild | 2026-12-28 |
| `qc:704:F3` | Small gaps in the gate checkout handling | dismissed — engineer's pick: little effect | 2026-12-28 |
| `qc:704:F4` | Small gaps in the gate checkout handling | dismissed — engineer's pick: little effect | 2026-12-28 |
| `qc:704:F5` | Small gaps in the gate checkout handling | dismissed — engineer's pick: little effect | 2026-12-28 |
| `qc:704:F6` | Small gaps in the gate checkout handling | dismissed — engineer's pick: little effect | 2026-12-28 |
| `qc:704:F7` | Small gaps in the gate checkout handling | dismissed — engineer's pick: little effect | 2026-12-28 |
| `implement:704:deferred-minors` | Small gaps in the gate checkout handling | dismissed — engineer's pick: little effect | 2026-12-28 |
| `qc:704:F2` | Changelog omits the LFS limit | dismissed — confirmed handled: limit accepted and in docs/gate.md | 2026-12-28 |
| `implement:704:lfs-limit` | Git LFS repositories stop with exit 4 | dismissed — confirmed handled: accepted in the plan | 2026-12-28 |
| `implement:704:network-tests` | Tests download helper scripts | already #708 | 2026-12-28 |
| `implement:704:meta-test` | meta.test.sh reads the caller environment | already #708 | 2026-12-28 |
| `scan:665` | every item decided | scanned | 2026-12-28 |
| `scan:704` | every item decided | scanned | 2026-12-28 |
| `qc:701:skills-gate-row-shellcheck` | Stale gate row and release checklist docs | filed #717 | 2026-12-29 |
| `qc:701:release-checklist-approvals` | Stale gate row and release checklist docs | filed #717 | 2026-12-29 |
| `qc:701:F2` | Gate no longer enforces the pinned shellcheck | filed #718 | 2026-12-29 |
| `implement:701:unpinned-shellcheck` | Gate no longer enforces the pinned shellcheck | filed #718 | 2026-12-29 |
| `issue:717` | Stale gate row and release checklist docs | backlog | 2026-12-29 |
| `issue:718` | Gate no longer enforces the pinned shellcheck | backlog | 2026-12-29 |
| `qc:701:F3` | Inexact CONTRIBUTING sentences | dismissed — engineer's pick: little effect | 2026-12-29 |
| `qc:701:F4` | Inexact CONTRIBUTING sentences | dismissed — engineer's pick: little effect | 2026-12-29 |
| `implement:701:wording-minors` | Inexact CONTRIBUTING sentences | dismissed — engineer's pick: little effect | 2026-12-29 |
| `qc:708:reviewer-notes` | Reviewer notes on test helpers | dismissed — engineer's pick: no effect | 2026-12-29 |
| `qc:701:ruleset-claims-sentence` | CONTRIBUTING ruleset-claims sentence | already #706 | 2026-12-29 |
| `implement:701:contributing-gate-row` | CONTRIBUTING gate row named shellcheck | dismissed — confirmed handled: fixed in 1baa25dc | 2026-12-29 |
| `scan:701` | every item decided | scanned | 2026-12-29 |
| `scan:708` | every item decided | scanned | 2026-12-29 |
| `qc:711:F1` | ui_spin_stop can deadlock on Bash 5.2 | filed #733 | 2026-12-30 |
| `qc:725:F2` | doctor remote lookup ignores core.sshCommand | filed #734 | 2026-12-30 |
| `qc:706:doctor-warning-rows` | docs list of doctor warning rows is incomplete | filed #735 | 2026-12-30 |
| `qc:725:F4` | doc wording left from the doctor timeout fix | already #735 | 2026-12-30 |
| `qc:725:F3` | a test exiting 124 is reported as a timeout | dismissed — engineer: dismiss | 2026-12-30 |
| `qc:725:F1` | Ctrl-C does not reach commands under setsid --wait | dismissed — intentional trade-off to detach /dev/tty against uutils timeout SIGTTIN hangs | 2026-12-30 |
| `implement:726:other-skills-progress` | live progress for other skills left as a follow-up | dismissed — engineer: dismiss | 2026-12-30 |
| `qc:729:F2` | tests/run.sh header omits ANTIGRAVITY_* | dismissed — engineer: dismiss | 2026-12-30 |
| `qc:706:F1` | small reviewer note | dismissed — engineer: dismiss all | 2026-12-30 |
| `implement:711:own-wait-lapsed-return` | small reviewer note | dismissed — engineer: dismiss all | 2026-12-30 |
| `qc:726:F5` | small reviewer note | dismissed — engineer: dismiss all | 2026-12-30 |
| `qc:726:F6` | small reviewer note | dismissed — engineer: dismiss all | 2026-12-30 |
| `qc:726:F7` | small reviewer note | dismissed — engineer: dismiss all | 2026-12-30 |
| `qc:729:F1` | small reviewer note | dismissed — engineer: dismiss all | 2026-12-30 |
| `qc:729:F3` | small reviewer note | dismissed — engineer: dismiss all | 2026-12-30 |
| `scan:705` | every item decided | scanned | 2026-12-30 |
| `scan:706` | every item decided | scanned | 2026-12-30 |
| `scan:707` | every item decided | scanned | 2026-12-30 |
| `scan:711` | every item decided | scanned | 2026-12-30 |
| `scan:713` | every item decided | scanned | 2026-12-30 |
| `scan:717` | every item decided | scanned | 2026-12-30 |
| `scan:718` | every item decided | scanned | 2026-12-30 |
| `scan:725` | every item decided | scanned | 2026-12-30 |
| `scan:726` | every item decided | scanned | 2026-12-30 |
| `scan:729` | every item decided | scanned | 2026-12-30 |
| `issue:733` | Filed 2026-12-30 from triage | ready | 2026-12-30 |
| `issue:734` | Filed 2026-12-30 from triage | ready | 2026-12-30 |
| `issue:735` | Filed 2026-12-30 from triage | ready | 2026-12-30 |
| `qc:734:git-env-local-config` | tests/git-env.test.sh control fails when repo-local .git/config sets user.name | filed #739 | 2026-12-30 |
| `qc:734:release-runner-hash-collision` | tests/release-runner.test.sh flakes on 901 substring in generated commit hashes | filed #739 | 2026-12-30 |
| `implement:735:plugin-sha-required-docs` | docs/troubleshooting.md, docs/skills.md, and doctor.sh comment still describe plugin.sha as optional | filed #740 | 2026-12-30 |
| `implement:735:doctor-row-inventory` | docs/skills.md doctor row inventory and check counts omit nine checks | filed #740 | 2026-12-30 |
| `implement:735:troubleshooting-warning-cases` | docs/troubleshooting.md and docs/skills.md omit warning cases for image, host-service, git-identity, and commit-signing | filed #740 | 2026-12-30 |
| `qc:735:F1` | docs/skills.md ruleset warning entry omits gate-mode scope on two conditions | filed #740 | 2026-12-30 |
| `qc:735:F2` | CONTRIBUTING.md SSH guard exceptions omit unsetting GIT_SSH_COMMAND alone | dismissed — minor wording note | 2026-12-30 |
| `qc:734:F1` | Empty exported GIT_SSH_COMMAND with core.sshCommand set | dismissed — matches plain git behavior | 2026-12-30 |
| `implement:734:git-ssh-and-core-sshcommand-test` | No dedicated test for GIT_SSH combined with core.sshCommand | dismissed — minor test-coverage note | 2026-12-30 |
| `issue:739` | Filed 2026-12-30 from triage (Q1-Q2) | ready | 2026-12-30 |
| `issue:740` | Filed 2026-12-30 from triage (Q3-Q6) | ready | 2026-12-30 |
| `scan:734` | every item decided | scanned | 2026-12-30 |
| `scan:735` | every item decided | scanned | 2026-12-30 |
| `issue:745` | Filed 2026-12-30, update pool workers from the controller, board Status Backlog | ready | 2026-12-30 |
| `implement:733:other-spinner-stops` | Other spinner stops still use kill then wait | filed #746 | 2026-12-31 |
| `implement:733:unguarded-read-ticks` | Unguarded read -t ticks on <(:) | filed #746 | 2026-12-31 |
| `qc:733:F6` | Comment and changelog name only Bash 5.2 | filed #746 | 2026-12-31 |
| `qc:739:sighup-ignored-test` | Gate test fails when the parent shell ignores SIGHUP | filed #747 | 2026-12-31 |
| `qc:739:doctor-3-contention` | doctor-3 test timed out under two full runs at once | dismissed — as suggested: the timeout needs no work of its own | 2026-12-31 |
| `qc:733:F2` | Without pgrep a sleep can outlive the stop by one tick | dismissed — as suggested: the plan accepts it | 2026-12-31 |
| `qc:733:F8` | A killed caller can leave a stopped spinner | dismissed — as suggested: current callers trap INT and TERM | 2026-12-31 |
| `qc:733:F5` | Spinner test exits before its own failure message | dismissed — as suggested: it cannot pass falsely | 2026-12-31 |
| `qc:733:F7` | Spinner tick test has no watchdog | dismissed — as suggested: the runner has a per-file limit | 2026-12-31 |
| `implement:733:tmpdir-refused-open-test` | Refused-open test breaks on a TMPDIR with spaces | dismissed — as suggested: unusual setup | 2026-12-31 |
| `qc:739:F1` | git-env test assumes an absolute TMPDIR | dismissed — as suggested: unusual setup | 2026-12-31 |
| `qc:739:F2` | git-env regression case has loose redirect and cd guard | dismissed — as suggested: minor | 2026-12-31 |
| `qc:739:F3` | release-runner test does not check bare 901 | dismissed — as suggested: nothing today | 2026-12-31 |
| `qc:739:F4` | 739 plan wording drifts from the code | dismissed — as suggested: finished plan | 2026-12-31 |
| `qc:740:F1` | docs/skills.md groups two doctor rows differently | dismissed — as suggested: the page qualifies it | 2026-12-31 |
| `qc:740:F2` | troubleshooting.md omits null for plugin.sha | dismissed — as suggested: null reads as absent | 2026-12-31 |
| `qc:740:F3` | Two small omissions in the doctor section of skills.md | dismissed — as suggested: minor | 2026-12-31 |
| `qc:740:F4` | Quoted refusal message omits the unknown fallback | dismissed — as suggested: minor | 2026-12-31 |
| `implement:733:release-runner-901` | release-runner test fails by chance on 901 | already #739 | 2026-12-31 |
| `implement:733:review-deviations` | Deviations from the plan made in review | dismissed — as suggested: already built | 2026-12-31 |
| `issue:746` | Filed 2026-12-31 from triage (Q1, Q2, Q6) | ready | 2026-12-31 |
| `issue:747` | Filed 2026-12-31 from triage (Q3) | ready | 2026-12-31 |
| `scan:733` | every item decided | scanned | 2026-12-31 |
| `scan:739` | every item decided | scanned | 2026-12-31 |
| `scan:740` | every item decided | scanned | 2026-12-31 |
| `qc:745:F26` | Controller reports a worker updated when an optional step failed | filed #757 | 2026-12-31 |
| `qc:745:F33` | docs/updating.md overstates the worker error output shown | filed #757 | 2026-12-31 |
| `qc:745:F29` | Worker version is not read back after an update | filed #757 | 2026-12-31 |
| `qc:745:F28` | Controller may update a different codeo on a worker | filed #757 | 2026-12-31 |
| `qc:745:F34` | --check can refresh a git index | filed #758 | 2026-12-31 |
| `qc:745:F36` | Interrupt discards EXIT trap errors | filed #758 | 2026-12-31 |
| `implement:745:no-real-worker` | Pool update not tried on a real worker or macOS Bash 3.2 | filed #759 | 2026-12-31 |
| `qc:745:F32` | Nothing is printed while a worker updates | dismissed — as suggested: progress output only | 2026-12-31 |
| `qc:745:F24` | v1.9.0 and v1.10.0 workers keep an old codeo-worktree.sh after one update | dismissed — as suggested: a second update finishes it | 2026-12-31 |
| `qc:745:F27` | --cli-only fails on workers older than v1.6.0 | dismissed — as suggested: the plan chose the refusal | 2026-12-31 |
| `implement:745:adopted-bad-pool-line` | Adopted project controller ignores a bad pool.conf line | dismissed — as suggested: only the hint is affected | 2026-12-31 |
| `qc:745:F37` | sleep without fractions breaks worker-call polling | dismissed — as suggested: not on a supported platform | 2026-12-31 |
| `implement:745:raw-url-no-hint` | Deferred minor in pool update: raw-url-no-hint | dismissed — as suggested: wording and edge cases | 2026-12-31 |
| `implement:745:unreadable-pool-conf-no-host` | Deferred minor in pool update: unreadable-pool-conf-no-host | dismissed — as suggested: wording and edge cases | 2026-12-31 |
| `implement:745:watchdog-int-trap` | Deferred minor in pool update: watchdog-int-trap | dismissed — as suggested: wording and edge cases | 2026-12-31 |
| `implement:745:sigquit-unhandled` | Deferred minor in pool update: sigquit-unhandled | dismissed — as suggested: wording and edge cases | 2026-12-31 |
| `implement:745:comma-splice` | Deferred minor in pool update: comma-splice | dismissed — as suggested: wording and edge cases | 2026-12-31 |
| `implement:745:line-number-doc` | Deferred minor in pool update: line-number-doc | dismissed — as suggested: wording and edge cases | 2026-12-31 |
| `qc:745:F35` | Wrong comment in the interrupt test | dismissed — as suggested: wording only | 2026-12-31 |
| `implement:745:test-gaps` | Missing tests in pool update | dismissed — as suggested: add when the file is next touched | 2026-12-31 |
| `implement:745:review-deviations` | Deviations from the 745 plan | dismissed — as suggested: built and graded | 2026-12-31 |
| `qc:749:curl-csrf-header` | Antigravity CSRF token on the curl command line | dismissed — as suggested: single-user container | 2026-12-31 |
| `qc:749:remote-control-equals` | agy wrapper does not match --remote-control=value | dismissed — as suggested: not reproduced, minor | 2026-12-31 |
| `qc:749:session-title-header` | session-title.sh header comment could say more | dismissed — as suggested: comment only | 2026-12-31 |
| `qc:747:F1` | SIGHUP test note F1 | dismissed — as suggested: test hygiene | 2026-12-31 |
| `qc:747:F2` | SIGHUP test note F2 | dismissed — as suggested: test hygiene | 2026-12-31 |
| `qc:747:F3` | SIGHUP test note F3 | dismissed — as suggested: test hygiene | 2026-12-31 |
| `qc:750:gate-mac-flake` | gate-mac.test.sh flaked once on timing | dismissed — as suggested: file if it happens again | 2026-12-31 |
| `issue:757` | Filed 2026-12-31 from triage | ready | 2026-12-31 |
| `issue:758` | Filed 2026-12-31 from triage | ready | 2026-12-31 |
| `issue:759` | Filed 2026-12-31 from triage | ready | 2026-12-31 |
| `scan:745` | every item decided | scanned | 2026-12-31 |
| `scan:746` | every item decided | scanned | 2026-12-31 |
| `scan:747` | every item decided | scanned | 2026-12-31 |
| `scan:749` | every item decided | scanned | 2026-12-31 |
| `scan:750` | every item decided | scanned | 2026-12-31 |
| `issue:760` | fix(ui): subshells inherit spinner PID and SIGKILL the parent's spinner | ready | 2027-01-02 |
| `issue:761` | fix(go): home_pick misses legacy owner-slug home containers and go fallback reports host: local | ready | 2027-01-02 |
| `issue:763` | fix(install): single-engine agy install leaks an orphaned spinner after install.sh exits | ready | 2027-01-02 |
| `issue:765` | feat(doctor): add host readiness checks (plugin install, host tools, local signing, CLI freshness) and codeo doctor CLI command | ready | 2027-01-02 |
| `issue:766` | feat(meta): improve host/agy diagnostics (auth, uptime, CLI, signing, banner, sandbox) and add codeo meta CLI command | ready | 2027-01-02 |
| `issue:768` | fix(update): codeo update stops silently when gh cannot answer, and the #757 leftovers | ready | 2027-01-02 |
| `issue:770` | fix(agy): make init overlay engine-aware and update issue-start.md for agy and Claude-only --sandbox | ready | 2027-01-02 |
| `implement:758:cleanup-failure-ends-exit-trap` | A failing removal ends codeo update's EXIT trap early | filed #772 | 2027-01-02 |
| `qc:758:F2-F7-leftovers` | #758 non-blocking QC leftovers F2 and F4 to F7 | dismissed — engineer's pick in the conversation | 2027-01-02 |
| `implement:758:spike-F29-container-failure` | Test fails because of the host, the caller's environment or load | filed #786 | 2027-01-02 |
| `qc:759:F12-F24-leftovers` | #759 non-blocking leftovers in tests/update-live.sh | filed #773 | 2027-01-02 |
| `issue:772` | Filed 2027-01-02 from triage | ready | 2027-01-02 |
| `issue:773` | Filed 2027-01-02 from triage | ready | 2027-01-02 |
| `scan:759` | every item decided | scanned | 2027-01-02 |
| `implement:757:behind-hint-ignores-path` | A pool worker's codeo reached through path= is handled inconsistently | filed #785 | 2027-01-02 |
| `implement:757:pool-scripts-no-install-dirs` | A pool worker's codeo reached through path= is handled inconsistently | filed #785 | 2027-01-02 |
| `implement:757:drift-check-path-only-codeo` | A pool worker's codeo reached through path= is handled inconsistently | filed #785 | 2027-01-02 |
| `implement:757:agy-spike-f29-flake` | Test fails because of the host, the caller's environment or load | filed #786 | 2027-01-02 |
| `implement:763:quiet-prompt-flake` | Test fails because of the host, the caller's environment or load | filed #786 | 2027-01-02 |
| `qc:768:pool-scheduling-agy-only` | Test fails because of the host, the caller's environment or load | filed #786 | 2027-01-02 |
| `qc:768:test-times-env-leak` | Test fails because of the host, the caller's environment or load | filed #786 | 2027-01-02 |
| `qc:769:update3-missed-signal-flake` | Test fails because of the host, the caller's environment or load | filed #786 | 2027-01-02 |
| `qc:772:wsl-600s-timeouts` | Test fails because of the host, the caller's environment or load | filed #786 | 2027-01-02 |
| `qc:765:tools-token-scan` | codeo doctor and meta can report the wrong thing | filed #787 | 2027-01-02 |
| `qc:765:codeo-cli-version-parse` | codeo doctor and meta can report the wrong thing | filed #787 | 2027-01-02 |
| `qc:765:relative-codeo-root` | codeo doctor and meta can report the wrong thing | filed #787 | 2027-01-02 |
| `qc:766:antigravity-detection-narrow` | codeo doctor and meta can report the wrong thing | filed #787 | 2027-01-02 |
| `qc:766:sed-and-host-mode-fallbacks` | codeo doctor and meta can report the wrong thing | filed #787 | 2027-01-02 |
| `qc:760:F1` | Release watcher has no subshell-owner guard | filed #788 | 2027-01-02 |
| `qc:773:F6` | #773 leftovers in the live pool update script | dismissed — engineer's pick in the conversation | 2027-01-02 |
| `implement:773:no-live-pool-run` | #773 leftovers in the live pool update script | dismissed — engineer's pick in the conversation | 2027-01-02 |
| `implement:770:agy-sandbox-support` | Docker Sandboxes have no agy support | dismissed — engineer's pick in the conversation | 2027-01-02 |
| `implement:757:quiet-check-tests` | Minor test, comment and doc polish | dismissed — engineer's pick in the conversation | 2027-01-02 |
| `qc:760:F2-F4-test-polish` | Minor test, comment and doc polish | dismissed — engineer's pick in the conversation | 2027-01-02 |
| `qc:761:home-pick-comment` | Minor test, comment and doc polish | dismissed — engineer's pick in the conversation | 2027-01-02 |
| `qc:763:minor-notes` | Minor test, comment and doc polish | dismissed — engineer's pick in the conversation | 2027-01-02 |
| `qc:765:doc-test-polish` | Minor test, comment and doc polish | dismissed — engineer's pick in the conversation | 2027-01-02 |
| `qc:766:synopsis-test-polish` | Minor test, comment and doc polish | dismissed — engineer's pick in the conversation | 2027-01-02 |
| `qc:768:F1-F4` | Minor test, comment and doc polish | dismissed — engineer's pick in the conversation | 2027-01-02 |
| `qc:772:F1-F4` | Minor test, comment and doc polish | dismissed — engineer's pick in the conversation | 2027-01-02 |
| `implement:772:other-exit-traps` | Minor test, comment and doc polish | dismissed — engineer's pick in the conversation | 2027-01-02 |
| `qc:773:F7-F10` | Minor test, comment and doc polish | dismissed — engineer's pick in the conversation | 2027-01-02 |
| `implement:773:759-plan-wording` | Minor test, comment and doc polish | dismissed — engineer's pick in the conversation | 2027-01-02 |
| `scan:757` | every item decided | scanned | 2027-01-02 |
| `scan:758` | every item decided | scanned | 2027-01-02 |
| `scan:760` | every item decided | scanned | 2027-01-02 |
| `scan:761` | every item decided | scanned | 2027-01-02 |
| `scan:763` | every item decided | scanned | 2027-01-02 |
| `scan:765` | every item decided | scanned | 2027-01-02 |
| `scan:766` | every item decided | scanned | 2027-01-02 |
| `scan:768` | every item decided | scanned | 2027-01-02 |
| `scan:769` | every item decided | scanned | 2027-01-02 |
| `scan:770` | every item decided | scanned | 2027-01-02 |
| `scan:772` | every item decided | scanned | 2027-01-02 |
| `scan:773` | every item decided | scanned | 2027-01-02 |
