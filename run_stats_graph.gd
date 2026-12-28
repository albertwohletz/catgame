extends Control

const UIStyle = preload("res://ui_style.gd")
const CatTooltipScene = preload("res://cat_tooltip.tscn")
const TowerIconTexture = preload("res://sprites/tree/cat_tower_segment-removebg-preview.png")
const GameConstants = preload("res://game_constants.gd")

const CHALKBOARD_BG := Color("#261D17")
const CHALKBOARD_BORDER := Color("#6E4427")
const CHALK_TEXT := Color("#F4E8D4")
const CHALK_MUTED := Color("#BAA994")
const GRID_LINE_COLOR := Color(1.0, 0.95, 0.86, 0.13)
const ZERO_LINE_COLOR := Color(1.0, 0.95, 0.86, 0.34)
const BUST_TINT := Color(0.90, 0.24, 0.22, 0.17)
const WIN_TINT := Color(0.96, 0.77, 0.26, 0.14)
const HOVER_TINT := Color(1.0, 0.96, 0.88, 0.11)
const HOVER_LINE := Color(1.0, 0.96, 0.88, 0.42)
const BUST_BADGE_COLOR := Color("#FF6B63")

const PLOT_LEFT := 76.0
const PLOT_RIGHT := 76.0
const PLOT_TOP := 40.0
const PLOT_BOTTOM := 54.0

static var _cat_texture_cache: Dictionary = {}

var _run_stats: RunStats = null
var _days: Array[Dictionary] = []
var _axis_scale: Dictionary = {}
var _hovered_day_idx: int = -1
var _pinned_day_idx: int = -1
var _hovering_purchase_item: bool = false
var _last_layout_size: Vector2 = Vector2.ZERO

var _header_bar: Control = null
var _title_row: VBoxContainer = null
var _title_lbl: Label = null
var _subtitle_lbl: Label = null
var _legend_box: HBoxContainer = null
var _legend_bust_chip: Control = null
var _legend_win_chip: Control = null
var _chart_canvas: Control = null
var _empty_label: Label = null
var _purchases_frame: Panel = null
var _purchases_scroll: ScrollContainer = null
var _purchases_content: Control = null
var _purchases_bg: Control = null
var _purchases_caption: Label = null
var _badges_bar: HBoxContainer = null
var _end_badges: Array[Dictionary] = []
var _tooltip: PanelContainer = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_ui()
	resized.connect(_on_resized)
	_apply_layout()
	if _run_stats != null:
		_rebuild_all()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		dismiss_tooltip()

func set_run_stats(stats: RunStats) -> void:
	_run_stats = stats
	_days = []
	_hovered_day_idx = -1
	_pinned_day_idx = -1
	_hovering_purchase_item = false
	dismiss_tooltip()
	if stats != null and stats.daily_history != null:
		for raw in stats.daily_history:
			if raw is Dictionary:
				_days.append(raw)
		_days.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("day", 0)) < int(b.get("day", 0))
		)
	if is_node_ready():
		_rebuild_all()

func get_axis_scale() -> Dictionary:
	return _axis_scale

func get_day_count() -> int:
	return _days.size()

func get_hovered_day_index() -> int:
	return _hovered_day_idx

func dismiss_tooltip() -> void:
	_pinned_day_idx = -1
	_hovering_purchase_item = false
	if is_instance_valid(_tooltip):
		_tooltip.hide_tooltip()

static func pick_nice_step(max_val: float, intervals: int = 5, min_step: int = 2) -> int:
	var raw_step = maxf(float(min_step), max_val / float(max(1, intervals)))
	var candidates: Array[int] = [1, 2, 3, 4, 5, 6, 8, 10, 12, 15, 20, 25, 30, 40, 50, 75, 100, 150, 200]
	for c in candidates:
		if c >= min_step and float(c) >= raw_step - 0.0001:
			return c
	return int(ceil(raw_step / 50.0)) * 50

static func compute_dual_axis_scale(pop_values: Array, cash_values: Array, pos_intervals: int = 5) -> Dictionary:
	var raw_pop_max: int = 0
	var raw_pop_min: int = 0
	for v in pop_values:
		var iv = int(v)
		raw_pop_max = max(raw_pop_max, iv)
		raw_pop_min = min(raw_pop_min, iv)

	var raw_cash_max: int = 0
	var raw_cash_min: int = 0
	for v in cash_values:
		var iv = int(v)
		raw_cash_max = max(raw_cash_max, iv)
		raw_cash_min = min(raw_cash_min, iv)

	# Minimum ceiling of 10 (5 intervals * step 2) keeps low-scoring runs clean and readable
	var pop_step: int = pick_nice_step(float(max(10, raw_pop_max)), pos_intervals, 2)
	var cash_step: int = pick_nice_step(float(max(10, raw_cash_max)), pos_intervals, 2)

	var pop_neg_ticks: int = int(ceil(float(-raw_pop_min) / float(pop_step))) if raw_pop_min < 0 else 0
	var cash_neg_ticks: int = int(ceil(float(-raw_cash_min) / float(cash_step))) if raw_cash_min < 0 else 0
	var neg_intervals: int = max(pop_neg_ticks, cash_neg_ticks)

	return {
		"pop_step": pop_step,
		"cash_step": cash_step,
		"pos_intervals": pos_intervals,
		"neg_intervals": neg_intervals,
		"total_intervals": pos_intervals + neg_intervals,
		"pop_min": -pop_step * neg_intervals,
		"pop_max": pop_step * pos_intervals,
		"cash_min": -cash_step * neg_intervals,
		"cash_max": cash_step * pos_intervals,
	}

static func group_purchased_cats(cats_bought: Array) -> Array[Dictionary]:
	var order: Array[String] = []
	var grouped: Dictionary = {}
	for item in cats_bought:
		if not (item is Cat):
			continue
		var c: Cat = item
		var key: String = c.name
		if not grouped.has(key):
			order.append(key)
			grouped[key] = {"cat": c, "count": 1}
		else:
			grouped[key]["count"] = int(grouped[key]["count"]) + 1
	var result: Array[Dictionary] = []
	for key in order:
		result.append(grouped[key])
	return result

static func _get_texture_region_image(tex: Texture2D) -> Image:
	if tex == null:
		return null
	if tex is AtlasTexture:
		var at: AtlasTexture = tex
		if at.atlas == null:
			return null
		var full_img: Image = at.atlas.get_image()
		if full_img == null or full_img.is_empty():
			return null
		var reg := Rect2i(at.region).intersection(Rect2i(Vector2i.ZERO, full_img.get_size()))
		if not reg.has_area():
			return null
		return full_img.get_region(reg)
	return tex.get_image()

static func _texture_has_visible_pixels(tex: Texture2D) -> bool:
	var img: Image = _get_texture_region_image(tex)
	if img == null or img.is_empty():
		return false
	var used: Rect2i = img.get_used_rect()
	return used.size.x >= 8 and used.size.y >= 8

