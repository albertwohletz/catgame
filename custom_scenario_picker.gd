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

enum TraitFilter { ALL = 0, SELECTED = 1, ACTIVE = 2, CASH = 3, QUIET = 4 }

var _normal_entries: Array[Dictionary] = []
var _star_entries: Array[Dictionary] = []
var _cat_is_star: Dictionary = {} # key -> bool
var _selected_set: Dictionary = {} # key -> true
var _undo_clear_backup: Array[String] = []
var _tiles: Dictionary = {} # key -> Dictionary { button, check_badge, check_lbl, cat_node, cat, is_star }

var _trait_filter: int = TraitFilter.ALL
var _search_query: String = ""

var _panel: Panel
var _close_btn: Button
var _normal_pill: PanelContainer
var _normal_pill_lbl: Label
var _star_pill: PanelContainer
var _star_pill_lbl: Label
var _search_edit: LineEdit
var _filter_buttons: Dictionary = {} # TraitFilter -> Button
var _cap_toast_lbl: Label
var _cap_toast_timer: Timer
var _star_section_lbl: Label
var _normal_section_lbl: Label
var _star_grid: GridContainer
var _normal_grid: GridContainer
var _empty_search_lbl: Label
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
var _undo_clear_btn: Button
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
var _check_on_sb: StyleBoxFlat
var _check_off_sb: StyleBoxFlat

func _ready() -> void:
	visible = false
	z_index = UIStyle.Z_MODAL
	position = Vector2.ZERO
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_tile_styles()
	_build_ui()

func _exit_tree() -> void:
	UIStyle.set_modal_active(self, false)

func _build_tile_styles() -> void:
	_tile_normal_sb = UIStyle.make_panel_style(Color("#FAF0DD"), Color(0.478431, 0.294118, 0.164706, 0.36), 14, 2, 2, 0, 0)
	_tile_hover_sb = UIStyle.make_panel_style(Color("#FFF8E8"), UIStyle.WOOD_BORDER, 14, 3, 5, 0, 0)
	_tile_selected_sb = UIStyle.make_panel_style(Color("#FFF1C2"), UIStyle.BTN_GREEN, 14, 3, 6, 0, 0)
	_tile_selected_hover_sb = UIStyle.make_panel_style(Color("#FFF6D6"), UIStyle.BTN_GREEN_HOVER, 14, 4, 8, 0, 0)
	_check_on_sb = UIStyle.make_panel_style(UIStyle.BTN_GREEN, UIStyle.BTN_GREEN_BORDER, 15, 2, 2, 0, 0)
	_check_off_sb = UIStyle.make_panel_style(Color(1.0, 0.97, 0.92, 0.55), Color(0.478431, 0.294118, 0.164706, 0.32), 15, 2, 0, 0, 0)

