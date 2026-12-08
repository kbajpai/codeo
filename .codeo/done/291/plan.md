# Issue #291 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/291 |
| Branch | `fix/291-fix-open-findings-host-launch` |
| Updated | 2026-12-08 |

## Where this stands

Planned and approved. Exploration was done: every finding the issue lists was re-checked against the tree at `e842499`. Most are still present. F41 (WSL message), F23 (ssh 255 text), F26 (owner derivation), F29 (indented `remove`) and the README half of F16 are already fixed, and the plan will not touch them. Seven decisions are the engineer's (Q1-Q7 below). Nothing is drafted until they are answered.

## Questions

### Q1 — One plan and one pull request, or split into a #267 half and a #268 half?

**Why it matters:** the issue allows a split. Both halves edit `codeo-serve.sh`, `codeo-pool.sh`, `codeo` and `home-launch.sh`, plus their templates, manifest stamps and the man-page embed, so two parallel branches would conflict on the stamps. One plan keeps each task's proof independent, but it is about 14 tasks.

**Options:**
- *One plan, one branch, tasks ordered service first, then pool, docs last* (my recommendation: a single restamp sequence, one review, the tasks stay small and individually proved).
- *Two plans in this issue, delivered one after the other on the same branch:* same as above with a hand-off between them; only worth it if you want to merge the #267 half alone.
- *Split into two issues:* the second waits for the first to merge, because of the stamps.

**Answer:**
One plan, one branch, tasks ordered service first, then pool, docs last (engineer, 2026-12-08: "Go with your picks").
### Q2 — How do two same-codename installs with different `CODEO_HOME` keep separate keys? (#267 F25)

**Why it matters:** this is acceptance criterion 3 and decides whether any volume is renamed. Today the volume is `codeo-serve-<owner>` for every install of a codename, so the second `install` overwrites the first's private key while its `authorized_keys` line still points at the old public key. `codeo home` mounts that same volume, so whatever name `install` picks, `codeo-container.sh` must compute the same one.

**Options:**
- *A. Suffix the volume name with a short hash of the serve home, only when it is not the default `~/codeo`* (my recommendation): the common single-checkout install keeps its volume and key, no migration, and a second `CODEO_HOME` gets its own volume and key. `codeo-container.sh home` derives the same suffix from `CODEO_HOME`, and `check` names the volume it expects. Cost: a non-default `CODEO_HOME` install made before this change would need `uninstall` then `install`; the README says so.
- *B. Refuse the second install* when the volume's key does not match this install's `authorized_keys` line, and make `check` compare the two. Nothing is renamed, but the criterion ("keep separate keys") is not met: the second install simply cannot exist.
- *C. Name every volume with the hash:* uniform, but every existing install must uninstall and install again.

**Answer:**
A. Suffix the volume name with a short hash of the serve home, only when it is not the default `~/codeo`; `codeo-container.sh home` derives the same suffix (engineer, 2026-12-08: "Go with your picks").
### Q3 — How is a hung Docker on a pool host abandoned, and after how long? (#268 F39, acceptance criterion 1)

**Why it matters:** `ssh` only bounds the connect (`ConnectTimeout`); the service's `docker inspect`, `docker exec` and `docker ps` have no bound, and stock macOS has no `timeout` command, so a `timeout 20 …` wrapper cannot be the answer on its own. `ServerAliveInterval` does not help while sshd stays alive. The answer sets the stated timeout the criterion asks for.

**Options:**
- *A. Bound the client's calls* (my recommendation): `home-launch.sh` runs the per-host `status`/`ping` call, and `codeo-pool.sh` its `holds` call, under a small bash 3.2 watchdog (background the ssh, a sleeper that kills it after N seconds). A host that exceeds it is `skipped <name>: docker did not answer` and the start goes on with the next host; a lookup that hits it exits 5 with a message that also names `codeo shell|rm|done <N> --sandbox` as the way forward. It works against hosts still running an older service. N defaults to 20 seconds, settable with `CODEO_POOL_TIMEOUT`; the `start` call itself stays unbounded because a first start builds an image.
- *B. Bound the service's docker calls too* with a watchdog in `codeo-serve.sh`, answering `serve: <name> docker unavailable` at 15 seconds. The answer then comes from the host and the client keeps its simple call; it only works once every host has `codeo update`d.
- *C. Both A and B.* Most robust, roughly twice the code and tests.