static func _extract_texture_from_node(node: Node, allow_non_zero_frame: bool = false) -> Texture2D:
	if node == null:
		return null
	if node is AnimatedSprite2D:
		var sp: AnimatedSprite2D = node
		var sf: SpriteFrames = sp.sprite_frames
		if sf != null:
			var anim_name: StringName = &"default"
			if not sf.has_animation(anim_name):
				if sf.has_animation(&"alive"):
					anim_name = &"alive"
				else:
					var names = sf.get_animation_names()
					if not names.is_empty():
						anim_name = names[0]
			if sf.has_animation(anim_name):
				var fc: int = sf.get_frame_count(anim_name)
				if fc > 0:
					if not allow_non_zero_frame:
						var tex0 = sf.get_frame_texture(anim_name, 0)
						if _texture_has_visible_pixels(tex0):
							return tex0
					else:
						for idx in [0, fc / 2, fc - 1]:
							if idx >= 0 and idx < fc:
								var texp = sf.get_frame_texture(anim_name, idx)
								if _texture_has_visible_pixels(texp):
									return texp
	elif node is Sprite2D:
		var s2d: Sprite2D = node
		if _texture_has_visible_pixels(s2d.texture):
			return s2d.texture
	for child in node.get_children():
		var found = _extract_texture_from_node(child, allow_non_zero_frame)
		if found != null:
			return found
	return null

static func get_cat_icon_texture(cat: Cat) -> Texture2D:
	if cat == null or cat.animated_sprite == null:
		return null
	var cache_key: String = cat.animated_sprite.resource_path
	if cache_key.is_empty():
		cache_key = str(cat.animated_sprite.get_instance_id())
	if _cat_texture_cache.has(cache_key):
		return _cat_texture_cache[cache_key]
	var inst = cat.animated_sprite.instantiate()
	var tex: Texture2D = _extract_texture_from_node(inst, false)
	if tex == null:
		tex = _extract_texture_from_node(inst, true)
	if inst != null:
		inst.free()
	_cat_texture_cache[cache_key] = tex
	return tex

func _build_ui() -> void:
	# Header bar with title + legend
	_header_bar = Control.new()
	_header_bar.name = "HeaderBar"
	_header_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_header_bar)

	_title_row = VBoxContainer.new()
	_title_row.name = "TitleRow"
	_title_row.add_theme_constant_override("separation", 0)
	_title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header_bar.add_child(_title_row)

	_title_lbl = Label.new()
	_title_lbl.name = "TitleLabel"
	_title_lbl.text = "Run Stats Timeline"
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	var font = UIStyle.get_font()
	if font:
		_title_lbl.add_theme_font_override("font", font)
	_title_row.add_child(_title_lbl)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.name = "SubtitleLabel"
	_subtitle_lbl.text = ""
	_subtitle_lbl.clip_text = true
	_subtitle_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_subtitle_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	if font:
		_subtitle_lbl.add_theme_font_override("font", font)
	_title_row.add_child(_subtitle_lbl)

	_legend_box = HBoxContainer.new()
	_legend_box.name = "LegendBox"
	_legend_box.alignment = BoxContainer.ALIGNMENT_END
	_legend_box.add_theme_constant_override("separation", 10)
	_legend_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header_bar.add_child(_legend_box)

	_legend_box.add_child(_make_legend_chip("Pop (Left)", UIStyle.POP_COLOR, true))
	_legend_box.add_child(_make_legend_chip("Cash (Right)", UIStyle.CASH_COLOR, true))
	_legend_bust_chip = _make_legend_symbol_chip("×", "Bust", BUST_BADGE_COLOR)
	_legend_box.add_child(_legend_bust_chip)
	_legend_win_chip = _make_legend_symbol_chip("★", "Win", UIStyle.POP_COLOR)
	_legend_box.add_child(_legend_win_chip)

	# Chalkboard plot canvas
	_chart_canvas = Control.new()
	_chart_canvas.name = "ChartCanvas"
	_chart_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_chart_canvas.draw.connect(_draw_chart)
	_chart_canvas.gui_input.connect(_on_chart_gui_input)
	_chart_canvas.mouse_exited.connect(_on_chart_mouse_exited)
	add_child(_chart_canvas)

	_empty_label = Label.new()
	_empty_label.name = "EmptyLabel"
	_empty_label.text = "No daily stats recorded for this run yet."
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.add_theme_color_override("font_color", CHALK_MUTED)
	_empty_label.add_theme_font_size_override("font_size", 24)
	_empty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_empty_label.visible = false
	_chart_canvas.add_child(_empty_label)

	# Purchases tray directly beneath the chalkboard
	_purchases_frame = Panel.new()
	_purchases_frame.name = "PurchasesFrame"
	_purchases_frame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(
		UIStyle.CREAM_BG_ALT,
		Color(0.48, 0.29, 0.16, 0.42),
		14,
		2,
		0,
		0,
		0
	))
	add_child(_purchases_frame)

	_purchases_scroll = ScrollContainer.new()
	_purchases_scroll.name = "PurchasesScroll"
	_purchases_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_purchases_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_purchases_frame.add_child(_purchases_scroll)

	_purchases_content = Control.new()
	_purchases_content.name = "PurchasesContent"
	_purchases_content.mouse_filter = Control.MOUSE_FILTER_PASS
	_purchases_content.gui_input.connect(_on_purchases_gui_input)
	_purchases_content.mouse_exited.connect(_on_purchases_mouse_exited)
	_purchases_scroll.add_child(_purchases_content)

	_purchases_bg = Control.new()
	_purchases_bg.name = "PurchasesBackground"
	_purchases_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_purchases_bg.draw.connect(_draw_purchases_backdrop)
	_purchases_content.add_child(_purchases_bg)

	_purchases_caption = Label.new()
	_purchases_caption.name = "PurchasesCaption"
	_purchases_caption.text = "BOUGHT"
	_purchases_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_purchases_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_purchases_caption.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_purchases_caption.add_theme_font_size_override("font_size", 13)
	_purchases_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_purchases_frame.add_child(_purchases_caption)

	# Optional end-of-run badge strip (shown on Game Over when funny/novel badges trigger)
	_badges_bar = HBoxContainer.new()
	_badges_bar.name = "BadgesBar"
	_badges_bar.visible = false
	_badges_bar.add_theme_constant_override("separation", 10)
	add_child(_badges_bar)

	# Shared rich tooltip (snappy hover & touch inspection)
	_tooltip = CatTooltipScene.instantiate()
	_tooltip.name = "StatsTooltip"
	_tooltip.tooltip_delay = 0.0
	_tooltip.custom_minimum_size = Vector2(320, 0)
	add_child(_tooltip)

