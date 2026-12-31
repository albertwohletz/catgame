extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")

signal end_day

const BAR_INNER_WIDTH := 522.0

var _pip_off_style: StyleBoxFlat
var _pip_warn_style: StyleBoxFlat
var _pip_danger_style: StyleBoxFlat
var _stars_normal_style: StyleBoxFlat
var _stars_win_style: StyleBoxFlat
var _tower_normal_style: StyleBoxFlat
var _tower_warn_style: StyleBoxFlat
var _tower_full_style: StyleBoxFlat
var _delta_pop_pos_style: StyleBoxFlat
var _delta_cash_pos_style: StyleBoxFlat
var _delta_neg_style: StyleBoxFlat

var _pop_title_label: Label = null
var _pop_value_label: Label = null
var _pop_delta_pill: PanelContainer = null
var _pop_delta_label: Label = null
var _pop_iou_badge: PanelContainer = null
var _pop_iou_label: Label = null

var _cash_title_label: Label = null
var _cash_value_label: Label = null
var _cash_delta_pill: PanelContainer = null
var _cash_delta_label: Label = null
var _cash_iou_badge: PanelContainer = null
var _cash_iou_label: Label = null

var _stat_tooltip: RichTextLabel = null
var _active_hover_key: String = ""
var _stat_hover_zones: Dictionary = {}
var _stat_tooltip_pinned_touch: bool = false
var _swallowing_touch_index: int = -1
var _swallowing_emulated_mouse: bool = false
var _swallowing_emulated_mouse_until_ms: int = 0
var _tower_used: int = 0
var _tower_capacity: int = 5
var _banked_cash: int = 0
var _pending_cash: int = 0
var _is_busted: bool = false
var _cash_markers_root: Control = null
var _cash_marker_nodes: Array[Dictionary] = []
var _cash_marker_tower_built_for: int = -1
var _hovered_marker_idx: int = -1
var _chip_style_banked: StyleBoxFlat
var _chip_style_pending: StyleBoxFlat
var _chip_style_risk: StyleBoxFlat
var _chip_style_upcoming: StyleBoxFlat
var _chip_style_hover: Dictionary = {}

static func _make_bar_fill_style(col: Color, radius: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(radius)
	return s

func _ready() -> void:
	$CardBg.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 20, 4, 10, 0, 0))
	$DaysPill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, UIStyle.WOOD_BORDER, 12, 2, 0, 0, 0))
	_tower_normal_style = UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, UIStyle.WOOD_BORDER, 12, 2, 0, 0, 0)
	_tower_warn_style = UIStyle.make_panel_style(Color("#FEF3C7"), Color("#C98200"), 12, 2, 0, 0, 0)
	_tower_full_style = UIStyle.make_panel_style(UIStyle.NOISE_NEG_BG, UIStyle.NOISE_COLOR, 12, 2, 0, 0, 0)
	$TowerPill.add_theme_stylebox_override("panel", _tower_normal_style)

	_stars_normal_style = UIStyle.make_panel_style(UIStyle.SURFACE_COCOA, UIStyle.WOOD_BORDER, 12, 2, 0, 0, 0)
	_stars_win_style = UIStyle.make_panel_style(Color("#5C3D00"), UIStyle.POP_COLOR, 12, 3, 6, 0, 0)
	_stars_win_style.shadow_color = Color(UIStyle.POP_COLOR, 0.50)
	$StarsPill.add_theme_stylebox_override("panel", _stars_normal_style)
	UIStyle.style_pop_label($StarsLabel, 22, 0)

	var track_style = UIStyle.make_panel_style(UIStyle.SURFACE_COCOA, UIStyle.WOOD_BORDER, 9, 2, 0, 0, 0)
	$PopBarBg.add_theme_stylebox_override("panel", track_style)
	$CashBarBg.add_theme_stylebox_override("panel", track_style)
	$PopBarBg.clip_contents = true
	$CashBarBg.clip_contents = true

	$PopBarBg/PopBarFill.add_theme_stylebox_override("panel", _make_bar_fill_style(UIStyle.POP_COLOR, 6))
	$PopBarBg/PopBarPending.add_theme_stylebox_override("panel", _make_bar_fill_style(Color(UIStyle.POP_COLOR, 0.44), 6))
	$PopBarBg/PopBarNeg.add_theme_stylebox_override("panel", _make_bar_fill_style(Color(UIStyle.NOISE_BRIGHT, 0.78), 6))
	$CashBarBg/CashBarFill.add_theme_stylebox_override("panel", _make_bar_fill_style(UIStyle.CASH_COLOR, 6))
	$CashBarBg/CashBarPending.add_theme_stylebox_override("panel", _make_bar_fill_style(Color(UIStyle.CASH_COLOR, 0.44), 6))
	$CashBarBg/CashBarNeg.add_theme_stylebox_override("panel", _make_bar_fill_style(Color(UIStyle.NOISE_BRIGHT, 0.78), 6))
	$RiskPill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.SURFACE_COCOA, UIStyle.WOOD_BORDER, 12, 2, 0, 0, 0))

	# High-contrast Cozy Storybook v2 semantic typography
	var bold_font := UIStyle.get_font()
	if bold_font != null:
		$Days.add_theme_font_override("font", bold_font)
		$TowerLabel.add_theme_font_override("font", bold_font)
		$NoiseRowLabel.add_theme_font_override("font", bold_font)
		$Popularity.add_theme_font_override("normal_font", bold_font)
		$Cash.add_theme_font_override("normal_font", bold_font)
		$TroubleChanceLabel.add_theme_font_override("normal_font", bold_font)
	$Popularity.add_theme_constant_override("outline_size", 0)
	$Cash.add_theme_constant_override("outline_size", 0)
	$Days.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	$TowerLabel.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	$NoiseRowLabel.add_theme_color_override("font_color", UIStyle.WOOD_DARK)

	# Recessed dark cocoa sockets so lit amber/crimson pips pop vividly
	_pip_off_style = UIStyle.make_panel_style(Color("#523523"), UIStyle.WOOD_BORDER, 15, 2, 0, 0, 0)
	_pip_warn_style = UIStyle.make_panel_style(UIStyle.NOISE_WARN, Color("#8F4B00"), 15, 2, 0, 0, 0)
	_pip_danger_style = UIStyle.make_panel_style(UIStyle.NOISE_PILL_BG, Color("#7F1D1D"), 15, 2, 0, 0, 0)

	_setup_split_meter_headers()
	_setup_cash_marker_styles()
	_setup_stat_tooltips()
	_setup_cash_markers_container()
	set_house_indicators(0, 0, 0, 5)
	set_popularity(0)
	set_cash(0)
	_refresh_cash_markers()
	visibility_changed.connect(_on_visibility_changed)

