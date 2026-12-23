extends Control

const UIStyle = preload("res://ui_style.gd")
const CatInHouseScene = preload("res://cat_in_house.tscn")
const CatInHouseScript = preload("res://cat_in_house.gd")

signal profile_saved

enum FilterMode { ALL = 0, WON = 1, UNWON = 2 }

var _catalogue_cats: Array[Cat] = []
var _grid_built: bool = false
var _filter_mode: int = FilterMode.ALL

var _greeting_lbl: Label = null
var _player_name_edit: LineEdit = null
var _cat_name_edit: LineEdit = null
var _save_btn: Button = null
var _save_status_lbl: Label = null

var _win_rate_val: Label = null
var _wl_val: Label = null
var _scenarios_val: Label = null
var _streak_val: Label = null

var _catalogue_header: Label = null
var _filter_all_btn: Button = null
var _filter_won_btn: Button = null
var _filter_unwon_btn: Button = null
var _catalogue_grid: GridContainer = null
var _catalogue_scroll: ScrollContainer = null
var _empty_filter_lbl: Label = null
var _cat_cards: Array[Dictionary] = []

func _ready() -> void:
	visible = false
	z_index = 2600
	size = Vector2(1920, 1080)
	_build_ui()

func setup(cats: Array[Cat]) -> void:
	_catalogue_cats = cats.duplicate()
	_catalogue_cats.sort_custom(func(a: Cat, b: Cat) -> bool:
		if a.star != b.star:
			return a.star
		if a.cost != b.cost:
			return a.cost < b.cost
		return a.name < b.name
	)

