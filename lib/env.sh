#!/usr/bin/env bash
# Resolves where codeo runs and reads the project's config. Source it; it is safe under
# `set -euo pipefail` and does nothing at source time except resolve the roots. The config is read
# lazily by the codeo_cfg* functions, so a script that never needs it never requires it to exist.
#
# Exports:
#   CODEO_PLUGIN_ROOT   the directory above lib/ (where the plugin is installed)
#   CODEO_PROJECT_ROOT  git top level of the caller's cwd (not of this file: the plugin is
#                       installed outside the project it serves)
#   CODEO_STATE_DIR     $CODEO_PROJECT_ROOT/.codeo
#   CODEO_SCHEMA        the highest config schema this plugin understands
#
# Functions:
#   codeo_die <msg>               print "codeo: <msg>" to stderr and exit 1
#   codeo_cfg <jq-filter>         raw result from .codeo/config.json; empty and exit 1 if null/absent.
#                                 An empty string or the literal "null" counts as absent. Array filters
#                                 such as .suites[] print one value per line. An unusable config (missing,
#                                 invalid JSON, no repo) prints one "codeo:" line and exits the shell.
#   codeo_cfg_required <filter>   as codeo_cfg, but dies with "config.json: missing <filter>"
#   codeo_base_branch             baseBranch (required)
#   codeo_docs_dir                docsDir, or "docs" when the key is absent
#   codeo_plans_dir               plansDir, or "docs/plans" when the key is absent
#   codeo_valid_slug <value>      status 0 when <value> matches ^[A-Za-z0-9._-]+$ and is not "." or ".."
#   codeo_valid_label_type <val>  status 0 when <val> matches ^[a-z][a-z0-9-]*$
#   codeo_timeout_bin             prints timeout when it is on the PATH, else gtimeout (Homebrew's GNU coreutils), else nothing; always exits 0
#   codeo_run_bounded <sec> <cmd> [args...]
#                                 run <cmd> bounded by <sec> seconds (5 s grace before KILL), using
#                                 timeout/gtimeout when present or a pure-bash watchdog otherwise (exit 124 on timeout)
#
# Config keys (.codeo/config.json). A new key is also added to lib/config-keys.tsv, the table
# /codeo:doctor's config-keys check reads; without it doctor reports the key as unknown:
#   schema                  integer, required, <= CODEO_SCHEMA
#   repo{owner,name}        required
#   baseBranch              required
#   board{owner,projects[],gateProject,statuses{}}   optional project board. projects[] and
#                           gateProject are integers (project numbers). statuses keys are camelCase
#                           logical names (ready, inProgress, inReview, done, backlog) mapping to the
#                           board's own option names; a key with no entry resolves to its conventional
#                           default (ready → Ready, backlog → Backlog, inProgress → In progress,
#                           inReview → In review, done → Done); any other name passes through as an
#                           option name.
#   labelTypes{}            issue label -> branch type
#   issue{priority}         optional; priority is a bool, default false: true makes /codeo:issue give every issue it files exactly one priority label (priority: blocker, high, medium or low) and makes /codeo:doctor check the four labels exist
#   suites[]{name,paths[],build,test,filter,parallel,runner,preflight,cacheDirs[]} test suites and the paths that trigger them.
#                           parallel is a bool, default false: true means the suite may run together
#                           with other parallel suites.
#                           filter is a command template that runs ONE test, {} standing for the
#                           test's name (e.g. pytest -k {}); absent means the suite has no
#                           single-test form and its whole test command is the proof.
#                           runner is optional ("host" default, "container", or "macos"); codeo gate
#                           uses it to dispatch suites on the host, inside the project's container
#                           (with optional Compose sidecars), or over SSH to gate.macHost.
#                           preflight is an optional host prerequisite command checked by doctor and
#                           gate (non-zero in gate is infrastructure exit 4, label kept).
#                           cacheDirs[] is an optional list of safe repo-relative cache directories
#                           persisted across PR runs on macos workers without leaking git state.
#   skipGlobs[]             paths that never trigger a suite
#   tools[]                 optional; command names the dev container must provide (checked by the container start and by /codeo:doctor)
#   resources[]{name,paths[],parameterised}           exclusive resources (locks) and their footprints
#   environment{resource,hooks{activate,revoke,preflight,start,deployed,deploy}}   optional shared environment
#                           deployed prints one line per workload, four tab-separated columns: name,
#                           revision, state (running|rolling|stopped), declared (yes|no); the fourth
#                           column is optional and absent means unknown. A non-zero exit from deployed
#                           means "not yet checkable", never a pass. deploy is the project's whole
#                           deploy step: its last stdout line is the deployed revision (an empty last
#                           line means HEAD after the hook), a non-zero exit is a failed task, and it
#                           commits its own bookkeeping, printing the revision after that commit, so
#                           there is no tag-only exemption. The caller stops if the tree is dirty
#                           after the hook.
#   hooks{onLeaseChange}    optional; a shell command run best effort after every lease change
#                           that reaches origin (stdout discarded, a failure only reported)
#   docsDir                 optional; the project's documentation directory, relative to the root
#                           (default docs)
#   plansDir                optional; where plans are saved, relative to the root (default docs/plans)
#   invariants              path to the project's invariants document
#   triage{parkedDays}      optional; days without a pushed change after which /codeo:triage asks
#                           about an in-flight workflow (default 7; more than this is parked)
#   prune{keep}             optional; how many of the newest archived dossiers scripts/prune.sh keeps (default 25)
#   models{subagent,reviewer,agy{subagent,reviewer}}  subagent and QC reviewer model names; models.agy.*
#                           sets explicit Antigravity (agy) model tiers (flash_lite, flash, pro, inherit)
#                           instead of mapping haiku/sonnet/opus automatically in agy host mode
#   review{backend,crossEngine,allowPaths[],agy{command,model,effort,timeout,repoContext,mapRepos,points},claude{command,model,effort,timeout,repoContext,mapRepos,points}}
#                           optional; backend ("agy" or "claude", default "agy"); crossEngine (bool,
#                           default false: opts into cross-engine review usage); allowPaths[] (list of
#                           repo-relative path globs exempted from the sensitive-file denylist); agy, the
#                           Antigravity CLI, as a second reviewer (scripts/review.sh): command (default agy),
#                           model and effort (default empty: agy's own), timeout (seconds, positive integer,
#                           default 600), repoContext (true hands agy a copy of the committed tree at HEAD,
#                           sent to Google; agy is not confined to it either way; default false), mapRepos (a
#                           JSON list of further local repositories the map point exports, sent to Google; default []);
#                           claude, the read-only headless `claude -p` reviewer (command default claude, same keys)
#   gate{mode,macHost,macMode,linuxHost,linuxMode,prReview,queueLabel,gatekeeper,appId,requireApproval,allowHostRunner}  optional; the local merge queue (scripts/gate.sh): mode is github
#                           (default) or local (the gatekeeper validates and merges queued pull requests on this
#                           machine; doctor keeps verifying rulesets when available on the repository plan), macHost an ssh host (a stateless Mac; the
#                           environment variable CODEO_GATE_MAC_HOST overrides it), macMode off, advisory or required
#                           (default required with a host, else off), linuxHost an ssh host (or "pool" to pick a
#                           healthy Linux worker from pool.conf; CODEO_GATE_LINUX_HOST overrides it) for offloading
#                           Linux host/container suites in parallel with macHost, linuxMode off, optional (fall back
#                           to local execution when unreachable) or required (default required with a linuxHost, else
#                           off), prReview off (default), advisory or required
#                           (either sends the trial tree to Google), queueLabel the label that queues a pull request
#                           (default ready-to-merge), gatekeeper an optional GitHub login whose `<!-- codeo-gate -->`
#                           comments are trusted (when unset, any repository writer/maintainer/admin is accepted),
#                           appId an optional positive integer GitHub App integration_id pinned on codeo/gate in
#                           codeo-gate.json and verified by doctor, requireApproval an optional bool requiring
#                           reviewDecision == "APPROVED" before gate.sh executes or merges a PR (defaults to true
#                           when .github/rulesets/default-branch.json requires >= 1 approval with no bypass_actors,
#                           else false), allowHostRunner an optional bool (default false) explicitly opting in to
#                           runner: "host" suites when requireApproval is active in a multi-developer repository.
#                           A person's own ${XDG_CONFIG_HOME:-$HOME/.config}/codeo/gate.json (keys mode, macHost, macMode,
#                           linuxHost, linuxMode, prReview, appKeyFile, under their lowercase owner/name) overrides these per user; lib/gate-user.sh reads it
#   wiki{publish}           optional; publish is a bool, default false: true lets /codeo:docs wiki publish the generated user wiki. Not the wiki entry of modules[]
#   modules[]               optional modules the project enables
#   plugin{repo,ref,sha,allow[]}  optional; the codeo plugin this project pins: repo (owner/name), ref (a vN.N.N tag), sha (40 hex: the commit the tag must resolve to) and allow[] (repos the default branch permits, default just its own plugin.repo); read by the dev container's plugins.sh
#   stacks[]                optional; names recorded by setup.sh --stack (informational only)
#   ci{requiredChecks[]}    optional; checks the project's CI requires before a merge
#   qc{requireDossier,exemptActors[],exemptGlobs[]}  optional; read by scripts/qc-verdict.sh from the committed
#                           base branch only (never from the PR head) and validated by /codeo:doctor:
#                           requireDossier (bool, default false: true fails closed when a non-exempt PR lacks
#                           an archived .codeo/done/<N>/qc.md), exemptActors[] (GitHub logins exempt from
#                           requireDossier, e.g. dependabot[bot]), exemptGlobs[] (repo-relative path globs;
#                           PRs changing only matching paths are exempt from requireDossier).
#   clock{chat,comment,stepTokens}  optional; read only by scripts/clock.sh. chat: off, summary (default) or step, what the clock prints in chat;
#                           comment: off or summary (default), whether /codeo:close posts the workflow total on the issue;
#                           stepTokens: a bool, default false, true adds the per-model Tokens table to the step table
#   container{memory,cpus,shmSize,ports[],envFile,cacheVolumes[]{name,target},dockerSocket,devices[],mounts[]{source,target,readonly},composeFile}
#                           optional dev container runtime configuration read by codeo-container.sh from the committed
#                           base branch only (never from an unmerged PR or dirty tree) and validated by /codeo:doctor.
#                           Privileged keys (dockerSocket, devices, mounts) require explicit per-host opt-in via
#                           ${XDG_CONFIG_HOME:-$HOME/.config}/codeo/privileged.json or --allow-privileged.
#   cloud{gcp{allowedProjects[]}}  optional GCP dev-project allowlist guardrail checked by host launch, container start
#                           (gcp-guard.sh), and /codeo:doctor: fails closed when GCP credentials are mounted/active and
#                           the active GCP project is outside cloud.gcp.allowedProjects.
#   workspace{runtime,capabilities[]}  optional default issue workspace runtime ("container" default or "worktree")
#                           and required pool host capability tags (lowercase tags matching ^[a-z][a-z0-9_-]{0,23}$)
#                           read by codeo issue|go and validated by /codeo:doctor.
#   team{org,roles{owner,sde,sdet,stakeholder}{team,users[]},guards{readyApprovers[],releaseApprovers[],qaSignoffRoles[],envLeases{}}}
#                           optional GitHub-backed team RBAC read strictly from origin/<baseBranch> by
#                           scripts/authz.sh and verified against live GitHub settings by scripts/doctor.sh --team.
#                           When absent, single-developer and unconfigured repos continue with zero changes.

