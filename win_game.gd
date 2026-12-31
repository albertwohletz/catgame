extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const CatInHouseScript = preload("res://cat_in_house.gd")
const RunStatsGraphScript = preload("res://run_stats_graph.gd")
const CatTooltipScene = preload("res://cat_tooltip.tscn")
const PartyCatScene = preload("res://cats/party_cat.tscn")

class ConfettiOverlay extends Control:
	var _t: float = 0.0
	const PIECES := [
		[0.06, 0.12, 56.0, 0.0, "#F6C844"],
		[0.14, 0.48, 48.0, 1.3, "#3CD97E"],
		[0.24, 0.80, 62.0, 2.7, "#FFE066"],
		[0.37, 0.25, 52.0, 0.8, "#FF6B6B"],
		[0.52, 0.64, 58.0, 1.9, "#F6C844"],
		[0.66, 0.18, 46.0, 3.1, "#3CD97E"],
		[0.78, 0.55, 60.0, 0.5, "#A78BFA"],
		[0.89, 0.34, 50.0, 2.2, "#FFE066"],
		[0.95, 0.72, 54.0, 1.1, "#F6C844"],
	]

	func _init() -> void:
		name = "VictoryConfetti"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(1920, 1080)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		queue_redraw()

	func _draw() -> void:
		for p in PIECES:
			var x: float = float(p[0]) * 1920.0 + sin(_t * 1.4 + float(p[3])) * 18.0
			var y: float = fmod(float(p[1]) * 1080.0 + _t * float(p[2]), 1120.0) - 20.0
			var col := Color(str(p[4]))
			col.a = 0.62
			draw_rect(Rect2(x, y, 10.0, 10.0), col, true)

var run_stats: RunStats = null
var _stats_view: Control = null
var _winning_board_strip: PanelContainer = null
var _winning_board_hdr: Label = null
var _winning_board_sub: Label = null
var _winning_board_row: HBoxContainer = null

var _right_vbox: VBoxContainer = null
var _hero_score_pill: PanelContainer = null
var _hero_score_rtl: RichTextLabel = null
var _mastery_banner: PanelContainer = null
var _mastery_banner_tip: String = ""
var _mastery_banner_tween: Tween = null
var _gold_star_icon: ImageTexture = null
var _summary_panel: PanelContainer = null
var _summary_grid: GridContainer = null
var _mvp_section_lbl: Label = null
var _mvp_box: VBoxContainer = null
var _highlights_header_row: HBoxContainer = null
var _highlights_section_lbl: Label = null
var _highlights_scroll: ScrollContainer = null
var _highlights_box: VBoxContainer = null
var _highlights_fade_lbl: Label = null
var _code_bar_panel: PanelContainer = null
var _code_bar_val: Label = null
var _code_bar_copy: Button = null

var _footer_bar: HBoxContainer = null
var _badge_tooltip: PanelContainer = null
var _pinned_card: Control = null
var _share_button: Button = null
var _replay_button: Button = null
var _name_popup_scrim: Button = null
var _name_close_btn: Button = null
var _name_char_count_lbl: Label = null
var _name_validation_lbl: Label = null
var _name_glare_bg: PanelContainer = null
var _glare_busy: bool = false
var _glare_seq: int = 0
var _sharing_in_progress: bool = false
var _share_feedback_seq: int = 0

signal new_game
signal retry_scenario

func _ready() -> void:
	z_index = UIStyle.Z_OVERLAY
	_setup_confetti()
	_setup_stats_view()
	_setup_victory_breakdown()
	_setup_name_popup_chrome()
	_apply_theme()

func _exit_tree() -> void:
	if has_node("NamePopup"):
		UIStyle.set_modal_active($NamePopup, false)
	UIStyle.set_modal_active(self, false)

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if $NamePopup.visible and event.is_action_pressed("ui_cancel"):
		_on_skip_button_pressed()
		get_viewport().set_input_as_handled()
		return
	if _pinned_card != null and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var r: Rect2 = _pinned_card.get_global_rect()
		if not r.has_point(event.position):
			_hide_card_tooltip()

func _setup_confetti() -> void:
	var conf := ConfettiOverlay.new()
	add_child(conf)
	if has_node("CatsCard"):
		move_child(conf, $CatsCard.get_index())

func _setup_stats_view() -> void:
	_stats_view = RunStatsGraphScript.new()
	_stats_view.name = "StatsView"
	_stats_view.position = Vector2(36, 36)
	_stats_view.size = Vector2(1296, 840)
	_stats_view.purchases_max_height = 205.0
	_stats_view.visible = true
	if _stats_view.has_signal("tooltip_opened"):
		_stats_view.tooltip_opened.connect(_hide_card_tooltip)
	add_child(_stats_view)
	if has_node("CatsCard"):
		move_child(_stats_view, $CatsCard.get_index() + 1)

	# Winning Star Board Showcase reclaiming the bottom strip of CatsCard (clip_contents guards overflow)
	_winning_board_strip = PanelContainer.new()
	_winning_board_strip.name = "WinningBoardStrip"
	_winning_board_strip.position = Vector2(36, 888)
	_winning_board_strip.size = Vector2(1296, 154)
	_winning_board_strip.clip_contents = true
	_winning_board_strip.add_theme_stylebox_override("panel", UIStyle.make_well_style(16, 18, 12))
	add_child(_winning_board_strip)
	move_child(_winning_board_strip, _stats_view.get_index() + 1)

	var wb_hbox := HBoxContainer.new()
	wb_hbox.add_theme_constant_override("separation", 18)
	_winning_board_strip.add_child(wb_hbox)

	var wb_left := VBoxContainer.new()
	wb_left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wb_left.custom_minimum_size = Vector2(340, 0)
	wb_left.add_theme_constant_override("separation", 4)
	wb_hbox.add_child(wb_left)

	_winning_board_hdr = Label.new()
	_winning_board_hdr.text = "★ WINNING STAR BOARD"
	_winning_board_hdr.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
	_winning_board_hdr.add_theme_font_size_override("font_size", 19)
	wb_left.add_child(_winning_board_hdr)

	_winning_board_sub = Label.new()
	_winning_board_sub.text = "4 ★ Stars  ·  Deck Summary"
	_winning_board_sub.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_winning_board_sub.add_theme_font_size_override("font_size", 16)
	wb_left.add_child(_winning_board_sub)

	_winning_board_row = HBoxContainer.new()
	_winning_board_row.name = "WinningStarCatsRow"
	_winning_board_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_winning_board_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_winning_board_row.alignment = BoxContainer.ALIGNMENT_END
	_winning_board_row.add_theme_constant_override("separation", 10)
	wb_hbox.add_child(_winning_board_row)

