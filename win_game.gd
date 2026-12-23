extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const CatInHouseScript = preload("res://cat_in_house.gd")

@export var cat_in_house: PackedScene
var run_stats

signal new_game

func _ready() -> void:
	_apply_theme()

func _apply_theme() -> void:
	for card_name in ["CatsCard", "StatsCard"]:
		var card = get_node_or_null(card_name)
		if card is Panel:
			card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 20, 4, 8, 16, 12))

	UIStyle.style_pop_label($Text, 76, 8)
	$RunStatsText.add_theme_color_override("default_color", UIStyle.INK_DARK)
	$RunStatsText.add_theme_font_size_override("normal_font_size", 28)
	UIStyle.style_button($NewGameButton, "green", 44, 22)

	if $NamePopup is Panel:
		$NamePopup.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 4, 14, 16, 16))
	UIStyle.style_pop_label($NamePopup/WinLabel, 64, 7)
	for lbl_path in ["NamePopup/WinLabel2", "NamePopup/Label2", "NamePopup/HumanName/Label", "NamePopup/CatName/Label"]:
		var lbl = get_node_or_null(lbl_path)
		if lbl is Label:
			lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
	for edit_path in ["NamePopup/HumanName/TextEdit", "NamePopup/CatName/TextEdit"]:
		var ed = get_node_or_null(edit_path)
		if ed is LineEdit:
			ed.add_theme_stylebox_override("normal", UIStyle.make_panel_style(Color.WHITE, UIStyle.WOOD_BORDER, 10, 2, 0, 10, 4))
			ed.add_theme_stylebox_override("focus", UIStyle.make_panel_style(Color.WHITE, UIStyle.POP_TEXT_ON_CREAM, 10, 3, 0, 10, 4))
			ed.add_theme_color_override("font_color", UIStyle.INK_DARK)
			ed.add_theme_color_override("font_placeholder_color", UIStyle.INK_MUTED)
			ed.add_theme_color_override("caret_color", UIStyle.WOOD_DARK)
	UIStyle.style_button($NamePopup/SaveNameButton, "green", 38, 18)
	UIStyle.style_button($NamePopup/SkipButton, "cream", 24, 14)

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
	str += "[color=%s]Total Popularity: %d[/color]\n" % [UIStyle.POP_HEX_ON_CREAM, run_stats.total_popularity]
	str += "[color=%s]Total Cash: %d[/color]\n" % [UIStyle.CASH_HEX_ON_CREAM, run_stats.total_cash]
	str += "Time: %s\n" % format_duration(run_stats.time_seconds)
	str += "[color=%s]Best Day (Pop): %d[/color]\n" % [UIStyle.POP_HEX_ON_CREAM, run_stats.best_pop_day]
	str += "[color=%s]Best Day (Cash): %d[/color]\n" % [UIStyle.CASH_HEX_ON_CREAM, run_stats.best_cash_day]
	
	$RunStatsText.text = str

	run_stats.cats.sort_custom(_sort_cats_by_cost)
	var cats_grid = $CatsScroll/CatsMargin/Cats
	cats_grid.add_theme_constant_override("h_separation", 32)
	cats_grid.add_theme_constant_override("v_separation", 20)
	for child in cats_grid.get_children():
		child.queue_free()
	
	for cat in run_stats.cats:
		var cat_node = cat_in_house.instantiate()
		cat_node.cat = cat
		cat_node.custom_minimum_size = Vector2(180, 140)
		cat_node.mouse_filter = Control.MOUSE_FILTER_PASS
		cats_grid.add_child(cat_node)
		
	if run_stats.scenario != GameConstants.CUSTOM_SCENARIO_ID:
		var username = SaveManager.get_username()
		if username:
			SaveManager.upload_score(username, run_stats)
		else:
			$NamePopup.visible = true
			$NamePopup/PartyCat.play()
			$NamePopup/PartyCat2.play()
	
	if run_stats.scenario == GameConstants.CUSTOM_SCENARIO_ID:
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
	CatInHouseScript.dismiss_all_pinned_tooltips()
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
