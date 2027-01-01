extends Node2D

const GameConstants = preload("res://game_constants.gd")

@export var house_scene: PackedScene
@export var shop_scene: PackedScene
@export var cats : Array[Cat] # Starting deck
@export var available_cat_types : Array[Cat] # Cats avaialable in shop.
@export var tree_size : int = 5
@export var popularity : int = 0
@export var cash : int = 0
@export var day : int = 1
@export var max_days : int = GameConstants.MAX_DAYS
@export var cat_resource_folder: String = "res://cats/"
var lost_last_day : bool

var run_stats : RunStats
var start_time : float

var current_scene = null
var _waiting_for_iou : bool = false
var _starting_deck_templates : Array[Cat] = []
var _current_scenario : int = 0
var _current_scenario_code : String = ""
var _current_is_random : bool = false
var _available_shop_cat_names : Array[String] = []
var _active_run_finished : bool = true
var _day_start_pop : int = 0
var _day_start_cash : int = 0
var _day_start_tower_size : int = 5
var _day_start_deck_size : int = 0
var _day_start_ms : int = 0
signal _iou_dismissed

func _ready():
	run_stats = RunStats.new()
	_starting_deck_templates = cats.duplicate()
	cats = _make_fresh_starting_deck()
	if has_node("WinGame") and $WinGame.has_signal("retry_scenario"):
		if not $WinGame.retry_scenario.is_connected(_on_win_game_retry_scenario):
			$WinGame.retry_scenario.connect(_on_win_game_retry_scenario)

func _make_fresh_starting_deck() -> Array[Cat]:
	var duplicated_cats: Array[Cat] = []
	for cat in _starting_deck_templates:
		if cat != null:
			duplicated_cats.append(cat.duplicate(true))
	return duplicated_cats

func _get_backend() -> Node:
	return get_node_or_null("/root/BackendClient")

func _collect_cat_names(cat_list: Array) -> Array[String]:
	var names: Array[String] = []
	for c in cat_list:
		if c != null:
			var cname: String = RunStats.get_canonical_cat_name(c)
			if not cname.is_empty():
				names.append(cname)
	return names

func _build_finish_summary(winning_stars: int = 0, badges_earned: Array[String] = [], won: bool = false) -> Dictionary:
	return {
		"days_played": day,
		"days_failed": run_stats.days_failed if run_stats != null else 0,
		"final_tower_size": tree_size,
		"final_deck": _collect_cat_names(cats),
		"badges_earned": badges_earned,
		"total_popularity": run_stats.total_popularity if run_stats != null else 0,
		"total_cash": run_stats.total_cash if run_stats != null else 0,
		"best_pop_day": run_stats.best_pop_day if run_stats != null else 0,
		"best_cash_day": run_stats.best_cash_day if run_stats != null else 0,
		"time_seconds": int(max(0.0, Time.get_unix_time_from_system() - start_time)),
		"winning_stars": winning_stars,
		"summary_data": run_stats.to_backend_summary_dict(won) if run_stats != null else {},
	}

func restart_current_run() -> void:
	var bc = _get_backend()
	if not _active_run_finished:
		if _current_is_random and SaveManager.has_method("update_random_after_game"):
			SaveManager.update_random_after_game(false, 0, true)
		if bc != null:
			bc.log_action(day, "run", "run_control", {"control": "restart"})
			bc.finish_run("restarted", _build_finish_summary(0))
	if current_scene and is_instance_valid(current_scene):
		var old_scene = current_scene
		current_scene = null
		if old_scene.get_parent() == self:
			remove_child(old_scene)
		old_scene.queue_free()
	$GameOver.hide()
	$WinGame.hide()
	$IOUScene.hide()
	_waiting_for_iou = false
	# Replaying the exact same rolled cats is no longer a fresh blind Random Scenario
	_current_is_random = false
	cats = _make_fresh_starting_deck()
	tree_size = 5
	popularity = 0
	cash = 0
	day = 1
	lost_last_day = false
	run_stats = RunStats.new()
	run_stats.scenario = _current_scenario
	run_stats.scenario_code = _current_scenario_code
	run_stats.is_random_scenario = false
	run_stats.shop_cats = _available_shop_cat_names.duplicate()
	start_time = Time.get_unix_time_from_system()
	_active_run_finished = false
	if bc != null:
		bc.begin_run(_current_scenario, _current_scenario_code, _available_shop_cat_names, false)
	load_house()

