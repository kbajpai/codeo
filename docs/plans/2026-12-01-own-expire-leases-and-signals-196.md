# Own and expire leases and live signals, with an audited steal — Implementation Plan (#196)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make leases and live signals owned (by login and checkout), expirable and safe to take, with an audited `lease steal` of a stale holder and a confirmation when a second session works a live issue.

**Architecture:** *Signals* move to one ref per login and machine, `refs/codeo/live/<N>/<login>/<machine>` (web: `refs/heads/codeo-live/<N>/<login>/<machine>`), so two logins never share a ref; `clear` and `sweep` touch only the caller's refs. A new `live.sh others` lists the other live sessions on the lock's issue, and `lock.sh verify` (step 0 of `plan`, `implement`, `qc`, `close`) exits 3 naming them until the engineer confirms with `--confirm-live`. *Leases* record `by:` and `checkout:`; `take`, `release`, `release-all` and `check` compare both; `take` publishes the lease first (the push is the compare-and-swap) and only then runs the environment hooks, so a loser runs none; the wait queue is ordered by the order origin accepted the waits, not by their `since:` stamps; and `lease steal` moves a stale lease to the caller in one commit, with a record under `leases/stolen/`.

**Tech Stack:** bash (4.3+ under `scripts/`, `lib/` and `tests/`), `git`, `gh`, `jq`. Tests are `tests/*.test.sh`, run with `bash tests/run.sh <pattern>`.

**Spec:** [`.codeo/196/plan.md`](../../.codeo/196/plan.md) (Q1-Q5 and their answers) and issue #196 (`.codeo/196/issue.md`). Parent tracker: #194. No separate `$DOCS` reference doc: the choices are under *Decisions*.

## Global Constraints

