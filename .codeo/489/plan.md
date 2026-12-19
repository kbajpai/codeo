# Issue #489 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/489 |
| Branch | `feat/489-support-reversible-per-user-switch` |
| Updated | 2026-12-19 |

## Where this stands

Exploration is done and seven questions are open (Q1-Q7). Nothing is drafted past them. Each answer changes the shape of the plan: where the per-user setting lives, how it is changed, which keys it covers, what doctor skips, how two modes share one pull request, whether this repository's own committed config moves, and what `codeo gate settings` prints.

What exploration found, so the questions make sense:

- `gate.*` is resolved in one place in `scripts/gate.sh` (`gate_settings`, line 58); the only override today is `CODEO_GATE_MAC_HOST`. `codeo_cfg` (`lib/env.sh`) reads only the committed `.codeo/config.json`; there is no layering, no `*.local.*` file and no `git config codeo.*` anywhere.
- `scripts/doctor.sh` reads `gate.mode` itself with a raw `jq` (line 197) and skips the seven `ruleset` rows when it is `local` (line 662). It asks `gate.sh settings` for the Mac values only. A per-user mode has to reach that line, or doctor and the gate would disagree.
- The gate posts no commit status and no check run; it only comments, relabels and runs `gh pr merge`. So in `local` mode it cannot satisfy a ruleset's required checks; GitHub CI still reports them on every pull request, because the workflows are untouched.
- The `ready-to-merge` label is shared by everyone, and the gate lock is per clone.
- This repository commits `gate.mode: "local"`, so every checkout (CONTRIBUTING.md line 77) prints doctor's `gate` row, and a stock macOS checkout fails it.
- `codeo gate settings` prints five exact lines that `tests/gate.test.sh` and doctor's `sed` depend on.
- New env vars need a docs mention (`tests/env-docs.test.sh`); a new committed key needs `lib/config-keys.tsv`, the `lib/env.sh` header, a `docs/configuration.md` row and `known_keys` in `tests/readme.test.sh`; any edit to `.devcontainer/codeo` or its template needs `scripts/containers.sh --stamp`, and the man page in both copies.

## Questions

### Q1 — Where does the per-user setting live?

**Why it matters:** it decides the file or mechanism every later task writes and reads, whether `setup.sh` and existing projects' `.codeo/.gitignore` must change, and what "per user" means for someone with several clones, issue containers and a Mac.
**Options:**
- **A user-level file, keyed by repository (recommended).** `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate.json`, with one object per `<owner>/<name>`. It is per person per machine and applies to every clone of the repository on that machine. It is never inside the repository, so no `.gitignore` change and nothing to commit by accident, and the PR under test cannot see it. Reversing it is deleting a key. On a fresh issue container the file is absent, so the container starts from the repository default; the plan documents that.
- **A per-clone untracked file** in `$(git rev-parse --git-common-dir)/codeo/`. Also never committed and needs no `.gitignore`, and it sits beside the gate's existing state directory. But it is per clone, not per person: each new clone or issue container starts over.
- **`git config` (`codeo.gate.mode` and so on).** No new file format, and the user picks the scope (`--local` or `--global`). But `--global` is not keyed by repository, so one setting would apply to every codeo project on the machine, and the test fixtures already isolate global git config.

In every option the environment variables stay as a one-run override on top, with `CODEO_GATE_MAC_HOST` kept as is (new ones, if any, are named in Q3 and documented).

**Answer:**
Option 1 — user-level file `${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate.json`, keyed by lowercase `<owner>/<name>`. (Answered in the conversation, 2026-12-19.)

### Q2 — How does a user switch, and switch back?

**Why it matters:** "switch" is an acceptance criterion, and the choice decides whether `.devcontainer/codeo`, its template, both man pages and the template stamps are edited (a heavier change and a stale `SHA256SUMS` until release) or only `scripts/gate.sh`.
**Options:**
- **A generic command (recommended).** `codeo gate config set <key> <value>`, `codeo gate config unset <key>` and `codeo gate config show`, writing the file from Q1 and validating a value with the same rules `gate_settings` uses. Switching to local is `set mode local`; switching back is `unset mode` (fall back to the repository default) or `set mode github`. It covers the macOS keys too.
- **A `mode` shortcut only.** `codeo gate mode github|local|default`. Smaller, but the Mac host and mode are then edited by hand.
- **No command, document the file.** Smallest change, but the "reversible switch" is a text edit and the validation is only seen on the next gate run.

**Answer:**
Option 1 — `codeo gate config set <key> <value>`, `unset <key>`, and `show`. (Answered in the conversation.)

