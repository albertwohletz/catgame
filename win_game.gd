extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const CatInHouseScript = preload("res://cat_in_house.gd")
const RunStatsGraphScript = preload("res://run_stats_graph.gd")
const CatTooltipScene = preload("res://cat_tooltip.tscn")

var run_stats
var _stats_view: Control = null
var _mastery_banner: PanelContainer = null
var _mastery_banner_tip: String = ""
var _mastery_banner_tween: Tween = null
var _gold_star_icon: ImageTexture = null
var _summary_panel: PanelContainer = null
var _summary_grid: GridContainer = null
var _mvp_section_lbl: Label = null
var _mvp_box: VBoxContainer = null
var _highlights_section_lbl: Label = null
var _highlights_scroll: ScrollContainer = null
var _highlights_box: VBoxContainer = null
var _badge_tooltip: PanelContainer = null
var _pinned_card: Control = null
var _share_button: Button = null
var _sharing_in_progress: bool = false
var _last_shared_url: String = ""
var _share_feedback_seq: int = 0

signal new_game

func _ready() -> void:
	_setup_stats_view()
	_setup_victory_breakdown()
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

func _setup_victory_breakdown() -> void:
	var font = UIStyle.get_font()
	var card_x: float = 1412.0
	var card_w: float = 464.0

	# Celebratory banner shown when this run first Masters (<=20d) or Gold Stars (2x <=20d) the scenario
	_mastery_banner = PanelContainer.new()
	_mastery_banner.name = "MasteryBanner"
	_mastery_banner.visible = false
	_mastery_banner.position = Vector2(card_x, 102.0)
	_mastery_banner.size = Vector2(card_w, 64.0)
	_mastery_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	_mastery_banner.mouse_entered.connect(func():
		if not _mastery_banner_tip.is_empty():
			_show_card_tooltip(_mastery_banner, _mastery_banner_tip)
	)
	_mastery_banner.mouse_exited.connect(func():
		if _pinned_card != _mastery_banner and is_instance_valid(_badge_tooltip):
			_badge_tooltip.hide_tooltip()
	)
	_mastery_banner.gui_input.connect(func(ev: InputEvent):
		if _mastery_banner_tip.is_empty():
			return
		if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
			if _pinned_card == _mastery_banner and is_instance_valid(_badge_tooltip) and _badge_tooltip.visible:
				_hide_card_tooltip()
			else:
				_pinned_card = _mastery_banner
				_show_card_tooltip(_mastery_banner, _mastery_banner_tip)
	)
	add_child(_mastery_banner)

	# Compact 2-column summary grid inside the right Victory card
	_summary_panel = PanelContainer.new()
	_summary_panel.name = "SummaryPanel"
	_summary_panel.position = Vector2(card_x, 122.0)
	_summary_panel.size = Vector2(card_w, 194.0)
	_summary_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(
		UIStyle.CREAM_BG_ALT,
		Color(0.48, 0.29, 0.16, 0.34),
		14,
		2,
		0,
		14,
		8
	))
	add_child(_summary_panel)

	_summary_grid = GridContainer.new()
	_summary_grid.name = "SummaryGrid"
	_summary_grid.columns = 2
	_summary_grid.add_theme_constant_override("h_separation", 28)
	_summary_grid.add_theme_constant_override("v_separation", 5)
	_summary_panel.add_child(_summary_grid)

	# MVPs section
	_mvp_section_lbl = Label.new()
	_mvp_section_lbl.name = "MvpSectionLabel"
	_mvp_section_lbl.text = "RUN MVPS"
	_mvp_section_lbl.position = Vector2(card_x + 2.0, 330.0)
	_mvp_section_lbl.size = Vector2(card_w - 4.0, 24.0)
	_mvp_section_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_mvp_section_lbl.add_theme_font_size_override("font_size", 15)
	if font:
		_mvp_section_lbl.add_theme_font_override("font", font)
	add_child(_mvp_section_lbl)

	_mvp_box = VBoxContainer.new()
	_mvp_box.name = "MvpBox"
	_mvp_box.position = Vector2(card_x, 358.0)
	_mvp_box.size = Vector2(card_w, 174.0)
	_mvp_box.add_theme_constant_override("separation", 10)
	add_child(_mvp_box)

	# Conditional Highlights section (scrollable when more than 3 badges/highlights are earned)
	_highlights_section_lbl = Label.new()
	_highlights_section_lbl.name = "HighlightsSectionLabel"
	_highlights_section_lbl.text = "RUN HIGHLIGHTS"
	_highlights_section_lbl.position = Vector2(card_x + 2.0, 544.0)
	_highlights_section_lbl.size = Vector2(card_w - 4.0, 24.0)
	_highlights_section_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_highlights_section_lbl.add_theme_font_size_override("font_size", 15)
	if font:
		_highlights_section_lbl.add_theme_font_override("font", font)
	add_child(_highlights_section_lbl)

	_highlights_scroll = ScrollContainer.new()
	_highlights_scroll.name = "HighlightsScroll"
	_highlights_scroll.position = Vector2(card_x, 572.0)
	_highlights_scroll.size = Vector2(card_w, 288.0)
	_highlights_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_highlights_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_highlights_scroll.follow_focus = false
	_style_highlights_scrollbar(_highlights_scroll.get_v_scroll_bar())
	add_child(_highlights_scroll)

	_highlights_box = VBoxContainer.new()
	_highlights_box.name = "HighlightsBox"
	_highlights_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_highlights_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_highlights_box.add_theme_constant_override("separation", 8)
	_highlights_scroll.add_child(_highlights_box)

	_badge_tooltip = CatTooltipScene.instantiate()
	_badge_tooltip.name = "BadgeTooltip"
	_badge_tooltip.tooltip_delay = 0.0
	_badge_tooltip.z_index = 1400
	_badge_tooltip.custom_minimum_size = Vector2(320, 0)
	add_child(_badge_tooltip)

	_share_button = Button.new()
	_share_button.name = "ShareButton"
	_share_button.text = "Share Run"
	_share_button.offset_left = 1392.0
	_share_button.offset_top = 944.0
	_share_button.offset_right = 1632.0
	_share_button.offset_bottom = 1052.0
	_share_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_share_button.tooltip_text = "Generate and copy a shareable web summary link for this run"
	_share_button.pressed.connect(_on_share_button_pressed)
	add_child(_share_button)

	# Keep NamePopup on top of all right-card elements
	if has_node("NamePopup"):
		move_child($NamePopup, get_child_count() - 1)

