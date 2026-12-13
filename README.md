# Soldat in a browser tab

[![Soldat, streamed from a container and played in a browser tab](docs/playing.jpg)](docs/playing.jpg)

[Soldat](https://soldat.pl) is a fast 2D multiplayer shooter. This repository runs it from Docker alone: one command
starts a dedicated server with bots and the real game client beside it, and the game is played in a browser tab at
`http://localhost:3000`. Nothing is installed on the machine but Docker, and nothing is set up in the game: the
client joins the server by itself.

The game is [OpenSoldat](https://github.com/opensoldat/opensoldat) 1.8, the open-source continuation of Soldat.
Its picture and sound are streamed to the page by [Selkies](https://github.com/selkies-project/selkies), and the
mouse and keyboard go back the same way.

## Requirements

- [Docker](https://docs.docker.com/get-docker/) with the Compose plugin.
- A current desktop browser with a mouse and a keyboard. It was tried in Chromium and Firefox; the stream needs
  WebCodecs, which Chrome, Edge and recent Firefox have.
- About two free CPU cores while somebody plays: the game draws without a graphics card, and its picture is encoded
  on the CPU too. Nothing is drawn or encoded while nobody has the page open.
- About 3 GB of disk for the two images. The first build downloads them and takes a few minutes.

## Quick start

```bash
bash scripts/setup.sh   # checks Docker, makes .env from .env.example, installs the git hooks
./scripts/run.sh        # builds, starts both containers, waits until they are ready
```

Then open **<http://localhost:3000>**.

Without the scripts it is the same thing by hand: `docker compose up -d --build`, and the page is ready when
`docker compose ps` shows both containers as healthy.

Once a version of this repository has been released, its two images are published too, and `PREBUILT=true` in
`.env` makes `./scripts/run.sh` pull them instead of building: nothing is then downloaded from OpenSoldat, and the
first start is a pull. See [Published images](#published-images).

## Playing

![The "Click to play" page](docs/gate.jpg)

1. The page opens on a **Click to play** card over the game. Click it: the browser hands the mouse to the game, which
   is what lets you aim. **Play fullscreen** does the same in fullscreen.
2. Press `1` or `2` to pick a team, then a number to pick a weapon. You spawn among the bots.
3. `Esc` gives the mouse back to the browser and the card returns; click it to go on. In fullscreen, hold `Esc` to
   leave: a short press goes to the game.

| Key | Action | Key | Action |
| --- | --- | --- | --- |
| `A` `D` | Move | `W` | Jump |
| `S` | Crouch | `X` | Prone |
| Mouse | Aim | Left click | Fire |
| Right click | Jet boots | `E` | Grenade |
| `Q` | Switch weapon | `R` | Reload |
| `F` | Drop weapon | `Space` | Throw flag |
| `Tab` | Weapons menu | `F1` | Scoreboard |
| `T` | Chat | | |

The game only runs while the page is open. Closing the tab takes your soldier off the server about twenty seconds
later, and opening it again puts you back on the team you were on, straight at the weapons menu
(`REJOIN_TEAM=false` asks every time). The game removes a player whose mouse has not moved for three minutes; when
that happens the page rejoins by itself in about twenty seconds and waits at the team menu, so a tab left open does
not keep an idle soldier on a team.

To change team, play fullscreen and press `Esc`: the game's own menu has "Change team". Outside fullscreen the
browser keeps `Esc` for itself.

## Settings

Everything is optional: with an empty `.env` the game starts with bots, on this machine only. Change `.env`, then
`./scripts/run.sh restart`.

| Variable | Default | What it does |
| --- | --- | --- |
| `SERVER_NAME` | `Soldat Server` | The server's name, as players see it |
| `GREETING` | `Welcome` | The message shown to a player who joins |
| `GAME_PASSWORD` | empty | Password to join the server. Empty: no password |
| `ADMIN_PASSWORD` | empty | Password of the remote admin console (TCP 23073). Empty: the console is off |
| `BOTS_ALPHA`, `BOTS_BRAVO` | `2`, `3` | Bots on each team |
| `BOTS_DIFFICULTY` | `100` | The game's own scale, where lower is harder: `300` stupid, `200` poor, `100` normal, `50` hard, `10` impossible |
| `GAME_BIND` | `127.0.0.1` | The address the server listens on for people joining with the game itself. See [More players](#more-players) |
| `GAME_PORT`, `FILES_PORT` | `23073`, `23083` | Host ports for the game and for map downloads |
| `PLAYER_NAME` | `Soldier` | Your name in the game |
| `REJOIN_TEAM` | `true` | Coming back to the page puts you on the team you were last on. `false`: the team menu every time |
| `GAME_WIDTH`, `GAME_HEIGHT` | `1280`, `720` | The size the game draws at. The browser scales it to the window; a larger size costs more CPU |
| `WEB_BIND` | `127.0.0.1` | The address the page listens on. See [Playing from another device](#playing-from-another-device) |
| `WEB_PORT`, `WEB_HTTPS_PORT` | `3000`, `3001` | Host ports of the page, over HTTP and HTTPS |
| `WEB_USER`, `WEB_PASSWORD` | `soldat`, empty | Login for the page. Empty password: no login |
| `TZ` | `Etc/UTC` | Time zone of the logs |
| `COMPOSE_PROFILES` | empty | Extra browser seats: `seat2`, `seat3`, `seat4`, comma-separated. See [More players](#more-players) |
| `PREBUILT` | `false` | `true`: `./scripts/run.sh` pulls the published images instead of building. See [Published images](#published-images) |

### Game rules

Every other setting of the game is set in [docker-compose.yml](docker-compose.yml), under the service's
`environment`, **by the game's own name**. On the server any variable starting with `sv_`, `net_`, `bots_`, `sc_`,
`fileserver_`, `log_`, `ac_` or `demo_` is written to the server's config on every start; on the client the same
goes for `cl_`, `r_`, `ui_`, `snd_`, `font_` and `demo_`. For example:

```yaml
services:
  server:
    environment:
      sv_gamemode: "0"        # 0 deathmatch, 1 pointmatch, 2 teammatch, 3 capture the flag (default),
                              # 4 rambomatch, 5 infiltration, 6 hold the flag
      sv_timelimit: "36000"   # length of a round, in ticks: 60 a second, so this is 10 minutes
      sv_friendlyfire: "1"
  client:
    environment:
      cl_sensitivity: "0.6"   # mouse speed, from 0 to 1
      snd_volume: "40"
```

The full list, with defaults and descriptions, is OpenSoldat's
[`shared/Cvar.pas`](https://github.com/opensoldat/opensoldat/blob/develop/shared/Cvar.pas).

### Maps

[mapslist.txt](mapslist.txt) is the rotation: one map name per line, without extension, played in order. The maps
that come with the game are listed below. Keep the maps in step with the game mode: `ctf_` maps for capture the
flag, `inf_` for infiltration, `htf_` for hold the flag, the others for the deathmatch modes.

<details>
<summary>The 99 maps that come with the game</summary>

- **Deathmatch, pointmatch, teammatch, rambomatch:** Aero, Airpirates, Arena, Arena2, Arena3, Bigfalls, Blox, Bridge,
  Bunker, Cambodia, CrackedBoot, Daybreak, DesertWind, Factory, Flashback, HH, Island2k5, Jungle, Krab, Lagrange,
  Leaf, MrSnowman, RR, RatCave, Rok, Shau, Tropiccave, Unlim, Veoto
- **Capture the flag:** ctf_Aftermath, ctf_Amnesia, ctf_Ash, ctf_B2b, ctf_Blade, ctf_Campeche, ctf_Cobra,
  ctf_Crucifix, ctf_Death, ctf_Division, ctf_Dropdown, ctf_Equinox, ctf_Guardian, ctf_Hormone, ctf_IceBeam,
  ctf_Kampf, ctf_Lanubya, ctf_Laos, ctf_MFM, ctf_Maya, ctf_Mayapan, ctf_Nuubia, ctf_Raspberry, ctf_Rotten,
  ctf_Ruins, ctf_Run, ctf_Scorpion, ctf_Snakebite, ctf_Steel, ctf_Triumph, ctf_Viet, ctf_Voland, ctf_Wretch, ctf_X
- **Hold the flag:** htf_Arch, htf_Baire, htf_Boxed, htf_Desert, htf_Dorothy, htf_Dusk, htf_Erbium, htf_Feast,
  htf_Mossy, htf_Muygen, htf_Niall, htf_Nuclear, htf_Prison, htf_Rubik, htf_Star, htf_Tower, htf_Void, htf_Vortex,
  htf_Zajacz
- **Infiltration:** inf_Abel, inf_April, inf_Argy, inf_Belltower, inf_Biologic, inf_Changeling, inf_Flute,
  inf_Fortress, inf_Industrial, inf_Messner, inf_Moonshine, inf_Motheaten, inf_Outpost, inf_Rescue, inf_Rise,
  inf_Warehouse, inf_Warlock

</details>

## Playing from another device

Out of the box the page answers on this machine only and has no login. To reach it from another computer on your
network, set in `.env`:

```bash
WEB_BIND=0.0.0.0
WEB_PASSWORD=something-long
```

run `./scripts/run.sh restart`, and open **`https://<this machine's address>:3001`**. It has to be the HTTPS port:
browsers only allow the video stream on a secure page, and plain HTTP counts as secure on `localhost` alone. The
certificate is one the container makes for itself, so the browser warns once before letting you through.

Do not put the page on a network without `WEB_PASSWORD`: whoever opens it plays as you. For the open internet, put
it behind a reverse proxy with a real certificate instead of publishing the port.

## More players

The page is **one seat**: it shows one game, for one player at a time. More players join the same server in either
of two ways.

**More browser seats.** `COMPOSE_PROFILES=seat2` in `.env` (or `seat2,seat3,seat4`), then
`./scripts/run.sh restart`, starts one more game client per seat, each with a page of its own:

| Seat | Page | HTTPS | Name in the game |
| --- | --- | --- | --- |
| first | `3000` | `3001` | `PLAYER_NAME` |
| `seat2` | `3010` | `3011` | `SEAT2_NAME` (`Soldier2`) |
| `seat3` | `3020` | `3021` | `SEAT3_NAME` (`Soldier3`) |
| `seat4` | `3030` | `3031` | `SEAT4_NAME` (`Soldier4`) |

The ports can be moved with `SEAT2_PORT`, `SEAT2_HTTPS_PORT` and so on. Every seat listens where `WEB_BIND` says and
asks for the same login. Each one costs its two CPU cores while somebody plays on it, and nothing while its page is
closed.

**The game itself.** Anyone with [OpenSoldat 1.8](https://github.com/opensoldat/opensoldat/releases) installed can
join the server directly. On this machine that works out of the box, at `127.0.0.1:23073`. For other machines set
`GAME_BIND=0.0.0.0` in `.env` (and `GAME_PASSWORD`, unless the server is meant to be open to whoever can reach it),
restart, and they join `<this machine's address>:23073` (UDP; `23083` TCP is for map downloads). It must be the same
build the server runs, the one pinned in the [Dockerfile](Dockerfile). Clients of Soldat 1.7 cannot join.

## Published images

Every release of this repository publishes the two images it was tested with to the GitHub Container Registry, as
`ghcr.io/<owner>/<repository>-server` and `-client`, tagged with the version and `latest`. With `PREBUILT=true` in
`.env`, `./scripts/run.sh` pulls the images of the version in [VERSION](VERSION) and starts those, building nothing.
That is quicker, and it keeps working if the OpenSoldat download the `Dockerfile` pins is ever replaced upstream.

`./scripts/run.sh` works out the registry path from the clone's GitHub origin; `SOLDAT_IMAGES` (for example
`ghcr.io/someone/soldat`) and `SOLDAT_VERSION` name another. By hand it is
`SOLDAT_IMAGES=… SOLDAT_VERSION=… docker compose pull`, then `docker compose up -d --no-build`.

It needs a release to exist: until the first one, or when the pull fails, leave `PREBUILT` off and the images are
built here.

## Commands

```bash
./scripts/run.sh                 # build what is stale, start, wait until ready
./scripts/run.sh status          # which containers are up, and who is on the server
./scripts/run.sh logs            # follow the logs; add "server" or "client" for one
./scripts/run.sh restart         # apply a change to .env, docker-compose.yml or mapslist.txt
./scripts/run.sh down            # stop; settings and logs are kept
./scripts/run.sh reset --yes     # stop and delete the volumes
./scripts/test.sh                # the smoke test CI runs, on its own ports
```

## How it works

```
  browser tab                      client container                         server container
┌──────────────┐  video + sound  ┌───────────────────────────────┐        ┌──────────────────────┐
│ Click to play│ ◄────────────── │ Selkies: virtual screen, sound│        │ opensoldatserver     │
│  (the gate)  │ ──────────────► │ soldat-client (launcher)      │  UDP   │ bots, map rotation   │
└──────────────┘ mouse, keyboard │   └─ opensoldat -join server  │ ─────► │ :23073               │
   :3000 / :3001                 └───────────────────────────────┘        └──────────────────────┘
```

- **One download, two images.** The [Dockerfile](Dockerfile) downloads one OpenSoldat release, checks it against a
  pinned checksum, and builds the server image and the client image from it, so the two always speak the same
  protocol. No game file is in this repository.
- **The server** ([server/entrypoint.sh](server/entrypoint.sh)) writes its config from the environment on every
  start and runs as an unprivileged user.
- **The client's launcher** ([soldat-client](client/root/usr/local/bin/soldat-client)) stands in for the game's
  menu, which this build does not have: it finds the server, starts the game already joining it, starts it again
  when it exits or loses the server, remembers the player's team, and stops the game while no browser is watching.
- **The gate** ([soldat-gate.js](client/root/usr/share/selkies/web/soldat-gate.js)) is the "Click to play" card.
  Soldat aims by mouse movement, not mouse position, and a browser only passes movement on once a click has let the
  page capture the mouse.

| Port | Protocol | Purpose |
| --- | --- | --- |
| 3000 | TCP | The page, over HTTP (this machine) |
| 3001 | TCP | The page, over HTTPS (other devices) |
| 3010 to 3031 | TCP | The pages of the extra seats, when started |
| 23073 | UDP | The game, for native clients |
| 23073 | TCP | The remote admin console, when `ADMIN_PASSWORD` is set |
| 23083 | TCP | Map downloads for native clients |

| Volume | Holds |
| --- | --- |
| `soldat_data` | The server's configs, logs and ban lists |
| `soldat_client` | The player's game settings and last team, the page's certificate, and the launcher's log |
| `soldat_client2` to `4` | The same, for each extra seat |

The config files in these volumes are written again on every start, so change settings in `.env` or
`docker-compose.yml`, not there.

## Troubleshooting

- **The page loads but stays black, or says the browser is not supported.** You are on plain HTTP from another
  device. Use `https://…:3001`.
- **The aim jumps or does not follow the mouse.** The mouse is not captured: press `Esc` and click **Click to play**
  again.
- **The game sits on "Connecting" or goes back to the card every few seconds.** `./scripts/run.sh logs client`
  shows what the launcher is doing (its lines start with a time), and `./scripts/run.sh logs server` the server.
- **A friend cannot join with the game itself.** The server listens on this machine only until `GAME_BIND=0.0.0.0`
  is set.
- **Choppy picture.** The machine is short of CPU: lower `GAME_WIDTH` and `GAME_HEIGHT` (`1024` × `576` keeps the
  shape) or run fewer bots.
- **A port is already taken.** Change `WEB_PORT`, `WEB_HTTPS_PORT`, `GAME_PORT` or `FILES_PORT` in `.env`.
- **A setting did not apply.** Settings are read at start: `./scripts/run.sh restart`.

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) has the workflow: branches, commit style, the smoke test, changelog and releases.
[CHANGELOG.md](CHANGELOG.md) lists what each version changed.

## Credits

- [OpenSoldat](https://github.com/opensoldat/opensoldat), by the OpenSoldat team and Michał Marcinkowski, the
  author of Soldat: the game, its server, and everything seen and heard in it.
- [Selkies](https://github.com/selkies-project/selkies) and the
  [LinuxServer.io Selkies base image](https://github.com/linuxserver/docker-baseimage-selkies): the streaming.

Each is downloaded at build time under its own license; this repository contains none of them. The licenses are
listed in [THIRD-PARTY.md](THIRD-PARTY.md), which is also copied into both images.

## License

The files of this repository are under the [MIT license](LICENSE), the same as OpenSoldat. This is an unofficial
project, not affiliated with or endorsed by the OpenSoldat team or Transhuman Design.
