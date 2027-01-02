extends "res://tests/test_suite.gd"

const MainScene = preload("res://main.tscn")
const GameSelectScene = preload("res://game_select.tscn")
const SaveManagerScript = preload("res://save_manager.gd")
const GameConstants = preload("res://game_constants.gd")
const RunStatsGraphScript = preload("res://run_stats_graph.gd")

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
		"test_custom_scenario_picker_validation_and_share_codes",
		"test_persisted_settings_and_house_restart_controls",
		"test_scenario_badges_difficulty_tags_and_on_demand_leaderboard",
		"test_profile_modal_editable_names_and_catalogue_tracking",
		"test_run_stats_daily_history_shop_undo_and_winning_board",
		"test_game_over_stats_tab_toggle_and_25_day_graph",
		"test_backend_telemetry_actions_and_restart_abandon",
		"test_db_first_stats_sync_offline_fallback_and_leaderboard_refresh",
		"test_leaderboard_streaks_tab_switching_and_custom_layout",
		"test_victory_mvps_highlights_and_timeline_header_layout",
		"test_end_game_badges_victory_and_game_over",
		"test_profile_modal_badges_tab_and_db_sync",
		"test_versioning_system_and_top_right_overlay",
		"test_victory_first_mastery_gold_star_and_winstreak",
		"test_victory_share_button_and_summary_serialization",
		"test_back_to_scenarios_counts_as_loss_from_day_2_onward",
		"test_cat_stats_summary_serialization_sync_and_profile_tab",
	]

func test_display_and_web_export_mobile_config() -> void:
	assert_true(ProjectSettings.get_setting("display/window/size/resizable"), "Window should be resizable for desktop and mobile web rotation")
	assert_eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items")
	assert_eq(ProjectSettings.get_setting("display/window/stretch/aspect"), "keep")

	var cfg = ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK)
	assert_contains(cfg.get_value("preset.0", "exclude_filter", ""), "tests/*")
	assert_contains(cfg.get_value("preset.0", "exclude_filter", ""), "backend/*")
	assert_eq(cfg.get_value("preset.0.options", "html/canvas_resize_policy", 0), 2)
	assert_true(cfg.get_value("preset.0.options", "html/experimental_virtual_keyboard", false))
	var head: String = cfg.get_value("preset.0.options", "html/head_include", "")
	assert_contains(head, "100dvh", "Web head_include should use 100dvh for iOS Safari")
	assert_contains(head, "orientationchange", "Web head_include should nudge resize on iOS orientationchange")
	assert_contains(head, "audioSession", "Web head_include should set iOS audioSession playback mode")
	assert_contains(head, "data:audio/wav;base64,", "Web head_include should include silent HTMLAudioElement fallback for iOS Silent Mode & iframes")
	assert_contains(head, "AudioContext", "Web head_include should track and resume WebAudio contexts on iOS")
	assert_contains(head, "touchend", "Web head_include should unlock audio on touchend for iOS Safari")
	assert_contains(head, "visibilitychange", "Web head_include should resume audio after iOS interruption/backgrounding")
	assert_contains(head, "isEmbedded || !isMobileDevice() || !canRequestFs()", "Enter Fullscreen button should only be shown on mobile devices")
	assert_contains(head, "if (!isEmbedded && isMobileDevice() && canRequestFs())", "Enter Fullscreen button should only be mounted on mobile devices")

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

	# All 10 preset scenarios should have exact distinct cats, and every shop cat must appear in >= 1 preset scenario
	var all_preset_ids = GameConstants.PRESET_SCENARIO_IDS
	var covered_keys: Dictionary = {}
	for s_id in all_preset_ids:
		gs.load_scenario(s_id)
		var expected_count = 14 if (s_id in [GameConstants.CAT_AGEDDON_SCENARIO_ID, 2, 8, 9]) else 13
		assert_eq(gs.cats_out.size(), expected_count, "Scenario %d should contain %d cats" % [s_id, expected_count])
		var unique_paths: Dictionary = {}
		for c in gs.cats_out:
			unique_paths[c.resource_path] = true
		assert_eq(unique_paths.size(), expected_count, "Scenario %d should have %d unique cats" % [s_id, expected_count])
		for k in gs.scenario_map[s_id]:
			covered_keys[k] = true
	for k in gs.basic_cats + gs.star_cats:
		assert_true(covered_keys.has(k), "Every shop cat (%s) must appear in at least one preset scenario" % k)

	# Verify Act I ordering: Row 1 -> 2. Cat Heist (ID 3), Row 2 -> 3. Cat-Aclysm (ID 1), Row 3 -> 4. Magic & Quantum (ID 2)
	gs._on_scenario_list_item_selected(1)
	assert_eq(gs.selected_scenario, 3, "Row 1 -> 2. Cat Heist (ID 3)")
	gs._on_scenario_list_item_selected(2)
	assert_eq(gs.selected_scenario, 1, "Row 2 -> 3. Cat-Aclysm (ID 1)")
	gs._on_scenario_list_item_selected(3)
	assert_eq(gs.selected_scenario, 2, "Row 3 -> 4. Magic & Quantum (ID 2)")

	# Verify Scenario 5 ("5. Copy Cat") contains CopyCat, Kirby, Cowboy, PokeMaster, and DJ Cat (not Wizard Cat)
	gs._on_scenario_list_item_selected(4)
	assert_eq(gs.selected_scenario, GameConstants.COPY_CAT_SCENARIO_ID, "List row 4 maps to Copy Cat scenario_id 7")
	var copy_names: Array[String] = []
	for c in gs.cats_out:
		copy_names.append(c.name)
	for expected in ["CopyCat", "Kirby Cat", "Cowboy Cat", "PokeMaster Cat", "Barista Cat", "Witch Cat", "Photographer Cat", "Trampoline Cat", "DJ Cat", "Schrödinger's cat", "Fisher Cat", "Police Cat", "Librarian Cat"]:
		assert_true(expected in copy_names, "5. Copy Cat should include %s" % expected)
	assert_false("Wizard Cat" in copy_names, "5. Copy Cat must not include Wizard Cat")
	assert_false("Sshhh Cat" in copy_names, "5. Copy Cat must not include Sshhh Cat")

	# Verify Scenario 6 ("6. Cat-astrophe") maps to ID 4
	gs._on_scenario_list_item_selected(5)
	assert_eq(gs.selected_scenario, 4, "List row 5 maps to Cat-astrophe scenario_id 4")

	# Verify Scenarios 7..10 map cleanly and honor their core rules
	gs._on_scenario_list_item_selected(6)
	assert_eq(gs.selected_scenario, GameConstants.CROWDED_HOUSE_SCENARIO_ID, "Row 6 -> 7. Crowded House (ID 9)")

	gs._on_scenario_list_item_selected(7)
	assert_eq(gs.selected_scenario, GameConstants.PURR_ERTY_TAXES_SCENARIO_ID, "Row 7 -> 8. Purr-erty Taxes (ID 10)")

	gs._on_scenario_list_item_selected(8)
	assert_eq(gs.selected_scenario, GameConstants.NOISE_COMPLAINT_SCENARIO_ID, "Row 8 -> 9. Noise Complaint (ID 8)")
	var nc_names: Array[String] = []
	for c in gs.cats_out:
		nc_names.append(c.name)
		assert_true(c.trouble >= 0, "9. Noise Complaint must have zero quiet (-1 noise) cats")
		assert_true(c.ability_type != Cat.AbilityType.BOOT and c.ability_type != Cat.AbilityType.SILENCE_CATS,
			"9. Noise Complaint relies on Bug Catcher and Teleport rather than Boot or Silence")
	assert_true("Bug Catcher" in nc_names and "Stretch Cat" in nc_names and "Cookie Cat" in nc_names, "9. Noise Complaint includes Bug Catcher, Stretch Cat, and Cookie Cat")
	assert_true("DBZ Cat" in nc_names and "Vulcan Cat" in nc_names, "9. Noise Complaint includes DBZ Cat and Vulcan Cat")
	assert_false("Photographer Cat" in nc_names or "Coder Cat" in nc_names or "Witch Cat" in nc_names, "9. Noise Complaint swapped out Photographer Cat, Coder Cat, and Witch Cat")

	gs._on_scenario_list_item_selected(9)
	assert_eq(gs.selected_scenario, GameConstants.CAT_AGEDDON_SCENARIO_ID, "Row 9 -> 10. Cat-ageddon (ID 11)")
	var cata_names: Array[String] = []
	for c in gs.cats_out:
		cata_names.append(c.name)
		assert_true(c.trouble >= 0, "10. Cat-ageddon must have zero quiet (-1 noise) cats")
		assert_true(c.ability_type != Cat.AbilityType.BOOT and c.ability_type != Cat.AbilityType.SILENCE_CATS and c.ability_type != Cat.AbilityType.PEEK and c.ability_type != Cat.AbilityType.TELEPORT,
			"10. Cat-ageddon must have no Boot, Silence, Peek, or Teleport noise tools")
	assert_true("Bug Catcher" in cata_names, "10. Cat-ageddon should include Bug Catcher")
	assert_true("TNRCat" in cata_names and "CopyCat" in cata_names and "Pirate Cat" in cata_names and "Princess Donut" in cata_names, "10. Cat-ageddon includes the new puzzle cats")
	assert_true("Cowboy Cat" in cata_names and "Maracas Cat" in cata_names and "Stretch Cat" in cata_names, "10. Cat-ageddon includes Cowboy, Maracas, and Stretch Cat")
	assert_false("Nyan Cat" in cata_names or "Coder Cat" in cata_names or "Bongo Cat" in cata_names, "10. Cat-ageddon replaced Nyan, Coder, and Bongo Cat")
	assert_false("Police Cat" in cata_names, "10. Cat-ageddon should not include Police Cat")

	# Row 10 maps directly to Custom Scenario ID 6 (Random Cats removed; covered by Custom Scenario's Fill Random)
	gs._on_scenario_list_item_selected(10)
	assert_eq(gs.selected_scenario, GameConstants.CUSTOM_SCENARIO_ID, "List row 10 maps directly to Custom Scenario ID 6")
	var custom_code = gs.load_cat_list(["kirby_cat", "stonk_cat", "pokemaster_cat", "copy_cat", "tnr_cat", "pirate_cat", "princess_donut", "bamboozle_cat", "cat_al_gaib", "party_cat"])
	gs.load_scenario(0)
	gs.get_cats_from_code(custom_code)
	assert_eq(gs.cats_out.size(), 10, "All newer cats including BamboozleCat and Cat-Al-Gaib should round-trip via share codes")
	assert_true("bamboozle_cat" in gs.basic_cats, "BamboozleCat should be selectable in Custom Scenario normal cats")
	assert_true("cat_al_gaib" in gs.star_cats, "Cat-Al-Gaib should be selectable in Custom Scenario star cats")
	# Legacy share code for Cat-ageddon must remain 100% backwards compatible
	gs.get_cats_from_code("6CFU-GB4HT")
	assert_eq(gs.cats_out.size(), 14, "Legacy share code 6CFU-GB4HT must still decode all 14 cats")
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
	main.tree_size = 9
	main.current_scene.day = 25
	main._on_house_switch_scene(false)
	await wait_frames(2)
	assert_true(main.get_node("GameOver").visible, "Ending Day 25 without winning triggers GameOver")
	assert_eq(main.get_node("GameOver").tower_size, 9, "GameOver receives real tree_size instead of hardcoded 8")
	assert_null(main.get_node("GameOver").get_node_or_null("StatsCard"), "GameOver replaces old Run Summary StatsCard with StatsGraphCard")
	assert_null(main.get_node("GameOver").get_node_or_null("StatsButton"), "GameOver removes Stats toggle button")
	assert_true(main.get_node("GameOver/StatsGraphCard").visible, "GameOver shows StatsGraphCard directly")

	# Retry Scenario resets to Day 1 with fresh starting deck and same available cats
	main.cats[0].popularity = 99
	main.get_node("GameOver/RetryButton").emit_signal("pressed")
	await wait_frames(2)
	assert_false(main.get_node("GameOver").visible, "Retry hides GameOver")
	assert_eq(main.day, 1, "Retry resets to Day 1")
	assert_eq(main.tree_size, 5, "Retry resets tower size to 5")
	assert_eq(main.popularity, 0, "Retry resets popularity to 0")
	assert_eq(main.cash, 0, "Retry resets cash to 0")
	assert_eq(main.cats.size(), 10, "Retry restores 10-cat starting deck")
	assert_eq(main.cats[0].popularity, 1, "Retry uses unmutated fresh cat copies")
	assert_eq(main.available_cat_types.size(), 1, "Retry preserves scenario cat pool")
	assert_eq(main.current_scene.name, "House", "Retry loads House scene")
	await free_node(main)

func test_win_game_days_left_matches_leaderboard_score() -> void:
	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(2)

	var bc = tree.root.get_node("BackendClient")
	bc.reset()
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

	# Verify BackendClient recorded the winning run with day 16 and syncs profile on NamePopup submit
	assert_eq(bc.finished_runs.size(), 1, "Winning run should finalize on BackendClient")
	assert_eq(bc.finished_runs[0]["status"], "won")
	assert_eq(bc.finished_runs[0]["summary"]["days_played"], 16)
	main.get_node("WinGame/NamePopup/HumanName/TextEdit").text = "tester"
	main.get_node("WinGame/NamePopup/CatName/TextEdit").text = "Mochi"
	main.get_node("WinGame/NamePopup/SaveNameButton").emit_signal("pressed")
	assert_false(main.get_node("WinGame/NamePopup").visible, "Submit button dismisses NamePopup")
	assert_eq(bc.synced_profiles.size(), 1, "Submitting NamePopup syncs profile to BackendClient")
	assert_eq(bc.synced_profiles[0]["display_name"], "tester")
	tree.root.get_node("SaveManager").reset()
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
	assert_contains(main.get_node("IOUScene/PenaltyCard/PenaltyTitle").text, "-21 Popularity", "IOU banner explains -7 Popularity per -$1 cash shortfall (-3 -> -21)")
	assert_contains(main.get_node("IOUScene/PenaltyCard/PenaltyDetail").text, "25 → 4", "IOU detail shows before/after Popularity")

	# Pressing Continue dismisses IOU immediately and applies -21 popularity penalty (-7 per -$1)
	main.get_node("IOUScene/Button").emit_signal("pressed")
	await wait_frames(2)
	assert_false(main.get_node("IOUScene").visible, "Continue button dismisses IOU scene")
	assert_eq(main.popularity, 4, "Negative cash of -$3 deducts 21 popularity")
	assert_eq(main.cash, 0, "Negative cash resets to 0 after IOU")
	assert_eq(main.current_scene.name, "Shop", "Advances to Shop after IOU")

	# Verify -$1 shortfall deducts 7 popularity, and large shortfall clamps popularity at 0
	main._on_shop_switch_scene()
	await wait_frames(2)
	main.current_scene.total_pop = 12
	main.current_scene.total_cash = -1
	main._on_house_switch_scene(false)
	await wait_frames(1)
	assert_contains(main.get_node("IOUScene/PenaltyCard/PenaltyTitle").text, "-7 Popularity", "-$1 cash shortfall costs -7 Popularity")
	assert_contains(main.get_node("IOUScene/PenaltyCard/PenaltyDetail").text, "12 → 5", "IOU detail shows 12 -> 5 for -$1 cash shortfall")
	main.get_node("IOUScene/Button").emit_signal("pressed")
	await wait_frames(2)
	assert_eq(main.popularity, 5, "-$1 cash shortfall leaves 5 popularity")
	assert_eq(main.cash, 0, "Negative cash resets to 0")

	main._on_shop_switch_scene()
	await wait_frames(2)
	main.current_scene.total_pop = 10
	main.current_scene.total_cash = -4
	main._on_house_switch_scene(false)
	await wait_frames(1)
	assert_contains(main.get_node("IOUScene/PenaltyCard/PenaltyTitle").text, "-28 Popularity", "-$4 cash shortfall calculates -28 Popularity")
	assert_contains(main.get_node("IOUScene/PenaltyCard/PenaltyDetail").text, "10 → 0", "IOU detail clamps Popularity at 0")
	main.get_node("IOUScene/Button").emit_signal("pressed")
	await wait_frames(2)
	assert_eq(main.popularity, 0, "Excessive cash shortfall clamps popularity at 0")
	assert_eq(main.cash, 0, "Negative cash resets to 0")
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
	assert_contains(main.get_node("IOUScene/PenaltyCard/PenaltyTitle").text, "-$10 Cash", "IOU banner explains Cash penalty")
	assert_contains(main.get_node("IOUScene/PenaltyCard/PenaltyDetail").text, "$15 → $5", "IOU detail shows before/after Cash")

	main.get_node("IOUScene/Button").emit_signal("pressed")
	await wait_frames(2)
	assert_false(main.get_node("IOUScene").visible)
	assert_eq(main.cash, 5, "Negative popularity deducts 10 cash")
	assert_eq(main.popularity, 0, "Negative popularity resets to 0 after IOU")
	assert_eq(main.current_scene.name, "Shop")
	await free_node(main)

func test_custom_scenario_picker_validation_and_share_codes() -> void:
	var gs = GameSelectScene.instantiate()
	tree.root.add_child(gs)
	await wait_frames(3)

	var sl: ItemList = gs.get_node("ScenarioList")
	var custom_row = gs.get_list_index_for_scenario_id(GameConstants.CUSTOM_SCENARIO_ID)
	assert_eq(sl.item_count, 11, "ScenarioList should include 10 preset scenarios + Custom Scenario (11 items)")
	assert_contains(sl.get_item_text(1), "2. Cat Heist")
	assert_contains(sl.get_item_text(2), "3. Cat-Aclysm")
	assert_contains(sl.get_item_text(3), "4. Magic & Quantum")
	assert_contains(sl.get_item_text(4), "5. Copy Cat")
	assert_contains(sl.get_item_text(5), "6. Cat-astrophe")
	assert_contains(sl.get_item_text(6), "7. Crowded House")
	assert_contains(sl.get_item_text(7), "8. Purr-erty Taxes")
	assert_contains(sl.get_item_text(8), "9. Noise Complaint")
	assert_contains(sl.get_item_text(9), "10. Cat-ageddon")
	assert_contains(sl.get_item_text(custom_row), "Custom Scenario")
	for row_i in range(sl.item_count):
		assert_false(sl.get_item_text(row_i).contains("Random Cats"), "Random Cats scenario should be removed")

	# Select Custom Scenario -> empty state keeps bottom-right card visible (CustomSetupPanel + LevelCodeCard), keeps Start Scenario disabled
	sl.select(custom_row)
	gs._on_scenario_list_item_selected(custom_row)
	await wait_frames(1)

	assert_true(gs.get_node("Leaderboard").visible, "Bottom-right card stays visible in Custom Scenario (no 608x536 empty void)")
	assert_true(gs.get_node("Leaderboard/CustomSetupPanel").visible, "Empty Custom Scenario displays CustomSetupPanel inside Leaderboard card")
	assert_false(gs.get_node("Leaderboard/Tree").visible, "Custom Scenario hides public leaderboard while empty")
	assert_true(gs.get_node("Button").visible, "Start Scenario button stays anchored in bottom-left slot")
	assert_true(gs.get_node("Button").disabled, "Start Scenario must disable while custom selection is empty")
	var code_card: Panel = gs.get_node("Leaderboard/LevelCodeCard")
	assert_true(code_card.visible, "Level Code card is shown inside Leaderboard card when Custom Scenario is empty")
	assert_true(gs.get_node("CustomEmptyPrompt/EmptyPlayRandomButton").visible, "Main section shows Blind Random next to Pick Custom Cats")
	var started_payloads: Array = []
	gs.start_game.connect(func(c): started_payloads.append(c))
	gs._on_button_pressed()
	assert_eq(started_payloads.size(), 0, "Invalid custom selection must not start game")

	# Regression: picker must sit ABOVE CustomEmptyPrompt in scene-tree input order & allow selecting a Star Cat first!
	var picker = gs.custom_picker
	var empty_prompt = gs.get_node("CustomEmptyPrompt")
	assert_true(picker.get_index() > empty_prompt.get_index(), "CustomScenarioPicker must be later in tree than CustomEmptyPrompt so top Star Cats are never blocked")
	assert_eq(empty_prompt.mouse_filter, Control.MOUSE_FILTER_IGNORE, "Empty prompt container must ignore mouse events")
	gs.open_custom_picker()
	assert_false(empty_prompt.visible, "Empty prompt must hide while picker is open")
	assert_true(picker.toggle_cat(gs.star_cats[0]), "Selecting a Star Cat FIRST before any normal cat must succeed immediately")
	assert_eq(picker.get_counts()["star"], 1)
	picker.clear_selection()
	picker.close_picker()

	# Regression: partial/incomplete custom selection (e.g. 1 normal cat, 0 star) must NEVER brick the UI!
	gs.open_custom_picker()
	assert_true(picker.toggle_cat(gs.basic_cats[0]), "Toggle 1 normal cat")
	picker.close_picker()
	await wait_frames(1)
	assert_false(gs.is_custom_selection_valid(), "1 normal + 0 star is incomplete")
	assert_false(empty_prompt.visible, "Empty prompt hides once cats are shown in preview")
	assert_true(gs.get_node("Button").disabled, "Start Scenario stays disabled while incomplete")
	var setup_panel: Control = gs.get_node("Leaderboard/CustomSetupPanel")
	var finish_btn: Button = gs.get_node("Leaderboard/CustomSetupPanel/FinishPickingButton")
	assert_true(setup_panel.visible and finish_btn.visible, "Amber Finish Picking Cats CTA shows inside CustomSetupPanel while incomplete")
	assert_eq(finish_btn.text, "Finish Picking Cats (1/12, 0 ★)")
	assert_true(gs.get_node("CatsCard/PoolCustomActionsBar").visible, "Edit Cats / Blind Random / Clear bar stays visible in CatsCard header while incomplete")
	assert_true(code_card.visible, "Level Code card stays docked inside Leaderboard while incomplete")
	assert_eq(gs.selected_scenario_code, "", "Incomplete selection must not expose a partial share code")
	assert_eq(gs._cat_code_edit.text, "", "Level Code text stays empty while incomplete")
	assert_true(gs._copy_code_btn.disabled, "Copy button stays disabled while incomplete")
	# Clicking Finish Picking Cats reopens the picker!
	finish_btn.emit_signal("pressed")
	assert_true(picker.visible, "Finish Picking Cats button reopens CustomScenarioPicker")
	picker.close_picker()
	# Switching to a preset scenario hides CustomSetupPanel and shows normal Start Scenario
	gs._on_scenario_list_item_selected(0)
	assert_false(setup_panel.visible, "Preset scenario hides CustomSetupPanel")
	assert_true(gs.get_node("Button").visible and not gs.get_node("Button").disabled, "Preset scenario enables Start Scenario")
	# Switching back to Custom Scenario preserves partial selection & recovery controls cleanly
	gs._on_scenario_list_item_selected(custom_row)
	assert_true(setup_panel.visible and finish_btn.visible, "Returning to incomplete Custom Scenario keeps CustomSetupPanel visible")
	assert_true(gs.get_node("CatsCard/PoolCustomActionsBar").visible, "Returning keeps Edit/Blind Random/Clear visible")
	# Clicking Clear returns cleanly to Empty state
	gs.get_node("CatsCard/PoolCustomActionsBar/CustomClearButton").emit_signal("pressed")
	assert_eq(finish_btn.text, "Pick Custom Cats", "Clear resets FinishPickingButton to Pick Custom Cats")
	assert_true(empty_prompt.visible, "Clear restores empty prompt")
	assert_true(code_card.visible, "Clear keeps LevelCodeCard visible in CustomSetupPanel")

	# Pick 12 normal cats -> 13th normal blocked, still invalid without a star cat
	for i in range(12):
		assert_true(picker.toggle_cat(gs.basic_cats[i]), "Normal cat #%d should toggle on" % (i + 1))
	assert_false(picker.toggle_cat(gs.basic_cats[12]), "13th normal cat must be blocked by cap of 12")
	assert_eq(picker.get_counts()["normal"], 12)
	assert_false(picker.is_selection_valid(), "12 normal + 0 star is still invalid")
	assert_true(gs.get_node("Button").disabled)
	assert_true(setup_panel.visible, "12 normal + 0 star keeps CustomSetupPanel visible")
	assert_eq(finish_btn.text, "Finish Picking Cats (12/12, 0 ★)")

	# Pick 1 star cat -> valid (13 cats)! Pick 2nd star cat -> valid (14 cats)! 3rd star blocked!
	assert_true(picker.toggle_cat(gs.star_cats[0]), "1st star cat should toggle on")
	assert_true(picker.is_selection_valid(), "12 normal + 1 star should be valid")
	assert_false(gs.get_node("Button").disabled, "Start Scenario enables at 12 normal + 1 star")
	assert_false(setup_panel.visible, "CustomSetupPanel hides once selection becomes valid")
	assert_eq(gs.cats_out.size(), 13)

	assert_true(picker.toggle_cat(gs.star_cats[1]), "2nd star cat should toggle on")
	assert_true(picker.is_selection_valid(), "12 normal + 2 star should be valid")
	assert_eq(gs.cats_out.size(), 14)
	assert_false(picker.toggle_cat(gs.star_cats[2]), "3rd star cat must be blocked by cap of 2")

	# Short Base36 share code format, case/dash tolerance, picker badge, and legacy Base64 compatibility
	var saved_code: String = gs.selected_scenario_code
	assert_false(saved_code.is_empty(), "Valid custom selection generates a shareable level code")
	assert_true(saved_code.length() <= 10, "Short share code should be <= 10 chars (got '%s')" % saved_code)
	assert_false(saved_code.begins_with("AgA"), "New share codes should use compact Base36 instead of 16-char Base64")
	assert_true(picker.get_node("PickerPanel/ShareCodePill").visible, "Picker footer displays share code pill when valid")
	assert_true(picker.get_node("PickerPanel/PickerCopyCodeButton").visible, "Picker footer shows Copy Code button when valid")

	picker.clear_selection()
	assert_eq(gs.cats_out.size(), 0)
	assert_true(gs.get_node("Button").disabled)

	# Lowercase + dashless paste still restores exact 14 cats and loads shared Custom Leaderboard!
	await wait_frames(2)
	var bc = tree.root.get_node("BackendClient")
	bc.reset()
	gs.custom_scores.clear()
	bc.custom_leaderboard_responses[saved_code] = [
		{"player_name": "FriendCat", "days_left": 6, "timestamp": 1700000000000}
	]
	gs.get_cats_from_code(saved_code.to_lower().replace("-", ""))
	await wait_frames(2)
	assert_eq(gs.cats_out.size(), 14, "Pasting lowercase/dashless short code restores all 14 cats")
	assert_true(gs.is_custom_selection_valid(), "Restored share code restores valid custom state")
	assert_false(gs.get_node("Button").disabled)
	assert_true(gs.get_node("Leaderboard/Tree").visible, "Valid custom scenario displays its shared leaderboard")
	assert_true(bc.fetched_custom_boards.has(saved_code), "Valid custom scenario fetches custom leaderboard by canonical code")
	var lb_tree: Tree = gs.get_node("Leaderboard/Tree")
	assert_eq(lb_tree.get_column_title(2), "Fastest Clear", "Leaderboard column 2 displays Fastest Clear")
	assert_eq(lb_tree.get_root().get_first_child().get_text(0), "#1", "Custom leaderboard renders rank medal")
	assert_eq(lb_tree.get_root().get_first_child().get_text(1), "FriendCat", "Custom leaderboard renders friend score")
	assert_eq(lb_tree.get_root().get_first_child().get_text(2), "19 days", "6 days left renders as 19 days fastest clear")

	# Legacy Base64 code backwards compatibility
	var legacy_mask: int = gs.decode_short_bitmask(saved_code)
	var legacy_b64: String = Marshalls.variant_to_base64(legacy_mask)
	picker.clear_selection()
	gs.get_cats_from_code(legacy_b64)
	assert_eq(gs.cats_out.size(), 14, "Legacy Base64 codes remain backwards-compatible")

	# Clearing the Level Code input box resets custom selection back to Empty state
	gs._cat_code_edit.text = ""
	gs._on_text_edit_text_changed()
	assert_eq(gs.cats_out.size(), 0, "Clearing Level Code input clears custom cats")
	assert_true(empty_prompt.visible, "Clearing Level Code input restores empty prompt")
	assert_eq(finish_btn.text, "Pick Custom Cats", "Clearing Level Code input resets FinishPickingButton to Pick Custom Cats")

	# Play Random button in main section fills a valid 12 + 2 build and immediately starts the game
	picker.clear_selection()
	gs.get_node("CustomEmptyPrompt/EmptyPlayRandomButton").emit_signal("pressed")
	assert_eq(picker.get_counts()["normal"], 12)
	assert_eq(picker.get_counts()["star"], 2)
	assert_true(gs.is_custom_selection_valid())
	assert_eq(started_payloads.size(), 1, "Play Random immediately emits start_game with a valid 14-cat custom build")
	assert_eq(started_payloads[0].size(), 14)
	await free_node(gs)

	# Winning Custom Scenario updates local stats, shows CodeLabel, records analytics, and opens NamePopup for shared friend leaderboard
	var sm = tree.root.get_node("SaveManager")
	sm.reset()
	bc.reset()
	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(2)
	main.get_node("StartGame").selected_scenario = GameConstants.CUSTOM_SCENARIO_ID
	main.get_node("StartGame").selected_scenario_code = saved_code
	main._on_start_game_start_game(started_payloads[0])
	await wait_frames(2)
	main.day = 18
	main.win_game()
	await wait_frames(2)

	var custom_code_bar: Control = main.get_node("WinGame/StatsCard/RightMargin/RightVBox/CustomCodeBar")
	assert_true(custom_code_bar.visible, "WinGame shows Level Code bar for Custom Scenario")
	assert_eq(main.get_node("WinGame")._code_bar_val.text, saved_code)
	assert_true(main.get_node("WinGame/NamePopup").visible, "Custom Scenario prompts for name when unset so friends appear on shared leaderboard")
	assert_eq(bc.started_runs.size(), 1, "Custom Scenario starts a tracked backend run")
	assert_eq(bc.started_runs[0]["scenario_code"], saved_code)
	assert_eq(bc.finished_runs.size(), 1, "Custom Scenario finalizes winning run on backend")
	assert_eq(bc.finished_runs[0]["status"], "won")
	assert_eq(sm.get_stats_for_scenario(GameConstants.CUSTOM_SCENARIO_ID)["wins"], 1, "Custom Scenario tracks local wins")
	await free_node(main)