**Answer:**
A. Bound the client's calls with a bash 3.2 watchdog, 20 seconds by default, `CODEO_POOL_TIMEOUT` to change it; `start` stays unbounded; the exit-5 message names `--sandbox` (engineer, 2026-12-08: "Go with your picks").
### Q4 — How should concurrent `start` requests for one issue be serialised? (#267 F31)

**Why it matters:** the service must run on macOS bash 3.2, where `flock` does not exist (`codeo` and `session-title.sh` use it, the service never has). This picks the lock mechanism and its stale-lock rule.

**Options:**
- *A. A `mkdir` lock per issue under the serve home* (my recommendation): `mkdir "$serve_home/.start-<N>.lock"`, the holder's pid written inside, removed by the existing `EXIT` trap. A second request that finds the lock held by a live pid answers `serve: failed: a start for #N is already running` (exit 1); a lock whose pid is gone is taken over. Portable, no new dependency.
- *B. `flock` when present, none otherwise:* shorter, but the race stays open on exactly the platform the service was just extended to.

**Answer:**
A. A `mkdir` lock per issue under the serve home, holder's pid inside, stale lock taken over (engineer, 2026-12-08: "Go with your picks").
### Q5 — Should the key line get a `from=` source restriction? (#267 F4, left open at intake)

**Why it matters:** `restrict,command=…` is the whole protection today, and the README already says a copied key works from any machine that reaches sshd. A `from=` would narrow that, but the home container reaches the local host through the Docker bridge (subnet differs per engine and platform) and reaches pool hosts from the home machine's address (often NAT'd), so no single pattern is right.

**Options:**
- *Leave it, keep the documented caveat* (my recommendation): the README's "If the key is stolen" paragraphs already state it; no code, and no way for a wrong guess to lock the engineer out.
- *Optional `CODEO_SERVE_FROM` at `install`/`authorize`* that writes `from="<pattern>"` when set: opt-in hardening for people who know their subnet, with a test and a help line.
- *Always write the bridge subnet for the local host:* breaks on any engine whose bridge differs, which `check` cannot detect.

**Answer:**
Leave it and keep the documented caveat; no `from=` option (engineer, 2026-12-08: "Go with your picks").
### Q6 — What owns the volume key: the hard-coded `chown 1000:1000`, or the image's real UID? (#267 round-1 F8, left open at intake)

**Why it matters:** `.devcontainer/Dockerfile` has `ARG USER_UID=1000`; an image built with another UID cannot read the key and every request silently falls back (exit 3). Nothing in the repository passes another UID today, so this only bites someone who edits the Dockerfile default or builds by hand.

**Options:**
- *A. Read the UID from the home image and pass it to the volume writer* (my recommendation): `install` runs `docker run --rm <image> id -u dev`, sends it as a fifth stdin line to the fixed volume script, which `chown`s to it and falls back to 1000 when the answer is not a number. Tested with a stub image answering 1234.
- *B. Keep 1000 and document it* in the README and the Dockerfile's `USER_UID` comment: no code.

**Answer:**
A. Read the UID from the home image, pass it on stdin to the volume writer, fall back to 1000 (engineer, 2026-12-08: "Go with your picks").
### Q7 — Should `lock_taken` check that `.codeo/active` names issue N? (#267 round-1 F9, left open at intake)

**Why it matters:** today it only checks that the file is non-empty. A container cloned on N's branch always has N's lock, so the risk is low, but a start would report "lock taken" for a stale or foreign lock.

**Options:**
- *Yes: `docker exec … grep -Eq '^issue: +N$' .codeo/active`* (my recommendation): the check matches the format `lock.sh` writes; the test stub learns the file's content.
- *No, keep the non-empty test* and record the decision in the code comment.

**Answer:**
Yes: `lock_taken` checks that `.codeo/active` names issue N (engineer, 2026-12-08: "Go with your picks").
### Q8 — How does "a caller without the key is refused" get an automated test? (#267 F34, acceptance criterion 2)

