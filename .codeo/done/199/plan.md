# Issue #199 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/199 |
| Branch | `feat/199-give-containers-sandboxes-volumes-owner` |
| Updated | 2026-12-04 |

## Where this stands

Done: Q1-Q7 answered, the plan is approved and written to `docs/plans/2026-12-04-container-owners-199.md` (unstaged), the footprint is committed and `## Outcome` is written. Next: review and commit the plan, then `/codeo:implement`.

## Questions

### Q1 — Which of the issue's C9-C14 items does this plan take?

**Why it matters:** the acceptance criteria cover only C1-C3 and B12. C9-C14 are listed under Key Requirements, but the issue's Out of Scope excludes download verification (C9). Each item taken adds tasks, tests and template restamps; each left out needs its own issue via `/codeo:issue`.
**Options:**
- (a) acceptance criteria only (C1-C3, B12); file C9-C14 as separate issues
- (b) acceptance criteria plus the items that touch the same code: C11 repo identity, C12 `rm` restart and `--rebuild` race, C13 sandbox `check_name` refuses; file C9, C10, C14 separately
- (c) everything except C9
**Recommendation:** (b). The `rm` restart is inside the "refused without restarting it" criterion anyway, and C11/C13 edit the lines this change rewrites. C10 (documenting the role overrides) and C14 (fail-open hooks) touch other files and read as their own change.

**Answer:**
(b). Take C11, C12 and C13; file C9, C10 and C14 separately. ("go with your picks", 2026-12-04)

### Q2 — What shape does the owner-prefixed name take, and what happens to the VS Code route?

**Why it matters:** today the clone folder, container, volume, hostname and VS Code's `--name=${containerWorkspaceFolderBasename}` are one string, and `role.sh`, `folder-check.sh` and `container-name.sh` parse the folder as `<codename>-<N>`. Putting the owner into that string means changing all of them; keeping the folder bare means the VS Code route cannot be made unique (a devcontainer.json cannot compute a user).
**Options:**
- (a) Docker names get the owner, the clone folder stays `<codename>-<N>`: container/volume/hostname `<codename>-<owner>-<N>` (home: `<codename>-<owner>-home`), image `<codename>-dev:<that name>`, shared volumes `<codename>-gh-<owner>` and `<codename>-git-<owner>`. The role guard and folder rule are untouched. The VS Code route keeps the bare name and `folder-check.sh` flags it as shared-host-unsafe.
- (b) the owner goes into the folder name too, everywhere, and `role.sh`, `folder-check.sh`, `container-name.sh` and the VS Code route follow.
**Recommendation:** (a). It contains the change to the launcher, host CLI and sandbox script; (b) rewrites the role guard for a naming nicety inside a volume nobody else can see.

**Answer:**
(a). Docker names, volumes and image get the owner; the clone folder stays <codename>-<N>; the VS Code route keeps the bare name and folder-check flags it. ("go with your picks", 2026-12-04)

### Q3 — Where does the owner come from, and how does a caller act on someone else's container?

**Why it matters:** the launcher runs on the host with only Docker and bash, so it cannot rely on `gh`. The source decides whether the name is stable (a name that changes with `gh` being present orphans containers) and what the label says.
**Options for the source:** the host OS user (`id -un`) · the GitHub login via `gh` (as the lock does) · `git config user.email`'s local part.
**Options for acting on another's:** an explicit `--owner <user>` flag on `shell`, `rm`, `home` · the same via `CODEO_OWNER` only · no override at all (the other owner must run it).
**Recommendation:** OS user, sanitised to a Docker-name component, with `CODEO_OWNER` as an override that also serves as the way to act on another's container (`--force` never lifts an ownership refusal). No network, no `gh`, stable across runs. The label `codeo.owner` records it; the GitHub login stays what the lock records.

**Answer:**
OS user (id -un), sanitised; CODEO_OWNER override doubles as the way to act on another owner (--owner flag as its spelling); --force never lifts an ownership refusal. ("go with your picks", 2026-12-04)

### Q4 — What happens to containers and volumes that already exist, with no label?

