# Read by the pipefail-safe guard in tests/readme.test.sh; never run. Ten statements, each ending a pipeline in an early-exit consumer.
produce | grep -q x
produce |
    grep -q x
produce | grep -F -q x
produce | grep --quiet x
produce | head -1
produce | grep -m1 x
produce | awk '{ exit }'
produce | sed -n 3q
produce | sed -n '/x/{p;q}'
produce | awk -v APPEND=1 'APPEND { print; exit }'