func test_persisted_settings_and_house_restart_controls() -> void:
	var sm = tree.root.get_node("SaveManager")
	sm.reset()

	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(2)

	# Scenario select has MuteButton synced with SaveManager
	var gs_mute: Button = main.get_node("StartGame/MuteButton")
	assert_not_null(gs_mute, "Scenario select should expose MuteButton")
	gs_mute.button_pressed = true
	assert_true(sm.is_audio_muted(), "Scenario select mute persists to SaveManager")
	gs_mute.button_pressed = false
	assert_false(sm.is_audio_muted())

	var avail: Array[Cat] = [load_cat_copy("bongo_cat")]
	main._on_start_game_start_game(avail)
	await wait_frames(2)

	# Change Meow Frequency on Day 1 -> must persist into Day 2 fresh House instance!
	main.current_scene._on_meow_freq_value_changed(0.0)
	main.current_scene.set_master_volume(0.4)
	assert_eq(sm.get_meow_freq(), 0.0)
	assert_true(absf(sm.get_master_volume() - 0.4) < 0.01)

	main._on_house_switch_scene(false)
	await wait_frames(2)
	var shop_scene = main.current_scene
	assert_eq(shop_scene.name, "Shop")
	assert_not_null(shop_scene.get_node_or_null("MuteButton"), "Shop should expose MuteButton")
	var shop_settings_btn: Button = shop_scene.get_node_or_null("SettingsButton")
	assert_not_null(shop_settings_btn, "Shop should expose SettingsButton")
	var shop_settings: Panel = shop_scene.get_node_or_null("Settings")
	assert_not_null(shop_settings, "Shop should expose Settings modal")
	assert_false(shop_settings.visible, "Shop Settings starts hidden")

	# Open Settings in Shop -> verifies synced MeowFreq/Volume/Mute and closes cleanly
	shop_settings_btn.emit_signal("pressed")
	assert_true(shop_settings.visible, "SettingsButton opens Shop Settings modal")
	assert_eq(shop_settings.get_node("MeowFreq").value, 0.0, "Shop Settings reflects persisted MeowFreq")
	shop_settings.get_node("MuteButton").button_pressed = true
	assert_true(sm.is_audio_muted(), "Shop Settings MuteButton mutes audio")
	assert_true(shop_scene.get_node("MuteButton").button_pressed, "Shop outer MuteButton stays synced with Settings")
	shop_scene.get_node("MuteButton").button_pressed = false
	assert_false(sm.is_audio_muted(), "Shop outer MuteButton unmutes audio")
	assert_false(shop_settings.get_node("MuteButton").button_pressed, "Shop Settings MuteButton stays synced with outer MuteButton")
	shop_settings.get_node("ExitSettings").emit_signal("pressed")
	assert_false(shop_settings.visible, "Close button hides Shop Settings modal")

	main._on_shop_switch_scene()
	await wait_frames(2)
	assert_eq(main.day, 2)
	assert_eq(main.current_scene.get_node("Settings/MeowFreq").value, 0.0, "MeowFreq persists across days")
	assert_eq(main.current_scene.get_node("MeowPlayer").meow_delay, 9999.0, "Persisted MeowFreq=0 silences MeowPlayer on Day 2")

	# Two-click confirm Restart Run inside House Settings restarts back to Day 1 cleanly
	var restart_btn: Button = main.current_scene.get_node("Settings/RestartRunButton")
	assert_eq(restart_btn.text, "Restart Run")
	restart_btn.emit_signal("pressed")
	assert_eq(restart_btn.text, "! Confirm Restart?", "First click arms restart confirmation")
	assert_eq(main.day, 2, "First click does not immediately wipe run")
	restart_btn.emit_signal("pressed")
	await wait_frames(2)
	assert_eq(main.day, 1, "Second click restarts run back to Day 1")
	assert_eq(main.current_scene.name, "House")

	# Two-click confirm Restart Run from Shop Settings also restarts cleanly to Day 1 House
	main.day = 3
	main._on_house_switch_scene(false)
	await wait_frames(2)
	assert_eq(main.current_scene.name, "Shop")
	main.current_scene.get_node("SettingsButton").emit_signal("pressed")
	var shop_restart: Button = main.current_scene.get_node("Settings/RestartRunButton")
	shop_restart.emit_signal("pressed")
	assert_eq(shop_restart.text, "Confirm Restart?")
	assert_eq(main.day, 3)
	shop_restart.emit_signal("pressed")
	await wait_frames(2)
	assert_eq(main.day, 1, "Second click on Shop Restart Run resets to Day 1")
	assert_eq(main.current_scene.name, "House", "Shop Restart Run loads fresh House")

	sm.reset()
	await free_node(main)

func test_scenario_badges_difficulty_tags_and_on_demand_leaderboard() -> void:
	var sm = tree.root.get_node("SaveManager")
	var bc = tree.root.get_node("BackendClient")
	sm.reset()
	bc.reset()

	# Scenario 0: 21d twice -> 2-win streak, >20d -> ✓ (NOT ★)
	# Scenario 1 (row 2): 20d, then 22d, then 19d -> non-consecutive <=20d -> regular ★ (NOT gold star!)
	# Scenario 2 (row 3): 19d, then 20d -> twice in a row <=20d -> Gold Star! (persists even after a loss)
	sm.update_after_game(0, true, 22)
	sm.update_after_game(0, true, 21)
	sm.update_after_game(1, true, 20)
	sm.update_after_game(1, true, 22)
	sm.update_after_game(1, true, 19)
	sm.update_after_game(2, true, 19)
	sm.update_after_game(2, true, 20)
	sm.update_after_game(2, false, 0)

	var gs = GameSelectScene.instantiate()
	tree.root.add_child(gs)
	await wait_frames(2)

	var sl: ItemList = gs.get_node("ScenarioList")
	assert_eq(sl.tooltip_text, "", "Stale 'Beat scenarios to unlock more!' tooltip must be removed")
	assert_eq(sl.get_item_text(0), "✓ 1. Classic Cat House  [Easy]", "21-day clear (even with 2+ streak) displays ✓ badge, not ★")
	assert_null(sl.get_item_icon(0), "Cleared row does not have Gold Star icon")
	assert_eq(sl.get_item_text(2), "★ 3. Cat-Aclysm  [Normal]", "Non-consecutive <= 20-day clears display regular ★, not Gold Star")
	assert_null(sl.get_item_icon(2), "Regular Mastered row does not have Gold Star icon")
	assert_eq(sl.get_item_text(3), "4. Magic & Quantum  [Normal]", "Gold Star row renders icon without duplicate text star")
	assert_not_null(sl.get_item_icon(3), "Consecutive <= 20-day clears earn gleaming Gold Star icon")
	assert_eq(sl.get_item_text(9), "10. Cat-ageddon  [Expert]", "Unbeaten scenario shows difficulty tag without completion badge")
	assert_contains(sl.get_item_tooltip(2), "Mastered: Cleared in 20 days", "Mastered scenario tooltip explains the 20-day star threshold")
	assert_contains(sl.get_item_tooltip(3), "Gold Star: Cleared twice in a row in 20 days", "Gold Star scenario tooltip explains consecutive 20-day mastery")

	var cleared_badge: Button = gs.get_node("ScenarioCard/ClearedBadge")
	var mastered_badge: Button = gs.get_node("ScenarioCard/MasteredBadge")
	var gold_badge: Button = gs.get_node("ScenarioCard/GoldMasteredBadge")
	var gold_badge_rtl: RichTextLabel = gold_badge.get_node("GoldBadgeLabel")
	var badge_tip: RichTextLabel = gs.get_node("ScenarioBadgeTooltip")
	assert_eq(cleared_badge.text, "✓ 3/10", "ClearedBadge tracks cleared preset count")
	assert_eq(mastered_badge.text, "★ 2/10", "MasteredBadge tracks mastered preset count (<= 20 days)")
	assert_eq(gold_badge_rtl.get_parsed_text(), "★★ 1/10", "GoldMasteredBadge tracks consecutive <= 20-day Gold Star count")
	assert_false(badge_tip.visible, "Scenario badge tooltip starts hidden")

	cleared_badge.emit_signal("mouse_entered")
	assert_true(badge_tip.visible, "Hovering ClearedBadge reveals check explanation tooltip")
	assert_contains(badge_tip.text, "Cleared")
	assert_false(badge_tip.text.contains("—"), "Badge tooltip must not contain em dashes")
	cleared_badge.emit_signal("mouse_exited")
	assert_false(badge_tip.visible, "Leaving ClearedBadge hides tooltip")

	mastered_badge.emit_signal("mouse_entered")
	assert_true(badge_tip.visible, "Hovering MasteredBadge reveals star mastery explanation tooltip")
	assert_contains(badge_tip.text, "Mastered")
	assert_contains(badge_tip.text, "20 days")
	assert_false(badge_tip.text.contains("—"), "Mastered tooltip must not contain em dashes")
	mastered_badge.emit_signal("mouse_exited")
	assert_false(badge_tip.visible, "Leaving MasteredBadge hides tooltip")

	gold_badge.emit_signal("mouse_entered")
	assert_true(badge_tip.visible, "Hovering GoldMasteredBadge reveals Gold Star explanation tooltip")
	assert_contains(badge_tip.text, "Gold Star")
	assert_contains(badge_tip.text, "twice in a row")
	assert_false(badge_tip.text.contains("—"), "Gold Star tooltip must not contain em dashes")
	gold_badge.emit_signal("mouse_exited")
	assert_false(badge_tip.visible, "Leaving GoldMasteredBadge hides tooltip")

	# Hovering a mastered row in ScenarioRowsContainer shows "Mastered: Cleared in 20 days"
	var row2_btn: Button = gs.get_node("ScenarioCard/ScenarioRowsContainer/ScenarioRow_2")
	row2_btn.emit_signal("mouse_entered")
	assert_true(badge_tip.visible, "Hovering mastered scenario row shows mastery tooltip")
	assert_contains(badge_tip.get_parsed_text(), "Mastered: Cleared in 20 days")

	# Hovering the Gold Star row 3 shows "Gold Star: Cleared twice in a row in 20 days"
	var row3_btn: Button = gs.get_node("ScenarioCard/ScenarioRowsContainer/ScenarioRow_3")
	row3_btn.emit_signal("mouse_entered")
	assert_true(badge_tip.visible, "Hovering Gold Star scenario row shows Gold Star tooltip")
	assert_contains(badge_tip.get_parsed_text(), "Gold Star: Cleared twice in a row in 20 days")
	row3_btn.emit_signal("mouse_exited")
	assert_false(badge_tip.visible, "Leaving scenario row hides row tooltip")

	# On-demand leaderboard loading: only selected scenario 0 fetched initially (NOT all 11!)
	assert_eq(bc.fetched_preset_boards.size(), 1, "Only the initially selected scenario leaderboard should be fetched on open")
	assert_eq(bc.fetched_preset_boards[0], 0)

	# Clicking scenario 10 (id 11) fetches scenario 11 immediately and shows Loading overlay before completion
	gs._on_scenario_list_item_selected(9)
	var empty_ov: Label = gs.get_node("Leaderboard/LeaderboardEmptyOverlay")
	assert_true(empty_ov.visible and empty_ov.text == "Loading scores...", "Leaderboard shows centered Loading overlay immediately")
	await wait_frames(2)
	assert_eq(bc.fetched_preset_boards.size(), 2, "Selecting scenario 10 fetches its leaderboard immediately")
	assert_eq(bc.fetched_preset_boards[1], 11)

	# Switching back to scenario 0 uses cached scores without triggering another backend request
	gs._on_scenario_list_item_selected(0)
	await wait_frames(2)
	assert_eq(bc.fetched_preset_boards.size(), 2, "Cached scenario leaderboard must not re-fetch on re-selection")

	sm.reset()
	await free_node(gs)

func test_profile_modal_editable_names_and_catalogue_tracking() -> void:
	var sm = tree.root.get_node("SaveManager")
	sm.reset()

	# Win a run via Main so duplicated deck cats get recorded into SaveManager.won_cats
	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(2)
	var bongo = load_cat_copy("bongo_cat")
	var avail: Array[Cat] = [bongo]
	main._on_start_game_start_game(avail)
	await wait_frames(2)
	main.cats.append(bongo.duplicate(true))
	main.day = 15
	main.win_game()
	await wait_frames(2)

	assert_true(sm.has_won_with_cat("Chill Cat"), "Winning run records starting Chill Cat in Cat-alogue")
	assert_true(sm.has_won_with_cat("Bongo Cat"), "Winning run records recruited Bongo Cat (even duplicated) in Cat-alogue")
	assert_eq(sm.get_cat_win_count("Chill Cat"), 1, "Multiple copies in one run count as 1 win for that cat")
	assert_false(sm.has_won_with_cat("Alien Cat"), "Unowned cat is not marked won")
	await free_node(main)

	# Add a loss on another scenario -> check overall career stats (1W, 1L -> 50% win rate)
	sm.update_after_game(1, false, 0)
	var overall = sm.get_overall_stats()
	assert_eq(overall["total_wins"], 1)
	assert_eq(overall["total_losses"], 1)
	assert_eq(overall["win_rate"], 50)
	assert_eq(overall["scenarios_cleared"], 1)

	# Open ProfileModal on Scenario Select -> edit player + cat name, verify save & filter tabs
	var gs = GameSelectScene.instantiate()
	tree.root.add_child(gs)
	await wait_frames(2)
	gs.open_profile()
	await wait_frames(1)

	var pm = gs.profile_modal
	assert_true(pm.visible, "ProfileModal opens cleanly")
	assert_contains(pm.get_node("ProfilePanel/CatalogueHeader").text, "Won with 4 /", "Cat-alogue counts Chill, Roomba, Fat, and Bongo (4 unique cats)")

	var bc = tree.root.get_node("BackendClient")
	bc.reset()
	pm.get_node("ProfilePanel/NamesCard/PlayerNameEdit").text = "Albert"
	pm.get_node("ProfilePanel/NamesCard/CatNameEdit").text = "Mochi"
	pm.get_node("ProfilePanel/NamesCard/SaveNamesButton").emit_signal("pressed")
	assert_eq(sm.get_username(), "Albert", "Profile saves updated leaderboard name")
	assert_eq(sm.get_catname(), "Mochi", "Profile saves updated cat name")
	assert_eq(pm.get_node("ProfilePanel/GreetingLabel").text, "Albert  &  Mochi")
	assert_eq(bc.synced_profiles.size(), 1, "Saving profile syncs names to BackendClient")

	# Switch to Account & Sync tab -> Recovery Code is masked by default and reveals on Reveal toggle
	pm.get_node("ProfilePanel/TabSyncButton").emit_signal("pressed")
	await wait_frames(1)
	var sync_pane: Control = pm.get_node("ProfilePanel/CollectionFrame/SyncPane")
	assert_true(sync_pane.visible, "Account & Sync tab reveals SyncPane")
	var rec_lbl: Label = sync_pane.find_child("RecoveryCodeLabel", true, false)
	var reveal_btn: Button = sync_pane.find_child("RevealRecoveryButton", true, false)
	assert_eq(rec_lbl.text, "CAT-••••-••••-ABCD", "Recovery code is masked by default for screenshot/stream privacy")
	reveal_btn.emit_signal("pressed")
	assert_eq(rec_lbl.text, "CAT-TEST-2345-ABCD", "Reveal button exposes full recovery code")

	# Pasting into Link Device sanitizes whitespace/newlines and populates the field cleanly
	var link_card: Control = sync_pane.get_node("DeviceLinkCard")
	var paste_btn: Button = link_card.get_node("PasteLinkButton")
	var link_edit: LineEdit = link_card.get_node("LinkCodeEdit")
	var link_status: Label = link_card.get_node("LinkStatusLabel")
	assert_eq(paste_btn.text, "Paste", "Device link row includes a dedicated Paste button")
	pm._apply_pasted_link_code("  CAT-9999-8888-7777\r\n  ")
	assert_eq(link_edit.text, "CAT-9999-8888-7777", "Pasting strips surrounding whitespace and newlines")
	assert_contains(link_status.text, "Pasted")
	pm._apply_pasted_link_code("   \n ")
	assert_eq(link_edit.text, "CAT-9999-8888-7777", "Empty clipboard does not erase an entered code")
	assert_contains(link_status.text, "Clipboard empty")

	# Real BackendClient.apply_pasted_text routes pasted recovery codes into focused LinkCodeEdit
	var BackendClientScript = load("res://backend_client.gd")
	var real_bc = BackendClientScript.new()
	real_bc.enabled = false
	tree.root.add_child(real_bc)
	link_edit.text = "OLD-CODE"
	link_edit.grab_focus()
	await wait_frames(1)
	assert_true(real_bc.apply_pasted_text("  CAT-9999-8888-7777 \n"), "Web paste bridge populates focused LinkCodeEdit")
	assert_eq(link_edit.text, "CAT-9999-8888-7777", "Web paste bridge replaces LinkCodeEdit text cleanly without duplicating")
	await free_node(real_bc)

	# Linking another device via recovery code adopts names & code cleanly
	bc.recover_responses["CAT-9999-8888-7777"] = {
		"ok": true,
		"recovery_code": "CAT-9999-8888-7777",
		"display_name": "LinkedPlayer",
		"cat_name": "Biscuit",
		"merged_runs": 1,
	}
	link_card.get_node("LinkDeviceButton").emit_signal("pressed")
	await wait_frames(2)
	assert_eq(sm.get_username(), "LinkedPlayer", "Device link restores leaderboard name")
	assert_eq(sm.get_catname(), "Biscuit", "Device link restores cat name")
	assert_eq(rec_lbl.text, "CAT-9999-8888-7777", "Device link updates displayed recovery code")
	assert_contains(link_status.text, "Linked")

	# Switch back to Cat-alogue tab & filter to Won only -> exactly 4 visible cards!
	pm.get_node("ProfilePanel/TabCatalogueButton").emit_signal("pressed")
	await wait_frames(1)
	pm.set_filter_mode(pm.FilterMode.WON)
	var visible_won = 0
	for child in pm._catalogue_grid.get_children():
		if child.visible:
			visible_won += 1
	assert_eq(visible_won, 4, "Won filter shows only the 4 cats won with")

	pm.close_profile()
	assert_false(pm.visible)
	sm.reset()
	await free_node(gs)

