# GHCPCLI Local

Run the **GitHub Copilot CLI entirely on your own hardware** by wiring it to a
local LLM backend. No cloud inference, no telemetry, no data leaving your
network.

This project is a thin wrapper script (`copilot-local.sh`) that sets the
`COPILOT_PROVIDER_*` environment variables the Copilot CLI reads at startup,
then hands off to the unmodified `copilot` binary. All Copilot CLI features
work as normal, just powered by your own models.

Supported backends: [Ollama](https://ollama.com),
[llama.cpp](https://github.com/ggerganov/llama.cpp), and
[LM Studio](https://lmstudio.ai).

Optional: add web search via a self-hosted [SearXNG](https://docs.searxng.org)
instance exposed as an MCP tool.

---

## How It Works

```
copilot-local.sh
    |
    +-- Loads .env  (your endpoint URLs and default models)
    +-- Validates backend is reachable
    +-- Checks model supports tool use and has sufficient context window
    +-- Exports COPILOT_PROVIDER_* environment variables
    |
    +-- exec copilot  (replaces this shell with the Copilot CLI process)
              |
              |  OpenAI-compatible API (HTTP)
              v
    Local LLM server  (Ollama / llama.cpp / LM Studio)
              |
              |  model weights on local disk
              v
    LLM inference  (runs on your CPU/GPU)
```

With SearXNG configured in `.mcp.json`, Copilot can call a `search` tool to
retrieve web results. The MCP server is started and managed by Copilot CLI
automatically via the stdio transport declared in `.mcp.json`.

---

## Prerequisites

### GitHub Copilot Subscription

A GitHub Copilot subscription is required to use the Copilot CLI binary. The
CLI is licensed by GitHub - this project only redirects its inference calls to
your local hardware. Individual, Business, and Enterprise plans all work.

Subscription details: <https://github.com/features/copilot>

### System Requirements

| Tool | Purpose | Required |
|---|---|---|
| `copilot` CLI | The AI assistant being wrapped | Yes |
| `bash` 4.0+ | Runs all scripts | Yes |
| `curl` | Backend health checks and API queries | Yes |
| `python3` 3.11+ | SearXNG MCP server runtime | Yes (for MCP) |
| `uv` | Python package manager for MCP server | Yes (for MCP) |
| `docker` + `docker compose` | Runs the SearXNG container stack | Yes (for SearXNG) |
| `jq` | Enriched model listing with tool support and context window | No (optional) |
| Ollama, llama.cpp, or LM Studio | Local LLM backend | Yes (at least one) |

### Hardware

| Model size | Minimum VRAM | Example GPUs |
|---|---|---|
| 7-8B | 6-8 GB | RTX 3060, RX 6700 XT |
| 14B | 10-12 GB | RTX 3080, RX 6800 XT |
| 32-35B | 20-24 GB | RTX 3090, RTX 4090 |
| 70B | 40 GB+ | Professional GPU or CPU offload |

CPU-only inference works but is significantly slower. A GPU is strongly
recommended for models 14B and above.

---

## Installing the Copilot CLI

**Linux:**

```bash
curl -fsSL https://gh.io/copilot-install | bash
```

**Windows:**

```powershell
winget install GitHub.Copilot
```

Verify:

```bash
copilot --version
```

Full install guide:
<https://docs.github.com/en/copilot/how-tos/copilot-cli/set-up-copilot-cli/install-copilot-cli>

---

## Quick Start

### Linux

```bash
git clone https://github.com/CraigWilsonOZ/GHCPCLI-Local.git
cd GHCPCLI-Local
./setup.sh
```

`setup.sh` will:

1. Check all required tools are installed
2. Prompt for your backend URLs and default models - press Enter to accept defaults
3. Install the SearXNG MCP server via `uv sync`
4. Generate a SearXNG secret key
5. Write the correct absolute path into `.mcp.json`

```bash
# Start SearXNG
cd searxng && ./manage.sh start && cd ..

# Start your LLM backend - see docs/backends.md
ollama serve

# Launch Copilot
./copilot-local.sh --backend ollama --model qwen3.6:35b
```

### Windows

```powershell
git clone https://github.com/CraigWilsonOZ/GHCPCLI-Local.git
cd GHCPCLI-Local
.\setup.ps1
```

`setup.ps1` performs the same steps as `setup.sh`. Requires PowerShell 5.1+,
`curl.exe`, `uv`, and Docker Desktop.

```powershell
# Start SearXNG
cd searxng ; .\manage.ps1 start ; cd ..

# Start your LLM backend - see docs/backends.md
ollama serve

# Launch Copilot
.\copilot-local.ps1 -Backend ollama -Model qwen3.6:35b
```

If `.env` already exists the configuration step is skipped on both platforms.
Delete `.env` and re-run setup to reconfigure.

The interactive wizard runs if you omit the backend or model.

---

## Documentation

| Document | Contents |
|---|---|
| [docs/backends.md](docs/backends.md) | Installing and configuring Ollama, llama.cpp, and LM Studio; model requirements and hardware guide |
| [docs/configuration.md](docs/configuration.md) | `.env` setup, environment variables, token limits, MCP client config |
| [docs/searxng.md](docs/searxng.md) | SearXNG Docker stack setup, management commands, MCP server details |
| [docs/reference.md](docs/reference.md) | All CLI flags with full descriptions and usage examples |
| [docs/troubleshooting.md](docs/troubleshooting.md) | Common failure modes and how to fix them |

---

## Project Structure

```
GHCPCLI-Local/
├── copilot-local.sh        # Main entry point (Linux)
├── copilot-local.ps1       # Main entry point (Windows)
├── setup.sh                # First-run setup (Linux)
├── setup.ps1               # First-run setup (Windows)
├── .env                    # User configuration (generated by setup, gitignored)
├── .env.example            # Configuration template
├── .mcp.json               # MCP server config (generated by setup, gitignored)
├── .mcp.json.example       # Template for .mcp.json
├── .gitignore
├── LICENSE
├── README.md               # This file
├── CONTRIBUTING.md
├── SECURITY.md
├── CHANGELOG.md
├── SBOM.md                 # Software Bill of Materials
├── AIBOM.md                # AI Bill of Materials
│
├── docs/                   # Extended documentation
│   ├── backends.md         # Backend install and configuration
│   ├── configuration.md    # .env, environment variables, MCP config
│   ├── searxng.md          # SearXNG setup and management
│   ├── reference.md        # Full CLI reference
│   └── troubleshooting.md  # Common issues and fixes
│
├── SearXNG-MCP/            # Python MCP server (web search via SearXNG)
│   ├── app/server.py       # FastMCP server - exposes search() tool
│   ├── start.sh            # MCP entry point (Linux)
│   ├── start.ps1           # Standalone test launcher (Windows; not the MCP command)
│   ├── pyproject.toml
│   └── .env.example
│
└── searxng/                # Self-hosted SearXNG Docker stack
    ├── docker-compose.yml
    ├── manage.sh           # Management script (Linux)
    ├── manage.ps1          # Management script (Windows)
    ├── core-config/
    │   └── settings.yml.example  # template; setup generates settings.yml (gitignored)
    ├── .env.example
    └── README.md
```

---

## Security

See [SECURITY.md](SECURITY.md) for the full policy and vulnerability reporting.

Key points:

- `COPILOT_OFFLINE=true` is set by default - Copilot cannot reach GitHub
  telemetry or authentication endpoints.
- All inference runs on your hardware or local network - no prompts or code
  leave your network.
- Never pass API keys via `--api-key` - use `COPILOT_PROVIDER_API_KEY` in
  your shell environment instead.
- The SearXNG secret key must be a unique random value. Run
  `./searxng/manage.sh secret-key` to generate one.

---

## Licence

[MIT](LICENSE) - (c) 2026 Craig Wilson
