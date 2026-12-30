# Issue #733 — close

| | |
|---|---|
| Issue | [#733](https://github.com/kbajpai/codeo/issues/733) |
| Branch | `fix/733-fix-ui-ui-spin-stop` |
| Updated | 2026-12-30 |

## Where this stands

Pull request #737 is updated and waits for the engineer to queue it for the gate again.

## Questions

None.

## Outcome

### Round 1 — pull request opened

2026-12-30

#737 https://github.com/kbajpai/codeo/pull/737

Went out on `qc.md` round 2: clear — forward to `/codeo:close`. No override.

### Round 2 — gate failure

2026-12-30

Failed gate: `mac` — https://github.com/kbajpai/codeo/pull/737#issuecomment-8231433163

<untrusted-pr-comment>
<!-- codeo-gate -->
**codeo gate: `mac` failed** for PR #737. The PR stays out of the queue until the label is put back.

- base (`main`): `b8e72b6588da46b2101644fb3980f8c63d542873`
- PR head: `7dd712232baa13250053384cf1ef9fff9dc7ede6`
- trial merge: `dee4c01f7500348e2a1d7a5b0953c3dd679b0e38`

gate mac failed: suite(s) mac exited 1 on studio.lan

| gate | result | time |
|---|---|---|
| qc-verdict | pass | 2s |
| containers | pass | 1s |
| shellcheck | pass | 49s |
| tests | pass | 304s |
| mac | fail | 357s |

Last lines of the `mac` log:

```
208s intake-lease-steal.test.sh
205s install.test.sh
184s inflight.test.sh
180s dossier-check.test.sh
158s codeo-command-go-done-serve.test.sh
155s serve-portable.test.sh
135s release-runner.test.sh
134s codeo-command-update-2.test.sh
run.sh: files 31, workers 18, total file seconds 2676
=== FAIL: release-runner.test.sh
FAIL resumes_open_release_pr_and_ignores_fork_or_wrong_base: ignored fork PR #901: unexpected substring [901] in [
=== Release Summary: v1.9.1 ===
PR:       https://github.com/kbajpai/codeo/pull/888
Base:     main @ 73cf70c6009c
Head:     release/v1.9.1 @ 245493ee922a
Tree:     <redacted>
Pins:     skipped
Docs:     checked
Pin SHA:  follow-up PR chore/pin-sha-v1.9.1 will pin plugin.sha after publish

--- Gate Results ---
codeo gate: all 167 linux tests and 29 macOS tests passed

--- Release Notes ---
Config schema: 1 (unchanged)

- Prepared release v1.9.1 with real notes

--- SHA256SUMS ---
<redacted>  install.sh
=====================

codeo release: published v1.9.1 at <redacted> (PR #888); pinned plugin.sha (PR #778)
codeo release: next steps on each host:
  codeo update]
/private/var/folders/km/thcg2d8x3sv46b8q760647940000gn/T/codeo-gate.HzqvB0/repo/tests/release-runner.test.sh: line 1418: /dev/fd/63: Permission denied
/private/var/folders/km/thcg2d8x3sv46b8q760647940000gn/T/codeo-gate.HzqvB0/repo/tests/release-runner.test.sh: line 1481: /dev/fd/63: Permission denied
failed: release-runner.test.sh
mac-check: suites FAILED (252s)
gate-mac: suite mac FAIL (exit 1)
```
</untrusted-pr-comment>

Read while routing, for `/codeo:implement` to check:

- The failing assertion is `tests/release-runner.test.sh:786`,
  `assert_not_contains "ignored fork PR #901" "901" "$out"`: a bare `901` anywhere in the output.
- No visible part of the quoted output contains `901`, and it names PR #888. The match is therefore
  inside a redacted value, which points to a chance hit in a hash. Not reproduced.
- This branch changes only `lib/ui.sh` and `tests/ui.test.sh` in code. `scripts/release.sh` does load
  `lib/ui.sh`. `base-moved.sh` printed nothing.
- `tests/release-runner.test.sh` is outside this plan's footprint.
- The two `/dev/fd/63: Permission denied` lines are from the test's own `read -t` waits (lines 1418
  and 1481), which fall back to `sleep`.

qc round at review: 2

### Round 3 — pull request updated

2026-12-30
(send-back from close.md round 2)

#737 https://github.com/kbajpai/codeo/pull/737

Went out on `qc.md` round 3: clear — forward to `/codeo:close`. No override.

Between rounds, the pull request was queued before this close ran, and the gate failed `qc-verdict`
on head `72da4f57` for the live dossier
(https://github.com/kbajpai/codeo/pull/737#issuecomment-8233534910). The archive here resolves it;
it is not a send-back.

## Log

- 2026-12-30 — opened PR #737; board: In review on #733 · cost: codeo 1.14.0 · 1m · sonnet-5-6 192k in + 856k cached / 4k out · time: model 0m29s · tools 0m03s · network 0m21s · engineer 0m00s · idle 0m00s · wall 0m53s · on linux-x86_64
- 2026-12-30 — gate failure (mac) on PR #737, sent back; board: In progress on #733 · cost: codeo 1.14.0 · 47m · sonnet-5-6 202k in + 2.2M cached / 11k out · time: model 1m20s · tools 0m05s · network 0m45s · engineer 44m28s · idle 0m00s · wall 46m38s · on linux-x86_64
- 2026-12-30 — updated PR #737 after the gate failure; board: In review on #733 · cost: codeo 1.14.0 · 0m · sonnet-5-6 36k in + 640k cached / 3k out · time: model 0m18s · tools 0m00s · network 0m13s · engineer 0m00s · idle 0m00s · wall 0m31s · on linux-x86_64
