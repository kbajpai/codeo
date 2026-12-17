# Issue #456 — plan

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/456 |
| Branch | `feat/456-support-authenticated-github-fetches-clones` |
| Updated | 2026-12-17 |

## Where this stands

Round 1 is done. Q1-Q6 are answered, the plan is approved by the engineer and written to `docs/plans/2026-12-17-private-repo-auth-456.md` (unstaged). Nothing is open; the next step is `/codeo:implement`.

## Questions

### Q1 — With a token present, which route fetches release files, and does it ever fall back to the public one?

**Why it matters:** this fixes the shape of every download in `install.sh` and in the host command
(`fetch_curl`, `upd_fetch`, `upd_fetch_sums`, `ensure_home`), and which existing tests keep their exact
`curl` argv. The Contents API (`https://api.github.com/repos/<o>/<r>/contents/<path>?ref=<tag>` with
`Accept: application/vnd.github.raw`) is the one route that works for a private repository and for a tag.
`raw.githubusercontent.com` with a bearer header also works for private repositories but only for
tokens it accepts. The token goes in a `curl -K -` config on stdin, never in argv.
**Options:**
- *(a) token present → authenticated Contents API only; no token → today's `raw.githubusercontent.com`
  path, byte-identical argv, so the existing tests are untouched.* Token sources, my call: `GH_TOKEN`,
  then `GITHUB_TOKEN`, then `gh auth token` when `gh` is installed. `install.sh --cli-only` still
  never *requires* `gh`.
- *(b) always try unauthenticated first and retry with the token on a 404.* Public installs never send a
  token, but a private repository's 404 is then indistinguishable from "no such file", and every private
  install pays a failed request first.
- *(c) `gh api` only.* Simplest to stub, but `--cli-only` would then need `gh`, which its help says it
  never does.

Recommend (a).

**Answer:**
(a). Authenticated Contents API (`Accept: application/vnd.github.raw`, token through `curl -K -` on stdin, never in argv) when a token is present (`GH_TOKEN`, then `GITHUB_TOKEN`, then `gh auth token`); today's `raw.githubusercontent.com` path with byte-identical argv when none is. Validate and strip control characters and quotes before the token is written into the `curl -K -` config.

### Q2 — What does a private release's missing or unreadable `SHA256SUMS` do?

**Why it matters:** today a 404 on `SHA256SUMS` is one note and the install goes on unverified (old
releases publish none). With an authenticated request a 404 also means "this token cannot see the
repository", so tolerating it would let a wrong-account token silently turn verification off, which the
issue forbids ("never silently skipping verification on authenticated fetches"). It decides one branch
in `cli_fetch_sums` and one in `upd_fetch_sums`, and one test each.
**Options:**
- *(a) authenticated 404 on `SHA256SUMS` is a refusal:* `could not fetch SHA256SUMS: HTTP 404 (the
  token may not reach this repository); nothing changed`, exit 1. The unauthenticated 404 note stays as
  it is.
- *(b) probe first:* on an authenticated 404, fetch the required `codeo` file; if that succeeds the token
  has access, the 404 is genuine and the old unverified note applies, otherwise refuse. Keeps old private
  tags installable, at the cost of one more request and branch.
- *(c) keep today's note for both.* Smallest change, but it is the downgrade the issue rules out.

Recommend (a).

**Answer:**
(a). An authenticated 404 on `SHA256SUMS` is a refusal, exit 1, never a silent skip; the unauthenticated 404 note stays. The error says a token without access to the repository can cause the 404.

### Q3 — How do `git` operations get credentials on the host: a scoped helper per command, or `gh auth setup-git`?

