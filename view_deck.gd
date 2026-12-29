extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const CatInHouseScript = preload("res://cat_in_house.gd")
const CatInShopScript = preload("res://cat_in_shop.gd")
const FishIconTexture = preload("res://sprites/icons/fishing-pole.png")

const DECK_SLOT_SIZE := Vector2(206.0, 212.0)
const DECK_SPRITE_POS := Vector2(103.0, 82.0)
const DECK_SPRITE_SCALE_MULT: float = 0.65
const RISK_BAR_WIDTH: float = 388.0

@export var cat_in_house: PackedScene
var sprites: Array[Node] = []
var _toggle_timers: Array[Timer] = []
var _is_pick_mode: bool = false
var _last_cats: Array[Cat] = []
var _last_title_override: String = ""
var _display_to_original: Dictionary = {}

var _active_filter: String = "all"
var _active_sort: String = "default"
var _search_query: String = ""
var _filter_buttons: Dictionary = {}
var _sort_buttons: Dictionary = {}
var _search_edit: LineEdit = null
var _close_btn: Button = null
var _fetch_icon_badge: PanelContainer = null

var _risk_title_label: Label = null
var _risk_pct_pill: PanelContainer = null
var _risk_pct_label: Label = null
var _risk_desc_label: Label = null
var _risk_bar_fill: ColorRect = null
var _comp_star_val: Label = null
var _comp_active_val: Label = null
var _comp_quiet_val: Label = null
var _comp_noisy_val: Label = null
var _tot_pop_val: Label = null
var _tot_cash_val: Label = null

signal picked_cat(cat)

func _ready() -> void:
	_apply_theme()

func _apply_theme() -> void:
	var font := UIStyle.get_font()
	$BackdropDim.color = UIStyle.SCRIM_COLOR

	$HeaderPanel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 20, 4, 8, 16, 10))
	$HeaderPanel/TitleLabel.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	$HeaderPanel/TitleLabel.add_theme_font_size_override("font_size", 34)
	$HeaderPanel/SubtitleLabel.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	$HeaderPanel/SubtitleLabel.add_theme_font_size_override("font_size", 18)

	# Fetch icon badge shown left of title only in pick mode
	_fetch_icon_badge = PanelContainer.new()
	_fetch_icon_badge.name = "FetchIconBadge"
	_fetch_icon_badge.position = Vector2(20, 17)
	_fetch_icon_badge.size = Vector2(44, 44)
	_fetch_icon_badge.visible = false
	_fetch_icon_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fetch_icon_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#0891B2"), Color("#0E7490"), 12, 2, 0, 8, 8))
	$HeaderPanel.add_child(_fetch_icon_badge)

	var f_ic := TextureRect.new()
	f_ic.texture = FishIconTexture
	f_ic.custom_minimum_size = Vector2(26, 26)
	f_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	f_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	f_ic.modulate = Color.WHITE
	_fetch_icon_badge.add_child(f_ic)

	# Sort pills in HeaderPanel right side
	var sort_box := HBoxContainer.new()
	sort_box.name = "SortBar"
	sort_box.position = Vector2(1438, 19)
	sort_box.size = Vector2(338, 40)
	sort_box.alignment = BoxContainer.ALIGNMENT_END
	sort_box.add_theme_constant_override("separation", 6)
	$HeaderPanel.add_child(sort_box)

	var sort_specs := [
		{"key": "default", "label": "Default"},
		{"key": "pop", "label": "Pop"},
		{"key": "cash", "label": "Cash"},
	]
	_sort_buttons.clear()
	for sp in sort_specs:
		var btn := Button.new()
		btn.name = "Sort_" + sp["key"]
		btn.text = sp["label"]
		btn.custom_minimum_size = Vector2(0, 36)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.focus_mode = Control.FOCUS_NONE
		if font:
			btn.add_theme_font_override("font", font)
		var key: String = sp["key"]
		btn.pressed.connect(func():
			_active_sort = key
			_refresh_sort_buttons()
			_rebuild_grid()
		)
		sort_box.add_child(btn)
		_sort_buttons[key] = btn

	_close_btn = UIStyle.make_close_button(_on_exit_pressed, 46, "Close (Esc)")
	_close_btn.position = Vector2(1788, 16)
	$HeaderPanel.add_child(_close_btn)

	$DeckCard.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 4, 10, 0, 0))
	$DeckCard/EmptyLabel.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	$DeckCard/EmptyLabel.add_theme_font_size_override("font_size", 30)

	_setup_filter_toolbar()
	_setup_sidebar_cards()
	_refresh_sort_buttons()
	_refresh_filter_buttons()
	UIStyle.style_button($Exit, "cream", 36, 20)

