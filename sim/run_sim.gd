extends SceneTree

const GameConstants = preload("res://game_constants.gd")
const SimStrategyScript = preload("res://sim/sim_strategy.gd")
const GameSimulatorScript = preload("res://sim/game_simulator.gd")
const SHORT_CODE_ALPHABET := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"

const ALL_CATS_FOR_CODE: Array[String] = [
	"chef_cat", "fortune_cat", "thief_cat", "clown_cat", "bongo_cat", "cookie_cat", "quiet_cat", "police_cat",
	"amogus_cat", "fisher_cat", "catjam", "love_cat", "laser_pointer_cat", "stretch_cat", "spock_cat", "popcorn_cat",
	"maracas_cat", "headphone_cat", "coder_cat", "spy_cat", "rave_cat", "knife_cat", "super_saiyan_cat", "photographer_cat",
	"coffee_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat", "dj_cat",
	"trampoline_cat", "bug_catcher", "shrodinger_cat",
	"cowboy_cat", "box_cat", "meowth", "ghostbuster_cat", "astronaut_cat", "nyan_cat", "hero_cat", "alien_cat", "party_cat",
	"kirby_cat", "stonk_cat", "pokemaster_cat", "copy_cat", "tnr_cat", "pirate_cat", "princess_donut",
	"bamboozle_cat", "cat_al_gaib", "hangry_cat", "gambler_cat", "vampire_cat", "gambler_2d6_cat",
]

func _initialize() -> void:
	call_deferred("_run")

func _parse_user_args() -> Dictionary:
	var raw = OS.get_cmdline_user_args()
	var opts: Dictionary = {
		"buy_specs": [] as Array[String],
		"scenario_num": -1, # 1..10 user-facing number
		"code": "",
		"pool": [] as Array[String],
		"trials": 1000,
		"max_days": GameConstants.MAX_DAYS,
		"seed": 1337,
		"day_policy": "always_fill",
		"max_bust_risk": 0.25,
		"strict_order": true,
		"use_abilities": true,
		"upgrade_tower": true,
		"max_tower_size": 99,
		"min_cash_reserve": 0,
		"auto_star": true,
		"star_cat": "",
		"star_count": 99,
		"buy_star_early": false,
		"all_scenarios": false,
		"config_path": "",
		"json_out": "",
		"help": false,
	}

	var i = 0
	while i < raw.size():
		var arg: String = raw[i]
		match arg:
			"-h", "--help":
				opts["help"] = true
			"--buy":
				if i + 1 < raw.size():
					opts["buy_specs"].append(raw[i + 1])
					i += 1
			"--scenario":
				if i + 1 < raw.size():
					opts["scenario_num"] = int(raw[i + 1])
					i += 1
			"--code":
				if i + 1 < raw.size():
					opts["code"] = raw[i + 1]
					i += 1
			"--pool":
				if i + 1 < raw.size():
					for k in raw[i + 1].split(","):
						var clean = k.strip_edges()
						if not clean.is_empty():
							opts["pool"].append(clean)
					i += 1
			"--trials", "-n":
				if i + 1 < raw.size():
					opts["trials"] = maxi(1, int(raw[i + 1]))
					i += 1
			"--max-days":
				if i + 1 < raw.size():
					opts["max_days"] = maxi(1, int(raw[i + 1]))
					i += 1
			"--seed":
				if i + 1 < raw.size():
					opts["seed"] = int(raw[i + 1])
					i += 1
			"--day-policy":
				if i + 1 < raw.size():
					opts["day_policy"] = raw[i + 1].strip_edges().to_lower()
					i += 1
			"--max-bust-risk":
				if i + 1 < raw.size():
					opts["max_bust_risk"] = clampf(float(raw[i + 1]), 0.0, 1.0)
					i += 1
			"--strict":
				opts["strict_order"] = true
			"--opportunistic":
				opts["strict_order"] = false
			"--no-abilities":
				opts["use_abilities"] = false
			"--no-upgrade":
				opts["upgrade_tower"] = false
			"--max-tower":
				if i + 1 < raw.size():
					opts["max_tower_size"] = maxi(5, int(raw[i + 1]))
					i += 1
			"--min-cash":
				if i + 1 < raw.size():
					opts["min_cash_reserve"] = maxi(0, int(raw[i + 1]))
					i += 1
			"--no-auto-star":
				opts["auto_star"] = false
			"--star":
				if i + 1 < raw.size():
					opts["star_cat"] = raw[i + 1]
					i += 1
			"--star-count":
				if i + 1 < raw.size():
					opts["star_count"] = maxi(1, int(raw[i + 1]))
					i += 1
			"--buy-star-early":
				opts["buy_star_early"] = true
			"--all-scenarios":
				opts["all_scenarios"] = true
			"--config":
				if i + 1 < raw.size():
					opts["config_path"] = raw[i + 1]
					i += 1
			"--json":
				if i + 1 < raw.size():
					opts["json_out"] = raw[i + 1]
					i += 1
		i += 1
	return opts

