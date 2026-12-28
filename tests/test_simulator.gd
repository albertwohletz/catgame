extends "res://tests/test_suite.gd"

const GameConstants = preload("res://game_constants.gd")
const SimStrategyScript = preload("res://sim/sim_strategy.gd")
const GameSimulatorScript = preload("res://sim/game_simulator.gd")

func get_suite_name() -> String:
	return "BalanceSimulatorTests"

func get_tests() -> Array[String]:
	return [
		"test_strategy_alias_resolution_and_buy_plan_parsing",
		"test_simulator_is_deterministic_with_same_seed",
		"test_simulator_enforces_stock_cap_star_win_and_zero_star_loss",
		"test_simulator_scenario_pools_match_game_select",
		"test_simulator_fortune_sshhh_rave_batch_and_policy_comparison",
		"test_simulator_maracas_rework_rules_and_cash_engine",
		"test_simulator_bongo_set_noise_to_two_mechanics",
		"test_simulator_tnr_cat_permanent_deck_removal",
		"test_simulator_cat_al_gaib_and_bamboozle_mechanics",
	]

func test_strategy_alias_resolution_and_buy_plan_parsing() -> void:
	assert_eq(SimStrategyScript.resolve_cat_key("Fortune Cat"), "fortune_cat")
	assert_eq(SimStrategyScript.resolve_cat_key("Sshhh"), "quiet_cat")
	assert_eq(SimStrategyScript.resolve_cat_key("Rave Cat"), "rave_cat")
	assert_eq(SimStrategyScript.resolve_cat_key("Barista"), "coffee_cat")
	assert_eq(SimStrategyScript.resolve_cat_key("DBZ"), "super_saiyan_cat")
	assert_eq(SimStrategyScript.resolve_cat_key("Vulcan"), "spock_cat")

	var plan = SimStrategyScript.parse_buy_plan("fortune:4, sshhh:4, rave:4, party:*")
	assert_eq(plan.size(), 4)
	assert_eq(plan[0]["cat"], "fortune_cat")
	assert_eq(plan[0]["count"], 4)
	assert_eq(plan[1]["cat"], "quiet_cat")
	assert_eq(plan[2]["cat"], "rave_cat")
	assert_eq(plan[3]["cat"], "party_cat")
	assert_eq(plan[3]["count"], 99)

func test_simulator_is_deterministic_with_same_seed() -> void:
	var sim = GameSimulatorScript.new()
	var st = SimStrategyScript.from_buy_spec("DetTest", "fortune:4, sshhh:4, rave:4", "always_fill", true, true)
	var a = sim.run_batch(st, 30, -1, [], 4242)
	var b = sim.run_batch(st, 30, -1, [], 4242)
	assert_eq(a["wins"], b["wins"], "Identical seeds must produce identical win count")
	assert_eq(a["avg_final_tower"], b["avg_final_tower"], "Identical seeds must produce identical avg tower size")
	assert_eq(a["avg_noise_busts"], b["avg_noise_busts"], "Identical seeds must produce identical bust stats")

func test_simulator_enforces_stock_cap_star_win_and_zero_star_loss() -> void:
	var sim = GameSimulatorScript.new()

	# Strategy that refuses to buy any Star Cats must have 0% win rate!
	var no_star = SimStrategyScript.from_buy_spec("NoStars", "fortune:4, sshhh:4", "stop_at_2_noise", true, true)
	no_star.auto_star_fallback = false
	var res_no_star = sim.run_batch(no_star, 20, 0, [], 100)
	assert_eq(res_no_star["wins"], 0, "Buying zero Star Cats must win 0% of runs")
	assert_eq(res_no_star["losses_under_4_stars"], 20)

	# Normal cat stock cap: requesting 99 copies of Fortune Cat still caps at 4 copies
	var cap_st = SimStrategyScript.from_buy_spec("CapCheck", "fortune:99", "stop_at_2_noise", true, true)
	cap_st.auto_star_fallback = false
	var pool = sim.build_pool_for_strategy(cap_st, 0)
	var plan_info = sim.resolve_effective_buy_plan(cap_st, pool)
	assert_eq(plan_info["plan"][0]["count"], 4, "Normal cats must cap at 4 copies in shop")

	# Auto-star fallback appends scenario's cheapest Star Cat when omitted
	var auto_st = SimStrategyScript.from_buy_spec("AutoStar", "fortune:2, quiet:2", "stop_at_2_noise", true, true)
	var pool_s1 = sim.build_pool_for_strategy(auto_st, 0)
	var plan_s1 = sim.resolve_effective_buy_plan(auto_st, pool_s1)["plan"]
	assert_eq(plan_s1.size(), 3, "Auto-star fallback should append Star Cat step")
	assert_eq(plan_s1[2]["cat"], "party_cat", "Scenario 1 cheapest Star Cat is party_cat")

