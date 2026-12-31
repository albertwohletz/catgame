extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const RunStatsGraphScript = preload("res://run_stats_graph.gd")
const CatTooltipScene = preload("res://cat_tooltip.tscn")
const MemeTexture = preload("res://sprites/areyawinningson.png")

@export var tower_size: int = 5
var run_stats: RunStats = null
var _stats_graph_card: Panel = null
var _stats_view: Control = null
var _scenario_pill: PanelContainer = null
var _scenario_pill_lbl: Label = null
var _loss_vbox: VBoxContainer = null
var _star_pips_lbl: Label = null
var _star_count_lbl: Label = null
var _star_hint_lbl: Label = null
var _kpi_grid: GridContainer = null
var _mvp_box: VBoxContainer = null
var _code_row_panel: PanelContainer = null
var _code_val_lbl: Label = null
var _code_copy_btn: Button = null
var _card_tooltip: PanelContainer = null
var _pinned_card: Control = null
var _share_button: Button = null
var _footer_hint: Label = null
var _sharing_in_progress: bool = false
var _share_feedback_seq: int = 0

signal new_game
signal retry_scenario

func _ready() -> void:
	z_index = UIStyle.Z_OVERLAY
	_setup_stats_view()
	_setup_loss_summary_card()
	_apply_theme()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _pinned_card != null:
		if event.is_action_pressed("ui_cancel"):
			_hide_card_tooltip()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if not _pinned_card.get_global_rect().has_point(event.position):
				_hide_card_tooltip()

func _setup_stats_view() -> void:
	_stats_graph_card = Panel.new()
	_stats_graph_card.name = "StatsGraphCard"
	_stats_graph_card.position = Vector2(36, 136)
	_stats_graph_card.size = Vector2(1336, 800)
	_stats_graph_card.visible = true
	add_child(_stats_graph_card)
	if has_node("MemeFrame"):
		move_child(_stats_graph_card, $MemeFrame.get_index())

	_stats_view = RunStatsGraphScript.new()
	_stats_view.name = "StatsView"
	_stats_view.position = Vector2(12, 10)
	_stats_view.size = Vector2(1312, 780)
	if _stats_view.has_signal("tooltip_opened"):
		_stats_view.tooltip_opened.connect(_hide_card_tooltip)
	_stats_graph_card.add_child(_stats_view)

