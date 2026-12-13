---
name: pr
description: "Create a GitHub pull request for the current branch, or refresh one that's already open. Rebases the branch onto master if it is behind, runs the changelog skill when CI's changelog check would fail, runs the local gate (CI's checks, locally) so the pull request's CI run is expected to pass, then pushes and drafts a title and a Summary/Test plan body from every commit ahead of master. Stops only for an anomaly (see the commit skill). USE FOR: create PR, open a PR, make a pull request, submit a PR, refresh a PR's description. DO NOT USE FOR: merging."
allowed-tools: Bash(git status) Bash(git diff *) Bash(git log *) Bash(git branch *) Bash(git rev-parse *) Bash(git rev-list *) Bash(git fetch *) Bash(git rebase origin/*) Bash(git rebase --abort) Bash(git push) Bash(git push -u origin *) Bash(git push --force-with-lease) Bash(gh pr list *) Bash(gh pr view *) Bash(gh pr checks *) Bash(gh pr create *) Bash(gh pr edit *) Bash(gh issue view *) Bash(gh auth status) Bash(grep *) Bash(bash scripts/*) Bash(./scripts/*) Bash(docker *) Read Grep Glob Skill(changelog)
---

Open, or refresh, the pull request of the current branch against `<base>` (`master`). The `commit` skill's git limits
and anomalies apply.

CI runs on every pull request event (opening it, and each push to it), builds both images and starts the game. So a
branch bundles a batch of work (CLAUDE.md, "Conventions"), and it reaches a pull request only once the local gate
passes.

## 1. Preconditions

- On `<base>`: stop, a pull request needs a feature branch.
- `gh pr list --head <branch> --state open --json number,url`: an open one is refreshed (its body redrafted in step
  7), never duplicated.
- `git log <base>..HEAD --pretty=format:"%s%n%b"` and `git diff <base>...HEAD --stat`: empty means nothing to open;
  stop. Read every commit, not only the last.

## 2. Rebase

```bash
git fetch origin
git rev-list --count HEAD..@{u}            # the remote has commits this branch lacks
git rev-list --count HEAD..origin/<base>   # the base moved on
```

- The remote has commits this branch lacks: anomaly.
- The base moved on: `git rebase origin/<base>`. Resolve a conflict only when it is mechanical: both sides' additions
  kept, or this branch's release renumbered above the base's top version in `CHANGELOG.md` and `VERSION`. Anything
  else: `git rebase --abort` and stop, naming the files.

## 3. Changelog, when CI would ask for it

`ci.yml` fails a pull request when `VERSION` differs from `CHANGELOG.md`'s top entry (`scripts/check-changelog.sh`).
An entry is also owed when the branch changes what someone runs: `Dockerfile`, `docker-compose.yml`, `server/`,
`client/`, `mapslist.txt`, `.env.example` or `scripts/`.

```bash
bash scripts/check-changelog.sh
git diff --name-only origin/<base>...HEAD -- Dockerfile docker-compose.yml server client mapslist.txt .env.example scripts
git diff origin/<base>...HEAD -- CHANGELOG.md | grep -E '^\+## \['
```

Needed (the check fails, or one of those paths changed and the branch adds no entry, or its entry is older than the
last such change): run the `changelog` skill with `<base>` read as `origin/<base>`, and leave its push to step 5; then
check again. If it stopped or the check still fails: anomaly. Never hand-edit `CHANGELOG.md` or `VERSION`. Not needed:
say so in one line.

## 4. Local gate

The one definition of it: CI's checks, run here on the commit about to be pushed. A gate that already passed at this
same `HEAD` need not run again.

```bash
docker compose config --quiet
docker run --rm -v "$PWD:/mnt" -w /mnt koalaman/shellcheck:stable -x <ci.yml's shellcheck paths>
bash scripts/check-changelog.sh
./scripts/test.sh --play   # builds both images, runs the stack under its own project name and ports, and plays
                           # through a headless browser; needs Node.js and a Chrome or Chromium
```

A branch that only changes docs or `.claude/` skips `./scripts/test.sh`. Where the play check cannot run (no Node.js,
no browser), run `./scripts/test.sh` without `--play` and say in the pull request that CI is the play check's first
run. A failure: fix it (a new commit), and run the gate again. Never push past a red gate. What the smoke test cannot see (how the game feels in a real browser: aiming,
sound, fullscreen) goes in the test plan when the branch touched `client/`.

## 5. Push

As the `commit` skill does; after a rebase that rewrote pushed commits, `git push --force-with-lease`.

## 6. Linked issues

Every `<N>` from the branch name (`<N>/...`) and from commit subjects ending `(#<N>)`: `gh issue view <N> --json
number,state`. Each that is an open issue gets a `Resolves #<N>` line; any other number is left out, never guessed.

## 7. Draft

- **Title:** under 70 characters, the branch's overall change.
- **Body:**

  ```markdown
  Resolves #<N>

  ## Summary
  - <one bullet per distinct change, net of fixes to this branch's own earlier commits>

  ## Test plan
  - [ ] <only what needs a human; nothing CI already runs>
  ```

No commit hashes, no "this PR", no AI attribution or "Generated with" footer.

## 8. Create or update

```bash
gh pr create --base <base> --head <branch> --title "<title>" --body "$(cat <<'EOF'
<body>
EOF
)" --assignee "@me"
gh pr edit <branch> --body "..."   # an open one: the body only
```

Report the URL.

## Anomalies

The `commit` skill's, plus: the remote branch ahead, a conflict that is not mechanical, the `changelog` skill failing
(step 3), a gate that stays red after fixing what is plainly this branch's, and `gh auth status` failing.
