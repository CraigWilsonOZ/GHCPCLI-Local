# Troubleshooting

---

## Backend not reachable

**Error:**

```
[ERROR] Could not reach Ollama at http://localhost:11434
[ERROR] Could not reach llama.cpp endpoint at http://localhost:28080/v1
[ERROR] Could not reach LM Studio endpoint at http://127.0.0.1:1234/v1
```

**Checks:**

1. Confirm the backend server is running:
   - Ollama: `ps aux | grep ollama` or `systemctl status ollama`
   - llama.cpp: `ps aux | grep llama-server`
   - LM Studio: check the Developer tab in the UI shows "Server running"

2. Confirm the URL and port match:

   ```bash
   # Check what port the backend is listening on
   ss -tlnp | grep 11434   # Ollama
   ss -tlnp | grep 28080   # llama.cpp
   ss -tlnp | grep 1234    # LM Studio
   ```

3. If the backend is on a different machine, confirm it is bound to `0.0.0.0`:
   - Ollama: `OLLAMA_HOST=0.0.0.0` must be set before starting
   - llama.cpp: `--host 0.0.0.0` must be passed to `llama-server`
   - LM Studio: Network bind address must be set to `0.0.0.0` in the UI

4. Check firewall rules allow the connection on the relevant port.

5. Use `--dry-run` to see exactly which URL is being used:

   ```bash
   ./copilot-local.sh --backend ollama --model qwen3.6:35b --dry-run
   ```

---

## Model not found

**Warning:**

```
[WARN] Model 'my-model' was not found in the model list.
```

**Checks:**

1. Run `--list-models` to see the exact IDs the server exposes:

   ```bash
   ./copilot-local.sh --backend ollama --list-models
   ```

2. The model name must match exactly, including case and punctuation.

3. For llama.cpp, the ID shown in `/v1/models` is the `model_alias` from
   `/props` - this may differ from the filename. Always confirm with
   `--list-models`.

4. For LM Studio, only currently-loaded models appear. If the list is empty,
   load a model in the LM Studio Developer tab before retrying.

---

## Model fails silently on tool calls

**Symptom:** Copilot connects and responds to messages but never reads files,
runs commands, or performs actions - just produces text.

**Cause:** The model does not support tool use / function calling.

**Fix:**

```bash
# Check tool support for your backend
./copilot-local.sh --backend ollama --list-models
```

The `TOOLS` column shows `yes` (green), `no` (red), or `?` (unknown).
Switch to a model with `yes`. See [backends.md](backends.md) for a list of
verified working models.

For LM Studio, tool support is not detectable via API - check the model card
on Hugging Face.

---

## Context window too small

**Symptom:** Copilot gives truncated responses, drops earlier conversation
context, or errors with a context length exceeded message.

**Fix:**

1. Check the model's actual context window:

   ```bash
   ./copilot-local.sh --backend ollama --list-models
   ```

2. Ensure `--max-prompt-tokens` does not exceed the model's window:

   ```bash
   ./copilot-local.sh --backend ollama --model qwen3.6:35b \
       --max-prompt-tokens 65536
   ```

3. For llama.cpp, the context window is set at server startup with `--ctx-size`.
   Restart with a larger value:

   ```bash
   llama-server --model ~/models/model.gguf --port 28080 \
       --host 0.0.0.0 --ctx-size 131072
   ```

---

## SearXNG MCP connection fails

**Error:**

```
MCP ERROR executing tool search: all connection attempts failed
```

**Checks:**

1. Confirm SearXNG containers are running:

   ```bash
   cd searxng && ./manage.sh ps
   ```

2. Confirm SearXNG is reachable from the host:

   ```bash
   curl http://127.0.0.1:18181/
   ```

3. Confirm `SEARXNG_HOST=0.0.0.0` is in `searxng/.env`. This controls
   SearXNG's bind address inside the container and must remain `0.0.0.0` so
   Docker can forward traffic to it. `[::]` (IPv6 only) causes connection
   failures because Python/httpx connects via IPv4.

   Also confirm `SEARXNG_PUBLISH_HOST` is not set to `127.0.0.1` if you are
   trying to connect from another machine - it must be `0.0.0.0` for LAN access.

4. Confirm the `SEARXNG_BASE_URL` in `.mcp.json` matches the port in
   `searxng/.env` (`18181` by default).

5. If you changed the port, restart the SearXNG stack:

   ```bash
   cd searxng && ./manage.sh restart
   ```

