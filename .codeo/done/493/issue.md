# Issue #493 — issue

| | |
|---|---|
| Updated | 2026-12-19 |

## Where this stands

Delegated by `/codeo:triage` (run 2026-12-19.kbajpai.3, Q1; engineer answered *file it*). Draft below awaits approval at the review gate. No question is open.

## Questions

None.

## Notes

Proposed: title "Fix three behaviour defects left by the per-user gate-mode switch (relative XDG_CONFIG_HOME, user-file error path, gate watch restart)"; no Issue Type; labels `bug`, `priority: medium` (rubric: medium, limited effect and a workaround). F2 reproduced in a throwaway clone (`./rel/codeo/gate.json` created, `git status` shows `?? rel/`); symlink and 0700 cases and F6, F9 are quoted from the QC dossier, not re-run. agy not asked for.

## Outcome

Filed as #493, approved by the engineer at the review gate.

## Log

- 2026-12-19 — draft written

## Draft body

### Description

Three defects in the per-user gate-mode switch that #489 added (merged as #492), recorded as non-blocking in its QC round 1 and never filed:

1. **A relative `XDG_CONFIG_HOME` is used as given.** `lib/gate-user.sh` `gate_user_file` takes `${XDG_CONFIG_HOME}` without checking that it is absolute; the XDG Base Directory spec says a relative value is ignored. Reproduced on `main` at `545109a2` in a throwaway clone: `XDG_CONFIG_HOME=rel bash scripts/gate.sh config set mode local` exits 0 and creates `./rel/codeo/gate.json` inside the checkout, and `git status` then shows `?? rel/`. Two related cases from the QC round, not re-run here: `config set` replaces a symlinked `gate.json` with a regular file, and the docs' "0700 directory" holds only when `codeo/` was newly created.
2. **An invalid hand-edited user value does not name the user file.** A user layer holding `"mode":"bogus"` is reported as `gate.mode must be "github" or "local", not "bogus"`, so the person looks in `.codeo/config.json`. `config set` validates, so only a hand edit reaches this.
3. **A running `codeo gate watch` keeps its old mode.** It reads its settings once, so after `config unset mode`, or an edit of `.codeo/config.json`, it keeps merging in local mode until restarted. `docs/gate.md` presents `config unset mode` as the way back and does not mention restarting `watch`.

### Motivation / Context

The user layer is meant to be the one place a person's mode lives, outside any checkout. Defect 1 can put a settings file inside a checkout, where it is one `git add -A` from a commit. Defect 3 leaves a gatekeeper merging in the mode the person just switched away from, with nothing saying so. Defect 2 only costs a search for the right file.

### Key Requirements

- A relative `XDG_CONFIG_HOME` is ignored (falling back to `$HOME/.config`), as the XDG spec says; nothing is written under a relative path.
- `config set` does not silently replace a symlinked `gate.json` with a regular file: it either follows the link or refuses and says why.
- The documented directory permissions are what is actually created, including when `codeo/` already exists, or the docs state the real condition.
- A bad value in the user layer is reported with the path of the user file it came from.
- A running `gate watch` either notices a change of the effective mode or the docs say it must be restarted; the way back (`config unset mode`) is documented with whichever applies.
- Each behaviour above is covered by a test in the existing gate-user and doctor test files.

### Acceptance Criteria

- [ ] With `XDG_CONFIG_HOME=rel`, `codeo gate config set mode local` writes nothing under `./rel` and the file lands under `$HOME/.config/codeo/`.
- [ ] `config set` on a symlinked `gate.json` leaves the symlink in place or refuses with a message.
- [ ] A user layer with `"mode":"bogus"` makes `doctor` and `gate` name the user file's path in the error.
- [ ] After `config unset mode` (and after a `.codeo/config.json` mode edit), a running `gate watch` either merges in the new mode or `docs/gate.md` says to restart it; the chosen behaviour is tested or documented.
- [ ] The docs' directory-permission statement matches the code when `codeo/` already exists.
- [ ] `bash tests/run.sh` shows no new failure beyond the known container-only `review.test.sh` case.

### Out of Scope

- The documentation wording and test-strength leftovers from #489 (filed separately).
- Changes to which keys are per-user, or to the layering rules.
- The doctor behaviour gaps in #491 and the documentation leftovers in #490.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- Surfaced in `.codeo/done/489/qc.md` round 1 (F2, F6, F9); #489 merged as #492.
- Code: `lib/gate-user.sh` (`gate_user_file`), `scripts/gate.sh`, `scripts/doctor.sh`; docs: `docs/gate.md`.
- Found by `/codeo:triage`, run `2026-12-19.kbajpai.3`, Q1.
- 2026-12-19 — filed #493
