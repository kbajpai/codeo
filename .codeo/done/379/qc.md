# Issue #379 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/379 |
| Branch | `feat/379-make-codeo-open-attach-vs` |
| Updated | 2026-12-14 |

## Where this stands

Round 6 done: clear, forward to `/codeo:close`. The merge with `main` (#381) lost nothing, the suite and shellcheck pass, and no blocking finding remains. Criteria 1, 6 and 8 wait for plan Task 8 on the engineer's host; F22-F28 and the earlier minors go to `/codeo:triage`.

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

### Round 2 — 2026-12-14

Graded base: 508162f19444ad90cccc09caeb9152d8c69843bd

Graded head: `8b31fae` (23 files changed; the round-1 fixes are `d5b5687` and `c006f1e`). The branch already contained `origin/main`, so the sync merged nothing and there is no `Behind:` line. `overlap.sh 379` printed nothing. `overlap.sh --outside 379` printed `tests/codeo-help.test.sh` again (F8, the plan's, first plan round, recorded in round 1, still non-blocking). `scope.sh origin/main HEAD` printed `suite.shell=true` for the same unclassified paths as round 1.

**Build.** The `shell` suite's `build` is `true`: exit 0. `bash scripts/containers.sh --check` exit 0.

**Suite.** `bash tests/run.sh` exit 1: `wiki-fingerprint.test.sh` — `FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`, `1 case(s) failed`; every other file passed, the new cases in `cmd-mode.test.sh` and `devcontainer.test.sh` among them. The same case failed in `/codeo:implement` round 1 and in QC round 1, and passes alone; this branch touches no wiki file (F7, for `/codeo:triage`).

**Round-1 findings, rechecked against this tree.** F1 (blocking in round 1) — fixed by `d5b5687`: `cmd_open` reads the label with `container_label`, and `open_of_a_container_whose_label_docker_reports_as_no_value_prints_the_rebuild_note` feeds `<no value>`. F2, F3, F4, F5 and F9 — fixed by `d5b5687`, each with a case (`usage_errors_exit_2_and_run_no_docker` now lists `open`; `open_over_ssh_with_no_vscode_cli_prints_the_fallback_not_the_host_demand`; `open_with_a_bad_codeo_ssh_host_starts_nothing_and_records_nothing`; `open_with_a_codeo_code_that_is_not_a_program_prints_the_fallback`; `devcontainer_metadata_filter_builds_the_label`). F6, F7, F8 stand as recorded.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `open <N>` / `home` opens VS Code at the clone folder, no second reload, locally and from Remote-SSH | `open_attaches_at_the_clone_folder`, `open_over_ssh_names_the_host_in_the_uri`; the real attach and the single window load are not visible here | not yet checkable — needs plan Task 8 on the engineer's host |
| 2 | starts a stopped container; refuses another owner as `shell` does; `--override` | `open_starts_a_stopped_container_first`, `open_of_another_owners_container_is_refused`, `open_override_is_recorded_before_the_launch` | met |
| 3 | sbx sandbox as today | `t_open_sandbox_is_unchanged`, `t_open_sandbox_without_a_flag_asks_for_the_login_as_before` (F6 recorded) | met |
| 4 | remote pool host: one line, not supported, nothing changed | `t_open_pool_host_is_not_supported` | met |
| 5 | no VS Code CLI: fallback message, non-zero exit | `open_without_a_vscode_cli_prints_the_fallback_and_exits_1`, `open_over_ssh_with_no_vscode_cli_prints_the_fallback_not_the_host_demand`, `open_with_a_codeo_code_that_is_not_a_program_prints_the_fallback` | met |
| 6 | after attaching, extensions install and settings apply | the label carries them (7); that an attach reads the label is VS Code behaviour not visible here | not yet checkable — needs plan Task 8 |
| 7 | the image carries `devcontainer.metadata` with `remoteUser`, `workspaceFolder`, extensions, settings | `build_adds_the_devcontainer_metadata_label`, `devcontainer_metadata_filter_builds_the_label` (the real filter, both `devcontainer.json` files) | met |
| 8 | the `codeo` window title set once VS Code attaches | `open_writes_the_window_title_in_the_container` (the `codeo open` path); a hand attach via the label's `postAttachCommand` is not visible here | not yet checkable — `codeo open` path met; hand attach needs plan Task 8 |
| 9 | Workspace Trust unchanged | `no_workspace_trust_setting_in_devcontainer_json`; no trust key in the diff | met |
| 10 | `containers.sh --check` and `bash tests/run.sh` pass, with new tests for the five areas | `--check` exit 0; new cases for each area; `tests/run.sh` exit 1 on `wiki-fingerprint` only (F7) | not met — `bash tests/run.sh` exits 1 on an unrelated timing case that passes alone |

**Documentation.** Pages touched: `.devcontainer/README.md`, `codeo.1` (and the man text embedded in `codeo`), `lib/issue-start.md`, `changelog.d/379.md`. The new section and the `CODEO_SSH_HOST` row match the code. Three older statements no longer do (F10, F11). The sequence diagram is Mermaid source and was not rendered here. No wiki module.

**Review (Claude, Opus, independent).** Strengths: `open` reuses the front half of `shell` through `ready_container`; the order of effects is sound (a bad `CODEO_SSH_HOST` stops before any docker call when a CLI is found; the pool refusal comes before any login or docker lookup); quoting and injection are handled; the hex form matches VS Code's own; no bash-4 construct in `codeo-container.sh`; templates and checked-in copies agree; the metadata test runs the real jq filter. The reviewer ran `cmd-mode`, `codeo-command`, `devcontainer`, `owner`, `codeo-help` and `containers.sh --check`: all passed. Could not verify: that an attach reads `devcontainer.metadata` and where `postAttachCommand` runs; the Remote-SSH nesting `attached-container+<hex>@ssh-remote+<host>`; the single window load; that `Google.google-antigravity` is a live Marketplace id; that `add_metadata`'s `FROM <local tag>` build resolves under other buildx drivers.

**Findings.**

- **F10 — blocking — `/codeo:implement`'s.** Three existing statements say `open` asks for the GitHub login "only when neither `--sandbox` nor `--container` is given": `.devcontainer/README.md:694` (**The ownership gate**), the man text at `templates/containers/.devcontainer/codeo:3255` and `codeo.1:215` (and their checked-in copies). `cmd_open` now calls `need_login` whenever the kind is not `--sandbox` (`codeo:1688`), so `codeo open <N> --container` and `codeo open home` ask too. Confirmed on `origin/main`: the same README sentence is there and was true of the old `open`. Fix: reword to "except with `--sandbox`", as for `rm` and `shell`, in the three places, and re-embed and re-stamp.
- **F11 — blocking — `/codeo:implement`'s.** `.devcontainer/README.md:803`, the list of commands that refuse a container or volume with no `codeo.owner` label (`codeo rm`, `codeo shell`, `codeo home` and `codeo issue`), leaves out `codeo open`, which now refuses one the same way (`ready_container` → `owner_gate`, as `shell`). Fix: add `codeo open`.
- **F12 — non-blocking — `/codeo:implement`'s.** The exit-1 list of `codeo open` in `templates/containers/.devcontainer/codeo:440` (and the man text) names "`CODEO_SSH_HOST` is not set" but not an invalid `CODEO_SSH_HOST` or the no-CLI fallback (both exit 1); and `CODEO_SSH_HOST` is called "required" in an SSH session where it is checked only when a CLI is found.
- **F13 — non-blocking — `/codeo:implement`'s.** The no-CLI path still records `--override`, starts a stopped container and writes the title before exiting 1 (`codeo-container.sh:961-965`); defensible (the fallback says to attach by hand) but unstated in the help.
- **F14 — non-blocking — `/codeo:implement`'s.** The rebuild note for a container opened with `--override` suggests `codeo issue N --rebuild` without `--override`, which will refuse.
- **F15 — non-blocking — `/codeo:implement`'s.** The `CODEO_SSH_HOST` error does not say that a `user@host` target needs a `~/.ssh/config` alias, and `add_metadata`'s second build leaves the unlabelled image dangling (cosmetic).
- F6, F7, F8 and the round-1 deferred minors stand as recorded in round 1.

**Still owed regardless of this round.** Plan Task 8 on the engineer's host settles criteria 1, 6 and 8.

**Routing:** F10 and F11 are untrue documentation of behaviour this change altered, so they block; the code is right and the fix is two wording changes, a re-embed and a re-stamp. F12-F15 may ride in the same pass but never send the change back alone.

**Verdict: back to `/codeo:implement`.**

### Round 3 — 2026-12-14

Graded base: b830b4c1800d52f5084a91e9234c1c07bca43238

Graded head: `21af6ee` (23 files changed). The base moved since round 2: `#387` merged to `origin/main`, and `/codeo:implement` round 3 merged it (`81dac40`) and resolved `templates/containers.manifest` mechanically; this pass's sync found the branch already containing `origin/main`, so there is no `Behind:` line. `overlap.sh 379` printed nothing. `overlap.sh --outside 379` printed `tests/codeo-help.test.sh` (F8, recorded in round 1). `scope.sh origin/main HEAD` printed `suite.shell=true`.

**Build.** The `shell` suite's `build` is `true`: exit 0. `bash scripts/containers.sh --check` exit 0.

**Suite.** `bash tests/run.sh` exit 0: `all cases passed`. The `wiki-fingerprint` timing case (F7) that failed in every earlier full run passed in this one, so F7 is a flake under load, not a fault of this branch.

**Round-2 findings, rechecked.** F10 and F11 (blocking in round 2) — fixed by `e2a586a` in the three places and the README list named in round 2; the reviewer re-read each against the code. F12 — fixed except one line (F18). F13 and F15 — fixed. F14 — not taken, recorded by implement as a deferred minor.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `open <N>` / `home` opens VS Code at the clone folder, no second reload, locally and from Remote-SSH | `open_attaches_at_the_clone_folder`, `open_over_ssh_names_the_host_in_the_uri`; the real attach and the single window load are not visible here | not yet checkable — needs plan Task 8 on the engineer's host |
| 2 | starts a stopped container; refuses another owner as `shell` does; `--override` | `open_starts_a_stopped_container_first`, `open_of_another_owners_container_is_refused`, `open_override_is_recorded_before_the_launch` | met |
| 3 | sbx sandbox as today | `t_open_sandbox_is_unchanged`, `t_open_sandbox_without_a_flag_asks_for_the_login_as_before` (F6 recorded) | met |
| 4 | remote pool host: one line, not supported, nothing changed | `t_open_pool_host_is_not_supported` (F19 notes a skipped-host line can precede it) | met |
| 5 | no VS Code CLI: fallback message, non-zero exit | `open_without_a_vscode_cli_prints_the_fallback_and_exits_1`, `open_over_ssh_with_no_vscode_cli_prints_the_fallback_not_the_host_demand`, `open_with_a_codeo_code_that_is_not_a_program_prints_the_fallback` | met |
| 6 | after attaching, extensions install and settings apply | the label carries them (7); that an attach reads the label, and that `Google.google-antigravity` is a live extension id, are not visible here | not yet checkable — needs plan Task 8 |
| 7 | the image carries `devcontainer.metadata` with `remoteUser`, `workspaceFolder`, extensions, settings | `build_adds_the_devcontainer_metadata_label`, `devcontainer_metadata_filter_builds_the_label` | met |
| 8 | the `codeo` window title set once VS Code attaches | `open_writes_the_window_title_in_the_container` (the `codeo open` path); a hand attach is not visible here | not yet checkable — `codeo open` path met; hand attach needs plan Task 8 |
| 9 | Workspace Trust unchanged | `no_workspace_trust_setting_in_devcontainer_json`; no trust key in the diff | met |
| 10 | `containers.sh --check` and `bash tests/run.sh` pass, with new tests for the five areas | `--check` exit 0; `tests/run.sh` exit 0 (`all cases passed`); new cases for each area | met |

**Documentation.** The new README section, the man page, the help and `changelog.d/379.md` match the code. Pages that still describe `codeo open` as it was are the findings below. The sequence diagram is Mermaid source and was not rendered here. No wiki module.

**Review (Claude, Opus, independent).** Strengths: `ready_container` is the old front half of `shell`, so `open` gets the same checks in the same order; a bad `CODEO_SSH_HOST` is caught before any override is recorded or container started when a CLI is found; untrusted values are handled safely; the label is built by `jq` inside the image; no bash-4 construct in `codeo-container.sh`; tests check ordering and real behaviour. The reviewer ran `cmd-mode`, `codeo-command`, `codeo-help`, `devcontainer`, `owner` and `containers.sh --check`: all passed. Could not verify: that `code --folder-uri` opens in one window load; that a Remote-SSH terminal's `code` forwards the nested `@ssh-remote+host` URI and that `SSH_CONNECTION` is set there; that an attach applies the label; that `Google.google-antigravity` exists on the Marketplace; that the Workspace Trust prompt still appears; that `docker build -` with `FROM <local tag>` resolves on non-default builders.

**Findings.**

- **F16 — blocking — `/codeo:implement`'s.** `.devcontainer/README.md:257` and `:676` say the commands that stop when `~/codeo` is a git checkout include only "the sandbox forms of `open`", and (`:676`) that a container's `open` fails before it reads it. `cmd_open` now calls `ensure_home` for a container (`codeo:1704`, `:1708`) and so stops with "is a git checkout; set CODEO_HOME" too. Fix: list `open` unqualified, drop the parenthetical.
- **F17 — blocking — `/codeo:plan`'s.** Four pages the plan never named still describe `codeo open` as it was: `docs/container-templates.md:230` and `docs/setting-up.md:119` (the same "sandbox forms of `open`" list as F16); `docs/quickstart.md:62` (`open` "asks only when neither `--sandbox` nor `--container` is given", the sentence F10 fixed elsewhere); `.sbx/README.md:71` (maps `codeo open <N>` to the sandbox script only) and `:77` ("`codeo open <N>` works on a sandbox only"). All are untrue after this change and all sit outside the plan's footprint (`overlap.sh --outside` cannot see them because they are not in the diff), so adding them needs a plan round: only `/codeo:plan` can put them in the footprint and in a documentation task.
- **F18 — non-blocking — `/codeo:implement`'s.** `.devcontainer/README.md:696` ("The override") and the label-reading list near `:694` name `rm`, `shell`, `home` and `issue` and omit `open`, which takes `--override` and reads the labels; the ENVIRONMENT line in the `codeo` help (`:454-455`) still says `CODEO_SSH_HOST` "is required" in an SSH session.
- **F19 — non-blocking — `/codeo:implement`'s.** The pool refusal is not always one line: `pool_holder` copies the holder lookup's stderr (`codeo: skipped <host>: did not answer`) before it, and the README says "one line".
- **F20 — non-blocking — `/codeo:implement`'s.** A `devcontainer.json` with `//` comments (VS Code's own default) cannot be read by `jq`; the note says extensions arrive "after a rebuild", which never fixes it. The note should say the file must be plain JSON.
- **F21 — non-blocking — `/codeo:implement`'s.** The no-label note also prints when `docker inspect` itself fails; the suggested rebuild lacks the `--override` it would need for another owner's container (F14 again).
- F6, F7, F8 and the earlier deferred minors stand as recorded.

**Still owed regardless of this round.** Plan Task 8 on the engineer's host settles criteria 1, 6 and 8, including whether `Google.google-antigravity` is a live extension id.

**Routing:** F17 needs a new plan round — four pages the plan did not name, outside its footprint — and F16 is a second blocking documentation gap in a page the plan did name; both are fixed in the work that follows the plan round, and F18-F21 may ride in it. The code meets criteria 2, 3, 4, 5, 7, 9 and 10 and needs no change for them.

**Verdict: back to `/codeo:plan`.**

### Round 4 — 2026-12-14

Graded base: a970720664d327acd1c6b02f7ce3e0133ab62cfd

Graded head: `6591993` (29 files changed against `origin/main`). `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0), so there is no `Behind:` line. `overlap.sh 379` printed nothing (exit 0); `overlap.sh --outside 379` printed nothing (exit 0): the round-2 footprint covers the branch. `scope.sh origin/main HEAD` printed `suite.shell=true` (exit 0). Role guard exit 0, lock verified.

**Build.** The `shell` suite's `build` is `true`: exit 0. `bash scripts/containers.sh --check` exit 0.

**Suite.** `bash tests/run.sh` exit 1, only `wiki-fingerprint.test.sh: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`. That run shared the machine with the review agent. `bash tests/wiki-fingerprint.test.sh` run alone afterwards prints `all cases passed`, as in round 3: F7 is the wall-clock flake already recorded, not this branch's (the branch changes no wiki file or test).

**Round-3 findings, rechecked.** F16 and F17 (blocking in round 3) — fixed by `16beeaa`: `open` is listed unqualified in `.devcontainer/README.md` (both places), `docs/container-templates.md` and `docs/setting-up.md`; `docs/quickstart.md`, `docs/troubleshooting.md` and `.sbx/README.md` say what `open` does for a container; `docs_describe_open_of_a_container` guards the old sentences. F18 (the README override paragraph and label list, the `CODEO_SSH_HOST` help line) and F19 (the pool sentence) — fixed. F20 — fixed: the note says `devcontainer.json` must be plain JSON. F21 and F14 — not taken, as the engineer answered at plan Q9.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `open <N>` / `home` opens VS Code at the clone folder, no second reload, locally and from Remote-SSH | `open_attaches_at_the_clone_folder`, `open_over_ssh_names_the_host_in_the_uri`; the real attach and the single window load are not visible here | not yet checkable — needs plan Task 8 on the engineer's host |
| 2 | starts a stopped container; refuses another owner as `shell` does; `--override` | `open_starts_a_stopped_container_first`, `open_of_another_owners_container_is_refused`, `open_override_is_recorded_before_the_launch` | met |
| 3 | sbx sandbox as today | `t_open_sandbox_is_unchanged`, `t_open_sandbox_without_a_flag_asks_for_the_login_as_before` (F6, accepted at plan Q-round 1) | met |
| 4 | remote pool host: one line, not supported, nothing changed | `t_open_pool_host_is_not_supported`; the README says a `skipped <host>` line can precede it | met |
| 5 | no VS Code CLI: fallback message, non-zero exit | `open_without_a_vscode_cli_prints_the_fallback_and_exits_1`, `open_over_ssh_with_no_vscode_cli_prints_the_fallback_not_the_host_demand`, `open_with_a_codeo_code_that_is_not_a_program_prints_the_fallback` | met |
| 6 | after attaching, extensions install and settings apply | the label carries them (7); that an attach reads the label, and that `Google.google-antigravity` is a live extension id, are not visible here | not yet checkable — needs plan Task 8 |
| 7 | the image carries `devcontainer.metadata` with `remoteUser`, `workspaceFolder`, extensions, settings | `build_adds_the_devcontainer_metadata_label`, `devcontainer_metadata_filter_builds_the_label` | met |
| 8 | the `codeo` window title set once VS Code attaches | `open_writes_the_window_title_in_the_container` (the `codeo open` path); a hand attach is not visible here | not yet checkable — `codeo open` path met; hand attach needs plan Task 8 |
| 9 | Workspace Trust unchanged | `no_workspace_trust_setting_in_devcontainer_json`; no trust key in the diff | met |
| 10 | `containers.sh --check` and `bash tests/run.sh` pass, with new tests for the five areas | `--check` exit 0; the suite's one failure is the F7 flake, which passes alone; new cases for each area | met |

**Documentation.** Every page that mentions `codeo open` was read against `cmd_open` in `codeo` and `codeo-container.sh` by the reviewer and by this pass: `.devcontainer/README.md`, `.sbx/README.md`, `docs/quickstart.md`, `docs/setting-up.md`, `docs/container-templates.md`, `docs/troubleshooting.md`, `lib/issue-start.md`, the overlay, `codeo.1` and both help texts. None says anything untrue; two small imprecisions are F22 and F23. `docs/dev-environment-sbx-evaluation.md` is a record of a past evaluation and was not judged. The sequence diagram is Mermaid source and was not rendered here. No wiki module.

**Review (Claude, Opus, independent).** Strengths: `ready_container` is the front half of `shell`, so `open` gets the same checks in the same order; a bad `CODEO_SSH_HOST` is caught before any override is recorded or container started when a CLI is found; the label is built by `jq` inside the image, so the host needs none, and the failure notes keep the build going; the tests cover routing, the pool message, the URI hex, SSH, the fallback, the metadata filter against both `devcontainer.json` files and a guard on the old sentences. No critical or blocking defect. Its Important items: a flagless `open N` asks the pool first (F6, accepted) and the attach-time criteria wait for Task 8 (criteria 1, 6, 8 above).

**Findings.**

- F22 — non-blocking, `/codeo:implement`'s. `.devcontainer/README.md:220` and the `codeo open` help in `codeo` (~line 425) say `open home` attaches at `/workspaces/codeo-<N>`; for home the folder is `/workspaces/codeo-home`. The help also hard-codes `codeo-N` where `codeo.1` uses the project's codename.
- F23 — non-blocking, `/codeo:implement`'s. `.devcontainer/README.md:694` and the `CODEO_OWNER` entry in `codeo.1` list `home`, `shell home` and `issue` as stopping with `Docker is not available` before they ask `gh`; `open home` does the same (`ready_container` runs `require_docker` first) and is not listed.
- F24 — non-blocking, for `/codeo:triage`. The fallback text names "no VS Code CLI (code) found" when `CODEO_CODE` is set to a non-program; the `codeo-container.sh` EXIT STATUS lines do not say a successful `open` ends with the VS Code CLI's own status; when a remote export fails the metadata note says "after a rebuild" though a rebuild takes the same path; a `devcontainer.json` without `remoteUser` gives `"remoteUser": null`. With F14 and F21 (the rebuild hint lacks `--override`; the note prints when `docker inspect` fails) and the earlier deferred minors.
- F6 (a flagless `open N` asks every pool host first, so an unanswering host stops opening a local sandbox; the same as `shell`, the message names `--sandbox`), F7 and F8 stand as recorded.

**Still owed regardless of this round.** Plan Task 8 on the engineer's host settles criteria 1, 6 and 8, including whether `Google.google-antigravity` is a live extension id. The verdict below clears the code and the documentation; it does not claim the attach works on a real VS Code.

**Verdict: clear — forward to `/codeo:close`.**

### Round 5 — 2026-12-14

Graded base: 35e07b36b8c336d0e6afafef50d3f5fb11105c9d

Graded head: `9166446` (30 files changed against `origin/main`). `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0), so there is no `Behind:` line. The base moved since round 4: #366 (`35e07b3`, shellcheck in CI and a macOS portability job) merged, PR #424 turned `CONFLICTING`, `/codeo:close` sent it back (`close.md` round 2) and `/codeo:implement` round 5 merged `main` (`a7f2da8`). `overlap.sh 379` printed nothing (exit 0); `overlap.sh --outside 379` printed nothing (exit 0). `scope.sh origin/main HEAD` printed `suite.shell=true` (exit 0). Role guard exit 0, lock verified.

