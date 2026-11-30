# Issue #249 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/249 |
| Branch | `feat/249-add-python-this-repo-s` |
| Updated | 2026-11-30 |

## Where this stands

Round 1 written: the build and the full suite pass and criteria 1-4 are met, but F1 is blocking. The sentence the issue's fifth criterion asked for lists directories and leaves out committed scripts that run, and the plan dictated that list. Verdict: back to `/codeo:plan`.

## Questions


### Q1 — What did Task 5 print on your host?

**Why it matters:** criterion 1 ("After rebuilding the container, `python3 --version` succeeds as the `dev` user") can only be proved by building the image. This container has no Docker. The plan settles it with Task 5, three commands run on your host against the pushed branch (`e0ff6ea` or later). The run you pasted earlier was made before Tasks 1-4 were pushed, and it printed `exec: "python3": executable file not found in $PATH`. That is the "before" state, not the proof. A verdict cannot rest on a criterion nobody has observed.
**Options:** paste the output of `docker run --rm codeo-249-proof python3 --version`, built with `docker build -t codeo-249-proof https://github.com/kbajpai/codeo.git#feat/249-add-python-this-repo-s:.devcontainer` · say it is to be read after the merge, and the round records criterion 1 as `not yet checkable` (the verdict is then not clear).
**My recommendation:** paste the output. Expected: one line starting `Python 3.`.

**Answer:**
**Answer:**
Task 5 run on the engineer's host, pasted 2026-11-30, against the pushed branch: `docker build -t codeo-249-proof https://github.com/kbajpai/codeo.git#feat/249-add-python-this-repo-s:.devcontainer` finished (step 5/7, the toolchain `RUN`, was rebuilt in 8.7 s, not cached); `docker run --rm codeo-249-proof python3 --version` printed `Python 3.14.4`; `docker rmi codeo-249-proof` removed the image. The image's user is `dev`, so criterion 1 is met.

### Q2 — Is the list in the new CONTRIBUTING.md rule meant to be exhaustive? (F1's severity)

**Why it matters:** the review's one Important finding (F1, below) is that `CONTRIBUTING.md:9` reads "The files this repository commits that run (`scripts/`, `lib/`, `hooks/`, `tools/`, `templates/`, `install.sh` and `tests/`) are plain bash". That list leaves out committed scripts that run. I confirmed they exist: `.devcontainer/scripts/*.sh` (8 files), `.devcontainer/codeo`, `.devcontainer/codeo-container.sh`, `codeo-host.sh` and `codeo-track.sh`, `.sbx/codeo-sandbox.sh` and `.claude/hooks/session-start.sh`. The `.devcontainer/` scripts run in the very container that now has Python. The list also calls all of `templates/` plain bash, although it holds a Dockerfile, JSON and Markdown. The text follows the plan exactly: Task 3 and the plan's Global Constraints name that list. So the finding belongs to `/codeo:plan`. Its severity depends on what the list was meant to do, which the diff cannot show:
- if the rule means "every committed script", the parenthesis narrows it by accident, and the one sentence the issue asked for is untrue as written (blocking);
- if the list was meant only as examples, the rule holds and the wording is polish (non-blocking).
**Options:**
- A. Blocking: the rule is meant to cover every committed script. Back to `/codeo:plan` for a round that rewrites Task 3's sentence (for example "Every script this repository commits, its tests included, is plain bash and does not require Python…", with no directory list). Then a short `/codeo:implement` round and QC again.
- B. Non-blocking: the list is illustrative. The verdict can be clear, and F1 is recorded for `/codeo:triage`.
**My recommendation:** A. The rule is the deliverable of the issue's fifth criterion, and the scripts it leaves out are the ones most exposed to Python.

**Answer:**
A — blocking: the rule is meant to cover every committed script. (Engineer, 2026-11-30: "A".) Back to `/codeo:plan`.
## Notes

## Outcome

### Round 1 — 2026-11-30

Graded base: 0d9592f25c560b4080a61926cadc03aefca4f75a