func _build_ui() -> void:
	# Unified clickable modal scrim
	var dim := UIStyle.make_modal_scrim(close_picker, Vector2(1920, 1080))
	dim.name = "BackdropDim"
	add_child(dim)

	# Main Cozy Storybook v2 modal card
	_panel = Panel.new()
	_panel.name = "PickerPanel"
	_panel.position = Vector2(36, 24)
	_panel.size = Vector2(1848, 1032)
	UIStyle.apply_modal_card_style(_panel, 22, 0, 0)
	add_child(_panel)

	# Header: Title left, Counter pills center, Fill Random + Close (×) right (NO coral Clear hazard!)
	var title = Label.new()
	title.text = "Custom Scenario Builder"
	title.position = Vector2(28, 14)
	title.size = Vector2(460, 44)
	title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title.add_theme_font_size_override("font_size", 34)
	_panel.add_child(title)

	var subtitle = Label.new()
	subtitle.text = "Tap cats to toggle · Press & hold any cat for abilities" if UIStyle.is_mobile_web() else "Tap cats to toggle · Hover or hold any cat for abilities"
	subtitle.position = Vector2(30, 58)
	subtitle.size = Vector2(580, 26)
	subtitle.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	subtitle.add_theme_font_size_override("font_size", 18)
	_panel.add_child(subtitle)

	# Counter pills centered cleanly
	_normal_pill = PanelContainer.new()
	_normal_pill.name = "NormalCountPill"
	_normal_pill.position = Vector2(736, 20)
	_normal_pill.size = Vector2(256, 48)
	_normal_pill_lbl = Label.new()
	_normal_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_normal_pill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_normal_pill_lbl.add_theme_font_size_override("font_size", 22)
	_normal_pill.add_child(_normal_pill_lbl)
	_panel.add_child(_normal_pill)

	_star_pill = PanelContainer.new()
	_star_pill.name = "StarCountPill"
	_star_pill.position = Vector2(1008, 20)
	_star_pill.size = Vector2(248, 48)
	_star_pill_lbl = Label.new()
	_star_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_star_pill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_star_pill_lbl.add_theme_font_size_override("font_size", 22)
	_star_pill.add_child(_star_pill_lbl)
	_panel.add_child(_star_pill)

	# Right header actions: Dynamic Fill/Reroll + dedicated top-right × Close button
	_fill_btn = Button.new()
	_fill_btn.name = "FillRandomButton"
	_fill_btn.text = "Fill Random"
	_fill_btn.position = Vector2(1528, 20)
	_fill_btn.size = Vector2(224, 48)
	_fill_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_fill_btn, "cream", 21, 14)
	_fill_btn.pressed.connect(fill_random)
	_panel.add_child(_fill_btn)

	_close_btn = UIStyle.make_close_button(close_picker, 48, "Close Builder (Esc)")
	_close_btn.name = "ClosePickerButton"
	_close_btn.position = Vector2(1772, 20)
	_panel.add_child(_close_btn)

	# Header divider
	var top_div := UIStyle.make_divider(1800.0, 2.0)
	top_div.position = Vector2(24, 88)
	_panel.add_child(top_div)

	# Search & Trait Filter Bar
	_search_edit = LineEdit.new()
	_search_edit.name = "SearchCatsEdit"
	_search_edit.placeholder_text = "Search cats by name..."
	_search_edit.max_length = 32
	_search_edit.position = Vector2(28, 98)
	_search_edit.size = Vector2(300, 40)
	_search_edit.add_theme_stylebox_override("normal", UIStyle.make_panel_style(Color.WHITE, UIStyle.WOOD_BORDER, 10, 2, 0, 10, 4))
	_search_edit.add_theme_stylebox_override("focus", UIStyle.make_panel_style(Color.WHITE, UIStyle.FOCUS_RING_LIGHT, 10, 3, 0, 10, 4))
	_search_edit.add_theme_color_override("font_color", UIStyle.INK_DARK)
	_search_edit.add_theme_color_override("font_placeholder_color", UIStyle.INK_MUTED)
	_search_edit.add_theme_color_override("caret_color", UIStyle.WOOD_DARK)
	_search_edit.add_theme_font_size_override("font_size", 19)
	_search_edit.text_changed.connect(func(txt: String):
		_search_query = txt.strip_edges().to_lower()
		_apply_search_and_filter()
	)
	_panel.add_child(_search_edit)

	var filter_row := HBoxContainer.new()
	filter_row.name = "FilterBar"
	filter_row.position = Vector2(344, 98)
	filter_row.size = Vector2(616, 40)
	filter_row.add_theme_constant_override("separation", 10)
	_panel.add_child(filter_row)

	var filter_specs := [
		{"id": TraitFilter.ALL, "name": "FilterAll", "label": "All", "w": 80},
		{"id": TraitFilter.SELECTED, "name": "FilterSelected", "label": "Selected", "w": 118},
		{"id": TraitFilter.ACTIVE, "name": "FilterActive", "label": "Active Ability", "w": 168},
		{"id": TraitFilter.CASH, "name": "FilterCash", "label": "Cash", "w": 92},
		{"id": TraitFilter.QUIET, "name": "FilterQuiet", "label": "Quiet", "w": 96},
	]
	for spec in filter_specs:
		var fb := Button.new()
		fb.name = spec["name"]
		fb.text = spec["label"]
		fb.custom_minimum_size = Vector2(float(spec["w"]), 40)
		fb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var fid: int = int(spec["id"])
		fb.pressed.connect(func(): _set_trait_filter(fid))
		filter_row.add_child(fb)
		_filter_buttons[fid] = fb
	_update_filter_button_styles()

	_cap_toast_lbl = Label.new()
	_cap_toast_lbl.name = "CapToastLabel"
	_cap_toast_lbl.text = ""
	_cap_toast_lbl.position = Vector2(968, 98)
	_cap_toast_lbl.size = Vector2(852, 40)
	_cap_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cap_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cap_toast_lbl.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
	_cap_toast_lbl.add_theme_font_size_override("font_size", 19)
	_panel.add_child(_cap_toast_lbl)

	_cap_toast_timer = Timer.new()
	_cap_toast_timer.one_shot = true
	_cap_toast_timer.wait_time = 2.6
	_cap_toast_timer.timeout.connect(func():
		if is_instance_valid(_cap_toast_lbl):
			_cap_toast_lbl.text = ""
	)
	add_child(_cap_toast_timer)

	# Scrollable catalog inside recessed well
	var catalog_well := Panel.new()
	catalog_well.name = "CatalogWell"
	catalog_well.position = Vector2(24, 148)
	catalog_well.size = Vector2(1800, 774)
	catalog_well.add_theme_stylebox_override("panel", UIStyle.make_well_style(16, 0, 0))
	_panel.add_child(catalog_well)

	_scroll = ScrollContainer.new()
	_scroll.name = "CatCatalogScroll"
	_scroll.position = Vector2(8, 8)
	_scroll.size = Vector2(1784, 758)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	catalog_well.add_child(_scroll)

	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 18)
	_scroll.add_child(margin)

	var vbox = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	# Star Cats section
	_star_section_lbl = Label.new()
	_star_section_lbl.text = "★ Star Cats: Pick 1 or 2 (0 selected)"
	_star_section_lbl.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
	_star_section_lbl.add_theme_font_size_override("font_size", 24)
	vbox.add_child(_star_section_lbl)

	_star_grid = GridContainer.new()
	_star_grid.name = "StarCatsGrid"
	_star_grid.columns = 7
	_star_grid.add_theme_constant_override("h_separation", 14)
	_star_grid.add_theme_constant_override("v_separation", 12)
	vbox.add_child(_star_grid)

	# Mid spacer
	var mid_spacer = Control.new()
	mid_spacer.custom_minimum_size = Vector2(0, 6)
	vbox.add_child(mid_spacer)

	# Normal Cats section
	_normal_section_lbl = Label.new()
	_normal_section_lbl.text = "Normal Cats: Pick 12 (0 / 12 selected)"
	_normal_section_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_normal_section_lbl.add_theme_font_size_override("font_size", 24)
	vbox.add_child(_normal_section_lbl)

	_normal_grid = GridContainer.new()
	_normal_grid.name = "NormalCatsGrid"
	_normal_grid.columns = 7
	_normal_grid.add_theme_constant_override("h_separation", 14)
	_normal_grid.add_theme_constant_override("v_separation", 12)
	vbox.add_child(_normal_grid)

	_empty_search_lbl = Label.new()
	_empty_search_lbl.name = "EmptySearchLabel"
	_empty_search_lbl.visible = false
	_empty_search_lbl.text = "No cats match your current search or filter."
	_empty_search_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_search_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_search_lbl.position = Vector2(24, 340)
	_empty_search_lbl.size = Vector2(1752, 60)
	_empty_search_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_empty_search_lbl.add_theme_font_size_override("font_size", 24)
	catalog_well.add_child(_empty_search_lbl)

	# Footer divider
	var bot_div := UIStyle.make_divider(1800.0, 2.0)
	bot_div.position = Vector2(24, 932)
	_panel.add_child(bot_div)

	# Footer: HBoxContainer for Clear All + Undo Clear + Status (prevents UndoClear inflation collision!)
	var footer_left := HBoxContainer.new()
	footer_left.name = "FooterLeftRow"
	footer_left.position = Vector2(28, 948)
	footer_left.size = Vector2(770, 60)
	footer_left.add_theme_constant_override("separation", 12)
	_panel.add_child(footer_left)

	_clear_btn = Button.new()
	_clear_btn.name = "ClearButton"
	_clear_btn.text = "Clear All"
	_clear_btn.custom_minimum_size = Vector2(138, 60)
	_clear_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_clear_btn, "coral", 21, 14)
	_clear_btn.pressed.connect(clear_selection)
	footer_left.add_child(_clear_btn)

	_undo_clear_btn = Button.new()
	_undo_clear_btn.name = "UndoClearButton"
	_undo_clear_btn.visible = false
	_undo_clear_btn.text = "← Undo Clear"
	_undo_clear_btn.custom_minimum_size = Vector2(176, 60)
	_undo_clear_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_undo_clear_btn, "amber", 20, 14)
	_undo_clear_btn.pressed.connect(_on_undo_clear_pressed)
	footer_left.add_child(_undo_clear_btn)

	_status_lbl = Label.new()
	_status_lbl.name = "StatusLabel"
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_lbl.clip_text = true
	_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_lbl.add_theme_font_size_override("font_size", 22)
	footer_left.add_child(_status_lbl)

	_code_pill = PanelContainer.new()
	_code_pill.name = "ShareCodePill"
	_code_pill.visible = false
	_code_pill.position = Vector2(810, 948)
	_code_pill.size = Vector2(280, 60)
	_code_pill.add_theme_stylebox_override("panel", UIStyle.make_well_style(14, 12, 6))
	_code_pill_lbl = Label.new()
	_code_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_pill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_code_pill_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_code_pill_lbl.add_theme_font_size_override("font_size", 21)
	_code_pill.add_child(_code_pill_lbl)
	_panel.add_child(_code_pill)

	_copy_code_btn = Button.new()
	_copy_code_btn.name = "PickerCopyCodeButton"
	_copy_code_btn.text = "Copy Code"
	_copy_code_btn.visible = false
	_copy_code_btn.position = Vector2(1100, 948)
	_copy_code_btn.size = Vector2(168, 60)
	_copy_code_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_copy_code_btn, "cream", 21, 14)
	_copy_code_btn.pressed.connect(func():
		if not _share_code.is_empty():
			DisplayServer.clipboard_set(_share_code)
			_copy_code_btn.text = "Copied ✓"
			get_tree().create_timer(1.2).timeout.connect(func():
				if is_instance_valid(_copy_code_btn):
					_copy_code_btn.text = "Copy Code"
			)
	)
	_panel.add_child(_copy_code_btn)

	_done_btn = Button.new()
	_done_btn.name = "DoneButton"
	_done_btn.text = "Back"
	_done_btn.position = Vector2(1282, 946)
	_done_btn.size = Vector2(214, 64)
	_done_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_done_btn, "cream", 24, 16)
	_done_btn.pressed.connect(close_picker)
	_panel.add_child(_done_btn)

	_start_btn = Button.new()
	_start_btn.name = "StartCustomButton"
	_start_btn.text = "Start Scenario"
	_start_btn.position = Vector2(1510, 946)
	_start_btn.size = Vector2(314, 64)
	_start_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_start_btn, "green", 28, 16)
	_start_btn.pressed.connect(func():
		if is_selection_valid():
			if is_instance_valid(_shared_tooltip):
				_shared_tooltip.hide_tooltip()
			UIStyle.set_modal_active(self, false)
			visible = false
			start_requested.emit()
	)
	_panel.add_child(_start_btn)

	# Shared unclipped tooltip floating above ScrollContainer
	_shared_tooltip = CatTooltipScene.instantiate()
	_shared_tooltip.name = "SharedPickerTooltip"
	_shared_tooltip.z_index = UIStyle.Z_TOOLTIP
	_shared_tooltip.tooltip_delay = 0.15
	add_child(_shared_tooltip)

	_long_press_timer = Timer.new()
	_long_press_timer.wait_time = LONG_PRESS_DURATION
	_long_press_timer.one_shot = true
	_long_press_timer.timeout.connect(_on_picker_long_press_timeout)
	add_child(_long_press_timer)