func _setup_split_meter_headers() -> void:
	var bold_font := UIStyle.get_font()
	_delta_pop_pos_style = UIStyle.make_panel_style(UIStyle.POP_PILL_BG, UIStyle.POP_PILL_BORDER, 12, 2, 0, 12, 1)
	_delta_pop_pos_style.content_margin_right = 13.0
	_delta_cash_pos_style = UIStyle.make_panel_style(UIStyle.CASH_PILL_BG, UIStyle.CASH_PILL_BORDER, 12, 2, 0, 12, 1)
	_delta_cash_pos_style.content_margin_right = 13.0
	_delta_neg_style = UIStyle.make_panel_style(UIStyle.NOISE_NEG_BG, UIStyle.NOISE_COLOR, 12, 2, 0, 12, 1)
	_delta_neg_style.content_margin_right = 13.0
	var iou_sb := UIStyle.make_panel_style(UIStyle.NOISE_PILL_BG, Color("#7F1D1D"), 11, 2, 0, 9, 1)

	# Popularity Split Header Row (y=72..104): [P] "Popularity" left | [IOU] [+11] "28 / 65" right
	var pop_row := HBoxContainer.new()
	pop_row.name = "PopHeaderRow"
	pop_row.position = Vector2(20, 72)
	pop_row.size = Vector2(528, 32)
	pop_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	pop_row.add_theme_constant_override("separation", 8)
	pop_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pop_row)

	var pop_icon_badge := Panel.new()
	pop_icon_badge.name = "PopIconBadge"
	pop_icon_badge.custom_minimum_size = Vector2(24, 24)
	pop_icon_badge.size = Vector2(24, 24)
	pop_icon_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pop_icon_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop_icon_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.POP_COLOR, UIStyle.POP_PILL_BORDER, 12, 2, 0, 0, 0))
	pop_row.add_child(pop_icon_badge)

	var pop_icon_lbl := Label.new()
	pop_icon_lbl.name = "Label"
	pop_icon_lbl.text = "P"
	pop_icon_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	pop_icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pop_icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pop_icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop_icon_lbl.add_theme_color_override("font_color", UIStyle.POP_PILL_INK)
	pop_icon_lbl.add_theme_font_size_override("font_size", 15)
	if bold_font != null:
		pop_icon_lbl.add_theme_font_override("font", bold_font)
	pop_icon_badge.add_child(pop_icon_lbl)

	_pop_title_label = Label.new()
	_pop_title_label.name = "PopTitleLabel"
	_pop_title_label.text = "Popularity"
	_pop_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pop_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pop_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pop_title_label.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
	_pop_title_label.add_theme_font_size_override("font_size", 22)
	if bold_font != null:
		_pop_title_label.add_theme_font_override("font", bold_font)
	pop_row.add_child(_pop_title_label)

	_pop_iou_badge = PanelContainer.new()
	_pop_iou_badge.name = "PopIouBadge"
	_pop_iou_badge.visible = false
	_pop_iou_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pop_iou_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pop_iou_badge.add_theme_stylebox_override("panel", iou_sb)
	pop_row.add_child(_pop_iou_badge)

	_pop_iou_label = Label.new()
	_pop_iou_label.text = "! IOU: -$10"
	_pop_iou_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pop_iou_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pop_iou_label.add_theme_color_override("font_color", Color.WHITE)
	_pop_iou_label.add_theme_font_size_override("font_size", 14)
	if bold_font != null:
		_pop_iou_label.add_theme_font_override("font", bold_font)
	_pop_iou_badge.add_child(_pop_iou_label)

	_pop_delta_pill = PanelContainer.new()
	_pop_delta_pill.name = "PopDeltaPill"
	_pop_delta_pill.visible = false
	_pop_delta_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pop_delta_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pop_delta_pill.add_theme_stylebox_override("panel", _delta_pop_pos_style)
	pop_row.add_child(_pop_delta_pill)

	_pop_delta_label = Label.new()
	_pop_delta_label.name = "Label"
	_pop_delta_label.text = "+0"
	_pop_delta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pop_delta_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pop_delta_label.add_theme_color_override("font_color", UIStyle.POP_PILL_INK)
	_pop_delta_label.add_theme_font_size_override("font_size", 17)
	if bold_font != null:
		_pop_delta_label.add_theme_font_override("font", bold_font)
	_pop_delta_pill.add_child(_pop_delta_label)

	_pop_value_label = Label.new()
	_pop_value_label.name = "PopValueLabel"
	_pop_value_label.text = "0 / 65"
	_pop_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pop_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pop_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pop_value_label.add_theme_color_override("font_color", UIStyle.INK_DARK)
	_pop_value_label.add_theme_font_size_override("font_size", 22)
	if bold_font != null:
		_pop_value_label.add_theme_font_override("font", bold_font)
	pop_row.add_child(_pop_value_label)

	# Cash Split Header Row (y=139..171): [$] "Cash" left | [IOU] [+$8] "$14 / $30" right
	var cash_row := HBoxContainer.new()
	cash_row.name = "CashHeaderRow"
	cash_row.position = Vector2(20, 139)
	cash_row.size = Vector2(528, 32)
	cash_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	cash_row.add_theme_constant_override("separation", 8)
	cash_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cash_row)

	var cash_icon_badge := Panel.new()
	cash_icon_badge.name = "CashIconBadge"
	cash_icon_badge.custom_minimum_size = Vector2(24, 24)
	cash_icon_badge.size = Vector2(24, 24)
	cash_icon_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cash_icon_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cash_icon_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CASH_COLOR, UIStyle.CASH_PILL_BORDER, 12, 2, 0, 0, 0))
	cash_row.add_child(cash_icon_badge)

	var cash_icon_lbl := Label.new()
	cash_icon_lbl.name = "Label"
	cash_icon_lbl.text = "$"
	cash_icon_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	cash_icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cash_icon_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cash_icon_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cash_icon_lbl.add_theme_color_override("font_color", UIStyle.CASH_PILL_INK)
	cash_icon_lbl.add_theme_font_size_override("font_size", 15)
	if bold_font != null:
		cash_icon_lbl.add_theme_font_override("font", bold_font)
	cash_icon_badge.add_child(cash_icon_lbl)

	_cash_title_label = Label.new()
	_cash_title_label.name = "CashTitleLabel"
	_cash_title_label.text = "Cash"
	_cash_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cash_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cash_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cash_title_label.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
	_cash_title_label.add_theme_font_size_override("font_size", 22)
	if bold_font != null:
		_cash_title_label.add_theme_font_override("font", bold_font)
	cash_row.add_child(_cash_title_label)

	_cash_iou_badge = PanelContainer.new()
	_cash_iou_badge.name = "CashIouBadge"
	_cash_iou_badge.visible = false
	_cash_iou_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cash_iou_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cash_iou_badge.add_theme_stylebox_override("panel", iou_sb)
	cash_row.add_child(_cash_iou_badge)

	_cash_iou_label = Label.new()
	_cash_iou_label.text = "! IOU RISK"
	_cash_iou_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cash_iou_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cash_iou_label.add_theme_color_override("font_color", Color.WHITE)
	_cash_iou_label.add_theme_font_size_override("font_size", 14)
	if bold_font != null:
		_cash_iou_label.add_theme_font_override("font", bold_font)
	_cash_iou_badge.add_child(_cash_iou_label)

	_cash_delta_pill = PanelContainer.new()
	_cash_delta_pill.name = "CashDeltaPill"
	_cash_delta_pill.visible = false
	_cash_delta_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cash_delta_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cash_delta_pill.add_theme_stylebox_override("panel", _delta_cash_pos_style)
	cash_row.add_child(_cash_delta_pill)

	_cash_delta_label = Label.new()
	_cash_delta_label.name = "Label"
	_cash_delta_label.text = "+$0"
	_cash_delta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cash_delta_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cash_delta_label.add_theme_color_override("font_color", UIStyle.CASH_PILL_INK)
	_cash_delta_label.add_theme_font_size_override("font_size", 17)
	if bold_font != null:
		_cash_delta_label.add_theme_font_override("font", bold_font)
	_cash_delta_pill.add_child(_cash_delta_label)

	_cash_value_label = Label.new()
	_cash_value_label.name = "CashValueLabel"
	_cash_value_label.text = "$0 / $30"
	_cash_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cash_value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cash_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cash_value_label.add_theme_color_override("font_color", UIStyle.INK_DARK)
	_cash_value_label.add_theme_font_size_override("font_size", 22)
	if bold_font != null:
		_cash_value_label.add_theme_font_override("font", bold_font)
	cash_row.add_child(_cash_value_label)

