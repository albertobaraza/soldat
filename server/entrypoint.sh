#!/usr/bin/env bash
# Starts the OpenSoldat dedicated server.
#
# Every environment variable whose name is a server setting (sv_*, net_*,
# bots_*, sc_*, fileserver_*, log_*, ac_*, demo_*) is written to server.cfg, so
# docker-compose.yml is the single place the server is configured.
set -euo pipefail

GAME_DIR=/opt/soldat
DATA_DIR=/data
MAPSLIST=/soldat/mapslist.txt
SETTING_PATTERN='^(sv|net|bots|sc|fileserver|log|ac|demo)_[a-z0-9_]+='

# Docker's healthcheck: the game port is UDP, so check that it is bound.
if [ "${1:-}" = "healthcheck" ]; then
  port_hex=$(printf '%04X' "${net_port:-23073}")
  grep -qs ":${port_hex} " /proc/net/udp /proc/net/udp6
  exit $?
fi

mkdir -p "${DATA_DIR}/configs"

# server.cfg is rebuilt on every start so a removed variable really goes away.
{
  echo "// Generated from environment variables on every start. Do not edit:"
  echo "// change docker-compose.yml or .env instead."
  while IFS= read -r line; do
    name="${line%%=*}"
    value="${line#*=}"
    # An empty value means "leave the game's default alone".
    [ -n "${value}" ] || continue
    # The config parser treats "" inside a quoted value as a literal quote.
    printf '%s "%s"\n' "${name}" "${value//\"/\"\"}"
  done < <(env | grep -E "${SETTING_PATTERN}" | sort)
} > "${DATA_DIR}/configs/server.cfg"

# The map rotation is mounted from the repository; the server gets a private
# copy so admin commands like /addmap never write back into the checkout.
if [ -f "${MAPSLIST}" ]; then
  cp "${MAPSLIST}" "${DATA_DIR}/configs/mapslist.txt"
fi

if [ -z "${sv_adminpassword:-}" ]; then
  echo "[soldat-server] No ADMIN_PASSWORD set: the remote admin console stays disabled."
fi

cd "${DATA_DIR}"
exec "${GAME_DIR}/opensoldatserver" \
  -fs_basepath "${GAME_DIR}" \
  -fs_userpath "${DATA_DIR}" \
  "$@"
