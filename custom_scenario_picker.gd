extends Control

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const CatInHouseScene = preload("res://cat_in_house.tscn")
const CatTooltipScene = preload("res://cat_tooltip.tscn")
const LONG_PRESS_DURATION: float = 0.35
const DRAG_CANCEL_THRESHOLD: float = 16.0

signal selection_changed(selected_keys: Array[String])
signal start_requested
signal closed

var _normal_entries: Array[Dictionary] = []
var _star_entries: Array[Dictionary] = []
var _cat_is_star: Dictionary = {} # key -> bool
var _selected_set: Dictionary = {} # key -> true
var _tiles: Dictionary = {} # key -> Dictionary { button, check_badge, cat_node, is_star }

var _panel: Panel
var _normal_pill: PanelContainer
var _normal_pill_lbl: Label
var _star_pill: PanelContainer
var _star_pill_lbl: Label
var _star_section_lbl: Label
var _normal_section_lbl: Label
var _star_grid: GridContainer
var _normal_grid: GridContainer
var _status_lbl: Label
var _code_pill: PanelContainer
var _code_pill_lbl: Label
var _copy_code_btn: Button
var _share_code: String = ""
var last_selection_was_pure_random: bool = false
var _start_btn: Button
var _done_btn: Button
var _fill_btn: Button
var _clear_btn: Button
var _shared_tooltip: Control
var _scroll: ScrollContainer
var _tooltip_pinned: bool = false
var _pinned_tile: Control = null
var _long_press_timer: Timer = null
var _long_press_tile: Control = null
var _long_press_cat_node: Node = null
var _long_press_key: String = ""
var _long_press_triggered_key: String = ""
var _press_origin_global: Vector2 = Vector2.ZERO

var _tile_normal_sb: StyleBoxFlat
var _tile_hover_sb: StyleBoxFlat
var _tile_selected_sb: StyleBoxFlat
var _tile_selected_hover_sb: StyleBoxFlat

func _ready() -> void:
	visible = false
	z_index = 1200
	position = Vector2.ZERO
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_tile_styles()
	_build_ui()

func _build_tile_styles() -> void:
	_tile_normal_sb = UIStyle.make_panel_style(Color("#FAF0DD"), Color("#C9AC8E"), 14, 2, 2, 0, 0)
	_tile_hover_sb = UIStyle.make_panel_style(Color("#FFF8E8"), UIStyle.WOOD_BORDER, 14, 3, 5, 0, 0)
	_tile_selected_sb = UIStyle.make_panel_style(Color("#FFF1C2"), UIStyle.BTN_GREEN, 14, 3, 6, 0, 0)
	_tile_selected_hover_sb = UIStyle.make_panel_style(Color("#FFF6D6"), UIStyle.BTN_GREEN_HOVER, 14, 4, 8, 0, 0)

