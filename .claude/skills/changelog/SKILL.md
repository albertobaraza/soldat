---
name: changelog
description: "Prepare a new changelog release entry on a feature branch. Reads commits since master, infers the version bump (major/minor/patch), updates CHANGELOG.md and the VERSION file, then commits and pushes. USE FOR: release, changelog, version bump, bump version, new release, prepare release. DO NOT USE FOR: creating feature branches, running tests or merging."
allowed-tools: Bash(git *) Bash(grep *) Bash(date *) Bash(bash scripts/check-changelog.sh) Read Edit Write
---

Write one release entry in `CHANGELOG.md` and set `VERSION` to match. `<base>` is `master` (the `pr` skill passes
`origin/master`). The `commit` skill's git limits and anomalies apply.

## 1. Preconditions

On `<base>`: stop. `git log <base>..HEAD --oneline` empty: stop, nothing to release.

## 2. The net change

From `git log <base>..HEAD --pretty=format:"%s%n%b"` and the diff, keep only what changes `<base>`. Leave out:

- a fix to something this branch itself introduced, and the mistake it fixes;
- anything added and reverted within the branch;
- this skill's own earlier `chore: bump version ...` commits;
- changelog, version and docs-only commits.

## 3. The version

The bump, from the net change (SemVer 2.0.0; when in doubt, patch):

| Net change | Bump |
|---|---|
| Someone's setup stops working as it is: a renamed or removed variable in `.env` or `docker-compose.yml`, a changed port or volume, a game build that old clients cannot join | major |
| Something new to use: a setting, a script mode, a feature of the page | minor |
| Fix, docs, refactor, a base image or action update | patch |

Apply it to **`<base>`'s** version (`git show <base>:VERSION`; when `<base>` has no `VERSION` yet, the branch is the
first release and the version is the one already in the file), never the working tree's.

Whether this skill already ran on the branch: if the top `## [` entry of `CHANGELOG.md` is not in `<base>`'s, it did,
and that entry is **replaced in place**, sized on all the net change. Never stack a second.

## 4. CHANGELOG.md

Keep a Changelog 1.1.0, in the file's existing terse style. Insert after the preamble (or replace, per step 3):

```markdown
## [X.Y.Z] - YYYY-MM-DD

### Added

- ...
```

Only sections with bullets (`Added`, `Changed`, `Fixed`, `Removed`). Each bullet says the effect for whoever runs or
plays the game, not the mechanics; every net change that affects behaviour belongs, internal fixes included. A change
that breaks an existing setup says what to do about it.

## 5. Version, commit, push

Write `X.Y.Z` (one line) to `VERSION`, then:

```bash
bash scripts/check-changelog.sh     # what CI checks: VERSION and the top entry agree
git add CHANGELOG.md VERSION
git commit -m "chore: bump version to X.Y.Z and update CHANGELOG"
```

A re-run makes a new commit that supersedes the old one; never amend. Push as the `commit` skill does; run from the
`pr` skill, leave the push to it.

Report the entry that was written.
