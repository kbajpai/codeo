# Release v1.4.0 and Enable the Local Gate Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship codeo v1.4.0 from `main` as it stands (`dd60da4` at planning), make `kbajpai/codeo` run `codeo gate` in `local` mode with the Mac Studio (`studio.lan`) as an `advisory` macOS worker, make `README.md` and `docs/` match what v1.4.0 does, and prove the Linux gatekeeper plus Mac path on a real pull request with the installed v1.4.0, while `.github/workflows/` stays as it is.

**Architecture:** Two pull requests, in this order (Q1), as for #467. This branch's PR carries the `gate` block in `.codeo/config.json`, the fragment header fixes, the documentation fixes and the dossier; `/codeo:close` opens it with `Refs #483`, so the issue stays open until Part 2's proofs pass. Once it merges, the release PR comes from `release/v1.4.0`, cut from `origin/main` in a worktree: it carries no dossier and only what `tools/release.sh prepare` writes. `publish`, the merges, the rebuild and the two gate runs on the gatekeeper are the engineer's own actions. The live validation (Q5) uses a throwaway pull request that is closed unmerged.

**Tech Stack:** `bash tests/run.sh` and the single test files under `tests/`, `bash tools/changelog.sh`, `bash tools/pins.sh`, `bash tools/release.sh`, `bash scripts/gate.sh` / `codeo gate`, `bash scripts/doctor.sh`, `git`, `gh`, `jq`, `claude plugin list`.

**Spec:** `.codeo/483/init.md` (`## Outcome`: the nine acceptance criteria); `.codeo/483/plan.md` Q1-Q8 and their answers, and its Notes; `docs/release-checklist.md` steps 6-8; `docs/gate.md`; `docs/plans/2026-12-17-release-v1-3-0-467.md` for the previous release's shape.

```mermaid
flowchart LR
  T1[1 Shared state] --> T2[2 gate config]
  T2 --> T3[3 queue label]
  T3 --> T4[4-9 doc fixes]
  T4 --> T10[10 gate.md + CONTRIBUTING]
  T10 --> T11[11 suite + release rehearsal]
  T11 --> C[/codeo:qc, /codeo:close: PR merges/]
  C --> T12[12 pins, prepare, release PR]
  T12 --> T13[13 you merge]
  T13 --> T14[14 you run publish]
  T14 --> T15[15 prove tag and Release]
  T15 --> T16[16 you update, rebuild; prove 1.4.0]
  T16 --> T17[17 throwaway PR]
  T17 --> T18[18 you: doctor, status, dry-run, no-merge]
  T18 --> T19[19 record, close]
```

## Global Constraints