CODEO_PLUGIN_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# Failure leaves the root empty rather than aborting the sourcing script; codeo_cfg then says why.
CODEO_PROJECT_ROOT=$(git rev-parse --show-toplevel 2>/dev/null || true)
CODEO_STATE_DIR="$CODEO_PROJECT_ROOT/.codeo"
CODEO_SCHEMA=1
export CODEO_PLUGIN_ROOT CODEO_PROJECT_ROOT CODEO_STATE_DIR CODEO_SCHEMA

codeo_die() {
    echo "codeo: $*" >&2
    exit 1
}

# Prints the config path after checking it exists and parses, so every reader refuses the same way.
_codeo_config_file() {
    [[ -n "$CODEO_PROJECT_ROOT" ]] || codeo_die "not inside a git repository"
    local file="$CODEO_STATE_DIR/config.json"
    [[ -f "$file" ]] || codeo_die "config.json not found at $file"
    jq empty "$file" 2>/dev/null || codeo_die "config.json: invalid JSON in $file"
    printf '%s\n' "$file"
}

codeo_cfg() {
    local file value
    # exit, not return: the resolver has already printed the one line explaining the failure, and
    # a function on the left of || runs with errexit off, so a mere failed assignment would let
    # the caller carry on with an empty file name.
    file=$(_codeo_config_file) || exit 1
    value=$(jq -r "$1" "$file" 2>/dev/null) || codeo_die "config.json: bad filter $1"
    # jq prints the word null for an absent key; a literal "null" string is not a valid setting.
    if [[ -z "$value" || "$value" == "null" ]]; then
        return 1
    fi
    printf '%s\n' "$value"
}