func _make_legend_chip(label_text: String, swatch_color: Color, is_line: bool) -> PanelContainer:
	var chip = PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", UIStyle.make_panel_style(CHALKBOARD_BG, CHALKBOARD_BORDER, 10, 2, 0, 10, 4))
	var hbox = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 7)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(hbox)

	var swatch = ColorRect.new()
	swatch.color = swatch_color
	swatch.custom_minimum_size = Vector2(18, 5) if is_line else Vector2(12, 12)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(swatch)

	var lbl = Label.new()
	lbl.text = label_text
	lbl.add_theme_color_override("font_color", CHALK_TEXT)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(lbl)
	return chip

func _make_legend_symbol_chip(symbol: String, label_text: String, sym_color: Color) -> PanelContainer:
	var chip = PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", UIStyle.make_panel_style(CHALKBOARD_BG, CHALKBOARD_BORDER, 10, 2, 0, 10, 4))
	var hbox = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 5)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(hbox)

	var sym = Label.new()
	sym.text = symbol
	sym.add_theme_color_override("font_color", sym_color)
	sym.add_theme_font_size_override("font_size", 16)
	sym.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(sym)

	var lbl = Label.new()
	lbl.text = label_text
	lbl.add_theme_color_override("font_color", CHALK_TEXT)
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(lbl)
	return chip

func _on_resized() -> void:
	if size != _last_layout_size:
		_apply_layout()
		_rebuild_purchases_grid()
		if is_instance_valid(_chart_canvas):
			_chart_canvas.queue_redraw()

func _apply_layout() -> void:
	if not is_instance_valid(_header_bar):
		return
	var w = maxf(size.x, 400.0)
	var h = maxf(size.y, 320.0)
	_last_layout_size = Vector2(w, h)

	var compact = h < 720.0
	var pad_x = 14.0 if compact else 18.0
	var pad_top = 6.0 if compact else 10.0
	var pad_bottom = 10.0 if compact else 14.0
	var header_h = 54.0 if compact else 64.0
	var inner_w = w - pad_x * 2.0

	_header_bar.position = Vector2(pad_x, pad_top)
	_header_bar.size = Vector2(inner_w, header_h)

	var legend_min_w: float = _legend_box.get_combined_minimum_size().x
	var legend_w: float = clampf(maxf(legend_min_w + 8.0, 260.0), 260.0, inner_w * 0.44)
	_title_row.position = Vector2(2, 0)
	_title_row.size = Vector2(maxf(200.0, inner_w - legend_w - 16.0), header_h)
	_title_lbl.add_theme_font_size_override("font_size", 24 if compact else 28)
	_subtitle_lbl.add_theme_font_size_override("font_size", 15 if compact else 17)

	var legend_h: float = 34.0 if compact else 38.0
	_legend_box.position = Vector2(inner_w - legend_w, (header_h - legend_h) * 0.5)
	_legend_box.size = Vector2(legend_w, legend_h)

	var chart_y = pad_top + header_h + (6.0 if compact else 10.0)
	var show_badges: bool = is_instance_valid(_badges_bar) and _badges_bar.visible
	var badges_h: float = 64.0 if show_badges else 0.0
	var badges_gap: float = 8.0 if show_badges else 0.0
	var remaining_h = h - chart_y - pad_bottom - badges_h - badges_gap
	var gap_y = 8.0 if compact else 12.0
	var chart_h = clampf((remaining_h - gap_y) * (0.56 if compact else 0.54), 190.0, 520.0)

	_chart_canvas.position = Vector2(pad_x, chart_y)
	_chart_canvas.size = Vector2(inner_w, chart_h)
	_empty_label.position = Vector2(24, 24)
	_empty_label.size = Vector2(inner_w - 48.0, chart_h - 48.0)

	var purch_y = chart_y + chart_h + gap_y
	var purch_h = maxf(120.0, remaining_h - chart_h - gap_y)
	_purchases_frame.position = Vector2(pad_x, purch_y)
	_purchases_frame.size = Vector2(inner_w, purch_h)

	_purchases_scroll.position = Vector2(0, 4)
	_purchases_scroll.size = Vector2(inner_w, purch_h - 8.0)

	_purchases_caption.position = Vector2(4, 6)
	_purchases_caption.size = Vector2(PLOT_LEFT - 8.0, 26.0)

	if is_instance_valid(_badges_bar):
		_badges_bar.position = Vector2(pad_x, purch_y + purch_h + badges_gap)
		_badges_bar.size = Vector2(inner_w, badges_h)

func _rebuild_all() -> void:
	_apply_layout()
	var pop_vals: Array = []
	var cash_vals: Array = []
	var bust_count: int = 0
	var has_win: bool = false
	for d in _days:
		pop_vals.append(int(d.get("pop_earned", 0)))
		cash_vals.append(int(d.get("cash_earned", 0)))
		if bool(d.get("busted", false)):
			bust_count += 1
		if bool(d.get("won", false)):
			has_win = true

	_axis_scale = compute_dual_axis_scale(pop_vals, cash_vals, 5)
	_empty_label.visible = _days.is_empty()
	_legend_bust_chip.visible = bust_count > 0
	_legend_win_chip.visible = has_win
	_rebuild_badges_bar()
	_apply_layout()

	if _days.is_empty():
		_subtitle_lbl.text = ""
	else:
		var parts: Array[String] = []
		if _run_stats != null:
			var sc_name: String = GameConstants.SCENARIO_NAMES.get(_run_stats.scenario, "")
			if not sc_name.is_empty():
				parts.append(sc_name)
		parts.append("%d Day%s" % [_days.size(), "" if _days.size() == 1 else "s"])
		if bust_count > 0:
			parts.append("%d Bust%s" % [bust_count, "" if bust_count == 1 else "s"])
		var total_bought_cats: int = 0
		var total_tower_ups: int = 0
		for d in _days:
			var cb = d.get("cats_bought", [])
			if cb is Array:
				total_bought_cats += cb.size()
			total_tower_ups += int(d.get("tower_upgrades", 0))
		parts.append("%d Cats Bought" % total_bought_cats)
		if total_tower_ups > 0:
			parts.append("+%d Tower" % total_tower_ups)
		_subtitle_lbl.text = "  ·  ".join(parts)

	_rebuild_purchases_grid()
	_chart_canvas.queue_redraw()
	_purchases_bg.queue_redraw()

func set_end_badges(badges: Array[Dictionary]) -> void:
	_end_badges = badges.duplicate()
	if is_node_ready():
		_rebuild_badges_bar()
		_apply_layout()
		_rebuild_purchases_grid()
		if is_instance_valid(_chart_canvas):
			_chart_canvas.queue_redraw()