func _apply_theme() -> void:
	for card_name in ["CatsCard", "StatsCard"]:
		var card = get_node_or_null(card_name)
		if card is Panel:
			card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 20, 4, 8, 16, 12))

	$Text.offset_top = 36.0
	$Text.offset_bottom = 122.0
	UIStyle.style_pop_label($Text, 72, 8)
	$RunStatsText.visible = false
	$RunStatsText.add_theme_color_override("default_color", UIStyle.INK_DARK)
	$RunStatsText.add_theme_font_size_override("normal_font_size", 28)
	if is_instance_valid(_share_button):
		UIStyle.style_button(_share_button, "amber", 32, 22)
	$NewGameButton.offset_left = 1648.0
	$NewGameButton.offset_top = 944.0
	$NewGameButton.offset_right = 1896.0
	$NewGameButton.offset_bottom = 1052.0
	UIStyle.style_button($NewGameButton, "green", 34, 22)

	# Sleek bottom 1-row Level Code bar on Custom Scenarios (fits cleanly beneath 3 highlights)
	if has_node("CodeLabel"):
		$CodeLabel.offset_left = 1412.0
		$CodeLabel.offset_top = 854.0
		$CodeLabel.offset_right = 1560.0
		$CodeLabel.offset_bottom = 906.0
		$CodeLabel.text = "Level Code:"
		$CodeLabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		$CodeLabel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		$CodeLabel.add_theme_color_override("font_color", UIStyle.INK_MUTED)
		$CodeLabel.add_theme_font_size_override("font_size", 20)
		if has_node("CodeLabel/Label"):
			$CodeLabel/Label.position = Vector2(138.0, 0.0)
			$CodeLabel/Label.size = Vector2(220.0, 54.0)
			$CodeLabel/Label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			$CodeLabel/Label.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
			$CodeLabel/Label.add_theme_font_size_override("font_size", 22)
		if has_node("CodeLabel/CopyButton"):
			$CodeLabel/CopyButton.icon = null
			$CodeLabel/CopyButton.scale = Vector2.ONE
			$CodeLabel/CopyButton.position = Vector2(368.0, 5.0)
			$CodeLabel/CopyButton.size = Vector2(96.0, 44.0)
			$CodeLabel/CopyButton.text = "Copy"
			$CodeLabel/CopyButton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			UIStyle.style_button($CodeLabel/CopyButton, "cream", 18, 12)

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

func _clear_container(box: Node) -> void:
	if not is_instance_valid(box):
		return
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()

func _make_summary_cell(label_text: String, value_text: String, val_color: Color, cell_name: String = "", compact: bool = false) -> HBoxContainer:
	var row = HBoxContainer.new()
	if not cell_name.is_empty():
		row.name = cell_name
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)

	var lbl = Label.new()
	lbl.name = "NameLabel"
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	lbl.add_theme_font_size_override("font_size", 17 if compact else 18)
	row.add_child(lbl)

	var val = Label.new()
	val.name = "ValueLabel"
	val.text = value_text
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_color_override("font_color", val_color)
	val.add_theme_font_size_override("font_size", 19 if compact else 20)
	row.add_child(val)
	return row

