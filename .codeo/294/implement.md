# Issue #294 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/294 |
| Branch | `feat/294-run-live-checks-post-merge` |
| Updated | 2026-12-09 |

## Where this stands

Round 1. Plan `docs/plans/2026-12-09-live-checks-post-merge-294.md` is committed (`037a15c`); the branch already contained `origin/main` and `overlap.sh` printed nothing. **Tasks 1, 2, 3, 4, 6 and 8 are done and Task 5 was skipped** (below; Task 2's proof is not met: 2 FAIL, both stale script checks). Tasks 2-6 were marked `Runs on: the engineer's host`, so they cannot run in this container; they wait on Q1. Tasks 7-10 depend on their output and on Q2. No code is written: the plan changes none, and the build (`true`) is the configured suite's `build`.

## Questions

### Q1 — Run Tasks 2-6 on your hosts and paste each output here

**Why it matters:** Tasks 2-6 and everything after them (the doc edits in Task 8, the comments in Task 7, any defect in Task 10) depend on real output from your machines, which this session cannot produce. Each command is from the plan, with your values in the angle brackets:
- Task 2 (Linux): `bash tests/serve-live.sh --issue <issue A> --branch <branch A>`, then `/codeo:init #<spare issue>` in the home container, then a VS Code attach, then `codeo rm <issue A>` and `codeo rm <spare issue>`.
- Task 3 (Mac): `bash tests/serve-live.sh`, and the keychain note from `codeo go`.
- Task 4 (WSL2, in the distribution): `bash tests/serve-live.sh`.
- Task 5 (optional, from Linux): `bash tests/serve-live.sh --pool mac=<user>@<address> --pool wsl=<user>@<address>[:<port>] --issue <issue A> --branch <branch A> --issue2 <issue B> --branch2 <branch B>`.
- Task 6 (from this branch's checkout, not `main`): `codeo home --rebuild`, `docker image inspect codeo-dev:codeo-home`, `/codeo:doctor`, then one comment line added to `.devcontainer/Dockerfile` and `/codeo:doctor` again, then `git checkout .devcontainer/Dockerfile`.
**Options:** paste the output of each task you have run, saying which you skipped (a skipped host keeps its "not verified" line) · run them later and re-invoke `/codeo:implement` · none can be run now.

**Answer:**
Answered by the runs: Tasks 2, 3, 4 and 6 were run on a Linux host, a Mac, a WSL2 distribution and the Linux host's home container; Task 5 was not run (see Task 5). Scratch issues #332 and #333 were created by the engineer for the runs.

### Q2 — May I post to #294 now?

**Why it matters:** Task 9 (the footprint decision, with its evidence) does not depend on any host run, and Task 7 posts the output of Tasks 1-6 and ticks the issue body's boxes. Both publish to the issue.
**Options:** post Task 9 now and Task 7 once Q1's output is in · post both only after Q1 is answered · do not post; keep it all in this dossier.

**Answer:**
Yes, go ahead (the engineer, 2026-12-09): post the result comments and the footprint decision to #294 and tick its boxes.

### Q3 — File the defects found, as five issues?

**Why it matters:** the issue's Out of Scope says each defect is its own issue, and acceptance criterion 1 wants "a link to the defect issue it produced". Filing creates issues on `kbajpai/codeo`, so it is outward-facing. Proposed grouping (each filed with `/codeo:issue`, with the verbatim output from the Notes below):
1. `tests/serve-live.sh` and `.devcontainer/README.md:404` expect the pre-pool output: the ping check wants a bare `serve: ok` (the answer is `<host>: serve: ok`), the second-start check wants `serve: failed:` (the answer is `home-launch: refused: #<N> is already on <host> (…)`).
2. `tests/serve-live.sh` prints `ok preconditions` with no valid `gh` login and with no `sshd`, then fails five to six checks that follow from it.
3. The tracking comment is not updated after a resumed `/codeo:init #333` (three `could not update tracking comment` lines; the Linux rows are missing), although the container login can write the comment.
4. `codeo home` on WSL2 builds from the local checkout while on a feature branch, against `docs/quickstart.md` and `choose_context`.
5. `tests/home-launch.test.sh` fails in the full suite in the dev container on an unmodified tree (`2 sleep process(es) left behind`), and `home-guard.test.sh` failed once.
**Options:** file all five · file only 1-3 · file none and keep them in this dossier.

**Answer:**
Yes, go ahead (the engineer, 2026-12-09): file all five. They were filed as #334-#338 with the `bug` label and a priority, through the REST call the `/codeo:issue` skill documents and without its interview (the grouping and wording were approved in this question), and each is in the board's Backlog.

## Notes

### Task 1 — rulesets and doctor, re-checked (2026-12-09, in this container)

`bash tools/rulesets.sh check` → no output, exit 0.

`bash scripts/doctor.sh` → exit 0; the ruleset rows and `plugin-allow`:

```
ok plugin-allow: kbajpai/codeo@v1.1.0
ok ruleset: main requires: tests qc-verdict from GitHub Actions
ok ruleset-base: main has pull_request, non_fast_forward and deletion
ok ruleset-review: main requires 1 approving review(s), code-owner review on
ok ruleset-bypass: no actor bypasses main always or exempt
ok ruleset-branches: chore/**, docs/**, feat/** and fix/** block deletion and force-push
ok ruleset-tags: v* tags restrict creation, update and deletion
ok ruleset-claims: no active branch ruleset blocks codeo-claim/** or codeo-live/**
```

Proof of done: `check` exit 0, and seven `ok ruleset*` rows (`ruleset`, `-base`, `-review`, `-bypass`, `-branches`, `-tags`, `-claims`). This is the #194 Task 15 / #201 Task 9 checkbox; it matches what #310 recorded on 2026-12-08, with no drift since #293 and #319.

### Task 5 — pool rotation over SSH: not run (2026-12-09)

Skipped on the engineer's say-so in this session (optional in the plan). Reasons recorded: it needs the Mac and WSL2 reachable over SSH from the Linux host, and the Mac's throwaway container was refused (`Permission denied (publickey)`) by the pool's `linux` host in the Task 3 run. The docs keep "not verified" for a pool rotation that ends on the Mac or on WSL2.

### Task 6 — image drift and the BuildKit remote export, recorded (2026-12-09)

On the Linux host, in the clone on `feat/294-run-live-checks-post-merge`, outside the home container:

```
$ CODEO_REPO_URL=https://github.com/kbajpai/codeo.git codeo home --rebuild
codeo-container: building codeo-dev:codeo-kbajpai-home from https://github.com/kbajpai/codeo.git#main:.devcontainer (the remote: CODEO_REPO_URL is set)
 => exporting to client directory
 => => copying files 581.43kB
 ...
codeo-container: built from 7e94a82b6d38, Dockerfile 322bee073341
$ docker image inspect codeo-dev:codeo-kbajpai-home --format "{{json .Config.Labels}}"
{"codeo.dockerfile.sha256":"322bee07334190f31a141e7cfed6f3430d1f82bd317e68f63bad0f4c36b1641c","codeo.ref":"7e94a82b6d38c81766338967be84df17273f55de",...}
```

BuildKit's `-o type=local` export of a remote context works; no `note: could not fetch` line. In the new home container (`/workspaces/codeo-home`):

```
$ bash .devcontainer/scripts/image-check.sh
match: the Dockerfile matches the image's (322bee073341, built from 7e94a82b6d38c81766338967be84df17273f55de)
$ bash scripts/doctor.sh 2>&1 | grep -i image
ok image: the Dockerfile matches the image's (322bee073341, built from 7e94a82b6d38c81766338967be84df17273f55de)
$ echo "# drift check" >> .devcontainer/Dockerfile
$ bash .devcontainer/scripts/image-check.sh
mismatch: the image was built from a different Dockerfile than this clone's (image 322bee073341, built from 7e94a82b…; clone f594754e0369): rebuild it with codeo home --rebuild
$ bash scripts/doctor.sh 2>&1 | grep -i image
fail image: the image was built from a different Dockerfile than this clone's (image 322bee073341, …; clone f594754e0369): rebuild it with codeo home --rebuild
$ git checkout .devcontainer/Dockerfile; git status --short     (prints nothing)
```

Deviations from the plan's text: the image is `codeo-dev:codeo-kbajpai-home` (the plan says `codeo-dev:codeo-home`); the checks ran through `image-check.sh` and `scripts/doctor.sh`, the script behind `/codeo:doctor`, because Claude was not signed in in the home container; the doctor rows read `ok image: …` / `fail image: …` with `match:` / `mismatch:` text. Proof of done met: the `codeo.dockerfile.sha256` label is 64 hex characters.

### Task 8 — docs, done (2026-12-09)

Edited, committed separately from this dossier: `.devcontainer/README.md` (the keychain sentence, the macOS and WSL2 paragraphs), `docs/setting-up.md`, `docs/quickstart.md`. `.devcontainer/README.md` keeps the literal `not verified` for what no run covered, so `tests/host-launch.test.sh:541` is unchanged. `CHANGELOG.md:79` is released history and untouched.

Proof: `bash tests/host-launch.test.sh` exits 0. `bash tests/run.sh` exits **1** in this container, and does so on the unmodified tree too (stashed edits): `home-launch.test.sh` fails `t_a_hung_docker_host_is_abandoned_and_the_next_host_starts: 2 sleep process(es) left behind` in the full suite and passes alone (three runs), and `home-guard.test.sh` failed once on the unmodified tree. The container shows seven `sleep infinity` processes from other containers, which the test may be counting; not confirmed. The plan's proof for Task 8 is therefore met for the test that pins the edited wording and not for the whole suite.

Further defect candidates for Task 10:
- `codeo home` on WSL2 built from `the local checkout` while the clone was on `feat/294-run-live-checks-post-merge`; `docs/quickstart.md` and `choose_context` (`.devcontainer/codeo-container.sh:402-432`) say a checkout off the base branch builds from the remote. Unexplained.
- `tests/home-launch.test.sh` fails in the full suite in this container on an unmodified tree (above).

### Task 4 — WSL2, recorded (2026-12-09)

Host `Desktop`: WSL2 (`6.6.87.2-microsoft-standard-WSL2+`), Ubuntu 24.04.5, Docker Engine Community 29.10.1 installed inside the distribution (no Docker Desktop), `codeo` v1.1.0 at `~/.local/bin/codeo`. The clone is under `/mnt/d/Downloads/codeo-294` (a Windows drive). `codeo update` printed `this host command is v1.1.0, the installed plugin is v1.0.11 and plugin.ref is v1.1.0`.

Setup the run needed, none of it named by the script's `ok preconditions`: the home image (`codeo home`, below) and `sshd` (`sudo apt-get install -y openssh-server`, `sudo systemctl enable --now ssh`; the first run failed `serve install` with `the host key /etc/ssh/ssh_host_ed25519_key.pub is not readable; is sshd installed and has it run once?` and then 5 more FAILs that followed from it).

`bash tests/serve-live.sh` after that:

```
platform: wsl2
summary: 15 ok, 1 FAIL, 1 skip
FAIL ping answers serve: ok: exit 0, output: local: serve: ok (is sshd running and reachable from containers?)
skip real start: CODEO_LIVE_ISSUE and CODEO_LIVE_BRANCH are not both set
```

Install, check, the refusals (bad number, bad branch, unknown branch through the service), no docker command or socket in the home container, the key refusing a shell, a keyless caller refused, uninstall and the check failing afterwards were all `ok`: a container on WSL2 reaches `sshd` on the host through `host.docker.internal`. Proof of done ("0 FAIL") **not met**: the one FAIL is the stale ping check. No `--pool` and no real start were run on WSL2.

`codeo home` on this machine (first build there): `codeo-container: building codeo-dev:codeo-kbajpai-home from /mnt/d/Downloads/codeo-294/.devcontainer (the local checkout)`, `built from 5e638ca2176e, Dockerfile 322bee073341`; the home container started with `plugins: installed codeo v1.1.0` and the TODOs `gh auth login -s project` and `claude auth login`. The clone was on `feat/294-run-live-checks-post-merge`, and my reading of `choose_context` (`.devcontainer/codeo-container.sh:402-432`) is that a checkout off the base branch builds from the remote, so the `-o type=local` export would have run; the output says it built from the local checkout. Unexplained; the BuildKit export for #271 is therefore **not** exercised by this build.

Additional defect candidate for Task 10: `ok preconditions` does not check that `sshd` is installed (6 FAILs followed).

### Task 3 — macOS, recorded in part (2026-12-09)

Host `studio` (macOS, arm64, Docker Desktop). The first run (`gh` token invalid, `HTTP 401`) failed `serve install`, `check` and `uninstall` with `cannot tell who you are` and is discarded. After `gh auth login --insecure-storage` on the Mac, `bash tests/serve-live.sh`:

```
platform: macos
summary: 15 ok, 1 FAIL, 1 skip
FAIL ping answers serve: ok: exit 0, output: home-launch: linux: kbajpai@linux.lan: Permission denied (publickey).
linux: did not answer
local: serve: ok (is sshd running and reachable from containers?)
skip real start: CODEO_LIVE_ISSUE and CODEO_LIVE_BRANCH are not both set
```

Install, check, the bad number, bad branch and unknown branch refusals, no docker command and no docker socket in the home container, the key refusing a shell, a keyless caller refused, uninstall and the check failing afterwards were all `ok`. The proof of done ("0 FAIL") is **not met**: the one FAIL is the stale ping check from Task 2 (the answer is `<host>: serve: ok` since #268), plus the pool's `linux` host refusing the throwaway container's key (not explained: the Linux host's own run reached `studio` fine; relevant to Task 5). 
Keychain check (`.devcontainer/README.md:345`), on the same Mac in a session where the login keychain is locked (no GUI session; `security` answers `User interaction is not allowed.`):

```
$ security show-keychain-info ~/Library/Keychains/login.keychain-db; echo "exit=$?"
security: SecKeychainCopySettings /Users/kbajpai/Library/Keychains/login.keychain-db: User interaction is not allowed.
exit=36
$ pwd
/Users/kbajpai/Downloads/codeo-333
$ CODEO_HOME_CLONE=$PWD codeo go 999999
codeo: the login keychain is locked, and claude and docker read it; unlock it, then run this again: security -v unlock-keychain ~/Library/Keychains/login.keychain-db
```

Verified: with a locked keychain `codeo go` stops at once with the unlock command. Not verified: the unlocked case (that the check does not stop an unlocked keychain), because `codeo go` goes on to its `home` step, which may build or start the home container; the engineer did not run it. `codeo done` was not run.

### Task 2 — Linux, recorded (2026-12-09)

Host: a real Linux machine (`platform: linux` from `serve check`), over SSH; home container `codeo-home`; gh signed in with a token (first the keyring, then `--insecure-storage`). Pool before the runs: `studio kbajpai@studio.lan:22`; during the final run: `local` only; restored afterwards (`codeo serve hosts` lists `local` and `studio`).

`bash tests/serve-live.sh --issue 332 --branch chore/332-scratch-294-live-check-close`, run twice with the same result:

```
summary: 19 ok, 2 FAIL, 0 skip
FAIL ping answers serve: ok: exit 0, output: local: serve: ok (is sshd running and reachable from containers?)
FAIL second start fails with serve: failed:: exit 1, output: home-launch: refused: #332 is already on local (codeo-kbajpai-332 running)
```

Everything else was `ok`: install and check, the real start of #332 on `local` (`docker ps` running, `status` says running and lock taken), no rebuild on a second start, no docker command and no docker socket in the home container, the forced-command key refuses a shell, a keyless caller is refused, uninstall, and `serve check` failing afterwards. The proof of done ("0 FAIL") is **not met**; both FAILs are stale expectations in the script, not wrong behaviour (see Task 10 candidates).

Real `/codeo:init`: `/codeo:init #332` and `#333` ran fresh through the pool and landed on `studio` (the Mac). `/codeo:init #333` was then re-run in the Linux home container: it resumed (`9846896`, `resumed: by kbajpai after a lost container`), started `codeo-kbajpai-333` on `local` with `lock: took the lock for #333 on chore/333-scratch-294-live-check-b`, board In progress.

VS Code attach (Linux host over Remote-SSH, then *Dev Containers: Attach to Running Container…*, `codeo-kbajpai-333`): attached, shell `dev@codeo-kbajpai-333:/workspaces/codeo-333$`. The window opened on `/home/kbajpai`, and `/workspaces/codeo-333` was reached by navigating to it; the README's step says to open that folder (`.devcontainer/README.md:412`).

Defect candidates for Task 10 (none filed yet):
1. `tests/serve-live.sh:363`: the no-pool ping check wants a bare `serve: ok`, but since #268 the answer is `local: serve: ok`.
2. `tests/serve-live.sh`: the second-start check expects `serve: failed:`; the real, correct refusal is `home-launch: refused: #<N> is already on <host> (<container> <state>)` (`.devcontainer/README.md:475`).
3. `.devcontainer/README.md:404` still says an existing container gives `serve: failed: <reason>`, which contradicts line 475.
4. `ok preconditions` printed with no usable `gh` login; `serve install`, `check` and `uninstall` then failed with `cannot tell who you are`.
5. Tracking-comment update failed after the resume: three `could not update tracking comment 7564788841 on #333` lines; the Linux image, container and volume rows are missing from the comment. A manual `PATCH` of that comment from inside the container succeeded, so the token can write it.

### Task 2 — first attempt on Linux, discarded (2026-12-09)

Run as `bash tests/serve-live.sh --issue 332 --branch chore/332-scratch-294-live-check-close` on a real Linux host: `summary: 12 ok, 5 FAIL, 0 skip`. Not a valid result, and the engineer restarted the live runs. What it showed:
- `serve install`, `serve check` and `serve uninstall` failed with `serve: cannot tell who you are: sign in with gh auth login` (`gh` was not signed in there), although `ok preconditions` printed.
- The start was refused with `#332 is already on studio (codeo-kbajpai-332 running)`: `/codeo:init #332` had started the container on the Mac through the pool.
- `ping answers serve: ok` failed with exit 0 and the output `local: serve: ok` and `studio: serve: ok`: the host's pool was already configured, and the no-pool branch (`tests/serve-live.sh:363`) accepts only a line starting `serve: ok`. Defect candidate for Task 10.
- Defect candidate for Task 10: `ok preconditions` passes with no `gh` login.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-09-live-checks-post-merge-294.md` (`037a15c`) |
| Build | the shell suite's `build` is `true`: exit 0 |
| Deployed revision | none: no shared environment is configured |

**What was done.** No product code changed, as the plan says. The live checks were run on real hosts and recorded under `## Notes`: Task 1 (rulesets and doctor) here; Task 2 on a Linux host; Task 3 on a Mac; Task 4 in WSL2; Task 6 on the Linux host and in its home container. Task 5 (pool rotation over SSH) was not run. Task 7: five comments on #294 and four boxes ticked (the rulesets, #267, #271 and the two doc and footprint criteria); the #268 box and the first acceptance criterion stay unticked because no `--pool` rotation check ran. Task 9: the footprint decision (accepted as is) is posted. Task 10: five defects filed, #334-#338, all in the Backlog.

**Documentation changed** (`039fd5f`): `.devcontainer/README.md` (the keychain sentence and the macOS and WSL2 paragraphs), `docs/setting-up.md`, `docs/quickstart.md`. `tests/host-launch.test.sh` is unchanged: the README still holds the literal `not verified`.

**Deviations from the plan, and why.**
- No task's "0 FAIL" proof held for `tests/serve-live.sh`: Linux 19 ok / 2 FAIL, Mac 15 ok / 1 FAIL, WSL2 15 ok / 1 FAIL. The FAILs are stale expectations in the script, filed as #334 (and the `sshd` and `gh` preconditions as #335). Observed behaviour was correct.
- Setup the plan did not foresee: `/codeo:init` of the scratch issues started their containers (through the pool, on the Mac) and had to be removed with `codeo rm` before the real start; the pool had to be emptied of `studio` and the service reinstalled for a clean Linux run; `gh` needed a fresh token on the Mac and the Linux host; WSL2 needed `sshd` installed and `codeo home` built. The scratch issues #332 and #333 were created by the engineer for the runs; the engineer closes them and deletes their branches.
- Task 6 ran through `image-check.sh` and `scripts/doctor.sh` (Claude was not signed in in the home container), and the image is `codeo-dev:codeo-kbajpai-home`. The Mac's keychain check ran for the locked case only; `codeo done` and the unlocked `codeo go` were not run.
- Task 8's proof `bash tests/run.sh` exits 1, with `home-launch.test.sh` (and once `home-guard.test.sh`) failing on the unmodified tree as well (#338); `bash tests/host-launch.test.sh` exits 0.
- A WSL2 note: the Claude Code plugin there is v1.0.11 against a v1.1.0 host command and `plugin.ref`; not investigated.

**Left to the engineer.** Close #332 and #333 and delete `chore/332-scratch-294-live-check-close` and `chore/333-scratch-294-live-check-b`; `gh auth logout` on the hosts whose token was stored in plain text; the pool rotation check if it matters (`bash tests/serve-live.sh --pool … --issue … --branch … --issue2 … --branch2 …`).

### Round 2 — 2026-12-09
(send-back from qc.md round 1)

Findings checked against the code and the issue before acting; each held.

- **F1 (blocking), F5, F4:** `.devcontainer/README.md` fixed in `.devcontainer/README.md:345` and `:385`: the keychain paragraph no longer says `codeo home` is the one command run on a Mac, and `codeo go`'s stop is stated for a locked keychain in a session with no GUI, without "runs nothing else"; the macOS bullet now names the unverified rotation check of `tests/serve-live.sh` and a start requested from a home container on the Mac itself. `bash tests/host-launch.test.sh` and `bash tests/readme.test.sh` pass; the literal `not verified` is still in the README (5 places).
- **F2 and F3 (blocking), by Q2 of `qc.md`:** one follow-up issue, #339, filed (label `bug`, priority medium, board Backlog) for the pool rotation check on a Mac and in WSL2 and for the Mac's `home-launch: linux: kbajpai@linux.lan: Permission denied (publickey).`, which #334 does not cover. A comment on #294 records the descoping, and the #268 box and the first acceptance criterion are ticked on the issue body, each with a "partly … see #339" note. Both writes to #294 follow the engineer's "go with your picks" on Q2, whose chosen option named exactly these steps.
- **F7 (non-blocking):** round 1's outcome says four boxes ticked; the issue showed five (three Key Requirements, two acceptance criteria) before this round. The earlier round stays as written; this line is the correction. After this round the issue body has every box ticked.
- **F6, F8, F9:** no change needed (disclosed deviations; #338, #337 are filed).

Documentation: `.devcontainer/README.md`. Build: the `shell` suite's `build` is `true`, exit 0. `bash tests/run.sh` was not run (QC's). No deployment: no shared environment is configured. `sync-main.sh`: the branch already contains `origin/main`; `overlap.sh 294`: nothing.

## Log

- 2026-12-09 — Task 1 done; Q1-Q2 raised · cost: codeo 1.1.0 · 1m · sonnet-5-5 13k in + 350k cached / 1k out
- 2026-12-09 — implemented: Tasks 1-4, 6-10 done, Task 5 skipped; filed #334-#338 · cost: codeo 1.1.0 · 171m · sonnet-5-5 119k in + 16.4M cached / 78k out
- 2026-12-09 — round 2 (send-back from qc.md round 1): README fixed, #339 filed, #294 updated · cost: codeo 1.1.0 · 1m · sonnet-5-5 21k in + 2M cached / 6k out
