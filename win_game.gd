extends Node2D

const GameConstants = preload("res://game_constants.gd")

@export var cat_in_house: PackedScene
var run_stats

signal new_game


func format_duration(seconds: int) -> String:
	var clamped = max(0, seconds)
	return "%d:%02d" % [clamped / 60, clamped % 60]

func set_stats(stats: RunStats):
	$WinGameMeow.play()
	run_stats = stats
	visible = true 
	var str = "Days Left: %d\n" % (GameConstants.MAX_DAYS - run_stats.days)
	str += "Tower Size: %d\n" % run_stats.cat_tower_size
	str += "Cats: %d\n" % run_stats.cats.size()
	str += "Days Failed: %d\n" % run_stats.days_failed
	str += "Total Popularity: %d\n" % run_stats.total_popularity
	str += "Total Cash: %d\n" % run_stats.total_cash
	str += "Time: %s\n" % format_duration(run_stats.time_seconds)
	str += "Best Day (Pop): %d\n" % run_stats.best_pop_day
	str += "Best Day (Cash): %d\n" % run_stats.best_cash_day
	
	$RunStatsText.text = str

	run_stats.cats.sort_custom(_sort_cats_by_cost)
	var cats_grid = $CatsScroll/Cats
	for child in cats_grid.get_children():
		child.queue_free()
	
	for cat in run_stats.cats:
		var cat_node = cat_in_house.instantiate()
		cat_node.cat = cat
		cats_grid.add_child(cat_node)
		
	var username = SaveManager.get_username()
	if username:
		SaveManager.upload_score(username, run_stats)
	else:
		$NamePopup.visible = true
		$NamePopup/PartyCat.play()
		$NamePopup/PartyCat2.play()
	
	if run_stats.scenario == GameConstants.RANDOM_SCENARIO_ID:
		$CodeLabel.show()
		$CodeLabel/Label.text = run_stats.scenario_code
	else:
		$CodeLabel.hide()

func _sort_cats_by_cost(cat_a: Cat, cat_b: Cat):
	if cat_a.cost == cat_b.cost:
		return cat_a.name < cat_b.name
	else:
		return cat_a.cost < cat_b.cost 


func _on_new_game_button_pressed() -> void:
	emit_signal("new_game")


func _on_check_box_pressed() -> void:
	$NamePopup/GlareCat.show()
	$NamePopup/GlareCat.play()
	await get_tree().create_timer(4.0).timeout
	if not is_inside_tree():
		return
	$NamePopup/CheckBox.button_pressed = false
	$NamePopup/GlareCat.hide()


func _on_save_name_button_pressed() -> void:
	var username = $NamePopup/HumanName/TextEdit.text.strip_edges()
	var catname = $NamePopup/CatName/TextEdit.text.strip_edges()
	if not username.is_empty():
		SaveManager.save_username(username)
		if not catname.is_empty():
			SaveManager.save_catname(catname)
		$NamePopup.hide()
		SaveManager.upload_score(username, run_stats)


func _on_skip_button_pressed() -> void:
	$NamePopup.hide()


func _on_copy_button_pressed() -> void:
	DisplayServer.clipboard_set(run_stats.scenario_code)