codeo_cfg_required() {
    codeo_cfg "$1" || codeo_die "config.json: missing $1"
}

codeo_base_branch() {
    codeo_cfg_required .baseBranch
}

# The directory keys are optional, so a project that sets neither still gets conventional paths.
codeo_docs_dir() {
    codeo_cfg .docsDir || echo docs
}

codeo_plans_dir() {
    codeo_cfg .plansDir || echo docs/plans
}

codeo_valid_slug() {
    local v=${1:-}
    [[ $v =~ ^[A-Za-z0-9._-]+$ && $v != . && $v != .. ]]
}

codeo_valid_label_type() {
    local v=${1:-}
    [[ $v =~ ^[a-z][a-z0-9-]*$ ]]
}

codeo_timeout_bin() {
    if command -v timeout > /dev/null 2>&1; then
        echo timeout
    elif command -v gtimeout > /dev/null 2>&1; then
        echo gtimeout
    fi
    return 0
}

# _codeo_kill_tree <sig> <pid>: signal <pid> and its descendant tree when pgrep is available.
_codeo_kill_tree() {
    local sig=$1 pid=$2 child
    if command -v pgrep > /dev/null 2>&1; then
        for child in $(pgrep -P "$pid" 2> /dev/null || true); do
            _codeo_kill_tree "$sig" "$child"
        done
    fi
    kill "-$sig" "$pid" 2> /dev/null || true
}

