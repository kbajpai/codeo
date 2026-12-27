# Issue #689 — issue

## Where this stands

Problem checked against codeo 1.12.1. Q1-Q3 answered. Draft below, waiting at the review gate.

## Questions

### Q1 — Which fix should the issue ask for?

**Why it matters:** decides the whole issue. Recommended in chat: the setting only, for a solo repository.
**Options:** gate and release post as a GitHub App · a setting that records unpinned as intentional.

**Answer:**
App posting: gate.sh and release.sh mint an installation token and post codeo/gate as that App.

### Q2 — If App posting: must the App key be out of reach of host-runner suites in this issue?

**Why it matters:** an acceptance criterion requiring it adds user or permission separation on the gatekeeper.
**Options:** required here · documented as a limit, follow-up later.

**Answer:**
Key 0600 on the gatekeeper, stripped from env -i, never mounted or shipped to container suites or linuxHost/macHost SSH workers. Document local host-runner same-user access as a known limit and warn on gate.appId with runner host; no OS-user separation.

### Q3 — If App posting: do you run `codeo release` on a machine other than the gatekeeper?

**Why it matters:** release posts codeo/gate too, so that machine would need the key.
**Options:** gatekeeper only · other machines too.

**Answer:**
Gatekeeper only.

## Notes

- `scripts/gate.sh` posts codeo/gate with plain `gh api` (the user's login); `scripts/release.sh` posts it in two places the same way.
- `gate.appId` pinning exists since #616; nothing mints an App token.
- Duplicate search: none found (#616, #566, #579 closed; #682 is about the bypass check).

### Draft

Title: gate: post codeo/gate as a GitHub App so gate.appId can be pinned
Labels: enhancement, priority: medium

    ### Description
    
    `gate.appId` pins the `codeo/gate` required check to a GitHub App: `scripts/rulesets.sh` and `tools/rulesets.sh` write it into the ruleset, and `/codeo:doctor` verifies it. But `scripts/gate.sh` and `scripts/release.sh` post the status with the operator's own `gh` login, and nothing in codeo can post it as an App. Setting `gate.appId` would therefore leave the required check unsatisfiable and block merges.
    
    ### Motivation / Context
    
    Unpinned, anything that can write commit statuses on the repository can post `codeo/gate=success` without a gate run. `/codeo:doctor` warns about this and suggests setting `gate.appId`, which cannot be followed today. Pinning support was added in #616.
    
    ### Key Requirements
    
    - With `gate.appId` set, `codeo gate` and `codeo release` post every `codeo/gate` status with an installation token of that App, including in runs that outlast one token's lifetime. All other GitHub calls keep the operator's login.
    - With `gate.appId` unset, behaviour is unchanged.
    - With `gate.appId` set and no usable token (key missing, unreadable or wider than `0600`, App not installed, permission missing), the run stops with an error naming the cause before any suite or merge. It never falls back to the operator's login.
    - The private key lives only on the gatekeeper, mode `0600`, outside the repository.
    - Neither the key, its location nor a token reaches a suite's environment (including the `env -i` host environment), is mounted or copied into a container suite, or is sent to a `linuxHost` or `macHost` SSH worker. Neither appears in logs, comments or status text.
    - `codeo gate` and `/codeo:doctor` warn when `gate.appId` is combined with a local `runner: "host"` suite.
    - The docs cover creating the App, its permissions, placing the key, the order of turning the pin on, recovery from a blocked merge, and the known limit below.
    
    ### Known limit
    
    A local `runner: "host"` suite runs as the same OS user as the gate, so PR code in it can read the key and post a passing status. Stripping the environment does not prevent this. It is documented and warned about, not solved here.
    
    ### Acceptance Criteria
    - [ ] With `gate.appId` set and a valid key, every `codeo/gate` status from `codeo gate` and `codeo release` is posted with the App's token, and no other call uses it.
    - [ ] A run longer than the token's lifetime still posts its final status.
    - [ ] With `gate.appId` unset, no key is read and statuses are posted as before.
    - [ ] Each unusable-token case stops before any suite or merge, names the cause and posts nothing with the operator's login.
    - [ ] A key file with group or other permissions is refused.
    - [ ] Host, container, Linux SSH and Mac SSH suites receive no key, key location or token.
    - [ ] `codeo gate` and `/codeo:doctor` warn for `gate.appId` with a local host-runner suite, and not without one.
    - [ ] `docs/gate.md` and `docs/configuration.md` cover the items above.
    - [ ] Tests cover these cases.
    
    ### Out of Scope
    
    - Running host suites as a separate OS user.
    - Running `codeo release` with the pin from a machine other than the gatekeeper.
    - A setting that only silences the doctor warning.
    - Creating this repository's App and applying the pin, which the maintainer does once this is released and installed on the gatekeeper.
    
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
    
    - `scripts/gate.sh` (`gate_status`, `gate_host_env_strip`), `scripts/release.sh`, `scripts/rulesets.sh`, `tools/rulesets.sh`, `scripts/doctor.sh`
    - `docs/gate.md`, "The codeo/gate status and ruleset"
    - #616, #566, #579

## Outcome

Filed as #689: post codeo/gate as a GitHub App. Labels: enhancement, priority: medium.

## Log

- 2026-12-27 — Q1-Q3 raised · cost: codeo 1.12.1 · 0m · sonnet-5-6 18k in + 474k cached / 2k out
- 2026-12-27 — approved and filed as #689 · cost: codeo 1.12.1 · 4m · sonnet-5-6 27k in + 1M cached / 8k out