**Why it matters:** `git ls-remote` for tags (`install.sh` `remote_git`, the host command's `upd_git`),
`plugins.sh` and, above all, `claude plugin marketplace add`, which clones inside `claude` with the
caller's git configuration. The issue asks for `gh auth setup-git` "or equivalent" before that call.
`gh auth setup-git` writes the user's global `~/.gitconfig`, which an installer should not do
unasked. The equivalent that changes nothing on disk is the environment: `GIT_CONFIG_COUNT=1`,
`GIT_CONFIG_KEY_0=credential.helper`, `GIT_CONFIG_VALUE_0='!gh auth git-credential'`, set only on the
`git` or `claude` process, which `claude` passes on to its own `git` children. It works only when `gh`
is logged in; with `GH_TOKEN` alone `gh auth git-credential` also answers from the environment.
**Options:**
- *(a) host (`install.sh`, host command): scoped environment only, nothing written; container
  (`plugins.sh`, `devcontainer-start.sh`): `gh auth setup-git`,* because the container's git
  configuration is the per-owner volume it already owns (`GIT_CONFIG_GLOBAL=/home/dev/.config/git/config`).
- *(b) `gh auth setup-git` everywhere,* simplest, but `install.sh` then edits the user's global git
  configuration.
- *(c) scoped environment everywhere,* including the container, so no run ever writes git configuration.

Recommend (a).

**Answer:**
(a), with two tweaks to the host environment helper. (1) Scope it to `credential.https://github.com.helper` and prepend an empty value (`GIT_CONFIG_COUNT=2`, `GIT_CONFIG_VALUE_0=""`), so existing host helpers do not run first and the token never reaches a non-GitHub host. (2) When `gh` is not installed (for example `install.sh --cli-only` with only `GH_TOKEN`), fall back to a tiny shell credential helper that reads `$GH_TOKEN` (username `x-access-token`) instead of failing on a missing `gh`. Nothing is written to `~/.gitconfig` on the host; the container uses `gh auth setup-git`.

### Q4 — How does the in-container clone (`ensure_clone`) get credentials, given it runs before `devcontainer-start.sh` sets up `gh`?

**Why it matters:** `codeo home` and `codeo issue` clone with `docker exec <name> git clone <url>` before
the container has any credential helper; the first run on a private repository fails there. Whatever
is chosen must keep the token out of image layers, build arguments, container labels and `docker run`
arguments (a `-e VAR=value` is visible in `ps` and `docker inspect`).
**Options:**
- *(a) forward the host's token to that one `docker exec` only:* `docker exec -e GH_TOKEN` with no value
  (docker reads it from the client's environment, so it is not in argv or in the container's
  configuration) plus the scoped credential-helper environment of Q3 for the clone. Nothing persists;
  `devcontainer-start.sh` later does the lasting `gh auth setup-git` against the `gh` volume.
- *(b) require the engineer to sign in inside the container first* (`gh auth login` into the `…-gh-<slug>`
  volume) and have the clone retry after that. Nothing is forwarded, but the first private `codeo issue`
  fails and prints instructions.
- *(c) clone on the host and copy the result in* (`docker cp`), no token near the container, but the
  clone's `origin` and file ownership then need fixing and it is a bigger change to `ensure_clone`.

Recommend (a).

**Answer:**
(a). Forward with `GH_TOKEN="$token" docker exec -e GH_TOKEN` (no value in argv; works even when the token came from `GITHUB_TOKEN` or `gh auth token`) plus the scoped `credential.https://github.com.helper` variables from Q3. Nothing persists.

### Q5 — How is the image built from a private repository's Git URL?

**Why it matters:** `choose_context` falls back to `docker build <repo_url>#<ref>:.devcontainer` (and
`record_of` fetches the same way) whenever the local checkout is not on the right branch, and the
Docker daemon, not the host's git, then fetches the repository with no credentials. A local checkout on
the right branch (or `CODEO_CONTEXT`) already builds without any fetch.
**Options:**
- *(a) fetch the `.devcontainer` directory on the host with the host's git* (shallow clone or
  `git archive` into a temporary directory, using the host's own credentials, SSH keys included) *and
  build from that local directory.* No token ever reaches Docker, no BuildKit dependency, and it is the
  route `branches_for` already uses on the host. Used when the unauthenticated remote context would
  otherwise be chosen and a credential is available; public repositories keep today's remote context.
- *(b) BuildKit `--secret id=GIT_AUTH_TOKEN,env=GH_TOKEN` on the remote-context build.* Documented by
  Docker and never in a layer, but it needs BuildKit (the default only from Docker 23) and changes the
  `docker build` argv that `tests/host-launch.test.sh` and `tests/owner.test.sh` pin.
- *(c) no fetch route: with a private repository, say that the image needs a local checkout on the right
  branch (or `CODEO_CONTEXT`) and stop with the existing "why" line.* Least code, but `codeo go <N>` from a
  host with no checkout of that branch stays broken.

Recommend (a).

**Answer:**
(a). Fetch `.devcontainer` on the host into a temporary directory that is cleaned up, with the host's git and the Q3 scoped credentials, and build from it locally; public repositories keep today's remote context. Use a shallow or sparse `git clone`, not `git archive --remote` (GitHub does not support it).

### Q6 — How much of the bootstrap and the neighbouring scripts belongs in this issue, and does it ship as one PR?

**Why it matters:** the issue names `install.sh`, the host command and its container scripts, `plugins.sh`,
`doctor.sh` and four docs. Close by, but not named: `scripts/codeo-init.sh` (itself fetched with
`curl … | bash` from `raw.githubusercontent.com`, then `git ls-remote` and `git clone` of the plugin),
`lib/codename.sh` (tag lookup), `scripts/wiki.sh`, `tools/release.sh`. The git-only ones already use the
host's own git and so the host's credentials; only the `curl | bash` one-liners need an authenticated
form, which is a documentation question (`gh api repos/<o>/<r>/contents/install.sh?ref=<tag> -H
'Accept: application/vnd.github.raw' | bash`). Separately, the work is roughly four parts: the
fetch helper in `install.sh`, the same helper in the host command (a separate copy; the two cannot share
code), the container clone and build, and the docs, plus a changelog fragment `changelog.d/456.md`
and the rendered-file regeneration (`containers.sh --stamp` then `--force`).
**Options:**
- *(a) scope as named; the `curl | bash` one-liners get an authenticated form in the docs and in the
  `plugin-pin` remedy, `codeo-init.sh` and `lib/codename.sh` are left alone, one PR with one task per
  part.*
- *(b) as (a), plus make `codeo-init.sh` and `lib/codename.sh` authenticate too,* so the whole setup wizard
  works against a private repository from its first command.
- *(c) as (a), but split into two PRs:* install and update fetches first, containers and docs second.

Recommend (a).

**Answer:**
(a). Keep to the named files; authenticated one-liners go in the docs and in `doctor.sh`'s `plugin-pin` remedy; `codeo-init.sh` and `lib/codename.sh` stay out of scope; one PR. The Notes stand.

## Notes

My calls, not asked, so they can be corrected at review:
- `install.sh` and the host command each get their own copy of the authenticated fetch helper; they
  cannot source each other, and no shared file is added to `SHA256SUMS`. A test pins that the two copies
  agree on the token sources and on the shape of the request.
- With no token the `curl` and `git` argv stay byte-identical, so the argv assertions in
  `tests/install.test.sh`, `tests/codeo-command*.test.sh` and the host-launch tests keep passing.
- No new `docker build --build-arg`, label or `docker run -e VAR=value`. `review.sh` already strips
  `GH_TOKEN` and `GITHUB_TOKEN` from agy's environment; that stays.
- Test strategy: stubbed `curl`, `gh` and `docker`, as today. No real private repository.
- `scripts/doctor.sh`'s `plugin-pin` remedy keeps its public command and gains the private form on the
  same report line (`tests/doctor.test.sh` pins the substring and the line count).
- The sandbox route clones with the host's git and already works with host credentials; it gets a test
  and a documentation line, no code.
- Edit order for the implementer: templates and `.devcontainer/scripts/*` first, then
  `containers.sh --stamp`, `--force`, `--check`, as `tests/template-manifest.test.sh` demands.
- Other workflows in flight, #455 and #457, show no changed paths and no footprint yet; the footprint
  check runs at the hand-off.

## Outcome

| | |
|---|---|
| Plan | `docs/plans/2026-12-17-private-repo-auth-456.md`, unstaged, awaiting the engineer's commit |
| Shape | an executable plan under `docs/plans/` (nine tasks, one PR); the decision record (Context / Decision / Options / Trade-offs / Consequences) is folded into the plan, with no separate reference doc |
| Skills | `superpowers:brainstorming`, `superpowers:writing-plans`, `engineering:architecture`; `engineering:system-design` not needed (no new component) |

**Decisions (Q1-Q6, all option (a)).**
- Q1: with a token (`GH_TOKEN`, then `GITHUB_TOKEN`, then `gh auth token`) files come from the Contents API with the token on `curl -K -` stdin; no token keeps today's `raw.githubusercontent.com` argv byte-identical. Tokens are validated and rejected, not stripped.
- Q2: an authenticated 404 on `SHA256SUMS` refuses (exit 1, nothing changed); the unauthenticated note stays.
- Q3: host git gets a scoped `GIT_CONFIG_*` helper on the one process (empty first value, `credential.https://github.com.helper`; `gh` helper, or a `$GH_TOKEN` shell helper without `gh`); the container uses `gh auth setup-git`.
- Q4: in-container clone through `GH_TOKEN="$gh_tok" docker exec -e GH_TOKEN` plus the helper variables.
- Q5: image build tries Docker's export first and falls back to a host shallow sparse clone (not `git archive --remote`).
- Q6: scope as named; `codeo-init.sh` and `lib/codename.sh` out; one PR.

**Rejected:** try public first and retry on 404; `gh api` only; tolerating or probing the `SHA256SUMS` 404; `gh auth setup-git` on the host; signing in inside the container first; clone on the host and `docker cp`; BuildKit `--secret`; no fetch route for builds; splitting into two PRs.

**Plan-level calls to check:** the three copies of one shell block pinned by `tests/gh-auth.test.sh`; the Docker-export-first order; `rm`'s in-container fetches forwarded too (Task 4); the sandbox route documented only; per-task proofs are `bash tests/run.sh <patterns>` because the `shell` suite has no `filter`.

**Documentation pages the plan changes:** `docs/setting-up.md`, `docs/installing.md`, `docs/updating.md`, `docs/troubleshooting.md`, `.devcontainer/README.md`, `.sbx/README.md`, the `codeo` and `install.sh` help text and `codeo.1`, plus `changelog.d/456.md`. No wiki module.

**Intake questions resolved:** none was open. **Overlap:** `overlap.sh` printed nothing (#455 and #457 are at init with no changed paths or footprint); no exclusive resource is named, so no lease was taken. **Issues filed:** none.

### Footprint

```
files:      install.sh, templates/containers/.devcontainer/codeo, templates/containers/.devcontainer/codeo.1, templates/containers/.devcontainer/codeo-container.sh, templates/containers.manifest, .devcontainer/codeo, .devcontainer/codeo.1, .devcontainer/codeo-container.sh, .devcontainer/scripts/plugins.sh, .devcontainer/README.md, .sbx/README.md, scripts/doctor.sh, docs/setting-up.md, docs/installing.md, docs/updating.md, docs/troubleshooting.md, docs/plans/2026-12-17-private-repo-auth-456.md, changelog.d/456.md, tests/gh-auth.test.sh, tests/install.test.sh, tests/codeo-command.test.sh, tests/codeo-command-update.test.sh, tests/host-launch.test.sh, tests/owner.test.sh, tests/devcontainer.test.sh, tests/doctor.test.sh, tests/fixtures/codeo-command-lib.sh, .codeo/456/**
wiki:       none
exclusive:  none
sequenced:  none
```

## Log

- 2026-12-17 — Q1-Q6 raised · cost: codeo 1.2.0 · 5m · fable-5-2 71k in + 543k cached / 4k out · sonnet-5-5 279k in + 2.8M cached / 39k out · time: model 5m03s · tools 0m09s · network 0m01s · engineer 0m00s · idle 0m00s · wall 5m13s · on linux-x86_64
- 2026-12-17 — planned: docs/plans/2026-12-17-private-repo-auth-456.md · cost: codeo 1.2.0 · 26m · fable-5-2 71k in + 543k cached / 4k out · sonnet-5-5 341k in + 4.8M cached / 83k out · time: model 10m08s · tools 0m13s · network 0m08s · engineer 15m41s · idle 0m00s · wall 26m10s · on linux-x86_64
