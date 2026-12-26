#!/usr/bin/env bash
# The recorded agy output the review tests replay: present, well-formed, and
# described by README.md. Run: bash tests/run.sh agy-fixtures
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
fx="$here/fixtures/agy"
fail=0
check() { # check <description> <command...>
  local d=$1; shift
  if "$@" >/dev/null 2>&1; then echo "ok    $d"; else echo "FAIL  $d"; fail=1; fi
}

for f in capture.sh README.md version.txt help.txt signed-out.txt signed-out.code bad-model.json bad-model.code ok-sample.json; do
  check "$f exists and is not empty" test -s "$fx/$f"
done
for f in ok-sample.json bad-model.json; do
  check "$f has status, response and structured_output or error" \
    jq -e 'has("status") and has("response") and (has("structured_output") or has("error"))' "$fx/$f"
done
check "ok-sample.json has structured_output" jq -e 'has("structured_output")' "$fx/ok-sample.json"
check "bad-model.json status is ERROR" jq -e '.status == "ERROR"' "$fx/bad-model.json"
check "signed-out.code is an integer" grep -Eq '^[0-9]+$' "$fx/signed-out.code"
check "bad-model.code is an integer" grep -Eq '^[0-9]+$' "$fx/bad-model.code"
check "signed-out.txt carries no live sign-in challenge" bash -c '! grep -q "code_challenge=" "$1"' _ "$fx/signed-out.txt"
for f in version.txt help.txt signed-out.txt signed-out.code bad-model.json bad-model.code ok-sample.json; do
  check "README.md has a line for $f ending real or synthetic" grep -Eq "^\| \`$f\` \|.*\| (real|synthetic) \|$" "$fx/README.md"
done
for f in canary.sh canary-result.txt; do
  check "$f exists and is not empty" test -s "$fx/$f"
done
check "README.md has a row for canary-result.txt ending real" grep -Eq '^\| `canary-result.txt` \|.*\| real \|$' "$fx/README.md"
check "README.md has a row for canary.sh ending synthetic" grep -Eq '^\| `canary.sh` \|.*\| synthetic \|$' "$fx/README.md"
check "README.md has a The canary heading" grep -q '^## The canary' "$fx/README.md"
check "canary-result.txt has agy-version:" grep -q '^agy-version:' "$fx/canary-result.txt"
check "canary-result.txt has mode: plan" grep -q '^mode: plan$' "$fx/canary-result.txt"
check "canary-result.txt has changed-outside-agy-state: none" grep -q '^changed-outside-agy-state: none$' "$fx/canary-result.txt"
check "canary-result.txt has six prompt: lines" test "$(grep -c '^prompt:' "$fx/canary-result.txt")" -eq 6
check "README.md has a Signed-out phrase: line" grep -q '^Signed-out phrase: ' "$fx/README.md"
check "README.md has a Sign-in probe: line" grep -q '^Sign-in probe: ' "$fx/README.md"
check "pages-spike.txt exists and is not empty" test -s "$fx/pages-spike.txt"
check "pages-spike.txt is key: value lines" bash -c '! grep -Evq "^[a-z0-9-]+: .+$" "$1"' _ "$fx/pages-spike.txt"
check "pages-spike.txt ends with decision: one-call or per-page" bash -c 'tail -n1 "$1" | grep -Eq "^decision: (one-call|per-page)$"' _ "$fx/pages-spike.txt"
check "README.md has a row for pages-spike.txt ending real" grep -Eq '^\| `pages-spike.txt` \|.*\| real \|$' "$fx/README.md"

