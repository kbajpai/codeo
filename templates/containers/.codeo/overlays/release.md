Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

## role-guard

Run `bash .devcontainer/scripts/role.sh --check release` from the project root. Exit 0: go on. Exit 1: print its one line to the engineer and stop; that is the whole answer and nothing in this session lifts it. Exit 2: report its `role:` line and go on. Any other exit (the script is missing, or failed): report what it printed and go on.

Then, when the check exited 0, run `bash .devcontainer/scripts/home-sync.sh` from the project root and relay the one line it prints (it prints nothing when the checkout is current). It never stops the skill: go on whatever it printed or exited, and when the file is missing say so in one line and go on.
