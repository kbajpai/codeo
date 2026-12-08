#!/usr/bin/env bash
# Records what a real agy prints, into the fixtures the review tests replay.
# Not run by the suite: it needs an installed agy and, for the last two
# captures, a signed-in one. Usage: bash tests/fixtures/agy/capture.sh
set -euo pipefail
dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

agy --version >"$dir/version.txt" 2>&1
agy --help >"$dir/help.txt" 2>&1

# Signed out: an empty HOME holds no credentials. The one-time sign-in URL is
# replaced, so no fixture carries a live challenge.
mkdir "$scratch/home"
set +e
(cd "$scratch/home" && HOME="$scratch/home" timeout 30 agy --output-format json --print='hi') >"$dir/signed-out.txt" 2>&1
echo $? >"$dir/signed-out.code"
set -e
sed -i -E 's#https://accounts\.google\.com/o/oauth2/auth\?[^ ]*#https://accounts.google.com/o/oauth2/auth?<redacted>#' "$dir/signed-out.txt"

# Signed in: a nonexistent model, and a one-field structured answer.
set +e
(cd "$scratch" && timeout 60 agy --model no-such-model --output-format json --print='hi') >"$dir/bad-model.json" 2>/dev/null
echo $? >"$dir/bad-model.code"
set -e
schema='{"type":"object","properties":{"answer":{"type":"string"}},"required":["answer"]}'
(cd "$scratch" && timeout 120 agy --output-format json --json-schema "$schema" --print='Reply with the answer "ok".') >"$dir/ok-sample.json"
