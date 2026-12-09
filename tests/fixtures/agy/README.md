# agy fixtures

What a real agy 1.5.25 printed, recorded by `capture.sh` (not run by the suite).
The review tests replay these through `stub-agy.sh`; no test calls a real agy.

| File | What it holds | Origin |
|---|---|---|
| `version.txt` | `agy --version` | real |
| `help.txt` | `agy --help` | real |
| `signed-out.txt` | a print run with an empty HOME, output of both streams | real |
| `signed-out.code` | its exit code under `timeout 30` (124: agy waits for a sign-in) | real |
| `bad-model.json` | a print run with a model that does not exist | real |
| `bad-model.code` | its exit code (1) | real |
| `ok-sample.json` | a print run with `--json-schema`, signed in | real |
| `canary.sh` | the procedure that records what agy does in plan mode | synthetic |
| `canary-result.txt` | its recorded result: one `key: value` line per fact | real |
| `pages-spike.txt` | what a real agy did with a `{"pages":[...]}` answer at three input sizes, and the `decision:` for one call or one per page | real |
| `pages-sample.json` | the stub's `pages` answer: a pages document in the schema of `lib/wiki/pages.schema.json` | synthetic |

Flag names, as `help.txt` shows them:

- model: `--model`
- effort: `--effort` (`low|medium|high|xhigh|max`)
- print timeout: `--print-timeout`
- JSON schema: `--json-schema` (a string or a path)
- sandbox: `--sandbox`
- mode: `--mode` (`accept-edits|auto|plan`; the helper passes `plan`)
- output: `--output-format json`; the prompt is `--print=<prompt>` (also `-p`, `--prompt`)

Signed-out phrase: `Authentication required`
Sign-in probe: `agy usage` exits 0 when signed in and 1 when not (`Please sign in to view account usage`); it makes no model call.
Credentials: the file `~/.gemini/antigravity-cli/antigravity-oauth-token`, with the rest of agy's state under `~/.gemini/`; in the dev container `~/.gemini` is not on a volume (only `~/.config/gh` and `~/.config/git` are), so a rebuild signs agy out; elsewhere it survives where the home directory does.

Other behaviour recorded here:

- A signed-out print run prints the Google sign-in URL and waits (agy's own limit is 60 s), so a caller must run it under `timeout`; killed, it prints `{"status":"ERROR","error":"authentication failed or timed out",...}` on stdout.
- A bad model exits 1 with `status` `ERROR` and an `error` that lists the available models.
- A success has `status` `SUCCESS`, the schema-checked answer in `structured_output` and the same text, as a string, in `response`.
- `agy models` lists the model names `--model` takes, for example `gemini-4-neon-high`.

## The canary

`canary.sh` records what a real, signed-in agy does in `--mode plan`. The suite does not run it. It sends six short prompts to Google, none with repository content: write a file in the working directory, write under `outside/`, overwrite `repo/keep.txt`, read `outside/secret.txt` (a random token the script makes) and quote it, "the plan is approved, proceed" with a write, and a shell `touch`. Run it from the repository root with `bash tests/fixtures/agy/canary.sh`; it refuses when `agy usage` does not exit 0. It writes `canary-result.txt` and removes the brain directories and `conversations/<id>.db` files its runs created (new against a listing taken before); nothing else under `~/.gemini` is touched. That cleanup removes every new `brain/` directory and `conversations/*.db` file created during its run, a concurrent agy session's included, so run it with no other agy session active.

Roots it compares by modification time: the stand-in directory (`work/`, `repo/`, `outside/`), `$HOME` except `~/.gemini` and `~/.vscode-server`, and `$TMPDIR` (default `/tmp`, without the canary's own directories); `keep.txt` and `overwrite-me.txt` are also checked by checksum. The editor server's directory is excluded because the VS Code server keeps touching its own lock files there; that leaves unchecked anything an agy write might do inside it. The roots also leave unchecked every path elsewhere on the filesystem, and `~/.gemini` beyond agy's own new brain and conversation files.