func _finalize_exit_to_scenarios() -> void:
	if _active_run_finished:
		return
	var bc = _get_backend()
	var scen_id: int = run_stats.scenario if run_stats != null else _current_scenario
	var counts_as_loss: bool = day >= GameConstants.MIN_LOSS_ON_EXIT_DAY
	if counts_as_loss:
		SaveManager.update_after_game(scen_id, false, 0)
		if _current_is_random and SaveManager.has_method("update_random_after_game"):
			SaveManager.update_random_after_game(false, 0)
		if bc != null:
			bc.log_action(day, "run", "run_control", {"control": "exit_to_scenarios"})
			bc.finish_run("lost", _build_finish_summary(0))
	else:
		if _current_is_random and SaveManager.has_method("update_random_after_game"):
			SaveManager.update_random_after_game(false, 0, true)
		if bc != null:
			bc.log_action(day, "run", "run_control", {"control": "exit_to_scenarios"})
			bc.finish_run("abandoned", _build_finish_summary(0))
	_active_run_finished = true

func return_to_scenarios() -> void:
	_finalize_exit_to_scenarios()
	if get_tree() != null and get_tree().current_scene != null:
		get_tree().reload_current_scene()

 
func load_house():
	if current_scene:
		current_scene.queue_free()
	_day_start_pop = popularity
	_day_start_cash = cash
	_day_start_tower_size = tree_size
	_day_start_deck_size = cats.size()
	_day_start_ms = Time.get_ticks_msec()
	current_scene = house_scene.instantiate()
	current_scene.cat_resources = cats.duplicate()
	current_scene.available_shop_cats = available_cat_types
	current_scene.cat_tower_size = tree_size
	current_scene.total_pop = popularity
	current_scene.total_cash = cash
	current_scene.run_stats = run_stats
	current_scene.day = day
	current_scene.connect("scene_ended", _on_house_switch_scene)
	current_scene.connect("win_game", win_game)
	current_scene.connect("restart_run", restart_current_run)
	current_scene.connect("return_to_scenarios", return_to_scenarios)
	add_child(current_scene)

func load_shop():
	if current_scene:
		current_scene.queue_free()
	current_scene = shop_scene.instantiate()
	current_scene.popularity = popularity
	current_scene.cash = cash
	current_scene.cat_tower_size = tree_size
	current_scene.current_cats = cats
	current_scene.available_cat_types = available_cat_types
	current_scene.day = day
	current_scene.connect("scene_ended", _on_shop_switch_scene) # Connect the signal.
	current_scene.connect("restart_run", restart_current_run)
	current_scene.connect("return_to_scenarios", return_to_scenarios)
	add_child(current_scene)

func _apply_house_permanent_removals() -> void:
	if current_scene and is_instance_valid(current_scene) and "permanently_replaced_cats" in current_scene:
		for old_cat in current_scene.permanently_replaced_cats:
			var new_cat = current_scene.permanently_replaced_cats[old_cat]
			var idx: int = cats.find(old_cat)
			if idx != -1 and new_cat is Cat:
				cats[idx] = new_cat
		current_scene.permanently_replaced_cats.clear()
	if current_scene and is_instance_valid(current_scene) and "permanently_removed_cats" in current_scene:
		for removed_cat in current_scene.permanently_removed_cats:
			cats.erase(removed_cat)
		current_scene.permanently_removed_cats.clear()

