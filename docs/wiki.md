# The generated user wiki

How codeo's user-facing GitHub Wiki is made, checked and published.

[README](../README.md)

> **Status:** current. It describes `scripts/wiki.sh`, the `wiki` point of `scripts/review.sh`, `/codeo:wiki` and step 13a of `/codeo:close`.

## Contents

| Section | What it covers |
|---|---|
| [What it is](#what-it-is) | What the wiki is for and what stays authoritative |
| [The flow](#the-flow) | One refresh, from the offer to the push |
| [When it runs](#when-it-runs) | The close step, the on-demand skill and the first publish |
| [What agy receives](#what-agy-receives) | The sources, what is left out, and what agy cannot do |
| [The checks](#the-checks) | What `wiki.sh check` refuses |
| [The review gate](#the-review-gate) | The diff, Claude's notes, the three answers and the push |
| [The bootstrap](#the-bootstrap) | A wiki has no repository until a first page is saved |
| [Failures](#failures) | One line per cause; a close never fails |
| [The pages](#the-pages) | The page list and how a project sets its own |
| [Settings](#settings) | `wiki.publish` and `review.agy.*` |
| [Limits](#limits) | What the generation does not guarantee |

## What it is

The wiki at `<repo>.wiki.git` is a user-facing view of the project's documentation: less technical than `docs/`, for people who use the project and do not work on it. `docs/` stays authoritative. The wiki is a mirror of the pages the last refresh produced: a refresh deletes every top-level `*.md` file of the wiki that it did not produce, so a page edited or added in GitHub's wiki editor is overwritten or removed by the next refresh. It is not the `wiki` entry of `modules`, which means hand-written pages kept in the repository.

## The flow

```mermaid
sequenceDiagram
    participant E as Engineer
    participant S as /codeo:close or /codeo:wiki
    participant W as scripts/wiki.sh
    participant A as agy (plan mode, scratch directory)
    participant K as <repo>.wiki.git
    S->>W: settings, then touched <PR> (close only)
    S->>W: clone (for the current pages), then stage
    S->>E: files and bytes go to agy. Refresh the wiki?
    E-->>S: yes
    S->>W: generate
    W->>A: sources, current pages, page list
    A-->>W: JSON of pages
    S->>W: check, then clone again into a fresh directory, then diff
    S->>E: the diff and Claude's notes
    E-->>S: publish, regenerate or discard
    S->>W: publish --confirmed
    W->>K: commit and push
```

## When it runs

- **`/codeo:close`**, step 13a, after a merge whose pull request changed any file under the docs directory except under the configured plans directory, at any depth and of any type (with the project root as the docs directory, any Markdown file outside `plans/`, `.codeo/` and `.github/`) (`wiki.sh touched <PR>`), when `wiki.publish` is on. It offers; a no, no answer or any failure leaves the close unchanged: one `codeo:` line and the close goes on.
- **`/codeo:wiki`**, on demand, in the checkout the project's role check allows, outside any workflow lock and with `wiki.publish` on. It updates the wiki in place; `--fresh` hands agy none of the current pages, so every page is written from the sources alone.
- **The first publish** is `/codeo:wiki`, once the wiki has a repository (see the bootstrap).

The cue is the engineer's yes at the offer, in the close step and in the skill alike. No configuration key starts a refresh: `wiki.publish` only makes the offer appear (see [the cue](review-engine.md#the-cue)).

## What agy receives

The sources are `README.md`, the top-level pages under the docs directory and each skill's name and description, read from `origin/<base>`, the base branch's committed tree. With them go the current wiki pages (none with `--fresh`) and the page list. Never `docs/plans/`, anything under `.codeo/`, a dossier or anything the review guard refuses (`review.sh refuses`): `docs/dossier.md` is left out because it carries dossier-shaped header lines, and `wiki.sh stage` prints a `left out:` line for each file it skips. The engineer sees every file and byte count first, and agy runs only on their yes.

The prompt tells agy to read the input files with its file viewer, to run no shell command, to read nothing but `input/`, to write no file, and to answer one JSON document of at most 8 pages. agy runs in plan mode from a scratch directory (see [Limits](review-engine.md#limits) for what plan mode is). It is told to write nothing, and nothing it writes is used: `wiki.sh` writes the pages from the JSON answer.

agy is not confined: it can read and write anywhere the engineer's user can, the repository and the wiki clone in the temp directory included, and the plan mode and the prompt are requests, not walls. What is guaranteed is narrower: the wiki is cloned a second time after `generate` returns, `diff` and `publish` work on that fresh clone only, and the first clone (the one `stage` read the current pages from) is never diffed or published, so a commit, ref, config or hook planted in the first clone, or a changed file in the repository, is not pushed: only the pages the engineer saw in the diff of the fresh clone are. agy runs as the same user and is not confined, so anything it does outside that, such as the global git config, the staged page list or the plugin's own files, is outside what the checks cover. `review.sh` also removes every `CODEO_*` variable and `OLDPWD` from agy's environment, so agy is not handed the repository's path that way, and its working directory holds only the staged files. `tests/wiki.test.sh` proves it with a stub agy that is given the absolute paths of the repository and of the first clone and plants a commit and a replace ref in the clone: the published pages are exactly the generated ones. A change agy makes to the repository's working tree is not prevented; it shows in `git status`. The clone is also refused when it has a `.git/config.worktree`, since git reads that file but `git config --local --list` does not show it, and only the `extensions.objectformat` and `extensions.refstorage` extensions are accepted. The wiki point never receives the repository copy, whatever `review.agy.repoContext` says. What agy receives goes to Google.

The current pages (`current-<Page>.md`) are the wiki's own text, which anyone with write access to the wiki may have edited, and the prompt tells agy to keep what they say, so a sentence planted in a page reaches agy and Google as an instruction it may follow. `--fresh` hands agy none of them, and is the way to avoid it when the wiki's editors are not all trusted; the engineer's review of the diff is the other check.

## The checks

`wiki.sh check` exits 14 with one `codeo: wiki pages refused — <reason>` line when the answer has: more than 8 pages; a name outside the page list and `_Sidebar`; an empty name, a duplicate name, or a name with a slash, a backslash, `..`, a leading dot, whitespace or a control character; an empty page, or one over 200 KB; a `[[Link]]` to a page that is not in the set (for `[[A|B]]`, when neither side names a page; a fenced code block and an inline code span are not read for links, so a page can show `[[ -f x ]]`); a NUL byte, a control character other than tab and newline (a carriage return and an escape sequence included, since they can hide text in a terminal), a bidirectional control (U+200E, U+200F, U+061C, U+202A to U+202E, U+2066 to U+2069, which reorder text in a terminal diff) or text that is not UTF-8; no `Home` page; no `_Sidebar` page; or a document that is not the pages shape. The answer must also hold every page of the page list: a listed page it lacks is refused, so a page is never deleted from the wiki by being left out. The allowed names are the `Page: ...` lines of the staged page list above its `## Guidance` heading, and `wiki.sh stage` refuses a page list of more than 8 names or one without `Home`. `wiki.sh manifest <dir>` prints the files and bytes the offer shows, over the same list `generate` sends: the sources, the current pages when there are any and the page list, never the answer.

`diff` and `publish` also verify the clone itself, as a second line behind the fresh clone, because a process that outlives agy, or a change made between the clone and the push, could still plant a commit or a setting that would show in no diff the engineer approves. Every git call on the clone runs with `GIT_NO_REPLACE_OBJECTS=1`, and the clone is refused when it has a ref other than its branch and `origin`'s (a `refs/replace/*` ref would show a tree that is not the commit's), `.git/info/grafts` or `.git/objects/info/alternates`. They ask the wiki's remote (`git ls-remote origin HEAD`, never anything stored in the clone) for its head and refuse unless the clone's `HEAD` is that commit, so a commit planted in the clone, or a wiki edited since the clone was made, ends in one line saying the clone moved or the wiki changed and to run `/codeo:wiki` again; a remote that cannot be reached is its own failure (exit 1), never read as no change. They read the clone's config with `git config --local --includes --list` and accept only `core.repositoryformatversion`, `filemode`, `bare`, `logallrefupdates`, `ignorecase`, `precomposeunicode` and `symlinks`, `extensions.objectformat`, `extensions.refstorage`, `remote.origin.fetch`, `remote.origin.tagopt`, `remote.origin.url` (which must be the wiki's URL), `branch.*.remote` and `merge`, `user.*` and `init.*`; the clone must be on the branch the remote's `HEAD` names (`ls-remote --symref`), and `publish` pushes to that branch by name; any other key (an `include.path`, a `url.*.pushInsteadOf`, a push URL, `core.hooksPath`, `core.fsmonitor`, `core.sshCommand`, a `credential.*` or an alias) is refused, and so is a hook other than git's `*.sample` files (`wiki.sh clone` makes the clone with `--template=`, so the hooks of the engineer's `init.templateDir` are not copied in and a hook found later was planted). `diff` and `publish` also refuse a clone with any changed path (tracked or untracked) that is not a top-level `*.md` file, naming the first one, since a binary, a `.gitattributes` or a file in a subdirectory could pass as a change the diff does not show; the wiki's own unchanged non-page files are no issue, and `diff` prints every page as text whatever the clone's attributes say.

## The review gate

The engineer sees the diff against the current wiki. Beside it Claude lists each statement the sources do not support; it edits nothing. The answers are *publish* (the push), *regenerate* (agy runs again, after a fresh yes at the manifest, with the notes added to the page list under a `## Guidance for this regeneration` heading) and *discard* (nothing is pushed).

The push is `wiki.sh publish --confirmed`, run only after a *publish* answer given once the diff was shown; without `--confirmed` it exits 2. The clone is a scratch clone whose stored origin must be the project's wiki URL, or `diff` and `publish` refuse it. `diff` mirrors the pages into the clone (every top-level `*.md` the refresh did not produce is deleted) and prints the stat and the diff (with `--out <file>` the whole diff goes to the file, which the skill reads to the end and shows before it asks, since a first publish of several pages can be longer than one tool result shows); `publish` commits with the engineer's own git identity and pushes, then prints `wiki: published <N> page(s) at <sha>`. Nothing to change is exit 3 and `wiki: no change`, from `diff` and from `publish` alike; a failure is exit 1 with one `codeo:` line, such as `cannot commit to the wiki clone`, which carries git's own first line (and names `user.name` and `user.email` only when git says the identity is missing), and is never read as "no change". A refused push exits 21 and `publish` undoes its commit, keeping the pages, so the clone is at the wiki's head again. A push refused for a transient cause (a network failure, a time-out) is retried by running `publish` again, not `diff`; a push rejected because the wiki moved (a non-fast-forward) fails the same way on every retry, and only a fresh `/codeo:wiki` helps.

## The bootstrap

GitHub creates `<repo>.wiki.git` only when a first page is saved in the wiki editor, and only when the repository's wiki feature is on. Until then `/codeo:wiki` prints one line saying so (`wiki.sh clone` exits 20) and `/codeo:doctor` reports `no wiki repository yet`. Only git's own `Repository not found` (or `repository '...' not found`) from `git ls-remote` of the wiki URL reads as no repository yet, and GitHub answers that for a private wiki the credentials cannot see as well, so an authorization failure of that kind is exit 20 and `remote=missing`; any other failure (a network failure, a time-out) is exit 1 with `codeo: cannot reach the wiki — ` and git's first line, and `wiki.sh status` reports `remote=unknown` for it, `remote=missing` only for not found.

## Failures

agy not installed, signed out, timed out, an agy error, unusable output, a refused input, pages `check` refuses, no wiki repository and a refused push each end the step with one `codeo:` line and `/codeo:wiki` as the retry. In `/codeo:close` the line is followed by the rest of the close, which is never failed by this step. [When agy does not run](review-engine.md#when-agy-does-not-run) has the agy causes; [Troubleshooting](troubleshooting.md) has the wiki entries.

## The pages

Home, Getting-started, Troubleshooting and `_Sidebar` by default (`lib/wiki/default-pages.txt`). A project lists its own in `.codeo/overlays/wiki.md`, section `pages`, one `<Page>: <what it is for>` line each ([detail](extension-points.md#wikipages)); at most 8 pages come back whatever the list. codeo's own list adds Skills and Configuration.

## Settings

`wiki.publish` (default `false`, a JSON boolean) makes the offer in `/codeo:close` appear and lets `/codeo:wiki` run; it never starts a refresh by itself. `/codeo:doctor` prints a `wiki` row only when it is true. agy's command, model, effort and timeout are `review.agy.*` ([Configuration](configuration.md)); each git call to the wiki (the clone, the push) is cut off after 60 seconds where `timeout` exists, and is otherwise not bounded.

## Limits

A refresh is not deterministic: two runs word a page differently, which is why the current pages are handed over and agy is told to keep a page's text unless a source changed. Review is by reading; nothing proves a page is true. A push is public and outside any pull request.