# codeo_run_bounded <seconds> <cmd> [args...]: run a command with a wall-clock bound.
# Uses timeout or gtimeout when on PATH (wrapped in setsid --wait when available, with SIGTTIN/SIGTTOU
# ignored so background terminal reads cannot freeze uutils timeout in state T); otherwise runs a
# pure-bash watchdog that kills the command tree and returns 124 on timeout, killing its own sleep
# cleanly when the command finishes fast.
codeo_run_bounded() {
    local secs=$1 bin
    shift
    bin=$(codeo_timeout_bin)
    if [[ -n "$bin" ]]; then
        if setsid --wait true </dev/null >/dev/null 2>&1; then
            (
                trap '' TTIN TTOU
                exec setsid --wait "$bin" -k 5 "$secs" "$@"
            )
        else
            (
                trap '' TTIN TTOU
                exec "$bin" -k 5 "$secs" "$@"
            )
        fi
        return $?
    fi
    local flag cmd_pid wd_pid rc=0
    flag=$(mktemp "${TMPDIR:-/tmp}/codeo-bound.XXXXXX")
    (
        trap '' TTIN TTOU
        if setsid --wait true </dev/null >/dev/null 2>&1; then
            exec setsid --wait "$@"
        fi
        exec "$@"
    ) &
    cmd_pid=$!
    (
        spid=
        trap '[ -z "${spid:-}" ] || kill "$spid" 2>/dev/null || true; exit 0' TERM INT
        sleep "$secs" &
        spid=$!
        wait "$spid" 2> /dev/null || exit 0
        spid=
        printf '1\n' > "$flag"
        _codeo_kill_tree TERM "$cmd_pid"
        kill -0 "$cmd_pid" 2> /dev/null || exit 0
        sleep 5 &
        spid=$!
        wait "$spid" 2> /dev/null || exit 0
        spid=
        _codeo_kill_tree KILL "$cmd_pid"
    ) &
    wd_pid=$!
    wait "$cmd_pid" || rc=$?
    _codeo_kill_tree TERM "$wd_pid"
    wait "$wd_pid" 2> /dev/null || true
    if [[ -s "$flag" ]]; then
        rm -f -- "$flag"
        return 124
    fi
    rm -f -- "$flag"
    return "$rc"
}