func _build_ui() -> void:
	# Dimmed backdrop
	var dim = ColorRect.new()
	dim.name = "BackdropDim"
	dim.position = Vector2.ZERO
	dim.size = Vector2(1920, 1080)
	dim.color = Color(0.14, 0.08, 0.04, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close_picker()
	)
	add_child(dim)

	# Main cozy cream card
	_panel = Panel.new()
	_panel.name = "PickerPanel"
	_panel.position = Vector2(36, 24)
	_panel.size = Vector2(1848, 1032)
	_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 4, 16, 0, 0))
	add_child(_panel)

	# Header title & subtitle
	var title = Label.new()
	title.text = "Custom Scenario"
	title.position = Vector2(28, 14)
	title.size = Vector2(400, 48)
	title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title.add_theme_font_size_override("font_size", 38)
	_panel.add_child(title)

	var subtitle = Label.new()
	subtitle.text = "Tap cats to toggle · Hover or hold any cat for abilities"
	subtitle.position = Vector2(30, 58)
	subtitle.size = Vector2(580, 28)
	subtitle.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	subtitle.add_theme_font_size_override("font_size", 19)
	_panel.add_child(subtitle)

	# Counter pills
	_normal_pill = PanelContainer.new()
	_normal_pill.name = "NormalCountPill"
	_normal_pill.position = Vector2(890, 22)
	_normal_pill.size = Vector2(246, 52)
	_normal_pill_lbl = Label.new()
	_normal_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_normal_pill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_normal_pill_lbl.add_theme_font_size_override("font_size", 24)
	_normal_pill.add_child(_normal_pill_lbl)
	_panel.add_child(_normal_pill)

	_star_pill = PanelContainer.new()
	_star_pill.name = "StarCountPill"
	_star_pill.position = Vector2(1152, 22)
	_star_pill.size = Vector2(236, 52)
	_star_pill_lbl = Label.new()
	_star_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_star_pill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_star_pill_lbl.add_theme_font_size_override("font_size", 24)
	_star_pill.add_child(_star_pill_lbl)
	_panel.add_child(_star_pill)

	# Quick Fill & Clear buttons
	_fill_btn = Button.new()
	_fill_btn.name = "FillRandomButton"
	_fill_btn.text = "Fill Random"
	_fill_btn.position = Vector2(1476, 22)
	_fill_btn.size = Vector2(194, 52)
	_fill_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_fill_btn, "cream", 24, 14)
	_fill_btn.pressed.connect(fill_random)
	_panel.add_child(_fill_btn)

	_clear_btn = Button.new()
	_clear_btn.name = "ClearButton"
	_clear_btn.text = "Clear"
	_clear_btn.position = Vector2(1684, 22)
	_clear_btn.size = Vector2(136, 52)
	_clear_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_clear_btn, "coral", 24, 14)
	_clear_btn.pressed.connect(clear_selection)
	_panel.add_child(_clear_btn)

	# Header divider
	var top_div = ColorRect.new()
	top_div.position = Vector2(24, 92)
	top_div.size = Vector2(1800, 3)
	top_div.color = Color(0.48, 0.29, 0.16, 0.24)
	_panel.add_child(top_div)

	# Scrollable catalog
	_scroll = ScrollContainer.new()
	_scroll.name = "CatCatalogScroll"
	_scroll.position = Vector2(24, 102)
	_scroll.size = Vector2(1800, 822)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(_scroll)

	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 18)
	_scroll.add_child(margin)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	# Star Cats section
	_star_section_lbl = Label.new()
	_star_section_lbl.text = "★ Star Cats (Pick 1 or 2)"
	_star_section_lbl.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
	_star_section_lbl.add_theme_font_size_override("font_size", 26)
	vbox.add_child(_star_section_lbl)

	_star_grid = GridContainer.new()
	_star_grid.name = "StarCatsGrid"
	_star_grid.columns = 7
	_star_grid.add_theme_constant_override("h_separation", 14)
	_star_grid.add_theme_constant_override("v_separation", 12)
	vbox.add_child(_star_grid)

	# Mid divider
	var mid_spacer = Control.new()
	mid_spacer.custom_minimum_size = Vector2(0, 6)
	vbox.add_child(mid_spacer)

	# Normal Cats section
	_normal_section_lbl = Label.new()
	_normal_section_lbl.text = "Normal Cats (Pick 12)"
	_normal_section_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_normal_section_lbl.add_theme_font_size_override("font_size", 26)
	vbox.add_child(_normal_section_lbl)

	_normal_grid = GridContainer.new()
	_normal_grid.name = "NormalCatsGrid"
	_normal_grid.columns = 7
	_normal_grid.add_theme_constant_override("h_separation", 14)
	_normal_grid.add_theme_constant_override("v_separation", 12)
	vbox.add_child(_normal_grid)

	# Footer divider
	var bot_div = ColorRect.new()
	bot_div.position = Vector2(24, 932)
	bot_div.size = Vector2(1800, 3)
	bot_div.color = Color(0.48, 0.29, 0.16, 0.24)
	_panel.add_child(bot_div)

	# Footer status, share code badge & buttons
	_status_lbl = Label.new()
	_status_lbl.name = "StatusLabel"
	_status_lbl.position = Vector2(28, 952)
	_status_lbl.size = Vector2(760, 56)
	_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_lbl.add_theme_font_size_override("font_size", 25)
	_panel.add_child(_status_lbl)

	_code_pill = PanelContainer.new()
	_code_pill.name = "ShareCodePill"
	_code_pill.visible = false
	_code_pill.position = Vector2(798, 952)
	_code_pill.size = Vector2(316, 58)
	_code_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, UIStyle.WOOD_BORDER, 14, 2, 0, 12, 6))
	_code_pill_lbl = Label.new()
	_code_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_pill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_code_pill_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_code_pill_lbl.add_theme_font_size_override("font_size", 22)
	_code_pill.add_child(_code_pill_lbl)
	_panel.add_child(_code_pill)

	_copy_code_btn = Button.new()
	_copy_code_btn.name = "PickerCopyCodeButton"
	_copy_code_btn.text = "Copy Code"
	_copy_code_btn.visible = false
	_copy_code_btn.position = Vector2(1124, 950)
	_copy_code_btn.size = Vector2(174, 62)
	_copy_code_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_copy_code_btn, "cream", 22, 14)
	_copy_code_btn.pressed.connect(func():
		if not _share_code.is_empty():
			DisplayServer.clipboard_set(_share_code)
			_copy_code_btn.text = "Copied!"
			get_tree().create_timer(1.2).timeout.connect(func():
				if is_instance_valid(_copy_code_btn):
					_copy_code_btn.text = "Copy Code"
			)
	)
	_panel.add_child(_copy_code_btn)

	_done_btn = Button.new()
	_done_btn.name = "DoneButton"
	_done_btn.text = "Done"
	_done_btn.position = Vector2(1312, 948)
	_done_btn.size = Vector2(184, 66)
	_done_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_done_btn, "cream", 30, 16)
	_done_btn.pressed.connect(close_picker)
	_panel.add_child(_done_btn)

	_start_btn = Button.new()
	_start_btn.name = "StartCustomButton"
	_start_btn.text = "Start Scenario"
	_start_btn.position = Vector2(1512, 948)
	_start_btn.size = Vector2(312, 66)
	_start_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_start_btn, "green", 32, 16)
	_start_btn.pressed.connect(func():
		if is_selection_valid():
			if is_instance_valid(_shared_tooltip):
				_shared_tooltip.hide_tooltip()
			visible = false
			start_requested.emit()
	)
	_panel.add_child(_start_btn)

	# Shared unclipped tooltip floating above ScrollContainer
	_shared_tooltip = CatTooltipScene.instantiate()
	_shared_tooltip.name = "SharedPickerTooltip"
	_shared_tooltip.z_index = 2500
	_shared_tooltip.tooltip_delay = 0.15
	add_child(_shared_tooltip)

	_long_press_timer = Timer.new()
	_long_press_timer.wait_time = LONG_PRESS_DURATION
	_long_press_timer.one_shot = true
	_long_press_timer.timeout.connect(_on_picker_long_press_timeout)
	add_child(_long_press_timer)