static func _badge_palette(accent: String) -> Dictionary:
	match accent:
		"pop":
			return {"bg": Color("#FFF8E1"), "border": Color("#D99B16"), "tag": UIStyle.POP_TEXT_ON_CREAM, "tile": Color("#FFF2C2")}
		"cash", "green":
			return {"bg": Color("#ECFBF1"), "border": Color("#2E9E5B"), "tag": UIStyle.CASH_TEXT_ON_CREAM, "tile": Color("#D7F5E3")}
		"purple":
			return {"bg": Color("#F6EEFE"), "border": Color("#8B5CF6"), "tag": Color(UIStyle.ABILITY_HEX_ON_CREAM), "tile": Color("#EAD9FD")}
		"coral", "red":
			return {"bg": Color("#FFF0EE"), "border": Color("#D9534F"), "tag": UIStyle.NOISE_COLOR, "tile": Color("#FFE0DC")}
		_:
			return {"bg": Color("#FFF4E0"), "border": Color("#D97706"), "tag": Color("#B45309"), "tile": Color("#FDE6BC")}

func _rebuild_badges_bar() -> void:
	if not is_instance_valid(_badges_bar):
		return
	for ch in _badges_bar.get_children():
		_badges_bar.remove_child(ch)
		ch.queue_free()
	if _end_badges.is_empty():
		_badges_bar.visible = false
		return
	_badges_bar.visible = true

	var cap = Label.new()
	cap.text = "BADGES"
	cap.custom_minimum_size = Vector2(PLOT_LEFT - 10.0, 0)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	cap.add_theme_font_size_override("font_size", 13)
	_badges_bar.add_child(cap)

	for item in _end_badges:
		var is_challenge: bool = str(item.get("tier", "")) == "challenge"
		var pal: Dictionary = UIStyle.get_challenge_gold_palette() if is_challenge else _badge_palette(str(item.get("accent", "amber")))
		var card = PanelContainer.new()
		card.name = "Badge_" + str(item.get("id", "item"))
		card.set_meta("is_challenge", is_challenge)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if is_challenge:
			card.add_theme_stylebox_override("panel", UIStyle.make_challenge_gold_style(12, 10, 5))
		else:
			card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(pal["bg"], pal["border"], 12, 2, 0, 10, 5))

		var row = HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 9)
		card.add_child(row)

		var tile = PanelContainer.new()
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.custom_minimum_size = Vector2(46, 46)
		tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tile.add_theme_stylebox_override("panel", UIStyle.make_panel_style(pal["tile"], pal["border"], 10, 2, 0, 3, 3))
		var cat_obj = item.get("cat", null)
		var custom_tex = item.get("icon_texture", null)
		var tex: Texture2D = custom_tex if custom_tex is Texture2D else (get_cat_icon_texture(cat_obj) if cat_obj is Cat else null)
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
			var bl = Label.new()
			bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bl.text = str(item.get("badge_text", "★"))
			bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bl.size_flags_vertical = Control.SIZE_EXPAND_FILL
			bl.add_theme_color_override("font_color", pal["tag"])
			bl.add_theme_font_size_override("font_size", 17)
			tile.add_child(bl)
		row.add_child(tile)

		var mid = VBoxContainer.new()
		mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mid.add_theme_constant_override("separation", 0)
		row.add_child(mid)

		var title = Label.new()
		title.name = "BadgeTitle"
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.text = str(item.get("name", ""))
		title.clip_text = true
		title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		title.add_theme_font_size_override("font_size", 16)
		mid.add_child(title)

		var sub = Label.new()
		sub.name = "BadgeSub"
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.text = str(item.get("subtitle", ""))
		sub.clip_text = true
		sub.add_theme_color_override("font_color", UIStyle.INK_MUTED)
		sub.add_theme_font_size_override("font_size", 13)
		mid.add_child(sub)

		var detail_str = str(item.get("detail", ""))
		if not detail_str.is_empty():
			var pill = Label.new()
			pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pill.text = detail_str
			pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pill.add_theme_color_override("font_color", pal["tag"])
			pill.add_theme_font_size_override("font_size", 15)
			row.add_child(pill)

		if is_challenge:
			card.add_child(UIStyle.create_challenge_sparkle_overlay())

		var tip_txt: String = str(item.get("tooltip", ""))
		if not tip_txt.is_empty():
			card.set_meta("tooltip_text", tip_txt)
			card.mouse_entered.connect(func():
				_show_badge_tooltip(tip_txt, card)
			)
			card.mouse_exited.connect(func():
				if _pinned_day_idx == -1 and is_instance_valid(_tooltip):
					_tooltip.hide_tooltip()
			)
			card.gui_input.connect(func(ev: InputEvent):
				if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
					_show_badge_tooltip(tip_txt, card)
			)

		_badges_bar.add_child(card)

func _get_plot_rect() -> Rect2:
	var cw = _chart_canvas.size.x
	var ch = _chart_canvas.size.y
	return Rect2(PLOT_LEFT, PLOT_TOP, maxf(10.0, cw - PLOT_LEFT - PLOT_RIGHT), maxf(10.0, ch - PLOT_TOP - PLOT_BOTTOM))

func _get_day_center_x(day_idx: int, plot: Rect2) -> float:
	var n = max(1, _days.size())
	var col_w = plot.size.x / float(n)
	return plot.position.x + (float(day_idx) + 0.5) * col_w

func _value_to_y(val: float, min_val: float, max_val: float, plot: Rect2) -> float:
	var span = maxf(1.0, max_val - min_val)
	var t = (val - min_val) / span
	return plot.end.y - t * plot.size.y