func _setup_stat_tooltips() -> void:
	_stat_tooltip = RichTextLabel.new()
	_stat_tooltip.name = "StatTooltip"
	_stat_tooltip.visible = false
	_stat_tooltip.z_index = 1500
	_stat_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stat_tooltip.bbcode_enabled = true
	_stat_tooltip.scroll_active = false
	_stat_tooltip.fit_content = true
	_stat_tooltip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stat_tooltip.size = Vector2(568, 0)
	_stat_tooltip.add_theme_stylebox_override("normal", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 16, 3, 10, 18, 13))
	_stat_tooltip.add_theme_color_override("default_color", UIStyle.INK_DARK)
	UIStyle.apply_rich_text_fonts(_stat_tooltip, UIStyle.TEXT_MD, UIStyle.TEXT_MD)
	_stat_tooltip.gui_input.connect(func(event: InputEvent):
		if not _stat_tooltip_pinned_touch or not _stat_tooltip.visible:
			return
		if event is InputEventScreenTouch and event.pressed:
			_arm_touch_dismiss_swallow(event.index)
			_hide_stat_tooltip()
			_stat_tooltip.accept_event()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_hide_stat_tooltip()
			_stat_tooltip.accept_event()
	)
	add_child(_stat_tooltip)

	var zones := [
		{
			"key": "days",
			"name": "DaysHover",
			"rect": Rect2(18, 22, 168, 42),
			"text": "[b]Day Progress:[/b] Reach [b][color=%s]4 ★ Star Cats[/color][/b] in the house within [b]%d days[/b] to win the run." % [UIStyle.POP_HEX_ON_CREAM, GameConstants.MAX_DAYS],
		},
		{
			"key": "tower",
			"name": "TowerHover",
			"rect": Rect2(196, 22, 188, 42),
			"text": "",
		},
		{
			"key": "stars",
			"name": "StarsHover",
			"rect": Rect2(394, 22, 156, 42),
			"text": "[b][color=%s]★ Stars:[/color][/b] End the day with [b][color=%s]4 ★ Star Cats[/color][/b] in the house to win the game." % [UIStyle.POP_HEX_ON_CREAM, UIStyle.POP_HEX_ON_CREAM],
		},
		{
			"key": "popularity",
			"name": "PopularityHover",
			"rect": Rect2(16, 70, 536, 60),
			"text": "[b][color=%s]Popularity[/color][/b] is used to buy new cats to add to your deck." % UIStyle.POP_HEX_ON_CREAM,
		},
		{
			"key": "cash",
			"name": "CashHover",
			"rect": Rect2(16, 136, 536, 82),
			"text": "[b][color=%s]Cash[/color][/b] is used to upgrade your cat tower." % UIStyle.CASH_HEX_ON_CREAM,
		},
		{
			"key": "noise",
			"name": "NoiseHover",
			"rect": Rect2(16, 228, 200, 52),
			"text": "[b][color=%s]Noise[/color][/b] is generated by [color=%s]noisy[/color] cats. Hit [b][color=%s]3 Noise[/color][/b] to bust: pick [b]1 cat[/b] on the tower to still score [color=%s]Cash[/color] and [color=%s]Popularity[/color] (except Day %d)." % [UIStyle.NOISE_HEX, UIStyle.NOISE_HEX, UIStyle.NOISE_HEX, UIStyle.CASH_HEX_ON_CREAM, UIStyle.POP_HEX_ON_CREAM, GameConstants.MAX_DAYS],
		},
		{
			"key": "noise_chance",
			"name": "NoiseChanceHover",
			"rect": Rect2(224, 228, 326, 52),
			"text": "[b][color=%s]Noise Risk[/color][/b] is the chance that the next cat you draw will be a [color=%s]noisy[/color] cat." % [UIStyle.NOISE_HEX, UIStyle.NOISE_HEX],
		},
	]

	for z in zones:
		var ctrl = Control.new()
		ctrl.name = z["name"]
		var rect: Rect2 = z["rect"]
		ctrl.position = rect.position
		ctrl.size = rect.size
		ctrl.mouse_filter = Control.MOUSE_FILTER_PASS
		ctrl.mouse_default_cursor_shape = Control.CURSOR_HELP
		var key: String = z["key"]
		var tip_text: String = z["text"]
		var anchor_y: float = rect.position.y
		ctrl.mouse_entered.connect(func():
			if UIStyle.is_any_modal_active():
				return
			_show_stat_tooltip(key, _resolve_tooltip_text(key, tip_text), anchor_y, false)
		)
		ctrl.mouse_exited.connect(func(): _hide_stat_tooltip(key))
		ctrl.gui_input.connect(func(event: InputEvent):
			if UIStyle.is_any_modal_active():
				return
			if event is InputEventScreenTouch and event.pressed:
				if _active_hover_key == key and _stat_tooltip.visible:
					_hide_stat_tooltip(key)
				else:
					_show_stat_tooltip(key, _resolve_tooltip_text(key, tip_text), anchor_y, true)
				ctrl.accept_event()
		)
		add_child(ctrl)
		_stat_hover_zones[key] = ctrl

