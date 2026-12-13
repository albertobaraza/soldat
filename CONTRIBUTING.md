# Contributing

This document covers the day-to-day workflow for contributing here. See the
[README](README.md) for an overview of this repo and setup instructions.

## Branching

`<base>` is `master`.

- Branch off `master` for all changes.
- Use the format `<issue-id-or-NO-ISSUE>/<short-description>` (e.g. `12/second-browser-seat`,
  `NO-ISSUE/typo-fix`).
- A branch is a batch: several tasks go on one branch, and its pull request is opened only once CI's checks pass
  locally (the `pr` skill's local gate). CI runs on every pull request event and builds both images each time; a
  branch with no pull request runs none.
- Direct commits to `master` are blocked by a pre-commit hook.

## Commit style

Every commit is a one-liner, using the same convention as the [`commit`](.claude/skills/commit)
skill:

```
feat: second browser seat added as an optional service
fix: client no longer waits forever when the server restarts
docs: remote play over HTTPS explained in the README
```

Valid types: `feat`, `fix`, `chore`, `docs`, `refactor`, `style`, `test`. Split unrelated concerns
into separate commits. A commit for an issue ends with ` (#12)`: the `pr` skill links every issue so named. Never add
a `Co-Authored-By` trailer.

| Type       | Use for                                                                   |
| ---------- | ------------------------------------------------------------------------- |
| `feat`     | A new feature or capability                                               |
| `fix`      | A bug fix                                                                 |
| `docs`     | Documentation-only changes                                                |
| `style`    | Cosmetic changes only (formatting, whitespace), no logic change           |
| `refactor` | Restructuring without changing behavior                                   |
| `chore`    | Build, tooling, base image or other maintenance                           |
| `test`     | Adding or updating the smoke test                                         |

> **Note:** the `commit` skill can do this for you.

## Pre-commit hooks

`bash scripts/setup.sh` installs them, for both the commit and the push stage. The first four hooks
below run automatically on commit; to run those manually against everything:

```bash
pre-commit run --all-files
```

| Hook | Stage | Purpose |
| --- | --- | --- |
| `check-yaml` | commit | Validates YAML syntax |
| `end-of-file-fixer` | commit | Ensures files end with a newline |
| `trailing-whitespace` | commit | Removes trailing whitespace |
| `no-commit-to-branch` | commit | Blocks direct commits to `master` |
| `no-push-to-master` (local) | push | Blocks a push whose destination is `master`, from any branch; `master` is reached by merging a pull request |
| `shellcheck` (local) | push | Lints the scripts and the shell files that run in the images (skipped with a note when `shellcheck` is not installed; CI runs it) |
| `compose-config` (local) | push | Validates `docker-compose.yml` when it or `.env.example` changed |

## Testing a change

```bash
./scripts/test.sh
```

builds both images and checks the whole path with nobody at the keyboard, under its own compose project and ports, so
it can run beside a game you have open. Its last part is the play check ([`scripts/play/`](scripts/play)): a headless
Chrome or Chromium opens the page, clicks the gate, and joins a team with a key press, which has to show in the
server's log. That part needs Node.js and a browser on the machine; without them it is skipped with a note. CI runs
the test with `--play`, which makes the play check mandatory.

It cannot tell whether the game is pleasant to play. After a change under `client/` (the launcher, the gate, a
streaming setting), open the page and play: click the gate, pick a team, aim, fire, listen for sound, try
"Play fullscreen". [`scripts/play/drive.mjs`](scripts/play/drive.mjs) does the same step by step in a headless
browser and takes screenshots; the [`run`](.claude/skills/run) skill describes it.

## Updating the game or the streaming base

- **OpenSoldat**: `OPENSOLDAT_URL` and `OPENSOLDAT_SHA256` in the [`Dockerfile`](Dockerfile), together. Server and
  client come from that one archive and must stay one build. A new build is a **major** version: clients of the old
  one cannot join.
- **The streaming base image** is pinned by digest in the `Dockerfile`; [Dependabot](.github/dependabot.yml) proposes
  new ones. It changes often and without release notes, and the client stage edits its web page, so take a new digest
  only after the smoke test passes and you have played through the page once.

## Changelog and releases

Run the `changelog` skill ([`.claude/skills/changelog`](.claude/skills/changelog)) on your branch
before merging to `master`. It adds an entry to [`CHANGELOG.md`](CHANGELOG.md) and sets [`VERSION`](VERSION) to match.

To do it by hand instead:

1. Add a new entry to `CHANGELOG.md`, directly below the `# Changelog` header, following
   [Keep a Changelog](https://keepachangelog.com/en/1.1.0/):

   ```markdown
   ## [X.Y.Z] - YYYY-MM-DD

   ### Added

   - ...
   ```

   Only include the sections (`Added`/`Changed`/`Fixed`/`Removed`) that actually have bullets.
   Describe each change by its effect on whoever runs or plays the game, not the mechanics of how it was
   implemented. Leave out only docs-only, version-bump, or changelog commits themselves.

2. Set `VERSION` to match, following [SemVer](https://semver.org/spec/v2.0.0.html): **major** when an existing setup
   stops working as it is (a renamed variable, a changed port or volume, a game build old clients cannot join),
   **minor** for something new to use, **patch** for anything else. When in doubt, patch.

3. Commit both files together: `chore: bump version to X.Y.Z and update CHANGELOG`.

[`.github/workflows/ci.yml`](.github/workflows/ci.yml) fails a pull request whose `VERSION` does not match the top
`CHANGELOG.md` entry ([`scripts/check-changelog.sh`](scripts/check-changelog.sh)).

Once that bump lands on `master`, [`.github/workflows/release.yaml`](.github/workflows/release.yaml)
builds the two images, pushes them to the GitHub Container Registry (`ghcr.io/<owner>/<repo>-server` and `-client`,
tagged `X.Y.Z` and `latest`) and publishes a GitHub Release (`vX.Y.Z`, with that changelog entry as its notes), with
nothing to trigger by hand. It skips a version whose release already exists.

The first time, each of the two packages has to be made public by hand (on GitHub: the package's settings, Danger
Zone, Change visibility): a package starts private whatever the repository is, and `PREBUILT=true` cannot pull a
private one without a login. The images carry OpenSoldat and the streaming base, so publishing them is
redistributing those: [THIRD-PARTY.md](THIRD-PARTY.md) is the notice that travels inside both images, and it has to
stay true when what the `Dockerfile` downloads changes.

## Pull requests

Open a pull request against `master` using the [`pr`](.claude/skills/pr) skill (or by hand). CI runs
automatically ([`ci.yml`](.github/workflows/ci.yml)):

- **Lint**: `docker-compose.yml` validation, `shellcheck`, and the version check above.
- **Smoke test**: [`scripts/test.sh --play`](scripts/test.sh).

[Dependabot](.github/dependabot.yml) opens one weekly PR covering the Dockerfile's base images, the workflow
actions and the play check's browser driver.

### Title

A plain description of the branch's overall change, under 70 characters.

### Description

GitHub pre-fills the description with the `Summary`/`Test plan`
[template](.github/pull_request_template.md); fill it in reflecting the branch's net effect, and
keep the test plan to manual-verification steps only: skip anything CI already covers. Start the description with a
`Resolves #12` line for each issue the branch resolves, so GitHub closes them on merge.

> **Note:** the `pr` skill can do all of this for you.