**Build.** The `shell` suite's `build` is `true`: exit 0. `bash scripts/containers.sh --check` exit 0. `bash tools/shellcheck.sh` (the gate #366 added, over every shipped script including this branch's `codeo`, `codeo-container.sh` and their templates) exit 0.

**Suite.** `bash tests/run.sh` exit 0: `all cases passed`. The `wiki-fingerprint` timing case (F7) that failed in the full runs of `/codeo:implement` passed here, as in round 3: a wall-clock flake under load, not a fault of this branch.

**Round-4 findings, rechecked.** F22 and F23 are non-blocking and were not taken in this round (this round was a conflict resolution only); they stand as below. The conflict resolution lost nothing from `main`: the reviewer diffed `templates/containers.manifest` against `main` and found it differs only for the three files this branch changes (`codeo` 96→98, `codeo-container.sh` 33→37, `codeo.1` 40→42), every other stamp and hash equal to `main`'s, and every `-` line of the `codeo` and test diffs part of a rewrite for `open`.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `open <N>` / `home` opens VS Code at the clone folder, no second reload, locally and from Remote-SSH | `open_attaches_at_the_clone_folder`, `open_over_ssh_names_the_host_in_the_uri`; the first half of plan Task 8 Step 2 was run by the engineer (in a Remote-SSH terminal, no `CODEO_SSH_HOST`: one line, no window); the real attach and the single window load are not visible here | not yet checkable — needs plan Task 8 on the engineer's host |
| 2 | starts a stopped container; refuses another owner as `shell` does; `--override` | `open_starts_a_stopped_container_first`, `open_of_another_owners_container_is_refused`, `open_override_is_recorded_before_the_launch` | met |
| 3 | sbx sandbox as today | `t_open_sandbox_is_unchanged`, `t_open_sandbox_without_a_flag_asks_for_the_login_as_before` (F6 recorded) | met |
| 4 | remote pool host: one line, not supported, nothing changed | `t_open_pool_host_is_not_supported` | met |
| 5 | no VS Code CLI: fallback message, non-zero exit | `open_without_a_vscode_cli_prints_the_fallback_and_exits_1`, `open_over_ssh_with_no_vscode_cli_prints_the_fallback_not_the_host_demand`, `open_with_a_codeo_code_that_is_not_a_program_prints_the_fallback` | met |
| 6 | after attaching, extensions install and settings apply | the label carries them (7); the reviewer queried the Marketplace and reports `Google.google-antigravity` exists, published by Google; that an attach reads the label is not visible here | not yet checkable — needs plan Task 8 |
| 7 | the image carries `devcontainer.metadata` with `remoteUser`, `workspaceFolder`, extensions, settings | `build_adds_the_devcontainer_metadata_label`, `devcontainer_metadata_filter_builds_the_label` | met |
| 8 | the `codeo` window title set once VS Code attaches | `open_writes_the_window_title_in_the_container` (the `codeo open` path); a hand attach is not visible here | not yet checkable — `codeo open` path met; hand attach needs plan Task 8 |
| 9 | Workspace Trust unchanged | `no_workspace_trust_setting_in_devcontainer_json`; no trust key in the diff | met |
| 10 | `containers.sh --check` and `bash tests/run.sh` pass, with new tests for the five areas | `--check` exit 0; `tests/run.sh` exit 0 (`all cases passed`); new cases for each area | met |