- **Gate and scope.** `inflight.sh --except 483` printed `no other workflow in flight`; no pull request is open. Release contents are `main` as it stands when the release PR opens: #403, #421, #433, #451, #452 and #473; anything merged later ships later. The version is v1.4.0: new behaviour (#403's home-checkout fast-forward, #452's `--replace-command`) and no breaking change (criterion 1, confirmed at planning against the six fragments). Out of scope (issue): waiting for #476 or #482; disabling or removing `.github/workflows/ci.yml` (its `macos` job included) or `qc-verdict.yml`; flipping the repository to private; changing `docs/release-checklist.md` or `tools/release.sh`. Out of scope by Q6: `codeo gate watch`, a systemd timer, merging any pull request through the gate; those are later issues.
- **The `gate` block (Q2-Q4).** `.codeo/config.json` gains exactly `{"mode": "local", "macHost": "studio.lan", "macMode": "advisory", "prReview": "off", "queueLabel": "ready-to-merge"}`. The file is shared by every checkout, so `advisory` is what keeps `/codeo:doctor`'s `gate` row from failing wherever `studio.lan` does not answer (`unverified`, printed as `ok`, `scripts/doctor.sh:926`); `prReview: "off"` sends nothing to Google. Under `advisory` a Mac failure exits 0 with one stderr line `codeo gate: mac (advisory): <kind> (exit <rc>); not blocking`, and a Mac pass prints no such line, so Task 18's proof reads the output, not the exit status alone.
- **`gate.mode: "local"` turns the ruleset checks off in `/codeo:doctor`** for this repository (`scripts/doctor.sh:213`, `:662`): the seven `ruleset` rows print `not checked, gate.mode is local`, and the four rulesets stay active on GitHub. `bash tools/rulesets.sh check` is the ruleset check from now on; Task 10 says so in `CONTRIBUTING.md`. `docs/release-checklist.md` step 5 still names `doctor` for it; that page is out of scope, so that is a promise recorded under `## Notes` of `.codeo/483/implement.md` for `/codeo:triage`, not filed now.
- **Documentation scope (Q7, Q8 A).** Fixed: `docs/setting-up.md` (Task 4), `docs/container-templates.md` (Task 5), `docs/home-checkout.md` and `.devcontainer/README.md` (Task 6), `docs/skills.md` (Task 7), `docs/review-engine.md` (Task 8), `docs/clock.md` (Task 9), `docs/gate.md` and `CONTRIBUTING.md` (Task 10). Left out and recorded as promises under `## Notes` of `implement.md`, not filed now: the two undocumented `install.sh` lines (the replaced-launcher line after `--replace-command`, and the part-way failure line) in `docs/installing.md`; the `triage`/`cleanup`/`issue` overlay sentence in `docs/setting-up.md:101` and `.devcontainer/README.md:422`; the undocumented `usage.sh: the agy runs could not be read` line; the `clock.sh:5` header comment that still says `ISO-8601 UTC`; the release-checklist step 5 above.
- **Documentation moved, by page:** as listed above. No wiki module (`modules` is unset), so no wiki page changes. No flow changes, so no new Mermaid block. The README keeps its one line linking `docs/gate.md`; no host name is written into a product page.
- **Page guards that constrain the edits.** `tests/readme.test.sh`: the README keeps its five `##` headings and stays under 200 lines, every backticked path, link and anchor in the pages it reads (including `docs/gate.md`, `docs/setting-up.md`, `docs/troubleshooting.md`) resolves, `docs/setting-up.md` keeps its `### 1.` `2.` `3.` then `Running on the host` then `Adopting codeo with containers` order and has no prose line starting with a space or tab, and the config-key list names every `gate.*` key. `tests/links.test.sh` reads all live Markdown. `tests/review-docs.test.sh` keeps the `pr` section's phrases `no skill calls` and `the engineer's consent`. A number in prose is the real count, computed by the command in its task.
- **The changelog is edited only through `tools/changelog.sh assemble`** (`CONTRIBUTING.md`): this branch edits fragments only; the release PR deletes `changelog.d/*.md`. `assemble` joins `Shared state:` values with `; `, dropping only a `none`; a test must never need a fragment on a release commit (the audit found none that does).
- **Exclusive resources.** None: no file under `skills/**` or `tests/*-skill.test.sh` is touched. No shared environment is configured (no `Needs lease:` task), and no invariants document is set, so there is nothing to check the plan against beyond the above.
- **Host-run tasks.** Tasks 14, 16 and 18 are marked `Runs on: the engineer's host`; their commands are single neutral commands (no variables, quotes, globs, `~` or `&&`), so no shell question was needed (the lock's `host` is `container`; the gatekeeper's shell is `/bin/bash` 5.3.9, `TZ` unset, shellcheck 0.11.0 equal to the pin, from #473's record). Task 18's two `gate run` commands are plain `codeo gate run <PR#> --dry-run` and `--no-merge`: the config now holds the Mac host, so no variable is set in front.
- **Known sandbox failure.** `tests/review.test.sh` case `run_repo_context_fails_closed_when_a_header_file_cannot_be_removed` fails in this session's container (want exit 15, got 127) because `rm` there is a harness wrapper; it also failed identically in planning's rehearsal of `prepare v1.4.0`, where it was the only failure of the whole suite. It is recorded, not fixed. On the engineer's host the same suite runs in `publish`'s clean clone; a failure there is reported before anything is changed.

## Review Focus

- The assembled `v1.4.0` section must open with `Config schema:` (`publish` refuses it otherwise) and its `Shared state:` line must say `none` (Task 1).
- The `gate` block must not break any test that reads the repository's own config: Task 11 runs the whole suite on the branch and on a prepared copy.
- If `main` moves between the release PR's opening and its merge, `SHA256SUMS` may no longer match a covered file: Task 12 reports the date and the base, Task 14 names the `--commit` form `publish` needs.

---

## Part 1: this branch (graded by `/codeo:qc`)

### Task 1: `Shared state:` reads `none` in the assembled section

**Files:**
- Modify: `changelog.d/451.md`, `452.md`, `473.md` (the line `Shared state: unchanged` becomes `Shared state: none`).

**Why:** planning's rehearsal of `prepare v1.4.0` assembled `Shared state: unchanged; unchanged; unchanged`, because `assemble` drops only a `none` (403 and 421 already say `none`).

- [ ] **Step 1: Failing check.** Run: `d=$(mktemp -d) && cp -r CHANGELOG.md changelog.d tools "$d" && (cd "$d" && bash tools/changelog.sh assemble v1.4.0 2026-12-18 >/dev/null && sed -n 6p CHANGELOG.md | cut -c1-80)`. Expected: `Shared state: unchanged; unchanged; unchanged`.
- [ ] **Step 2: Make the edits.** Only a whole line equal to `Shared state: unchanged` changes; nothing else in the three fragments.
- [ ] **Step 3: Proof.** Repeat Step 1. Expected: `Shared state: none`, and line 5 still starts `Config schema: unchanged`. Run `bash tests/changelog.test.sh`. Expected: ends `all cases passed`.
- [ ] **Step 4: Commit** the three fragments.

### Task 2: The `gate` block in `.codeo/config.json`

**Files:**
- Modify: `.codeo/config.json` (a new top-level `gate` object after `wiki`).

**Text afterwards:** `"gate": { "mode": "local", "macHost": "studio.lan", "macMode": "advisory", "prReview": "off", "queueLabel": "ready-to-merge" }`, in the file's own two-space indentation. `.codeo/config.json` is owned by `/.github/CODEOWNERS`' last matching line (`ruleset-review`), so the pull request needs the engineer's own review anyway.

- [ ] **Step 1: Failing check.** Run: `bash scripts/gate.sh settings`. Expected: `mode=github` first, `macHost=` empty and `macMode=off`.
- [ ] **Step 2: Make the edit.**
- [ ] **Step 3: Proof.** `bash scripts/gate.sh settings` prints exactly `mode=local`, `macHost=studio.lan`, `macMode=advisory`, `prReview=off`, `label=ready-to-merge`, one per line. `jq -e .gate.mode .codeo/config.json` prints `"local"`. `bash scripts/doctor.sh 2>&1 | grep '^ok gate\|^fail gate'` prints one `ok gate:` row (here `studio.lan` does not answer ssh, so its text is the unverified Mac note, not a failure); `bash scripts/doctor.sh` exits 0, or any row failing for a reason that predates this task is named in `implement.md`; the seven `ruleset` rows now read `not checked, gate.mode is local`. `bash tests/readme.test.sh` ends `all cases passed`.
- [ ] **Step 4: Commit.**

### Task 3: The `ready-to-merge` label exists (a GitHub write)

**Interfaces:** Consumes Task 2's `queueLabel`. The label is the only GitHub write this task makes.

- [ ] **Step 1: Failing check.** Run: `gh label list --repo kbajpai/codeo --json name --jq 'map(select(.name == "ready-to-merge")) | length'`. Expected: `0`.
- [ ] **Step 2: Create it.** Run: `gh label create ready-to-merge --repo kbajpai/codeo --description "Queued for codeo gate" --color 0E8A16`.
- [ ] **Step 3: Proof.** Repeat Step 1. Expected: `1`. Nothing to commit.

### Task 4: `docs/setting-up.md` says entering the home container fast-forwards the clone

**Files:**
- Modify: `docs/setting-up.md` (step 6 of the container setup list, at `:102`).

**Text afterwards:** `codeo home --rebuild` keeps an existing clone; entering the home container fast-forwards it when the clone already holds `.devcontainer/scripts/home-sync.sh`; a clone from before that prints one `home: not synced: …` notice, so pull the base branch in it once; the pull brings the files pushed in steps 1, 2 and 5 into a home container that already exists. Take the notice's exact wording from `.devcontainer/scripts/home-sync.sh` and the page's anchor from `docs/home-checkout.md`'s heading; link that page.

- [ ] **Step 1: Failing check.** Run: `grep -c 'and nothing else pulls it' docs/setting-up.md`. Expected: `1`.
- [ ] **Step 2: Make the edit**, reading `.devcontainer/scripts/home-sync.sh` and `docs/home-checkout.md:33-74` first, without breaking the page's numbered-list shape (no prose line starting with a space or tab).
- [ ] **Step 3: Proof.** `grep -c 'and nothing else pulls it' docs/setting-up.md` prints `0`; `grep -c 'home-sync.sh' docs/setting-up.md` prints at least `1`; `bash tests/readme.test.sh` and `bash tests/links.test.sh` each end `all cases passed`.
- [ ] **Step 4: Commit.**

### Task 5: `docs/container-templates.md` lists `home-sync.sh`

**Files:**
- Modify: `docs/container-templates.md` (the bullet at `:58`).

- [ ] **Step 1: Failing check.** Run: `grep -c 'home-sync.sh' docs/container-templates.md`. Expected: `0`.
- [ ] **Step 2: Make the edit.** Add `home-sync.sh` after `home-launch.sh`, then compare the whole list with `grep -o '\.devcontainer/scripts/[a-z-]*\.sh' templates/containers.manifest` and fix any other name that differs.
- [ ] **Step 3: Proof.** `grep -c 'home-sync.sh' docs/container-templates.md` prints `1`; the names in the bullet equal the names the manifest command prints, which `diff` shows with `diff <(grep -o '\.devcontainer/scripts/[a-z-]*\.sh' templates/containers.manifest | sed 's|.*/||' | sort) <(sed -n 58p docs/container-templates.md | grep -o '`[a-z-]*\.sh`' | tr -d '`' | sort)` printing nothing; `bash tests/links.test.sh` ends `all cases passed`.
- [ ] **Step 4: Commit.**

