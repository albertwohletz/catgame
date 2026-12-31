extends Node

const GameConstants = preload("res://game_constants.gd")

# The path to our save file. "user://" is a special Godot path that points to the
# application's data folder on the user's computer, which is the correct place for save files.
const SAVE_PATH = "user://save_data.json"
const SETTINGS_PATH = "user://settings.json"
const CATALOGUE_PATH = "user://catalogue.json"
const BADGES_PATH = "user://badges.json"
const RANDOM_STATS_PATH = "user://random_stats.json"
const CAT_STATS_PATH = "user://cat_stats.json"
const NAME_PATH = "user://name.text"
const CAT_PATH = "user://cat.text"

signal stats_synced
signal cat_stats_synced
signal wall_color_changed(hex: String)

var username = ""
var won_cats: Dictionary = {}
var earned_badges: Dictionary = {}
var cat_stats: Dictionary = {}
var random_stats: Dictionary = {
	"current_streak": 0,
	"best_streak": 0,
	"fast_streak": 0,
	"best_fast_streak": 0,
	"fastest_clear": -1,
	"wins": 0,
	"losses": 0,
}
var settings_data: Dictionary = {
	"meow_freq": 3.0,
	"master_volume": 1.0,
	"muted": false,
	"wall_color": GameConstants.DEFAULT_WALL_COLOR,
}

# This dictionary will hold all our stats data in memory while the game is running.
# We will initialize it with a default structure.
var stats_data = {
	"0": {
		"current_streak": 0,
		"best_streak": 0,
		"fastest_clear": -1,
		"wins": 0,
		"losses": 0,
	},
	"1": {
		"current_streak": 0,
		"best_streak": 0,
		"fastest_clear": -1,
		"wins": 0,
		"losses": 0,
	},
	"2": {
		"current_streak": 0,
		"best_streak": 0,
		"fastest_clear": -1,
		"wins": 0,
		"losses": 0,
	},
	"3": {
		"current_streak": 0,
		"best_streak": 0,
		"fastest_clear": -1,
		"wins": 0,
		"losses": 0,
	},
	"4": {
		"current_streak": 0,
		"best_streak": 0,
		"fastest_clear": -1,
		"wins": 0,
		"losses": 0,
	},  "5": {
		"current_streak": 0,
		"best_streak": 0,
		"fastest_clear": -1,
		"wins": 0,
		"losses": 0,
	},
	"6": {
		"current_streak": 0,
		"best_streak": 0,
		"fastest_clear": -1,
		"wins": 0,
		"losses": 0,
	},
	"7": {
		"current_streak": 0,
		"best_streak": 0,
		"fastest_clear": -1,
		"wins": 0,
		"losses": 0,
	},
	"8": {
		"current_streak": 0,
		"best_streak": 0,
		"fastest_clear": -1,
		"wins": 0,
		"losses": 0,
	},
	"9": {
		"current_streak": 0,
		"best_streak": 0,
		"fastest_clear": -1,
		"wins": 0,
		"losses": 0,
	},
	"10": {
		"current_streak": 0,
		"best_streak": 0,
		"fastest_clear": -1,
		"wins": 0,
		"losses": 0,
	},
	"11": {
		"current_streak": 0,
		"best_streak": 0,
		"fastest_clear": -1,
		"wins": 0,
		"losses": 0,
	},
}

func _default_scenario_stats() -> Dictionary:
	return {
		"current_streak": 0,
		"best_streak": 0,
		"fast_streak": 0,
		"best_fast_streak": 0,
		"fastest_clear": -1,
		"wins": 0,
		"losses": 0,
	}

func _ensure_all_scenario_keys() -> void:
	for i in range(GameConstants.MAX_SCENARIO_ID + 1):
		var key = str(i)
		if not stats_data.has(key):
			stats_data[key] = _default_scenario_stats()
		else:
			if not stats_data[key].has("fast_streak"):
				stats_data[key]["fast_streak"] = 0
			if not stats_data[key].has("best_fast_streak"):
				stats_data[key]["best_fast_streak"] = 0

func _ready():
	load_stats()
	load_settings()
	load_catalogue()
	load_badges()
	load_random_stats()
	load_cat_stats()