func _build_ui() -> void:
	# Clickable dim backdrop
	var dim = Button.new()
	dim.flat = false
	dim.focus_mode = Control.FOCUS_NONE
	dim.size = Vector2(1920, 1080)
	dim.pressed.connect(close_profile)
	var dim_sb = StyleBoxFlat.new()
	dim_sb.bg_color = Color(0.08, 0.05, 0.03, 0.62)
	for st in ["normal", "hover", "pressed", "focus"]:
		dim.add_theme_stylebox_override(st, dim_sb)
	add_child(dim)

	# Main Storybook card
	var panel = Panel.new()
	panel.name = "ProfilePanel"
	panel.position = Vector2(120, 56)
	panel.size = Vector2(1680, 968)
	panel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 24, 5, 16, 0, 0))
	add_child(panel)

	# Header
	var title = Label.new()
	title.text = "Profile & Cat-alogue"
	title.position = Vector2(36, 18)
	title.size = Vector2(560, 58)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title.add_theme_font_size_override("font_size", 42)
	panel.add_child(title)

	_greeting_lbl = Label.new()
	_greeting_lbl.name = "GreetingLabel"
	_greeting_lbl.position = Vector2(610, 26)
	_greeting_lbl.size = Vector2(840, 44)
	_greeting_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_greeting_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_greeting_lbl.add_theme_font_size_override("font_size", 24)
	_greeting_lbl.clip_text = true
	panel.add_child(_greeting_lbl)

	var close_btn = Button.new()
	close_btn.name = "CloseProfileButton"
	close_btn.text = "Close"
	close_btn.position = Vector2(1476, 18)
	close_btn.size = Vector2(168, 56)
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(close_btn, "green", 28, 16)
	close_btn.pressed.connect(close_profile)
	panel.add_child(close_btn)

	var div = ColorRect.new()
	div.position = Vector2(36, 88)
	div.size = Vector2(1608, 3)
	div.color = Color(0.48, 0.29, 0.16, 0.25)
	panel.add_child(div)

	# Top-Left: Editable Names Card
	var names_card = Panel.new()
	names_card.name = "NamesCard"
	names_card.position = Vector2(36, 106)
	names_card.size = Vector2(780, 168)
	names_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, Color(0.48, 0.29, 0.16, 0.45), 16, 2, 2, 0, 0))
	panel.add_child(names_card)

	var p_lbl = Label.new()
	p_lbl.text = "Leaderboard Name:"
	p_lbl.position = Vector2(20, 20)
	p_lbl.size = Vector2(236, 48)
	p_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
	p_lbl.add_theme_font_size_override("font_size", 22)
	names_card.add_child(p_lbl)

	_player_name_edit = LineEdit.new()
	_player_name_edit.name = "PlayerNameEdit"
	_player_name_edit.placeholder_text = "Enter leaderboard name..."
	_player_name_edit.max_length = 28
	_player_name_edit.position = Vector2(260, 20)
	_player_name_edit.size = Vector2(332, 48)
	_style_line_edit(_player_name_edit)
	names_card.add_child(_player_name_edit)

	var c_lbl = Label.new()
	c_lbl.text = "Favorite Cat Name:"
	c_lbl.position = Vector2(20, 88)
	c_lbl.size = Vector2(236, 48)
	c_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
	c_lbl.add_theme_font_size_override("font_size", 22)
	names_card.add_child(c_lbl)

	_cat_name_edit = LineEdit.new()
	_cat_name_edit.name = "CatNameEdit"
	_cat_name_edit.placeholder_text = "Your cat's name..."
	_cat_name_edit.max_length = 28
	_cat_name_edit.position = Vector2(260, 88)
	_cat_name_edit.size = Vector2(332, 48)
	_style_line_edit(_cat_name_edit)
	names_card.add_child(_cat_name_edit)

	_save_btn = Button.new()
	_save_btn.name = "SaveNamesButton"
	_save_btn.text = "Save"
	_save_btn.position = Vector2(612, 24)
	_save_btn.size = Vector2(146, 62)
	_save_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_save_btn, "green", 28, 16)
	_save_btn.pressed.connect(_on_save_names_pressed)
	names_card.add_child(_save_btn)

	_save_status_lbl = Label.new()
	_save_status_lbl.name = "SaveStatusLabel"
	_save_status_lbl.text = ""
	_save_status_lbl.position = Vector2(604, 96)
	_save_status_lbl.size = Vector2(162, 40)
	_save_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_save_status_lbl.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
	_save_status_lbl.add_theme_font_size_override("font_size", 20)
	names_card.add_child(_save_status_lbl)

	# Top-Right: Overall Career Stats Card
	var stats_card = Panel.new()
	stats_card.name = "CareerStatsCard"
	stats_card.position = Vector2(836, 106)
	stats_card.size = Vector2(808, 168)
	stats_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, Color(0.48, 0.29, 0.16, 0.45), 16, 2, 2, 0, 0))
	panel.add_child(stats_card)

	var tile_w = 184
	var tile_gap = 12
	var start_x = 18
	_win_rate_val = _add_stat_tile(stats_card, "Win Rate", "—", UIStyle.CASH_TEXT_ON_CREAM, start_x, tile_w)
	_wl_val = _add_stat_tile(stats_card, "Wins / Losses", "0W – 0L", UIStyle.INK_DARK, start_x + (tile_w + tile_gap), tile_w)
	_scenarios_val = _add_stat_tile(stats_card, "Scenarios", "0 / 10 ✓", UIStyle.POP_TEXT_ON_CREAM, start_x + (tile_w + tile_gap) * 2, tile_w)
	_streak_val = _add_stat_tile(stats_card, "Best Streak", "★ 0", UIStyle.POP_TEXT_ON_CREAM, start_x + (tile_w + tile_gap) * 3, tile_w)

	# Bottom: Cat-alogue Header & Filter Tabs
	_catalogue_header = Label.new()
	_catalogue_header.name = "CatalogueHeader"
	_catalogue_header.text = "Cat-alogue — Won with 0 / 0 Cats"
	_catalogue_header.position = Vector2(36, 294)
	_catalogue_header.size = Vector2(860, 48)
	_catalogue_header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_catalogue_header.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_catalogue_header.add_theme_font_size_override("font_size", 32)
	panel.add_child(_catalogue_header)

	_filter_all_btn = _make_filter_button("FilterAllButton", "All", Vector2(1148, 296), Vector2(148, 44), FilterMode.ALL)
	_filter_won_btn = _make_filter_button("FilterWonButton", "Won ✓", Vector2(1308, 296), Vector2(160, 44), FilterMode.WON)
	_filter_unwon_btn = _make_filter_button("FilterUnwonButton", "Unwon", Vector2(1480, 296), Vector2(164, 44), FilterMode.UNWON)
	panel.add_child(_filter_all_btn)
	panel.add_child(_filter_won_btn)
	panel.add_child(_filter_unwon_btn)

	# Scrollable Cat-alogue Grid Container
	var cat_frame = Panel.new()
	cat_frame.position = Vector2(36, 354)
	cat_frame.size = Vector2(1608, 584)
	cat_frame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, Color(0.48, 0.29, 0.16, 0.35), 16, 2, 0, 0, 0))
	panel.add_child(cat_frame)

	_catalogue_scroll = ScrollContainer.new()
	_catalogue_scroll.name = "CatalogueScroll"
	_catalogue_scroll.position = Vector2(10, 10)
	_catalogue_scroll.size = Vector2(1588, 564)
	_catalogue_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cat_frame.add_child(_catalogue_scroll)

	var margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	_catalogue_scroll.add_child(margin)

	_catalogue_grid = GridContainer.new()
	_catalogue_grid.name = "CatalogueGrid"
	_catalogue_grid.columns = 7
	_catalogue_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_catalogue_grid.add_theme_constant_override("h_separation", 14)
	_catalogue_grid.add_theme_constant_override("v_separation", 14)
	margin.add_child(_catalogue_grid)

	_empty_filter_lbl = Label.new()
	_empty_filter_lbl.visible = false
	_empty_filter_lbl.position = Vector2(40, 230)
	_empty_filter_lbl.size = Vector2(1528, 80)
	_empty_filter_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_filter_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_filter_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_empty_filter_lbl.add_theme_font_size_override("font_size", 28)
	_empty_filter_lbl.text = "No cats match this filter yet — win a scenario to add cats to your Cat-alogue!"
	cat_frame.add_child(_empty_filter_lbl)