### Task 6: The tracker's redaction list is complete

**Files:**
- Modify: `docs/home-checkout.md` (`:212`), `.devcontainer/README.md` (`:780`).

**Text afterwards:** each list of what `codeo-track.sh` replaces with `<redacted>` also names: the rest of a `Cookie` or `Set-Cookie` line; the value after `api_key`, `api-key`, `apikey`, `password`, `passwd`, `secret`, `secret_key` or `secret_access_key`; and the `code`, `access_token`, `refresh_token`, `id_token` and `key` parameters of a URL query or fragment. Check each against `.devcontainer/codeo-track.sh:206-216` first; where a page's list is long, it may instead point at the full list in `docs/review-engine.md`'s "When agy does not run" section, as `docs/troubleshooting.md:41` does.

- [ ] **Step 1: Failing check.** Run: `grep -c 'Set-Cookie' docs/home-checkout.md .devcontainer/README.md`. Expected: `0` for each.
- [ ] **Step 2: Make the edits.**
- [ ] **Step 3: Proof.** The same `grep -c` prints at least `1` for each file; `bash tests/readme.test.sh` and `bash tests/links.test.sh` each end `all cases passed`.
- [ ] **Step 4: Commit.**

### Task 7: `docs/skills.md` describes the whole `gate` row