func _resolve_tooltip_text(key: String, default_text: String) -> String:
	if key == "tower":
		var slots_left := maxi(0, _tower_capacity - _tower_used)
		var status_str := "[color=%s]Tower is full![/color]" % UIStyle.NOISE_HEX if slots_left == 0 else (
			"[color=%s]Only %d slot%s left![/color]" % [UIStyle.POP_HEX_ON_CREAM, slots_left, "" if slots_left == 1 else "s"] if slots_left <= 2 else "%d open slots." % slots_left
		)
		return "[b]Cat Tower Capacity (%d / %d):[/b] %s Exceeding capacity triggers [b][color=%s]Cat Stack Overflow[/color][/b]: rescue [b]1 cat[/b] on the tower before it topples (except Day %d)." % [
			_tower_used, _tower_capacity, status_str, UIStyle.NOISE_HEX, GameConstants.MAX_DAYS
		]
	if key == "cash":
		var thresholds := compute_tower_upgrade_thresholds(_tower_capacity, GameConstants.MAX_CASH)
		if thresholds.is_empty():
			return default_text
		var price_strs: Array[String] = []
		for t in thresholds:
			price_strs.append("$%d" % int(t["cumulative_cost"]))
		return "[b][color=%s]Cash[/color][/b] is used to upgrade your cat tower. Markers below the bar show upgrade thresholds (%s) · hover any marker for details." % [
			UIStyle.CASH_HEX_ON_CREAM, ", ".join(price_strs)
		]
	return default_text

static func compute_tower_upgrade_thresholds(start_tower_size: int, max_cash: int = GameConstants.MAX_CASH) -> Array[Dictionary]:
	var thresholds: Array[Dictionary] = []
	var sz: int = maxi(start_tower_size, 4)
	var cumulative: int = 0
	var steps: Array[int] = []
	while true:
		var step_cost: int = mini(sz - 3, GameConstants.MAX_TOWER_UPGRADE_COST)
		if step_cost <= 0 or cumulative + step_cost > max_cash:
			break
		cumulative += step_cost
		sz += 1
		steps.append(step_cost)
		thresholds.append({
			"upgrade_index": steps.size(),
			"from_size": start_tower_size,
			"to_size": sz,
			"step_cost": step_cost,
			"cumulative_cost": cumulative,
			"step_costs": steps.duplicate(),
		})
	return thresholds

static func get_cash_marker_state(threshold: int, banked: int, pending: int, busted: bool = false) -> String:
	var eff_delta: int = 0 if busted else pending
	var projected: int = mini(GameConstants.MAX_CASH, banked + eff_delta)
	if threshold <= banked and threshold <= projected:
		return "banked"
	if threshold > banked and threshold <= projected:
		return "pending"
	if threshold <= banked and threshold > projected:
		return "risk"
	return "upcoming"

static func format_cash_marker_tooltip(marker: Dictionary, banked: int, pending: int, busted: bool = false) -> String:
	var idx: int = int(marker.get("upgrade_index", 1))
	var from_sz: int = int(marker.get("from_size", 5))
	var to_sz: int = int(marker.get("to_size", from_sz + 1))
	var cum: int = int(marker.get("cumulative_cost", 2))
	var steps: Array = marker.get("step_costs", [cum])
	var eff_delta: int = 0 if busted else pending
	var projected: int = mini(GameConstants.MAX_CASH, banked + eff_delta)
	var state: String = get_cash_marker_state(cum, banked, pending, busted)

	var header: String
	match state:
		"banked":
			header = "[b][color=%s]✓ Ready · Tower Upgrade #%d ($%d Cash)[/color][/b]" % [UIStyle.CASH_HEX_ON_CREAM, idx, cum]
		"pending":
			header = "[b][color=%s]+ Unlocked Today · Tower Upgrade #%d ($%d Cash)[/color][/b]" % [UIStyle.POP_HEX_ON_CREAM, idx, cum]
		"risk":
			header = "[b][color=%s]! At Risk · Tower Upgrade #%d ($%d Cash)[/color][/b]" % [UIStyle.NOISE_HEX, idx, cum]
		_:
			header = "[b]Tower Upgrade #%d ($%d Cash)[/b]" % [idx, cum]

	var plural := "upgrade" if idx == 1 else "upgrades"
	var body := "Buy [b]%d %s[/b] in the Shop to grow your Cat Tower from [b]%d → %d slots[/b]." % [idx, plural, from_sz, to_sz]

	var lines: Array[String] = [header, body]
	if steps.size() >= 2:
		var parts: Array[String] = []
		for sc in steps:
			parts.append("$%d" % int(sc))
		lines.append("Cost breakdown: %s = [b]$%d[/b]" % [" + ".join(parts), cum])

	match state:
		"banked":
			var left_over: int = banked - cum
			var left_note := " ($%d banked left over)" % left_over if left_over > 0 else " (exact banked amount)"
			lines.append("[color=%s]Already covered by your [b]$%d banked Cash[/b]%s.[/color]" % [UIStyle.CASH_HEX_ON_CREAM, banked, left_note])
		"pending":
			lines.append("[color=%s][b]$%d banked + $%d pending = $%d projected.[/b][/color] End the day without busting to afford this!" % [UIStyle.CASH_HEX_ON_CREAM, banked, eff_delta, projected])
		"risk":
			var need: int = cum - projected
			var proj_str := ("$%d" % projected) if projected >= 0 else ("-$%d" % abs(projected))
			lines.append("[color=%s]Your $%d banked Cash covers this, but [b]-$%d pending[/b] drops you to %s (need +$%d more).[/color]" % [UIStyle.NOISE_HEX, banked, abs(eff_delta), proj_str, need])
		_:
			var need_up: int = cum - projected
			var cur_str := ("$%d" % projected) if projected >= 0 else ("-$%d" % abs(projected))
			var basis := "banked" if (busted or eff_delta == 0) else "projected"
			lines.append("[color=#654B3A]Need [b]+$%d more Cash[/b] (%s %s out of $%d).[/color]" % [need_up, cur_str, basis, cum])

	return "\n".join(lines)

