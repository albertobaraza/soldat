#!/usr/bin/env bash
# Prepares a checkout to run Soldat: checks Docker, creates .env and installs the git hooks.
#
#   bash scripts/setup.sh
#
# Safe to run again: an existing .env is never overwritten.

echo ""
echo "Running script '${BASH_SOURCE[0]}'"

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_DIR"

if ! command -v docker &> /dev/null; then
    echo "  [!!] Docker not found. Install it (https://docs.docker.com/get-docker/), then re-run this script." >&2
    exit 1
fi
echo "  [ok] Docker $(docker --version | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)"

if ! docker compose version &> /dev/null; then
    echo "  [!!] The Docker Compose plugin is missing: everything here runs through 'docker compose'." >&2
    exit 1
fi
echo "  [ok] Docker Compose $(docker compose version --short)"

if ! docker info &> /dev/null; then
    echo "  [!!] Docker is installed but its daemon does not answer. Start Docker, then run './scripts/run.sh'." >&2
fi

if [ -f .env ]; then
    echo "  [ok] .env is already there (left as it is)"
else
    cp .env.example .env
    echo "  [ok] .env created from .env.example: open it to set a player name and the passwords"
fi

if ! command -v gh &> /dev/null; then
    echo "  [!!] GitHub CLI (gh) not found. Only needed to open pull requests from the command line." >&2
fi

if ! command -v shellcheck &> /dev/null; then
    echo "  [!!] shellcheck not found. Only needed for the pre-push hook that lints the scripts (CI runs it anyway)." >&2
fi

if ! command -v node &> /dev/null; then
    echo "  [!!] Node.js not found. Only needed for the smoke test's play check in a browser (CI runs it anyway)." >&2
fi

if command -v pre-commit &> /dev/null; then
    echo "  [ok] pre-commit $(pre-commit --version | grep -oE '[0-9]+\.[0-9]+\.[0-9]+')"
    pre-commit install --install-hooks
    pre-commit install --hook-type pre-push
    echo "  [ok] Pre-commit hooks installed (see .pre-commit-config.yaml): hygiene on commit, checks on push"
else
    echo "  [!!] pre-commit not found; only needed for the file-hygiene and lint git hooks." >&2
    echo "  [!!] Install it (pipx install pre-commit), then run 'pre-commit install && pre-commit install --hook-type pre-push'." >&2
fi

echo ""
echo "  soldat: setup complete"
echo ""
echo "  Start the server and the browser client (the first build downloads the game, a few minutes):"
echo "    ./scripts/run.sh"
echo ""
echo "  Check that a build really works end to end, without touching a running game:"
echo "    ./scripts/test.sh"
echo ""
echo "End of script '${BASH_SOURCE[0]}'"
