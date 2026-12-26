extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const CatInHouseScript = preload("res://cat_in_house.gd")
const RunStatsGraphScript = preload("res://run_stats_graph.gd")

var run_stats
var _stats_view: Control = null

signal new_game

func _ready() -> void:
	_setup_stats_view()
	_apply_theme()

func _setup_stats_view() -> void:
	_stats_view = RunStatsGraphScript.new()
	_stats_view.name = "StatsView"
	_stats_view.position = Vector2(36, 36)
	_stats_view.size = Vector2(1320, 1008)
	_stats_view.visible = true
	add_child(_stats_view)
	if has_node("CatsCard"):
		move_child(_stats_view, $CatsCard.get_index() + 1)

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

	var username = SaveManager.get_username().strip_edges()
	if not username.is_empty():
		var bc = get_node_or_null("/root/BackendClient")
		if bc != null and bc.has_method("sync_profile"):
			bc.sync_profile(username, SaveManager.get_catname())
	else:
		$NamePopup.visible = true
		$NamePopup/PartyCat.play()
		$NamePopup/PartyCat2.play()
	
	if run_stats.scenario == GameConstants.CUSTOM_SCENARIO_ID:
		$CodeLabel.show()
		$CodeLabel/Label.text = run_stats.scenario_code
	else:
		$CodeLabel.hide()

	if is_instance_valid(_stats_view):
		_stats_view.set_run_stats(run_stats)
		_stats_view.visible = true


func _on_new_game_button_pressed() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	if is_instance_valid(_stats_view):
		_stats_view.dismiss_tooltip()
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
		var bc = get_node_or_null("/root/BackendClient")
		if bc != null and bc.has_method("sync_profile"):
			bc.sync_profile(username, catname if not catname.is_empty() else SaveManager.get_catname())


func _on_skip_button_pressed() -> void:
	$NamePopup.hide()


func _on_copy_button_pressed() -> void:
	DisplayServer.clipboard_set(run_stats.scenario_code)
