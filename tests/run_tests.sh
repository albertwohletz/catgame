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

OUT_FILE="$(mktemp)"
trap 'rm -f "$OUT_FILE"' EXIT

EXTRA_ARGS=()
if [[ "$(uname -s)" == "Darwin" ]]; then
  EXTRA_ARGS=(-- -ApplePersistenceIgnoreState YES)
fi

set +e
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --script res://tests/run_tests.gd "${EXTRA_ARGS[@]}" 2>&1 | tee "$OUT_FILE"
RC=${PIPESTATUS[0]}
set -e

if [[ $RC -ne 0 ]]; then
  exit $RC
fi

if grep -q "SCRIPT ERROR:" "$OUT_FILE"; then
  echo "FAIL: Detected SCRIPT ERROR during test run." >&2
  exit 1
fi
