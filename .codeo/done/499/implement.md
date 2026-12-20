# Issue #499 — implement

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/499 |
| Branch | `feat/499-enhance-codeo-list-codeo-ls` |
| Owner | kbajpai |
| Updated | 2026-12-20 |

## Where this stands

Round 2, finished. The conflict with `origin/main` that `/codeo:qc` round 1 stopped on is resolved and committed (`b033d1a`); the gates pass on the merged tree. `/codeo:qc` grades it next, from step 0.

## Questions

None. The plan settled the design (Q1-Q8 in `plan.md`), and no question came up while building.

## Notes

- **Overlap with #500** (`proceed and coordinate`, `plan.md` Q7/Q8): this branch changes `cmd_list`, `list_*` helpers, `short_usage` and `help_text` in `templates/containers/.devcontainer/codeo`; it never touches `cmd_go`. Whichever of the two merges second re-runs `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force`. `SHA256SUMS` is untouched (release time only).
- **Gates run by the implement step on the final tree (`dca73a3`):** `bash tools/man-embed.sh --check` exit 0; `bash scripts/containers.sh --check` exit 0; `bash tools/shellcheck.sh` exit 0; `bash tests/mac-check.sh` "suites ok (214s)", exit 0. These are recorded as evidence of the build, not as grading: the full suite and the criteria are `/codeo:qc`'s.
- **`bash tests/run.sh` on the final tree: one failing case, not caused by this branch.** `review.test.sh › run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` reports `exit: want [15] got [127]`. The same case fails identically on a clean checkout of `origin/main` in this container (run alone, `bash tests/run.sh '^review.test'`): `command -v rm` resolves to the container's rm-guard wrapper (`/workspaces/.claude/rm-guard/<id>/rm`), which the test's `rm` shim then execs and gets 127. This branch changes neither `tests/review.test.sh` nor `scripts/review.sh`. Every other suite passed. `/codeo:qc` should expect that one failure here and judge it against `origin/main`.
- **Deferred minors** (recorded in the ledger, none blocks the criteria):
  - A container that vanishes between `docker ps` and `docker inspect` makes `list` exit 1 with a "could not list docker containers" warning; the rows still print.
  - `printf '%-*s'` pads by bytes or characters per locale; `docker exec` into a hung container has no timeout (the plan asks for no timers).
  - Under `LC_ALL=C` the C1 code point U+009B is not stripped by `list_clean`, so a UTF-8 terminal started under a C locale could still read it as CSI. One-line follow-up: strip `$'\xc2'[$'\x80'-$'\x9f']` as well.
  - `docker inspect` output is split on TAB, so a TAB inside an owner/repo/kind label (set by codeo at creation, not by the agent) would shift later fields in the `labels:`/`mounts:` detail lines.
  - No test for control characters in a sandbox clone's branch; `warn_listing` prints docker/sbx stderr raw (host-origin, not agent-writable); one new test comment is 122 columns.
  - Test gaps listed per task in the ledger: stopped/paused home row; stopped-container and prefix-lookalike orphan volumes; failing `docker stats`/`volume inspect` keeping exit 0; a whitelist (not deny-list) in `t_list_verbose_changes_nothing`; an explicit assertion that dispatch has `list | ls) cmd_list`.

## Outcome

### Round 1 — 2026-12-20

**Built** (plan tasks 1-7, each implemented by a fresh sonnet subagent, task-reviewed, fix rounds where the review found something; one whole-branch review on sonnet followed by one fix wave and scoped re-reviews):

1. Task 1 — aligned table for `codeo list` (`list_table`, `list_probe`, `list_row`, `list_split`): header always, `ISSUE  KIND  NAME  WORKSPACE  STATE  UP/AGE  TREE  BRANCH`, one batched `docker inspect` matched by name, one `docker exec` per running container for branch, `clean`/`dirty` and unpushed count; the single `no issue containers or sandboxes` line kept for the empty case; ownership filtering, legacy `unowned` and partial-failure exit status `1` kept. `print_sorted` removed. (`1cf0266`, fix `76a7f5c`)
2. Task 2 — the caller's own `home` container shown first. (`9ce8255`)
3. Task 3 — shared row builder (`224e747`), then `--verbose` / `--full`: IMAGE, FRESH (`image-check.sh` through `docker exec`), RESOURCES (one `docker stats --no-stream`), LOCK (`.codeo/active`), `labels:` and `mounts:` detail lines, a stopped container's `codeo.branch` volume label. Read-only, never starts anything. (`511417a`)
4. Task 4 — caller's orphaned workspace volumes listed under `--verbose` only. (`349b9de`)
5. Task 5 — `codeo ls`: dispatch alias, overview row, `codeo help ls` page, completions for bash and zsh, `codeo.1`. (`8475bf1`)
6. Task 6 — documentation. (`0f99eaf`, fix `7b415c0`)
7. Task 7 — the gates: `man-embed.sh --check`, `containers.sh --check`, `shellcheck.sh` and `mac-check.sh`. The `t_ls_help_forms` flake handled in the final fix wave appeared in the first full `bash tests/run.sh` run, not in these.
8. Final whole-branch review → fix wave (`8b8563a`, `08cc0bd`, `dca73a3`), each followed by a scoped re-review that came back addressed with no Critical or Important finding.

**Documentation pages changed:** `.devcontainer/README.md`, `.sbx/README.md`, `docs/quickstart.md`, `changelog.d/499.md`, the `list` and `ls` help pages, and `codeo.1` (template and render). `docs/plans/2026-12-19-codeo-ls-richer-list-499.md` is the plan and was not edited.