func _get_accent_palette(accent: String) -> Dictionary:
	match accent:
		"pop":
			return {
				"bg": Color("#FFF8E1"),
				"border": Color("#D99B16"),
				"tag": UIStyle.POP_TEXT_ON_CREAM,
				"val": UIStyle.POP_TEXT_ON_CREAM,
				"tile_bg": Color("#FFF2C2"),
			}
		"cash", "green":
			return {
				"bg": Color("#ECFBF1"),
				"border": Color("#2E9E5B"),
				"tag": UIStyle.CASH_TEXT_ON_CREAM,
				"val": UIStyle.CASH_TEXT_ON_CREAM,
				"tile_bg": Color("#D7F5E3"),
			}
		"purple":
			return {
				"bg": Color("#F6EEFE"),
				"border": Color("#8B5CF6"),
				"tag": Color(UIStyle.ABILITY_HEX_ON_CREAM),
				"val": Color(UIStyle.ABILITY_HEX_ON_CREAM),
				"tile_bg": Color("#EAD9FD"),
			}
		"coral", "red":
			return {
				"bg": Color("#FFF0EE"),
				"border": Color("#D9534F"),
				"tag": UIStyle.NOISE_COLOR,
				"val": UIStyle.NOISE_COLOR,
				"tile_bg": Color("#FFE0DC"),
			}
		_:
			return {
				"bg": Color("#FFF4E0"),
				"border": Color("#D97706"),
				"tag": Color("#B45309"),
				"val": Color("#B45309"),
				"tile_bg": Color("#FDE6BC"),
			}

func _make_portrait_tile(cat: Cat, badge_text: String, tile_size: float, palette: Dictionary, icon_tex: Texture2D = null) -> PanelContainer:
	var tile = PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.custom_minimum_size = Vector2(tile_size, tile_size)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_theme_stylebox_override("panel", UIStyle.make_panel_style(
		palette["tile_bg"],
		palette["border"],
		12,
		2,
		0,
		4,
		4
	))

	var tex: Texture2D = icon_tex if icon_tex != null else (RunStatsGraphScript.get_cat_icon_texture(cat) if cat != null else null)
	if tex != null:
		var tr = TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.add_child(tr)
	else:
		var lbl = Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.text = badge_text if not badge_text.is_empty() else "★"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lbl.add_theme_color_override("font_color", palette["val"])
		lbl.add_theme_font_size_override("font_size", 20 if tile_size <= 54.0 else 24)
		tile.add_child(lbl)
	return tile

func _show_card_tooltip(card: Control, tip_text: String) -> void:
	if not is_instance_valid(_badge_tooltip) or tip_text.is_empty():
		return
	var rect = card.get_global_rect()
	var anchor = Vector2(rect.position.x - 14.0, rect.position.y)
	var avoid = Rect2(rect.position.x - 8.0, rect.position.y, rect.size.x + 16.0, rect.size.y)
	_badge_tooltip.show_tooltip_at_global(tip_text, anchor, avoid, true)

func _hide_card_tooltip() -> void:
	_pinned_card = null
	if is_instance_valid(_badge_tooltip):
		_badge_tooltip.hide_tooltip()

func _style_highlights_scrollbar(sb: VScrollBar) -> void:
	if sb == null:
		return
	sb.custom_minimum_size = Vector2(14, 0)
	var track = StyleBoxFlat.new()
	track.bg_color = Color(0.48, 0.29, 0.16, 0.14)
	track.border_color = Color(0, 0, 0, 0)
	track.border_width_left = 6
	track.set_corner_radius_all(4)
	track.content_margin_left = 0
	track.content_margin_right = 0
	var grabber = StyleBoxFlat.new()
	grabber.bg_color = Color(0.48, 0.29, 0.16, 0.50)
	grabber.border_color = Color(0, 0, 0, 0)
	grabber.border_width_left = 6
	grabber.set_corner_radius_all(4)
	var grabber_hl = StyleBoxFlat.new()
	grabber_hl.bg_color = Color(0.48, 0.29, 0.16, 0.72)
	grabber_hl.border_color = Color(0, 0, 0, 0)
	grabber_hl.border_width_left = 6
	grabber_hl.set_corner_radius_all(4)
	var grabber_pr = StyleBoxFlat.new()
	grabber_pr.bg_color = UIStyle.WOOD_BORDER
	grabber_pr.border_color = Color(0, 0, 0, 0)
	grabber_pr.border_width_left = 6
	grabber_pr.set_corner_radius_all(4)
	sb.add_theme_stylebox_override("scroll", track)
	sb.add_theme_stylebox_override("grabber", grabber)
	sb.add_theme_stylebox_override("grabber_highlight", grabber_hl)
	sb.add_theme_stylebox_override("grabber_pressed", grabber_pr)
	sb.value_changed.connect(func(_v: float): _hide_card_tooltip())