**Documentation.** Every page that mentions `codeo open` was read against `cmd_open` in `codeo` and `codeo-container.sh` by the reviewer and by this pass. None says anything untrue; the small incompletenesses are F22, F23 and F25. The diff changes no page beyond round 4's. No wiki module.

**Review (Claude, Opus, independent).** Strengths: the merge resolution is clean and the manifest stamps only go forward; `cmd_open` in `codeo` mirrors `cmd_shell` (home short-circuit, override validation, the pool check before the login and `detect_kind`); `ready_container` shares one front half between `shell` and `open`, with the override recorded before the start and the launch; the attach URI is the documented nested `attached-container+<hex>@ssh-remote+<host>` form; `CODEO_SSH_HOST` is validated before any override is recorded or container started; the label is built by the image's own `jq` and degrades to one note; the new code is bash 3.2 clean. No critical or blocking defect; its verdict was "Yes".

**Findings.**

- F25 — non-blocking, `/codeo:implement`'s. `docs/troubleshooting.md:88` lists the `pool:` refusal prefix as coming from `serve add`, `serve remove`, and from `rm <N>` and `shell <N>` when `pool.conf` lists a host; `open <N>` without `--sandbox` asks the pool first too (`local_has` in `codeo-pool.sh` calls `owner_raw`), so its refusal can carry `pool:`, and the page lists `open` only under `codeo:`.
- F22 (non-blocking, `/codeo:implement`'s) and F23 (non-blocking, `/codeo:implement`'s) stand as recorded in round 4: the README opening paragraph of *Opening a container in VS Code*, the man page and the help give only `/workspaces/codeo-<N>` for the folder (home opens `/workspaces/codeo-home`), and the README and `codeo.1` list of commands that stop with `Docker is not available` before asking `gh` omits `open home`.
- F24, F14, F21 and F6 stand as recorded: F6 is the flagless `open N` asking every pool host first, the same as `shell`, so for pool users an unanswering host stops opening a local sandbox (the reviewer calls it a departure from "as it does today", for pool users only).
- F7 and F8 stand as recorded.