func _print_help() -> void:
	print("""
CatGame Balance Simulator
=========================
Usage:
  ./sim/run_sim.sh [options]

Options:
  --buy "<spec>"         Ordered buy priority list, e.g.:
                           "fortune:4, sshhh:4, rave:4"
                           "fortune:4, quiet:4, rave:4, party:*"
                         Pass --buy multiple times to compare strategies side by side.
  --scenario <1..10>     Play within a preset scenario's real shop (1..10).
                         Omit to use a custom shop containing your --buy cats (+ Star Cat).
  --code <SHARE_CODE>    Simulate a custom scenario share code (e.g. 6CFU-GB4HT).
  --pool "<k1,k2,...>"   Explicit custom shop pool keys.
  --trials, -n <N>       Number of full games to simulate (default: 1000).
  --max-days <N>         Day limit per run (default: 25).
  --seed <N>             Base RNG seed for reproducible results (default: 1337).
  --day-policy <mode>    How cats are admitted each day:
                           always_fill     (default) keep drawing until full/win/bust
                           stop_at_2_noise stop at 2 Noise if noisy cats remain outside
                           risk_threshold  stop at 2 Noise if bust risk > --max-bust-risk
                           all             compare all 3 day policies side by side
  --max-bust-risk <f>    Bust risk threshold for risk_threshold mode (default: 0.25).
  --strict               Save Popularity for the current unfinished buy step (default).
  --opportunistic        Buy highest-priority affordable cat from --buy.
  --star <cat_key>       Star Cat to auto-append if --buy omits one (default: cheapest in pool / party_cat).
  --star-count <N>       Target Star Cat count for auto-appended star phase (default: 99 = unlimited).
  --buy-star-early       Buy a Star Cat immediately whenever Popularity >= Star cost.
  --no-auto-star         Do not auto-append a Star Cat to --buy.
  --no-abilities         Disable active ability heuristics during the day.
  --no-upgrade           Never spend Cash on Cat Tower upgrades.
  --max-tower <N>        Cap Cat Tower upgrades at N slots (default: 99).
  --min-cash <N>         Keep at least $N Cash unspent (buffers against negative-cash cats).
  --all-scenarios        Benchmark a baseline strategy across all 10 preset scenarios.
  --config <file.json>   Run a batch of strategies defined in a JSON file.
  --json <file.json>     Write detailed simulation results to JSON.
""")

func _scenario_num_to_id(num: int) -> int:
	if num >= 1 and num <= GameConstants.PRESET_SCENARIO_IDS.size():
		return GameConstants.PRESET_SCENARIO_IDS[num - 1]
	if GameSimulatorScript.SCENARIO_MAP.has(num):
		return num
	return -1

func _decode_short_bitmask(code: String) -> int:
	var clean = code.strip_edges().to_upper().replace("-", "").replace(" ", "")
	if clean.is_empty() or clean.length() > 12:
		return -1
	var result: int = 0
	for i in range(clean.length()):
		var idx = SHORT_CODE_ALPHABET.find(clean[i])
		if idx == -1:
			return -1
		result = result * 36 + idx
	return result

func _decode_share_code_pool(code: String) -> Array[String]:
	var pool: Array[String] = []
	var bitmask: int = _decode_short_bitmask(code)
	if bitmask <= 0:
		return pool
	for i in range(ALL_CATS_FOR_CODE.size()):
		if (bitmask >> i) & 1:
			pool.append(ALL_CATS_FOR_CODE[i])
	return pool

