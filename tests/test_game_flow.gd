extends "res://tests/test_suite.gd"

const MainScene = preload("res://main.tscn")
const GameSelectScene = preload("res://game_select.tscn")
const SaveManagerScript = preload("res://save_manager.gd")

func get_suite_name() -> String:
	return "GameFlowTests"

func get_tests() -> Array[String]:
	return [
		"test_display_and_web_export_mobile_config",
		"test_all_scenes_have_valid_signal_connections",
		"test_starting_deck_cats_are_independent_instances",
		"test_game_select_sorts_cats_by_cost_and_roundtrips_share_code",
		"test_day_progression_and_game_over_after_max_days",
		"test_win_game_days_left_matches_leaderboard_score",
		"test_save_manager_streaks_and_fastest_clear",
		"test_iou_penalty_on_negative_cash",
		"test_iou_penalty_on_negative_popularity",
	]

func test_display_and_web_export_mobile_config() -> void:
	assert_true(ProjectSettings.get_setting("display/window/size/resizable"), "Window should be resizable for desktop and mobile web rotation")
	assert_eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items")
	assert_eq(ProjectSettings.get_setting("display/window/stretch/aspect"), "keep")

	var cfg = ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	assert_contains(cfg.get_value("preset.0", "exclude_filter", ""), "tests/*")
	assert_eq(cfg.get_value("preset.0.options", "html/canvas_resize_policy", 0), 2)
	assert_true(cfg.get_value("preset.0.options", "html/experimental_virtual_keyboard", false))
	var head: String = cfg.get_value("preset.0.options", "html/head_include", "")
	assert_contains(head, "100dvh", "Web head_include should use 100dvh for iOS Safari")
	assert_contains(head, "orientationchange", "Web head_include should nudge resize on iOS orientationchange")

func test_all_scenes_have_valid_signal_connections() -> void:
	var scene_dirs: Array[String] = ["res://", "res://cats/"]
	var checked_connections = 0
	for dir_path in scene_dirs:
		var dir = DirAccess.open(dir_path)
		assert_not_null(dir, "Should open %s" % dir_path)
		dir.list_dir_begin()
		var fname = dir.get_next()
		while fname != "":
			if not dir.current_is_dir() and fname.ends_with(".tscn"):
				var full_path = dir_path.path_join(fname)
				var packed: PackedScene = ResourceLoader.load(full_path)
				assert_not_null(packed, "Should load scene %s" % full_path)
				var state = packed.get_state()
				if state.get_connection_count() > 0:
					var inst = packed.instantiate()
					for i in range(state.get_connection_count()):
						var target_path = state.get_connection_target(i)
						var method = state.get_connection_method(i)
						var target = inst.get_node_or_null(target_path)
						assert_not_null(target, "%s connection %d target %s missing" % [full_path, i, str(target_path)])
						if target != null:
							assert_true(target.has_method(method),
								"%s connection %d target %s is missing method %s" % [full_path, i, str(target_path), str(method)])
						checked_connections += 1
					inst.free()
			fname = dir.get_next()
		dir.list_dir_end()
	assert_true(checked_connections > 20, "Should verify all scene signal connections (checked %d)" % checked_connections)

func test_starting_deck_cats_are_independent_instances() -> void:
	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(2)

	assert_eq(main.cats.size(), 10, "Starting deck should have 10 cats")
	var seen_ids := {}
	var roombas: Array[Cat] = []
	var chills: Array[Cat] = []
	for c in main.cats:
		var id = c.get_instance_id()
		assert_false(seen_ids.has(id), "Every starting deck cat must be a distinct Resource instance")
		seen_ids[id] = true
		if c.name == "Roomba Cat":
			roombas.append(c)
		elif c.name == "Chill Cat":
			chills.append(c)

	assert_eq(roombas.size(), 4)
	assert_eq(chills.size(), 4)

	# Mutating one copy must not affect siblings or the underlying .tres asset
	roombas[0].silenced = true
	assert_false(roombas[1].silenced, "Silencing one starting Roomba must not silence siblings")
	chills[0].popularity += 2
	assert_eq(chills[1].popularity, 1, "Buffing one starting Chill Cat must not buff siblings")

	var chill_asset: Cat = ResourceLoader.load("res://cats/chill_cat.tres")
	assert_eq(chill_asset.popularity, 1, "Buffing starting Chill Cat must not mutate cached .tres")
	await free_node(main)

