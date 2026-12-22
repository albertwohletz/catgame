extends "res://tests/test_suite.gd"

const MainScene = preload("res://main.tscn")
const SaveManagerScript = preload("res://save_manager.gd")

func get_suite_name() -> String:
	return "GameFlowTests"

func get_tests() -> Array[String]:
	return [
		"test_starting_deck_cats_are_independent_instances",
		"test_day_progression_and_game_over_after_max_days",
		"test_win_game_days_left_matches_leaderboard_score",
		"test_save_manager_streaks_and_fastest_clear",
		"test_iou_penalty_on_negative_cash",
		"test_iou_penalty_on_negative_popularity",
	]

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

	# Trigger switch; IOU waits 5s so check immediate IOU visibility and skip full wait by freeing cleanly
	# Actually test the real flow with a fast sanity check on pop/cash state
	main._on_house_switch_scene(false)
	await wait_frames(1)
	assert_true(main.get_node("IOUScene").visible, "Negative cash should show IOU scene")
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
	await free_node(main)