func _set_trait_filter(mode: int) -> void:
	_trait_filter = mode
	_update_filter_button_styles()
	_apply_search_and_filter()

func _update_filter_button_styles() -> void:
	for fid in _filter_buttons.keys():
		var btn: Button = _filter_buttons[fid]
		if is_instance_valid(btn):
			UIStyle.style_button(btn, "amber" if fid == _trait_filter else "cream", 17, 12)
			btn.size.y = 40.0

func _matches_filter(key: String, cat: Cat) -> bool:
	if not _search_query.is_empty():
		var nm: String = cat.name.to_lower()
		var desc: String = cat.ability_description.to_lower()
		if not nm.contains(_search_query) and not desc.contains(_search_query):
			return false
	match _trait_filter:
		TraitFilter.SELECTED:
			return _selected_set.has(key)
		TraitFilter.ACTIVE:
			return cat.has_active_ability()
		TraitFilter.CASH:
			return cat.cash > 0 or cat.ability_type == Cat.AbilityType.SCORE_CASH or cat.ability_type == Cat.AbilityType.SHAKE_MARACAS or cat.ability_type == Cat.AbilityType.GAMBLE or cat.ability_type == Cat.AbilityType.GAMBLE_2D6
		TraitFilter.QUIET:
			return cat.trouble < 0 or cat.ability_type == Cat.AbilityType.SILENCE_CATS
		_:
			return true

