# The generated user wiki

How codeo's user-facing GitHub Wiki is made, checked and published.

[README](../README.md)

> **Status:** current once #322 is merged. It describes `scripts/wiki.sh`, the `wiki` point of `scripts/review.sh`, `/codeo:wiki` and step 13a of `/codeo:close`.

## Contents

| Section | What it covers |
|---|---|
| [What it is](#what-it-is) | What the wiki is for and what stays authoritative |
| [The flow](#the-flow) | One refresh, from the offer to the push |
| [When it runs](#when-it-runs) | The close step, the on-demand skill and the first publish |
| [What agy receives](#what-agy-receives) | The sources, what is left out, and what agy cannot do |
| [The checks](#the-checks) | What `wiki.sh check` refuses |
| [The review gate](#the-review-gate) | The diff, Claude's notes and the three answers |
| [The bootstrap](#the-bootstrap) | A wiki has no repository until a first page is saved |
| [Failures](#failures) | One line per cause; a close never fails |
| [The pages](#the-pages) | The page list and how a project sets its own |
| [Settings](#settings) | `wiki.publish` and `review.agy.*` |
| [Limits](#limits) | What the generation does not guarantee |

## What it is

The wiki at `<repo>.wiki.git` is a user-facing view of the project's documentation: less technical than `docs/`, for people who use the project and do not work on it. `docs/` stays authoritative. The wiki is a mirror of the pages the last refresh produced; a page edited in GitHub's wiki editor is overwritten by the next refresh. It is not the `wiki` entry of `modules`, which means hand-written pages kept in the repository.

## The flow

```mermaid
sequenceDiagram
    participant E as Engineer
    participant S as /codeo:close or /codeo:wiki
    participant W as scripts/wiki.sh
    participant A as agy (plan mode, scratch directory)
    participant K as <repo>.wiki.git
    S->>W: touched <PR> (close only)
    S->>W: stage
    S->>E: files and bytes go to agy. Refresh the wiki?
    E-->>S: yes
    S->>W: generate
    W->>A: sources, current pages, page list
    A-->>W: JSON of pages
    S->>W: check, clone, diff
    S->>E: the diff and Claude's notes
    E-->>S: publish, regenerate or discard
    S->>W: publish --confirmed
    W->>K: commit and push
```

## When it runs

- **`/codeo:close`**, step 13a, after a merge whose pull request changed a top-level page under the docs directory, when `wiki.publish` is on. It offers; a no, no answer or any failure leaves the close unchanged.
- **`/codeo:wiki`**, on demand, in the home checkout, outside any workflow lock. `--fresh` hands agy none of the current pages.
- **The first publish** is `/codeo:wiki`, once the wiki has a repository (see the bootstrap).

## What agy receives

`README.md`, the top-level pages under the docs directory, each skill's name and description, the current wiki pages (not with `--fresh`) and the page list, read from the base branch's committed tree. Never `docs/plans/`, anything under `.codeo/`, a dossier or a file with a dossier header (`docs/dossier.md` is left out, and the manifest says so). The engineer sees every file and byte count first, and agy runs only on their yes. agy runs in plan mode from a scratch directory, answers one JSON document of pages and writes nothing; `wiki.sh` writes the pages. agy is not confined (see [Limits](review-engine.md#limits)) and what it receives goes to Google.

## The checks

`wiki.sh check` refuses a set of pages with: a name outside the list and `_Sidebar`; a name with a slash, a backslash, `..`, a leading dot or `.git`; an empty page or one over 200 KB; a `[[Link]]` to a page not in the set; no `Home` or no `_Sidebar`; text that is not UTF-8.

## The review gate

The engineer sees the diff against the current wiki. Beside it Claude lists each statement the sources do not support; it edits nothing. The answers are *publish* (the push), *regenerate* (agy runs again with the notes as guidance) and *discard* (nothing is pushed).

## The bootstrap

GitHub creates `<repo>.wiki.git` only when a first page is saved in the wiki editor. Until then `/codeo:wiki` prints one line saying so and `/codeo:doctor` reports `no wiki repository yet`.

## Failures

agy not installed, signed out, timed out, an agy error, unusable output, a refused input, no wiki repository and a refused push each end the step with one `codeo:` line and `/codeo:wiki` as the retry. `review-engine.md` has the agy causes.

## The pages

Home, Getting-started, Troubleshooting and `_Sidebar` by default. A project lists its own in `.codeo/overlays/wiki.md`, section `pages`, one `<Page>: <what it is for>` line each. codeo's own list adds Skills and Configuration.

## Settings

`wiki.publish` (default `false`) turns the offer and the skill on. agy's command, model, effort and timeout are `review.agy.*`.

## Limits

A refresh is not deterministic: two runs word a page differently, which is why the current pages are handed over and agy is told to keep a page's text unless a source changed. Review is by reading; nothing proves a page is true. A push is public and outside any pull request.
