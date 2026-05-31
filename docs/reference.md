# CLI Reference

Two entry points are provided - one for each platform. They are functionally
equivalent and expose the same options.

| Platform | Script | Option syntax |
|---|---|---|
| Linux | `copilot-local.sh` | `--backend`, `--model`, etc. |
| Windows | `copilot-local.ps1` | `-Backend`, `-Model`, etc. |

## Usage

**Linux:**

```
copilot-local.sh [options] [-- extra copilot args]
```

**Windows (PowerShell):**

```
.\copilot-local.ps1 [-Backend <...>] [-Model <...>] [...]
```

Everything after `--` (bash) or any unbound positional (PowerShell) is passed
through unchanged to the Copilot CLI binary.

---

## Options

### `-b, --backend <ollama|llamacpp|lmstudio>`

The LLM backend to connect to. If omitted, the interactive wizard prompts for
selection using the default from `.env`.

### `-m, --model <name>`

Model identifier to pass to the Copilot CLI. Must exactly match the ID the
backend reports in its model listing. Use `--list-models` to see available IDs.

### `-u, --base-url <url>`

Provider base URL. When omitted, the value from `.env` is used, falling back
to the hardcoded script default.

- **Ollama:** provide `host:port` only - `/v1` is appended automatically.
- **llama.cpp:** include `/v1` in the URL (e.g. `http://host:28080/v1`).
- **LM Studio:** `/v1` is appended automatically if omitted.

### `--offline` (default)

Sets `COPILOT_OFFLINE=true`. Prevents the Copilot CLI from contacting GitHub
telemetry, authentication, and remote services. This is the default - local
mode is always on unless you explicitly pass `--online`.

### `--online`

Unsets `COPILOT_OFFLINE`. Allows the Copilot CLI to reach GitHub services.
Use only if you need features that require a GitHub connection.

### `-k, --api-key <key>`

Provider API key. Not required for local Ollama or llama.cpp instances.

> **Security:** Prefer exporting `COPILOT_PROVIDER_API_KEY` from your shell
> rather than using this flag. Command-line arguments are visible in process
> listings (`ps aux`) and recorded in shell history.

### `--list-models`

Query the selected backend for available models and print a table showing:

- Model ID
- Tool use support (yes / no / ?)
- Context window size (colour-coded: green >= 64k, yellow >= 32k, red below)

On Linux, `jq` is required for the enriched table view - without it the
script falls back to raw JSON. On Windows, `copilot-local.ps1` uses native
PowerShell JSON parsing and always produces the enriched table.

Exits after printing - Copilot is not launched.

```bash
./copilot-local.sh --backend ollama --list-models
./copilot-local.sh --backend llamacpp --list-models
./copilot-local.sh --backend lmstudio --list-models
```

### `--yolo`

Passes `--yolo` to the Copilot CLI. Auto-approves all tool calls without
confirmation prompts.

> **Caution:** Copilot can read, write, and execute commands on your system.
> Only use `--yolo` in controlled environments where you trust the session.

### `--dry-run`

Prints the full environment that would be exported to the Copilot CLI, then
exits without launching it. Useful for verifying your configuration:

```bash
./copilot-local.sh --backend ollama --model qwen3.6:35b --dry-run
```

### `--resume`

Passes `--resume` to the Copilot CLI to continue the last session.

### `--max-prompt-tokens <n>`

Sets `COPILOT_PROVIDER_MAX_PROMPT_TOKENS`. Must be a positive integer.
Default: `131072` (128k). Reduce if your backend enforces a smaller context
window than the default.

### `--max-output-tokens <n>`

Sets `COPILOT_PROVIDER_MAX_OUTPUT_TOKENS`. Must be a positive integer.
Default: `65536` (64k).

### `-h, --help`

Prints the help screen and exits.

---

## Examples

```bash
# Interactive wizard - prompts for backend and model
./copilot-local.sh

# Ollama with defaults from .env
./copilot-local.sh --backend ollama

# Ollama with explicit model and remote server
./copilot-local.sh --backend ollama \
    --base-url http://<your-server-ip>:11434 \
    --model qwen3.6:35b

# llama.cpp on a remote machine
./copilot-local.sh --backend llamacpp \
    --base-url http://<your-server-ip>:28080/v1 \
    --model Qwen3.6-35B-A3B-UD-Q4_K_M.gguf

# LM Studio on a remote machine
./copilot-local.sh --backend lmstudio \
    --base-url http://<your-lmstudio-ip>:1234 \
    --model qwen/qwen3-8b

# List available models with tool support and context window
./copilot-local.sh --backend ollama --list-models
./copilot-local.sh --backend llamacpp --list-models
./copilot-local.sh --backend lmstudio --list-models

# Dry run - verify configuration without launching
./copilot-local.sh --backend ollama --model qwen3.6:35b --dry-run

# Auto-approve all tool calls
./copilot-local.sh --backend ollama --model qwen3.6:35b --yolo

# Custom token limits
./copilot-local.sh --backend ollama --model qwen3.6:35b \
    --max-prompt-tokens 65536 --max-output-tokens 32768

# Pass extra flags through to Copilot CLI
./copilot-local.sh --backend ollama --model qwen3.6:35b -- --help
```

---

## Environment Variables

These are honoured at startup and can be pre-set in your shell to avoid
specifying them on every run.

| Variable | Overridden by | Purpose |
|---|---|---|
| `COPILOT_MODEL` | `--model` | Model identifier (bash only - see note) |
| `COPILOT_PROVIDER_API_KEY` | `--api-key` | Provider API key |
| `COPILOT_PROVIDER_MAX_PROMPT_TOKENS` | `--max-prompt-tokens` | Prompt token budget |
| `COPILOT_PROVIDER_MAX_OUTPUT_TOKENS` | `--max-output-tokens` | Output token limit |

> **`COPILOT_MODEL` and PowerShell:** `copilot-local.ps1` does **not** read
> `COPILOT_MODEL` from the environment. A `.ps1` runs in the same process as
> the calling shell, so the `COPILOT_MODEL` value the script exports before
> launching Copilot would persist and be re-applied on the next run -
> overriding your backend selection with a stale model. On Windows, set the
> model with `-Model` or rely on the per-backend default in `.env`. The bash
> script (`copilot-local.sh`) runs in a child process and is unaffected, so it
> still honours `COPILOT_MODEL`.

Variables set in `.env` (backend URLs and default models) are loaded before
these are checked. See [configuration.md](configuration.md) for full details.