**Why it matters:** this container has `ssh` and `ssh-keygen` but neither `sshd` nor `docker`, and the existing serve tests never touch ssh at all. A real refusal is `sshd`'s act, so only a test that runs a real `sshd` proves it.

**Options:**
- *A. A real-`sshd` test that skips when `sshd` is absent, plus a structural test that always runs* (my recommendation): the new test starts an unprivileged `sshd` on a free local port with `AuthorizedKeysFile` pointing at the line `install` writes, then shows that the key holder gets the forced command's `serve:` answer, and a different key and a key-less `ssh` are refused (`Permission denied`). The always-run test asserts the written line is `restrict,command="…"` with no other option. GitHub's Ubuntu runner has `sshd`, so CI runs it; in this container it prints `skip: no sshd` and `/codeo:qc` grades its logic.
- *B. A, and add `openssh-server` to the dev container image* so the test runs in every container built afterwards (as #292 did for `mandoc`): this container is not rebuilt mid-workflow, so it still skips here.
- *C. Structural test only:* does not refuse anyone; it would not meet the criterion's wording.

**Answer:**
A. A real-`sshd` test that skips when `sshd` is absent, plus a structural test of the key line that always runs; no change to the dev image (engineer, 2026-12-08: "Go with your picks").
## Notes

- 2026-12-08 — approved by the engineer at the review gate ("Approved"); plan written to `docs/plans/2026-12-08-fix-open-findings-host-launch-291.md`, unstaged.


Decisions I will take without asking, each stated here so the draft can be checked against them:

- **Branch check (F22, F7, F50).** `ls-remote` exit 2 (ref absent) stays `refused: branch is not on origin`; any other status, including a timeout, becomes `failed: could not reach origin: <last line of git's error>` (exit 1); a fetch that fails the same way. `git init` and `cat-file` run under the same bound. The README and `docs/troubleshooting.md` follow.
- **Owner and legacy lookups (F4, F30, F32, F34 of #268; F44 of #267).** One rule everywhere, taken from `resolve_name` in `codeo`: a container counts as held here when it is named `codeo-<login>-<N>`, `codeo-<OS user>-<N>`, or a legacy `codeo-<N>` whose `codeo.owner` label is empty or this engineer's. `local_has` and `cmd_holds` use it; `do_status` also finds the legacy container.
- **A pool host answering `serve: refused:` (F22, F16 of #268)** is skipped like a host that did not answer, with its refusal quoted, and the start goes on.
- **Remote `codeo rm|shell` (F43).** `codeo-pool.sh run` first applies the host's recorded `path`, `docker_host` and `docker_config` the way `apply_host_env` does.
- **`codeo update --version <older tag>` (F10, F44).** A 404 for `codeo-serve.sh` or `codeo-pool.sh` in that release is a note (`not in <tag>; kept the current one`), not a death; every other failure still dies (#289's rule is unchanged). The README row and `docs/updating.md` say so.
- **`ensure_home` (F45).** It downloads only the scripts the command needs; `codeo serve` fetches `codeo-serve.sh` and `codeo-pool.sh`, other commands never do.
- **`pool.conf` and the `local` line (F2).** `install` writes a `local` entry only when the pool already has another host or the engineer runs `codeo serve add`; a lone install keeps the single-host path. Also: `add` refuses a duplicate address and port, guards the newline, `deauthorize` removes the pool name from `serve.conf`, `authorize` on WSL2 prints the Docker Desktop warning, `platform()` tells WSL1 from WSL2 (`add` refuses WSL1).
- **Pool lookups:** a down tracked host is asked once; a `holds`/`holder` failure that is exit 5 names `--sandbox`; `pool_holder`'s temp file is removed on INT and TERM.
- **Tests (F40, F41, acceptance criterion 6).** `tests/serve.test.sh` stubs `hostname` where it needs it and `serve-portable.test.sh` stubs `pgrep`; the proof that the suite passes without them runs the two files under `path_without hostname pgrep` (`tests/fixtures/path-without.sh`). `serve.test.sh`'s GNU `stat -c` becomes a portable helper; the mis-named case in `codeo-pool.test.sh` is renamed.
- **Documentation.** `.devcontainer/README.md` (F4 sentence kept, F46, F49 as a setup step, pool paragraphs F36-F38 and the holder flowchart with the local sandbox, the exit-5 text, `--version`), `docs/updating.md` (sizes of the seven files, the older-tag sentence), `docs/troubleshooting.md`, `codeo`'s `serve` help and `codeo.1` (F47), both init overlays (F42), `changelog.d/291.md`. The README diagrams are Mermaid.
- **Overlap.** The only other workflow in flight is #309 (`docs/309-tighten-wording-notes-left-over`), at init with no plan and no changed files; it is a documentation-wording issue, so overlap is likely only in `docs/` and the README. I will raise it as a question once its footprint exists, or when the footprint here is written.

## Outcome

_(first round)_

**Plan:** `docs/plans/2026-12-08-fix-open-findings-host-launch-291.md`, approved by the engineer at the review gate and left unstaged.

**Shape:** a plan under `docs/plans/` only; no reference doc, since no architectural choice outlives the work. 15 tasks: the service (1-7), the pool (8-11), `codeo` (12), machine-dependent tests (13), pages (14), the whole suite (15).

**Decided:** one plan and one branch (Q1); a `CODEO_HOME` hash suffix on the serve volume only for a non-default home (Q2); a client-side bash 3.2 watchdog, 20 s, `CODEO_POOL_TIMEOUT`, `start` unbounded (Q3); a `mkdir` start lock per issue (Q4); no `from=` (Q5); the key's owner is the home image's UID (Q6); `lock_taken` names the issue (Q7); a real-`sshd` test that skips without `sshd`, plus a structural test (Q8). Taken without a question: the unreachable-origin failure, one owner-and-legacy lookup rule, a refusing host skipped, remote `rm` applying the host's Docker settings, `update --version` tolerating a 404 for the serve and pool scripts, `ensure_home` fetching by need, no `local` line for a lone install.

**Rejected:** two plans or two issues; refusing a second install; hashing every volume name; a service-side watchdog; `flock`; an opt-in or bridge-subnet `from=`; a dev-image `openssh-server`.

**Documentation moved:** `.devcontainer/README.md`, `docs/updating.md`, `docs/troubleshooting.md`, `docs/setting-up.md`, the `codeo serve` help and `codeo.1`, both init overlays, `changelog.d/291.md`.

**Intake questions resolved:** F4 (`from=`), round-1 F8 (UID) and round-1 F9 (`lock_taken`), by Q5-Q7. Overlap: `overlap.sh 291` printed nothing; #309, #310 and #314 had no footprint and no changed files.

### Footprint

```
files:      templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/codeo-serve.sh, templates/containers/.devcontainer/codeo-pool.sh, templates/containers/.devcontainer/codeo-container.sh, templates/containers/.codeo/overlays/init.md, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/codeo-serve.sh, .devcontainer/codeo-pool.sh, .devcontainer/codeo-container.sh, .devcontainer/scripts/home-launch.sh, .devcontainer/README.md, .codeo/overlays/init.md, tests/serve.test.sh, tests/serve-portable.test.sh, tests/serve-sshd.test.sh, tests/serve-live.sh, tests/codeo-pool.test.sh, tests/home-launch.test.sh, tests/host-launch.test.sh, tests/codeo-command.test.sh, tests/codeo-help.test.sh, tests/manpage.test.sh, tests/readme.test.sh, tests/init-overlay.test.sh, tests/script-help.test.sh, docs/updating.md, docs/troubleshooting.md, docs/setting-up.md, changelog.d/291.md, docs/plans/2026-12-08-fix-open-findings-host-launch-291.md
wiki:       none
exclusive:  none
sequenced:  none
```


## Log

- 2026-12-08 — Q1-Q8 raised · cost: codeo 1.1.0 · 5m · fable-5-2 133k in + 607k cached / 9k out · sonnet-5-5 436k in + 6.8M cached / 50k out
- 2026-12-08 — planned: docs/plans/2026-12-08-fix-open-findings-host-launch-291.md · cost: codeo 1.1.0 · 27m · fable-5-2 133k in + 607k cached / 9k out · sonnet-5-5 492k in + 9.2M cached / 85k out
