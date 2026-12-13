# syntax=docker/dockerfile:1

# One OpenSoldat release provides both halves of the game, so the server and the
# browser client are always the same build and always speak the same protocol.
ARG OPENSOLDAT_URL=https://github.com/opensoldat/opensoldat/releases/download/continuous/OpenSoldat-linux-x64-1.8.0.zip
ARG OPENSOLDAT_SHA256=bf1fa17c770839700b15f3d02ec294c1130e283e842bc5a77ada1afc35b00fcc

# ---------------------------------------------------------------------------
# Stage 1: download and unpack the game once
# ---------------------------------------------------------------------------
FROM debian:trixie-slim AS game
ARG OPENSOLDAT_URL
ARG OPENSOLDAT_SHA256
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl unzip \
    && rm -rf /var/lib/apt/lists/*
# The release tag is a moving one, so the checksum is what pins the build.
RUN curl -fsSL --retry 3 -o /tmp/opensoldat.zip "${OPENSOLDAT_URL}" \
    && echo "${OPENSOLDAT_SHA256}  /tmp/opensoldat.zip" | sha256sum -c - \
    && unzip -q /tmp/opensoldat.zip 'OpenSoldat-linux-x64/resources/opensoldat/*' -d /tmp/unpack \
    && mv /tmp/unpack/OpenSoldat-linux-x64/resources/opensoldat /game \
    && chmod 0755 /game/opensoldat /game/opensoldatserver \
    && rm -rf /tmp/opensoldat.zip /tmp/unpack
# The server needs only its binary, five libraries and the asset archive.
RUN mkdir /game-server \
    && cp -a /game/opensoldatserver /game/soldat.smod \
             /game/libGameNetworkingSockets.so /game/libcrypto.so.3 \
             /game/libphysfs.so.1 /game/libprotobuf.so.23 /game/libstb.so \
             /game-server/

# ---------------------------------------------------------------------------
# Target: server — the dedicated game server
# ---------------------------------------------------------------------------
FROM debian:trixie-slim AS server
RUN useradd --system --uid 1000 --home-dir /data --shell /usr/sbin/nologin soldat \
    && mkdir -p /data \
    && chown soldat:soldat /data
COPY --from=game /game-server/ /opt/soldat/
COPY --chmod=0755 server/entrypoint.sh /usr/local/bin/soldat-server
COPY THIRD-PARTY.md /opt/soldat/THIRD-PARTY.md
# /data holds everything the server writes: configs, logs, bans, downloaded maps.
VOLUME /data
EXPOSE 23073/udp 23073/tcp 23083/tcp
USER soldat
WORKDIR /data
# The game socket is UDP, so "is it up" means "is that port bound".
HEALTHCHECK --interval=5s --timeout=3s --start-period=20s --retries=5 \
    CMD ["/usr/local/bin/soldat-server", "healthcheck"]
ENTRYPOINT ["/usr/local/bin/soldat-server"]

# ---------------------------------------------------------------------------
# Target: client — the game client, streamed to a browser tab
# ---------------------------------------------------------------------------
# Pinned by digest: the tag moves, the base changes often and without release
# notes, and this stage edits its web page. Dependabot proposes the new digest.
FROM ghcr.io/linuxserver/baseimage-selkies:debiantrixie@sha256:eb20152fcf002a3dcbe1af86277b42af9c03d6fad31d03666dac63ec793b4103 AS client
COPY --from=game /game/ /opt/soldat/
COPY client/root/ /
COPY THIRD-PARTY.md /opt/soldat/THIRD-PARTY.md
# Add the "click to play" gate to the stream client's page. The build fails
# loudly if a new base image moves the page, rather than shipping without it.
RUN chmod 0755 /usr/local/bin/soldat-client /defaults/autostart \
        /etc/s6-overlay/s6-rc.d/svc-soldat-log/run \
    && grep -q '</body>' /usr/share/selkies/web/index.html \
    && sed -i 's#</body>#<link rel="stylesheet" href="soldat-gate.css"><script src="soldat-gate.js" defer></script></body>#' \
        /usr/share/selkies/web/index.html \
    && grep -q 'soldat-gate.js' /usr/share/selkies/web/index.html
# The stream server tells the launcher when a browser arrives and when the last
# one leaves, so the game only burns CPU while somebody is watching.
ENV TITLE="Soldat" \
    SELKIES_WEB_ROOT=/usr/share/selkies/web \
    SELKIES_RUN_AFTER_CONNECT="/usr/local/bin/soldat-client viewer-on" \
    SELKIES_RUN_AFTER_DISCONNECT="/usr/local/bin/soldat-client viewer-off"
EXPOSE 3000 3001
VOLUME /config
# Healthy means the page is being served with the gate in it.
HEALTHCHECK --interval=5s --timeout=3s --start-period=40s --retries=5 \
    CMD ["/usr/local/bin/soldat-client", "healthcheck"]
