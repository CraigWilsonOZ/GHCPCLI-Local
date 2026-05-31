#!/usr/bin/env bash
# =============================================================================
# start.sh  -  Launch the SearXNG MCP server
#
# This script activates the project's virtual environment and starts the MCP
# server via the installed console-script entry point (searxng-mcp).
#
# Configuration is read from the environment. Set SEARXNG_BASE_URL to point at
# your SearXNG instance before calling this script, or export the variables in
# the parent shell. See .env.example for all available variables.
#
# The server uses stdio transport and is intended to be invoked by an MCP
# client (e.g. Claude Code via .mcp.json or .claude/settings.json).
# =============================================================================
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Load .env if present alongside this script (optional convenience for
# standalone invocation; MCP clients typically supply env vars directly).
if [[ -f "$SCRIPT_DIR/.env" ]]; then
    # shellcheck disable=SC1091
    set -o allexport
    source "$SCRIPT_DIR/.env"
    set +o allexport
fi

exec "$SCRIPT_DIR/.venv/bin/searxng-mcp"