func _setup_cash_marker_styles() -> void:
	_chip_style_banked = UIStyle.make_panel_style(UIStyle.CASH_PILL_BG, UIStyle.CASH_PILL_BORDER, 6, 2, 0, 0, 0)
	_chip_style_pending = UIStyle.make_panel_style(UIStyle.POP_PILL_BG, UIStyle.POP_PILL_BORDER, 6, 2, 3, 0, 0)
	_chip_style_pending.shadow_color = Color(UIStyle.POP_COLOR, 0.55)
	_chip_style_pending.shadow_offset = Vector2(0, 1)
	_chip_style_risk = UIStyle.make_panel_style(UIStyle.NOISE_NEG_BG, UIStyle.NOISE_NEG_BORDER, 6, 2, 0, 0, 0)
	_chip_style_upcoming = UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, Color(0.478431, 0.294118, 0.164706, 0.56), 6, 2, 0, 0, 0)

	for st_key in ["banked", "pending", "risk", "upcoming"]:
		var base_sb: StyleBoxFlat = _chip_style_banked if st_key == "banked" else (_chip_style_pending if st_key == "pending" else (_chip_style_risk if st_key == "risk" else _chip_style_upcoming))
		var h_sb: StyleBoxFlat = base_sb.duplicate()
		h_sb.border_color = UIStyle.POP_COLOR if st_key != "risk" else UIStyle.NOISE_BRIGHT
		h_sb.set_border_width_all(2)
		h_sb.shadow_size = 5
		h_sb.shadow_color = Color(UIStyle.POP_COLOR, 0.72) if st_key != "risk" else Color(UIStyle.NOISE_BRIGHT, 0.72)
		h_sb.shadow_offset = Vector2(0, 1)
		_chip_style_hover[st_key] = h_sb

func _setup_cash_markers_container() -> void:
	_cash_markers_root = Control.new()
	_cash_markers_root.name = "CashUpgradeMarkers"
	_cash_markers_root.position = Vector2.ZERO
	_cash_markers_root.size = Vector2(568, 224)
	_cash_markers_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cash_markers_root)
	# Ensure StatTooltip draws above markers while markers receive mouse events above CashHover
	if is_instance_valid(_stat_tooltip):
		move_child(_stat_tooltip, get_child_count() - 1)

func _rebuild_cash_markers_for_tower(tower_size: int) -> void:
	if not is_instance_valid(_cash_markers_root):
		return
	_cash_marker_tower_built_for = tower_size
	_hovered_marker_idx = -1
	for ch in _cash_markers_root.get_children():
		_cash_markers_root.remove_child(ch)
		ch.queue_free()
	_cash_marker_nodes.clear()

	var thresholds := compute_tower_upgrade_thresholds(tower_size, GameConstants.MAX_CASH)
	var bold_font := UIStyle.get_font()
	var cash_bar: Control = $CashBarBg
	var bar_left: float = cash_bar.position.x
	var bar_right: float = bar_left + cash_bar.size.x
	var bar_top: float = cash_bar.position.y
	var bar_bottom: float = bar_top + cash_bar.size.y
	var inner_h: float = maxf(8.0, cash_bar.size.y - 6.0)

	var tick_xs: Array[float] = []
	for m in thresholds:
		var raw_x: float = bar_left + 3.0 + BAR_INNER_WIDTH * (float(m["cumulative_cost"]) / float(GameConstants.MAX_CASH))
		tick_xs.append(clampf(raw_x, bar_left + 5.0, bar_right - 5.0))

	for i in range(thresholds.size()):
		var m: Dictionary = thresholds[i]
		var x_tick: float = tick_xs[i]
		var cost_val: int = int(m["cumulative_cost"])
		var label_str := "$%d" % cost_val
		var chip_w: float = 38.0 if cost_val >= 10 else 32.0
		var chip_h: float = 19.0
		var chip_x: float = clampf(x_tick - chip_w * 0.5, bar_left, bar_right - chip_w)
		var chip_y: float = bar_bottom + 4.0

		var tick_rect := ColorRect.new()
		tick_rect.name = "MarkerTick_%d" % i
		tick_rect.position = Vector2(x_tick - 1.0, bar_top + 3.0)
		tick_rect.size = Vector2(2.0, inner_h)
		tick_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cash_markers_root.add_child(tick_rect)

		var stem_rect := ColorRect.new()
		stem_rect.name = "MarkerStem_%d" % i
		stem_rect.position = Vector2(x_tick - 1.0, bar_bottom - 1.0)
		stem_rect.size = Vector2(2.0, 5.0)
		stem_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cash_markers_root.add_child(stem_rect)

		var chip_panel := Panel.new()
		chip_panel.name = "MarkerChip_%d" % i
		chip_panel.position = Vector2(chip_x, chip_y)
		chip_panel.size = Vector2(chip_w, chip_h)
		chip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cash_markers_root.add_child(chip_panel)

		var chip_lbl := Label.new()
		chip_lbl.name = "Label"
		chip_lbl.text = label_str
		chip_lbl.position = Vector2(0.0, -1.0)
		chip_lbl.size = Vector2(chip_w, chip_h + 1.0)
		chip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip_lbl.add_theme_font_size_override("font_size", 12)
		if bold_font != null:
			chip_lbl.add_theme_font_override("font", bold_font)
		chip_panel.add_child(chip_lbl)

		var min_gap: float = 999.0
		if i > 0:
			min_gap = minf(min_gap, x_tick - tick_xs[i - 1])
		if i + 1 < tick_xs.size():
			min_gap = minf(min_gap, tick_xs[i + 1] - x_tick)
		var hit_w: float = minf(maxf(26.0, chip_w + 2.0), maxf(16.0, min_gap - 2.0))
		var hit_x: float = clampf(x_tick - hit_w * 0.5, bar_left, bar_right - hit_w)

		var hit_ctrl := Control.new()
		hit_ctrl.name = "CashMarker_%d" % i
		hit_ctrl.position = Vector2(hit_x, bar_top - 2.0)
		hit_ctrl.size = Vector2(hit_w, (chip_y + chip_h + 1.0) - (bar_top - 2.0))
		hit_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
		hit_ctrl.mouse_default_cursor_shape = Control.CURSOR_HELP
		var marker_idx: int = i
		var hover_key: String = "cash_marker_%d" % i
		hit_ctrl.mouse_entered.connect(func():
			if UIStyle.is_any_modal_active():
				return
			_hovered_marker_idx = marker_idx
			_apply_single_cash_marker_style(marker_idx)
			var tip_txt := format_cash_marker_tooltip(_cash_marker_nodes[marker_idx]["data"], _banked_cash, _pending_cash, _is_busted)
			_show_stat_tooltip(hover_key, tip_txt, bar_top, false)
		)
		hit_ctrl.mouse_exited.connect(func():
			if _hovered_marker_idx == marker_idx:
				_hovered_marker_idx = -1
			_apply_single_cash_marker_style(marker_idx)
			_hide_stat_tooltip(hover_key)
		)
		hit_ctrl.gui_input.connect(func(event: InputEvent):
			if UIStyle.is_any_modal_active():
				return
			if event is InputEventScreenTouch and event.pressed:
				if _active_hover_key == hover_key and is_instance_valid(_stat_tooltip) and _stat_tooltip.visible:
					_hovered_marker_idx = -1
					_apply_single_cash_marker_style(marker_idx)
					_hide_stat_tooltip(hover_key)
				else:
					_hovered_marker_idx = marker_idx
					_apply_single_cash_marker_style(marker_idx)
					var tip_txt := format_cash_marker_tooltip(_cash_marker_nodes[marker_idx]["data"], _banked_cash, _pending_cash, _is_busted)
					_show_stat_tooltip(hover_key, tip_txt, bar_top, true)
				hit_ctrl.accept_event()
		)
		_cash_markers_root.add_child(hit_ctrl)

		_cash_marker_nodes.append({
			"data": m,
			"x_tick": x_tick,
			"chip_y": chip_y,
			"tick": tick_rect,
			"stem": stem_rect,
			"chip": chip_panel,
			"label": chip_lbl,
			"hit": hit_ctrl,
		})

