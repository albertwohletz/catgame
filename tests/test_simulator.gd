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
