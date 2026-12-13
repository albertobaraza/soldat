#!/usr/bin/env bash
# Smoke test: builds both images, starts the server and the browser client, and checks that the game is
# really reachable end to end, with no person involved.
#
#   ./scripts/test.sh           build, start, check, and take everything down again (volumes included)
#   ./scripts/test.sh --keep    the same, but leave it running afterwards to look at: http://localhost:3900
#                               (take it down with: docker compose -p soldat-smoke down --volumes)
#   ./scripts/test.sh --play    the play check below is required: without Node.js or a browser the test fails
#                               instead of skipping it. CI runs it this way.
#   ./scripts/test.sh --no-play leave the play check out
#
# It runs as a compose project of its own (soldat-smoke) on ports of its own, so a game started with
# ./scripts/run.sh keeps running untouched beside it. The ports can be moved with SMOKE_WEB_PORT,
# SMOKE_WEB_HTTPS_PORT, SMOKE_GAME_PORT and SMOKE_FILES_PORT. .env is not read: the test runs on the
# defaults of docker-compose.yml, as CI does.
#
# The game only runs while a browser has the page open, so the test stands in for one: it opens the stream's
# WebSocket with curl and holds it, which is all the stream server needs to count a viewer.
#
# What it checks:
#   - the server reports healthy (its UDP game port is bound)
#   - the page answers 200 and carries the "click to play" gate, whose script and stylesheet are served
#   - the stream accepts a viewer (the WebSocket stays open)
#   - with a viewer there, the game client starts inside the client container
#   - the client reaches the server on its own: the server logs its "requesting game"
#   - once the viewer is gone, the game client stops again
#   - the play check (scripts/play/play-test.mjs), in a headless Chrome or Chromium: a browser gets the
#     "Click to play" card and the game's picture, a click locks the pointer to the game, and pressing 1
#     puts the player on Alpha, which the server logs. It needs Node.js and a browser on this machine; where
#     one is missing it is skipped with a note, unless --play asks for it.
#
# Exits 0 when every check passes, 1 otherwise.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_DIR"

KEEP=false
PLAY=auto
for arg in "$@"; do
    case "$arg" in
        --keep) KEEP=true ;;
        --play) PLAY=required ;;
        --no-play) PLAY=no ;;
        *)
            echo "Unknown argument '$arg'. Usage: ${BASH_SOURCE[0]} [--keep] [--play|--no-play]" >&2
            exit 2
            ;;
    esac
done

PROJECT=soldat-smoke
# Its own image names too, so the test never retags the images a running game was built as, and nothing a
# developer's shell has set chooses what is tested: no published image, no extra seat.
export SOLDAT_IMAGES="$PROJECT"
export SOLDAT_VERSION=local
export COMPOSE_PROFILES=""
export WEB_BIND=127.0.0.1
export GAME_BIND=127.0.0.1
export WEB_PORT="${SMOKE_WEB_PORT:-3900}"
export WEB_HTTPS_PORT="${SMOKE_WEB_HTTPS_PORT:-3901}"
export GAME_PORT="${SMOKE_GAME_PORT:-23973}"
export FILES_PORT="${SMOKE_FILES_PORT:-23983}"
# The page must answer without a login, whatever the shell that runs this has set.
export WEB_PASSWORD=""
export GAME_PASSWORD=""
export ADMIN_PASSWORD=""

# --env-file /dev/null: the developer's .env must not change what is tested.
compose() {
    docker compose --env-file /dev/null -f docker-compose.yml -p "$PROJECT" "$@"
}

BASE_URL="http://127.0.0.1:${WEB_PORT}"
START_TIMEOUT=60
JOIN_TIMEOUT=90
STOP_TIMEOUT=60
FAILED=0
VIEWER_PID=""

pass() { echo "  PASS  $1"; }
fail() {
    echo "  FAIL  $1"
    FAILED=1
}

# check "<what>" <command...>: PASS when the command succeeds, FAIL otherwise.
check() {
    local what="$1"
    shift
    if "$@" >/dev/null 2>&1; then pass "$what"; else fail "$what"; fi
}

http_status() {
    curl -s -o /dev/null -w '%{http_code}' --max-time 10 "$1" || true
}

page_has_gate() {
    curl -fsS --max-time 10 "$BASE_URL/" | grep -q 'soldat-gate.js'
}

server_health() {
    local id
    id="$(compose ps -q server)"
    [ -n "$id" ] && docker inspect -f '{{.State.Health.Status}}' "$id"
}

# wait_for <seconds> <command...>: true as soon as the command succeeds, false once the time is up.
wait_for() {
    local limit="$1" waited=0
    shift
    until "$@" >/dev/null 2>&1; do
        [ "$waited" -lt "$limit" ] || return 1
        sleep 3
        waited=$((waited + 3))
    done
}

# A stand-in for a browser tab: the WebSocket handshake of the stream, held open in the background. curl
# speaks no WebSocket frames, and needs none: the server counts a viewer from the handshake until the
# connection closes.
open_viewer() {
    curl -s -o /dev/null -N --http1.1 --max-time 600 \
        -H "Connection: Upgrade" -H "Upgrade: websocket" \
        -H "Sec-WebSocket-Version: 13" -H "Sec-WebSocket-Key: c29sZGF0LXNtb2tlLXRlc3Q=" \
        "$BASE_URL/api/websockets" &
    VIEWER_PID=$!
}

