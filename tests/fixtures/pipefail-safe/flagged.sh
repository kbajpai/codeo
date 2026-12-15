# Read by the pipefail-safe guard in tests/readme.test.sh; never run. Thirteen statements, each ending a pipeline in an early-exit consumer.
produce | grep -q x
produce |
    grep -q x
produce | grep -F -q x
produce | grep --quiet x
produce | head -1
produce | grep -m1 x
produce | awk '{ exit }'
produce | sed -n 3q
value=$(produce | sed -n 3q)
produce | sed -n '/x/{p;q}'
produce | sed '/s/q; /x/p'
produce | awk -v APPEND=1 'APPEND { print; exit }'
produce | awk '$0 == "END {" { print; exit }'