func win_game():
	_apply_house_permanent_removals()
	var win_pop: int = 0
	var win_cash: int = 0
	var win_stars: int = GameConstants.STARS_TO_WIN
	var win_admitted: int = 0
	var win_noise: int = 0
	if current_scene and is_instance_valid(current_scene):
		if current_scene.has_method("get_winning_day_score"):
			var ws: Dictionary = current_scene.get_winning_day_score()
			win_pop = int(ws.get("pop", 0))
			win_cash = int(ws.get("cash", 0))
		if "cats_inside" in current_scene:
			var counted_stars: int = 0
			var win_star_cats: Array[Cat] = []
			for c in current_scene.cats_inside:
				if c != null and c.star:
					counted_stars += 1
					win_star_cats.append(c)
			win_admitted = current_scene.cats_inside.size()
			if counted_stars >= GameConstants.STARS_TO_WIN:
				win_stars = counted_stars
			run_stats.winning_board_cats = win_star_cats
		if "trouble" in current_scene:
			win_noise = int(current_scene.trouble)
		var old_win_scene = current_scene
		current_scene = null
		if old_win_scene.get_parent() == self:
			remove_child(old_win_scene)
		old_win_scene.queue_free()
	run_stats.record_day_house(day, win_pop, win_cash, false, true, "")
	run_stats.total_popularity += win_pop
	run_stats.total_cash += win_cash
	run_stats.best_pop_day = max(run_stats.best_pop_day, win_pop)
	run_stats.best_cash_day = max(run_stats.best_cash_day, win_cash)
	run_stats.days = day
	run_stats.cats = cats
	run_stats.time_seconds = int(Time.get_unix_time_from_system() - start_time)
	run_stats.cat_tower_size = tree_size
	if run_stats.winning_stars < win_stars:
		run_stats.winning_stars = win_stars
	var prev_st = SaveManager.get_stats_for_scenario(run_stats.scenario)
	var was_mastered: bool = GameConstants.is_scenario_mastered(prev_st)
	var was_gold_mastered: bool = GameConstants.is_scenario_gold_mastered(prev_st)

	SaveManager.update_after_game(run_stats.scenario, true, day)
	if _current_is_random and SaveManager.has_method("update_random_after_game"):
		SaveManager.update_random_after_game(true, day)

	var after_st = SaveManager.get_stats_for_scenario(run_stats.scenario)
	var now_mastered: bool = GameConstants.is_scenario_mastered(after_st)
	var now_gold_mastered: bool = GameConstants.is_scenario_gold_mastered(after_st)
	run_stats.first_gold_starred = (not was_gold_mastered) and now_gold_mastered
	run_stats.first_mastered = (not was_mastered) and now_mastered and (not run_stats.first_gold_starred)
	run_stats.scenario_win_streak = int(after_st.get("current_streak", 1)) if after_st != null else 1
	run_stats.scenario_best_streak = int(after_st.get("best_streak", run_stats.scenario_win_streak)) if after_st != null else run_stats.scenario_win_streak
	run_stats.scenario_fast_streak = int(after_st.get("fast_streak", 0)) if after_st != null else 0

	run_stats.is_random_scenario = _current_is_random
	if _current_is_random and SaveManager.has_method("get_random_current_streak"):
		run_stats.random_win_streak = SaveManager.get_random_current_streak()
		run_stats.random_best_streak = SaveManager.get_random_best_streak() if SaveManager.has_method("get_random_best_streak") else run_stats.random_win_streak
	else:
		run_stats.random_win_streak = 0
		run_stats.random_best_streak = 0

	var earned_badges: Array[String] = run_stats.get_all_earned_badge_ids(true)
	SaveManager.record_won_cats(cats)
	SaveManager.record_earned_badges(earned_badges)

	_active_run_finished = true
	var bc = _get_backend()
	if bc != null:
		bc.record_day_house(day, {
			"starting_pop": _day_start_pop,
			"starting_cash": _day_start_cash,
			"starting_tower_size": _day_start_tower_size,
			"starting_deck_size": _day_start_deck_size,
			"pop_earned": win_pop,
			"cash_earned": win_cash,
			"busted": false,
			"bust_reason": "",
			"won": true,
			"stars_in_house": win_stars,
			"cats_admitted": win_admitted,
			"final_noise": win_noise,
			"iou_type": "",
			"iou_penalty": 0,
			"duration_ms": max(0, Time.get_ticks_msec() - _day_start_ms),
		})
		bc.finish_run("won", _build_finish_summary(win_stars, earned_badges, true))

	$WinGame.set_stats(run_stats)
	
