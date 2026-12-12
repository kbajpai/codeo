#!/usr/bin/env bash
# Portable replacement for GNU `date -u -d`: turns ISO times, calendar dates and epoch seconds into each other
# with jq (fromdateiso8601 / todateiso8601), the same approach as lib/clock.jq. BSD date on macOS has no -d.
# Needs jq. A sourced library: it sets no shell options. On bad input every function prints nothing and
# returns non-zero; jq's own error text is discarded.
#
#   time_epoch_of_iso <YYYY-MM-DDTHH:MM:SSZ>   prints epoch seconds
#   time_epoch_of_date <YYYY-MM-DD>            prints epoch seconds of 00:00:00Z; refuses 2026-02-30
#   time_iso_of_epoch <seconds>                prints YYYY-MM-DDTHH:MM:SSZ
#   time_valid_date <YYYY-MM-DD>               returns 0 when it is a real calendar date, prints nothing

# time_epoch_of_iso <iso>: epoch seconds of a UTC ISO time. jq normalises out-of-range fields (2026-02-30,
# a leap second), so the epoch is printed back and must equal the input.
time_epoch_of_iso() {
    [[ "${1-}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]] || return 1
    local out back
    out=$(jq -nr --arg t "$1" '$t | fromdateiso8601' 2>/dev/null) || return 1
    [[ "$out" =~ ^-?[0-9]+$ ]] || return 1
    back=$(time_iso_of_epoch "$out") || return 1
    [[ "$back" == "$1" ]] || return 1
    printf '%s\n' "$out"
}

# time_iso_of_epoch <seconds>: the UTC ISO time of an epoch.
time_iso_of_epoch() {
    [[ "${1-}" =~ ^-?[0-9]+$ ]] || return 1
    local out
    out=$(jq -nr --argjson n "$1" '$n | todateiso8601' 2>/dev/null) || return 1
    [[ -n "$out" ]] || return 1
    printf '%s\n' "$out"
}

# time_epoch_of_date <date>: epoch seconds of a calendar date at 00:00:00Z. jq rolls 2026-02-30 over to
# 2 March, so the epoch is printed back and must equal the input.
time_epoch_of_date() {
    [[ "${1-}" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || return 1
    local epoch back
    epoch=$(time_epoch_of_iso "${1}T00:00:00Z") || return 1
    back=$(time_iso_of_epoch "$epoch") || return 1
    [[ "$back" == "${1}T00:00:00Z" ]] || return 1
    printf '%s\n' "$epoch"
}

# time_valid_date <date>: succeeds when the date is a real calendar date.
time_valid_date() {
    time_epoch_of_date "${1-}" >/dev/null
}