func _setup_victory_breakdown() -> void:
	var font = UIStyle.get_font()

	# True MarginContainer > VBoxContainer inside StatsCard (ZERO hardcoded Y overlaps!)
	var margin := MarginContainer.new()
	margin.name = "RightMargin"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	$StatsCard.add_child(margin)

	_right_vbox = VBoxContainer.new()
	_right_vbox.name = "RightVBox"
	_right_vbox.add_theme_constant_override("separation", 8)
	margin.add_child(_right_vbox)

	# 1. Hero Victory Header + Hero Score Pill
	var hero_vbox := VBoxContainer.new()
	hero_vbox.name = "HeroHeader"
	hero_vbox.add_theme_constant_override("separation", 4)
	_right_vbox.add_child(hero_vbox)

	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 12)
	hero_vbox.add_child(title_row)

	var pc_left_holder := Control.new()
	pc_left_holder.custom_minimum_size = Vector2(44, 44)
	var pc_left := PartyCatScene.instantiate()
	pc_left.position = Vector2(22, 22)
	pc_left.scale = Vector2(0.36, 0.36)
	pc_left.play()
	pc_left_holder.add_child(pc_left)
	title_row.add_child(pc_left_holder)

	var hero_title := Label.new()
	hero_title.name = "HeroTitle"
	hero_title.text = "VICTORY!"
	hero_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UIStyle.style_pop_label(hero_title, 52, 7)
	title_row.add_child(hero_title)

	var pc_right_holder := Control.new()
	pc_right_holder.custom_minimum_size = Vector2(44, 44)
	var pc_right := PartyCatScene.instantiate()
	pc_right.position = Vector2(22, 22)
	pc_right.scale = Vector2(-0.36, 0.36)
	pc_right.play()
	pc_right_holder.add_child(pc_right)
	title_row.add_child(pc_right_holder)

	_hero_score_pill = PanelContainer.new()
	_hero_score_pill.name = "HeroScorePill"
	_hero_score_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_hero_score_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.SURFACE_COCOA, UIStyle.WOOD_BORDER, 18, 2, 0, 16, 5))
	_hero_score_rtl = RichTextLabel.new()
	_hero_score_rtl.bbcode_enabled = true
	_hero_score_rtl.fit_content = true
	_hero_score_rtl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hero_score_rtl.scroll_active = false
	_hero_score_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_score_rtl.add_theme_color_override("default_color", UIStyle.CREAM_BG)
	UIStyle.apply_rich_text_fonts(_hero_score_rtl, 17, 17)
	_hero_score_rtl.text = "[b][color=%s]9 Days Left[/color][/b]  ·  Day 16 / 25" % UIStyle.POP_HEX_BRIGHT
	_hero_score_pill.add_child(_hero_score_rtl)
	hero_vbox.add_child(_hero_score_pill)

	# 2. Celebratory Mastery / Gold Star Banner (flex child — zero overlap!)
	_mastery_banner = PanelContainer.new()
	_mastery_banner.name = "MasteryBanner"
	_mastery_banner.visible = false
	_mastery_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	_mastery_banner.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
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
	_right_vbox.add_child(_mastery_banner)

	# 3. Streamlined 2-column Summary Grid inside Well
	_summary_panel = PanelContainer.new()
	_summary_panel.name = "SummaryPanel"
	_summary_panel.add_theme_stylebox_override("panel", UIStyle.make_well_style(14, 14, 8))
	_right_vbox.add_child(_summary_panel)

	_summary_grid = GridContainer.new()
	_summary_grid.name = "SummaryGrid"
	_summary_grid.columns = 2
	_summary_grid.add_theme_constant_override("h_separation", 20)
	_summary_grid.add_theme_constant_override("v_separation", 5)
	_summary_panel.add_child(_summary_grid)

	# 4. MVPs Section
	_mvp_section_lbl = Label.new()
	_mvp_section_lbl.name = "MvpSectionLabel"
	_mvp_section_lbl.text = "RUN MVPS"
	_mvp_section_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_mvp_section_lbl.add_theme_font_size_override("font_size", 14)
	if font:
		_mvp_section_lbl.add_theme_font_override("font", font)
	_right_vbox.add_child(_mvp_section_lbl)

	_mvp_box = VBoxContainer.new()
	_mvp_box.name = "MvpBox"
	_mvp_box.add_theme_constant_override("separation", 7)
	_right_vbox.add_child(_mvp_box)

	# 5. Conditional Highlights Section (expands cleanly into remaining VBox height)
	_highlights_header_row = HBoxContainer.new()
	_highlights_header_row.name = "HighlightsHeaderRow"
	_right_vbox.add_child(_highlights_header_row)

	_highlights_section_lbl = Label.new()
	_highlights_section_lbl.name = "HighlightsSectionLabel"
	_highlights_section_lbl.text = "RUN HIGHLIGHTS"
	_highlights_section_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_highlights_section_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_highlights_section_lbl.add_theme_font_size_override("font_size", 14)
	if font:
		_highlights_section_lbl.add_theme_font_override("font", font)
	_highlights_header_row.add_child(_highlights_section_lbl)

	_highlights_fade_lbl = Label.new()
	_highlights_fade_lbl.name = "ScrollHintLabel"
	_highlights_fade_lbl.text = "Scroll for more"
	_highlights_fade_lbl.visible = false
	_highlights_fade_lbl.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
	_highlights_fade_lbl.add_theme_font_size_override("font_size", 13)
	_highlights_header_row.add_child(_highlights_fade_lbl)

	_highlights_scroll = ScrollContainer.new()
	_highlights_scroll.name = "HighlightsScroll"
	_highlights_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_highlights_scroll.custom_minimum_size = Vector2(0, 140)
	_highlights_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_highlights_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_highlights_scroll.follow_focus = false
	_style_highlights_scrollbar(_highlights_scroll.get_v_scroll_bar())
	_right_vbox.add_child(_highlights_scroll)

	_highlights_box = VBoxContainer.new()
	_highlights_box.name = "HighlightsBox"
	_highlights_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_highlights_box.mouse_filter = Control.MOUSE_FILTER_PASS
	_highlights_box.add_theme_constant_override("separation", 7)
	_highlights_scroll.add_child(_highlights_box)

	# 6. Unified Custom Level Code Bar inside RightVBox
	_code_bar_panel = PanelContainer.new()
	_code_bar_panel.name = "CustomCodeBar"
	_code_bar_panel.visible = false
	_code_bar_panel.add_theme_stylebox_override("panel", UIStyle.make_well_style(12, 12, 6))
	_right_vbox.add_child(_code_bar_panel)

	var code_hbox := HBoxContainer.new()
	code_hbox.add_theme_constant_override("separation", 8)
	_code_bar_panel.add_child(code_hbox)

	var code_k := Label.new()
	code_k.text = "Level Code:"
	code_k.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	code_k.add_theme_font_size_override("font_size", 17)
	code_hbox.add_child(code_k)

	_code_bar_val = Label.new()
	_code_bar_val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_code_bar_val.clip_text = true
	_code_bar_val.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_code_bar_val.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_code_bar_val.add_theme_font_size_override("font_size", 19)
	code_hbox.add_child(_code_bar_val)

	_code_bar_copy = Button.new()
	_code_bar_copy.text = "Copy"
	_code_bar_copy.custom_minimum_size = Vector2(118, UIStyle.mobile_scale(40.0, 54.0))
	_code_bar_copy.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_code_bar_copy.pressed.connect(_on_copy_button_pressed)
	code_hbox.add_child(_code_bar_copy)

	# Shared BadgeTooltip (always opens LEFT cleanly via show_tooltip_for_control!)
	_badge_tooltip = CatTooltipScene.instantiate()
	_badge_tooltip.name = "BadgeTooltip"
	_badge_tooltip.tooltip_delay = 0.0
	_badge_tooltip.custom_minimum_size = Vector2(320, 0)
	add_child(_badge_tooltip)

	# Unified 3-Button HBoxContainer Action Bar lifted clear of bottom-right VersionPill (y=944..1036)
	# Consistent Cream | Amber | Green order matching GameOver: [Share Run] [Scenarios] [Play Again]
	_footer_bar = HBoxContainer.new()
	_footer_bar.name = "FooterButtons"
	_footer_bar.position = Vector2(1364.0, 944.0)
	_footer_bar.size = Vector2(532.0, 92.0)
	_footer_bar.add_theme_constant_override("separation", 10)
	add_child(_footer_bar)

	_share_button = Button.new()
	_share_button.name = "ShareButton"
	_share_button.text = "Share Run"
	_share_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_share_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_share_button.size_flags_stretch_ratio = 0.96
	_share_button.clip_text = true
	_share_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_share_button.tooltip_text = "Generate and copy a shareable web summary link for this run"
	_share_button.pressed.connect(_on_share_button_pressed)
	_footer_bar.add_child(_share_button)

	if has_node("NewGameButton"):
		var ng_btn: Button = $NewGameButton
		remove_child(ng_btn)
		ng_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ng_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ng_btn.size_flags_stretch_ratio = 0.94
		ng_btn.clip_text = true
		ng_btn.text = "Scenarios"
		_footer_bar.add_child(ng_btn)

	_replay_button = Button.new()
	_replay_button.name = "ReplayButton"
	_replay_button.text = "Play Again"
	_replay_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_replay_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_replay_button.size_flags_stretch_ratio = 1.15
	_replay_button.clip_text = true
	_replay_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_replay_button.tooltip_text = "Replay this exact scenario immediately (great for Gold Star streaks!)"
	_replay_button.pressed.connect(_on_replay_button_pressed)
	_footer_bar.add_child(_replay_button)

	if has_node("NamePopup"):
		move_child($NamePopup, get_child_count() - 1)

