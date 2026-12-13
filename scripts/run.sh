#!/usr/bin/env bash
# Runs Soldat locally, always containerized, via docker-compose.yml: the dedicated server and the
# browser client that joins it.
#
#   ./scripts/run.sh            builds both images when they are stale, starts the server and the client in the
#   ./scripts/run.sh up         background, waits until both are healthy, and prints the address to open. The first
#                               build downloads the game and the streaming base image: a few minutes.
#   ./scripts/run.sh down       stops and removes the containers. The volumes (server data, player settings) stay.
#   ./scripts/run.sh restart    down, then up: the way to apply a change to .env, docker-compose.yml or mapslist.txt.
#   ./scripts/run.sh logs       follows the logs of both services; name one to follow it alone:
#                               ./scripts/run.sh logs server   (or client). Ctrl+C stops following, not the game.
#   ./scripts/run.sh status     which containers are up and healthy, and whether a person is on the server.
#   ./scripts/run.sh reset --yes   down, and the volumes deleted: the server's configs, logs and bans, and the
#                               client's settings and certificate. Asks for --yes because it cannot be undone.
#
# Settings come from .env (see .env.example) and docker-compose.yml. The page is http://localhost:3000 unless
# WEB_PORT says otherwise; every extra seat named in COMPOSE_PROFILES has a page of its own.
#
# PREBUILT=true (in .env or the environment) starts the images this repository publishes for its version
# instead of building them: nothing is downloaded from OpenSoldat, and the first start is a pull. The images
# are ghcr.io/<owner>/<repo>-server and -client, worked out from the git remote; SOLDAT_IMAGES names another
# place, SOLDAT_VERSION another version.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_DIR"

if [ -f .env ]; then
    # shellcheck disable=SC1091
    set -a && source .env && set +a
fi

MODE="${1:-up}"

require_docker() {
    if ! command -v docker &>/dev/null; then
        echo "Docker not found. Install it: https://docs.docker.com/get-docker/" >&2
        exit 1
    fi
    if ! docker compose version &>/dev/null; then
        echo "The Docker Compose plugin is missing. Install it: https://docs.docker.com/compose/install/" >&2
        exit 1
    fi
}

# Every seat, running or not: `down`, `status` and `logs` must also reach a seat whose profile has since been
# taken out of COMPOSE_PROFILES.
SEATS=(client client2 client3 client4)
all_seats() {
    docker compose --profile '*' "$@"
}

# ghcr.io/<owner>/<repo>, in lower case as the registry wants it, from this clone's origin on GitHub.
published_images() {
    local url path
    url="$(git config --get remote.origin.url 2>/dev/null || true)"
    case "$url" in
        *github.com[:/]*) path="${url#*github.com[:/]}" ;;
        *) return 1 ;;
    esac
    path="${path%.git}"
    printf 'ghcr.io/%s\n' "${path,,}"
}

# Points docker-compose.yml at the published images of this version and pulls them.
use_prebuilt() {
    if [ -z "${SOLDAT_IMAGES:-}" ]; then
        if ! SOLDAT_IMAGES="$(published_images)"; then
            echo "PREBUILT=true, but this folder has no GitHub origin to tell where the images are published." >&2
            echo "Set SOLDAT_IMAGES (for example ghcr.io/<owner>/soldat) in .env, or take PREBUILT out to build." >&2
            exit 1
        fi
    fi
    export SOLDAT_IMAGES
    export SOLDAT_VERSION="${SOLDAT_VERSION:-$(tr -d '[:space:]' < VERSION)}"
    echo "Pulling ${SOLDAT_IMAGES}-server and ${SOLDAT_IMAGES}-client, version ${SOLDAT_VERSION}..."
    if ! docker compose pull; then
        echo "" >&2
        echo "The published images of version ${SOLDAT_VERSION} could not be pulled: that version has no release" >&2
        echo "yet, or its packages are private (then 'docker login ghcr.io' first)." >&2
        echo "Take PREBUILT out of .env to build the images here instead." >&2
        exit 1
    fi
}

start() {
    if [ "${PREBUILT:-false}" = true ]; then
        use_prebuilt
        echo "Starting the server and the browser client..."
        docker compose up -d --no-build --wait
    else
        echo "Starting the server and the browser client (the first build takes a few minutes)..."
        docker compose up -d --build --wait
    fi
    echo ""
    local seat port
    for seat in "${SEATS[@]}"; do
        port="$(all_seats port "$seat" 3000 2>/dev/null | sed 's/.*://' || true)"
        [ -n "$port" ] || continue
        if [ "$seat" = client ]; then
            echo "  Soldat is running: http://localhost:${port}"
        else
            echo "  Another seat:      http://localhost:${port}"
        fi
    done
    echo "  Open it, click to play, pick a team with 1 or 2. Esc frees the mouse; './scripts/run.sh down' stops it."
}

# The people on the server, one name per line, read from the server's log. Only a person goes through "joining
# game" (a bot never does), and from then on the last thing said about that name tells whether they are still
# there: a team change says "has left" and then "has joined", a quit or a timeout ends on the leaving line.
players_online() {
    docker compose logs --no-log-prefix server 2>/dev/null | awk '
        /Dedicated Server initializing/ { delete human; delete online; next }
        / joining game \(/ {
            name = $0
            sub(/ joining game \(.*/, "", name)
            human[name] = 1
            online[name] = 1
            next
        }
        {
            for (name in human) {
                if (index($0, name " has joined ") == 1) {
                    online[name] = 1
                } else if (index($0, name " has left ") == 1 || index($0, name " has been kicked") == 1 ||
                           index($0, name " could not respond") == 1) {
                    online[name] = 0
                }
            }
        }
        END { for (name in online) if (online[name]) print name }
    '
}

case "$MODE" in
    up)
        require_docker
        start
        ;;
    down)
        require_docker
        all_seats down --remove-orphans
        ;;
    restart)
        require_docker
        all_seats down --remove-orphans
        start
        ;;
    logs)
        require_docker
        shift
        exec docker compose --profile '*' logs -f --tail 100 "$@"
        ;;
    status)
        require_docker
        all_seats ps
        echo ""
        if [ -z "$(docker compose ps -q server 2>/dev/null)" ]; then
            echo "The server is not running. Start it with './scripts/run.sh'."
        else
            PLAYERS="$(players_online)"
            if [ -n "$PLAYERS" ]; then
                echo "On the server: $(printf '%s' "$PLAYERS" | paste -sd, - | sed 's/,/, /g')"
            else
                echo "No player is on the server (a browser tab counts once it has picked a team)."
            fi
        fi
        ;;
    reset)
        require_docker
        if [ "${2:-}" != "--yes" ]; then
            echo "reset deletes the volumes: the server's configs, logs and bans, and each seat's settings." >&2
            echo "Run './scripts/run.sh reset --yes' to go ahead." >&2
            exit 2
        fi
        all_seats down --remove-orphans --volumes
        echo "The containers and their volumes are gone. './scripts/run.sh' starts from scratch."
        ;;
    *)
        echo "Unknown mode '$MODE'. Use up, down, restart, logs [server|client], status or reset --yes." >&2
        exit 2
        ;;
esac
