#!/usr/bin/env bash
# Checks that the VERSION file and the top entry of CHANGELOG.md name the same release.
#
#   ./scripts/check-changelog.sh
#
# VERSION holds one line, X.Y.Z. CHANGELOG.md's first entry is "## [X.Y.Z] - YYYY-MM-DD". CI runs this on
# every pull request, and the release workflow publishes the version it finds; the `changelog` skill writes
# both. Exits 0 when they match, 1 with the reason otherwise.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_DIR"

die() {
    echo "ERROR: $1" >&2
    exit 1
}

[ -f VERSION ] || die "there is no VERSION file at the root of the repository (it holds the release, as X.Y.Z)."
[ -f CHANGELOG.md ] || die "there is no CHANGELOG.md at the root of the repository."

VERSION="$(tr -d '[:space:]' < VERSION)"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "VERSION holds '$VERSION', which is not X.Y.Z."

TOP_ENTRY="$(grep -m1 '^## \[' CHANGELOG.md || true)"
[ -n "$TOP_ENTRY" ] || die "CHANGELOG.md has no entry (a line that starts '## [X.Y.Z]')."

[[ "$TOP_ENTRY" =~ ^##\ \[([0-9]+\.[0-9]+\.[0-9]+)\]\ -\ [0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] ||
    die "the top entry of CHANGELOG.md is '$TOP_ENTRY'; it should read '## [X.Y.Z] - YYYY-MM-DD'."
CHANGELOG_VERSION="${BASH_REMATCH[1]}"

echo "VERSION:      $VERSION"
echo "CHANGELOG.md: $CHANGELOG_VERSION"
[ "$VERSION" = "$CHANGELOG_VERSION" ] ||
    die "they do not match: bump VERSION or add the entry (the changelog skill does both)."
echo "SUCCESS: versions match"
