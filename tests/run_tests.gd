extends SceneTree

const GameConstants = preload("res://game_constants.gd")

class MockBackendClient extends Node:
	signal identity_ready(recovery_code: String)
	signal cat_stats_loaded(data: Dictionary)

	var recovery_code: String = "CAT-TEST-2345-ABCD"
	var started_runs: Array = []
	var logged_actions: Array = []
	var house_days: Array = []
	var shop_days: Array = []
	var flush_count: int = 0
	var finished_runs: Array = []
	var synced_profiles: Array = []
	var synced_wall_colors: Array[String] = []
	var fetched_preset_boards: Array[int] = []
	var fetched_custom_boards: Array[String] = []
	var preset_leaderboard_responses: Dictionary = {}
	var preset_streak_responses: Dictionary = {}
	var custom_leaderboard_responses: Dictionary = {}
	var custom_streak_responses: Dictionary = {}
	var recover_responses: Dictionary = {}
	var remote_stats_response: Dictionary = {}
	var stats_fetch_count: int = 0
	var remote_cat_stats_response: Dictionary = {}
	var cat_stats_fetch_count: int = 0
	var ready_share_url: String = ""
	var share_response: Dictionary = {}
	var shared_urls: Array = []
	var share_mode_override: String = "copied"

	func reset() -> void:
		recovery_code = "CAT-TEST-2345-ABCD"
		started_runs.clear()
		logged_actions.clear()
		house_days.clear()
		shop_days.clear()
		flush_count = 0
		finished_runs.clear()
		synced_profiles.clear()
		synced_wall_colors.clear()
		fetched_preset_boards.clear()
		fetched_custom_boards.clear()
		preset_leaderboard_responses.clear()
		preset_streak_responses.clear()
		custom_leaderboard_responses.clear()
		custom_streak_responses.clear()
		recover_responses.clear()
		remote_stats_response.clear()
		stats_fetch_count = 0
		remote_cat_stats_response.clear()
		cat_stats_fetch_count = 0
		ready_share_url = ""
		share_response.clear()
		shared_urls.clear()
		share_mode_override = "copied"

	func get_recovery_code() -> String:
		return recovery_code

	func fetch_player_stats(replace_empty_names: bool = false) -> Dictionary:
		stats_fetch_count += 1
		await get_tree().process_frame
		if not remote_stats_response.is_empty():
			var sm = get_tree().root.get_node_or_null("SaveManager")
			if sm != null and sm.has_method("apply_remote_stats"):
				sm.apply_remote_stats(remote_stats_response, replace_empty_names)
			return {"ok": true, "data": remote_stats_response, "error": ""}
		return {"ok": false, "data": {}, "error": "Offline mock"}

	func fetch_player_cat_stats() -> Dictionary:
		cat_stats_fetch_count += 1
		await get_tree().process_frame
		if not remote_cat_stats_response.is_empty():
			var sm = get_tree().root.get_node_or_null("SaveManager")
			if sm != null and sm.has_method("apply_remote_cat_stats"):
				sm.apply_remote_cat_stats(remote_cat_stats_response)
			emit_signal("cat_stats_loaded", remote_cat_stats_response)
			return {"ok": true, "data": remote_cat_stats_response, "error": ""}
		return {"ok": false, "data": {}, "error": "Offline mock"}

	func sync_profile(display_name: String, cat_name: String) -> void:
		synced_profiles.append({"display_name": display_name, "cat_name": cat_name})

	func sync_wall_color(wall_color: String) -> void:
		synced_wall_colors.append(wall_color)

	func recover_account(code: String) -> Dictionary:
		await get_tree().process_frame
		if recover_responses.has(code):
			var resp: Dictionary = recover_responses[code]
			if bool(resp.get("ok", false)):
				recovery_code = str(resp.get("recovery_code", code))
				var sm = get_tree().root.get_node_or_null("SaveManager")
				if sm != null:
					if not str(resp.get("display_name", "")).is_empty():
						sm.save_username(str(resp.get("display_name", "")))
					if not str(resp.get("cat_name", "")).is_empty():
						sm.save_catname(str(resp.get("cat_name", "")))
			return resp
		return {"ok": false, "error": "Recovery code not found."}

	func begin_run(scenario_id: int, scenario_code: String, shop_cats: Array[String], is_random: bool = false) -> void:
		started_runs.append({
			"scenario_id": scenario_id,
			"scenario_code": scenario_code,
			"is_random": is_random,
			"shop_cats": shop_cats.duplicate(),
		})

	func log_action(day_num: int, phase: String, action_type: String, payload: Dictionary = {}) -> void:
		logged_actions.append({
			"day_num": day_num,
			"phase": phase,
			"action_type": action_type,
			"payload": payload.duplicate(true),
		})

	func record_day_house(day_num: int, summary: Dictionary) -> void:
		house_days.append({"day_num": day_num, "summary": summary.duplicate(true)})

	func record_day_shop(day_num: int, cats_bought: Array[String], tower_upgrades: int) -> void:
		shop_days.append({"day_num": day_num, "cats_bought": cats_bought.duplicate(), "tower_upgrades": tower_upgrades})

	func flush_now() -> void:
		flush_count += 1

	func finish_run(status: String, summary: Dictionary) -> void:
		finished_runs.append({"status": status, "summary": summary.duplicate(true)})

	func get_ready_share_url() -> String:
		return ready_share_url

	func ensure_run_share_url(_stats: RunStats = null, _won: bool = true) -> Dictionary:
		await get_tree().process_frame
		if not share_response.is_empty():
			return share_response
		if not ready_share_url.is_empty():
			return {"ok": true, "url": ready_share_url, "share_id": ready_share_url.get_file(), "error": ""}
		return {"ok": false, "url": "", "share_id": "", "error": "Mock offline"}

	func share_or_copy_run_url(url: String, title: String = "", share_text: String = "") -> String:
		shared_urls.append({"url": url, "title": title, "text": share_text})
		return share_mode_override

	func fetch_preset_leaderboard_data(scenario_id: int, _limit: int = 50) -> Dictionary:
		fetched_preset_boards.append(scenario_id)
		await get_tree().process_frame
		return {
			"scores": preset_leaderboard_responses.get(scenario_id, []),
			"streaks": preset_streak_responses.get(scenario_id, []),
		}

	func fetch_preset_leaderboard(scenario_id: int, _limit: int = 50) -> Array:
		var data: Dictionary = await fetch_preset_leaderboard_data(scenario_id, _limit)
		return data.get("scores", [])

	func fetch_custom_leaderboard_data(scenario_code: String, _limit: int = 50) -> Dictionary:
		fetched_custom_boards.append(scenario_code)
		await get_tree().process_frame
		return {
			"scores": custom_leaderboard_responses.get(scenario_code, []),
			"streaks": custom_streak_responses.get(scenario_code, []),
		}

	func fetch_custom_leaderboard(scenario_code: String, _limit: int = 50) -> Array:
		var data: Dictionary = await fetch_custom_leaderboard_data(scenario_code, _limit)
		return data.get("scores", [])