func _apply_search_and_filter() -> void:
	var vis_stars := 0
	var vis_norms := 0
	for key in _tiles.keys():
		var info: Dictionary = _tiles[key]
		var btn: Button = info["button"]
		var cat: Cat = info["cat"]
		var show_tile: bool = _matches_filter(str(key), cat)
		btn.visible = show_tile
		if show_tile:
			if bool(info["is_star"]):
				vis_stars += 1
			else:
				vis_norms += 1
	if is_instance_valid(_star_section_lbl):
		_star_section_lbl.visible = vis_stars > 0
	if is_instance_valid(_star_grid):
		_star_grid.visible = vis_stars > 0
	if is_instance_valid(_normal_section_lbl):
		_normal_section_lbl.visible = vis_norms > 0
	if is_instance_valid(_normal_grid):
		_normal_grid.visible = vis_norms > 0
	if is_instance_valid(_empty_search_lbl):
		_empty_search_lbl.visible = (vis_stars + vis_norms) == 0

func _show_cap_feedback(msg: String, pill: Control) -> void:
	if is_instance_valid(_cap_toast_lbl):
		_cap_toast_lbl.text = msg
	if is_instance_valid(_cap_toast_timer):
		_cap_toast_timer.start()
	if is_instance_valid(pill):
		pill.pivot_offset = pill.size * 0.5
		var tw := create_tween()
		tw.tween_property(pill, "scale", Vector2(1.08, 1.08), 0.09).set_ease(Tween.EASE_OUT)
		tw.tween_property(pill, "scale", Vector2.ONE, 0.14).set_ease(Tween.EASE_IN_OUT)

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