func _setup_loss_summary_card() -> void:
	# Top-right Scenario + Difficulty pill
	_scenario_pill = PanelContainer.new()
	_scenario_pill.name = "ScenarioPill"
	_scenario_pill.position = Vector2(1416, 36)
	_scenario_pill.size = Vector2(468, 56)
	_scenario_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.SURFACE_COCOA, UIStyle.WOOD_BORDER, 24, 2, 6, 18, 8))
	_scenario_pill_lbl = Label.new()
	_scenario_pill_lbl.text = "2. Cat Heist · Normal"
	_scenario_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scenario_pill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_scenario_pill_lbl.clip_text = true
	_scenario_pill_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_scenario_pill_lbl.add_theme_color_override("font_color", UIStyle.CREAM_BG)
	_scenario_pill_lbl.add_theme_font_size_override("font_size", 20)
	_scenario_pill.add_child(_scenario_pill_lbl)
	add_child(_scenario_pill)

	# Build warm Cream LossSummaryCard contents directly inside MemeFrame
	var margin := MarginContainer.new()
	margin.name = "LossMargin"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	$MemeFrame.add_child(margin)

	_loss_vbox = VBoxContainer.new()
	_loss_vbox.name = "LossVBox"
	_loss_vbox.add_theme_constant_override("separation", 12)
	margin.add_child(_loss_vbox)

	# 1. Compact Meme Vignette + Star Goal Progress well
	var vignette_well := PanelContainer.new()
	vignette_well.name = "VignetteWell"
	vignette_well.add_theme_stylebox_override("panel", UIStyle.make_well_style(14, 12, 10))
	_loss_vbox.add_child(vignette_well)

	var vig_row := HBoxContainer.new()
	vig_row.add_theme_constant_override("separation", 14)
	vignette_well.add_child(vig_row)

	var meme_box := PanelContainer.new()
	meme_box.custom_minimum_size = Vector2(114, 150)
	meme_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meme_box.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 10, 2, 2, 3, 3))
	var meme_tr := TextureRect.new()
	meme_tr.texture = MemeTexture
	meme_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	meme_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	meme_tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meme_tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	meme_box.add_child(meme_tr)
	vig_row.add_child(meme_box)

	var star_col := VBoxContainer.new()
	star_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	star_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	star_col.add_theme_constant_override("separation", 4)
	vig_row.add_child(star_col)

	var star_hdr := Label.new()
	star_hdr.text = "STAR GOAL PROGRESS"
	star_hdr.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	star_hdr.add_theme_font_size_override("font_size", 14)
	star_col.add_child(star_hdr)

	_star_pips_lbl = Label.new()
	_star_pips_lbl.text = "★ ★ ★ ☆"
	_star_pips_lbl.add_theme_color_override("font_color", Color("#C98200"))
	_star_pips_lbl.add_theme_font_size_override("font_size", 32)
	star_col.add_child(_star_pips_lbl)

	_star_count_lbl = Label.new()
	_star_count_lbl.text = "0 / 4 Star Cats in Deck"
	_star_count_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_star_count_lbl.add_theme_font_size_override("font_size", 20)
	star_col.add_child(_star_count_lbl)

	_star_hint_lbl = Label.new()
	_star_hint_lbl.text = "Host 4 ★ Star Cats at once before Day 25!"
	_star_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_star_hint_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_star_hint_lbl.add_theme_font_size_override("font_size", 15)
	star_col.add_child(_star_hint_lbl)

	# 2. Compact 2x4 Run KPI Pill Grid
	var kpi_hdr := Label.new()
	kpi_hdr.text = "RUN SUMMARY"
	kpi_hdr.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	kpi_hdr.add_theme_font_size_override("font_size", 14)
	_loss_vbox.add_child(kpi_hdr)

	_kpi_grid = GridContainer.new()
	_kpi_grid.name = "KpiGrid"
	_kpi_grid.columns = 2
	_kpi_grid.add_theme_constant_override("h_separation", 10)
	_kpi_grid.add_theme_constant_override("v_separation", 8)
	_loss_vbox.add_child(_kpi_grid)

	# 3. Run MVPs & Top Troublemaker
	var mvp_hdr := Label.new()
	mvp_hdr.text = "RUN MVPS & CULPRIT"
	mvp_hdr.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	mvp_hdr.add_theme_font_size_override("font_size", 14)
	_loss_vbox.add_child(mvp_hdr)

	_mvp_box = VBoxContainer.new()
	_mvp_box.name = "LossMvpBox"
	_mvp_box.add_theme_constant_override("separation", 10)
	_loss_vbox.add_child(_mvp_box)

	var flex_spacer := Control.new()
	flex_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_loss_vbox.add_child(flex_spacer)

	# 4. Flex Custom Level Code Row inside LossVBox (replaces floating CodeRow sibling!)
	_code_row_panel = PanelContainer.new()
	_code_row_panel.name = "CustomCodeRow"
	_code_row_panel.visible = false
	_code_row_panel.add_theme_stylebox_override("panel", UIStyle.make_well_style(12, 12, 6))
	_loss_vbox.add_child(_code_row_panel)

	var code_hbox := HBoxContainer.new()
	code_hbox.add_theme_constant_override("separation", 8)
	_code_row_panel.add_child(code_hbox)

	var code_k := Label.new()
	code_k.text = "Level Code:"
	code_k.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	code_k.add_theme_font_size_override("font_size", 17)
	code_hbox.add_child(code_k)

	_code_val_lbl = Label.new()
	_code_val_lbl.name = "CodeValue"
	_code_val_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_val_lbl.clip_text = true
	_code_val_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_code_val_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_code_val_lbl.add_theme_font_size_override("font_size", 19)
	code_hbox.add_child(_code_val_lbl)

	_code_copy_btn = Button.new()
	_code_copy_btn.name = "CopyCodeButton"
	_code_copy_btn.text = "Copy"
	_code_copy_btn.custom_minimum_size = Vector2(124, 54) if UIStyle.is_mobile_web() else Vector2(116, 42)
	_code_copy_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_code_copy_btn.pressed.connect(_on_copy_code_button_pressed)
	code_hbox.add_child(_code_copy_btn)

	# Footer hint flush-aligned at x=36 (clear of bottom-right VersionPill!) + Share Run CTA
	_footer_hint = Label.new()
	_footer_hint.name = "FooterHint"
	_footer_hint.position = Vector2(36, 968)
	_footer_hint.size = Vector2(948, 46)
	_footer_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var inspect_verb: String = "Tap" if UIStyle.is_mobile_web() else "Hover"
	_footer_hint.text = "Tip: %s any day column, cat tile, or badge to inspect run details." % inspect_verb
	_footer_hint.add_theme_color_override("font_color", Color(1.0, 0.973, 0.925, 0.88))
	_footer_hint.add_theme_font_size_override("font_size", 18)
	add_child(_footer_hint)

	_share_button = Button.new()
	_share_button.name = "ShareButton"
	_share_button.text = "Share Run"
	_share_button.offset_left = 1018.0
	_share_button.offset_top = 950.0
	_share_button.offset_right = 1234.0
	_share_button.offset_bottom = 1034.0
	_share_button.clip_text = true
	_share_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_share_button.tooltip_text = "Generate and copy a shareable web summary link for this run"
	_share_button.pressed.connect(_on_share_button_pressed)
	add_child(_share_button)

	_card_tooltip = CatTooltipScene.instantiate()
	_card_tooltip.name = "LossCardTooltip"
	_card_tooltip.tooltip_delay = 0.0
	_card_tooltip.custom_minimum_size = Vector2(320, 0)
	add_child(_card_tooltip)

