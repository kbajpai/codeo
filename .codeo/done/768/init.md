# Issue #768 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/768 |
| Branch | `fix/768-fix-update-codeo-update-stops` |
| Owner | kbajpai |
| Updated | 2027-01-01 |

## Where this stands

Initialized branch `fix/768-fix-update-codeo-update-stops` off `origin/main` at `9f8567eaca3ac71cd20282d8c3de12e9ae2557c6`, claimed `#768`, and handed off to `/codeo:plan`.

## Questions

None.

## Notes

- 2027-01-01 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/768 — fix(update): codeo update stops silently when gh cannot answer, and the #757 leftovers |
| State | open · labels `bug`, `documentation`, `priority: medium` |
| Branch | `fix/768-fix-update-codeo-update-stops` off `main` at `9f8567eaca3ac71cd20282d8c3de12e9ae2557c6` |
| Board | Ready → In progress |

**Problem.** `codeo update` exits 1 silently on a host with a running home container when `gh` cannot resolve the caller's login (`upd_find_running_home` calls `need_login` which exits 1 instead of returning failure), skipping host plugin update and `CODEO_HOME_CLONE` sync (and breaking `--check`). In addition, six leftovers from #757 QC (F17–F21, F23) remain: `path=` lookup mismatch on real worker updates vs `--check`, `-q` documentation wording on controller failed-step notes, bare `codeo` fallback invoking a function/alias when no file exists, documenting that updating a controller runs old code for workers until re-run, `~/.bash_logout` altering failed-update reasons after `|| exit`, and missing notes when `CODEO_HOME_CLONE` is missing or lacks `home-sync.sh`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] With a running home container and a `gh` that cannot answer, `codeo update` still runs the host plugin update and the `CODEO_HOME_CLONE` sync, prints one note that the home container was not synced and why, and exits 0 when nothing else failed.
- [ ] In the same state, `codeo update --check` exits 100 when something would change and 0 when nothing would.
- [ ] A controller updating such a worker counts it as updated or unchanged and shows the note, under `-q` too.
- [ ] A worker whose only `codeo` is in a `path=` directory of its `serve.conf` is updated by a real run, as `--check` reports.
- [ ] A worker with no `codeo` file, only a shell function or alias of that name, is reported as `codeo not found on its PATH`, and the function or alias is not run.
- [ ] A worker's `~/.bash_logout` does not change the reason reported for a failed update.
- [ ] A `CODEO_HOME_CLONE` that is missing, or has no `home-sync.sh`, gives a note that reaches the controller, under `-q` too.
- [ ] `docs/updating.md` and `codeo.1` say what `-q` still prints on a controller, and that the update which installs a new `codeo` on the controller runs the old code for the workers.
- [ ] Automated tests cover each changed behaviour.

**Out of scope.** The worker reporting changes in #757 themselves; workers on older releases; finding pre-hash home containers in `codeo go` (#761).

**Open at intake.** None.

## Log

- 2027-01-01 — initialized: branch fix/768-fix-update-codeo-update-stops off main at 9f8567eaca3ac71cd20282d8c3de12e9ae2557c6 · cost: codeo 1.15.0 · 20m · gemini-4-neon-high 273k in + 5.7M cached / 21k out · time: model 5m23s · tools 1m42s · network 2m17s · engineer 9m00s · idle 1m17s · wall 19m39s · on unrecorded
