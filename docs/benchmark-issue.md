# The benchmark issue

> **Status:** current. `clock.sh bench` files the issue below on the repository it runs in; the run recipe and the issue text live here and nowhere else.

The benchmark issue is a fixed, throwaway task that is identical on every machine. Running it through the workflow on several machines gives runs that can be put side by side with `clock.sh compare`. It depends on no repository state and no particular project, so any project that has installed codeo can run it.

## Contents

| Section | What it covers |
|---|---|
| [What it is for](#what-it-is-for) | Why a fixed task, and what the numbers mean |
| [Running it on a machine](#running-it-on-a-machine) | The recipe, from filing the issue to stashing or abandoning it |
| [The issue text](#the-issue-text) | The title and body `clock.sh bench` files |

## What it is for

Two machines running different work cannot be compared. The benchmark gives each one the same small task, so the difference between their runs is the machine: model time, tool time and network time. Engineer wait and idle depend on the person, so `clock.sh compare` shows them apart and does not compare them. The numbers only mean something when the same model and network conditions are used for every run.

[clock.md](clock.md) describes the clock itself.

## Running it on a machine

1. File a fresh issue: `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" bench`. It makes sure the `benchmark` label exists, files the issue with it and prints the new issue number. `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" bench --dry-run` prints the title and body and files nothing.
2. On a project with a project board, `/codeo:init` starts only an issue whose card is in Ready, so move the new issue's card to Ready first: by hand on the board, or with `/codeo:triage` on the engineer's say-so. A project without a board needs nothing.
3. Run the workflow on it, one step after another: `/codeo:init #<N>`, `/codeo:plan`, `/codeo:implement`, `/codeo:qc`.
4. End the workflow without a merge, by one of two routes. Nothing merges on either, and close posts the workflow total on the issue, as a comment that holds the run's record, only while `clock.comment` is `summary`. A project with `clock.comment: off` keeps it at `summary` for the run, or posts the record by hand with `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" run <N> --state <s> --comment --force`.
   - Abandon, the route to prefer: `/codeo:close` opens the pull request, close that pull request unmerged on GitHub, run `/codeo:close` again and choose abandon. The total is posted with the state `abandoned`, and the workflow goes back to the backlog.
   - Stash, the quick route: `/codeo:close --stash` parks the workflow and posts the total with the state `stashed`. It leaves a startable workflow behind: the card stays Ready, the issue stays open and the branch stays pushed, so `/codeo:triage` raises it. Remove it by closing the issue and deleting the branch on GitHub, or run `/codeo:triage` and let it handle the leftover.
5. On any machine, `bash "${CLAUDE_PLUGIN_ROOT}/scripts/clock.sh" compare` reads the records from the issues labelled `benchmark` and compares the machines.

`${CLAUDE_PLUGIN_ROOT}` is the plugin's directory, so the commands find the scripts in any project that has installed codeo. `compare` without `--file` reads the issues through `scripts/github.sh`, so it needs a configured project (`.codeo/config.json`); outside one, pass `--file`.

`clock.sh compare` accepts either state, but use the same route for every run on every machine, so the runs are comparable.

Every run files its own issue, so a second run on the same machine is another issue, and compare averages the runs of one machine.

## The issue text

`clock.sh bench` reads the two regions below: the line after `### Title` is the title, and the lines between the two comment markers are the body.

### Title

Add a hello script and its test

### Body

<!-- benchmark-body:start -->
### Description

Add a small shell script that prints one fixed line, and a test that runs it and checks the output. Both files go in a new directory `codeo-benchmark/` at the top of the repository.

### Motivation / Context

This is a fixed task used to time the workflow on different machines. It is the same everywhere, needs nothing from the project it runs in, and is stashed or abandoned after the run, so it is never merged.

### Key Requirements

- Create `codeo-benchmark/hello.sh`. It prints exactly the line `hello, benchmark` and exits 0.
- Create `codeo-benchmark/hello.test.sh`. It runs `hello.sh`, exits 0 only if the output is exactly `hello, benchmark`, and exits non-zero otherwise.
- Use plain bash and no dependency. Do not touch the project's own suites, configuration or any other file.

### Acceptance Criteria

- [ ] `codeo-benchmark/hello.sh` exists, prints exactly `hello, benchmark` and exits 0.
- [ ] `codeo-benchmark/hello.test.sh` exists, runs `hello.sh` and exits 0 only when the output matches.
- [ ] `bash codeo-benchmark/hello.test.sh` exits 0.
<!-- benchmark-body:end -->
