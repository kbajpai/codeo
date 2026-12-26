#!/usr/bin/env bash
# Shared credential and text redaction helpers. Source it; it defines functions only and does
# nothing at source time.
#
# redact_credentials is kept byte-identical with scripts/review.sh, .devcontainer/codeo-track.sh,
# and templates/containers/.devcontainer/codeo-track.sh (enforced by tests/review-redact.test.sh).

# redact_credentials: standard input to standard output, replacing multi-line/single-line PEM private
# keys, GitHub tokens, AWS keys (AKIA/ASIA), Stripe keys (sk_live_/rk_live_), Anthropic/OpenAI keys
# (sk-ant-/sk-), Slack tokens (xox[baprs]-), npm tokens (npm_), PyPI tokens (pypi-), JWTs, `Bearer`
# tokens, `Authorization:` headers (preserving prose sentences), 20+ char `token` values,
# `Cookie:`/`Set-Cookie:` lines, credential assignments (api_key, password, passwd, secret,
# secret_key, secret_access_key, access_token, refresh_token, id_token, private_key, passphrase,
# credential/credentials), URL query/fragment secrets, URL userinfo, and 40+ hex strings with
# `<redacted>`. Portable across GNU and BSD awk/sed.
redact_credentials() {
    awk '
        BEGIN { in_pem = 0 }
        {
            line = $0
            if (in_pem) {
                if (match(line, /-----END ([A-Za-z0-9 ]+ )?PRIVATE KEY-----/)) {
                    line = substr(line, RSTART + RLENGTH)
                    in_pem = 0
                    if (line == "" || line == "\r") next
                } else {
                    next
                }
            }
            while (match(line, /-----BEGIN ([A-Za-z0-9 ]+ )?PRIVATE KEY-----/)) {
                pre = substr(line, 1, RSTART - 1)
                rest = substr(line, RSTART + RLENGTH)
                if (match(rest, /-----END ([A-Za-z0-9 ]+ )?PRIVATE KEY-----/)) {
                    line = pre "<redacted>" substr(rest, RSTART + RLENGTH)
                } else {
                    print pre "<redacted>"
                    in_pem = 1
                    next
                }
            }
            print line
        }
    ' | sed -E '
        s/(ghp_|gho_|ghu_|ghs_|ghr_|github_pat_)[A-Za-z0-9_]*/<redacted>/g
        s/(^|[^A-Za-z0-9])(AKIA|ASIA)[0-9A-Z]{16}([^A-Za-z0-9]|$)/\1<redacted>\3/g
        s/(^|[^A-Za-z0-9])(AKIA|ASIA)[0-9A-Z]{16}([^A-Za-z0-9]|$)/\1<redacted>\3/g
        s/(sk_live_|rk_live_)[A-Za-z0-9_]{8,}/<redacted>/g
        s/sk-ant-[A-Za-z0-9_-]{8,}/<redacted>/g
        s/(^|[^A-Za-z0-9_-])sk-(proj-)?[A-Za-z0-9_-]{20,}/\1<redacted>/g
        s/xox[baprs]-[0-9A-Za-z-]{10,}/<redacted>/g
        s/npm_[A-Za-z0-9]{10,}/<redacted>/g
        s/pypi-[A-Za-z0-9_-]{10,}/<redacted>/g
        s/(^|[^A-Za-z0-9_-])eyJ[A-Za-z0-9_-]{6,}\.eyJ[A-Za-z0-9_-]{6,}\.[A-Za-z0-9_=-]{6,}/\1<redacted>/g
        s/([Bb][Ee][Aa][Rr][Ee][Rr]) +[^ ]+/\1 <redacted>/g
        /[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn].*[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn]/b header
        /[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn] ?: ?(bearer|basic|token) /b header
        /[Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn] ?: ?([a-z]+ +){2,}[a-z]+( \(HTTP [0-9]{3}\))?$/b rest
        :header
        s/([Aa][Uu][Tt][Hh][Oo][Rr][Ii][Zz][Aa][Tt][Ii][Oo][Nn]["'"'"']? *: *["'"'"']?)(([Bb][Ee][Aa][Rr][Ee][Rr]|[Bb][Aa][Ss][Ii][Cc]|[Tt][Oo][Kk][Ee][Nn]) +)?[^ ].*/\1\2<redacted>/
        :rest
        s#([Tt][Oo][Kk][Ee][Nn])([ =:"'"'"']+)[A-Za-z0-9_+-][A-Za-z0-9_.~+/=-]{19,}#\1\2<redacted>#g
        s#(^|[^A-Za-z0-9])([Cc][Oo][Oo][Kk][Ii][Ee]\\?["'"'"']? *: *\\?["'"'"']?)[^ ].*#\1\2<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?\\"(\\\\\\"|\\\\\\\\|\\\\[^\\]|\\[^"\\]|[^\\])+\\"#\1\\"<redacted>\\"#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?\\"(\\\\\\"|\\\\\\\\|\\\\[^\\]|\\[^"\\]|[^\\])+$#\1\\"<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?"([^"\\]|\\.)+"#\1"<redacted>"#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?"([^"\\]|\\.)+$#\1"<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?(\\?'"'"')[^'"'"']+'"'"'#\1\5<redacted>'"'"'#g
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)([A-Za-z]{1,2}|\$)?(\\?'"'"')[^'"'"']+$#\1\5<redacted>#
        s#(([Aa][Pp][Ii][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Kk][Ee][Yy]|[Ss][Ee][Cc][Rr][Ee][Tt][_-][Aa][Cc][Cc][Ee][Ss][Ss][_-][Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][_-][Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-][Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-][Tt][Oo][Kk][Ee][Nn]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][_-]?[Kk][Ee][Yy]|[Pp][Aa][Ss][Ss][_-]?[Pp][Hh][Rr][Aa][Ss][Ee]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?)\\?["'"'"']?[[:space:]]*([=:][[:space:]]*)+>?[[:space:]]*)(\\[^"'"'"']|>[^[:space:]"'"'"'&]|[^[:space:]"'"'"'&=:>\\])[^[:space:]"'"'"'&]*#\1<redacted>#g
        s#(([?&#]|\\[Uu]0026|&[Aa][Mm][Pp];|%26)([Cc][Oo][Dd][Ee]|[Aa][Cc][Cc][Ee][Ss][Ss][_-]?[Tt][Oo][Kk][Ee][Nn]|[Rr][Ee][Ff][Rr][Ee][Ss][Hh][_-]?[Tt][Oo][Kk][Ee][Nn]|[Ii][Dd][_-]?[Tt][Oo][Kk][Ee][Nn]|[Kk][Ee][Yy])=)[^& #"'"'"'<>\\]+#\1<redacted>#g
        s#://[^/ ]*(:[^ ]*)?@#://<redacted>@#g
        s/[0-9A-Fa-f]{40,}/<redacted>/g'
}

# redact_text: standard input to standard output, in this order: the query of an accounts.google.com/o/oauth2 sign-in URL
# (first, so the generic rules never write `<redacted>` into the query it matches), then redact_credentials, then the
# Google forms (an OAuth access token `ya29.`, a refresh token `1//`, an API key `AIza`), then the home directory
# written as `~` (skipped when HOME is empty or `/`).
redact_text() {
    local home=${HOME:-} esc
    sed -E 's#(accounts\.google\.com/o/oauth2/[A-Za-z0-9_/.-]*\?)[^ "<>]*#\1<redacted>#g' | redact_credentials | sed -E '
        s/ya29\.[A-Za-z0-9_.-]+/<redacted>/g
        s#(^|[^A-Za-z0-9])1//[A-Za-z0-9_-]{20,}#\1<redacted>#g
        s/AIza[A-Za-z0-9_-]{20,}/<redacted>/g' |
        if [[ -n $home && $home != / ]]; then
            home=${home%/}
            esc=$(printf '%s' "$home" | sed 's/[][\.*^$+?(){}|#\\]/\\&/g')
            sed -E "s#${esc}([^A-Za-z0-9_.-]|\$)#~\\1#g"
        else
            cat
        fi
}
