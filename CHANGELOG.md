# Changelog

All notable changes to this project will be documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-12-13

### Added

- The game is playable in a browser. A second container runs the game client and streams it, with sound, to
  `http://localhost:3000`; it joins the server on its own, so `docker compose up` followed by opening the page is the
  whole path to a match.
- A "Click to play" page over the stream: one click captures the mouse (the game aims with relative movement, which a
  browser only gives a page that holds the pointer), a second button plays fullscreen, and the controls are listed.
- Bots on both teams by default (`BOTS_ALPHA`, `BOTS_BRAVO`, `BOTS_DIFFICULTY`), so a single player has a match.
- The client rejoins by itself after an idle kick, a lost connection or a server restart, and stops rendering when no
  browser is watching.
- Coming back to the page puts the player on the team they were last on, without the team menu (`REJOIN_TEAM`).
  After an idle kick the game waits at the team menu instead, so an open tab does not keep an idle soldier in play.
- Up to three more browser seats on the same server, each with its own page: `COMPOSE_PROFILES=seat2,seat3,seat4`.
- Each release publishes its two images to the GitHub Container Registry, and `PREBUILT=true` starts those instead
  of building, so a version stays runnable whatever happens to the OpenSoldat download.
- Optional login for the page (`WEB_USER`, `WEB_PASSWORD`) and a choice of where it listens (`WEB_BIND`); it is
  reachable from this machine only unless that is changed.
- Health checks on both containers, so `docker compose up --wait` returns when the game is ready.
- A license: the repository is under the MIT license, the same as OpenSoldat.
- `docker compose logs client` shows what the game client is doing: joining, waiting for a browser, rejoining.
- `scripts/`: `setup.sh`, `run.sh` and `test.sh` (a smoke test of the whole stack, which also plays through a
  headless browser: it clicks the page and joins a team), with CI running the same test on every pull request.

### Changed

- **The game is now [OpenSoldat](https://github.com/opensoldat/opensoldat) 1.8 instead of Soldat 1.7.1**, because it
  is the build with a Linux client, and server and client must be the same build. Soldat 1.7.1 clients (Steam
  included) can no longer join; OpenSoldat 1.8 clients can.
- Server settings are OpenSoldat's own names, passed through from `docker-compose.yml` (`sv_gamemode`,
  `bots_random_alpha`, ...) in place of the `SOLDAT_INI_<SECTION>_<Key>` variables.
- The default map rotation is eight Capture the Flag maps instead of one.
- The game ports (23073, 23083) listen on this machine only by default, like the page. `GAME_BIND=0.0.0.0` opens the
  server to people joining from other machines with the game itself.

### Fixed

- The image builds again: it was based on Debian 11, whose package repositories are gone.
- What the server writes now survives a restart: the old compose file declared none of the volumes the docs
  promised, so logs and bans were lost with the container. `soldat_data` holds the server's configs, logs, bans and
  downloaded maps, and `soldat_client` the player's settings.

### Removed

- The 32-bit `soldatserver` binary kept in the repository, which the image never used.