func _setup_name_popup_chrome() -> void:
	# Full-screen scrim blocking background clicks & tooltip leaks behind NamePopup
	_name_popup_scrim = UIStyle.make_modal_scrim(Callable())
	_name_popup_scrim.name = "NamePopupScrim"
	_name_popup_scrim.z_index = UIStyle.Z_MODAL - 1
	_name_popup_scrim.visible = false
	add_child(_name_popup_scrim)
	if has_node("NamePopup"):
		UIStyle.raise_modal(self, $NamePopup, _name_popup_scrim)
		$NamePopup.z_index = UIStyle.Z_MODAL
		$NamePopup.clip_contents = true

		var close_sz: int = int(UIStyle.mobile_scale(38.0, 52.0))
		_name_close_btn = UIStyle.make_close_button(_on_skip_button_pressed, close_sz, "Skip (Esc)")
		_name_close_btn.name = "CloseNamePopupButton"
		_name_close_btn.position = Vector2(560.0 - float(close_sz) - 14.0, 14.0)
		$NamePopup.add_child(_name_close_btn)

		var cb: CheckBox = $NamePopup/CheckBox
		if cb:
			var empty_sb := StyleBoxEmpty.new()
			for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
				cb.add_theme_stylebox_override(st, empty_sb)
			cb.add_theme_constant_override("h_separation", 8)
			cb.add_theme_color_override("font_color", UIStyle.INK_MUTED)
			cb.add_theme_color_override("font_hover_color", UIStyle.INK_DARK)
			cb.add_theme_color_override("font_pressed_color", UIStyle.NOISE_COLOR)
			cb.add_theme_color_override("font_hover_pressed_color", UIStyle.NOISE_COLOR)
			cb.add_theme_font_size_override("font_size", 16)
			cb.text = "(Not recommended!)"

		_name_char_count_lbl = Label.new()
		_name_char_count_lbl.name = "CharCountLabel"
		_name_char_count_lbl.position = Vector2(230, 195)
		_name_char_count_lbl.size = Vector2(294, 18)
		_name_char_count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_name_char_count_lbl.text = "0 / 28"
		_name_char_count_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
		_name_char_count_lbl.add_theme_font_size_override("font_size", 13)
		$NamePopup.add_child(_name_char_count_lbl)

		_name_validation_lbl = Label.new()
		_name_validation_lbl.name = "ValidationLabel"
		_name_validation_lbl.visible = false
		_name_validation_lbl.position = Vector2(44, 348)
		_name_validation_lbl.size = Vector2(472, 42)
		_name_validation_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name_validation_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_name_validation_lbl.text = "Please enter a display name, or click Skip."
		_name_validation_lbl.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
		_name_validation_lbl.add_theme_font_size_override("font_size", 17)
		$NamePopup.add_child(_name_validation_lbl)

		# Contained overlay behind GlareCat placed at VERY TOP of NamePopup tree (blocks CloseNamePopupButton!)
		_name_glare_bg = PanelContainer.new()
		_name_glare_bg.name = "GlareOverlay"
		_name_glare_bg.visible = false
		_name_glare_bg.mouse_filter = Control.MOUSE_FILTER_STOP
		_name_glare_bg.z_index = 8
		_name_glare_bg.position = Vector2.ZERO
		_name_glare_bg.size = $NamePopup.size
		_name_glare_bg.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color(1.0, 0.973, 0.925, 0.97), UIStyle.WOOD_BORDER, 22, 4, 0, 16, 16))
		var g_lbl := Label.new()
		g_lbl.text = "Hey! Everybody likes cats here!"
		g_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		g_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		g_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		g_lbl.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
		g_lbl.add_theme_font_size_override("font_size", 24)
		_name_glare_bg.add_child(g_lbl)
		$NamePopup.add_child(_name_glare_bg)
		# Keep GlareOverlay + GlareCat strictly AFTER CloseNamePopupButton/ValidationLabel in reverse-tree order!
		$NamePopup.move_child(_name_glare_bg, $NamePopup.get_child_count() - 1)
		$NamePopup.move_child($NamePopup/GlareCat, $NamePopup.get_child_count() - 1)

		var h_edit: LineEdit = $NamePopup/HumanName/TextEdit
		var c_edit: LineEdit = $NamePopup/CatName/TextEdit
		if h_edit:
			h_edit.max_length = 28
			h_edit.text_submitted.connect(func(_t: String): _on_save_name_button_pressed())
			h_edit.text_changed.connect(func(t: String):
				if is_instance_valid(_name_validation_lbl):
					_name_validation_lbl.visible = false
				if is_instance_valid(_name_char_count_lbl):
					_name_char_count_lbl.text = "%d / 28" % t.length()
			)
		if c_edit:
			c_edit.max_length = 28
			c_edit.text_submitted.connect(func(_t: String): _on_save_name_button_pressed())

