# Issue #387 — qc

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/387 |
| Branch | `fix/387-close-remaining-gaps-codeo-track` |
| Owner | kbajpai |
| Updated | 2026-12-14 |

## Where this stands

Round 2 is written: every criterion is met, nothing blocking, verdict clear. Next step: `/codeo:close`.

## Questions

None.

## Notes

- 2026-12-14 — no agy cue was given, so the independent review is Claude's alone (reviewer on `opus`, description `QC review:`), unlabelled.
- 2026-12-14 — no shared environment and no invariants file are configured; the overlay has no `invariants-extra` and no `wiki-rules` (both exit 3).

## Outcome

### Round 1 — 2026-12-14

Graded base: 508162f19444ad90cccc09caeb9152d8c69843bd

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0, nothing merged, so no `Behind:` line). `overlap.sh 387`: nothing printed, exit 0. `overlap.sh --outside 387`: nothing printed, exit 0, so every changed path is inside the footprint.

**Scope.** `git diff origin/main...HEAD --stat`: 12 files, 452 insertions, 30 deletions (the code is `.devcontainer/codeo-track.sh`, its template, `templates/containers.manifest`, `tests/track.test.sh`, the two pages and `changelog.d/387.md`; the rest is `.codeo/387/*` and the plan). `scope.sh origin/main HEAD` printed `suite.shell=true` (needed for unclassified paths: `.codeo/387/*`, `changelog.d/387.md`, `templates/containers.manifest`, `templates/containers/.devcontainer/codeo-track.sh`); no `deploy=` line, because no environment is configured.

**Build.** The `shell` suite's `build` is `true`; it exits 0.

**Suite.** `bash tests/run.sh` (the `shell` suite, whole): exit 1, one failure, `wiki-fingerprint.test.sh` — `FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]` (`1 case(s) failed`). That run overlapped the reviewer subagent and scratch worktrees on the same machine. Run alone afterwards: `bash tests/run.sh wiki-fingerprint` printed `all cases passed` three times on this branch and twice on a detached worktree of `508162f`. No path this branch changes is a wiki file. It is recorded as F6, non-blocking. `bash tests/run.sh track` on this branch: `all cases passed`.

**Criteria**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Each input in the table prints without the credential; `authorization: required for this endpoint` prints unchanged | met | rows `auth-json`, `auth-space-colon`, `token-quoted`, `url-slash` and `auth-prose` in `tests/track.test.sh` (`bash tests/run.sh track` passes); the review ran the five inputs through `redact_credentials` and got the required output. F1 and F2 are leaks outside the table's five inputs |
| 2 | The existing redaction cases in `tests/track.test.sh` still pass | met | `bash tests/run.sh track`: `all cases passed`; the only existing row changed is `auth-prose`, which the issue itself changes |
| 3 | A fixture for each new shape fails against the code before the change | met | the branch's `tests/track.test.sh` copied onto a detached worktree of `508162f`: `bash tests/run.sh track` exit 1, 19 assertion failures (`FAIL: cause`), and the review ran every new row on the base code: `auth-json`, `auth-space-colon`, `token-quoted`, `token-json`, `url-slash`, `url-port-query`, `auth-prose-http`, `auth-prose-hinted` and the changed `auth-prose` fail there |
| 4 | `.devcontainer/README.md` and `docs/home-checkout.md` describe what is redacted as the code does it | not met | the pages say a three-lowercase-word tail after an unquoted `Authorization` name "is kept"; the code also redacts it when an `au` occurs earlier on the line (F3); and the URL clause will change with F1 |
| 5 | The `marker-cut-long` fixture holds enough characters to reach the 200-character cut, so it can fail | met | `assert_eq marker-cut-long 200` at `tests/track.test.sh` (about line 266); with the fixture's trailing `x` shortened to 5 in a scratch copy: `FAIL: cause_cut_never_splits_a_secret - marker-cut-long: want [200] got [196]` and `marker-cut` fails too |