func _realign_picker_cat_node(cat_node: Node, is_star: bool) -> void:
	# Center AnimatedSprite inside the 236x192 tile and keep internal pills cleanly inside left padding
	# Also hide CatInHouse's top-right StarIcon so top-left Star pill & top-right CheckBadge NEVER collide!
	var star_ic := cat_node.get_node_or_null("StarIcon")
	if star_ic is CanvasItem:
		star_ic.visible = false
	var shift_x := 10.0
	var top_badge_dy := 22.0 if is_star else 6.0
	var has_top_orb := false
	if "cat" in cat_node and cat_node.cat != null:
		has_top_orb = cat_node.cat.has_active_ability() or cat_node.cat.trouble != 0
	# Shift left stat pills in lockstep on Star Cats so AbilityBadge NEVER collides with Pop pill (Cat-Al-Gaib, Kirby Cat)
	var stat_dy := 22.0 if (is_star and has_top_orb) else (10.0 if is_star else 4.0)
	for n_name in ["PopularityLabel", "CashLabel"]:
		var nd := cat_node.get_node_or_null(n_name)
		if nd is Control or nd is Node2D:
			nd.position.x += shift_x
			nd.position.y += stat_dy
	if "_pop_pill" in cat_node and is_instance_valid(cat_node._pop_pill):
		cat_node._pop_pill.position += Vector2(shift_x, stat_dy)
	if "_cash_pill" in cat_node and is_instance_valid(cat_node._cash_pill):
		cat_node._cash_pill.position += Vector2(shift_x, stat_dy)
	for n_name in ["AbilityIcon", "NoiseIcon", "NoiseIcon2"]:
		var nd := cat_node.get_node_or_null(n_name)
		if nd is Control or nd is Node2D:
			nd.position.x += shift_x
			nd.position.y += top_badge_dy
	if "_ability_badge" in cat_node and is_instance_valid(cat_node._ability_badge):
		cat_node._ability_badge.position += Vector2(shift_x, top_badge_dy)
	if "_noise_badge" in cat_node and is_instance_valid(cat_node._noise_badge):
		cat_node._noise_badge.position += Vector2(shift_x, top_badge_dy)
	if "_noise_count_label" in cat_node and is_instance_valid(cat_node._noise_count_label):
		cat_node._noise_count_label.position += Vector2(shift_x, top_badge_dy)