### Q3 — Which keys can a user override?

**Why it matters:** each key overridden per user is a validated setting, a doc row, a test and a possible environment variable. `queueLabel` is the odd one: it names a label on the pull request that every gatekeeper and every contributor sees, so a per-user value would make two users disagree about which pull requests are queued.
**Options:**
- **`mode`, `macHost`, `macMode`, `prReview` (recommended); `queueLabel` stays repository-wide.** `prReview` is included because `advisory` or `required` sends the trial tree to Google; that consent should be a person's own, not inherited from the repository.
- **`mode`, `macHost` and `macMode` only.** `prReview` stays repository-wide, and its default `off` applies to everyone unless the repository changes it.
- **All five.** Including `queueLabel`.

New per-key environment variables (`CODEO_GATE_MODE` and so on) are not planned in any option, since the file plus `CODEO_GATE_MAC_HOST` cover a one-run override today; say if you want them.

**Answer:**
Option 1 — `mode`, `macHost`, `macMode`, and `prReview` per user; `queueLabel` stays repo-wide. The reply left "Also add `CODEO_GATE_MODE` as a one-run env override" as an offer to be added or not; read as: **no new env vars** (my reading, stated in the plan; say so if `CODEO_GATE_MODE` is wanted). (Answered in the conversation.)

### Q4 — Which ruleset checks does doctor still run for a user in `local` mode?

**Why it matters:** today a `local` mode makes doctor print all seven `ruleset` rows as `not checked, gate.mode is local` and skip the ruleset API calls (`scripts/doctor.sh:212-217`, `662-664`). Some rows (`ruleset-branches`, `ruleset-claims`, `ruleset-bypass`, `ruleset-review`, `ruleset-tags`) describe protection of the repository that matters to the GitHub-CI user too, whatever mode the person running doctor is in. But a repository on GitHub Free has no rulesets, so reading them would turn into failures there.
**Options:**
- **Keep today's behaviour per user (recommended).** The effective mode decides: `local` skips all seven rows, `github` runs them. Backward compatible, `docs/troubleshooting.md`'s wording stays true, and no new failure appears for a local user. The over-wide skip is real; I would file it separately with `/codeo:issue` rather than widen this plan.
- **Skip only `ruleset`** (the required-checks row, which the gate cannot satisfy) and run the other six in every mode. Narrower, but a `local` user on a plan without rulesets gets failures, and the doctor tests and docs for those rows change.
- **Skip by the repository default, not the user's choice.** A user who switches to `local` in a repository whose default is `github` still gets the ruleset rows. Keeps doctor identical for everyone on the repository, but a person who really has no rulesets cannot silence it.

Either way doctor learns the effective mode from `gate.sh settings` rather than reading `.gate.mode` itself.

**Answer:**
Option 1 — keep today's behavior based on the effective mode, and file the over-wide ruleset skip as a separate follow-up issue. (Answered in the conversation.)

### Q5 — How do a `local` user and a `github` user share one pull request?

