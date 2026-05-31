#!/usr/bin/env bash
# =============================================================================
# manage.sh  -  Convenience wrapper around docker compose for the SearXNG stack
#
# Usage: ./manage.sh <command>
# Run ./manage.sh without arguments or with an unknown command to see help.
# =============================================================================
set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

# Abort unless settings.yml exists with a real secret key.
# settings.yml is gitignored and generated from settings.yml.example by setup,
# so a fresh clone has no settings.yml until setup runs. A known/default secret
# key allows session tokens to be forged.
check_secret_key() {
    local settings="$SCRIPT_DIR/core-config/settings.yml"
    if [[ ! -f "$settings" ]]; then
        echo "ERROR: settings.yml not found at:" >&2
        echo "         $settings" >&2
        echo "       It is generated from settings.yml.example on first setup." >&2
        echo "       Run ./setup.sh from the repository root first." >&2
        exit 1
    fi
    if grep -q 'CHANGE_ME_GENERATE_A_RANDOM_KEY' "$settings"; then
        echo "ERROR: settings.yml still contains the default placeholder secret_key." >&2
        echo "       A known secret key allows session tokens to be forged." >&2
        echo "       Generate a new one:" >&2
        echo "         python3 -c \"import secrets; print(secrets.token_hex(32))\"" >&2
        echo "       Then replace CHANGE_ME_GENERATE_A_RANDOM_KEY in:" >&2
        echo "         $settings" >&2
        echo "       Or run: ./setup.sh (which handles this automatically if the file is writable)" >&2
        exit 1
    fi
}

usage() {
    cat >&2 <<EOF
Usage: $(basename "$0") <command>

Commands:
  start       Start SearXNG services (default)
  stop        Stop SearXNG services
  restart     Restart SearXNG services
  logs        Follow container logs (ctrl-c to exit)
  ps          Show running containers
  pull        Pull latest images
  update      Pull latest images and restart
  clean       Stop and remove all data (volumes)
  secret-key  Generate a random secret key
EOF
}

case "${1:-start}" in
    start)
        check_secret_key
        echo "Starting SearXNG..."
        docker compose up -d
        ;;
    stop)
        echo "Stopping SearXNG..."
        docker compose down
        ;;
    restart)
        check_secret_key
        echo "Restarting SearXNG..."
        docker compose down
        docker compose up -d
        ;;
    logs)
        docker compose logs -f core
        ;;
    ps)
        docker compose ps
        ;;
    pull)
        echo "Pulling latest images..."
        docker compose pull
        ;;
    update)
        check_secret_key
        echo "Updating SearXNG..."
        docker compose pull
        docker compose up -d
        ;;
    clean)
        echo "Stopping and removing all data..."
        docker compose down -v
        ;;
    secret-key)
        python3 -c "import secrets; print(secrets.token_hex(32))"
        ;;
    *)
        usage
        exit 1
        ;;
esac