func _add_cat_tile(grid: GridContainer, key: String, cat: Cat, is_star: bool) -> void:
	var tile = Button.new()
	tile.name = "Tile_" + key
	tile.custom_minimum_size = Vector2(236, 192)
	tile.clip_contents = true
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tile.focus_mode = Control.FOCUS_ALL
	tile.add_theme_stylebox_override("focus", UIStyle.make_focus_ring_style(14, false))
	grid.add_child(tile)

	var cat_node = CatInHouseScene.instantiate()
	cat_node.cat = cat
	cat_node.show_name = false
	# AnimatedSprite sits at local x=104 -> tile x = 16 + 104 = 120 (dead-center of 236px tile!)
	var is_tall_cat := cat.name == "Stretch Cat" or cat.name == "Hero Cat"
	if is_tall_cat:
		cat_node.scale = Vector2(0.88, 0.88)
		cat_node.position = Vector2(26, 20)
	else:
		cat_node.position = Vector2(16, 12)
	tile.add_child(cat_node)
	_set_mouse_filter_recursive(cat_node, Control.MOUSE_FILTER_IGNORE)
	_realign_picker_cat_node(cat_node, is_star)

	# Top-left gold "★ Star" pill (z_index=20 above tall sprites, clear of CheckBadge!)
	if is_star:
		var star_pill := PanelContainer.new()
		star_pill.name = "StarTag"
		star_pill.z_index = 20
		star_pill.position = Vector2(8, 6)
		star_pill.size = Vector2(78, 26)
		star_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFE17D"), Color("#C98200"), 10, 2, 0, 6, 1))
		var star_lbl := Label.new()
		star_lbl.text = "★ Star"
		star_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		star_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		star_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star_lbl.add_theme_color_override("font_color", Color("#7A4A00"))
		star_lbl.add_theme_font_size_override("font_size", 14)
		star_pill.add_child(star_lbl)
		tile.add_child(star_pill)

	# Bottom name + labeled "X Pop" shop cost pill
	var name_lbl = Label.new()
	name_lbl.text = cat.name
	name_lbl.position = Vector2(10, 152)
	name_lbl.size = Vector2(146, 32)
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
	name_lbl.add_theme_font_size_override("font_size", 16)
	tile.add_child(name_lbl)

	var cost_pill = PanelContainer.new()
	cost_pill.position = Vector2(160, 154)
	cost_pill.size = Vector2(68, 28)
	cost_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#3F2433"), Color("#C98200"), 8, 2, 0, 4, 1))
	var cost_lbl = Label.new()
	cost_lbl.text = "%d Pop" % cat.cost
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_lbl.add_theme_color_override("font_color", UIStyle.POP_COLOR)
	cost_lbl.add_theme_font_size_override("font_size", 14)
	cost_pill.add_child(cost_lbl)
	tile.add_child(cost_pill)

	# Top-right selection badge (clear of StarTag!)
	var check_badge = PanelContainer.new()
	check_badge.name = "CheckBadge"
	check_badge.visible = true
	check_badge.z_index = 20
	check_badge.position = Vector2(198, 6)
	check_badge.size = Vector2(30, 30)
	check_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check_badge.add_theme_stylebox_override("panel", _check_off_sb)
	var check_lbl = Label.new()
	check_lbl.text = ""
	check_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	check_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	check_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	check_lbl.add_theme_color_override("font_color", Color.WHITE)
	check_lbl.add_theme_font_size_override("font_size", 18)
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
		if not toggle_cat(key):
			if is_star:
				_show_cap_feedback("★ Star cap (%d/%d) reached - tap a selected Star Cat to swap!" % [GameConstants.CUSTOM_MAX_STAR_COUNT, GameConstants.CUSTOM_MAX_STAR_COUNT], _star_pill)
			else:
				_show_cap_feedback("Normal cap (%d/%d) reached - tap a selected Normal Cat to swap!" % [GameConstants.CUSTOM_NORMAL_COUNT, GameConstants.CUSTOM_NORMAL_COUNT], _normal_pill)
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
		"check_lbl": check_lbl,
		"cat_node": cat_node,
		"cat": cat,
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
	_undo_clear_backup.clear()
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
		_undo_clear_backup.clear()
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
	_undo_clear_backup.clear()
	_selected_set[key] = true
	_refresh_all_visuals()
	selection_changed.emit(get_selected_keys())
	return true