func _apply_theme() -> void:
	var dim = get_node_or_null("BackdropDim")
	if dim is ColorRect:
		dim.color = Color(0.094, 0.055, 0.031, 0.48)

	if has_node("MeowMedallion"):
		$MeowMedallion.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 46, 3, 6, 8, 8))

	var title: Label = $GameOver
	title.add_theme_color_override("font_color", UIStyle.NOISE_BRIGHT)
	title.add_theme_color_override("font_outline_color", UIStyle.WOOD_DARK)
	title.add_theme_constant_override("outline_size", 8)
	title.add_theme_font_size_override("font_size", 58)

	var sub: Label = $Subtitle
	sub.add_theme_color_override("font_color", UIStyle.CREAM_BG)
	sub.add_theme_color_override("font_outline_color", UIStyle.WOOD_DARK)
	sub.add_theme_constant_override("outline_size", 4)
	sub.add_theme_font_size_override("font_size", 22)

	# Unified Storybook Cream cards (replaces pure-white MemeFrame drift!)
	$MemeFrame.add_theme_stylebox_override("panel", UIStyle.make_card_style(20, 0, 0, 3))
	if is_instance_valid(_stats_graph_card):
		_stats_graph_card.add_theme_stylebox_override("panel", UIStyle.make_card_style(20, 12, 10, 3))

	$CodeRow.visible = false
	$CodeRow.add_theme_stylebox_override("panel", UIStyle.make_well_style(14, 10, 6))
	$CodeRow/CodeCaption.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	$CodeRow/CodeCaption.add_theme_font_size_override("font_size", 18)
	$CodeRow/CodeValue.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	$CodeRow/CodeValue.add_theme_font_size_override("font_size", 20)
	UIStyle.style_button($CodeRow/CopyCodeButton, "cream", 18, 12)
	if is_instance_valid(_code_copy_btn):
		UIStyle.style_button(_code_copy_btn, "cream", 18, 12)

	if is_instance_valid(_share_button):
		UIStyle.style_button(_share_button, "cream", 24, 18)
	UIStyle.style_button($RetryButton, "green", 26, 18)
	UIStyle.style_button($NewGameButton, "amber", 26, 18)

func format_duration(seconds: int) -> String:
	var clamped = max(0, seconds)
	return "%d:%02d" % [clamped / 60, clamped % 60]

func _clear_children(node: Node) -> void:
	if not is_instance_valid(node):
		return
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()

