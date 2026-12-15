# Issue #391 — issue

## Questions

Scope and priority answered by the engineer in `/codeo:triage` 2026-12-13 (run file `2026-12-13.kbajpai.md`); no further questions.

## Draft (approved and filed)

### Description

`tools/pins.sh check` and the Dockerfiles can pass or install a download that was never verified. QC of #344 recorded these as non-blocking, with no issue.

### Motivation / Context

#344 set out to make every image download pinned and verified. Its QC and implement dossiers list gaps that let an unverified download through, one rated Important by the reviewer.

### Key Requirements

- Verify the binary that `claude install "${CLAUDE_VERSION}"` puts on `PATH` against `CLAUDE_SHA256_*` (N1): the installer may fetch its own copy, so the binary checked may not be the one used.
- `pins.sh check` must not accept: a remote `ADD https://…`; a path-qualified `/usr/bin/curl` or `wget`; a `RUN` with several downloads and one `sha*sum -c`; a second `FROM` with no digest; a `sha256sum -c` that only appears somewhere in the instruction (M1/N2); `| tee f | bash` or `| env bash`, which `pipe_re` misses.
- M2–M6 and N3–N6: explain or drop `{ agy install || true; }`; move the `docs/installing.md:166` note to the build-time row and add the `GH_APT_FINGERPRINTS` copy step for a project's own seed Dockerfile (`:188`); make `LC_ALL=C sort` in the Dockerfile match `pins.sh`'s `sort -u`; compare the tag across the three files; add an executable test for criterion 2; correct the "pinned and checked" comment (apt packages are signature-checked, not version-pinned); handle a tag served only as a Docker manifest list; state the bash 4.4 requirement in the `pins.sh` header.
- `implement.md` deferred minors: the `refresh` EXIT trap's `"${STAGED[@]}"` under `set -u`; `stage_file` adding a trailing newline; gh test assertions (fingerprint compare, `exit 1`, tmp-file removal); tests that the checksum comes before `chmod` and the install; a test that `apt-get install curl && curl …` stays caught.

### Acceptance Criteria

- [ ] Each `pins.sh check` shape above has a fixture that fails the check.
- [ ] A test fails when the checksum is dropped from the `claude install` path.
- [ ] N3–N6 are each covered by a test or a doc line.
- [ ] `bash tests/run.sh` passes.

### Out of Scope

- The example's own toolchain downloads (filed separately).
- The `home-guard.test.sh` flake (#363).

### Reference

- `.codeo/done/344/qc.md` (M1–M6, N1–N6) and `.codeo/done/344/implement.md` on `origin/main`.
- Surfaced by `/codeo:triage` on 2026-12-13.

## Outcome

Filed as #391 and left in the Backlog.

## Log

- 2026-12-13 — filed #391 · cost: unavailable