func _draw_chart() -> void:
	var cw = _chart_canvas.size.x
	var ch = _chart_canvas.size.y
	var bg_rect = Rect2(Vector2.ZERO, Vector2(cw, ch))

	# Dark warm chalkboard panel with rounded wood frame
	var sb = UIStyle.make_panel_style(CHALKBOARD_BG, CHALKBOARD_BORDER, 16, 3, 4, 0, 0)
	sb.draw(_chart_canvas.get_canvas_item(), bg_rect)

	if _days.is_empty():
		return

	var plot = _get_plot_rect()
	var n = _days.size()
	var col_w = plot.size.x / float(n)
	var font: Font = UIStyle.get_font()
	if font == null:
		font = ThemeDB.fallback_font

	var pos_intervals: int = int(_axis_scale.get("pos_intervals", 5))
	var neg_intervals: int = int(_axis_scale.get("neg_intervals", 0))
	var total_intervals: int = max(1, pos_intervals + neg_intervals)
	var pop_step: int = int(_axis_scale.get("pop_step", 2))
	var cash_step: int = int(_axis_scale.get("cash_step", 2))
	var pop_min: float = float(_axis_scale.get("pop_min", 0))
	var pop_max: float = float(_axis_scale.get("pop_max", 10))
	var cash_min: float = float(_axis_scale.get("cash_min", 0))
	var cash_max: float = float(_axis_scale.get("cash_max", 10))

	# 1. Column background tints (Busted = subtle red, Victory = subtle gold, Hovered = soft chalk)
	for i in range(n):
		var d = _days[i]
		var col_x = plot.position.x + float(i) * col_w
		var col_rect = Rect2(col_x + 1.0, plot.position.y, maxf(2.0, col_w - 2.0), plot.size.y)
		if bool(d.get("busted", false)):
			_chart_canvas.draw_rect(col_rect, BUST_TINT, true)
		elif bool(d.get("won", false)):
			_chart_canvas.draw_rect(col_rect, WIN_TINT, true)
		if i == _hovered_day_idx or i == _pinned_day_idx:
			_chart_canvas.draw_rect(col_rect, HOVER_TINT, true)
			var cx = _get_day_center_x(i, plot)
			_chart_canvas.draw_line(Vector2(cx, plot.position.y), Vector2(cx, plot.end.y), HOVER_LINE, 1.5, true)

	# 2. Horizontal gridlines & dual Y-axis tick labels
	var axis_font_size = 15
	for idx in range(total_intervals + 1):
		var tick_k: int = idx - neg_intervals
		var frac = float(idx) / float(total_intervals)
		var y = plot.end.y - frac * plot.size.y
		var is_zero = (tick_k == 0)
		var line_col = ZERO_LINE_COLOR if is_zero else GRID_LINE_COLOR
		var line_w = 2.0 if is_zero else 1.0
		_chart_canvas.draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), line_col, line_w)

		# Left Y-axis (Yellow Popularity)
		var pop_val = tick_k * pop_step
		var pop_txt = str(pop_val)
		_chart_canvas.draw_string(
			font,
			Vector2(8.0, y + 5.0),
			pop_txt,
			HORIZONTAL_ALIGNMENT_RIGHT,
			PLOT_LEFT - 18.0,
			axis_font_size,
			UIStyle.POP_COLOR
		)

		# Right Y-axis (Green Cash)
		var cash_val = tick_k * cash_step
		var cash_txt = ("-$%d" % abs(cash_val)) if cash_val < 0 else ("$%d" % cash_val)
		_chart_canvas.draw_string(
			font,
			Vector2(plot.end.x + 10.0, y + 5.0),
			cash_txt,
			HORIZONTAL_ALIGNMENT_LEFT,
			PLOT_RIGHT - 16.0,
			axis_font_size,
			UIStyle.CASH_COLOR
		)

	# Left & right axis vertical borders + axis headers
	_chart_canvas.draw_line(Vector2(plot.position.x, plot.position.y), Vector2(plot.position.x, plot.end.y), Color(UIStyle.POP_COLOR, 0.45), 2.0)
	_chart_canvas.draw_line(Vector2(plot.end.x, plot.position.y), Vector2(plot.end.x, plot.end.y), Color(UIStyle.CASH_COLOR, 0.45), 2.0)

	_chart_canvas.draw_string(font, Vector2(8.0, 22.0), "POP", HORIZONTAL_ALIGNMENT_RIGHT, PLOT_LEFT - 16.0, 14, UIStyle.POP_COLOR)
	_chart_canvas.draw_string(font, Vector2(plot.end.x + 10.0, 22.0), "CASH", HORIZONTAL_ALIGNMENT_LEFT, PLOT_RIGHT - 16.0, 14, UIStyle.CASH_COLOR)

	# 3. Build data points for both series
	var pop_pts := PackedVector2Array()
	var cash_pts := PackedVector2Array()
	for i in range(n):
		var d = _days[i]
		var cx = _get_day_center_x(i, plot)
		var py = _value_to_y(float(d.get("pop_earned", 0)), pop_min, pop_max, plot)
		var cy = _value_to_y(float(d.get("cash_earned", 0)), cash_min, cash_max, plot)
		pop_pts.append(Vector2(cx, py))
		cash_pts.append(Vector2(cx, cy))

	# 4. Draw polylines (subtle drop shadow + vibrant chalk lines)
	if n >= 2:
		var shadow_off = Vector2(0, 2.0)
		var pop_shadow := PackedVector2Array()
		var cash_shadow := PackedVector2Array()
		for i in range(n):
			pop_shadow.append(pop_pts[i] + shadow_off)
			cash_shadow.append(cash_pts[i] + shadow_off)
		_chart_canvas.draw_polyline(cash_shadow, Color(0, 0, 0, 0.45), 5.2, true)
		_chart_canvas.draw_polyline(pop_shadow, Color(0, 0, 0, 0.45), 5.2, true)
		_chart_canvas.draw_polyline(cash_pts, UIStyle.CASH_COLOR, 3.6, true)
		_chart_canvas.draw_polyline(pop_pts, UIStyle.POP_COLOR, 3.8, true)

	# 5. Draw data markers
	var base_r = 5.2 if n <= 16 else 4.2
	for i in range(n):
		var is_active = (i == _hovered_day_idx or i == _pinned_day_idx)
		var r = (base_r + 2.6) if is_active else base_r
		var pp = pop_pts[i]
		var cp = cash_pts[i]

		# Cash point (green)
		_chart_canvas.draw_circle(cp, r + 1.8, CHALKBOARD_BG)
		_chart_canvas.draw_circle(cp, r, UIStyle.CASH_COLOR)
		if is_active:
			_chart_canvas.draw_circle(cp, r * 0.42, Color.WHITE)

		# Pop point (yellow) — slight ring if overlapping cash
		var overlapping = absf(pp.y - cp.y) < 5.0
		if overlapping:
			_chart_canvas.draw_circle(pp, r + 1.4, UIStyle.CASH_COLOR)
			_chart_canvas.draw_circle(pp, r - 0.6, UIStyle.POP_COLOR)
		else:
			_chart_canvas.draw_circle(pp, r + 1.8, CHALKBOARD_BG)
			_chart_canvas.draw_circle(pp, r, UIStyle.POP_COLOR)
			if is_active:
				_chart_canvas.draw_circle(pp, r * 0.42, Color.WHITE)

	# 6. X-axis day labels + Bust (×) / Win (★) badges
	var day_font_size = 15 if n <= 18 else 13
	_chart_canvas.draw_string(font, Vector2(8.0, plot.end.y + 22.0), "DAY", HORIZONTAL_ALIGNMENT_RIGHT, PLOT_LEFT - 18.0, 13, CHALK_MUTED)
	for i in range(n):
		var d = _days[i]
		var day_num = int(d.get("day", i + 1))
		var is_busted = bool(d.get("busted", false))
		var is_won = bool(d.get("won", false))
		var is_active = (i == _hovered_day_idx or i == _pinned_day_idx)
		var col_x = plot.position.x + float(i) * col_w

		var lbl_col = CHALK_TEXT
		if is_won:
			lbl_col = UIStyle.POP_COLOR
		elif is_busted:
			lbl_col = BUST_BADGE_COLOR
		elif is_active:
			lbl_col = Color.WHITE

		_chart_canvas.draw_string(
			font,
			Vector2(col_x, plot.end.y + 22.0),
			str(day_num),
			HORIZONTAL_ALIGNMENT_CENTER,
			col_w,
			day_font_size,
			lbl_col
		)

		if is_busted:
			_chart_canvas.draw_string(
				font,
				Vector2(col_x, plot.end.y + 42.0),
				"×",
				HORIZONTAL_ALIGNMENT_CENTER,
				col_w,
				18,
				BUST_BADGE_COLOR
			)
		elif is_won:
			_chart_canvas.draw_string(
				font,
				Vector2(col_x, plot.end.y + 42.0),
				"★",
				HORIZONTAL_ALIGNMENT_CENTER,
				col_w,
				17,
				UIStyle.POP_COLOR
			)

