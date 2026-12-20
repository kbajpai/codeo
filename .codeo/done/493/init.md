# Issue #493 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/493 |
| Branch | `fix/493-fix-three-behaviour-defects-left` |
| Owner | kbajpai |
| Updated | 2026-12-20 |

## Where this stands

Branch `fix/493-fix-three-behaviour-defects-left` cut off `main` at `aef151a811c35b7d830273675a2e4663e7637a3c`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-20 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/493 — Fix three behaviour defects left by the per-user gate-mode switch (relative XDG_CONFIG_HOME, user-file error path, gate watch restart) |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/493-fix-three-behaviour-defects-left` off `main` at `aef151a` |
| Board | Ready → In progress |

**Problem.** Three defects left by #489's per-user gate-mode switch (merged as #492): (1) `gate_user_file` in `lib/gate-user.sh` uses a relative `XDG_CONFIG_HOME` as given, so `config set mode local` writes `./rel/codeo/gate.json` inside the checkout (the XDG spec says ignore it); related, `config set` replaces a symlinked `gate.json` with a regular file, and the docs' "0700 directory" holds only when `codeo/` was newly created. (2) A hand-edited invalid user value (`"mode":"bogus"`) is reported as `gate.mode must be …` without naming the user file. (3) A running `codeo gate watch` reads its settings once and keeps its old mode after `config unset mode` or a `.codeo/config.json` edit; `docs/gate.md` does not say to restart it.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With `XDG_CONFIG_HOME=rel`, `codeo gate config set mode local` writes nothing under `./rel` and the file lands under `$HOME/.config/codeo/`.
- [ ] `config set` on a symlinked `gate.json` leaves the symlink in place or refuses with a message.
- [ ] A user layer with `"mode":"bogus"` makes `doctor` and `gate` name the user file's path in the error.
- [ ] After `config unset mode` (and after a `.codeo/config.json` mode edit), a running `gate watch` either merges in the new mode or `docs/gate.md` says to restart it; the chosen behaviour is tested or documented.
- [ ] The docs' directory-permission statement matches the code when `codeo/` already exists.
- [ ] `bash tests/run.sh` shows no new failure beyond the known container-only `review.test.sh` case.

**Out of scope.** The documentation wording and test-strength leftovers from #489 (filed separately); changes to which keys are per-user, or to the layering rules; the doctor behaviour gaps in #491 and the documentation leftovers in #490.

**Open at intake.** None.

## Log

- 2026-12-20 — initialized: branch fix/493-fix-three-behaviour-defects-left off main at aef151a811c35b7d830273675a2e4663e7637a3c · cost: codeo 1.4.0 · 1m · sonnet-5-5 61k in + 410k cached / 4k out · time: model 0m22s · tools 0m01s · network 0m16s · engineer 0m00s · idle 0m00s · wall 0m39s · on linux-x86_64