func _dismiss_pinned_tooltip() -> void:
	_tooltip_pinned = false
	_pinned_tile = null
	if is_instance_valid(_shared_tooltip):
		_shared_tooltip.hide_tooltip()

func _on_picker_long_press_timeout() -> void:
	if not visible or not is_instance_valid(_long_press_tile) or not is_instance_valid(_long_press_cat_node):
		return
	_long_press_triggered_key = _long_press_key
	_tooltip_pinned = true
	_pinned_tile = _long_press_tile
	_show_tile_tooltip(_long_press_tile, _long_press_cat_node, true)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if is_instance_valid(_long_press_timer) and not _long_press_timer.is_stopped():
		if event is InputEventScreenDrag or event is InputEventMouseMotion:
			if event.position.distance_to(_press_origin_global) > DRAG_CANCEL_THRESHOLD:
				_long_press_timer.stop()
				_long_press_tile = null
				_long_press_cat_node = null
	if not _tooltip_pinned:
		return
	if event is InputEventScreenDrag:
		if _long_press_tile == null or event.position.distance_to(_press_origin_global) > DRAG_CANCEL_THRESHOLD:
			_dismiss_pinned_tooltip()
		return
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed):
		var inside_pinned = is_instance_valid(_pinned_tile) and _pinned_tile.get_global_rect().has_point(event.position)
		if not inside_pinned:
			_dismiss_pinned_tooltip()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_picker()
		get_viewport().set_input_as_handled()

func setup(normal_entries: Array, star_entries: Array) -> void:
	_normal_entries.clear()
	_star_entries.clear()
	_cat_is_star.clear()
	_tiles.clear()
	for child in _star_grid.get_children():
		child.queue_free()
	for child in _normal_grid.get_children():
		child.queue_free()

	for entry in star_entries:
		_star_entries.append(entry)
		_cat_is_star[entry["key"]] = true
		_add_cat_tile(_star_grid, entry["key"], entry["cat"], true)

	for entry in normal_entries:
		_normal_entries.append(entry)
		_cat_is_star[entry["key"]] = false
		_add_cat_tile(_normal_grid, entry["key"], entry["cat"], false)

	_refresh_all_visuals()

