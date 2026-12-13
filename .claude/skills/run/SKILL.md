---
name: run
description: "Launch and drive this repo's game: an OpenSoldat dedicated server plus the game client streamed to a browser tab, both in Docker (./scripts/run.sh, http://localhost:3000). Use when asked to run, start, test or screenshot the game, or to confirm for real that a change works (the page loads, the client joins the server, mouse and keyboard reach the game)."
---

Two containers (`docker-compose.yml`): `server`, the dedicated server with bots, and `client`, the game client on a
virtual screen that [Selkies](https://github.com/selkies-project/selkies) streams to the browser. The page is the
stream plus this repo's "Click to play" gate (`client/root/usr/share/selkies/web/soldat-gate.js`). `client2` to
`client4` are more seats of the same kind, started by `COMPOSE_PROFILES=seat2,...` on ports 3010, 3020, 3030.

## Modes

```bash
./scripts/setup.sh          # once: Docker, .env from .env.example, git hooks
./scripts/run.sh            # build, start, wait until healthy → http://localhost:3000
./scripts/run.sh status     # the containers, and whether a player is connected
./scripts/run.sh logs [server|client]
./scripts/run.sh down       # stop; the volumes are kept
./scripts/run.sh reset --yes   # stop and delete the volumes (needed after changing client/root/defaults/autostart)
./scripts/test.sh --play    # the smoke test CI runs, browser play check included: its own project name, ports and
                            # image names, so it never touches a running game
```

`run.sh up` returns once the containers are healthy (the first build downloads a 2 GB base image and the 200 MB
game). Healthy means the server's UDP port is bound and the page is served; **the game client itself only starts when
a browser opens the page**, and stops about 15 seconds after the last one leaves.

## What "working" looks like

- `docker compose logs server`: `<ip>:<port>|00000000000 requesting game...` when the client connects (a few seconds
  after the page opens), then `<name> joining game` and `<name> has joined alpha team.` once a team is picked.
- `docker compose logs client`: among the stream server's lines, the launcher's, which start with a time: what it
  did and why (joining, back on which team, nobody watching, rejoining after an idle kick). The same lines are in
  `/config/soldat/logs/launcher.log` in the container.
- The page: the gate over a live picture of the map with the "Select Team" menu, or straight in the game on the
  team the player was last on.

## Driving it

`scripts/play/` holds the browser side: `play-test.mjs` is the smoke test's play check, and `drive.mjs` runs any
steps you give it (headless, through `playwright-core`; `npm ci --prefix scripts/play` once). Both use a Chrome or
Chromium already on the machine: `CHROME=/path`, one on the `PATH`, or one in `~/.cache/ms-playwright`.

```bash
STEPS='play;wait:600;key:1;wait:2500;key:3;wait:3000;shot:spawned;kdown:d;wait:1500;kup:d;down:left;wait:1000;up:left;shot:fired;info' \
  node scripts/play/drive.mjs http://localhost:3000/ /path/to/screenshots
```

That clicks the gate (which locks the pointer), joins Alpha (`1`), takes the Ak-74 (`3`), walks and fires.

- **The mouse is relative.** Once the pointer is locked the game moves its own cursor by the mouse's *movement*,
  times `cl_sensitivity` (0.8) times the render scale (window height / 480, so 1.5 at 720p): moving the mouse 100 px
  moves the game cursor 120 px. The cursor keeps its position between page loads while the game keeps running, so
  compute from where it was, or use the keyboard for menus (`1`/`2`/`5` pick a team, digits pick a weapon).
- **Without pointer lock nothing sensible reaches the game's cursor.** The gate exists for that; a test that skips it
  (Ctrl+Shift+click is the stream client's own shortcut) is not testing what a player does.
- Pointer lock, fullscreen and the stream all work in headless Chromium. `info` prints the lock, the video size and
  whether the gate shows. In Firefox the picture is drawn on a canvas, so the video size reads 0 there.
- Sound: `docker compose exec -u abc client bash -c 'XDG_RUNTIME_DIR=/config/.XDG pactl list short sink-inputs'`
  lists the game's stream while it runs.

## Gotchas

- **The team is remembered.** A second visit skips the team menu and lands on the last team
  (`/config/soldat/last-team` in the seat's volume), so a script that presses `1` at the menu picks a *weapon*
  instead. For a known start, with the page closed,
  `docker compose exec -u abc client sh -c 'rm -f /config/soldat/last-team /config/soldat/logs/consolelog-*.txt'`
  (the team is read from the game's console log), or run with `REJOIN_TEAM=false`.
- **Idle kick.** A player on a team who does not move the mouse for 3 minutes is kicked by the game; the launcher
  notices within about 20 seconds and rejoins, this time at "Select Team". A long test must keep moving.
- **Nobody on a team means a paused server** (`sv_pauseonidle`): the world stands still behind the team menu and the
  map never changes. Map changes come every `sv_timelimit` ticks (10 minutes by default) of *played* time. To see
  one quickly, set `sv_timelimit` to `5400` in a `docker-compose.override.yml` and join a team.
- **`/config` remembers.** `client/root/defaults/autostart` is copied into the `soldat_client` volume on first run
  only; `reset --yes` after changing it. Everything else in `client/root/` takes effect on a rebuild.
- **Plain HTTP only works on localhost.** The stream needs a secure context: from another machine use
  `https://<host>:3001` (self-signed certificate) with `WEB_BIND=0.0.0.0`.
- **No GPU here.** The game renders on the CPU (about 1.5 cores at 1280×720 while playing, plus about half a core for
  the encoder), which is why it only runs while watched.
- The server's log is live only because the service has `tty: true`; without it the lines arrive minutes late.
