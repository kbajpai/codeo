# Issue #441 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/441 |
| Branch | `fix/441-close-tools-pins-sh-check` |
| Updated | 2026-12-20 |

## Where this stands

Explored `tools/pins.sh` (`check_run`, `lead_strip`, `check_add`, `check_instructions` and the header), `tests/pins.test.sh`, `tests/image-verify.test.sh`, the three Dockerfiles and #391's `qc.md` and `implement.md`. Every finding was probed on a scratch copy; the results are under Notes. Q1 and Q2 are open: they decide which findings are fixed in code and which are only named in the header. Nothing is drafted until they are answered. The engineer asked for an agy review of the draft (`/codeo:plan agy`); it runs at the review gate.

## Questions

### Q1 — F30, F31 and F32: fix all three in the code, or name some in the header only?

**Why it matters:** the issue accepts either for each one ("a fixture that passes, or a header line that names it"). A fix adds code and a passing fixture to the plan; a header line adds one sentence and leaves the false refusal in place.

What each fix would be:
- **F31** (a `;` inside a later `if … fi` or `{ a; b; }` is refused). The group-depth tracking F29 needs settles this too: a `;`, `||` or `&` inside a group that opens after the check is ignored. No extra code beyond F29's. The `if …; then … check; else … check; fi && x` form needs one more rule: a check that ends a `then` branch (before `; else` or `; elif`) is treated like a check that ends a group.
- **F30** (`2>&1` after an `apt-get install` is read as a lone `&`). One change to `apt_re`, so the strip does not stop at the `&` of a redirection.
- **F32** (a `(` glued to the check's `echo` is refused as "used before checked"). `lead_strip` strips a glued `(` or `{` as `has_bang` already does.

**Options:**
- (a) Fix all three, each with a passing fixture. **Recommended**: F31 comes with F29's change anyway, and F30 and F32 are a few lines each.
- (b) Fix F31 only (it comes with F29); name F30 and F32 in the header.
- (c) Name all three in the header; the depth tracking then only refuses F29 and the `;` rule stays as it is.

**Answer:**
(a) Fix all three (F30, F31 and F32) in code. (engineer, in chat, 2026-12-20)

### Q2 — Which of the other findings does this issue fix, and which does it only name in the header?

**Why it matters:** the acceptance criteria cover F29-F33 only; the issue's text also lists F27, F28, F8 and the deferred minors without saying what to do with each. Each "fix" below is a task with a fixture; each "header" is one sentence; each "nothing" is left as it is.

Probed today on a scratch copy (see Notes):

| Item | Today | Proposed |
|---|---|---|
| F33 `ONBUILD RUN curl …` is not read (passes) | a hole | **fix**: read `ONBUILD RUN` and `ONBUILD ADD` like `RUN` and `ADD`; about three lines in `check_instructions` |
| F27 `ADD "https://…" /x` quoted passes | a hole | **fix**: strip the quotes around an `ADD` word before it is matched |
| `sha256sum -c <(curl …)`: a download inside the check's own stage passes | a hole | **fix**: a check stage that itself holds `curl` or `wget` is refused |
| F28 a quoted `;` after a check (`&& echo "done; ok"`) is refused | false refusal | **header**: a fix needs quote tracking, and the lint relies on cutting inside `"$( … )"` |
| `case … esac` after a check is refused (its `;;`) | false refusal, not recorded before | **header** |
| F8 `sha256sum --check` | already accepted, with a fixture | nothing |
| F8 a check in the condition of an `if` | refused, named in the header | nothing |
| `which curl`, `ls /usr/bin/curl`, an indented `FROM`, the JSON form of `ADD` | named in the header | nothing |
| "no negative control that an `ADD` inside the toolchain section is not judged" | out of date: #392 made `check` judge the section | **fix (test only)**: one fixture that a remote `ADD` inside the section is refused |

The three fixes marked "a hole" let an unchecked download through today; the two false refusals fail closed.

**Options:**
- (a) As proposed in the table. **Recommended.**
- (b) Criteria only: F33 and everything else in the table is named in the header and nothing but F29-F32 changes in the code.
- (c) As proposed, with changes (say which rows).

**Answer:**
(a) The table as proposed: fix the three fail-open gaps (`ONBUILD RUN curl …`, quoted `ADD "https://…"`, `sha256sum -c <(curl …)`); name the two fail-closed false refusals (a quoted `;` and `case … esac` after a check) in the header; add the remote-`ADD`-in-the-toolchain-section test; leave what is already accepted or named. Rewrite `check_accepts_a_later_or_that_a_final_and_still_guards` to the grouped agy shape and move the ungrouped `|| true &&` form to the refused list. (engineer, in chat, 2026-12-20)

## Notes

- 2026-12-20 — Probes on a scratch copy of the three Dockerfiles, `C` being `curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c -`. Passes today (exit 0): `C && sh /a || true && test -x /a` (F29); `C && tar xf /a && { agy install || true; } && agy --version` (the shipped agy shape); `ONBUILD RUN curl …` (F33); `ADD "https://e.test/x" /tmp/x` (F27); `sha256sum --check` (F8); `sha256sum -c <(curl …) && sh /a`; `C && v="$(cat /v || echo 0)" && sh /a`; `C && ( agy install || true ) && agy --version`. Refused today (exit 1): `C && apt-get install -y /a.deb >/dev/null 2>&1` (F30, "followed later by &"); `C && if [ -d /x ]; then rm -rf /x; fi && tar xf /a`, `C && { tar xf /a; rm -f /a; } && true` and `if …; then curl … && check; else curl … && check; fi && tar xf /a` (F31); `curl … && (echo "s  /a" | sha256sum -c -) && tar xf /a` (F32); `C && echo "done; ok"` (F28); `C && case "$(uname -m)" in x86_64) a=1 ;; *) a=2 ;; esac && sh /a`; `C && { [ -x /a ] || { echo no >&2; exit 1; }; } && sh /a`.
- 2026-12-20 — F29's fix turns an existing fixture round: `check_accepts_a_later_or_that_a_final_and_still_guards` in `tests/pins.test.sh` asserts that `… sha256sum -c - && sh /a || true && test -x /usr/bin/agy` passes. That is the F29 shape, so the plan rewrites the case to the grouped agy shape and moves the ungrouped line to the refused list.
- 2026-12-20 — Decided without a question: one pull request; no task runs on the engineer's host (the lint is text only, no Docker build is needed); `changelog.d/441.md` gets a fragment, as #391's `pins.sh check` changes did; `tools/pins.sh` is not in `SHA256SUMS`, so no checksum moves.
- 2026-12-20 — Other workflows in flight: #412 (`fix/412-close-triage-scan-prune-plansdir`, kbajpai, at `init`, waiting on its own plan questions) and #491 (`fix/491-check-ruleset-claims-under-gate`, kbajpai, at `init`). Neither has a footprint yet and neither branch has changed a file, so there is nothing to compare; `overlap.sh` runs again at the hand-off.
- 2026-12-20 — ### agy review — 2026-12-20 (advisory; sent `draft.md` 15407 bytes and `criteria.md` 392 bytes, no repository context). Summary: all four acceptance criteria are met by the plan; no blocking finding. Four non-blocking findings: (1) Tasks 1-2 compare later separators with the check's static depth, so a check inside `if … fi` followed by a new `{ … }` group is falsely refused; compare with the running minimum depth since the check instead. (2) Task 2's `elif`, `else`, `for` and nested-`if` depth rules have gaps (`elif cond; then`, `for … done`, `{ if …; fi; }`). (3) Task 4 accepts `{echo …; }`, which is a shell syntax error, and strips a glued `{`, which is inconsistent with Task 1's word-only `{`. (4) Task 6's header assertion words (`a quoted ;`) do not match the header text it asks for.

- 2026-12-20 — The engineer approved the plan as drafted; agy's four non-blocking findings above were not applied to it.


## Outcome

**Plan:** `docs/plans/2026-12-20-close-pins-check-lint-gaps-441.md`, approved by the engineer as drafted and left unstaged. Shape: a plan under `docs/plans` (six TDD tasks, each proved by `bash tests/run.sh pins image-verify` and `shellcheck`); no reference doc, since this is a scoped fix, not a standing decision.

**Decisions.**
- F29: group-depth tracking in `check_run`; an ungrouped `||` or `&` at or below the check's depth is refused whatever follows. The shipped `{ agy install || true; } && …` shape still passes, and the existing fixture that asserted the hole is rewritten to it (Q2).
- F30, F31, F32 are all fixed in code, each with a passing fixture (Q1).
- Fixed as fail-open gaps: `ONBUILD RUN`/`ADD`, a quoted `ADD` source, a download inside a check's own stage; plus a negative control that a remote `ADD` in the toolchain section is refused (Q2).
- Named in the header only: a quoted `;` after a check (F28) and `case … esac` after a check. Left as they are: F8's `--check` (already accepted) and a check in an `if` condition, `which curl`, an indented `FROM`, the JSON `ADD` (already named).
- Rejected: fixing only F31, or only the criteria (Q1, Q2 options b and c); turning the lint into a parser (out of scope).

**agy review (advisory, ran).** No blocking finding; four non-blocking ones, not applied to the approved plan and recorded in `## Notes`: running-minimum depth instead of the check's static depth; gaps in Task 2's `elif`/`else`/`for`/nested-`if` rules; `{echo …; }` in Task 4's fixture is invalid shell; Task 6's header assertion words do not match its header text. `/codeo:implement` should weigh them as it meets each task.

**Documentation.** No page under `docs/` or the wiki moves; the rules live in `tools/pins.sh`'s header (Task 6). `changelog.d/441.md` is the changelog task.

**Intake questions resolved here.** None; intake left none open.
### Footprint

```
files:      tools/pins.sh, tests/pins.test.sh, changelog.d/441.md, docs/plans/2026-12-20-close-pins-check-lint-gaps-441.md
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-20 — Q1-Q2 raised · cost: codeo 1.4.0 · 3m · fable-5-2 131k in + 1.3M cached / 16k out · time: model 2m38s · tools 0m19s · network 0m00s · engineer 0m00s · idle 0m00s · wall 2m57s · on linux-x86_64
- 2026-12-20 — planned: docs/plans/2026-12-20-close-pins-check-lint-gaps-441.md · cost: codeo 1.4.0 · 22m · fable-5-2 135k in + 1.6M cached / 17k out · sonnet-5-5 150k in + 1.5M cached / 16k out · agy 17k in + 12k cached / 35k out (33k thinking, 3m50s, 1 run) · time: model 8m46s · tools 0m24s · network 0m11s · engineer 12m35s · idle 0m00s · wall 21m56s · on linux-x86_64