func _draw_purchases_backdrop() -> void:
	if _days.is_empty():
		return
	var plot = _get_plot_rect()
	var n = _days.size()
	var col_w = plot.size.x / float(n)
	var bh = _purchases_bg.size.y

	for i in range(n):
		var d = _days[i]
		var col_x = plot.position.x + float(i) * col_w
		var col_rect = Rect2(col_x + 1.0, 0.0, maxf(2.0, col_w - 2.0), bh)
		if bool(d.get("busted", false)):
			_purchases_bg.draw_rect(col_rect, Color(0.88, 0.24, 0.22, 0.09), true)
		elif bool(d.get("won", false)):
			_purchases_bg.draw_rect(col_rect, Color(0.96, 0.77, 0.26, 0.12), true)
		elif i % 2 == 1:
			_purchases_bg.draw_rect(col_rect, Color(0.48, 0.29, 0.16, 0.045), true)
		if i == _hovered_day_idx or i == _pinned_day_idx:
			_purchases_bg.draw_rect(col_rect, Color(0.96, 0.77, 0.26, 0.18), true)

func _rebuild_purchases_grid() -> void:
	if not is_instance_valid(_purchases_content):
		return
	for child in _purchases_content.get_children():
		if child != _purchases_bg:
			child.queue_free()

	var scroll_w = _purchases_scroll.size.x
	var min_h = maxf(80.0, _purchases_scroll.size.y)
	if _days.is_empty():
		_purchases_content.custom_minimum_size = Vector2(scroll_w, min_h)
		_purchases_bg.size = Vector2(scroll_w, min_h)
		return

	var plot = _get_plot_rect()
	var n = _days.size()
	var col_w = plot.size.x / float(n)
	var tile_size = clampf(col_w - 6.0, 32.0, 46.0)
	var v_gap = 5.0
	var top_pad = 6.0
	var bottom_pad = 10.0

	var max_col_h: float = min_h

	for i in range(n):
		var d = _days[i]
		var day_num = int(d.get("day", i + 1))
		var cats_bought = d.get("cats_bought", [])
		var grouped = group_purchased_cats(cats_bought if cats_bought is Array else [])
		var tower_ups = int(d.get("tower_upgrades", 0))

		var cx = _get_day_center_x(i, plot)
		var cur_y = top_pad

		for entry in grouped:
			var cat: Cat = entry["cat"]
			var count: int = int(entry["count"])
			var tile = _make_cat_purchase_tile(cat, count, day_num, i, tile_size)
			tile.position = Vector2(round(cx - tile_size * 0.5), cur_y)
			_purchases_content.add_child(tile)
			cur_y += tile_size + v_gap

		if tower_ups > 0:
			var t_tile = _make_tower_purchase_tile(tower_ups, day_num, i, tile_size)
			t_tile.position = Vector2(round(cx - tile_size * 0.5), cur_y)
			_purchases_content.add_child(t_tile)
			cur_y += tile_size + v_gap

		if cur_y + bottom_pad > max_col_h:
			max_col_h = cur_y + bottom_pad

	_purchases_content.custom_minimum_size = Vector2(scroll_w, max_col_h)
	_purchases_bg.position = Vector2.ZERO
	_purchases_bg.size = Vector2(scroll_w, max_col_h)
	_purchases_bg.queue_redraw()

func _make_cat_purchase_tile(cat: Cat, count: int, day_num: int, day_idx: int, tile_size: float) -> Button:
	var btn = Button.new()
	btn.name = "BoughtCat_D%d_%s" % [day_num, cat.name.replace(" ", "_")]
	btn.size = Vector2(tile_size, tile_size)
	btn.custom_minimum_size = Vector2(tile_size, tile_size)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.mouse_filter = Control.MOUSE_FILTER_STOP

	var bg = Color("#FFF3C4") if cat.star else Color("#FFFBF2")
	var hover_bg = Color("#FFE899") if cat.star else Color("#FFF1D6")
	var border = UIStyle.POP_COLOR if cat.star else Color(0.48, 0.29, 0.16, 0.45)
	var border_w = 2 if cat.star else 1
	var normal_sb = UIStyle.make_panel_style(bg, border, 8, border_w, 0, 0, 0)
	var hover_sb = UIStyle.make_panel_style(hover_bg, UIStyle.WOOD_BORDER if not cat.star else UIStyle.POP_TEXT_ON_CREAM, 8, 2, 2, 0, 0)
	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", hover_sb)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	var icon_rect = TextureRect.new()
	icon_rect.position = Vector2(3, 3)
	icon_rect.size = Vector2(tile_size - 6.0, tile_size - 6.0)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_rect.texture = get_cat_icon_texture(cat)
	btn.add_child(icon_rect)

	if cat.star:
		var star_lbl = Label.new()
		star_lbl.text = "★"
		star_lbl.position = Vector2(2, -1)
		star_lbl.size = Vector2(16, 16)
		star_lbl.add_theme_color_override("font_color", UIStyle.POP_COLOR)
		star_lbl.add_theme_color_override("font_outline_color", UIStyle.POP_OUTLINE)
		star_lbl.add_theme_constant_override("outline_size", 3)
		star_lbl.add_theme_font_size_override("font_size", 11 if tile_size < 38.0 else 13)
		star_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(star_lbl)

	if count > 1:
		var badge = PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.WOOD_DARK, UIStyle.CREAM_BG, 4, 1, 0, 3, 0))
		badge.anchor_left = 1.0
		badge.anchor_top = 1.0
		badge.anchor_right = 1.0
		badge.anchor_bottom = 1.0
		badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
		badge.offset_right = 0.0
		badge.offset_bottom = 0.0
		var b_lbl = Label.new()
		b_lbl.text = "×%d" % count
		b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b_lbl.add_theme_color_override("font_color", Color.WHITE)
		b_lbl.add_theme_font_size_override("font_size", 10 if tile_size < 38.0 else 11)
		b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(b_lbl)
		btn.add_child(badge)

	btn.mouse_entered.connect(func():
		_hovering_purchase_item = true
		_set_hovered_day(day_idx, false)
		_show_cat_tooltip(cat, count, day_num, btn)
	)
	btn.mouse_exited.connect(func():
		_hovering_purchase_item = false
		if _pinned_day_idx == -1:
			_tooltip.hide_tooltip()
	)
	btn.pressed.connect(func():
		_pinned_day_idx = day_idx
		_set_hovered_day(day_idx, false)
		_show_cat_tooltip(cat, count, day_num, btn)
	)
	return btn