**Still owed regardless of this round.** Plan Task 8 on the engineer's host settles criteria 1, 6 and 8: the real attach, the single window load, the nested Remote-SSH URI, the label read on attach, the title, the trust prompt. The verdict below clears the code and the documentation; it does not claim the attach works on a real VS Code. The note recorded in `close.md` (a stale `~/codeo/codeo-container.sh` answers `open` with its usage line) is for `/codeo:triage`.

**Verdict: clear — forward to `/codeo:close`.**

### Round 6 — 2026-12-14

Graded base: 99749b5352eabced2107ee9198e5a605a68d2536

Graded head: `5df597f` (24 files changed against `origin/main`, excluding `.codeo/`). `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0), so there is no `Behind:` line. The base moved since round 5: #381 (`99749b5`) merged and `/codeo:close` sent the branch back as `close.md` round 3, "base moved", naming `.devcontainer/README.md`, `docs/setting-up.md`, `docs/troubleshooting.md` and `templates/containers.manifest`; `/codeo:implement` round 6 merged `main` (`2ec2444`) with no conflict. Those four files are re-checked below. Role guard exit 0, lock verified. `overlap.sh 379` printed nothing (exit 0); `overlap.sh --outside 379` printed nothing (exit 0). `scope.sh origin/main HEAD` printed `suite.shell=true`. The `qc/invariants-extra` and `qc/wiki-rules` overlay points exit 3 (none), and there is no invariants file, environment or wiki module.

**Build.** The `shell` suite's `build` is `true`: exit 0. `bash scripts/containers.sh --check` exit 0. `bash tools/shellcheck.sh` exit 0.

**Suite.** `bash tests/run.sh` exit 0: `all cases passed`. The `wiki-fingerprint` timing case (F7) passed.

**The four files #381 changed, re-checked.** The reviewer confirmed every line `99749b5` added to `.devcontainer/README.md`, `docs/setting-up.md`, `docs/troubleshooting.md` and `templates/containers.manifest` is present at `HEAD`, `codeo-serve.sh` is identical to `main`'s, and the manifest differs from `main`'s only for the three files this branch changes (`codeo` 96→98, `codeo-container.sh` 33→37, `codeo.1` 40→42), with every other stamp and hash equal. None of the sentences round 4 removed has come back.

**Acceptance criteria.**

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | `open <N>` / `home` opens VS Code at the clone folder, no second reload, locally and from Remote-SSH | `open_attaches_at_the_clone_folder`, `open_over_ssh_names_the_host_in_the_uri`; the attach URI is the documented nested `attached-container+<hex>@ssh-remote+<host>` form; a real attach and a single window load are not visible here | not yet checkable — needs plan Task 8 on the engineer's host |
| 2 | starts a stopped container; refuses another owner as `shell` does; `--override` | `open_starts_a_stopped_container_first`, `open_of_another_owners_container_is_refused`, `open_override_is_recorded_before_the_launch` | met |
| 3 | sbx sandbox as today | `t_open_sandbox_is_unchanged`, `t_open_sandbox_without_a_flag_asks_for_the_login_as_before` (F6 recorded) | met |
| 4 | remote pool host: one line, not supported, nothing changed | `t_open_pool_host_is_not_supported` | met |
| 5 | no VS Code CLI: fallback message, non-zero exit | `open_without_a_vscode_cli_prints_the_fallback_and_exits_1`, `open_over_ssh_with_no_vscode_cli_prints_the_fallback_not_the_host_demand` | met |
| 6 | after attaching, extensions install and settings apply | the label carries them (7); `Google.google-antigravity` exists on the Marketplace and Open VSX (the reviewer checked); that an attach reads the label is not visible here | not yet checkable — needs plan Task 8 |
| 7 | the image carries `devcontainer.metadata` with `remoteUser`, `workspaceFolder`, extensions, settings | `build_adds_the_devcontainer_metadata_label`, `devcontainer_metadata_filter_builds_the_label` | met |
| 8 | the `codeo` window title set once VS Code attaches | `open_writes_the_window_title_in_the_container` (the `codeo open` path, written before the launch); the label's `postAttachCommand` covers later attaches; a hand attach is not visible here | not yet checkable — `codeo open` path met; hand attach needs plan Task 8 |
| 9 | Workspace Trust unchanged | `no_workspace_trust_setting_in_devcontainer_json`; no trust key in the diff | met |
| 10 | `containers.sh --check` and `bash tests/run.sh` pass, with new tests for the five areas | `--check` exit 0; `tests/run.sh` exit 0 (`all cases passed`); new cases for each area | met |

**Documentation.** Every page that mentions `codeo open` was read against `cmd_open` in `codeo` and `codeo-container.sh`. None says anything untrue; the gaps are all omissions, recorded as F22, F23, F25, F26 and F27 below. No wiki module.

**Review (Claude, Opus, independent).** It found no critical or important defect. Strengths: `cmd_open` follows `cmd_shell` (argument parsing, home short-circuit, override validation, pool check before the login and `detect_kind`); `ready_container` is the one front half of `shell` and `open` (owner gate, override record, start, host record); `check_ssh_host` runs before anything is started or recorded; the label is built by the image's own `jq`, every failure is one note, and it is added before `cleanup_export`; no Workspace Trust setting exists. Its assessment was "With fixes", on small documentation gaps only; none blocks the feature.

**Findings.**

- F25 — non-blocking, `/codeo:implement`'s. `docs/troubleshooting.md:94` lists the `pool:` refusal prefix for `rm <N>` and `shell <N>` only; `open <N>` without `--sandbox` asks the pool first too (`local_has` calls `owner_raw`, `codeo-pool.sh:510`), so its refusal can carry `pool:`.
- F26 — non-blocking, `/codeo:implement`'s. `.devcontainer/README.md:569` (the host record) says `codeo home` and `codeo shell home|<N>` write a late record into a container that has none; container `open` does the same through `ensure_record` in `ready_container` (`codeo-container.sh:909`) and is not named.
- F27 — non-blocking, `/codeo:implement`'s. The pool lookup's message (`codeo` help ~line 427) and the README text that quotes it (`.devcontainer/README.md:549`) name `shell|rm|done … --sandbox` and not `open`, which `--sandbox` also lets past the lookup.
- F28 — non-blocking, `/codeo:triage`'s. `codeo-container.sh open`, run directly in an SSH session with `code` on `PATH` and no `CODEO_SSH_HOST`, reports the missing host before a usage error for a malformed call such as `open abc` (exit 1, not 2); `codeo` validates first, so only direct script use is affected.
- F22 and F23 stand as recorded in round 4 (the README opening paragraph, the man page and the help name only `/workspaces/codeo-<N>`, not `/workspaces/codeo-home`; the `Docker is not available` lists omit `open home`).
- F6 stands: flagless `open N` asks every pool host first, as `shell` does; an unanswering pool host stops opening a local sandbox, for pool users only.
- F24, F14, F21, F7 and F8 stand as recorded.

**Still owed regardless of this round.** Plan Task 8 on the engineer's host settles criteria 1, 6 and 8 (the real attach, the single window load, the nested Remote-SSH URI, the label read on attach, the title, the trust prompt). This verdict clears the code and the documentation; it does not claim the attach works on a real VS Code. The `close.md` note about a stale `~/codeo/codeo-container.sh` is for `/codeo:triage`.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-14 — round 1: back to /codeo:implement (F1 blocking) · cost: codeo 1.1.1 · 33m · opus-5-5 433k in + 3.1M cached / 23k out · sonnet-5-5 46k in + 2.4M cached / 9k out · time: model 23m01s · tools 10m18s · network 0m00s · engineer 0m00s · idle 0m00s · wall 33m19s · on linux-x86_64
- 2026-12-14 — round 2: back to /codeo:implement (F10, F11 blocking) · cost: codeo 1.1.1 · 23m · opus-5-5 309k in + 3M cached / 22k out · sonnet-5-5 33k in + 903k cached / 6k out · time: model 16m47s · tools 5m50s · network 0m00s · engineer 0m00s · idle 0m00s · wall 22m37s · on linux-x86_64
- 2026-12-14 — round 3: back to /codeo:plan (F17 blocking, plan's; F16 blocking, implement's) · cost: codeo 1.1.1 · 18m · opus-5-5 425k in + 3.8M cached / 24k out · sonnet-5-5 36k in + 2.1M cached / 7k out · time: model 12m13s · tools 5m19s · network 0m00s · engineer 0m16s · idle 0m00s · wall 17m48s · on linux-x86_64
- 2026-12-14 — round 4: clear, forward to /codeo:close · cost: codeo 1.1.1 · 24m · opus-5-5 320k in + 4M cached / 24k out · sonnet-5-5 205k in + 1.6M cached / 6k out · time: model 22m29s · tools 1m42s · network 0m00s · engineer 0m00s · idle 0m00s · wall 24m11s · on linux-x86_64
- 2026-12-14 — round 5: clear, forward to /codeo:close · cost: codeo 1.1.1 · 10m · opus-5-5 436k in + 3.5M cached / 23k out · sonnet-5-5 31k in + 1.3M cached / 5k out · time: model 9m55s · tools 0m31s · network 0m00s · engineer 0m00s · idle 0m00s · wall 10m26s · on linux-x86_64
- 2026-12-14 — round 6: clear, forward to /codeo:close · cost: codeo 1.1.1 · 9m · opus-5-5 297k in + 3.2M cached / 18k out · sonnet-5-5 184k in + 830k cached / 5k out · time: model 8m37s · tools 0m31s · network 0m00s · engineer 0m00s · idle 0m00s · wall 9m08s · on linux-x86_64