**Why it matters:** Docker cannot add a label to an existing container or volume, and `--rebuild` reuses the old volume. Refusing everything unlabeled breaks every container built before this change; accepting everything leaves the leftover-volume hole open for them.
**Options:**
- (a) unlabeled containers and volumes are treated as the caller's own, with a one-line note; new ones are labeled and checked
- (b) unlabeled ones are refused until `--owner`/`CODEO_OWNER` adopts them
- (c) volumes: an unlabeled one is reused only when the container being replaced mounted it, otherwise refused with the exact removal command; containers: as (a)
**Recommendation:** (c). It keeps `--rebuild` and `codeo rm` working on what people have today, and it still stops a fresh `docker run` from picking up a stranger's leftover volume, which is the criterion. Volumes become explicit (`docker volume create --label codeo.owner=… --label codeo.repo=… --label codeo.branch=…`) so reuse can be checked.

**Answer:**
(c). Volumes created explicitly with labels; an unlabeled volume is reused only when the container being replaced mounted it; unlabeled containers treated as the caller own, with a note. ("go with your picks", 2026-12-04)

### Q5 — Do sandboxes (`sbx`) get the owner component too?

**Why it matters:** the issue's title says sandboxes, but an `sbx` sandbox lives in the engineer's own sandbox store and has no labels, so a collision between users is not the same problem. Renaming them changes `codeo-sandbox.sh`, the host clone directory and the `sbx ls` parsing in `codeo list`.
**Options:** (a) rename to the same `<codename>-<owner>-<N>` · (b) leave the names, and only make `check_name` refuse (Q1) and compare repo identity.
**Recommendation:** (b), unless Q1 is answered (a): no shared namespace to disambiguate, so the rename would cost a migration for no collision it prevents.

**Answer:**
(b). Sandbox names unchanged; check_name refuses and compares repo identity. ("go with your picks", 2026-12-04)

### Q6 — One pull request, or split?

**Why it matters:** the naming change (Q2-Q4) and the `rm`/cleanup changes can ship separately, but both edit the managed `codeo`, `codeo-container.sh` and `codeo-sandbox.sh` templates, so two PRs conflict on the manifest and each needs a restamp.
**Options:** one PR with ordered tasks · two PRs (naming and ownership, then `rm`/cleanup/C11-C13).
**Recommendation:** one PR; the tasks are ordered so each is provable alone.

**Answer:**
One pull request, ordered tasks. ("go with your picks", 2026-12-04)

### Q7 — #267 overlaps this plan's files: proceed beside it, wait for it, or narrow this plan?

**Why it matters:** `/codeo:plan` found that #267 (`feat/267-host-service-that-starts-issue`, assignee kbajpai, step plan, working, live now) shares eight paths with this plan's footprint: `glob:.devcontainer/README.md`, `glob:.devcontainer/codeo`, `glob:.devcontainer/codeo-container.sh`, `glob:.devcontainer/codeo.1`, `glob:docs/troubleshooting.md`, `glob:templates/containers.manifest`, `glob:templates/containers/**`, `glob:tests/codeo-command.test.sh`. It has no exclusive resource and its plan already says `beside #199` (it limits itself to the home `docker run` line and a serve dispatcher). This plan rewrites the `docker run` line, `ensure_container` and `cmd_rm` in the same two scripts, so whichever merges second rebases the templates and re-runs `bash scripts/containers.sh --stamp`. Waiting for #267 would hold this issue for a plan that is still being written; narrowing would drop Task 4 or Task 7.
**Options:** proceed and coordinate · sequence after #267 · re-scope.
**Recommendation:** proceed and coordinate. The overlap is textual (the same lines of two managed scripts and the manifest) and a rebase plus a restamp resolves it; neither workflow holds an exclusive resource.

**Answer:**
Proceed and coordinate. ("Proceed & Coordinate", 2026-12-04)

## Notes

Calls made without asking, to be checked at the draft:
- The cleanup fallback (`.codeo/overlays/cleanup.md`, used when `codeo` is not installed) gets the unpushed-work check as exact `docker exec` commands (status, stash, branches not on origin) that must print nothing before `docker rm -f`; `cleanup.sh` still only prints. `tests/cleanup.test.sh` asserts the text.
- The shared `gh`/`git` volumes become per user; a new volume starts empty, so each engineer runs `gh auth login` once. Nothing is copied from the old shared volumes, since that would copy someone's token.
- `codeo rm` reads ownership from the label before any `docker start` or `docker restart`; a refusal leaves the container in the state it was found.
- Repo identity is compared through a `codeo.repo` label (`<owner>/<name>`).
- When the plan was drafted `inflight.sh --except 199` printed no other workflow; #267 appeared afterwards and is Q7.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-04-container-owners-199.md` (unstaged; the engineer commits it) |
| Shape | an executable plan under `docs/plans/` with a *Decision* section and a sequence diagram; no separate reference doc |
| Tasks | 10: launcher names and labels · labeled volumes and the leftover-volume refusal · `--rebuild` builds before it removes and refuses another owner's container · host CLI `rm`/`list`/`go`/kind detection · sandbox `check_name` refuses and compares `origin` · cleanup fallback checks unpushed work · man page, restamp, manifest · docs and changelog · file C9/C10/C14 · whole suite |