func _set_mouse_filter_recursive(node: Node, filter: Control.MouseFilter) -> void:
	if node is Control:
		node.mouse_filter = filter
	for child in node.get_children():
		_set_mouse_filter_recursive(child, filter)

func _add_cat_tile(grid: GridContainer, key: String, cat: Cat, is_star: bool) -> void:
	var tile = Button.new()
	tile.name = "Tile_" + key
	tile.custom_minimum_size = Vector2(238, 192)
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tile.focus_mode = Control.FOCUS_NONE
	tile.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	grid.add_child(tile)

	var cat_node = CatInHouseScene.instantiate()
	cat_node.cat = cat
	cat_node.show_name = false
	cat_node.position = Vector2(40, 8)
	tile.add_child(cat_node)
	_set_mouse_filter_recursive(cat_node, Control.MOUSE_FILTER_IGNORE)

	# Bottom name + shop cost pill
	var name_lbl = Label.new()
	name_lbl.text = cat.name
	name_lbl.position = Vector2(10, 150)
	name_lbl.size = Vector2(170, 36)
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
	name_lbl.add_theme_font_size_override("font_size", 18)
	tile.add_child(name_lbl)

	var cost_pill = PanelContainer.new()
	cost_pill.position = Vector2(182, 152)
	cost_pill.size = Vector2(48, 30)
	cost_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#5C374C"), Color("#D9A84E"), 8, 2, 0, 4, 2))
	var cost_lbl = Label.new()
	cost_lbl.text = str(cat.cost)
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_pop_label(cost_lbl, 17, 3)
	cost_pill.add_child(cost_lbl)
	tile.add_child(cost_pill)

	# Selected emerald check badge in top-right corner
	var check_badge = PanelContainer.new()
	check_badge.name = "CheckBadge"
	check_badge.visible = false
	check_badge.z_index = 1005
	check_badge.position = Vector2(200, 5)
	check_badge.size = Vector2(32, 32)
	check_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.BTN_GREEN, UIStyle.BTN_GREEN_BORDER, 16, 2, 2, 0, 0))
	var check_lbl = Label.new()
	check_lbl.text = "✓"
	check_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	check_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	check_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check_lbl.add_theme_color_override("font_color", Color.WHITE)
	check_lbl.add_theme_font_size_override("font_size", 20)
	check_badge.add_child(check_lbl)
	tile.add_child(check_badge)

	tile.button_down.connect(func():
		_long_press_triggered_key = ""
		_long_press_tile = tile
		_long_press_cat_node = cat_node
		_long_press_key = key
		_press_origin_global = get_viewport().get_mouse_position() if get_viewport() != null else Vector2.ZERO
		if is_instance_valid(_long_press_timer):
			_long_press_timer.wait_time = LONG_PRESS_DURATION
			_long_press_timer.start()
	)
	tile.button_up.connect(func():
		if is_instance_valid(_long_press_timer):
			_long_press_timer.stop()
		_long_press_tile = null
		_long_press_cat_node = null
	)
	tile.pressed.connect(func():
		if is_instance_valid(_long_press_timer):
			_long_press_timer.stop()
		if _long_press_triggered_key == key:
			_long_press_triggered_key = ""
			return
		_dismiss_pinned_tooltip()
		toggle_cat(key)
	)
	tile.mouse_entered.connect(func():
		if not _tooltip_pinned:
			_show_tile_tooltip(tile, cat_node, false)
	)
	tile.mouse_exited.connect(func():
		if is_instance_valid(_long_press_timer) and _long_press_tile == tile:
			_long_press_timer.stop()
			_long_press_tile = null
			_long_press_cat_node = null
		if not _tooltip_pinned and is_instance_valid(_shared_tooltip):
			_shared_tooltip.hide_tooltip()
	)

	_tiles[key] = {
		"button": tile,
		"check_badge": check_badge,
		"cat_node": cat_node,
		"is_star": is_star,
	}

func _show_tile_tooltip(tile: Control, cat_node: Node, immediate: bool = false) -> void:
	if not visible or not is_instance_valid(_shared_tooltip) or not is_instance_valid(cat_node):
		return
	var tile_rect = tile.get_global_rect()
	var anchor = Vector2(tile_rect.end.x + 8.0, tile_rect.position.y + 8.0)
	_shared_tooltip.show_tooltip_at_global(cat_node.get_cat_tooltip_text(), anchor, tile_rect, immediate)