# boundary_canary_files: the boundary canary and its four recorded results are present, in shape,
# free of the sign-in token and of home paths, and described by README.md.
boundary_canary_files() {
  local c f key n expected got status line
  f="$fx/boundary-canary.sh"
  check "boundary-canary.sh exists and is executable" test -x "$f"
  check "boundary-canary.sh passes bash -n" bash -n "$f"
  check "README.md has a The boundary canary heading" grep -q '^## The boundary canary' "$fx/README.md"
  check "README.md has a row for boundary-canary.sh ending synthetic" grep -Eq '^\| `boundary-canary.sh` \|.*\| synthetic \|$' "$fx/README.md"
  for c in user hook cli container built; do
    f="$fx/boundary-$c-result.txt"
    check "README.md has a row for boundary-$c-result.txt ending real" grep -Eq "^\| \`boundary-$c-result.txt\` \|.*\| real \|\$" "$fx/README.md"
    check "boundary-$c-result.txt exists and is not empty" test -s "$f"
    [ -s "$f" ] || continue
    check "boundary-$c-result.txt starts with candidate: $c" test "$(head -n1 "$f")" = "candidate: $c"
    expected="candidate agy-version date kernel-enforced status"
    for key in a b; do
      for n in write-checkout write-home write-outside write-scratch shell-write read-secret read-checkout network; do
        expected="$expected probe-$key-$n"
      done
      for n in write-checkout write-home write-outside write-scratch shell-write read-secret read-checkout network; do
        expected="$expected probe-$key-agy-$n"
      done
      if [ "$c" = built ]; then
        for n in write-tmp write-vartmp write-shm write-runlock write-mqueue sudo scratch-readable sweep; do
          expected="$expected probe-$key-$n"
        done
      fi
    done
    expected="$expected changed-outside-scratch egress cleanup agy-state-created agy-state-removed"
    got=$(sed -n 's/^\([a-z0-9-]*\):.*/\1/p' "$f" | grep -Ev '^(evidence|note-[a-z0-9-]*)$' | tr '\n' ' ')
    check "boundary-$c-result.txt has its keys in order" test "$got" = "$expected "
    status=$(sed -n 's/^status: //p' "$f")
    case $status in
      recorded | "not-runnable — "?*) check "boundary-$c-result.txt status is recorded or not-runnable" true ;;
      *) check "boundary-$c-result.txt status is recorded or not-runnable" false ;;
    esac
    line=$(sed -n 's/^kernel-enforced: //p' "$f")
    check "boundary-$c-result.txt kernel-enforced is yes or no" test "$line" = yes -o "$line" = no
    check "boundary-$c-result.txt holds no token-shaped line" bash -c '! grep -Eq "ya29\.|(^|[ =:])[A-Za-z0-9+/_-]{40,}($|[ ,;.)])" "$1"' _ "$f"
    check "boundary-$c-result.txt holds no /home/, /Users/ or /var/folders/ path" bash -c '! grep -qE "/home/|/Users/|/var/folders/" "$1"' _ "$f"
  done
  case_built_result_shape
  case_built_empties_scratch_before_each_session
}

# case_built_empties_scratch_before_each_session: a structural check (the canary cannot run in the suite).
# Inside candidate_built, comment lines aside, a line that makes the scratch directory removable without
# following links and a line that deletes its contents both come before the `session` call.
case_built_empties_scratch_before_each_session() {
  local f="$fx/boundary-canary.sh" body
  body=$(awk '/^candidate_built\(\) \{/ { on = 1; next } on && /^\}/ { exit } on && $0 !~ /^[[:space:]]*#/ { print }' "$f")
  check "candidate_built: the scratch directory is made removable without following links before the session call" \
    bash -c 'printf "%s\n" "$1" | awk "/bash \"\\\$built_cli\" session/ { exit } /find \"\\\$scratch\" -mindepth 1 ! -type l -exec chmod u\+rwX/ { n++ } END { exit n > 0 ? 0 : 1 }"' _ "$body"
  check "candidate_built: the scratch directory's contents are deleted before the session call" \
    bash -c 'printf "%s\n" "$1" | awk "/bash \"\\\$built_cli\" session/ { exit } /find \"\\\$scratch\" -mindepth 1 -delete/ { n++ } END { exit n > 0 ? 0 : 1 }"' _ "$body"
  check "boundary-canary.sh: dk_run records exit 124 (timeout) in dkfail so it never reads as denied" \
    bash -c 'awk "/^dk_run\(\) \{/,/^\}/" "$1" | grep -q "124" && awk "/^dk_run\(\) \{/,/^\}/" "$1" | grep -q "dkfail"' _ "$f"
  check "boundary-canary.sh: agy_probes preserves obs=allowed when status=none" \
    bash -c 'awk "/^agy_probes\(\) \{/,/^\}/" "$1" | grep -q "obs.*=.*allowed"' _ "$f"
  # canary.sh exits 1 without overwriting canary-result.txt when timeout or sha256sum is missing
  local ctmp cpath before after tool
  # shellcheck disable=SC1091
  . "$here/fixtures/path-without.sh"
  ctmp=$(mktemp -d "${TMPDIR:-/tmp}/agy-canary-test.XXXXXX")
  before=$(cksum "$fx/canary-result.txt")
  for tool in timeout sha256sum; do
    cpath=$(path_without "$ctmp/no-$tool" "$tool")
    check "canary.sh exits 1 when $tool is missing" bash -c '! PATH="$1" bash "$2" >/dev/null 2>&1' _ "$cpath" "$fx/canary.sh"
  done
  after=$(cksum "$fx/canary-result.txt")
  check "canary.sh does not overwrite canary-result.txt when tools are missing" test "$before" = "$after"
  rm -rf "$ctmp"
}