func _cancel_name_glare() -> void:
	_glare_seq += 1
	_glare_busy = false
	if is_instance_valid(_name_glare_bg):
		_name_glare_bg.visible = false
	if has_node("NamePopup/GlareCat"):
		$NamePopup/GlareCat.hide()
	if has_node("NamePopup/CheckBox"):
		$NamePopup/CheckBox.button_pressed = false

func _set_name_popup_visible(show_modal: bool) -> void:
	_cancel_name_glare()
	$NamePopup.visible = show_modal
	if is_instance_valid(_name_popup_scrim):
		_name_popup_scrim.visible = show_modal
	if show_modal:
		_hide_card_tooltip()
		if is_instance_valid(_stats_view):
			_stats_view.dismiss_tooltip()
		if is_instance_valid(_name_validation_lbl):
			_name_validation_lbl.visible = false
		var h_edit: LineEdit = $NamePopup/HumanName/TextEdit
		var c_edit: LineEdit = $NamePopup/CatName/TextEdit
		if h_edit:
			h_edit.text = ""
		if c_edit:
			c_edit.text = ""
		if is_instance_valid(_name_char_count_lbl):
			_name_char_count_lbl.text = "0 / 28"
		UIStyle.raise_modal(self, $NamePopup, _name_popup_scrim)
		$NamePopup/PartyCat.play()
		$NamePopup/PartyCat2.play()
		if is_inside_tree():
			call_deferred("_trap_name_popup_focus")
	else:
		UIStyle.set_modal_active($NamePopup, false)
		UIStyle.set_modal_active(self, false)