func _attach_card_tooltip(card: Control, tip_text: String, pass_scroll: bool = false) -> void:
	if tip_text.is_empty():
		return
	card.mouse_filter = Control.MOUSE_FILTER_PASS if pass_scroll else Control.MOUSE_FILTER_STOP
	card.set_meta("tooltip_text", tip_text)
	card.mouse_entered.connect(func():
		_show_card_tooltip(card, tip_text)
	)
	card.mouse_exited.connect(func():
		if _pinned_card != card:
			if is_instance_valid(_badge_tooltip):
				_badge_tooltip.hide_tooltip()
	)
	card.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
			if _pinned_card == card and is_instance_valid(_badge_tooltip) and _badge_tooltip.visible:
				_hide_card_tooltip()
			else:
				_pinned_card = card
				_show_card_tooltip(card, tip_text)
	)

func _make_mvp_card(card_name: String, tag_text: String, cat_name: String, sub_text: String, value_text: String, cat: Cat, accent: String, tooltip_text: String = "", compact: bool = false) -> PanelContainer:
	var pal = _get_accent_palette(accent)
	var card = PanelContainer.new()
	card.name = card_name
	card.custom_minimum_size = Vector2(0, 73 if compact else 82)
	card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(
		pal["bg"],
		pal["border"],
		14,
		2,
		2,
		10,
		5 if compact else 8
	))

	var hbox = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 12)
	card.add_child(hbox)

	hbox.add_child(_make_portrait_tile(cat, "★" if accent == "pop" else "$", 54.0 if compact else 62.0, pal))

	var mid = VBoxContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_theme_constant_override("separation", 1)
	hbox.add_child(mid)

	var tag = Label.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.text = tag_text
	tag.add_theme_color_override("font_color", pal["tag"])
	tag.add_theme_font_size_override("font_size", 13)
	mid.add_child(tag)

	var title = Label.new()
	title.name = "CatNameLabel"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.text = cat_name
	title.clip_text = true
	title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title.add_theme_font_size_override("font_size", 21)
	mid.add_child(title)

	if not sub_text.is_empty():
		var sub = Label.new()
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.text = sub_text
		sub.add_theme_color_override("font_color", UIStyle.INK_MUTED)
		sub.add_theme_font_size_override("font_size", 14)
		mid.add_child(sub)

	var val = Label.new()
	val.name = "ValueLabel"
	val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	val.text = value_text
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	val.add_theme_color_override("font_color", pal["val"])
	val.add_theme_font_size_override("font_size", 24)
	hbox.add_child(val)
	_attach_card_tooltip(card, tooltip_text)
	return card

func _make_highlight_card(item: Dictionary, compact: bool = false) -> PanelContainer:
	var is_badge: bool = str(item.get("kind", "")) == "badge"
	var is_challenge: bool = is_badge and str(item.get("tier", "")) == "challenge"
	var pal: Dictionary = UIStyle.get_challenge_gold_palette() if is_challenge else _get_accent_palette(str(item.get("accent", "amber")))
	var card = PanelContainer.new()
	card.name = "Highlight_" + str(item.get("id", "item"))
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.set_meta("is_challenge", is_challenge)
	var card_h: int = (68 if is_badge else 64) if compact else (74 if is_badge else 70)
	card.custom_minimum_size = Vector2(0, card_h)
	if is_challenge:
		card.add_theme_stylebox_override("panel", UIStyle.make_challenge_gold_style(12, 10, 5 if compact else 6))
	else:
		card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(
			pal["bg"],
			pal["border"],
			12,
			2,
			0,
			10,
			5 if compact else 6
		))

	var hbox = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 10)
	card.add_child(hbox)

	hbox.add_child(_make_portrait_tile(item.get("cat", null), str(item.get("badge_text", "★")), 46.0 if compact else 52.0, pal, item.get("icon_texture", null)))

	var mid = VBoxContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_theme_constant_override("separation", 0 if is_badge else 1)
	hbox.add_child(mid)

	var tag = Label.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_challenge:
		tag.text = "★ CHALLENGE ★"
	elif is_badge:
		tag.text = "★ " + str(item.get("title", ""))
	else:
		tag.text = str(item.get("title", ""))
	tag.add_theme_color_override("font_color", pal["tag"])
	tag.add_theme_font_size_override("font_size", 11 if is_badge else 13)
	mid.add_child(tag)

	var main_str: String = str(item.get("name", ""))
	var main_lbl = Label.new()
	main_lbl.name = "MainLabel"
	main_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_lbl.text = main_str
	main_lbl.clip_text = true
	main_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	var name_size: int = 16 if main_str.length() >= 22 else (17 if is_badge else 19)
	main_lbl.add_theme_font_size_override("font_size", name_size)
	mid.add_child(main_lbl)

	var sub_str: String = str(item.get("subtitle", ""))
	if not sub_str.is_empty():
		var sub_lbl = Label.new()
		sub_lbl.name = "SubtitleLabel"
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_lbl.text = sub_str
		sub_lbl.clip_text = true
		sub_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
		sub_lbl.add_theme_font_size_override("font_size", 13)
		mid.add_child(sub_lbl)

	var detail_str: String = str(item.get("detail", ""))
	if not detail_str.is_empty():
		var val = Label.new()
		val.name = "DetailLabel"
		val.mouse_filter = Control.MOUSE_FILTER_IGNORE
		val.text = detail_str
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		val.add_theme_color_override("font_color", pal["val"])
		val.add_theme_font_size_override("font_size", 16 if is_badge else 18)
		hbox.add_child(val)
	if is_challenge:
		card.add_child(UIStyle.create_challenge_sparkle_overlay())
	_attach_card_tooltip(card, str(item.get("tooltip", "")), true)
	return card