- `sync-main.sh --abort-on-conflict` printed `sync-main: the branch already contains origin/main` (exit 0). There are no `also changed on main:` lines and no `Behind:` line.
- `overlap.sh 249` printed nothing (exit 0). `overlap.sh --outside 249` printed nothing (exit 0), so the branch stays inside its footprint.
- `git diff origin/main...HEAD --stat` shows 10 files, 413 insertions and 2 deletions. The product change is `.devcontainer/Dockerfile` (3), `tests/containers.test.sh` (13), `docs/container-templates.md` (2), `CONTRIBUTING.md` (4) and `changelog.d/249.md` (new). The rest is the dossier and the plan.
- `scope.sh origin/main HEAD` printed `scope: suite shell needed for unclassified paths` and `suite.shell=true`. No environment is configured, so there is no `deploy=` line, and step 9 does not apply.
- Build: the `shell` suite's build is `true`, which exits 0.
- Suite: `bash tests/run.sh` exited 0 after 138 s and ended `all cases passed`, with 0 lines starting `FAIL`. `bash tests/run.sh containers` ended `all cases passed`.
- Overlay points `invariants-extra` and `wiki-rules` are not defined (exit 3). `.invariants` is unset.


**Documentation check.** The plan names `docs/container-templates.md` and `CONTRIBUTING.md`, and both changed. Neither says "now", gives an issue number or tells a history. `.devcontainer/README.md:308` ("The Dockerfile has no language runtime") was left alone on purpose by the plan, because it is addressed to adopters of the template. That is non-blocking and recorded as F3.

**Findings** (independent review on opus, plus this pass).
- **F1 — blocking; `/codeo:plan`'s.** `CONTRIBUTING.md:9`: the parenthetical list of what stays plain bash leaves out `.devcontainer/scripts/*.sh`, the `.devcontainer/codeo*` launchers, `.sbx/codeo-sandbox.sh` and `.claude/hooks/session-start.sh`. It also calls all of `templates/` plain bash. The root cause is the plan: Task 3 and the Global Constraints give that list, and the text follows it.
- **F2 — non-blocking; `/codeo:plan`'s.** `docs/container-templates.md:121`: "codeo's own container does exactly that" is not literally true. The example is a separate `RUN` line, while codeo adds `python3` to its existing shellcheck `RUN`. The plan's Task 2 dictated the sentence.
- **F3 — non-blocking; `/codeo:plan`'s.** `.devcontainer/README.md:308` says the Dockerfile has no language runtime, which is no longer literally true for this repository's own image. The plan chose not to touch it.
- **F4 — non-blocking; `/codeo:implement`'s.** `tests/containers.test.sh`: `grep -qw python3` also matches `python3-minimal`, which the plan rejected. It only matters if the install line changes.
- **F5 — non-blocking; `/codeo:implement`'s.** `CONTRIBUTING.md:9`: "only so a session can make a bulk edit, so a session may use it" uses "so" twice. This is wording only.


**Criteria.**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | After rebuilding the container, `python3 --version` succeeds as the `dev` user | met — the image built from the pushed branch printed `Python 3.14.4` | the engineer's host, Q1 (command and output in the answer); `.devcontainer/Dockerfile:43` |
| 2 | The `.devcontainer/Dockerfile` change sits only between the "Project toolchain" markers | met | `git diff origin/main...HEAD -- .devcontainer/Dockerfile` (lines 39 and 43); `codeos_dockerfile_equals_the_template_outside_the_toolchain_section` |
| 3 | `templates/containers/.devcontainer/Dockerfile` and the sbx image are unchanged | met | `git diff 0d9592f..HEAD --stat -- templates .sbx` is empty; `codeos_toolchain_installs_python3_and_the_template_names_no_python` |
| 4 | `docs/container-templates.md` suggests adding Python in the project toolchain section as an example | met | `docs/container-templates.md:121` |
| 5 | `CONTRIBUTING.md` states that committed code and tests stay plain bash and do not require Python | met in words, but F1 makes the sentence untrue as written: its list leaves out committed scripts that run | `CONTRIBUTING.md:9` |

**Routing.** F1 is the one blocking finding, and it is the plan's: the code does what Task 3 says, and Task 3's list is what is wrong. The next `/codeo:plan` round should reword that sentence so the rule covers every committed script, and may fold in F2's wording at `docs/container-templates.md:121` while it is there. F3-F5 are non-blocking and are left for `/codeo:triage`; F4 and F5 also could be picked up in the same implement round at the engineer's choice. The pull request waits for QC's next clear round, and no lease is held (no shared environment is configured).

**Verdict: back to `/codeo:plan`.**

## Log

- 2026-11-30 — Q1-Q2 raised · cost: 4m · opus-5-5 245k in + 1.3M cached / 13k out
- 2026-11-30 — Q1-Q2 answered; round 1 written, verdict: back to /codeo:plan · cost: 7m · opus-5-5 249k in + 1.5M cached / 14k out · sonnet-5-5 195k in + 466k cached / 2k out
