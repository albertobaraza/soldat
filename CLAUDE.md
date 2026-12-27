# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

[OpenSoldat](https://github.com/opensoldat/opensoldat) (the open-source Soldat, a 2D multiplayer shooter) **playable
in a browser tab, from Docker alone**. `docker compose up` starts two containers: `server`, the dedicated game server
with bots, and `client`, the real game client on a virtual screen, streamed with sound to `http://localhost:3000` by
[Selkies](https://github.com/selkies-project/selkies). The client joins the server by itself, so opening the page is
all a player does.

Nothing of the game is in the repository: both images download one pinned OpenSoldat release at build time. What the
repo holds is the glue: the `Dockerfile`, `docker-compose.yml`, two launcher scripts and the "Click to play" page laid
over the stream. Each release also publishes the two built images, so the game can be started without building.

## Setup

```bash
bash scripts/setup.sh      # checks Docker and Compose, makes .env from .env.example, installs the git hooks
```

## Commands

```bash
./scripts/run.sh               # build, start the containers, wait until healthy → http://localhost:3000
PREBUILT=true ./scripts/run.sh # the same from the published images of this VERSION, building nothing
./scripts/run.sh status        # the containers, and who is on the server
./scripts/run.sh logs [server|client]   # the client's log includes the launcher's lines (they start with a time)
./scripts/run.sh restart       # down then up: applies a change to .env, docker-compose.yml or mapslist.txt
./scripts/run.sh down          # stop; the volumes stay
./scripts/run.sh reset --yes   # stop and delete the volumes
./scripts/test.sh              # the smoke test: its own compose project, ports and image names, safe beside a
                               # running game; it ignores .env and docker-compose.override.yml, so it tests
                               # what is committed
./scripts/test.sh --play       # the same with the browser play check mandatory (CI's way); --no-play leaves it out
./scripts/test.sh --keep       # the same, left running on http://localhost:3900 to look at
bash scripts/check-changelog.sh   # VERSION and the top CHANGELOG.md entry agree (CI checks it)

npm ci --prefix scripts/play && node scripts/play/drive.mjs   # drive the page step by step (see the run skill)
```

There is no unit-test suite: `scripts/test.sh` is the test. Its play check (`scripts/play/play-test.mjs`) clicks the
gate and joins a team in a headless Chrome; `scripts/play/drive.mjs` is for whatever else has to be seen working.

## Architecture

```
Dockerfile                  three stages: game (download + checksum), server, client
docker-compose.yml          the server, the browser seat `client`, the optional seats client2-4, every setting
server/entrypoint.sh        env → /data/configs/server.cfg, then opensoldatserver; also the healthcheck
client/root/                laid over the Selkies base image as /
  defaults/autostart            one line: exec soldat-client
  usr/local/bin/soldat-client   the launcher: env → docker.cfg, join, watch, rejoin, remember the team
  usr/share/selkies/web/        soldat-gate.js + .css, added to the stream client's index.html at build time
  etc/s6-overlay/s6-rc.d/svc-soldat-log/   copies the launcher's log file to the container's log
mapslist.txt                the map rotation, mounted read-only into the server
scripts/                    setup, run, test (smoke), changelog check, release notes
scripts/play/               the browser side of the test: play-test.mjs, drive.mjs, their one npm dependency
docs/                       the README's two screenshots
THIRD-PARTY.md              the licenses of what the images carry; copied into both images
```

**Settings are environment variables with the game's own names.** Any variable named like an OpenSoldat setting is
written to a config file on every start: on the server `sv_*`, `net_*`, `bots_*`, `sc_*`, `fileserver_*`, `log_*`,
`ac_*`, `demo_*` (to `server.cfg`); on the client `cl_*`, `r_*`, `ui_*`, `snd_*`, `font_*`, `demo_*` (to
`docker.cfg`, executed last by a `client.cfg` the launcher also writes). The list of settings is OpenSoldat's
`shared/Cvar.pas`. `.env` only feeds the handful that `docker-compose.yml` interpolates.

**The client's launcher is the game's missing menu.** The game binary has none (its launcher is a separate desktop
app), so `soldat-client` resolves the server's name to an address (the game takes only an IP), starts the game with
`-join`, and restarts it when it exits. It also restarts it when the game is no longer connected (after an idle kick
or a lost server the game sits on a "press ESC to quit" screen forever), which it tells from the game's UDP socket
being gone. And it only runs the game while a browser is watching: Selkies calls `soldat-client viewer-on` /
`viewer-off` on connect and disconnect (`SELKIES_RUN_AFTER_*` in the `Dockerfile`).

**The launcher remembers the team.** The game can skip its team menu (`cl_player_team`) but remembers nothing, so
the launcher turns the game's console log on, reads from it which team the player ended on, and starts the next game
on that team. Not after a drop from the server, though: that is nearly always the idle kick, and putting an idle
soldier back on a team would have it kicked every three minutes for as long as the tab stays open. Then the game
waits at the team menu.

**Seats.** `client` is one browser seat: one game, one page, one player. `client2` to `client4` are the same service
again (YAML anchors `x-seat`, `x-seat-environment`) behind the compose profiles `seat2` to `seat4`, each with its own
ports, name and volume. A change to the seat goes in the anchors, never in one seat only.

**The gate.** Soldat aims with relative mouse movement, which a browser only delivers under pointer lock, which needs
a click. `soldat-gate.js` covers the stream whenever the pointer is free and locks it on click; "Play fullscreen" asks
the stream client for its gaming mode (fullscreen with the keyboard locked too, so Esc reaches the game).

### Rules that are not negotiable

- **Server and client are one build.** Both come from the same archive in the `game` stage. Never give them separate
  downloads or versions: the protocol has no compatibility across builds.
- **The download is pinned by checksum.** The release tag (`continuous`) is a moving one, so `OPENSOLDAT_SHA256` is
  what pins it. A new build changes the URL's file and the checksum together, in the `Dockerfile` only, and is a
  major version (older clients can no longer join).
- **No game file is committed.** Binaries and `soldat.smod` come from the build. The repo once carried a 3 MB server
  binary nothing used.
- **The page listens on 127.0.0.1 by default and has no login by default.** Those two go together: never change the
  default bind without a password, and keep `HARDEN_DESKTOP`/`HARDEN_OPENBOX` on, since without them the stream offers
  a terminal with passwordless sudo inside the container to whoever opens the page.
- **The game ports listen on 127.0.0.1 by default too** (`GAME_BIND`). The seats reach the server over the compose
  network and need no published port; the server has no join password by default, so the default must not open it
  to the network.
- **The published images are the same two targets, nothing more.** `release.yaml` builds `server` and `client` from
  the `Dockerfile` and pushes them; `docker-compose.yml` names its images `${SOLDAT_IMAGES:-soldat}-<target>:
  ${SOLDAT_VERSION:-local}` so one file serves both a local build and a pull. Publishing redistributes OpenSoldat
  and the Selkies base: `THIRD-PARTY.md` goes into both images and must stay true to what the `Dockerfile` downloads.
- **The game window is a fixed size.** The game cannot resize, so the screen is locked to
  `SELKIES_MANUAL_WIDTH`×`SELKIES_MANUAL_HEIGHT` and the launcher gives the game the same numbers; the browser scales
  the picture. Do not turn automatic resizing back on.
- **Nothing is bind-mounted inside a named volume.** Docker creates the mount point as root and the server (uid 1000)
  can then not write its own config directory; that is why `mapslist.txt` is mounted at `/soldat/` and copied in.
- **Generated configs are rebuilt on every start** (`server.cfg`, `client.cfg`, `docker.cfg`): never edit them in a
  volume, change `docker-compose.yml` or `.env`. The game reads its config files *after* its command line, so a
  setting passed as an argument loses to the file; only `fs_*` and `-join` belong on the command line.
- **`client/root/defaults/autostart` stays a one-liner.** It is copied into the `/config` volume on first run only, so
  logic put there would never update.
- **The server keeps `tty: true`.** Without a terminal it buffers its console and `docker compose logs` runs minutes
  behind, which also breaks the smoke test's wait for the client's connection.
- **The Selkies base image is pinned by digest, and what it is asked for is checked against its docs, not memory**:
  it changes often and without release notes. The variables are in the
  [configuration reference](https://docs.linuxserver.io/selkies/user-guide/configuration/). A new digest (Dependabot
  proposes it) is only taken after `scripts/test.sh` passes and the page has been driven in a browser; the build
  fails on purpose if the page the gate is added to has moved.

### Language

Docs, comments and messages are plain English sentences that say what a thing does for whoever runs or plays the
game. Scripts print what they are doing and what to do next. A comment explains why, never restates the line.

### Tests

`scripts/test.sh` builds both images and checks the whole path with nobody at the keyboard: the server is healthy,
the page is served with the gate, a viewer makes the game start, the client's connection shows in the server's log,
the game stops when the viewer leaves, and then a headless browser gets the picture, clicks the gate (pointer lock)
and joins Alpha with a key press that the server logs. Without Node.js or a Chrome that last part is skipped with a
note unless `--play` is given; a skipped play check is not a passed one, so say so. It cannot see whether aiming,
sound or fullscreen feel right: after a change to how the game is played through the page, drive it
(`scripts/play/drive.mjs`, the `run` skill) or say plainly that it was not checked.

## Conventions

The `commit` skill commits and pushes the feature branch, the `changelog` skill writes the release entry and bumps
`VERSION`, and the `pr` skill rebases onto `master` if needed, runs `changelog` when CI would ask for it, runs the
local gate (CI's checks, run locally) and opens or refreshes the pull request. They stop only for an **anomaly**, listed in `.claude/skills/commit/SKILL.md`. Claude never pushes to `master` or from a branch
that tracks it, never force-pushes (bar `--force-with-lease` right after that rebase), never skips hooks, never
amends a pushed commit, and merges a pull request (a merge releases, in public) only through the `merge` skill, when
the owner asks for it in the session.

**The generic skills** (`commit`, `changelog`, `pr`, `merge`) are the same file in every repo, copied from
[albertorga/claude](https://github.com/albertorga/claude): change them there, never here. What is this repo's own (how its
version is set, the local gate, what a merge starts) is in [`.claude/repo.md`](.claude/repo.md).

**A branch is a batch, and its CI runs once.** CI runs on every pull request event and builds two images each time; a
push to a branch with no pull request runs nothing. So several tasks go on one branch, each in its own commits (ending
`(#N)` when they are an issue's), and a pull request is opened, or pushed to, only once the `pr` skill's local gate
passes.

**`!N` is a pull request, `#N` an issue**, in what Claude writes to the owner. GitHub's own syntax keeps `#`: a commit
subject's `(#N)`, a pull request's `Resolves #N`, and anything written on GitHub.

Contribution workflow (branch names, commit style, pre-commit hooks, changelog, PRs) is in
[CONTRIBUTING.md](CONTRIBUTING.md); follow it instead of improvising. Never add a `Co-Authored-By` trailer.

## CI/CD

- `.github/workflows/ci.yml`, on pull requests to `master`: a lint job (`docker compose config`, `shellcheck` on the
  scripts and the four shell files that run in the images, `scripts/check-changelog.sh`) and a smoke job
  (`scripts/test.sh --play`, with the runner's own Node.js and Chrome).
- `.github/workflows/release.yaml`, on push to `master`, when the `VERSION` file names a version with no release
  yet: builds both images, pushes them to `ghcr.io/<owner>/<repo>-server` and `-client` (tags `X.Y.Z` and `latest`),
  then cuts the GitHub release `vX.Y.Z` with that version's `CHANGELOG.md` section as its notes. A new package is
  private until the owner makes it public by hand.
- `.github/dependabot.yml`: one weekly pull request for the Dockerfile's base images, the workflow actions and
  `scripts/play`'s npm dependency. It does not see the OpenSoldat download; that pin moves by hand.

There is no deploy: the repo is run where it is cloned.