func _apply_victory_layout(has_banner: bool, has_code_bar: bool = false) -> void:
	var card_x: float = 1412.0
	var card_w: float = 464.0
	var scroll_bottom: float = 844.0 if has_code_bar else 904.0
	if has_banner:
		$Text.offset_top = 26.0
		$Text.offset_bottom = 92.0
		UIStyle.style_pop_label($Text, 62, 8)
		_mastery_banner.visible = true
		_mastery_banner.position = Vector2(card_x, 96.0)
		_mastery_banner.size = Vector2(card_w, 66.0)
		_summary_panel.position = Vector2(card_x, 172.0)
		_summary_panel.size = Vector2(card_w, 174.0)
		_summary_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(
			UIStyle.CREAM_BG_ALT,
			Color(0.48, 0.29, 0.16, 0.34),
			14,
			2,
			0,
			14,
			8
		))
		_summary_grid.add_theme_constant_override("v_separation", 4)
		_mvp_section_lbl.position = Vector2(card_x + 2.0, 358.0)
		_mvp_box.position = Vector2(card_x, 382.0)
		_mvp_box.size = Vector2(card_w, 158.0)
		_mvp_box.add_theme_constant_override("separation", 8)
		_highlights_section_lbl.position = Vector2(card_x + 2.0, 552.0)
		_highlights_scroll.position = Vector2(card_x, 576.0)
		_highlights_scroll.size = Vector2(card_w, scroll_bottom - 576.0)
		_highlights_box.add_theme_constant_override("separation", 7)
	else:
		$Text.offset_top = 32.0
		$Text.offset_bottom = 110.0
		UIStyle.style_pop_label($Text, 70, 8)
		_mastery_banner.visible = false
		_summary_panel.position = Vector2(card_x, 118.0)
		_summary_panel.size = Vector2(card_w, 184.0)
		_summary_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(
			UIStyle.CREAM_BG_ALT,
			Color(0.48, 0.29, 0.16, 0.34),
			14,
			2,
			0,
			14,
			10
		))
		_summary_grid.add_theme_constant_override("v_separation", 4)
		_mvp_section_lbl.position = Vector2(card_x + 2.0, 316.0)
		_mvp_box.position = Vector2(card_x, 342.0)
		_mvp_box.size = Vector2(card_w, 174.0)
		_mvp_box.add_theme_constant_override("separation", 10)
		_highlights_section_lbl.position = Vector2(card_x + 2.0, 530.0)
		_highlights_scroll.position = Vector2(card_x, 556.0)
		_highlights_scroll.size = Vector2(card_w, scroll_bottom - 556.0)
		_highlights_box.add_theme_constant_override("separation", 8)