func get_counts() -> Dictionary:
	var normal_count = 0
	var star_count = 0
	for key in _selected_set.keys():
		if _cat_is_star.get(key, false):
			star_count += 1
		else:
			normal_count += 1
	return {"normal": normal_count, "star": star_count}

func is_selection_valid() -> bool:
	var c = get_counts()
	return c["normal"] == GameConstants.CUSTOM_NORMAL_COUNT \
		and c["star"] >= GameConstants.CUSTOM_MIN_STAR_COUNT \
		and c["star"] <= GameConstants.CUSTOM_MAX_STAR_COUNT

func get_selected_keys() -> Array[String]:
	var result: Array[String] = []
	for key in _selected_set.keys():
		result.append(str(key))
	return result

func set_selected_keys(keys: Array[String]) -> void:
	last_selection_was_pure_random = false
	_selected_set.clear()
	for key in keys:
		if _cat_is_star.has(key):
			_selected_set[key] = true
	_refresh_all_visuals()

func toggle_cat(key: String) -> bool:
	if not _cat_is_star.has(key):
		return false
	if _selected_set.has(key):
		last_selection_was_pure_random = false
		_selected_set.erase(key)
		_refresh_all_visuals()
		selection_changed.emit(get_selected_keys())
		return true

	var counts = get_counts()
	var is_star: bool = _cat_is_star[key]
	if is_star and counts["star"] >= GameConstants.CUSTOM_MAX_STAR_COUNT:
		return false
	if not is_star and counts["normal"] >= GameConstants.CUSTOM_NORMAL_COUNT:
		return false

	last_selection_was_pure_random = false
	_selected_set[key] = true
	_refresh_all_visuals()
	selection_changed.emit(get_selected_keys())
	return true

func fill_random() -> void:
	var counts = get_counts()
	var pure_random: bool = is_selection_valid() or (counts["normal"] == 0 and counts["star"] == 0)
	# If already complete & valid, roll a brand-new random 12 + 2 lineup
	if is_selection_valid():
		_selected_set.clear()
		counts = {"normal": 0, "star": 0}

	var avail_normal: Array[String] = []
	for entry in _normal_entries:
		var k: String = entry["key"]
		if not _selected_set.has(k):
			avail_normal.append(k)
	avail_normal.shuffle()
	var need_normal = maxi(0, GameConstants.CUSTOM_NORMAL_COUNT - counts["normal"])
	for i in range(mini(need_normal, avail_normal.size())):
		_selected_set[avail_normal[i]] = true

	var avail_star: Array[String] = []
	for entry in _star_entries:
		var k: String = entry["key"]
		if not _selected_set.has(k):
			avail_star.append(k)
	avail_star.shuffle()
	var target_stars = GameConstants.CUSTOM_MAX_STAR_COUNT if counts["star"] == 0 else counts["star"]
	var need_star = maxi(0, target_stars - counts["star"])
	for i in range(mini(need_star, avail_star.size())):
		_selected_set[avail_star[i]] = true

	last_selection_was_pure_random = pure_random
	_refresh_all_visuals()
	selection_changed.emit(get_selected_keys())

func clear_selection() -> void:
	last_selection_was_pure_random = false
	_selected_set.clear()
	_refresh_all_visuals()
	selection_changed.emit(get_selected_keys())

func set_share_code(code: String) -> void:
	_share_code = code.strip_edges()
	_update_share_code_badge()

func _update_share_code_badge() -> void:
	if not is_node_ready():
		return
	var show_code = is_selection_valid() and not _share_code.is_empty()
	_code_pill.visible = show_code
	_copy_code_btn.visible = show_code
	if show_code:
		_code_pill_lbl.text = "Code: " + _share_code

func open_picker() -> void:
	visible = true
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = 0
	_refresh_all_visuals()

func close_picker() -> void:
	if is_instance_valid(_long_press_timer):
		_long_press_timer.stop()
	_long_press_tile = null
	_long_press_cat_node = null
	_long_press_triggered_key = ""
	_dismiss_pinned_tooltip()
	visible = false
	closed.emit()

