# Issue #787 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/787 |
| Branch | `fix/787-fix-doctor-codeo-doctor-codeo` |
| Owner | kbajpai |
| Updated | 2027-01-02 |

## Where this stands

Initialized on `fix/787-fix-doctor-codeo-doctor-codeo` off `main` at `5b5d2b819ee8413cbdfe953999395581780851eb`. Ready for `/codeo:plan` in the issue's container.

## Questions

None.

## Notes

- 2027-01-02 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/787 — fix(doctor): codeo doctor and codeo meta can report the wrong thing in edge cases |
| State | open · labels `bug`, `priority: medium` |
| Branch | `fix/787-fix-doctor-codeo-doctor-codeo` off `main` at `5b5d2b819ee8413cbdfe953999395581780851eb` |
| Board | Ready → In progress |

**Problem.** `codeo doctor` and `codeo meta` can report misleading or wrong results in six edge cases: the `tools` row flags suite command arguments as missing tools and omits advisory-only missing tools when required ones fail; `codeo-cli` drops prerelease suffixes and ignores `codeo --version` exit status; `codeo doctor` and `codeo release` resolve a relative `CODEO_ROOT` after changing into the project directory; `meta` uses a narrower `ANTIGRAVITY_*` check than `lib/engine.sh`, silently falls back to `claude` on an invalid `CODEO_HOST_MODE`, and uses a greedy `sed` fallback for the plugin version without `jq`. Each row or field that cannot be established should say so, host detection must align with `lib/engine.sh`, and host commands must remain Bash 3.2 and BSD safe.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] The `tools` row does not flag a suite command's argument as a missing tool, and lists advisory-only missing tools when it also fails on a required one.
- [ ] A prerelease version is shown as such, and a failing `codeo --version` is not reported as a pass.
- [ ] A relative `CODEO_ROOT` resolves against the directory the command was run in, for `codeo doctor` and `codeo release`.
- [ ] meta detects `agy` from the same variables as `lib/engine.sh`, reports an invalid `CODEO_HOST_MODE`, and reads the right version without `jq`.
- [ ] Tests cover each case.

**Out of scope.**
- The wording and test polish from the same two reviews.

**Open at intake.** None.

## Log

- 2027-01-02 — initialized: branch fix/787-fix-doctor-codeo-doctor-codeo off main at 5b5d2b819ee8413cbdfe953999395581780851eb · cost: codeo 1.14.1 · 2m · gemini-4-neon-high 90k in + 677k cached / 12k out · time: model 0m23s · tools 1m10s · network 0m35s · engineer 0m00s · idle 0m00s · wall 2m08s · on linux-x86_64
