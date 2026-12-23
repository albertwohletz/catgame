extends SceneTree

class MockSilentWolfScores extends Node:
	signal sw_get_scores_complete(result)
	signal sw_save_score_complete(result)

	var saved_scores: Array = []
	var fetched_boards: Array[String] = []

	func get_scores(_maximum: int = 10, ldboard_name: String = "main"):
		fetched_boards.append(ldboard_name)
		var result = {"scores": []}
		call_deferred("emit_signal", "sw_get_scores_complete", result)
		return self

	func save_score(player_name: String, score, ldboard_name: String = "main", _metadata: Dictionary = {}):
		saved_scores.append({
			"player_name": player_name,
			"score": score,
			"ldboard_name": ldboard_name,
		})
		var result = {"score_id": "test_score_%d" % saved_scores.size()}
		call_deferred("emit_signal", "sw_save_score_complete", result)
		return self

class MockSilentWolf extends Node:
	var Scores: MockSilentWolfScores

	func configure(_config: Dictionary) -> void:
		pass

class TestSaveManager extends Node:
	var username: String = ""
	var catname: String = ""
	var manual_uploads: Array = []
	var uploaded_scores: Array = []
	var stats_data: Dictionary = {}
	var settings_data: Dictionary = {
		"meow_freq": 3.0,
		"master_volume": 1.0,
		"muted": false,
	}

	func reset() -> void:
		username = ""
		catname = ""
		manual_uploads.clear()
		uploaded_scores.clear()
		settings_data = {
			"meow_freq": 3.0,
			"master_volume": 1.0,
			"muted": false,
		}
		AudioServer.set_bus_mute(0, false)
		AudioServer.set_bus_volume_db(0, 0.0)
		stats_data = {}
		for i in range(12):
			stats_data[str(i)] = {
				"current_streak": 0,
				"best_streak": 0,
				"fastest_clear": -1,
				"wins": 0,
				"losses": 0,
			}

	func get_username() -> String:
		return username

	func save_username(new_name: String) -> void:
		username = new_name

	func save_catname(new_catname: String) -> void:
		catname = new_catname

	func get_catname() -> String:
		return catname

	func get_meow_freq() -> float:
		return clampf(float(settings_data.get("meow_freq", 3.0)), 0.0, 10.0)

	func set_meow_freq(value: float) -> void:
		settings_data["meow_freq"] = clampf(value, 0.0, 10.0)

	func get_meow_delay(freq: float = -1.0) -> float:
		var f = get_meow_freq() if freq < 0.0 else freq
		if f <= 0.0:
			return 9999.0
		if f >= 10.0:
			return 0.0
		return 10.0 / f

	func get_master_volume() -> float:
		return clampf(float(settings_data.get("master_volume", 1.0)), 0.0, 1.0)

	func set_master_volume(linear: float) -> void:
		var clamped = clampf(linear, 0.0, 1.0)
		settings_data["master_volume"] = clamped
		settings_data["muted"] = clamped <= 0.001
		if clamped <= 0.001:
			AudioServer.set_bus_mute(0, true)
		else:
			AudioServer.set_bus_mute(0, false)
			AudioServer.set_bus_volume_db(0, linear_to_db(clamped))

	func is_audio_muted() -> bool:
		return bool(settings_data.get("muted", false)) or AudioServer.is_bus_mute(0)

	func set_audio_muted(muted: bool) -> void:
		settings_data["muted"] = muted
		if not muted and float(settings_data.get("master_volume", 1.0)) <= 0.001:
			settings_data["master_volume"] = 0.75
		if muted:
			AudioServer.set_bus_mute(0, true)
		else:
			AudioServer.set_bus_mute(0, false)
			AudioServer.set_bus_volume_db(0, linear_to_db(float(settings_data.get("master_volume", 1.0))))

	func get_stats_for_scenario(scenario_id: int):
		var key = str(scenario_id)
		return stats_data.get(key, null)

	func get_max_unlocked_scenario() -> int:
		for i in range(6):
			var key = str(i)
			if not stats_data.has(key) or stats_data[key]["wins"] == 0:
				return i
		return 5

	func update_after_game(scenario_id: int, player_won: bool, clear_time: int) -> void:
		var key = str(scenario_id)
		if not stats_data.has(key):
			return
		var scenario = stats_data[key]
		if player_won:
			scenario.current_streak += 1
			scenario.wins += 1
			if scenario.fastest_clear == -1 or clear_time < scenario.fastest_clear:
				scenario.fastest_clear = clear_time
		else:
			scenario.current_streak = 0
			scenario.losses += 1
		if scenario.current_streak > scenario.best_streak:
			scenario.best_streak = scenario.current_streak

	func upload_score(uname: String, run_stats: RunStats) -> void:
		uploaded_scores.append({"username": uname, "days": run_stats.days, "scenario": run_stats.scenario})

	func upload_manual_score(uname: String, days_remaining: int, scenario: int) -> void:
		manual_uploads.append({"username": uname, "days_remaining": days_remaining, "scenario": scenario})

func _initialize() -> void:
	call_deferred("_run_all")

func _install_test_singletons() -> void:
	# Swap scripts on the existing autoload nodes (preserving global autoload pointers)
	# so tests never overwrite user://save_data.json or hit live SilentWolf endpoints.
	var existing_sw = root.get_node_or_null("SilentWolf")
	if existing_sw != null:
		for child in existing_sw.get_children():
			existing_sw.remove_child(child)
			child.free()
		existing_sw.set_script(MockSilentWolf)
		var mock_scores = MockSilentWolfScores.new()
		mock_scores.name = "Scores"
		existing_sw.add_child(mock_scores)
		existing_sw.Scores = mock_scores

	var existing_sm = root.get_node_or_null("SaveManager")
	if existing_sm != null:
		existing_sm.set_script(TestSaveManager)
		existing_sm.reset()

func _run_all() -> void:
	_install_test_singletons()
	await process_frame

	var suite_paths: Array[String] = [
		"res://tests/test_cats.gd",
		"res://tests/test_house.gd",
		"res://tests/test_shop_and_ui.gd",
		"res://tests/test_game_flow.gd",
	]

	var total_passed = 0
	var total_failed = 0
	var all_failures: Array[String] = []

	for path in suite_paths:
		if not ResourceLoader.exists(path):
			continue
		var script = ResourceLoader.load(path)
		var suite = script.new(self)
		var res: Dictionary = await suite.run()
		total_passed += res["passed"]
		total_failed += res["failed"]
		all_failures.append_array(res["failures"])

	print("\n==============================")
	print("TEST SUMMARY: %d passed, %d failed" % [total_passed, total_failed])
	if total_failed > 0:
		print("FAILURES:")
		for f in all_failures:
			print("  - %s" % f)
	print("==============================")

	await process_frame
	quit(1 if total_failed > 0 else 0)