**Decisions** (Q1-Q7, each "go with the recommended option" except Q7, answered "Proceed & Coordinate"):
- Scope: acceptance criteria plus C11, C12, C13; C9, C10 and C14 are filed as their own issues (Task 9). Rejected: acceptance criteria only; everything but C9.
- Names: the Docker container, volume, hostname and image carry the owner (`<codename>-<owner>-<N>`, `-home`), as do the credential volumes (`<codename>-gh-<owner>`, `<codename>-git-<owner>`); the clone folder stays `<codename>-<N>`. Rejected: the owner in the folder name too (rewrites the role guard, folder rule and VS Code route).
- Owner: `CODEO_OWNER`, else `id -un`; raw in the `codeo.owner` label, sanitised in names. `CODEO_OWNER=<other>` is the way to act on another's container; `--force` never lifts an ownership refusal. Rejected: the GitHub login (needs `gh` on a host that has only Docker and bash).
- Existing objects: unlabeled containers are the caller's own, found by their old name; volumes are created with labels and reused only on a matching owner, repo and branch, or when the container being rebuilt mounted an unlabeled one. Rejected: refusing everything unlabeled.
- Sandboxes: names unchanged; `check_name` refuses and compares the clone's `origin`.
- One pull request.
- Q7: proceed beside #267, which shares eight paths of the footprint; whoever merges second rebases and re-runs `bash scripts/containers.sh --stamp`.

**Documentation moved:** `.devcontainer/README.md`, `.devcontainer/codeo.1` (and its embedded copy), `.sbx/README.md`, `docs/troubleshooting.md`, `changelog.d/199.md`. No wiki module.

**Intake questions resolved:** the intake note asked which of C9-C14 this plan takes: C11, C12, C13 (Q1).

**Filed:** none yet; Task 9 files C9, C10 and C14 during implementation.

**Open for the engineer:** the plan file is unstaged. The VS Code route keeps the bare name and the shared `codeo-gh`/`codeo-git` volumes (documented, not flagged by `folder-check.sh`).

### Footprint

```
files:      templates/containers/.devcontainer/**, templates/containers/.sbx/**, templates/containers/.codeo/overlays/cleanup.md, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo-container.sh, .devcontainer/codeo.1, .devcontainer/README.md, .sbx/codeo-sandbox.sh, .sbx/README.md, .codeo/overlays/cleanup.md, tests/owner.test.sh, tests/cmd-mode.test.sh, tests/codeo-command.test.sh, tests/sandbox.test.sh, tests/close-removal.test.sh, docs/troubleshooting.md, docs/plans/2026-12-04-container-owners-199.md, changelog.d/199.md
wiki:       none
exclusive:  none
sequenced:  beside #267 — both edit .devcontainer/codeo-container.sh, .devcontainer/codeo, templates/containers/**, templates/containers.manifest, .devcontainer/codeo.1, .devcontainer/README.md, docs/troubleshooting.md and tests/codeo-command.test.sh; whoever merges second rebases and re-runs scripts/containers.sh --stamp (Q7)
```

## Log

- 2026-12-04 — Q1-Q6 raised · cost: codeo 1.0.14 · 5m · fable-5-2 64k in + 512k cached / 5k out · sonnet-5-5 172k in + 3.3M cached / 27k out
- 2026-12-04 — plan approved, footprint committed, Q7 raised (overlap with #267) · engineering skills unavailable, structure applied directly · cost: codeo 1.0.14 · 84m · sonnet-5-5 232k in + 2.6M cached / 35k out
- 2026-12-04 — planned: docs/plans/2026-12-04-container-owners-199.md · engineering skills unavailable, structure applied directly · cost: codeo 1.0.14 · 86m · sonnet-5-5 235k in + 3.4M cached / 37k out