func load_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		var file = FileAccess.open(SETTINGS_PATH, FileAccess.READ)
		if file != null:
			var parsed = JSON.parse_string(file.get_as_text())
			file.close()
			if parsed is Dictionary:
				if parsed.has("meow_freq"):
					settings_data["meow_freq"] = clampf(float(parsed["meow_freq"]), 0.0, 10.0)
				if parsed.has("master_volume"):
					settings_data["master_volume"] = clampf(float(parsed["master_volume"]), 0.0, 1.0)
				if parsed.has("muted"):
					settings_data["muted"] = bool(parsed["muted"])
				if parsed.has("wall_color"):
					settings_data["wall_color"] = GameConstants.normalize_wall_color(str(parsed["wall_color"]))
	apply_audio_settings()

func save_settings() -> void:
	var file = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(settings_data, "\t"))
	file.close()

func apply_audio_settings() -> void:
	var vol: float = clampf(float(settings_data.get("master_volume", 1.0)), 0.0, 1.0)
	var muted: bool = bool(settings_data.get("muted", false))
	if muted or vol <= 0.001:
		AudioServer.set_bus_mute(0, true)
	else:
		AudioServer.set_bus_mute(0, false)
		AudioServer.set_bus_volume_db(0, linear_to_db(vol))

func get_meow_freq() -> float:
	return clampf(float(settings_data.get("meow_freq", 3.0)), 0.0, 10.0)

func set_meow_freq(value: float) -> void:
	settings_data["meow_freq"] = clampf(value, 0.0, 10.0)
	save_settings()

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
	apply_audio_settings()
	save_settings()

func is_audio_muted() -> bool:
	return bool(settings_data.get("muted", false)) or AudioServer.is_bus_mute(0)

func set_audio_muted(muted: bool) -> void:
	settings_data["muted"] = muted
	if not muted and float(settings_data.get("master_volume", 1.0)) <= 0.001:
		settings_data["master_volume"] = 0.75
	apply_audio_settings()
	save_settings()

func get_wall_color() -> String:
	return GameConstants.normalize_wall_color(str(settings_data.get("wall_color", GameConstants.DEFAULT_WALL_COLOR)))

func get_wall_color_obj() -> Color:
	return Color.html(get_wall_color())

func set_wall_color(value: Variant, sync_backend: bool = true) -> String:
	var raw_hex := ""
	if value is Color:
		raw_hex = "#" + (value as Color).to_html(false).to_upper()
	else:
		raw_hex = str(value)
	var normalized := GameConstants.normalize_wall_color(raw_hex)
	var changed := str(settings_data.get("wall_color", "")) != normalized
	settings_data["wall_color"] = normalized
	save_settings()
	if changed:
		emit_signal("wall_color_changed", normalized)
	if sync_backend:
		sync_wall_color_to_backend()
	return normalized

func sync_wall_color_to_backend() -> void:
	var bc = get_node_or_null("/root/BackendClient")
	if bc != null and bc.has_method("sync_wall_color"):
		bc.sync_wall_color(get_wall_color())

func get_username():
	if not FileAccess.file_exists(NAME_PATH):
		return ""

	var file = FileAccess.open(NAME_PATH, FileAccess.READ)
	if file == null:
		print("Error opening stats file for reading: ", FileAccess.get_open_error())
		return ""
		
	var username = file.get_as_text()
	file.close() # Close the file as we are done with it.
	
	return username
	
func get_catname() -> String:
	if not FileAccess.file_exists(CAT_PATH):
		return ""
	var file = FileAccess.open(CAT_PATH, FileAccess.READ)
	if file == null:
		return ""
	var cname = file.get_as_text()
	file.close()
	return cname

func save_catname(catname: String):
	# Open the file for writing. This will create the file if it doesn't exist.
	var file = FileAccess.open(CAT_PATH, FileAccess.WRITE)
	if file == null:
		print("Error opening stats file for writing: ", FileAccess.get_open_error())
		return

	# Store the string in the file.
	file.store_string(catname)
	
	# Close the file to ensure the data is written to disk.
	file.close()

