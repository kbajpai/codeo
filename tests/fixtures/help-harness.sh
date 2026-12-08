# Sourced by the help tests, never run. It gives a scratch directory with stub docker, sbx, git, gh,
# curl, claude, flock and jq that log "<stub> <args>" to $h_dir/calls and exit 1, and a runner that
# starts a script under env -i so a help text is proven to need nothing from the host.
#
#   h_mirror                     $h_scratch/system, links to the host's tools minus the hidden names, built by the first h_setup
#   h_setup                      make $h_dir, $h_dir/bin, $h_dir/home, an empty $h_dir/calls
#   h_run <script> [args...]     run it; sets h_status, h_out, h_err
#   h_headings <text>            print the column-0 all-uppercase lines of <text>
#   h_fail <case> <message>      count one failure
#   h_finish                     print "all cases passed", or exit 1 after the FAIL lines

h_failures=0
h_scratch=$(mktemp -d)
trap 'rm -rf "$h_scratch"' EXIT

# shellcheck source=system-mirror.sh
source "$(dirname "${BASH_SOURCE[0]}")/system-mirror.sh"
h_mirror=$h_scratch/system

h_setup() {
    [[ -d $h_mirror ]] || system_mirror "$h_mirror"
    h_dir=$(mktemp -d "$h_scratch/case.XXXXXX")
    mkdir -p "$h_dir/bin" "$h_dir/home"
    : >"$h_dir/calls"
    local n
    for n in docker sbx git gh curl claude flock jq; do
        cat >"$h_dir/bin/$n" <<'STUB'
#!/bin/bash
echo "${0##*/} $*" >>"${0%/bin/*}/calls"
exit 1
STUB
        chmod +x "$h_dir/bin/$n"
    done
}

h_run() {
    local script=$1
    shift
    h_status=0
    env -i HOME="$h_dir/home" PATH="$h_dir/bin:$h_mirror" CODEO_HOME="$h_dir/codeo" \
        bash "$script" "$@" >"$h_dir/out" 2>"$h_dir/err" || h_status=$?
    h_out=$(cat "$h_dir/out")
    h_err=$(cat "$h_dir/err")
}

h_headings() {
    grep -E '^[A-Z][A-Z ]*$' <<<"$1" || true
}

h_fail() {
    printf 'FAIL %s: %s\n' "$1" "$2"
    h_failures=$((h_failures + 1))
}

h_finish() {
    if ((h_failures > 0)); then
        exit 1
    fi
    echo "all cases passed"
}