func _trap_name_popup_focus() -> void:
	if is_instance_valid(self) and has_node("NamePopup") and $NamePopup.visible:
		var h_edit: LineEdit = $NamePopup/HumanName/TextEdit
		UIStyle.trap_modal_focus($NamePopup, h_edit)

func _apply_theme() -> void:
	for card_name in ["CatsCard", "StatsCard"]:
		var card = get_node_or_null(card_name)
		if card is Panel:
			card.add_theme_stylebox_override("panel", UIStyle.make_card_style(20, 16, 12, 3))

	$RunStatsText.visible = false
	$Text.visible = false
	$CodeLabel.visible = false

	if is_instance_valid(_share_button):
		UIStyle.style_button(_share_button, "cream", 21, 16)
	var ng_btn: Button = _footer_bar.get_node_or_null("NewGameButton") if is_instance_valid(_footer_bar) else get_node_or_null("NewGameButton")
	if ng_btn != null:
		ng_btn.text = "Scenarios"
		UIStyle.style_button(ng_btn, "amber", 23, 16)
	if is_instance_valid(_replay_button):
		UIStyle.style_button(_replay_button, "green", 24, 16)

	if is_instance_valid(_code_bar_copy):
		UIStyle.style_button(_code_bar_copy, "cream", 18, 12)

	if $NamePopup is Panel:
		UIStyle.apply_modal_card_style($NamePopup, 22, 16, 16)
	UIStyle.style_pop_label($NamePopup/WinLabel, 56, 7)
	for lbl_path in ["NamePopup/WinLabel2", "NamePopup/Label2", "NamePopup/HumanName/Label", "NamePopup/CatName/Label"]:
		var lbl = get_node_or_null(lbl_path)
		if lbl is Label:
			lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
	for edit_path in ["NamePopup/HumanName/TextEdit", "NamePopup/CatName/TextEdit"]:
		var ed = get_node_or_null(edit_path)
		if ed is LineEdit:
			ed.add_theme_stylebox_override("normal", UIStyle.make_panel_style(Color.WHITE, UIStyle.WOOD_BORDER, 10, 2, 0, 10, 4))
			ed.add_theme_stylebox_override("focus", UIStyle.make_panel_style(Color.WHITE, UIStyle.FOCUS_RING_LIGHT, 10, 3, 0, 10, 4))
			ed.add_theme_color_override("font_color", UIStyle.INK_DARK)
			ed.add_theme_color_override("font_placeholder_color", UIStyle.INK_MUTED)
			ed.add_theme_color_override("caret_color", UIStyle.WOOD_DARK)
	$NamePopup/SaveNameButton.icon = null
	UIStyle.style_button($NamePopup/SaveNameButton, "green", 26, 16)
	UIStyle.style_button($NamePopup/SkipButton, "cream", 24, 16)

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
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	lbl.add_theme_font_size_override("font_size", 16 if compact else 17)
	row.add_child(lbl)

	var val = Label.new()
	val.name = "ValueLabel"
	val.text = value_text
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_color_override("font_color", val_color)
	val.add_theme_font_size_override("font_size", 18 if compact else 19)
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
		lbl.add_theme_font_size_override("font_size", 19 if tile_size <= 54.0 else 22)
		tile.add_child(lbl)
	return tile

func _show_card_tooltip(card: Control, tip_text: String) -> void:
	if $NamePopup.visible:
		return
	if not is_instance_valid(_badge_tooltip) or tip_text.is_empty():
		return
	if is_instance_valid(_stats_view):
		_stats_view.dismiss_tooltip()
	# Always open cleanly to the LEFT of StatsCard so tooltips NEVER cover hovered cards!
	_badge_tooltip.show_tooltip_for_control(tip_text, card, true, "left")

func _hide_card_tooltip() -> void:
	_pinned_card = null
	if is_instance_valid(_badge_tooltip):
		_badge_tooltip.hide_tooltip()

func _style_highlights_scrollbar(sb: VScrollBar) -> void:
	if sb == null:
		return
	sb.custom_minimum_size = Vector2(12, 0)
	sb.value_changed.connect(func(_v: float):
		_hide_card_tooltip()
		_update_highlights_scroll_hint()
	)

func _update_highlights_scroll_hint() -> void:
	if not is_instance_valid(_highlights_fade_lbl) or not is_instance_valid(_highlights_scroll):
		return
	var sb: VScrollBar = _highlights_scroll.get_v_scroll_bar()
	if sb == null:
		_highlights_fade_lbl.visible = false
		return
	var can_scroll_more: bool = sb.max_value > sb.page + 4.0 and (sb.value + sb.page < sb.max_value - 4.0)
	_highlights_fade_lbl.visible = can_scroll_more

