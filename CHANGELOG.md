# Changelog

All notable changes to this project are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
This project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [1.0.0] - 31/05/2026

Initial release.

### Added

- `copilot-local.sh`  -  main wrapper script (Linux); wires GitHub Copilot CLI to a local LLM backend (Ollama, llama.cpp, or LM Studio)
- `copilot-local.ps1`  -  Windows equivalent using native PowerShell (`Invoke-RestMethod`, `ConvertFrom-Json`); no curl or jq dependency
- `setup.sh` / `setup.ps1`  -  first-run setup: interactively configures backend endpoints, writes root `.env`, installs the MCP server via `uv sync`, generates a SearXNG secret key, and writes `.mcp.json`
- LM Studio, Ollama, and llama.cpp backends; LM Studio and Ollama URLs auto-normalised to the OpenAI-compatible `/v1` path
- `--list-models`  -  enriched table showing tool use support and context window per model (bash requires `jq`; PowerShell uses native JSON)
- `--dry-run`  -  display the resolved environment without launching Copilot
- `--yolo` and `--resume` pass-through flags for the Copilot CLI
- Input validation for `--max-prompt-tokens` and `--max-output-tokens` (positive integers only)
- Model capability checks for tool use and context window across all three backends
- MCP startup health check  -  reads `.mcp.json` and warns if SearXNG is unreachable before launch
- `SearXNG-MCP/`  -  Python MCP server exposing a `search` tool via FastMCP, registered in `.mcp.json` and spawned by Copilot CLI over stdio
- `SearXNG-MCP/start.sh`  -  Linux MCP entry point with `.env` auto-loading
- `SearXNG-MCP/start.ps1`  -  Windows standalone test launcher for the MCP server
- `searxng/`  -  Docker Compose stack (SearXNG + Valkey) for local web search on port 18181
- `searxng/manage.sh` / `searxng/manage.ps1`  -  container management wrappers; abort on a placeholder secret key for `start`, `restart`, and `update`
- Root `.env` / `.env.example`  -  user configuration for backend URLs and default models
- Priority chain: CLI flags -> `.env` -> script defaults
- `NO_COLOR` support and automatic colour detection (respects non-TTY environments)
- `LICENSE` (MIT), `CONTRIBUTING.md`, `SECURITY.md`, `SBOM.md`, `AIBOM.md`
- `docs/` folder with `backends.md`, `configuration.md`, `searxng.md`, `reference.md`, `troubleshooting.md`

### Security

- User-entered `.env` values are escaped on write  -  `printf '%q'` (bash) and single-quoting (PowerShell)  -  preventing command injection when `copilot-local.sh` sources the file
- SearXNG secret keys generated with a cryptographic RNG  -  `secrets.token_hex` (Python) and `System.Security.Cryptography.RandomNumberGenerator` (PowerShell)
- `manage.sh` / `manage.ps1` abort on the placeholder `secret_key`  -  `start`, `restart`, and `update` are blocked until a real key is set
- `SEARXNG_VERIFY_TLS` defaults automatically from the URL scheme: `http://` disables verification, `https://` enables it
- `SEARXNG_PUBLISH_HOST=127.0.0.1`  -  SearXNG host port bound to loopback by default; `0.0.0.0` required only for LAN access
- `SEARXNG_HOST=0.0.0.0` retained as the container-internal bind address (Docker port forwarding requires it)
- Search results wrapped in `[UNTRUSTED EXTERNAL CONTENT]` markers to reduce prompt injection risk
- `max_results` in the MCP server clamped to 1-50
- JSON request bodies built with `jq -n --arg` (bash) and `ConvertTo-Json` (PowerShell)  -  prevents injection via model names containing quotes or backslashes
- API keys read from `COPILOT_PROVIDER_API_KEY` in the environment rather than the command line, keeping them out of process listings
- Windows `.mcp.json` points `command` directly at the venv executable  -  avoids a PowerShell wrapper that would corrupt the stdio JSON-RPC stream

[1.0.0]: https://github.com/CraigWilsonOZ/GHCPCLI-Local/releases/tag/v1.0.0