**Files:**
- Modify: `docs/skills.md` (the doctor section, `:377`).

**Text afterwards:** after "…and that `setsid` supports `--wait`," the sentence adds that the row also fails when the installed `shellcheck` is not the version `tools/shellcheck.sh --pin` prints (`codeo gate` stops on it with exit 4). Wording is a copy of `docs/gate.md`'s shellcheck bullet and `docs/troubleshooting.md`'s `gate.` entry; check against `scripts/doctor.sh:876-915`.

- [ ] **Step 1: Failing check.** Run: `sed -n 377p docs/skills.md | grep -c 'pin'`. Expected: `0`.
- [ ] **Step 2: Make the edit.**
- [ ] **Step 3: Proof.** The same command prints `1` or more; `bash tests/readme.test.sh` and `bash tests/links.test.sh` each end `all cases passed`.
- [ ] **Step 4: Commit.**

### Task 8: `docs/review-engine.md` names the hyphen spellings

**Files:**
- Modify: `docs/review-engine.md` (`:218`).

**Text afterwards:** `secret_key`/`secret-key` and `secret_access_key`/`secret-access-key`; check against `scripts/review.sh:354-368`.

- [ ] **Step 1: Failing check.** Run: `grep -c 'secret-access-key' docs/review-engine.md`. Expected: `0`.
- [ ] **Step 2: Make the edit.**
- [ ] **Step 3: Proof.** The same command prints `1` or more; `bash tests/review-docs.test.sh` and `bash tests/links.test.sh` each end `all cases passed`.
- [ ] **Step 4: Commit.**

