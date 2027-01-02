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
		"test_simulator_peek_waits_for_noise_or_star_hunt",
		"test_simulator_bug_catcher_score_and_return",
		"test_simulator_star_swap_holds_for_noise_two_or_win",
		"test_simulator_fetch_waits_for_noise_or_full_slot_fill",
		"test_simulator_boot_lookahead_and_clean_day_preservation",
		"test_simulator_silence_preserves_dj_rave_on_clean_day",
		"test_simulator_librarian_silences_all_noisy_and_guards_trigger",
		"test_simulator_witch_stacks_carry_for_photographer_and_avoids_tnr",
		"test_simulator_barista_waits_while_safe_to_draw",
		"test_simulator_teleport_ev_synergies_and_keeps_good_board",
		"test_simulator_chained_extra_cats_overflow_tower",
		"test_simulator_bust_salvage_pick_one_any",
		"test_simulator_gambler_2d6_integration",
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

	# 2. Verify Librarian at 2 Noise leaves unshaken Maracas Cat unsilenced and still shakeable
	var m2 = sim.instantiate_cat("maracas_cat", rng)
	var lib = sim.instantiate_cat("therapist_cat", rng)
	var r1 = sim.instantiate_cat("troublemaker_cat", rng)
	var r2 = sim.instantiate_cat("troublemaker_cat", rng)
	var r3 = sim.instantiate_cat("troublemaker_cat", rng)
	var fort2 = sim.instantiate_cat("fortune_cat", rng)
	var ds2: Dictionary = {
		"day": 1, "tower_size": 7,
		"cats_inside": [r1, r2, m2, lib] as Array[Cat],
		"cats_outside": [r3, fort2] as Array[Cat],
		"next_cat": null, "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds2, st, rng, true), "Librarian fires at 2 Noise")
	assert_false(m2.silenced, "Librarian leaves unshaken Maracas Cat unsilenced in simulator")
	assert_true(m2.has_active_ability(), "Unshaken Maracas Cat remains shakeable after Librarian in simulator")
	assert_eq(m2.cash, 0)
	assert_eq(lib.popularity, 0, "Librarian loses -2 Pop for 2 noisy Roombas (not unshaken Maracas)")
	assert_true(m2.apply_maracas_shake(), "Unshaken Maracas Cat can shake after Librarian")
	assert_eq(m2.cash, 3)
	assert_eq(m2.trouble, 1)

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

func test_simulator_peek_waits_for_noise_or_star_hunt() -> void:
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 9001
	var st = SimStrategyScript.from_buy_spec("PeekTiming", "amogus:2, party:*", "risk_threshold", false, true)

	# 1. At 0 Noise with plenty of tower room and not hunting Stars, Sus Cat must HOLD Peek
	var sus = sim.instantiate_cat("amogus_cat", rng)
	var chill = sim.instantiate_cat("chill_cat", rng)
	var roomba = sim.instantiate_cat("troublemaker_cat", rng)
	var ds_hold: Dictionary = {
		"day": 3, "tower_size": 8,
		"cats_inside": [sus] as Array[Cat],
		"cats_outside": [chill, roomba] as Array[Cat],
		"next_cat": null, "trouble": 0, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_false(sim._run_active_abilities(ds_hold, st, rng, false), "Peek should wait at 0 Noise when not tight on slots or hunting Stars")
	assert_false(sus.ability_used, "Sus Cat keeps its Peek saved for 2/3 Noise")

	# 2. At 2 Noise with a noisy cat outside, Sus Cat fires Peek and kicks the noisy cat
	var ds_noise: Dictionary = {
		"day": 3, "tower_size": 8,
		"cats_inside": [sus] as Array[Cat],
		"cats_outside": [roomba] as Array[Cat],
		"next_cat": null, "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds_noise, st, rng, false), "Peek fires at 2/3 Noise with noisy cats outside")
	assert_true(sus.ability_used)
	assert_null(ds_noise["next_cat"], "Peek kicks the noisy Roomba at 2/3 Noise")

	# 3. During a Star hunt on a tight tower (deck > tower, <= 3 slots left), Sus Cat fires Peek at 0 Noise and kicks filler
	sus.ability_used = false
	var p1 = sim.instantiate_cat("party_cat", rng)
	var p2 = sim.instantiate_cat("party_cat", rng)
	var p3 = sim.instantiate_cat("party_cat", rng)
	var p4 = sim.instantiate_cat("party_cat", rng)
	var c1 = sim.instantiate_cat("chill_cat", rng)
	var c2 = sim.instantiate_cat("chill_cat", rng)
	var ds_star: Dictionary = {
		"day": 18, "tower_size": 5,
		"cats_inside": [sus, p1, p2] as Array[Cat],
		"cats_outside": [c1, c2, p3, p4] as Array[Cat],
		"next_cat": null, "trouble": 0, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds_star, st, rng, false), "Peek fires during tight Star hunt even at 0 Noise")
	assert_true(sus.ability_used)

func test_simulator_bug_catcher_score_and_return() -> void:
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 4242
	var st = SimStrategyScript.from_buy_spec("BugCatcherSR", "bug_catcher:3, super_saiyan_cat:2, party:*", "risk_threshold", false, true)

	# 1. Protected from TNR removal despite 0 Pop / $0 Cash stats
	var bc = sim.instantiate_cat("bug_catcher", rng)
	assert_eq(bc.cost, 7)
	assert_eq(bc.popularity, 0)
	assert_eq(bc.cash, 0)
	assert_eq(bc.ability_type, Cat.AbilityType.SCORE_AND_RETURN)
	assert_true(sim._tnr_is_protected_utility(bc), "TNRCat must protect Bug Catcher as utility")

	# 2. Mid-day DBZ Cat synergy: scores DBZ, sends it outside, and re-entry gives +1 permanent Pop!
	var dbz = sim.instantiate_cat("super_saiyan_cat", rng)
	dbz.on_enter()
	var ds_dbz: Dictionary = {
		"day": 6, "tower_size": 8,
		"cats_inside": [bc, dbz] as Array[Cat],
		"cats_outside": [] as Array[Cat],
		"next_cat": null, "trouble": 0, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds_dbz, st, rng, false), "Bug Catcher fires on DBZ Cat with empty outside")
	assert_true(bc.ability_used)
	assert_eq(ds_dbz["total_pop"], 1, "Bug Catcher banks DBZ Cat's current Pop")
	assert_true(dbz in ds_dbz["cats_outside"], "DBZ Cat moved to cats_outside")
	sim._admit_next_cat(ds_dbz, rng, false)
	assert_eq(dbz.popularity, 2, "Re-admitting DBZ Cat permanently scales it to +2 Pop")

	# 3. Noise relief on Bongo Cat at 2 Noise: banks +7 Pop and clears its enter noise!
	bc.ability_used = false
	var bongo = sim.instantiate_cat("bongo_cat", rng)
	bongo.apply_bongo_enter_noise(0)
	var chill = sim.instantiate_cat("chill_cat", rng)
	var ds_bongo: Dictionary = {
		"day": 8, "tower_size": 8,
		"cats_inside": [bc, bongo] as Array[Cat],
		"cats_outside": [chill] as Array[Cat],
		"next_cat": null, "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds_bongo, st, rng, false), "Bug Catcher scores & bounces Bongo Cat at 2 Noise")
	assert_eq(ds_bongo["total_pop"], 7, "Bongo Cat's +7 Pop banked")
	assert_eq(ds_bongo["trouble"], 0, "House noise cleared to 0")
	assert_eq(bongo.trouble, 0, "Bongo Cat enter noise reset outside")
	assert_true(bongo in ds_bongo["cats_outside"])

func test_simulator_star_swap_holds_for_noise_two_or_win() -> void:
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 10101
	var st = SimStrategyScript.from_buy_spec("StarSwapTest", "trampoline:2, fortune:2, party:*", "risk_threshold", false, true)

	var tramp = sim.instantiate_cat("trampoline_cat", rng)
	var fort = sim.instantiate_cat("fortune_cat", rng)
	var r1 = sim.instantiate_cat("troublemaker_cat", rng)
	var r2 = sim.instantiate_cat("troublemaker_cat", rng)
	var star = sim.instantiate_cat("party_cat", rng)
	var chill = sim.instantiate_cat("chill_cat", rng)

	# 1. At 0 Noise with room and < 4 Stars, Trampoline holds its swap
	var ds_hold: Dictionary = {
		"day": 10, "tower_size": 8,
		"cats_inside": [tramp, fort] as Array[Cat],
		"cats_outside": [star, chill, r1] as Array[Cat],
		"next_cat": null, "trouble": 0, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_false(sim._run_active_abilities(ds_hold, st, rng, false), "Trampoline should hold at 0 Noise")
	assert_false(tramp.ability_used)

	# 2. At 2 Noise with noisy cats inside, Trampoline swaps a noisy cat out for the Star Cat!
	var ds_noise: Dictionary = {
		"day": 10, "tower_size": 8,
		"cats_inside": [tramp, fort, r1, r2] as Array[Cat],
		"cats_outside": [star, chill] as Array[Cat],
		"next_cat": null, "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds_noise, st, rng, false), "Trampoline fires at 2 Noise")
	assert_true(tramp.ability_used)
	assert_true(star in ds_noise["cats_inside"], "Star Cat swapped inside")
	assert_true(fort in ds_noise["cats_inside"], "Fortune Cat kept inside")
	assert_eq(ds_noise["trouble"], 1, "Noisy cat swapped out, dropping Noise from 2 to 1")

func test_simulator_fetch_waits_for_noise_or_full_slot_fill() -> void:
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 20202
	var st = SimStrategyScript.from_buy_spec("FetchTest", "fisher:2, coffee:2, fortune:2, party:*", "risk_threshold", false, true)

	var fish = sim.instantiate_cat("fisher_cat", rng)
	var bar = sim.instantiate_cat("coffee_cat", rng)
	var fort = sim.instantiate_cat("fortune_cat", rng)
	var dbz = sim.instantiate_cat("super_saiyan_cat", rng)
	var chill = sim.instantiate_cat("chill_cat", rng)
	var r1 = sim.instantiate_cat("troublemaker_cat", rng)

	# 1. At 0 Noise with 5 open slots and only 1 Fisher (capacity 1 < 3 outside), Fisher holds
	var ds_hold: Dictionary = {
		"day": 5, "tower_size": 6,
		"cats_inside": [fish] as Array[Cat],
		"cats_outside": [fort, chill, r1] as Array[Cat],
		"next_cat": null, "trouble": 0, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_false(sim._run_active_abilities(ds_hold, st, rng, false), "Fisher should wait at 0 Noise when it cannot fill all open slots")
	assert_false(fish.ability_used)

	# 2. With Fisher + Barista (capacity 2) and 2 open slots left, Fisher fires immediately and prioritizes DBZ Cat!
	var ds_fill: Dictionary = {
		"day": 5, "tower_size": 4,
		"cats_inside": [fish, bar] as Array[Cat],
		"cats_outside": [chill, dbz, r1] as Array[Cat],
		"next_cat": null, "trouble": 0, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds_fill, st, rng, false), "Fisher fires when Fetch+Barista capacity covers all open slots")
	assert_true(fish.ability_used)
	assert_true(dbz in ds_fill["cats_inside"], "Fisher picks high-value DBZ Cat over Chill Cat")

	# 3. At 2 Noise, Fisher fires and never picks a busting Roomba
	fish.ability_used = false
	var ds_noise: Dictionary = {
		"day": 5, "tower_size": 8,
		"cats_inside": [fish] as Array[Cat],
		"cats_outside": [fort, r1] as Array[Cat],
		"next_cat": null, "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds_noise, st, rng, false), "Fisher fires at 2 Noise for a safe draw")
	assert_true(fort in ds_noise["cats_inside"], "Fisher pulls safe Fortune Cat at 2 Noise")
	assert_false(ds_noise["day_over"])

func test_simulator_boot_lookahead_and_clean_day_preservation() -> void:
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 30303
	var st = SimStrategyScript.from_buy_spec("BootTest", "knife:2, cookie:2, party:*", "risk_threshold", false, true)

	var knife = sim.instantiate_cat("knife_cat", rng)
	var cookie = sim.instantiate_cat("cookie_cat", rng)
	var photo = sim.instantiate_cat("photographer_cat", rng)
	photo.ability_used = true
	var chill = sim.instantiate_cat("chill_cat", rng)
	var fort = sim.instantiate_cat("fortune_cat", rng)

	# 1. Clean end of day at 1 Noise (cats_outside empty): Knife must NOT self-sabotage by booting Cookie Cat!
	var ds_clean: Dictionary = {
		"day": 8, "tower_size": 6,
		"cats_inside": [knife, cookie] as Array[Cat],
		"cats_outside": [] as Array[Cat],
		"next_cat": null, "trouble": 1, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_false(sim._run_active_abilities(ds_clean, st, rng, true), "Knife must not boot Cookie Cat on a clean day end")
	assert_true(cookie in ds_clean["cats_inside"])

	# 2. Clean end of day with I.O.U. risk (spent Photographer 1/-$1 causes -$1 Cash -> -3 Pop penalty): Knife boots Photographer!
	var ds_iou: Dictionary = {
		"day": 8, "tower_size": 6,
		"cats_inside": [knife, photo] as Array[Cat],
		"cats_outside": [] as Array[Cat],
		"next_cat": null, "trouble": 0, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 5, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds_iou, st, rng, true), "Knife boots negative-Cash Photographer to avoid -$1 I.O.U.")
	assert_false(photo in ds_iou["cats_inside"])

	# 3. Full-tower lookahead: at 0 Noise with Chill (1/0) inside and Fortune ($3) + Cookie (4/$3) outside, Knife boots Chill!
	knife.ability_used = false
	var ds_rep: Dictionary = {
		"day": 6, "tower_size": 2,
		"cats_inside": [knife, chill] as Array[Cat],
		"cats_outside": [fort, cookie] as Array[Cat],
		"next_cat": null, "trouble": 0, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds_rep, st, rng, false), "Knife boots weak Chill Cat on full tower when lookahead EV is higher")
	assert_false(chill in ds_rep["cats_inside"])

func test_simulator_silence_preserves_dj_rave_on_clean_day() -> void:
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 40404
	var st = SimStrategyScript.from_buy_spec("SilenceDJ", "therapist:2, dj:2, cookie:2, party:*", "risk_threshold", false, true)

	var lib = sim.instantiate_cat("therapist_cat", rng)
	var dj = sim.instantiate_cat("dj_cat", rng)
	var r1 = sim.instantiate_cat("troublemaker_cat", rng)
	var r2 = sim.instantiate_cat("troublemaker_cat", rng)
	var ds: Dictionary = {
		"day": 8, "tower_size": 5,
		"cats_inside": [lib, dj, r1, r2] as Array[Cat],
		"cats_outside": [] as Array[Cat],
		"next_cat": null, "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_false(sim._run_active_abilities(ds, st, rng, true), "Librarian must not silence on clean day end when nothing remains to draw")
	assert_false(r1.silenced)
	assert_false(r2.silenced)
	assert_eq(dj.get_cash(ds["cats_inside"]), 4, "DJ Cat retains +$4 Cash bonus from active noise")

func test_simulator_librarian_silences_all_noisy_and_guards_trigger() -> void:
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 40405
	var st = SimStrategyScript.from_buy_spec("LibGuards", "therapist:2, quiet:2, party:*", "risk_threshold", true, true)
	st.max_bust_risk = 0.25

	# 1. Silences ALL 3 still-noisy cats at once when Quiet (-1) + 3 Troublemakers = 2/3 Noise
	var q = sim.instantiate_cat("quiet_cat", rng)
	var r1 = sim.instantiate_cat("troublemaker_cat", rng)
	var r2 = sim.instantiate_cat("troublemaker_cat", rng)
	var r3 = sim.instantiate_cat("troublemaker_cat", rng)
	var r4 = sim.instantiate_cat("troublemaker_cat", rng)
	var fort3 = sim.instantiate_cat("fortune_cat", rng)
	var cookie3 = sim.instantiate_cat("cookie_cat", rng)
	var lib = sim.instantiate_cat("therapist_cat", rng)
	var ds3: Dictionary = {
		"day": 5, "tower_size": 8,
		"cats_inside": [q, r1, r2, r3, lib] as Array[Cat],
		"cats_outside": [r4, fort3, cookie3] as Array[Cat],
		"next_cat": null, "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds3, st, rng, false), "Librarian fires at 2/3 Noise when next draw can bust")
	assert_true(r1.silenced and r2.silenced and r3.silenced, "Librarian silences all 3 noisy cats at once")
	assert_eq(int(ds3["trouble"]), -1, "Trouble drops from 2 to -1 after silencing all 3 noisy cats")
	assert_eq(lib.popularity, -1, "Librarian loses -3 Pop (2 -> -1) for silencing 3 noisy cats")
	lib.clean_up()
	assert_eq(lib.popularity, 2, "Librarian restores to +2 Pop after clean_up")

	# 2. Does NOT fire at 1/3 Noise
	var lib_1n = sim.instantiate_cat("therapist_cat", rng)
	var ra = sim.instantiate_cat("troublemaker_cat", rng)
	var rb = sim.instantiate_cat("troublemaker_cat", rng)
	var ds_1n: Dictionary = {
		"day": 5, "tower_size": 8,
		"cats_inside": [ra, lib_1n] as Array[Cat],
		"cats_outside": [rb] as Array[Cat],
		"next_cat": null, "trouble": 1, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_false(sim._run_active_abilities(ds_1n, st, rng, false), "Librarian must not fire at 1/3 Noise")
	assert_false(lib_1n.ability_used)

	# 3. Does NOT fire at 2/3 Noise if outside cats cannot push Noise to 3/3 (Chill + Bongo)
	var bongo = sim.instantiate_cat("bongo_cat", rng)
	var chill = sim.instantiate_cat("chill_cat", rng)
	var ds_safe_out: Dictionary = {
		"day": 5, "tower_size": 8,
		"cats_inside": [sim.instantiate_cat("troublemaker_cat", rng), sim.instantiate_cat("troublemaker_cat", rng), lib_1n] as Array[Cat],
		"cats_outside": [chill, bongo] as Array[Cat],
		"next_cat": null, "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_false(sim._run_active_abilities(ds_safe_out, st, rng, false), "Librarian must not fire when outside cats cannot cause 3/3 Noise")

	# 4. DOES fire at 2/3 Noise when an unsilenced Schrodinger's Cat (even with stale trouble=0) is outside
	var sch = sim.instantiate_cat("shrodinger_cat", rng)
	assert_eq(sch.trouble, 0)
	var ds_sch: Dictionary = {
		"day": 5, "tower_size": 8,
		"cats_inside": [sim.instantiate_cat("troublemaker_cat", rng), sim.instantiate_cat("troublemaker_cat", rng), lib_1n] as Array[Cat],
		"cats_outside": [sch, sim.instantiate_cat("fortune_cat", rng)] as Array[Cat],
		"next_cat": null, "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds_sch, st, rng, false), "Librarian fires at 2/3 Noise when Schrodinger outside can cause 3/3 Noise")
	assert_eq(int(ds_sch["trouble"]), 0)

	# 5. Respects peeked next_cat: waits before a safe peeked cat, fires before a high-value noisy peeked cat even if outside is empty
	var lib_p = sim.instantiate_cat("therapist_cat", rng)
	var ds_peek_safe: Dictionary = {
		"day": 5, "tower_size": 8,
		"cats_inside": [sim.instantiate_cat("troublemaker_cat", rng), sim.instantiate_cat("troublemaker_cat", rng), lib_p] as Array[Cat],
		"cats_outside": [sim.instantiate_cat("troublemaker_cat", rng)] as Array[Cat],
		"next_cat": sim.instantiate_cat("chill_cat", rng), "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_false(sim._run_active_abilities(ds_peek_safe, st, rng, false), "Librarian waits before admitting a guaranteed-safe peeked cat")

	var ds_peek_noisy: Dictionary = {
		"day": 5, "tower_size": 8,
		"cats_inside": [sim.instantiate_cat("troublemaker_cat", rng), sim.instantiate_cat("troublemaker_cat", rng), lib_p] as Array[Cat],
		"cats_outside": [] as Array[Cat],
		"next_cat": sim.instantiate_cat("cookie_cat", rng), "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds_peek_noisy, st, rng, false), "Librarian fires at 2/3 Noise before a high-value noisy peeked cat even when outside is empty")
	assert_eq(lib_p.popularity, 0, "Librarian loses -2 Pop after silencing 2 noisy cats")

	# 6. If Librarian holds off silence to preserve a clean 2-Noise board (+2 Librarian Pop / DJ), stop cleanly instead of gambling a bust
	var dj = sim.instantiate_cat("dj_cat", rng)
	var lib_dj = sim.instantiate_cat("therapist_cat", rng)
	var out_dj: Array[Cat] = [sim.instantiate_cat("troublemaker_cat", rng)]
	for _k in range(5):
		out_dj.append(sim.instantiate_cat("chill_cat", rng))
	var ds_dj: Dictionary = {
		"day": 5, "tower_size": 5,
		"cats_inside": [dj, sim.instantiate_cat("troublemaker_cat", rng), sim.instantiate_cat("troublemaker_cat", rng), lib_dj] as Array[Cat],
		"cats_outside": out_dj,
		"next_cat": null, "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_false(sim._run_active_abilities(ds_dj, st, rng, false), "Librarian declines to wipe +$4 DJ Cash and -2 Pop for 1 slot")
	assert_false(sim._should_draw_another_cat(ds_dj, st), "Must stop cleanly instead of risking bust at 2/3 Noise with unused Librarian")

	# 7. Even without DJ/Rave, declines paying -2 Pop for 1 weak remaining slot and stops cleanly
	var lib_val = sim.instantiate_cat("therapist_cat", rng)
	var ds_weak_slot: Dictionary = {
		"day": 5, "tower_size": 4,
		"cats_inside": [sim.instantiate_cat("troublemaker_cat", rng), sim.instantiate_cat("troublemaker_cat", rng), lib_val] as Array[Cat],
		"cats_outside": [sim.instantiate_cat("troublemaker_cat", rng), sim.instantiate_cat("chill_cat", rng), sim.instantiate_cat("chill_cat", rng), sim.instantiate_cat("chill_cat", rng), sim.instantiate_cat("chill_cat", rng)] as Array[Cat],
		"next_cat": null, "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_false(sim._run_active_abilities(ds_weak_slot, st, rng, false), "Librarian declines paying -2 Pop just to draw 1 weak Chill/Roomba slot")
	assert_false(sim._should_draw_another_cat(ds_weak_slot, st), "Stops cleanly to bank Librarian's +2 Pop")

func test_simulator_witch_stacks_carry_for_photographer_and_avoids_tnr() -> void:
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 50505
	var st = SimStrategyScript.from_buy_spec("WitchStack", "witch:2, photographer:2, fortune:2, tnr:1, party:*", "risk_threshold", false, true)

	var witch = sim.instantiate_cat("witch_cat", rng)
	var photo = sim.instantiate_cat("photographer_cat", rng)
	var fort = sim.instantiate_cat("fortune_cat", rng)
	var chill = sim.instantiate_cat("chill_cat", rng)
	var tnr = sim.instantiate_cat("tnr_cat", rng)

	# 1. At 0 Noise with room and cats outside, Witch holds its buff
	var ds_hold: Dictionary = {
		"day": 6, "tower_size": 8,
		"deck": [witch, photo, fort, chill, tnr],
		"cats_inside": [witch, chill] as Array[Cat],
		"cats_outside": [photo, fort, tnr] as Array[Cat],
		"next_cat": null, "trouble": 0, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_false(sim._run_active_abilities(ds_hold, st, rng, false), "Witch waits while safe at 0 Noise to find best carry")
	assert_false(witch.ability_used)

	# 2. At end of day with Photographer & TNR in deck, Witch stacks onto Fortune Cat (dual Pop + Cash snap!) instead of Chill Cat
	var ds_stack: Dictionary = {
		"day": 6, "tower_size": 8,
		"deck": [witch, photo, fort, chill, tnr],
		"cats_inside": [witch, chill, fort] as Array[Cat],
		"cats_outside": [] as Array[Cat],
		"next_cat": null, "trouble": 0, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds_stack, st, rng, true), "Witch fires at end of day")
	assert_eq(fort.popularity, 1, "Witch stacks permanent Pop onto Fortune Cat carry for Photographer")
	assert_eq(chill.popularity, 1, "Witch avoids buffing TNR-removable Chill Cat")

func test_simulator_barista_waits_while_safe_to_draw() -> void:
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 60606
	var st = SimStrategyScript.from_buy_spec("BaristaWait", "coffee:2, witch:2, photographer:2, party:*", "risk_threshold", false, true)

	var bar = sim.instantiate_cat("coffee_cat", rng)
	var w1 = sim.instantiate_cat("witch_cat", rng)
	var w2 = sim.instantiate_cat("witch_cat", rng)
	var photo = sim.instantiate_cat("photographer_cat", rng)
	w1.ability_used = true
	w2.ability_used = true

	# At 0 Noise with open slots and un-drawn Photographer outside, Barista holds to hit more targets!
	var ds_hold: Dictionary = {
		"day": 8, "tower_size": 8,
		"cats_inside": [bar, w1, w2] as Array[Cat],
		"cats_outside": [photo] as Array[Cat],
		"next_cat": null, "trouble": 0, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_false(sim._run_active_abilities(ds_hold, st, rng, false), "Barista waits while safe to draw another refreshable cat")
	assert_false(bar.ability_used)

	# At end of day, Barista refreshes both spent Witches!
	assert_true(sim._run_active_abilities(ds_hold, st, rng, true), "Barista fires at end of day")
	assert_true(bar.ability_used)
	assert_false(w1.ability_used)
	assert_false(w2.ability_used)

func test_simulator_teleport_ev_synergies_and_keeps_good_board() -> void:
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 70707
	var st = SimStrategyScript.from_buy_spec("TeleportEV", "wizard:2, super_saiyan:2, knife:2, party:*", "risk_threshold", false, true)

	# 1. Zero-bust DBZ re-entry synergy: empty outside, 0 noisy cats left -> Wizard teleports to double-trigger DBZ Cat!
	var wiz = sim.instantiate_cat("wizard_cat", rng)
	var dbz = sim.instantiate_cat("super_saiyan_cat", rng)
	dbz.on_enter()
	var fort = sim.instantiate_cat("fortune_cat", rng)
	var ds_dbz: Dictionary = {
		"day": 6, "tower_size": 6,
		"cats_inside": [wiz, dbz, fort] as Array[Cat],
		"cats_outside": [] as Array[Cat],
		"next_cat": null, "trouble": 0, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds_dbz, st, rng, true), "Wizard teleports on zero-bust DBZ board for extra permanent scaling")
	assert_true(wiz.ability_used)
	assert_eq(ds_dbz["cats_inside"].size(), 0, "All cats moved back outside")
	assert_true(dbz in ds_dbz["cats_outside"])

	# 2. Great draw on risky deck: Wizard KEEPS the strong board instead of gambling a retry!
	wiz.ability_used = false
	var c1 = sim.instantiate_cat("cookie_cat", rng)
	var c2 = sim.instantiate_cat("cookie_cat", rng)
	var ch = sim.instantiate_cat("chef_cat", rng)
	var r1 = sim.instantiate_cat("troublemaker_cat", rng)
	var r2 = sim.instantiate_cat("troublemaker_cat", rng)
	var r3 = sim.instantiate_cat("troublemaker_cat", rng)
	var r4 = sim.instantiate_cat("troublemaker_cat", rng)
	var chill1 = sim.instantiate_cat("chill_cat", rng)
	var chill2 = sim.instantiate_cat("chill_cat", rng)
	var ds_keep: Dictionary = {
		"day": 8, "tower_size": 5,
		"cats_inside": [wiz, c1, c2, fort, ch] as Array[Cat],
		"cats_outside": [r1, r2, r3, r4, chill1, chill2] as Array[Cat],
		"next_cat": null, "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_false(sim._run_active_abilities(ds_keep, st, rng, true), "Wizard keeps a great full-tower draw instead of teleporting into a risky deck")
	assert_false(wiz.ability_used)

	# 3. Pre-teleport Boot synergy: at 2 Noise with 2 Roombas + Knife + Wizard, Knife boots a Roomba BEFORE Wizard teleports!
	var knife = sim.instantiate_cat("knife_cat", rng)
	var f2 = sim.instantiate_cat("fortune_cat", rng)
	var f3 = sim.instantiate_cat("fortune_cat", rng)
	var ch2 = sim.instantiate_cat("chef_cat", rng)
	var ds_boot_tp: Dictionary = {
		"day": 6, "tower_size": 8,
		"cats_inside": [wiz, knife, r1, r2] as Array[Cat],
		"cats_outside": [f2, f3, ch2, r3] as Array[Cat],
		"next_cat": null, "trouble": 2, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	assert_true(sim._run_active_abilities(ds_boot_tp, st, rng, false), "Knife fires first at 2 Noise to permanently banish a Roomba")
	assert_true(knife.ability_used)
	assert_eq(ds_boot_tp["trouble"], 1, "One Roomba permanently booted before retry")

func test_simulator_chained_extra_cats_overflow_tower() -> void:
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 909
	var king = sim.instantiate_cat("king_cat", rng) # EXTRA_2
	var alien = sim.instantiate_cat("alien_cat", rng) # EXTRA
	var c1 = sim.instantiate_cat("chill_cat", rng)
	var c2 = sim.instantiate_cat("fat_cat", rng)
	var ds: Dictionary = {
		"day": 10, "tower_size": 3,
		"cats_inside": [king] as Array[Cat],
		"cats_outside": [c1, c2] as Array[Cat],
		"next_cat": alien,
		"trouble": 0, "house_full": false, "day_over": false,
		"lost_noise": false, "lost_overflow": false, "total_pop": 0, "total_cash": 0,
	}
	# King (1/3) pulls Alien (2/3) first -> Alien pulls c1 (3/3) -> King's 2nd pull overflows with c2 still outside
	sim._resolve_extra_cat(2, ds, rng)
	assert_true(ds["house_full"], "Simulator chained King -> Alien overflow must set house_full")
	assert_true(ds["lost_overflow"], "Simulator chained King -> Alien overflow must set lost_overflow")
	assert_true(ds["day_over"], "Simulator chained King -> Alien overflow must end the day")

func test_simulator_bust_salvage_pick_one_any() -> void:
	var sim = GameSimulatorScript.new()
	var rng = RandomNumberGenerator.new()
	rng.seed = 404

	# 1. At 3 Noise with DJ Cat (+$6), CatJam×3 (+3 Pop), and Princess Donut (+9 Pop, -$3 Cash IOU!),
	#    salvage picker avoids the Cash IOU on Donut and picks DJ Cat (+$6 Cash) when tower is small!
	var dj = sim.instantiate_cat("dj_cat", rng)
	var cj1 = sim.instantiate_cat("catjam", rng)
	var cj2 = sim.instantiate_cat("catjam", rng)
	var cj3 = sim.instantiate_cat("catjam", rng)
	var donut = sim.instantiate_cat("princess_donut", rng)
	var r1 = sim.instantiate_cat("troublemaker_cat", rng)
	var r2 = sim.instantiate_cat("troublemaker_cat", rng)
	var r3 = sim.instantiate_cat("troublemaker_cat", rng)
	var ds: Dictionary = {
		"tower_size": 8,
		"cats_inside": [cj1, cj2, cj3, dj, donut, r1, r2, r3] as Array[Cat],
		"total_pop": 4,
		"total_cash": 0,
	}
	var pick1 = sim._pick_bust_salvage_cat(ds)
	assert_eq(pick1, dj, "Simulator bust salvage picks DJ Cat (+$6 at 3 Noise) over IOU-causing Donut and +3P CatJam")

	# 2. On late tall tower with enough cash for Donut (+9P, -$3), Donut is valued cleanly vs CatJam
	var ds2: Dictionary = {
		"tower_size": 16,
		"cats_inside": [cj1, cj2, cj3, donut, r1, r2, r3] as Array[Cat],
		"total_pop": 20,
		"total_cash": 10,
	}
	var pick2 = sim._pick_bust_salvage_cat(ds2)
	assert_eq(pick2, donut, "With sufficient cash and tall tower, salvage picker takes Princess Donut (+9P, -$3)")

func test_simulator_gambler_2d6_integration() -> void:
	assert_eq(SimStrategyScript.resolve_cat_key("2d6"), "gambler_2d6_cat")
	assert_eq(SimStrategyScript.resolve_cat_key("2d6 GamblerCat"), "gambler_2d6_cat")
	var sim = GameSimulatorScript.new()
	var st = SimStrategyScript.from_buy_spec("G2D6Test", "2d6:4, spock:3, fisher:3, party:*", "risk_threshold", false, true)
	var pool: Array[String] = ["gambler_2d6_cat", "spock_cat", "fisher_cat", "party_cat"]
	var res = sim.run_batch(st, 30, -1, pool, 4242)
	assert_eq(int(res["trials"]), 30)
	assert_true(float(res["win_rate_pct"]) > 0.0, "2d6 GamblerCat strategy should win games in simulator")