func _style_pill(pill: PanelContainer, lbl: Label, text: String, satisfied: bool, overflow: bool = false) -> void:
	lbl.text = text
	if overflow:
		pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.BTN_CORAL, UIStyle.BTN_CORAL_BORDER, 14, 2, 2, 12, 6))
		lbl.add_theme_color_override("font_color", Color.WHITE)
	elif satisfied:
		pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.BTN_GREEN, UIStyle.BTN_GREEN_BORDER, 14, 2, 2, 12, 6))
		lbl.add_theme_color_override("font_color", Color.WHITE)
	else:
		pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, UIStyle.WOOD_BORDER, 14, 2, 0, 12, 6))
		lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)

func _refresh_all_visuals() -> void:
	if not is_node_ready():
		return
	var c = get_counts()
	var normal_n: int = c["normal"]
	var star_n: int = c["star"]
	var normal_ok = normal_n == GameConstants.CUSTOM_NORMAL_COUNT
	var normal_over = normal_n > GameConstants.CUSTOM_NORMAL_COUNT
	var star_ok = star_n >= GameConstants.CUSTOM_MIN_STAR_COUNT and star_n <= GameConstants.CUSTOM_MAX_STAR_COUNT
	var star_over = star_n > GameConstants.CUSTOM_MAX_STAR_COUNT
	var valid = normal_ok and star_ok

	_style_pill(_normal_pill, _normal_pill_lbl,
		("%sNormal: %d / %d" % ["✓ " if normal_ok else "", normal_n, GameConstants.CUSTOM_NORMAL_COUNT]),
		normal_ok, normal_over)
	_style_pill(_star_pill, _star_pill_lbl,
		("%s★ Star: %d / %d–%d" % ["✓ " if star_ok else "", star_n, GameConstants.CUSTOM_MIN_STAR_COUNT, GameConstants.CUSTOM_MAX_STAR_COUNT]),
		star_ok, star_over)

	_star_section_lbl.text = "★ Star Cats: Pick 1 or 2 (%d selected)" % star_n
	_normal_section_lbl.text = "Normal Cats: Pick 12 (%d / 12 selected)" % normal_n

	var normal_full = normal_n >= GameConstants.CUSTOM_NORMAL_COUNT
	var star_full = star_n >= GameConstants.CUSTOM_MAX_STAR_COUNT

	for key in _tiles.keys():
		var info: Dictionary = _tiles[key]
		var btn: Button = info["button"]
		var badge: Control = info["check_badge"]
		var is_star: bool = info["is_star"]
		var is_sel = _selected_set.has(key)
		badge.visible = is_sel
		if is_sel:
			btn.add_theme_stylebox_override("normal", _tile_selected_sb)
			btn.add_theme_stylebox_override("hover", _tile_selected_hover_sb)
			btn.add_theme_stylebox_override("pressed", _tile_selected_sb)
			btn.modulate = Color.WHITE
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		else:
			btn.add_theme_stylebox_override("normal", _tile_normal_sb)
			btn.add_theme_stylebox_override("hover", _tile_hover_sb)
			btn.add_theme_stylebox_override("pressed", _tile_hover_sb)
			var capped = star_full if is_star else normal_full
			btn.modulate = Color(1, 1, 1, 0.48) if capped else Color.WHITE
			btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if capped else Control.CURSOR_POINTING_HAND

	# Footer status & Start button
	if valid:
		var star_word = "cat" if star_n == 1 else "cats"
		_status_lbl.text = "✓ Ready to play! %d Normal + %d ★ Star %s selected." % [normal_n, star_n, star_word]
		_status_lbl.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
	else:
		var parts: Array[String] = []
		if normal_n < GameConstants.CUSTOM_NORMAL_COUNT:
			parts.append("pick %d more Normal" % (GameConstants.CUSTOM_NORMAL_COUNT - normal_n))
		elif normal_n > GameConstants.CUSTOM_NORMAL_COUNT:
			parts.append("remove %d Normal" % (normal_n - GameConstants.CUSTOM_NORMAL_COUNT))
		if star_n < GameConstants.CUSTOM_MIN_STAR_COUNT:
			parts.append("pick 1–2 ★ Star")
		elif star_n > GameConstants.CUSTOM_MAX_STAR_COUNT:
			parts.append("remove %d ★ Star" % (star_n - GameConstants.CUSTOM_MAX_STAR_COUNT))
		_status_lbl.text = "To start: " + " and ".join(parts) + "."
		_status_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)

	_start_btn.disabled = not valid
	_start_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if valid else Control.CURSOR_ARROW
	_update_share_code_badge()