class TestSaveManager extends Node:
	signal stats_synced
	signal cat_stats_synced
	signal wall_color_changed(hex: String)

	var username: String = ""
	var catname: String = ""
	var manual_uploads: Array = []
	var uploaded_scores: Array = []
	var stats_data: Dictionary = {}
	var random_stats: Dictionary = {}
	var won_cats: Dictionary = {}
	var earned_badges: Dictionary = {}
	var cat_stats: Dictionary = {}
	var settings_data: Dictionary = {
		"meow_freq": 3.0,
		"master_volume": 1.0,
		"muted": false,
		"wall_color": GameConstants.DEFAULT_WALL_COLOR,
	}

	func reset() -> void:
		username = ""
		catname = ""
		manual_uploads.clear()
		uploaded_scores.clear()
		won_cats.clear()
		earned_badges.clear()
		cat_stats.clear()
		random_stats = {
			"current_streak": 0,
			"best_streak": 0,
			"fast_streak": 0,
			"best_fast_streak": 0,
			"fastest_clear": -1,
			"wins": 0,
			"losses": 0,
		}
		settings_data = {
			"meow_freq": 3.0,
			"master_volume": 1.0,
			"muted": false,
			"wall_color": GameConstants.DEFAULT_WALL_COLOR,
		}
		AudioServer.set_bus_mute(0, false)
		AudioServer.set_bus_volume_db(0, 0.0)
		stats_data = {}
		for i in range(12):
			stats_data[str(i)] = {
				"current_streak": 0,
				"best_streak": 0,
				"fast_streak": 0,
				"best_fast_streak": 0,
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

	func record_won_cats(cats_list: Array) -> void:
		var unique_names: Dictionary = {}
		for c in cats_list:
			if c != null and not str(c.name).is_empty():
				unique_names[str(c.name)] = true
		for cname in unique_names.keys():
			won_cats[cname] = int(won_cats.get(cname, 0)) + 1

	func get_won_cats() -> Dictionary:
		return won_cats

	func get_cat_win_count(cat_name: String) -> int:
		return int(won_cats.get(cat_name, 0))

	func has_won_with_cat(cat_name: String) -> bool:
		return get_cat_win_count(cat_name) > 0

	func record_earned_badges(badge_ids: Array) -> void:
		var unique_ids: Dictionary = {}
		for raw in badge_ids:
			var bid = str(raw).strip_edges().to_lower()
			if not bid.is_empty():
				unique_ids[bid] = true
		for bid in unique_ids.keys():
			earned_badges[bid] = int(earned_badges.get(bid, 0)) + 1

	func get_earned_badges() -> Dictionary:
		return earned_badges

	func get_badge_count(badge_id: String) -> int:
		return int(earned_badges.get(badge_id.strip_edges().to_lower(), 0))

	func get_discovered_badge_count() -> int:
		var count: int = 0
		for k in earned_badges.keys():
			if int(earned_badges[k]) > 0:
				count += 1
		return count

	func get_random_stats() -> Dictionary:
		return random_stats

	func get_random_current_streak() -> int:
		return int(random_stats.get("current_streak", 0))

	func get_random_best_streak() -> int:
		return int(random_stats.get("best_streak", 0))

	func update_random_after_game(player_won: bool, clear_time: int = 0, break_streak_only: bool = false) -> void:
		if break_streak_only:
			random_stats["current_streak"] = 0
			random_stats["fast_streak"] = 0
			return
		if player_won:
			random_stats["wins"] = int(random_stats.get("wins", 0)) + 1
			random_stats["current_streak"] = int(random_stats.get("current_streak", 0)) + 1
			if random_stats["current_streak"] > int(random_stats.get("best_streak", 0)):
				random_stats["best_streak"] = random_stats["current_streak"]
			if clear_time > 0 and clear_time <= 20:
				random_stats["fast_streak"] = int(random_stats.get("fast_streak", 0)) + 1
				if random_stats["fast_streak"] > int(random_stats.get("best_fast_streak", 0)):
					random_stats["best_fast_streak"] = random_stats["fast_streak"]
			else:
				random_stats["fast_streak"] = 0
			var prev_fast: int = int(random_stats.get("fastest_clear", -1))
			if clear_time > 0 and (prev_fast == -1 or clear_time < prev_fast):
				random_stats["fastest_clear"] = clear_time
		else:
			random_stats["losses"] = int(random_stats.get("losses", 0)) + 1
			random_stats["current_streak"] = 0
			random_stats["fast_streak"] = 0

	func get_overall_stats() -> Dictionary:
		var total_wins = 0
		var total_losses = 0
		var best_streak = 0
		var scenarios_cleared = 0
		var preset_ids = [0, 1, 2, 3, 4, 7, 8, 9, 10, 11]
		for sid in range(12):
			var st = get_stats_for_scenario(sid)
			if st == null:
				continue
			var w = int(st.get("wins", 0))
			var l = int(st.get("losses", 0))
			total_wins += w
			total_losses += l
			best_streak = max(best_streak, int(st.get("best_streak", 0)))
			if sid in preset_ids and w > 0:
				scenarios_cleared += 1
		var total_games = total_wins + total_losses
		var win_rate = int(round(float(total_wins) * 100.0 / float(total_games))) if total_games > 0 else -1
		return {
			"total_wins": total_wins,
			"total_losses": total_losses,
			"total_games": total_games,
			"win_rate": win_rate,
			"best_streak": best_streak,
			"scenarios_cleared": scenarios_cleared,
			"total_presets": preset_ids.size(),
		}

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

	func get_wall_color() -> String:
		return GameConstants.normalize_wall_color(str(settings_data.get("wall_color", GameConstants.DEFAULT_WALL_COLOR)))

	func get_wall_color_obj() -> Color:
		return Color.html(get_wall_color())

	func set_wall_color(value: Variant, sync_backend: bool = true) -> String:
		var raw_hex := ("#" + (value as Color).to_html(false).to_upper()) if value is Color else str(value)
		var norm := GameConstants.normalize_wall_color(raw_hex)
		var changed := str(settings_data.get("wall_color", "")) != norm
		settings_data["wall_color"] = norm
		if changed:
			emit_signal("wall_color_changed", norm)
		if sync_backend:
			sync_wall_color_to_backend()
		return norm

	func sync_wall_color_to_backend() -> void:
		var bc = get_tree().root.get_node_or_null("BackendClient")
		if bc != null and bc.has_method("sync_wall_color"):
			bc.sync_wall_color(get_wall_color())

	func get_stats_for_scenario(scenario_id: int):
		var key = str(scenario_id)
		return stats_data.get(key, null)

	func apply_remote_stats(data: Dictionary, replace_empty_names: bool = false) -> void:
		if data.is_empty():
			return
		var remote_scenarios = data.get("scenarios", null)
		if remote_scenarios is Dictionary:
			var updated: Dictionary = {}
			for i in range(12):
				var key = str(i)
				var raw = remote_scenarios.get(key, {})
				if raw is Dictionary:
					updated[key] = {
						"current_streak": int(raw.get("current_streak", 0)),
						"best_streak": int(raw.get("best_streak", 0)),
						"fast_streak": int(raw.get("fast_streak", 0)),
						"best_fast_streak": int(raw.get("best_fast_streak", 0)),
						"fastest_clear": int(raw.get("fastest_clear", -1)),
						"wins": int(raw.get("wins", 0)),
						"losses": int(raw.get("losses", 0)),
					}
				else:
					updated[key] = {
						"current_streak": 0,
						"best_streak": 0,
						"fast_streak": 0,
						"best_fast_streak": 0,
						"fastest_clear": -1,
						"wins": 0,
						"losses": 0,
					}
			stats_data = updated
		var remote_cats = data.get("won_cats", null)
		if remote_cats is Dictionary:
			won_cats = {}
			for k in remote_cats.keys():
				var cnt = int(remote_cats[k])
				if cnt > 0:
					won_cats[str(k)] = cnt
		var remote_random = data.get("random_stats", null)
		if remote_random is Dictionary:
			random_stats = {
				"wins": int(remote_random.get("wins", 0)),
				"losses": int(remote_random.get("losses", 0)),
				"current_streak": int(remote_random.get("current_streak", 0)),
				"best_streak": int(remote_random.get("best_streak", 0)),
				"fast_streak": int(remote_random.get("fast_streak", 0)),
				"best_fast_streak": int(remote_random.get("best_fast_streak", 0)),
				"fastest_clear": int(remote_random.get("fastest_clear", -1)),
			}
		var remote_badges = data.get("earned_badges", null)
		if remote_badges is Dictionary:
			earned_badges = {}
			for k in remote_badges.keys():
				var cnt = int(remote_badges[k])
				if cnt > 0:
					earned_badges[str(k).strip_edges().to_lower()] = cnt
		if data.has("display_name"):
			var ru = str(data.get("display_name", "")).strip_edges()
			if not ru.is_empty() or replace_empty_names:
				save_username(ru)
		if data.has("cat_name"):
			var rc = str(data.get("cat_name", "")).strip_edges()
			if not rc.is_empty() or replace_empty_names:
				save_catname(rc)
		if data.has("wall_color"):
			var rw = str(data.get("wall_color", "")).strip_edges()
			if GameConstants.is_valid_wall_color(rw):
				set_wall_color(rw, false)
		emit_signal("stats_synced")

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
			if clear_time > 0 and clear_time <= 20:
				scenario.fast_streak = int(scenario.get("fast_streak", 0)) + 1
				if scenario.fast_streak > int(scenario.get("best_fast_streak", 0)):
					scenario.best_fast_streak = scenario.fast_streak
			else:
				scenario.fast_streak = 0
			if scenario.fastest_clear == -1 or clear_time < scenario.fastest_clear:
				scenario.fastest_clear = clear_time
		else:
			scenario.current_streak = 0
			scenario.fast_streak = 0
			scenario.losses += 1
		if scenario.current_streak > scenario.best_streak:
			scenario.best_streak = scenario.current_streak

	func get_cat_stats() -> Dictionary:
		return cat_stats

	func apply_remote_cat_stats(data: Dictionary) -> void:
		if not (data is Dictionary) or data.is_empty():
			return
		cat_stats = data.duplicate(true)
		emit_signal("cat_stats_synced")

	func clear_cat_stats() -> void:
		cat_stats = {}
		emit_signal("cat_stats_synced")

	func sync_profile_to_backend() -> void:
		var bc = get_tree().root.get_node_or_null("BackendClient")
		if bc != null and bc.has_method("sync_profile"):
			bc.sync_profile(username, catname)

func _initialize() -> void:
	call_deferred("_run_all")

func _install_test_singletons() -> void:
	# Swap scripts on the existing autoload nodes (preserving global autoload pointers)
	# so tests never overwrite user://save_data.json or hit live backend endpoints.
	var existing_bc = root.get_node_or_null("BackendClient")
	if existing_bc != null:
		for child in existing_bc.get_children():
			existing_bc.remove_child(child)
			child.free()
		existing_bc.set_script(MockBackendClient)
		existing_bc.reset()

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
		"res://tests/test_simulator.gd",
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