func test_game_select_sorts_cats_by_cost_and_roundtrips_share_code() -> void:
	var gs = GameSelectScene.instantiate()
	tree.root.add_child(gs)
	await wait_frames(3)

	# Scenario 0 should be sorted ascending by cost (tie-broken by name)
	assert_eq(gs.cats_out.size(), 13, "Scenario 0 loads 13 cats")
	for i in range(gs.cats_out.size() - 1):
		var a: Cat = gs.cats_out[i]
		var b: Cat = gs.cats_out[i + 1]
		assert_true(a.cost < b.cost or (a.cost == b.cost and a.name <= b.name),
			"Cats should be sorted by ascending cost then name: %s (%d) vs %s (%d)" % [a.name, a.cost, b.name, b.cost])

	# Share-code round-trip
	var orig_names: Array[String] = []
	for c in gs.cats_out:
		orig_names.append(c.name)
	var code = gs.get_cat_hash(gs.cats_out)
	gs.load_scenario(1)
	assert_ne(gs.cats_out[0].name, orig_names[0], "Loading scenario 1 changes selection")

	gs.get_cats_from_code(code)
	assert_eq(gs.cats_out.size(), orig_names.size(), "Round-tripped code restores cat count")
	for i in range(orig_names.size()):
		assert_eq(gs.cats_out[i].name, orig_names[i], "Round-tripped code restores exact sorted cats")

	# Invalid / partial codes must not crash or clobber selection
	gs.get_cats_from_code("")
	gs.get_cats_from_code("not-valid-base64!!!")
	assert_eq(gs.cats_out.size(), orig_names.size(), "Invalid code should leave selection intact")

	# All 5 preset scenarios should have 13 cats and Kirby/Stonk cats should round-trip in share codes
	for s_id in range(5):
		gs.load_scenario(s_id)
		assert_eq(gs.cats_out.size(), 13, "Scenario %d should contain 13 cats" % s_id)
	var custom_code = gs.load_cat_list(["kirby_cat", "stonk_cat", "party_cat"])
	gs.load_scenario(0)
	gs.get_cats_from_code(custom_code)
	assert_eq(gs.cats_out.size(), 3, "Kirby and Stonk cats should round-trip via share codes")
	var sl: ItemList = gs.get_node("ScenarioList")
	assert_eq(sl.get_theme_stylebox("hovered_selected"), sl.get_theme_stylebox("selected"), "Hovered selected scenario keeps yellow pill style")
	assert_eq(sl.get_theme_stylebox("hovered_selected_focus"), sl.get_theme_stylebox("selected"), "Hovered focused selected scenario keeps yellow pill style")
	assert_eq(sl.get_theme_color("font_hovered_selected_color"), sl.get_theme_color("font_selected_color"), "Hovered selected scenario keeps dark text")

	await free_node(gs)

func test_day_progression_and_game_over_after_max_days() -> void:
	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(2)

	var avail: Array[Cat] = [load_cat_copy("bongo_cat")]
	main._on_start_game_start_game(avail)
	await wait_frames(2)

	# Day 1 House
	assert_eq(main.day, 1, "Game should start on Day 1")
	assert_eq(main.current_scene.day, 1, "First House scene should be Day 1")

	# End Day 1 -> Shop (24 days left)
	main._on_house_switch_scene(false)
	await wait_frames(2)
	assert_eq(main.current_scene.day, 1, "Shop after Day 1 should have day=1")
	assert_eq(main.current_scene.get_node("DayLabel").text, "24", "Shop after Day 1 shows 24 days remaining")

	# End Shop -> Day 2 House (must NOT repeat Day 1)
	main._on_shop_switch_scene()
	await wait_frames(2)
	assert_eq(main.day, 2, "Day increments before loading next house")
	assert_eq(main.current_scene.day, 2, "Second House scene should be Day 2")

	# On Day 25, failing to win triggers GameOver instead of Shop
	main.day = 25
	main.current_scene.day = 25
	main._on_house_switch_scene(false)
	await wait_frames(2)
	assert_true(main.get_node("GameOver").visible, "Ending Day 25 without winning triggers GameOver")
	await free_node(main)

