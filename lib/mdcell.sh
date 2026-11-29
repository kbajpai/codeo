#!/usr/bin/env bash
# Shared by scripts/meta.sh and scripts/doctor.sh so the two tables escape a cell the same way.
#
#   codeo_md_cell <text>   prints <text> on one line, safe inside a Markdown table cell: "\" becomes "\\", "|" becomes "\|",
#                          and each CR or LF becomes one space. It escapes only what breaks a cell, nothing else.
codeo_md_cell() {
    local v=$1
    v=${v//\\/\\\\}
    v=${v//|/\\|}
    v=${v//$'\r'/ }
    v=${v//$'\n'/ }
    printf '%s\n' "$v"
}