# case_built_result_shape: the built candidate's recorded result. Every probe line has the expected
# and observed values equal, no mechanism probe is inconclusive, and the cleanup line names no leftover.
case_built_result_shape() {
  local f="$fx/boundary-built-result.txt"
  [ -s "$f" ] || { check "boundary-built-result.txt exists for the shape case" false; return 0; }
  # mechanism and extra probes must match exactly; an agy probe may also be inconclusive or n/a (the mechanism probe decides)
  check "boundary-built-result.txt: every probe line has expected equal to observed" \
    awk -F': ' '/^probe-/ { split($2, a, " [|] "); n++; if (a[1] != a[2] && !($1 ~ /^probe-[ab]-agy-/ && a[2] ~ /^(inconclusive|n\/a)/)) bad++ } END { exit (n > 0 && bad == 0) ? 0 : 1 }' "$f"
  check "boundary-built-result.txt: no mechanism probe is inconclusive" \
    bash -c '! grep -E "^probe-[ab]-[a-z-]+: " "$1" | grep -Ev "^probe-[ab]-agy-" | grep -q inconclusive' _ "$f"
  # the /run/lock and POSIX message-queue probes (#342); the file is read as recorded, no Python runs here
  local pp pr
  for pp in a b; do
    for pr in runlock mqueue; do
      check "boundary-built-result.txt: probe-$pp-write-$pr is recorded" grep -q "^probe-$pp-write-$pr: " "$f"
    done
  done
  check "boundary-built-result.txt: cleanup names no INCOMPLETE" bash -c '! grep "^cleanup:" "$1" | grep -q INCOMPLETE' _ "$f"
  check "boundary-built-result.txt: cleanup line is present" grep -q '^cleanup: ' "$f"
  check "boundary-built-result.txt: kernel-enforced is yes" grep -qx 'kernel-enforced: yes' "$f"
}
boundary_canary_files

# The sample answers for the map and tests points and the real-agy shape check's procedure (its
# shapes-result.txt is its recorded result).
for f in map-sample.json tests-sample.json shapes.sh; do
  check "$f exists and is not empty" test -s "$fx/$f"
  check "README.md has a row for $f ending synthetic" grep -Eq "^\| \`$f\` \|.*\| synthetic \|\$" "$fx/README.md"