**Documentation check.** The plan names `.devcontainer/README.md` (line 732) and `docs/home-checkout.md` (line 160); both are changed with the same sentence and `changelog.d/387.md` is added, as the plan says. `docs/troubleshooting.md` says only "credentials replaced by `<redacted>`", which stays true. The pages carry no issue number and no "now". No diagram, no wiki module. The one fault is F3 (and the URL clause, once F1 is fixed).

**Review.** An independent review ran on the criteria and the diff (reviewer model `opus`, description `QC review:`, range `508162f..f54fa57`, `.codeo` and `docs/plans` excluded). Its report: one Critical (F1), one Important (F2), two Minor (F3, F4); assessment "With fixes". It ran about 60 adversarial lines through the old and new programs, ran every new fixture against the base code, and found nothing that would break on BSD/macOS `sed` (POSIX ERE only; reasoned, not run). I reproduced F1 and F2 myself with the base program and the branch's `redact_credentials` side by side; the lines below are the outputs.

**Findings**

- F1 — blocking, `/codeo:plan`'s. Rule 5 leaks a URL credential the base code redacted. `templates/containers/.devcontainer/codeo-track.sh:212` (the same line in `.devcontainer/codeo-track.sh`): `s#://[^/@ ]*(:[^@ ]*)?@#://<redacted>@#g` stops at the first `@`, where the base rule `://[^/ ]*@` ran to the last `@` before a `/` or space. Reproduced: `https://me@corp.com:hunter2@github.com/o/r.git` — base `https://<redacted>@github.com/o/r.git`, branch `https://<redacted>@corp.com:hunter2@github.com/o/r.git` (the password is printed); `https://user:p@ss@github.com/x` — base `https://<redacted>@github.com/x`, branch `https://<redacted>@ss@github.com/x`. Root cause: the plan's rule 5 (Global Constraints, rule table row 5) excludes `@` from both runs, which was meant to keep `?q=a@b.com` after a `/` and so narrowed the rule in a direction it cannot afford; the code does what the plan says. The issue's requirement is "where a rule cannot tell, it keeps redacting". Evidence for the plan round: `s#://[^/ ]*(:[^ ]*)?@#://<redacted>@#g` redacts both lines above and `https://user:pa/ss@github.com/x`, keeps `https://github.com/x/y?q=a@b.com now`, and handles `ssh://git@github.com/x/y.git`; it over-redacts after a `:` (`https://github.com:443/x?q=a@b.com` loses its host, as today) and the pages and a fixture would need to say so. source: claude (reproduced).
- F2 — blocking, `/codeo:plan`'s. The prose exemption can be bypassed into a leak. `templates/containers/.devcontainer/codeo-track.sh:210`: the guard prefix `^([^Aa]|[Aa][^Uu])*` is meant to mean "no `au` earlier on the line", but its `[Aa][^Uu]` branch takes two characters at a time, so an `a` directly before `Authorization` swallows the `A` and the header passes as ordinary text. Reproduced: `metaAuthorization: s3cr3tvalue authorization: required for this endpoint` — base `metaAuthorization: <redacted>`, branch the whole line unchanged, secret included; `aAuthorization: s3cr3tvalue authorization: required for this endpoint` likewise. Root cause: the plan's guard expression (rule 3 row). The shape is contrived, but it is a leak the base code did not have. Evidence for the plan round: skip the exemption whenever the name occurs twice on the line (an earlier address `/<name>.*<name>/` that goes to the redaction), instead of relying on a parity-dependent prefix class; it also makes the page text for F3 true. source: claude (reproduced).
- F3 — blocking, `/codeo:plan`'s (criterion 4). The pages say a value of three or more lowercase words after an unquoted `Authorization` name "is kept". The code redacts it when an `au` occurs earlier on the line: `unauthorized: authorization: required for this endpoint` gives `unauthorized: authorization: <redacted>` (base and branch alike), `authorization header missing; authorization: required for this endpoint` likewise. The safe direction, but the page claims otherwise, against "describe what is redacted as the code does it". `.devcontainer/README.md:732`, `docs/home-checkout.md:160`. Fixed with F2 if the guard becomes "the name occurs once", with the pages reworded to match; the URL clause changes with F1. source: claude.
- F4 — non-blocking, `/codeo:plan`'s. `authorization: basic secret word here` is printed unchanged: `basic` counts as one of the prose words. The pages' own disclaimer (a credential written as three or more lowercase words is not recognised) covers it; excluding `bearer|basic|token` as the first prose word would close it cheaply. source: claude.
- F5 — non-blocking, `/codeo:implement`'s, from `implement.md`'s deferred minors (confirmed by the review): no fixture covers the single-quote branch of rules 3 and 4 (`token='…'`, `Authorization: 'abc'`); `marker-cut-long` assumes no `)` before the cut (true for its fixture); `authorization="abc def"` (an `=` for the colon) is not redacted, outside the issue's table. For `/codeo:triage`. source: claude.
- F6 — non-blocking, pre-existing and unrelated (nothing this change touches). `wiki-fingerprint.test.sh` failed once in the whole-suite run (`fast: want [yes] got [no]`, a timing assertion) while the machine was loaded; it passes alone three times on this branch and twice on `508162f`. Not reproduced, so it is a flaky timing bound until seen again. For `/codeo:triage`. source: claude.