### Task 9: `docs/clock.md` says `--since` takes any ISO-8601 time

**Files:**
- Modify: `docs/clock.md` (`:265`).

**Text afterwards:** `--since <ISO-8601>` (a time with `Z` or a `±HH:MM` offset), the rest of the sentence unchanged; check against `lib/epoch.jq` and `scripts/usage.sh:7`.

- [ ] **Step 1: Failing check.** Run: `grep -c 'since <ISO-8601 UTC>' docs/clock.md`. Expected: `1`.
- [ ] **Step 2: Make the edit.**
- [ ] **Step 3: Proof.** The same command prints `0`; `bash tests/clock-skills.test.sh | tail -1` and `bash tests/links.test.sh | tail -1` end `all cases passed`.
- [ ] **Step 4: Commit.**

### Task 10: `docs/gate.md` and `CONTRIBUTING.md` reflect the Mac setup (Q7)

**Files:**
- Modify: `docs/gate.md` ("First run" and its contents row; "The Mac"), `CONTRIBUTING.md` (after "Shellcheck and the macOS job").

**Text afterwards:**
- `docs/gate.md` "First run" no longer says the Mac path has not been run on a real Mac. It says the first dry-run on a Linux gatekeeper and a real Mac exited 0, what that did not cover (a pull request that merges through the gate, `watch`), and keeps its advice to start with `--dry-run`, then `--no-merge`, with `TZ` unset and the shellcheck pin check. The contents row for it reads "What has been run on real hardware, and what has not".
- `docs/gate.md` "The Mac" gains a short list, "Setting up the Mac": Homebrew bash 4.3 or later on `PATH`; `git`; the gatekeeper's public key in the Mac's `authorized_keys`; `ssh -o BatchMode=yes <host> true` answers from the gatekeeper without a prompt; the host is set with `gate.macHost` and `/codeo:doctor`'s `gate` row probes it. It names `tests/mac-check.sh` as what runs there, and that with `gate.macMode` `advisory` a Mac failure is noted on stderr and does not stop the merge. No host name of the engineer's is written.
- `CONTRIBUTING.md` gains a short section, "The local merge queue here": this repository sets `gate.mode` to `"local"` with a Mac worker in `advisory` mode and `gate.prReview` `"off"`; `.github/workflows/ci.yml` (its `macos` job included) and `qc-verdict.yml` still run and still decide a merge; under `local` `/codeo:doctor` does not read the rulesets, so `bash tools/rulesets.sh check` is the ruleset check here; a pull request is run through the gate with `codeo gate run <PR#> --dry-run` (and `--no-merge`) on the gatekeeper. Link `docs/gate.md`; no issue numbers.