func _make_kpi_pill(k_text: String, v_text: String, v_color: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pill.add_theme_stylebox_override("panel", UIStyle.make_well_style(10, 12, 7))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	pill.add_child(row)

	var k := Label.new()
	k.text = k_text
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	k.add_theme_font_size_override("font_size", 16)
	row.add_child(k)

	var v := Label.new()
	v.text = v_text
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_theme_color_override("font_color", v_color)
	v.add_theme_font_size_override("font_size", 18)
	row.add_child(v)
	return pill

func _make_loss_mvp_card(card_name: String, tag_text: String, cat_name: String, sub_text: String, val_text: String, cat: Cat, accent: String, tip_text: String) -> PanelContainer:
	var bg := Color("#FFF8E1")
	var border := Color("#D99B16")
	var ink := UIStyle.POP_TEXT_ON_CREAM
	var tile_bg := Color("#FFF2C2")
	if accent == "coral":
		bg = Color("#FFF0EE")
		border = Color("#D9534F")
		ink = UIStyle.NOISE_COLOR
		tile_bg = Color("#FFE0DC")
	elif accent == "cash":
		bg = Color("#ECFBF1")
		border = Color("#2E9E5B")
		ink = UIStyle.CASH_TEXT_ON_CREAM
		tile_bg = Color("#D7F5E3")

	var card := PanelContainer.new()
	card.name = card_name
	card.custom_minimum_size = Vector2(0, 78)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(bg, border, 14, 2, 2, 10, 8))

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 12)
	card.add_child(hbox)

	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.custom_minimum_size = Vector2(56, 56)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_theme_stylebox_override("panel", UIStyle.make_panel_style(tile_bg, border, 10, 2, 0, 4, 4))
	var tex: Texture2D = RunStatsGraphScript.get_cat_icon_texture(cat) if cat != null else null
	if tex != null:
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile.add_child(tr)
	else:
		var bl := Label.new()
		bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bl.text = "P" if accent == "pop" else ("×" if accent == "coral" else "$")
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		bl.add_theme_color_override("font_color", ink)
		bl.add_theme_font_size_override("font_size", 22)
		tile.add_child(bl)
	hbox.add_child(tile)

	var mid := VBoxContainer.new()
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_theme_constant_override("separation", 1)
	hbox.add_child(mid)

	var tag := Label.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.text = tag_text
	tag.add_theme_color_override("font_color", ink)
	tag.add_theme_font_size_override("font_size", 13)
	mid.add_child(tag)

	var title := Label.new()
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.text = cat_name
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title.add_theme_font_size_override("font_size", 20)
	mid.add_child(title)

	if not sub_text.is_empty():
		var sub := Label.new()
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.text = sub_text
		sub.clip_text = true
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sub.add_theme_color_override("font_color", UIStyle.INK_MUTED)
		sub.add_theme_font_size_override("font_size", 14)
		mid.add_child(sub)

	var val := Label.new()
	val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	val.text = val_text
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val.add_theme_color_override("font_color", ink)
	val.add_theme_font_size_override("font_size", 22)
	hbox.add_child(val)

	if not tip_text.is_empty():
		card.set_meta("tooltip_text", tip_text)
		card.mouse_entered.connect(func():
			if is_instance_valid(_stats_view):
				_stats_view.dismiss_tooltip()
			if is_instance_valid(_card_tooltip):
				_card_tooltip.show_tooltip_for_control(tip_text, card, true, "left")
		)
		card.mouse_exited.connect(func():
			if _pinned_card != card and is_instance_valid(_card_tooltip):
				_card_tooltip.hide_tooltip()
		)
		card.gui_input.connect(func(ev: InputEvent):
			if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
				if _pinned_card == card and is_instance_valid(_card_tooltip) and _card_tooltip.visible:
					_hide_card_tooltip()
				else:
					if is_instance_valid(_stats_view):
						_stats_view.dismiss_tooltip()
					_pinned_card = card
					_card_tooltip.show_tooltip_for_control(tip_text, card, true, "left")
		)
	return card

func _hide_card_tooltip() -> void:
	_pinned_card = null
	if is_instance_valid(_card_tooltip):
		_card_tooltip.hide_tooltip()

