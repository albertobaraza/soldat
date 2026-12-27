# This repo, for the skills

The generic skills (`commit`, `changelog`, `pr`, `ci`, `merge`, `todo`, `auto`) are the same file in every repo, copied from
[albertorga/claude](https://github.com/albertorga/claude): change them there, never here. What is this repo's own is below.

## Names

- `<base>` is `master`.
- No board: this repo has neither `todo` nor `auto`.
- The repo is public, and anyone can open an issue.

## Commits

- Never committed: `.env`, a password in `docker-compose.yml`, a game binary or `soldat.smod` (downloaded at build time).
- The pre-push hooks run: `no-push-to-master`, shellcheck and the compose validation.

## Changelog

- Version: `VERSION`, one line. `<base>`'s is `git show <base>:VERSION`; write `X.Y.Z` in it; stage `VERSION`.
  `bash scripts/check-changelog.sh` checks that it and the top entry agree.
- Asked for by: `ci.yml`'s `lint` (that script), and by a change to what someone runs: `Dockerfile`, `docker-compose.yml`,
  `server`, `client`, `mapslist.txt`, `.env.example` or `scripts`.
- Read by: whoever runs or plays the game. A change that breaks an existing setup says what to do about it.
- Bumps: major, someone's setup stops working as it is (a renamed variable, a changed port or volume, a build old clients
  cannot join); minor, something new to use; patch, the rest, a base image or action update included.
- Public notes: none.

## Local gate

```bash
docker compose -f docker-compose.yml config --quiet
docker run --rm -v "$PWD:/mnt" -w /mnt koalaman/shellcheck:stable -x <ci.yml's shellcheck paths>
bash scripts/check-changelog.sh
./scripts/test.sh --play   # both images, the stack under its own name and ports, played through a headless browser
```

A branch that changes only docs or `.claude/` skips `test.sh`. With no Node.js or no Chrome, run it without `--play` and say
that CI is the play check's first run. What it cannot see (aiming, sound, fullscreen) goes in the test plan when
`client/` changed.

## After a merge

A merge releases, in public: there is no deploy, but anyone who pulls `latest` gets it.

- `release.yaml`, on every push to `<base>`: when `VERSION` has no release yet, builds both images, pushes them to ghcr.io as
  `X.Y.Z` and `latest`, and cuts `vX.Y.Z`; otherwise nothing. `gh release view vX.Y.Z` shows it.

## Auto mode

None.