func _make_tower_purchase_tile(upgrades: int, day_num: int, day_idx: int, tile_size: float) -> Button:
	var btn = Button.new()
	btn.name = "BoughtTower_D%d" % day_num
	btn.size = Vector2(tile_size, tile_size)
	btn.custom_minimum_size = Vector2(tile_size, tile_size)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.mouse_filter = Control.MOUSE_FILTER_STOP

	var normal_sb = UIStyle.make_panel_style(Color("#E3F7EB"), UIStyle.CASH_COLOR, 8, 2, 0, 0, 0)
	var hover_sb = UIStyle.make_panel_style(Color("#CCF0DA"), UIStyle.CASH_TEXT_ON_CREAM, 8, 2, 2, 0, 0)
	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", hover_sb)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	var icon_rect = TextureRect.new()
	icon_rect.position = Vector2(3, 3)
	icon_rect.size = Vector2(tile_size - 6.0, tile_size - 6.0)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_rect.texture = TowerIconTexture
	btn.add_child(icon_rect)

	var badge = PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CASH_TEXT_ON_CREAM, UIStyle.CREAM_BG, 4, 1, 0, 3, 0))
	badge.anchor_left = 1.0
	badge.anchor_top = 1.0
	badge.anchor_right = 1.0
	badge.anchor_bottom = 1.0
	badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
	badge.offset_right = 0.0
	badge.offset_bottom = 0.0
	var b_lbl = Label.new()
	b_lbl.text = "+%d" % upgrades
	b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b_lbl.add_theme_color_override("font_color", Color.WHITE)
	b_lbl.add_theme_font_size_override("font_size", 10 if tile_size < 38.0 else 11)
	b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(b_lbl)
	btn.add_child(badge)

	btn.mouse_entered.connect(func():
		_hovering_purchase_item = true
		_set_hovered_day(day_idx, false)
		_show_tower_tooltip(upgrades, day_num, btn)
	)
	btn.mouse_exited.connect(func():
		_hovering_purchase_item = false
		if _pinned_day_idx == -1:
			_tooltip.hide_tooltip()
	)
	btn.pressed.connect(func():
		_pinned_day_idx = day_idx
		_set_hovered_day(day_idx, false)
		_show_tower_tooltip(upgrades, day_num, btn)
	)
	return btn

func _hit_test_day_index(local_x: float) -> int:
	if _days.is_empty():
		return -1
	var plot = _get_plot_rect()
	if local_x < plot.position.x or local_x > plot.end.x:
		return -1
	var n = _days.size()
	var col_w = plot.size.x / float(n)
	return clampi(int((local_x - plot.position.x) / col_w), 0, n - 1)

func _set_hovered_day(day_idx: int, show_day_tip: bool) -> void:
	if _hovered_day_idx != day_idx:
		_hovered_day_idx = day_idx
		_chart_canvas.queue_redraw()
		_purchases_bg.queue_redraw()
	if show_day_tip:
		if day_idx >= 0 and day_idx < _days.size():
			_show_day_tooltip(day_idx)
		elif _pinned_day_idx == -1:
			_tooltip.hide_tooltip()

