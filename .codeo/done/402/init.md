# Issue #402 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/402 |
| Branch | `feat/402-install-codeo-host-command-man` |
| Owner | kbajpai |
| Updated | 2026-12-15 |

## Where this stands

Branch `feat/402-install-codeo-host-command-man` cut off `main` at `e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-15 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/402 — Install the codeo host command, man page and completions in install.sh |
| State | open · labels `enhancement`, `priority: medium` |
| Branch | `feat/402-install-codeo-host-command-man` off `main` at `e10ce4b` |
| Board | Ready → In progress |

**Problem.** Installing codeo on a fresh host takes two unrelated steps: `install.sh` (plugins only, and it refuses to run without host `claude` and `jq`) and then a long `curl` one-liner from `docs/quickstart.md` that installs `~/.local/bin/codeo`, its man page and completions from `main` with no `SHA256SUMS` check. Hosts that only run `codeo home` or serve as pool workers need just the CLI. `install.sh` should install the CLI, man page, completions and, when `claude` is present, the plugins, in one command, with `--cli-only` and `--plugin-only` modes, `--version` applying to both, and verification against the release's `SHA256SUMS`.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] On a host with `claude` installed, `install.sh` installs `~/.local/bin/codeo`, `~/.local/share/man/man1/codeo.1`, bash/zsh completions, and the `codeo` + `superpowers` plugins at the same release tag, verified against `SHA256SUMS`.
- [ ] `install.sh --cli-only` succeeds on a host without `claude` or `jq`, installing `codeo`, `codeo.1`, and completions.
- [ ] On a host without `claude`, a plain `install.sh` run installs the CLI, man page, and completions and prints one note explaining that host Claude plugins were skipped.
- [ ] `install.sh --plugin-only` installs only the Claude plugins and writes nothing to `~/.local/bin` or `~/.local/share`.
- [ ] A `SHA256SUMS` mismatch (or non-404 sums fetch failure) fails non-zero and leaves existing installed files unchanged.
- [ ] Re-running `install.sh` at the same version is a no-op and exits 0.
- [ ] `docs/quickstart.md` and `docs/installing.md` use `install.sh` as the single install command, and `tests/install.test.sh` + `bash tests/run.sh` pass cleanly.

**Out of scope.** Automatically editing `~/.bashrc`, `~/.bash_profile` or `~/.zshrc`. Installing system prerequisites (`bash`, `flock`, `docker`, `gh`, `claude`). Changing `codeo update`'s behaviour (tracked separately in #406).

**Open at intake.** Whether `install.sh` should also pre-populate the helper scripts (`codeo-container.sh`, etc.) in the runtime directory, or keep lazy download / `codeo update`. `/codeo:plan` settles it.

## Log

- 2026-12-15 — initialized: branch feat/402-install-codeo-host-command-man off main at e10ce4b16df58fef6877f1fee7ebb7bd1cb210ad · cost: codeo 1.1.1 · 0m · sonnet-5-5 22k in + 299k cached / 913 out · time: model 0m06s · tools 0m05s · network 0m00s · engineer 0m00s · idle 0m00s · wall 0m11s · on linux-x86_64