viewer_open() {
    [ -n "$VIEWER_PID" ] && kill -0 "$VIEWER_PID" 2>/dev/null
}

close_viewer() {
    if [ -n "$VIEWER_PID" ]; then
        kill "$VIEWER_PID" 2>/dev/null || true
        wait "$VIEWER_PID" 2>/dev/null || true
        VIEWER_PID=""
    fi
}

game_running() {
    compose exec -T client pgrep -x opensoldat
}

game_stopped() {
    ! game_running
}

client_reached_server() {
    compose logs --no-log-prefix server 2>/dev/null | grep -q 'requesting game'
}

# Why the play check cannot run here, or nothing when it can. playwright-core is installed into
# scripts/play/node_modules the first time (the folder is not committed).
play_check_missing() {
    if ! command -v node &>/dev/null || ! command -v npm &>/dev/null; then
        echo "Node.js is not installed"
    elif [ ! -d scripts/play/node_modules ] && ! npm ci --prefix scripts/play --silent >/dev/null 2>&1; then
        echo "its one dependency could not be installed (npm ci --prefix scripts/play)"
    elif ! node -e 'import("./scripts/play/browser.mjs").then((m) => process.exit(m.browserPath() ? 0 : 1))' \
        >/dev/null 2>&1; then
        echo "no Chrome or Chromium was found (CHROME=/path/to/chrome names one)"
    fi
}

cleanup() {
    local status=$?
    close_viewer
    if [ "$KEEP" = true ]; then
        echo ""
        echo "Left running (--keep): $BASE_URL"
        echo "Take it down with: docker compose -p $PROJECT down --volumes"
    else
        echo ""
        echo "Taking the test project down..."
        compose down --volumes --remove-orphans >/dev/null 2>&1 || true
    fi
    exit "$status"
}
trap cleanup EXIT

if ! command -v docker &>/dev/null || ! docker compose version &>/dev/null; then
    echo "Docker with the Compose plugin is needed to run the smoke test." >&2
    exit 1
fi

echo "Building both images..."
compose build

# A project left over from an interrupted run would hand this one stale volumes.
compose down --volumes --remove-orphans >/dev/null 2>&1 || true

echo ""
echo "Starting the server and the client (project $PROJECT, page on port $WEB_PORT)..."
if ! compose up -d --wait; then
    echo ""
    echo "  FAIL  the containers did not become healthy; their last lines:"
    compose ps || true
    compose logs --tail 40 || true
    exit 1
fi

echo ""
echo "Checks:"
if [ "$(server_health)" = healthy ]; then
    pass "the server is healthy (its game port is bound)"
else
    fail "the server is healthy (its game port is bound)"
fi

if [ "$(http_status "$BASE_URL/")" = 200 ]; then
    pass "the page answers 200 on port $WEB_PORT"
else
    fail "the page answers 200 on port $WEB_PORT"
fi
check "the page carries the click-to-play gate" page_has_gate

for asset in soldat-gate.js soldat-gate.css; do
    if [ "$(http_status "$BASE_URL/$asset")" = 200 ]; then
        pass "/$asset is served"
    else
        fail "/$asset is served"
    fi
done

open_viewer
sleep 3
check "the stream accepts a viewer (its WebSocket stays open)" viewer_open

if wait_for "$START_TIMEOUT" game_running; then
    pass "with a viewer there, the game client starts in the client container"
else
    fail "with a viewer there, the game client starts in the client container (not within ${START_TIMEOUT}s)"
fi

if wait_for "$JOIN_TIMEOUT" client_reached_server; then
    pass "the client reached the server on its own (\"requesting game\" in the server log)"
else
    fail "the client reached the server on its own (no \"requesting game\" within ${JOIN_TIMEOUT}s)"
fi

close_viewer
if wait_for "$STOP_TIMEOUT" game_stopped; then
    pass "once the viewer is gone, the game client stops"
else
    fail "once the viewer is gone, the game client stops (still running after ${STOP_TIMEOUT}s)"
fi

if [ "$PLAY" != no ]; then
    MISSING="$(play_check_missing)"
    if [ -z "$MISSING" ]; then
        # JOINED_CMD: true once the server's log says the browser's player is on Alpha.
        JOINED_CMD="docker compose --env-file /dev/null -f docker-compose.yml -p $PROJECT logs --no-log-prefix server 2>/dev/null | grep -q 'has joined alpha team'" \
            node scripts/play/play-test.mjs "$BASE_URL/" || FAILED=1
    elif [ "$PLAY" = required ]; then
        fail "the play check in a browser (--play): $MISSING"
    else
        echo "  SKIP  the play check in a browser: $MISSING. CI runs it."
    fi
fi

echo ""
if [ "$FAILED" -ne 0 ]; then
    echo "SMOKE TEST FAILED. The last lines of each service:"
    compose logs --tail 40 || true
    exit 1
fi
echo "SMOKE TEST PASSED"