func _style_line_edit(ed: LineEdit) -> void:
	ed.add_theme_stylebox_override("normal", UIStyle.make_panel_style(Color.WHITE, UIStyle.WOOD_BORDER, 10, 2, 0, 10, 4))
	ed.add_theme_stylebox_override("focus", UIStyle.make_panel_style(Color.WHITE, UIStyle.POP_TEXT_ON_CREAM, 10, 3, 0, 10, 4))
	ed.add_theme_color_override("font_color", UIStyle.INK_DARK)
	ed.add_theme_color_override("font_placeholder_color", UIStyle.INK_MUTED)
	ed.add_theme_color_override("caret_color", UIStyle.WOOD_DARK)
	ed.add_theme_font_size_override("font_size", 22)

func _add_stat_tile(parent: Control, caption: String, initial_val: String, val_color: Color, x_pos: int, width: int) -> Label:
	var tile = Panel.new()
	tile.position = Vector2(x_pos, 18)
	tile.size = Vector2(width, 132)
	tile.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, Color(0.48, 0.29, 0.16, 0.35), 14, 2, 2, 0, 0))
	parent.add_child(tile)

	var cap = Label.new()
	cap.text = caption
	cap.position = Vector2(8, 16)
	cap.size = Vector2(width - 16, 34)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	cap.add_theme_font_size_override("font_size", 20)
	tile.add_child(cap)

	var val = Label.new()
	val.text = initial_val
	val.position = Vector2(8, 56)
	val.size = Vector2(width - 16, 56)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val.add_theme_color_override("font_color", val_color)
	val.add_theme_font_size_override("font_size", 32)
	tile.add_child(val)
	return val

func _make_filter_button(btn_name: String, label_text: String, pos: Vector2, sz: Vector2, mode: int) -> Button:
	var btn = Button.new()
	btn.name = btn_name
	btn.text = label_text
	btn.position = pos
	btn.size = sz
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(btn, "cream", 20, 14)
	btn.pressed.connect(func(): set_filter_mode(mode))
	return btn

func _ensure_catalogue_grid_built() -> void:
	if _grid_built:
		return
	_grid_built = true
	_cat_cards.clear()
	for cat in _catalogue_cats:
		var slot = Panel.new()
		slot.custom_minimum_size = Vector2(206, 198)
		slot.mouse_filter = Control.MOUSE_FILTER_PASS
		_catalogue_grid.add_child(slot)

		var cat_node = CatInHouseScene.instantiate()
		cat_node.cat = cat
		cat_node.show_name = true
		cat_node.mouse_filter = Control.MOUSE_FILTER_PASS
		cat_node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cat_node.position = Vector2(20, 8)
		slot.add_child(cat_node)

		var name_lbl = cat_node.get_node_or_null("CatLabel")
		if name_lbl is Label:
			name_lbl.position = Vector2(-12, 134)
			name_lbl.size = Vector2(188, 50)
			name_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
			name_lbl.add_theme_font_size_override("font_size", 18)

		var win_badge = Panel.new()
		win_badge.name = "WinBadge"
		win_badge.z_index = 1001
		win_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		win_badge.position = Vector2(126, 102)
		win_badge.size = Vector2(72, 30)
		win_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#1E6B40"), UIStyle.CASH_COLOR, 10, 2, 0, 0, 0))
		slot.add_child(win_badge)

		var win_lbl = Label.new()
		win_lbl.name = "WinBadgeLabel"
		win_lbl.size = Vector2(72, 30)
		win_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		win_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		win_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		win_lbl.add_theme_color_override("font_color", UIStyle.CREAM_BG)
		win_lbl.add_theme_font_size_override("font_size", 15)
		win_badge.add_child(win_lbl)

		_cat_cards.append({
			"cat": cat,
			"slot": slot,
			"cat_node": cat_node,
			"win_badge": win_badge,
			"win_lbl": win_lbl,
		})