func _setup_filter_toolbar() -> void:
	var font := UIStyle.get_font()
	var filter_box := HBoxContainer.new()
	filter_box.name = "FilterBar"
	filter_box.position = Vector2(24, 15)
	filter_box.size = Vector2(980, 42)
	filter_box.add_theme_constant_override("separation", 8)
	$DeckCard.add_child(filter_box)

	var specs := [
		{"key": "all", "label": "All"},
		{"key": "star", "label": "★ Star"},
		{"key": "active", "label": "Active"},
		{"key": "noisy", "label": "Noisy"},
		{"key": "quiet", "label": "Quiet"},
	]
	_filter_buttons.clear()
	for sp in specs:
		var btn := Button.new()
		btn.name = "Filter_" + sp["key"]
		btn.text = sp["label"]
		btn.custom_minimum_size = Vector2(0, 38)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.focus_mode = Control.FOCUS_NONE
		if font:
			btn.add_theme_font_override("font", font)
		var key: String = sp["key"]
		btn.pressed.connect(func():
			_active_filter = key
			_refresh_filter_buttons()
			_rebuild_grid()
		)
		filter_box.add_child(btn)
		_filter_buttons[key] = btn

	_search_edit = LineEdit.new()
	_search_edit.name = "SearchInput"
	_search_edit.placeholder_text = "Search deck..."
	_search_edit.position = Vector2(1040, 14)
	_search_edit.size = Vector2(328, 42)
	_search_edit.clear_button_enabled = true
	_search_edit.add_theme_font_size_override("font_size", 16)
	_search_edit.text_changed.connect(func(new_text: String):
		_search_query = new_text
		_rebuild_grid()
	)
	$DeckCard.add_child(_search_edit)

func _style_pill_group(btn_map: Dictionary, active_key: String, font_sz: int) -> void:
	for key in btn_map.keys():
		var btn: Button = btn_map[key]
		if not is_instance_valid(btn):
			continue
		var active: bool = (key == active_key)
		var bg := UIStyle.WOOD_DARK if active else UIStyle.CREAM_BG_ALT
		var hv := Color("#5A3520") if active else Color("#FFE7BC")
		var bd := UIStyle.WOOD_DARK if active else UIStyle.WOOD_SUBTLE
		var ink := UIStyle.CREAM_BG if active else UIStyle.WOOD_DARK
		btn.add_theme_stylebox_override("normal", UIStyle.make_panel_style(bg, bd, 18, 2, 0, 14, 4))
		btn.add_theme_stylebox_override("hover", UIStyle.make_panel_style(hv, UIStyle.WOOD_BORDER, 18, 2, 0, 14, 4))
		btn.add_theme_stylebox_override("pressed", UIStyle.make_panel_style(bg, bd, 18, 2, 0, 14, 4))
		btn.add_theme_color_override("font_color", ink)
		btn.add_theme_color_override("font_hover_color", ink)
		btn.add_theme_color_override("font_pressed_color", ink)
		btn.add_theme_font_size_override("font_size", font_sz)

func _refresh_filter_buttons() -> void:
	_style_pill_group(_filter_buttons, _active_filter, 15)

func _refresh_sort_buttons() -> void:
	_style_pill_group(_sort_buttons, _active_sort, 14)