func _populate_mastery_banner() -> bool:
	_clear_container(_mastery_banner)
	_mastery_banner_tip = ""
	if run_stats == null:
		_mastery_banner.set_meta("mastery_kind", "")
		return false

	var is_gold: bool = bool(run_stats.first_gold_starred)
	var is_mastered: bool = bool(run_stats.first_mastered) and not is_gold
	if not is_gold and not is_mastered:
		_mastery_banner.set_meta("mastery_kind", "")
		return false

	var scenario_name: String = GameConstants.SCENARIO_NAMES.get(run_stats.scenario, "this scenario")
	var max_d: int = GameConstants.STAR_MASTERY_MAX_DAYS
	_mastery_banner.set_meta("mastery_kind", "gold_star" if is_gold else "mastered")

	if is_gold:
		if _gold_star_icon == null:
			_gold_star_icon = UIStyle.create_gold_star_icon(38)
		_mastery_banner.add_theme_stylebox_override("panel", UIStyle.make_challenge_gold_style(14, 12, 6))
		_mastery_banner_tip = "[b]Gold Star Unlocked![/b]\nFirst time clearing %s twice in a row in %d days or fewer!" % [scenario_name, max_d]
	else:
		var m_style = UIStyle.make_panel_style(Color("#FFF5DC"), Color("#B87B14"), 14, 3, 4, 12, 6)
		m_style.shadow_color = Color(0.55, 0.34, 0.08, 0.25)
		m_style.shadow_offset = Vector2(0, 2)
		_mastery_banner.add_theme_stylebox_override("panel", m_style)
		_mastery_banner_tip = "[b]Scenario Mastered![/b]\nFirst time clearing %s in %d days or fewer! Beat it in %d days or fewer again next run to unlock its Gold Star." % [scenario_name, max_d, max_d]
	_mastery_banner.set_meta("tooltip_text", _mastery_banner_tip)

	var hbox = HBoxContainer.new()
	hbox.name = "BannerRow"
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 11)
	_mastery_banner.add_child(hbox)

	var tile = PanelContainer.new()
	tile.name = "StarTile"
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.custom_minimum_size = Vector2(44, 44)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_theme_stylebox_override("panel", UIStyle.make_panel_style(
		Color("#FFE17D") if is_gold else Color("#EFE0C0"),
		Color("#D48F00") if is_gold else UIStyle.WOOD_BORDER,
		11,
		2,
		0,
		4,
		4
	))
	if is_gold:
		var tr = TextureRect.new()
		tr.name = "GoldStarIcon"
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = _gold_star_icon
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.add_child(tr)
	else:
		var star_lbl = Label.new()
		star_lbl.name = "MasterStarIcon"
		star_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star_lbl.text = "★"
		star_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		star_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		star_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		star_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		star_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		star_lbl.add_theme_font_size_override("font_size", 26)
		tile.add_child(star_lbl)
	hbox.add_child(tile)

	var mid = VBoxContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_theme_constant_override("separation", 0)
	hbox.add_child(mid)

	var title = Label.new()
	title.name = "BannerTitle"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.text = "GOLD STAR UNLOCKED!" if is_gold else "SCENARIO MASTERED!"
	title.add_theme_color_override("font_color", Color("#6B3B00") if is_gold else UIStyle.WOOD_DARK)
	title.add_theme_font_size_override("font_size", 18)
	mid.add_child(title)

	var sub = Label.new()
	sub.name = "BannerSubtitle"
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.clip_text = true
	sub.text = ("2 back-to-back clears in %dd or fewer!" % max_d) if is_gold else ("First %d-day clear · Win in %dd again for Gold ★!" % [max_d, max_d])
	sub.add_theme_color_override("font_color", Color("#8A5600") if is_gold else UIStyle.INK_MUTED)
	sub.add_theme_font_size_override("font_size", 13)
	mid.add_child(sub)

	var pill = Label.new()
	pill.name = "BannerPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.text = "2× ★" if is_gold else "NEW ★"
	pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.add_theme_color_override("font_color", Color("#8A5600") if is_gold else UIStyle.WOOD_DARK)
	pill.add_theme_font_size_override("font_size", 16)
	hbox.add_child(pill)

	if is_gold:
		_mastery_banner.add_child(UIStyle.create_challenge_sparkle_overlay())

	return true

func _resolve_victory_streak_info() -> Dictionary:
	var streak_label: String = "Random Streak:" if run_stats.is_random_scenario else "Win Streak:"
	var cur_streak: int = 0
	var best_streak: int = 0
	if run_stats.is_random_scenario:
		cur_streak = run_stats.random_win_streak
		best_streak = run_stats.random_best_streak
		if cur_streak <= 0 and SaveManager.has_method("get_random_current_streak"):
			cur_streak = SaveManager.get_random_current_streak()
		if best_streak <= 0 and SaveManager.has_method("get_random_best_streak"):
			best_streak = SaveManager.get_random_best_streak()
	else:
		cur_streak = run_stats.scenario_win_streak
		best_streak = run_stats.scenario_best_streak
		if cur_streak <= 0 or best_streak <= 0:
			var st = SaveManager.get_stats_for_scenario(run_stats.scenario)
			if st != null:
				if cur_streak <= 0:
					cur_streak = int(st.get("current_streak", 0))
				if best_streak <= 0:
					best_streak = int(st.get("best_streak", 0))
	cur_streak = maxi(1, cur_streak)
	best_streak = maxi(cur_streak, best_streak)
	return {
		"label": streak_label,
		"current": cur_streak,
		"best": best_streak,
	}

