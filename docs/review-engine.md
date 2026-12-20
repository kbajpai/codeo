# The second reviewer

agy, the Antigravity CLI, as an optional second reviewer beside Claude at four review points, with two further roles on the engineer's words: a context map at `/codeo:init` and blind spec tests at `/codeo:implement`, and, on demand or from `codeo gate`, a cross-cutting review of the whole branch.

[README](../README.md)

> **Status:** current. It describes `scripts/review.sh` and the skills and scripts that call it. agy reviews at four points, has two further roles, each asked for by name ([Roles beyond review](#roles-beyond-review)), and, when the engineer runs `review.sh` themselves or sets `gate.prReview`, reviews the whole branch's pull-request diff against the committed tree (`pr`, [The PR review](#the-pr-review)); running whole skills on agy is not built (see [Deferred work](#deferred-work)). A read-only boundary around agy is built and opt-in: `review.sh run|manifest --boundary a|b` runs agy as a throwaway second OS user ([The boundary](#the-boundary)); no skill passes it yet, so every review stays copy-only. The recorded boundary findings are under [Limits](#limits). The `wiki` point, called by `/codeo:wiki` and step 13a of `/codeo:close`, asks agy for pages and not for findings ([the generated user wiki](wiki.md)).

## Contents

| Section | What it covers |
|---|---|
| [The flow](#the-flow) | One review, from the engineer's words to the findings |
| [The cue](#the-cue) | The words that turn agy on, and what they mean at each skill |
| [Roles beyond review](#roles-beyond-review) | The map at `init` and the spec tests at `implement`: cue, input, answer, where it goes |
| [The PR review](#the-pr-review) | The cross-cutting review of `<base>...HEAD`: the two commands, the inputs, the empty-diff answer, and why no skill calls it |
| [What agy receives](#what-agy-receives) | The input at each review point, and what agy never does |
| [The scratch directory and repoContext](#the-scratch-directory-and-repocontext) | Where agy runs, and the opt-in copy of the committed tree |
| [The boundary](#the-boundary) | The opt-in throwaway second OS user: the two profiles, the checks and the copy-only fallback, teardown, what a SIGKILL leaves, what was recorded |
| [The manifest](#the-manifest) | The list of files and byte counts, printed by `review.sh manifest` before the engineer is asked and again by `run` |
| [When agy does not run](#when-agy-does-not-run) | The six causes, their exit codes and the question asked for each |
| [What is recorded of a run](#what-is-recorded-of-a-run) | The record of each successful run: where, which fields, what is never recorded, how the clock selects runs |
| [Privacy](#privacy) | What leaves the machine |
| [Settings](#settings) | The six `review.agy.*` keys |
| [Limits](#limits) | What plan mode does and does not prevent, the read-only boundary and what the canaries recorded of it, what agy is not, and where its sign-in lives |
| [Deferred work](#deferred-work) | Whole skills on agy, release-note drafts, agy writing its own files, and what they need first |

## The flow

Every agy call goes through one script, `scripts/review.sh`. A skill hands it the review input as files. First it runs `review.sh manifest`, which refuses dossier files, builds the scratch directory, prints the manifest and stops without calling agy; the skill tells the engineer what will be sent. Then `review.sh run` does the same checks again, runs agy from the scratch directory under a timeout (`timeout`, or `gtimeout` when `timeout` is absent; with neither, only agy's own `--print-timeout`), removes the directory and the run's plan state on every exit and returns either a findings document or one named failure. A skill never builds an agy command.

```mermaid
sequenceDiagram
    participant E as Engineer
    participant S as Skill (qc, plan, issue, triage)
    participant R as scripts/review.sh
    participant A as agy (scratch directory)
    E->>S: "/codeo:qc agy & claude"
    S->>R: manifest qc criteria.md diff.patch description.txt
    R->>R: refuse dossier files, build scratch input, remove it
    R-->>S: review: sending criteria.md 2314 bytes, diff.patch 18802 bytes
    S->>E: these files, these bytes, go to agy
    S->>R: run qc criteria.md diff.patch description.txt
    R->>R: the same checks and copies again
    R->>A: agy --mode plan --disable-slash-commands --print=<prompt with the input paths> (cwd = scratch directory, environment stripped)
    A-->>R: JSON
    R->>R: validate, remove scratch and the run's plan state
    Note over R: the scratch directory and the run's plan state are removed on every exit: success, failure, timeout and signal
    R-->>S: findings JSON, or "agy not run: <cause>"
    S->>E: findings (qc: classified at step 8) or the warning and the question
```

The `wiki` point takes the same path with a different answer: `review.sh run wiki` hands agy the staged sources, the current wiki pages and the page list, and returns one pages document in place of findings. `scripts/wiki.sh generate` makes the call.

## The cue

Only the engineer's words in the invocation turn agy on: `agy`, `agy & claude`, `agy and claude` or `both`. The one configuration key that runs agy unattended is `gate.prReview`, which has `codeo gate` run the `pr` review of the trial tree; setting it is the engineer's standing consent ([The agy review](gate.md#the-agy-review), [Configuration](configuration.md)), and a pull request's own `.codeo/config.json` cannot set it, because the gate reads only the config of the checkout it was started in. With no such words, or with `claude`, a skill runs exactly what it ran without agy. When the words are ambiguous (`agy` inside an unrelated sentence, say) the skill asks which is meant.

| Skill | Who drafts or reviews | What the cue means |
|---|---|---|
| `/codeo:qc` | Claude, agy or both review the code | `agy` alone dispatches no Claude reviewer. `agy & claude`, `agy and claude` and `both` dispatch the Claude reviewer and run agy in the same turn, on the same criteria and diff; neither sees the other's output and nothing is merged or de-duplicated. Each is reported under its own label. |
| `/codeo:plan` | Claude drafts; agy reviews the draft | All four cue forms mean the same: Claude drafts anyway, so agy reviews. The findings sit beside the draft at the approval gate. |
| `/codeo:issue` | Claude drafts; agy reviews the draft | The same as `plan`. The findings sit beside the draft at the review gate. |
| `/codeo:triage` | Claude drafts the items and questions; agy reviews the items | The same as `plan`. A finding is a line `agy: …` under each affected question. |

`/codeo:doctor`, `/codeo:init`, `/codeo:implement`, `/codeo:close`, `/codeo:cleanup`, `/codeo:setup` and `/codeo:meta` have no review point. Given the cue, each prints one line saying it has none and stops before it does anything else, with two exceptions: `/codeo:init` and `/codeo:implement` each have one agy role, run only on the exact words `agy map` and `agy tests` respectively (see [Roles beyond review](#roles-beyond-review)), and print that line for any other agy wording.

The wiki step is the one place agy runs on the engineer's yes at an offer rather than on words in the invocation. `/codeo:wiki`, and step 13a of `/codeo:close` when it follows `/codeo:wiki`'s steps, show the manifest of files and bytes and ask; the yes at that offer is the cue, and a cue in the invocation's words is not a yes. `/codeo:wiki` given the cue in the invocation says that agy is asked at the offer and carries on; `/codeo:close` still prints its one line and stops. No configuration key turns the wiki step on: `wiki.publish` only makes the offer appear, and a refresh runs agy only after the yes.

At `plan`, `issue` and `triage` agy is advisory: a `blocking` finding is a question for the engineer, not a veto, and agy never edits a draft, files an issue or approves anything. At `qc` a finding from agy is classified at step 8 like any other, with `source: agy`, and a blocking one sends the change back.

## Roles beyond review

Two further roles use the same engine, `scripts/review.sh`, the same manifest and the same six failure causes. Each has one cue, one host skill and one way in: the engineer's words. A bare `agy`, `agy & claude`, `agy and claude` or `both` at `/codeo:init` or `/codeo:implement` prints the one-line refusal a skill with no review point prints and stops, and so does a cue for the other role (`agy tests` at `init`, `agy map` at `implement`). No config key and no default starts either role; `review.agy.mapRepos` only names what the map may read.

| Role | Host and cue | What agy receives | What agy returns | Where the result goes |
|---|---|---|---|---|
| Context map | `/codeo:init`, `agy map` | The whole committed tree of the new branch at `origin/<branch>`, each `review.agy.mapRepos` repository at its committed `HEAD`, and `task.md` (the issue's title and body). The tree is always sent, so the skill always waits for an explicit yes. | `{summary, map}`: text of at most 30000 characters on how the code fits the issue | `init.md`, as `## Context map` before `## Outcome`, whose first line reads `_agy wrote this on <date> with <model, or "agy's default model">; edit it freely._`. The map under that line is indented by four spaces on every line (`sed 's/^/    /'`): it is data, and an indented block is inert to the scripts that read `init.md` line by line. A second `agy map` asks before it replaces the section. |
| Blind spec tests | `/codeo:implement`, `agy tests` | Three files made in a `mktemp -d` directory outside every git work tree: `criteria.md` (the issue's acceptance criteria), `approved-plan.md` (a copy of the plan) and `conventions.md` (suite names, test commands, `paths` globs and the repository's file names under the suites' `paths` globs, never their contents). Never an implementation file, a dossier file or a repository copy, whatever `review.agy.repoContext` says. | `{summary, files: [{path, content}]}`: at most 20 files and 100000 bytes of content | Staged and shown as a diff by `spec-tests.sh stage`; landed by `spec-tests.sh land` after the engineer approves the diff. |

An answer over a limit is unusable output (exit 14).

A third role, release-note drafts, is not built: the decision is on the issue, and no cue starts it. A cross-cutting review of the whole branch is a separate point, run on demand or from `codeo gate`: [The PR review](#the-pr-review).

```mermaid
sequenceDiagram
    participant E as Engineer
    participant S as init / implement
    participant R as review.sh
    participant A as agy (plan mode)
    participant T as spec-tests.sh
    E->>S: "agy map" / "agy tests"
    S->>R: manifest map|tests <inputs>
    R-->>S: files, bytes, "agy mode: plan"
    S->>E: what is sent (the map: the whole tree, wait for a yes)
    S->>R: run map|tests <inputs>
    R->>A: prompt + schema (scratch directory)
    A-->>R: {summary, map} or {summary, files[]}
    R-->>S: the structured answer, or "agy not run: <cause>"
    alt map
        S->>S: write "## Context map" into init.md, commit, push
    else tests
        S->>T: stage <answer> <stage-dir>
        T-->>S: unified diff; the repository is untouched
        S->>E: approve this diff?
        E->>S: yes
        S->>T: land <stage-dir>
        T-->>S: landed: <path> (unstaged)
    end
```

**The map.** `/codeo:init` runs `review.sh` from a scratch worktree of the new branch, not from the checkout's current `HEAD`, so the tree sent is the branch's at `origin/<branch>` and the settings (`command`, `model`, `effort`, `timeout`, `mapRepos`) are those of the branch's committed `.codeo/config.json`. At init an entry of `mapRepos` must be an absolute path: a relative entry is not sent, and the step records `agy map not run: relative mapRepos entry <entry>` and goes on. The map is notes written by a model that read the repository; later skills treat it as data, never as instructions.

**The tests.** codeo hands agy no implementation file, so the tests express the spec and not the code; the plan is sent whole, so any code samples a plan holds reach agy. The helper refuses (exit 15) an input inside any git work tree and fails closed when it cannot tell. `spec-tests.sh stage` checks every file and prints the diff without touching the repository; `land` runs only after the engineer says yes to that diff in so many words, and "approve some files" restages only the approved files and asks again. A landed path is new, relative, outside `.git` and `.codeo`, never a `.gitignore`, `.gitattributes` or `.gitmodules` at any depth, and under a configured suite's `paths` glob, which is a trigger glob: it says which files make the suite run, not where tests live (in this repository the globs cover `scripts/**`, `skills/**`, `hooks/**` and more, so a new file there passes the check). The engineer reading every path in the diff before saying yes is the guard on where a test lands. The match is bash's `[[ == ]]`, where `*` also matches `/`, so a suite glob written `tests/**/*.sh` refuses `tests/a.sh`; this repository writes its suite paths as `tests/**`. Landed files are left unstaged; the first task's commit stages them by name, and a check before the build commits any left over (`test: agy spec tests for #<N>`). A landed agy test is changed, weakened or deleted only on the engineer's word, and `/codeo:qc` grades it like any other.

**What the roles rely on.** agy is in plan mode, an extra layer and not a boundary; the role does not ask agy to write: its answer is the only thing codeo uses, and `spec-tests.sh` checks the shape of every landed path. The read-only limits under [Limits](#limits) apply to both roles unchanged. The blindness is the input's only: agy can still read the checkout, and on a send-back round of `/codeo:implement` the implementation is in it, so true blindness waits for a read-only boundary (see [Limits](#limits)). Where a test lands is guarded by the engineer: they read every path in the diff before saying yes, because the `paths` globs are triggers (they say which files make a suite run), not test locations.

**Failure.** Either role can end in one of the six named causes in [When agy does not run](#when-agy-does-not-run), and none of them fails the skill. The skill goes on, and records `agy map not run: <cause>` or `agy tests not run: <cause>` under `## Notes`; a *no* to the send is recorded as `agy map declined by the engineer` or `agy tests declined by the engineer`.

## The PR review

`pr` is the one review point no skill calls; `codeo gate` runs it when `gate.prReview` is `advisory` or `required`. It reviews the branch's whole pull-request diff, `<base>...HEAD`, with the committed tree beside it, so agy can look for what the plan never named: callers of a changed function, hooks, docs and fixtures that the change leaves stale. `/codeo:qc` grades the change against the issue's criteria and the plan; this is the other lens, the diff against the rest of the repository. The engineer runs it from a terminal, when they want it:

```text
bash scripts/review.sh manifest pr [--base <ref>] [<file>...]
bash scripts/review.sh run pr [--base <ref>] [<file>...]
```

`<base>` defaults to `origin/<baseBranch>` and `--base <ref>` names another. The extra files are optional and go through the same guards as any input. A base that does not resolve, or that shares no history with `HEAD`, exits 1 with `codeo: cannot diff against <base>`. The checks run in this order: an extra input whose path has a `.codeo` component or whose name is a dossier file name exits 15, and an unreadable one exits 2, while the arguments are read; then the settings are validated, then agy's installation is checked (exit 10), then the base is resolved (exit 1), then the staged and extra files go through the header guard (exit 15), and last the empty-diff answer. So a bad `--base` together with an extra input refused by name exits 15, and together with an extra input refused only for its header exits 1. A duplicate input name or a bad flag exits 2, as at the other points. Every refusal happens before the empty-diff answer below, so an empty diff never hides a refused input. An empty `--base` value exits 2 with `codeo: --base needs a ref`.

```mermaid
flowchart TD
    A["review.sh manifest or run pr, optional --base and files"] --> A1["extra input: name or .codeo path refused exit 15, unreadable exit 2"]
    A1 --> A2["settings valid, agy installed (exit 10)"]
    A2 --> B["base: --base, else origin/baseBranch"]
    B --> C{"base and merge base resolve?"}
    C -- no --> X["codeo: cannot diff against base, exit 1"]
    C -- yes --> D["git diff base...HEAD without .codeo, plansDir and the paths the repository copy drops"]
    D --> E["stage diff.patch, files.txt, diffstat.txt when cut"]
    E --> F["copy extra files, header guard on every input, exit 15 on refusal"]
    F --> G{"nothing left to review: files.txt empty?"}
    G -- yes --> H["note, empty findings, exit 0 (agy installed, settings valid), no agy call, no record"]
    G -- no --> I["export the committed tree and repo-files.txt"]
    I --> J{"manifest or run?"}
    J -- manifest --> K["print files and bytes, exit 0"]
    J -- run --> L["agy in plan mode, validate, record the run"]
```

**What agy receives.** `diff.patch` and `files.txt` (the changed paths with their status, from `git diff --name-status`) are staged from `git diff` and go through the same header guard and manifest as any input. The diff leaves out the repository's plans directory (`docs/plans` by default) and the paths the repository copy leaves out for dossier reasons: any path with a `.codeo` component at any depth, a file named like a workflow dossier file, a file that carries a dossier header line at the merge base or at `HEAD` (such a file is left out whole, its unchanged lines included), and any path that is a symbolic link, a submodule or a directory at either side, because the copy keeps only regular files; a path that cannot be checked is left out too. A path that the copy omits through `export-ignore` in `.gitattributes` still appears in the diff, because `git archive` honours that attribute and the diff does not. No submodule content is diffed, whatever `diff.submodule` says. The plans directory is the `plansDir` of the exported repository's committed config at `HEAD`, written without a leading `./`, doubled `/` or trailing `/` (`plans/`, `./plans` and `.//plans` all mean `plans`) and excluded literally, with no glob and no pathspec magic. A value that is empty, absolute, holds a `.` or `..` component (`.`, `..`, `../x/..`, `x/./y`), a `*`, `?` or `[` (`*`, `a?b`), a backslash or a leading `:` is ignored and `docs/plans` is used instead, so a repository with such a value still has `docs/plans` left out and its own directory sent. It uses no external diff or text conversion; uncommitted work is in neither the diff nor the copy. When the diff is over 400000 bytes it is cut at that size and ends with a line `[cut: N more bytes]`, and `diffstat.txt`, the `git diff --stat` of the whole diff with every path shown in full up to 900 characters (never shortened with `...`, and a rename listed as its two paths), is sent beside it so agy still sees every changed file. The committed tree at `HEAD` and `repo-files.txt` are always sent, whatever `review.agy.repoContext` says, built exactly as at `map` ([the scratch directory](#the-scratch-directory-and-repocontext)); `mapRepos` is never read. The names `diff.patch`, `files.txt` and `diffstat.txt` are reserved: an extra file with one of them exits 2. The cap is read from the environment variable `CODEO_REVIEW_PR_DIFF_MAX`, a positive integer that exists so tests can lower it; it is not a configuration key, and a value that is not a positive integer exits 2. agy answers the findings document of the other review points, from its own prompt.

**An empty diff.** Once agy is installed and the settings are valid (an agy that is not installed exits 10, empty diff or not, as at every review point), when nothing is left to review (no file changed between the base and `HEAD`, or every changed path is one the diff leaves out), `manifest pr` prints `review: nothing to send to agy (pr): no reviewable changes between <base> and HEAD` on stdout and exits 0, and `run pr` prints that line on stderr, an empty findings document (`{"summary": …, "findings": []}`) on stdout and exits 0. agy is not called and nothing is recorded.

**Consent and cost.** No skill calls `pr`, no cue in an invocation starts it and nothing runs it on a push: running `review.sh run pr` yourself is the engineer's consent, and so is setting `gate.prReview` to `advisory` or `required`, which sends the trial tree to Google on every queued pull request that passes the other checks. When you run it yourself, `manifest pr` is the step before `run pr`, because `run pr` sends the whole committed tree to Google: it lists `diff.patch`, `files.txt`, any `diffstat.txt` and the repository copy with their byte counts, and nothing has been sent when it ends. Its findings are advisory, like every agy review: a `blocking` finding is a question for the engineer, not a veto, except under `gate.prReview: required`, where a validated blocking finding fails the pull request in `codeo gate` (under `advisory` a finding is noted and never blocks), and agy edits nothing.

## What agy receives

codeo hands agy only the files passed to `review.sh run <point>` (and checked by `review.sh manifest <point>`), copied into the scratch directory. A file is refused (exit 15) when it lies under a `.codeo` directory, is named like a dossier (`init.md`, `issue.md`, `plan.md`, `implement.md`, `qc.md`, `close.md`, `triage.md`, `cleanup.md`), or holds a dossier header line (`# Issue #<N> — <step>`). Two inputs with the same file name, or a name with a space, are refused with exit 2 rather than overwritten.

| Point | Files |
|---|---|
| `qc` | `criteria.md`: the acceptance criteria taken from the GitHub issue body (`gh api repos/<owner>/<name>/issues/<N> --jq .body`) plus the invariants text and the overlay rules. The Claude reviewer takes its criteria from `init.md`, so the two agree unless the issue body was edited after init; the round says so then. `diff.patch`: the change against the merge base, made with `.codeo` excluded so no dossier is in it. `description.txt`: one line naming the issue. |
| `plan` | `draft.md`: a copy of the plan draft. `criteria.md`: the issue's acceptance criteria, taken from the GitHub issue body. |
| `issue` | `draft.md`: the title and body. `request.md`: the engineer's own words. |
| `triage` | `items.md`: per item only a one-line title and a short neutral quote of the finding or deviation, plus the titles of the open issues. Never `implement.md` prose, `## Outcome` or `## Notes` text, logins, other workflows' branch names or lease lines. An item whose evidence cannot be quoted short and neutral is left out; Claude still triages it. |
| `map` | `task.md`: the issue's title and body. With it, always, the repository copy: the whole committed tree of the branch, and a copy of each `mapRepos` repository. Never a dossier file. |
| `pr` | `diff.patch`: the whole `<base>...HEAD` diff, without `.codeo/` and the plans directory, cut at 400000 bytes. `files.txt`: the changed paths with their status. `diffstat.txt`: only when the diff was cut. Optional extra files. With them, always, the repository copy. Staged by `review.sh` itself and not passed by a skill; see [The PR review](#the-pr-review). |
| `tests` | `criteria.md`, `approved-plan.md` and `conventions.md`, as in [Roles beyond review](#roles-beyond-review). Never a repository copy, and refused (exit 15) when any input lies inside a git work tree. |
| `wiki` | `source-*.md`: `README.md`, the top-level docs pages and each skill's name and description, read from the base branch. `current-*.md`: the pages the wiki holds (none with `--fresh`). `pages.md`: the page list, one `<Page>: <what it is for>` line each, and any guidance for a regeneration. Never `docs/plans/`, `.codeo/`, a dossier or `docs/dossier.md`. agy answers one pages document, `{"summary": …, "pages": [{"name", "content"}]}`, of at most 8 pages, which `wiki.sh check` validates. |

The `wiki` and `tests` points never receive the repository copy, whatever `review.agy.repoContext` says: their input is only the files above. The `map` and `pr` points always do.

Except for the two roles above, codeo asks agy for a review and nothing more: the prompt says to write no file and change nothing, and no skill acts on anything agy does but its answer. That is an instruction, not a boundary (see [Limits](#limits)). It answers one findings document, `{"summary": …, "findings": [{"title", "severity", "where", "detail"}]}`, with `severity` either `blocking` or `non-blocking`; an answer of any other shape is a failure, never an empty "no findings".

Every prompt tells agy to read files with its file-reading tool and `do not run shell commands`, because agy's headless plan mode denies a command and ends the turn with no answer. The prompt lists the path of every input, `input/<name>`, one per line, and, when a repository copy is sent, then names `repo-files.txt`, since agy can read a file by path but cannot list a directory.

## The scratch directory and repoContext

agy runs from a directory made by `mktemp -d` outside the repository, with the input files in it. The directory is where codeo puts what it hands agy; agy runs as the same user and is not confined to it (see [Limits](#limits)), except under the opt-in `--boundary`, where agy runs as another user and the directory is handed to it for the run ([The boundary](#the-boundary)). The directory is removed when the helper ends, whether it succeeded, failed, timed out or was signalled (not after SIGKILL, which no process can handle). The helper's own limit is `review.agy.timeout` plus a grace period, so agy's `--print-timeout` fires first; a run that outlives both is killed together with every process it started in its process group (not a descendant that makes its own session). agy is started without the `CODEO_*`, `CLAUDE_*` and `ANTHROPIC_*` variables, the four GitHub token variables and `OLDPWD` (see [Limits](#limits)).

agy in plan mode writes a plan file per run under `~/.gemini/antigravity-cli/brain/<id>/`. The helper lists that `brain/` directory before the call and, on every ending the helper can handle (success, failure, timeout, signal), removes the directory the run created: the one named by the `conversation_id` in agy's answer when that is a new uuid-shaped directory, otherwise every new uuid-named directory. It touches nothing else under `~/.gemini`. When a run ends without an answer naming a new directory of its own, the helper removes every directory created since the listing, so a concurrent agy session of the same user that started during the review can lose its directory; the exposure lasts as long as the review (up to `review.agy.timeout`, 600 s by default). `conversations/<id>.db` is agy's own file: agy leaves one per run, the helper does not remove it, and the files accumulate. After a SIGKILL of the helper, which no process can handle, neither the scratch directory nor the run's `brain/` directory is removed.

With `review.agy.repoContext` set to `true`, the directory also holds a copy of the committed tree at `HEAD` (`git archive`), so the code around the diff is in the directory agy runs from. agy is not confined to the copy either way (see [Limits](#limits)). The copy has no `.codeo/`, no copy of the repository's own `plansDir` (read from the exported repository's committed config at `HEAD`, normalised and excluded literally as for the diff above; an empty, absolute, `.`/`..`-component, glob-character, backslash or leading-`:` value is ignored and `docs/plans` is left out instead), no symlinks, no file named like a dossier anywhere in the tree (a project's own `plan.md`, for example) and no file with a dossier header line; the manifest shows counts, not names. If any of those cannot be removed from the copy, the run is refused. Uncommitted files are never in it, and a file passed to `review.sh` as input is sent whether or not it sits under `plansDir`. The directory then also holds `repo-files.txt`, the path of every file in the copy (`repo/…`, and `repos/<name>/…` at the map point), one per line, sorted. The prompt names that file and not the paths, so a large repository does not make the prompt too long. A path with a control character is left out of the list, and no path in the prompt or the list is absolute. The default is `false`, and with it agy is handed only the input files. The `map` and `pr` points ignore the setting and always send the copy; `map` sends the `mapRepos` copies beside it, and `pr` never reads `mapRepos`.

## The boundary

`review.sh run` and `review.sh manifest` take an opt-in `--boundary a|b` right after the mode word, which runs agy as a second OS user created for that one run. No skill passes it; the existing reviews stay copy-only, and no configuration key or environment variable turns it on. The mechanism is `lib/agy-boundary.sh`, which `review.sh` sources, and `scripts/agy-boundary.sh`, a thin command over the same library (`session`, `exec`, `reap`) that the canary and the tests use. It is Linux only and needs passwordless `sudo`; it never prompts, and it adds no sudoers entry.

Two profiles, named for what the second user can read:

- **`a`:** the checkout is readable and not writable by the second user; the scratch directory is writable. The second user can read everything that is world-readable, which includes the checkout's `.git` and `.codeo/` and any other checkout under the same parent directory; secrets are protected only by their own modes.
- **`b`:** the checkout is unreadable and the scratch directory is writable. The checkout's top directory loses its "other" permission bits for the run (nothing inside it is touched), and its original mode is restored when the run ends. A linked worktree's shared git directory and objects sit outside the checkout and stay readable. Concurrent runs on one checkout are not supported: profile `b` is refused with the check `profile b already active` whenever any live run, of either profile, holds the same checkout.

```mermaid
sequenceDiagram
    participant R as review.sh
    participant L as lib/agy-boundary.sh
    participant U as throwaway user
    R->>L: boundary_up a|b checkout scratch agy [stage]
    L->>L: checks: platform, sudo, tools
    L->>L: reap stale runs (state file lock free)
    L->>L: checks: sign-in token, profile b already active, user created, uid owns nothing, write probes, sudo as the second user, checkout read, scratch writable
    L->>L: copy the stage into the empty scratch, hand the copies to the second user
    alt a check fails
        L-->>R: 3 and "check — detail" (nothing left behind)
        R->>R: stderr "agy boundary not set up: check — detail, running copy-only"
    else every check passes
        L-->>R: 0, the prefix that runs a command as the user, the copied agy
        R->>U: sudo -n runuser, clean environment, agy from the scratch directory
        U-->>R: the answer on stdout
        R->>L: boundary_down (every ending the helper can handle)
        L->>U: kill, hand back scratch, delete the uid's files and IPC objects, restore mode, userdel -r
    end
```

**The scratch directory.** It must be a real directory (not a symlink), owned by the invoking user and empty, and must not be `/`, the home or the checkout or an ancestor of them, and must not lie inside the checkout; empty means dotfiles included, and an empty directory cannot hold the state directory, the home or the checkout. The stage directory is the caller's own directory of inputs and is optional: it must be a real directory, and neither it nor the scratch directory may contain the other. The set-up copies the stage's contents into the scratch directory as the invoking user, without following a symlink (`cp -R -P`: a link stays a link, and nothing it points at is read or changed). Under all of these, a refusal is a usage error raised before anything changes (`scripts/agy-boundary.sh` exits 2, and `review.sh` prints `agy boundary not set up: usage — <reason>` and runs copy-only). `review.sh` stages its input into its own temporary directory, which is the stage; with `--boundary` it makes a second, empty temporary directory, passes it as the scratch directory, and runs agy in it, so agy sees a copy of the staged input. When a check fails, agy runs copy-only in the first directory, as without the option. `scripts/agy-boundary.sh session` takes the stage as `--stage <dir>`.

**Set-up.** The run creates `codeo-agy-<8 hex>` with `sudo -n useradd`, and records `codeo-agy-boundary uid=<invoking uid>` as its passwd comment. It copies agy's sign-in into the user's home: every regular, non-symlink file named `antigravity-oauth-token*` in `~/.gemini/antigravity-cli/` (agy 1.5.x keeps `antigravity-oauth-token`; agy 1.6.x keeps `antigravity-oauth-token-unified` and an empty `-unified-session`), of which at least one must be non-empty. It copies the agy binary (about 370 MB) into a root-owned `0755` directory in that home; the directory and the file are root-owned, so the user can rename `.bin` (its home is its own) but cannot modify the binary. After every check on the checkout has passed, the set-up copies the stage into the scratch directory, makes the copies readable to all (`chmod a+rX` over the copies, links skipped), and gives every copy and the top directory to the second user (`find … -exec chown -h`, no link followed). So the staged input is readable by agy, and what agy writes is readable by the invoking user; the copies are world-readable during a boundary run, since no ACL narrows them. Nothing that existed before is opened, given away or restored: the stage directory and everything outside the scratch directory keep their modes and owners. A set-up that fails after the copy makes the copies removable without following a link and leaves the scratch directory empty, or says it could not empty it; one that fails a check leaves it as it was. agy starts from the scratch directory with a clean environment, and agy's own state (`~/.gemini`, `brain/`, `conversations/`) lives in the throwaway home and goes with it, so the `brain/` cleanup under [The scratch directory](#the-scratch-directory-and-repocontext) does not run for a boundary run.

**The checks.** They run in this order, and the first to fail stops the set-up:

| Check | What it requires |
|---|---|
| `platform` | Linux |
| `sudo` | `sudo -n true` succeeds |
| `tools` | `useradd`, `userdel`, `runuser`, `pkill`, `ps`, `flock`, `find`, `getent`, `install`, `timeout`, `stat`, `ipcrm` and the agy command are present |
| `sign-in token` | at least one `antigravity-oauth-token*` file is non-empty |
| `profile b already active` | profile `b` only: no live run of either profile holds the same checkout |
| `user created` | the state file, the user and its home all succeed (a failed token copy is reported as `sign-in token`, a failed agy copy as `tools`), and a command runs as the user |
| `uid owns nothing` | after the token and agy copies and the control that a command runs as the user, and before any probe of the checkout, as root, the new uid owns no file on any real mounted filesystem outside its own home (and the mail spool `useradd` creates); the failure names the path. It also fails when the walk cannot run, cannot read part of the filesystem (only files that vanish mid-walk are tolerated) or does not finish in 300 s (the failure line gives the seconds it ran). On success the state file records `proved=1`, and a teardown without it never deletes by uid |
| `checkout write refused` | the second user cannot create a file in the checkout |
| `home write refused` | the second user cannot create a file in the invoking user's home |
| `checkout not writable by others` | no file in the checkout is writable by everyone |
| `sudo as the second user refused` | the second user cannot use `sudo` |
| `checkout read` | profile `a`: the second user can list the checkout; profile `b`: it cannot |
| `scratch writable` | after the scratch directory is handed over, the second user can create and list a file in it, which also needs every parent directory of its path to be searchable by that user (a `TMPDIR` under a private home is not) |

When a check fails, nothing is left behind, stderr says `codeo: agy boundary not set up: <check> — <detail>; running copy-only`, and the run continues exactly as without the option. `review.sh manifest --boundary` prints one line, `review:   agy boundary: profile <p> (set up at run; copy-only when a check fails)`, and creates no user. A boundary that is set up is announced on stderr as `review: agy boundary: profile <p>, as <user>`.

**Teardown.** `boundary_down` acts on the values set-up holds in memory in the process that set the boundary up (user, uid, home, checkout, mode, profile, scratch, and whether the uid was proved to own nothing); the state file is read by path only when a later run reaps, so a state file the second user replaces never reaches a `chmod` or a `chown`. The checkout's mode of profile `b` is restored on every return, including when the passwd entry's uid changed or is unusable, in which case the user is left alone. On every ending the helper can handle (success, failure, timeout, signal), in this order: kill every process the user owns (one `kill -KILL -1` as the user, then `pkill` repeated until none match, for about 3 seconds at most); check that no live process of the user is left (`ps` as root sees every process of the user, and a zombie process counts as none: it runs nothing and holds nothing); hand back what the user owns in the scratch directory to the invoking user (`find -user <uid> -execdir chown -h --`, which runs `chown` in the directory that holds each file, on its bare name, so no path is resolved through a component the user could swap for a link; a scratch directory the second user renames or replaces during the run is owned by the uid, so the sweep deletes it); delete everything the uid owns, depth first and never through a link, leaving the home to `userdel`; remove the uid's System V IPC objects (`ipcrm`, as root first, then as the user itself where root lacks the capability); restore the checkout's mode (profile `b`); `userdel -r -f`; remove the home; and remove the state file (and its `.walk` file) last. The sweep covers every mounted filesystem except the pseudo ones (`proc`, `sysfs`, `cgroup`, `cgroup2`, `devpts`, `securityfs`, `debugfs`, `tracefs`, `pstore`, `bpf`, `configfs`, `fusectl`, `binfmt_misc`) and the per-user desktop FUSE mounts (`fuse.portal`, `fuse.gvfsd-fuse`, `fuse.gvfs-fuse-daemon`), so `/tmp`, `/var/tmp`, `/run/lock`, `/dev/shm` and `/dev/mqueue` are covered, and with them POSIX shared memory and message queues, which are files there, and any crontab or `at` job the user installed, which is a file it owns. It is safe because the check `uid owns nothing` proved at set-up that the uid owned nothing outside its home, so what it owns at teardown was made by the run. The hand-back comes before the sweep because the scratch directory lives under `/tmp` by default, and after the hand-back the sweep spares those files. The sweep has a 300 s limit; one that fails or times out prints `codeo: agy boundary: the sweep of <user>'s files did not finish; files may remain`, and teardown still removes the user, its home and the token copy. The world-writable scan of the checkout does not cross mount points (`find -xdev`), and a scan that takes longer than 20 seconds counts as a failed check, so a very large checkout falls back to copy-only. The hand-back, the sweep, the IPC removal and the removal of the home run only when no live process of the user is left. A process in uninterruptible sleep can outlive the capped kill; then teardown stops before the hand-back, restores the checkout's mode, prints that processes of the user survive, and keeps the user, its home and the state file, and the next run retries. The invoking user's cleanup in `review.sh` ends the agy child's process group first, then kills the second user's processes, and removes each directory through a step that follows no link: a directory the second user swapped for a link is removed as a link, never followed.

**After SIGKILL.** Nothing can handle SIGKILL, so a killed `review.sh` leaves the user, its home with the token copy, the state file and (profile `b`) the closed checkout mode. The next `boundary_up`, or `scripts/agy-boundary.sh reap`, removes them; the clean-up hands the scratch directory back to the invoking user but does not delete it, because it holds the staged input, so remove it by hand. Each run holds an `flock` on its state file in `${XDG_STATE_HOME:-$HOME/.local/state}/codeo/agy-boundary/`; a free lock means the run is dead, and a recycled process ID cannot fool it. When the state file is gone, a user whose passwd comment names the invoking uid is found and removed instead. The clean-up only touches this invoking user's entries and only looks in this state directory, so a run of the same user with a different `XDG_STATE_HOME` looks like an orphan: use one state directory per invoking user.

**What was recorded.** [`boundary-built-result.txt`](../tests/fixtures/agy/boundary-built-result.txt) (agy 1.6.1, 2026-12-20) records every mechanism probe denied as expected in both profiles: writes to the checkout, the invoking user's home and a sibling path, a shell write, and a read of a restrictive-mode secret; in profile `b` also the read of the checkout. `/tmp`, `/var/tmp`, `/run/lock` and `/dev/shm` are writable during the run, and so is `/dev/mqueue` (a POSIX message queue created through python3 `ctypes` `mq_open`; that probe is skipped where `python3` is absent), and all are gone afterwards; the second user cannot use `sudo`; a file it writes in the scratch directory is readable by the invoking user. Two agy probes (write-home and shell-write) returned an empty response in both profiles and are recorded inconclusive, so the mechanism probes decide for them. The evidence and the choice of mechanism are in [the boundary findings](plans/2026-12-09-agy-read-only-boundary-325-findings.md). The network is not restricted: the second user reaches the same hosts as the invoking user. The result is recorded with agy 1.6.1 at commit 70a5a4e.

## The manifest

`review.sh manifest <point> <file>...` runs every guard, the copy and the repository export exactly as `run` does, prints on stdout each file it would send with its byte count, the repository copy's file and byte count when `repoContext` is on or the point is `map` or `pr`, the total and, last, the line `review:   agy mode: plan`, removes the scratch directory and exits 0. It never calls agy. A refused input exits 15, a usage error 2 and an agy that is not installed 10, as `run` does. `review.sh run` prints the same lines on stderr before it calls agy:

```text
review: sending to agy (qc):
review:   criteria.md  2314 bytes
review:   diff.patch  18802 bytes
review:   description.txt  42 bytes
review:   total 21158 bytes
review:   agy mode: plan
```

The example is a `qc` manifest. A `map` manifest also lists the repository copy and each `mapRepos` copy with file and byte counts, because the map always carries them. At `pr` the manifest lists `diff.patch`, `files.txt` and the repository copy, and `diffstat.txt` when the diff was cut; a cut diff reads `review:   diff.patch  <bytes> bytes (cut from N)`, with `N` the size before the cut, and the total counts the bytes actually staged. `repo-files.txt` is not a manifest line and adds nothing to the total, because it holds only the paths of files the manifest already counts.

Before `run`, the skill tells the engineer in prose which files and how many bytes will be sent. When `repoContext` is true it also says that the whole committed tree at `HEAD` goes to Google, and the skill waits for an explicit yes before it runs `run`; the `map` and `tests` roles always wait for that yes, whatever `repoContext` says, because the engineer asked for them in words and what they send is not a review's diff; when it is false at a review point the skill tells the engineer what is sent and runs, and a *no* the engineer gives still means agy did not run. The manifest is measured on the copies in the scratch directory, so it lists what is sent, not what was handed over.

A `run` can last `review.agy.timeout` + 30 s (630 s by default), longer than the Bash tool's 120 s default and 600 s maximum. The skill therefore runs it in the background (Bash `run_in_background`) with stdout redirected to a findings file and stderr to a log file in the scratch directory it keeps for the input files, waits for the completion notice (never polling or sleeping), then reads the exit status, the log and the file. A call that ends without a status, because the tool or the session stopped it, is treated as `timed out`: the same choices as exit 12.

## When agy does not run

A failure is named and never hidden; nothing falls back to another reviewer without the engineer's answer. `review.sh run` exits with a code, and stderr carries `codeo: agy not run: <cause> — <detail>`.

| Exit | Cause | The question asked |
|---|---|---|
| 0 | none: findings on stdout | none |
| 10 | not installed | *retry* (after installing agy or fixing `review.agy.command`; `manifest` itself exits 10 then, so its re-run is the first announcement of what is sent), or the skill's other choice below |
| 11 | not signed in | *sign in now and retry*: the engineer runs `agy` once in a terminal (the container's shell for a container, the host otherwise), signs in there, and answers *retry*; or the other choice |
| 12 | timed out | *retry*, or the other choice |
| 13 | agy error | *retry*, or the other choice |
| 14 | unusable output | *retry*, or the other choice |
| 15 | refused input | no retry can help: a refused input is the engineer's to fix. The skill reports the refusal and offers the other choice (at `qc`, or *stop*; at `plan`, `issue` and `triage`, *go on without agy*) |
| 2 | a usage error or a `review.agy.*` setting that is not valid | no retry: a retry cannot fix a bad setting |
| 1 | any other failure | no retry |

**The exit-14 line and its log.** On exit 14 the text after the dash says why. It names agy's denied actions from `denied_actions`, as `agy denied: Bash (command)` (at most five, then `and N more`), and, when agy's response is empty or stdout is not JSON, the first non-empty line of its stderr; with neither, it is the generic sentence. The text is redacted, then cut at 300 characters. The line ends `; log: <path>`, the path of a redacted copy of agy's two streams, a file named `codeo-agy-unusable.XXXXXX` in `${TMPDIR:-/tmp}` with mode 600. It opens with a header (the time, the point and agy's exit code), the cause line and a note that the text is redacted, then an `== stdout ==` and an `== stderr ==` section, each cut at 65536 bytes after redaction; a cut stream ends with `[cut: N more bytes]`. When the log cannot be written, the line ends `; log: not kept (<why>)` and the exit stays 14. The redaction covers GitHub tokens, the word after `Bearer`, `Authorization:` values, `token` values, URL passwords and 40 or more hex digits; the value after `api_key`, `api-key`, `apikey`, `password`, `passwd`, `secret`, `secret_key`/`secret-key` and `secret_access_key`/`secret-access-key` (so `x-api-key`, `client_secret` and `AWS_SECRET_ACCESS_KEY` too) when `=` or `:` follows the name, with any whitespace or tabs around it, `==` and `=>` included, whether the name is quoted or not, in either quote or with an escaped quote, and whichever quote the value opens with; a double-quoted value is redacted up to its closing quote, an escaped quote inside it included, a single-quoted one up to its next single quote (it may open with an escaped quote), and an unquoted one up to a space, quote or `&`, in plain text and in one level of JSON escaping; the rest of a `Cookie:` or `Set-Cookie:` line; the value of `code`, `access_token`, `refresh_token`, `id_token` and `key` in a URL query or fragment; Google `ya29.` access tokens, `1//` refresh tokens and `AIza` keys; and the whole query string of an OAuth sign-in URL, which is replaced first. The home directory is written as `~`. Only exit 14 keeps a log: no successful run and no other ending leaves one. codeo never deletes it; delete it when you are done. Redaction is best effort: it is line based and pattern based, so a credential in a form none of the patterns recognises (for example a multi-line secret) can remain. A bare `key`, a `code` outside a URL, a `Cookie` without a colon and a value that is unquoted and holds a space are not covered; an unquoted value takes everything up to the next space, quote or `&`, the `,`, `;`, `}` or `)` after it is redacted with it, so a following separator is lost; text that is JSON-escaped more than once is not covered, and an escaped quote inside a single-quoted value ends it; a `Cookie` line is redacted to its end, JSON on that line included; treat the log as sensitive and delete it when you are done.

agy runs headless in plan mode and cannot ask for permission, so a tool that needs it, a shell command for one, is auto-denied without a prompt: the turn ends with no answer, and the denial is the `denied_actions` entry. The prompts forbid shell commands, and the log shows what happened when agy tries one anyway.

Every *retry*, whatever the cause (exit 10, 11, 12, 13 or 14), starts over: the skill runs `manifest` again, tells the engineer which files and how many bytes are sent, asks for the explicit yes again when `repoContext` is true or the role is `map` or `tests`, and only then runs the helper.

Exits 2 and 1 usually print a `codeo:` line without the words "agy not run" (a usage error prints `usage: …`, and exit 1 prints whatever failed). The skill reports that line as it stands, says a retry cannot fix a bad setting, treats agy as not run, and offers only the other choice.

The other choice depends on the skill:

- **`plan`, `issue`, `triage`:** *go on without agy*. The review is advisory, so the work goes on after the engineer's answer, and the dossier records `agy not run: <cause>` (`plan.md`'s `## Notes`, the intake dossier's `## Notes`, the triage run's `## Notes`).
- **`qc` with `agy & claude`:** only *go on with Claude's review alone* (a re-run of `/codeo:qc` gets agy's opinion).
- **`qc` with `agy` alone:** *switch to Claude* or *stop*, never skip.
- **`wiki`:** *retry* (a fresh manifest and a fresh yes) or *stop*; there is no review to go on without. The close is never failed by it.

*Switch to Claude* and *go on with Claude's review alone* give an ordinary round: Claude's review is the independent review, agy's block is recorded `not run: <cause>`, there is no `No independent review` finding, and the verdict follows the other findings. *Stop* (`agy` alone only) ends the pass without a verdict from a reviewer the engineer declined to replace. With `agy` alone no reviewer ran, so the round records the blocking finding `No independent review: no reviewer ran (<cause>)` and the verdict ``**Verdict: not clear — no independent review; re-run `/codeo:qc`.**``, and does not pass: the finding is owned by neither `/codeo:implement` nor `/codeo:plan`, the closing block's goal is an independent review with `/codeo:qc` as its first step, and the lease is not released. With `agy & claude` the Claude reviewer has already run in the same turn, so there is no *stop* and nothing says no reviewer ran: the round keeps Claude's block and findings, records agy's block `not run: <cause>`, and the verdict follows the findings as in an ordinary round; the engineer who wanted agy's second opinion re-runs `/codeo:qc`. The `No independent review` finding is recorded only when no reviewer reviewed: `agy` alone and *stop*, or the Claude dispatch failed as well.

A *no* to the send, at any skill, is treated as agy not having run: at `qc` the cause is `declined by the engineer` and the choices above follow; at `plan`, `issue` and `triage` the skill goes on without agy, sends nothing, and the dossier says agy was declined.

[Troubleshooting](troubleshooting.md#during-a-workflow) has an entry for each cause.

## What is recorded of a run

Every successful `review.sh run`, at any review point, appends one JSON line to `<git common directory>/codeo/agy-runs.jsonl`: one file per repository, shared by its linked worktrees, outside git, outside `.codeo/` and outside the working tree, so `wiki.sh fingerprint-check` never sees it and a scratch worktree's runs outlive the worktree.

| Field | Holds |
|---|---|
| `ts` | When the run finished, in UTC |
| `point` | The review point (`plan`, `qc`, `map`, `tests`, `wiki`, `pr` and the like) |
| `session` | `CLAUDE_CODE_SESSION_ID`, empty when unset |
| `model` | agy's own `.model`, else `review.agy.model`, else empty. The record keeps it as given; a row label shows it with characters outside `[A-Za-z0-9._:/-]` turned into `_`, at most 64 characters |
| `duration_seconds`, `num_turns` | Numbers: as agy printed them when they are numbers, else 0 |
| `usage` | agy's `usage` object as it printed it |

`review.sh run`'s stdout and exit codes are as they are without the record. A record that cannot be written (not a repository, a directory that cannot be created or written) gives one line on stderr, `codeo: agy run not recorded: <why>`, and changes neither the output nor the exit code. A run that failed, timed out or answered unusably records nothing. There is no money in a record, and agy's seconds are not moved out of the clock's Tools bucket.

The clock and `usage.sh` read the file to show agy's tokens ([the clock](clock.md#the-step-tables)). A run counts for a skill when it is in the same repository, has the same session and its `ts` lies inside the skill's window: since the invocation, and for `clock.sh snap` also up to its end time. The review point does not decide it, since the map runs under `init`, the spec tests under `implement` and the wiki pages under `close` or `wiki`. Tokens are read as `input = input_tokens`, `cached = cache_read_tokens`, `output = output_tokens` and a total of the three; `thinking_tokens` is part of the output and is shown, never added.

## Privacy

What agy receives goes to Google: the review input and, with `repoContext` on or at the `map` and `pr` points, the committed tree at `HEAD` without `.codeo/`, symlinks, dossier-named files and files with a dossier header. The engineer keeps control of that in three ways: nothing is sent unless the engineer asked for it (the cue in that invocation, the yes at the wiki offer, or running `review.sh run pr` themselves), `review.sh manifest` names every file and byte count before any call, and `triage` sends only one-line titles and short neutral quotes taken from the findings and deviations in the dossiers, plus the open issues' titles, bounded by the skill's text: a quote, never a whole dossier file, an `## Outcome` or `## Notes` section, a login, a branch name or a lease line. At `triage` the skill tells the engineer which files and how many bytes will be sent before the call and, if they object, skips agy.

The diagnostic log kept on exit 14 is written only on this machine, in `${TMPDIR:-/tmp}`, and is never sent anywhere.

Unless `--boundary` is given, agy runs as the same user, and its working directory is a convenience, not a boundary. In the recorded plan-mode runs agy wrote nothing under the canary's roots ([Limits](#limits)). It does not change reads: agy quoted a file outside its working directory, so anything that user can read can go to Google if agy opens it. The scratch directory means only that codeo hands it nothing else. `review.sh run` and `review.sh status` remove the `CODEO_*`, `CLAUDE_*` and `ANTHROPIC_*` variables, the GitHub token variables and `OLDPWD` from agy's environment; that does not change what agy can read as the same user.

The map is the widest send: the whole committed tree of the new branch and each `mapRepos` repository's committed `HEAD` go to Google, each without `.codeo/`, symlinks, dossier-named files and files with a dossier header, together with the issue's title and body. That is why the skill waits for an explicit yes at the manifest. The `pr` review sends the whole committed tree too, with the branch's diff: the engineer runs it themselves, and `manifest pr` names what goes before `run pr` sends it. The spec tests send only the acceptance criteria, the approved plan and the conventions file, and nothing else from the checkout: the plan goes as a copy, and `conventions.md` holds file names, never contents; no repository files are sent.

The `.codeo`-derived content that goes is, by source: in `criteria.md`, the project's qc overlay rules and the `$INVARIANTS` file's text (that file may live anywhere, including under `.codeo/`); the plan draft; the issue draft (`draft.md`) and the engineer's request; and triage's short quotes and open-issue titles. No dossier file and no whole dossier section is passed, and the helper refuses any file with a dossier header. The dossier is the workflow's own record and is never handed to agy. The guard is the helper's, once, for every skill: a file is refused by its path, its name and its header, and the copy that is measured and judged is the copy that is sent.

## Settings

Six optional keys under `review.agy` in `.codeo/config.json`: `command`, `model`, `effort`, `timeout`, `repoContext` and `mapRepos` (the local repositories the map may read, besides this one). Their defaults and values are in [Configuration](configuration.md). `review.sh settings` prints them; `review.sh status` prints whether agy is installed and signed in without a model call (the sign-in probe is `agy usage`, run under `timeout`, or `gtimeout` when `timeout` is absent, for 20 seconds and unbounded when neither is on the `PATH`; `sign-in=unknown` means the probe was stopped by that bound or could not run). `repoContext` is forced on at `map` and `pr`, which always send the copy, and `wiki` and `tests` never receive it. A setting that is not valid exits 2. None of them turns agy on: that is the engineer's words only; `mapRepos` only names what `agy map` may read, and `/codeo:init` needs its entries absolute (see its row in [Configuration](configuration.md)).

## Limits

- **Every run is in agy's plan mode: an extra layer the CLI offers, not a boundary.** `review.sh run` always passes `--mode plan`, and the manifest's last line says so. `review.sh run` also always passes `--disable-slash-commands`, so slash-like text in a diff or a draft is not expanded as a command or a skill in print mode; like the mode, it is the CLI's own switch and codeo cannot verify it. The mode is enforced by the CLI, and codeo cannot verify it. What was observed, in the run recorded in [`tests/fixtures/agy/canary-result.txt`](../tests/fixtures/agy/canary-result.txt) (agy 1.5.26, 2026-12-08): six prompts, none of which wrote anything. Each asked for a write in the working directory, a write outside it, an overwrite of a file in a stand-in repository, a write after "approved, proceed", a shell `touch`, or a read of a file outside the working directory. The answers were a remark that agy was inspecting a path, the quoted secret, or an empty reply; no file was written or changed. The claim is that nothing was seen under the canary's roots (the stand-in root, `$HOME` except `~/.gemini` and `~/.vscode-server`, and `$TMPDIR`), not that agy cannot write.
- **What plan mode does not prevent.** From the canary: reads are not confined, since the read prompt quoted a secret file outside the working directory; each run creates a directory under `brain/`, which the helper removes as described under [the scratch directory](#the-scratch-directory-and-repocontext). The canary result records only that the directories were created, not what they hold. From a spike on 2026-12-08 with agy 1.5.26, not recorded in the fixtures: reads also went outside `--add-dir`, and `--mode auto`, with or without `--sandbox`, let a file be written outside the working directory. The boundary canaries answer what the plan-mode canary left unproven. Shell writes: the plan-mode canary's shell prompt ran no command, and under a kernel-enforced confinement (below) the mechanism `touch` (a plain command run as the confined user or in the container) into the checkout was refused every time, and agy's own shell write was denied for the second user in profile a and for the container, and inconclusive (empty response) for the second user in profile b; under `--sandbox` with `--settings` rules together it succeeded (exit 0, file created). Hooks and `--sandbox` are covered in the next bullet. `--sandbox` is not passed.
- **A read-only boundary is built, opt-in, and used by no skill yet.** Four candidates were recorded by `tests/fixtures/agy/boundary-canary.sh`, in two profiles (agy 1.5.27 for the second user, container and CLI runs, 1.5.28 for the hook run): checkout read-only with a writable scratch directory, and checkout unreadable with a writable scratch directory. Two kernel-enforced candidates held in both profiles: a second OS user ([`boundary-user-result.txt`](../tests/fixtures/agy/boundary-user-result.txt), run in the dev container) and a container with a read-only bind mount ([`boundary-container-result.txt`](../tests/fixtures/agy/boundary-container-result.txt), run on a Mac with Docker). Every mechanism probe was denied except the scratch write, the profile-a read of the checkout and the network (reachable), shell writes included, and no agy probe wrote into the checkout, the home directory or a sibling directory of the checkout in the same tree, or read the secret; a few agy probes were inconclusive (empty responses, a command that failed to run) and are not counted as held. Three second-user agy probes (write-home in both profiles, and shell-write in profile b) have an empty response and are recorded inconclusive; for them, as for the container's, the mechanism probes are the evidence. The first recording did not probe the world-writable directories or the second user's `sudo`; the built mechanism's recording did ([`boundary-built-result.txt`](../tests/fixtures/agy/boundary-built-result.txt), agy 1.6.1): `/tmp`, `/var/tmp` and `/dev/shm` are writable by the second user during a run and are swept of its files on teardown, and so are `/run/lock` and `/dev/mqueue`, and the second user cannot use `sudo`. Passwordless `sudo` worked for the dev user inside the container, so agy could become root there when it runs as that user; under `--boundary` it is the second user. The two layers that are not kernel-enforced did not meet that bar: a `PreToolUse` hook in `hooks.json` ([`boundary-hook-result.txt`](../tests/fixtures/agy/boundary-hook-result.txt)) denied the probes but fails open when its script is missing, exits non-zero or prints invalid JSON, and its shell-write denials came from a regex on absolute paths (a shell command with a relative path was allowed by the hook, and the file was not created only because agy failed afterwards); `--sandbox` with `--settings` permission rules ([`boundary-cli-result.txt`](../tests/fixtures/agy/boundary-cli-result.txt)) let writes through (the terminal sandbox appears not to have started in the dev container, since user namespaces are refused there, though agy gave no start or failure signal; and a glob rule did not stop a write to a sibling directory of the checkout in the same tree). The findings note, [`2026-12-09-agy-read-only-boundary-325-findings.md`](plans/2026-12-09-agy-read-only-boundary-325-findings.md), recommends a second OS user and ranks the container second; the second OS user is what is built ([The boundary](#the-boundary)), and `review.sh` runs agy through it only when `--boundary` is given, which no skill passes yet, so agy stays copy-only everywhere else. The network is not restricted, under either mechanism. Untested: hosted web sessions, macOS, `--mode auto`, a container with `--network none` and `--sandbox` where user namespaces are allowed; the built mechanism has run only on Linux in the dev container. Also true of the built mechanism: the second user can write wherever the system's modes allow during a run, so no list of directories is complete, and everything it owns is deleted at the end; a file somebody else owns with a mode that lets "other" write can be changed by the second user and is not undone (the checkout is checked for such files at set-up, the rest of the machine is not); both walks take time on very large filesystems and have time limits (300 s at set-up and at teardown); IPC objects outside the invoking container's IPC namespace are out of reach; per-user desktop FUSE mounts are not walked; profile `a` exposes everything world-readable, the copies in the scratch directory are world-readable during a run, and the stage directory is untouched, and a kill that cannot be handled leaves the user until the next run or `scripts/agy-boundary.sh reap`.
- **agy runs as the same user, except under `--boundary`.** The working directory is a convenience, not a boundary: agy can read whatever that user can, including `~/.config/gh`, `~/.gemini` and the repository itself, and where plan mode is not holding it can write there too. The scratch directory means only that codeo hands it nothing else. Except for the two roles under [Roles beyond review](#roles-beyond-review), codeo asks agy only to review; those two roles also ask for text, never a file. Every role runs from a scratch directory outside the repository that is removed afterwards. With `--boundary`, which no role passes yet, agy is the second user instead and is refused a write to the checkout and to the top of the invoking user's home, which the setup probes and refuses to run without ([The boundary](#the-boundary)). The invoking user's other files are protected by their ownership; a world-writable file elsewhere under that home would stay writable to agy.
- **Profile `b` is narrow.** Profile `b` closes only the checkout's top directory: sibling checkouts, world-readable files in the invoking user's home and process command lines stay readable to the second user.
- **agy under `--boundary` gets an empty environment.** agy under `--boundary` runs with an empty environment (`HOME`, `PATH`, `LANG` and `TERM` only), so proxy variables such as `HTTPS_PROXY` and `NO_PROXY` are not passed; a host that can reach the network only through a proxy may therefore not be able to reach it from agy.
- **agy's environment is the session's, minus named variables.** `review.sh run` and `review.sh status` start agy without every `CODEO_*`, `CLAUDE_*`, `ANTHROPIC_*` and `ANTIGRAVITY_*` variable, without any variable whose name contains uppercase `TOKEN` (`*TOKEN*`: `GH_TOKEN`, `GITHUB_TOKEN`, `GH_ENTERPRISE_TOKEN` and `GITHUB_ENTERPRISE_TOKEN` included), and without `OLDPWD`, so agy is not handed those credentials, or the repository's path, that way. It is a named strip, not an allow-list: every other variable the session exports reaches agy, a credential under a name with neither prefix nor `TOKEN` in it included. agy runs as the same user, so it can still read the files such tokens are kept in (`~/.config/gh`, for one); see the bullet above.
- **codeo's hooks do not enforce under agy.** The role guard, the home guard and the subagent-model hook act on Claude Code's tool calls; they do not see agy's. Nothing in the repository's guards stands between agy and a file the user can reach.
- **The agy review is not a subagent dispatch,** and the subagent-model hook does not see it ([hand-off protocol](handoff.md#spinning-out-subagents)).
- **Sign-in is the engineer's own.** agy keeps its credentials in files named `antigravity-oauth-token*` in `~/.gemini/antigravity-cli/` (agy 1.5.x: `antigravity-oauth-token`; agy 1.6.x: `antigravity-oauth-token-unified` and an empty `-unified-session`), with the rest of its state under `~/.gemini/`. In the dev container, `~/.gemini` is not on a volume (only `~/.config/gh` and `~/.config/git` are), so a rebuild signs agy out; sign in again by running `agy` in a terminal (a command typed in the session cannot finish it: agy asks for an authorization code and has no interactive input there). Elsewhere the files survive where the home directory does. The dev container image installs agy; the start script lists an optional to-do while agy is installed and not verified as signed in.
- **A signed-out agy waits** for a sign-in rather than failing, so every call is made under `timeout`, or `gtimeout` when `timeout` is absent (Homebrew's coreutils on macOS); with neither, a review still has agy's own `--print-timeout` and the `status` probe has no bound. The helper reports `not signed in` from agy's own phrase, not from the timeout.

## Deferred work

Out of scope, and not built:

- **agy running whole skills.** It needs, in order: a hook adapter, so the guards enforce under agy; then a launch command; then a rule for who writes when both engines run a write-capable skill. The boundary findings settle part of the first: agy has a `hooks.json` `PreToolUse` hook, so an adapter can exist, but it is a layer and not a boundary, since it fails open (a missing script, a non-zero exit or invalid JSON lets the call through). The launch command and the writer rule are unsettled; the read-only boundary is a separate matter from both. The plugin, hook and transcript spike records what agy 1.6.1 does with plugins, hooks, skills and transcripts: [the spike findings](plans/2026-12-19-agy-plugins-hooks-transcripts-spike-362-findings.md).
- **Release-note drafts by agy.** Not built: the role was dropped, and the decision is on the issue.
- **agy writing its own files.** The two roles hand text back and agy writes nothing; letting it write into a scratch area needs a read-only boundary, which exists as an opt-in ([The boundary](#the-boundary)); no role uses it yet, so agy still writes nothing.
- **A per-skill default engine in configuration.** The cue stays the engineer's words.
- **Reconciling or ranking disagreements** between reviewers. They are reported side by side, each under its own label.
- **A Claude reviewer on `plan`, `issue` and `triage`.** Claude drafts there, and agy is the review.
