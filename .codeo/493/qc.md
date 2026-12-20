# Issue #493 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/493 |
| Branch | `fix/493-fix-three-behaviour-defects-left` |
| Owner | kbajpai |
| Updated | 2026-12-20 |

## Where this stands

Round 1 done: the build and the whole `shell` suite were run, every acceptance criterion is met, and agy's review (asked for with `agy`) found no blocking issue. Verdict: clear, forward to `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-20 — engine cue `agy`: agy alone reviewed, no Claude reviewer was dispatched. agy was sent `criteria.md` (792 bytes), `diff.patch` (43281 bytes) and `description.txt` (147 bytes), 44220 bytes in all; `repoContext` is false, so no repository tree went with it. The engineer's `agy` words were taken as the go-ahead to send.
- 2026-12-20 — will be filed as its own issue, from the home checkout with `/codeo:issue`: the `codeo` command's help text (`.devcontainer/codeo` line 448), its man page (`.devcontainer/codeo.1` lines 329-330) and `.devcontainer/README.md` line 276 still describe the user file as "under `XDG_CONFIG_HOME`, else `~/.config`" without saying a relative value is ignored; they sit in #499's footprint, so they wait for it. Also from implement's notes: `config show` prints `file=…` and earlier keys before it fails on a later bad key.

## Outcome

### Round 1 — 2026-12-20

Graded base: aef151a811c35b7d830273675a2e4663e7637a3c

The branch already contained `origin/main` (`sync-main: the branch already contains origin/main`), so there is no `Behind:` line. `overlap.sh 493` printed nothing; `overlap.sh --outside 493` printed nothing (every changed path is inside the plan's footprint).

**Scope.** `bash scripts/scope.sh origin/main HEAD` printed:

```
scope: suite shell needed for unclassified paths:
  .codeo/493/implement.md
  .codeo/493/init.md
  .codeo/493/issue.md
  .codeo/493/plan.md
  changelog.d/493.md
suite.shell=true
```

No `deploy=` line: no shared environment is configured, so there is no environment step.

**Build.** The `shell` suite's build command is `true`: exit 0.

**Suite.** `bash tests/run.sh` (the suite's whole test command):

```
=== FAIL: review.test.sh
FAIL: run_repo_context_fails_closed_when_a_header_file_cannot_be_removed — exit: want [15] got [127]
1 case(s) failed
failed: review.test.sh
```

The one failure is the known container-only `review.test.sh` case; every other test file passed.

#### Acceptance criteria

| # | Criterion | Settled by | Verdict |
|---|---|---|---|
| 1 | With `XDG_CONFIG_HOME=rel`, `config set mode local` writes nothing under `./rel`; the file lands under `$HOME/.config/codeo/` | `lib/gate-user.sh` `gate_user_file` (`[[ $base == /* ]] || base=`); test `t_a_relative_xdg_config_home_is_ignored` (`rel`, `./x`, empty, and no HOME → rc 2) | met |
| 2 | `config set` on a symlinked `gate.json` leaves the link or refuses with a message | `_gate_user_refuse_link`, called before the structure check in set and unset; tests `t_config_set_refuses_a_symlinked_user_file`, `t_config_unset_refuses_a_symlinked_user_file`, `t_a_dangling_symlink_is_refused_not_ignored` | met |
| 3 | A user layer with `"mode":"bogus"` makes `doctor` and `gate` name the user file | `_gate_user_value` prefixes `user settings <file>:`; `gate_layer` and doctor's `config get mode` surface it unchanged; tests `t_an_invalid_user_value_is_reported_like_a_repository_one`, `t_every_per_user_key_is_checked_on_read_and_names_the_file`, `doctor_gate_user_bad_value_names_the_user_file` | met |
| 4 | After `config unset mode` (and a `.codeo/config.json` mode edit), a running `gate watch` merges in the new mode or the docs say to restart; tested or documented | `cmd_watch` re-resolves settings in the parent shell each cycle and exits 2; tests `t_watch_stops_with_exit_2_when_the_user_unsets_the_mode`, `…_when_the_repository_mode_changes`, `…_when_a_setting_becomes_invalid`; `docs/gate.md` `watch` row | met |
| 5 | The docs' directory-permission statement matches the code when `codeo/` already exists | `docs/gate.md`: "`codeo/` is created with mode `0700` when it does not exist, and an existing directory keeps its mode"; `_gate_user_write` is `umask 077` + `mkdir -p`, which never changes an existing directory's mode | met |
| 6 | `bash tests/run.sh` shows no new failure beyond the known container-only `review.test.sh` case | the suite output above: one failing case, the known one | met |

#### Documentation

`docs/gate.md` is the one page the behaviour moves, and the diff updates it: the per-user section (absolute-only `XDG_CONFIG_HOME`, `0600` file and `0700` new directory, symlink refusal, bad stored value reported with the file and repaired by `unset`/`set`), the command table (`config get` added, `watch` row). It carries no issue number and no history wording. `changelog.d/493.md` has the changelog header lines of `changelog.d/500.md`. The plan says the other pages stay as they are; F4 records the one gap in them. No diagram was touched.

#### Review — agy

Run: `bash scripts/review.sh run qc …`, exit 0. agy's summary: all acceptance criteria are met by the diff, no blocking issue; it could not run the suite (read-only review).

- F1 — non-blocking, `/codeo:implement`'s, source: agy. `tests/gate.test.sh:1084` (`t_watch_stops_with_exit_2_when_a_setting_becomes_invalid`) uses GNU `sed -i`, which BSD sed on macOS rejects without a backup suffix; the neighbouring test uses `jq … > file.new && mv`. Checked here: the line is as agy quotes; the gate is Linux-only for running (`docs/gate.md`), so the case passes where the gate runs, but the project keeps its tests bash-3.2-portable elsewhere.
- F2 — non-blocking, `/codeo:implement`'s, source: agy. `t_watch_follows_a_changed_setting_without_stopping` confirms only that `watch` kept running and that the change persisted, not that the running `watch` adopted the new `prReview`. The plan names it as a guard against over-stopping, which it is.

#### Findings from this pass

- F3 — non-blocking, `/codeo:implement`'s. `scripts/gate.sh:11` (header) still reads `${XDG_CONFIG_HOME:-/home/dev/.config}`, which no longer states the rule for a relative value. Implement's outcome already lists it as deferred.
- F4 — non-blocking, `/codeo:plan`'s. `.devcontainer/codeo` line 448, `.devcontainer/codeo.1` lines 329-330 and `.devcontainer/README.md` line 276 say the user file is under `XDG_CONFIG_HOME`, else `~/.config`; with a relative value now ignored they are incomplete, not wrong. The plan named only `docs/gate.md` and left these deliberately (they sit in #499's footprint); promised under `## Notes` for a later issue.

No blocking finding. No issue was filed by this pass.

**Routing.** The build is clean, the suite shows only the known failure, every criterion is met, and no finding is blocking. No shared environment is configured, so there is no lease to release.

**Verdict: clear — forward to `/codeo:close`.**

## Log

- 2026-12-20 — round 1: clear, agy reviewed · cost: codeo 1.4.0 · 16m · opus-5-5 267k in + 1.7M cached / 3k out · sonnet-5-5 39k in + 1.4M cached / 5k out · agy 27k in + 12k cached / 25k out (24k thinking, 2m45s, 1 run) · time: model 16m02s · tools 0m13s · network 0m02s · engineer 0m00s · idle 0m00s · wall 16m17s · on linux-x86_64