func _rebuild_victory_breakdown() -> void:
	if run_stats == null:
		return
	_clear_container(_summary_grid)
	_clear_container(_mvp_box)
	_clear_container(_highlights_box)

	var has_banner: bool = _populate_mastery_banner()
	var has_code_bar: bool = run_stats.scenario == GameConstants.CUSTOM_SCENARIO_ID
	_apply_victory_layout(has_banner, has_code_bar)
	if is_instance_valid(_mastery_banner_tween):
		_mastery_banner_tween.kill()
		_mastery_banner_tween = null
	if has_banner:
		_mastery_banner.pivot_offset = _mastery_banner.size * 0.5
		_mastery_banner.scale = Vector2(0.88, 0.88)
		_mastery_banner_tween = create_tween()
		_mastery_banner_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_mastery_banner_tween.tween_property(_mastery_banner, "scale", Vector2.ONE, 0.32)
	else:
		_mastery_banner.scale = Vector2.ONE

	var days_left: int = GameConstants.MAX_DAYS - run_stats.days
	var bought_total: int = run_stats.get_total_cats_bought()
	var failed_color: Color = UIStyle.NOISE_COLOR if run_stats.days_failed > 0 else UIStyle.CASH_TEXT_ON_CREAM
	var streak_info: Dictionary = _resolve_victory_streak_info()

	_summary_grid.add_child(_make_summary_cell("Days Left:", str(days_left), UIStyle.WOOD_DARK, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Time:", format_duration(run_stats.time_seconds), UIStyle.WOOD_DARK, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Tower Size:", str(run_stats.cat_tower_size), UIStyle.WOOD_DARK, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Deck Size:", str(run_stats.cats.size()), UIStyle.WOOD_DARK, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Total Pop:", str(run_stats.total_popularity), UIStyle.POP_TEXT_ON_CREAM, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Best Pop Day:", str(run_stats.best_pop_day), UIStyle.POP_TEXT_ON_CREAM, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Total Cash:", "$%d" % run_stats.total_cash, UIStyle.CASH_TEXT_ON_CREAM, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Best Cash Day:", "$%d" % run_stats.best_cash_day, UIStyle.CASH_TEXT_ON_CREAM, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Days Failed:", str(run_stats.days_failed), failed_color, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Cats Bought:", str(bought_total), UIStyle.WOOD_DARK, "", has_banner))
	_summary_grid.add_child(_make_summary_cell(str(streak_info["label"]), str(int(streak_info["current"])), UIStyle.POP_TEXT_ON_CREAM, "WinStreakCell", has_banner))
	_summary_grid.add_child(_make_summary_cell("Best Streak:", str(int(streak_info["best"])), UIStyle.POP_TEXT_ON_CREAM, "BestStreakCell", has_banner))
	# Force PanelContainer to recompute minimum size so reusing WinGame shrinks cleanly when banner appears
	_summary_panel.size = Vector2(464.0, 174.0 if has_banner else 184.0)

	var pop_mvp: Dictionary = run_stats.get_pop_mvp()
	if not pop_mvp.is_empty():
		var pop_copies: int = int(pop_mvp.get("copies", 0))
		var pop_sub: String = "across %d copies" % pop_copies if pop_copies > 1 else ""
		var pop_tip: String = "[b]Popularity MVP[/b]\n%s generated [color=%s]+%d Popularity[/color] across the run%s." % [
			str(pop_mvp["name"]),
			UIStyle.POP_HEX_ON_CREAM,
			int(pop_mvp["value"]),
			(" (%d copies in deck)" % pop_copies) if pop_copies > 1 else "",
		]
		_mvp_box.add_child(_make_mvp_card(
			"PopMvpCard",
			"POPULARITY MVP",
			str(pop_mvp["name"]),
			pop_sub,
			"+%d Pop" % int(pop_mvp["value"]),
			pop_mvp.get("cat", null),
			"pop",
			pop_tip,
			has_banner
		))
	else:
		_mvp_box.add_child(_make_mvp_card(
			"PopMvpCard",
			"POPULARITY MVP",
			"No Popularity scored",
			"",
			"-",
			null,
			"pop",
			"",
			has_banner
		))

	var cash_mvp: Dictionary = run_stats.get_cash_mvp()
	if not cash_mvp.is_empty():
		var cash_copies: int = int(cash_mvp.get("copies", 0))
		var cash_sub: String = "across %d copies" % cash_copies if cash_copies > 1 else ""
		var cash_tip: String = "[b]Cash MVP[/b]\n%s generated [color=%s]+$%d Cash[/color] across the run%s." % [
			str(cash_mvp["name"]),
			UIStyle.CASH_HEX_ON_CREAM,
			int(cash_mvp["value"]),
			(" (%d copies in deck)" % cash_copies) if cash_copies > 1 else "",
		]
		_mvp_box.add_child(_make_mvp_card(
			"CashMvpCard",
			"CASH MVP",
			str(cash_mvp["name"]),
			cash_sub,
			"+$%d" % int(cash_mvp["value"]),
			cash_mvp.get("cat", null),
			"cash",
			cash_tip,
			has_banner
		))
	else:
		_mvp_box.add_child(_make_mvp_card(
			"CashMvpCard",
			"CASH MVP",
			"No Cash scored",
			"",
			"-",
			null,
			"cash",
			"",
			has_banner
		))

	var highlights: Array[Dictionary] = run_stats.get_victory_highlights(0)
	var has_highlights: bool = not highlights.is_empty()
	_highlights_section_lbl.visible = has_highlights
	_highlights_section_lbl.text = ("RUN HIGHLIGHTS (%d)" % highlights.size()) if highlights.size() > 3 else "RUN HIGHLIGHTS"
	_highlights_scroll.visible = has_highlights
	_highlights_scroll.scroll_vertical = 0
	for item in highlights:
		_highlights_box.add_child(_make_highlight_card(item, has_banner))

func set_stats(stats: RunStats):
	$WinGameMeow.play()
	run_stats = stats
	visible = true
	var summary_txt = "Days Left: %d\n" % (GameConstants.MAX_DAYS - run_stats.days)
	summary_txt += "Tower Size: %d\n" % run_stats.cat_tower_size
	summary_txt += "Cats: %d\n" % run_stats.cats.size()
	summary_txt += "Days Failed: %d\n" % run_stats.days_failed
	summary_txt += "[color=%s]Total Popularity: %d[/color]\n" % [UIStyle.POP_HEX_ON_CREAM, run_stats.total_popularity]
	summary_txt += "[color=%s]Total Cash: %d[/color]\n" % [UIStyle.CASH_HEX_ON_CREAM, run_stats.total_cash]
	summary_txt += "Time: %s\n" % format_duration(run_stats.time_seconds)
	summary_txt += "[color=%s]Best Day (Pop): %d[/color]\n" % [UIStyle.POP_HEX_ON_CREAM, run_stats.best_pop_day]
	summary_txt += "[color=%s]Best Day (Cash): %d[/color]\n" % [UIStyle.CASH_HEX_ON_CREAM, run_stats.best_cash_day]
	$RunStatsText.text = summary_txt

	_hide_card_tooltip()
	_rebuild_victory_breakdown()

	_last_shared_url = ""
	_sharing_in_progress = false
	_share_feedback_seq += 1
	if is_instance_valid(_share_button):
		_share_button.disabled = false
		_share_button.text = "Share Run"
		_share_button.tooltip_text = "Generate and copy a shareable web summary link for this run"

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
		if has_node("CodeLabel/CopyButton"):
			$CodeLabel/CopyButton.text = "Copy"
	else:
		$CodeLabel.hide()

	if is_instance_valid(_stats_view):
		_stats_view.set_run_stats(run_stats)
		_stats_view.visible = true


func _on_new_game_button_pressed() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_hide_card_tooltip()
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


func _dispatch_share_url(bc: Node, url: String) -> void:
	_last_shared_url = url
	var sc_name: String = GameConstants.SCENARIO_NAMES.get(run_stats.scenario, "CatGame")
	if run_stats.scenario == GameConstants.CUSTOM_SCENARIO_ID and not run_stats.scenario_code.is_empty():
		sc_name = "Custom Scenario (%s)" % run_stats.scenario_code
	var title: String = "Beat %s in %d days! · CatGame" % [sc_name, run_stats.days]
	var share_text: String = "Check out my CatGame victory on %s (%d days, %d Pop, $%d Cash)!" % [
		sc_name,
		run_stats.days,
		run_stats.total_popularity,
		run_stats.total_cash,
	]
	var mode: String = "copied"
	if bc != null and bc.has_method("share_or_copy_run_url"):
		mode = str(bc.share_or_copy_run_url(url, title, share_text))
	else:
		DisplayServer.clipboard_set(url)
	var label: String = "Shared!" if mode == "shared" else "Link Copied!"
	_show_share_feedback(label, "Share link copied: " + url)


func _on_share_button_pressed() -> void:
	if _sharing_in_progress or run_stats == null or not is_instance_valid(_share_button):
		return
	var bc = get_node_or_null("/root/BackendClient")
	if bc == null or not bc.has_method("ensure_run_share_url"):
		_show_share_feedback("Unavailable", "Sharing is unavailable offline.")
		return

	# Synchronous fast-path keeps navigator.share / clipboard inside the user click gesture on mobile Safari
	if bc.has_method("get_ready_share_url"):
		var ready_url: String = str(bc.get_ready_share_url()).strip_edges()
		if not ready_url.is_empty():
			_dispatch_share_url(bc, ready_url)
			return

	_sharing_in_progress = true
	_share_button.disabled = true
	_share_button.text = "Sharing..."

	var res: Dictionary = await bc.ensure_run_share_url(run_stats, true)
	if not is_inside_tree() or not is_instance_valid(_share_button):
		return

	_sharing_in_progress = false
	_share_button.disabled = false

	var url: String = str(res.get("url", "")).strip_edges()
	if bool(res.get("ok", false)) and not url.is_empty():
		_dispatch_share_url(bc, url)
	else:
		_show_share_feedback("Share Failed", str(res.get("error", "Could not generate share link.")))


func _show_share_feedback(btn_text: String, tip_text: String) -> void:
	if not is_instance_valid(_share_button):
		return
	_share_feedback_seq += 1
	var my_seq := _share_feedback_seq
	_share_button.text = btn_text
	_share_button.tooltip_text = tip_text
	get_tree().create_timer(2.4).timeout.connect(func():
		if is_inside_tree() and is_instance_valid(_share_button) and _share_feedback_seq == my_seq and not _sharing_in_progress:
			_share_button.text = "Share Run"
	)


func _on_copy_button_pressed() -> void:
	DisplayServer.clipboard_set(run_stats.scenario_code)
	if has_node("CodeLabel/CopyButton"):
		$CodeLabel/CopyButton.text = "Copied!"
		get_tree().create_timer(1.2).timeout.connect(func():
			if is_instance_valid(self) and has_node("CodeLabel/CopyButton"):
				$CodeLabel/CopyButton.text = "Copy"
		)