**Build result:** suite `shell`, build command `true`: exit 0. Rendered files are in step with their templates: `man-embed.sh --check`, `containers.sh --check` and `tools/shellcheck.sh` exit 0; `tests/mac-check.sh` passes.

**Deviations from the plan, and why:**

- **`.sbx/README.md:78`** is updated as well as the plan's line 45, because the sandbox row's description there also changed.
- **`IMAGE-AGE` dropped** from `--verbose`. `FRESH` (`image-check.sh` match / mismatch / unverifiable on running containers) and `IMAGE` carry what the engineer asked for in Q2.
- **A sandbox row's TREE is always `-`** (Q5 said `git status --no-optional-locks` inside the one `docker exec` per running container; the plan also had the host run `status` and `rev-list` in a sandbox's clone). That host read was removed in `08cc0bd`: the clone is writable by the sandbox, and `git status` runs repo-configured `filter.<name>.clean` commands and `core.fsmonitor`, so a compromised sandbox could execute on the host on every `codeo list` (reproduced by the reviewer). A sandbox's BRANCH is still read from the clone with `rev-parse` and `branch --show-current`, which run nothing from the clone's config. Cost if wrong: sandboxes never show clean/dirty. If the criterion "branch/working-tree state" is read as covering sandboxes' working-tree state, that is the gap: getting it back needs a read made inside the sandbox.
- **`short_usage` fixed** (not in the plan): it piped `help_text` into `sed … q`, so under `pipefail` an early-exiting `sed` could make the writer die of SIGPIPE and the `SYNOPSIS` line was thrown away (`codeo ls --nope` printed the generic usage 32 times in 300 under load). It now captures the page and parses it from a here-string. The regression test `t_ls_usage_survives_a_early_reader` is timing-dependent: it can pass on an idle machine even without the fix.
- **Control characters are stripped** (`list_clean`, `dca73a3`) from every string that originates in a container or a sandbox clone before it enters a table cell. `.codeo/active` is agent-writable, so escape sequences and TABs in it could otherwise reach the terminal or shift columns. Not in the plan.

**Decisions made without asking** (ledger `Ruling:` lines):

- The `git` test stub dispatches by subcommand (`branch`, `status`, `rev-list`) so the probe's separate git calls can be told apart.
- No host `git status` / `rev-list` in a sandbox clone (above).
- Parked: C1 code points under `LC_ALL=C` (above); one-line follow-up.

Nothing in this round uses the shared environment: no `Deployed revision:`.

### Round 2 — 2026-12-20

(send-back from qc.md round 1)

**Finding F1 (merge conflict with `origin/main`) held:** `bash scripts/sync-main.sh` merged `origin/main` (`aef151a`, #500) and conflicted in `.devcontainer/codeo`, `templates/containers/.devcontainer/codeo` and `templates/containers.manifest`, as qc reported.

**What was resolved, and how:** the conflict was only the stamp and hash lines, in all three files (`# codeo-template: 156` against `136`; the manifest's `156 7f34…` against `136 ed81…`). Everything else in the template merged cleanly: #500's change to `cmd_go` (a denied run that pushed a branch is now a note, one that pushed none stops at init without the sign-out hint) sits beside this branch's `cmd_list`, `short_usage` and `help_text` work, and `.devcontainer/README.md` merged without a conflict. The markers were removed by taking one side, and the stamp, the rendered `.devcontainer/codeo` and the manifest were then regenerated with `bash tools/man-embed.sh && bash scripts/containers.sh --stamp && bash scripts/containers.sh --force` (the stamp is now 157). No line of either side's code was edited by hand. `SHA256SUMS` is untouched.

**Checks after the merge** (the tree is `b033d1a`):

- `bash tools/man-embed.sh --check`, `bash scripts/containers.sh --check` and `bash tools/shellcheck.sh`: exit 0.
- `bash tests/run.sh codeo-command codeo-help manpage completion man-embed template-manifest containers cmd-mode pipefail-safe env-docs readme links quickstart changelog devcontainer`: all cases passed. `bash tests/run.sh codeo-command-go-done-serve` (#500's test, now running against this branch's `codeo`): all cases passed.
- `bash tests/mac-check.sh`: `suites ok (167s)`, exit 0.
- `bash tests/run.sh` (whole suite): one failing case, the same one as in round 1 and not caused by this branch: `review.test.sh › run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` (`exit: want [15] got [127]`), which fails identically on a clean `origin/main` here because `rm` resolves to the container's rm-guard wrapper. Every other suite passed.
- `bash scripts/overlap.sh 499` and `overlap.sh --outside 499`: nothing printed, exit 0.
- Build (suite `shell`, build command `true`): exit 0.

No documentation page, test or code changed in this round beyond the merge itself. No `Deployed revision:`: this round used no shared environment.

## Log

- 2026-12-20 — implemented: 7 tasks, build passes, final review and fix wave clean · cost: codeo 1.4.0 · 219m · opus-5-5 308k in + 347k cached / 1k out · sonnet-5-5 1.7M in + 43M cached / 307k out · time: model 162m10s · tools 8m46s · network 0m03s · engineer 47m46s · idle 0m00s · wall 218m45s · on linux-x86_64
- 2026-12-20 — round 2: merged origin/main (#500), resolved the stamp conflict in 3 files and re-rendered · cost: codeo 1.4.0 · 29m · sonnet-5-5 26k in + 2.6M cached / 7k out · time: model 2m37s · tools 5m59s · network 0m00s · engineer 20m06s · idle 0m00s · wall 28m42s · on linux-x86_64
