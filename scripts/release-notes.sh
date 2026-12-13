#!/usr/bin/env bash
# Prints the CHANGELOG.md section of one release, for the notes of its GitHub release
# (.github/workflows/release.yaml).
#
#   ./scripts/release-notes.sh            the section of the version in the VERSION file
#   ./scripts/release-notes.sh 1.2.3      the section of that version
#
# Prints "Release vX.Y.Z" when the changelog has no section for it, so a release is never left without notes.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_DIR"

VERSION="${1:-$(tr -d '[:space:]' < VERSION)}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
    echo "'$VERSION' is not a version (X.Y.Z)." >&2
    exit 2
}

# From the line after the version's heading to the line before the next entry, blank edges trimmed.
NOTES="$(awk -v version="$VERSION" '
    index($0, "## [" version "]") == 1 { found = 1; next }
    found && /^## \[/ { exit }
    found
' CHANGELOG.md | sed -e '/./,$!d' | sed -e ':a' -e '/^\n*$/{$d;N;ba' -e '}')"

if [ -z "$NOTES" ]; then
    NOTES="Release v$VERSION"
fi
printf '%s\n' "$NOTES"
