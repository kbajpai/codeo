#!/usr/bin/env bash
# Writes the dev container and sbx sandbox files into the project from the plugin's templates
# (templates/containers/), filling in the project's own names from .codeo/config.json. Run from
# inside the project.
#
#   containers.sh [--check] [--force [--allow-downgrade]] | --stamp   (--stamp is for the plugin's own maintainers: it numbers the templates' revisions)
#
# Names come from config: the codename (`codename`, required) prefixes every container,
# sandbox, image and volume (<codename>-home, <codename>-<N>, <codename>-dev, <codename>-gh), and
# repo.owner/repo.name give the repository URL, and baseBranch (default main) is the branch the raw URL and the clones follow. Nothing defaults to codeo's own values.
#
# Two kinds of file:
#   managed  the scripts (.devcontainer/scripts/*, copied as they are, and codeo, codeo-container.sh, codeo-host.sh, codeo-serve.sh, codeo-pool.sh, codeo-track.sh, codeo-sandbox.sh) and the man page codeo.1: rewritten from
#            the template whenever --force is given. Each carries a revision stamp (codeo-template: N) and each project copy is
#            classified against its template: ok (identical), older (a lower stamp or none: the plugin has moved on), newer
#            (a higher stamp: the project holds a later revision than this plugin's), edited (the same stamp, other content:
#            a local change) or missing.
#   seed     the files a project edits (the Dockerfile and its toolchain section, devcontainer.json,
#            the sbx image pin, the skill overlays under .codeo/overlays/): written only when absent, never classified, never overwritten.
# Without --force an existing file is left alone and reported as skipped. --check writes nothing and prints "containers: <class> <path>"
# for each managed file; it exits 1 when any is older, edited or missing (newer alone exits 0, except in the plugin's own checkout, where a newer copy is drift and exits 1).
# --force refuses the whole run when any managed file is newer: it prints "containers: newer <path>" for each, writes nothing and
# exits 1, unless --allow-downgrade is also given (valid only with --force). Otherwise output is one
# "containers: wrote|skip <path>" line per file. Exit 0 on success, 1 when --check finds a difference, --force refuses
# or the config is unusable, 2 on a usage error.
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/../lib/env.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/codename.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/container-stamp.sh"

usage() {
    echo "usage: containers.sh [--check] [--force [--allow-downgrade]] | --stamp" >&2
    exit 2
}

check=0
force=0
stamp=0
allow_downgrade=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --check) check=1 ;;
        --force) force=1 ;;
        --stamp) stamp=1 ;;
        --allow-downgrade) allow_downgrade=1 ;;
        *) usage ;;
    esac
    shift
done
((check == 0 || force == 0)) || usage
((allow_downgrade == 0 || force == 1)) || usage
((stamp == 0 || (check == 0 && force == 0))) || usage

# --stamp edits the plugin's own templates (it needs no project): it numbers each managed file's revision and writes
# templates/containers.manifest.
if ((stamp)); then
    codeo_template_stamp_all "$CODEO_PLUGIN_ROOT"
    exit 0
fi

[[ -n "$CODEO_PROJECT_ROOT" ]] || codeo_die "not inside a git repository"
cfg=$(_codeo_config_file) || exit 1
msg=$(codeo_containers_error "$cfg") || codeo_die "$msg"
owner=$(codeo_cfg_required .repo.owner)
repo=$(codeo_cfg_required .repo.name)
codename=$(codeo_cfg .codename) || codeo_die "config.json has no codename: run /codeo:setup --containers (it adds one), or set codename in .codeo/config.json"
base=$(codeo_cfg .baseBranch || echo main)

# setup.sh writes TODO-set-me for what it could not read; that must never be rendered into a file or a URL.
msg=$(codeo_base_value_error "$base") || codeo_die "$msg"
[[ $owner != TODO-set-me && $repo != TODO-set-me ]] || codeo_die "config.json: repo.owner and repo.name are TODO-set-me; set repo in .codeo/config.json to the GitHub owner and repository name"

# The validator above lets only the characters file names, container names and URLs allow through (so the sed in render needs no escaping).

tpl_root="$CODEO_PLUGIN_ROOT/templates/containers"
[[ -d $tpl_root ]] || codeo_die "no templates at $tpl_root"

# render <template> <destination>: the template with the project's names filled in.
render() {
    sed -e "s|@CODENAME@|$codename|g" -e "s|@REPO_SLUG@|$owner/$repo|g" -e "s|@BASE_BRANCH@|$base|g" "$1" >"$2"
}

# Classify every managed file first: --check reports the class of each, and --force refuses the whole run (writing
# nothing) when any file is newer than this plugin's template, unless --allow-downgrade was given.
differs=0
newer=()
own=0 saw_newer=0
[[ $(cd "$CODEO_PROJECT_ROOT" && pwd -P) == "$(cd "$CODEO_PLUGIN_ROOT" && pwd -P)" ]] && own=1
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
if ((check || force)); then
    while IFS= read -r -d '' src; do
        rel=$(codeo_template_rel "$CODEO_PLUGIN_ROOT" "$src")
        codeo_template_is_seed "$rel" && continue
        render "$src" "$tmp"
        class=$(codeo_template_class "$tmp" "$CODEO_PROJECT_ROOT/$rel")
        if ((check)); then
            echo "containers: $class $rel"
            [[ $class == ok || $class == newer ]] || differs=1
            if [[ $class == newer ]]; then
                saw_newer=1
                ((own == 0)) || differs=1
            fi
        elif [[ $class == newer ]]; then
            newer+=("$rel")
        fi
    done < <(codeo_template_managed "$CODEO_PLUGIN_ROOT")
fi
if ((check)); then
    if ((own && saw_newer)); then
        echo "containers: a newer copy here is drift: the templates in this checkout are the source; run containers.sh --stamp if you changed a template, or containers.sh --force --allow-downgrade to restore the copy" >&2
    fi
    exit "$differs"
fi
if ((${#newer[@]} > 0 && allow_downgrade == 0)); then
    for rel in "${newer[@]}"; do echo "containers: newer $rel"; done
    echo "containers: refusing to overwrite files newer than this plugin's templates; set plugin.ref in .codeo/config.json to a release that carries them, or pass --allow-downgrade to replace them" >&2
    exit 1
fi
while IFS= read -r -d '' src; do
    rel=$(codeo_template_rel "$CODEO_PLUGIN_ROOT" "$src")
    dest="$CODEO_PROJECT_ROOT/$rel"
    if [[ -e $dest ]] && { ((force == 0)) || codeo_template_is_seed "$rel"; }; then
        echo "containers: skip $rel"
        continue
    fi
    mkdir -p "$(dirname "$dest")"
    render "$src" "$tmp"
    [[ ! -L $dest ]] || rm -f "$dest"
    cat "$tmp" >"$dest"
    chmod --reference="$src" "$dest" 2>/dev/null || { [[ -x $src ]] && chmod +x "$dest"; } || true
    echo "containers: wrote $rel"
done < <(codeo_template_sources "$CODEO_PLUGIN_ROOT")
