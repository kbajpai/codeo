# Issue #379 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/379 |
| Branch | `feat/379-make-codeo-open-attach-vs` |
| Updated | 2026-12-14 |

## Where this stands

Round 1 done: back to `/codeo:implement` for one blocking finding (F1) and a short list of cheap fixes beside it. Task 8 of the plan (the VS Code check on the engineer's host) has not been run; four criteria wait on it. Nothing is open.

## Questions

None.

## Notes

- 2026-12-14 — the shared environment is not configured and no invariants file is set, so there is no `#### Environment` block and the reviewer worked from the criteria and the diff.
- 2026-12-14 — the shell suite's only failure in two full runs (one in `/codeo:implement`, one here) is `wiki-fingerprint.test.sh: fingerprint_bounds_the_walk_of_ignored_ignore_files`, a wall-clock bound (`≤ 8 s` for ~8,000 `touch`ed files); it passes alone, and this branch changes no wiki file or test. Left to `/codeo:triage` as an environmental finding (F7).

## Outcome

### Round 1 — 2026-12-14

Graded base: 508162f19444ad90cccc09caeb9152d8c69843bd

Graded head: `bd2bdbe` (22 files changed). The branch already contained `origin/main`, so the sync merged nothing. `overlap.sh 379` printed nothing. `overlap.sh --outside 379` printed `tests/codeo-help.test.sh`, a file the plan's footprint did not name; the plan's Task 4 fix round had to edit it (the `open` read-set, see F8).

`scope.sh origin/main HEAD`:

```
scope: suite shell needed for unclassified paths:
  .codeo/379/implement.md  .codeo/379/init.md  .codeo/379/issue.md  .codeo/379/plan.md  changelog.d/379.md
  templates/containers.manifest  templates/containers/.devcontainer/{codeo,codeo-container.sh,codeo.1,devcontainer.json}
suite.shell=true
```

**Build.** The `shell` suite's `build` is `true`: exit 0. `bash scripts/containers.sh --check` exit 0 (every file `ok`).

**Suite.** `bash tests/run.sh` exit 1: one case failed, `wiki-fingerprint.test.sh` — `FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`; every other file passed. `bash tests/run.sh wiki-fingerprint` alone prints `all cases passed`.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `codeo open <N>` / `home` opens VS Code at the clone folder, no second reload, locally and from Remote-SSH | `open_attaches_at_the_clone_folder`, `open_over_ssh_names_the_host_in_the_uri` (URI form and folder); the real attach, the single window load and the SSH URI form cannot be seen here | not yet checkable — URI built and tested; the attach needs plan Task 8 on the engineer's host |
| 2 | starts a stopped container; refuses another owner as `shell` does, `--override` allowed | `open_starts_a_stopped_container_first`, `open_of_another_owners_container_is_refused`, `open_override_is_recorded_before_the_launch` | met |
| 3 | `open <N>` on an sbx sandbox as today | `t_open_sandbox_is_unchanged`, `t_open_sandbox_without_a_flag_asks_for_the_login_as_before`; F6 is a small difference on a pool-configured host | met |
| 4 | container on a remote pool host: one line, not supported, nothing changed | `t_open_pool_host_is_not_supported` | met |
| 5 | no VS Code CLI: fallback message, non-zero exit | `open_without_a_vscode_cli_prints_the_fallback_and_exits_1`; F4 and F5 are two cases where the message is the wrong one | met |
| 6 | after attaching, the extensions in `devcontainer.json` are installed and the settings apply | the label carries them (see 7); whether an attach reads the label is VS Code behaviour not visible here | not yet checkable — needs plan Task 8 |
| 7 | image or container carries `devcontainer.metadata` with `remoteUser`, `workspaceFolder`, extensions, settings | `build_adds_the_devcontainer_metadata_label`; the reviewer ran the `jq` filter by hand on the real `devcontainer.json` | met |
| 8 | the `codeo` window title is set once VS Code attaches | `open_writes_the_window_title_in_the_container` (`codeo open` path met); the label's `postAttachCommand` for a hand attach cannot be seen here | not yet checkable — the `codeo open` path is met; a hand attach needs plan Task 8 |
| 9 | Workspace Trust unchanged | `no_workspace_trust_setting_in_devcontainer_json`; no trust key anywhere in the diff | met |
| 10 | `scripts/containers.sh --check` and `bash tests/run.sh` pass, with new tests for the five areas | `--check` exit 0; new cases exist for each area; `tests/run.sh` exit 1 on one unrelated timing case that passes alone | not met — `bash tests/run.sh` exits 1 in the full run (F7, not caused by this diff) |

**Documentation.** Pages touched: `.devcontainer/README.md` (table row, cmd-mode paragraph, `CODEO_SSH_HOST` row, new section with a Mermaid sequence diagram), `codeo.1`, `lib/issue-start.md`, `changelog.d/379.md`. They match the code except that they promise the rebuild note for a container with no label, which F1 says is not reliably printed. No page says "now", "no longer" or names an issue (the changelog fragment names #379, as the form requires). The diagram is Mermaid source and renders on GitHub; it was not rendered here. No wiki module.

**Review (Claude, Opus, independent).** Strengths: `open` mirrors `shell` through `ready_container`; the URI and hex are built safely (`CODEO_SSH_HOST` limited to `[A-Za-z0-9._-]`, `CODEO_CODE` run quoted); the label JSON is produced by `jq` inside the new image and passes as one argument; template and checked-in copies agree; no bash-4 construct in `codeo-container.sh`. It could not verify: whether an attach reads `devcontainer.metadata`; whether `@ssh-remote+<host>` is the accepted nesting; the cwd of `postAttachCommand`; that `Google.google-antigravity` is a live Marketplace id; whether `add_metadata`'s `FROM` build resolves under other buildx drivers.

**Findings.**

- **F1 — blocking — `/codeo:implement`'s.** `cmd_open` (`.devcontainer/codeo-container.sh:962`, template the same) tests the label with `docker inspect --format '{{index .Config.Labels "devcontainer.metadata"}}'` and `[[ -z "$meta" ]]`, where every sibling helper (`container_label`, `image_label`, the volume reader) also turns Docker's `<no value>` into an empty string. On a real container without the label the note may never print, so a container built before this change opens with no extensions and no word why, against what the help, the man page, the README and the changelog promise. The test stub answers `[]` or an empty string, never `<no value>`, so it hides this. Fix: read it with `container_label "$ready_name" devcontainer.metadata`, and add a stub case answering `<no value>`.
- **F2 — non-blocking — `/codeo:implement`'s.** `cmd_open` reads `$1` in its `local` line before any check: `codeo-container.sh open` with no argument dies with an unbound variable instead of the usage error (exit 2). Unreachable through `codeo`. Use `${1:-}`, and add `open` to the usage-errors case.
- **F3 — non-blocking — `/codeo:implement`'s.** `attach_uri` runs before `find_code`, so in an SSH session with no `CODEO_SSH_HOST` and no `code` the user is told to set `CODEO_SSH_HOST` and, once they have, meets the no-CLI fallback; run `find_code` first or name the manual attach in the first message.
- **F4 — non-blocking — `/codeo:implement`'s.** A bad or missing `CODEO_SSH_HOST` is refused after `ready_container` has recorded any `--override` on the issue and started the container (the comment says the opposite); a retry records the override twice. Validate the host before `ready_container`.
- **F5 — non-blocking — `/codeo:implement`'s.** A `CODEO_CODE` naming a missing program fails with bash's own `not found` (127), not the fallback; check it with `command -v` in `find_code`.
- **F6 — non-blocking — `/codeo:plan`'s (accepted).** `codeo open <N>` with no kind flag on a pool-configured host now asks `pool_holder` first, as `shell` does, so a non-answering pool host or a remote holder of `codeo-<N>` stops a sandbox open that used to run. The plan chose this order; recorded, not sent back.
- **F7 — non-blocking — owned by neither skill, for `/codeo:triage`.** The `wiki-fingerprint` timing case above fails in full parallel runs here and passes alone; this change touches nothing it reads.
- **F8 — non-blocking — `/codeo:plan`'s.** The plan's footprint omitted `tests/codeo-help.test.sh`, which Task 4's second fix round had to edit (the `open` help's environment read-set); `overlap.sh --outside` names it. First plan round, so not blocking by rule.
- **F9 — non-blocking — `/codeo:implement`'s.** No test runs the real `jq` filter of `devcontainer_metadata` (the stub fakes its output): a case in `tests/devcontainer.test.sh` running the same filter with the host `jq` over both `devcontainer.json` files would pin `remoteUser`, `workspaceFolder`, the extensions, the settings and `postAttachCommand`.
- **Deferred from `/codeo:implement`, recorded:** no positive test that a remote-export build gets the label; jq's own stderr is dropped from the note; `remoteUser` is `null` in the label when `devcontainer.json` has none; one un-narrowed `build -t` grep in `crlf_dockerfile_hashes_like_lf`; no test for the other-repo refusal of `open` or for `open N --override` on a detected sandbox; the man page omits that `CODEO_SSH_HOST` must be a plain host name; a remote build whose export failed reports "no devcontainer.json in the build context" (rare).

**Still owed regardless of this round.** Plan Task 8, run by the engineer on their host: it settles criteria 1, 6 and 8 (that an attach reads `devcontainer.metadata`, the Remote-SSH URI form, the single window load, the title on a hand attach). F1's fix should land before Task 8, since Task 8 step 3 exercises the note.

**Routing:** F1 blocks, and the code is wrong, not the plan; F2-F5 and F9 are cheap and ride in the same pass.

**Verdict: back to `/codeo:implement`.**

## Log

- 2026-12-14 — round 1: back to /codeo:implement (F1 blocking) · cost: codeo 1.1.1 · 33m · opus-5-5 433k in + 3.1M cached / 23k out · sonnet-5-5 46k in + 2.4M cached / 9k out · time: model 23m01s · tools 10m18s · network 0m00s · engineer 0m00s · idle 0m00s · wall 33m19s · on linux-x86_64
