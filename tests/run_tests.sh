#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"

if [[ ! -x "$GODOT_BIN" ]]; then
  GODOT_BIN="$(command -v godot || true)"
fi

if [[ -z "$GODOT_BIN" ]]; then
  echo "Godot binary not found. Set GODOT_BIN=/path/to/Godot." >&2
  exit 1
fi

exec "$GODOT_BIN" --headless --path "$PROJECT_DIR" --script res://tests/run_tests.gd -- -ApplePersistenceIgnoreState YES
