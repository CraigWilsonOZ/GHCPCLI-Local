# SearXNG Local Instance

Self-hosted SearXNG search engine container, backed by Valkey (Redis) for caching.

## Quick Start

```bash
# Copy the environment file
cp .env.example .env

# Start the services
./manage.sh start
```

SearXNG will be available at `http://127.0.0.1:18181`.

## Configuration

### Environment variables

Edit `.env` to customise:

| Variable | Description | Default |
|---|---|---|
| `SEARXNG_VERSION` | Docker image version tag - change to a specific tag for reproducibility | `latest` |
| `SEARXNG_PUBLISH_HOST` | Host interface Docker publishes the port on | `127.0.0.1` |
| `SEARXNG_HOST` | SearXNG bind address inside the container | `0.0.0.0` |
| `SEARXNG_PORT` | Host and container port | `18181` |

`SEARXNG_PUBLISH_HOST=127.0.0.1` (the default) restricts access to the local
machine. Set it to `0.0.0.0` to allow access from other hosts on the network.

`SEARXNG_HOST=0.0.0.0` must not be changed. It controls SearXNG's bind address
inside the container - Docker forwards traffic to the container's bridge
interface, so the container must listen on all interfaces.

### Settings

Main configuration lives in `core-config/settings.yml`. This file holds a real
`secret_key`, so it is gitignored and generated from `settings.yml.example` by
`setup.sh` / `setup.ps1` on first run. A fresh clone has only the `.example`.

- **Secret key**  -  generate a new one with:

  ```bash
  python3 -c "import secrets; print(secrets.token_hex(32))"
  ```

  Update `server.secret_key` in `settings.yml`. The `manage.sh start`,
  `manage.sh restart`, and `manage.sh update` commands abort with an error if
  `settings.yml` is missing (run setup first) or still contains the placeholder
  - the stack will not start until a real key is set.

- **Engines**  -  enable/disable search engines in the `engines` section.

- **Safe search**  -  set `search.safe_search` to `1` (moderate) or `2` (strict).

## Management

A convenience script `manage.sh` wraps all common operations:

```bash
./manage.sh start       # Start services
./manage.sh stop        # Stop services
./manage.sh restart     # Restart
./manage.sh logs        # Follow logs (ctrl-c to exit)
./manage.sh ps          # Show containers
./manage.sh pull        # Pull latest images
./manage.sh update      # Pull latest + restart
./manage.sh clean       # Stop and remove all data (volumes)
./manage.sh secret-key  # Generate a random secret key
```

Or use `docker compose` directly (same commands as above).

## MCP Integration

This instance is consumed by the `SearXNG-MCP/` server at:

```
http://127.0.0.1:18181
```

If you change `SEARXNG_PORT`, update `SEARXNG_BASE_URL` in `SearXNG-MCP/.env`
and the `env` block in `.mcp.json` to match.

## References

- Official docs: <https://docs.searxng.org/admin/installation-docker.html>
- Settings reference: <https://docs.searxng.org/admin/settings/settings_general.html>
- Docker Hub: <https://hub.docker.com/r/searxng/searxng>
