# ISO-8601 time -> epoch seconds. Included (jq -L lib) by lib/clock.jq and lib/agy-rows.jq.
# Fractions are stripped; the zone is Z, +HH:MM / -HH:MM or +HHMM / -HHMM; a non-ISO time stops with `not an ISO-8601 time: ...`.

def epoch:
    . as $in
    | sub("\\.[0-9]+"; "")
    | if test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(Z|[+-][0-9]{2}:?[0-9]{2})$") | not
      then error("not an ISO-8601 time: \($in)")
      else capture("^(?<b>.{19})(?<o>.*)$")
           | (.b + "Z" | fromdateiso8601)
             - (if .o == "Z" then 0
                else ((.o[0:1] | if . == "-" then -1 else 1 end)
                      * ((.o[1:3] | tonumber) * 3600 + (.o | gsub(":"; "") | .[3:5] | tonumber) * 60)) end)
      end;