- **Plain bash.** No committed file requires Python. `scripts/`, `lib/` and `tests/` may use `jq`. The container-side copies (`.devcontainer/`, `.sbx/`, `templates/containers/`) are not touched.
- **Tests.** A test that runs real `git` sets `GIT_CONFIG_GLOBAL=/dev/null`, `GIT_CONFIG_NOSYSTEM=1` and `XDG_CONFIG_HOME=<scratch>` (as `tests/live.test.sh` and `tests/intake-lease.test.sh` already do). No `producer | grep -q` in a test (`tests/pipefail-safe.test.sh`): write `grep -q X <(producer)` or `grep -q X <<<"$v"`. A test that bounds time uses a bound well above idle time. A new race case repeats five times with fresh origins.
- **Skill text.** A skill calls a script only as `bash "${CLAUDE_PLUGIN_ROOT}/scripts/<name>.sh"`. A changed `<!-- rule: <id> -->` sentence needs its `docs/skills-inventory.md` bullet changed to match, then `bash tests/inventory.test.sh --update`, committing `tests/fixtures/skills-inventory.rules.sha256`. Tests pin skill wording (`tests/plan-skill.test.sh`, `implement-skill.test.sh`, `qc-skill.test.sh`, `close-skill.test.sh`, `closing-exits.test.sh`): a task that changes a pinned sentence changes the pin in the same task, test first.
- **Exclusive resources.** This plan edits the `plan`, `implement`, `qc` and `close` skills and their `*-skill.test.sh` files, so its footprint lists `skill:plan`, `skill:implement`, `skill:qc` and `skill:close`, and step 10 takes those four leases before the hand-off. The project configures no `environment`, so no task carries a lease marker and none runs on the engineer's host.
- **Compatibility.** A signal or lease written by codeo 1.0.14 or earlier (the two-segment signal ref; a lease with no `checkout:` line) is still read: `list` lists old signals, a lease without `checkout:` is compared on login alone. Nothing new is read from an old file, and the changelog fragment says the bump is not safe mid-workflow (an old and a new codeo on one issue publish two signals for one session until the old one's expires).
- **Out of scope** (issue): changing what the hooks do; hard-refusing a second session (the confirmation is asked, never enforced by a hook); a lease TTL that expires by itself (staleness only enables a `steal`, it never removes a lease).
- **Invariants:** no invariants document is configured (`.invariants` is absent), so there is no invariants check.
- **Documentation:** this change moves `docs/handoff.md` (the lock's verify checks, the live-signal bullet and its diagram, the leases bullets and the environment lease), `docs/dossier.md` (the `intake.sh lease` bullet, the lease file's fields and the new `stolen/` records), `docs/skills.md` and `docs/skills-inventory.md`; Task 11 owns them. The changelog fragment is `changelog.d/196.md`, never `CHANGELOG.md`.
- **Order.** Signals (Tasks 1-5), then leases (Tasks 6-9), then skill text (Task 10), then documentation (Task 11). Every task is provable by `bash tests/run.sh <pattern>` in this checkout.

## Decisions

| Question | Decision | Rejected |
|---|---|---|
| When a holder is stale (Q1) | no live signal **and** no sign of life newer than `CODEO_LEASE_STALE_SECONDS` (default 86400) | signal alone (an idle holder is stealable after 15 minutes) |
| Same issue, other checkout (Q2) | the issue's recorded owner may `steal` it without the age bound; a live signal still refuses | strict, no third path; same login suffices |
| Shape of the steal (Q3) | one verb, `lease steal <resource> <N> "<reason>"`, one commit, queue respected | steal only frees; same-issue only |
| Second session (Q4) | `lock.sh verify` exits 3 once per other live session until `--confirm-live`; the same login on another machine counts | every step every time; `init` only |
| Shape (Q5) | one plan, one pull request | two issues |
| Signal isolation | the login is in the ref path | `--force-with-lease` on the shared ref |
| Queue clock | order by acceptance order on the intake branch; durations clamped to the reader's `now` | trusting `since:` |

**My calls, not asked** (the engineer reviews them with this draft):

- *Sign of life* is the newest of the lease's `since:` (clamped to now) and the committer time of origin's tip of the lease's `branch:`, not "the newest beat seen": a clean session end deletes its signal, and every step pushes a dossier commit, so the branch tip is the evidence that survives. Q1's wording left this open.
- The owner path of Q2 skips only the age bound. A holder whose signal is live still refuses a steal from anyone, the owner included, because "a live holder cannot" is an acceptance criterion; a session that ended cleanly has already deleted its signal.
- `verify` fails open on an unreadable signal (it says so in its pass note), as signals are information; `steal` fails closed on one.
- `release-all` leaves a lease its caller does not hold, says which, and exits 1, so `/codeo:close` keeps its lock and names the fix instead of reporting a clean exit.
- Every lease verb that writes needs a resolved login (`codeo_whoami`, the unverified web login included) and refuses without one; it no longer falls back to `git config user.email`. `list` still never calls `gh`, and `check` calls it only when the lease records a `checkout:`.
- A hook that fails after the lease was published removes the lease again in a second commit, then runs `revoke`; the hooks now see the lease as published (`lease check` from inside a hook answers 0).

```mermaid
flowchart TD
    S["lease steal R N reason"] --> H{R held?}
    H -- no --> X1["refuse: use take"]
    H -- yes --> M{caller already the holder?}
    M -- yes --> X2["refuse: already holds"]
    M -- no --> Q{another waiter has right of way?}
    Q -- yes --> X3["refuse: names whose turn"]
    Q -- no --> L{"holder's live signal (login, checkout) fresh?"}
    L -- "yes, or unreadable" --> X4["refuse: live, or cannot read"]
    L -- no --> O{"caller is owner of the lease's issue (lock.sh verify)?"}
    O -- yes --> P
    O -- no --> A{"last sign of life older than the stale bound?"}
    A -- no --> X5["refuse: not stale, says when it will be"]
    A -- yes --> P["one commit: lease to caller + stolen/ record + drop caller's wait; push is the compare-and-swap"]
    P --> K["environment resource: start, preflight, activate; a failure releases the lease again"]
```

```mermaid
flowchart LR
    A["alice, container codeo-12"] -->|beat| RA["refs/codeo/live/12/alice/codeo-12"]
    B["bob, container codeo-12"] -->|beat| RB["refs/codeo/live/12/bob/codeo-12"]
    RA --- V["lock.sh verify as bob: exit 3, alice on codeo-12, 4m ago"]
    B -->|"clear / sweep"| RB
```

## File Structure

| File | Change |
|---|---|
| `lib/machine.sh` (new) | the machine label, extracted from `scripts/live.sh` so a lease and a signal name a checkout the same way |
| `scripts/live.sh` | per-login refs, own-only `clear` and `sweep`, `others` |
| `scripts/github.sh` | `ref put\|delete` accepts the login segment |
| `scripts/lock.sh` | `verify` asks about other live sessions: exit 3, `--confirm-live`, `--no-live` |
| `scripts/intake.sh` | owned leases, take-then-hooks, queue order, `lease steal`, `stolen/` records |
| `skills/plan/SKILL.md`, `skills/implement/SKILL.md`, `skills/qc/SKILL.md`, `skills/close/SKILL.md` | exit 3 of `verify`; refusals of `take`/`release`; `steal` only on the engineer's say-so |
| `tests/live.test.sh`, `tests/github.test.sh`, `tests/lock-verify.test.sh`, `tests/intake-lease.test.sh`, `tests/plan-skill.test.sh`, `tests/implement-skill.test.sh`, `tests/qc-skill.test.sh`, `tests/close-skill.test.sh`, `tests/fixtures/skills-inventory.rules.sha256` | cases for every acceptance criterion; pins updated |
| `docs/handoff.md`, `docs/dossier.md`, `docs/skills.md`, `docs/skills-inventory.md`, `changelog.d/196.md` | documentation (Task 11) |

### Footprint

```
files:      lib/machine.sh, scripts/live.sh, scripts/github.sh, scripts/lock.sh, scripts/intake.sh, skills/plan/SKILL.md, skills/implement/SKILL.md, skills/qc/SKILL.md, skills/close/SKILL.md, tests/live.test.sh, tests/github.test.sh, tests/lock-verify.test.sh, tests/intake-lease.test.sh, tests/plan-skill.test.sh, tests/implement-skill.test.sh, tests/qc-skill.test.sh, tests/close-skill.test.sh, tests/fixtures/skills-inventory.rules.sha256, docs/handoff.md, docs/dossier.md, docs/skills.md, docs/skills-inventory.md, changelog.d/196.md
wiki:       none
exclusive:  skill:plan, skill:implement, skill:qc, skill:close
sequenced:  none
```

## Review Focus

- The take-then-hooks reorder (Task 8) changes what an environment hook can observe, and rewrites the existing `HOOK_STEAL_AT`/`published|unpublished` cases of `tests/intake-lease.test.sh`.
- The queue order (Task 7) cannot be fully clock-free: git has no server clock, so a right-of-way *duration* still compares a commit time with the reader's `now`. The plan clamps rather than removes it, and the docs say so.
- `verify`'s exit 3 is a new status in a step every skill runs first (Tasks 5 and 10).

---

### Task 1: One machine label for signals and leases

**Files:** create `lib/machine.sh`; modify `scripts/live.sh`, `tests/live.test.sh`.

**Interfaces:** `codeo_machine_label <host>` prints the label `live.sh machine_label` prints today (from `CODEO_MACHINE`, else the saved web label, else the lock's volume, sandbox or session, else `hostname`); `codeo_ref_label <text>` is today's `ref_label`. `lib/machine.sh` sources nothing and prints nothing at source time, like `lib/identity.sh`; the lock's fields are read through `$CODEO_STATE_DIR/active`.

- [ ] **Step 1: Write the failing case** in `tests/live.test.sh`: `machine_label_is_shared` runs `bash -c 'source lib/machine.sh; codeo_machine_label container'` in a scratch checkout whose lock names `volume: codeo-9` and expects `codeo-9`; a second expects `web-abcdef12` for a web lock with `session: cse_abcdef123456`.
- [ ] **Step 2: Run, expect failure** — `bash tests/run.sh live` → `lib/machine.sh: No such file`.
- [ ] **Step 3: Implement.** Move `ref_label`, `label_file`, `saved_label`, `lock_field`, `machine_label` into `lib/machine.sh` under the `codeo_` prefix; `live.sh` sources it and calls them. No behaviour change: every existing case in `tests/live.test.sh` and `tests/live-signal.test.sh` still passes.
- [ ] **Step 4: Run, expect pass; commit** `refactor(live): the machine label lives in lib/machine.sh, shared with leases (#196)`.

**Proof of done:** `bash tests/run.sh live` → `all cases passed`.

### Task 2: `github.sh ref` accepts the login segment

**Files:** modify `scripts/github.sh`, `tests/github.test.sh`.

**Interfaces:** `ref put|delete` accepts `refs/codeo/live/<issue>/<machine>` (old) and `refs/codeo/live/<issue>/<login>/<machine>` (new), each segment `[A-Za-z0-9._-]+`, no `..`.

- [ ] **Step 1: Write the failing cases:** `ref_put_accepts_login_segment` (three-segment ref, stubbed `gh`, exit 0), `ref_put_rejects_four_segments`, `ref_put_rejects_dotdot_in_login`; the existing two-segment cases stay.
- [ ] **Step 2: Run, expect failure** — `bash tests/run.sh github`.
- [ ] **Step 3: Implement** the regex `^refs/codeo/live/[0-9]+/[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)?$` and update the error text and the header comment.
- [ ] **Step 4: Run, expect pass; commit** `feat(github): ref put/delete takes a per-login signal ref (#196)`.

**Proof of done:** `bash tests/run.sh github` → `all cases passed`.

### Task 3: One signal per login and machine; `clear` removes only the caller's

**Files:** modify `scripts/live.sh`, `tests/live.test.sh`.

**Interfaces:** `read_lock` sets `signal_ref=refs/codeo/live/<N>/<login>/<machine>` and `push_ref` (web: `refs/heads/codeo-live/<N>/<login>/<machine>`), `<login>` being `codeo_ref_label` of the login `user_label` resolved (`unknown` when none); `beat` publishes it, `clear` deletes exactly it. `list` and `fetch` need no change (they read each ref's message and accept either layout).

- [ ] **Step 1: Write the failing cases:** `two_logins_two_signals` (two clones of one origin, stub login `alice` then `bob`, same machine label: after both beat, origin holds two refs and `list --tsv` shows two rows; neither beat moved the other's sha); `clear_leaves_other_login` (alice clears; bob's ref and row remain; alice's is gone); `old_layout_still_listed` (a planted `refs/codeo/live/12/codeo-12` shows in `list`); `clear_leaves_old_layout_ref`; `login_with_odd_characters_is_a_valid_ref` (login `a b@c` → label `a-b-c`); the existing path assertions are rewritten to the new shape.
- [ ] **Step 2: Run, expect failure** — `bash tests/run.sh live`.
- [ ] **Step 3: Implement.** `read_lock` resolves the login (bounded, as `user_label` already is) once per call. Update the header comment: the ref shape, and the limit that the same login on two hosts with one volume name still shares a ref (set `CODEO_MACHINE`).
- [ ] **Step 4: Run, expect pass; commit** `feat(live): one signal per login and machine; clear removes only its own (#196)`.

**Proof of done:** `bash tests/run.sh live` → `all cases passed`.

### Task 4: `sweep` removes only the caller's signals

**Files:** modify `scripts/live.sh`, `tests/live.test.sh`.

**Interfaces:** `sweep` runs `fetch`, then deletes on origin each `refs/heads/codeo-live/<N>/<login>/*` of the caller's login, and each old-layout `refs/heads/codeo-live/<N>/<machine>` whose commit message names the caller as `user:`; any other login's branch is left. Still a no-op for a web host and for another issue's branches.

- [ ] **Step 1: Write the failing cases:** `sweep_leaves_other_login` (alice and bob web branches on origin; alice sweeps; bob's remains), `sweep_removes_own_old_layout_branch`, `sweep_leaves_other_logins_old_layout_branch`, `sweep_leaves_other_issue`; the existing sweep cases move to the new path.
- [ ] **Step 2: Run, expect failure** — `bash tests/run.sh live`.
- [ ] **Step 3: Implement.** A fetch failure prints the existing `live: could not sweep —` line and deletes nothing.
- [ ] **Step 4: Run, expect pass; commit** `fix(live): sweep removes only the caller's web signals (#196)`.

**Proof of done:** `bash tests/run.sh live` → `all cases passed`.

### Task 5: `live.sh others`, and `verify` asks about a second session

**Files:** modify `scripts/live.sh`, `scripts/lock.sh`, `tests/live.test.sh`, `tests/lock-verify.test.sh`.

**Interfaces:**
- `live.sh others` prints, for the lock's issue, one `user<TAB>machine<TAB>host<TAB>age` row per live signal that is not this login on this machine; exit 0 (also with no rows), exit 1 and one `live:` line when the signals cannot be fetched.
- `lock.sh verify [--override "<words>"] [--confirm-live "<words>"] [--no-live]`. After ownership and version pass, unless `--no-live`, it runs `live.sh others` and drops rows already confirmed in this checkout (`<git dir>/codeo-live-confirmed`, lines `<N>\t<user>\t<machine>`). Any row left: exit **3** and one line `codeo: #<N> is live in another session — <user> on <machine> (<host>), <age> ago; ask the engineer, then run verify again with --confirm-live "<their words>"`. `--confirm-live` (words required) appends `- <date> — confirmed: <login> alongside <user> on <machine>: "<words>"` under the local `init.md`'s `## Notes` (the override line's mechanism), adds each row to the confirmed file and passes. An unreadable signal passes with the note `live signals unreadable`.

- [ ] **Step 1: Write the failing cases.** `live.test.sh`: `others_excludes_self`, `others_includes_same_login_other_machine`, `others_empty_exit_0`, `others_fetch_failure_exit_1`. `lock-verify.test.sh`, with `live.sh` stubbed through a plugin copy: `second_session_exit_3_names_it`, `confirm_live_passes_and_records_note`, `confirmed_session_not_asked_again`, `a_new_session_after_confirm_asks_again`, `confirm_live_needs_words`, `no_live_skips_the_check`, `unreadable_signal_passes_with_note`, `ownership_refusal_comes_first` (a foreign owner never reaches the live check), `override_and_confirm_together`.
- [ ] **Step 2: Run, expect failure** — `bash tests/run.sh live && bash tests/run.sh lock-verify`.
- [ ] **Step 3: Implement** both; add `--confirm-live` and `--no-live` to `verify`'s usage text and header comment, and the exit-3 line to its documented statuses.
- [ ] **Step 4: Run, expect pass; commit** `feat(lock): verify shows another live session and asks before continuing (#196)`.

**Proof of done:** `bash tests/run.sh live && bash tests/run.sh lock-verify` → `all cases passed`.

### Task 6: Leases record who and where, and refuse the wrong caller

**Files:** modify `scripts/intake.sh`, `tests/intake-lease.test.sh`.

**Interfaces:**
- The lease file is `issue, branch, by, checkout, since, purpose[, override][, stolen-from]`; a wait file has `checkout:` too. `by:` is the login from `codeo_whoami`; `checkout:` is `codeo_machine_label` of the lock's host (`local` with no lock). A write verb with no resolvable login dies with `codeo_whoami`'s `codeo:` line.
- *Same holder* means same login (case-insensitive) and, when the lease has a `checkout:` line, the same checkout.
- `take` of a lease its issue holds from another checkout or login: refused, exit 1, no hook run, the line `intake: #<N> holds <resource> — taken by <by> in <checkout> since <since>; this is <login> in <checkout>. Its recorded owner can take it over with: intake.sh lease steal <resource> <N> "<reason>"`. `release` by anyone but the holder: `intake: <resource> is held by <by> in <checkout> (#<M>) — only the holder releases it, or steals it once it is stale`. `release-all` leaves a lease whose holder is another checkout, prints the same line, and exits 1 after releasing the rest. `check` exits 1 naming the holder when the lease's `by:`/`checkout:` is not the caller's.
- `lease list --tsv` gains a sixth column, `checkout` (empty for an old lease).

- [ ] **Step 1: Write the failing cases.** First change the test header's `gh` stub to answer `gh api user -q …` with `${LEASE_LOGIN:-tester}<TAB>User` (and `user login` through it), so cases can switch login per call; rewrite the cases that relied on `git config user.email`. New cases: `release_by_other_login_refused` (alice takes; bob's release exits 1 and the lease is unchanged), `release_by_other_checkout_refused`, `retake_other_checkout_refused_and_runs_no_hooks` (environment resource; `HOOK_LOG` stays empty; the line names the holder), `holder_retake_still_runs_hooks`, `release_all_leaves_foreign_holder_exit_1`, `check_other_checkout_exit_1`, `check_gates_a_deploy_on_the_holding_checkout` (a stub deploy command exits with `lease check`'s status: it deploys from the holder and not from a second checkout of the issue), `old_lease_without_checkout_compares_login_only`, `no_login_refuses_write_verbs`, `list_tsv_has_checkout_column`.
- [ ] **Step 2: Run, expect failure** — `bash tests/run.sh intake-lease`.
- [ ] **Step 3: Implement** a `lease_who` helper (login, checkout) and `same_holder <commit> <path>`; apply it in `take`'s held-by-this-issue branch, `release`, `release-all`, `check` and the file writers. Update the header comment (lease verbs now need a login: `check` only when the lease records a checkout).
- [ ] **Step 4: Run, expect pass; commit** `feat(lease): leases record by and checkout, and only their holder re-takes or releases (#196)`.

**Proof of done:** `bash tests/run.sh intake-lease` → `all cases passed`.

### Task 7: The queue is ordered by what origin accepted

**Files:** modify `scripts/intake.sh`, `tests/intake-lease.test.sh`.

**Interfaces:** `queue_rows` orders the waits by the position of the commit that added each wait file on origin's intake branch (`git rev-list --count <adding commit>`), not by `since:`. Each right-of-way start is clamped: never later than now, never earlier than the previous wait's start, as today never earlier than the lease's freeing. `since:` is shown and no longer sorts.

- [ ] **Step 1: Write the failing cases:** `queue_order_ignores_since` (#8 waits first with `since: 2099-…`, #9 waits second with `since: 2000-…`: #8 has right of way first), `future_since_cannot_extend_right_of_way` (a wait stamped a year ahead ends no later than now plus the grace), `past_since_cannot_jump_the_queue`, `existing_grace_cases_unchanged`.
- [ ] **Step 2: Run, expect failure** — `bash tests/run.sh intake-lease`.
- [ ] **Step 3: Implement.** Document the remaining limit in the header: a commit time is the writer's clock, so a duration is measured from it and clamped, never trusted.
- [ ] **Step 4: Run, expect pass; commit** `fix(lease): queue order is the order origin accepted the waits, not their stamps (#196)`.

**Proof of done:** `bash tests/run.sh intake-lease` → `all cases passed`.

### Task 8: Take the lease first, then run the hooks

**Files:** modify `scripts/intake.sh`, `tests/intake-lease.test.sh`.

**Interfaces:** for the environment resource, `take` runs the pre-checks (base contains `origin/<base>`, holder, queue), publishes the lease, and only then runs `start`, `preflight`, `activate`. A hook that exits non-zero removes the lease in a second commit (own wait is not restored), runs `revoke` and exits 1 with the existing `intake: <resource> refused — the <name> hook exited <n>` line. The EXIT/INT/TERM trap goes up after the publish and does the same. A take whose push loses the race re-reads the holder and runs no hook and no `revoke`.

- [ ] **Step 1: Write the failing cases:** `two_takers_one_wins_runs_no_hooks_for_the_loser` (two clones race with `&`, repeated 5 times with fresh origins: exactly one exit 0, `HOOK_LOG` holds `start`, `preflight`, `activate` once and no `revoke`); `hooks_see_the_lease_published`; `failing_hook_removes_the_lease_and_revokes` (for each of the three hooks); `interrupted_take_removes_the_lease`; `unpublish_failure_names_the_release_command`; the cases that expected `unpublished` or `HOOK_STEAL_AT` are rewritten to the new order.
- [ ] **Step 2: Run, expect failure** — `bash tests/run.sh intake-lease`.
- [ ] **Step 3: Implement.** Keep the holder's own re-take as it is (hooks run again, lease and activation kept). Update the header comment's *The hooks* and *lease take* paragraphs.
- [ ] **Step 4: Run, expect pass; commit** `fix(lease): publish the lease before the hooks run, so a loser runs none (#196)`.

**Proof of done:** `bash tests/run.sh intake-lease` → `all cases passed`.

### Task 9: `lease steal`

**Files:** modify `scripts/intake.sh`, `tests/intake-lease.test.sh`.

**Interfaces:** `intake.sh lease steal <resource> <N> "<reason>"`, reason required.
- Refused, exit 1 and one line each, when: the resource is not held; the caller already holds it; another waiter has right of way (names whose turn, as `take` does); the holder's live signal (issue `<M>`, login `by:`, machine `checkout:` when recorded) is fresh, or the signals cannot be fetched; and — unless the caller is the recorded owner of the lease's issue (`lock.sh verify --no-live` passes, and `<M>` equals `<N>`) — the holder's last sign of life is newer than `CODEO_LEASE_STALE_SECONDS` (default 86400), the line saying when it will be stale.
- Sign of life: the newest of the lease's `since:` (clamped to now) and the committer time of origin's tip of the lease's `branch:` (a missing branch counts for nothing).
- Success is one commit: the lease rewritten to the caller (`stolen-from: #<M> by <login> in <checkout>` appended), `leases/stolen/<lease-file>-<N>-<UTC yyyymmddThhmmssZ>.md` added (resource, who stole and from which issue and checkout, the old holder's `since:`, its last sign of life and the evidence it came from, the reason), and the caller's own wait dropped; the push is the compare-and-swap, retried as `take` does. An environment resource then runs its hooks as in Task 8; on a hook failure the lease is released and the `stolen/` record stays. `hooks.onLeaseChange` runs.
- `lease list` prints `stolen-from` for a lease that has it.

- [ ] **Step 1: Write the failing cases:** `steal_refused_for_live_holder` (a fresh signal planted for the holder), `steal_refused_when_signals_unreadable`, `steal_refused_within_stale_bound`, `steal_allowed_when_stale` (set `CODEO_LEASE_STALE_SECONDS=1` and wait, or backdate the lease and branch commit; record file exists with the reason and the holder), `steal_by_owner_skips_age_not_live` (same issue, other checkout), `steal_respects_queue`, `steal_not_held_refused`, `steal_own_refused`, `steal_needs_reason`, `two_simultaneous_steals_one_wins` (repeat 5 times), `stolen_record_survives_release`, `steal_environment_runs_hooks_once`, `steal_hook_failure_releases_and_keeps_record`, `steal_drops_callers_wait`.
- [ ] **Step 2: Run, expect failure** — `bash tests/run.sh intake-lease`.
- [ ] **Step 3: Implement** `steal` with a `sign_of_life` helper (the live read goes through `live.sh fetch` and `live.sh list --tsv`); add it to the usage line, the header comment and `release-all`'s "nothing is removed" note (`stolen/` is never removed).
- [ ] **Step 4: Run, expect pass; commit** `feat(lease): an audited steal of a stale holder's lease (#196)`.

**Proof of done:** `bash tests/run.sh intake-lease` → `all cases passed`.

### Task 10: The skills tell the engineer what the scripts now say

**Files:** modify `skills/plan/SKILL.md`, `skills/implement/SKILL.md`, `skills/qc/SKILL.md`, `skills/close/SKILL.md`, `docs/skills-inventory.md`, `tests/plan-skill.test.sh`, `tests/implement-skill.test.sh`, `tests/qc-skill.test.sh`, `tests/close-skill.test.sh`, `tests/fixtures/skills-inventory.rules.sha256`.

**Interfaces:**
- In each of the four skills' step 0 `verify` paragraph: on exit **3**, print its line, ask the engineer whether to continue alongside that session, and run `verify --confirm-live "<their words>"` only on their answer in so many words; never inferred. Exit 1 still stops.
- `implement` and `qc` (their `lease take`/`lease check` text): a `take` refused because another checkout holds the issue's lease prints the holder; the skill reports it and stops; `lease steal` is run only when the engineer says so in so many words, with their words as the reason. `close`: `release-all` exiting 1 keeps the lock (already its rule for a failed release) and names the holder from the line.

- [ ] **Step 1: Change the pins first:** one pin per skill for the exit-3 sentence; `implement-skill.test.sh` and `qc-skill.test.sh` pin the steal-only-on-words sentence; `close-skill.test.sh` pins the `release-all` exit-1 sentence.
- [ ] **Step 2: Run, expect failure** — `bash tests/run.sh skill`.
- [ ] **Step 3: Edit the four skills,** update the inventory bullet of every rule whose text changed (`plan-10`, and the matching `implement`, `qc` and `close` bullets), then `bash tests/inventory.test.sh --update`.
- [ ] **Step 4: Run, expect pass; commit** `feat(skills): confirm a second live session, and steal a lease only on the engineer's words (#196)`.

**Proof of done:** `bash tests/run.sh skill && bash tests/run.sh inventory` → `all cases passed`.

### Task 11: Documentation and changelog

**Files:** modify `docs/handoff.md`, `docs/dossier.md`, `docs/skills.md`, `docs/skills-inventory.md`; create `changelog.d/196.md`.

**Interfaces:**
- `docs/handoff.md` → *The lock*, check 4's neighbour: `verify`'s exit 3 and `--confirm-live`; → *Who is working right now*: the per-login ref shape, own-only `clear`/`sweep`, the sequence diagram's refs and a line for `live.sh others`; → *Leases and their queue*: owners, `steal`, the queue's order, the clock limit; → *The environment lease*: the hooks now run after the take is published, and a failing hook releases it.
- `docs/dossier.md` → the `intake.sh lease` bullet and the *Nothing is removed* bullet: `by`, `checkout`, `stolen-from`, `leases/stolen/`.
- `docs/skills.md` and `docs/skills-inventory.md`: the sentences Task 10 changed, and the new refusals.
- `changelog.d/196.md`, in the form `CONTRIBUTING.md → Changelog entries` gives, with `Shared state:` (new signal ref shape, `leases/stolen/`, `checkout:` on leases) and `Safe to bump mid-workflow:` (no) lines.

- [ ] **Step 1: Run the baseline** — `bash tests/run.sh readme && bash tests/run.sh skills-doc`: both pass before the edit.
- [ ] **Step 2: Edit the pages** as listed; any new `scripts/`, `lib/` or `docs/` path you backtick must exist. Flows are Mermaid; the two diagrams above are the starting point for the lock and lease flows.
- [ ] **Step 3: Write `changelog.d/196.md`; run the whole suite and the dossier check** — `bash tests/run.sh` and `bash scripts/dossier-check.sh 196`.
- [ ] **Step 4: Commit** `docs: owned leases and signals, the audited steal and the second-session confirmation (#196)`.

**Proof of done:** `bash tests/run.sh` → `all cases passed`.