func _setup_sidebar_cards() -> void:
	var font := UIStyle.get_font()

	# Card 1: Next-Draw Noise Risk / Deck Noise Ratio
	var risk_card := Panel.new()
	risk_card.name = "RiskCard"
	risk_card.position = Vector2(1452, 118)
	risk_card.size = Vector2(432, 176)
	risk_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 4, 10, 0, 0))
	add_child(risk_card)

	_risk_title_label = Label.new()
	_risk_title_label.text = "Next-Draw Noise Risk"
	_risk_title_label.position = Vector2(20, 16)
	_risk_title_label.size = Vector2(300, 34)
	_risk_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_risk_title_label.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_risk_title_label.add_theme_font_size_override("font_size", 21)
	if font:
		_risk_title_label.add_theme_font_override("font", font)
	risk_card.add_child(_risk_title_label)

	_risk_pct_pill = PanelContainer.new()
	_risk_pct_pill.position = Vector2(328, 16)
	_risk_pct_pill.size = Vector2(84, 34)
	risk_card.add_child(_risk_pct_pill)

	_risk_pct_label = Label.new()
	_risk_pct_label.text = "0%"
	_risk_pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_risk_pct_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_risk_pct_label.add_theme_color_override("font_color", Color.WHITE)
	_risk_pct_label.add_theme_font_size_override("font_size", 17)
	if font:
		_risk_pct_label.add_theme_font_override("font", font)
	_risk_pct_pill.add_child(_risk_pct_label)

	_risk_desc_label = Label.new()
	_risk_desc_label.text = "0 Noisy out of 0 cats"
	_risk_desc_label.position = Vector2(22, 66)
	_risk_desc_label.size = Vector2(388, 28)
	_risk_desc_label.add_theme_color_override("font_color", UIStyle.INK_DARK)
	_risk_desc_label.add_theme_font_size_override("font_size", 17)
	if font:
		_risk_desc_label.add_theme_font_override("font", font)
	risk_card.add_child(_risk_desc_label)

	var risk_track := Panel.new()
	risk_track.position = Vector2(22, 108)
	risk_track.size = Vector2(RISK_BAR_WIDTH, 18)
	risk_track.clip_contents = true
	risk_track.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.SURFACE_COCOA, UIStyle.WOOD_BORDER, 9, 2, 0, 0, 0))
	risk_card.add_child(risk_track)

	_risk_bar_fill = ColorRect.new()
	_risk_bar_fill.position = Vector2(2, 2)
	_risk_bar_fill.size = Vector2(0, 14)
	_risk_bar_fill.color = UIStyle.BTN_GREEN
	risk_track.add_child(_risk_bar_fill)

	# Card 2: Deck Composition Breakdown
	var comp_card := Panel.new()
	comp_card.name = "CompositionCard"
	comp_card.position = Vector2(1452, 308)
	comp_card.size = Vector2(432, 320)
	comp_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 4, 10, 0, 0))
	add_child(comp_card)

	var comp_title := Label.new()
	comp_title.text = "Deck Composition"
	comp_title.position = Vector2(20, 16)
	comp_title.size = Vector2(392, 34)
	comp_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	comp_title.add_theme_font_size_override("font_size", 22)
	if font:
		comp_title.add_theme_font_override("font", font)
	comp_card.add_child(comp_title)

	_comp_star_val = _add_comp_row(comp_card, 64, "★ Star Cats (Win 4)", UIStyle.POP_TEXT_ON_CREAM, font)
	_comp_active_val = _add_comp_row(comp_card, 124, "Active Abilities", UIStyle.ABILITY_COLOR_ON_CREAM, font)
	_comp_quiet_val = _add_comp_row(comp_card, 184, "Quiet (-1 ♫)", UIStyle.CASH_TEXT_ON_CREAM, font)
	_comp_noisy_val = _add_comp_row(comp_card, 244, "Noisy Cats (♫)", UIStyle.NOISE_COLOR, font)

	# Card 3: Output Potential
	var tot_card := Panel.new()
	tot_card.name = "TotalsCard"
	tot_card.position = Vector2(1452, 642)
	tot_card.size = Vector2(432, 188)
	tot_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, UIStyle.WOOD_BORDER, 22, 4, 8, 0, 0))
	add_child(tot_card)

	var tot_title := Label.new()
	tot_title.text = "Output Potential"
	tot_title.position = Vector2(20, 16)
	tot_title.size = Vector2(392, 32)
	tot_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	tot_title.add_theme_font_size_override("font_size", 21)
	if font:
		tot_title.add_theme_font_override("font", font)
	tot_card.add_child(tot_title)

	_tot_pop_val = _add_kpi_tile(tot_card, Vector2(20, 62), "Total Pop", UIStyle.POP_TEXT_ON_CREAM, font)
	_tot_cash_val = _add_kpi_tile(tot_card, Vector2(222, 62), "Total Cash", UIStyle.CASH_TEXT_ON_CREAM, font)

