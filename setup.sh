#!/usr/bin/env bash
# =============================================================================
# setup.sh  -  First-run setup for GHCPCLI Local
#
# Run this once after cloning the repository.  It will:
#   1. Verify hard requirements (curl, python3, uv, copilot, jq)
#   2. Interactively prompt for backend URLs and default models, then write
#      .env (skipped if .env already exists  -  delete it to reconfigure)
#   3. Install the SearXNG MCP Python server via uv into SearXNG-MCP/.venv/
#   4. Create searxng/.env from .env.example if not already present
#   5. Generate a unique SearXNG secret key and write it into settings.yml
#      (skipped if the file is not writable by the current user)
#   6. Write the correct absolute path into .mcp.json so MCP clients can
#      find start.sh regardless of where the repo was cloned
#
# Usage:
#   ./setup.sh              # full setup
#   ./setup.sh --no-mcp     # skip the SearXNG MCP venv step
#   ./setup.sh --no-searxng # skip both MCP and SearXNG Docker config steps
# =============================================================================
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SETUP_MCP="true"
SETUP_SEARXNG="true"

# ---------------------------------------------------------------------------
# Colour helpers (same NO_COLOR / non-TTY logic as copilot-local.sh)
# ---------------------------------------------------------------------------
if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
    C_RESET='\033[0m'; C_BOLD='\033[1m'; C_CYAN='\033[36m'
    C_GREEN='\033[32m'; C_YELLOW='\033[33m'; C_RED='\033[31m'; C_BLUE='\033[34m'
else
    C_RESET=''; C_BOLD=''; C_CYAN=''; C_GREEN=''; C_YELLOW=''; C_RED=''; C_BLUE=''
fi

die()  { printf "${C_BOLD}${C_RED}[ERROR]${C_RESET} %s\n" "$*" >&2; exit 1; }
info() { printf "${C_BLUE}[INFO] ${C_RESET}%s\n" "$*"; }
ok()   { printf "${C_GREEN}[ OK ]${C_RESET} %s\n" "$*"; }
warn() { printf "${C_YELLOW}[WARN] ${C_RESET}%s\n" "$*"; }
step() { printf "\n${C_BOLD}${C_CYAN}==> %s${C_RESET}\n" "$*"; }

# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------
for arg in "$@"; do
    case "$arg" in
        --no-mcp)     SETUP_MCP="false" ;;
        --no-searxng) SETUP_MCP="false"; SETUP_SEARXNG="false" ;;
        -h|--help)
            cat <<EOF
Usage: ./setup.sh [--no-mcp] [--no-searxng]

  --no-mcp      Skip SearXNG MCP Python venv installation
  --no-searxng  Skip both MCP venv and SearXNG Docker config steps
EOF
            exit 0
            ;;
        *) die "Unknown argument: $arg" ;;
    esac
done

# ---------------------------------------------------------------------------
# Step 1  -  Check hard requirements
# ---------------------------------------------------------------------------
step "Checking requirements"

need_cmd() {
    if command -v "$1" >/dev/null 2>&1; then
        ok "$1 found"
    else
        warn "$1 not found  -  $2"
    fi
}

need_cmd curl     "install curl (sudo apt install curl)"
need_cmd python3  "install Python 3.11+ from https://www.python.org"
need_cmd uv       "install uv from https://docs.astral.sh/uv/getting-started/installation/"

# copilot may be available as 'gh copilot' or as a standalone 'copilot' binary
if command -v copilot >/dev/null 2>&1; then
    ok "copilot found"
elif command -v gh >/dev/null 2>&1 && gh extension list 2>/dev/null | grep -q 'gh-copilot'; then
    ok "gh copilot extension found"
else
    warn "copilot CLI not found  -  install it with: curl -fsSL https://gh.io/copilot-install | bash"
fi

need_cmd jq "optional  -  install jq for cleaner model listing output"

# ---------------------------------------------------------------------------
# Step 2  -  Configure backend endpoints (skipped if .env already exists)
# ---------------------------------------------------------------------------
ENV_FILE="$SCRIPT_DIR/.env"

if [[ -f "$ENV_FILE" ]]; then
    ok ".env already exists  -  skipping configuration (delete it to reconfigure)"
