extends "res://tests/test_suite.gd"

const MainScene = preload("res://main.tscn")
const SaveManagerScript = preload("res://save_manager.gd")

func get_suite_name() -> String:
	return "GameFlowTests"

func get_tests() -> Array[String]:
	return [
		"test_save_manager_streaks_and_fastest_clear",
		"test_iou_penalty_on_negative_cash",
		"test_iou_penalty_on_negative_popularity",
	]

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