func _attach_card_tooltip(card: Control, tip_text: String, pass_scroll: bool = false) -> void:
	if tip_text.is_empty():
		return
	card.mouse_filter = Control.MOUSE_FILTER_PASS if pass_scroll else Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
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
	card.custom_minimum_size = Vector2(0, 68 if compact else 74)
	card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(
		pal["bg"],
		pal["border"],
		14,
		2,
		2,
		10,
		5 if compact else 7
	))

	var hbox = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 10)
	card.add_child(hbox)

	hbox.add_child(_make_portrait_tile(cat, "P" if accent == "pop" else "$", 50.0 if compact else 56.0, pal))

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
	tag.add_theme_font_size_override("font_size", 12)
	mid.add_child(tag)

	var title = Label.new()
	title.name = "CatNameLabel"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.text = cat_name
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title.add_theme_font_size_override("font_size", 20)
	mid.add_child(title)

	if not sub_text.is_empty():
		var sub = Label.new()
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.text = sub_text
		sub.clip_text = true
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sub.add_theme_color_override("font_color", UIStyle.INK_MUTED)
		sub.add_theme_font_size_override("font_size", 13)
		mid.add_child(sub)

	var val = Label.new()
	val.name = "ValueLabel"
	val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	val.text = value_text
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	val.add_theme_color_override("font_color", pal["val"])
	val.add_theme_font_size_override("font_size", 22)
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
	var card_h: int = (64 if is_badge else 60) if compact else (70 if is_badge else 64)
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

	hbox.add_child(_make_portrait_tile(item.get("cat", null), str(item.get("badge_text", "★")), 44.0 if compact else 48.0, pal, item.get("icon_texture", null)))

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
	tag.add_theme_font_size_override("font_size", 11 if is_badge else 12)
	mid.add_child(tag)

	var main_str: String = str(item.get("name", ""))
	var main_lbl = Label.new()
	main_lbl.name = "MainLabel"
	main_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_lbl.text = main_str
	main_lbl.clip_text = true
	main_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	main_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	var name_size: int = 16 if main_str.length() >= 22 else (17 if is_badge else 18)
	main_lbl.add_theme_font_size_override("font_size", name_size)
	mid.add_child(main_lbl)

	var sub_str: String = str(item.get("subtitle", ""))
	if not sub_str.is_empty():
		var sub_lbl = Label.new()
		sub_lbl.name = "SubtitleLabel"
		sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_lbl.text = sub_str
		sub_lbl.clip_text = true
		sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
		val.add_theme_font_size_override("font_size", 15 if is_badge else 17)
		hbox.add_child(val)
	if is_challenge:
		card.add_child(UIStyle.create_challenge_sparkle_overlay())
	_attach_card_tooltip(card, str(item.get("tooltip", "")), true)
	return card