else
    step "Configuring backend endpoints"
    printf "  Press Enter to accept the default shown in brackets.\n\n"

    # Default backend
    printf "${C_BOLD}Default backend${C_RESET} [llamacpp]:\n"
    read -r -p "  ollama / llamacpp / lmstudio > " _backend || true
    _backend="${_backend:-llamacpp}"

    # Ollama
    printf "\n${C_BOLD}Ollama${C_RESET}\n"
    read -r -p "  URL   [http://localhost:11434]: " _ollama_url || true
    _ollama_url="${_ollama_url:-http://localhost:11434}"
    read -r -p "  Model [qwen3.6:35b]: " _ollama_model || true
    _ollama_model="${_ollama_model:-qwen3.6:35b}"

    # llama.cpp
    printf "\n${C_BOLD}llama.cpp${C_RESET}\n"
    read -r -p "  URL   [http://localhost:28080/v1]: " _llamacpp_url || true
    _llamacpp_url="${_llamacpp_url:-http://localhost:28080/v1}"
    read -r -p "  Model [Qwen3.6-35B-A3B-UD-Q4_K_M.gguf]: " _llamacpp_model || true
    _llamacpp_model="${_llamacpp_model:-Qwen3.6-35B-A3B-UD-Q4_K_M.gguf}"

    # LM Studio
    printf "\n${C_BOLD}LM Studio${C_RESET}\n"
    read -r -p "  URL   [http://127.0.0.1:1234/v1]: " _lmstudio_url || true
    _lmstudio_url="${_lmstudio_url:-http://127.0.0.1:1234/v1}"
    read -r -p "  Model [qwen/qwen3-8b]: " _lmstudio_model || true
    _lmstudio_model="${_lmstudio_model:-qwen/qwen3-8b}"

    # Write .env using printf '%q' for all user-supplied values so that special
    # characters (including command substitutions like $(...)) are escaped and
    # cannot execute when the file is later sourced by copilot-local.sh.
    _date="$(date +%d/%m/%Y)"
    {
        printf '%s\n' \
            "# GHCPCLI Local  -  user configuration" \
            "# Generated by setup.sh on ${_date}. Re-run setup.sh (after deleting this file) to reconfigure." \
            "# Values here override script defaults but are overridden by CLI flags." \
            ""
        printf 'DEFAULT_BACKEND=%q\n'       "${_backend}"
        printf '\n'
        printf 'DEFAULT_OLLAMA_URL=%q\n'    "${_ollama_url}"
        printf 'DEFAULT_OLLAMA_MODEL=%q\n'  "${_ollama_model}"
        printf '\n'
        printf 'DEFAULT_LLAMACPP_URL=%q\n'   "${_llamacpp_url}"
        printf 'DEFAULT_LLAMACPP_MODEL=%q\n' "${_llamacpp_model}"
        printf '\n'
        printf 'DEFAULT_LMSTUDIO_URL=%q\n'   "${_lmstudio_url}"
        printf 'DEFAULT_LMSTUDIO_MODEL=%q\n' "${_lmstudio_model}"
    } > "$ENV_FILE"
    ok "Written .env"
fi

# ---------------------------------------------------------------------------
# Step 4  -  SearXNG MCP: install Python venv
# ---------------------------------------------------------------------------
if [[ "$SETUP_MCP" == "true" ]]; then
    step "Setting up SearXNG MCP server"

    MCP_DIR="$SCRIPT_DIR/SearXNG-MCP"

    if [[ ! -d "$MCP_DIR" ]]; then
        warn "SearXNG-MCP/ directory not found  -  skipping"
    else
        info "Installing searxng-mcp package..."
        uv sync --project "$MCP_DIR" --quiet
        ok "SearXNG MCP server installed"

        # Create .env from example if not present
        if [[ ! -f "$MCP_DIR/.env" ]]; then
            cp "$MCP_DIR/.env.example" "$MCP_DIR/.env"
            info "Created SearXNG-MCP/.env  -  edit SEARXNG_BASE_URL if needed"
        else
            ok "SearXNG-MCP/.env already exists"
        fi
    fi
fi