- [ ] **Step 1: Failing check.** Run: `grep -c 'has not been run on a real Mac' docs/gate.md; grep -c 'local merge queue' CONTRIBUTING.md`. Expected: `1` and `0`.
- [ ] **Step 2: Make the edits**, reading `docs/gate.md`'s sections and `scripts/gate-mac.sh` first (the Mac's requirements are bash 4.3, `git`, an SSH key, as the page's Requirements section says).
- [ ] **Step 3: Proof.** The same two commands print `0` and `1` or more; `bash tests/readme.test.sh`, `bash tests/links.test.sh` and `bash tests/gate.test.sh` each end `all cases passed`.
- [ ] **Step 4: Commit.**

### Task 11: The whole suite, and a dry run of the release commit

**Interfaces:** Consumes Tasks 1-10. Produces: evidence that `publish`'s clean-clone suite will pass with the `gate` block present.

- [ ] **Step 1: Run the suite on the branch.** Run: `bash tests/run.sh | tail -3`. Expected: ends `all cases passed`, except the known sandbox failure in `review.test.sh` (Global Constraints), which is the only failure allowed. Any other failure is fixed or reported.
- [ ] **Step 2: Dry-run the release commit.** In a scratch clone of this branch's tip: `git checkout -b release/v1.4.0`, `bash tools/release.sh prepare v1.4.0`, `git add -A`, commit, then `bash tests/run.sh | tail -3`. Expected: `prepare` exits 0, `sha256sum -c SHA256SUMS` is all `OK`, and the suite ends as in Step 1. Record both results in `implement.md`. (Planning rehearsed `prepare` on `origin/main` before the gate block: exit 0, all `OK`, and the suite's only failure was the sandbox case.)
- [ ] **Step 3: Commit nothing.** Discard the scratch clone. Record the promises named under Global Constraints under `## Notes` of `.codeo/483/implement.md`.

`/codeo:qc` follows, then `/codeo:close` opens this branch's PR with `Refs #483`. The engineer merges it. Part 2 starts from the merged `main`.

---

## Part 2: after this branch has merged

### Task 12: Pins, then prepare the release pull request (agent)

**Interfaces:** Consumes the merged `main`. Produces: PR `<RPR>` from `release/v1.4.0`.

- [ ] **Step 1: Failing check.** Run: `git ls-remote --tags origin v1.4.0`. Expected: no output.
- [ ] **Step 2: Worktree.** Run: `git fetch origin`, then `git worktree add -b release/v1.4.0 ../codeo-483-release origin/main`, and work in that directory.
- [ ] **Step 3: Pins (criterion 3).** Run `bash tools/pins.sh refresh`, then `bash tools/pins.sh check`. Expected: `check` exits 0. Read each `pins:` line; a `CHANGED under the same version` line or a changed `gh` key is read twice, and a key change needs `--accept-key` and the engineer's say. When `git diff` is empty, skip the commit; otherwise `git add templates/containers/.devcontainer/Dockerfile .devcontainer/Dockerfile examples/csharp-angular/.devcontainer/Dockerfile` and `git commit -m "chore: refresh the image pins"`.
- [ ] **Step 4: Prepare.** Run `bash tools/release.sh prepare v1.4.0 --date <the UTC date the PR opens>`. Expected: ends ``release: prepared v1.4.0; review `git diff`, commit, open the pull request``. Then `git add -A`, `git commit -m "release v1.4.0"`, `git push -u origin release/v1.4.0` and open the PR (`SHA256SUMS` may be unchanged or untracked, so `git add -A`, not `git commit -a`).
- [ ] **Step 5: Read the section.** Run: `sed -n '/^## v1.4.0/,/^## v1.3.0/p' CHANGELOG.md | head -8 | cut -c1-240`. Expected: `Config schema: 1 (unchanged)`, `Shared state: none`, and the `Safe to bump mid-workflow:` line carrying #433's step (`containers.sh --force` in each project, then `codeo update` on every host).
- [ ] **Step 6: Proof (criterion 4).** Run: `gh pr view <RPR> --json files --jq '[.files[].path] | sort'` and `gh pr checks <RPR>`. Expected: `.claude-plugin/plugin.json`, `.codeo/config.json`, `.devcontainer/codeo`, `.devcontainer/codeo.1`, `CHANGELOG.md`, `SHA256SUMS`, the two templates, `templates/containers.manifest` and the deleted `changelog.d/*.md`, nothing under `.codeo/483/` or `docs/`; `tests` and `qc-verdict` passing. Check the heading date against `gh pr view <RPR> --json createdAt` and correct a one-day difference on the branch. In the worktree, `jq -r .version .claude-plugin/plugin.json` prints `1.4.0`; `jq -r .plugin.ref .codeo/config.json` prints `v1.4.0`; `jq -r '.plugin.sha // "cleared"' .codeo/config.json` prints `cleared`; `jq -r .gate.mode .codeo/config.json` prints `local` (the gate block survived `prepare`); `sha256sum -c SHA256SUMS` ends all `OK`.

