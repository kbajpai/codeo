# Draft — Close the five lagging summaries in codeo.1 and .devcontainer/README.md left by #516

| | |
|---|---|
| Owner | kbajpai |
| Updated | 2026-12-20 |

## Where this stands

Delegated by `/codeo:triage` run 7 (item `implement:516:lagging-summaries`). Draft is at the review gate, awaiting approval.

## Questions

### Q1 — Priority

**What:** `issue.priority` is on. Proposed `priority: low` (rubric: polish, cleanup, or a follow-up nobody is waiting on). Issue Type: none (`issue-types` printed nothing). Labels: `documentation`.
**Options:** low · medium · other.

## Draft body

### Description

`codeo.1` (the man page) and the `codeo gate` row in `.devcontainer/README.md:276` summarise five behaviours less completely than the detailed pages do. Bring each summary up to what the detailed page already says:

1. `codeo gate config get` (the man page and the README row list only `set`, `unset` and `show`).
2. `codeo gate watch` re-reads its settings each cycle.
3. The troubleshooting `gate` row's case of a disallowed setting value.
4. `codeo list`'s kind `volume`: the KIND list in `codeo.1:71-80` is a closed list (`container`, `sandbox`, `unowned`) that omits it.
5. `codeo go`'s note when it recovers from a denial.

### Motivation / Context

Found while releasing v1.5.0 (#516): its plan chose to leave these out of the release and promise them to `/codeo:triage` (`implement.md` Notes, "Promises for `/codeo:triage`, from the plan's Q2 option A"). Each behaviour is correct in a detailed page already, so there is no runtime effect; a reader of `man codeo` or the container README misses them.

### Key Requirements

- Each of the five summaries matches its detailed page, with no new claim the code does not back.
- `codeo.1` is a template with generated copies: the embedded man page, its stamps, the manifest and the rendered copies are regenerated, as #516 Task 4 did.

### Acceptance Criteria

- [ ] `codeo.1` and `.devcontainer/README.md` each mention the five behaviours above, in the places that list the matching command or kind.
- [ ] `codeo.1`'s KIND list for `codeo list` includes `volume`, and says it appears with `--verbose`.
- [ ] Every new sentence is checked against the detailed page and the code it summarises.
- [ ] The embedded man page, stamps, manifest and rendered copies are regenerated, and `containers.sh --check` exits 0.
- [ ] `bash tests/run.sh` passes, apart from any case already failing on the base branch.

### Out of Scope

- Changing any behaviour of `codeo gate`, `codeo list` or `codeo go`.
- Rewriting the detailed pages.

<!-- codeo: how-to-start -->
### How to start this issue

Start only when the issue is Ready on the project board (or the project has no board). If it is not Ready, run `/codeo:triage` first and mark it Ready. Use whichever path fits your setup. Paths 1 to 5 need the container files that `/codeo:setup --containers` writes; path 6 needs only this checkout.

1. **From the home container, with the host service installed (usual path).** In `codeo shell home`, start `claude` and run `/codeo:init #<N>`. It cuts the branch, takes the lock and starts the issue's container on a host from the pool. Then run `codeo shell <N>` on the host, and `/codeo:plan` runs there.
2. **From the home container, without the host service.** Run `/codeo:init #<N>`. It prints the commands to run on the host. Run them there, then `codeo shell <N>`.
3. **One command from the host.** Run `codeo go <N>`. It needs no host clone and no host `claude` (the prerequisites are in the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md#1-prerequisites)): it runs in the home container (or in a host home checkout when CODEO_HOME_CLONE names one), starts the issue on a pool host when there is a pool, and prints the container, branch and host.
4. **Container only, when you already ran `/codeo:init`.** Run `codeo issue <N>`, then `codeo shell <N>`.
5. **In an sbx sandbox instead of a dev container.** Run `codeo issue <N> --sandbox`, then `codeo shell <N> --sandbox`. `codeo open <N>` opens the container or the sandbox in VS Code.
6. **A project with no role guard** (just set up with `/codeo:setup`). Run `/codeo:init #<N>` in this checkout. It switches to the issue's branch, takes the lock and hands off to `/codeo:plan` in the same session.

Then follow the workflow: `/codeo:plan`, `/codeo:implement`, `/codeo:qc`, `/codeo:close`. See the [Quick start](https://github.com/kbajpai/codeo/blob/main/docs/quickstart.md) and [Your first workflow](https://github.com/kbajpai/codeo/blob/main/docs/first-workflow.md).
<!-- /codeo: how-to-start -->

### Reference

- #516 `implement.md` Notes (`.codeo/done/516/` on `main`), surfaced by `/codeo:triage` run 7.
- `templates/containers/.devcontainer/codeo.1:71-80`, `.devcontainer/README.md:276`.

## Outcome

_Pending — written at the hand-off._

## Log