func _add_comp_row(parent: Panel, y_pos: float, label_text: String, val_color: Color, font: Font) -> Label:
	var row := Panel.new()
	row.position = Vector2(20, y_pos)
	row.size = Vector2(392, 48)
	row.add_theme_stylebox_override("panel", UIStyle.make_well_style(12, 12, 6))
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.position = Vector2(14, 6)
	lbl.size = Vector2(260, 36)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
	lbl.add_theme_font_size_override("font_size", 17)
	if font:
		lbl.add_theme_font_override("font", font)
	row.add_child(lbl)

	var val := Label.new()
	val.text = "0"
	val.position = Vector2(276, 6)
	val.size = Vector2(102, 36)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val.add_theme_color_override("font_color", val_color)
	val.add_theme_font_size_override("font_size", 19)
	if font:
		val.add_theme_font_override("font", font)
	row.add_child(val)
	return val

func _add_kpi_tile(parent: Panel, pos: Vector2, caption: String, val_color: Color, font: Font) -> Label:
	var tile := Panel.new()
	tile.position = pos
	tile.size = Vector2(190, 104)
	tile.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_SUBTLE, 14, 2, 0, 0, 0))
	parent.add_child(tile)

	var cap := Label.new()
	cap.text = caption
	cap.position = Vector2(8, 12)
	cap.size = Vector2(174, 24)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	cap.add_theme_font_size_override("font_size", 14)
	if font:
		cap.add_theme_font_override("font", font)
	tile.add_child(cap)

	var val := Label.new()
	val.text = "+0"
	val.position = Vector2(8, 42)
	val.size = Vector2(174, 48)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val.add_theme_color_override("font_color", val_color)
	val.add_theme_font_size_override("font_size", 30)
	if font:
		val.add_theme_font_override("font", font)
	tile.add_child(val)
	return val

func _cat_group_key(c: Cat) -> String:
	# Exclude volatile quantum trouble state so identical Schrödinger's cats always group cleanly
	var trouble_key: int = 0 if c.is_quantum() else c.trouble
	return "%s|%d|%d|%d|%s|%d|%s|%s" % [
		c.name,
		c.popularity,
		c.cash,
		trouble_key,
		str(c.star),
		int(c.ability_type),
		str(c.ability_used),
		str(c.silenced),
	]

func _sort_deck_groups(a: Dictionary, b: Dictionary) -> bool:
	var ca: Cat = a["cat"]
	var cb: Cat = b["cat"]
	if _active_sort == "pop":
		if ca.popularity != cb.popularity:
			return ca.popularity > cb.popularity
		return ca.name < cb.name
	if _active_sort == "cash":
		if ca.cash != cb.cash:
			return ca.cash > cb.cash
		return ca.name < cb.name
	if ca.star != cb.star:
		return ca.star
	var a_act = ca.has_active_ability()
	var b_act = cb.has_active_ability()
	if a_act != b_act:
		return a_act
	if ca.cost != cb.cost:
		return ca.cost < cb.cost
	if ca.name != cb.name:
		return ca.name < cb.name
	return ca.popularity > cb.popularity

func _update_sidebar_stats(cats: Array[Cat]) -> void:
	var total: int = 0
	var noisy: int = 0
	var stars: int = 0
	var active: int = 0
	var quiet: int = 0
	var tot_pop: int = 0
	var tot_cash: int = 0
	for c in cats:
		if c == null:
			continue
		total += 1
		if c.star:
			stars += 1
		if c.has_active_ability():
			active += 1
		if c.trouble < 0:
			quiet += 1
		if (c.trouble > 0 and not c.silenced) or c.ability_type == Cat.AbilityType.SET_NOISE_TWO or c.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE:
			noisy += 1
		if not c.is_quantum():
			tot_pop += c.popularity
			tot_cash += c.cash

	var is_full_deck := _last_title_override.begins_with("Your Deck")
	_risk_title_label.text = "Deck Noise Ratio" if is_full_deck else "Next-Draw Noise Risk"
	var pct: int = int(round((float(noisy) / float(total)) * 100.0)) if total > 0 else 0
	_risk_pct_label.text = "%d%%" % pct
	var risk_col := UIStyle.BTN_GREEN if pct <= 20 else (UIStyle.NOISE_WARN if pct <= 40 else UIStyle.NOISE_PILL_BG)
	_risk_pct_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(risk_col, UIStyle.CREAM_BG, 10, 2, 0, 8, 2))
	_risk_desc_label.text = "%d Noisy out of %d cats %s" % [noisy, total, "in deck" if is_full_deck else "outside"]
	_risk_bar_fill.color = risk_col
	_risk_bar_fill.size.x = (RISK_BAR_WIDTH - 4.0) * clampf(float(pct) / 100.0, 0.0, 1.0)

	_comp_star_val.text = "%d / %d" % [stars, GameConstants.STARS_TO_WIN]
	_comp_active_val.text = str(active)
	_comp_quiet_val.text = str(quiet)
	_comp_noisy_val.text = str(noisy)
	_tot_pop_val.text = ("+%d" % tot_pop) if tot_pop >= 0 else str(tot_pop)
	_tot_cash_val.text = ("+$%d" % tot_cash) if tot_cash >= 0 else ("-$%d" % abs(tot_cash))