func _apply_single_cash_marker_style(idx: int) -> void:
	if idx < 0 or idx >= _cash_marker_nodes.size():
		return
	var entry: Dictionary = _cash_marker_nodes[idx]
	var m: Dictionary = entry["data"]
	var state: String = get_cash_marker_state(int(m["cumulative_cost"]), _banked_cash, _pending_cash, _is_busted)
	var is_hov: bool = (_hovered_marker_idx == idx)
	var tick_rect: ColorRect = entry["tick"]
	var stem_rect: ColorRect = entry["stem"]
	var chip_panel: Panel = entry["chip"]
	var chip_lbl: Label = entry["label"]
	var x_tick: float = float(entry["x_tick"])
	var chip_y: float = float(entry["chip_y"])

	if is_instance_valid(tick_rect):
		if is_hov:
			tick_rect.position.x = x_tick - 1.5
			tick_rect.size.x = 3.0
			tick_rect.color = UIStyle.CREAM_BG
		else:
			tick_rect.position.x = x_tick - 1.0
			tick_rect.size.x = 2.0
			match state:
				"banked":
					tick_rect.color = Color("#0E4F28")
				"pending":
					tick_rect.color = UIStyle.POP_COLOR
				"risk":
					tick_rect.color = UIStyle.NOISE_BRIGHT
				_:
					tick_rect.color = Color(1.0, 0.973, 0.925, 0.50)

	if is_instance_valid(stem_rect):
		match state:
			"banked":
				stem_rect.color = UIStyle.CASH_PILL_BORDER
			"pending":
				stem_rect.color = UIStyle.POP_PILL_BORDER
			"risk":
				stem_rect.color = UIStyle.NOISE_NEG_BORDER
			_:
				stem_rect.color = Color(0.478431, 0.294118, 0.164706, 0.58)

	if is_instance_valid(chip_panel):
		chip_panel.position.y = chip_y - (1.0 if is_hov else 0.0)
		if is_hov and _chip_style_hover.has(state):
			chip_panel.add_theme_stylebox_override("panel", _chip_style_hover[state])
		else:
			match state:
				"banked":
					chip_panel.add_theme_stylebox_override("panel", _chip_style_banked)
				"pending":
					chip_panel.add_theme_stylebox_override("panel", _chip_style_pending)
				"risk":
					chip_panel.add_theme_stylebox_override("panel", _chip_style_risk)
				_:
					chip_panel.add_theme_stylebox_override("panel", _chip_style_upcoming)

	if is_instance_valid(chip_lbl):
		match state:
			"banked":
				chip_lbl.add_theme_color_override("font_color", UIStyle.CASH_PILL_INK)
			"pending":
				chip_lbl.add_theme_color_override("font_color", UIStyle.POP_PILL_INK)
			"risk":
				chip_lbl.add_theme_color_override("font_color", UIStyle.NOISE_NEG_INK)
			_:
				chip_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)

func _refresh_cash_markers() -> void:
	if _cash_marker_tower_built_for != _tower_capacity:
		_rebuild_cash_markers_for_tower(_tower_capacity)
	for i in range(_cash_marker_nodes.size()):
		_apply_single_cash_marker_style(i)
	if _hovered_marker_idx >= 0 and _hovered_marker_idx < _cash_marker_nodes.size() and is_instance_valid(_stat_tooltip) and _stat_tooltip.visible:
		if _active_hover_key == ("cash_marker_%d" % _hovered_marker_idx):
			_stat_tooltip.text = format_cash_marker_tooltip(_cash_marker_nodes[_hovered_marker_idx]["data"], _banked_cash, _pending_cash, _is_busted)
	elif _active_hover_key == "cash" and is_instance_valid(_stat_tooltip) and _stat_tooltip.visible:
		_stat_tooltip.text = _resolve_tooltip_text("cash", "")

func set_busted(busted: bool) -> void:
	_is_busted = busted
	if busted:
		_pending_cash = 0
	_refresh_cash_markers()

func _sync_stat_tooltip_rect() -> void:
	if not is_instance_valid(_stat_tooltip):
		return
	if _stat_tooltip.visible and _stat_tooltip.is_inside_tree():
		var h := maxf(_stat_tooltip.size.y, float(_stat_tooltip.get_content_height()) + 26.0)
		UIStyle.set_tooltip_rect(_stat_tooltip, Rect2(_stat_tooltip.global_position, Vector2(_stat_tooltip.size.x, h)))
	else:
		UIStyle.set_tooltip_rect(_stat_tooltip, Rect2())

func hide_stat_tooltip() -> void:
	_hide_stat_tooltip()

func _show_stat_tooltip(key: String, bbcode_text: String, _anchor_y: float, from_touch: bool = false) -> void:
	if not is_instance_valid(_stat_tooltip):
		return
	_active_hover_key = key
	_stat_tooltip_pinned_touch = from_touch
	_stat_tooltip.mouse_filter = Control.MOUSE_FILTER_STOP if from_touch else Control.MOUSE_FILTER_IGNORE
	_stat_tooltip.text = bbcode_text
	# Dock cleanly directly below CardBg inside the right rail — zero overlap with Cat Tower Columns 3-4!
	_stat_tooltip.size = Vector2(568.0, 0.0)
	_stat_tooltip.position = Vector2(0.0, 304.0)
	_stat_tooltip.visible = true
	_sync_stat_tooltip_rect()
	call_deferred("_sync_stat_tooltip_rect")

func _hide_stat_tooltip(key: String = "") -> void:
	if not is_instance_valid(_stat_tooltip):
		return
	if not key.is_empty() and _active_hover_key != key:
		return
	var prev_marker := _hovered_marker_idx
	_active_hover_key = ""
	_stat_tooltip_pinned_touch = false
	_stat_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stat_tooltip.visible = false
	UIStyle.set_tooltip_rect(_stat_tooltip, Rect2())
	if prev_marker >= 0:
		_hovered_marker_idx = -1
		_apply_single_cash_marker_style(prev_marker)

func _arm_touch_dismiss_swallow(touch_index: int = -1) -> void:
	_swallowing_touch_index = touch_index
	_swallowing_emulated_mouse = true
	_swallowing_emulated_mouse_until_ms = Time.get_ticks_msec() + 250

