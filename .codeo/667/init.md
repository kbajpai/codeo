# Issue #667 — init

| | |
|---|---|
| Issue | [#667](https://github.com/kbajpai/codeo/issues/667) — Preserve legacy serve volume compatibility and safe migration after #611 owner_slug hashing |
| Step | init |
| Branch | `fix/667-preserve-legacy-serve-volume-compatibility` |
| Owner | `kbajpai` |
| Base | `main` at `7d39fe7f2b9e630832b0e1e059f6deb504fb44c8` |
| Started | 2026-12-26 |
| Board | In progress |

## Where this stands

Initialized on branch `fix/667-preserve-legacy-serve-volume-compatibility` off `main` at `7d39fe7f2b9e630832b0e1e059f6deb504fb44c8`.

## Questions

None.

## Notes

- 2026-12-26 — approved in advance by autonomous `/goal` workflow.

## Outcome

- **Problem:** Upgrading an existing `codeo` controller from `v1.10.x` to `v1.11.0` breaks `codeo serve` and pool commands (`codeo serve hosts`, `add`, `remove`, `sync`, `check`, `pick`) because the controller's existing Docker serve volume uses the pre-`#611` unhashed owner slug (`<codename>-serve-<legacy_slug><sfx>`, e.g. `codeo-serve-kbajpai`), whereas `v1.11.0` only looks for the new hashed volume name (`<codename>-serve-<slug><sfx>`, e.g. `codeo-serve-kbajpai-2a51ad2e`).  Observed immediately after `codeo update` (`v1.10.0` → `v1.11.0`) on a controller with enrolled pool workers: 
- **Acceptance Criteria:**
  - [ ] On a controller with only a legacy unhashed serve volume (`<codename>-serve-<legacy_slug><sfx>`) matching the caller's `authorized_keys` key, `codeo serve hosts`, `codeo serve check`, `codeo-pool.sh sync`, and `codeo-pool.sh` key lookup succeed without reporting the hashed serve volume missing.
  - [ ] Running `codeo serve install` when the hashed serve volume is missing but a verified legacy serve volume exists migrates the legacy volume's contents (preserving the existing `id_ed25519` keypair, `known_hosts`, `client.conf`, and `pool.conf` with permissions/ownership intact) into the hashed serve volume without rotating the SSH key or breaking enrolled pool workers.
  - [ ] A colliding legacy serve volume that does NOT match the caller's `authorized_keys` key (multi-user collision case) is refused / not adopted or migrated.
  - [ ] `codeo-container.sh` home container mounting and `codeo-serve.sh check` handle an upgraded controller cleanly (mounting the resolved/migrated serve volume and reporting accurately).
  - [ ] Secondary project serve volumes (`<project>-serve-<legacy_slug><sfx>`) are synced/migrated cleanly without silently skipping legacy project volumes or adopting foreign ones.
  - [ ] Regression tests covering legacy serve volume fallback, safe migration on `install`, multi-user collision refusal, and secondary project volume handling are added and pass on both Linux and macOS.
- **Out of Scope:** - Migrating legacy unhashed credential volumes (`<codename>-gh-<legacy_slug>`, `<codename>-git-<legacy_slug>`, `<codename>-gemini-<legacy_slug>`), which `#611` intentionally creates fresh with `codeo.owner` labels. - Cutting the `v1.11.1` release itself (handled separately via `/codeo:release`).
- **Unresolved Questions:** None.
- **Branch:** `fix/667-preserve-legacy-serve-volume-compatibility` off `origin/main` (`7d39fe7f2b9e630832b0e1e059f6deb504fb44c8`).
- **Adopted Intake Dossier:** `.codeo/667/issue.md` restored from `origin/codeo/intake`.

## Log

- 2026-12-26 — initialized: branch fix/667-preserve-legacy-serve-volume-compatibility off main at 7d39fe7f2b9e630832b0e1e059f6deb504fb44c8 · cost: unavailable · time: unavailable