func test_simulator_scenario_pools_match_game_select() -> void:
	var GameSelectScene = preload("res://game_select.tscn")
	var gs = GameSelectScene.instantiate()
	tree.root.add_child(gs)
	await wait_frames(1)
	var sim = GameSimulatorScript.new()
	for sid in GameConstants.PRESET_SCENARIO_IDS:
		assert_true(GameSimulatorScript.SCENARIO_MAP.has(sid), "Simulator SCENARIO_MAP includes scenario %d" % sid)
		assert_eq(sim.get_scenario_pool_keys(sid).size(), gs.scenario_map[sid].size(),
			"Simulator scenario %d pool size matches GameSelect" % sid)
		for k in gs.scenario_map[sid]:
			assert_true(k in sim.get_scenario_pool_keys(sid), "Simulator scenario %d includes %s" % [sid, k])
	await free_node(gs)

func test_simulator_fortune_sshhh_rave_batch_and_policy_comparison() -> void:
	var sim = GameSimulatorScript.new()
	var st_fill = SimStrategyScript.from_buy_spec("FSR AlwaysFill", "fortune:4, sshhh:4, rave:4", "always_fill", true, true)
	var st_safe = SimStrategyScript.from_buy_spec("FSR StopAt2", "fortune:4, sshhh:4, rave:4", "stop_at_2_noise", true, true)
	var r_fill = sim.run_batch(st_fill, 50, -1, [], 9001)
	var r_safe = sim.run_batch(st_safe, 50, -1, [], 9001)
	assert_eq(r_fill["trials"], 50)
	assert_eq(r_fill["wins"] + r_fill["losses"], 50)
	assert_true(r_fill["avg_final_tower"] > 5.0, "Fortune Cat Cash should fund Cat Tower upgrades")
	assert_true(r_fill["bust_rate_pct"] >= r_safe["bust_rate_pct"], "Always-fill should bust at least as often as stop-at-2-noise")
	assert_eq(r_fill["warnings"].size(), 0)