func set_stats(stats: RunStats) -> void:
	run_stats = stats
	visible = true
	_hide_card_tooltip()
	if stats == null:
		return

	tower_size = max(1, stats.cat_tower_size)
	_sharing_in_progress = false
	_share_feedback_seq += 1
	if is_instance_valid(_share_button):
		_share_button.disabled = false
		_share_button.text = "Share Run"

	# Scenario pill + Random retry clarity
	var sc_name: String = GameConstants.SCENARIO_NAMES.get(stats.scenario, "Cat House")
	var sc_diff: String = GameConstants.SCENARIO_DIFFICULTY.get(stats.scenario, "")
	if stats.is_random_scenario:
		_scenario_pill_lbl.text = "Random Scenario · Streak Reset"
		$RetryButton.text = "Replay Same Seed"
	elif stats.scenario == GameConstants.CUSTOM_SCENARIO_ID and not stats.scenario_code.is_empty():
		_scenario_pill_lbl.text = "Custom · %s" % stats.scenario_code
		$RetryButton.text = "Retry Scenario"
	else:
		_scenario_pill_lbl.text = ("%s · %s" % [sc_name, sc_diff]) if not sc_diff.is_empty() else sc_name
		$RetryButton.text = "Retry Scenario"

	# Star goal progress meter
	var deck_stars: int = stats.get_deck_star_count()
	var filled_stars: int = mini(deck_stars, GameConstants.STARS_TO_WIN)
	var pips: Array[String] = []
	for i in range(GameConstants.STARS_TO_WIN):
		pips.append("★" if i < filled_stars else "☆")
	_star_pips_lbl.text = " ".join(pips)
	_star_count_lbl.text = "%d / %d Star Cats in Deck" % [deck_stars, GameConstants.STARS_TO_WIN]
	if deck_stars >= GameConstants.STARS_TO_WIN:
		_star_hint_lbl.text = "You had enough Stars in deck — expand your tower to draw all 4 together!"
	elif deck_stars == 3:
		_star_hint_lbl.text = "So close! One more Star Cat or tower slot could clinch the win."
	else:
		_star_hint_lbl.text = "Build Pop & Tower capacity early so 4 ★ Star Cats can visit together."

	# Rebuild 2x4 Run KPI pills
	_clear_children(_kpi_grid)
	var days_shown: int = stats.days if stats.days > 0 else GameConstants.MAX_DAYS
	var bust_col: Color = UIStyle.NOISE_COLOR if stats.days_failed > 0 else UIStyle.CASH_TEXT_ON_CREAM
	_kpi_grid.add_child(_make_kpi_pill("Days", "%d / %d" % [days_shown, GameConstants.MAX_DAYS], UIStyle.WOOD_DARK))
	_kpi_grid.add_child(_make_kpi_pill("Time", format_duration(stats.time_seconds), UIStyle.WOOD_DARK))
	_kpi_grid.add_child(_make_kpi_pill("Tower", "%d slots" % tower_size, UIStyle.WOOD_DARK))
	_kpi_grid.add_child(_make_kpi_pill("Deck", "%d cats" % stats.cats.size(), UIStyle.WOOD_DARK))
	_kpi_grid.add_child(_make_kpi_pill("Total Pop", "%d P" % stats.total_popularity, UIStyle.POP_TEXT_ON_CREAM))
	_kpi_grid.add_child(_make_kpi_pill("Best Pop", "%d P" % stats.best_pop_day, UIStyle.POP_TEXT_ON_CREAM))
	_kpi_grid.add_child(_make_kpi_pill("Total Cash", "$%d" % stats.total_cash, UIStyle.CASH_TEXT_ON_CREAM))
	_kpi_grid.add_child(_make_kpi_pill("Busts", str(stats.days_failed), bust_col))

	# Rebuild Pop MVP + Top Troublemaker (or Cash MVP fallback)
	_clear_children(_mvp_box)
	var pop_mvp: Dictionary = stats.get_pop_mvp()
	if not pop_mvp.is_empty():
		var p_copies: int = int(pop_mvp.get("copies", 0))
		var p_sub: String = "across %d copies" % p_copies if p_copies > 1 else "top scorer"
		var p_tip: String = "[b]Popularity MVP[/b]\n%s generated [color=%s]+%d Popularity[/color] across the run." % [str(pop_mvp["name"]), UIStyle.POP_HEX_ON_CREAM, int(pop_mvp["value"])]
		_mvp_box.add_child(_make_loss_mvp_card("PopMvpCard", "POPULARITY MVP", str(pop_mvp["name"]), p_sub, "+%d P" % int(pop_mvp["value"]), pop_mvp.get("cat", null), "pop", p_tip))
	else:
		_mvp_box.add_child(_make_loss_mvp_card("PopMvpCard", "POPULARITY MVP", "No Popularity scored", "", "-", null, "pop", ""))

	var culprit: Dictionary = stats.get_top_troublemaker()
	if not culprit.is_empty():
		var busts: int = int(culprit["value"])
		var c_tip: String = "[b]Biggest Troublemaker[/b]\n%s triggered %d day bust%s or tower crash%s." % [str(culprit["name"]), busts, "" if busts == 1 else "s", "" if busts == 1 else "es"]
		_mvp_box.add_child(_make_loss_mvp_card("CulpritCard", "TOP TROUBLEMAKER", str(culprit["name"]), "caused %d busted day%s" % [busts, "" if busts == 1 else "s"], "%d×" % busts, culprit.get("cat", null), "coral", c_tip))
	else:
		var cash_mvp: Dictionary = stats.get_cash_mvp()
		if not cash_mvp.is_empty():
			var cm_tip: String = "[b]Cash MVP[/b]\n%s generated [color=%s]+$%d Cash[/color] across the run." % [str(cash_mvp["name"]), UIStyle.CASH_HEX_ON_CREAM, int(cash_mvp["value"])]
			_mvp_box.add_child(_make_loss_mvp_card("CashMvpCard", "CASH MVP", str(cash_mvp["name"]), "top earner", "+$%d" % int(cash_mvp["value"]), cash_mvp.get("cat", null), "cash", cm_tip))

	var show_code = stats.scenario == GameConstants.CUSTOM_SCENARIO_ID and not stats.scenario_code.is_empty()
	$CodeRow.visible = false
	$CodeRow/CodeValue.text = stats.scenario_code
	if is_instance_valid(_code_row_panel):
		_code_row_panel.visible = show_code
	if show_code:
		if is_instance_valid(_code_val_lbl):
			_code_val_lbl.text = stats.scenario_code
		if is_instance_valid(_code_copy_btn):
			_code_copy_btn.text = "Copy"

	if is_instance_valid(_stats_view):
		_stats_view.set_run_stats(run_stats)
		_stats_view.set_end_badges(run_stats.get_end_badges(false, 6))
		_stats_view.visible = true