**Routing.** F1, F2 and F3 are the plan's: the code is the plan's rules, and two of them leak where the base code did not. A new plan round settles the URL rule and the exemption guard (and may take F4), rewrites the pages' sentence to match, and adds fixtures for each reproduced line above; the implementation then follows. Nothing is released: no shared environment is configured. Everything else passed.

**Verdict: back to `/codeo:plan`.**

### Round 2 — 2026-12-14

Graded base: 508162f19444ad90cccc09caeb9152d8c69843bd

`sync-main.sh --abort-on-conflict`: `sync-main: the branch already contains origin/main` (exit 0, nothing merged, so no `Behind:` line). `overlap.sh 387` and `overlap.sh --outside 387`: nothing printed, exit 0. The `invariants-extra` and `wiki-rules` overlays exit 3 (none). No shared environment is configured, so there is no environment block and no lease to release.

**Scope.** `git diff origin/main...HEAD --stat`: 13 files, 646 insertions, 30 deletions; the code is `.devcontainer/codeo-track.sh`, its template, `templates/containers.manifest`, `tests/track.test.sh`, `.devcontainer/README.md`, `docs/home-checkout.md`, `changelog.d/387.md`; the rest is dossier and plan files. `scope.sh origin/main HEAD`: `suite.shell=true` (unclassified paths listed).

**Build.** The `shell` suite's `build` is `true`; it exits 0.

**Suite.** `bash tests/run.sh` (the `shell` suite, whole): exit 1, one failure, `wiki-fingerprint.test.sh` — `FAIL: fingerprint_bounds_the_walk_of_ignored_ignore_files — fast: want [yes] got [no]`; every other file passed. Re-run alone: `bash tests/run.sh wiki-fingerprint` prints `all cases passed`. See F6. `bash tests/run.sh track`: `all cases passed`. `bash scripts/containers.sh --check`: `containers: ok` for `codeo-serve.sh`, `codeo-track.sh` and `codeo-sandbox.sh`; line 2 of both copies of `codeo-track.sh` reads `# codeo-template: 12`.

**Criteria**

