# Read by the pipefail-safe guard in tests/readme.test.sh; never run. Correct forms the guard must leave alone.
a || grep -q x f
echo 'a | grep -q b'
echo "a | grep -q b"
# a | grep -q b
x=1 # a | grep -q b
grep -q x <(produce)
grep -q x <<<"$v"
produce | grep -c x
produce | awk 'END { exit !f }'
produce | sed 's/q/x/'
awk '{ exit }' file
produce | awk '{ print }'
produce | sed 'a q'
produce | sed '1i q'
produce | sed -n '/s/p;s/a/q/'
produce | awk 'END { print "}"; exit }'
echo "$(produce | awk '{ print }')"
echo "$(produce | grep -c x) | grep -q y"
echo "$((1 | 2))"
echo "$(echo "$(produce | sed -n 1p)")"
