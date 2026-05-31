# Web Search via SearXNG

The SearXNG MCP server gives Copilot access to a `search` tool backed by a
self-hosted SearXNG instance. Copilot can use this to look up documentation,
search for error messages, or research APIs - all without any query leaving
your network.

SearXNG aggregates results from multiple search engines (Google, Bing,
DuckDuckGo, Wikipedia) without identifying you to them. The search tool is
exposed via the Model Context Protocol (MCP) over stdio and declared in
`.mcp.json`. Copilot CLI reads `.mcp.json` at startup and manages the MCP
server lifecycle automatically - no extra flags needed.

---

## Architecture

```
copilot-local.sh
    |
    +-- exec copilot
            |
            |  reads .mcp.json, spawns MCP server via stdio
            v
        SearXNG MCP server  (SearXNG-MCP/app/server.py)
            |
            |  HTTP GET /search?q=...&format=json
            v
        SearXNG  (http://127.0.0.1:18181)
            |
            v
        Search engines (Google, Bing, DuckDuckGo, etc.)
```

Copilot CLI spawns and stops the MCP server process via stdio transport as
defined in `.mcp.json`. No manual lifecycle management is required.

---

## Setup

SearXNG runs as a Docker container. Docker and Docker Compose must be installed
before proceeding.

### First-time setup

`setup.sh` handles the initial configuration:

```bash
./setup.sh
```

This creates `searxng/.env` from its template, generates
`searxng/core-config/settings.yml` from `settings.yml.example` (the live file is
gitignored), and injects a unique secret key into it.

### Start SearXNG

```bash
cd searxng

# Start services
./manage.sh start

# Verify containers are running
./manage.sh ps

# Follow logs
./manage.sh logs
```

SearXNG is available at `http://127.0.0.1:18181` once running.

---

## Management Commands

All common operations are wrapped in `searxng/manage.sh`:

| Command | Description |
|---|---|
| `./manage.sh start` | Start SearXNG and Valkey containers |
| `./manage.sh stop` | Stop containers |
| `./manage.sh restart` | Restart containers (apply config changes) |
| `./manage.sh logs` | Follow container logs (Ctrl-C to exit) |
| `./manage.sh ps` | Show container status and port bindings |
| `./manage.sh pull` | Pull latest Docker images |
| `./manage.sh update` | Pull latest images and restart |
| `./manage.sh clean` | Stop and remove all containers and volumes (irreversible) |
| `./manage.sh secret-key` | Generate a new random secret key |

---

## Configuration

### Port and network binding

`searxng/.env` controls the port and which host interface is published:

```bash
SEARXNG_PORT=18181
SEARXNG_PUBLISH_HOST=127.0.0.1  # loopback only (default, most secure)
SEARXNG_HOST=0.0.0.0            # container-internal bind (do not change)
```

`SEARXNG_PUBLISH_HOST` sets which host interface Docker exposes the port on:

- `127.0.0.1` (default) - accessible from the local machine only
- `0.0.0.0` - accessible from any host on the network (LAN/VPN)

`SEARXNG_HOST=0.0.0.0` must stay as-is. It controls SearXNG's bind address
inside the container. Docker forwards traffic from the host port to the
container's bridge interface, so the container must listen on all interfaces,
not its own loopback.

If you change `SEARXNG_PORT`, update `SEARXNG_BASE_URL` in `.mcp.json` and
`SearXNG-MCP/.env` to match.

### Search engines

Engines are configured in `searxng/core-config/settings.yml` under the
`engines` section. Google, Bing, DuckDuckGo, and Wikipedia are enabled by
default.

### Secret key

SearXNG uses a secret key for session signing. It must be a unique random
value - never use the placeholder `CHANGE_ME_GENERATE_A_RANDOM_KEY`.

The live `settings.yml` is gitignored; `setup.sh` creates it from
`settings.yml.example` and injects a key automatically on first run. `manage.sh
start`, `manage.sh restart`, and `manage.sh update` abort with an error if
`settings.yml` is missing (run `setup.sh` first) or still contains the
placeholder - the stack will not start until a real key is set.

To rotate the key:

```bash
# Generate a new key
cd searxng && ./manage.sh secret-key

# Copy the output and update settings.yml:
# server:
#   secret_key: "<paste-new-key-here>"

./manage.sh restart
```

---

## MCP Server

The MCP server lives in `SearXNG-MCP/` and is installed by `setup.sh` via
`uv sync`. It exposes a single `search` tool:

| Parameter | Type | Default | Description |
|---|---|---|---|
| `query` | string | required | The search query |
| `max_results` | integer | 10 | Maximum results to return (clamped to 1-50) |

### Environment variables

| Variable | Default | Description |
|---|---|---|
| `SEARXNG_BASE_URL` | `http://127.0.0.1:18181` | SearXNG instance URL |
| `SEARXNG_VERIFY_TLS` | auto | `true` for `https://` URLs, `false` for `http://`. Override explicitly only when needed (e.g. self-signed certificate). |

These are passed by the MCP client from `.mcp.json`. Edit `SearXNG-MCP/.env`
for standalone invocation outside of an MCP client.

### Standalone test

```bash
# Test the MCP server can reach SearXNG
python3 -c "
import asyncio, httpx
async def t():
    async with httpx.AsyncClient(verify=False) as c:
        r = await c.get('http://127.0.0.1:18181/search',
                        params={'q': 'test', 'format': 'json'})
        data = r.json()
        print(f'HTTP {r.status_code} - {len(data[\"results\"])} results')
asyncio.run(t())
"
```
