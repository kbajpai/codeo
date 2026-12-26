#!/usr/bin/env bash
# Exercises redact_credentials and redact_text from scripts/review.sh under the host's own sed
# (BSD sed on macOS via tests/mac-check.sh, GNU sed on Linux) and verifies byte-for-byte parity
# with .devcontainer/codeo-track.sh.
#
#   bash tests/review-redact.test.sh
set -euo pipefail
# shellcheck source=git-env.sh
source "$(dirname "${BASH_SOURCE[0]}")/git-env.sh"

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
failures=0
case_desc=""

assert_eq() {
    local label=$1 want=$2 got=$3
    if [[ "$got" != "$want" ]]; then
        echo "FAIL: $case_desc — $label: want [$want] got [$got]"
        failures=$((failures + 1))
    fi
}

assert_absent() {
    local label=$1 needle=$2 text=$3
    if [[ "$text" == *"$needle"* ]]; then
        echo "FAIL: $case_desc — $label: secret [$needle] leaked in [$text]"
        failures=$((failures + 1))
    fi
}

# Extract redact_credentials and redact_text from scripts/review.sh so we test the exact
# functions without needing Linux-only tools (realpath, timeout, setsid).
fn_body() {
    sed -n "/^$2() {\$/,/^}\$/p" "$1"
}

eval "$(fn_body "$repo/scripts/review.sh" redact_credentials)"
eval "$(fn_body "$repo/scripts/review.sh" redact_text)"

home_escape_handles_slashes_spaces_and_regex_metachars() {
    local fake_home="/Users/a.b+c[1] (test)/my dir" out
    out=$(HOME=$fake_home redact_text <<< "err in $fake_home/sub/file.txt and $fake_home and ${fake_home}extra")
    assert_eq replaced "err in ~/sub/file.txt and ~ and ${fake_home}extra" "$out"
    out=$(HOME="/home/dev/" redact_text <<< "at /home/dev/repo/x.sh")
    assert_eq trailing-slash "at ~/repo/x.sh" "$out"
}

redacts_prefixed_quoted_values_f19() {
    local out
    out=$(redact_credentials <<< "{'password': b'LEAK1'} password=u\"LEAK2\" password=\$'LEAK3' secret=rb'LEAK4' \"password\":u\"LEAK5\"")
    assert_absent leak1 "LEAK1" "$out"
    assert_absent leak2 "LEAK2" "$out"
    assert_absent leak3 "LEAK3" "$out"
    assert_absent leak4 "LEAK4" "$out"
    assert_absent leak5 "LEAK5" "$out"
    assert_eq shape "{'password': '<redacted>'} password=\"<redacted>\" password='<redacted>' secret='<redacted>' \"password\":\"<redacted>\"" "$out"
}

redacts_escaped_url_param_delimiters_f20() {
    local out
    out=$(redact_credentials <<< 'https://x.test/cb?state=1\u0026code=LEAK4\u0026next=2 https://x.test/cb?state=1&amp;code=LEAK5&amp;next=2 https://x.test/cb?state=1%26code=LEAK6')
    assert_absent leak4 "LEAK4" "$out"
    assert_absent leak5 "LEAK5" "$out"
    assert_absent leak6 "LEAK6" "$out"
    assert_eq kept-json-next 'https://x.test/cb?state=1\u0026code=<redacted>\u0026next=2 https://x.test/cb?state=1&amp;code=<redacted>&amp;next=2 https://x.test/cb?state=1%26code=<redacted>' "$out"
}

redacts_short_json_access_refresh_id_tokens_f15() {
    local out
    out=$(redact_credentials <<< '{"access_token":"SECRETVAL12345678","refresh_token":"SHORTREF","id_token":"SHORTID"}')
    assert_absent access "SECRETVAL12345678" "$out"
    assert_absent refresh "SHORTREF" "$out"
    assert_absent id "SHORTID" "$out"
    assert_eq shape '{"access_token":"<redacted>","refresh_token":"<redacted>","id_token":"<redacted>"}' "$out"
}

unquoted_value_ends_at_tab_f21() {
    local out
    out=$(redact_credentials <<< $'password=LEAK6\tnext word')
    assert_absent leak6 "LEAK6" "$out"
    assert_eq preserved $'password=<redacted>\tnext word' "$out"
}

redacts_core_forms_and_one_level_json_escaping() {
    local out
    out=$(redact_text <<< 'ghp_1234567890abcdef Bearer tok123 Cookie: sid=abc ya29.secret_tok AIzaSyD12345678901234567890 {\"password\":\"ESCAPED1\"} https://accounts.google.com/o/oauth2/v2/auth?code_challenge=XYZ&state=1')
    assert_absent gh "ghp_1234567890abcdef" "$out"
    assert_absent bearer "tok123" "$out"
    assert_absent cookie "sid=abc" "$out"
    assert_absent ya29 "ya29.secret_tok" "$out"
    assert_absent aiza "AIzaSyD12345678901234567890" "$out"
    assert_absent escaped "ESCAPED1" "$out"
    assert_absent challenge "code_challenge=XYZ" "$out"
}

parity_with_codeo_track() {
    local mine
    mine=$(fn_body "$repo/scripts/review.sh" redact_credentials)
    assert_eq devcontainer "$(fn_body "$repo/.devcontainer/codeo-track.sh" redact_credentials)" "$mine"
    assert_eq template "$(fn_body "$repo/templates/containers/.devcontainer/codeo-track.sh" redact_credentials)" "$mine"
}

for c in home_escape_handles_slashes_spaces_and_regex_metachars \
    redacts_prefixed_quoted_values_f19 \
    redacts_escaped_url_param_delimiters_f20 \
    redacts_short_json_access_refresh_id_tokens_f15 \
    unquoted_value_ends_at_tab_f21 \
    redacts_core_forms_and_one_level_json_escaping \
    parity_with_codeo_track; do
    case_desc=$c
    "$c"
done

if [[ $failures -gt 0 ]]; then
    echo "$failures case(s) failed"
    exit 1
fi
echo "all cases passed"
