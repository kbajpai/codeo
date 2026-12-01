# Template stamps: the revision a managed container file carries, and how a project's copy compares with the plugin's.
# Does nothing when sourced.

# codeo_template_stamp <file>: the revision N from a `# codeo-template: N` or `.\" codeo-template: N` line in the first
# three lines; nothing and exit 1 when there is none or it is not a whole number of at most nine digits.
codeo_template_stamp() {
    local n
    n=$(head -n 3 "$1" 2>/dev/null | tr -d '\r' | sed -n 's/^\(# \|\.\\" \)codeo-template: \([0-9]\{1,9\}\)$/\2/p' | head -n 1)
    [[ -n $n ]] || return 1
    printf '%s\n' "$n"
}

# codeo_template_body <file>: the file without its stamp line.
codeo_template_body() {
    awk 'NR <= 3 && /^(# |\.\\" )codeo-template: [0-9][0-9]?[0-9]?[0-9]?[0-9]?[0-9]?[0-9]?[0-9]?[0-9]?\r?$/ && !skipped { skipped = 1; next } { print }' "$1"
}

# codeo_template_body_hash <file>: the sha256 of codeo_template_body.
codeo_template_body_hash() {
    local h
    if command -v sha256sum >/dev/null 2>&1; then h=$(codeo_template_body "$1" | sha256sum); else h=$(codeo_template_body "$1" | shasum -a 256); fi
    printf '%s\n' "${h%% *}"
}

# codeo_template_class <rendered-template> <project-file>: ok | older | newer | edited | missing.
codeo_template_class() {
    local t d
    [[ -f $2 ]] || { echo missing; return 0; }
    if cmp -s "$1" "$2"; then echo ok; return 0; fi
    t=$(codeo_template_stamp "$1") || { echo edited; return 0; }
    d=$(codeo_template_stamp "$2") || { echo older; return 0; }
    if ((10#$d < 10#$t)); then echo older; elif ((10#$d > 10#$t)); then echo newer; else echo edited; fi
}