func _on_retry_button_pressed() -> void:
	_hide_card_tooltip()
	if is_instance_valid(_stats_view):
		_stats_view.dismiss_tooltip()
	visible = false
	emit_signal("retry_scenario")

func _on_new_game_button_pressed() -> void:
	_hide_card_tooltip()
	if is_instance_valid(_stats_view):
		_stats_view.dismiss_tooltip()
	emit_signal("new_game")

func _on_copy_code_button_pressed() -> void:
	if run_stats == null or run_stats.scenario_code.is_empty():
		return
	DisplayServer.clipboard_set(run_stats.scenario_code)
	if is_instance_valid(_code_copy_btn):
		_code_copy_btn.text = "Copied!"
	if has_node("CodeRow/CopyCodeButton"):
		$CodeRow/CopyCodeButton.text = "Copied!"
	get_tree().create_timer(1.2).timeout.connect(func():
		if is_instance_valid(self):
			if is_instance_valid(_code_copy_btn):
				_code_copy_btn.text = "Copy"
			if has_node("CodeRow/CopyCodeButton"):
				$CodeRow/CopyCodeButton.text = "Copy"
	)

func _on_share_button_pressed() -> void:
	if _sharing_in_progress or run_stats == null or not is_instance_valid(_share_button):
		return
	var bc = get_node_or_null("/root/BackendClient")
	if bc == null or not bc.has_method("ensure_run_share_url"):
		_show_share_feedback("Unavailable", "Sharing is unavailable offline.")
		return
	if bc.has_method("get_ready_share_url"):
		var ready_url: String = str(bc.get_ready_share_url()).strip_edges()
		if not ready_url.is_empty():
			_dispatch_share_url(bc, ready_url)
			return
	_sharing_in_progress = true
	_share_button.disabled = true
	_share_button.text = "Sharing..."
	var res: Dictionary = await bc.ensure_run_share_url(run_stats, false)
	if not is_inside_tree() or not is_instance_valid(_share_button):
		return
	_sharing_in_progress = false
	_share_button.disabled = false
	var url: String = str(res.get("url", "")).strip_edges()
	if bool(res.get("ok", false)) and not url.is_empty():
		_dispatch_share_url(bc, url)
	else:
		_show_share_feedback("Share Failed", str(res.get("error", "Could not generate share link.")))

func _dispatch_share_url(bc: Node, url: String) -> void:
	var sc_name: String = GameConstants.SCENARIO_NAMES.get(run_stats.scenario, "CatGame")
	var title: String = "Reached Day %d on %s · CatGame" % [run_stats.days, sc_name]
	var share_text: String = "Check out my CatGame run on %s (%d Pop, $%d Cash)!" % [sc_name, run_stats.total_popularity, run_stats.total_cash]
	var mode: String = "copied"
	if bc != null and bc.has_method("share_or_copy_run_url"):
		mode = str(bc.share_or_copy_run_url(url, title, share_text))
	else:
		DisplayServer.clipboard_set(url)
	_show_share_feedback("Shared!" if mode == "shared" else "Link Copied!", "Share link copied: " + url)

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