| # | Criterion | Verdict | Settled by |
|---|---|---|---|
| 1 | Each input in the table prints without the credential; `authorization: required for this endpoint` prints unchanged | met | rows `auth-json`, `auth-space-colon`, `token-quoted`, `url-slash` and `auth-prose` in `tests/track.test.sh` (`bash tests/run.sh track`: `all cases passed`); the reviewer ran each table input through the head program and confirmed the outputs `"Authorization":"Basic <redacted>`, `Authorization : Basic <redacted>`, `token "<redacted>"`, `https://<redacted>@github.com/x`, and the prose line unchanged |
| 2 | The existing redaction cases in `tests/track.test.sh` still pass | met | `bash tests/run.sh track`: `all cases passed`; the only existing row changed is `auth-prose`, which the issue changes |
| 3 | A fixture for each new shape fails against the code before the change | met | the branch's `tests/track.test.sh` copied onto a detached worktree of `508162f`: `bash tests/run.sh track` exit 1, 25 failing assertions, among them `auth-json`, `auth-space-colon`, `token-quoted`, `token-json`, `url-slash`, `url-port-query`, `auth-prose-http`, `auth-prose-hinted`, `auth-prose-prefixed`, `token-single` and `auth-single` (the rows `url-user-at`, `url-pw-at`, `url-two`, `auth-glued`, `auth-glued-a`, `auth-prose-twice`, `auth-scheme-lower`, `auth-scheme-token` guard what the base code already did or what round 1 got wrong, and pass on the base) |
| 4 | `.devcontainer/README.md` and `docs/home-checkout.md` describe what is redacted as the code does it | met | the reworded sentence (README line 732, home-checkout line 160) is byte-identical in both and was checked clause by clause against `redact_credentials` by the reviewer and by the implementation review: the name once, unquoted, at most one space either side of the colon; three or more lowercase words, first word not `bearer`, `basic` or `token`; the name twice or a name followed by a quote always redacted; the URL clause (last `@` before the first `/` or space, with a `:` before that `/` up to the last `@` before the next space, port plus later `@` loses its host). Two wording gaps are recorded as F8 and F9 (non-blocking: no credential is exposed by either) |
| 5 | The `marker-cut-long` fixture holds enough characters to reach the 200-character cut, so it can fail | met | `assert_eq marker-cut-long 200 "${#c}"` at `tests/track.test.sh:883`; with the fixture shortened by ten characters in a scratch worktree of this branch, `bash tests/run.sh track` fails `cause_cut_never_splits_a_secret - marker-cut-long: want [200] got [196]` (and `marker-cut`) |

**Documentation check.** The plan names `.devcontainer/README.md` and `docs/home-checkout.md` (the same sentence) and `changelog.d/387.md`; all three are changed, the changelog reads `template revision 12`, and no page talks about the issue ("now" appears only in unrelated text of the README line). `docs/troubleshooting.md` states no redaction rule. The rendered `.devcontainer/codeo-track.sh` differs from its template only in the `@REPO_SLUG@` and `@CODENAME@` placeholder lines.

**Review.** An independent review ran on the criteria and the diff (reviewer model `opus`, description `QC review:`, range `508162f..ea4a3d5`, `.codeo` and `docs/plans` excluded, no agy). It built the base and head programs and compared about 85 adversarial lines and the 22 new rows on both: no Critical or Important; "Ready to merge: Yes, with optional fixes". It confirms F1 to F4 of round 1 closed, no leak outside the plan's accepted limits (the prose exemption), the BSD `sed` reasoning (labels and `b` on their own lines, POSIX ERE only; not run), and the rendered copy and manifest consistent. Its five Minors are F7 to F10 below and the locale note under F10.

**Findings**