# ---------------------------------------------------------------------------
# Step 5  -  SearXNG Docker: .env and secret key
# ---------------------------------------------------------------------------
if [[ "$SETUP_SEARXNG" == "true" ]]; then
    step "Configuring SearXNG Docker stack"

    SEARXNG_DIR="$SCRIPT_DIR/searxng"

    if [[ ! -d "$SEARXNG_DIR" ]]; then
        warn "searxng/ directory not found  -  skipping"
    else
        # Create .env from example if not present
        if [[ ! -f "$SEARXNG_DIR/.env" ]]; then
            cp "$SEARXNG_DIR/.env.example" "$SEARXNG_DIR/.env"
            ok "Created searxng/.env from example"
        else
            ok "searxng/.env already exists"
        fi

        # settings.yml holds a real secret_key, so it is gitignored and generated
        # from settings.yml.example on first run. Create it before the container
        # starts (while the checkout is still owned by the current user).
        SETTINGS="$SEARXNG_DIR/core-config/settings.yml"
        SETTINGS_EXAMPLE="$SEARXNG_DIR/core-config/settings.yml.example"
        if [[ ! -f "$SETTINGS" ]]; then
            if [[ -f "$SETTINGS_EXAMPLE" ]]; then
                cp "$SETTINGS_EXAMPLE" "$SETTINGS"
                ok "Created searxng/core-config/settings.yml from example"
            else
                warn "settings.yml.example not found  -  cannot create settings.yml"
            fi
        fi

        # Inject a fresh secret key if settings.yml still has the placeholder.
        if [[ -f "$SETTINGS" ]] && grep -q 'CHANGE_ME_GENERATE_A_RANDOM_KEY' "$SETTINGS"; then
            if [[ -w "$SETTINGS" ]]; then
                NEW_KEY="$(python3 -c 'import secrets; print(secrets.token_hex(32))')"
                # Use a delimiter that won't appear in the hex key
                sed -i "s|CHANGE_ME_GENERATE_A_RANDOM_KEY|${NEW_KEY}|g" "$SETTINGS"
                ok "Generated and applied a new SearXNG secret key"
            else
                warn "settings.yml is not writable by the current user (Docker may own it)."
                warn "Stop the stack and reclaim it, then re-run setup:"
                warn "  cd searxng && ./manage.sh stop"
                warn "  sudo chown -R \"\$(id -un)\":\"\$(id -gn)\" core-config"
            fi
        else
            ok "SearXNG secret key is already set"
        fi
    fi
fi

# ---------------------------------------------------------------------------
# Step 6  -  Generate .mcp.json from .mcp.json.example with the correct path.
# .mcp.json is gitignored (machine-specific). This step generates it from the
# template and writes the absolute path to start.sh for the current clone.
# ---------------------------------------------------------------------------
step "Generating .mcp.json"

MCP_JSON="$SCRIPT_DIR/.mcp.json"
MCP_EXAMPLE="$SCRIPT_DIR/.mcp.json.example"
MCP_START="$SCRIPT_DIR/SearXNG-MCP/start.sh"

if [[ ! -f "$MCP_EXAMPLE" ]]; then
    warn ".mcp.json.example not found  -  skipping"
elif [[ ! -f "$MCP_START" ]]; then
    warn "SearXNG-MCP/start.sh not found  -  skipping"
else
    sed "s|\"command\": \".*start\.sh\"|\"command\": \"$MCP_START\"|g" \
        "$MCP_EXAMPLE" > "$MCP_JSON"
    ok "Generated .mcp.json with command path: $MCP_START"
fi

# ---------------------------------------------------------------------------
# Done
# ---------------------------------------------------------------------------
printf "\n${C_BOLD}${C_GREEN}Setup complete.${C_RESET}\n\n"
cat <<EOF
Next steps:

  1. Start SearXNG (required for web search):
       cd searxng && ./manage.sh start && cd ..

  2. Start your LLM backend (see README.md  -  Backend Setup):
       Ollama:    ollama serve  (then: ollama pull qwen3.6:35b)
       llama.cpp: llama-server --model /path/to/model.gguf --port 28080
       LM Studio: start the Local Server from the LM Studio UI

  3. Launch Copilot (SearXNG MCP is declared in .mcp.json and managed automatically):
       ./copilot-local.sh --backend ollama   --model qwen3.6:35b
       ./copilot-local.sh --backend llamacpp --model Qwen3.6-35B-A3B-UD-Q4_K_M.gguf
       ./copilot-local.sh --backend lmstudio --model qwen/qwen3-8b

  Run ./copilot-local.sh --help for all options.
EOF