func _is_point_inside_hud_card(viewport_pos: Vector2) -> bool:
	if not has_node("CardBg"):
		return false
	var local_pos: Vector2 = get_global_transform_with_canvas().affine_inverse() * viewport_pos
	return Rect2($CardBg.position, $CardBg.size).has_point(local_pos)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var vp := get_viewport()
	if vp == null:
		return
	# When StatTooltip is pinned open on touch (overlaying EndDayButton below the HUD card),
	# tapping anywhere outside CardBg dismisses the tooltip and consumes the tap + its
	# touch-emulated mouse event so EndDayButton cannot be accidentally triggered.
	if event is InputEventScreenTouch:
		if not event.pressed:
			if _swallowing_touch_index != -1 and event.index == _swallowing_touch_index:
				_swallowing_touch_index = -1
				vp.set_input_as_handled()
			return
		if not (_stat_tooltip_pinned_touch and is_instance_valid(_stat_tooltip) and _stat_tooltip.visible):
			_swallowing_emulated_mouse = false
			_swallowing_touch_index = -1
			return
		if not _is_point_inside_hud_card(event.position):
			_arm_touch_dismiss_swallow(event.index)
			_hide_stat_tooltip()
			vp.set_input_as_handled()
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if _swallowing_emulated_mouse:
			var now_ms := Time.get_ticks_msec()
			if event.device == InputEvent.DEVICE_ID_EMULATION and now_ms <= _swallowing_emulated_mouse_until_ms:
				if not event.pressed:
					_swallowing_emulated_mouse = false
				vp.set_input_as_handled()
				return
			if now_ms > _swallowing_emulated_mouse_until_ms:
				_swallowing_emulated_mouse = false
		if event.pressed and _stat_tooltip_pinned_touch and is_instance_valid(_stat_tooltip) and _stat_tooltip.visible:
			if not _is_point_inside_hud_card(event.position):
				_hide_stat_tooltip()
				vp.set_input_as_handled()
		return

	if is_instance_valid(_stat_tooltip) and _stat_tooltip.visible:
		if event.is_action_pressed("cancel") or event.is_action_pressed("ui_cancel"):
			_hide_stat_tooltip()

func _exit_tree() -> void:
	if is_instance_valid(_stat_tooltip):
		UIStyle.set_tooltip_rect(_stat_tooltip, Rect2())

func _on_visibility_changed() -> void:
	if not visible:
		_hide_stat_tooltip()

func _update_bar(fill_ctrl: Control, pending_ctrl: Control, neg_ctrl: Control, current: int, delta: int, max_val: int) -> void:
	var cur_ratio = clampf(float(current) / float(max_val), 0.0, 1.0)
	var proj_ratio = clampf(float(current + delta) / float(max_val), 0.0, 1.0)
	var inner_w: float = BAR_INNER_WIDTH
	var fill_w: float = inner_w * cur_ratio
	fill_ctrl.position.x = 3.0
	fill_ctrl.size.x = fill_w
	fill_ctrl.visible = fill_w > 0.5

	var pend_w: float = inner_w * maxf(cur_ratio, proj_ratio)
	pending_ctrl.position.x = 3.0
	pending_ctrl.size.x = pend_w
	pending_ctrl.visible = delta > 0 and pend_w > 0.5

	if is_instance_valid(neg_ctrl):
		if delta < 0 and cur_ratio > proj_ratio:
			var neg_left: float = 3.0 + inner_w * proj_ratio
			var neg_w: float = inner_w * (cur_ratio - proj_ratio)
			neg_ctrl.position.x = neg_left
			neg_ctrl.size.x = maxf(4.0, neg_w)
			neg_ctrl.visible = true
		else:
			neg_ctrl.visible = false

func _update_iou_warnings(projected_pop: int, projected_cash: int) -> void:
	if is_instance_valid(_pop_iou_badge):
		var show_pop_iou := projected_pop < 0
		_pop_iou_badge.visible = show_pop_iou
		if show_pop_iou and is_instance_valid(_pop_iou_label):
			_pop_iou_label.text = "! IOU: -$%d" % GameConstants.IOU_PENALTY
	if is_instance_valid(_cash_iou_badge):
		var show_cash_iou := projected_cash < 0
		_cash_iou_badge.visible = show_cash_iou
		if show_cash_iou and is_instance_valid(_cash_iou_label):
			var pen := GameConstants.get_cash_iou_penalty(projected_cash)
			_cash_iou_label.text = "! IOU: -%d P" % pen

func _update_pop_delta_chip(delta: int) -> void:
	if not is_instance_valid(_pop_delta_pill) or not is_instance_valid(_pop_delta_label):
		return
	if delta == 0:
		_pop_delta_pill.visible = false
		return
	_pop_delta_pill.visible = true
	if delta > 0:
		_pop_delta_pill.add_theme_stylebox_override("panel", _delta_pop_pos_style)
		_pop_delta_label.add_theme_color_override("font_color", UIStyle.POP_PILL_INK)
		_pop_delta_label.text = "+%d" % delta
	else:
		_pop_delta_pill.add_theme_stylebox_override("panel", _delta_neg_style)
		_pop_delta_label.add_theme_color_override("font_color", UIStyle.NOISE_NEG_INK)
		_pop_delta_label.text = str(delta)

func _update_cash_delta_chip(delta: int) -> void:
	if not is_instance_valid(_cash_delta_pill) or not is_instance_valid(_cash_delta_label):
		return
	if delta == 0:
		_cash_delta_pill.visible = false
		return
	_cash_delta_pill.visible = true
	if delta > 0:
		_cash_delta_pill.add_theme_stylebox_override("panel", _delta_cash_pos_style)
		_cash_delta_label.add_theme_color_override("font_color", UIStyle.CASH_PILL_INK)
		_cash_delta_label.text = "+$%d" % delta
	else:
		_cash_delta_pill.add_theme_stylebox_override("panel", _delta_neg_style)
		_cash_delta_label.add_theme_color_override("font_color", UIStyle.NOISE_NEG_INK)
		_cash_delta_label.text = "-$%d" % abs(delta)

func set_popularity(pop):
	var pop_int := int(pop)
	if pop_int >= 0:
		$Popularity.text = "[color=%s]Popularity: %d / %d[/color]" % [UIStyle.POP_HEX_ON_CREAM, pop_int, GameConstants.MAX_POPULARITY]
	else:
		$Popularity.text = "[color=%s]Popularity: %d / %d[/color]" % [UIStyle.NOISE_HEX, pop_int, GameConstants.MAX_POPULARITY]
	if is_instance_valid(_pop_value_label):
		_pop_value_label.text = "%d / %d" % [pop_int, GameConstants.MAX_POPULARITY]
		_pop_value_label.add_theme_color_override("font_color", UIStyle.NOISE_COLOR if pop_int < 0 else UIStyle.INK_DARK)
	_update_pop_delta_chip(0)
	_update_bar($PopBarBg/PopBarFill, $PopBarBg/PopBarPending, $PopBarBg/PopBarNeg, pop_int, 0, GameConstants.MAX_POPULARITY)
	if is_instance_valid(_pop_iou_badge):
		_pop_iou_badge.visible = pop_int < 0