func _apply_mode_chrome(total_count: int) -> void:
	if not _last_title_override.is_empty():
		$HeaderPanel/TitleLabel.text = _last_title_override
	elif _is_pick_mode:
		$HeaderPanel/TitleLabel.text = "Pick a Cat to Fetch (%d)" % total_count
	else:
		$HeaderPanel/TitleLabel.text = "Cats Outside (%d)" % total_count

	if _is_pick_mode:
		$HeaderPanel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#E0F7FA"), Color("#0891B2"), 20, 4, 10, 16, 10))
		_fetch_icon_badge.visible = true
		$HeaderPanel/TitleLabel.offset_left = 76.0
		$HeaderPanel/TitleLabel.add_theme_color_override("font_color", Color("#0E5A6D"))
		$HeaderPanel/SubtitleLabel.text = "Click any card to invite it in · Click i to inspect safely"
		$HeaderPanel/SubtitleLabel.add_theme_color_override("font_color", Color("#155E75"))
		$Exit.text = "Cancel Fetch"
		UIStyle.style_button($Exit, "coral", 34, 20)
	else:
		$HeaderPanel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 20, 4, 8, 16, 10))
		_fetch_icon_badge.visible = false
		$HeaderPanel/TitleLabel.offset_left = 24.0
		$HeaderPanel/TitleLabel.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		$HeaderPanel/SubtitleLabel.text = "Click outside or Esc to close · Hover or tap any cat for abilities"
		$HeaderPanel/SubtitleLabel.add_theme_color_override("font_color", UIStyle.INK_MUTED)
		$Exit.text = "← Back"
		UIStyle.style_button($Exit, "cream", 36, 20)

func draw_cats(cats: Array[Cat], pick_cat: bool, title_override: String = "") -> void:
	_is_pick_mode = pick_cat
	_last_cats = cats.duplicate()
	_last_title_override = title_override
	_active_filter = "all"
	_active_sort = "default"
	_search_query = ""
	if is_instance_valid(_search_edit):
		_search_edit.text = ""
	_refresh_filter_buttons()
	_refresh_sort_buttons()
	_apply_mode_chrome(cats.size())
	_update_sidebar_stats(cats)
	_rebuild_grid()

