# Software Bill of Materials (SBOM)

**Project:** GHCPCLI Local
**Date:** 31/05/2026
**Format:** Descriptive Markdown (human-readable)

All external software required to run this project.

---

## Host Tools - Linux

| Tool | Version tested | Required | Purpose | Install |
|---|---|---|---|---|
| `bash` | 5.3.9 | Yes | Shell runtime | OS package manager |
| `curl` | 8.18.0 | Yes | HTTP calls to backend APIs | OS package manager |
| `sed` | system | Yes | Configuration file patching | OS package manager |
| `python3` | 3.14.4 | Yes | MCP server runtime; secret key generation | OS package manager |
| `uv` | 0.11.17 | Yes | Python package manager - creates venv and installs MCP server | <https://docs.astral.sh/uv/getting-started/installation/> |
| `docker` | 29.5.2 | Yes (SearXNG) | Container runtime | <https://docs.docker.com/engine/install/> |
| `docker compose` | 5.1.4 | Yes (SearXNG) | Multi-container orchestration | <https://docs.docker.com/engine/install/> |
| `jq` | 1.8.1 | No (optional) | JSON parsing for enriched model listing | OS package manager |
| `copilot` | 1.0.56 | Yes | GitHub Copilot CLI | `curl -fsSL https://gh.io/copilot-install \| bash` |

## Host Tools - Windows

| Tool | Version | Required | Purpose | Install |
|---|---|---|---|---|
| `PowerShell` | 5.1+ | Yes | Shell runtime for `.ps1` scripts | Built into Windows |
| `python3` | 3.11+ | Yes | MCP server runtime; secret key generation | <https://www.python.org> |
| `uv` | 0.11.17+ | Yes | Python package manager - creates venv and installs MCP server | <https://docs.astral.sh/uv/getting-started/installation/> |
| `docker` | 29.5.2+ | Yes (SearXNG) | Container runtime | Docker Desktop: <https://docs.docker.com/desktop/install/windows-install/> |
| `docker compose` | 5.1.4+ | Yes (SearXNG) | Multi-container orchestration | Included with Docker Desktop |
| `copilot` | 1.0.56 | Yes | GitHub Copilot CLI | `winget install GitHub.Copilot` |

---

## LLM Backends

At least one must be installed and running. The project makes direct HTTP API
calls to whichever backend is selected.

| Component | Version tested | Licence | Source |
|---|---|---|---|
| Ollama | 0.24.0 | MIT | <https://ollama.com/download> |
| llama.cpp (`llama-server`) | build b1-d6588da | MIT | <https://github.com/ggerganov/llama.cpp/releases> |
| LM Studio | varies | Proprietary (LM Studio EULA) | <https://lmstudio.ai/> |

---

## Python Packages  -  SearXNG MCP Server

Installed into `SearXNG-MCP/.venv/` by `uv sync`. Isolated from the system Python.

### Dependencies (`SearXNG-MCP/pyproject.toml`)

| Package | Specified | Installed | Licence | PyPI |
|---|---|---|---|---|
| `mcp[cli]` | `>=1.0.0` | 1.27.2 | MIT | <https://pypi.org/project/mcp/> |
| `httpx` | `>=0.27.0` | 0.28.1 | BSD 3-Clause | <https://pypi.org/project/httpx/> |

---

## Docker Images  -  SearXNG Stack

| Image | Tag | SHA256 Digest | Licence | Source |
|---|---|---|---|---|
| `searxng/searxng` | `latest` | `sha256:75e85884da87a717655d6313421c8fb42aede84219b06873311179ae830ab396` | AGPL v3 | <https://hub.docker.com/r/searxng/searxng> |
| `valkey/valkey` | `9-alpine` | `sha256:a35428eba9043cc0b79dbe54100f0c92784f2de00ad09b01182bfb1c5c83d1bd` | BSD 3-Clause | <https://hub.docker.com/r/valkey/valkey> |
