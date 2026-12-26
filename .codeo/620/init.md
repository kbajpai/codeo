# Issue #620 — init

| | |
|---|---|
| Issue | [#620](https://github.com/kbajpai/codeo/issues/620) — Add non-tech no-git intake workflow, GitHub Issue Forms, offboard.sh, and team security guide |
| Step | init |
| Branch | `docs/620-add-non-tech-no-git` |
| Owner | `kbajpai` |
| Base | `main` at `a863863cd548f9f48f0147ee6358459cb980da8e` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `docs/620-add-non-tech-no-git` off `main` at `a863863cd548f9f48f0147ee6358459cb980da8e`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** Provide a zero-git workflow for non-tech team members (`Triage`/`Read` roles) via structured GitHub Issue Forms and a no-git `/codeo:issue` & `/codeo:triage` mode, add `scripts/offboard.sh <login>` to cleanly audit and revoke a departing member's workflow artifacts, and document the complete ~10-person team security architecture (GitHub Org, fine-grained PATs, GCP WIF/impersonated SAs, per-seat AI AuthN, and 2-user pilot checklist).
- **Acceptance Criteria:**
  - [ ] `/codeo:setup --github` installs structured `.github/ISSUE_TEMPLATE/{bug,feature}.yml` forms.
  - [ ] A `triage`-role user without `git push` access can file a structured issue via `/codeo:issue` (no-git mode) and run read/advisory `/codeo:triage` without failing on `intake.sh commit`.
  - [ ] `scripts/offboard.sh <login>` reports open claims, active leases, assigned issues, and pool keys for `<login>`, and `--apply` safely cleans owned workflow refs/leases with confirmation.
  - [ ] `docs/team-security.md` is added, linked from `README.md` / `docs/setting-up.md`, and passes `tests/links.test.sh`.
  - [ ] `bash tools/shellcheck.sh`, `bash tests/mac-check.sh`, and `bash tests/run.sh` pass.
- **Out of Scope:** - Automated GitHub Org member removal or GCP IAM API revocation inside `offboard.sh` (printed as explicit Owner verification steps to avoid requiring `admin:org` / cloud admin tokens in `codeo`).
- **Unresolved Questions:** None.
- **Branch:** `docs/620-add-non-tech-no-git` off `origin/main` (`a863863cd548f9f48f0147ee6358459cb980da8e`).
- **Adopted Intake Dossier:** `.codeo/620/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch docs/620-add-non-tech-no-git off main at a863863cd548f9f48f0147ee6358459cb980da8e · cost: unavailable · time: unavailable