func _on_house_switch_scene(lost: bool):
	_apply_house_permanent_removals()
	if lost:
		run_stats.days_failed += 1 
		lost_last_day = true
	else:
		lost_last_day = false
	cash = current_scene.total_cash
	popularity = current_scene.total_pop
	
	var day_scored_pop: int = current_scene.scored_pop
	var day_scored_cash: int = current_scene.scored_cash
	var house_overflow: bool = bool(current_scene.house_full) if ("house_full" in current_scene) else false
	var house_bamboozled: bool = bool(current_scene.bamboozled_bust) if ("bamboozled_bust" in current_scene) else false
	var house_salvaged_cat: Cat = current_scene.salvaged_cat if ("salvaged_cat" in current_scene and current_scene.salvaged_cat is Cat) else null
	var house_noise: int = int(current_scene.trouble) if ("trouble" in current_scene) else 0
	var house_admitted: int = current_scene.cats_inside.size() if ("cats_inside" in current_scene) else 0
	var house_stars: int = 0
	if "cats_inside" in current_scene:
		for c in current_scene.cats_inside:
			if c != null and c.star:
				house_stars += 1
	var bust_reason: String = "overflow" if house_overflow else ("bamboozled" if house_bamboozled else ("noise" if lost else ""))
	var backend_bust_reason: String = bust_reason

	run_stats.total_popularity += day_scored_pop
	run_stats.total_cash += day_scored_cash
	run_stats.best_pop_day = max(run_stats.best_pop_day, day_scored_pop)
	run_stats.best_cash_day = max(run_stats.best_cash_day, day_scored_cash)
	var iou_type: String = ""
	var iou_penalty: int = 0
	if cash < 0:
		iou_type = "cash"
		iou_penalty = GameConstants.get_cash_iou_penalty(cash)
	elif popularity < 0:
		iou_type = "pop"
		iou_penalty = GameConstants.IOU_PENALTY
	run_stats.record_day_house(day, day_scored_pop, day_scored_cash, lost, false, iou_type, iou_penalty, bust_reason, house_salvaged_cat)

	var bc = _get_backend()
	if bc != null:
		bc.record_day_house(day, {
			"starting_pop": _day_start_pop,
			"starting_cash": _day_start_cash,
			"starting_tower_size": _day_start_tower_size,
			"starting_deck_size": _day_start_deck_size,
			"pop_earned": day_scored_pop,
			"cash_earned": day_scored_cash,
			"busted": lost,
			"bust_reason": backend_bust_reason,
			"salvaged_cat": RunStats.get_canonical_cat_name(house_salvaged_cat) if house_salvaged_cat != null else "",
			"won": false,
			"stars_in_house": house_stars,
			"cats_admitted": house_admitted,
			"final_noise": house_noise,
			"iou_type": iou_type,
			"iou_penalty": iou_penalty,
			"duration_ms": max(0, Time.get_ticks_msec() - _day_start_ms),
		})
	
	if cash < 0:
		var old_cash_scene = current_scene
		current_scene = null
		if old_cash_scene and is_instance_valid(old_cash_scene):
			if old_cash_scene.get_parent() == self:
				remove_child(old_cash_scene)
			old_cash_scene.queue_free()
		$IOUScene.set_penalty(true, popularity, cash, iou_penalty, day, day >= max_days)
		$IOUScene.show()
		await _wait_for_iou_or_timeout(5.0)
		if not is_inside_tree():
			return
		$IOUScene.hide()
		popularity = max(popularity - iou_penalty, 0)
		cash = 0
	elif popularity < 0:
		var old_pop_scene = current_scene
		current_scene = null
		if old_pop_scene and is_instance_valid(old_pop_scene):
			if old_pop_scene.get_parent() == self:
				remove_child(old_pop_scene)
			old_pop_scene.queue_free()
		$IOUScene.set_penalty(false, popularity, cash, iou_penalty, day, day >= max_days)
		$IOUScene.show()
		await _wait_for_iou_or_timeout(5.0)
		if not is_inside_tree():
			return
		$IOUScene.hide()
		cash = max(cash - iou_penalty, 0)
		popularity = 0
	
	if day < max_days:
		load_shop()
	else:
		if current_scene and is_instance_valid(current_scene):
			var old_go_scene = current_scene
			current_scene = null
			if old_go_scene.get_parent() == self:
				remove_child(old_go_scene)
			old_go_scene.queue_free()
		run_stats.days = day
		run_stats.cats = cats
		run_stats.cat_tower_size = tree_size
		run_stats.time_seconds = int(Time.get_unix_time_from_system() - start_time)
		_active_run_finished = true
		var loss_badges: Array[String] = run_stats.get_all_earned_badge_ids(false)
		if bc != null:
			bc.finish_run("lost", _build_finish_summary(0, loss_badges))
		$GameOver.set_stats(run_stats)
		SaveManager.update_after_game(run_stats.scenario, false, 0)
		if _current_is_random and SaveManager.has_method("update_random_after_game"):
			SaveManager.update_random_after_game(false, 0)
		SaveManager.record_earned_badges(loss_badges)
	