**Why it matters:** the plan has to say what the documentation promises. As built, GitHub CI keeps running for every pull request (the workflows stay), the gatekeeper merges whichever labelled pull request it picks up, and the label is shared. A `github`-mode user who applies `ready-to-merge` hands the pull request to any `local` gatekeeper; a pull request nobody labelled is merged by hand under the ruleset as before. The gate's `gh pr merge` also only succeeds once GitHub has the required checks (or the merging account may bypass), so a `local` user in this repository still waits on CI.
**Options:**
- **No new rule; document it (recommended).** The label is the explicit opt-in to a gatekeeper; `github` users do not apply it and merge by hand. The docs say that in plain words, with the per-clone lock and the required-checks point. A test proves a `github`-mode `run`, `next` and `watch` still refuse and `--dry-run` and `status` work for either user.
- **Make the gate skip pull requests not authored by its own user.** A gatekeeper then only merges its own pull requests. That changes the queue semantics (a maintainer could no longer queue a contributor's pull request) and is closer to the redesign the issue puts out of scope.
- **Add a per-user opt-in label.** Needs `queueLabel` per user (Q3, third option) and more moving parts.

**Answer:**
Option 1 — no new rule; document the `ready-to-merge` opt-in, the per-clone lock, and the GitHub required-checks coexistence behavior. (Answered in the conversation.)

### Q6 — Does this repository's own committed `gate` block change in this issue?

**Why it matters:** `.codeo/config.json` commits `gate.mode: "local"`, which is why every container and every macOS checkout prints doctor's `gate` row (CONTRIBUTING.md line 77). It is owned by `@kbajpai` under CODEOWNERS and the live gatekeeper relies on it. Changing it before the switch has shipped would move every user at once, which is the thing this issue removes.
**Options:**
- **Leave the committed block unchanged (recommended).** The switch ships as a pure addition (the backward-compatibility criterion). Once it is released, moving the default to `github` and each gatekeeper opting in is a one-line follow-up, which I would file with `/codeo:issue` and not do here.
- **Change the default to `github` in this issue,** and write the gatekeeper's `local` setting to your user file in the same change. It fixes the macOS and container noise at once, but the live gatekeeper is `github` for everyone the moment it merges.

**Answer:**
Option 1 — leave this repo's committed `.codeo/config.json` unchanged in #489; move the default to `github` in a follow-up once the switch has shipped and the gatekeeper has opted in locally. (Answered in the conversation.)

### Q7 — What does `codeo gate settings` show, and does it say where a value came from?

**Why it matters:** the output is five exact lines that `tests/gate.test.sh` (`t_settings_defaults`) and doctor's `sed` parse, and the issue wants `settings`, `status` and doctor to "reflect the active user's selected mode". Someone who has switched needs to see why they are in `local` mode when the repository says `github`, or the reverse.
**Options:**
- **Keep the five lines exactly; add the source under a flag (recommended).** `codeo gate settings --sources` appends one line per key, `mode=local (user)` and so on, and `status` prints the source beside each value it already shows. Nothing that parses `settings` today changes.
- **Print the source on every `settings` line.** Simpler to read, but it breaks the pinned output, doctor's parsing and their tests, and changes what every caller sees.
- **No source output.** `show` from Q2's command is then the only way to see what is overridden, and `settings` stays as is.

**Answer:**
Option 1 — keep the five exact lines in `codeo gate settings`, add `--sources`, and show the source beside each value in `codeo gate status`. (Answered in the conversation.)

## Notes

- 2026-12-19 — the plan will be one pull request under `docs/plans/` (a scoped, executable body of work) with a `**Spec:**` line only if Q1 or Q5 turn out to need a standing reference page; none is assumed.
- 2026-12-19 — planned documentation tasks, whatever the answers: `docs/gate.md` (a new section on switching modes, switching back and concurrent use, a Mermaid sequence of the precedence order, and the rewritten "Turning off the GitHub workflows" section, which currently tells users to disable workflows globally; plus the trust-model paragraph at line 110), `docs/configuration.md` (the `gate.*` rows and a note on the user layer), `docs/troubleshooting.md` (the `**gate.**` entry and the seven `ruleset` rows), `docs/skills.md` (the doctor section; its wording is pinned by `doctor_gate_docs_name_the_row`), `CONTRIBUTING.md` (the local merge queue paragraph), and `changelog.d/489.md`.
- 2026-12-19 — constraints that hold whatever the answers: the repository's committed `gate.*` values stay the fallback; the gate trusts only the gatekeeper's own settings, never the pull request's (`docs/gate.md` line 110), and `review_prepare` copies the config into the trial tree, so it needs to copy the merged view; `.github/workflows/` and the rulesets are not touched; `tests/run.sh` unsets `CODEO_*`, so tests supply the user file through an isolated `XDG_CONFIG_HOME`; no `SHA256SUMS` edit (`tools/release.sh prepare` writes it).
- 2026-12-19 — exploration was delegated to a read-only Explore subagent on sonnet; its two load-bearing claims (`gate_settings` at `scripts/gate.sh:58` and doctor's skip at `scripts/doctor.sh:197` and `662`) were re-read here and hold. Its inference that a `github` user's label would be picked up by a `local` gatekeeper is from reading `gate.sh`, not from running it.

### Footprint

```
files:      lib/gate-user.sh, lib/env.sh, scripts/gate.sh, scripts/doctor.sh, tests/gate-user.test.sh, tests/run.sh, tests/fixtures/doctor-lib.sh, tests/doctor-3.test.sh, tests/codeo-help.test.sh, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/README.md, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers.manifest, docs/gate.md, docs/configuration.md, docs/troubleshooting.md, docs/skills.md, docs/release-checklist.md, docs/plans/2026-12-19-per-user-gate-mode-switch-489.md, CONTRIBUTING.md, changelog.d/489.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-19 — Q1-Q7 raised · cost: codeo 1.4.0 · 4m · fable-5-2 70k in + 690k cached / 4k out · sonnet-5-5 254k in + 2.7M cached / 27k out · time: model 3m52s · tools 0m04s · network 0m00s · engineer 0m00s · idle 0m00s · wall 3m56s · on linux-x86_64