func _build_baseline_strategy_for_scenario(sim: GameSimulatorScript, scenario_id: int, day_policy: String) -> SimStrategyScript:
	# Generic automated baseline: pick 1 strong Cash cat, 1 Noise-control cat, 1 strong Pop cat, then cheapest Star Cat.
	var pool = sim.get_scenario_pool_keys(scenario_id)
	var best_cash_k = ""
	var best_cash_score = -999.0
	var best_quiet_k = ""
	var best_pop_k = ""
	var best_pop_score = -999.0

	for k in pool:
		var t = sim.load_cat_template(k)
		if t == null or t.star:
			continue
		if t.trouble < 0 and best_quiet_k.is_empty():
			best_quiet_k = k
		elif t.ability_type == Cat.AbilityType.SILENCE_CATS and best_quiet_k.is_empty():
			best_quiet_k = k
		var cash_metric = float(t.cash) * 3.0 - float(t.cost) * 0.25 - (2.0 if t.trouble > 0 else 0.0)
		if t.ability_type == Cat.AbilityType.SCORE_CASH:
			cash_metric += 6.0
		elif t.ability_type == Cat.AbilityType.SHAKE_MARACAS:
			cash_metric += float(Cat.MARACAS_SHAKE_CASH) * 2.6
		if t.cash > 0 or t.ability_type == Cat.AbilityType.SCORE_CASH or t.ability_type == Cat.AbilityType.SHAKE_MARACAS:
			if cash_metric > best_cash_score:
				best_cash_score = cash_metric
				best_cash_k = k
		var pop_metric = float(t.popularity) * 2.0 - float(t.cost) * 0.2 + (float(t.cash) * 0.5) - (1.8 if (t.trouble > 0 or t.ability_type == Cat.AbilityType.SET_NOISE_TWO or t.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE) else 0.0)
		if t.ability_type == Cat.AbilityType.SCORE_POP:
			pop_metric += 5.5
		if pop_metric > best_pop_score:
			best_pop_score = pop_metric
			best_pop_k = k

	var steps: Array[String] = []
	if not best_cash_k.is_empty():
		steps.append(best_cash_k + ":3")
	if not best_quiet_k.is_empty() and best_quiet_k != best_cash_k:
		steps.append(best_quiet_k + ":3")
	if not best_pop_k.is_empty() and best_pop_k != best_cash_k and best_pop_k != best_quiet_k:
		steps.append(best_pop_k + ":4")

	var st = SimStrategyScript.from_buy_spec(
		GameConstants.SCENARIO_NAMES.get(scenario_id, "Scenario %d" % scenario_id),
		", ".join(steps),
		day_policy,
		false,
		true
	)
	return st

func _strategy_from_opts(label: String, buy_spec: String, opts: Dictionary, day_policy_override: String = "") -> SimStrategyScript:
	var st = SimStrategyScript.from_buy_spec(
		label,
		buy_spec,
		day_policy_override if not day_policy_override.is_empty() else str(opts["day_policy"]),
		bool(opts["strict_order"]),
		bool(opts["use_abilities"])
	)
	st.max_bust_risk = float(opts["max_bust_risk"])
	st.auto_star_fallback = bool(opts["auto_star"])
	st.fallback_star_cat = str(opts["star_cat"])
	st.fallback_star_count = int(opts["star_count"])
	st.buy_star_immediately_when_affordable = bool(opts["buy_star_early"])
	st.upgrade_tower = bool(opts["upgrade_tower"])
	st.max_tower_size = int(opts["max_tower_size"])
	st.min_cash_reserve = int(opts["min_cash_reserve"])
	return st