func _on_chart_gui_input(event: InputEvent) -> void:
	if _days.is_empty():
		return
	if event is InputEventMouseMotion:
		var idx = _hit_test_day_index(event.position.x)
		_pinned_day_idx = -1
		_set_hovered_day(idx, true)
	elif (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		var idx = _hit_test_day_index(event.position.x)
		if idx == -1 or idx == _pinned_day_idx:
			dismiss_tooltip()
			_set_hovered_day(-1, false)
		else:
			_pinned_day_idx = idx
			_set_hovered_day(idx, true)

func _on_chart_mouse_exited() -> void:
	if _pinned_day_idx == -1 and not _hovering_purchase_item:
		_set_hovered_day(-1, true)

func _on_purchases_gui_input(event: InputEvent) -> void:
	if _days.is_empty() or _hovering_purchase_item:
		return
	if event is InputEventMouseMotion:
		var idx = _hit_test_day_index(event.position.x)
		_pinned_day_idx = -1
		_set_hovered_day(idx, true)
	elif (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		var idx = _hit_test_day_index(event.position.x)
		if idx == -1 or idx == _pinned_day_idx:
			dismiss_tooltip()
			_set_hovered_day(-1, false)
		else:
			_pinned_day_idx = idx
			_set_hovered_day(idx, true)

func _on_purchases_mouse_exited() -> void:
	if _pinned_day_idx == -1 and not _hovering_purchase_item:
		_set_hovered_day(-1, true)

func build_day_tooltip_text(day_idx: int) -> String:
	if day_idx < 0 or day_idx >= _days.size():
		return ""
	var d = _days[day_idx]
	var day_num = int(d.get("day", day_idx + 1))
	var pop_val = int(d.get("pop_earned", 0))
	var cash_val = int(d.get("cash_earned", 0))
	var is_busted = bool(d.get("busted", false))
	var bust_reason = str(d.get("bust_reason", ""))
	var is_won = bool(d.get("won", false))
	var iou_type = str(d.get("iou_type", ""))

	var header = "[b]Day %d[/b]" % day_num
	if is_won:
		header += "  [color=%s]★ VICTORY![/color]" % UIStyle.POP_HEX_ON_CREAM
	elif is_busted:
		var bust_label = "CRASHED" if bust_reason == "overflow" else ("BAMBOOZLED" if bust_reason == "bamboozled" else "BUSTED")
		header += "  [color=%s]× %s[/color]" % [UIStyle.NOISE_HEX, bust_label]

	var pop_str = ("%+d" % pop_val) if pop_val != 0 else "0"
	var cash_str = ("+$%d" % cash_val) if cash_val > 0 else (("-$%d" % abs(cash_val)) if cash_val < 0 else "$0")
	var score_line = "[color=%s]Pop: %s[/color]  ·  [color=%s]Cash: %s[/color]" % [
		UIStyle.POP_HEX_ON_CREAM, pop_str,
		UIStyle.CASH_HEX_ON_CREAM, cash_str,
	]
	if is_won:
		score_line += "  [font_size=17][color=#6E5442](winning board)[/color][/font_size]"

	var lines: Array[String] = [header, score_line]
	var iou_pen = int(d.get("iou_penalty", 0))
	if iou_type == "cash":
		var pen_val = iou_pen if iou_pen > 0 else GameConstants.get_cash_iou_penalty(cash_val)
		lines.append("[font_size=18][color=%s]IOU Penalty: -%d Pop (negative cash)[/color][/font_size]" % [UIStyle.NOISE_HEX, pen_val])
	elif iou_type == "pop":
		var pen_val = iou_pen if iou_pen > 0 else GameConstants.IOU_PENALTY
		lines.append("[font_size=18][color=%s]IOU Penalty: -$%d Cash (negative pop)[/color][/font_size]" % [UIStyle.NOISE_HEX, pen_val])

	var cats_bought = d.get("cats_bought", [])
	var grouped = group_purchased_cats(cats_bought if cats_bought is Array else [])
	var tower_ups = int(d.get("tower_upgrades", 0))
	if not grouped.is_empty() or tower_ups > 0:
		var buy_parts: Array[String] = []
		for entry in grouped:
			var c: Cat = entry["cat"]
			var cnt: int = int(entry["count"])
			var label = ("★ " + c.name) if c.star else c.name
			if cnt > 1:
				label += " ×%d" % cnt
			buy_parts.append(label)
		if tower_ups > 0:
			buy_parts.append("[color=%s]Tower +%d[/color]" % [UIStyle.CASH_HEX_ON_CREAM, tower_ups])
		lines.append("[font_size=19][color=#6E5442]Bought:[/color] %s[/font_size]" % ", ".join(buy_parts))
	elif not is_won:
		lines.append("[font_size=18][color=#6E5442]No shop purchases[/color][/font_size]")

	return "\n".join(lines)

func build_cat_tooltip_text(cat: Cat, count: int, day_num: int) -> String:
	var header = "[b]%s[/b]" % cat.name
	if cat.star:
		header += "  [color=%s]★ Star[/color]" % UIStyle.POP_HEX_ON_CREAM

	var chips: Array[String] = []
	chips.append("[color=%s]Cost: %d Pop[/color]" % [UIStyle.POP_HEX_ON_CREAM, cat.cost])
	if cat.popularity != 0 or cat.ability_type == Cat.AbilityType.SCORE_POP:
		var p_txt = ("+%d" % cat.popularity) if cat.popularity > 0 else str(cat.popularity)
		if cat.ability_type == Cat.AbilityType.SCORE_POP:
			p_txt += "+"
		chips.append("[color=%s]%s Pop[/color]" % [UIStyle.POP_HEX_ON_CREAM, p_txt])
	if cat.cash != 0 or cat.ability_type == Cat.AbilityType.SCORE_CASH or cat.ability_type == Cat.AbilityType.SHAKE_MARACAS:
		var c_txt = ("+$%d" % cat.cash) if cat.cash > 0 else (("-$%d" % abs(cat.cash)) if cat.cash < 0 else "$0")
		if cat.ability_type == Cat.AbilityType.SCORE_CASH or cat.ability_type == Cat.AbilityType.SHAKE_MARACAS:
			c_txt += "+"
		chips.append("[color=%s]%s[/color]" % [UIStyle.CASH_HEX_ON_CREAM, c_txt])
	if cat.trouble > 0:
		chips.append("[color=%s]♫ Noise[/color]" % UIStyle.NOISE_HEX)
	elif cat.trouble < 0:
		chips.append("[color=%s]Quiet (-1 ♫)[/color]" % UIStyle.CASH_HEX_ON_CREAM)
	elif cat.ability_type == Cat.AbilityType.SET_NOISE_TWO:
		chips.append("[color=%s]♫ Sets Noise to 2[/color]" % UIStyle.NOISE_HEX)
	elif cat.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE:
		chips.append("[color=%s]♫ +1 Noise at 2/3[/color]" % UIStyle.NOISE_HEX)

	var lines: Array[String] = [header]
	lines.append("[font_size=18][color=#6E5442]Bought %s on Day %d[/color][/font_size]" % [("×%d" % count if count > 1 else "1×"), day_num])
	lines.append("[font_size=19]%s[/font_size]" % "  ·  ".join(chips))
	var desc = cat.ability_description.strip_edges()
	if not desc.is_empty():
		lines.append(desc)
	return "\n".join(lines)

func _show_day_tooltip(day_idx: int) -> void:
	if not is_instance_valid(_tooltip) or day_idx < 0 or day_idx >= _days.size():
		return
	var text = build_day_tooltip_text(day_idx)
	var plot = _get_plot_rect()
	var cx = _get_day_center_x(day_idx, plot)
	var chart_global = _chart_canvas.get_global_rect().position
	var anchor = chart_global + Vector2(cx + 18.0, plot.position.y + 12.0)
	var avoid = Rect2(chart_global.x + cx - 22.0, chart_global.y, 44.0, _chart_canvas.size.y)
	_tooltip.show_tooltip_at_global(text, anchor, avoid, true)

func _show_cat_tooltip(cat: Cat, count: int, day_num: int, tile: Control) -> void:
	if not is_instance_valid(_tooltip) or cat == null:
		return
	var text = build_cat_tooltip_text(cat, count, day_num)
	var rect = tile.get_global_rect()
	var anchor = Vector2(rect.end.x + 10.0, rect.position.y - 6.0)
	var avoid = Rect2(rect.position.x - 10.0, rect.position.y, rect.size.x + 20.0, rect.size.y)
	_tooltip.show_tooltip_at_global(text, anchor, avoid, true)

func _show_tower_tooltip(upgrades: int, day_num: int, tile: Control) -> void:
	if not is_instance_valid(_tooltip):
		return
	var slot_word = "slot" if upgrades == 1 else "slots"
	var text = "[b]Cat Tower Upgrade[/b]\n[color=%s]+%d %s bought on Day %d[/color]\nLets %d more cat%s safely sit on your tower." % [
		UIStyle.CASH_HEX_ON_CREAM,
		upgrades,
		slot_word,
		day_num,
		upgrades,
		"" if upgrades == 1 else "s",
	]
	var rect = tile.get_global_rect()
	var anchor = Vector2(rect.end.x + 10.0, rect.position.y - 6.0)
	var avoid = Rect2(rect.position.x - 10.0, rect.position.y, rect.size.x + 20.0, rect.size.y)
	_tooltip.show_tooltip_at_global(text, anchor, avoid, true)

func _show_badge_tooltip(text: String, card: Control) -> void:
	if not is_instance_valid(_tooltip) or text.is_empty():
		return
	var rect = card.get_global_rect()
	var anchor = Vector2(rect.position.x + 12.0, rect.position.y - 12.0)
	var avoid = Rect2(rect.position.x, rect.position.y - 6.0, rect.size.x, rect.size.y + 12.0)
	_tooltip.show_tooltip_at_global(text, anchor, avoid, true)
