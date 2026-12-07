# Issue #289 — issue

## Where this stands

Called from `/codeo:triage` 2026-12-06 Q1 with the unfiled leftovers of #262 (`qc.md` F2, F3, F8, F9, F14–F19 and the release-wording item; `close.md`: "Later work, no issue number yet … File with `/codeo:triage`"). One issue, as the engineer asked for fewer. The code is as the dossier describes: on `origin/main`, `.devcontainer/codeo` fetches `SHA256SUMS` with `if upd_fetch SHA256SUMS …; then upd_sums_load; else … upd_note "this release publishes no SHA256SUMS; the downloads were not verified"`, so any fetch failure installs unverified. No duplicate: #260 (closed) is the issue that introduced `codeo update`. Proposed type: none (this repository has no Issue Types). Proposed labels: `bug`. Proposed priority: `priority: medium` — the unverified-install and cwd-script paths have a workaround (don't run `codeo update` from an untrusted checkout, retry on failure) and the effect is limited to the engineer's own host.

## Questions

### Q1. What should a `SHA256SUMS` fetch failure do?

**Why it matters.** #260's criterion says a release with no `SHA256SUMS` updates with one note, and `qc.md` F3 says "the code does what was asked". Fixing F3 changes that behaviour, so it needs your say.

**Proposed.** Only an HTTP 404 means "this release publishes none" (update proceeds with the note). Any other failure (5xx, timeout, DNS) refuses: `could not fetch SHA256SUMS: <reason>; nothing changed`. Same under `--check`.

**Options.** A. as proposed · B. leave the behaviour, make the note louder (and not hidden by `-q`) · C. other.

**Answer.**

### Q2. What should `upd_plugin_line` run, and from where?

**Why it matters.** F9/F14: it runs `.devcontainer/scripts/codeo-root.sh` from the current directory, so `codeo update` (and `--check`) in an untrusted checkout executes that checkout's script.

**Proposed.** Requirement only: the plugin line never executes a file from the current directory; plan decides how (installed copy, or drop the line outside a codeo-managed project).

**Options.** A. as proposed · B. keep as is, document it · C. other.

**Answer.**

### Q3. `CODEO_RAW_URL` pointed at a branch (F2)

**Why it matters.** The committed `SHA256SUMS` goes stale after the next release's first changed file, so every update then refuses "like tampering" while the docs present the variable as a general override.

**Options.** A. in scope: a branch URL skips checksum verification with a note, or the docs restrict the variable to release tags · B. docs-only: say a branch override cannot be verified · C. out of scope.

**Answer.**

### Q4. Scope of the small items

In unless you say otherwise: F8 `curl` gets `--connect-timeout` and `--max-time`; F15 Ctrl-C landing inside `mv` exits 130, not 1; F17 the leftover fragment at `docs/updating.md` ("…and its man page `codeo.1` the files it downloaded.") and `changelog.d/262.md` "`codeo --check`" → "`codeo update --check`"; F18 `--check` reports a missing or stale completion file as a change (exit 100) rather than "newest"; F19 `--check` man-page note reads "would not be updated"; F16's `-q` still prints completion notes, the rollback message wording for one new file, and a mode-644 identical script counted as `Hit`; and the "a host ahead of the latest release" / `--version tag` wording that assumes every project has releases (adopted projects).

**Options.** all in · drop these: (name them) · split into a second issue.

**Answer.**

### Q5. Priority

`priority: medium` as above. **Answer.**

## Outcome

_Pending — written at the hand-off._

## Log

- 2026-12-06 — Q1–Q5 raised

## Answers (2026-12-06)

Engineer: "Go with your picks & file them". Q1 A, Q2 A, Q3 A (plan decides skip-with-note or tags-only), Q4 all in, Q5 `priority: medium`. Body filed as drafted in `/tmp` from these; see the issue.