func _populate_winning_board_strip() -> void:
	if not is_instance_valid(_winning_board_row) or run_stats == null:
		return
	_clear_container(_winning_board_row)
	var stars_list: Array[Cat] = run_stats.get_winning_star_cats()
	var star_cnt: int = maxi(run_stats.winning_stars, stars_list.size())
	_winning_board_hdr.text = "★ WINNING STAR BOARD (DAY %d)" % run_stats.days
	_winning_board_sub.text = "%d Cats in Deck  ·  %d ★ Stars  ·  %d-Slot Tower" % [run_stats.cats.size(), star_cnt, run_stats.cat_tower_size]

	# Group duplicate Star Cats (e.g. "Princess Donut ×4") so 5-Star boards never overflow CatsCard
	var order: Array[String] = []
	var grouped: Dictionary = {}
	for c in stars_list:
		if c == null:
			continue
		var cname: String = RunStats.get_canonical_cat_name(c)
		if cname.is_empty():
			cname = c.name
		if not grouped.has(cname):
			order.append(cname)
			grouped[cname] = {"cat": c, "count": 1}
		else:
			grouped[cname]["count"] = int(grouped[cname]["count"]) + 1

	var shown_count: int = 0
	var max_unique: int = 4
	for cname in order:
		if shown_count >= max_unique:
			break
		var entry: Dictionary = grouped[cname]
		var c: Cat = entry["cat"]
		var qty: int = int(entry["count"])
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFF3C4"), Color("#C98200"), 12, 2, 2, 10, 6))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		chip.add_child(row)

		var tex: Texture2D = RunStatsGraphScript.get_cat_icon_texture(c)
		if tex != null:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.custom_minimum_size = Vector2(44, 44)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(tr)

		var lbl := Label.new()
		lbl.text = cname
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_color_override("font_color", UIStyle.POP_PILL_INK)
		lbl.add_theme_font_size_override("font_size", 16)
		row.add_child(lbl)

		if qty > 1:
			var qty_pill := PanelContainer.new()
			qty_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			qty_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.POP_TEXT_ON_CREAM, UIStyle.POP_TEXT_ON_CREAM, 10, 0, 0, 7, 2))
			var qty_lbl := Label.new()
			qty_lbl.text = "×%d" % qty
			qty_lbl.add_theme_color_override("font_color", UIStyle.CREAM_BG)
			qty_lbl.add_theme_font_size_override("font_size", 14)
			qty_pill.add_child(qty_lbl)
			row.add_child(qty_pill)

		_winning_board_row.add_child(chip)
		shown_count += 1

	if order.size() > max_unique:
		var extra_n: int = order.size() - max_unique
		var more_chip := PanelContainer.new()
		more_chip.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, UIStyle.WOOD_BORDER, 12, 2, 0, 10, 6))
		var more_lbl := Label.new()
		more_lbl.text = "+%d more" % extra_n
		more_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		more_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		more_lbl.add_theme_font_size_override("font_size", 15)
		more_chip.add_child(more_lbl)
		_winning_board_row.add_child(more_chip)

	if shown_count == 0:
		var fallback := Label.new()
		fallback.text = "★ ★ ★ ★  4 Star Cats Hosted!"
		fallback.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
		fallback.add_theme_font_size_override("font_size", 19)
		_winning_board_row.add_child(fallback)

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
	hbox.add_theme_constant_override("separation", 10)
	_mastery_banner.add_child(hbox)

	var tile = PanelContainer.new()
	tile.name = "StarTile"
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.custom_minimum_size = Vector2(42, 42)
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
		star_lbl.add_theme_font_size_override("font_size", 24)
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
	title.add_theme_font_size_override("font_size", 17)
	mid.add_child(title)

	var sub = Label.new()
	sub.name = "BannerSubtitle"
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub.text = ("2 back-to-back clears in %dd or fewer!" % max_d) if is_gold else ("First %d-day clear · Play Again for Gold ★!" % max_d)
	sub.add_theme_color_override("font_color", Color("#7A4A00") if is_gold else UIStyle.INK_MUTED)
	sub.add_theme_font_size_override("font_size", 13)
	mid.add_child(sub)

	var pill = Label.new()
	pill.name = "BannerPill"
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.text = "2× ★" if is_gold else "NEW ★"
	pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pill.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.add_theme_color_override("font_color", Color("#7A4A00") if is_gold else UIStyle.WOOD_DARK)
	pill.add_theme_font_size_override("font_size", 15)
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

	var days_left: int = GameConstants.MAX_DAYS - run_stats.days
	var day_word: String = "Day" if days_left == 1 else "Days"
	var sc_short: String = "Random Seed" if run_stats.is_random_scenario else GameConstants.SCENARIO_NAMES.get(run_stats.scenario, "Cat House")
	if is_instance_valid(_hero_score_rtl):
		_hero_score_rtl.text = "[b][color=%s]%d %s Left[/color][/b]  ·  Day %d / %d  ·  %s" % [
			UIStyle.POP_HEX_BRIGHT,
			days_left,
			day_word,
			run_stats.days,
			GameConstants.MAX_DAYS,
			sc_short,
		]
	if is_instance_valid(_replay_button):
		if run_stats.is_random_scenario:
			_replay_button.text = "Replay Seed"
			_replay_button.tooltip_text = "Replay this exact rolled seed (start a fresh Random run from Scenarios to extend Random Streak)"
		else:
			_replay_button.text = "Play Again"
			_replay_button.tooltip_text = "Replay this exact scenario immediately (great for Gold Star streaks!)"

	var has_banner: bool = _populate_mastery_banner()
	_mastery_banner.visible = has_banner
	if is_instance_valid(_mastery_banner_tween):
		_mastery_banner_tween.kill()
		_mastery_banner_tween = null
	if has_banner:
		_mastery_banner.scale = Vector2(0.92, 0.92)
		_mastery_banner_tween = create_tween()
		_mastery_banner_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_mastery_banner_tween.tween_property(_mastery_banner, "scale", Vector2.ONE, 0.30)
	else:
		_mastery_banner.scale = Vector2.ONE

	var bought_total: int = run_stats.get_total_cats_bought()
	var failed_color: Color = UIStyle.NOISE_COLOR if run_stats.days_failed > 0 else UIStyle.CASH_TEXT_ON_CREAM
	var streak_info: Dictionary = _resolve_victory_streak_info()

	# Clean, non-overflowing 2-column summary grid (zero collision inside flex VBox!)
	_summary_grid.add_child(_make_summary_cell("Time:", format_duration(run_stats.time_seconds), UIStyle.WOOD_DARK, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Busts:", str(run_stats.days_failed), failed_color, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Tower / Deck:", "%d / %d" % [run_stats.cat_tower_size, run_stats.cats.size()], UIStyle.WOOD_DARK, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Cats Bought:", str(bought_total), UIStyle.WOOD_DARK, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Total Pop:", "%d P" % run_stats.total_popularity, UIStyle.POP_TEXT_ON_CREAM, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Best Pop:", "%d P" % run_stats.best_pop_day, UIStyle.POP_TEXT_ON_CREAM, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Total Cash:", "$%d" % run_stats.total_cash, UIStyle.CASH_TEXT_ON_CREAM, "", has_banner))
	_summary_grid.add_child(_make_summary_cell("Best Cash:", "$%d" % run_stats.best_cash_day, UIStyle.CASH_TEXT_ON_CREAM, "", has_banner))
	_summary_grid.add_child(_make_summary_cell(str(streak_info["label"]), str(int(streak_info["current"])), UIStyle.POP_TEXT_ON_CREAM, "WinStreakCell", has_banner))
	_summary_grid.add_child(_make_summary_cell("Best Streak:", str(int(streak_info["best"])), UIStyle.POP_TEXT_ON_CREAM, "BestStreakCell", has_banner))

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
			"+%d P" % int(pop_mvp["value"]),
			pop_mvp.get("cat", null),
			"pop",
			pop_tip,
			has_banner
		))
	else:
		_mvp_box.add_child(_make_mvp_card("PopMvpCard", "POPULARITY MVP", "No Popularity scored", "", "-", null, "pop", "", has_banner))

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
		_mvp_box.add_child(_make_mvp_card("CashMvpCard", "CASH MVP", "No Cash scored", "", "-", null, "cash", "", has_banner))

	var highlights: Array[Dictionary] = run_stats.get_victory_highlights(0)
	var has_highlights: bool = not highlights.is_empty()
	if is_instance_valid(_highlights_header_row):
		_highlights_header_row.visible = has_highlights
	_highlights_section_lbl.visible = has_highlights
	_highlights_section_lbl.text = ("RUN HIGHLIGHTS (%d)" % highlights.size()) if highlights.size() > 3 else "RUN HIGHLIGHTS"
	_highlights_scroll.visible = has_highlights
	_highlights_scroll.scroll_vertical = 0
	for item in highlights:
		_highlights_box.add_child(_make_highlight_card(item, has_banner))
	call_deferred("_update_highlights_scroll_hint")

	var show_code: bool = run_stats.scenario == GameConstants.CUSTOM_SCENARIO_ID and not run_stats.scenario_code.is_empty()
	_code_bar_panel.visible = show_code
	if show_code:
		_code_bar_val.text = run_stats.scenario_code
		_code_bar_copy.text = "Copy"
	$CodeLabel.visible = false
	$CodeLabel/Label.text = run_stats.scenario_code

	_populate_winning_board_strip()