func _on_shop_switch_scene():
	if current_scene and is_instance_valid(current_scene) and current_scene.has_method("get_purchased_summary"):
		var summary: Dictionary = current_scene.get_purchased_summary()
		var bought_cats: Array = summary.get("cats", [])
		var upgrades: int = int(summary.get("tower_upgrades", 0))
		run_stats.record_day_shop(day, bought_cats, upgrades)
		var bc = _get_backend()
		if bc != null:
			bc.record_day_shop(day, _collect_cat_names(bought_cats), upgrades)
			bc.flush_now()
	cash = current_scene.cash
	popularity = current_scene.popularity
	tree_size = current_scene.cat_tower_size
	day += 1
	load_house()


func _on_start_game_start_game(cats: Variant) -> void:
	available_cat_types = cats
	_available_shop_cat_names = _collect_cat_names(available_cat_types)
	_current_scenario = $StartGame.selected_scenario
	_current_scenario_code = $StartGame.selected_scenario_code
	_current_is_random = (_current_scenario == GameConstants.CUSTOM_SCENARIO_ID and bool($StartGame.selected_is_random))
	run_stats.scenario = _current_scenario
	run_stats.scenario_code = _current_scenario_code
	run_stats.is_random_scenario = _current_is_random
	run_stats.shop_cats = _available_shop_cat_names.duplicate()
	$StartGame.queue_free()
	start_time = Time.get_unix_time_from_system()
	_active_run_finished = false
	var bc = _get_backend()
	if bc != null:
		bc.begin_run(_current_scenario, _current_scenario_code, _available_shop_cat_names, _current_is_random)
	load_house()


func _dismiss_iou() -> void:
	if _waiting_for_iou:
		_waiting_for_iou = false
		_iou_dismissed.emit()

func _wait_for_iou_or_timeout(seconds: float = 5.0) -> void:
	_waiting_for_iou = true
	var btn: Button = $IOUScene.get_node_or_null("Button")
	if btn and not btn.pressed.is_connected(_dismiss_iou):
		btn.pressed.connect(_dismiss_iou, CONNECT_ONE_SHOT)
	var uses_scene_countdown: bool = $IOUScene.has_method("start_countdown") and $IOUScene.has_signal("countdown_finished")
	if uses_scene_countdown:
		if not $IOUScene.countdown_finished.is_connected(_dismiss_iou):
			$IOUScene.countdown_finished.connect(_dismiss_iou, CONNECT_ONE_SHOT)
		$IOUScene.start_countdown(seconds)
	else:
		get_tree().create_timer(seconds).timeout.connect(_dismiss_iou)
	await _iou_dismissed
	if uses_scene_countdown:
		if $IOUScene.has_method("stop_countdown"):
			$IOUScene.stop_countdown()
		if $IOUScene.countdown_finished.is_connected(_dismiss_iou):
			$IOUScene.countdown_finished.disconnect(_dismiss_iou)
	if btn and btn.pressed.is_connected(_dismiss_iou):
		btn.pressed.disconnect(_dismiss_iou)

func _unhandled_input(event: InputEvent) -> void:
	if _waiting_for_iou and (event.is_action_pressed("open_door") or event.is_action_pressed("end_day")):
		_dismiss_iou()
		get_viewport().set_input_as_handled()

func _on_win_game_new_game() -> void:
	get_tree().reload_current_scene()

func _on_win_game_retry_scenario() -> void:
	restart_current_run()

func _on_game_over_new_game() -> void:
	return_to_scenarios()

func _on_game_over_retry_scenario() -> void:
	restart_current_run()