func _load_config_jobs(path: String, sim: GameSimulatorScript, default_opts: Dictionary) -> Array[Dictionary]:
	var jobs: Array[Dictionary] = []
	var f = FileAccess.open(path, FileAccess.READ)
	if f == null:
		printerr("Could not open config file: " + path)
		return jobs
	var parsed = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary or parsed is Array):
		printerr("Invalid JSON config: " + path)
		return jobs
	var entries: Array = parsed.get("strategies", []) if parsed is Dictionary else parsed
	var default_trials: int = int(parsed.get("trials", default_opts["trials"])) if parsed is Dictionary else int(default_opts["trials"])
	var default_seed: int = int(parsed.get("seed", default_opts["seed"])) if parsed is Dictionary else int(default_opts["seed"])

	for item in entries:
		if not (item is Dictionary):
			continue
		var st = SimStrategyScript.new()
		st.name = str(item.get("name", "Strategy"))
		if item.has("buy"):
			st.buy_plan = SimStrategyScript.parse_buy_plan(str(item["buy"]))
		elif item.has("buy_plan") and item["buy_plan"] is Array:
			for step in item["buy_plan"]:
				if step is Dictionary:
					st.buy_plan.append({"cat": SimStrategyScript.resolve_cat_key(str(step.get("cat", ""))), "count": int(step.get("count", 4))})
		st.day_policy = str(item.get("day_policy", default_opts["day_policy"]))
		st.max_bust_risk = float(item.get("max_bust_risk", default_opts["max_bust_risk"]))
		st.strict_order = bool(item.get("strict_order", default_opts["strict_order"]))
		st.use_abilities = bool(item.get("use_abilities", default_opts["use_abilities"]))
		st.auto_star_fallback = bool(item.get("auto_star_fallback", default_opts["auto_star"]))
		st.fallback_star_cat = str(item.get("fallback_star_cat", default_opts["star_cat"]))
		st.fallback_star_count = int(item.get("fallback_star_count", default_opts["star_count"]))
		st.buy_star_immediately_when_affordable = bool(item.get("buy_star_immediately_when_affordable", default_opts["buy_star_early"]))
		st.upgrade_tower = bool(item.get("upgrade_tower", default_opts["upgrade_tower"]))
		st.max_tower_size = int(item.get("max_tower_size", default_opts["max_tower_size"]))
		st.min_cash_reserve = int(item.get("min_cash_reserve", default_opts["min_cash_reserve"]))

		var sid: int = _scenario_num_to_id(int(item["scenario"])) if item.has("scenario") else -1
		var pool: Array[String] = []
		if item.has("code") and not str(item["code"]).is_empty():
			pool = _decode_share_code_pool(str(item["code"]))
		elif item.has("pool") and item["pool"] is Array:
			for pk in item["pool"]:
				pool.append(str(pk))

		jobs.append({
			"strategy": st,
			"scenario_id": sid,
			"pool": pool,
			"trials": int(item.get("trials", default_trials)),
			"seed": int(item.get("seed", default_seed)),
		})
	return jobs

func _print_single_report(res: Dictionary) -> void:
	print("")
	print("=========================================================================")
	print("Strategy : %s" % res["strategy_name"])
	print("Scenario : %s" % res["scenario_name"])
	print("Buy Plan : %s  (%s)" % [res["plan_summary"], "strict order" if res["strict_order"] else "opportunistic"])
	print("Day Mode : %s  |  Abilities: %s  |  Trials: %d  (%d ms)" % [
		res["day_policy"],
		"ON" if res["use_abilities"] else "OFF",
		res["trials"],
		res["elapsed_ms"],
	])
	for w in res["warnings"]:
		print("  [WARN] %s" % w)
	print("-------------------------------------------------------------------------")
	print("  WIN RATE       : %5.1f%%  (±%.1f%% 95%% CI)   [%d W / %d L]" % [
		res["win_rate_pct"], res["ci_95_pct"], res["wins"], res["losses"]
	])
	if res["wins"] > 0:
		print("  CLEAR DAY      : avg %.1f  |  median %.0f  |  fastest %d  |  slowest %d" % [
			res["avg_win_day"], res["median_win_day"], res["fastest_win_day"], res["slowest_win_day"]
		])
	else:
		print("  CLEAR DAY      : — (no wins)")
	print("  BUST RATE      : %5.1f%% of days  (avg %.2f noise + %.2f overflow / run)" % [
		res["bust_rate_pct"], res["avg_noise_busts"], res["avg_overflow_busts"]
	])
	print("  ECONOMY        : avg tower %.1f slots  |  avg deck %.1f cats  |  avg IOUs %.2f" % [
		res["avg_final_tower"], res["avg_final_deck"], res["avg_ious"]
	])
	print("  STAR TIMING    : avg %.2f stars owned  |  1st star day %.1f  |  4th star day %.1f (%.1f%% reached 4★)" % [
		res["avg_stars_owned"], res["avg_first_star_day"], res["avg_fourth_star_day"], res["pct_reached_4_stars"]
	])
	if res["losses"] > 0:
		print("  LOSS REASONS   : %d never bought 4★  |  %d owned 4★+ but failed to land 4 on tower" % [
			res["losses_under_4_stars"], res["losses_had_4_stars"]
		])
	print("=========================================================================")