func set_cash(cash):
	var cash_int := int(cash)
	_banked_cash = cash_int
	_pending_cash = 0
	if cash_int >= 0:
		$Cash.text = "[color=%s]Cash: $%d / $%d[/color]" % [UIStyle.CASH_HEX_ON_CREAM, cash_int, GameConstants.MAX_CASH]
	else:
		$Cash.text = "[color=%s]Cash: -$%d / $%d[/color]" % [UIStyle.NOISE_HEX, abs(cash_int), GameConstants.MAX_CASH]
	if is_instance_valid(_cash_value_label):
		_cash_value_label.text = ("$%d / $%d" % [cash_int, GameConstants.MAX_CASH]) if cash_int >= 0 else ("-$%d / $%d" % [abs(cash_int), GameConstants.MAX_CASH])
		_cash_value_label.add_theme_color_override("font_color", UIStyle.NOISE_COLOR if cash_int < 0 else UIStyle.INK_DARK)
	_update_cash_delta_chip(0)
	_update_bar($CashBarBg/CashBarFill, $CashBarBg/CashBarPending, $CashBarBg/CashBarNeg, cash_int, 0, GameConstants.MAX_CASH)
	if is_instance_valid(_cash_iou_badge):
		_cash_iou_badge.visible = cash_int < 0
		if cash_int < 0 and is_instance_valid(_cash_iou_label):
			_cash_iou_label.text = "! IOU: -%d P" % GameConstants.get_cash_iou_penalty(cash_int)
	_refresh_cash_markers()

static func _format_trouble_count(num_trouble: float) -> String:
	var rounded: float = roundf(num_trouble)
	if is_equal_approx(num_trouble, rounded):
		return str(int(rounded))
	return "%.1f" % num_trouble

func update_trouble_chance(num_trouble, num_cats):
	var trouble_val: float = float(num_trouble)
	var cats_int: int = int(num_cats)
	var ratio: float = trouble_val / float(cats_int) if cats_int > 0 else 0.0
	var trouble_text: String = _format_trouble_count(trouble_val)
	var pct_suffix: String = (" (%d%%)" % int(round(clampf(ratio, 0.0, 1.0) * 100.0))) if cats_int > 0 else ""
	var col_hex: String = UIStyle.NOISE_HEX_BRIGHT if ratio > 0.5 else (UIStyle.POP_HEX_BRIGHT if ratio > 0.25 else UIStyle.CASH_HEX_BRIGHT)
	$TroubleChanceLabel.text = "[color=%s]Risk: %s/%d%s[/color]" % [col_hex, trouble_text, cats_int, pct_suffix]

func set_tower_capacity(cats_in_house: int, tower_size: int) -> void:
	_tower_used = maxi(0, cats_in_house)
	_tower_capacity = maxi(1, tower_size)
	$TowerLabel.text = "Tower %d / %d" % [_tower_used, _tower_capacity]
	var remaining := _tower_capacity - _tower_used
	if remaining <= 0:
		$TowerPill.add_theme_stylebox_override("panel", _tower_full_style)
		$TowerLabel.add_theme_color_override("font_color", UIStyle.NOISE_NEG_INK)
	elif remaining <= 2:
		$TowerPill.add_theme_stylebox_override("panel", _tower_warn_style)
		$TowerLabel.add_theme_color_override("font_color", Color("#7A4A00"))
	else:
		$TowerPill.add_theme_stylebox_override("panel", _tower_normal_style)
		$TowerLabel.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	if _active_hover_key == "tower" and is_instance_valid(_stat_tooltip) and _stat_tooltip.visible:
		_stat_tooltip.text = _resolve_tooltip_text("tower", "")
	_refresh_cash_markers()

func set_house_indicators(trouble: int, stars: int, cats_in_house: int = -1, tower_size: int = -1) -> void:
	var clamped_trouble = clampi(trouble, 0, GameConstants.MAX_NOISE)
	var pips = [$NoisePips/Pip1, $NoisePips/Pip2, $NoisePips/Pip3]
	for i in range(pips.size()):
		if i < clamped_trouble:
			pips[i].add_theme_stylebox_override("panel", _pip_danger_style if clamped_trouble >= 2 else _pip_warn_style)
		else:
			pips[i].add_theme_stylebox_override("panel", _pip_off_style)

	$StarsLabel.text = "★ %d / %d" % [stars, GameConstants.STARS_TO_WIN]
	$StarsPill.add_theme_stylebox_override("panel", _stars_win_style if stars >= GameConstants.STARS_TO_WIN else _stars_normal_style)
	if cats_in_house >= 0 and tower_size > 0:
		set_tower_capacity(cats_in_house, tower_size)

func update_stats(start_popularity, start_cash, earned_pop, earned_cash, days):
	var sp := int(start_popularity)
	var sc := int(start_cash)
	var ep := int(earned_pop)
	var ec := int(earned_cash)
	set_popularity(sp)
	set_cash(sc)

	if ep > 0:
		$Popularity.text += " [color=%s]+%d[/color]" % [UIStyle.POP_HEX_ON_CREAM, ep]
	elif ep < 0:
		$Popularity.text += " [color=%s]%d[/color]" % [UIStyle.NOISE_HEX, ep]
	_update_pop_delta_chip(ep)
	_update_bar($PopBarBg/PopBarFill, $PopBarBg/PopBarPending, $PopBarBg/PopBarNeg, sp, ep, GameConstants.MAX_POPULARITY)

	if days >= 0:
		$Days.text = "Day %d / %d" % [days, GameConstants.MAX_DAYS]
	if ec > 0:
		$Cash.text += " [color=%s]+$%d[/color]" % [UIStyle.CASH_HEX_ON_CREAM, ec]
	elif ec < 0:
		$Cash.text += " [color=%s]-$%d[/color]" % [UIStyle.NOISE_HEX, abs(ec)]
	_update_cash_delta_chip(ec)
	_banked_cash = sc
	_pending_cash = ec
	_is_busted = false
	_update_bar($CashBarBg/CashBarFill, $CashBarBg/CashBarPending, $CashBarBg/CashBarNeg, sc, ec, GameConstants.MAX_CASH)
	_update_iou_warnings(sp + ep, sc + ec)
	_refresh_cash_markers()

func _on_sleep_pressed() -> void:
	$Sleep.disabled = true
	end_day.emit()