func test_win_game_days_left_matches_leaderboard_score() -> void:
	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(2)

	var avail: Array[Cat] = [load_cat_copy("bongo_cat")]
	main._on_start_game_start_game(avail)
	await wait_frames(2)
	main.day = 16
	main.win_game()
	await wait_frames(2)

	assert_true(main.get_node("WinGame").visible)
	assert_contains(main.get_node("WinGame/RunStatsText").text, "Days Left: 9", "Day 16 clear leaves 9 days")
	assert_false(main.get_node("WinGame/CodeLabel").visible, "CodeLabel should stay hidden on preset scenarios")
	assert_true(main.get_node("WinGame/NamePopup") is Panel, "NamePopup should be an in-scene Panel for mobile Web compatibility")
	assert_true(main.get_node("WinGame/NamePopup").visible, "NamePopup opens when username is unset")
	assert_eq(main.get_node("WinGame").format_duration(125), "2:05", "Duration formats as M:SS")
	main.get_node("WinGame/NamePopup/SkipButton").emit_signal("pressed")
	assert_false(main.get_node("WinGame/NamePopup").visible, "Skip button dismisses NamePopup")

	# Verify real SaveManager.upload_score sends 25 - run_stats.days (9) to SilentWolf
	var real_sm = SaveManagerScript.new()
	var sw = tree.root.get_node("SilentWolf")
	sw.Scores.saved_scores.clear()
	var stats = RunStats.new()
	stats.days = 16
	stats.scenario = 0
	await real_sm.upload_score("tester", stats)
	assert_eq(sw.Scores.saved_scores.size(), 1)
	assert_eq(sw.Scores.saved_scores[0]["score"], 9, "Leaderboard Days Left should match WinGame (25 - 16 = 9)")
	real_sm.free()
	await free_node(main)

func test_save_manager_streaks_and_fastest_clear() -> void:
	var sm = tree.root.get_node("SaveManager")
	sm.reset()

	assert_eq(sm.get_max_unlocked_scenario(), 0)
	sm.update_after_game(0, true, 18)
	var s0 = sm.get_stats_for_scenario(0)
	assert_eq(s0.wins, 1)
	assert_eq(s0.current_streak, 1)
	assert_eq(s0.best_streak, 1)
	assert_eq(s0.fastest_clear, 18)
	assert_eq(sm.get_max_unlocked_scenario(), 1, "Winning scenario 0 unlocks scenario 1")

	sm.update_after_game(0, true, 14)
	assert_eq(s0.wins, 2)
	assert_eq(s0.current_streak, 2)
	assert_eq(s0.best_streak, 2)
	assert_eq(s0.fastest_clear, 14, "Faster clear updates fastest_clear")

	sm.update_after_game(0, false, 0)
	assert_eq(s0.losses, 1)
	assert_eq(s0.current_streak, 0, "Loss resets current streak")
	assert_eq(s0.best_streak, 2, "Loss preserves best streak")
	sm.reset()

func test_iou_penalty_on_negative_cash() -> void:
	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(2)

	var avail: Array[Cat] = [load_cat_copy("bongo_cat")]
	main._on_start_game_start_game(avail)
	await wait_frames(2)
	main.current_scene.total_pop = 25
	main.current_scene.total_cash = -3

	main._on_house_switch_scene(false)
	await wait_frames(1)
	assert_true(main.get_node("IOUScene").visible, "Negative cash should show IOU scene")

	# Pressing Continue dismisses IOU immediately and applies -10 popularity penalty
	main.get_node("IOUScene/Button").emit_signal("pressed")
	await wait_frames(2)
	assert_false(main.get_node("IOUScene").visible, "Continue button dismisses IOU scene")
	assert_eq(main.popularity, 15, "Negative cash deducts 10 popularity")
	assert_eq(main.cash, 0, "Negative cash resets to 0 after IOU")
	assert_eq(main.current_scene.name, "Shop", "Advances to Shop after IOU")
	await free_node(main)

func test_iou_penalty_on_negative_popularity() -> void:
	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(2)

	var avail: Array[Cat] = [load_cat_copy("bongo_cat")]
	main._on_start_game_start_game(avail)
	await wait_frames(2)
	main.current_scene.total_pop = -2
	main.current_scene.total_cash = 15

	main._on_house_switch_scene(false)
	await wait_frames(1)
	assert_true(main.get_node("IOUScene").visible, "Negative popularity should show IOU scene")

	main.get_node("IOUScene/Button").emit_signal("pressed")
	await wait_frames(2)
	assert_false(main.get_node("IOUScene").visible)
	assert_eq(main.cash, 5, "Negative popularity deducts 10 cash")
	assert_eq(main.popularity, 0, "Negative popularity resets to 0 after IOU")
	assert_eq(main.current_scene.name, "Shop")
	await free_node(main)