func set_filter_mode(mode: int) -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_filter_mode = mode
	UIStyle.style_button(_filter_all_btn, "amber" if mode == FilterMode.ALL else "cream", 20, 14)
	UIStyle.style_button(_filter_won_btn, "amber" if mode == FilterMode.WON else "cream", 20, 14)
	UIStyle.style_button(_filter_unwon_btn, "amber" if mode == FilterMode.UNWON else "cream", 20, 14)
	_refresh_catalogue_cards()

func _refresh_greeting() -> void:
	var uname = SaveManager.get_username().strip_edges()
	var cname = SaveManager.get_catname().strip_edges()
	if not uname.is_empty() and not cname.is_empty():
		_greeting_lbl.text = "%s  &  %s" % [uname, cname]
	elif not uname.is_empty():
		_greeting_lbl.text = "Player: %s" % uname
	elif not cname.is_empty():
		_greeting_lbl.text = "Cat: %s" % cname
	else:
		_greeting_lbl.text = "Set your leaderboard & cat names below!"

func _refresh_career_stats() -> void:
	var overall: Dictionary = SaveManager.get_overall_stats()
	var wr: int = int(overall.get("win_rate", -1))
	_win_rate_val.text = "%d%%" % wr if wr >= 0 else "—"
	_wl_val.text = "%dW – %dL" % [int(overall.get("total_wins", 0)), int(overall.get("total_losses", 0))]
	_scenarios_val.text = "%d / %d ✓" % [int(overall.get("scenarios_cleared", 0)), int(overall.get("total_presets", 10))]
	_streak_val.text = "★ %d" % int(overall.get("best_streak", 0))

func _refresh_catalogue_cards() -> void:
	var won_count = 0
	var visible_count = 0
	for entry in _cat_cards:
		var cat: Cat = entry["cat"]
		var slot: Panel = entry["slot"]
		var cat_node: Node = entry["cat_node"]
		var win_badge: Panel = entry["win_badge"]
		var win_lbl: Label = entry["win_lbl"]

		var wins: int = SaveManager.get_cat_win_count(cat.name)
		var has_won = wins > 0
		if has_won:
			won_count += 1

		var should_show = true
		if _filter_mode == FilterMode.WON and not has_won:
			should_show = false
		elif _filter_mode == FilterMode.UNWON and has_won:
			should_show = false
		slot.visible = should_show
		if should_show:
			visible_count += 1

		if has_won:
			var border_col = Color("#D4A024") if cat.star else UIStyle.CASH_COLOR
			slot.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, border_col, 14, 3, 2, 0, 0))
			cat_node.modulate = Color.WHITE
			win_badge.visible = true
			win_lbl.text = "✓ ×%d" % wins if wins > 1 else "✓ Won"
		else:
			slot.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#EFE4D1"), Color(0.48, 0.29, 0.16, 0.26), 14, 2, 0, 0, 0))
			cat_node.modulate = Color(0.62, 0.56, 0.50, 0.62)
			win_badge.visible = false

	_catalogue_header.text = "Cat-alogue — Won with %d / %d Cats" % [won_count, _cat_cards.size()]
	_empty_filter_lbl.visible = visible_count == 0
	if is_instance_valid(_catalogue_scroll):
		_catalogue_scroll.scroll_vertical = 0

func open_profile() -> void:
	_ensure_catalogue_grid_built()
	_player_name_edit.text = SaveManager.get_username()
	_cat_name_edit.text = SaveManager.get_catname()
	_save_status_lbl.text = ""
	_refresh_greeting()
	_refresh_career_stats()
	set_filter_mode(_filter_mode)
	move_to_front()
	visible = true

func close_profile() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	visible = false

func _on_save_names_pressed() -> void:
	var new_user = _player_name_edit.text.strip_edges()
	var new_cat = _cat_name_edit.text.strip_edges()
	SaveManager.save_username(new_user)
	SaveManager.save_catname(new_cat)
	_refresh_greeting()
	_save_status_lbl.text = "Saved ✓"
	emit_signal("profile_saved")
