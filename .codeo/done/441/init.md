# Issue #441 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/441 |
| Branch | `fix/441-close-tools-pins-sh-check` |
| Owner | kbajpai |
| Updated | 2026-12-20 |

## Where this stands

Branch `fix/441-close-tools-pins-sh-check` cut off `main` at `408712eb242449959c6a344776155dff91b38a4f`, claimed and pushed. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container.

## Questions

None.

## Notes

- 2026-12-20 — approved in advance by the command that started this run

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/441 — Close the tools/pins.sh check lint gaps left by #391 (F29-F33 and minors) |
| State | open · labels `bug`, `priority: low` |
| Branch | `fix/441-close-tools-pins-sh-check` off `main` at `408712e` |
| Board | Ready → In progress |

**Problem.** `tools/pins.sh check` has lint gaps recorded as non-blocking in #391's QC round 6 and `implement.md`. F29 is the only one with teeth: `check && x || true && y` passes, so under `sh` a failed checksum is swallowed and `y` runs on the unverified file (the shipped Dockerfiles are not affected). F30–F32 are false refusals that fail closed (`2>&1` after an `apt-get install`, a `;` inside a later `if … fi` or `{ a; b; }`, a `(` glued to the check's `echo`). The rest are header omissions (F33) and minor misses (F27, F28, F8 and deferred minors from `implement.md`).

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] A fixture for `check && x || true && y` fails the check, and a fixture for the shipped agy shape passes it.
- [ ] Each of F30, F31 and F32 has a fixture that passes, or a header line that names it.
- [ ] The `tools/pins.sh` header lists `ONBUILD RUN` and the ungrouped `|| x && y` case if they remain unseen.
- [ ] `bash tests/run.sh pins image-verify` passes.

**Out of scope.** The shasum fallback (#398) and the example Dockerfile (#392). Turning the lint into a shell parser.

**Open at intake.** None. Related issues touching the same file and naming none of these items: #392, #398.

## Log

- 2026-12-20 — initialized: branch fix/441-close-tools-pins-sh-check off main at 408712eb242449959c6a344776155dff91b38a4f · cost: codeo 1.4.0 · 0m · sonnet-5-5 23k in + 199k cached / 2k out · time: model 0m11s · tools 0m00s · network 0m07s · engineer 0m00s · idle 0m00s · wall 0m18s · on linux-x86_64