func test_run_stats_daily_history_shop_undo_and_winning_board() -> void:
	# 1. Dual Y-axis scaling math (positive, dual independent scales, and aligned negative 0-baseline)
	var sc_low = RunStatsGraphScript.compute_dual_axis_scale([3, 6], [1, 4], 5)
	assert_eq(sc_low["pop_max"], 10, "Low Pop auto-scales to minimum ceiling 10")
	assert_eq(sc_low["cash_max"], 10, "Low Cash auto-scales to minimum ceiling 10")
	assert_eq(sc_low["neg_intervals"], 0)

	var sc_dual = RunStatsGraphScript.compute_dual_axis_scale([12, 42, 35], [2, 8, 6], 5)
	assert_eq(sc_dual["pop_max"], 50, "Peak Pop 42 scales left axis to 50 (step 10)")
	assert_eq(sc_dual["cash_max"], 10, "Peak Cash 8 keeps right axis at 10 (step 2)")

	var sc_neg = RunStatsGraphScript.compute_dual_axis_scale([5, 22], [4, -5], 5)
	assert_true(sc_neg["neg_intervals"] >= 1 and sc_neg["neg_intervals"] <= 2, "Negative cash -5 extends below zero while bounding negative plot height")
	assert_true(sc_neg["cash_min"] <= -5, "Bounded negative cash axis still covers -5 cleanly")
	assert_eq(sc_neg["pop_min"], -sc_neg["pop_step"] * sc_neg["neg_intervals"], "Left axis aligns 0-baseline with right axis")
	assert_eq(sc_neg["cash_min"], -sc_neg["cash_step"] * sc_neg["neg_intervals"], "Right axis aligns 0-baseline with left axis")

	# 2. Cat icon extraction works cleanly for diverse cats
	for cid in ["bongo_cat", "party_cat", "copy_cat", "shrodinger_cat", "alien_cat", "pokemaster_cat"]:
		var cat_res = load_cat_copy(cid)
		assert_not_null(RunStatsGraphScript.get_cat_icon_texture(cat_res), "Icon texture should extract for %s" % cid)

	# 3. Full run tracking: normal day + shop buys/undos + bust + IOU + winning board capture
	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(2)

	var bongo = load_cat_copy("bongo_cat")
	var fortune = load_cat_copy("fortune_cat")
	var party = load_cat_copy("party_cat")
	var avail: Array[Cat] = [bongo, fortune, party]
	main._on_start_game_start_game(avail)
	await wait_frames(2)

	# Day 1 House -> earn 14 Pop, $6 Cash
	main.current_scene.scored_pop = 14
	main.current_scene.scored_cash = 6
	main.current_scene.total_pop = 20
	main.current_scene.total_cash = 10
	main._on_house_switch_scene(false)
	await wait_frames(2)

	var d1 = main.run_stats.get_day_entry(1)
	assert_eq(d1["pop_earned"], 14)
	assert_eq(d1["cash_earned"], 6)
	assert_false(d1["busted"])
	assert_false(d1["won"])

	# Day 1 Shop -> buy 2x Bongo, 1x Fortune (then undo Fortune), 2x Tower (then undo 1 Tower)
	var shop = main.current_scene
	assert_eq(shop.name, "Shop")
	shop._on_buy_cat(bongo)
	shop._on_buy_cat(bongo)
	shop._on_buy_cat(fortune)
	assert_true(shop.undo_last_purchase(), "Undo should revert Fortune Cat purchase")
	shop._on_upgrade_tree_button_pressed()
	shop._on_upgrade_tree_button_pressed()
	assert_true(shop.undo_last_purchase(), "Undo should revert second Tower upgrade")
	main._on_shop_switch_scene()
	await wait_frames(2)

	d1 = main.run_stats.get_day_entry(1)
	assert_eq(d1["cats_bought"].size(), 2, "Net bought cats on Day 1 should exclude undone Fortune Cat")
	assert_eq(d1["cats_bought"][0].name, "Bongo Cat")
	assert_eq(d1["cats_bought"][1].name, "Bongo Cat")
	assert_eq(d1["tower_upgrades"], 1, "Net tower upgrades on Day 1 should exclude undone upgrade")

	# Day 2 House -> Busted day (0 Pop, $0)
	main.current_scene.scored_pop = 0
	main.current_scene.scored_cash = 0
	main._on_house_switch_scene(true)
	await wait_frames(2)
	var d2 = main.run_stats.get_day_entry(2)
	assert_true(d2["busted"], "Day 2 should be marked busted")
	assert_eq(d2["pop_earned"], 0)
	main._on_shop_switch_scene()
	await wait_frames(2)

	# Day 3 House -> Negative cash triggers IOU
	main.current_scene.scored_pop = 6
	main.current_scene.scored_cash = -5
	main.current_scene.total_pop = 18
	main.current_scene.total_cash = -5
	main._on_house_switch_scene(false)
	await wait_frames(1)
	var d3 = main.run_stats.get_day_entry(3)
	assert_eq(d3["cash_earned"], -5, "Negative day cash should be recorded")
	assert_eq(d3["iou_type"], "cash", "Negative cash IOU should be recorded on Day 3")
	main.get_node("IOUScene/Button").emit_signal("pressed")
	await wait_frames(2)
	main._on_shop_switch_scene()
	await wait_frames(2)

	# Day 4 House -> 4 Star Cats + 1 Chill Cat win the run!
	var house = main.current_scene
	assert_eq(house.day, 4)
	house.cats_inside.clear()
	for _i in range(4):
		house.cats_inside.append(load_cat_copy("party_cat"))
	house.cats_inside.append(load_cat_copy("chill_cat"))
	var expected_board = house.get_current_board_score()
	assert_true(expected_board["pop"] > 0, "Winning board with 4 Party Cats + Chill Cat has positive Pop")
	house.end_day()
	await wait_frames(2)

	var d4 = main.run_stats.get_day_entry(4)
	assert_true(d4["won"], "Day 4 should be marked as winning day")
	assert_eq(d4["pop_earned"], expected_board["pop"], "Winning day plots board's Pop instead of 0")
	assert_eq(d4["cash_earned"], expected_board["cash"], "Winning day plots board's Cash")
	assert_eq(main.run_stats.daily_history.size(), 4)

	# 4. Victory screen directly shows StatsView (no CatsScroll or StatsButton)
	var wg = main.get_node("WinGame")
	assert_true(wg.visible)
	assert_null(wg.get_node_or_null("StatsButton"), "Victory screen no longer needs a Stats button")
	assert_null(wg.get_node_or_null("CatsScroll"), "Victory screen replaces old CatsScroll with StatsView")
	assert_true(wg.get_node("StatsView").visible, "Victory screen displays StatsView directly by default")

	var sv = wg.get_node("StatsView")
	assert_eq(sv.get_day_count(), 4)
	assert_true(sv.get_axis_scale()["neg_intervals"] > 0, "Negative cash on Day 3 extends Y-axis below zero")
	var purch_content = sv.get_node("PurchasesFrame/PurchasesScroll/PurchasesContent")
	assert_not_null(purch_content.get_node_or_null("BoughtCat_D1_Bongo_Cat"), "Grouped Bongo Cat tile exists under Day 1")
	assert_not_null(purch_content.get_node_or_null("BoughtTower_D1"), "Tower +1 tile exists under Day 1")
	var d1_tip = sv.build_day_tooltip_text(0)
	assert_contains(d1_tip, "Bongo Cat ×2", "Day 1 tooltip groups duplicate buys with ×2")
	assert_contains(d1_tip, "Tower +1", "Day 1 tooltip includes Tower upgrade")
	var d3_tip = sv.build_day_tooltip_text(2)
	assert_contains(d3_tip, "IOU Penalty: -35 Pop", "Day 3 tooltip notes -35 Pop IOU penalty for -$5 shortfall")
	var d4_tip = sv.build_day_tooltip_text(3)
	assert_contains(d4_tip, "VICTORY", "Day 4 tooltip marks Victory")

	await free_node(main)

func test_game_over_stats_tab_toggle_and_25_day_graph() -> void:
	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(2)

	var bongo = load_cat_copy("bongo_cat")
	var party = load_cat_copy("party_cat")
	var avail: Array[Cat] = [bongo, party]
	main._on_start_game_start_game(avail)
	await wait_frames(2)

	# Populate 24 prior days and finish Day 25 to trigger GameOver
	for d in range(1, 25):
		var busted = (d % 7 == 0)
		main.run_stats.record_day_house(d, 0 if busted else d + 3, 0 if busted else (d % 6), busted, false, "")
		if d % 4 == 0:
			main.run_stats.record_day_shop(d, [bongo, party if d >= 16 else bongo], 1)

	main.day = 25
	main.current_scene.day = 25
	main.current_scene.scored_pop = 24
	main.current_scene.scored_cash = 5
	main._on_house_switch_scene(false)
	await wait_frames(2)

	var go = main.get_node("GameOver")
	assert_true(go.visible, "Day 25 triggers GameOver")
	assert_eq(go.get_node("Subtitle").text, "Your \"owner\" came back before you could host 4 ★ Star Cats!", "GameOver uses updated owner subtext")
	assert_null(go.get_node_or_null("StatsCard"), "GameOver no longer includes Run Summary StatsCard")
	assert_null(go.get_node_or_null("StatsButton"), "GameOver no longer includes Stats toggle button")
	assert_true(go.get_node("StatsGraphCard").visible, "GameOver shows StatsGraphCard immediately")
	assert_true(go.get_node("MemeFrame").visible, "GameOver keeps MemeFrame visible beside StatsGraphCard")
	var graph_rect = Rect2(go.get_node("StatsGraphCard").position, go.get_node("StatsGraphCard").size)
	var meme_rect = Rect2(go.get_node("MemeFrame").position, go.get_node("MemeFrame").size)
	assert_false(graph_rect.intersects(meme_rect), "StatsGraphCard and MemeFrame must not overlap")
	assert_eq(go.get_node("StatsGraphCard/StatsView").get_day_count(), 25, "GameOver graph displays all 25 days")

	# Retry resets daily_history cleanly
	go.get_node("RetryButton").emit_signal("pressed")
	await wait_frames(2)
	assert_eq(main.run_stats.daily_history.size(), 0, "Retry Scenario resets daily_history")
	await free_node(main)

func test_backend_telemetry_actions_and_restart_abandon() -> void:
	var bc = tree.root.get_node("BackendClient")
	bc.reset()

	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(2)

	var bongo = load_cat_copy("bongo_cat")
	var fortune = load_cat_copy("fortune_cat")
	var avail: Array[Cat] = [bongo, fortune]
	main._on_start_game_start_game(avail)
	await wait_frames(2)

	assert_eq(bc.started_runs.size(), 1, "Starting a game triggers BackendClient.begin_run")
	assert_eq(bc.started_runs[0]["shop_cats"].size(), 2)

	# House: open door logs open_door event with cat + noise snapshot
	var house = main.current_scene
	house.open_door()
	await wait_frames(1)
	var open_events = bc.logged_actions.filter(func(e): return e["action_type"] == "open_door")
	assert_eq(open_events.size(), 1, "Opening door logs an open_door telemetry action")
	assert_false(str(open_events[0]["payload"].get("cat", "")).is_empty(), "open_door payload includes cat name")

	# End Day 1 house -> Shop: buy cat, upgrade tower, undo upgrade, end shop
	house.scored_pop = 10
	house.scored_cash = 5
	house.total_pop = 10
	house.total_cash = 5
	main._on_house_switch_scene(false)
	await wait_frames(2)
	assert_eq(bc.house_days.size(), 1, "House end records structured day summary")

	var shop = main.current_scene
	shop._on_buy_cat(fortune)
	shop._on_upgrade_tree_button_pressed()
	assert_true(shop.undo_last_purchase())
	shop._on_end_day_pressed()
	await wait_frames(2)

	assert_eq(bc.shop_days.size(), 1, "Shop end records shop summary")
	assert_eq(bc.shop_days[0]["cats_bought"], ["Fortune Cat"])
	assert_eq(bc.shop_days[0]["tower_upgrades"], 0)
	assert_eq(bc.flush_count, 1, "End of day triggers a batched flush")
	assert_true(bc.logged_actions.any(func(e): return e["action_type"] == "buy_cat"))
	assert_true(bc.logged_actions.any(func(e): return e["action_type"] == "upgrade_tower"))
	assert_true(bc.logged_actions.any(func(e): return e["action_type"] == "undo_purchase"))
	assert_true(bc.logged_actions.any(func(e): return e["action_type"] == "shop_end"))

	# Restarting mid-run finalizes the prior run as 'restarted' and starts a fresh run
	main.restart_current_run()
	await wait_frames(2)
	assert_eq(bc.finished_runs.size(), 1, "Restarting mid-run finalizes previous run")
	assert_eq(bc.finished_runs[0]["status"], "restarted")
	assert_eq(bc.started_runs.size(), 2, "Restarting starts a new backend run")

	await free_node(main)


func test_db_first_stats_sync_offline_fallback_and_leaderboard_refresh() -> void:
	var sm = tree.root.get_node("SaveManager")
	var bc = tree.root.get_node("BackendClient")
	sm.reset()
	bc.reset()

	# 1. Local browser fallback works when DB is unreachable (remote_stats_response empty)
	sm.update_after_game(0, true, 22)
	var gs_offline = GameSelectScene.instantiate()
	tree.root.add_child(gs_offline)
	await wait_frames(3)
	assert_true(bc.stats_fetch_count >= 1, "GameSelect attempts to read stats from DB first")
	assert_eq(sm.get_stats_for_scenario(0)["wins"], 1, "Offline fallback preserves local wins")
	assert_contains(gs_offline.get_node("YourStats/Stats").text, "22 days", "Offline fallback renders local fastest clear")
	await free_node(gs_offline)

	# 2. When DB responds, DB stats take precedence over stale local browser stats
	bc.reset()
	bc.remote_stats_response = {
		"display_name": "DbPlayer",
		"cat_name": "DbCat",
		"scenarios": {
			"0": {"wins": 3, "losses": 1, "current_streak": 2, "best_streak": 2, "fast_streak": 2, "best_fast_streak": 2, "fastest_clear": 14},
			"3": {"wins": 1, "losses": 0, "current_streak": 1, "best_streak": 1, "fast_streak": 1, "best_fast_streak": 1, "fastest_clear": 18},
		},
		"won_cats": {"Chill Cat": 4, "Fortune Cat": 2},
	}
	var gs_online = GameSelectScene.instantiate()
	tree.root.add_child(gs_online)
	await wait_frames(3)
	assert_eq(sm.get_stats_for_scenario(0)["wins"], 3, "DB stats override local wins")
	assert_eq(sm.get_stats_for_scenario(0)["fastest_clear"], 14, "DB stats override local fastest clear")
	assert_eq(sm.get_cat_win_count("Fortune Cat"), 2, "DB sync populates Cat-alogue won_cats")
	assert_eq(sm.get_username(), "DbPlayer", "DB sync updates username")
	assert_contains(gs_online.get_node("YourStats/Stats").text, "14 days", "YourStats panel updates live after DB sync")
	assert_eq(gs_online.get_node("ScenarioCard/ClearedBadge").text, "✓ 2/10", "Cleared header badge updates from DB")
	assert_eq(gs_online.get_node("ScenarioCard/MasteredBadge").text, "★ 2/10", "Mastered header badge updates from DB")
	assert_eq(gs_online.get_node("ScenarioCard/GoldMasteredBadge/GoldBadgeLabel").get_parsed_text(), "★★ 1/10", "Gold Star header badge updates from DB")

	# 3. Saving a leaderboard name in ProfileModal immediately refreshes the Scenario Leaderboard
	bc.fetched_preset_boards.clear()
	bc.preset_leaderboard_responses[0] = [
		{"player_name": "RenamedCat", "days_left": 11, "days_played": 14, "timestamp": 1700000000000}
	]
	gs_online.open_profile()
	await wait_frames(1)
	var pm = gs_online.profile_modal
	pm.get_node("ProfilePanel/NamesCard/PlayerNameEdit").text = "RenamedCat"
	pm.get_node("ProfilePanel/NamesCard/SaveNamesButton").emit_signal("pressed")
	await wait_frames(3)
	assert_true(bc.fetched_preset_boards.has(0), "Saving profile name re-fetches active scenario leaderboard")
	assert_eq(gs_online.get_node("Leaderboard/Tree").get_root().get_first_child().get_text(0), "#1")
	assert_eq(gs_online.get_node("Leaderboard/Tree").get_root().get_first_child().get_text(1), "RenamedCat (You)")
	assert_eq(gs_online.get_node("Leaderboard/Tree").get_root().get_first_child().get_text(2), "14 days")

	sm.reset()
	bc.reset()
	await free_node(gs_online)


func test_leaderboard_streaks_tab_switching_and_custom_layout() -> void:
	var sm = tree.root.get_node("SaveManager")
	var bc = tree.root.get_node("BackendClient")
	sm.reset()
	bc.reset()

	bc.preset_leaderboard_responses[0] = [
		{"player_name": "SpeedCat", "days_left": 11, "days_played": 14, "timestamp": 1700000000000},
	]
	bc.preset_streak_responses[0] = [
		{"player_name": "StreakCat", "best_streak": 4, "current_streak": 2, "wins": 6, "timestamp": 1700000000000},
		{"player_name": "OneWinCat", "best_streak": 1, "current_streak": 1, "wins": 1, "timestamp": 1700086400000},
	]
	bc.preset_streak_responses[11] = [
		{"player_name": "ExpertStreak", "best_streak": 3, "current_streak": 3, "wins": 3, "timestamp": 1700000000000},
	]

	var gs = GameSelectScene.instantiate()
	tree.root.add_child(gs)
	await wait_frames(3)

	var lb_tree: Tree = gs.get_node("Leaderboard/Tree")
	var tabs: Control = gs.get_node("Leaderboard/LeaderboardTabs")
	var fastest_btn: Button = gs.get_node("Leaderboard/LeaderboardTabs/FastestTabButton")
	var streaks_btn: Button = gs.get_node("Leaderboard/LeaderboardTabs/StreaksTabButton")

	assert_true(tabs.visible, "Preset scenario shows LeaderboardTabs")
	assert_eq(lb_tree.get_column_title(1), "Player")
	assert_eq(lb_tree.get_column_title(2), "Fastest Clear")
	assert_eq(lb_tree.get_root().get_first_child().get_text(0), "#1")
	assert_eq(lb_tree.get_root().get_first_child().get_text(1), "SpeedCat")
	assert_eq(lb_tree.get_root().get_first_child().get_text(2), "14 days")
	assert_eq(bc.fetched_preset_boards.size(), 1)

	# Switch to Win Streaks tab -> instant swap from cached bundle (no extra network call)
	streaks_btn.emit_signal("pressed")
	await wait_frames(1)
	assert_eq(bc.fetched_preset_boards.size(), 1, "Switching to Win Streaks uses already-fetched bundle without re-fetching")
	assert_eq(lb_tree.get_column_title(2), "Best Streak")
	var first_streak = lb_tree.get_root().get_first_child()
	assert_eq(first_streak.get_text(0), "#1")
	assert_eq(first_streak.get_text(1), "StreakCat")
	assert_eq(first_streak.get_text(2), "4 wins")
	var second_streak = first_streak.get_next()
	assert_eq(second_streak.get_text(0), "#2")
	assert_eq(second_streak.get_text(1), "OneWinCat")
	assert_eq(second_streak.get_text(2), "1 win")

	# Selecting another scenario preserves Win Streaks tab selection
	gs._on_scenario_list_item_selected(9)
	assert_eq(gs.get_node("Leaderboard/LeaderboardEmptyOverlay").text, "Loading win streaks...")
	await wait_frames(3)
	assert_eq(lb_tree.get_column_title(2), "Best Streak")
	assert_eq(lb_tree.get_root().get_first_child().get_text(1), "ExpertStreak")
	assert_eq(lb_tree.get_root().get_first_child().get_text(2), "3 wins")

	# Custom scenario: empty hides tabs; valid shows tabs and renders custom streaks
	var custom_row = gs.get_list_index_for_scenario_id(GameConstants.CUSTOM_SCENARIO_ID)
	gs._on_scenario_list_item_selected(custom_row)
	await wait_frames(1)
	assert_false(tabs.visible, "Empty custom scenario hides LeaderboardTabs")

	gs.custom_picker.fill_random()
	await wait_frames(1)
	var custom_code: String = gs.selected_scenario_code
	bc.custom_leaderboard_responses[custom_code] = [
		{"player_name": "CustomFast", "days_left": 8, "days_played": 17, "timestamp": 1700000000000},
	]
	bc.custom_streak_responses[custom_code] = [
		{"player_name": "CustomStreaker", "best_streak": 5, "current_streak": 5, "wins": 5, "timestamp": 1700000000000},
	]
	gs.custom_scores.erase(custom_code)
	gs.custom_streak_scores.erase(custom_code)
	gs._ensure_custom_leaderboard_loaded(custom_code)
	await wait_frames(3)
	assert_true(tabs.visible, "Valid custom scenario shows LeaderboardTabs")
	assert_eq(lb_tree.get_column_title(2), "Best Streak")
	assert_eq(lb_tree.get_root().get_first_child().get_text(1), "CustomStreaker")
	assert_eq(lb_tree.get_root().get_first_child().get_text(2), "5 wins")

	# Switch back to Fastest Clear on Custom Scenario
	fastest_btn.emit_signal("pressed")
	await wait_frames(1)
	assert_eq(lb_tree.get_column_title(2), "Fastest Clear")
	assert_eq(lb_tree.get_root().get_first_child().get_text(1), "CustomFast")
	assert_eq(lb_tree.get_root().get_first_child().get_text(2), "17 days")

	sm.reset()
	bc.reset()
	await free_node(gs)