### Task 13: You merge the release PR (wait)

- [ ] **Step 1: Stop and say the PR is waiting for your merge.** The agent does not merge.
- [ ] **Step 2: Once told it is merged (agent):** `gh pr view <RPR> --json state,mergeCommit --jq '[.state, .mergeCommit.oid]'`. Expected: `["MERGED","<40-hex SHA>"]`. Then `git worktree remove ../codeo-483-release`.

### Task 14: You run `publish` (wait)

Runs on: the engineer's host

- [ ] **Step 1: Give the engineer, one at a time:** `bash tools/release.sh publish v1.4.0 --dry-run` and then `bash tools/release.sh publish v1.4.0`. If `origin/main` has moved past the release commit it refuses and names `--commit <sha>`; then the command is `bash tools/release.sh publish v1.4.0 --commit <sha>`. If the merge landed on a `main` that changed a covered file and `publish` refuses over `SHA256SUMS`, the follow-up pull request in `docs/release-checklist.md` step 7 regenerates it first.
- [ ] **Step 2: Expected:** the clean-clone suite passes, the tag is pushed, the Release is created, and the last line is `release: published v1.4.0; SHA256SUMS and every covered file match the published copies`. A failure after the tag is pushed prints its repair command; a pushed tag is never moved. A suite failure in `review.test.sh` is reported with its output before anything is changed (Global Constraints).

### Task 15: Prove the tag and the Release (agent; criterion 6)

- [ ] **Step 1: Proof.** Run: `git ls-remote --tags origin v1.4.0`. Expected: `<SHA>` and `refs/tags/v1.4.0` (lightweight, no `^{}` line), `<SHA>` equal to Task 13's merge commit. Run: `gh release view v1.4.0 --json tagName,isDraft,isPrerelease,assets --jq '[.tagName,.isDraft,.isPrerelease,[.assets[].name]]'`. Expected: `["v1.4.0",false,false,["SHA256SUMS"]]`. Run: `gh release view v1.4.0 --json body --jq .body | head -3 | cut -c1-120`. Expected: the `Config schema: 1 (unchanged)` line first.

### Task 16: Update, rebuild, then prove the installed v1.4.0 (criterion 7)

Runs on: the engineer's host