func fill_random() -> void:
	var counts = get_counts()
	var pure_random: bool = is_selection_valid() or (counts["normal"] == 0 and counts["star"] == 0)
	_undo_clear_backup.clear()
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
	if not _selected_set.is_empty():
		_undo_clear_backup = get_selected_keys()
	last_selection_was_pure_random = false
	_selected_set.clear()
	_refresh_all_visuals()
	selection_changed.emit(get_selected_keys())

func _on_undo_clear_pressed() -> void:
	if _undo_clear_backup.is_empty():
		return
	var restored := _undo_clear_backup.duplicate()
	_undo_clear_backup.clear()
	_selected_set.clear()
	for k in restored:
		if _cat_is_star.has(k):
			_selected_set[k] = true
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
	UIStyle.raise_modal(get_parent(), self)
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = 0
	if is_instance_valid(_cap_toast_lbl):
		_cap_toast_lbl.text = ""
	_refresh_all_visuals()
	UIStyle.trap_modal_focus(self)

func close_picker() -> void:
	if is_instance_valid(_long_press_timer):
		_long_press_timer.stop()
	_long_press_tile = null
	_long_press_cat_node = null
	_long_press_triggered_key = ""
	_dismiss_pinned_tooltip()
	visible = false
	UIStyle.set_modal_active(self, false)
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

	# Dynamic non-destructive Fill button label
	if is_instance_valid(_fill_btn):
		if valid:
			_fill_btn.text = "Reroll Random"
		elif normal_n + star_n > 0:
			_fill_btn.text = "Fill Remaining"
		else:
			_fill_btn.text = "Fill Random"

	var normal_full = normal_n >= GameConstants.CUSTOM_NORMAL_COUNT
	var star_full = star_n >= GameConstants.CUSTOM_MAX_STAR_COUNT

	for key in _tiles.keys():
		var info: Dictionary = _tiles[key]
		var btn: Button = info["button"]
		var badge: PanelContainer = info["check_badge"]
		var check_lbl: Label = info["check_lbl"]
		var is_star: bool = info["is_star"]
		var is_sel = _selected_set.has(key)
		badge.add_theme_stylebox_override("panel", _check_on_sb if is_sel else _check_off_sb)
		check_lbl.text = "✓" if is_sel else ""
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
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	# Undo Clear & Clear All state (FooterLeftRow HBoxContainer auto-reflows StatusLabel!)
	var show_undo := _selected_set.is_empty() and not _undo_clear_backup.is_empty()
	if is_instance_valid(_clear_btn):
		_clear_btn.disabled = _selected_set.is_empty()
	if is_instance_valid(_undo_clear_btn):
		_undo_clear_btn.visible = show_undo

	# Footer status, explicit Done/Save Draft label & Start button
	if valid:
		var star_word = "cat" if star_n == 1 else "cats"
		_status_lbl.text = "✓ Ready! %d Normal + %d ★ Star %s selected." % [normal_n, star_n, star_word]
		_status_lbl.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
		_done_btn.text = "Save & Back"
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
		_done_btn.text = "Save Draft" if (normal_n + star_n) > 0 else "Back"

	_start_btn.disabled = not valid
	_start_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if valid else Control.CURSOR_ARROW
	_update_share_code_badge()
	_apply_search_and_filter()
