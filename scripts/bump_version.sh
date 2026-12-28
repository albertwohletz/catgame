#!/usr/bin/env bash
# Bump or set CatGame's 4-part version (MAJOR.MINOR.PATCH.BUILD) across VERSION and project.godot.
# Usage:
#   ./scripts/bump_version.sh 0.8.1.0
#   ./scripts/bump_version.sh major | minor | patch | build
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION_FILE="$PROJECT_DIR/VERSION"
PROJECT_GODOT="$PROJECT_DIR/project.godot"

if [[ $# -ne 1 ]]; then
  echo "Current version: $(tr -d '[:space:]' < "$VERSION_FILE")"
  echo "Usage: $0 <X.Y.Z.W | major | minor | patch | build>"
  exit 1
fi

CURRENT="$(tr -d '[:space:]' < "$VERSION_FILE")"
IFS='.' read -r MAJ MIN PAT BLD <<< "$CURRENT"
ARG="$1"

case "$ARG" in
  major) NEW_VERSION="$((MAJ + 1)).0.0.0" ;;
  minor) NEW_VERSION="${MAJ}.$((MIN + 1)).0.0" ;;
  patch) NEW_VERSION="${MAJ}.${MIN}.$((PAT + 1)).0" ;;
  build) NEW_VERSION="${MAJ}.${MIN}.${PAT}.$((BLD + 1))" ;;
  *)
    if [[ ! "$ARG" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
      echo "Error: version must be 4 integers (MAJOR.MINOR.PATCH.BUILD), got '$ARG'" >&2
      exit 1
    fi
    NEW_VERSION="$ARG"
    ;;
esac

printf '%s\n' "$NEW_VERSION" > "$VERSION_FILE"
python3 - "$PROJECT_GODOT" "$NEW_VERSION" << 'PY'
import re, sys
path, ver = sys.argv[1], sys.argv[2]
text = open(path, encoding="utf-8").read()
if re.search(r'^config/version=".*"$', text, flags=re.M):
    updated = re.sub(r'^config/version=".*"$', f'config/version="{ver}"', text, count=1, flags=re.M)
else:
    updated = re.sub(r'^(config/name=".*")$', rf'\1\nconfig/version="{ver}"', text, count=1, flags=re.M)
open(path, "w", encoding="utf-8").write(updated)
PY

echo "Updated CatGame version: $CURRENT -> $NEW_VERSION"