- F1 (blocking in round 1) — the URL rule stopped at the first `@`: fixed by `2a45ff1`; `https://me@corp.com:hunter2@github.com/o/r.git` and `https://user:p@ss@github.com/x` are fully redacted (rows `url-user-at`, `url-pw-at`).
- F2 (blocking in round 1) — the prose-exemption guard bypass: fixed by `2a45ff1`; a name twice on the line is always redacted (rows `auth-glued`, `auth-glued-a`, `auth-prose-twice`).
- F3 (blocking in round 1) — the pages overclaimed: fixed by `2a45ff1` (row `auth-prose-prefixed`, and the reworded sentence).
- F4 (non-blocking in round 1) — a lowercase scheme word passed as prose: fixed by `2a45ff1` (rows `auth-scheme-lower`, `auth-scheme-token`).
- F5 — closed in part: the single-quote fixtures `token-single` and `auth-single` exist; `authorization="…"` (an `=` for the colon) is still not redacted, as the base code did not redact it (non-blocking, pre-existing, for `/codeo:triage`).
- F6 — non-blocking, pre-existing and unrelated (nothing this change touches: `git diff --name-only origin/main...HEAD` lists no wiki or fingerprint file). `wiki-fingerprint.test.sh` failed again in the whole-suite run on its `fast:` timing bound (a walk of 300 ignored files must finish in 8 seconds), the same assertion as in round 1 and in the implementer's run; it passes alone each time (this round on this branch: `all cases passed`). Three whole-suite runs have now each failed on it, so it is a recurring timing flake of a suite run under load, not this change's; for `/codeo:triage`.
- F7 — non-blocking, `/codeo:plan`'s (the accepted limit of Q1). The prose exemption prints some lines the base code redacted, for example `Authorization: correct horse battery staple`, `authorization: negotiate abc def`, `proxy-authorization: hunter two three` (`templates/containers/.devcontainer/codeo-track.sh:214`). It is the trade-off the engineer chose at Q1 and both pages state it ("a credential written as three or more such lowercase words is not recognised"); real header values (base64, digest parameters, `AWS4-…`) do not take that shape.
- F8 — non-blocking, `/codeo:plan`'s. The pages' "a quoted name is always redacted" does not cover a name quoted only on its left: `"authorization: abc def ghi` prints unchanged (the base code redacted it). No credential-shaped value is exposed; "a quote between the name and the colon" would be exact.
- F9 — non-blocking, wording only. The pages' "the name `Authorization` occurs once" counts the name as a substring: `reauthorization: abc def ghi` prints unchanged. Consistent with the rule; the safe direction when the name is doubled.
- F10 — non-blocking, `/codeo:implement`'s, cosmetic. The comment above `redact_credentials` (`codeo-track.sh:200-207`) says a quote or spaces may come before the colon and a quote after it, but the rule also allows spaces after the colon (the pages are right). Related, theoretical and not reproduced: the prose rule uses `[a-z]`, which in a locale whose ranges collate could match capitals; `[[:lower:]]` or `LC_ALL=C` would remove the doubt (on this host `C`, `C.UTF-8` and `en_US.UTF-8` behave correctly).

**Routing.** No blocking finding: all five criteria are met with this pass's evidence, F1 to F4 of round 1 are fixed, and what remains (F5 in part, F6 to F10) is non-blocking and recorded for `/codeo:triage`. The change is clear to merge.

**Verdict: clear — forward to `/codeo:close`.**


## Log

- 2026-12-14 — round 1: back to /codeo:plan (F1, F2, F3 blocking) · cost: codeo 1.1.1 · 36m · opus-5-5 316k in + 1.8M cached / 16k out · sonnet-5-5 41k in + 3M cached / 12k out · time: model 8m32s · tools 27m25s · network 0m00s · engineer 0m00s · idle 0m00s · wall 35m57s · on linux-x86_64
- 2026-12-14 — round 2: clear, forward to /codeo:close (no blocking finding; F6 recurring flaky wiki-fingerprint timing, F7-F10 minors) · cost: codeo 1.1.1 · 33m · opus-5-5 256k in + 2.5M cached / 22k out · sonnet-5-5 190k in + 1.5M cached / 6k out · time: model 28m38s · tools 4m27s · network 0m00s · engineer 0m00s · idle 0m00s · wall 33m05s · on linux-x86_64