func _rebuild_grid() -> void:
	_clear_entries()
	var grid: GridContainer = $DeckCard/DeckScroll/DeckMargin/DeckGrid
	$DeckCard/DeckScroll.scroll_vertical = 0

	if _last_cats.is_empty():
		$DeckCard/EmptyLabel.text = "No cats here right now!"
		$DeckCard/EmptyLabel.visible = true
		return

	# Group identical copies while keeping buffed/distinct variants separate
	var grouped: Dictionary = {}
	var groups: Array[Dictionary] = []
	for c in _last_cats:
		if c == null:
			continue
		var k := _cat_group_key(c)
		if grouped.has(k):
			grouped[k]["count"] += 1
		else:
			var entry := {"cat": c, "count": 1}
			grouped[k] = entry
			groups.append(entry)
	groups.sort_custom(_sort_deck_groups)

	var q := _search_query.strip_edges().to_lower()
	var filtered: Array[Dictionary] = []
	for entry in groups:
		var c: Cat = entry["cat"]
		var ok := true
		match _active_filter:
			"star":
				ok = c.star
			"active":
				ok = c.has_active_ability()
			"noisy":
				ok = (c.trouble > 0 and not c.silenced) or c.ability_type == Cat.AbilityType.SET_NOISE_TWO or c.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE
			"quiet":
				ok = c.trouble < 0
		if ok and not q.is_empty():
			var role_txt := str(CatInShopScript.get_role_badge_info(c).get("text", "")).to_lower()
			ok = c.name.to_lower().contains(q) or role_txt.contains(q) or c.ability_description.to_lower().contains(q)
		if ok:
			filtered.append(entry)

	if filtered.is_empty():
		$DeckCard/EmptyLabel.text = "No cats match the current filter."
		$DeckCard/EmptyLabel.visible = true
		return
	$DeckCard/EmptyLabel.visible = false

	var font := UIStyle.get_font()
	for entry in filtered:
		var orig_cat: Cat = entry["cat"]
		var count: int = entry["count"]
		# Duplicate quantum cats for visual animation so we never mutate live cats_outside.trouble!
		var display_cat: Cat = orig_cat.duplicate(true) if orig_cat.is_quantum() else orig_cat

		var slot := Panel.new()
		slot.custom_minimum_size = DECK_SLOT_SIZE
		slot.mouse_filter = Control.MOUSE_FILTER_PASS
		var base_bg := Color("#FFF2C2") if orig_cat.star else UIStyle.CREAM_BG_ALT
		var base_bd := Color("#D4900A") if orig_cat.star else Color(0.48, 0.29, 0.16, 0.42)
		var base_w := 3 if orig_cat.star else 2
		var base_sb := UIStyle.make_panel_style(base_bg, base_bd, 15, base_w, 2, 0, 0)
		var hover_sb := UIStyle.make_panel_style(
			Color("#ECFEFF") if _is_pick_mode else base_bg,
			Color("#0891B2") if _is_pick_mode else UIStyle.WOOD_BORDER,
			15, 3, 6, 0, 0
		)
		slot.add_theme_stylebox_override("panel", base_sb)
		grid.add_child(slot)

		# Full-card CatInHouse hit area so 100% of the card (including name!) is clickable in Fetch mode
		var cat_in_house_instance = cat_in_house.instantiate()
		sprites.append(cat_in_house_instance)
		_display_to_original[display_cat] = orig_cat
		cat_in_house_instance.cat = display_cat
		cat_in_house_instance.show_name = false
		cat_in_house_instance.position = Vector2.ZERO
		cat_in_house_instance.size = DECK_SLOT_SIZE
		cat_in_house_instance.mouse_filter = Control.MOUSE_FILTER_PASS
		cat_in_house_instance.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if _is_pick_mode:
			cat_in_house_instance.click_action_enabled = true
			cat_in_house_instance.connect("click_cat", _on_click_cat)
		slot.add_child(cat_in_house_instance)
		_prepare_hosted_deck_cat(cat_in_house_instance)

		# Clean Top Stat Bar (8px clear of border — zero clipping on Star Cats!)
		var top_bar := HBoxContainer.new()
		top_bar.name = "TopStatBar"
		top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_bar.position = Vector2(8, 7)
		top_bar.size = Vector2(190, 26)
		top_bar.add_theme_constant_override("separation", 4)
		slot.add_child(top_bar)

		var left_stats := HBoxContainer.new()
		left_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
		left_stats.add_theme_constant_override("separation", 4)
		top_bar.add_child(left_stats)

		var spacer := Control.new()
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_bar.add_child(spacer)

		var right_stats := HBoxContainer.new()
		right_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right_stats.add_theme_constant_override("separation", 4)
		top_bar.add_child(right_stats)

		CatInShopScript.build_stat_chips(display_cat, left_stats, right_stats, font, count <= 1)

		# Compact top-right corner CountBadge (46x26 — NEVER occludes the cat sprite!)
		if count > 1:
			var badge := Panel.new()
			badge.name = "CountBadge"
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.position = Vector2(152, 7)
			badge.size = Vector2(46, 26)
			badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.WOOD_DARK, UIStyle.CREAM_BG, 13, 2, 2, 0, 0))
			slot.add_child(badge)

			var badge_lbl := Label.new()
			badge_lbl.text = "×%d" % count
			badge_lbl.size = Vector2(46, 26)
			badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge_lbl.add_theme_color_override("font_color", UIStyle.CREAM_BG)
			badge_lbl.add_theme_font_size_override("font_size", 15)
			if font:
				badge_lbl.add_theme_font_override("font", font)
			badge.add_child(badge_lbl)

			if orig_cat.star:
				var star_sb := UIStyle.make_panel_style(UIStyle.BTN_STAR, Color("#9A6000"), 9, 2, 0, 5, 1)
				var s_chip := CatInShopScript._make_mini_chip("★", star_sb, Color("#4A2800"), font, null)
				s_chip.position = Vector2(124, 8)
				slot.add_child(s_chip)
				top_bar.size.x = 116.0
			else:
				top_bar.size.x = 140.0

		# Auto-fit single-line Cat Name
		var name_lbl := Label.new()
		name_lbl.name = "DeckNameLabel"
		name_lbl.text = orig_cat.name
		name_lbl.position = Vector2(8, 138)
		name_lbl.size = Vector2(190, 24)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		var n_sz := 16 if orig_cat.name.length() <= 13 else 14
		name_lbl.add_theme_font_size_override("font_size", n_sz)
		if font:
			name_lbl.add_theme_font_override("font", font)
		slot.add_child(name_lbl)

		# 1-Line semantic Role Micro-Tag
		var role_center := CenterContainer.new()
		role_center.position = Vector2(8, 166)
		role_center.size = Vector2(190, 28)
		role_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(role_center)

		var role_info := CatInShopScript.get_role_badge_info(orig_cat)
		var role_pill := PanelContainer.new()
		role_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		role_center.add_child(role_pill)

		var role_lbl := Label.new()
		role_lbl.text = str(role_info.get("text", "Stats"))
		role_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		role_lbl.add_theme_font_size_override("font_size", 12)
		if font:
			role_lbl.add_theme_font_override("font", font)
		role_pill.add_child(role_lbl)
		CatInShopScript.apply_role_pill_style(role_pill, role_lbl, null, str(role_info.get("kind", "vanilla")))

		# Fetch-mode hover CTA + safe "i" inspect button (never triggers Fetch!)
		var fetch_cta: PanelContainer = null
		if _is_pick_mode:
			fetch_cta = PanelContainer.new()
			fetch_cta.name = "FetchHoverCTA"
			fetch_cta.visible = false
			fetch_cta.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fetch_cta.position = Vector2(10, 166)
			fetch_cta.size = Vector2(186, 28)
			fetch_cta.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#0891B2"), Color("#0E7490"), 9, 2, 0, 6, 2))
			slot.add_child(fetch_cta)

			var cta_lbl := Label.new()
			cta_lbl.text = "Invite Into House →"
			cta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cta_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cta_lbl.add_theme_color_override("font_color", Color.WHITE)
			cta_lbl.add_theme_font_size_override("font_size", 13)
			if font:
				cta_lbl.add_theme_font_override("font", font)
			fetch_cta.add_child(cta_lbl)

			var inspect_btn := Button.new()
			inspect_btn.name = "InspectButton"
			inspect_btn.text = "i"
			inspect_btn.tooltip_text = ""
			inspect_btn.position = Vector2(168, 102)
			inspect_btn.custom_minimum_size = Vector2(28, 28)
			inspect_btn.size = Vector2(28, 28)
			inspect_btn.focus_mode = Control.FOCUS_NONE
			inspect_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			var ib_norm := UIStyle.make_panel_style(UIStyle.CREAM_BG, Color("#0891B2"), 14, 2, 2, 0, 0)
			var ib_hov := UIStyle.make_panel_style(Color("#E0F7FA"), Color("#0E7490"), 14, 2, 2, 0, 0)
			var ib_prs := UIStyle.make_panel_style(Color("#BAE6FD"), Color("#0E7490"), 14, 2, 0, 0, 0)
			inspect_btn.add_theme_stylebox_override("normal", ib_norm)
			inspect_btn.add_theme_stylebox_override("hover", ib_hov)
			inspect_btn.add_theme_stylebox_override("pressed", ib_prs)
			inspect_btn.add_theme_stylebox_override("disabled", ib_norm)
			inspect_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			inspect_btn.add_theme_color_override("font_color", Color("#0E5A6D"))
			inspect_btn.add_theme_color_override("font_hover_color", Color("#0E5A6D"))
			inspect_btn.add_theme_color_override("font_pressed_color", Color("#0E5A6D"))
			inspect_btn.add_theme_font_size_override("font_size", 14)
			if font:
				inspect_btn.add_theme_font_override("font", font)
			inspect_btn.pressed.connect(func():
				if is_instance_valid(cat_in_house_instance):
					cat_in_house_instance.toggle_tap_tooltip()
			)
			slot.add_child(inspect_btn)
			inspect_btn.size = Vector2(28, 28)

		cat_in_house_instance.mouse_entered.connect(func():
			if is_instance_valid(slot):
				slot.add_theme_stylebox_override("panel", hover_sb)
			if _is_pick_mode and is_instance_valid(fetch_cta):
				fetch_cta.visible = true
				role_center.visible = false
		)
		cat_in_house_instance.mouse_exited.connect(func():
			if is_instance_valid(slot):
				slot.add_theme_stylebox_override("panel", base_sb)
			if _is_pick_mode and is_instance_valid(fetch_cta):
				fetch_cta.visible = false
				role_center.visible = true
		)

		if orig_cat.is_quantum():
			var toggle_timer := Timer.new()
			toggle_timer.wait_time = 1.0
			toggle_timer.timeout.connect(func():
				display_cat.shop_toggle_alive()
				if is_instance_valid(cat_in_house_instance):
					cat_in_house_instance.refresh_display()
					_prepare_hosted_deck_cat(cat_in_house_instance)
				if is_instance_valid(left_stats) and is_instance_valid(right_stats):
					CatInShopScript.build_stat_chips(display_cat, left_stats, right_stats, font, count <= 1)
			)
			add_child(toggle_timer)
			toggle_timer.start()
			_toggle_timers.append(toggle_timer)