func test_simulator_maracas_rework_rules_and_cash_engine() -> void:
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 777

	# 1. Verify Barista does not refresh shaken Maracas in simulator
	var m = sim.instantiate_cat("maracas_cat", rng)
	var bar = sim.instantiate_cat("coffee_cat", rng)
	m.apply_maracas_shake()
	var st = SimStrategyScript.from_buy_spec("MTest", "maracas:4, party:*", "stop_at_2_noise", true, true)
	var ds: Dictionary = {
		"day": 1, "tower_size": 5,
		"cats_inside": [m, bar] as Array[Cat],
		"cats_outside": [] as Array[Cat],
		"next_cat": null, "trouble": 1, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_false(sim._run_active_abilities(ds, st, rng, true), "Barista should not fire solely for an unrefreshable Maracas Cat")
	assert_true(m.ability_used, "Maracas Cat remains used")

	# 2. Verify Librarian at 2 Noise silences unshaken Maracas Cat and locks its shake
	var m2 = sim.instantiate_cat("maracas_cat", rng)
	var lib = sim.instantiate_cat("therapist_cat", rng)
	var r1 = sim.instantiate_cat("troublemaker_cat", rng)
	var r2 = sim.instantiate_cat("troublemaker_cat", rng)
	var ds2: Dictionary = {
		"day": 1, "tower_size": 5,
		"cats_inside": [r1, r2, m2, lib] as Array[Cat],
		"cats_outside": [] as Array[Cat],
		"next_cat": null, "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds2, st, rng, true), "Librarian fires at 2 Noise")
	assert_true(m2.silenced, "Librarian silences unshaken Maracas Cat in simulator")
	assert_false(m2.has_active_ability(), "Silenced Maracas Cat cannot shake in simulator")
	assert_eq(m2.cash, 0)

	# 3. Verify Maracas batch funds tower upgrades via SHAKE_MARACAS
	var res = sim.run_batch(st, 30, -1, [], 2025)
	assert_eq(res["trials"], 30)
	assert_true(res["avg_final_tower"] > 5.0, "Reworked Maracas Cat shake should generate Cash to upgrade the Cat Tower")

func test_simulator_bongo_set_noise_to_two_mechanics() -> void:
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 4242

	# 1. Negative noise (-1 from Headphone) -> Bongo adds +2 (capped) -> house trouble = 1
	var hp = sim.instantiate_cat("headphone_cat", rng)
	var b1 = sim.instantiate_cat("bongo_cat", rng)
	var b2 = sim.instantiate_cat("bongo_cat", rng)
	var b3 = sim.instantiate_cat("bongo_cat", rng)
	var ds: Dictionary = {
		"day": 1, "tower_size": 6,
		"cats_inside": [hp] as Array[Cat],
		"cats_outside": [] as Array[Cat],
		"next_cat": b1, "trouble": -1, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	sim._admit_next_cat(ds, rng, false)
	assert_eq(b1.trouble, 2, "Simulator: Bongo entering at -1 Noise adds +2")
	assert_eq(ds["trouble"], 1, "Simulator: -1 + 2 = 1 Noise")

	# 2. Entering at 1 Noise -> Bongo adds +1 -> house trouble = 2
	ds["next_cat"] = b2
	sim._admit_next_cat(ds, rng, false)
	assert_eq(b2.trouble, 1, "Simulator: Bongo entering at 1 Noise adds +1")
	assert_eq(ds["trouble"], 2)

	# 3. Entering at 2 Noise -> Bongo adds +0 -> stays 2 Noise, no bust!
	ds["next_cat"] = b3
	sim._admit_next_cat(ds, rng, false)
	assert_eq(b3.trouble, 0, "Simulator: Bongo entering at 2 Noise adds +0")
	assert_eq(ds["trouble"], 2)
	assert_false(ds["day_over"], "Simulator: Bongo entering at 2 Noise must not bust")

	b1.clean_up()
	b2.clean_up()
	b3.clean_up()
	assert_eq(b1.trouble, 0)
	assert_eq(b2.trouble, 0)
	assert_eq(b3.trouble, 0)

func test_simulator_tnr_cat_permanent_deck_removal() -> void:
	assert_eq(SimStrategyScript.resolve_cat_key("TNRCat"), "tnr_cat")
	assert_eq(SimStrategyScript.resolve_cat_key("tnr"), "tnr_cat")
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 31337
	var tnr = sim.instantiate_cat("tnr_cat", rng)
	var chill = sim.instantiate_cat("chill_cat", rng)
	var roomba = sim.instantiate_cat("troublemaker_cat", rng)
	var rave = sim.instantiate_cat("rave_cat", rng)
	var rave2 = sim.instantiate_cat("rave_cat", rng)
	var hp1 = sim.instantiate_cat("headphone_cat", rng)
	var hp2 = sim.instantiate_cat("headphone_cat", rng)
	var deck: Array[Cat] = [tnr, chill, roomba, rave, rave2, hp1, hp2]
	var st = SimStrategyScript.from_buy_spec("TNRTest", "headphone:2, rave:2, tnr:1, party:*", "risk_threshold", false, true)
	var ds: Dictionary = {
		"day": 10, "tower_size": 7, "deck": deck,
		"cats_inside": [tnr, chill, roomba, rave, rave2, hp1, hp2] as Array[Cat],
		"cats_outside": [] as Array[Cat],
		"next_cat": null, "trouble": 0, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds, st, rng, true), "TNRCat should activate at end of day to remove Chill Cat")
	assert_true(tnr.ability_used)
	assert_false(deck.has(chill), "Chill Cat must be permanently erased from simulator deck")
	assert_true(deck.has(roomba), "Noisy Roomba Cat must never be removed by TNRCat")

func test_simulator_cat_al_gaib_and_bamboozle_mechanics() -> void:
	assert_eq(SimStrategyScript.resolve_cat_key("Cat-Al-Gaib"), "cat_al_gaib")
	assert_eq(SimStrategyScript.resolve_cat_key("BamboozleCat"), "bamboozle_cat")
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 4242

	var b1 = sim.instantiate_cat("bamboozle_cat", rng)
	var b2 = sim.instantiate_cat("bamboozle_cat", rng)
	var b3 = sim.instantiate_cat("bamboozle_cat", rng)
	var r1 = sim.instantiate_cat("troublemaker_cat", rng)
	var r2 = sim.instantiate_cat("troublemaker_cat", rng)
	var gaib = sim.instantiate_cat("cat_al_gaib", rng)

	# _calc_noisy_outside respects trouble level for BamboozleCat
	assert_eq(sim._calc_noisy_outside([b1] as Array[Cat], 0), 0, "BamboozleCat is safe at 0 noise")
	assert_eq(sim._calc_noisy_outside([b1] as Array[Cat], 1), 0, "BamboozleCat is safe at 1 noise")
	assert_eq(sim._calc_noisy_outside([b1] as Array[Cat], 2), 1, "BamboozleCat is lethal at 2 noise")

	var ds: Dictionary = {
		"day": 5, "tower_size": 8, "cats_inside": [] as Array[Cat],
		"cats_outside": [] as Array[Cat], "next_cat": null, "trouble": 0,
		"house_full": false, "day_over": false, "lost_noise": false,
		"lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	# At 0 noise -> BamboozleCat adds 0 noise
	ds["next_cat"] = b1
	sim._admit_next_cat(ds, rng, false)
	assert_eq(b1.trouble, 0)
	assert_eq(ds["trouble"], 0)
	# Bring trouble to 1 -> BamboozleCat adds 0 noise
	ds["next_cat"] = r1
	sim._admit_next_cat(ds, rng, false)
	assert_eq(ds["trouble"], 1)
	ds["next_cat"] = b2
	sim._admit_next_cat(ds, rng, false)
	assert_eq(b2.trouble, 0)
	assert_eq(ds["trouble"], 1)
	# Bring trouble to 2, admit Cat-Al-Gaib, let Cat-Al-Gaib PEEK and kick b3 outside!
	ds["next_cat"] = r2
	sim._admit_next_cat(ds, rng, false)
	ds["next_cat"] = gaib
	sim._admit_next_cat(ds, rng, false)
	assert_eq(ds["trouble"], 2)
	ds["cats_outside"].assign([b3])
	var st = SimStrategyScript.from_buy_spec("GaibTest", "bamboozle:3, cat_al_gaib:*", "risk_threshold", false, true)
	assert_true(sim._run_active_abilities(ds, st, rng, false), "Cat-Al-Gaib should activate Peek")
	assert_true(gaib.ability_used)
	assert_null(ds["next_cat"], "Cat-Al-Gaib should kick BamboozleCat at 2 Noise to avoid BAMBOOZLED")
	assert_false(ds["day_over"])

	# Directly admitting b3 at 2 Noise busts the day!
	ds["next_cat"] = b3
	sim._admit_next_cat(ds, rng, false)
	assert_eq(b3.trouble, 1, "BamboozleCat entering at 2 Noise adds +1 Noise")
	assert_eq(ds["trouble"], 3)
	assert_true(ds["day_over"] and ds["lost_noise"], "BamboozleCat at 2 Noise busts the day")
	b3.clean_up()
	assert_eq(b3.trouble, 0)