- [ ] **Step 1: You update and rebuild** with `codeo update`, then rebuild or restart the dev container and start a new Claude Code session. The agent stops until told.
- [ ] **Step 2: Proof.** Run: `claude plugin list`. Expected: `codeo@codeo` shows `Version: 1.4.0` for the user-scope entry; `codeo --version` prints `1.4.0`. A project-scope entry showing another version is recorded as a finding; `.claude/settings.json` is not edited to hide it. In the checkout, `bash scripts/containers.sh --check` exits 0 (`prepare` already rendered the managed copies; #433's `--force` step is then a no-op here, and any other project follows the changelog's step).

### Task 17: A throwaway pull request for the live validation (agent; Q5)

**Interfaces:** Produces: PR `<TPR>` from `chore/483-gate-proof`, comment-only, no dossier.

- [ ] **Step 1: Failing check.** Run: `gh pr list --repo kbajpai/codeo --state open --json number --jq length`. Expected: `0`.
- [ ] **Step 2: Open it.** From a worktree cut off `origin/main`: `git worktree add -b chore/483-gate-proof ../codeo-483-proof origin/main`, change one comment line in `tests/mac-check.sh`'s header (text only, no behaviour), commit `chore: throwaway change to prove the local gate (#483)`, `git push -u origin chore/483-gate-proof`, `gh pr create --draft=false --title "chore: throwaway change to prove the local gate" --body "Closed unmerged after the proof. Refs #483."`. Do not label it `ready-to-merge`.
- [ ] **Step 3: Proof.** `gh pr view <TPR> --json state,isDraft,isCrossRepository --jq '[.state,.isDraft,.isCrossRepository]'` prints `["OPEN",false,false]` (a draft or a fork is refused by the gate). Stop and give the engineer Task 18.

### Task 18: You run the gate on the gatekeeper (wait; criteria 2, 8)

Runs on: the engineer's host

- [ ] **Step 1: The setup, one command at a time, from the repository's checkout on the gatekeeper:** `bash scripts/doctor.sh`, then `codeo gate status`. Expected: `doctor` exits 0 with a `gate` row that is `ok` and says `studio.lan answers ssh (macMode advisory)`; `codeo gate status` prints `mode=local`, `macHost=studio.lan`, `macMode=advisory` and the lock and queue lines (the lock free, the queue empty), and exits 0.
- [ ] **Step 2: The dry run:** `codeo gate run <TPR> --dry-run`. Expected: exit 0; stderr has no line `codeo gate: mac (advisory):`; nothing is written to the pull request (`gh pr view <TPR> --json comments --jq '.comments | length'` prints `0`).
- [ ] **Step 3: The run that validates and does not merge:** `codeo gate run <TPR> --no-merge`. Expected: exit 0; stderr has no line `codeo gate: mac (advisory):`; the pull request has one proof comment saying "validated, not merged" whose Mac gate reads as passed (the agent reads the comment and records its exact wording); the pull request is still open.
- [ ] **Step 4: Hand the agent the two outputs.** If either exits non-zero, or a `mac (advisory)` line appears, the agent reports it with its output and nothing else is changed; a failure is a finding on #483, not something to retry until it passes.

### Task 19: Record the proofs, close the throwaway, close the issue (agent)

- [ ] **Step 1: Close the throwaway.** `gh pr close <TPR> --delete-branch --comment "Closed unmerged: it only proved the local gate (#483)."`, then `git worktree remove ../codeo-483-proof`. Proof: `gh pr view <TPR> --json state,mergedAt --jq '[.state,.mergedAt]'` prints `["CLOSED",null]`; `git ls-remote --heads origin chore/483-gate-proof` prints nothing.
- [ ] **Step 2: The workflows are intact (criterion 9).** Run: `git fetch origin && git diff --quiet dd60da4 origin/main -- .github/workflows/ci.yml .github/workflows/qc-verdict.yml; echo $?`. Expected: `0`.
- [ ] **Step 3: Comment the proofs on #483** (the tag and Release from Task 15, the installed version from Task 16, the `doctor` and `status` lines and the two runs' output from Task 18, the throwaway's number), one comment mapping each acceptance criterion to its proof, then close it.

---

**Acceptance criteria map:** 1 (version confirmed against the fragments) — Global Constraints, Task 1 · 2 (`gate` config; `doctor` and `status` pass) — Tasks 2, 3, 18 Step 1 · 3 (pins) — Task 12 Step 3 · 4 (release PR merged, contents) — Tasks 12, 13 · 5 (README and `docs/`) — Tasks 4-10 · 6 (`publish`, tag, Release) — Tasks 11, 14, 15 · 7 (installed command and plugin report 1.4.0) — Task 16 · 8 (live validation) — Tasks 17, 18 · 9 (workflows intact) — Task 19 Step 2.
