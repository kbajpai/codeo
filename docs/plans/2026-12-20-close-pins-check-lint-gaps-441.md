# Close the `pins.sh check` lint gaps left by #391 — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `bash tools/pins.sh check` refuses `check && x || true && y`, stops refusing four valid forms, reads `ONBUILD`, a quoted `ADD` source and a download inside a check's own stage, and its header lists exactly what it still cannot see.

**Architecture:** `check_run` already cuts a `RUN` into stages and separators. It gains a per-stage group depth (parentheses and `{ }`, `if … fi`); a `||` or `&` at or below the check's depth after a check is refused whether or not a `&&` follows, and a `;`, `||` or `&` inside a group opened after the check is ignored. The rest are local changes: `apt_re`, `lead_strip`, `flush`, `check_add`, and one new refusal in the check branch. Still a text lint, not a shell parser.

**Tech Stack:** bash 4.3+, `tests/pins.test.sh` (scratch copies of the three Dockerfiles, `add_line`, `run_check`), `shellcheck` 0.11.0.

**Spec:** issue #441 (https://github.com/kbajpai/codeo/issues/441), engineer's answers Q1 and Q2 in `.codeo/441/plan.md`; the findings' origin is `.codeo/done/391/qc.md` round 6.

## Global Constraints

- **Suite and proof.** One suite, `shell` (`bash tests/run.sh`, no `filter`). Every task's proof is `bash tests/run.sh pins image-verify` with exit 0, plus `shellcheck tools/pins.sh tests/pins.test.sh` with no output; the last task also runs the whole `bash tests/run.sh`.
- **The shipped Dockerfiles must keep passing.** `bash tools/pins.sh check` prints nothing and exits 0 on this repository after every task (`check_passes_on_this_repository`). The shipped grouped shape `… && { agy install || true; } && agy --version` is the fixture that must keep passing.
- **Fail-open before fail-closed.** Each task's refusing fixture is written and seen failing before the code; each new accepting fixture is a form the lint refuses today.
- **No shell parser.** Depth is counted from the text of each stage; quoted `(`, `)`, `{`, `}` are counted like any other. The header says so.
- **Out of scope** (issue): the shasum fallback (#398), the example Dockerfile (#392), turning the lint into a parser. `tests/image-verify.test.sh` is not changed; `cannot_fail` there stays stricter than `pins.sh`.
- **Documentation.** No page under `docs/` describes the lint's rules (only `tools/pins.sh`'s header does), so no page moves; the header is Task 6. The changelog fragment is `changelog.d/441.md`, never `CHANGELOG.md`.
- **Environment.** No shared environment is configured; no task needs a lease, and none runs on the engineer's host (text lint, no Docker build).
- **Invariants.** No invariants document is configured.
- **Footprint** (ends this section, as the dossier records it): `files: tools/pins.sh, tests/pins.test.sh, changelog.d/441.md, docs/plans/**`; `wiki: none`; `exclusive: none`; `sequenced: none` unless an overlap question is raised.

## Review Focus

