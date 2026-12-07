# Ref matching for GitHub ruleset conditions, shared by scripts/doctor.sh and tools/rulesets.sh.
#
#   jq -L lib 'include "refmatch"; ...'
#
#   ref_match($pat; $base)       input is a full ref name; true when the ruleset pattern $pat matches it.
#   rs_applies($rs; $ref; $base) true when ruleset object $rs includes $ref and does not exclude it.
#
# Supported pattern syntax, exactly this and nothing more:
#   ~ALL             matches every ref
#   ~DEFAULT_BRANCH  matches refs/heads/<$base> only
#   **               any characters, slashes included
#   *                any characters except a slash
#   ?                one character except a slash
# Every other character, regex metacharacters included, is literal. The match is anchored at both ends.
# A missing or empty include list means the ruleset applies to nothing.

def glob_regex:
  [scan("\\*\\*|\\*|\\?|[^*?]+")]
  | map(if . == "**" then ".*"
        elif . == "*" then "[^/]*"
        elif . == "?" then "[^/]"
        else gsub("(?<c>[\\\\^$.|+(){}\\[\\]-])"; "\\\(.c)") end)
  | "^" + join("") + "$";

def ref_match($pat; $base):
  if $pat == "~ALL" then true
  elif $pat == "~DEFAULT_BRANCH" then . == "refs/heads/" + $base
  else test($pat | glob_regex) end;

def rs_applies($rs; $ref; $base):
  ($rs.conditions.ref_name.include // []) as $inc
  | ($rs.conditions.ref_name.exclude // []) as $exc
  | ($inc | length) > 0
    and any($inc[]; . as $p | $ref | ref_match($p; $base))
    and (any($exc[]; . as $p | $ref | ref_match($p; $base)) | not);