---

## MCP server starts but Copilot cannot connect (Windows)

**Symptom:** The MCP server appears to launch, but Copilot reports the `searxng`
server failed to connect or the `search` tool never becomes available.

**Cause:** `.mcp.json` is wrapping the server in PowerShell (for example
`"command": "powershell"` with `-File start.ps1`). MCP uses newline-delimited
JSON-RPC over stdio; a PowerShell wrapper re-encodes that stream (BOM,
UTF-16/UTF-8, CRLF) and corrupts the protocol.

**Fix:** Point `.mcp.json` directly at the venv executable so nothing sits in
the stdio stream:

```json
{
  "mcpServers": {
    "searxng": {
      "type": "stdio",
      "command": "C:\\path\\to\\GHCPCLI-Local\\SearXNG-MCP\\.venv\\Scripts\\searxng-mcp.exe",
      "args": [],
      "env": {
        "SEARXNG_BASE_URL": "http://127.0.0.1:18181"
      }
    }
  }
}
```

Re-running `.\setup.ps1` regenerates `.mcp.json` in this form automatically.
Confirm the executable exists first:

```powershell
Test-Path .\SearXNG-MCP\.venv\Scripts\searxng-mcp.exe
```

If it returns `False`, install the server with `uv sync --project SearXNG-MCP`.
`start.ps1` is for standalone testing only - do not use it as the MCP command.

---

## SearXNG settings.yml and the secret key

`searxng/core-config/settings.yml` holds a real `secret_key`, so it is **not**
committed to git. The repository ships `settings.yml.example` (with a
placeholder), and `setup.sh` / `setup.ps1` generate `settings.yml` from it on
first run, then inject a freshly generated key.

This means:

- A fresh clone has **no** `settings.yml` - only `settings.yml.example`. Run
  `setup.sh` (Linux) or `setup.ps1` (Windows) to create it.
- The live `settings.yml` is gitignored, so your key never reaches the remote.
- `settings.yml.example` is the tracked template; do not put a real key in it.

**Error:**

```
ERROR: settings.yml still contains the default placeholder secret_key.
```

`manage.sh start`, `manage.sh restart`, and `manage.sh update` abort with this
error if the placeholder has not been replaced. The stack will not start until
a real key is set. Re-run `setup.sh` to generate one, or set it manually:

```bash
# Generate a key
cd searxng && ./manage.sh secret-key

# Edit settings.yml and replace the placeholder:
# server:
#   secret_key: "<paste-generated-key>"

./manage.sh restart
```

---

## settings.yml is not writable (Docker owns core-config)

**Symptom:** `setup.sh` warns that `settings.yml` is not writable, or you cannot
create/edit files under `searxng/core-config/`:

```
[WARN] settings.yml is not writable by the current user (Docker may own it).
```

**Cause:** When the SearXNG container starts, its entrypoint chowns the mounted
`core-config/` directory to the container's runtime UID. On the host that UID
often maps to an unrelated system account, so the directory and its files stop
being owned by you. `setup.sh` cannot then write `settings.yml`.

This only happens **after** the container has run at least once. A first-time
setup on a fresh clone runs before any container start, so it is unaffected.

**Fix:** stop the stack and reclaim the directory, then re-run setup:

```bash
cd searxng && ./manage.sh stop
sudo chown -R "$(id -un)":"$(id -gn)" core-config
cd .. && ./setup.sh
```

**Does this break the container or git?** No.

- The container only needs to **read** `settings.yml` and re-chowns the
  directory itself on the next start, so reclaiming ownership is safe.
- git only needs **read** access to commit, and the tracked
  `settings.yml.example` stays world-readable, so pushing the repo works
  regardless of who owns `core-config/`. The live `settings.yml` is gitignored
  and never read by git.

---

## .mcp.json path is wrong after moving the repo

**Symptom:** MCP tools are not available in Claude Code after cloning to a
new location.

**Fix:** Re-run `setup.sh` to update the absolute path:

```bash
./setup.sh
```

`setup.sh` detects an existing `.env` and skips the interactive configuration,
but still updates the `.mcp.json` command path.

---

## Checking the resolved configuration

Always use `--dry-run` to see exactly what environment `copilot-local.sh` will
set before launching:

```bash
./copilot-local.sh --backend ollama --model qwen3.6:35b --dry-run
```

This prints the full `COPILOT_PROVIDER_*` environment without starting Copilot.