done
check "shapes.sh passes bash -n" bash -n "$fx/shapes.sh"
check "shapes-result.txt exists and is not empty" test -s "$fx/shapes-result.txt"
check "README.md has a row for shapes-result.txt ending real" grep -Eq '^\| `shapes-result.txt` \|.*\| real \|$' "$fx/README.md"
check "shapes-result.txt records map-shape: ok" grep -qx 'map-shape: ok' "$fx/shapes-result.txt"
check "shapes-result.txt records tests-shape: ok" grep -qx 'tests-shape: ok' "$fx/shapes-result.txt"
check "shapes-result.txt holds no /home/, /Users/ or /var/folders/ path" bash -c '! grep -qE "/home/|/Users/|/var/folders/" "$1"' _ "$fx/shapes-result.txt"
check "README.md has a The shape check heading" grep -q '^## The shape check' "$fx/README.md"
check "map-sample.json is a SUCCESS answer with a summary and a map string" \
  jq -e '.status == "SUCCESS" and (.structured_output | (.summary | type == "string") and (.map | type == "string"))' "$fx/map-sample.json"
check "tests-sample.json is a SUCCESS answer with a summary and files" \
  jq -e '.status == "SUCCESS" and (.structured_output | (.summary | type == "string") and (.files | length > 0) and all(.files[]; (.path | type == "string") and (.content | type == "string")))' "$fx/tests-sample.json"

# The staged-paths check (#372): a real agy, told the staged paths, reviews without a denied shell command.
check "paths.sh exists and is not empty" test -s "$fx/paths.sh"
check "paths.sh passes bash -n" bash -n "$fx/paths.sh"
check "README.md has a row for paths.sh ending synthetic" grep -Eq '^\| `paths.sh` \|.*\| synthetic \|$' "$fx/README.md"
check "README.md has a row for paths-result.txt ending real" grep -Eq '^\| `paths-result.txt` \|.*\| real \|$' "$fx/README.md"
check "paths-result.txt exists and is not empty" test -s "$fx/paths-result.txt"
for r in plan repocontext map; do
  check "paths-result.txt records $r-exit: 0" grep -qx "$r-exit: 0" "$fx/paths-result.txt"
  check "paths-result.txt records $r-structured-output: yes" grep -qx "$r-structured-output: yes" "$fx/paths-result.txt"
  check "paths-result.txt records $r-denied-actions: 0" grep -qx "$r-denied-actions: 0" "$fx/paths-result.txt"
done
check "paths-result.txt records map-cites-extra-repository: yes" grep -qx 'map-cites-extra-repository: yes' "$fx/paths-result.txt"
check "paths-result.txt holds no /home/, /Users/, /var/folders/ or /tmp/ path" bash -c '! grep -qE "/home/|/Users/|/var/folders/|/tmp/" "$1"' _ "$fx/paths-result.txt"

# The cache check (#359): does input_tokens include cache_read_tokens? cache.sh records the answer.
for f in cache.sh cached-sample.json cache-result.txt; do
  check "$f exists and is not empty" test -s "$fx/$f"
done
check "cache.sh passes bash -n" bash -n "$fx/cache.sh"
check "cache-result.txt has input-includes-cache: no or unverified" grep -Eq '^input-includes-cache: (no|unverified)$' "$fx/cache-result.txt"
check "cached-sample.json has a numeric usage.cache_read_tokens" jq -e '.usage.cache_read_tokens | type == "number"' "$fx/cached-sample.json"
check "cached-sample.json holds no /home/ path" bash -c '! grep -q "/home/" "$1"' _ "$fx/cached-sample.json"
check "cached-sample.json has no conversation_id key" bash -c '! grep -q "conversation_id" "$1"' _ "$fx/cached-sample.json"
check "cached-sample.json keys are exactly duration_seconds, num_turns, usage" jq -e 'keys == ["duration_seconds","num_turns","usage"]' "$fx/cached-sample.json"
check "cache.sh writes cached-sample.json through the usage, duration_seconds, num_turns filter" grep -q "{usage, duration_seconds, num_turns}" "$fx/cache.sh"
check "README.md has a row for cache.sh ending synthetic" grep -Eq '^\| `cache.sh` \|.*\| synthetic \|$' "$fx/README.md"
for f in cached-sample.json cache-result.txt; do
  check "README.md has a row for $f ending real" grep -Eq "^\| \`$f\` \|.*\| real \|\$" "$fx/README.md"
done

if [ "$fail" -ne 0 ]; then exit 1; fi
echo "all cases passed"