func save_username(username : String):
	# Open the file for writing. This will create the file if it doesn't exist.
	var file = FileAccess.open(NAME_PATH, FileAccess.WRITE)
	if file == null:
		print("Error opening stats file for writing: ", FileAccess.get_open_error())
		return

	# Store the string in the file.
	file.store_string(username)
	
	# Close the file to ensure the data is written to disk.
	file.close()

func load_catalogue() -> void:
	if not FileAccess.file_exists(CATALOGUE_PATH):
		won_cats = {}
		return
	var file = FileAccess.open(CATALOGUE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		won_cats = {}
		for k in parsed.keys():
			won_cats[str(k)] = int(parsed[k])

func save_catalogue() -> void:
	var file = FileAccess.open(CATALOGUE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(won_cats, "\t"))
	file.close()

func record_won_cats(cats_list: Array) -> void:
	var unique_names: Dictionary = {}
	for c in cats_list:
		if c != null and not str(c.name).is_empty():
			unique_names[str(c.name)] = true
	if unique_names.is_empty():
		return
	for cname in unique_names.keys():
		won_cats[cname] = int(won_cats.get(cname, 0)) + 1
	save_catalogue()

func get_won_cats() -> Dictionary:
	return won_cats

func get_cat_win_count(cat_name: String) -> int:
	return int(won_cats.get(cat_name, 0))

func has_won_with_cat(cat_name: String) -> bool:
	return get_cat_win_count(cat_name) > 0

func load_badges() -> void:
	if not FileAccess.file_exists(BADGES_PATH):
		earned_badges = {}
		return
	var file = FileAccess.open(BADGES_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		earned_badges = {}
		for k in parsed.keys():
			var cnt = int(parsed[k])
			if cnt > 0:
				earned_badges[str(k).strip_edges().to_lower()] = cnt

func save_badges() -> void:
	var file = FileAccess.open(BADGES_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(earned_badges, "\t"))
	file.close()

func record_earned_badges(badge_ids: Array) -> void:
	var unique_ids: Dictionary = {}
	for raw in badge_ids:
		var bid = str(raw).strip_edges().to_lower()
		if not bid.is_empty():
			unique_ids[bid] = true
	if unique_ids.is_empty():
		return
	for bid in unique_ids.keys():
		earned_badges[bid] = int(earned_badges.get(bid, 0)) + 1
	save_badges()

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

func load_random_stats() -> void:
	random_stats = _default_scenario_stats()
	if not FileAccess.file_exists(RANDOM_STATS_PATH):
		return
	var file = FileAccess.open(RANDOM_STATS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		random_stats = {
			"wins": int(parsed.get("wins", 0)),
			"losses": int(parsed.get("losses", 0)),
			"current_streak": int(parsed.get("current_streak", 0)),
			"best_streak": int(parsed.get("best_streak", 0)),
			"fast_streak": int(parsed.get("fast_streak", 0)),
			"best_fast_streak": int(parsed.get("best_fast_streak", 0)),
			"fastest_clear": int(parsed.get("fastest_clear", -1)),
		}

func save_random_stats() -> void:
	var file = FileAccess.open(RANDOM_STATS_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(random_stats, "\t"))
	file.close()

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
		save_random_stats()
		return
	if player_won:
		random_stats["wins"] = int(random_stats.get("wins", 0)) + 1
		random_stats["current_streak"] = int(random_stats.get("current_streak", 0)) + 1
		if random_stats["current_streak"] > int(random_stats.get("best_streak", 0)):
			random_stats["best_streak"] = random_stats["current_streak"]
		if clear_time > 0 and clear_time <= GameConstants.STAR_MASTERY_MAX_DAYS:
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
	save_random_stats()

func get_overall_stats() -> Dictionary:
	var total_wins = 0
	var total_losses = 0
	var best_streak = 0
	var scenarios_cleared = 0
	for sid in range(GameConstants.MAX_SCENARIO_ID + 1):
		var st = get_stats_for_scenario(sid)
		if st == null:
			continue
		var w = int(st.get("wins", 0))
		var l = int(st.get("losses", 0))
		total_wins += w
		total_losses += l
		best_streak = max(best_streak, int(st.get("best_streak", 0)))
		if sid in GameConstants.PRESET_SCENARIO_IDS and w > 0:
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
		"total_presets": GameConstants.PRESET_SCENARIO_IDS.size(),
	}

# Function to load stats from the file.
func load_stats():
	# First, check if the file exists. If not, there's nothing to load.
	# The game will just use the default 'stats_data' we defined above.
	if not FileAccess.file_exists(SAVE_PATH):
		print("No save file found. Using default stats.")
		return # Exit the function

	# Open the file for reading.
	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		print("Error opening stats file for reading: ", FileAccess.get_open_error())
		return

	# Read the file's content as text.
	var json_data = file.get_as_text()
	file.close() # Close the file as we are done with it.

	# Parse the JSON string into a Godot variant (which will be a Dictionary).
	var parse_result = JSON.parse_string(json_data)

	# If parsing fails, 'parse_result' will be null. This can happen if the save file is corrupt.
	if parse_result == null:
		print("Error parsing stats file (might be corrupt). Using default stats.")
		return

	# If successful, overwrite our in-memory dictionary with the loaded data.
	stats_data = parse_result
	_ensure_all_scenario_keys()
	print("Stats loaded successfully.", stats_data)


# Function to save the current 'stats_data' dictionary to the file.
func save_stats():
	# Open the file for writing. This will create the file if it doesn't exist.
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		print("Error opening stats file for writing: ", FileAccess.get_open_error())
		return
	
	for scenario_id in stats_data:
		var scenario = stats_data[scenario_id]
		scenario.current_streak = int(scenario.current_streak)
		scenario.best_streak = int(scenario.best_streak)
		scenario.fast_streak = int(scenario.get("fast_streak", 0))
		scenario.best_fast_streak = int(scenario.get("best_fast_streak", 0))
		scenario.fastest_clear = int(scenario.fastest_clear)
		scenario.wins = int(scenario.wins)
		scenario.losses = int(scenario.losses)
	
	# Convert our Godot dictionary into a JSON string. The "\t" makes it "pretty"
	# (indented and human-readable), which is great for debugging.
	var json_string = JSON.stringify(stats_data, "\t")
	
	print("saving ", json_string)
	# Store the string in the file.
	file.store_string(json_string)
	
	# Close the file to ensure the data is written to disk.
	file.close()
	
# A generic function to get the full dictionary of stats for a specific scenario.
# Returns null if the scenario doesn't exist.
# Example: var data = StatsManager.get_stats_for_scenario("scenario_1")
func get_stats_for_scenario(scenario_id: int):
	var scenario_key = str(scenario_id)
	if not stats_data.has(scenario_key) and scenario_id >= 0 and scenario_id <= GameConstants.MAX_SCENARIO_ID:
		stats_data[scenario_key] = _default_scenario_stats()
	if stats_data.has(scenario_key):
		return stats_data[scenario_key]
	return null

func get_max_unlocked_scenario() -> int:
	for i in range(6):
		var key = str(i)
		if not stats_data.has(key) or stats_data[key]["wins"] == 0:
			return i
	return 5

# A generic function to update the stats for a scenario after a game ends.
# This is where you would put your game logic.
# Example: StatsManager.update_after_game("scenario_1", true, 125.5)
func update_after_game(scenario_id: int, player_won: bool, clear_time: int):
	print("updating ", scenario_id, player_won, clear_time)
	var scenario_key = str(scenario_id)
	if not stats_data.has(scenario_key) and scenario_id >= 0 and scenario_id <= GameConstants.MAX_SCENARIO_ID:
		stats_data[scenario_key] = _default_scenario_stats()
	if not stats_data.has(scenario_key):
		print("Error: Tried to update non-existent scenario: ", scenario_key)
		return

	var scenario = stats_data[scenario_key]

	# Update current streak
	if player_won:
		scenario.current_streak += 1
		scenario.wins += 1
		if clear_time > 0 and clear_time <= GameConstants.STAR_MASTERY_MAX_DAYS:
			scenario.fast_streak = int(scenario.get("fast_streak", 0)) + 1
			if scenario.fast_streak > int(scenario.get("best_fast_streak", 0)):
				scenario.best_fast_streak = scenario.fast_streak
		else:
			scenario.fast_streak = 0
	else:
		scenario.current_streak = 0
		scenario.fast_streak = 0
		scenario.losses += 1
		

	# Update best streak
	if scenario.current_streak > scenario.best_streak:
		scenario.best_streak = scenario.current_streak
	
	# Update fastest clear time if the player won
	if player_won:
		# Check if there's no time set yet, or if the new time is better (lower).
		if scenario.fastest_clear == -1 or clear_time < scenario.fastest_clear:
			scenario.fastest_clear = clear_time

	# IMPORTANT: After changing the data, we must save it to disk.
	save_stats()


func apply_remote_stats(data: Dictionary, replace_empty_names: bool = false) -> void:
	if data.is_empty():
		return

	var remote_scenarios = data.get("scenarios", null)
	if remote_scenarios is Dictionary:
		var updated_stats: Dictionary = {}
		for sid in range(GameConstants.MAX_SCENARIO_ID + 1):
			var key = str(sid)
			var raw = remote_scenarios.get(key, {})
			if raw is Dictionary:
				updated_stats[key] = {
					"wins": int(raw.get("wins", 0)),
					"losses": int(raw.get("losses", 0)),
					"current_streak": int(raw.get("current_streak", 0)),
					"best_streak": int(raw.get("best_streak", 0)),
					"fast_streak": int(raw.get("fast_streak", 0)),
					"best_fast_streak": int(raw.get("best_fast_streak", 0)),
					"fastest_clear": int(raw.get("fastest_clear", -1)),
				}
			else:
				updated_stats[key] = _default_scenario_stats()
		stats_data = updated_stats
		_ensure_all_scenario_keys()
		save_stats()

	var remote_cats = data.get("won_cats", null)
	if remote_cats is Dictionary:
		var updated_cats: Dictionary = {}
		for k in remote_cats.keys():
			var cnt = int(remote_cats[k])
			if cnt > 0:
				updated_cats[str(k)] = cnt
		won_cats = updated_cats
		save_catalogue()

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
		save_random_stats()

	var remote_badges = data.get("earned_badges", null)
	if remote_badges is Dictionary:
		var updated_badges: Dictionary = {}
		for k in remote_badges.keys():
			var cnt = int(remote_badges[k])
			if cnt > 0:
				updated_badges[str(k).strip_edges().to_lower()] = cnt
		earned_badges = updated_badges
		save_badges()

	if data.has("display_name"):
		var remote_user = str(data.get("display_name", "")).strip_edges()
		if not remote_user.is_empty() or replace_empty_names:
			save_username(remote_user)
	if data.has("cat_name"):
		var remote_cat = str(data.get("cat_name", "")).strip_edges()
		if not remote_cat.is_empty() or replace_empty_names:
			save_catname(remote_cat)
	if data.has("wall_color"):
		var remote_wall = str(data.get("wall_color", "")).strip_edges()
		if GameConstants.is_valid_wall_color(remote_wall):
			set_wall_color(remote_wall, false)

	emit_signal("stats_synced")


func load_cat_stats() -> void:
	cat_stats = {}
	if not FileAccess.file_exists(CAT_STATS_PATH):
		return
	var file = FileAccess.open(CAT_STATS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		cat_stats = parsed


func save_cat_stats() -> void:
	var file = FileAccess.open(CAT_STATS_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(cat_stats, "\t"))
	file.close()


func get_cat_stats() -> Dictionary:
	return cat_stats


func apply_remote_cat_stats(data: Dictionary) -> void:
	if not (data is Dictionary) or data.is_empty():
		return
	cat_stats = data.duplicate(true)
	save_cat_stats()
	emit_signal("cat_stats_synced")


func clear_cat_stats() -> void:
	cat_stats = {}
	save_cat_stats()
	emit_signal("cat_stats_synced")


func sync_profile_to_backend() -> void:
	var bc = get_node_or_null("/root/BackendClient")
	if bc != null and bc.has_method("sync_profile"):
		bc.sync_profile(get_username(), get_catname())
