#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
OUT_DIR="${1:-$PROJECT_DIR/sim/reports}"
mkdir -p "$OUT_DIR"

EXTRA_ARGS=()
if [[ "$(uname -s)" == "Darwin" ]]; then
  EXTRA_ARGS=(-ApplePersistenceIgnoreState YES)
fi

run_part() {
  local label="$1"
  shift
  "$GODOT_BIN" --headless --path "$PROJECT_DIR" --script res://sim/balance_study.gd -- "${EXTRA_ARGS[@]}" "$@" 2>&1 \
    | grep -E "SAVED_STUDY|ERROR|SCRIPT ERROR" || true
  echo "  [done] $label"
}

echo "Running CatGame Balance Study in parallel -> $OUT_DIR ..."

run_part "Study 1: Individual 36 Normal Cats" --study individual --out "$OUT_DIR/study_individual.json" &
run_part "Study 2: Early Cash Hypothesis"    --study early_cash --out "$OUT_DIR/study_early_cash.json" &
run_part "Study 3: Best/Worst 3-5 Combos"    --study combos     --out "$OUT_DIR/study_combos.json" &
run_part "Study 4: All 9 Star Cats"          --study stars      --out "$OUT_DIR/study_stars.json" &
wait

# Run all 10 preset scenario optimizers in parallel (2 waves of 5)
for sn in 1 2 3 4 5; do
  run_part "Scenario $sn Optimizer" --study scenario --scenario "$sn" --out "$OUT_DIR/study_scenario_${sn}.json" &
done
wait

for sn in 6 7 8 9 10; do
  run_part "Scenario $sn Optimizer" --study scenario --scenario "$sn" --out "$OUT_DIR/study_scenario_${sn}.json" &
done
wait

echo "All balance studies complete in $OUT_DIR"