func _print_comparison_table(results: Array[Dictionary]) -> void:
	print("")
	print("COMPARISON SUMMARY")
	print("%-34s | %9s | %7s | %6s | %5s | %5s | %6s | %s" % [
		"Strategy / Scenario", "Win Rate", "AvgDay", "Bust%", "Tower", "Deck", "4★Day", "Buy Plan"
	])
	print("-".repeat(124))
	for r in results:
		var lbl = str(r["strategy_name"])
		if lbl.length() > 34:
			lbl = lbl.substr(0, 31) + "..."
		var win_day_str = ("%5.1f" % r["avg_win_day"]) if r["wins"] > 0 else "    —"
		var star4_str = ("%5.1f" % r["avg_fourth_star_day"]) if r["pct_reached_4_stars"] > 0.0 else "    —"
		print("%-34s | %5.1f%%±%2.0f | %7s | %5.1f%% | %5.1f | %5.1f | %6s | %s" % [
			lbl,
			r["win_rate_pct"],
			r["ci_95_pct"],
			win_day_str,
			r["bust_rate_pct"],
			r["avg_final_tower"],
			r["avg_final_deck"],
			star4_str,
			r["plan_summary"],
		])

func _run() -> void:
	var opts = _parse_user_args()
	if opts["help"]:
		_print_help()
		quit(0)
		return

	var sim = GameSimulatorScript.new()
	sim.max_days = int(opts["max_days"])
	var jobs: Array[Dictionary] = []

	if not str(opts["config_path"]).is_empty():
		jobs = _load_config_jobs(str(opts["config_path"]), sim, opts)
	elif bool(opts["all_scenarios"]):
		var policy = "stop_at_2_noise" if str(opts["day_policy"]) == "all" else str(opts["day_policy"])
		for sid in GameConstants.PRESET_SCENARIO_IDS:
			var st = _build_baseline_strategy_for_scenario(sim, sid, policy)
			st.use_abilities = bool(opts["use_abilities"])
			st.upgrade_tower = bool(opts["upgrade_tower"])
			jobs.append({
				"strategy": st,
				"scenario_id": sid,
				"pool": [] as Array[String],
				"trials": int(opts["trials"]),
				"seed": int(opts["seed"]),
			})
	else:
		var specs: Array = opts["buy_specs"]
		if specs.is_empty():
			specs.append("fortune:4, sshhh:4, rave:4")
		var sid: int = _scenario_num_to_id(int(opts["scenario_num"])) if int(opts["scenario_num"]) >= 0 else -1
		var pool: Array[String] = []
		if not str(opts["code"]).is_empty():
			pool = _decode_share_code_pool(str(opts["code"]))
		elif not opts["pool"].is_empty():
			for pk in opts["pool"]:
				pool.append(str(pk))

		var policies: Array = ["always_fill", "stop_at_2_noise", "risk_threshold"] if str(opts["day_policy"]) == "all" else [str(opts["day_policy"])]
		for spec in specs:
			for pol in policies:
				var pol_str: String = str(pol)
				var label = str(spec) if policies.size() == 1 else ("%s [%s]" % [str(spec), pol_str])
				var st = _strategy_from_opts(label, str(spec), opts, pol_str)
				jobs.append({
					"strategy": st,
					"scenario_id": sid,
					"pool": pool,
					"trials": int(opts["trials"]),
					"seed": int(opts["seed"]),
				})

	var results: Array[Dictionary] = []
	for job in jobs:
		var res = sim.run_batch(job["strategy"], job["trials"], job["scenario_id"], job["pool"], job["seed"])
		results.append(res)
		if jobs.size() <= 4:
			_print_single_report(res)

	if results.size() > 1:
		_print_comparison_table(results)

	if not str(opts["json_out"]).is_empty():
		var out_file = FileAccess.open(str(opts["json_out"]), FileAccess.WRITE)
		if out_file != null:
			out_file.store_string(JSON.stringify(results, "\t"))
			out_file.close()
			print("\nSaved JSON report to: " + str(opts["json_out"]))
		else:
			printerr("Failed to write JSON report to: " + str(opts["json_out"]))

	quit(0)