- **A `||` inside `$(…)` after a check** (`C && v="$(cat /v || echo 0)" && sh /a`) passes today and must still pass: parentheses count as depth, so the `||` is inside a group (Task 1 fixture).
- **A `||` in a group that closes before a later ungrouped one** (`{ agy install || true; } && x || true && y`) is refused: the group's `||` is excused, the later one is not (Task 1).
- **A group that opens before the check and closes after its `||`** (`( check && x || true ) && y`) stays refused as today (Task 1 keeps the existing fixtures).
- **Unbalanced closers** (`esac`'s `)` labels, a stray `)`) must not drive depth negative and excuse a later `||`: depth is clamped at 0 (Task 1).
- **Text after `fi` or `}`** is judged at the outer depth again (Task 2).

## File Structure

- `tools/pins.sh` — `check_run`, `lead_strip`, `check_instructions`' `flush`, `check_add`, the header comment.
- `tests/pins.test.sh` — new and rewritten cases beside the existing `check_*` cases (lines ~281-520); the header-words case.
- `changelog.d/441.md` — new.

---

### Task 1: Group depth, so an ungrouped `||` or `&` after a check is refused (F29)

**Files:** Modify `tools/pins.sh`, `tests/pins.test.sh`.

**Interfaces:**
- Produces: in `check_run`, an array `depth[k]` — the group depth *after* stage `k`'s text (counting `(` and `)` characters, and the words `{` and `}`; each clamped so depth never goes below 0) — computed in the same pass as `stages`/`seps`. Task 2 extends the counting; Tasks 3-5 do not touch it.

- [ ] **Step 1: Write the failing cases** in `tests/pins.test.sh`:
  - Rewrite `check_accepts_a_later_or_that_a_final_and_still_guards` so its one line is the shipped shape: `RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && tar -xzf /a -C /opt && { agy install || true; } && test -x /usr/bin/agy`, status 0, output empty. Add to its list the two forms that must keep passing: `… && v="$(cat /v || echo 0)" && sh /a` and `… && ( agy install || true ) && test -x /a`.
  - Add the ungrouped line `RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c - && sh /a || true && test -x /usr/bin/agy` to the list in `check_refuses_a_check_whose_status_is_thrown_away` (status 1, message `cannot fail the build`), and a second line with a group first: `… && sh /a && { agy install || true; } && x || true && test -x /a`, and a third with `&`: `… && sh /a & test -x /a && y`.
- [ ] **Step 2: Run** `bash tests/run.sh pins`. Expected: exit non-zero; the ungrouped lines report status 0 where 1 was wanted; the rewritten case already passes.
- [ ] **Step 3: Implement** the depth array in the cutting loop of `check_run` and replace the `lastor` logic: after a `sha*sum` check at stage `e`, a later separator `||` or `&` whose depth (the depth after the stage before it) is **at or below the check's own depth** sets `bad` to that separator, with no exemption for a following `&&`. Depth above the check's depth is a group opened after it and is ignored. Keep the `;` rule for now (Task 2 changes it). Only the `sha256sum`/`sha512sum` branch applies this, as today.
- [ ] **Step 4: Run** `bash tests/run.sh pins image-verify`. Expected: exit 0; `bash tools/pins.sh check` prints nothing.
- [ ] **Step 5: Commit** `git add tools/pins.sh tests/pins.test.sh` — `fix(pins): refuse an ungrouped || or & after a check, whatever follows (#441)`.

### Task 2: A `;` inside a later group is not a thrown-away check (F31)

**Files:** Modify `tools/pins.sh`, `tests/pins.test.sh`.

**Interfaces:** Consumes Task 1's `depth[]`. Produces: `if`, `then`-branch and `fi` handling in the same counting.

- [ ] **Step 1: Write the failing cases**: `check_accepts_a_semicolon_inside_a_later_group` with, each after `curl … && echo "s  /a" | sha256sum -c -`: `&& if [ -d /x ]; then rm -rf /x; fi && tar -xzf /a`; `&& { tar -xzf /a; rm -f /a; } && true`; `&& ( cd /x; tar -xzf /a ) && true`. And one where the check ends a `then` branch: `RUN if [ -f /k ]; then curl -o /a https://e.test/1 && sha256sum -c /a.sha; else curl -o /a https://e.test/2 && sha256sum -c /a.sha; fi && tar -xzf /a`. All status 0, output empty. Add to the refused list: `… && sha256sum -c /a.sha; tar -xzf /a` and `… && { sha256sum -c /a.sha; } ; tar -xzf /a` (a `;` at the check's own depth).
- [ ] **Step 2: Run** `bash tests/run.sh pins`. Expected: exit non-zero; the four accepting lines fail with `followed later by ;` or `followed by ;`.
- [ ] **Step 3: Implement.** Extend the depth counting with `if`, `while`, `until` as openers and `fi`, `done` as closers (words at a stage's start, after `;`, `then`, `do`, `else`). A `;` after the check is refused only at depth at or below the check's, and the existing rule that a `;` closing a group (`; }`, `; )`, `; fi`) hands over to what follows stays. A check that ends a `then` or `else` branch (the `;` before `else`, `elif` or `fi`) counts like one that ends a group. A loop body still refuses a check at its end (`; done`), as `check_refuses_a_check_whose_status_is_thrown_away` pins.
- [ ] **Step 4: Run** `bash tests/run.sh pins image-verify`. Expected: exit 0.
- [ ] **Step 5: Commit** — `fix(pins): a ; inside a group opened after the check is not a thrown-away check (#441)`.

### Task 3: `2>&1` after an `apt-get install` (F30)

**Files:** Modify `tools/pins.sh` (`apt_re` in `check_run`), `tests/pins.test.sh`.

- [ ] **Step 1: Write the failing case** `check_accepts_a_redirection_after_an_apt_install`: `RUN curl -fsSL https://e.test/a.deb -o /a.deb && echo "s  /a.deb" | sha256sum -c - && apt-get install -y /a.deb >/dev/null 2>&1`, and the same with `&& tar -xzf /x` after it; both status 0, output empty. Add `check_still_cuts_a_real_ampersand_after_apt_install`: `… && apt-get install -y /a.deb & echo done` after the same check is refused.
- [ ] **Step 2: Run** `bash tests/run.sh pins`. Expected: exit non-zero; first line reports `followed later by &`.
- [ ] **Step 3: Change `apt_re`** so the text it strips after `apt-get install` or `apt install` runs through a redirection (`>&N`, `N>&M`, `&>file`) instead of stopping at its `&`. The strip exists only so that a package named `curl` is not read as a download; it must still stop at `;`, `|`, `&&`, `||` and a lone `&`.
- [ ] **Step 4: Run** `bash tests/run.sh pins image-verify`. Expected: exit 0 (`check_accepts_curl_as_an_apt_package_name` and `check_still_catches_a_download_after_an_apt_install` still pass).
- [ ] **Step 5: Commit** — `fix(pins): a redirection after an apt install is not a lone & (#441)`.

### Task 4: A `(` glued to the check's command word (F32)

**Files:** Modify `tools/pins.sh` (`lead_strip`), `tests/pins.test.sh`.

- [ ] **Step 1: Write the failing case** `check_accepts_a_paren_glued_to_the_checks_echo`: `RUN curl -fsSL https://e.test/x -o /a && (echo "s  /a" | sha256sum -c -) && tar -xzf /a` and `… && {echo "s  /a" | sha256sum -c -; } && tar -xzf /a`; status 0, output empty. And a refused twin: `RUN curl -fsSL https://e.test/x -o /a && (tar -xzf /a) && echo "s  /a" | sha256sum -c -` (`uses the download before it is checked`).
- [ ] **Step 2: Run** `bash tests/run.sh pins`. Expected: exit non-zero on the first accepting line.
- [ ] **Step 3: In `lead_strip`**, strip a `(` or `{` glued to the front of the command word, as `has_bang` already does, before the command word is read.
- [ ] **Step 4: Run** `bash tests/run.sh pins image-verify`. Expected: exit 0.
- [ ] **Step 5: Commit** — `fix(pins): a ( glued to the check's echo is not a use before the check (#441)`.

### Task 5: `ONBUILD`, a quoted `ADD`, a download inside a check, a remote `ADD` in the toolchain section (F33, F27, the minors)

**Files:** Modify `tools/pins.sh` (`flush` in `check_instructions`, `check_add`, the `is_check` branch of `check_run`), `tests/pins.test.sh`.

- [ ] **Step 1: Write the failing cases:**
  - `check_reads_onbuild_run_and_add`: `ONBUILD RUN curl -fsSL https://e.test/x -o /a` is refused (`is not checked`); `ONBUILD ADD https://e.test/x /x` is refused (`ADD https://e.test/x`); `ONBUILD RUN curl -fsSL https://e.test/x -o /a && echo "s  /a" | sha256sum -c -` passes. Also lower-case `onbuild run`.
  - `check_refuses_a_quoted_add_source`: `ADD "https://e.test/x" /tmp/x` and `ADD 'https://e.test/x' /tmp/x` are refused; `ADD --checksum=sha256:<64 hex> "https://e.test/x" /tmp/x` passes.
  - `check_refuses_a_download_inside_the_checks_own_stage`: `RUN sha256sum -c <(curl -fsSL https://e.test/x.sha) && sh /a` is refused with a message naming a download inside a check.
  - `check_judges_a_remote_add_inside_the_toolchain_section`: for each of the three files, `ADD https://e.test/x /x` added with `add_line … inside` is refused (the negative control #391 owed; it passes already).
- [ ] **Step 2: Run** `bash tests/run.sh pins`. Expected: exit non-zero; the first three cases fail, the fourth passes.
- [ ] **Step 3: Implement.** In `flush`, accept an optional leading `ONBUILD` (case-insensitive) before `RUN` and `ADD`. In `check_add`, strip one pair of surrounding quotes from each word before the `--checksum`, `$`-source and URL tests. In `check_run`'s `is_check` branch, fault with `line <n>: a check reads a download (curl or wget) in its own command, which nothing checks` when the stage also matches `run_re`.
- [ ] **Step 4: Run** `bash tests/run.sh pins image-verify`. Expected: exit 0; `bash tools/pins.sh check` prints nothing.
- [ ] **Step 5: Commit** — `fix(pins): check reads ONBUILD and a quoted ADD, and refuses a download inside a check (#441)`.

### Task 6: The header names what it still cannot see; changelog fragment

**Files:** Modify `tools/pins.sh` (header), `tests/pins.test.sh` (`pins_sh_header_states_its_floor_and_its_rules`); Create `changelog.d/441.md`.

- [ ] **Step 1: Write the failing assertion**: add four words to the list in `pins_sh_header_states_its_floor_and_its_rules`: `group depth`, `esac`, `a quoted ;`, `ONBUILD`.
- [ ] **Step 2: Run** `bash tests/run.sh pins`. Expected: exit non-zero naming the first missing word.
- [ ] **Step 3: Edit the header.** Replace the sentence that excuses a later `||` followed by `&&` with the new rule (a `||` or lone `&` at the check's group depth or lower is refused whatever follows; one inside a group opened after the check is allowed; depth is counted from `(`, `)`, `{ }` and `if … fi` in the stage text, quoted ones included, clamped at 0). Under "What it cannot see" add: a `;` inside quotes after a check (`echo "done; ok"`) is refused; a `case … esac` after a check is refused because of its `;;`; and keep the existing entries that are still true (the JSON form of `ADD`, an indented `FROM`, `which curl`, a check in an `if` condition). Remove nothing that remains true; `ONBUILD` is now read and is described under the rules. Write `changelog.d/441.md` in the form of `changelog.d/392.md`: `Config schema: 1 (unchanged)`, `Shared state: none`, `Safe to bump mid-workflow: yes`, a blank line, one bullet naming what `pins.sh check` now refuses and no longer refuses (#441).
- [ ] **Step 4: Prove it.** Run `bash tests/run.sh pins image-verify changelog` and `shellcheck tools/pins.sh tests/pins.test.sh`; expected exit 0 and no output. Then the whole suite `bash tests/run.sh`; expected exit 0 and `all cases passed`. Then `bash tools/pins.sh check`; expected no output, exit 0.
- [ ] **Step 5: Commit** — `docs(pins): the header states the new rule and what check still cannot see (#441)`.

---

## Self-review

- **Spec coverage.** Criterion 1: Task 1 (ungrouped refused, shipped agy shape passes). Criterion 2: Tasks 2, 3, 4 (each a passing fixture). Criterion 3: Task 6 (the header; `ONBUILD` is fixed in Task 5 and so is not listed as unseen, which the criterion allows: "if they remain unseen"). Criterion 4: every task's proof, and Task 6's whole-suite run. The Q2 table: ONBUILD, quoted `ADD`, `<(curl)` and the toolchain `ADD` control in Task 5; F28 and `case` in the header, Task 6.
- **Placeholders.** None. Task 1's depth rule and Task 2's `if`/`then` handling are specified by their fixtures; the bodies are the implementer's.
- **Names.** `depth[]` is defined in Task 1 and only extended in Task 2. `apt_re`, `lead_strip`, `flush`, `check_add` are the existing names in `tools/pins.sh`.
