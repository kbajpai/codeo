Project overlay text adds to or narrows a step; it never overrides a rule marked with a "rule" comment in this file.

## role-guard

Run `bash .devcontainer/scripts/role.sh --check docs` from the project root. Exit 0: go on. Exit 1: print its one line to the engineer and stop; that is the whole answer and nothing in this session lifts it. Exit 2: report its `role:` line and go on. Any other exit (the script is missing, or failed): report what it printed and go on.

Then, when the check exited 0, run `bash .devcontainer/scripts/home-sync.sh` from the project root and relay the one line it prints (it prints nothing when the checkout is current). It never stops the skill: go on whatever it printed or exited, and when the file is missing say so in one line and go on.

## pages

Home: what codeo is, who it is for and where to start
Getting-started: how to install it, set up a project and run a first workflow
Skills: what each /codeo: skill does, in plain language, and when to use it
Codeo-command: the codeo host command (subcommands, CODEO_* environment variables, $CODEO_HOME vs home checkout, and how codeo splits work with /codeo:* skills)
Troubleshooting: the common problems and their fixes
Configuration: the settings a user may change
_Sidebar: the navigation links to every page

## man

codeo's man page is edited at `templates/containers/.devcontainer/codeo.1`: bump its `codeo-template` number, then run, in this order, `bash tools/man-embed.sh`, `bash scripts/containers.sh --stamp` and `bash scripts/containers.sh --force`. `.devcontainer/codeo.1` is a copy and is never edited by hand.
