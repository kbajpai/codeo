# Issue #785 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/785 |
| Branch | `fix/785-fix-pool-callers-worker-s` |
| Owner | kbajpai |
| Updated | 2027-01-02 |

## Where this stands

Initialized on `fix/785-fix-pool-callers-worker-s` off `main` at `5b5d2b819ee8413cbdfe953999395581780851eb`. Ready for `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2027-01-02 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/785 — fix(pool): the callers of a worker's codeo look in different places |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/785-fix-pool-callers-worker-s` off `main` at `5b5d2b819ee8413cbdfe953999395581780851eb` |
| Board | Ready → In progress |

**Problem.** The callers in `codeo` that invoke a pool worker's `codeo` over SSH (`codeo update`, the behind-version hint after a plain update, and `codeo-pool.sh` commands `list`, `issue`, `shell`, `open`, `rm`) search different sets of directories (`serve.conf` `path=`, login `PATH`, and `~/.local/bin`, `/opt/homebrew/bin`, `/usr/local/bin`). As a result, a worker updated by `codeo update` can fail to run under pool commands, produce spurious `could not check pool worker` notes, or stay reported as behind when two installs exist. Every caller needs one lookup order (`path=` directories, then login `PATH`, then install directories), with the current-limitation docs updated and Bash 3.2 / BSD safety preserved.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A worker whose only `codeo` is in an install directory outside its login `PATH` can be used by `codeo list`, `issue`, `shell`, `open` and `rm` from the controller.
- [ ] A worker whose only `codeo` is in a `path=` directory is version-checked by the behind hint, with no `could not check` note.
- [ ] On a worker with two installs, the behind hint reports the version of the `codeo` that a pool update updates.
- [ ] Tests cover each of the three cases.

**Out of scope.**
- What a pool update itself does; `path=` handling for a real run was settled in #768.
- A shell function or alias named `codeo` in a worker's profile, which still wins for `codeo-pool.sh`.

**Open at intake.** None.

## Log

- 2027-01-02 — initialized: branch fix/785-fix-pool-callers-worker-s off main at 5b5d2b819ee8413cbdfe953999395581780851eb · cost: codeo 1.14.1 · 1m · gemini-4-neon-high 73k in + 221k cached / 7k out · time: model 0m17s · tools 0m33s · network 0m15s · engineer 0m00s · idle 0m00s · wall 1m05s · on linux-x86_64
