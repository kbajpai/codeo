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

Flag names, as `help.txt` shows them:

- model: `--model`
- effort: `--effort` (`low|medium|high|xhigh|max`)
- print timeout: `--print-timeout`
- JSON schema: `--json-schema` (a string or a path)
- sandbox: `--sandbox`
- output: `--output-format json`; the prompt is `--print=<prompt>` (also `-p`, `--prompt`)

Signed-out phrase: `Authentication required`
Sign-in probe: `agy usage` exits 0 when signed in and 1 when not (`Please sign in to view account usage`); it makes no model call.
Credentials: the file `~/.gemini/antigravity-cli/antigravity-oauth-token`, with the rest of agy's state under `~/.gemini/`; in the dev container `~/.gemini` is not on a volume (only `~/.config/gh` and `~/.config/git` are), so a rebuild signs agy out; elsewhere it survives where the home directory does.

Other behaviour recorded here:

- A signed-out print run prints the Google sign-in URL and waits (agy's own limit is 60 s), so a caller must run it under `timeout`; killed, it prints `{"status":"ERROR","error":"authentication failed or timed out",...}` on stdout.
- A bad model exits 1 with `status` `ERROR` and an `error` that lists the available models.
- A success has `status` `SUCCESS`, the schema-checked answer in `structured_output` and the same text, as a string, in `response`.
- `agy models` lists the model names `--model` takes, for example `gemini-4-neon-high`.