func set_stats(stats: RunStats):
	$WinGameMeow.play()
	run_stats = stats
	visible = true
	var days_left: int = GameConstants.MAX_DAYS - run_stats.days
	var summary_txt = "Days Left: %d\n" % days_left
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

	_sharing_in_progress = false
	_share_feedback_seq += 1
	if is_instance_valid(_share_button):
		_share_button.disabled = false
		_share_button.text = "Share Run"
		_share_button.tooltip_text = "Generate and copy a shareable web summary link for this run"

	var day_word: String = "Day" if days_left == 1 else "Days"
	$NamePopup/WinLabel2.text = "%d %s Left · Save your name for leaderboards" % [days_left, day_word]
	var username = SaveManager.get_username().strip_edges()
	if not username.is_empty():
		_set_name_popup_visible(false)
		var bc = get_node_or_null("/root/BackendClient")
		if bc != null and bc.has_method("sync_profile"):
			bc.sync_profile(username, SaveManager.get_catname())
	else:
		_set_name_popup_visible(true)

	if is_instance_valid(_stats_view):
		_stats_view.set_run_stats(run_stats)
		_stats_view.visible = true

func _on_replay_button_pressed() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_hide_card_tooltip()
	_set_name_popup_visible(false)
	if is_instance_valid(_stats_view):
		_stats_view.dismiss_tooltip()
	visible = false
	emit_signal("retry_scenario")

func _on_new_game_button_pressed() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_hide_card_tooltip()
	_set_name_popup_visible(false)
	if is_instance_valid(_stats_view):
		_stats_view.dismiss_tooltip()
	emit_signal("new_game")

func _on_check_box_pressed() -> void:
	if _glare_busy:
		return
	_glare_busy = true
	_glare_seq += 1
	var my_seq := _glare_seq
	if is_instance_valid(_name_glare_bg):
		_name_glare_bg.visible = true
	$NamePopup/GlareCat.show()
	$NamePopup/GlareCat.play()
	await get_tree().create_timer(3.2).timeout
	if not is_inside_tree() or _glare_seq != my_seq:
		return
	_glare_busy = false
	$NamePopup/CheckBox.button_pressed = false
	$NamePopup/GlareCat.hide()
	if is_instance_valid(_name_glare_bg):
		_name_glare_bg.visible = false

func _on_save_name_button_pressed() -> void:
	var username = $NamePopup/HumanName/TextEdit.text.strip_edges()
	var catname = $NamePopup/CatName/TextEdit.text.strip_edges()
	if username.is_empty():
		if is_instance_valid(_name_validation_lbl):
			_name_validation_lbl.visible = true
		$NamePopup/HumanName/TextEdit.grab_focus()
		return
	if is_instance_valid(_name_validation_lbl):
		_name_validation_lbl.visible = false
	SaveManager.save_username(username)
	if not catname.is_empty():
		SaveManager.save_catname(catname)
	_set_name_popup_visible(false)
	var bc = get_node_or_null("/root/BackendClient")
	if bc != null and bc.has_method("sync_profile"):
		bc.sync_profile(username, catname if not catname.is_empty() else SaveManager.get_catname())

func _on_skip_button_pressed() -> void:
	_set_name_popup_visible(false)

func _dispatch_share_url(bc: Node, url: String) -> void:
	var sc_name: String = GameConstants.SCENARIO_NAMES.get(run_stats.scenario, "CatGame")
	if run_stats.scenario == GameConstants.CUSTOM_SCENARIO_ID and not run_stats.scenario_code.is_empty():
		sc_name = "Custom Scenario (%s)" % run_stats.scenario_code
	var title: String = "Beat %s in %d days! · CatGame" % [sc_name, run_stats.days]
	var share_text: String = "Check out my CatGame victory on %s (%d days, %d P, $%d Cash)!" % [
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
	var label: String = "Shared!" if mode == "shared" else "Copied!"
	_show_share_feedback(label, "Share link copied: " + url)

func _on_share_button_pressed() -> void:
	if _sharing_in_progress or run_stats == null or not is_instance_valid(_share_button):
		return
	var bc = get_node_or_null("/root/BackendClient")
	if bc == null or not bc.has_method("ensure_run_share_url"):
		_show_share_feedback("Offline", "Sharing is unavailable offline.")
		return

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
		_show_share_feedback("Failed", str(res.get("error", "Could not generate share link.")))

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
	if run_stats == null or run_stats.scenario_code.is_empty():
		return
	DisplayServer.clipboard_set(run_stats.scenario_code)
	if is_instance_valid(_code_bar_copy):
		_code_bar_copy.text = "Copied!"
		get_tree().create_timer(1.2).timeout.connect(func():
			if is_instance_valid(self) and is_instance_valid(_code_bar_copy):
				_code_bar_copy.text = "Copy"
		)