func _prepare_hosted_deck_cat(cih: Node) -> void:
	if cih == null:
		return
	for child_name in ["PopPill", "CashPill", "PopularityLabel", "CashLabel", "AbilityBadge", "AbilityIcon", "NoiseBadge", "NoiseIcon", "NoiseIcon2", "NoiseCountLabel", "StarIcon", "CatLabel"]:
		var n = cih.get_node_or_null(child_name)
		if n != null:
			n.visible = false
	var sp = cih.get_node_or_null("AnimatedSprite")
	if sp != null and sp is Node2D:
		if not cih.has_meta("_deck_orig_scale"):
			var orig_s: Vector2 = cih._base_sprite_scale if ("_base_sprite_scale" in cih) else sp.scale
			cih.set_meta("_deck_orig_scale", orig_s)
		var base_orig: Vector2 = cih.get_meta("_deck_orig_scale")
		var scaled: Vector2 = base_orig * DECK_SPRITE_SCALE_MULT
		if "_base_sprite_pos" in cih:
			cih._base_sprite_pos = DECK_SPRITE_POS
		if "_base_sprite_scale" in cih:
			cih._base_sprite_scale = scaled
		sp.position = DECK_SPRITE_POS
		sp.scale = scaled
		if "_dbz_aura_back" in cih and is_instance_valid(cih._dbz_aura_back):
			cih._dbz_aura_back.position = DECK_SPRITE_POS
		if "_dbz_aura_front" in cih and is_instance_valid(cih._dbz_aura_front):
			cih._dbz_aura_front.position = DECK_SPRITE_POS

func _clear_entries() -> void:
	for timer in _toggle_timers:
		if is_instance_valid(timer):
			timer.stop()
			timer.queue_free()
	_toggle_timers.clear()
	_display_to_original.clear()
	var grid = get_node_or_null("DeckCard/DeckScroll/DeckMargin/DeckGrid")
	if grid != null:
		for child in grid.get_children():
			child.queue_free()
	for sprite in sprites:
		if is_instance_valid(sprite):
			sprite.queue_free()
	sprites = []

func clean_up() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	self.hide()
	_clear_entries()

func _on_click_cat(cat: Cat, _cat_object) -> void:
	var orig: Cat = _display_to_original.get(cat, cat)
	clean_up()
	emit_signal("picked_cat", orig)

func _on_exit_pressed() -> void:
	clean_up()
	emit_signal("picked_cat", null)

func _on_backdrop_gui_input(event: InputEvent) -> void:
	if _is_pick_mode:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_exit_pressed()
	elif event is InputEventScreenTouch and event.pressed:
		_on_exit_pressed()