func test_victory_mvps_highlights_and_timeline_header_layout() -> void:
	var sm = tree.root.get_node("SaveManager")
	var bc = tree.root.get_node("BackendClient")
	sm.reset()
	bc.reset()
	sm.save_username("MvpTester")

	# 1. Verify RunStats MVP aggregation, CopyCat self-credit, and conditional highlights
	var rs = RunStats.new()
	rs.scenario = 10 # 8. Purr-erty Taxes (long scenario name)
	rs.days = 22
	rs.cat_tower_size = 23
	rs.days_failed = 4
	rs.total_popularity = 305
	rs.total_cash = 187
	rs.best_pop_day = 43
	rs.best_cash_day = 28
	rs.time_seconds = 267

	var stretch = load_cat_copy("stretch_cat")
	var fortune1 = load_cat_copy("fortune_cat")
	var fortune2 = load_cat_copy("fortune_cat")
	var dj = load_cat_copy("dj_cat")
	var fisher = load_cat_copy("fisher_cat")
	var police = load_cat_copy("police_cat")
	var roomba = load_cat_copy("troublemaker_cat")
	var copycat = load_cat_copy("copy_cat")
	rs.cats.assign([stretch, fortune1, fortune2, dj, fisher, police, roomba, copycat])

	# Multiple Fortune Cats combine into one species total ($96 > DJ's $60)
	rs.record_cat_score(fortune1, 0, 48)
	rs.record_cat_score(fortune2, 0, 48)
	rs.record_cat_score(dj, 0, 60)
	rs.record_cat_score(stretch, 118, 0)
	# CopyCat while transformed still credits "CopyCat"
	copycat.name = "CopyCat (Stretch Cat)"
	rs.record_cat_score(copycat, 42, 0)
	copycat.name = "CopyCat"

	assert_eq(rs.get_pop_mvp().get("name", ""), "Stretch Cat", "Pop MVP picks top species")
	assert_eq(int(rs.get_pop_mvp().get("value", 0)), 118)
	assert_eq(int(rs.cat_pop_totals.get("CopyCat", 0)), 42, "Transformed CopyCat credits CopyCat itself")
	assert_eq(rs.get_cash_mvp().get("name", ""), "Fortune Cat", "Cash MVP sums across duplicate copies")
	assert_eq(int(rs.get_cash_mvp().get("value", 0)), 96)
	assert_eq(int(rs.get_cash_mvp().get("copies", 0)), 2)

	# No optional events yet -> highlights should be empty
	assert_eq(rs.get_highlights(3).size(), 0, "Optional highlights stay hidden when none occurred")

	# Add Risked Busting + Ability MVP + Most Booted -> all 3 appear in priority order
	rs.record_ability_use(fisher)
	rs.record_ability_use(fisher)
	rs.record_ability_use(police)
	rs.record_risky_draw(true)
	rs.record_risky_draw(true)
	rs.record_risky_draw(false)
	rs.record_cat_booted(roomba)
	rs.record_cat_booted(roomba)
	var hi = rs.get_highlights(3)
	assert_eq(hi.size(), 3)
	assert_eq(str(hi[0]["id"]), "ability_mvp")
	assert_eq(str(hi[0]["name"]), "Fisher Cat")
	assert_eq(str(hi[1]["id"]), "risked_busting")
	assert_eq(str(hi[1]["name"]), "3× at 2/3 Noise")
	assert_eq(str(hi[1]["detail"]), "2 survived")
	assert_eq(str(hi[2]["id"]), "most_booted")
	assert_eq(str(hi[2]["name"]), "Roomba Cat")

	# Fallback highlights appear when top 3 aren't all filled
	var rs_fallback = RunStats.new()
	rs_fallback.record_cat_bust(roomba)
	rs_fallback.record_noise_cancelled(load_cat_copy("quiet_cat"), 4)
	var fb = rs_fallback.get_highlights(3)
	assert_eq(fb.size(), 2, "Troublemaker and Peacekeeper fill unused highlight slots")
	assert_eq(str(fb[0]["id"]), "troublemaker")
	assert_eq(str(fb[1]["id"]), "peacekeeper")

	# 2. Verify live House hooks record risky draws, boots, abilities, and per-cat scores
	var HouseScene = preload("res://house.tscn")
	var live_rs = RunStats.new()
	var h = HouseScene.instantiate()
	var r1 = load_cat_copy("troublemaker_cat")
	var r2 = load_cat_copy("troublemaker_cat")
	var r3 = load_cat_copy("troublemaker_cat")
	var safe_cat = load_cat_copy("chef_cat")
	var pol = load_cat_copy("police_cat")
	h.cat_resources.assign([r1, r2, r3, safe_cat, pol])
	h.cat_tower_size = 6
	h.run_stats = live_rs
	h.score_animation_delay = 0.01
	tree.root.add_child(h)
	await wait_frames(1)

	# Bring 2 Roombas inside -> Noise = 2/3, 1 Roomba still outside!
	h.next_cat = r1
	h.cats_outside.erase(r1)
	h.open_door()
	h.next_cat = r2
	h.cats_outside.erase(r2)
	h.open_door()
	assert_eq(h.trouble, 2)
	assert_eq(live_rs.risky_draws_attempted, 0, "Draws below 2/3 Noise or peeked are not risky draws")

	# Force a blind draw at 2/3 Noise with Roomba #3 still in cats_outside (put only safe_cat & r3 outside; draw safe_cat via rigged deck? Use 2-step check)
	# First verify blind draw when noisy cat outside counts as risky draw:
	h.cats_outside.assign([r3])
	h.next_cat = null
	h.open_door() # draws r3 -> busts!
	assert_eq(live_rs.risky_draws_attempted, 1, "Blind draw at 2/3 Noise with noisy cat outside counts as risky draw")
	assert_eq(live_rs.risky_draws_survived, 0, "Busting on risky draw does not increment survived")
	assert_eq(int(live_rs.cat_bust_counts.get("Roomba Cat", 0)), 1, "Busting Roomba recorded as Troublemaker")
	await free_node(h)

	# Verify Victory screen renders MVP cards, Highlights, and unclipped timeline subtitle
	for day_i in range(1, 23):
		var busted = day_i in [3, 11, 12, 15]
		var reason = "overflow" if day_i == 12 else ("noise" if busted else "")
		rs.record_day_house(day_i, 0 if busted else (10 + day_i), 0 if busted else (5 + day_i), busted, day_i == 22, "", 0, reason)
		if day_i <= 15:
			rs.record_day_shop(day_i, [load_cat_copy("fortune_cat")], 1)
	var WinScene = preload("res://win_game.tscn")
	var wg = WinScene.instantiate()
	tree.root.add_child(wg)
	wg.set_stats(rs)
	await wait_frames(2)

	var wg_vbox = wg.get_node("StatsCard/RightMargin/RightVBox")
	var pop_card = wg_vbox.get_node_or_null("MvpBox/PopMvpCard")
	var cash_card = wg_vbox.get_node_or_null("MvpBox/CashMvpCard")
	assert_true(pop_card != null, "Victory screen builds PopMvpCard")
	assert_true(cash_card != null, "Victory screen builds CashMvpCard")
	var stretch_icon = RunStatsGraphScript.get_cat_icon_texture(stretch)
	assert_true(RunStatsGraphScript._texture_has_visible_pixels(stretch_icon), "Stretch Cat icon texture region must have visible pixels (not blank Top frame 0)")
	assert_eq(pop_card.get_node("HBoxContainer/VBoxContainer/CatNameLabel").text if pop_card.has_node("HBoxContainer/VBoxContainer/CatNameLabel") else pop_card.find_child("CatNameLabel", true, false).text, "Stretch Cat")
	assert_eq(cash_card.find_child("CatNameLabel", true, false).text, "Fortune Cat")
	assert_eq(wg_vbox.get_node("HighlightsScroll/HighlightsBox").get_child_count(), rs.get_victory_highlights(0).size(), "Victory screen renders all applicable highlights inside HighlightsScroll")
	assert_true(wg_vbox.get_node("HighlightsScroll/HighlightsBox").get_child_count() >= 3, "Victory screen renders at least 3 highlights")

	var sv = wg.get_node("StatsView")
	assert_contains(sv.build_day_tooltip_text(2), "× BUSTED", "Noise bust day tooltip displays BUSTED")
	assert_contains(sv.build_day_tooltip_text(11), "× CRASHED", "Tower overflow day tooltip displays CRASHED")
	assert_false(sv.build_day_tooltip_text(11).contains("BUSTED"), "Tower overflow day tooltip does not say BUSTED")
	var sub_lbl: Label = sv.get_node("HeaderBar/TitleRow/SubtitleLabel")
	var legend_box: Control = sv.get_node("HeaderBar/LegendBox")
	assert_contains(sub_lbl.text, "15 Cats Bought", "Timeline subtitle contains Cats Bought")
	assert_contains(sub_lbl.text, "+15 Tower", "Timeline subtitle contains Tower upgrades")
	var font = sub_lbl.get_theme_font("font")
	var fsize = sub_lbl.get_theme_font_size("font_size")
	var text_w = font.get_string_size(sub_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	assert_true(text_w <= sub_lbl.size.x + 2.0, "Timeline subtitle fits inside SubtitleLabel without clipping (text_w=%.1f, box_w=%.1f)" % [text_w, sub_lbl.size.x])
	assert_true(sv.get_node("HeaderBar/TitleRow").size.x + 12.0 <= legend_box.position.x, "TitleRow does not overlap LegendBox")

	sm.reset()
	bc.reset()
	await free_node(wg)


func test_end_game_badges_victory_and_game_over() -> void:
	var sm = tree.root.get_node("SaveManager")
	var bc = tree.root.get_node("BackendClient")
	sm.reset()
	bc.reset()
	sm.save_username("BadgeTester")

	# 1. Rare/funny Victory badges take up to 2 slots + deduplicated stat highlight fills slot 3 (when no Challenge completed)
	var rs = RunStats.new()
	rs.scenario = 1
	rs.days = 25
	rs.days_failed = 4
	rs.cat_tower_size = 15
	rs.total_popularity = 260
	rs.total_cash = 140
	var mew = load_cat_copy("mew_cat")
	var knife = load_cat_copy("knife_cat")
	var roomba = load_cat_copy("troublemaker_cat")
	var filler_deck: Array[Cat] = [mew, knife, roomba]
	for _i in range(12):
		filler_deck.append(load_cat_copy("chill_cat"))
	rs.cats.assign(filler_deck)
	rs.record_won_with_mew(mew)
	rs.record_tower_collapse(load_cat_copy("love_cat"))
	rs.record_ability_use(knife)
	rs.record_ability_use(knife)
	rs.record_cat_booted(roomba)

	var vh = rs.get_victory_highlights(3)
	assert_eq(vh.size(), 3, "Victory highlights fills 3 slots")
	assert_eq(str(vh[0]["id"]), "mew_miracle", "Mew Miracle takes top priority")
	assert_eq(str(vh[1]["id"]), "buzzer_beater", "Buzzer Beater (Day 25) takes second rare slot")
	assert_eq(str(vh[2]["id"]), "ability_mvp", "Third slot reserved for stat highlight when 2 rare badges selected")

	# 2. Bustin' Makes Me Feel Good triggers on >=4 busted days win + uses Ghostbuster Cat sprite
	var rs_bustin = RunStats.new()
	rs_bustin.days = 21
	rs_bustin.days_failed = 4
	rs_bustin.cat_tower_size = 15
	rs_bustin.record_ability_use(knife)
	var bh = rs_bustin.get_victory_highlights(3)
	assert_eq(str(bh[0]["id"]), "bustin_feel_good")
	assert_eq(str(bh[0]["name"]), "Bustin' Makes Me Feel Good")
	assert_true(bh[0]["cat"] != null and str(bh[0]["cat"].name) == "Ghostbuster Cat", "Bustin' badge uses Ghostbuster Cat portrait")

	# 3. Deduplication: Risk Taker (4-8 streak) upgrades to Nine Lives (9+ streak); both suppress Risked Busting card
	var rs_dedup = RunStats.new()
	rs_dedup.days = 22
	rs_dedup.days_failed = 1
	rs_dedup.cat_tower_size = 15
	for i in range(8):
		rs_dedup.record_risky_draw(true)
	rs_dedup.record_ability_use(knife)
	rs_dedup.record_cat_booted(roomba)
	var dh8_ids: Array[String] = []
	for item in rs_dedup.get_victory_highlights(3):
		dh8_ids.append(str(item["id"]))
	assert_true(dh8_ids.has("risk_taker"), "4-8 consecutive risky survivals grants Risk Taker")
	assert_false(dh8_ids.has("nine_lives"), "8 consecutive risky survivals is not enough for Nine Lives")
	assert_false(dh8_ids.has("risked_busting"), "Risk Taker suppresses duplicate Risked Busting card")
	rs_dedup.record_risky_draw(true) # 9th in a row upgrades to Nine Lives!
	var dh = rs_dedup.get_victory_highlights(3)
	var dh_ids: Array[String] = []
	for item in dh:
		dh_ids.append(str(item["id"]))
	assert_true(dh_ids.has("nine_lives"), "9 consecutive risky survivals upgrades to Nine Lives")
	assert_contains(str(dh[0].get("tooltip", "")), "Made 9 risky draws at 2/3 Noise and survived 9 of them", "Nine Lives hover tooltip explains total risky draws and survivals")
	assert_false(dh_ids.has("risk_taker"), "Nine Lives replaces Risk Taker at 9+ streak")
	assert_false(dh_ids.has("risked_busting"), "Nine Lives suppresses duplicate Risked Busting card")
	assert_true(dh_ids.has("ability_mvp"))
	assert_true(dh_ids.has("most_booted"))

	# Challenge-only run gets at most 1 challenge card + 2 stat highlights
	var rs_mile = RunStats.new()
	rs_mile.days = 22
	rs_mile.days_failed = 0
	rs_mile.cat_tower_size = 8
	rs_mile.cats.assign([knife, roomba])
	rs_mile.record_risky_draw(true)
	rs_mile.record_ability_use(knife)
	rs_mile.record_cat_booted(roomba)
	var mh = rs_mile.get_victory_highlights(3)
	assert_eq(str(mh[0]["kind"]), "badge")
	assert_eq(str(mh[0]["id"]), "untouchable")
	assert_eq(str(mh[0]["title"]), "CHALLENGE", "Challenge tier displays CHALLENGE label")
	assert_eq(str(mh[1]["kind"]), "stat", "Second slot stays a stat highlight when only challenges triggered")
	assert_eq(str(mh[2]["kind"]), "stat")

	# Speedrunner (Badge <=20d) vs Fastest Cat in the West (Challenge <=15d)
	var rs_fast20 = RunStats.new()
	rs_fast20.days = 18
	rs_fast20.days_failed = 1
	rs_fast20.record_risky_draw(true)
	rs_fast20.record_ability_use(knife)
	var fh20 = rs_fast20.get_victory_highlights(3)
	assert_eq(str(fh20[0]["id"]), "speedrunner", "Day-18 win shows Speedrunner badge")
	assert_eq(str(fh20[0]["title"]), "BADGE", "Speedrunner is a Badge tier")
	assert_false(rs_fast20.get_all_earned_badge_ids(true).has("fastest_in_west"), "Day-18 win does not earn Fastest Cat in the West")

	var rs_fast15 = RunStats.new()
	rs_fast15.days = 15
	rs_fast15.days_failed = 1
	rs_fast15.record_risky_draw(true)
	rs_fast15.record_ability_use(knife)
	var fh15 = rs_fast15.get_victory_highlights(3)
	assert_eq(str(fh15[0]["id"]), "fastest_in_west", "Day-15 win upgrades Victory card to Fastest Cat in the West challenge")
	assert_eq(str(fh15[0]["title"]), "CHALLENGE")
	assert_true(fh15[0].get("cat", null) != null, "Fastest Cat in the West uses Cowboy Cat portrait")
	var all_fast15_ids = rs_fast15.get_all_earned_badge_ids(true)
	assert_true(all_fast15_ids.has("fastest_in_west") and all_fast15_ids.has("speedrunner"), "Day-15 win credits both Fastest Cat in the West and Speedrunner")

	# Ultimate Meowist Challenge: winning with both Tiny House (<=8 slots) and Minimalist (<=14 cats)
	var rs_ult = RunStats.new()
	rs_ult.days = 22
	rs_ult.days_failed = 1
	rs_ult.cat_tower_size = 8
	rs_ult.cats.assign([knife, roomba])
	rs_ult.record_risky_draw(true)
	rs_ult.record_ability_use(knife)
	var ult_ids = rs_ult.get_all_earned_badge_ids(true)
	assert_true(ult_ids.has("ultimate_meowist") and ult_ids.has("tiny_house") and ult_ids.has("minimalist"), "Tiny House + Minimalist win awards Ultimate Meowist Challenge")
	assert_eq(str(rs_ult.get_victory_highlights(3)[0]["id"]), "ultimate_meowist", "Ultimate Meowist Challenge takes top Run Highlights slot above Tiny House/Minimalist")

	# Scaredy Cat badge: never admitted a cat at 2/3 Noise while noise cats remained
	var rs_scared = RunStats.new()
	rs_scared.days = 18
	rs_scared.days_failed = 1
	rs_scared.record_ability_use(knife)
	var sh = rs_scared.get_victory_highlights(3)
	assert_eq(str(sh[0]["id"]), "scaredy_cat", "Zero risky 2-noise draws awards Scaredy Cat")
	assert_eq(str(sh[0]["name"]), "Scaredy Cat")
	assert_true(sh[0].get("icon_texture", null) is Texture2D, "Scaredy Cat uses sweating cat icon")

	# Completed Challenge always surfaces first in Run Highlights (even alongside rare badges) and renders gold + sparkles!
	var rs_chal_win = RunStats.new()
	rs_chal_win.days = 14
	rs_chal_win.days_failed = 0
	rs_chal_win.record_won_with_mew(mew)
	rs_chal_win.record_ability_use(knife)
	var cw = rs_chal_win.get_victory_highlights(3)
	assert_eq(str(cw[0]["id"]), "fastest_in_west", "Completed Challenge takes top Run Highlights slot even alongside Mew Miracle")
	assert_eq(str(cw[1]["id"]), "mew_miracle", "Top rare Badge fills second slot alongside Challenge")
	var WinSceneGold = preload("res://win_game.tscn")
	var wg_gold = WinSceneGold.instantiate()
	tree.root.add_child(wg_gold)
	wg_gold.set_stats(rs_chal_win)
	await wait_frames(2)
	var wg_gold_vbox = wg_gold.get_node("StatsCard/RightMargin/RightVBox")
	var gold_card: PanelContainer = wg_gold_vbox.get_node("HighlightsScroll/HighlightsBox/Highlight_fastest_in_west")
	assert_true(bool(gold_card.get_meta("is_challenge")), "Challenge card flagged as challenge")
	assert_true(gold_card.has_node("ChallengeSparkles"), "Challenge card renders gold sparkle overlay in Run Highlights")
	var gold_sb: StyleBoxFlat = gold_card.get_theme_stylebox("panel")
	assert_eq(gold_sb.border_color, Color("#D48F00"), "Challenge card uses gleaming gold border")
	var mew_card: PanelContainer = wg_gold_vbox.get_node("HighlightsScroll/HighlightsBox/Highlight_mew_miracle")
	assert_false(mew_card.has_node("ChallengeSparkles"), "Regular badge card does not attach ChallengeSparkles")
	# Unlimited highlights (max_count = 0) keeps exact top-3 ranking and appends remaining earned challenges/badges without duplicating superseded Speedrunner
	var all_cw = rs_chal_win.get_victory_highlights(0)
	var all_cw_ids: Array[String] = []
	for item in all_cw:
		all_cw_ids.append(str(item["id"]))
	assert_eq(all_cw_ids[0], "fastest_in_west", "Top challenge stays #1 in unlimited highlights")
	assert_eq(all_cw_ids[1], "mew_miracle", "Top rare badge stays #2 in unlimited highlights")
	assert_eq(all_cw_ids[2], "ability_mvp", "Top stat highlight stays #3 in unlimited highlights")
	assert_true(all_cw_ids.has("untouchable"), "Additional earned Challenge appears below top 3")
	assert_false(all_cw_ids.has("speedrunner"), "Fastest Cat in the West suppresses duplicate Speedrunner card in Run Highlights")
	assert_true(rs_chal_win.get_all_earned_badge_ids(true).has("speedrunner"), "Speedrunner is still credited in earned badge catalog IDs")
	var hi_vbox: VBoxContainer = wg_gold_vbox.get_node("HighlightsScroll/HighlightsBox")
	assert_eq(hi_vbox.get_child_count(), all_cw.size(), "WinGame renders all ranked highlights inside HighlightsScroll")
	assert_eq(gold_card.mouse_filter, Control.MOUSE_FILTER_PASS, "Highlight cards pass scroll events to ScrollContainer")
	assert_eq(wg_gold_vbox.get_node("HighlightsHeaderRow/HighlightsSectionLabel").text, "RUN HIGHLIGHTS (%d)" % all_cw.size(), "Header shows count when >3 highlights are scrollable")
	assert_eq(rs_chal_win.to_backend_summary_dict(true).get("highlights", []).size(), all_cw.size(), "Backend summary_data serializes all ranked highlights")
	await free_node(wg_gold)

	# Live House check: admitting a cat at 2/3 Noise with NO noisy cats outside keeps Scaredy Cat eligible
	var HouseSceneScared = preload("res://house.tscn")
	var safe_rs = RunStats.new()
	safe_rs.days = 18
	var h_safe = HouseSceneScared.instantiate()
	var sr1 = load_cat_copy("troublemaker_cat")
	var sr2 = load_cat_copy("troublemaker_cat")
	var chill_safe = load_cat_copy("chill_cat")
	h_safe.cat_resources.assign([sr1, sr2, chill_safe])
	h_safe.cat_tower_size = 5
	h_safe.run_stats = safe_rs
	h_safe.score_animation_delay = 0.01
	tree.root.add_child(h_safe)
	await wait_frames(1)
	for c_in in [sr1, sr2]:
		h_safe.next_cat = c_in
		h_safe.cats_outside.erase(c_in)
		h_safe.open_door()
	assert_eq(h_safe.trouble, 2)
	# Only chill_cat remains outside (0 noisy cats left!) -> admitting it does NOT void Scaredy Cat
	h_safe.next_cat = null
	h_safe.open_door()
	assert_eq(safe_rs.risky_draws_attempted, 0)
	assert_eq(safe_rs.noise_two_risky_admits, 0, "Admitting at 2 Noise with 0 noisy cats outside keeps Scaredy Cat")
	var safe_rare_ids: Array[String] = []
	for b in safe_rs._evaluate_end_badges(true)["rare"]:
		safe_rare_ids.append(str(b["id"]))
	assert_true(safe_rare_ids.has("scaredy_cat"), "Scaredy Cat still earned after drawing at 2 Noise with no noisy cats remaining")
	await free_node(h_safe)

	# 4. Cat-specific novel badges: Over 9000, Quantum Cursed/Blessed, Identity Crisis, Overcaffeinated, Paparazzi, Debt Collector
	var rs_novel = RunStats.new()
	rs_novel.days = 20
	rs_novel.record_day_house(5, 0, -2, false, false, "cash", 14)
	var dbz = load_cat_copy("super_saiyan_cat")
	dbz.popularity = 11
	rs_novel.record_cat_base_pop(dbz)
	var sch = load_cat_copy("shrodinger_cat")
	for i in range(4):
		rs_novel.record_quantum_roll(sch, true)
	var cc = load_cat_copy("copy_cat")
	rs_novel.record_copy_species(cc, "Bongo Cat")
	rs_novel.record_copy_species(cc, "DJ Cat")
	rs_novel.record_copy_species(cc, "Fisher Cat")
	rs_novel.record_barista_refresh(load_cat_copy("coffee_cat"), 3)
	var photo = load_cat_copy("photographer_cat")
	for i in range(5):
		rs_novel.record_ability_use(photo)
	var all_rare: Array[Dictionary] = rs_novel._evaluate_end_badges(true)["rare"]
	var rare_ids: Array[String] = []
	for b in all_rare:
		rare_ids.append(str(b["id"]))
	for expected_id in ["debt_collector", "over_9000", "quantum_cursed", "identity_crisis", "overcaffeinated", "paparazzi"]:
		assert_true(rare_ids.has(expected_id), "Expected rare badge '%s' to trigger" % expected_id)

	# 5. Live House hooks for Shook Too Hard (Maracas bust) and Jenga Master (overflow)
	var HouseScene = preload("res://house.tscn")
	var live_rs = RunStats.new()
	var h = HouseScene.instantiate()
	var m_cat = load_cat_copy("maracas_cat")
	var r1 = load_cat_copy("troublemaker_cat")
	var r2 = load_cat_copy("troublemaker_cat")
	h.cat_resources.assign([r1, r2, m_cat])
	h.cat_tower_size = 5
	h.run_stats = live_rs
	h.score_animation_delay = 0.01
	tree.root.add_child(h)
	await wait_frames(1)
	for c_in in [r1, r2, m_cat]:
		h.next_cat = c_in
		h.cats_outside.erase(c_in)
		h.open_door()
	var m_sp = h.cat_sprites[h.cats_inside.find(m_cat)]
	h._on_click_cat(m_cat, m_sp)
	assert_eq(live_rs.maracas_busts, 1, "Shaking Maracas at 2/3 Noise records maracas_busts")
	await free_node(h)

	# 5b. Live House hook for BAMBOOZLED (first 3 draws of a day are all Roomba Cats)
	var bamb_rs = RunStats.new()
	var h_bamb = HouseScene.instantiate()
	var br1 = load_cat_copy("troublemaker_cat")
	var br2 = load_cat_copy("troublemaker_cat")
	var br3 = load_cat_copy("troublemaker_cat")
	var b_chill = load_cat_copy("chill_cat")
	h_bamb.cat_resources.assign([br1, br2, br3, b_chill])
	h_bamb.cat_tower_size = 5
	h_bamb.run_stats = bamb_rs
	h_bamb.score_animation_delay = 0.01
	tree.root.add_child(h_bamb)
	await wait_frames(1)
	for c_in in [br1, br2, br3]:
		h_bamb.next_cat = c_in
		h_bamb.cats_outside.erase(c_in)
		h_bamb.open_door()
	assert_eq(bamb_rs.triple_roomba_starts, 1, "Opening a day with 3 Roomba Cats records triple_roomba_starts")
	assert_true(bamb_rs.get_all_earned_badge_ids(true).has("bamboozled"), "BAMBOOZLED badge earned on win")
	assert_true(bamb_rs.get_all_earned_badge_ids(false).has("bamboozled"), "BAMBOOZLED badge earned on loss")
	var bamb_item: Dictionary = {}
	for b in bamb_rs._evaluate_end_badges(true)["rare"]:
		if str(b.get("id", "")) == "bamboozled":
			bamb_item = b
			break
	assert_eq(str(bamb_item.get("name", "")), "BAMBOOZLED")
	await free_node(h_bamb)

	# Negative check: Chill Cat first, then 3 Roomba Cats must NOT trigger BAMBOOZLED
	var no_bamb_rs = RunStats.new()
	var h_nobamb = HouseScene.instantiate()
	var nc = load_cat_copy("chill_cat")
	var nr1 = load_cat_copy("troublemaker_cat")
	var nr2 = load_cat_copy("troublemaker_cat")
	var nr3 = load_cat_copy("troublemaker_cat")
	h_nobamb.cat_resources.assign([nc, nr1, nr2, nr3])
	h_nobamb.cat_tower_size = 5
	h_nobamb.run_stats = no_bamb_rs
	h_nobamb.score_animation_delay = 0.01
	tree.root.add_child(h_nobamb)
	await wait_frames(1)
	for c_in in [nc, nr1, nr2, nr3]:
		h_nobamb.next_cat = c_in
		h_nobamb.cats_outside.erase(c_in)
		h_nobamb.open_door()
	assert_eq(no_bamb_rs.triple_roomba_starts, 0, "Chill Cat before 3 Roombas must not trigger BAMBOOZLED")
	assert_false(no_bamb_rs.get_all_earned_badge_ids(true).has("bamboozled"))
	await free_node(h_nobamb)

	# 5b2. Live House hook for "What are the odds?" (3 Roomba Cats as first 3 draws on Day 1)
	var odds_rs = RunStats.new()
	var h_odds = HouseScene.instantiate()
	var or1 = load_cat_copy("troublemaker_cat")
	var or2 = load_cat_copy("troublemaker_cat")
	var or3 = load_cat_copy("troublemaker_cat")
	var o_chill = load_cat_copy("chill_cat")
	h_odds.day = 1
	h_odds.cat_resources.assign([or1, or2, or3, o_chill])
	h_odds.cat_tower_size = 5
	h_odds.run_stats = odds_rs
	h_odds.score_animation_delay = 0.01
	tree.root.add_child(h_odds)
	await wait_frames(1)
	for c_in in [or1, or2, or3]:
		h_odds.next_cat = c_in
		h_odds.cats_outside.erase(c_in)
		h_odds.open_door()
	assert_true(odds_rs.day_one_triple_roomba, "Drawing 3 Roomba Cats in first 3 draws on Day 1 records day_one_triple_roomba")
	assert_eq(odds_rs.triple_roomba_starts, 1, "Day 1 triple Roomba also increments triple_roomba_starts")
	assert_eq(odds_rs.first_cat_busts, 0, "3 manual Roomba draws must NOT trigger That escalated quickly")
	assert_true(odds_rs.get_all_earned_badge_ids(true).has("what_are_the_odds"), "What are the odds? earned on win")
	assert_true(odds_rs.get_all_earned_badge_ids(false).has("what_are_the_odds"), "What are the odds? earned on loss")
	assert_true(odds_rs.get_all_earned_badge_ids(true).has("bamboozled"), "BAMBOOZLED also earned on Day 1 triple Roomba")
	var odds_item: Dictionary = {}
	for b in odds_rs._evaluate_end_badges(true)["rare"]:
		if str(b.get("id", "")) == "what_are_the_odds":
			odds_item = b
			break
	assert_eq(str(odds_item.get("name", "")), "What are the odds?")
	assert_eq(RunStats.get_canonical_cat_name(odds_item.get("cat", null)), "Roomba Cat")
	assert_true(bool(odds_rs.to_backend_summary_dict(true).get("day_one_triple_roomba", false)))
	await free_node(h_odds)

	# Negative check: 3 Roomba Cats opening on Day 2 triggers BAMBOOZLED only, NOT "What are the odds?"
	var d2_rs = RunStats.new()
	var h_d2 = HouseScene.instantiate()
	var d2r1 = load_cat_copy("troublemaker_cat")
	var d2r2 = load_cat_copy("troublemaker_cat")
	var d2r3 = load_cat_copy("troublemaker_cat")
	h_d2.day = 2
	h_d2.cat_resources.assign([d2r1, d2r2, d2r3])
	h_d2.cat_tower_size = 5
	h_d2.run_stats = d2_rs
	h_d2.score_animation_delay = 0.01
	tree.root.add_child(h_d2)
	await wait_frames(1)
	for c_in in [d2r1, d2r2, d2r3]:
		h_d2.next_cat = c_in
		h_d2.cats_outside.erase(c_in)
		h_d2.open_door()
	assert_false(d2_rs.day_one_triple_roomba, "Day 2 triple Roomba must NOT record day_one_triple_roomba")
	assert_false(d2_rs.get_all_earned_badge_ids(true).has("what_are_the_odds"))
	assert_true(d2_rs.get_all_earned_badge_ids(true).has("bamboozled"))
	await free_node(h_d2)

	# Negative check: Day 1 with Chill Cat first then 3 Roomba Cats must NOT trigger "What are the odds?"
	var d1_no_rs = RunStats.new()
	var h_d1_no = HouseScene.instantiate()
	var d1c = load_cat_copy("chill_cat")
	var d1r1 = load_cat_copy("troublemaker_cat")
	var d1r2 = load_cat_copy("troublemaker_cat")
	var d1r3 = load_cat_copy("troublemaker_cat")
	h_d1_no.day = 1
	h_d1_no.cat_resources.assign([d1c, d1r1, d1r2, d1r3])
	h_d1_no.cat_tower_size = 5
	h_d1_no.run_stats = d1_no_rs
	h_d1_no.score_animation_delay = 0.01
	tree.root.add_child(h_d1_no)
	await wait_frames(1)
	for c_in in [d1c, d1r1, d1r2, d1r3]:
		h_d1_no.next_cat = c_in
		h_d1_no.cats_outside.erase(c_in)
		h_d1_no.open_door()
	assert_false(d1_no_rs.day_one_triple_roomba)
	assert_false(d1_no_rs.get_all_earned_badge_ids(true).has("what_are_the_odds"))
	await free_node(h_d1_no)

	# 5b3. Live House hook for "That escalated quickly" (busting a day on the very first cat drawn)
	# Positive 1: King Cat -> King Cat -> 3 Roomba Cats (noise bust from a single manual draw)
	var esc_rs = RunStats.new()
	var h_esc = HouseScene.instantiate()
	var ek1 = load_cat_copy("king_cat")
	var ek2 = load_cat_copy("king_cat")
	var er1 = load_cat_copy("troublemaker_cat")
	var er2 = load_cat_copy("troublemaker_cat")
	var er3 = load_cat_copy("troublemaker_cat")
	h_esc.day = 5
	h_esc.cat_resources.assign([ek1, ek2, er1, er2, er3])
	h_esc.cat_tower_size = 5
	h_esc.run_stats = esc_rs
	h_esc.score_animation_delay = 0.01
	tree.root.add_child(h_esc)
	await wait_frames(1)
	h_esc.next_cat = ek1
	h_esc.cats_outside.erase(ek1)
	h_esc.open_door()
	# Queue King Cat #2 as the first extra pull so remaining outside cats are all 3 Roomba Cats
	h_esc.next_cat = ek2
	h_esc.cats_outside.erase(ek2)
	for _w in range(120):
		await wait_frames(2)
		if h_esc.day_over:
			break
	assert_true(h_esc.day_over, "King -> King -> 3 Roomba Cats chain busts the day")
	assert_true(h_esc.trouble >= GameConstants.MAX_NOISE, "Bust is from 3/3 Noise")
	assert_eq(esc_rs.first_cat_busts, 1, "Losing on the first cat's chain records first_cat_busts")
	assert_eq(esc_rs.first_cat_bust_name, "King Cat")
	assert_true(esc_rs.get_all_earned_badge_ids(true).has("that_escalated_quickly"), "That escalated quickly earned on win")
	assert_true(esc_rs.get_all_earned_badge_ids(false).has("that_escalated_quickly"), "That escalated quickly earned on loss")
	var esc_item: Dictionary = {}
	for b in esc_rs._evaluate_end_badges(true)["rare"]:
		if str(b.get("id", "")) == "that_escalated_quickly":
			esc_item = b
			break
	assert_eq(str(esc_item.get("name", "")), "That escalated quickly")
	assert_eq(RunStats.get_canonical_cat_name(esc_item.get("cat", null)), "King Cat")
	var esc_summary = esc_rs.to_backend_summary_dict(true)
	assert_eq(int(esc_summary.get("first_cat_busts", 0)), 1)
	assert_eq(str(esc_summary.get("first_cat_bust_name", "")), "King Cat")
	await free_node(h_esc)

	# Positive 2: King Cat chain causing Tower Overflow on the first cat also awards "That escalated quickly"
	var esc_of_rs = RunStats.new()
	var h_esc_of = HouseScene.instantiate()
	var ok1 = load_cat_copy("king_cat")
	var ok2 = load_cat_copy("king_cat")
	var ok3 = load_cat_copy("king_cat")
	var oc1 = load_cat_copy("chill_cat")
	var oc2 = load_cat_copy("chill_cat")
	var oc3 = load_cat_copy("chill_cat")
	h_esc_of.day = 6
	h_esc_of.cat_resources.assign([ok1, ok2, ok3, oc1, oc2, oc3])
	h_esc_of.cat_tower_size = 5
	h_esc_of.run_stats = esc_of_rs
	h_esc_of.score_animation_delay = 0.01
	tree.root.add_child(h_esc_of)
	await wait_frames(1)
	h_esc_of.next_cat = ok1
	h_esc_of.cats_outside.erase(ok1)
	h_esc_of.open_door()
	h_esc_of.next_cat = ok2
	h_esc_of.cats_outside.erase(ok2)
	var queued_ok3: bool = false
	for _w in range(160):
		await wait_frames(2)
		if not queued_ok3 and h_esc_of.cats_inside.has(ok2) and h_esc_of.cats_outside.has(ok3) and h_esc_of.next_cat == null:
			h_esc_of.next_cat = ok3
			h_esc_of.cats_outside.erase(ok3)
			queued_ok3 = true
		if h_esc_of.day_over:
			break
	assert_true(h_esc_of.house_full and h_esc_of.day_over, "King -> King -> King chain overflows a 5-slot tower")
	assert_eq(esc_of_rs.first_cat_busts, 1, "First-cat tower overflow records first_cat_busts")
	assert_true(esc_of_rs.get_all_earned_badge_ids(true).has("that_escalated_quickly"))
	assert_true(esc_of_rs.get_all_earned_badge_ids(true).has("jenga_master"))
	await free_node(h_esc_of)

	# Negative 1: King Cat pulls 2 Roombas safely, then 2nd manual draw pulls 3rd Roomba -> must NOT trigger
	var no_esc1_rs = RunStats.new()
	var h_noesc1 = HouseScene.instantiate()
	var nek1 = load_cat_copy("king_cat")
	var ner1 = load_cat_copy("troublemaker_cat")
	var ner2 = load_cat_copy("troublemaker_cat")
	var ner3 = load_cat_copy("troublemaker_cat")
	h_noesc1.day = 5
	h_noesc1.cat_resources.assign([nek1, ner1, ner2, ner3])
	h_noesc1.cat_tower_size = 5
	h_noesc1.run_stats = no_esc1_rs
	h_noesc1.score_animation_delay = 0.01
	tree.root.add_child(h_noesc1)
	await wait_frames(1)
	h_noesc1.next_cat = nek1
	h_noesc1.cats_outside.erase(nek1)
	h_noesc1.open_door()
	for _w in range(80):
		await wait_frames(2)
		if h_noesc1._active_extra_chains == 0 and h_noesc1.cats_inside.size() == 3:
			break
	assert_false(h_noesc1.day_over, "King Cat + 2 Roombas settles safely at 2/3 Noise")
	h_noesc1.open_door() # 2nd manual draw pulls 3rd Roomba and busts
	assert_true(h_noesc1.day_over, "2nd manual draw busts the day")
	assert_eq(no_esc1_rs.first_cat_busts, 0, "Busting on 2nd manual draw must NOT trigger That escalated quickly")
	assert_false(no_esc1_rs.get_all_earned_badge_ids(true).has("that_escalated_quickly"))
	await free_node(h_noesc1)

	# Negative 2: King Cat chain settles at 2/3 Noise with Maracas Cat, then clicking Maracas busts -> must NOT trigger
	var no_esc2_rs = RunStats.new()
	var h_noesc2 = HouseScene.instantiate()
	var mk1 = load_cat_copy("king_cat")
	var mk2 = load_cat_copy("king_cat")
	var mr1 = load_cat_copy("troublemaker_cat")
	var mr2 = load_cat_copy("troublemaker_cat")
	var m_mar = load_cat_copy("maracas_cat")
	h_noesc2.day = 5
	h_noesc2.cat_resources.assign([mk1, mk2, mr1, mr2, m_mar])
	h_noesc2.cat_tower_size = 5
	h_noesc2.run_stats = no_esc2_rs
	h_noesc2.score_animation_delay = 0.01
	tree.root.add_child(h_noesc2)
	await wait_frames(1)
	h_noesc2.next_cat = mk1
	h_noesc2.cats_outside.erase(mk1)
	h_noesc2.open_door()
	h_noesc2.next_cat = mk2
	h_noesc2.cats_outside.erase(mk2)
	for _w in range(120):
		await wait_frames(2)
		if h_noesc2._active_extra_chains == 0 and h_noesc2.cats_inside.size() == 5:
			break
	assert_false(h_noesc2.day_over, "Chain with 2 Roombas + Maracas settles safely at 2/3 Noise")
	var m_mar_sp = h_noesc2.cat_sprites[h_noesc2.cats_inside.find(m_mar)]
	h_noesc2._on_click_cat(m_mar, m_mar_sp)
	assert_true(h_noesc2.day_over, "Shaking Maracas at 2/3 Noise busts the day")
	assert_eq(no_esc2_rs.maracas_busts, 1, "Shook Too Hard still recorded")
	assert_eq(no_esc2_rs.first_cat_busts, 0, "Busting from clicking Maracas after 1st cat must NOT trigger That escalated quickly")
	assert_false(no_esc2_rs.get_all_earned_badge_ids(true).has("that_escalated_quickly"))
	await free_node(h_noesc2)

	# Negative 3: Fisher Cat (1st draw) fetches King Cat -> Bongo + Roomba busts -> must NOT trigger
	var no_esc3_rs = RunStats.new()
	var h_noesc3 = HouseScene.instantiate()
	var fk_fisher = load_cat_copy("fisher_cat")
	var fk_king = load_cat_copy("king_cat")
	var fk_bongo = load_cat_copy("bongo_cat")
	var fk_roomba = load_cat_copy("troublemaker_cat")
	h_noesc3.day = 5
	h_noesc3.cat_resources.assign([fk_fisher, fk_king, fk_bongo, fk_roomba])
	h_noesc3.cat_tower_size = 5
	h_noesc3.run_stats = no_esc3_rs
	h_noesc3.score_animation_delay = 0.01
	tree.root.add_child(h_noesc3)
	await wait_frames(1)
	h_noesc3.next_cat = fk_fisher
	h_noesc3.cats_outside.erase(fk_fisher)
	h_noesc3.open_door()
	var fk_fisher_sp = h_noesc3.cat_sprites[h_noesc3.cats_inside.find(fk_fisher)]
	h_noesc3._on_click_cat(fk_fisher, fk_fisher_sp)
	h_noesc3.next_cat = fk_bongo
	h_noesc3.cats_outside.erase(fk_bongo)
	h_noesc3._on_view_deck_picked_cat(fk_king)
	for _w in range(100):
		await wait_frames(2)
		if h_noesc3.day_over:
			break
	assert_true(h_noesc3.day_over, "Fetched King Cat -> Bongo -> Roomba busts the day")
	assert_eq(no_esc3_rs.first_cat_busts, 0, "Busting via Fetch ability must NOT trigger That escalated quickly")
	assert_false(no_esc3_rs.get_all_earned_badge_ids(true).has("that_escalated_quickly"))
	await free_node(h_noesc3)

	# 5c. Live House hook for Hangriest Cat (Hangry Cat & CopyCat(Hangry) boots > 25; Hero/Knife/Door kicks excluded)
	var hangry_rs = RunStats.new()
	hangry_rs.days = 22
	hangry_rs.days_failed = 1
	var h_han = HouseScene.instantiate()
	var hangry_c = load_cat_copy("hangry_cat")
	var copy_han = load_cat_copy("copy_cat")
	var hero_c = load_cat_copy("hero_cat")
	var door_victim = load_cat_copy("chill_cat")
	var han_victims: Array[Cat] = []
	for i in range(4):
		han_victims.append(load_cat_copy("chill_cat"))
	h_han.cat_resources.assign([hangry_c, copy_han, hero_c, door_victim] + han_victims)
	h_han.cat_tower_size = 10
	h_han.run_stats = hangry_rs
	h_han.score_animation_delay = 0.01
	tree.root.add_child(h_han)
	await wait_frames(1)
	for c_in in [han_victims[0], hangry_c, han_victims[1], copy_han, hero_c, han_victims[2], han_victims[3]]:
		h_han.next_cat = c_in
		h_han.cats_outside.erase(c_in)
		h_han.open_door()
	# Hangry Cat targeted adjacent boot -> rejects non-adjacent, boots chosen adjacent, stays repeatable
	var hangry_sp = h_han.cat_sprites[h_han.cats_inside.find(hangry_c)]
	var non_adj_sp = h_han.cat_sprites[h_han.cats_inside.find(han_victims[3])]
	h_han._on_click_cat(hangry_c, hangry_sp)
	assert_true(h_han.targeting_ability, "Clicking Hangry Cat enters targeting mode")
	assert_false(non_adj_sp.is_valid_target(), "Non-adjacent cat is not a valid Hangry target")
	h_han._on_click_cat(han_victims[3], non_adj_sp)
	assert_eq(hangry_rs.hangry_boots, 0, "Clicking non-adjacent cat must not boot it")
	assert_true(h_han.cats_inside.has(han_victims[3]), "Non-adjacent cat remains in house")
	hangry_sp = h_han.cat_sprites[h_han.cats_inside.find(hangry_c)]
	var adj_target_sp = h_han.cat_sprites[h_han.cats_inside.find(han_victims[0])]
	h_han._on_click_cat(hangry_c, hangry_sp)
	assert_true(adj_target_sp.is_valid_target(), "Adjacent cat below is a valid Hangry target")
	h_han._on_click_cat(han_victims[0], adj_target_sp)
	assert_eq(hangry_rs.hangry_boots, 1, "Hangry Cat targeted adjacent boot increments hangry_boots")
	assert_eq(hangry_rs.total_cats_booted, 1)
	assert_false(h_han.cats_inside.has(han_victims[0]), "Chosen adjacent victim was booted")
	assert_true(hangry_c.has_active_ability(), "Hangry Cat stays repeatable after booting")
	# CopyCat copying Hangry Cat -> also targets adjacent and counts toward hangry_boots
	var copy_han_sp = h_han.cat_sprites[h_han.cats_inside.find(copy_han)]
	hangry_sp = h_han.cat_sprites[h_han.cats_inside.find(hangry_c)]
	h_han._on_click_cat(copy_han, copy_han_sp)
	h_han._on_click_cat(hangry_c, hangry_sp)
	copy_han_sp = h_han.cat_sprites[h_han.cats_inside.find(copy_han)]
	var copy_adj_sp = h_han.cat_sprites[h_han.cats_inside.find(han_victims[1])]
	h_han._on_click_cat(copy_han, copy_han_sp)
	h_han._on_click_cat(han_victims[1], copy_adj_sp)
	assert_eq(hangry_rs.hangry_boots, 2, "CopyCat copying Hangry Cat increments hangry_boots")
	# Hero Cat boot -> increments total_cats_booted but NOT hangry_boots
	var hero_sp = h_han.cat_sprites[h_han.cats_inside.find(hero_c)]
	var hero_target = han_victims[3] if h_han.cats_inside.has(han_victims[3]) else h_han.cats_inside[0]
	var hero_target_sp = h_han.cat_sprites[h_han.cats_inside.find(hero_target)]
	h_han._on_click_cat(hero_c, hero_sp)
	h_han._on_click_cat(hero_target, hero_target_sp)
	assert_eq(hangry_rs.hangry_boots, 2, "Hero Cat boot must NOT increment hangry_boots")
	assert_eq(hangry_rs.total_cats_booted, 3, "Hero Cat boot still increments total_cats_booted")
	# Door kick -> increments total_cats_booted but NOT hangry_boots
	h_han.next_cat = door_victim
	h_han.cats_outside.erase(door_victim)
	h_han._on_door_button_pressed()
	assert_eq(hangry_rs.hangry_boots, 2, "Door-kicking a peeked cat must NOT increment hangry_boots")
	assert_eq(hangry_rs.total_cats_booted, 4)
	# Threshold check: 25 is NOT over 25; 26 IS over 25
	hangry_rs.hangry_boots = 25
	assert_false(hangry_rs.get_all_earned_badge_ids(true).has("hangriest_cat"), "Exactly 25 Hangry boots must NOT trigger Hangriest Cat (requires > 25)")
	hangry_rs.hangry_boots = 26
	assert_true(hangry_rs.get_all_earned_badge_ids(true).has("hangriest_cat"), "26 Hangry boots awards Hangriest Cat on win")
	assert_true(hangry_rs.get_all_earned_badge_ids(false).has("hangriest_cat"), "26 Hangry boots awards Hangriest Cat on loss")
	# Deduplication: Hangriest Cat suppresses redundant Hangry Cat Ability MVP highlight
	hangry_rs.cat_ability_uses["Hangry Cat"] = 26
	var han_hi = hangry_rs.get_victory_highlights(3)
	var han_hi_ids: Array[String] = []
	for item in han_hi:
		han_hi_ids.append(str(item["id"]))
	assert_true(han_hi_ids.has("hangriest_cat"), "Hangriest Cat surfaces in Victory highlights")
	assert_false(han_hi_ids.has("ability_mvp"), "Hangriest Cat suppresses redundant Hangry Cat Ability MVP")
	await free_node(h_han)

	# 5d. Live House hook for Spawn Camper (turn all 10 starter cats into Vampire Spawn)
	var spawn_rs = RunStats.new()
	spawn_rs.days = 22
	var h_vamp = HouseScene.instantiate()
	var vamp_c = load_cat_copy("vampire_cat")
	var copy_vamp = load_cat_copy("copy_cat")
	var copy_roomba = load_cat_copy("copy_cat")
	var kirby_chill = load_cat_copy("kirby_cat")
	var shop_fortune = load_cat_copy("fortune_cat")
	var starters_list: Array[Cat] = []
	for i in range(4):
		starters_list.append(load_cat_copy("chill_cat"))
	for i in range(4):
		starters_list.append(load_cat_copy("troublemaker_cat"))
	for i in range(2):
		starters_list.append(load_cat_copy("fat_cat"))
	h_vamp.cat_resources.assign([vamp_c, copy_vamp, copy_roomba, kirby_chill, shop_fortune] + starters_list)
	h_vamp.cat_tower_size = 20
	h_vamp.run_stats = spawn_rs
	h_vamp.score_animation_delay = 0.01
	tree.root.add_child(h_vamp)
	await wait_frames(1)
	# Admit vampire, copy cats, fortune, and non-noisy starters directly into cats_inside to test biting cleanly
	h_vamp.cats_inside.assign([vamp_c, copy_vamp, copy_roomba, kirby_chill, shop_fortune] + starters_list)
	h_vamp.cats_outside.clear()
	# CopyCat copying Roomba Cat and Kirby copying Chill Cat must NOT count as starter cats when bitten!
	assert_true(copy_roomba.copy_from(starters_list[4]), "CopyCat copies Roomba Cat")
	assert_true(kirby_chill.copy_from(starters_list[0]), "Kirby copies Chill Cat")
	assert_true(bool(h_vamp.vampire_bite_cat(vamp_c, shop_fortune).get("ok", false)))
	assert_true(bool(h_vamp.vampire_bite_cat(vamp_c, copy_roomba).get("ok", false)))
	assert_true(bool(h_vamp.vampire_bite_cat(vamp_c, kirby_chill).get("ok", false)))
	assert_eq(spawn_rs.starter_cats_vampired, 0, "Biting shop cats or CopyCat/Kirby copies must NOT increment starter_cats_vampired")
	# Bite 9 starter cats with Vampire Cat -> still 9/10 (not earned yet)
	for i in range(9):
		assert_true(bool(h_vamp.vampire_bite_cat(vamp_c, starters_list[i]).get("ok", false)))
	assert_eq(spawn_rs.starter_cats_vampired, 9, "9 bitten starter cats recorded")
	assert_false(spawn_rs.get_all_earned_badge_ids(true).has("spawn_camper"), "9/10 starter cats must NOT trigger Spawn Camper")
	# Bite the 10th starter cat with CopyCat copying Vampire Cat -> reaches 10/10!
	assert_true(copy_vamp.copy_from(vamp_c), "CopyCat copies Vampire Cat")
	assert_true(bool(h_vamp.vampire_bite_cat(copy_vamp, starters_list[9]).get("ok", false)))
	assert_eq(spawn_rs.starter_cats_vampired, 10, "All 10 starter cats turned into Vampire Spawn")
	assert_true(spawn_rs.get_all_earned_badge_ids(true).has("spawn_camper"), "Spawn Camper earned on win at 10/10 starter cats")
	assert_true(spawn_rs.get_all_earned_badge_ids(false).has("spawn_camper"), "Spawn Camper earned on loss at 10/10 starter cats")
	await free_node(h_vamp)

	# 5e. Live House hook for Gambler: Know When to Hold 'Em (single cat >= $30 cash)
	var hold_rs = RunStats.new()
	hold_rs.days = 22
	var h_hold = HouseScene.instantiate()
	var g_hold = load_cat_copy("gambler_cat")
	var fat_rich = load_cat_copy("fat_cat")
	fat_rich.cash = 15
	h_hold.cat_resources.assign([g_hold, fat_rich])
	h_hold.cat_tower_size = 5
	h_hold.run_stats = hold_rs
	h_hold.score_animation_delay = 0.01
	tree.root.add_child(h_hold)
	await wait_frames(1)
	for c_in in [g_hold, fat_rich]:
		h_hold.next_cat = c_in
		h_hold.cats_outside.erase(c_in)
		h_hold.open_door()
	# $29 is below threshold
	var fat_29 = load_cat_copy("fat_cat")
	fat_29.cash = 29
	hold_rs.record_cat_base_cash(fat_29)
	assert_false(hold_rs.get_all_earned_badge_ids(true).has("know_when_to_hold_em"), "$29 cash must NOT trigger Know When to Hold 'Em")
	# Live gamble roll 6 -> post-roll target Fat Cat doubles $15 -> $30 and triggers Know When to Hold 'Em
	var g_hold_sp = h_hold.cat_sprites[h_hold.cats_inside.find(g_hold)]
	var fat_rich_sp = h_hold.cat_sprites[h_hold.cats_inside.find(fat_rich)]
	h_hold._play_gamble_roll_animation(g_hold, g_hold_sp, Cat.GAMBLE_DOUBLE_ROLL)
	for _w in range(60):
		await wait_frames(2)
		if h_hold._pending_gamble_roll == Cat.GAMBLE_DOUBLE_ROLL:
			break
	assert_eq(h_hold._pending_gamble_roll, Cat.GAMBLE_DOUBLE_ROLL)
	h_hold._on_click_cat(fat_rich, fat_rich_sp)
	assert_eq(fat_rich.cash, 30, "Gambler d6 roll 6 doubles Fat Cat cash to $30")
	assert_eq(hold_rs.max_single_cat_base_cash, 30, "House gamble resolution records max_single_cat_base_cash = 30")
	assert_eq(hold_rs.max_single_cat_base_cash_name, "Fat Cat")
	assert_true(hold_rs.get_all_earned_badge_ids(true).has("know_when_to_hold_em"), "Know When to Hold 'Em earned on win at $30")
	assert_true(hold_rs.get_all_earned_badge_ids(false).has("know_when_to_hold_em"), "Know When to Hold 'Em earned on loss at $30")
	var hold_item: Dictionary = {}
	for b in hold_rs._evaluate_end_badges(true)["rare"]:
		if str(b.get("id", "")) == "know_when_to_hold_em":
			hold_item = b
			break
	assert_eq(str(hold_item.get("name", "")), "Know When to Hold 'Em")
	assert_eq(str(hold_item.get("subtitle", "")), "Fat Cat reached $30 Cash!")
	assert_eq(RunStats.get_canonical_cat_name(hold_item.get("cat", null)), "Gambler Cat", "Know When to Hold 'Em uses Gambler Cat portrait")
	await free_node(h_hold)

	# 5f. Live House hook for Gambler: Know When to Fold 'Em (Gambler deletes >= 2 cats; TNR excluded)
	var fold_rs = RunStats.new()
	fold_rs.days = 22
	var h_fold = HouseScene.instantiate()
	var g_fold = load_cat_copy("gambler_cat")
	var tnr_c = load_cat_copy("tnr_cat")
	var q1 = load_cat_copy("chill_cat")
	var q2 = load_cat_copy("chill_cat")
	var f1 = load_cat_copy("fat_cat")
	var f2 = load_cat_copy("fat_cat")
	h_fold.cat_resources.assign([g_fold, tnr_c, q1, q2, f1, f2])
	h_fold.cat_tower_size = 8
	h_fold.run_stats = fold_rs
	h_fold.score_animation_delay = 0.01
	tree.root.add_child(h_fold)
	await wait_frames(1)
	for c_in in [g_fold, tnr_c, q1, q2, f1, f2]:
		h_fold.next_cat = c_in
		h_fold.cats_outside.erase(c_in)
		h_fold.open_door()
	# Removing 2 quiet cats with TNR Cat must NOT trigger Know When to Fold 'Em
	assert_true(h_fold.remove_cat_from_deck(tnr_c, q1))
	assert_true(h_fold.remove_cat_from_deck(tnr_c, q2))
	assert_eq(fold_rs.gamble_cats_deleted, 0, "TNR Cat removals must NOT increment gamble_cats_deleted")
	assert_false(fold_rs.get_all_earned_badge_ids(true).has("know_when_to_fold_em"), "TNR removals must NOT award Know When to Fold 'Em")
	# Booting 1 cat via Gambler Cat roll 1 is not enough yet
	assert_true(h_fold.gamble_boot_highest_cat(g_fold) != null)
	assert_eq(fold_rs.gamble_cats_deleted, 1)
	assert_false(fold_rs.get_all_earned_badge_ids(true).has("know_when_to_fold_em"), "1 Gambler roll-1 boot must NOT award Know When to Fold 'Em")
	# Booting a 2nd cat via live Gambler d6 roll 1 awards Know When to Fold 'Em
	var g_fold_sp = h_fold.cat_sprites[h_fold.cats_inside.find(g_fold)]
	h_fold._play_gamble_roll_animation(g_fold, g_fold_sp, Cat.GAMBLE_BOOT_ROLL)
	for _w in range(60):
		await wait_frames(2)
		if fold_rs.gamble_cats_deleted >= 2:
			break
	assert_eq(fold_rs.gamble_cats_deleted, 2, "2nd Gambler roll-1 boot increments gamble_cats_deleted to 2")
	assert_true(fold_rs.get_all_earned_badge_ids(true).has("know_when_to_fold_em"), "Know When to Fold 'Em earned on win")
	assert_true(fold_rs.get_all_earned_badge_ids(false).has("know_when_to_fold_em"), "Know When to Fold 'Em earned on loss")
	# Verify Roll 5 (+2 cash) enters committed post-roll targeting (cannot cancel), boosts cash, and renders poker chips!
	var f_live: Cat = f2 if h_fold.cats_inside.has(f2) else (f1 if h_fold.cats_inside.has(f1) else null)
	if f_live == null:
		f_live = load_cat_copy("fat_cat")
		h_fold.cat_resources.append(f_live)
		h_fold.next_cat = f_live
		h_fold.open_door()
	var cash_before_roll5: int = f_live.cash
	g_fold_sp = h_fold.cat_sprites[h_fold.cats_inside.find(g_fold)]
	h_fold._play_gamble_roll_animation(g_fold, g_fold_sp, Cat.GAMBLE_CASH_2_ROLL)
	for _w2 in range(60):
		await wait_frames(2)
		if h_fold._pending_gamble_roll == Cat.GAMBLE_CASH_2_ROLL:
			break
	assert_eq(h_fold._pending_gamble_roll, Cat.GAMBLE_CASH_2_ROLL, "Roll 5 enters post-roll targeting")
	assert_true(h_fold.targeting_ability, "Post-roll targeting is active")
	h_fold.cancel_targeting()
	assert_true(h_fold.targeting_ability, "Cannot cancel committed post-roll Gambler targeting")
	var f_live_sp = h_fold.cat_sprites[h_fold.cats_inside.find(f_live)]
	h_fold._on_click_cat(f_live, f_live_sp)
	assert_eq(h_fold._pending_gamble_roll, 0, "Pending gamble roll clears after applying buff")
	assert_eq(f_live.cash, cash_before_roll5 + 2, "Chosen cash cat received +$2 permanently")
	assert_eq(f_live.gamble_cash_boost, 2, "gamble_cash_boost updated for poker chip visual")
	assert_true(f_live_sp.get_node_or_null("GamblerChips") != null, "Buffed cat renders GamblerChips node")
	var fold_item: Dictionary = {}
	for b in fold_rs._evaluate_end_badges(false)["rare"]:
		if str(b.get("id", "")) == "know_when_to_fold_em":
			fold_item = b
			break
	assert_eq(str(fold_item.get("name", "")), "Know When to Fold 'Em")
	assert_eq(RunStats.get_canonical_cat_name(fold_item.get("cat", null)), "Gambler Cat", "Know When to Fold 'Em uses Gambler Cat portrait")
	await free_node(h_fold)

	# 6. Game Over screen renders earned consolation badges in StatsView/BadgesBar and hides when empty
	var rs_loss = RunStats.new()
	rs_loss.scenario = 10
	rs_loss.days = 25
	rs_loss.days_failed = 6
	rs_loss.record_final_day_stars(3)
	rs_loss.record_maracas_bust(load_cat_copy("maracas_cat"))
	rs_loss.record_day_house(1, 4, 2, false, false)
	var GoScene = preload("res://game_over.tscn")
	var go = GoScene.instantiate()
	tree.root.add_child(go)
	go.set_stats(rs_loss)
	await wait_frames(2)
	var bbar: Control = go.get_node("StatsGraphCard/StatsView/BadgesBar")
	assert_true(bbar.visible, "GameOver shows BadgesBar when consolation badges earned")
	assert_true(bbar.has_node("Badge_so_close"), "GameOver renders So Close! badge")
	assert_true(bbar.has_node("Badge_shook_too_hard"), "GameOver renders Shook Too Hard badge")
	assert_true(bbar.has_node("Badge_bust_magnet"), "GameOver renders Bust Magnet badge")
	var sc_badge = bbar.get_node("Badge_so_close")
	sc_badge.emit_signal("mouse_entered")
	var go_tip = go.get_node("StatsGraphCard/StatsView/StatsTooltip")
	assert_true(go_tip.visible, "Hovering a GameOver badge shows its hover tooltip")
	assert_contains(go_tip.get_node("RichTextLabel").text, "So Close!")
	sc_badge.emit_signal("mouse_exited")
	assert_false(go_tip.visible, "Mouse exit hides GameOver badge tooltip")

	# Verify Victory badge hover tooltip shows description on hover
	var WinSceneTip = preload("res://win_game.tscn")
	var wg_tip = WinSceneTip.instantiate()
	tree.root.add_child(wg_tip)
	wg_tip.set_stats(rs_dedup)
	await wait_frames(2)
	var nl_card = wg_tip.get_node("StatsCard/RightMargin/RightVBox/HighlightsScroll/HighlightsBox/Highlight_nine_lives")
	nl_card.emit_signal("mouse_entered")
	var win_tip = wg_tip.get_node("BadgeTooltip")
	assert_true(win_tip.visible, "Hovering a Victory badge shows BadgeTooltip")
	assert_contains(win_tip.get_node("RichTextLabel").text, "Made 9 risky draws at 2/3 Noise and survived 9 of them")
	nl_card.emit_signal("mouse_exited")
	assert_false(win_tip.visible, "Mouse exit hides Victory BadgeTooltip")
	await free_node(wg_tip)

	var rs_plain_loss = RunStats.new()
	rs_plain_loss.days = 25
	rs_plain_loss.days_failed = 1
	rs_plain_loss.record_day_house(1, 4, 2, false, false)
	go.set_stats(rs_plain_loss)
	await wait_frames(2)
	assert_false(bbar.visible, "GameOver hides BadgesBar when no badges triggered")

	sm.reset()
	bc.reset()
	await free_node(go)


func test_profile_modal_badges_tab_and_db_sync() -> void:
	var sm = tree.root.get_node("SaveManager")
	var bc = tree.root.get_node("BackendClient")
	sm.reset()
	bc.reset()

	# 1. Verify winning via Main records earned badges into SaveManager and sends them to backend finish_run
	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(1)
	var avail: Array[Cat] = [load_cat_copy("bongo_cat"), load_cat_copy("party_cat")]
	main._on_start_game_start_game(avail)
	await wait_frames(1)
	main.day = 20
	main.win_game()
	await wait_frames(2)

	assert_true(sm.get_badge_count("untouchable") >= 1, "Zero-bust win records Untouchable badge in SaveManager")
	assert_true(sm.get_badge_count("speedrunner") >= 1, "Day-20 win records Speedrunner badge in SaveManager")
	assert_true(sm.get_badge_count("scaredy_cat") >= 1, "Zero-risk win records Scaredy Cat badge in SaveManager")
	var rs_slow = RunStats.new()
	rs_slow.days = 21
	assert_false(rs_slow.get_all_earned_badge_ids(true).has("speedrunner"), "Day-21 win does not qualify for Speedrunner")
	assert_eq(bc.finished_runs.size(), 1)
	var sent_badges: Array = bc.finished_runs[0]["summary"].get("badges_earned", [])
	assert_true(sent_badges.has("untouchable"), "finish_run summary includes earned badges for DB persistence")
	await free_node(main)

	# 2. Verify DB-first stats sync updates SaveManager.earned_badges and renders in ProfileModal Badges tab
	sm.reset()
	bc.reset()
	bc.remote_stats_response = {
		"display_name": "BadgeCollector",
		"cat_name": "Churchie",
		"scenarios": {"0": {"wins": 3, "losses": 1, "current_streak": 2, "best_streak": 2, "fastest_clear": 15}},
		"won_cats": {"Chill Cat": 3, "Fortune Cat": 2},
		"earned_badges": {
			"bustin_feel_good": 3,
			"scaredy_cat": 2,
			"nine_lives": 1,
			"mew_miracle": 1,
		},
	}

	var gs = GameSelectScene.instantiate()
	tree.root.add_child(gs)
	await wait_frames(3)
	assert_eq(sm.get_badge_count("bustin_feel_good"), 3, "DB sync populates earned_badges counts")
	assert_eq(sm.get_badge_count("scaredy_cat"), 2)
	assert_eq(sm.get_discovered_badge_count(), 4)

	gs.open_profile()
	await wait_frames(1)
	var pm = gs.profile_modal

	# Starts on Cat-alogue tab with filter buttons visible
	assert_true(pm.get_node("ProfilePanel/CollectionFrame/CatalogueScroll").visible, "Profile opens on Cat-alogue tab")
	assert_false(pm.get_node("ProfilePanel/CollectionFrame/BadgesScroll").visible)
	assert_true(pm.get_node("ProfilePanel/FilterAllButton").visible)
	assert_contains(pm.get_node("ProfilePanel/TabBadgesButton").text, "Badges (4)")

	# Switch to Badges tab -> hides Cat-alogue filters, shows only discovered badges sorted by count desc
	pm.get_node("ProfilePanel/TabBadgesButton").emit_signal("pressed")
	await wait_frames(1)
	assert_false(pm.get_node("ProfilePanel/CollectionFrame/CatalogueScroll").visible)
	assert_true(pm.get_node("ProfilePanel/CollectionFrame/BadgesScroll").visible)
	assert_false(pm.get_node("ProfilePanel/FilterAllButton").visible, "Cat-alogue filters hide on Badges tab")
	assert_contains(pm.get_node("ProfilePanel/CatalogueHeader").text, "4 / 39 Unlocked")
	assert_contains(pm.get_node("ProfilePanel/CatalogueHeader").text, "7 Total")

	var bgrid: GridContainer = pm.get_node("ProfilePanel/CollectionFrame/BadgesScroll").find_child("BadgesGrid", true, false)
	assert_eq(bgrid.get_child_count(), 39, "Badges grid renders all 39 catalog badges/challenges (achieved on top, ghostly unachieved below)")
	assert_eq(bgrid.get_child(0).name, "BadgeCard_bustin_feel_good", "Highest-count achieved badge sorts first")
	assert_true(bool(bgrid.get_child(0).get_meta("achieved")), "Top badge is marked achieved")
	assert_eq(bgrid.get_child(0).find_child("CountLabel", true, false).text, "×3")
	assert_eq(bgrid.get_child(1).name, "BadgeCard_scaredy_cat")
	assert_true(bool(bgrid.get_child(1).get_meta("achieved")))
	assert_eq(bgrid.get_child(1).find_child("CountLabel", true, false).text, "×2")
	assert_true(bool(bgrid.get_child(3).get_meta("achieved")), "4th badge is still achieved")
	assert_false(bool(bgrid.get_child(4).get_meta("achieved")), "5th badge is the first ghostly unachieved badge below achieved ones")
	assert_not_null(bgrid.get_child(4).find_child("LockIcon", true, false), "Locked badge displays padlock icon instead of noisy ×0")
	assert_eq(bgrid.get_node("BadgeCard_what_are_the_odds").find_child("TierLabel", true, false).text, "★ BADGE")
	assert_eq(bgrid.get_node("BadgeCard_that_escalated_quickly").find_child("TierLabel", true, false).text, "★ BADGE")
	assert_eq(bgrid.get_node("BadgeCard_hangriest_cat").find_child("TierLabel", true, false).text, "★ BADGE")
	assert_eq(bgrid.get_node("BadgeCard_spawn_camper").find_child("TierLabel", true, false).text, "★ BADGE")
	assert_eq(bgrid.get_node("BadgeCard_know_when_to_hold_em").find_child("TierLabel", true, false).text, "★ BADGE")
	assert_eq(bgrid.get_node("BadgeCard_know_when_to_fold_em").find_child("TierLabel", true, false).text, "★ BADGE")
	assert_eq(bgrid.get_node("BadgeCard_speedrunner").find_child("TierLabel", true, false).text, "★ BADGE")
	assert_eq(bgrid.get_node("BadgeCard_bouncer").find_child("TierLabel", true, false).text, "★ BADGE")
	assert_eq(bgrid.get_node("BadgeCard_cat_hoarder").find_child("TierLabel", true, false).text, "★ BADGE")
	assert_eq(bgrid.get_node("BadgeCard_skyscraper").find_child("TierLabel", true, false).text, "★ BADGE")
	assert_eq(bgrid.get_node("BadgeCard_fastest_in_west").find_child("TierLabel", true, false).text, "★ CHALLENGE")
	assert_eq(bgrid.get_node("BadgeCard_ultimate_meowist").find_child("TierLabel", true, false).text, "★ CHALLENGE")
	assert_eq(bgrid.get_node("BadgeCard_random_win_1").find_child("TierLabel", true, false).text, "★ CHALLENGE")
	assert_eq(bgrid.get_node("BadgeCard_random_streak_5").find_child("TierLabel", true, false).text, "★ CHALLENGE")
	assert_eq(bgrid.get_node("BadgeCard_random_streak_10").find_child("TierLabel", true, false).text, "★ CHALLENGE")

	# Switch back to Cat-alogue tab
	pm.get_node("ProfilePanel/TabCatalogueButton").emit_signal("pressed")
	await wait_frames(1)
	assert_true(pm.get_node("ProfilePanel/CollectionFrame/CatalogueScroll").visible)
	assert_true(pm.get_node("ProfilePanel/FilterAllButton").visible)
	assert_contains(pm.get_node("ProfilePanel/CatalogueHeader").text, "Won with 2 /")

	# When 0 badges discovered, all 39 badges render in ghostly state
	sm.reset()
	pm.set_active_tab(pm.ProfileTab.BADGES)
	await wait_frames(1)
	assert_eq(bgrid.get_child_count(), 39, "All 39 badges still render ghostly when 0 seen")
	assert_false(bool(bgrid.get_child(0).get_meta("achieved")))
	assert_not_null(bgrid.get_child(0).find_child("LockIcon", true, false), "Locked badge displays padlock icon when 0 seen")
	assert_false(pm.get_node("ProfilePanel/CollectionFrame/EmptyBadgesLabel").visible)

	# 3. Random Scenario streak Challenges (1, 5, 10 consecutive wins) and anti-cheese manual/restart resets
	var rs_r1 = RunStats.new()
	rs_r1.days = 22
	rs_r1.days_failed = 1
	rs_r1.cat_tower_size = 15
	rs_r1.is_random_scenario = true
	rs_r1.random_win_streak = 1
	var r1_ids = rs_r1.get_all_earned_badge_ids(true)
	assert_true(r1_ids.has("random_win_1"), "Beating a Random Scenario unlocks Wild Card challenge")
	assert_false(r1_ids.has("random_streak_5"))
	assert_eq(str(rs_r1.get_victory_highlights(3)[0]["id"]), "random_win_1", "Wild Card surfaces in Run Highlights as a Challenge")

	rs_r1.random_win_streak = 5
	var r5_ids = rs_r1.get_all_earned_badge_ids(true)
	assert_true(r5_ids.has("random_win_1") and r5_ids.has("random_streak_5"), "5-win random streak unlocks Chaos Tamer")
	assert_false(r5_ids.has("random_streak_10"))
	assert_eq(str(rs_r1.get_victory_highlights(3)[0]["id"]), "random_streak_5", "Chaos Tamer takes top Challenge slot at 5 streak")

	rs_r1.random_win_streak = 10
	var r10_ids = rs_r1.get_all_earned_badge_ids(true)
	assert_true(r10_ids.has("random_streak_10"), "10-win random streak unlocks Master of Chaos")
	assert_eq(str(rs_r1.get_victory_highlights(3)[0]["id"]), "random_streak_10", "Master of Chaos takes top Challenge slot at 10 streak")

	# Verify Play Random marks selected_is_random=true while pasting a code or manual toggle clears it
	gs._on_scenario_list_item_selected(10)
	gs.custom_picker.fill_random()
	assert_true(gs.selected_is_random, "Pure Fill Random marks Custom Scenario as Random Scenario")
	gs.get_cats_from_code("6CFU-GB4HT")
	assert_false(gs.selected_is_random, "Loading a share code clears selected_is_random")

	# Verify DB sync restores random_stats streaks
	sm.apply_remote_stats({
		"random_stats": {"wins": 6, "losses": 1, "current_streak": 5, "best_streak": 5, "fastest_clear": 16}
	})
	assert_eq(sm.get_random_current_streak(), 5)
	assert_eq(sm.get_random_best_streak(), 5)

	sm.reset()
	bc.reset()
	await free_node(gs)


func test_versioning_system_and_top_right_overlay() -> void:
	var vo = tree.root.get_node_or_null("VersionOverlay")
	assert_not_null(vo, "VersionOverlay autoload should be present on root")
	var proj_ver: String = str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	var ver_parts: PackedStringArray = proj_ver.split(".")
	assert_eq(ver_parts.size(), 4, "Project version must use 4-part X.Y.Z.W format: " + proj_ver)
	for p in ver_parts:
		assert_true(p.is_valid_int(), "Each version segment must be an integer: " + proj_ver)
	assert_eq(vo.get_version(), proj_ver)
	assert_eq(vo.get_display_version(), "v" + proj_ver)

	# Keep VERSION file and project.godot strictly in sync
	assert_true(FileAccess.file_exists("res://VERSION"), "VERSION file should exist at project root")
	var vf = FileAccess.open("res://VERSION", FileAccess.READ)
	var file_ver: String = vf.get_as_text().strip_edges()
	vf.close()
	assert_eq(file_ver, proj_ver, "VERSION file must match application/config/version in project.godot")

	var pill: PanelContainer = vo.version_pill
	assert_not_null(pill, "VersionOverlay creates translucent bottom-right VersionPill")
	assert_eq(pill.mouse_filter, Control.MOUSE_FILTER_IGNORE, "Version pill must never block clicks")
	assert_eq(pill.anchor_left, 1.0, "Version pill anchors bottom-right")
	assert_eq(pill.anchor_right, 1.0)
	assert_eq(pill.anchor_top, 1.0)
	assert_eq(pill.anchor_bottom, 1.0)
	var lbl: Label = vo.version_label
	assert_not_null(lbl, "VersionOverlay creates VersionLabel")
	assert_eq(lbl.text, "v" + proj_ver)
	assert_eq(lbl.mouse_filter, Control.MOUSE_FILTER_IGNORE, "Version label must never block clicks")
	assert_eq(lbl.horizontal_alignment, HORIZONTAL_ALIGNMENT_CENTER)
	var col: Color = lbl.get_theme_color("font_color")
	assert_true(col.r >= 0.95 and col.g >= 0.95 and col.b >= 0.95, "Version text uses high-contrast light cream-white color on dark cocoa pill")
	var UIStyleRef = preload("res://ui_style.gd")
	var dummy_modal := Control.new()
	tree.root.add_child(dummy_modal)
	UIStyleRef.set_modal_active(dummy_modal, true)
	assert_false(pill.visible, "VersionOverlay yields cleanly beneath active modals")
	UIStyleRef.set_modal_active(dummy_modal, false)
	assert_true(pill.visible, "VersionOverlay restores once modal closes")
	await free_node(dummy_modal)


func test_victory_first_mastery_gold_star_and_winstreak() -> void:
	var prev_root_size: Vector2i = tree.root.size
	tree.root.size = Vector2i(1920, 1080)
	var sm = tree.root.get_node("SaveManager")
	var bc = tree.root.get_node("BackendClient")
	sm.reset()
	bc.reset()
	sm.save_username("MasterTester")

	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(1)
	if main.has_node("StartGame"):
		main.get_node("StartGame").queue_free()
		await wait_frames(1)
	main.start_time = Time.get_unix_time_from_system() - 180.0

	var wg = main.get_node("WinGame")
	var wg_vbox: Control = wg.get_node("StatsCard/RightMargin/RightVBox")
	var banner: PanelContainer = wg_vbox.get_node("MasteryBanner")
	var summary_grid: GridContainer = wg_vbox.get_node("SummaryPanel/SummaryGrid")

	# 1. Slow first win on Scenario 1 (22 days > 20): no mastery banner, Win Streak 1 / Best 1
	main._current_scenario = 1
	main._current_is_random = false
	main.run_stats = RunStats.new()
	main.run_stats.scenario = 1
	main.day = 22
	main.win_game()
	await wait_frames(2)

	assert_false(main.run_stats.first_mastered, "22-day win should not trigger first_mastered")
	assert_false(main.run_stats.first_gold_starred, "22-day win should not trigger first_gold_starred")
	assert_false(banner.visible, "MasteryBanner stays hidden on non-mastery win")
	assert_eq(summary_grid.get_node("WinStreakCell/NameLabel").text, "Win Streak:")
	assert_eq(summary_grid.get_node("WinStreakCell/ValueLabel").text, "1")
	assert_eq(summary_grid.get_node("BestStreakCell/ValueLabel").text, "1")

	# 2. First <=20-day win on Scenario 1 (19 days): triggers SCENARIO MASTERED!, Win Streak 2 / Best 2
	main.run_stats = RunStats.new()
	main.run_stats.scenario = 1
	main.day = 19
	main.win_game()
	await wait_frames(2)

	assert_true(main.run_stats.first_mastered, "First <=20d win triggers first_mastered")
	assert_false(main.run_stats.first_gold_starred, "Single <=20d win does not trigger gold star yet")
	assert_true(banner.visible, "MasteryBanner appears on first mastery")
	assert_eq(str(banner.get_meta("mastery_kind", "")), "mastered")
	assert_eq(banner.get_node("BannerRow").get_child(1).get_node("BannerTitle").text, "SCENARIO MASTERED!")
	assert_eq(summary_grid.get_node("WinStreakCell/ValueLabel").text, "2")
	assert_eq(summary_grid.get_node("BestStreakCell/ValueLabel").text, "2")

	# 3. Second consecutive <=20-day win on Scenario 1 (18 days): triggers GOLD STAR UNLOCKED! with sparkles, Win Streak 3 / Best 3
	main.run_stats = RunStats.new()
	main.run_stats.scenario = 1
	main.day = 18
	main.win_game()
	await wait_frames(2)

	assert_false(main.run_stats.first_mastered, "Already mastered scenario should not re-trigger first_mastered")
	assert_true(main.run_stats.first_gold_starred, "Second consecutive <=20d win triggers first_gold_starred")
	assert_true(banner.visible, "MasteryBanner appears on first gold star")
	assert_eq(str(banner.get_meta("mastery_kind", "")), "gold_star")
	assert_eq(banner.get_node("BannerRow").get_child(1).get_node("BannerTitle").text, "GOLD STAR UNLOCKED!")
	assert_not_null(banner.get_node_or_null("ChallengeSparkles"), "Gold Star banner includes animated sparkle overlay")
	assert_eq(summary_grid.get_node("WinStreakCell/ValueLabel").text, "3")
	assert_eq(summary_grid.get_node("BestStreakCell/ValueLabel").text, "3")

	# 4. Third consecutive <=20-day win on Scenario 1 (17 days): already gold starred -> no banner, Win Streak 4 / Best 4
	main.run_stats = RunStats.new()
	main.run_stats.scenario = 1
	main.day = 17
	main.win_game()
	await wait_frames(2)

	assert_false(main.run_stats.first_mastered, "Subsequent fast win does not re-trigger first_mastered")
	assert_false(main.run_stats.first_gold_starred, "Subsequent fast win does not re-trigger first_gold_starred")
	assert_false(banner.visible, "MasteryBanner stays hidden once scenario is already gold starred")
	assert_eq(summary_grid.get_node("WinStreakCell/ValueLabel").text, "4")
	assert_eq(summary_grid.get_node("BestStreakCell/ValueLabel").text, "4")

	# 5. Losing resets current streak to 0, then winning again shows Win Streak 1 / Best Streak 4 (and no re-trigger of banner)
	sm.update_after_game(1, false, 0)
	main.run_stats = RunStats.new()
	main.run_stats.scenario = 1
	main.day = 16
	main.win_game()
	await wait_frames(2)
	assert_false(banner.visible, "Already gold starred scenario never re-triggers banner after a loss")
	assert_eq(summary_grid.get_node("WinStreakCell/ValueLabel").text, "1")
	assert_eq(summary_grid.get_node("BestStreakCell/ValueLabel").text, "4")

	# 6. Separate scenario (Scenario 3) tracks its own independent streak and first mastery!
	main._current_scenario = 3
	main.run_stats = RunStats.new()
	main.run_stats.scenario = 3
	main.day = 20
	main.win_game()
	await wait_frames(2)
	assert_true(main.run_stats.first_mastered, "Scenario 3 triggers its own first mastery independently")
	assert_true(banner.visible)
	assert_eq(summary_grid.get_node("WinStreakCell/ValueLabel").text, "1")
	assert_eq(summary_grid.get_node("BestStreakCell/ValueLabel").text, "1")

	# 7. Random scenario win displays Random Streak cleanly
	main._current_scenario = GameConstants.CUSTOM_SCENARIO_ID
	main._current_is_random = true
	main._current_scenario_code = "6CFU-GB4HT"
	sm.update_random_after_game(true, 22)
	main.run_stats = RunStats.new()
	main.run_stats.scenario = GameConstants.CUSTOM_SCENARIO_ID
	main.run_stats.scenario_code = "6CFU-GB4HT"
	main.day = 18
	main.win_game()
	await wait_frames(2)
	assert_eq(summary_grid.get_node("WinStreakCell/NameLabel").text, "Random Streak:")
	assert_eq(summary_grid.get_node("WinStreakCell/ValueLabel").text, "2")
	assert_eq(summary_grid.get_node("BestStreakCell/ValueLabel").text, "2")

	# Verify banner + summary + MVPs + scrollable highlights + CustomCodeBar do not vertically overlap
	var sum_panel: Control = wg_vbox.get_node("SummaryPanel")
	var mvp_lbl: Control = wg_vbox.get_node("MvpSectionLabel")
	var mvp_box: Control = wg_vbox.get_node("MvpBox")
	var hi_hdr: Control = wg_vbox.get_node("HighlightsHeaderRow")
	var hi_scroll: Control = wg_vbox.get_node("HighlightsScroll")
	var code_bar: Control = wg_vbox.get_node("CustomCodeBar")
	assert_true(banner.get_global_rect().end.y <= sum_panel.get_global_rect().position.y + 0.5, "MasteryBanner clears SummaryPanel")
	assert_true(sum_panel.get_global_rect().end.y <= mvp_lbl.get_global_rect().position.y + 0.5, "SummaryPanel clears MVPs header")
	assert_true(mvp_box.get_global_rect().end.y <= hi_hdr.get_global_rect().position.y + 0.5, "MvpBox clears Highlights header")
	assert_true(hi_scroll.get_global_rect().end.y <= code_bar.get_global_rect().position.y + 0.5, "HighlightsScroll clears CustomCodeBar")

	sm.reset()
	bc.reset()
	await free_node(main)
	tree.root.size = prev_root_size


func test_victory_share_button_and_summary_serialization() -> void:
	var prev_root_size: Vector2i = tree.root.size
	tree.root.size = Vector2i(1920, 1080)
	var sm = tree.root.get_node("SaveManager")
	var bc = tree.root.get_node("BackendClient")
	sm.reset()
	bc.reset()
	sm.save_username("ShareCat")

	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(1)
	if main.has_node("StartGame"):
		main.get_node("StartGame").queue_free()
		await wait_frames(1)
	main.start_time = Time.get_unix_time_from_system() - 245.0
	main._current_scenario = 2 # 3. Cat-Aclysm
	main._current_is_random = false
	main.day = 18
	main.tree_size = 16

	var rs = RunStats.new()
	rs.scenario = 2
	var dj = load_cat_copy("dj_cat")
	var roomba = load_cat_copy("troublemaker_cat")
	var party = load_cat_copy("party_cat")
	rs.cats.assign([dj, roomba, party])
	rs.record_cat_score(roomba, 64, 0)
	rs.record_cat_score(dj, 0, 82)
	rs.record_day_house(1, 8, 4, false, false)
	rs.record_day_shop(1, [dj], 2)
	rs.record_day_house(2, 0, 0, true, false, "", 0, "bamboozled")
	main.run_stats = rs
	main.cats.assign([dj, roomba, party])

	main.win_game()
	await wait_frames(2)

	# 1. Verify finish_run payload includes structured summary_data for the public web run page
	assert_eq(bc.finished_runs.size(), 1, "win_game should call finish_run once")
	var fin_summary: Dictionary = bc.finished_runs[0]["summary"]
	assert_true(fin_summary.has("summary_data"), "finish_run summary should include summary_data")
	var sd: Dictionary = fin_summary["summary_data"]
	assert_eq(sd.get("pop_mvp", {}).get("name", ""), "Roomba Cat")
	assert_eq(int(sd.get("pop_mvp", {}).get("value", 0)), 64)
	assert_eq(sd.get("cash_mvp", {}).get("name", ""), "DJ Cat")
	assert_eq(int(sd.get("cash_mvp", {}).get("value", 0)), 82)
	assert_true(bool(sd.get("first_mastered", false)), "First <=20d win marks first_mastered in summary_data")
	assert_eq(int(sd.get("streak_current", 0)), 1)
	assert_true(sd.get("highlights", []).size() > 0, "summary_data should capture run highlights")

	# Verify RunStats.to_backend_days_array serializes bought cat names and bamboozled bust_reason
	var days_arr: Array[Dictionary] = rs.to_backend_days_array()
	assert_eq(days_arr.size(), 3, "Day 1, Day 2, and winning Day 18 should be serialized")
	assert_eq(days_arr[0]["cats_bought"], ["DJ Cat"])
	assert_eq(int(days_arr[0]["tower_upgrades"]), 2)
	assert_eq(str(days_arr[1]["bust_reason"]), "bamboozled")

	# 2. Verify ShareButton, NewGameButton, ReplayButton live in FooterButtons below StatsCard (no overlap, clears VersionPill)
	var wg = main.get_node("WinGame")
	var footer: HBoxContainer = wg.get_node("FooterButtons")
	var share_btn: Button = wg.get_node("FooterButtons/ShareButton")
	var play_btn: Button = wg.get_node("FooterButtons/NewGameButton")
	var replay_btn: Button = wg.get_node("FooterButtons/ReplayButton")
	var stats_card: Control = wg.get_node("StatsCard")
	assert_not_null(share_btn, "WinGame should mount ShareButton inside FooterButtons")
	assert_true(share_btn.visible)
	assert_eq(share_btn.text, "Share Run")
	assert_true(share_btn.get_global_rect().end.x < play_btn.get_global_rect().position.x, "ShareButton and NewGameButton should sit side-by-side without overlapping")
	assert_true(play_btn.get_global_rect().end.x < replay_btn.get_global_rect().position.x, "NewGameButton and ReplayButton should sit side-by-side without overlapping")
	assert_true(footer.position.y >= stats_card.offset_bottom, "FooterButtons should sit cleanly beneath StatsCard")
	assert_eq(footer.position.x, stats_card.offset_left, "FooterButtons left edge aligns with StatsCard")
	assert_eq(footer.position.x + footer.size.x, stats_card.offset_right, "FooterButtons right edge aligns with StatsCard")
	assert_true(footer.position.y + footer.size.y <= 1040.0, "WinGame FooterButtons stays clear of bottom-right VersionPill")

	# 3. Fast-path share click copies URL immediately & updates feedback text
	bc.ready_share_url = "https://catgame.al/runs/k9m2p7qr"
	share_btn.emit_signal("pressed")
	await wait_frames(1)
	assert_eq(bc.shared_urls.size(), 1, "Clicking ShareButton invokes share_or_copy_run_url")
	assert_eq(bc.shared_urls[0]["url"], "https://catgame.al/runs/k9m2p7qr")
	assert_eq(share_btn.text, "Copied!")
	assert_contains(share_btn.tooltip_text, "https://catgame.al/runs/k9m2p7qr")

	# 4. Async fallback path when share URL isn't immediately ready yet
	bc.ready_share_url = ""
	bc.share_mode_override = "shared"
	bc.share_response = {"ok": true, "url": "https://catgame.al/runs/ab34cd56", "share_id": "ab34cd56", "error": ""}
	share_btn.emit_signal("pressed")
	await wait_frames(2)
	assert_eq(bc.shared_urls.size(), 2)
	assert_eq(bc.shared_urls[1]["url"], "https://catgame.al/runs/ab34cd56")
	assert_eq(share_btn.text, "Shared!")

	sm.reset()
	bc.reset()
	await free_node(main)
	tree.root.size = prev_root_size


func test_back_to_scenarios_counts_as_loss_from_day_2_onward() -> void:
	var sm = tree.root.get_node("SaveManager")
	var bc = tree.root.get_node("BackendClient")
	sm.reset()
	bc.reset()

	# Seed a 2-win fast streak on Scenario 0 so we verify both loss count and streak preservation/reset
	sm.update_after_game(0, true, 18)
	sm.update_after_game(0, true, 17)
	assert_eq(sm.get_stats_for_scenario(0)["wins"], 2)
	assert_eq(sm.get_stats_for_scenario(0)["losses"], 0)
	assert_eq(sm.get_stats_for_scenario(0)["current_streak"], 2)
	assert_eq(sm.get_stats_for_scenario(0)["fast_streak"], 2)

	# 1. Day 1 House -> Back to Scenarios does NOT count as a loss (streak preserved, backend status "abandoned")
	var main1 = MainScene.instantiate()
	tree.root.add_child(main1)
	await wait_frames(2)
	main1.get_node("StartGame").selected_scenario = 0
	var avail1: Array[Cat] = [load_cat_copy("bongo_cat"), load_cat_copy("fortune_cat")]
	main1._on_start_game_start_game(avail1)
	await wait_frames(2)
	assert_eq(main1.day, 1)
	assert_eq(main1.current_scene.name, "House")
	main1.current_scene.get_node("SettingsButton").emit_signal("pressed")
	var h1_exit_btn: Button = main1.current_scene.get_node("Settings/BackToScenariosButton")
	assert_contains(h1_exit_btn.tooltip_text, "no loss on Day 1", "Day 1 House tooltip indicates no loss")
	h1_exit_btn.emit_signal("pressed")
	assert_eq(h1_exit_btn.text, "! Confirm Exit?", "Day 1 House first click arms standard exit confirm")
	h1_exit_btn.emit_signal("pressed")
	await wait_frames(2)
	assert_eq(sm.get_stats_for_scenario(0)["losses"], 0, "Day 1 House exit must NOT record a loss")
	assert_eq(sm.get_stats_for_scenario(0)["current_streak"], 2, "Day 1 House exit preserves win streak")
	assert_eq(sm.get_stats_for_scenario(0)["fast_streak"], 2, "Day 1 House exit preserves fast streak")
	assert_eq(bc.finished_runs.size(), 1)
	assert_eq(bc.finished_runs[0]["status"], "abandoned", "Day 1 House exit finishes backend run as abandoned")
	await free_node(main1)

	# 2. Day 1 Shop -> Back to Scenarios still does NOT count as a loss
	var main2 = MainScene.instantiate()
	tree.root.add_child(main2)
	await wait_frames(2)
	main2.get_node("StartGame").selected_scenario = 0
	var avail2: Array[Cat] = [load_cat_copy("bongo_cat"), load_cat_copy("fortune_cat")]
	main2._on_start_game_start_game(avail2)
	await wait_frames(2)
	main2._on_house_switch_scene(false)
	await wait_frames(2)
	assert_eq(main2.day, 1)
	assert_eq(main2.current_scene.name, "Shop")
	main2.current_scene.get_node("SettingsButton").emit_signal("pressed")
	var s1_exit_btn: Button = main2.current_scene.get_node("Settings/BackToScenariosButton")
	assert_contains(s1_exit_btn.tooltip_text, "no loss on Day 1", "Day 1 Shop tooltip indicates no loss")
	s1_exit_btn.emit_signal("pressed")
	assert_eq(s1_exit_btn.text, "Confirm Exit?", "Day 1 Shop first click arms standard exit confirm")
	s1_exit_btn.emit_signal("pressed")
	await wait_frames(2)
	assert_eq(sm.get_stats_for_scenario(0)["losses"], 0, "Day 1 Shop exit must NOT record a loss")
	assert_eq(sm.get_stats_for_scenario(0)["current_streak"], 2, "Day 1 Shop exit preserves win streak")
	assert_eq(bc.finished_runs.size(), 2)
	assert_eq(bc.finished_runs[1]["status"], "abandoned", "Day 1 Shop exit finishes backend run as abandoned")
	await free_node(main2)

	# 3. Day 2 House -> Back to Scenarios COUNTS AS A LOSS locally and on backend
	var main3 = MainScene.instantiate()
	tree.root.add_child(main3)
	await wait_frames(2)
	main3.get_node("StartGame").selected_scenario = 0
	var avail3: Array[Cat] = [load_cat_copy("bongo_cat"), load_cat_copy("fortune_cat")]
	main3._on_start_game_start_game(avail3)
	await wait_frames(2)
	main3._on_house_switch_scene(false)
	await wait_frames(2)
	main3._on_shop_switch_scene()
	await wait_frames(2)
	assert_eq(main3.day, 2)
	assert_eq(main3.current_scene.name, "House")
	main3.current_scene.get_node("SettingsButton").emit_signal("pressed")
	var h2_exit_btn: Button = main3.current_scene.get_node("Settings/BackToScenariosButton")
	assert_contains(h2_exit_btn.tooltip_text, "counts as a loss", "Day 2 House tooltip warns exit counts as a loss")
	h2_exit_btn.emit_signal("pressed")
	assert_eq(h2_exit_btn.text, "! Confirm (Loss)?", "Day 2 House first click warns exit counts as a loss")
	h2_exit_btn.emit_signal("pressed")
	await wait_frames(2)
	assert_eq(sm.get_stats_for_scenario(0)["losses"], 1, "Day 2 House exit must record a loss")
	assert_eq(sm.get_stats_for_scenario(0)["current_streak"], 0, "Day 2 House exit resets win streak")
	assert_eq(sm.get_stats_for_scenario(0)["fast_streak"], 0, "Day 2 House exit resets fast streak")
	assert_eq(bc.finished_runs.size(), 3)
	assert_eq(bc.finished_runs[2]["status"], "lost", "Day 2 House exit finishes backend run as lost")
	assert_eq(int(bc.finished_runs[2]["summary"].get("days_played", 0)), 2)

	# Repeated return_to_scenarios call must be idempotent and never double-count
	main3.return_to_scenarios()
	assert_eq(sm.get_stats_for_scenario(0)["losses"], 1, "Repeated return_to_scenarios must not double-count loss")
	assert_eq(bc.finished_runs.size(), 3)
	await free_node(main3)

	# 4. Day 3 Shop -> Back to Scenarios also COUNTS AS A LOSS
	sm.update_after_game(3, true, 19)
	var main4 = MainScene.instantiate()
	tree.root.add_child(main4)
	await wait_frames(2)
	main4.get_node("StartGame").selected_scenario = 3
	var avail4: Array[Cat] = [load_cat_copy("bongo_cat"), load_cat_copy("fortune_cat")]
	main4._on_start_game_start_game(avail4)
	await wait_frames(2)
	main4.day = 3
	main4._on_house_switch_scene(false)
	await wait_frames(2)
	assert_eq(main4.day, 3)
	assert_eq(main4.current_scene.name, "Shop")
	main4.current_scene.get_node("SettingsButton").emit_signal("pressed")
	var s3_exit_btn: Button = main4.current_scene.get_node("Settings/BackToScenariosButton")
	assert_contains(s3_exit_btn.tooltip_text, "counts as a loss", "Day 3 Shop tooltip warns exit counts as a loss")
	s3_exit_btn.emit_signal("pressed")
	assert_eq(s3_exit_btn.text, "Confirm (Loss)?", "Day 3 Shop first click warns exit counts as a loss")
	s3_exit_btn.emit_signal("pressed")
	await wait_frames(2)
	assert_eq(sm.get_stats_for_scenario(3)["losses"], 1, "Day 3 Shop exit must record a loss")
	assert_eq(sm.get_stats_for_scenario(3)["current_streak"], 0, "Day 3 Shop exit resets win streak")
	assert_eq(bc.finished_runs.size(), 4)
	assert_eq(bc.finished_runs[3]["status"], "lost", "Day 3 Shop exit finishes backend run as lost")
	assert_eq(int(bc.finished_runs[3]["summary"].get("days_played", 0)), 3)
	await free_node(main4)

	# 5. Random Scenario: Day 1 breaks random streak only (no loss), Day 2 records scenario + random loss
	sm.update_random_after_game(true, 18)
	assert_eq(sm.get_random_current_streak(), 1)
	assert_eq(int(sm.get_random_stats().get("losses", 0)), 0)
	var main5 = MainScene.instantiate()
	tree.root.add_child(main5)
	await wait_frames(2)
	main5.get_node("StartGame").selected_scenario = GameConstants.CUSTOM_SCENARIO_ID
	main5.get_node("StartGame").selected_scenario_code = "6CFU-GB4HT"
	main5.get_node("StartGame").selected_is_random = true
	var avail5: Array[Cat] = [load_cat_copy("bongo_cat"), load_cat_copy("fortune_cat")]
	main5._on_start_game_start_game(avail5)
	await wait_frames(2)
	main5.return_to_scenarios()
	assert_eq(sm.get_stats_for_scenario(GameConstants.CUSTOM_SCENARIO_ID)["losses"], 0, "Random Day 1 exit does not record scenario loss")
	assert_eq(int(sm.get_random_stats().get("losses", 0)), 0, "Random Day 1 exit does not record random loss")
	assert_eq(sm.get_random_current_streak(), 0, "Random Day 1 exit still resets random streak to prevent rerolling")
	assert_eq(bc.finished_runs[4]["status"], "abandoned")
	await free_node(main5)

	sm.update_random_after_game(true, 18)
	var main6 = MainScene.instantiate()
	tree.root.add_child(main6)
	await wait_frames(2)
	main6.get_node("StartGame").selected_scenario = GameConstants.CUSTOM_SCENARIO_ID
	main6.get_node("StartGame").selected_scenario_code = "6CFU-GB4HT"
	main6.get_node("StartGame").selected_is_random = true
	var avail6: Array[Cat] = [load_cat_copy("bongo_cat"), load_cat_copy("fortune_cat")]
	main6._on_start_game_start_game(avail6)
	await wait_frames(2)
	main6.day = 2
	main6.return_to_scenarios()
	assert_eq(sm.get_stats_for_scenario(GameConstants.CUSTOM_SCENARIO_ID)["losses"], 1, "Random Day 2 exit records custom scenario loss")
	assert_eq(int(sm.get_random_stats().get("losses", 0)), 1, "Random Day 2 exit records random loss")
	assert_eq(sm.get_random_current_streak(), 0, "Random Day 2 exit resets random streak")
	assert_eq(bc.finished_runs[5]["status"], "lost")
	await free_node(main6)

	# 6. Normal Day 25 Game Over -> clicking Back to Scenarios must NOT double-count loss
	var main7 = MainScene.instantiate()
	tree.root.add_child(main7)
	await wait_frames(2)
	main7.get_node("StartGame").selected_scenario = 1
	var avail7: Array[Cat] = [load_cat_copy("bongo_cat"), load_cat_copy("fortune_cat")]
	main7._on_start_game_start_game(avail7)
	await wait_frames(2)
	main7.day = GameConstants.MAX_DAYS
	main7._on_house_switch_scene(false)
	await wait_frames(2)
	assert_eq(sm.get_stats_for_scenario(1)["losses"], 1, "Day 25 Game Over records 1 loss")
	assert_eq(bc.finished_runs.size(), 7)
	main7._on_game_over_new_game()
	assert_eq(sm.get_stats_for_scenario(1)["losses"], 1, "Back to Scenarios from Game Over must NOT double-count loss")
	assert_eq(bc.finished_runs.size(), 7)
	await free_node(main7)

	sm.reset()
	bc.reset()


func test_cat_stats_summary_serialization_sync_and_profile_tab() -> void:
	var sm = tree.root.get_node("SaveManager")
	var bc = tree.root.get_node("BackendClient")
	sm.reset()
	bc.reset()

	# 1. Verify RunStats.to_backend_summary_dict serializes full canonicalized per-cat maps
	var rs := RunStats.new()
	var chef: Cat = load_cat_copy("chef_cat")
	var pirate: Cat = load_cat_copy("pirate_cat")
	var copy_c: Cat = load_cat_copy("copy_cat")
	copy_c.name = "CopyCat (Chef Cat)"
	var roomba: Cat = load_cat_copy("troublemaker_cat")
	var sshhh: Cat = load_cat_copy("quiet_cat")
	var police: Cat = load_cat_copy("police_cat")

	rs.record_cat_score(chef, 36, -9)
	rs.record_cat_score(pirate, -12, 25)
	rs.record_cat_score(copy_c, 14, 4)
	rs.record_ability_use(police)
	rs.record_ability_use(police)
	rs.record_cat_booted(roomba)
	rs.record_cat_bust(roomba)
	rs.record_noise_cancelled(sshhh, 3)

	var sd: Dictionary = rs.to_backend_summary_dict(true)
	assert_true(sd.has("cat_pop_totals"), "summary_data includes cat_pop_totals")
	assert_true(sd.has("cat_cash_totals"), "summary_data includes cat_cash_totals")
	assert_true(sd.has("cat_ability_uses"), "summary_data includes cat_ability_uses")
	assert_true(sd.has("cat_boot_counts"), "summary_data includes cat_boot_counts")
	assert_true(sd.has("cat_bust_counts"), "summary_data includes cat_bust_counts")
	assert_true(sd.has("cat_noise_cancelled"), "summary_data includes cat_noise_cancelled")
	assert_eq(int(sd["cat_pop_totals"].get("Chef Cat", 0)), 36)
	assert_eq(int(sd["cat_cash_totals"].get("Chef Cat", 0)), -9, "Negative per-cat cash totals preserved")
	assert_eq(int(sd["cat_pop_totals"].get("Pirate Cat", 0)), -12, "Negative per-cat pop totals preserved")
	assert_eq(int(sd["cat_cash_totals"].get("Pirate Cat", 0)), 25)
	assert_eq(int(sd["cat_pop_totals"].get("CopyCat", 0)), 14, "CopyCat transformed name canonicalizes to CopyCat")
	assert_eq(int(sd["cat_ability_uses"].get("Police Cat", 0)), 2)
	assert_eq(int(sd["cat_boot_counts"].get("Roomba Cat", 0)), 1)
	assert_eq(int(sd["cat_bust_counts"].get("Roomba Cat", 0)), 1)
	assert_eq(int(sd["cat_noise_cancelled"].get("Sshhh Cat", 0)), 3)

	# Verify Main populates run_stats.shop_cats for fallback share uploads
	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(1)
	var avail: Array[Cat] = [load_cat_copy("chef_cat"), load_cat_copy("fortune_cat")]
	main._on_start_game_start_game(avail)
	await wait_frames(1)
	assert_eq(main.run_stats.shop_cats, ["Chef Cat", "Fortune Cat"], "Main stores available shop_cats on run_stats")
	await free_node(main)

	# 2. Verify SaveManager cat_stats_synced signal and clear_cat_stats
	var synced_hits: Array[int] = [0]
	var on_sync := func(): synced_hits[0] += 1
	sm.cat_stats_synced.connect(on_sync)
	sm.apply_remote_cat_stats({"completed_runs": 0})
	assert_eq(synced_hits[0], 1, "apply_remote_cat_stats emits cat_stats_synced")
	assert_eq(int(sm.get_cat_stats().get("completed_runs", -1)), 0)
	sm.clear_cat_stats()
	assert_eq(synced_hits[0], 2, "clear_cat_stats emits cat_stats_synced")
	assert_true(sm.get_cat_stats().is_empty())
	sm.cat_stats_synced.disconnect(on_sync)

	# 3. Verify ProfileModal Cat Stats tab offline, empty, and populated rendering + scenario filter + sorting
	var gs = GameSelectScene.instantiate()
	tree.root.add_child(gs)
	await wait_frames(2)
	var pm = gs.profile_modal

	# Offline empty cache -> shows status box & retry button
	gs.open_profile()
	await wait_frames(2)
	assert_true(bc.cat_stats_fetch_count >= 1, "Opening ProfileModal triggers fetch_player_cat_stats")
	pm.get_node("ProfilePanel/TabCatStatsButton").emit_signal("pressed")
	await wait_frames(1)
	var cs_pane: Control = pm.get_node("ProfilePanel/CollectionFrame/CatStatsPane")
	assert_true(cs_pane.visible, "TabCatStatsButton reveals CatStatsPane")
	assert_false(pm.get_node("ProfilePanel/CollectionFrame/CatalogueScroll").visible)
	assert_false(pm.get_node("ProfilePanel/FilterAllButton").visible)
	assert_true(cs_pane.get_node("CatStatsStatusBox").visible, "Offline empty state shows CatStatsStatusBox")
	assert_false(cs_pane.get_node("CatStatsContent").visible)

	# Populated payload matching shared backend contract
	var sample_cat_stats: Dictionary = {
		"max_days": 25,
		"completed_runs": 8,
		"runs_with_exact_impact": 5,
		"runs_with_estimated_impact": 3,
		"min_offered_threshold": 3,
		"scenarios": [
			{"key": "all", "label": "All Scenarios", "scenario_id": null, "runs": 8, "wins": 5},
			{"key": "preset:0", "label": "1. Classic Cat House", "scenario_id": 0, "runs": 5, "wins": 4},
			{"key": "preset:3", "label": "2. Cat Heist", "scenario_id": 3, "runs": 3, "wins": 1},
		],
		"playstyle": {
			"completed_runs": 8,
			"avg_final_deck_size": 16.5,
			"avg_cats_bought": 6.8,
			"avg_tower_size": 11.4,
			"unique_shop_cats_drafted": 12,
			"total_shop_cats": 51,
		},
		"spotlights": {
			"favorites": [
				{"name": "Chef Cat", "key": "chef_cat", "icon": "chef_cat.png", "category": "shop", "pick_rate": 0.875, "avg_final_deck_copies": 2.125, "runs_offered": 8, "runs_picked": 7, "win_rate_with": 0.7143},
			],
			"most_avoided": [
				{"name": "Thief Cat", "key": "thief_cat", "icon": "thief_cat.png", "category": "shop", "pick_rate": 0.125, "avg_final_deck_copies": 0.125, "runs_offered": 8, "runs_picked": 1, "win_rate_with": 0.0},
			],
			"top_pop_impact": [
				{"name": "Chef Cat", "key": "chef_cat", "icon": "chef_cat.png", "category": "shop", "avg_pop_per_copy": 44.2, "avg_cash_per_copy": -8.5, "impact_source": "exact", "impact_runs": 5},
			],
			"top_cash_impact": [
				{"name": "Fortune Cat", "key": "fortune_cat", "icon": "fortune_cat.png", "category": "shop", "avg_pop_per_copy": 0.0, "avg_cash_per_copy": 31.4, "impact_source": "mixed", "impact_runs": 5},
			],
			"biggest_carry": {"name": "Fortune Cat", "icon": "fortune_cat.png", "win_rate_with": 0.8, "win_rate_without": 0.3333, "win_rate_delta": 0.4667, "runs_picked": 5, "runs_offered": 8},
			"trap_cat": null,
			"signature_opener": {"name": "Chef Cat", "icon": "chef_cat.png", "opener_picks": 6, "avg_first_buy_day": 2.3, "runs_picked": 7},
			"favorite_star": {"name": "Party Cat", "icon": "party_cat.png", "pick_rate": 0.625, "avg_final_deck_copies": 2.5, "runs_offered": 8, "runs_picked": 5, "win_rate_with": 0.8},
			"most_activated": {"name": "Police Cat", "icon": "police_cat.png", "ability_uses": 22, "runs_picked": 4},
			"biggest_bust_culprit": {"name": "Roomba Cat", "icon": "troublemaker_cat.png", "bust_triggers": 9},
			"most_kicked": {"name": "Roomba Cat", "icon": "troublemaker_cat.png", "kicks_or_boots": 14},
			"buyers_remorse": {"name": "Thief Cat", "icon": "thief_cat.png", "undo_count": 2, "buy_count": 3, "undo_rate": 0.6667},
		},
		"synergy_pairs": [
			{"cat_a": "Chef Cat", "cat_b": "Fortune Cat", "icon_a": "chef_cat.png", "icon_b": "fortune_cat.png", "runs": 4, "wins": 4, "win_rate": 1.0},
		],
		"cats": [
			{
				"name": "Chef Cat", "key": "chef_cat", "icon": "chef_cat.png", "category": "shop", "cost": 5, "base_pop": 4, "base_cash": -1, "trouble": 0, "star": false,
				"runs_offered": 8, "runs_picked": 7, "runs_bought": 7, "total_final_copies": 17, "avg_final_deck_copies": 2.125, "avg_copies_when_picked": 2.4286, "pick_rate": 0.875,
				"wins_with": 5, "win_rate_with": 0.7143, "runs_without": 1, "wins_without": 0, "win_rate_without": 0.0, "win_rate_delta": 0.7143, "avg_win_days": 17.4,
				"avg_pop_per_copy": 44.2, "avg_cash_per_copy": -8.5, "avg_pop_per_copy_per_day": 2.4, "avg_cash_per_copy_per_day": -0.5, "impact_runs": 5, "exact_impact_runs": 5, "estimated_impact_runs": 0, "impact_source": "exact",
				"avg_first_buy_day": 2.3, "opener_picks": 6, "pop_mvp_count": 4, "cash_mvp_count": 0,
				"ability_uses": 0, "bust_triggers": 0, "kicks_or_boots": 1, "buy_count": 17, "undo_count": 1,
				"by_scenario": {
					"preset:0": {
						"scenario_key": "preset:0", "scenario_name": "1. Classic Cat House", "runs_offered": 5, "runs_picked": 5, "total_final_copies": 12,
						"avg_final_deck_copies": 2.4, "avg_copies_when_picked": 2.4, "pick_rate": 1.0, "wins_with": 4, "win_rate_with": 0.8,
						"runs_without": 0, "wins_without": 0, "win_rate_without": null, "win_rate_delta": null, "avg_win_days": 16.5,
						"avg_pop_per_copy": 48.0, "avg_cash_per_copy": -9.0, "impact_runs": 3, "impact_source": "exact", "avg_first_buy_day": 2.0,
					},
					"preset:3": {
						"scenario_key": "preset:3", "scenario_name": "2. Cat Heist", "runs_offered": 3, "runs_picked": 2, "total_final_copies": 5,
						"avg_final_deck_copies": 1.6667, "avg_copies_when_picked": 2.5, "pick_rate": 0.6667, "wins_with": 1, "win_rate_with": 0.5,
						"runs_without": 1, "wins_without": 0, "win_rate_without": 0.0, "win_rate_delta": 0.5, "avg_win_days": 19.0,
						"avg_pop_per_copy": 38.5, "avg_cash_per_copy": -7.5, "avg_pop_per_copy_per_day": 3.2, "avg_cash_per_copy_per_day": -0.6, "impact_runs": 2, "impact_source": "exact", "avg_first_buy_day": 2.8,
					},
				},
			},
			{
				"name": "Fortune Cat", "key": "fortune_cat", "icon": "fortune_cat.png", "category": "shop", "cost": 9, "base_pop": 0, "base_cash": 3, "trouble": 0, "star": false,
				"runs_offered": 5, "runs_picked": 4, "runs_bought": 4, "total_final_copies": 7, "avg_final_deck_copies": 1.4, "avg_copies_when_picked": 1.75, "pick_rate": 0.8,
				"wins_with": 4, "win_rate_with": 1.0, "runs_without": 1, "wins_without": 0, "win_rate_without": 0.0, "win_rate_delta": 1.0, "avg_win_days": 16.0,
				"avg_pop_per_copy": 0.0, "avg_cash_per_copy": 31.4, "avg_pop_per_copy_per_day": 0.0, "avg_cash_per_copy_per_day": 2.1, "impact_runs": 4, "exact_impact_runs": 2, "estimated_impact_runs": 2, "impact_source": "mixed",
				"avg_first_buy_day": 5.5, "opener_picks": 0, "pop_mvp_count": 0, "cash_mvp_count": 3,
				"ability_uses": 0, "bust_triggers": 0, "kicks_or_boots": 0, "buy_count": 7, "undo_count": 0,
				"by_scenario": {
					"preset:0": {
						"scenario_key": "preset:0", "scenario_name": "1. Classic Cat House", "runs_offered": 5, "runs_picked": 4, "total_final_copies": 7,
						"avg_final_deck_copies": 1.4, "avg_copies_when_picked": 1.75, "pick_rate": 0.8, "wins_with": 4, "win_rate_with": 1.0,
						"runs_without": 1, "wins_without": 0, "win_rate_without": 0.0, "win_rate_delta": 1.0, "avg_win_days": 16.0,
						"avg_pop_per_copy": 0.0, "avg_cash_per_copy": 31.4, "impact_runs": 4, "impact_source": "mixed", "avg_first_buy_day": 5.5,
					},
				},
			},
			{
				"name": "Thief Cat", "key": "thief_cat", "icon": "thief_cat.png", "category": "shop", "cost": 4, "base_pop": -1, "base_cash": 2, "trouble": 0, "star": false,
				"runs_offered": 8, "runs_picked": 1, "runs_bought": 1, "total_final_copies": 1, "avg_final_deck_copies": 0.125, "avg_copies_when_picked": 1.0, "pick_rate": 0.125,
				"wins_with": 0, "win_rate_with": 0.0, "runs_without": 7, "wins_without": 5, "win_rate_without": 0.7143, "win_rate_delta": -0.7143, "avg_win_days": null,
				"avg_pop_per_copy": -6.0, "avg_cash_per_copy": 12.0, "avg_pop_per_copy_per_day": -0.3, "avg_cash_per_copy_per_day": 0.6, "impact_runs": 1, "exact_impact_runs": 0, "estimated_impact_runs": 1, "impact_source": "estimated",
				"avg_first_buy_day": 4.0, "opener_picks": 0, "pop_mvp_count": 0, "cash_mvp_count": 0,
				"ability_uses": 0, "bust_triggers": 0, "kicks_or_boots": 0, "buy_count": 3, "undo_count": 2,
				"by_scenario": {
					"preset:0": {
						"scenario_key": "preset:0", "scenario_name": "1. Classic Cat House", "runs_offered": 5, "runs_picked": 0, "total_final_copies": 0,
						"avg_final_deck_copies": 0.0, "avg_copies_when_picked": null, "pick_rate": 0.0, "wins_with": 0, "win_rate_with": null,
						"runs_without": 5, "wins_without": 4, "win_rate_without": 0.8, "win_rate_delta": null, "avg_win_days": null,
						"avg_pop_per_copy": null, "avg_cash_per_copy": null, "impact_runs": 0, "impact_source": "none", "avg_first_buy_day": null,
					},
					"preset:3": {
						"scenario_key": "preset:3", "scenario_name": "2. Cat Heist", "runs_offered": 3, "runs_picked": 1, "total_final_copies": 1,
						"avg_final_deck_copies": 0.3333, "avg_copies_when_picked": 1.0, "pick_rate": 0.3333, "wins_with": 0, "win_rate_with": 0.0,
						"runs_without": 2, "wins_without": 1, "win_rate_without": 0.5, "win_rate_delta": -0.5, "avg_win_days": null,
						"avg_pop_per_copy": -6.0, "avg_cash_per_copy": 12.0, "impact_runs": 1, "impact_source": "estimated", "avg_first_buy_day": 4.0,
					},
				},
			},
			{
				"name": "Party Cat", "key": "party_cat", "icon": "party_cat.png", "category": "star", "cost": 40, "base_pop": 0, "base_cash": 0, "trouble": 0, "star": true,
				"runs_offered": 8, "runs_picked": 5, "runs_bought": 5, "total_final_copies": 20, "avg_final_deck_copies": 2.5, "avg_copies_when_picked": 4.0, "pick_rate": 0.625,
				"wins_with": 4, "win_rate_with": 0.8, "runs_without": 3, "wins_without": 1, "win_rate_without": 0.3333, "win_rate_delta": 0.4667, "avg_win_days": 17.5,
				"avg_pop_per_copy": 0.0, "avg_cash_per_copy": 0.0, "avg_pop_per_copy_per_day": 0.0, "avg_cash_per_copy_per_day": 0.0, "impact_runs": 5, "exact_impact_runs": 5, "estimated_impact_runs": 0, "impact_source": "exact",
				"avg_first_buy_day": 14.0, "opener_picks": 0, "pop_mvp_count": 0, "cash_mvp_count": 0,
				"ability_uses": 0, "bust_triggers": 0, "kicks_or_boots": 0, "buy_count": 20, "undo_count": 0,
				"by_scenario": {
					"preset:0": {
						"scenario_key": "preset:0", "scenario_name": "1. Classic Cat House", "runs_offered": 5, "runs_picked": 4, "total_final_copies": 16,
						"avg_final_deck_copies": 3.2, "avg_copies_when_picked": 4.0, "pick_rate": 0.8, "wins_with": 4, "win_rate_with": 1.0,
						"runs_without": 1, "wins_without": 0, "win_rate_without": 0.0, "win_rate_delta": 1.0, "avg_win_days": 17.5,
						"avg_pop_per_copy": 0.0, "avg_cash_per_copy": 0.0, "impact_runs": 4, "impact_source": "exact", "avg_first_buy_day": 13.5,
					},
				},
			},
			{
				"name": "Chill Cat", "key": "chill_cat", "icon": "chill_cat.png", "category": "starter", "cost": 0, "base_pop": 1, "base_cash": 0, "trouble": 0, "star": false,
				"runs_offered": 8, "runs_picked": 8, "runs_bought": 0, "total_final_copies": 32, "avg_final_deck_copies": 4.0, "avg_copies_when_picked": 4.0, "pick_rate": 1.0,
				"wins_with": 5, "win_rate_with": 0.625, "runs_without": 0, "wins_without": 0, "win_rate_without": null, "win_rate_delta": null, "avg_win_days": 17.4,
				"avg_pop_per_copy": 11.2, "avg_cash_per_copy": 0.0, "avg_pop_per_copy_per_day": 0.6, "avg_cash_per_copy_per_day": 0.0, "impact_runs": 8, "exact_impact_runs": 5, "estimated_impact_runs": 3, "impact_source": "mixed",
				"avg_first_buy_day": null, "opener_picks": 0, "pop_mvp_count": 0, "cash_mvp_count": 0,
				"ability_uses": 0, "bust_triggers": 0, "kicks_or_boots": 0, "buy_count": 0, "undo_count": 0,
				"by_scenario": {
					"preset:0": {
						"scenario_key": "preset:0", "scenario_name": "1. Classic Cat House", "runs_offered": 5, "runs_picked": 5, "total_final_copies": 20,
						"avg_final_deck_copies": 4.0, "avg_copies_when_picked": 4.0, "pick_rate": 1.0, "wins_with": 4, "win_rate_with": 0.8,
						"runs_without": 0, "wins_without": 0, "win_rate_without": null, "win_rate_delta": null, "avg_win_days": 16.5,
						"avg_pop_per_copy": 11.5, "avg_cash_per_copy": 0.0, "impact_runs": 5, "impact_source": "mixed", "avg_first_buy_day": null,
					},
				},
			},
			{
				"name": "Pikachu Cat", "key": "pikachu_cat", "icon": "pikachu_cat.png", "category": "summon", "cost": 0, "base_pop": 0, "base_cash": 3, "trouble": 0, "star": false,
				"runs_offered": 0, "runs_picked": 0, "runs_bought": 0, "total_final_copies": 0, "avg_final_deck_copies": 0.0, "avg_copies_when_picked": null, "pick_rate": null,
				"wins_with": 0, "win_rate_with": null, "runs_without": 0, "wins_without": 0, "win_rate_without": null, "win_rate_delta": null, "avg_win_days": null,
				"avg_pop_per_copy": 0.0, "avg_cash_per_copy": 18.0, "avg_pop_per_copy_per_day": 0.0, "avg_cash_per_copy_per_day": 1.2, "impact_runs": 2, "exact_impact_runs": 2, "estimated_impact_runs": 0, "impact_source": "exact",
				"avg_first_buy_day": null, "opener_picks": 0, "pop_mvp_count": 0, "cash_mvp_count": 0,
				"ability_uses": 0, "bust_triggers": 0, "kicks_or_boots": 0, "buy_count": 0, "undo_count": 0,
				"by_scenario": {
					"preset:3": {
						"scenario_key": "preset:3", "scenario_name": "2. Cat Heist", "runs_offered": 0, "runs_picked": 0, "total_final_copies": 0,
						"avg_final_deck_copies": 0.0, "avg_copies_when_picked": null, "pick_rate": null, "wins_with": 0, "win_rate_with": null,
						"runs_without": 0, "wins_without": 0, "win_rate_without": null, "win_rate_delta": null, "avg_win_days": null,
						"avg_pop_per_copy": 0.0, "avg_cash_per_copy": 18.0, "avg_pop_per_copy_per_day": 0.0, "avg_cash_per_copy_per_day": 1.2, "impact_runs": 2, "impact_source": "exact", "avg_first_buy_day": null,
					},
				},
			},
		],
	}

	bc.remote_cat_stats_response = sample_cat_stats
	cs_pane.get_node("CatStatsStatusBox/CatStatsRetryButton").emit_signal("pressed")
	await wait_frames(2)

	var sync_tab_btn: Button = pm.get_node("ProfilePanel/TabSyncButton")
	var cat_hdr: Label = pm.get_node("ProfilePanel/CatalogueHeader")
	assert_true(sync_tab_btn.size.x >= 194.0, "TabSyncButton has comfortable width slack for Account & Sync")
	assert_true(sync_tab_btn.position.x + sync_tab_btn.size.x < cat_hdr.position.x, "TabSyncButton clears CatalogueHeader cleanly")

	assert_true(cs_pane.get_node("CatStatsContent").visible, "Synced cat_stats reveals CatStatsContent")
	assert_false(cs_pane.get_node("CatStatsStatusBox").visible)
	assert_contains(cat_hdr.text, "8 Completed Runs")
	assert_contains(cat_hdr.text, "25-Day Impact")

	var sp_row: HBoxContainer = cs_pane.get_node("CatStatsContent/SpotlightRow")
	assert_eq(sp_row.get_node("SpotlightFavoriteCard").find_child("SpotlightCatName", true, false).text, "Chef Cat")
	assert_eq(sp_row.get_node("SpotlightAvoidedCard").find_child("SpotlightCatName", true, false).text, "Thief Cat")
	assert_eq(sp_row.get_node("SpotlightPopCard").find_child("SpotlightValue", true, false).text, "+44.2", "Exact impact has no ~ prefix")
	assert_eq(sp_row.get_node("SpotlightCashCard").find_child("SpotlightValue", true, false).text, "~+$31.4", "Mixed impact displays ~ prefix")

	var rows_box: VBoxContainer = cs_pane.get_node("CatStatsContent/CatStatsScroll/CatStatsRows")
	assert_eq(rows_box.get_child_count(), 6, "All 6 mock cats (including scored summon) render in Cat Stats table")
	assert_eq(str(rows_box.get_child(0).get_meta("cat_name")), "Chef Cat", "Favorite sort puts top drafted shop cat ahead of starters/summons")
	assert_eq(rows_box.get_node("CatStatRow_pikachu_cat/ScenariosLabel").text, "1 scen. · Info", "Scored summon counts scenario appearances via impact_runs")
	assert_contains(str(rows_box.get_node("CatStatRow_pikachu_cat").get_meta("tooltip_text")), "2 scored runs", "Summon tooltip renders scored scenario line")
	assert_contains(str(rows_box.get_child(0).get_meta("tooltip_text")), "By Scenario (Avg Final Deck):", "Row tooltip includes per-scenario breakdown")
	assert_contains(str(rows_box.get_child(0).get_meta("tooltip_text")), "1. Classic Cat House: [b]2.40[/b]")

	# Avoided sort puts Thief Cat first
	pm.set_cat_stats_sort(pm.CatStatsSort.AVOIDED)
	await wait_frames(1)
	assert_eq(str(rows_box.get_child(0).get_meta("cat_name")), "Thief Cat", "Avoided sort puts lowest pick-rate shop cat first")

	# Cash/Copy sort puts Fortune Cat (+$31.4) first, scored summon Pikachu Cat (+$18.0) second ahead of Thief Cat (+$12.0)
	pm.set_cat_stats_sort(pm.CatStatsSort.CASH_COPY)
	await wait_frames(1)
	assert_eq(str(rows_box.get_child(0).get_meta("cat_name")), "Fortune Cat", "Cash/Copy sort puts top cash cat first")
	assert_eq(str(rows_box.get_child(1).get_meta("cat_name")), "Pikachu Cat", "Scored summon sorts by cash impact ahead of lower-impact shop cats")
	assert_eq(rows_box.get_node("CatStatRow_chef_cat/CashCopyLabel").text, "-$8.5", "Negative exact cash renders with minus sign")

	# Category filter -> Star shows only Party Cat
	pm.set_cat_stats_category(pm.CatStatsCategory.STAR)
	await wait_frames(1)
	assert_eq(rows_box.get_child_count(), 1)
	assert_eq(str(rows_box.get_child(0).get_meta("cat_name")), "Party Cat")

	# Reset category to All, switch scenario filter to preset:3 (Chef Cat, Thief Cat, and scored summon Pikachu Cat!)
	pm.set_cat_stats_category(pm.CatStatsCategory.ALL)
	pm.set_cat_stats_sort(pm.CatStatsSort.FAVORITE)
	pm.set_cat_stats_scenario("preset:3")
	await wait_frames(1)
	assert_eq(rows_box.get_child_count(), 3, "Scenario filter keeps offered cats and scored summons in 2. Cat Heist")
	assert_eq(rows_box.get_node("CatStatRow_chef_cat/AvgDeckLabel").text, "1.67", "Scenario filter shows per-scenario avg_final_deck_copies")
	assert_contains(str(rows_box.get_node("CatStatRow_chef_cat").get_meta("tooltip_text")), "+3.2 Pop/d", "Scenario tooltip uses scenario-specific per-day Pop rate")
	assert_false(str(rows_box.get_node("CatStatRow_chef_cat").get_meta("tooltip_text")).contains("+2.4 Pop/d"), "Scenario tooltip does not leak career per-day Pop rate")
	assert_eq(sp_row.get_node("SpotlightCashCard").find_child("SpotlightCatName", true, false).text, "Thief Cat", "Spotlights dynamically recompute for selected scenario (excluding summons)")
	assert_eq(sp_row.get_node("SpotlightCashCard").find_child("SpotlightValue", true, false).text, "~+$12.0")

	# On preset:0, Chef Cat omits per-day rates -> tooltip must NOT leak career +2.4 Pop/d
	pm.set_cat_stats_scenario("preset:0")
	await wait_frames(1)
	assert_false(str(rows_box.get_node("CatStatRow_chef_cat").get_meta("tooltip_text")).contains("Per Copy / Day:"), "Missing scenario per-day fields do not leak career per-day rates")

	# Scenario-filtered spotlight exclusions: 0%-pick never favorite, 100%-pick never avoided, <=0 never Top Pop/Cash
	var edge_sp: Dictionary = pm._compute_active_spotlights({
		"cats": [
			{
				"name": "Chef Cat", "key": "chef_cat", "category": "shop",
				"by_scenario": {
					"preset:1": {
						"runs_offered": 3, "runs_picked": 3, "pick_rate": 1.0, "avg_final_deck_copies": 2.0,
						"avg_pop_per_copy": 0.0, "avg_cash_per_copy": -5.0, "impact_runs": 3, "impact_source": "exact",
					},
				},
			},
			{
				"name": "Thief Cat", "key": "thief_cat", "category": "shop",
				"by_scenario": {
					"preset:1": {
						"runs_offered": 3, "runs_picked": 0, "pick_rate": 0.0, "avg_final_deck_copies": 0.0,
						"avg_pop_per_copy": -4.0, "avg_cash_per_copy": 0.0, "impact_runs": 3, "impact_source": "exact",
					},
				},
			},
		],
	}, "preset:1")
	assert_eq(edge_sp["favorites"].size(), 1, "Only picked cat qualifies for scenario favorites")
	assert_eq(str(edge_sp["favorites"][0]["name"]), "Chef Cat", "0%-picked cat is excluded from favorites")
	assert_eq(edge_sp["most_avoided"].size(), 1, "100%-picked cat is excluded from most_avoided")
	assert_eq(str(edge_sp["most_avoided"][0]["name"]), "Thief Cat")
	assert_eq(edge_sp["top_pop_impact"].size(), 0, "Zero/negative Pop cats are excluded from top_pop_impact")
	assert_eq(edge_sp["top_cash_impact"].size(), 0, "Zero/negative Cash cats are excluded from top_cash_impact")

	# Scenario where NO cat was picked (all 0%) -> favorites empty; all 100% -> avoided empty
	var zero_pick_sp: Dictionary = pm._compute_active_spotlights({
		"cats": [
			{"name": "Thief Cat", "key": "thief_cat", "category": "shop", "by_scenario": {"preset:2": {"runs_offered": 2, "runs_picked": 0, "pick_rate": 0.0, "avg_final_deck_copies": 0.0, "impact_runs": 0, "impact_source": "none"}}},
		],
	}, "preset:2")
	assert_eq(zero_pick_sp["favorites"].size(), 0, "0%-pick-only scenario leaves favorites empty")
	var all_pick_sp: Dictionary = pm._compute_active_spotlights({
		"cats": [
			{"name": "Chef Cat", "key": "chef_cat", "category": "shop", "by_scenario": {"preset:2": {"runs_offered": 2, "runs_picked": 2, "pick_rate": 1.0, "avg_final_deck_copies": 1.5, "impact_runs": 2, "impact_source": "exact", "avg_pop_per_copy": 20.0, "avg_cash_per_copy": -3.0}}},
		],
	}, "preset:2")
	assert_eq(all_pick_sp["most_avoided"].size(), 0, "100%-pick-only scenario leaves most_avoided empty")

	pm.close_profile()
	sm.reset()
	bc.reset()
	await free_node(gs)



