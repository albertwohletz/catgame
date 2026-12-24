# CatGame Balance Simulator (`sim/`)

Headless Monte Carlo simulator that runs real CatGame `.tres` resources and scoring scripts (`Cat`, `RaveCat`, `DjCat`, `CatJam`, `StretchCat`, `ClownCat`, `PopcornCat`, `ShrodingerCat`, `SuperSaiyanCat`, `KirbyCat`, plus all active abilities, I.O.U. penalties, noise busts, stack overflows, and shop stock caps) at ~1,000 full 25-day games per second.

## Quick Examples

```bash
# Test Fortune×4 -> Sshhh×4 -> Rave×4 (+ Star Cats) always filling the tower:
./sim/run_sim.sh --buy "fortune:4, sshhh:4, rave:4" --day-policy always_fill --trials 1000

# Compare all 3 day-play policies (always_fill vs stop_at_2_noise vs risk_threshold):
./sim/run_sim.sh --buy "fortune:4, sshhh:4, rave:4" --day-policy all --trials 1000

# Compare multiple buy algorithms side-by-side in Scenario 1 (Classic Cat House):
./sim/run_sim.sh --scenario 1 \
  --buy "fortune:4, quiet:4, catjam:4, party:*" \
  --buy "chef:4, quiet:4, love:4, party:*" \
  --buy "bongo:4, fortune:4, quiet:4, party:*" \
  --trials 1000

# Benchmark all 10 preset scenarios with baseline strategies:
./sim/run_sim.sh --all-scenarios --day-policy stop_at_2_noise --trials 500

# Run a custom scenario share code:
./sim/run_sim.sh --code "6CFU-GB4HT" --buy "coder:4, witch:4, love:4, meowth:*" --trials 1000

# Run a batch JSON config (see sim/example_strategies.json) and export JSON metrics:
./sim/run_sim.sh --config sim/example_strategies.json --json /tmp/balance_report.json

# Run the full parallel balance study (all 36 normal cats, early-cash & tower-cap tests,
# 3-5 cat combo search, all 9 Star Cats, and all 10 preset scenario optimizers):
./sim/run_balance_study.sh /tmp/catgame_balance_reports
```

## Custom GDScript Strategies

You can also instantiate `GameSimulator` and `SimStrategy` directly in GDScript and pass `custom_shop_fn` or `custom_should_draw_fn` callbacks for arbitrary algorithms.
