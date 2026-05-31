# Security Policy

## Reporting a Vulnerability

Please **do not** open a public GitHub issue for security vulnerabilities.

Report security issues by email to **me@craigwilson.blog** with:

- A clear description of the vulnerability
- Steps to reproduce or a proof-of-concept (if safe to share)
- Your assessment of severity and impact

You will receive a response within 30 business days. If the issue is confirmed,
a fix will be prioritised and a patched release will follow as soon as
practical. You will be credited in the release notes unless you prefer to
remain anonymous.

## Scope

This policy covers:

- `copilot-local.sh`  -  the Copilot CLI wrapper script
- `SearXNG-MCP/`  -  the Python MCP server
- `searxng/`  -  the Docker Compose configuration and management scripts

## Known Security Considerations

### SearXNG secret key

The live `searxng/core-config/settings.yml` holds a real `secret_key` and is
**gitignored** so it is never committed. The repository ships
`settings.yml.example` (with a placeholder); `setup.sh` / `setup.ps1` generate
`settings.yml` from it on first run and inject a unique random key. A known or
default key allows session tokens to be forged, so the stack will not start
while the placeholder is present.

Generate a key manually if needed:

```bash
python3 -c "import secrets; print(secrets.token_hex(32))"
```

### API keys on the command line

Passing an API key via `--api-key` exposes it in process listings (`ps aux`).
Prefer exporting `COPILOT_PROVIDER_API_KEY` from your shell instead.

### TLS verification

TLS verification for the SearXNG MCP client is derived automatically from the
URL scheme: `http://` URLs disable verification (appropriate for local
instances), `https://` URLs enable it. Override with `SEARXNG_VERIFY_TLS=false`
only for self-signed certificates or when explicitly required.

### Network exposure

The SearXNG Docker stack publishes its port on `127.0.0.1` by default
(`SEARXNG_PUBLISH_HOST=127.0.0.1`), restricting access to the local machine.
Set `SEARXNG_PUBLISH_HOST=0.0.0.0` in `searxng/.env` only when access from
other hosts on your network is required.

### Unencrypted HTTP endpoints

All backend communication in this project uses plain HTTP by default:

| Endpoint | Default URL |
|---|---|
| Ollama | `http://<host>:11434` |
| llama.cpp | `http://<host>:28080/v1` |
| LM Studio | `http://<host>:1234/v1` |
| SearXNG | `http://127.0.0.1:18181` |
| SearXNG MCP | `http://127.0.0.1:18181` |

This is intentional for local and LAN deployments where traffic does not leave
a trusted network. However, plain HTTP means:

- Traffic between the Copilot CLI and the LLM backend is unencrypted
- Prompts, code, and model responses are transmitted in cleartext on the network
- There is no server identity verification - a man-in-the-middle could intercept
  or modify requests

**If any backend is exposed over an untrusted network (e.g. the internet, a
shared office network, or a VPN with untrusted peers), HTTPS should be
configured.**

Upgrading to HTTPS requires additional infrastructure not covered by this
project, such as:

- A reverse proxy (nginx, Caddy, Traefik) with a TLS certificate in front of
  each backend
- A valid certificate from a CA (e.g. Let's Encrypt) or a private PKI
- Setting `SEARXNG_VERIFY_TLS=true` in `.mcp.json` and `SearXNG-MCP/.env`
  once a valid certificate is in place

Refer to the documentation for each backend for HTTPS configuration guidance:

- Ollama: <https://github.com/ollama/ollama/blob/main/docs/faq.md>
- llama.cpp: <https://github.com/ggerganov/llama.cpp/blob/master/examples/server/README.md>
- LM Studio: <https://lmstudio.ai/docs/local-server>
- SearXNG: <https://docs.searxng.org/admin/installation-docker.html>
