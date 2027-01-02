extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const CustomScenarioPicker = preload("res://custom_scenario_picker.gd")
const ProfileModal = preload("res://profile_modal.gd")
const CatInHouseScript = preload("res://cat_in_house.gd")

const MAX_VISIBLE_PREVIEW_CATS: int = 14
const SHORT_MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const QUICK_WALL_SWATCH_INDICES: Array[int] = [0, 1, 3, 6, 8, 10, 13, 15, 17, 19]

var CATS_DIRECTORY = "res://cats/"
@export var cats_out: Array[Cat]
@export var cat_in_house: PackedScene
@export var selected_scenario: int
@export var selected_scenario_code: String
var selected_is_random: bool = false
var _syncing_code_text: bool = false
var custom_cat_keys: Array[String] = []
var custom_picker: Control = null
var _custom_empty_prompt: Control = null
var _level_code_card: Panel = null
var _cat_code_lbl: Label = null
var _cat_code_edit: LineEdit = null
var _paste_code_btn: Button = null
var _copy_code_btn: Button = null
var _code_feedback_lbl: Label = null
var _code_has_error: bool = false
var _custom_setup_panel: Control = null
var _setup_normal_pill: Panel = null
var _setup_normal_lbl: Label = null
var _setup_star_pill: Panel = null
var _setup_star_lbl: Label = null
var _custom_finish_btn: Button = null
var _setup_random_btn: Button = null
var _setup_clear_btn: Button = null
var _pool_title_lbl: Label = null
var _pool_diff_pill: PanelContainer = null
var _pool_diff_lbl: Label = null
var _pool_count_lbl: Label = null
var _pool_hint_lbl: Label = null
var _pool_custom_bar: HBoxContainer = null
var _pool_edit_btn: Button = null
var _pool_random_btn: Button = null
var _pool_clear_btn: Button = null

enum LeaderboardTab { FASTEST = 0, STREAKS = 1 }

var _leaderboard_tab: int = LeaderboardTab.FASTEST
var _lb_tabs_container: Control = null
var _lb_fastest_tab_btn: Button = null
var _lb_streaks_tab_btn: Button = null
var _lb_empty_overlay: Label = null
var _lb_divider: ColorRect = null

var _mute_btn: Button = null
var _settings_btn: Button = null
var _settings_popover: Control = null
var _settings_vol_slider: HSlider = null
var _settings_vol_val: Label = null
var _settings_meow_slider: HSlider = null
var _settings_meow_val: Label = null
var _settings_wall_name_lbl: Label = null
var _settings_swatch_buttons: Dictionary = {}
var _syncing_settings_ui: bool = false

var _how_to_play_btn: Button = null
var _how_to_play_modal: Control = null
var _htp_tab_idx: int = 0
var _htp_rules_tab_btn: Button = null
var _htp_icons_tab_btn: Button = null
var _htp_rules_pane: ScrollContainer = null
var _htp_icons_pane: Control = null

var _profile_btn: Button = null
var profile_modal: Control = null

var _cleared_badge_btn: Button = null
var _mastered_badge_btn: Button = null
var _gold_mastered_badge_btn: Button = null
var _gold_mastered_badge_rtl: RichTextLabel = null
var _gold_star_icon: ImageTexture = null
var _scenario_badge_tooltip: RichTextLabel = null
var _badge_tooltip_key: String = ""
var _muted_star_tooltip_idx: int = -1
var _scenario_rows_container: Control = null
var _scenario_row_widgets: Array[Dictionary] = []

# YourStats redesigned KPI & Mastery Progress nodes
var _stats_mastery_pill: PanelContainer = null
var _stats_mastery_pill_lbl: Label = null
var _stats_progress_card: Panel = null
var _stats_progress_title: Label = null
var _stats_progress_right: Label = null
var _stats_preset_steps: HBoxContainer = null
var _stats_step_cleared: Panel = null
var _stats_step_cleared_lbl: Label = null
var _stats_step_mastered: Panel = null
var _stats_step_mastered_lbl: Label = null
var _stats_step_gold: Panel = null
var _stats_step_gold_lbl: Label = null
var _stats_random_steps: HBoxContainer = null
var _stats_rand_cur_lbl: Label = null
var _stats_rand_best_lbl: Label = null
var _stats_kpi_winrate_val: Label = null
var _stats_kpi_winrate_sub: Label = null
var _stats_kpi_fastest_val: Label = null
var _stats_kpi_fastest_sub: Label = null
var _stats_kpi_cur_streak_val: Label = null
var _stats_kpi_best_streak_val: Label = null
var _stats_footer_hint_lbl: Label = null

var meowable = true
var _user_interacted = false

signal start_game(cats)

var scenario_map = {
	# Act I: Increasing Cat Complexity (1 -> 5)
	0: ["chef_cat", "fortune_cat", "thief_cat", "clown_cat", "cookie_cat", "quiet_cat", "police_cat", "amogus_cat", "fisher_cat", "catjam", "popcorn_cat", "love_cat", "party_cat"],
	3: ["pirate_cat", "princess_donut", "thief_cat", "stonk_cat", "chef_cat", "spy_cat", "police_cat", "laser_pointer_cat", "headphone_cat", "stretch_cat", "bug_catcher", "party_cat", "ghostbuster_cat"],
	1: ["spy_cat", "maracas_cat", "rave_cat", "dj_cat", "super_saiyan_cat", "bug_catcher", "knife_cat", "spock_cat", "bamboozle_cat", "stretch_cat", "headphone_cat", "alien_cat", "cat_al_gaib"],
	2: ["shrodinger_cat", "quiet_cat", "photographer_cat", "coffee_cat", "cookie_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat", "dj_cat", "maracas_cat", "vampire_cat", "nyan_cat", "hero_cat"],
	7: ["copy_cat", "fisher_cat", "police_cat", "therapist_cat", "coffee_cat", "photographer_cat", "shrodinger_cat", "trampoline_cat", "dj_cat", "witch_cat", "pokemaster_cat", "kirby_cat", "cowboy_cat"],
	# Act II: Increasing Combo-Assembly Difficulty (6 -> 10)
	4: ["copy_cat", "tnr_cat", "pokemaster_cat", "trampoline_cat", "bongo_cat", "catjam", "super_saiyan_cat", "knife_cat", "amogus_cat", "fortune_cat", "king_cat", "astronaut_cat", "kirby_cat"],
	9: ["tnr_cat", "trampoline_cat", "popcorn_cat", "stretch_cat", "clown_cat", "love_cat", "king_cat", "spock_cat", "pirate_cat", "quiet_cat", "pokemaster_cat", "hangry_cat", "alien_cat", "box_cat"],
	10: ["pirate_cat", "princess_donut", "coder_cat", "thief_cat", "chef_cat", "clown_cat", "catjam", "tnr_cat", "copy_cat", "laser_pointer_cat", "headphone_cat", "meowth", "ghostbuster_cat"],
	8: ["amogus_cat", "cookie_cat", "super_saiyan_cat", "bamboozle_cat", "bug_catcher", "rave_cat", "fisher_cat", "stretch_cat", "gambler_cat", "gambler_2d6_cat", "spock_cat", "king_cat", "cat_al_gaib", "kirby_cat"],
	11: ["tnr_cat", "copy_cat", "princess_donut", "pirate_cat", "coffee_cat", "photographer_cat", "witch_cat", "maracas_cat", "super_saiyan_cat", "bug_catcher", "fisher_cat", "stretch_cat", "cowboy_cat", "meowth"],
}
var _legacy_star_cats: Array[String] = ["cowboy_cat", "box_cat", "meowth", "ghostbuster_cat", "astronaut_cat", "nyan_cat", "hero_cat", "alien_cat", "party_cat"]
var star_cats: Array[String] = ["cowboy_cat", "box_cat", "meowth", "ghostbuster_cat", "astronaut_cat", "nyan_cat", "hero_cat", "alien_cat", "party_cat", "kirby_cat", "cat_al_gaib"]

var _legacy_basic_cats: Array[String] = ["chef_cat", "fortune_cat", "thief_cat", "clown_cat", "bongo_cat", "cookie_cat", "quiet_cat", "police_cat",
	"amogus_cat", "fisher_cat", "catjam", "love_cat", "laser_pointer_cat", "stretch_cat", "spock_cat", "popcorn_cat",
	"maracas_cat", "headphone_cat", "coder_cat", "spy_cat", "rave_cat", "knife_cat", "super_saiyan_cat", "photographer_cat",
	"coffee_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat", "dj_cat",
	"trampoline_cat", "bug_catcher", "shrodinger_cat"]

var basic_cats: Array[String] = ["chef_cat", "fortune_cat", "thief_cat", "clown_cat", "bongo_cat", "cookie_cat", "quiet_cat", "police_cat",
	"amogus_cat", "fisher_cat", "catjam", "love_cat", "laser_pointer_cat", "stretch_cat", "spock_cat", "popcorn_cat",
	"maracas_cat", "headphone_cat", "coder_cat", "spy_cat", "rave_cat", "knife_cat", "super_saiyan_cat", "photographer_cat",
	"coffee_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat", "dj_cat",
	"trampoline_cat", "bug_catcher", "shrodinger_cat", "stonk_cat", "pokemaster_cat", "copy_cat", "tnr_cat", "pirate_cat", "princess_donut", "bamboozle_cat", "hangry_cat", "gambler_cat", "vampire_cat", "gambler_2d6_cat"]

# Append newly enabled cats at the end so existing share-code bitmasks remain backwards-compatible.
var all_cats = _legacy_basic_cats + _legacy_star_cats + ["kirby_cat", "stonk_cat", "pokemaster_cat", "copy_cat", "tnr_cat", "pirate_cat", "princess_donut", "bamboozle_cat", "cat_al_gaib", "hangry_cat", "gambler_cat", "vampire_cat", "gambler_2d6_cat"]

var cat_resources = {}

var scores = {}
var streak_scores = {}
var _scores_loading: Dictionary = {}
var custom_scores: Dictionary = {}
var custom_streak_scores: Dictionary = {}
var _custom_scores_loading: Dictionary = {}


func _get_filepath(filename):
	return CATS_DIRECTORY.path_join(filename + ".tres")


func _exit_tree() -> void:
	if is_instance_valid(_scenario_badge_tooltip):
		UIStyle.set_tooltip_rect(_scenario_badge_tooltip, Rect2())
	if is_instance_valid(_how_to_play_modal):
		UIStyle.set_modal_active(_how_to_play_modal, false)
	if is_instance_valid(_settings_popover):
		UIStyle.set_modal_active(_settings_popover, false)


func _input(event: InputEvent) -> void:
	if not _user_interacted and (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey):
		if event.is_pressed():
			_user_interacted = true


func _unhandled_input(event: InputEvent) -> void:
	# Escape ONLY (never right-click!) so LineEdit context menus work cleanly in modals
	if event.is_action_pressed("ui_cancel"):
		if is_instance_valid(_settings_popover) and _settings_popover.visible:
			close_settings()
			get_viewport().set_input_as_handled()
		elif is_instance_valid(_how_to_play_modal) and _how_to_play_modal.visible:
			close_how_to_play()
			get_viewport().set_input_as_handled()
		elif is_instance_valid(profile_modal) and profile_modal.visible:
			profile_modal.close_profile()
			get_viewport().set_input_as_handled()
		elif is_instance_valid(custom_picker) and custom_picker.visible:
			custom_picker.close_picker()
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if _user_interacted and meowable and SaveManager.get_meow_freq() > 0.0:
		meowable = false
		$MeowPlayer.play_random_meow()
		var delay = maxf(1.2, SaveManager.get_meow_delay())
		var tempTimer = get_tree().create_timer(delay)
		tempTimer.timeout.connect(func():
			meowable = true
		)


static func _difficulty_palette(diff: String) -> Dictionary:
	match diff:
		"Easy":
			return {"bg": Color("#D4F3DF"), "ink": Color("#0E4F28"), "border": Color("#1D7340")}
		"Normal":
			return {"bg": Color("#FDE8AE"), "ink": Color("#5E3A00"), "border": Color("#A86F14")}
		"Hard":
			return {"bg": Color("#FCD9B8"), "ink": Color("#7A3400"), "border": Color("#C25A12")}
		"Expert":
			return {"bg": Color("#FAD2D2"), "ink": Color("#7A1A1A"), "border": Color("#B82929")}
		"Custom":
			return {"bg": Color("#E8DDF7"), "ink": Color("#4E1D99"), "border": Color("#7C4DC9")}
		_:
			return {"bg": UIStyle.CREAM_BG_ALT, "ink": UIStyle.WOOD_DARK, "border": UIStyle.WOOD_BORDER}


func _style_diff_pill(pill: PanelContainer, lbl: Label, diff: String) -> void:
	var pal := _difficulty_palette(diff)
	pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(pal["bg"], pal["border"], 10, 2, 0, 10, 2))
	lbl.text = diff
	lbl.add_theme_color_override("font_color", pal["ink"])


func _apply_theme() -> void:
	var font = UIStyle.get_font()

	# Top header (clean non-overlapping bounds)
	if has_node("HeaderTitle"):
		$HeaderTitle.offset_left = 32.0
		$HeaderTitle.offset_top = 12.0
		$HeaderTitle.offset_right = 286.0
		$HeaderTitle.offset_bottom = 74.0
		$HeaderTitle.add_theme_font_size_override("font_size", 46)
		$HeaderTitle.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		$HeaderTitle.add_theme_color_override("font_outline_color", Color(1, 0.97, 0.90, 0.85))
		$HeaderTitle.add_theme_constant_override("outline_size", 4)
		if font:
			$HeaderTitle.add_theme_font_override("font", font)

	if has_node("HeaderSubtitle"):
		$HeaderSubtitle.offset_left = 294.0
		$HeaderSubtitle.offset_top = 24.0
		$HeaderSubtitle.offset_right = 1244.0
		$HeaderSubtitle.offset_bottom = 66.0
		$HeaderSubtitle.clip_text = true
		$HeaderSubtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		$HeaderSubtitle.add_theme_font_size_override("font_size", 20)
		$HeaderSubtitle.add_theme_color_override("font_color", UIStyle.INK_MUTED)
		if font:
			$HeaderSubtitle.add_theme_font_override("font", font)

	# Cozy cream wooden-framed cards
	for card_name in ["CatsCard", "ScenarioCard", "YourStats", "Leaderboard"]:
		var card = get_node_or_null(card_name)
		if card is Panel:
			card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 20, 4, 8, 16, 12))

	# Keep hidden ScenarioList themed cleanly for any automated callers
	var sl: ItemList = $ScenarioList
	sl.visible = false
	sl.size.y = 368.0
	sl.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	sl.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var selected_sb := StyleBoxFlat.new()
	selected_sb.bg_color = UIStyle.POP_COLOR
	selected_sb.border_color = UIStyle.WOOD_BORDER
	selected_sb.set_border_width_all(2)
	selected_sb.set_corner_radius_all(12)
	sl.add_theme_stylebox_override("selected", selected_sb)
	sl.add_theme_stylebox_override("selected_focus", selected_sb)
	sl.add_theme_stylebox_override("hovered_selected", selected_sb)
	sl.add_theme_stylebox_override("hovered_selected_focus", selected_sb)
	sl.add_theme_color_override("font_selected_color", UIStyle.WOOD_DARK)
	sl.add_theme_color_override("font_hovered_selected_color", UIStyle.WOOD_DARK)
	sl.add_theme_font_size_override("font_size", 23)
	if font:
		sl.add_theme_font_override("font", font)

	# Single-line LineEdit share code box styling
	var code_edit: LineEdit = $ScenarioCard/CatCode
	_style_code_edit(code_edit, false)

	# Primary Start Scenario button (permanently anchored at bottom-left, aligned with y=1036 baseline clear of bottom-right VersionOverlay)
	$Button.position = Vector2(28, 964)
	$Button.size = Vector2(688, 72)
	UIStyle.style_button($Button, "green", 34, 20)

	# CatsAvailable grid spacing (180x166 cells + 72px h_sep = exact 252px column stride)
	if has_node("CatsAvailable"):
		$CatsAvailable.position = Vector2(108, 138)
		$CatsAvailable.size = Vector2(1736, 344)
		$CatsAvailable.add_theme_constant_override("h_separation", 72)
		$CatsAvailable.add_theme_constant_override("v_separation", 10)

	# Top-right utility toolbar (aligned to x=1892, widened ProfileButton w/ ellipsis so real names never chop mid-word)
	var icon_sz: float = UIStyle.mobile_scale(52.0, 56.0)
	var icon_y: float = 18.0 - (icon_sz - 52.0) * 0.5
	var mute_x: float = 1892.0 - icon_sz
	var settings_x: float = mute_x - 10.0 - icon_sz
	var profile_w: float = 288.0
	var profile_x: float = settings_x - 12.0 - profile_w
	var htp_w: float = 204.0
	var htp_x: float = profile_x - 12.0 - htp_w

	_how_to_play_btn = Button.new()
	_how_to_play_btn.name = "HowToPlayButton"
	_how_to_play_btn.text = "? How to Play"
	_how_to_play_btn.position = Vector2(htp_x, 18)
	_how_to_play_btn.size = Vector2(htp_w, 52)
	_how_to_play_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_how_to_play_btn, "cream", 20, 16)
	_how_to_play_btn.pressed.connect(open_how_to_play)
	add_child(_how_to_play_btn)

	_profile_btn = Button.new()
	_profile_btn.name = "ProfileButton"
	_profile_btn.text = "★ Profile"
	_profile_btn.clip_text = true
	_profile_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_profile_btn.position = Vector2(profile_x, 18)
	_profile_btn.size = Vector2(profile_w, 52)
	_profile_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_profile_btn, "cream", 20, 16)
	_profile_btn.pressed.connect(open_profile)
	add_child(_profile_btn)
	_update_profile_button_label()

	_settings_btn = Button.new()
	_settings_btn.name = "SettingsButton"
	_settings_btn.expand_icon = true
	_settings_btn.tooltip_text = "Audio & House Settings"
	_settings_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_settings_btn.icon = load("res://sprites/icons/cog.png")
	UIStyle.style_button(_settings_btn, "icon_cream", 0, int(icon_sz * 0.5))
	_settings_btn.add_theme_color_override("icon_normal_color", UIStyle.WOOD_DARK)
	_settings_btn.add_theme_color_override("icon_hover_color", UIStyle.WOOD_BORDER)
	_settings_btn.add_theme_color_override("icon_pressed_color", UIStyle.WOOD_DARK)
	_settings_btn.position = Vector2(settings_x, icon_y)
	_settings_btn.size = Vector2(icon_sz, icon_sz)
	_settings_btn.pressed.connect(toggle_settings)
	add_child(_settings_btn)

	_mute_btn = Button.new()
	_mute_btn.name = "MuteButton"
	_mute_btn.toggle_mode = true
	_mute_btn.button_pressed = SaveManager.is_audio_muted()
	_mute_btn.expand_icon = true
	_mute_btn.tooltip_text = "Mute / Unmute Audio"
	_mute_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var tex_on = load("res://sprites/icons/speaker.png")
	var tex_off = load("res://sprites/icons/speaker-off.png")
	_mute_btn.icon = tex_off if _mute_btn.button_pressed else tex_on
	UIStyle.style_button(_mute_btn, "icon_cream", 0, int(icon_sz * 0.5))
	_mute_btn.add_theme_color_override("icon_normal_color", UIStyle.WOOD_DARK)
	_mute_btn.add_theme_color_override("icon_hover_color", UIStyle.WOOD_BORDER)
	_mute_btn.add_theme_color_override("icon_pressed_color", UIStyle.NOISE_COLOR)
	_mute_btn.position = Vector2(mute_x, icon_y)
	_mute_btn.size = Vector2(icon_sz, icon_sz)
	_mute_btn.toggled.connect(func(pressed: bool):
		SaveManager.set_audio_muted(pressed)
		_mute_btn.icon = tex_off if pressed else tex_on
		_sync_settings_ui_from_save()
	)
	add_child(_mute_btn)

	# Leaderboard Tree styling (4 columns, clean non-interactive headers)
	var lb: Tree = $Leaderboard/Tree
	lb.columns = 4
	lb.add_theme_stylebox_override("panel", UIStyle.make_well_style(12, 6, 6))
	lb.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var title_sb = StyleBoxFlat.new()
	title_sb.bg_color = UIStyle.WOOD_BORDER
	title_sb.set_corner_radius_all(8)
	title_sb.content_margin_left = 8
	title_sb.content_margin_right = 8
	title_sb.content_margin_top = 5
	title_sb.content_margin_bottom = 5
	lb.add_theme_stylebox_override("title_button_normal", title_sb)
	lb.add_theme_stylebox_override("title_button_hover", title_sb)
	lb.add_theme_stylebox_override("title_button_pressed", title_sb)
	var row_hover = StyleBoxFlat.new()
	row_hover.bg_color = Color(0.96, 0.77, 0.26, 0.14)
	row_hover.set_corner_radius_all(6)
	lb.add_theme_stylebox_override("selected", StyleBoxEmpty.new())
	lb.add_theme_stylebox_override("selected_focus", StyleBoxEmpty.new())
	lb.add_theme_stylebox_override("hovered", row_hover)
	lb.add_theme_stylebox_override("hovered_dimmed", row_hover)
	lb.add_theme_stylebox_override("cursor", StyleBoxEmpty.new())
	lb.add_theme_stylebox_override("cursor_unfocused", StyleBoxEmpty.new())
	lb.add_theme_color_override("title_button_color", UIStyle.CREAM_BG)
	lb.add_theme_color_override("font_color", UIStyle.INK_DARK)
	lb.add_theme_color_override("font_hovered_color", UIStyle.WOOD_DARK)
	lb.add_theme_color_override("font_hovered_dimmed_color", UIStyle.WOOD_DARK)
	lb.add_theme_color_override("font_selected_color", UIStyle.WOOD_DARK)
	lb.add_theme_color_override("guide_color", Color(0.48, 0.29, 0.16, 0.12))
	lb.add_theme_constant_override("h_separation", 8)
	lb.add_theme_constant_override("inner_item_margin_left", 6)
	lb.add_theme_constant_override("inner_item_margin_right", 10)
	lb.add_theme_font_size_override("font_size", 20)
	lb.add_theme_font_size_override("title_button_font_size", 19)
	if font:
		lb.add_theme_font_override("font", font)
		lb.add_theme_font_override("title_button_font", font)

	# Unified bottom card header typography
	if has_node("YourStats/StatsLabel"):
		$YourStats/StatsLabel.scroll_active = false
		$YourStats/StatsLabel.position = Vector2(20, 10)
		$YourStats/StatsLabel.size = Vector2(290, 38)
		$YourStats/StatsLabel.add_theme_color_override("default_color", UIStyle.WOOD_DARK)
		UIStyle.apply_rich_text_fonts($YourStats/StatsLabel, 28, 28)
		$YourStats/StatsLabel.text = "Your Stats"
	if has_node("Leaderboard/StatsLabel"):
		$Leaderboard/StatsLabel.scroll_active = false
		$Leaderboard/StatsLabel.position = Vector2(20, 10)
		$Leaderboard/StatsLabel.size = Vector2(330, 38)
		$Leaderboard/StatsLabel.add_theme_color_override("default_color", UIStyle.WOOD_DARK)
		UIStyle.apply_rich_text_fonts($Leaderboard/StatsLabel, 28, 28)
		$Leaderboard/StatsLabel.text = "Leaderboard"

	_setup_cats_card_header()
	_setup_scenario_header_badges()
	_setup_scenario_rows_rail()
	_setup_your_stats_ui()
	_setup_leaderboard_tabs()


func _style_code_edit(edit: LineEdit, is_error: bool) -> void:
	if not is_instance_valid(edit):
		return
	var border_col = UIStyle.NOISE_COLOR if is_error else UIStyle.WOOD_BORDER
	var focus_col = UIStyle.NOISE_COLOR if is_error else UIStyle.FOCUS_RING_LIGHT
	var bg_col = Color("#FFF4F4") if is_error else Color.WHITE
	edit.add_theme_stylebox_override("normal", UIStyle.make_panel_style(bg_col, border_col, 10, 2, 0, 10, 6))
	edit.add_theme_stylebox_override("focus", UIStyle.make_panel_style(bg_col, focus_col, 10, 3, 0, 10, 6))
	edit.add_theme_color_override("font_color", UIStyle.INK_DARK)
	edit.add_theme_color_override("font_placeholder_color", UIStyle.INK_MUTED)
	edit.add_theme_color_override("caret_color", UIStyle.WOOD_DARK)
	var font = UIStyle.get_font()
	if font:
		edit.add_theme_font_override("font", font)


func _update_profile_button_label() -> void:
	if not is_instance_valid(_profile_btn):
		return
	var uname := str(SaveManager.get_username()).strip_edges()
	var cname := str(SaveManager.get_catname()).strip_edges()
	if not uname.is_empty() and not cname.is_empty():
		_profile_btn.text = "★ %s & %s" % [uname, cname]
		_profile_btn.tooltip_text = "Open Profile & Cat-alogue (%s & %s)" % [uname, cname]
	elif not uname.is_empty():
		_profile_btn.text = "★ %s" % uname
		_profile_btn.tooltip_text = "Open Profile & Cat-alogue (%s)" % uname
	else:
		_profile_btn.text = "★ Profile"
		_profile_btn.tooltip_text = "Set your name, browse Cat-alogue & Badges, or sync devices"


func _setup_cats_card_header() -> void:
	if is_instance_valid(_pool_title_lbl):
		return
	var font = UIStyle.get_font()

	var left_row := HBoxContainer.new()
	left_row.name = "PoolHeaderLeft"
	left_row.position = Vector2(20, 8)
	left_row.size = Vector2(1240, 36)
	left_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_row.add_theme_constant_override("separation", 12)
	$CatsCard.add_child(left_row)

	_pool_title_lbl = Label.new()
	_pool_title_lbl.name = "PoolTitleLabel"
	_pool_title_lbl.text = "Cat Pool · 1. Classic Cat House"
	_pool_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pool_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pool_title_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_pool_title_lbl.add_theme_font_size_override("font_size", 24)
	if font:
		_pool_title_lbl.add_theme_font_override("font", font)
	left_row.add_child(_pool_title_lbl)

	_pool_diff_pill = PanelContainer.new()
	_pool_diff_pill.name = "PoolDiffPill"
	_pool_diff_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pool_diff_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pool_diff_lbl = Label.new()
	_pool_diff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pool_diff_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pool_diff_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pool_diff_lbl.add_theme_font_size_override("font_size", 15)
	if font:
		_pool_diff_lbl.add_theme_font_override("font", font)
	_pool_diff_pill.add_child(_pool_diff_lbl)
	left_row.add_child(_pool_diff_pill)

	_pool_count_lbl = Label.new()
	_pool_count_lbl.name = "PoolCountLabel"
	_pool_count_lbl.text = "13 Cats · 12 Normal · 1 ★ Star"
	_pool_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pool_count_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pool_count_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_pool_count_lbl.add_theme_font_size_override("font_size", 18)
	if font:
		_pool_count_lbl.add_theme_font_override("font", font)
	left_row.add_child(_pool_count_lbl)

	_pool_hint_lbl = Label.new()
	_pool_hint_lbl.name = "PoolHintLabel"
	_pool_hint_lbl.text = "Tap any cat to inspect abilities & shop cost" if UIStyle.is_mobile_web() else "Hover or click any cat to inspect abilities & shop cost"
	_pool_hint_lbl.position = Vector2(1244, 10)
	_pool_hint_lbl.size = Vector2(600, 32)
	_pool_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pool_hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pool_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pool_hint_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_pool_hint_lbl.add_theme_font_size_override("font_size", 17)
	if font:
		_pool_hint_lbl.add_theme_font_override("font", font)
	$CatsCard.add_child(_pool_hint_lbl)

	# Inline custom action bar inside CatsCard header (replaces old YourStats/CustomActionsBar overlap!)
	_pool_custom_bar = HBoxContainer.new()
	_pool_custom_bar.name = "PoolCustomActionsBar"
	_pool_custom_bar.visible = false
	_pool_custom_bar.position = Vector2(1324, 6)
	_pool_custom_bar.size = Vector2(520, 38)
	_pool_custom_bar.alignment = BoxContainer.ALIGNMENT_END
	_pool_custom_bar.add_theme_constant_override("separation", 10)
	$CatsCard.add_child(_pool_custom_bar)

	_pool_edit_btn = Button.new()
	_pool_edit_btn.name = "EditCustomCatsButton"
	_pool_edit_btn.text = "Edit Cats"
	_pool_edit_btn.custom_minimum_size = Vector2(140, 36)
	_pool_edit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_pool_edit_btn, "amber", 17, 12)
	_pool_edit_btn.pressed.connect(open_custom_picker)
	_pool_custom_bar.add_child(_pool_edit_btn)

	_pool_random_btn = Button.new()
	_pool_random_btn.name = "CustomPlayRandomButton"
	_pool_random_btn.text = "Blind Random"
	_pool_random_btn.tooltip_text = "Instant start with random 12 Normal + 2 ★ Star cats (tracks Random Win Streak)"
	_pool_random_btn.custom_minimum_size = Vector2(168, 36)
	_pool_random_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_pool_random_btn, "cream", 17, 12)
	_pool_random_btn.pressed.connect(_on_play_random_pressed)
	_pool_custom_bar.add_child(_pool_random_btn)

	_pool_clear_btn = Button.new()
	_pool_clear_btn.name = "CustomClearButton"
	_pool_clear_btn.text = "Clear"
	_pool_clear_btn.custom_minimum_size = Vector2(92, 36)
	_pool_clear_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_pool_clear_btn, "coral", 17, 12)
	_pool_clear_btn.pressed.connect(func():
		if is_instance_valid(custom_picker):
			custom_picker.clear_selection()
	)
	_pool_custom_bar.add_child(_pool_clear_btn)

	var div := UIStyle.make_divider(1824.0, 2.0)
	div.position = Vector2(20, 49)
	$CatsCard.add_child(div)


func _update_cats_card_header() -> void:
	if not is_instance_valid(_pool_title_lbl):
		return
	var is_custom := selected_scenario == GameConstants.CUSTOM_SCENARIO_ID
	var s_name: String = GameConstants.SCENARIO_NAMES.get(selected_scenario, "Scenario")
	var diff: String = GameConstants.SCENARIO_DIFFICULTY.get(selected_scenario, "Custom" if is_custom else "")

	var norm_c := 0
	var star_c := 0
	for c in cats_out:
		if c != null:
			if c.star:
				star_c += 1
			else:
				norm_c += 1

	if is_custom:
		_pool_title_lbl.text = "Custom Cat Pool"
		_style_diff_pill(_pool_diff_pill, _pool_diff_lbl, "Custom")
		if cats_out.is_empty():
			_pool_count_lbl.text = "Pick 12 Normal + 1–2 ★ Star Cats"
		else:
			_pool_count_lbl.text = "%d Normal / 12 · %d ★ Star / 1–2" % [norm_c, star_c]
		var has_cats := not custom_cat_keys.is_empty()
		_pool_custom_bar.visible = has_cats
		_pool_hint_lbl.visible = not has_cats
		if has_node("HeaderSubtitle"):
			$HeaderSubtitle.text = "Build a custom 12 Normal + 1–2 ★ pool, paste a code, or try Blind Random"
	else:
		_pool_title_lbl.text = "Cat Pool · %s" % s_name
		_style_diff_pill(_pool_diff_pill, _pool_diff_lbl, diff)
		_pool_count_lbl.text = "%d Cats · %d Normal · %d ★ Star" % [cats_out.size(), norm_c, star_c]
		_pool_custom_bar.visible = false
		_pool_hint_lbl.visible = true
		if has_node("HeaderSubtitle"):
			$HeaderSubtitle.text = "Choose a scenario to preview its cat pool, stats, and leaderboard"


func _style_header_badge_button(btn: Button, text_color: Color, border_color: Color, bg_color: Color = UIStyle.CREAM_BG_ALT, hover_bg: Color = Color("#FFF0CC")) -> void:
	# Override ALL 6 button states with compact 3px vertical margin so ui_theme.tres NEVER inflates badges to 44px!
	var normal_sb = UIStyle.make_panel_style(bg_color, border_color, 12, 2, 0, 8, 3)
	var hover_sb = UIStyle.make_panel_style(hover_bg, border_color, 12, 2, 2, 8, 3)
	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", hover_sb)
	btn.add_theme_stylebox_override("hover_pressed", hover_sb)
	btn.add_theme_stylebox_override("disabled", normal_sb)
	btn.add_theme_stylebox_override("focus", UIStyle.make_focus_ring_style(12, false))
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", text_color)
	btn.add_theme_color_override("font_pressed_color", text_color)
	btn.add_theme_color_override("font_hover_pressed_color", text_color)
	btn.add_theme_color_override("font_focus_color", text_color)
	btn.add_theme_color_override("font_disabled_color", text_color)
	btn.add_theme_font_size_override("font_size", 18)
	var font = UIStyle.get_font()
	if font:
		btn.add_theme_font_override("font", font)


static func _create_gold_star_icon(sz: int = 24) -> ImageTexture:
	return UIStyle.create_gold_star_icon(sz)


func _setup_scenario_header_badges() -> void:
	if is_instance_valid(_cleared_badge_btn):
		return
	if _gold_star_icon == null:
		_gold_star_icon = _create_gold_star_icon(24)

	if has_node("ScenarioCard/ScenarioHeader"):
		$ScenarioCard/ScenarioHeader.text = "Scenarios"
		$ScenarioCard/ScenarioHeader.position = Vector2(20, 10)
		$ScenarioCard/ScenarioHeader.size = Vector2(180, 38)
		$ScenarioCard/ScenarioHeader.add_theme_font_size_override("font_size", 28)
		$ScenarioCard/ScenarioHeader.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		var f = UIStyle.get_font()
		if f:
			$ScenarioCard/ScenarioHeader.add_theme_font_override("font", f)

	var header_div := UIStyle.make_divider(648.0, 2.0)
	header_div.position = Vector2(20, 54)
	$ScenarioCard.add_child(header_div)

	var cleared_tip = "[b][color=%s]✓ Cleared:[/color][/b] Win a scenario within %d days." % [UIStyle.CASH_HEX_ON_CREAM, GameConstants.MAX_DAYS]
	var mastered_tip = "[b][color=#432616]★ Mastered:[/color][/b] Cleared in %d days or fewer (%d+ days left)." % [
		GameConstants.STAR_MASTERY_MAX_DAYS,
		GameConstants.MAX_DAYS - GameConstants.STAR_MASTERY_MAX_DAYS,
	]
	var gold_tip = "[b][color=%s]★★ Gold Star:[/color][/b] Beat a scenario twice in a row in %d days or fewer." % [
		UIStyle.POP_HEX_ON_CREAM,
		GameConstants.STAR_MASTERY_MAX_DAYS,
	]

	_cleared_badge_btn = Button.new()
	_cleared_badge_btn.name = "ClearedBadge"
	_cleared_badge_btn.text = "✓ 0/%d" % GameConstants.PRESET_SCENARIO_IDS.size()
	_cleared_badge_btn.focus_mode = Control.FOCUS_ALL
	_cleared_badge_btn.mouse_default_cursor_shape = Control.CURSOR_HELP
	_cleared_badge_btn.position = Vector2(246, 12)
	_cleared_badge_btn.custom_minimum_size = Vector2(132, 34)
	_style_header_badge_button(_cleared_badge_btn, UIStyle.CASH_TEXT_ON_CREAM, Color(0.18, 0.52, 0.30, 0.55), Color("#EAF8EF"), Color("#D4F3DF"))
	_cleared_badge_btn.mouse_entered.connect(func(): _show_scenario_badge_tooltip("cleared_header", cleared_tip, _cleared_badge_btn.global_position))
	_cleared_badge_btn.mouse_exited.connect(func(): _hide_scenario_badge_tooltip("cleared_header"))
	_cleared_badge_btn.pressed.connect(func():
		if _badge_tooltip_key == "cleared_header" and is_instance_valid(_scenario_badge_tooltip) and _scenario_badge_tooltip.visible:
			_hide_scenario_badge_tooltip("cleared_header")
		else:
			_show_scenario_badge_tooltip("cleared_header", cleared_tip, _cleared_badge_btn.global_position)
	)
	$ScenarioCard.add_child(_cleared_badge_btn)
	_cleared_badge_btn.size = Vector2(132, 34)

	_mastered_badge_btn = Button.new()
	_mastered_badge_btn.name = "MasteredBadge"
	_mastered_badge_btn.text = "★ 0/%d" % GameConstants.PRESET_SCENARIO_IDS.size()
	_mastered_badge_btn.focus_mode = Control.FOCUS_ALL
	_mastered_badge_btn.mouse_default_cursor_shape = Control.CURSOR_HELP
	_mastered_badge_btn.position = Vector2(388, 12)
	_mastered_badge_btn.custom_minimum_size = Vector2(132, 34)
	_style_header_badge_button(_mastered_badge_btn, UIStyle.WOOD_DARK, Color(0.48, 0.29, 0.16, 0.55))
	_mastered_badge_btn.mouse_entered.connect(func(): _show_scenario_badge_tooltip("mastered_header", mastered_tip, _mastered_badge_btn.global_position))
	_mastered_badge_btn.mouse_exited.connect(func(): _hide_scenario_badge_tooltip("mastered_header"))
	_mastered_badge_btn.pressed.connect(func():
		if _badge_tooltip_key == "mastered_header" and is_instance_valid(_scenario_badge_tooltip) and _scenario_badge_tooltip.visible:
			_hide_scenario_badge_tooltip("mastered_header")
		else:
			_show_scenario_badge_tooltip("mastered_header", mastered_tip, _mastered_badge_btn.global_position)
	)
	$ScenarioCard.add_child(_mastered_badge_btn)
	_mastered_badge_btn.size = Vector2(132, 34)

	_gold_mastered_badge_btn = Button.new()
	_gold_mastered_badge_btn.name = "GoldMasteredBadge"
	_gold_mastered_badge_btn.text = ""
	_gold_mastered_badge_btn.focus_mode = Control.FOCUS_ALL
	_gold_mastered_badge_btn.mouse_default_cursor_shape = Control.CURSOR_HELP
	_gold_mastered_badge_btn.position = Vector2(530, 12)
	_gold_mastered_badge_btn.custom_minimum_size = Vector2(138, 34)
	_style_header_badge_button(_gold_mastered_badge_btn, UIStyle.POP_TEXT_ON_CREAM, Color("#C88A00"), Color("#FFF3C4"), Color("#FFE899"))
	_gold_mastered_badge_btn.mouse_entered.connect(func(): _show_scenario_badge_tooltip("gold_header", gold_tip, _gold_mastered_badge_btn.global_position))
	_gold_mastered_badge_btn.mouse_exited.connect(func(): _hide_scenario_badge_tooltip("gold_header"))
	_gold_mastered_badge_btn.pressed.connect(func():
		if _badge_tooltip_key == "gold_header" and is_instance_valid(_scenario_badge_tooltip) and _scenario_badge_tooltip.visible:
			_hide_scenario_badge_tooltip("gold_header")
		else:
			_show_scenario_badge_tooltip("gold_header", gold_tip, _gold_mastered_badge_btn.global_position)
	)
	$ScenarioCard.add_child(_gold_mastered_badge_btn)
	_gold_mastered_badge_btn.size = Vector2(138, 34)

	_gold_mastered_badge_rtl = RichTextLabel.new()
	_gold_mastered_badge_rtl.name = "GoldBadgeLabel"
	_gold_mastered_badge_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gold_mastered_badge_rtl.bbcode_enabled = true
	_gold_mastered_badge_rtl.scroll_active = false
	_gold_mastered_badge_rtl.position = Vector2(0, 4)
	_gold_mastered_badge_rtl.size = Vector2(138, 28)
	_gold_mastered_badge_rtl.add_theme_font_size_override("normal_font_size", 18)
	var badge_font = UIStyle.get_font()
	if badge_font:
		_gold_mastered_badge_rtl.add_theme_font_override("normal_font", badge_font)
	_gold_mastered_badge_btn.add_child(_gold_mastered_badge_rtl)

	_scenario_badge_tooltip = RichTextLabel.new()
	_scenario_badge_tooltip.name = "ScenarioBadgeTooltip"
	_scenario_badge_tooltip.visible = false
	_scenario_badge_tooltip.top_level = true
	_scenario_badge_tooltip.z_index = UIStyle.Z_TOOLTIP
	_scenario_badge_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scenario_badge_tooltip.bbcode_enabled = true
	_scenario_badge_tooltip.scroll_active = false
	_scenario_badge_tooltip.fit_content = true
	_scenario_badge_tooltip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scenario_badge_tooltip.size = Vector2(400, 0)
	_scenario_badge_tooltip.add_theme_stylebox_override("normal", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 14, 3, 8, 14, 10))
	_scenario_badge_tooltip.add_theme_color_override("default_color", UIStyle.INK_DARK)
	UIStyle.apply_rich_text_fonts(_scenario_badge_tooltip, UIStyle.TEXT_MD, UIStyle.TEXT_MD)
	add_child(_scenario_badge_tooltip)

	# Keep legacy ItemList signals wired for compatibility if driven programmatically
	var sl: ItemList = $ScenarioList
	sl.icon_scale = 1.0
	sl.add_theme_constant_override("h_separation", 6)
	if not sl.gui_input.is_connected(_on_scenario_list_gui_input):
		sl.gui_input.connect(_on_scenario_list_gui_input)
	if not sl.mouse_exited.is_connected(_on_scenario_list_mouse_exited):
		sl.mouse_exited.connect(_on_scenario_list_mouse_exited)


func _setup_scenario_rows_rail() -> void:
	if is_instance_valid(_scenario_rows_container):
		return
	var font = UIStyle.get_font()
	_scenario_rows_container = Control.new()
	_scenario_rows_container.name = "ScenarioRowsContainer"
	_scenario_rows_container.position = Vector2(16, 60)
	_scenario_rows_container.size = Vector2(656, 388)
	$ScenarioCard.add_child(_scenario_rows_container)

	_scenario_row_widgets.clear()
	var total_rows := GameConstants.SCENARIO_LIST_IDS.size()
	for i in range(total_rows):
		var sid: int = GameConstants.SCENARIO_LIST_IDS[i]
		var is_custom_row: bool = (sid == GameConstants.CUSTOM_SCENARIO_ID)
		var row_y: float = float(i) * 34.0 if not is_custom_row else 348.0
		var row_h: float = 36.0 if is_custom_row else 32.0

		if is_custom_row:
			var sep := UIStyle.make_divider(648.0, 2.0)
			sep.position = Vector2(4, 342)
			_scenario_rows_container.add_child(sep)

		var row_btn := Button.new()
		row_btn.name = "ScenarioRow_%d" % i
		row_btn.position = Vector2(0, row_y)
		row_btn.size = Vector2(656, row_h)
		row_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row_btn.pressed.connect(func():
			$ScenarioList.select(i)
			_on_scenario_list_item_selected(i)
		)
		row_btn.mouse_entered.connect(func(): _on_scenario_row_hovered(i, row_btn))
		row_btn.mouse_exited.connect(func(): _hide_scenario_badge_tooltip("scenario_row_%d" % i))
		_scenario_rows_container.add_child(row_btn)

		var badge_lbl := Label.new()
		badge_lbl.name = "BadgeLabel"
		badge_lbl.position = Vector2(10, 0)
		badge_lbl.size = Vector2(30, row_h)
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_lbl.add_theme_font_size_override("font_size", 18)
		if font:
			badge_lbl.add_theme_font_override("font", font)
		row_btn.add_child(badge_lbl)

		var badge_icon := TextureRect.new()
		badge_icon.name = "GoldStarIcon"
		badge_icon.visible = false
		badge_icon.texture = _gold_star_icon
		badge_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge_icon.position = Vector2(15, (row_h - 20.0) * 0.5)
		badge_icon.size = Vector2(20, 20)
		badge_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_btn.add_child(badge_icon)

		var name_lbl := Label.new()
		name_lbl.name = "TitleLabel"
		name_lbl.position = Vector2(46, 0)
		name_lbl.size = Vector2(496, row_h)
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.clip_text = true
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
		name_lbl.add_theme_font_size_override("font_size", 19 if is_custom_row else 18)
		if font:
			name_lbl.add_theme_font_override("font", font)
		row_btn.add_child(name_lbl)

		var diff_pill := PanelContainer.new()
		diff_pill.name = "DiffPill"
		diff_pill.position = Vector2(550, (row_h - 24.0) * 0.5)
		diff_pill.size = Vector2(96, 24)
		diff_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var diff_lbl := Label.new()
		diff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		diff_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		diff_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		diff_lbl.add_theme_font_size_override("font_size", 13)
		if font:
			diff_lbl.add_theme_font_override("font", font)
		diff_pill.add_child(diff_lbl)
		row_btn.add_child(diff_pill)

		_scenario_row_widgets.append({
			"idx": i,
			"sid": sid,
			"is_custom": is_custom_row,
			"button": row_btn,
			"badge_lbl": badge_lbl,
			"badge_icon": badge_icon,
			"name_lbl": name_lbl,
			"diff_pill": diff_pill,
			"diff_lbl": diff_lbl,
			"tooltip_bbcode": "",
		})


func _on_scenario_row_hovered(idx: int, row_btn: Button) -> void:
	if idx < 0 or idx >= _scenario_row_widgets.size():
		return
	var tip: String = str(_scenario_row_widgets[idx].get("tooltip_bbcode", ""))
	if tip.is_empty():
		return
	var anchor := row_btn.global_position + Vector2(20.0, 0.0)
	_show_scenario_badge_tooltip("scenario_row_%d" % idx, tip, anchor)


func _refresh_scenario_row_selection_styles() -> void:
	for w in _scenario_row_widgets:
		var btn: Button = w["button"]
		var is_sel: bool = int(w["sid"]) == selected_scenario
		var is_custom: bool = bool(w["is_custom"])
		var name_lbl: Label = w["name_lbl"]

		if is_sel:
			var sel_sb := UIStyle.make_panel_style(UIStyle.POP_COLOR, UIStyle.WOOD_BORDER, 10, 2, 2, 0, 0)
			for st in ["normal", "hover", "pressed"]:
				btn.add_theme_stylebox_override(st, sel_sb)
			btn.add_theme_stylebox_override("focus", UIStyle.make_focus_ring_style(10, false))
			name_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		else:
			var normal_bg := Color("#F3ECF9") if is_custom else Color(1, 1, 1, 0.0)
			var normal_border := Color(0.45, 0.25, 0.65, 0.30) if is_custom else Color(0, 0, 0, 0)
			var normal_sb := UIStyle.make_panel_style(normal_bg, normal_border, 10, 2 if is_custom else 0, 0, 0, 0)
			var hover_bg := Color("#EADDF7") if is_custom else UIStyle.CREAM_BG_ALT
			var hover_sb := UIStyle.make_panel_style(hover_bg, normal_border, 10, 2 if is_custom else 0, 0, 0, 0)
			btn.add_theme_stylebox_override("normal", normal_sb)
			btn.add_theme_stylebox_override("hover", hover_sb)
			btn.add_theme_stylebox_override("pressed", hover_sb)
			btn.add_theme_stylebox_override("focus", UIStyle.make_focus_ring_style(10, false))
			name_lbl.add_theme_color_override("font_color", UIStyle.ABILITY_COLOR_ON_CREAM if is_custom else UIStyle.INK_DARK)


func _show_scenario_badge_tooltip(key: String, bbcode_text: String, anchor_global: Vector2) -> void:
	if not is_instance_valid(_scenario_badge_tooltip):
		return
	_badge_tooltip_key = key
	var tip_w: float = 410.0 if key.begins_with("scenario_row_") else (390.0 if key.begins_with("gold_row_") else (340.0 if key.begins_with("star_row_") else 420.0))
	_scenario_badge_tooltip.size = Vector2(tip_w, 0.0)
	_scenario_badge_tooltip.text = bbcode_text
	var tip_h: float = maxf(46.0, _scenario_badge_tooltip.get_content_height() + 22.0)
	var vp_w: float = get_viewport_rect().size.x if get_viewport() != null else 1920.0
	var x: float = clampf(anchor_global.x, 12.0, maxf(12.0, vp_w - tip_w - 12.0))
	var y: float = maxf(12.0, anchor_global.y - tip_h - 8.0)
	_scenario_badge_tooltip.global_position = Vector2(x, y)
	_scenario_badge_tooltip.visible = true
	UIStyle.set_tooltip_rect(_scenario_badge_tooltip, Rect2(Vector2(x, y), Vector2(tip_w, tip_h)))


func _hide_scenario_badge_tooltip(key: String = "") -> void:
	if not is_instance_valid(_scenario_badge_tooltip):
		return
	if not key.is_empty() and _badge_tooltip_key != key:
		return
	_badge_tooltip_key = ""
	_scenario_badge_tooltip.visible = false
	UIStyle.set_tooltip_rect(_scenario_badge_tooltip, Rect2())


func _restore_muted_star_row_tooltip() -> void:
	if _muted_star_tooltip_idx >= 0 and has_node("ScenarioList"):
		var sl: ItemList = $ScenarioList
		if _muted_star_tooltip_idx < sl.item_count:
			sl.set_item_tooltip_enabled(_muted_star_tooltip_idx, true)
	_muted_star_tooltip_idx = -1


func _on_scenario_list_gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion):
		return
	var sl: ItemList = $ScenarioList
	var idx: int = sl.get_item_at_position(event.position, true)
	if idx >= 0 and event.position.x <= 50.0:
		var sid = get_scenario_id_for_list_index(idx)
		var st = SaveManager.get_stats_for_scenario(sid)
		if is_scenario_gold_mastered(st):
			if _muted_star_tooltip_idx != idx:
				_restore_muted_star_row_tooltip()
				sl.set_item_tooltip_enabled(idx, false)
				_muted_star_tooltip_idx = idx
			var item_rect: Rect2 = sl.get_item_rect(idx, true)
			var scroll_y: float = sl.get_v_scroll_bar().value if sl.get_v_scroll_bar() != null and sl.get_v_scroll_bar().visible else 0.0
			var anchor: Vector2 = sl.global_position + Vector2(8.0, item_rect.position.y - scroll_y)
			var gold_row_tip = "[outline_size=3][outline_color=#5C3200][color=#FFE047]★[/color][/outline_color][/outline_size] Gold Star: Cleared twice in a row in %d days" % GameConstants.STAR_MASTERY_MAX_DAYS
			_show_scenario_badge_tooltip("gold_row_%d" % idx, gold_row_tip, anchor)
			return
		elif is_scenario_mastered(st):
			if _muted_star_tooltip_idx != idx:
				_restore_muted_star_row_tooltip()
				sl.set_item_tooltip_enabled(idx, false)
				_muted_star_tooltip_idx = idx
			var item_rect: Rect2 = sl.get_item_rect(idx, true)
			var scroll_y: float = sl.get_v_scroll_bar().value if sl.get_v_scroll_bar() != null and sl.get_v_scroll_bar().visible else 0.0
			var anchor: Vector2 = sl.global_position + Vector2(8.0, item_rect.position.y - scroll_y)
			var star_tip = "[b][color=#432616]★[/color][/b] Mastered: Cleared in %d days" % GameConstants.STAR_MASTERY_MAX_DAYS
			_show_scenario_badge_tooltip("star_row_%d" % idx, star_tip, anchor)
			return
	_restore_muted_star_row_tooltip()
	if _badge_tooltip_key.begins_with("star_row_") or _badge_tooltip_key.begins_with("gold_row_"):
		_hide_scenario_badge_tooltip()


func _on_scenario_list_mouse_exited() -> void:
	_restore_muted_star_row_tooltip()
	if _badge_tooltip_key.begins_with("star_row_") or _badge_tooltip_key.begins_with("gold_row_"):
		_hide_scenario_badge_tooltip()


func _make_kpi_tile(parent: Node, title_text: String, sub_text: String) -> Dictionary:
	var font = UIStyle.get_font()
	var tile := Panel.new()
	tile.custom_minimum_size = Vector2(236, 122)
	tile.add_theme_stylebox_override("panel", UIStyle.make_well_style(14, 0, 0))
	parent.add_child(tile)

	var title := Label.new()
	title.text = title_text
	title.position = Vector2(12, 10)
	title.size = Vector2(212, 24)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	title.add_theme_font_size_override("font_size", 16)
	if font:
		title.add_theme_font_override("font", font)
	tile.add_child(title)

	var val := Label.new()
	val.text = "-"
	val.position = Vector2(10, 38)
	val.size = Vector2(216, 46)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	val.add_theme_font_size_override("font_size", 34)
	if font:
		val.add_theme_font_override("font", font)
	tile.add_child(val)

	var sub := Label.new()
	sub.text = sub_text
	sub.position = Vector2(10, 88)
	sub.size = Vector2(216, 24)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	sub.add_theme_font_size_override("font_size", 15)
	if font:
		sub.add_theme_font_override("font", font)
	tile.add_child(sub)

	return {"panel": tile, "val": val, "sub": sub}


func _setup_your_stats_ui() -> void:
	if is_instance_valid(_stats_progress_card):
		return
	var font = UIStyle.get_font()

	# Header mastery pill aligned right in YourStats header
	_stats_mastery_pill = PanelContainer.new()
	_stats_mastery_pill.name = "MasteryTierPill"
	_stats_mastery_pill.position = Vector2(332, 12)
	_stats_mastery_pill.size = Vector2(172, 32)
	_stats_mastery_pill_lbl = Label.new()
	_stats_mastery_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_mastery_pill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stats_mastery_pill_lbl.add_theme_font_size_override("font_size", 15)
	if font:
		_stats_mastery_pill_lbl.add_theme_font_override("font", font)
	_stats_mastery_pill.add_child(_stats_mastery_pill_lbl)
	$YourStats.add_child(_stats_mastery_pill)

	# Mastery / Random Streak progress card (y = 68..180)
	_stats_progress_card = Panel.new()
	_stats_progress_card.name = "MasteryProgressCard"
	_stats_progress_card.position = Vector2(20, 68)
	_stats_progress_card.size = Vector2(484, 112)
	_stats_progress_card.add_theme_stylebox_override("panel", UIStyle.make_well_style(14, 0, 0))
	$YourStats.add_child(_stats_progress_card)

	_stats_progress_title = Label.new()
	_stats_progress_title.text = "Mastery Progress"
	_stats_progress_title.position = Vector2(14, 10)
	_stats_progress_title.size = Vector2(220, 26)
	_stats_progress_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_stats_progress_title.add_theme_font_size_override("font_size", 17)
	if font:
		_stats_progress_title.add_theme_font_override("font", font)
	_stats_progress_card.add_child(_stats_progress_title)

	_stats_progress_right = Label.new()
	_stats_progress_right.text = "Fast Streak: 0 / 2"
	_stats_progress_right.position = Vector2(220, 10)
	_stats_progress_right.size = Vector2(250, 26)
	_stats_progress_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stats_progress_right.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
	_stats_progress_right.add_theme_font_size_override("font_size", 16)
	if font:
		_stats_progress_right.add_theme_font_override("font", font)
	_stats_progress_card.add_child(_stats_progress_right)

	# 3-step visual mastery bar for presets
	_stats_preset_steps = HBoxContainer.new()
	_stats_preset_steps.position = Vector2(14, 44)
	_stats_preset_steps.size = Vector2(456, 54)
	_stats_preset_steps.add_theme_constant_override("separation", 8)
	_stats_progress_card.add_child(_stats_preset_steps)

	var make_step = func(initial_txt: String) -> Dictionary:
		var p := Panel.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var l := Label.new()
		l.text = initial_txt
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 14)
		if font:
			l.add_theme_font_override("font", font)
		p.add_child(l)
		_stats_preset_steps.add_child(p)
		return {"panel": p, "lbl": l}

	var s1: Dictionary = make_step.call("✓ Cleared\n<=25d")
	_stats_step_cleared = s1["panel"]
	_stats_step_cleared_lbl = s1["lbl"]
	var s2: Dictionary = make_step.call("★ Mastered\n<=20d")
	_stats_step_mastered = s2["panel"]
	_stats_step_mastered_lbl = s2["lbl"]
	var s3: Dictionary = make_step.call("★★ Gold\n0/2 <=20d")
	_stats_step_gold = s3["panel"]
	_stats_step_gold_lbl = s3["lbl"]

	# 2-pill Random Streak readout for Custom mode
	_stats_random_steps = HBoxContainer.new()
	_stats_random_steps.visible = false
	_stats_random_steps.position = Vector2(14, 44)
	_stats_random_steps.size = Vector2(456, 54)
	_stats_random_steps.add_theme_constant_override("separation", 10)
	_stats_progress_card.add_child(_stats_random_steps)

	var r_cur_p := Panel.new()
	r_cur_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_cur_p.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_SUBTLE, 10, 2, 0, 8, 4))
	_stats_rand_cur_lbl = Label.new()
	_stats_rand_cur_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stats_rand_cur_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_rand_cur_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stats_rand_cur_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_stats_rand_cur_lbl.add_theme_font_size_override("font_size", 18)
	if font:
		_stats_rand_cur_lbl.add_theme_font_override("font", font)
	r_cur_p.add_child(_stats_rand_cur_lbl)
	_stats_random_steps.add_child(r_cur_p)

	var r_best_p := Panel.new()
	r_best_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_best_p.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFF3C4"), Color("#C88A00"), 10, 2, 0, 8, 4))
	_stats_rand_best_lbl = Label.new()
	_stats_rand_best_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stats_rand_best_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_rand_best_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stats_rand_best_lbl.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
	_stats_rand_best_lbl.add_theme_font_size_override("font_size", 18)
	if font:
		_stats_rand_best_lbl.add_theme_font_override("font", font)
	r_best_p.add_child(_stats_rand_best_lbl)
	_stats_random_steps.add_child(r_best_p)

	# 2x2 KPI Stat Grid (y = 194..450)
	var kpi_grid := GridContainer.new()
	kpi_grid.name = "StatsKpiGrid"
	kpi_grid.columns = 2
	kpi_grid.position = Vector2(20, 194)
	kpi_grid.size = Vector2(484, 256)
	kpi_grid.add_theme_constant_override("h_separation", 12)
	kpi_grid.add_theme_constant_override("v_separation", 12)
	$YourStats.add_child(kpi_grid)

	var t_wr := _make_kpi_tile(kpi_grid, "Win Rate", "0W · 0L")
	_stats_kpi_winrate_val = t_wr["val"]
	_stats_kpi_winrate_sub = t_wr["sub"]

	var t_fast := _make_kpi_tile(kpi_grid, "Fastest Clear", "<=20d for ★")
	_stats_kpi_fastest_val = t_fast["val"]
	_stats_kpi_fastest_sub = t_fast["sub"]

	var t_cur := _make_kpi_tile(kpi_grid, "Current Streak", "Consecutive wins")
	_stats_kpi_cur_streak_val = t_cur["val"]

	var t_best := _make_kpi_tile(kpi_grid, "Best Streak", "Personal record")
	_stats_kpi_best_streak_val = t_best["val"]

	# Bottom contextual tip banner (y = 460..518 inside 536px YourStats)
	var footer_pill := Panel.new()
	footer_pill.name = "StatsFooterHint"
	footer_pill.position = Vector2(20, 460)
	footer_pill.size = Vector2(484, 58)
	footer_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFFDF7"), UIStyle.WOOD_SUBTLE, 12, 2, 0, 12, 6))
	$YourStats.add_child(footer_pill)

	_stats_footer_hint_lbl = Label.new()
	_stats_footer_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_footer_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_footer_hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stats_footer_hint_lbl.position = Vector2(12, 4)
	_stats_footer_hint_lbl.size = Vector2(460, 50)
	_stats_footer_hint_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_stats_footer_hint_lbl.add_theme_font_size_override("font_size", 15)
	if font:
		_stats_footer_hint_lbl.add_theme_font_override("font", font)
	footer_pill.add_child(_stats_footer_hint_lbl)


func _create_underline_tab_button(parent: Node, btn_name: String, label_text: String, pos: Vector2, sz: Vector2, font_sz: int, tip: String = "") -> Button:
	var btn := Button.new()
	btn.name = btn_name
	btn.text = label_text
	if not tip.is_empty():
		btn.tooltip_text = tip
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.set_meta("underline_font_size", font_sz)

	var bar := Panel.new()
	bar.name = "ActiveBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_sb := StyleBoxFlat.new()
	bar_sb.bg_color = UIStyle.WOOD_BORDER
	bar_sb.set_corner_radius_all(2)
	bar.add_theme_stylebox_override("panel", bar_sb)
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_left = 6.0
	bar.offset_right = -6.0
	bar.offset_top = -3.5
	bar.offset_bottom = 0.0
	bar.visible = false
	btn.add_child(bar)

	# Override ALL button states before adding to tree, then lock position & size AFTER add_child
	_style_segmented_tab(btn, false)
	parent.add_child(btn)
	btn.position = pos
	btn.size = sz
	return btn


func _setup_leaderboard_tabs() -> void:
	if is_instance_valid(_lb_tabs_container):
		return
	var font = UIStyle.get_font()

	_lb_divider = UIStyle.make_divider(568.0, 2.0)
	_lb_divider.position = Vector2(20, 54)
	$Leaderboard.add_child(_lb_divider)

	# Option C: Minimal Underline Tabs resting flush on the y=54..56 header divider
	_lb_tabs_container = Control.new()
	_lb_tabs_container.name = "LeaderboardTabs"
	_lb_tabs_container.position = Vector2(372, 14)
	_lb_tabs_container.size = Vector2(216, 42)
	$Leaderboard.add_child(_lb_tabs_container)

	_lb_fastest_tab_btn = _create_underline_tab_button(
		_lb_tabs_container, "FastestTabButton", "Fastest", Vector2(0, 0), Vector2(98, 42), 19,
		"Fewest days to beat this scenario"
	)
	_lb_fastest_tab_btn.pressed.connect(func(): set_leaderboard_tab(LeaderboardTab.FASTEST))

	_lb_streaks_tab_btn = _create_underline_tab_button(
		_lb_tabs_container, "StreaksTabButton", "Streaks", Vector2(114, 0), Vector2(102, 42), 19,
		"Most consecutive wins on this scenario"
	)
	_lb_streaks_tab_btn.pressed.connect(func(): set_leaderboard_tab(LeaderboardTab.STREAKS))

	# Full-width centered empty/loading overlay over Tree (fixes Col 0 truncation!)
	_lb_empty_overlay = Label.new()
	_lb_empty_overlay.name = "LeaderboardEmptyOverlay"
	_lb_empty_overlay.visible = false
	_lb_empty_overlay.position = Vector2(36, 172)
	_lb_empty_overlay.size = Vector2(536, 140)
	_lb_empty_overlay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lb_empty_overlay.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lb_empty_overlay.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lb_empty_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lb_empty_overlay.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_lb_empty_overlay.add_theme_font_size_override("font_size", 21)
	if font:
		_lb_empty_overlay.add_theme_font_override("font", font)
	$Leaderboard.add_child(_lb_empty_overlay)

	_update_leaderboard_tab_styles()


func _style_segmented_tab(btn: Button, active: bool) -> void:
	if not is_instance_valid(btn):
		return
	var font = UIStyle.get_font()
	var font_sz: int = int(btn.get_meta("underline_font_size", 19))

	var normal_sb := StyleBoxEmpty.new()
	normal_sb.content_margin_left = 4.0
	normal_sb.content_margin_right = 4.0
	normal_sb.content_margin_top = 0.0
	normal_sb.content_margin_bottom = 4.0

	var hover_sb := StyleBoxFlat.new()
	hover_sb.bg_color = Color(0.478431, 0.294118, 0.164706, 0.08)
	hover_sb.set_corner_radius_all(8)
	hover_sb.content_margin_left = 4.0
	hover_sb.content_margin_right = 4.0
	hover_sb.content_margin_top = 0.0
	hover_sb.content_margin_bottom = 4.0

	var pressed_sb := StyleBoxFlat.new()
	pressed_sb.bg_color = Color(0.478431, 0.294118, 0.164706, 0.13)
	pressed_sb.set_corner_radius_all(8)
	pressed_sb.content_margin_left = 4.0
	pressed_sb.content_margin_right = 4.0
	pressed_sb.content_margin_top = 0.0
	pressed_sb.content_margin_bottom = 4.0

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("hover_pressed", pressed_sb)
	btn.add_theme_stylebox_override("disabled", normal_sb)
	btn.add_theme_stylebox_override("focus", UIStyle.make_focus_ring_style(8, false))

	var active_ink := UIStyle.INK_DARK
	var idle_ink := Color("#7A5B47")
	if active:
		btn.add_theme_color_override("font_color", active_ink)
		btn.add_theme_color_override("font_hover_color", active_ink)
		btn.add_theme_color_override("font_pressed_color", active_ink)
		btn.add_theme_color_override("font_focus_color", active_ink)
	else:
		btn.add_theme_color_override("font_color", idle_ink)
		btn.add_theme_color_override("font_hover_color", UIStyle.WOOD_DARK)
		btn.add_theme_color_override("font_pressed_color", active_ink)
		btn.add_theme_color_override("font_focus_color", UIStyle.WOOD_DARK)

	btn.add_theme_font_size_override("font_size", font_sz)
	if font:
		btn.add_theme_font_override("font", font)

	var bar := btn.get_node_or_null("ActiveBar")
	if bar is CanvasItem:
		bar.visible = active


func _update_leaderboard_tab_styles() -> void:
	_style_segmented_tab(_lb_fastest_tab_btn, _leaderboard_tab == LeaderboardTab.FASTEST)
	_style_segmented_tab(_lb_streaks_tab_btn, _leaderboard_tab == LeaderboardTab.STREAKS)


func set_leaderboard_tab(tab: int) -> void:
	if tab != LeaderboardTab.FASTEST and tab != LeaderboardTab.STREAKS:
		return
	_leaderboard_tab = tab
	_update_leaderboard_tab_styles()
	if selected_scenario == GameConstants.CUSTOM_SCENARIO_ID:
		if is_custom_selection_valid() and not selected_scenario_code.is_empty():
			if _custom_scores_loading.get(selected_scenario_code, false):
				set_leaderboard_loading()
			elif custom_scores.has(selected_scenario_code):
				_render_custom_leaderboard(selected_scenario_code)
			else:
				_ensure_custom_leaderboard_loaded(selected_scenario_code)
	else:
		if _scores_loading.get(selected_scenario, false):
			set_leaderboard_loading()
		elif scores.has(selected_scenario):
			set_leaderboard(selected_scenario)
		else:
			_ensure_leaderboard_loaded(selected_scenario)


func _setup_custom_scenario_ui() -> void:
	var font = UIStyle.get_font()

	# Empty-state prompt centered inside CatsCard below its 52px header.
	# Added BEFORE custom_picker with MOUSE_FILTER_IGNORE so it can never intercept picker clicks.
	_custom_empty_prompt = Control.new()
	_custom_empty_prompt.name = "CustomEmptyPrompt"
	_custom_empty_prompt.visible = false
	_custom_empty_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_custom_empty_prompt.position = Vector2(28, 134)
	_custom_empty_prompt.size = Vector2(1864, 364)
	add_child(_custom_empty_prompt)

	var empty_title = Label.new()
	empty_title.text = "Build Your Own Cat House!"
	empty_title.position = Vector2(0, 62)
	empty_title.size = Vector2(1864, 48)
	empty_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	empty_title.add_theme_font_size_override("font_size", 36)
	if font:
		empty_title.add_theme_font_override("font", font)
	_custom_empty_prompt.add_child(empty_title)

	var empty_sub = Label.new()
	empty_sub.text = "Pick any 12 Normal Cats and 1–2 ★ Star Cats, or paste a Level Code on the right."
	empty_sub.position = Vector2(0, 114)
	empty_sub.size = Vector2(1864, 36)
	empty_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty_sub.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	empty_sub.add_theme_font_size_override("font_size", 22)
	if font:
		empty_sub.add_theme_font_override("font", font)
	_custom_empty_prompt.add_child(empty_sub)

	var empty_pick_btn = Button.new()
	empty_pick_btn.name = "EmptyPickCatsButton"
	empty_pick_btn.text = "Pick Custom Cats"
	empty_pick_btn.position = Vector2(548, 174)
	empty_pick_btn.size = Vector2(346, 68)
	empty_pick_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(empty_pick_btn, "amber", 28, 18)
	empty_pick_btn.pressed.connect(open_custom_picker)
	_custom_empty_prompt.add_child(empty_pick_btn)

	var empty_play_random_btn = Button.new()
	empty_play_random_btn.name = "EmptyPlayRandomButton"
	empty_play_random_btn.text = "Blind Random (Streak Mode)"
	empty_play_random_btn.tooltip_text = "Instant start with random 12 Normal + 2 ★ Star cats · Tracks Random Win Streak"
	empty_play_random_btn.position = Vector2(918, 174)
	empty_play_random_btn.size = Vector2(400, 68)
	empty_play_random_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(empty_play_random_btn, "cream", 24, 18)
	empty_play_random_btn.pressed.connect(_on_play_random_pressed)
	_custom_empty_prompt.add_child(empty_play_random_btn)

	var empty_hint = Label.new()
	empty_hint.text = "Blind Random launches immediately and counts toward your Random Win Streak"
	empty_hint.position = Vector2(0, 256)
	empty_hint.size = Vector2(1864, 30)
	empty_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty_hint.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	empty_hint.add_theme_font_size_override("font_size", 17)
	if font:
		empty_hint.add_theme_font_override("font", font)
	_custom_empty_prompt.add_child(empty_hint)

	# Dedicated Custom Setup panel inside $Leaderboard when Custom Scenario is Empty/Partial
	# (Eliminates the old 608x536 blank tan void and keeps YourStats 100% overlap-free!)
	_custom_setup_panel = Control.new()
	_custom_setup_panel.name = "CustomSetupPanel"
	_custom_setup_panel.visible = false
	_custom_setup_panel.position = Vector2(20, 66)
	_custom_setup_panel.size = Vector2(568, 456)
	$Leaderboard.add_child(_custom_setup_panel)

	_setup_normal_pill = Panel.new()
	_setup_normal_pill.position = Vector2(0, 0)
	_setup_normal_pill.size = Vector2(278, 52)
	_setup_normal_pill.add_theme_stylebox_override("panel", UIStyle.make_well_style(12, 0, 0))
	_setup_normal_lbl = Label.new()
	_setup_normal_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_setup_normal_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_setup_normal_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_setup_normal_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_setup_normal_lbl.add_theme_font_size_override("font_size", 19)
	if font:
		_setup_normal_lbl.add_theme_font_override("font", font)
	_setup_normal_pill.add_child(_setup_normal_lbl)
	_custom_setup_panel.add_child(_setup_normal_pill)

	_setup_star_pill = Panel.new()
	_setup_star_pill.position = Vector2(290, 0)
	_setup_star_pill.size = Vector2(278, 52)
	_setup_star_pill.add_theme_stylebox_override("panel", UIStyle.make_well_style(12, 0, 0))
	_setup_star_lbl = Label.new()
	_setup_star_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_setup_star_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_setup_star_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_setup_star_lbl.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
	_setup_star_lbl.add_theme_font_size_override("font_size", 19)
	if font:
		_setup_star_lbl.add_theme_font_override("font", font)
	_setup_star_pill.add_child(_setup_star_lbl)
	_custom_setup_panel.add_child(_setup_star_pill)

	_custom_finish_btn = Button.new()
	_custom_finish_btn.name = "FinishPickingButton"
	_custom_finish_btn.text = "Pick Custom Cats"
	_custom_finish_btn.position = Vector2(0, 66)
	_custom_finish_btn.size = Vector2(568, 60)
	_custom_finish_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_custom_finish_btn, "amber", 24, 16)
	_custom_finish_btn.pressed.connect(open_custom_picker)
	_custom_setup_panel.add_child(_custom_finish_btn)

	_setup_random_btn = Button.new()
	_setup_random_btn.name = "SetupBlindRandomButton"
	_setup_random_btn.text = "Blind Random (Streak Mode)"
	_setup_random_btn.tooltip_text = "Instant start with random 12 Normal + 2 ★ Star cats · Tracks Random Win Streak"
	_setup_random_btn.position = Vector2(0, 138)
	_setup_random_btn.size = Vector2(414, 48)
	_setup_random_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_setup_random_btn, "cream", 19, 14)
	_setup_random_btn.pressed.connect(_on_play_random_pressed)
	_custom_setup_panel.add_child(_setup_random_btn)

	_setup_clear_btn = Button.new()
	_setup_clear_btn.name = "SetupClearButton"
	_setup_clear_btn.text = "Clear"
	_setup_clear_btn.position = Vector2(426, 138)
	_setup_clear_btn.size = Vector2(142, 48)
	_setup_clear_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_setup_clear_btn, "coral", 19, 14)
	_setup_clear_btn.pressed.connect(func():
		if is_instance_valid(custom_picker):
			custom_picker.clear_selection()
	)
	_custom_setup_panel.add_child(_setup_clear_btn)

	var setup_div := UIStyle.make_divider(568.0, 2.0)
	setup_div.position = Vector2(0, 202)
	_custom_setup_panel.add_child(setup_div)

	var info_box := Panel.new()
	info_box.name = "CustomLeaderboardInfo"
	info_box.position = Vector2(0, 360)
	info_box.size = Vector2(568, 92)
	info_box.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFFDF7"), UIStyle.WOOD_SUBTLE, 12, 2, 0, 0, 0))
	_custom_setup_panel.add_child(info_box)

	var info_title := Label.new()
	info_title.text = "Shared Custom Leaderboards"
	info_title.position = Vector2(14, 8)
	info_title.size = Vector2(540, 24)
	info_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	info_title.add_theme_font_size_override("font_size", 16)
	if font:
		info_title.add_theme_font_override("font", font)
	info_box.add_child(info_title)

	var info_body := Label.new()
	info_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_body.clip_text = true
	info_body.text = "Select 12 Normal + 1–2 ★ Star cats to unlock this pool's share code and dedicated Fastest Clear & Win Streaks board."
	info_body.position = Vector2(14, 34)
	info_body.size = Vector2(540, 50)
	info_body.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	info_body.add_theme_font_size_override("font_size", 14)
	if font:
		info_body.add_theme_font_override("font", font)
	info_box.add_child(info_body)

	# Unified Level Code Card inside $Leaderboard (never teleports across columns or overlaps YourStats!)
	_level_code_card = Panel.new()
	_level_code_card.name = "LevelCodeCard"
	_level_code_card.visible = false
	$Leaderboard.add_child(_level_code_card)

	_cat_code_lbl = $ScenarioCard/CatCodeLabel
	_cat_code_edit = $ScenarioCard/CatCode
	_cat_code_lbl.reparent(_level_code_card, false)
	_cat_code_edit.reparent(_level_code_card, false)
	_cat_code_lbl.visible = true
	_cat_code_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_cat_code_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cat_code_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	if font:
		_cat_code_lbl.add_theme_font_override("font", font)
	_cat_code_edit.visible = true
	_cat_code_edit.max_length = 16
	_cat_code_edit.placeholder_text = "e.g. 1A4K-9M2P"

	_paste_code_btn = Button.new()
	_paste_code_btn.name = "PasteCodeButton"
	_paste_code_btn.text = "Paste"
	_paste_code_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_paste_code_btn, "cream", 18, 12)
	_paste_code_btn.pressed.connect(_on_paste_code_pressed)
	_level_code_card.add_child(_paste_code_btn)

	_copy_code_btn = Button.new()
	_copy_code_btn.name = "CopyCodeButton"
	_copy_code_btn.text = "Copy"
	_copy_code_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_copy_code_btn, "cream", 18, 12)
	_copy_code_btn.pressed.connect(_on_copy_code_pressed)
	_level_code_card.add_child(_copy_code_btn)

	_code_feedback_lbl = Label.new()
	_code_feedback_lbl.name = "CodeFeedbackLabel"
	_code_feedback_lbl.text = "Paste any friend's share code to load their exact cat pool."
	_code_feedback_lbl.clip_text = true
	_code_feedback_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_code_feedback_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_code_feedback_lbl.add_theme_font_size_override("font_size", 14)
	if font:
		_code_feedback_lbl.add_theme_font_override("font", font)
	_level_code_card.add_child(_code_feedback_lbl)

	# Build the full-screen Custom Cat Picker overlay AFTER _custom_empty_prompt so it is topmost!
	custom_picker = CustomScenarioPicker.new()
	custom_picker.name = "CustomScenarioPicker"
	add_child(custom_picker)

	var normal_entries: Array = []
	for key in basic_cats:
		var c: Cat = load_cat(key)
		if c != null:
			normal_entries.append({"key": key, "cat": c})
	normal_entries.sort_custom(func(a, b): return sort_cost(a["cat"], b["cat"]))

	var star_entries: Array = []
	for key in star_cats:
		var c: Cat = load_cat(key)
		if c != null:
			star_entries.append({"key": key, "cat": c})
	star_entries.sort_custom(func(a, b): return sort_cost(a["cat"], b["cat"]))

	custom_picker.setup(normal_entries, star_entries)
	custom_picker.selection_changed.connect(_on_custom_selection_changed)
	custom_picker.closed.connect(_update_custom_controls_state)
	custom_picker.start_requested.connect(_on_button_pressed)

	_setup_how_to_play_modal()
	_setup_settings_popover()
	_setup_profile_modal()


func _set_code_feedback(msg: String, is_error: bool = false, is_ok: bool = false) -> void:
	_code_has_error = is_error
	_style_code_edit(_cat_code_edit, is_error)
	if is_instance_valid(_code_feedback_lbl):
		_code_feedback_lbl.text = msg
		if is_error:
			_code_feedback_lbl.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
		elif is_ok:
			_code_feedback_lbl.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
		else:
			_code_feedback_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	# If currently docked above Custom Board, reveal/hide inline error banner dynamically
	if selected_scenario == GameConstants.CUSTOM_SCENARIO_ID and is_custom_selection_valid() and not selected_scenario_code.is_empty():
		_layout_level_code_card(true)
		var lb_tree: Tree = $Leaderboard/Tree
		if is_instance_valid(lb_tree) and lb_tree.visible:
			if _code_has_error:
				lb_tree.position = Vector2(18, 152)
				lb_tree.size = Vector2(572, 362)
			else:
				lb_tree.position = Vector2(18, 122)
				lb_tree.size = Vector2(572, 392)


func _layout_level_code_card(docked_above_lb: bool) -> void:
	if not is_instance_valid(_level_code_card):
		return
	if docked_above_lb:
		# Compact dock above Leaderboard/Tree when Custom Scenario is Valid; expands cleanly on invalid-code error!
		var show_err: bool = _code_has_error and is_instance_valid(_code_feedback_lbl) and not _code_feedback_lbl.text.strip_edges().is_empty()
		_level_code_card.position = Vector2(20, 62)
		_level_code_card.size = Vector2(568, 82 if show_err else 52)
		_level_code_card.add_theme_stylebox_override("panel", UIStyle.make_well_style(12, 0, 0))
		_cat_code_lbl.text = "Code:"
		_cat_code_lbl.position = Vector2(12, 6)
		_cat_code_lbl.size = Vector2(62, 40)
		_cat_code_lbl.add_theme_font_size_override("font_size", 18)
		_cat_code_edit.position = Vector2(76, 6)
		_cat_code_edit.size = Vector2(256, 40)
		_cat_code_edit.add_theme_font_size_override("font_size", 19)
		_paste_code_btn.position = Vector2(340, 6)
		_paste_code_btn.size = Vector2(100, 40)
		UIStyle.style_button(_paste_code_btn, "cream", 17, 10)
		_copy_code_btn.position = Vector2(448, 6)
		_copy_code_btn.size = Vector2(110, 40)
		UIStyle.style_button(_copy_code_btn, "cream", 17, 10)
		_code_feedback_lbl.visible = show_err
		if show_err:
			_code_feedback_lbl.position = Vector2(12, 52)
			_code_feedback_lbl.size = Vector2(544, 24)
	else:
		# Spacious well inside Custom Setup pane (y = 282..416 of $Leaderboard)
		_level_code_card.position = Vector2(20, 282)
		_level_code_card.size = Vector2(568, 134)
		_level_code_card.add_theme_stylebox_override("panel", UIStyle.make_well_style(14, 0, 0))
		_cat_code_lbl.text = "Level Code (Paste or Share)"
		_cat_code_lbl.position = Vector2(14, 10)
		_cat_code_lbl.size = Vector2(540, 24)
		_cat_code_lbl.add_theme_font_size_override("font_size", 16)
		_cat_code_edit.position = Vector2(14, 42)
		_cat_code_edit.size = Vector2(310, 44)
		_cat_code_edit.add_theme_font_size_override("font_size", 20)
		_paste_code_btn.position = Vector2(332, 42)
		_paste_code_btn.size = Vector2(102, 44)
		UIStyle.style_button(_paste_code_btn, "cream", 18, 12)
		_copy_code_btn.position = Vector2(442, 42)
		_copy_code_btn.size = Vector2(112, 44)
		UIStyle.style_button(_copy_code_btn, "cream", 18, 12)
		_code_feedback_lbl.visible = true
		_code_feedback_lbl.position = Vector2(14, 96)
		_code_feedback_lbl.size = Vector2(540, 28)


func _setup_profile_modal() -> void:
	profile_modal = ProfileModal.new()
	profile_modal.name = "ProfileModal"
	add_child(profile_modal)

	var starter_keys: Array[String] = ["chill_cat", "troublemaker_cat", "fat_cat"]
	var seen: Dictionary = {}
	var catalogue_cats: Array[Cat] = []
	for key in starter_keys + basic_cats + star_cats:
		if seen.has(key):
			continue
		seen[key] = true
		var c: Cat = load_cat(key)
		if c != null:
			catalogue_cats.append(c)
	profile_modal.setup(catalogue_cats)
	if profile_modal.has_signal("profile_saved") and not profile_modal.profile_saved.is_connected(_on_profile_saved):
		profile_modal.profile_saved.connect(_on_profile_saved)


func _close_all_modals(except_modal: Node = null) -> void:
	if except_modal != _settings_popover:
		close_settings()
	if except_modal != _how_to_play_modal:
		close_how_to_play()
	if except_modal != profile_modal and is_instance_valid(profile_modal) and profile_modal.visible:
		profile_modal.close_profile()
	if except_modal != custom_picker and is_instance_valid(custom_picker) and custom_picker.visible:
		custom_picker.close_picker()


func open_profile() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_hide_scenario_badge_tooltip()
	_close_all_modals(profile_modal)
	if is_instance_valid(profile_modal):
		profile_modal.open_profile()


func _setup_settings_popover() -> void:
	if is_instance_valid(_settings_popover):
		return
	var font = UIStyle.get_font()

	_settings_popover = Control.new()
	_settings_popover.name = "SettingsPopover"
	_settings_popover.visible = false
	_settings_popover.z_index = UIStyle.Z_MODAL
	_settings_popover.size = Vector2(1920, 1080)
	add_child(_settings_popover)

	var scrim := UIStyle.make_modal_scrim(close_settings)
	_settings_popover.add_child(scrim)

	var card := Panel.new()
	card.name = "SettingsCard"
	card.position = Vector2(1328, 82)
	card.size = Vector2(564, 488)
	UIStyle.apply_modal_card_style(card, 20)
	_settings_popover.add_child(card)

	var title := Label.new()
	title.text = "Audio & House Settings"
	title.position = Vector2(24, 18)
	title.size = Vector2(460, 38)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title.add_theme_font_size_override("font_size", 26)
	if font:
		title.add_theme_font_override("font", font)
	card.add_child(title)

	var close_btn := UIStyle.make_close_button(close_settings, 40, "Close Settings (Esc)")
	close_btn.position = Vector2(500, 16)
	card.add_child(close_btn)
	close_btn.size = Vector2(40, 40)

	var div := UIStyle.make_divider(516.0, 2.0)
	div.position = Vector2(24, 66)
	card.add_child(div)

	# 1. Master Volume
	var vol_lbl := Label.new()
	vol_lbl.text = "Master Volume"
	vol_lbl.position = Vector2(24, 82)
	vol_lbl.size = Vector2(300, 28)
	vol_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	vol_lbl.add_theme_font_size_override("font_size", 19)
	if font:
		vol_lbl.add_theme_font_override("font", font)
	card.add_child(vol_lbl)

	_settings_vol_val = Label.new()
	_settings_vol_val.text = "100%"
	_settings_vol_val.position = Vector2(430, 82)
	_settings_vol_val.size = Vector2(110, 28)
	_settings_vol_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_settings_vol_val.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
	_settings_vol_val.add_theme_font_size_override("font_size", 19)
	if font:
		_settings_vol_val.add_theme_font_override("font", font)
	card.add_child(_settings_vol_val)

	_settings_vol_slider = HSlider.new()
	_settings_vol_slider.name = "MasterVolumeSlider"
	_settings_vol_slider.min_value = 0.0
	_settings_vol_slider.max_value = 100.0
	_settings_vol_slider.step = 1.0
	_settings_vol_slider.position = Vector2(24, 114)
	_settings_vol_slider.size = Vector2(516, 28)
	_settings_vol_slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_settings_vol_slider.value_changed.connect(func(v: float):
		if _syncing_settings_ui:
			return
		SaveManager.set_master_volume(v / 100.0)
		_sync_settings_ui_from_save()
	)
	card.add_child(_settings_vol_slider)

	# 2. Ambient Meow Frequency
	var meow_lbl := Label.new()
	meow_lbl.text = "Ambient Meow Frequency"
	meow_lbl.position = Vector2(24, 158)
	meow_lbl.size = Vector2(310, 28)
	meow_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	meow_lbl.add_theme_font_size_override("font_size", 19)
	if font:
		meow_lbl.add_theme_font_override("font", font)
	card.add_child(meow_lbl)

	_settings_meow_val = Label.new()
	_settings_meow_val.text = "Cozy"
	_settings_meow_val.position = Vector2(400, 158)
	_settings_meow_val.size = Vector2(140, 28)
	_settings_meow_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_settings_meow_val.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_settings_meow_val.add_theme_font_size_override("font_size", 18)
	if font:
		_settings_meow_val.add_theme_font_override("font", font)
	card.add_child(_settings_meow_val)

	var meow_row := HBoxContainer.new()
	meow_row.name = "MeowSliderRow"
	meow_row.position = Vector2(24, 186)
	meow_row.size = Vector2(516, 40)
	meow_row.add_theme_constant_override("separation", 12)
	card.add_child(meow_row)

	_settings_meow_slider = HSlider.new()
	_settings_meow_slider.name = "MeowFreqSlider"
	_settings_meow_slider.min_value = 0.0
	_settings_meow_slider.max_value = 10.0
	_settings_meow_slider.step = 0.5
	_settings_meow_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_meow_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_settings_meow_slider.custom_minimum_size = Vector2(0, 28)
	_settings_meow_slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_settings_meow_slider.value_changed.connect(func(v: float):
		if _syncing_settings_ui:
			return
		SaveManager.set_meow_freq(v)
		_sync_settings_ui_from_save()
	)
	meow_row.add_child(_settings_meow_slider)

	var test_meow_btn := Button.new()
	test_meow_btn.name = "TestMeowButton"
	test_meow_btn.text = "Test Meow"
	test_meow_btn.custom_minimum_size = Vector2(126, 38)
	test_meow_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	test_meow_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(test_meow_btn, "cream", 16, 12)
	test_meow_btn.pressed.connect(func():
		if has_node("MeowPlayer"):
			$MeowPlayer.play_random_meow()
	)
	meow_row.add_child(test_meow_btn)

	var div2 := UIStyle.make_divider(516.0, 2.0)
	div2.position = Vector2(24, 240)
	card.add_child(div2)

	# 3. House Wall Color Swatches (HBoxContainer aligned flush to x=540!)
	var wall_row := HBoxContainer.new()
	wall_row.name = "WallHeaderRow"
	wall_row.position = Vector2(24, 252)
	wall_row.size = Vector2(516, 36)
	wall_row.add_theme_constant_override("separation", 10)
	card.add_child(wall_row)

	var wall_lbl := Label.new()
	wall_lbl.text = "House Wall Color"
	wall_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wall_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	wall_lbl.add_theme_font_size_override("font_size", 19)
	if font:
		wall_lbl.add_theme_font_override("font", font)
	wall_row.add_child(wall_lbl)

	_settings_wall_name_lbl = Label.new()
	_settings_wall_name_lbl.text = "Soft Sage Green"
	_settings_wall_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_settings_wall_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_settings_wall_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_settings_wall_name_lbl.clip_text = true
	_settings_wall_name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_settings_wall_name_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_settings_wall_name_lbl.add_theme_font_size_override("font_size", 16)
	if font:
		_settings_wall_name_lbl.add_theme_font_override("font", font)
	wall_row.add_child(_settings_wall_name_lbl)

	var reset_wall_btn := Button.new()
	reset_wall_btn.name = "ResetWallColorButton"
	reset_wall_btn.text = "Reset"
	reset_wall_btn.custom_minimum_size = Vector2(84, 34)
	reset_wall_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reset_wall_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(reset_wall_btn, "cream", 15, 10)
	reset_wall_btn.pressed.connect(func():
		SaveManager.set_wall_color(GameConstants.DEFAULT_WALL_COLOR)
		_sync_settings_ui_from_save()
	)
	wall_row.add_child(reset_wall_btn)

	var swatch_grid := GridContainer.new()
	swatch_grid.name = "WallSwatchGrid"
	swatch_grid.columns = 5
	swatch_grid.position = Vector2(24, 300)
	swatch_grid.size = Vector2(516, 130)
	swatch_grid.add_theme_constant_override("h_separation", 14)
	swatch_grid.add_theme_constant_override("v_separation", 14)
	card.add_child(swatch_grid)

	_settings_swatch_buttons.clear()
	for idx in QUICK_WALL_SWATCH_INDICES:
		if idx < 0 or idx >= GameConstants.WALL_COLOR_PRESETS.size():
			continue
		var preset: Dictionary = GameConstants.WALL_COLOR_PRESETS[idx]
		var hex: String = str(preset.get("hex", GameConstants.DEFAULT_WALL_COLOR)).to_upper()
		var pname: String = str(preset.get("name", hex))
		var sbtn := Button.new()
		sbtn.custom_minimum_size = Vector2(92, 54)
		sbtn.tooltip_text = pname
		sbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		sbtn.add_theme_font_size_override("font_size", 22)
		if font:
			sbtn.add_theme_font_override("font", font)
		sbtn.pressed.connect(func():
			SaveManager.set_wall_color(hex)
			_sync_settings_ui_from_save()
		)
		swatch_grid.add_child(sbtn)
		_settings_swatch_buttons[hex] = sbtn

	var foot_lbl := Label.new()
	foot_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot_lbl.text = "All 20 wall colors & custom picker also available in-game"
	foot_lbl.position = Vector2(24, 442)
	foot_lbl.size = Vector2(516, 30)
	foot_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	foot_lbl.add_theme_font_size_override("font_size", 14)
	if font:
		foot_lbl.add_theme_font_override("font", font)
	card.add_child(foot_lbl)

	_sync_settings_ui_from_save()


func _sync_settings_ui_from_save() -> void:
	_syncing_settings_ui = true
	var muted: bool = SaveManager.is_audio_muted()
	var vol_pct: int = 0 if muted else int(round(SaveManager.get_master_volume() * 100.0))
	if is_instance_valid(_settings_vol_slider):
		_settings_vol_slider.value = float(vol_pct)
	if is_instance_valid(_settings_vol_val):
		_settings_vol_val.text = "Muted" if muted else "%d%%" % vol_pct
	if is_instance_valid(_mute_btn):
		var tex_on = load("res://sprites/icons/speaker.png")
		var tex_off = load("res://sprites/icons/speaker-off.png")
		_mute_btn.set_pressed_no_signal(muted)
		_mute_btn.icon = tex_off if muted else tex_on

	var mf: float = SaveManager.get_meow_freq()
	if is_instance_valid(_settings_meow_slider):
		_settings_meow_slider.value = mf
	if is_instance_valid(_settings_meow_val):
		if mf <= 0.0:
			_settings_meow_val.text = "Off"
		elif mf < 2.5:
			_settings_meow_val.text = "Rare"
		elif mf < 5.5:
			_settings_meow_val.text = "Cozy"
		elif mf < 8.5:
			_settings_meow_val.text = "Chatty"
		else:
			_settings_meow_val.text = "Nonstop"

	var cur_hex: String = SaveManager.get_wall_color().to_upper()
	if is_instance_valid(_settings_wall_name_lbl):
		_settings_wall_name_lbl.text = GameConstants.get_wall_color_preset_name(cur_hex)
	for hex in _settings_swatch_buttons.keys():
		var btn: Button = _settings_swatch_buttons[hex]
		if not is_instance_valid(btn):
			continue
		var is_sel: bool = (hex == cur_hex)
		var col := Color.html(hex)
		var border_col := UIStyle.WOOD_DARK if is_sel else Color(0.26, 0.15, 0.09, 0.35)
		var sb := UIStyle.make_panel_style(col, border_col, 12, 4 if is_sel else 2, 3 if is_sel else 0, 0, 0)
		var hov_sb := UIStyle.make_panel_style(col.lightened(0.06), UIStyle.WOOD_DARK, 12, 3, 2, 0, 0)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", hov_sb)
		btn.add_theme_stylebox_override("pressed", sb)
		btn.add_theme_stylebox_override("focus", UIStyle.make_focus_ring_style(12, false))
		var lum := col.get_luminance()
		var check_col := UIStyle.WOOD_DARK if lum > 0.52 else Color.WHITE
		btn.add_theme_color_override("font_color", check_col)
		btn.add_theme_color_override("font_hover_color", check_col)
		btn.add_theme_color_override("font_pressed_color", check_col)
		btn.text = "✓" if is_sel else ""
	_syncing_settings_ui = false


func open_settings() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_hide_scenario_badge_tooltip()
	_close_all_modals(_settings_popover)
	if is_instance_valid(_settings_popover):
		_sync_settings_ui_from_save()
		_settings_popover.visible = true
		UIStyle.raise_modal(self, _settings_popover)
		UIStyle.trap_modal_focus(_settings_popover)


func close_settings() -> void:
	if is_instance_valid(_settings_popover) and _settings_popover.visible:
		_settings_popover.visible = false
		UIStyle.set_modal_active(_settings_popover, false)


func toggle_settings() -> void:
	if is_instance_valid(_settings_popover) and _settings_popover.visible:
		close_settings()
	else:
		open_settings()


func _extract_cat_preview_texture(cat_key: String) -> Texture2D:
	var c: Cat = load_cat(cat_key)
	if c == null or c.animated_sprite == null:
		return null
	var inst = c.animated_sprite.instantiate()
	var tex: Texture2D = null
	var sp: AnimatedSprite2D = null
	if inst is AnimatedSprite2D:
		sp = inst
	else:
		for ch in inst.get_children():
			if ch is AnimatedSprite2D:
				sp = ch
				break
	if sp != null and sp.sprite_frames != null:
		var anim := sp.animation
		if anim == &"" or not sp.sprite_frames.has_animation(anim):
			var names := sp.sprite_frames.get_animation_names()
			if not names.is_empty():
				anim = names[0]
		if sp.sprite_frames.has_animation(anim) and sp.sprite_frames.get_frame_count(anim) > 0:
			tex = sp.sprite_frames.get_frame_texture(anim, 0)
	inst.free()
	return tex


func _make_rule_chip(text: String, bg: Color, border: Color, ink: Color, font_sz: int = 15) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.make_panel_style(bg, border, 10, 2, 0, 10, 3))
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", ink)
	l.add_theme_font_size_override("font_size", font_sz)
	var font = UIStyle.get_font()
	if font:
		l.add_theme_font_override("font", font)
	p.add_child(l)
	return p


func _make_htp_rule_card(parent: Node, badge_text: String, badge_bg: Color, badge_border: Color, badge_ink: Color, heading: String, body_bbcode: String) -> HBoxContainer:
	var font = UIStyle.get_font()
	var card := Panel.new()
	card.custom_minimum_size = Vector2(586, 230)
	card.add_theme_stylebox_override("panel", UIStyle.make_well_style(16, 0, 0))
	parent.add_child(card)

	var top := HBoxContainer.new()
	top.position = Vector2(18, 14)
	top.size = Vector2(550, 36)
	top.add_theme_constant_override("separation", 10)
	card.add_child(top)

	var badge := _make_rule_chip(badge_text, badge_bg, badge_border, badge_ink, 15)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(badge)

	var h_lbl := Label.new()
	h_lbl.text = heading
	h_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	h_lbl.add_theme_font_size_override("font_size", 22)
	if font:
		h_lbl.add_theme_font_override("font", font)
	top.add_child(h_lbl)

	var rtl := RichTextLabel.new()
	rtl.bbcode_enabled = true
	rtl.scroll_active = false
	rtl.position = Vector2(18, 56)
	rtl.size = Vector2(550, 124)
	rtl.add_theme_color_override("default_color", UIStyle.INK_DARK)
	UIStyle.apply_rich_text_fonts(rtl, 18, 19)
	rtl.text = body_bbcode
	card.add_child(rtl)

	var chips_row := HBoxContainer.new()
	chips_row.position = Vector2(18, 184)
	chips_row.size = Vector2(550, 34)
	chips_row.add_theme_constant_override("separation", 8)
	card.add_child(chips_row)
	return chips_row


func _setup_how_to_play_modal() -> void:
	if is_instance_valid(_how_to_play_modal):
		return
	var font = UIStyle.get_font()

	_how_to_play_modal = Control.new()
	_how_to_play_modal.name = "HowToPlayModal"
	_how_to_play_modal.visible = false
	_how_to_play_modal.z_index = UIStyle.Z_MODAL
	_how_to_play_modal.size = Vector2(1920, 1080)
	_how_to_play_modal.visibility_changed.connect(func():
		UIStyle.set_modal_active(_how_to_play_modal, _how_to_play_modal.visible)
	)
	add_child(_how_to_play_modal)

	var dim := UIStyle.make_modal_scrim(close_how_to_play)
	_how_to_play_modal.add_child(dim)

	var card := Panel.new()
	card.name = "HowToPlayCard"
	card.position = Vector2(320, 96)
	card.size = Vector2(1280, 888)
	UIStyle.apply_modal_card_style(card, 24)
	_how_to_play_modal.add_child(card)

	var title := Label.new()
	title.text = "How to Play CatGame"
	title.position = Vector2(36, 20)
	title.size = Vector2(540, 54)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title.add_theme_font_size_override("font_size", 36)
	if font:
		title.add_theme_font_override("font", font)
	card.add_child(title)

	var top_close_btn := UIStyle.make_close_button(close_how_to_play, 44, "Close (Esc)")
	top_close_btn.position = Vector2(1204, 24)
	card.add_child(top_close_btn)

	var div := UIStyle.make_divider(1208.0, 2.0)
	div.position = Vector2(36, 84)
	card.add_child(div)

	# Option C: Minimal Underline Tabs resting flush on the y=84..86 modal divider
	var tab_well := Control.new()
	tab_well.name = "HowToPlayTabs"
	tab_well.position = Vector2(780, 40)
	tab_well.size = Vector2(396, 46)
	card.add_child(tab_well)

	_htp_rules_tab_btn = _create_underline_tab_button(
		tab_well, "CoreRulesTabButton", "Core Rules", Vector2(0, 0), Vector2(158, 46), 20
	)
	_htp_rules_tab_btn.pressed.connect(func(): _set_htp_tab(0))

	_htp_icons_tab_btn = _create_underline_tab_button(
		tab_well, "IconsHotkeysTabButton", "Icons & Hotkeys", Vector2(182, 0), Vector2(214, 46), 20
	)
	_htp_icons_tab_btn.pressed.connect(func(): _set_htp_tab(1))

	# --- TAB 0: CORE RULES (scroll-safe container) ---
	_htp_rules_pane = ScrollContainer.new()
	_htp_rules_pane.name = "CoreRulesPane"
	_htp_rules_pane.position = Vector2(36, 98)
	_htp_rules_pane.size = Vector2(1208, 694)
	_htp_rules_pane.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(_htp_rules_pane)

	var rules_vbox := VBoxContainer.new()
	rules_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rules_vbox.add_theme_constant_override("separation", 16)
	_htp_rules_pane.add_child(rules_vbox)

	# Gold Goal Banner
	var goal_banner := Panel.new()
	goal_banner.custom_minimum_size = Vector2(1190, 78)
	goal_banner.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFF3C4"), Color("#C88A00"), 16, 3, 2, 0, 0))
	rules_vbox.add_child(goal_banner)

	var star_tex := TextureRect.new()
	star_tex.texture = load("res://sprites/icons/star.png")
	star_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	star_tex.position = Vector2(20, 17)
	star_tex.size = Vector2(44, 44)
	goal_banner.add_child(star_tex)

	var goal_rtl := RichTextLabel.new()
	goal_rtl.bbcode_enabled = true
	goal_rtl.scroll_active = false
	goal_rtl.position = Vector2(78, 12)
	goal_rtl.size = Vector2(1090, 56)
	goal_rtl.add_theme_color_override("default_color", UIStyle.WOOD_DARK)
	UIStyle.apply_rich_text_fonts(goal_rtl, 21, 22)
	goal_rtl.text = "[b]★ Goal:[/b] Invite [b][color=%s]4 ★ Star Cats[/color][/b] onto your Cat Tower at the same time before [b]Day %d[/b] runs out, then click [b][color=%s]★ Win Game! ★[/color][/b]" % [
		UIStyle.POP_HEX_ON_CREAM, GameConstants.MAX_DAYS, UIStyle.POP_HEX_ON_CREAM
	]
	goal_banner.add_child(goal_rtl)

	# 2x2 Illustrated Rule Grid
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 16)
	rules_vbox.add_child(grid)

	var c1 := _make_htp_rule_card(
		grid, "Space / Enter", UIStyle.POP_PILL_BG, UIStyle.POP_PILL_BORDER, UIStyle.POP_PILL_INK,
		"Push Your Luck Each Day",
		"Click [b]Next Cat[/b] (or press [b]Space[/b]) to invite a random cat from your deck onto the tower. Click [b]End Day[/b] (or [b]Enter[/b]) anytime to bank every cat's [b][color=%s]Popularity[/color][/b] and [b][color=%s]Cash[/color][/b]." % [UIStyle.POP_HEX_ON_CREAM, UIStyle.CASH_HEX_ON_CREAM]
	)
	c1.add_child(_make_rule_chip("+Pop", UIStyle.POP_PILL_BG, UIStyle.POP_PILL_BORDER, UIStyle.POP_PILL_INK))
	c1.add_child(_make_rule_chip("+$ Cash", UIStyle.CASH_PILL_BG, UIStyle.CASH_PILL_BORDER, UIStyle.CASH_PILL_INK))
	c1.add_child(_make_rule_chip("End Day Anytime", UIStyle.CREAM_BG, UIStyle.WOOD_SUBTLE, UIStyle.WOOD_DARK))

	var c2 := _make_htp_rule_card(
		grid, "3 ♫ Noise", UIStyle.NOISE_PILL_BG, UIStyle.NOISE_NEG_BORDER, Color.WHITE,
		"Don't Bust!",
		"Hitting [b][color=%s]3 ♫ Noise[/color][/b] wakes the top cat, and overflowing your tower slots collapses it. On a bust, pick [b][color=%s]any 1 cat[/color][/b] on the tower to still score (passive synergies count!). Green [b][color=%s]Quiet[/color][/b] cats cancel 1 ♫ Noise." % [UIStyle.NOISE_HEX, UIStyle.POP_HEX_ON_CREAM, UIStyle.CASH_HEX_ON_CREAM]
	)
	for _pip in range(3):
		c2.add_child(_make_rule_chip("♫", UIStyle.NOISE_PILL_BG, UIStyle.NOISE_NEG_BORDER, Color.WHITE))
	c2.add_child(_make_rule_chip("= Bust (Score 1 Cat)", UIStyle.NOISE_NEG_BG, UIStyle.NOISE_NEG_BORDER, UIStyle.NOISE_NEG_INK))
	c2.add_child(_make_rule_chip("-1 ♫ Quiet", UIStyle.CASH_PILL_BG, UIStyle.CASH_PILL_BORDER, UIStyle.CASH_PILL_INK))

	var c3 := _make_htp_rule_card(
		grid, "Shop", Color("#5C374C"), Color("#3D2131"), Color.WHITE,
		"Le Chet Shoppe & Tower",
		"Spend [b][color=%s]Popularity[/color][/b] to recruit new cats into your deck and spend [b][color=%s]Cash[/color][/b] to add slots to your Cat Tower. Use [b]← Undo[/b] in the shop anytime if you misclick!" % [UIStyle.POP_HEX_ON_CREAM, UIStyle.CASH_HEX_ON_CREAM]
	)
	c3.add_child(_make_rule_chip("Recruit Cats (Pop)", UIStyle.POP_PILL_BG, UIStyle.POP_PILL_BORDER, UIStyle.POP_PILL_INK))
	c3.add_child(_make_rule_chip("Expand Tower ($)", UIStyle.CASH_PILL_BG, UIStyle.CASH_PILL_BORDER, UIStyle.CASH_PILL_INK))
	c3.add_child(_make_rule_chip("← Undo", UIStyle.CREAM_BG, UIStyle.WOOD_SUBTLE, UIStyle.WOOD_DARK))

	var c4 := _make_htp_rule_card(
		grid, "Ability", UIStyle.ABILITY_ORB_BG, UIStyle.ABILITY_ORB_BORDER, UIStyle.ABILITY_BRIGHT,
		"Abilities & I.O.U. Debt",
		"Cats glowing [b]blue[/b] on your tower have clickable abilities (hover or hold to inspect). Ending a day below $0 Cash costs [b][color=%s]-%d Pop per -$1[/color][/b] shortfall (below 0 Pop costs [b][color=%s]-$%d Cash[/color][/b])." % [UIStyle.NOISE_HEX, GameConstants.IOU_CASH_SHORTFALL_POP_PENALTY, UIStyle.NOISE_HEX, GameConstants.IOU_PENALTY]
	)
	c4.add_child(_make_rule_chip("Blue Glow = Active", UIStyle.ABILITY_ORB_BG, UIStyle.ABILITY_ORB_BORDER, UIStyle.ABILITY_BRIGHT))
	c4.add_child(_make_rule_chip("-%d Pop / -$1 Debt" % GameConstants.IOU_CASH_SHORTFALL_POP_PENALTY, UIStyle.NOISE_NEG_BG, UIStyle.NOISE_NEG_BORDER, UIStyle.NOISE_NEG_INK))

	# Starting Deck Strip
	var deck_strip := Panel.new()
	deck_strip.custom_minimum_size = Vector2(1190, 114)
	deck_strip.add_theme_stylebox_override("panel", UIStyle.make_well_style(16, 0, 0))
	rules_vbox.add_child(deck_strip)

	var deck_title := Label.new()
	deck_title.text = "Starting Deck (10 Cats)"
	deck_title.position = Vector2(18, 10)
	deck_title.size = Vector2(300, 26)
	deck_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	deck_title.add_theme_font_size_override("font_size", 18)
	if font:
		deck_title.add_theme_font_override("font", font)
	deck_strip.add_child(deck_title)

	var deck_row := HBoxContainer.new()
	deck_row.position = Vector2(18, 42)
	deck_row.size = Vector2(1154, 62)
	deck_row.add_theme_constant_override("separation", 14)
	deck_strip.add_child(deck_row)

	var starters: Array[Dictionary] = [
		{"key": "chill_cat", "label": "4× Chill Cat", "stat": "+1 Pop · Calm"},
		{"key": "troublemaker_cat", "label": "4× Roomba Cat", "stat": "+2 Pop · ♫ Noise"},
		{"key": "fat_cat", "label": "2× Fat Cat", "stat": "+$1 Cash · Calm"},
	]
	for st_info in starters:
		var item := Panel.new()
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_SUBTLE, 12, 2, 0, 0, 0))
		deck_row.add_child(item)

		var tex := _extract_cat_preview_texture(st_info["key"])
		if tex != null:
			var icon := TextureRect.new()
			icon.texture = tex
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.position = Vector2(12, 6)
			icon.size = Vector2(50, 50)
			item.add_child(icon)

		var nm := Label.new()
		nm.text = st_info["label"]
		nm.position = Vector2(72, 8)
		nm.size = Vector2(280, 24)
		nm.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		nm.add_theme_font_size_override("font_size", 18)
		if font:
			nm.add_theme_font_override("font", font)
		item.add_child(nm)

		var sub := Label.new()
		sub.text = st_info["stat"]
		sub.position = Vector2(72, 34)
		sub.size = Vector2(280, 22)
		sub.add_theme_color_override("font_color", UIStyle.INK_MUTED)
		sub.add_theme_font_size_override("font_size", 15)
		if font:
			sub.add_theme_font_override("font", font)
		item.add_child(sub)

	# --- TAB 1: ICONS & HOTKEYS ---
	_htp_icons_pane = Control.new()
	_htp_icons_pane.name = "IconsHotkeysPane"
	_htp_icons_pane.visible = false
	_htp_icons_pane.position = Vector2(36, 98)
	_htp_icons_pane.size = Vector2(1208, 694)
	card.add_child(_htp_icons_pane)

	var left_leg := Panel.new()
	left_leg.position = Vector2(0, 0)
	left_leg.size = Vector2(594, 676)
	left_leg.add_theme_stylebox_override("panel", UIStyle.make_well_style(16, 0, 0))
	_htp_icons_pane.add_child(left_leg)

	var leg_h := Label.new()
	leg_h.text = "Card Badges & HUD Icons"
	leg_h.position = Vector2(20, 16)
	leg_h.size = Vector2(554, 34)
	leg_h.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	leg_h.add_theme_font_size_override("font_size", 24)
	if font:
		leg_h.add_theme_font_override("font", font)
	left_leg.add_child(leg_h)

	var leg_list := VBoxContainer.new()
	leg_list.position = Vector2(20, 58)
	leg_list.size = Vector2(554, 604)
	leg_list.add_theme_constant_override("separation", 10)
	left_leg.add_child(leg_list)

	var legend_rows: Array[Array] = [
		["(P) / +2", UIStyle.POP_PILL_BG, UIStyle.POP_PILL_BORDER, UIStyle.POP_PILL_INK, "Popularity (P / Pop) earned at End Day (buy cats in shop)"],
		["$2 · $4/$9", UIStyle.CASH_PILL_BG, UIStyle.CASH_PILL_BORDER, UIStyle.CASH_PILL_INK, "Cash earned & Cash Bar markers for Cat Tower upgrades"],
		["5 Pop", Color("#3F2433"), Color("#C98200"), UIStyle.POP_COLOR, "Shop recruit cost in Popularity (P)"],
		["♫ Bust", UIStyle.NOISE_PILL_BG, UIStyle.NOISE_NEG_BORDER, Color.WHITE, "3 ♫ Noise busts the day — pick 1 tower cat to salvage!"],
		["Quiet", UIStyle.CASH_PILL_BG, UIStyle.CASH_PILL_BORDER, UIStyle.CASH_PILL_INK, "Cancels 1 ♫ Noise while on the tower"],
		["★ Star", Color("#FFF3C4"), Color("#C88A00"), UIStyle.POP_TEXT_ON_CREAM, "Get 4 ★ Star Cats on the tower to win!"],
		["Active", UIStyle.ABILITY_ORB_BG, UIStyle.ABILITY_ORB_BORDER, UIStyle.ABILITY_BRIGHT, "Blue glow: click cat on tower to trigger ability"],
		["Spent / Shh", UIStyle.CREAM_BG_ALT, UIStyle.WOOD_BORDER, UIStyle.INK_MUTED, "Ability used today · Silenced passive/active disabled"],
		["✓ / ★ / ★★", UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, UIStyle.WOOD_DARK, "Cleared (<=25d) · Mastered (<=20d) · Gold (2× <=20d)"],
	]
	for lr in legend_rows:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 12)
		leg_list.add_child(r)
		var chip := _make_rule_chip(lr[0], lr[1], lr[2], lr[3], 15)
		chip.custom_minimum_size = Vector2(130, 36)
		r.add_child(chip)
		var desc := Label.new()
		desc.text = lr[4]
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_color_override("font_color", UIStyle.INK_DARK)
		desc.add_theme_font_size_override("font_size", 16)
		if font:
			desc.add_theme_font_override("font", font)
		r.add_child(desc)

	var right_keys := Panel.new()
	right_keys.position = Vector2(614, 0)
	right_keys.size = Vector2(594, 676)
	right_keys.add_theme_stylebox_override("panel", UIStyle.make_well_style(16, 0, 0))
	_htp_icons_pane.add_child(right_keys)

	var keys_h := Label.new()
	keys_h.text = "Touch Controls" if UIStyle.is_mobile_web() else "Keyboard & Touch Controls"
	keys_h.position = Vector2(20, 16)
	keys_h.size = Vector2(554, 34)
	keys_h.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	keys_h.add_theme_font_size_override("font_size", 24)
	if font:
		keys_h.add_theme_font_override("font", font)
	right_keys.add_child(keys_h)

	var keys_list := VBoxContainer.new()
	keys_list.position = Vector2(20, 58)
	keys_list.size = Vector2(554, 604)
	keys_list.add_theme_constant_override("separation", 12)
	right_keys.add_child(keys_list)

	var key_rows: Array[Array] = [
		["Space", "Invite Next Cat onto your Cat Tower"],
		["Enter", "End Day & bank your Popularity (P) and $ Cash"],
		["Bust Salvage", "Click/tap any 1 tower cat on Bust to keep its Pop & Cash"],
		["1× / 2× / Fast", "Cycle turn animation speed in bottom-right HUD or Settings"],
		["Esc", "Close active modal or cancel ability targeting"],
		["Click / Tap", "Inspect cat stats & abilities (or use blue active cat)"],
		["Press & Hold", "Inspect active tower cats or Custom Picker tiles without clicking"],
		["← Undo", "Refund your last Shop cat purchase or Tower upgrade"],
	]
	for kr in key_rows:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 12)
		keys_list.add_child(r)
		var chip := _make_rule_chip(kr[0], UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, UIStyle.WOOD_DARK, 15)
		chip.custom_minimum_size = Vector2(148, 38)
		r.add_child(chip)
		var desc := Label.new()
		desc.text = kr[1]
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_color_override("font_color", UIStyle.INK_DARK)
		desc.add_theme_font_size_override("font_size", 17)
		if font:
			desc.add_theme_font_override("font", font)
		r.add_child(desc)

	# Modal Footer
	var f_div := UIStyle.make_divider(1208.0, 2.0)
	f_div.position = Vector2(36, 798)
	card.add_child(f_div)

	var esc_hint := Label.new()
	esc_hint.text = "Tap outside or × to close" if UIStyle.is_mobile_web() else "Press Esc or click outside to close"
	esc_hint.position = Vector2(36, 824)
	esc_hint.size = Vector2(460, 34)
	esc_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	esc_hint.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	esc_hint.add_theme_font_size_override("font_size", 17)
	if font:
		esc_hint.add_theme_font_override("font", font)
	card.add_child(esc_hint)

	var close_btn := Button.new()
	close_btn.name = "CloseHowToPlayButton"
	close_btn.text = "Got It!"
	close_btn.position = Vector2(1012, 814)
	close_btn.size = Vector2(232, 56)
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(close_btn, "green", 26, 16)
	close_btn.pressed.connect(close_how_to_play)
	card.add_child(close_btn)

	_set_htp_tab(0)


func _set_htp_tab(tab_idx: int) -> void:
	_htp_tab_idx = tab_idx
	if is_instance_valid(_htp_rules_pane):
		_htp_rules_pane.visible = (tab_idx == 0)
	if is_instance_valid(_htp_icons_pane):
		_htp_icons_pane.visible = (tab_idx == 1)
	_style_segmented_tab(_htp_rules_tab_btn, tab_idx == 0)
	_style_segmented_tab(_htp_icons_tab_btn, tab_idx == 1)


func open_how_to_play() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_hide_scenario_badge_tooltip()
	_close_all_modals(_how_to_play_modal)
	if is_instance_valid(_how_to_play_modal):
		_set_htp_tab(0)
		_how_to_play_modal.visible = true
		UIStyle.raise_modal(self, _how_to_play_modal)
		UIStyle.trap_modal_focus(_how_to_play_modal)


func close_how_to_play() -> void:
	if is_instance_valid(_how_to_play_modal) and _how_to_play_modal.visible:
		_how_to_play_modal.visible = false


func _on_copy_code_pressed() -> void:
	if not is_instance_valid(_cat_code_edit):
		return
	if selected_scenario == GameConstants.CUSTOM_SCENARIO_ID and not is_custom_selection_valid():
		return
	var code = _cat_code_edit.text.strip_edges()
	if code.is_empty():
		return
	DisplayServer.clipboard_set(code)
	if is_instance_valid(_copy_code_btn):
		_copy_code_btn.text = "Copied ✓"
		get_tree().create_timer(1.2).timeout.connect(func():
			if is_instance_valid(_copy_code_btn):
				_copy_code_btn.text = "Copy"
		)


func _on_paste_code_pressed() -> void:
	var bc = get_node_or_null("/root/BackendClient")
	if OS.has_feature("web") and bc != null and bc.has_method("request_web_paste"):
		bc.request_web_paste(Callable(self, "_apply_pasted_level_code"), "Paste Level Code", "Paste share code...")
	else:
		_apply_pasted_level_code(DisplayServer.clipboard_get())


func _apply_pasted_level_code(raw_text: String) -> void:
	var cleaned: String = raw_text.replace("\r", "").replace("\n", "").replace("\t", "").strip_edges()
	if cleaned.is_empty():
		return
	if is_instance_valid(_cat_code_edit):
		_syncing_code_text = true
		_cat_code_edit.text = cleaned
		_syncing_code_text = false
	get_cats_from_code(cleaned)


func _on_play_random_pressed() -> void:
	if is_instance_valid(custom_picker):
		if not custom_picker.is_selection_valid():
			custom_picker.clear_selection()
		custom_picker.fill_random()
	selected_is_random = true
	if is_custom_selection_valid():
		_on_button_pressed()


func open_custom_picker() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_hide_scenario_badge_tooltip()
	_close_all_modals(custom_picker)
	if is_instance_valid(custom_picker):
		custom_picker.set_selected_keys(custom_cat_keys)
		custom_picker.set_share_code(selected_scenario_code if is_custom_selection_valid() else "")
		custom_picker.open_picker()
		_update_custom_controls_state()


func _get_custom_counts() -> Dictionary:
	if is_instance_valid(custom_picker):
		return custom_picker.get_counts()
	var n = 0
	var s = 0
	for k in custom_cat_keys:
		if k in star_cats:
			s += 1
		elif k in basic_cats:
			n += 1
	return {"normal": n, "star": s}


func is_custom_selection_valid() -> bool:
	var c := _get_custom_counts()
	return int(c["normal"]) == GameConstants.CUSTOM_NORMAL_COUNT \
		and int(c["star"]) >= GameConstants.CUSTOM_MIN_STAR_COUNT \
		and int(c["star"]) <= GameConstants.CUSTOM_MAX_STAR_COUNT


func _on_custom_selection_changed(keys: Array[String]) -> void:
	_code_has_error = false
	custom_cat_keys = keys.duplicate()
	selected_is_random = is_instance_valid(custom_picker) and custom_picker.last_selection_was_pure_random
	if selected_scenario == GameConstants.CUSTOM_SCENARIO_ID:
		_refresh_custom_preview()


func _refresh_custom_preview() -> void:
	var raw_code = load_cat_list(custom_cat_keys) if not custom_cat_keys.is_empty() else ""
	if custom_cat_keys.is_empty():
		set_cats_available([])
	var valid = is_custom_selection_valid()
	var code = raw_code if valid else ""
	selected_scenario_code = code
	if is_instance_valid(_cat_code_edit) and _cat_code_edit.text != code and not _code_has_error:
		_syncing_code_text = true
		_cat_code_edit.text = code
		_syncing_code_text = false
	if is_instance_valid(custom_picker):
		custom_picker.set_share_code(code)
	if valid:
		_set_code_feedback("Valid build! Share this code with friends.", false, true)
	elif custom_cat_keys.is_empty() and not _code_has_error:
		_set_code_feedback("Paste any friend's share code to load their exact cat pool.", false, false)
	elif not _code_has_error:
		var c := _get_custom_counts()
		_set_code_feedback("Loaded %d/12 Normal & %d ★ Star - pick remaining cats to start." % [int(c["normal"]), int(c["star"])], false, false)
	_update_custom_controls_state()


func _update_custom_controls_state() -> void:
	var is_custom = selected_scenario == GameConstants.CUSTOM_SCENARIO_ID
	var custom_valid = is_custom and is_custom_selection_valid() and not selected_scenario_code.is_empty()
	$ScenarioList.size.y = 368.0

	var lb_tree: Tree = $Leaderboard/Tree
	# Bottom-right Leaderboard / Custom Setup card is ALWAYS VISIBLE (no 608x536 blank void!)
	$Leaderboard.visible = true

	if not is_custom:
		if is_instance_valid(_custom_setup_panel):
			_custom_setup_panel.visible = false
		if is_instance_valid(_level_code_card):
			_level_code_card.visible = false
		if is_instance_valid(_lb_tabs_container):
			_lb_tabs_container.visible = true
		lb_tree.visible = true
		lb_tree.position = Vector2(18, 66)
		lb_tree.size = Vector2(572, 448)
		$Leaderboard/StatsLabel.size = Vector2(328, 38)
		$Leaderboard/StatsLabel.add_theme_font_size_override("normal_font_size", 28)
		$Leaderboard/StatsLabel.text = "Leaderboard"
	elif custom_valid:
		if is_instance_valid(_custom_setup_panel):
			_custom_setup_panel.visible = false
		if is_instance_valid(_level_code_card):
			_level_code_card.visible = true
			_layout_level_code_card(true)
		if is_instance_valid(_lb_tabs_container):
			_lb_tabs_container.visible = true
		lb_tree.visible = true
		if _code_has_error:
			lb_tree.position = Vector2(18, 152)
			lb_tree.size = Vector2(572, 362)
		else:
			lb_tree.position = Vector2(18, 122)
			lb_tree.size = Vector2(572, 392)
		$Leaderboard/StatsLabel.size = Vector2(328, 38)
		$Leaderboard/StatsLabel.add_theme_font_size_override("normal_font_size", 26)
		$Leaderboard/StatsLabel.text = "Custom Board"
	else:
		# Custom Empty or Partial -> Show Custom Setup & Level Code panel inside $Leaderboard
		if is_instance_valid(_custom_setup_panel):
			_custom_setup_panel.visible = true
		if is_instance_valid(_level_code_card):
			_level_code_card.visible = true
			_layout_level_code_card(false)
		if is_instance_valid(_lb_tabs_container):
			_lb_tabs_container.visible = false
		if is_instance_valid(_lb_empty_overlay):
			_lb_empty_overlay.visible = false
		lb_tree.visible = false
		$Leaderboard/StatsLabel.size = Vector2(560, 38)
		$Leaderboard/StatsLabel.add_theme_font_size_override("normal_font_size", 28)
		$Leaderboard/StatsLabel.text = "Custom Setup & Code"

	var counts := _get_custom_counts()
	var n_cnt: int = int(counts["normal"])
	var s_cnt: int = int(counts["star"])
	var has_custom_cats = is_custom and not custom_cat_keys.is_empty()
	var picker_open = is_instance_valid(custom_picker) and custom_picker.visible

	if is_instance_valid(_custom_empty_prompt):
		_custom_empty_prompt.visible = is_custom and custom_cat_keys.is_empty() and not picker_open

	if is_instance_valid(_setup_normal_lbl):
		var n_ok := (n_cnt == GameConstants.CUSTOM_NORMAL_COUNT)
		_setup_normal_lbl.text = "Normal: %d / %d%s" % [n_cnt, GameConstants.CUSTOM_NORMAL_COUNT, " ✓" if n_ok else ""]
		_setup_normal_lbl.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM if n_ok else UIStyle.WOOD_DARK)
		_setup_normal_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#EAF8EF") if n_ok else UIStyle.CREAM_BG_ALT, UIStyle.CASH_PILL_BORDER if n_ok else UIStyle.WOOD_SUBTLE, 12, 2, 0, 0, 0))

	if is_instance_valid(_setup_star_lbl):
		var s_ok := (s_cnt >= GameConstants.CUSTOM_MIN_STAR_COUNT and s_cnt <= GameConstants.CUSTOM_MAX_STAR_COUNT)
		_setup_star_lbl.text = "★ Star: %d / 1–2%s" % [s_cnt, " ✓" if s_ok else ""]
		_setup_star_lbl.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
		_setup_star_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFF3C4") if s_ok else UIStyle.CREAM_BG_ALT, Color("#C88A00") if s_ok else UIStyle.WOOD_SUBTLE, 12, 2, 0, 0, 0))

	if is_instance_valid(_custom_finish_btn):
		if has_custom_cats:
			_custom_finish_btn.text = "Finish Picking Cats (%d/%d, %d ★)" % [n_cnt, GameConstants.CUSTOM_NORMAL_COUNT, s_cnt]
		else:
			_custom_finish_btn.text = "Pick Custom Cats"

	if is_instance_valid(_setup_clear_btn):
		_setup_clear_btn.disabled = not has_custom_cats
		_setup_clear_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if has_custom_cats else Control.CURSOR_ARROW

	if is_instance_valid(_copy_code_btn):
		var has_valid_code = custom_valid and is_instance_valid(_cat_code_edit) and not _cat_code_edit.text.strip_edges().is_empty()
		_copy_code_btn.disabled = not has_valid_code
		_copy_code_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if has_valid_code else Control.CURSOR_ARROW

	# Permanent bottom-left Start Scenario CTA (never hides or teleports!)
	$Button.visible = true
	if is_custom:
		var valid = is_custom_selection_valid()
		$Button.disabled = not valid
		if valid:
			$Button.text = "Start Scenario"
			$Button.tooltip_text = ""
			$Button.add_theme_font_size_override("font_size", 34)
			$Button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			_ensure_custom_leaderboard_loaded(selected_scenario_code)
		elif has_custom_cats:
			$Button.text = "Pick 12 Normal + 1–2 ★ to Start (%d/12, %d ★)" % [n_cnt, s_cnt]
			$Button.tooltip_text = "Click Edit Cats or paste a Level Code in Custom Setup & Code to complete your 12 Normal + 1–2 ★ lineup."
			$Button.add_theme_font_size_override("font_size", 22)
			$Button.mouse_default_cursor_shape = Control.CURSOR_ARROW
		else:
			$Button.text = "Pick 12 Normal + 1–2 ★ Star Cats to Start"
			$Button.tooltip_text = "Click Pick Custom Cats or paste a Level Code in Custom Setup & Code to build your custom pool."
			$Button.add_theme_font_size_override("font_size", 24)
			$Button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	else:
		$Button.disabled = false
		$Button.text = "Start Scenario"
		$Button.tooltip_text = ""
		$Button.add_theme_font_size_override("font_size", 34)
		$Button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	_update_cats_card_header()
	_refresh_scenario_row_selection_styles()


func _ready() -> void:
	_apply_theme()
	_setup_custom_scenario_ui()
	if SaveManager.has_signal("stats_synced") and not SaveManager.stats_synced.is_connected(_on_stats_synced):
		SaveManager.stats_synced.connect(_on_stats_synced)
	refresh_scenario_list_labels()

	$ScenarioList.select(0)
	_on_scenario_list_item_selected(0)
	_refresh_stats_from_backend()


func _refresh_stats_from_backend() -> void:
	var bc = get_node_or_null("/root/BackendClient")
	if bc != null and bc.has_method("fetch_player_stats"):
		bc.fetch_player_stats()


func _on_stats_synced() -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	_update_profile_button_label()
	refresh_scenario_list_labels()
	set_stats(SaveManager.get_stats_for_scenario(selected_scenario))


func _on_profile_saved() -> void:
	if not is_instance_valid(self) or not is_inside_tree():
		return
	_on_stats_synced()
	scores.clear()
	streak_scores.clear()
	custom_scores.clear()
	custom_streak_scores.clear()
	if selected_scenario == GameConstants.CUSTOM_SCENARIO_ID:
		if is_custom_selection_valid() and not selected_scenario_code.is_empty():
			_ensure_custom_leaderboard_loaded(selected_scenario_code)
	else:
		_ensure_leaderboard_loaded(selected_scenario)


static func is_scenario_mastered(st: Variant) -> bool:
	return GameConstants.is_scenario_mastered(st)


static func is_scenario_gold_mastered(st: Variant) -> bool:
	return GameConstants.is_scenario_gold_mastered(st)


func format_scenario_list_entry(scenario_id: int) -> String:
	var base_name: String = GameConstants.SCENARIO_NAMES.get(scenario_id, "Scenario %d" % (scenario_id + 1))
	var diff: String = GameConstants.SCENARIO_DIFFICULTY.get(scenario_id, "")
	var st = SaveManager.get_stats_for_scenario(scenario_id)
	var wins: int = int(st.get("wins", 0)) if st != null else 0
	var badge = ""
	if wins > 0:
		if is_scenario_gold_mastered(st):
			badge = "" # Rendered via the gleaming Gold Star icon on the ItemList row
		elif is_scenario_mastered(st):
			badge = "★ "
		else:
			badge = "✓ "
	if diff.is_empty():
		return "%s%s" % [badge, base_name]
	return "%s%s  [%s]" % [badge, base_name, diff]


func refresh_scenario_list_labels() -> void:
	var sl: ItemList = $ScenarioList
	sl.tooltip_text = ""
	_restore_muted_star_row_tooltip()
	if _gold_star_icon == null:
		_gold_star_icon = _create_gold_star_icon(24)
	var cleared_presets = 0
	var mastered_presets = 0
	var gold_presets = 0
	var total_presets = GameConstants.PRESET_SCENARIO_IDS.size()
	for i in range(sl.item_count):
		var sid = get_scenario_id_for_list_index(i)
		var st = SaveManager.get_stats_for_scenario(sid)
		var wins: int = int(st.get("wins", 0)) if st != null else 0
		var fastest: int = int(st.get("fastest_clear", -1)) if st != null else -1
		var fast_streak: int = int(st.get("fast_streak", 0)) if st != null else 0
		var gold_mastered: bool = is_scenario_gold_mastered(st)
		var mastered: bool = gold_mastered or is_scenario_mastered(st)
		sl.set_item_text(i, format_scenario_list_entry(sid))
		sl.set_item_icon(i, _gold_star_icon if gold_mastered else null)
		sl.set_item_tooltip_enabled(i, true)
		var diff: String = GameConstants.SCENARIO_DIFFICULTY.get(sid, "")
		if sid in GameConstants.PRESET_SCENARIO_IDS and wins > 0:
			cleared_presets += 1
			if mastered:
				mastered_presets += 1
			if gold_mastered:
				gold_presets += 1

		var plain_tip := ""
		var bb_tip := ""
		if sid == GameConstants.CUSTOM_SCENARIO_ID:
			plain_tip = "Build your own 12 Normal + 1-2 Star pool or paste a share code"
			bb_tip = "[b][color=%s]Custom Scenario:[/color][/b] Pick 12 Normal + 1–2 ★ Star cats, paste a friend's Level Code, or play Blind Random." % UIStyle.ABILITY_HEX_ON_CREAM
		elif gold_mastered:
			var win_word = "win" if wins == 1 else "wins"
			var gold_txt = "Gold Star: Cleared twice in a row in %d days (%d %s, best: %d days)" % [GameConstants.STAR_MASTERY_MAX_DAYS, wins, win_word, fastest]
			plain_tip = "%s · %s" % [diff, gold_txt] if not diff.is_empty() else gold_txt
			bb_tip = "[outline_size=3][outline_color=#5C3200][color=#FFE047]★★[/color][/outline_color][/outline_size] [b]Gold Star:[/b] Cleared twice in a row in %d days (%d %s, best: %d days)" % [GameConstants.STAR_MASTERY_MAX_DAYS, wins, win_word, fastest]
		elif mastered:
			var win_word = "win" if wins == 1 else "wins"
			var mast_txt = "Mastered: Cleared in %d days (%d %s, best: %d days)" % [GameConstants.STAR_MASTERY_MAX_DAYS, wins, win_word, fastest]
			plain_tip = "%s · %s" % [diff, mast_txt] if not diff.is_empty() else mast_txt
			var streak_note := " · Fast streak: %d/2" % fast_streak if fast_streak > 0 else ""
			bb_tip = "[b][color=#432616]★ Mastered:[/color][/b] Cleared in %d days (%d %s, best: %d days%s)" % [GameConstants.STAR_MASTERY_MAX_DAYS, wins, win_word, fastest, streak_note]
		elif wins > 0:
			var win_word = "win" if wins == 1 else "wins"
			var clear_txt = "Cleared (%d %s, best: %d days)" % [wins, win_word, fastest] if fastest > 0 else "Cleared (%d %s)" % [wins, win_word]
			plain_tip = "%s · %s" % [diff, clear_txt] if not diff.is_empty() else clear_txt
			bb_tip = "[b][color=%s]✓ Cleared:[/color][/b] %d %s%s · Win in <=%d days for ★ Mastery" % [
				UIStyle.CASH_HEX_ON_CREAM, wins, win_word, (", best: %d days" % fastest if fastest > 0 else ""), GameConstants.STAR_MASTERY_MAX_DAYS
			]
		else:
			plain_tip = "Difficulty: %s · Not cleared yet" % diff if not diff.is_empty() else ""
			bb_tip = "[b]%s[/b] · Not cleared yet. Win within %d days to clear!" % [diff, GameConstants.MAX_DAYS]
		sl.set_item_tooltip(i, plain_tip)

		# Sync visible custom row widget
		if i < _scenario_row_widgets.size():
			var w: Dictionary = _scenario_row_widgets[i]
			var base_name: String = GameConstants.SCENARIO_NAMES.get(sid, "Scenario %d" % (sid + 1))
			w["name_lbl"].text = base_name
			w["tooltip_bbcode"] = bb_tip
			_style_diff_pill(w["diff_pill"], w["diff_lbl"], diff if not diff.is_empty() else "Custom")
			var b_lbl: Label = w["badge_lbl"]
			var b_icon: TextureRect = w["badge_icon"]
			if sid == GameConstants.CUSTOM_SCENARIO_ID:
				b_icon.visible = false
				b_lbl.visible = true
				b_lbl.text = "★"
				b_lbl.add_theme_color_override("font_color", UIStyle.ABILITY_COLOR_ON_CREAM)
			elif gold_mastered:
				b_icon.visible = true
				b_icon.texture = _gold_star_icon
				b_lbl.visible = false
			elif mastered:
				b_icon.visible = false
				b_lbl.visible = true
				b_lbl.text = "★"
				b_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
			elif wins > 0:
				b_icon.visible = false
				b_lbl.visible = true
				b_lbl.text = "✓"
				b_lbl.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
			else:
				b_icon.visible = false
				b_lbl.visible = true
				b_lbl.text = "·"
				b_lbl.add_theme_color_override("font_color", Color(0.48, 0.29, 0.16, 0.45))

	if has_node("ScenarioCard/ScenarioHeader"):
		$ScenarioCard/ScenarioHeader.text = "Scenarios"
	if is_instance_valid(_cleared_badge_btn):
		_cleared_badge_btn.text = "✓ %d/%d" % [cleared_presets, total_presets]
	if is_instance_valid(_mastered_badge_btn):
		_mastered_badge_btn.text = "★ %d/%d" % [mastered_presets, total_presets]
	if is_instance_valid(_gold_mastered_badge_rtl):
		_gold_mastered_badge_rtl.text = "[center][outline_size=4][outline_color=#5C3200][color=#FFE047]★★[/color][/outline_color][/outline_size][color=#855600] %d/%d[/color][/center]" % [gold_presets, total_presets]
	_refresh_scenario_row_selection_styles()


func clear_node_children(target_node: Node):
	if not is_instance_valid(target_node):
		push_warning("Target node is not valid. Cannot clear children.")
		return
	for child in target_node.get_children():
		child.queue_free()


func add_cat(cat: Cat):
	var cat_in_house_instance = cat_in_house.instantiate()
	cat_in_house_instance.cat = cat
	cat_in_house_instance.show_name = true
	cat_in_house_instance.custom_minimum_size = Vector2(180, 166)
	$CatsAvailable.add_child(cat_in_house_instance)

	var name_lbl = cat_in_house_instance.get_node_or_null("CatLabel")
	if name_lbl is Label:
		name_lbl.offset_left = 4.0
		name_lbl.offset_right = 196.0
		name_lbl.offset_top = 122.0
		name_lbl.offset_bottom = 166.0
		name_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
		name_lbl.add_theme_font_size_override("font_size", 18)

	# Unified gold-bordered dark-plum Shop Cost pill (matches ProfileModal & CustomScenarioPicker, tucked clear of whiskers)
	if cat != null and cat.cost > 0:
		var cost_pill := Panel.new()
		cost_pill.name = "CostChip"
		cost_pill.position = Vector2(128, 98)
		cost_pill.size = Vector2(64, 23)
		cost_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#3F2433"), Color("#C98200"), 8, 2, 2, 0, 0))
		var cost_lbl := Label.new()
		cost_lbl.text = "%d Pop" % cat.cost
		cost_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cost_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_lbl.add_theme_color_override("font_color", UIStyle.POP_COLOR)
		cost_lbl.add_theme_font_size_override("font_size", 13)
		var font = UIStyle.get_font()
		if font:
			cost_lbl.add_theme_font_override("font", font)
		cost_pill.add_child(cost_lbl)
		cat_in_house_instance.add_child(cost_pill)


func set_cats_available(cats: Array[Cat]):
	CatInHouseScript.dismiss_all_pinned_tooltips()
	clear_node_children($CatsAvailable)
	cats_out = cats
	var rendered := 0
	for cat in cats:
		if cat != null:
			if rendered >= MAX_VISIBLE_PREVIEW_CATS:
				break
			add_cat(cat)
			rendered += 1
	_update_cats_card_header()


func load_cat(cat_name):
	if cat_name in cat_resources:
		return cat_resources[cat_name]
	var filepath = _get_filepath(cat_name)
	var cat = ResourceLoader.load(filepath)
	cat_resources[cat_name] = cat
	return cat


func load_cats(cats_list) -> Array[Cat]:
	var cats: Array[Cat]
	for cat_name in cats_list:
		var cat = load_cat(cat_name)
		cats.append(cat)
	return cats


func load_scenario(scenario_id: int):
	selected_scenario = scenario_id
	_code_has_error = false
	if scenario_id == GameConstants.CUSTOM_SCENARIO_ID:
		if is_instance_valid(custom_picker):
			custom_picker.set_selected_keys(custom_cat_keys)
		_refresh_custom_preview()
		return

	var cats_list = scenario_map[scenario_id]
	load_cat_list(cats_list)
	_update_custom_controls_state()


func sort_cost(a: Cat, b: Cat):
	if a.cost == b.cost:
		return a.name < b.name
	if a.cost < b.cost:
		return true
	return false


func load_cat_list(cats_list) -> String:
	var cats = load_cats(cats_list)
	cats.sort_custom(sort_cost)
	set_cats_available(cats)
	return get_cat_hash(cats)


func set_stats(current_stats):
	if current_stats == null:
		printerr("Could not load stats")
		return

	var wins: int = int(current_stats.get("wins", 0))
	var losses: int = int(current_stats.get("losses", 0))
	var cur_streak: int = int(current_stats.get("current_streak", 0))
	var best_streak: int = int(current_stats.get("best_streak", 0))
	var fastest: int = int(current_stats.get("fastest_clear", -1))
	var fast_streak: int = int(current_stats.get("fast_streak", 0))
	var is_custom := selected_scenario == GameConstants.CUSTOM_SCENARIO_ID
	var gold_m := is_scenario_gold_mastered(current_stats)
	var mast_m := gold_m or is_scenario_mastered(current_stats)

	# Keep hidden RichTextLabel synced for any external/test consumers
	var stats_label = $YourStats/Stats
	var lines: Array[String] = []
	lines.append("[color=#654B3A]Wins:[/color]  [color=%s]%d[/color]" % [UIStyle.CASH_HEX_ON_CREAM, wins])
	lines.append("[color=#654B3A]Losses:[/color]  [color=%s]%d[/color]" % [UIStyle.NOISE_HEX, losses])
	if wins > 0:
		lines.append("[color=#654B3A]Current Streak:[/color]  [color=%s]%d[/color]" % [UIStyle.POP_HEX_ON_CREAM, cur_streak])
		lines.append("[color=#654B3A]Best Streak:[/color]  [color=%s]%d[/color]" % [UIStyle.POP_HEX_ON_CREAM, best_streak])
		lines.append("[color=#654B3A]Fastest Clear:[/color]  [color=%s]%d days[/color]" % [UIStyle.POP_HEX_ON_CREAM, fastest])
	else:
		lines.append("\n[font_size=24][color=#654B3A]Beat this scenario to track streaks & fastest clear![/color][/font_size]")
	var r_cur := 0
	var r_best := 0
	if SaveManager.has_method("get_random_current_streak"):
		r_cur = SaveManager.get_random_current_streak()
		r_best = SaveManager.get_random_best_streak()
		if is_custom and (r_cur > 0 or r_best > 0):
			lines.append("[color=#654B3A]Random Streak:[/color]  [color=%s]%d[/color] [color=#654B3A](Best: %d)[/color]" % [UIStyle.POP_HEX_ON_CREAM, r_cur, r_best])
	stats_label.text = "\n".join(lines)

	# Update visual KPI tiles & Mastery Progress banner
	if not is_instance_valid(_stats_progress_card):
		return

	# Header tier pill
	if is_custom:
		_stats_mastery_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#E8DDF7"), Color("#7C4DC9"), 10, 2, 0, 10, 3))
		_stats_mastery_pill_lbl.text = "Custom Pool"
		_stats_mastery_pill_lbl.add_theme_color_override("font_color", UIStyle.ABILITY_COLOR_ON_CREAM)
	elif gold_m:
		_stats_mastery_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFF3C4"), Color("#C88A00"), 10, 2, 0, 10, 3))
		_stats_mastery_pill_lbl.text = "★★ Gold Star"
		_stats_mastery_pill_lbl.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
	elif mast_m:
		_stats_mastery_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, UIStyle.WOOD_BORDER, 10, 2, 0, 10, 3))
		_stats_mastery_pill_lbl.text = "★ Mastered"
		_stats_mastery_pill_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	elif wins > 0:
		_stats_mastery_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#EAF8EF"), UIStyle.CASH_PILL_BORDER, 10, 2, 0, 10, 3))
		_stats_mastery_pill_lbl.text = "✓ Cleared"
		_stats_mastery_pill_lbl.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
	else:
		_stats_mastery_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, UIStyle.WOOD_SUBTLE, 10, 2, 0, 10, 3))
		_stats_mastery_pill_lbl.text = "Not Cleared"
		_stats_mastery_pill_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)

	# Progress card
	if is_custom:
		_stats_progress_title.text = "Blind Random Streak"
		_stats_progress_right.text = "Instant-start mode"
		_stats_progress_right.add_theme_color_override("font_color", UIStyle.INK_MUTED)
		_stats_preset_steps.visible = false
		_stats_random_steps.visible = true
		_stats_rand_cur_lbl.text = "Current: %d" % r_cur
		_stats_rand_best_lbl.text = "Best: %d" % r_best
	else:
		_stats_progress_title.text = "Mastery Progress"
		_stats_preset_steps.visible = true
		_stats_random_steps.visible = false
		if gold_m:
			_stats_progress_right.text = "Gold Star Earned!"
			_stats_progress_right.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
		elif fast_streak > 0:
			_stats_progress_right.text = "Fast Streak: %d / %d (<=%dd)" % [fast_streak, GameConstants.GOLD_STAR_STREAK, GameConstants.STAR_MASTERY_MAX_DAYS]
			_stats_progress_right.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
		else:
			_stats_progress_right.text = "Gold: 2× <=%dd in a row" % GameConstants.STAR_MASTERY_MAX_DAYS
			_stats_progress_right.add_theme_color_override("font_color", UIStyle.INK_MUTED)

		var idle_sb := UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_SUBTLE, 10, 2, 0, 4, 2)
		# Step 1: Cleared
		if wins > 0:
			_stats_step_cleared.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#D4F3DF"), UIStyle.CASH_PILL_BORDER, 10, 2, 0, 4, 2))
			_stats_step_cleared_lbl.add_theme_color_override("font_color", UIStyle.CASH_PILL_INK)
			_stats_step_cleared_lbl.text = "✓ Cleared\nDone!"
		else:
			_stats_step_cleared.add_theme_stylebox_override("panel", idle_sb)
			_stats_step_cleared_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
			_stats_step_cleared_lbl.text = "✓ Cleared\n<=%dd" % GameConstants.MAX_DAYS
		# Step 2: Mastered
		if mast_m:
			_stats_step_mastered.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FDE8AE"), UIStyle.WOOD_BORDER, 10, 2, 0, 4, 2))
			_stats_step_mastered_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
			_stats_step_mastered_lbl.text = "★ Mastered\n%dd best" % fastest
		else:
			_stats_step_mastered.add_theme_stylebox_override("panel", idle_sb)
			_stats_step_mastered_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
			_stats_step_mastered_lbl.text = "★ Mastered\n<=%dd" % GameConstants.STAR_MASTERY_MAX_DAYS
		# Step 3: Gold Star
		if gold_m:
			_stats_step_gold.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFE899"), Color("#C88A00"), 10, 2, 2, 4, 2))
			_stats_step_gold_lbl.add_theme_color_override("font_color", UIStyle.POP_PILL_INK)
			_stats_step_gold_lbl.text = "★★ Gold\nEarned!"
		elif fast_streak > 0:
			_stats_step_gold.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFF6D6"), Color("#C88A00"), 10, 2, 0, 4, 2))
			_stats_step_gold_lbl.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
			_stats_step_gold_lbl.text = "★★ Gold\n%d/%d <=%dd" % [fast_streak, GameConstants.GOLD_STAR_STREAK, GameConstants.STAR_MASTERY_MAX_DAYS]
		else:
			_stats_step_gold.add_theme_stylebox_override("panel", idle_sb)
			_stats_step_gold_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
			_stats_step_gold_lbl.text = "★★ Gold\n0/%d <=%dd" % [GameConstants.GOLD_STAR_STREAK, GameConstants.STAR_MASTERY_MAX_DAYS]

	# KPI tiles
	var total_games := wins + losses
	if total_games > 0:
		var pct := int(round(float(wins) * 100.0 / float(total_games)))
		_stats_kpi_winrate_val.text = "%d%%" % pct
		_stats_kpi_winrate_val.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM if pct >= 50 else UIStyle.WOOD_DARK)
	else:
		_stats_kpi_winrate_val.text = "-"
		_stats_kpi_winrate_val.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_stats_kpi_winrate_sub.text = "%dW · %dL" % [wins, losses]

	if wins > 0 and fastest > 0:
		_stats_kpi_fastest_val.text = "%d %s" % [fastest, "day" if fastest == 1 else "days"]
		_stats_kpi_fastest_val.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
		_stats_kpi_fastest_sub.text = "★ Under %d days!" % (GameConstants.STAR_MASTERY_MAX_DAYS + 1) if fastest <= GameConstants.STAR_MASTERY_MAX_DAYS else "<=%dd for ★ Mastery" % GameConstants.STAR_MASTERY_MAX_DAYS
	else:
		_stats_kpi_fastest_val.text = "-"
		_stats_kpi_fastest_val.add_theme_color_override("font_color", UIStyle.INK_MUTED)
		_stats_kpi_fastest_sub.text = "<=%dd for ★ Mastery" % GameConstants.STAR_MASTERY_MAX_DAYS

	_stats_kpi_cur_streak_val.text = str(cur_streak)
	_stats_kpi_cur_streak_val.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM if cur_streak > 0 else UIStyle.WOOD_DARK)
	_stats_kpi_best_streak_val.text = str(best_streak)
	_stats_kpi_best_streak_val.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM if best_streak > 0 else UIStyle.WOOD_DARK)

	# Contextual footer tip
	if is_custom:
		_stats_footer_hint_lbl.text = "Custom wins track here, unlock Cat-alogue cats, and post to your code's leaderboard."
	elif gold_m:
		_stats_footer_hint_lbl.text = "Gold Star Mastered! Challenge the Fastest Clear or Win Streaks leaderboard."
	elif fast_streak >= 1:
		_stats_footer_hint_lbl.text = "1 fast clear in a row! Win in <=%d days next run to earn ★★ Gold Star!" % GameConstants.STAR_MASTERY_MAX_DAYS
	elif mast_m:
		_stats_footer_hint_lbl.text = "Mastered! Win twice in a row in <=%d days to earn ★★ Gold Star." % GameConstants.STAR_MASTERY_MAX_DAYS
	elif wins > 0:
		_stats_footer_hint_lbl.text = "Cleared! Beat this scenario in <=%d days to unlock ★ Mastery." % GameConstants.STAR_MASTERY_MAX_DAYS
	else:
		_stats_footer_hint_lbl.text = "Beat this scenario within %d days to earn ✓ Cleared and track streaks!" % GameConstants.MAX_DAYS


func get_scores(scenario_id):
	if scenario_id in scores:
		return scores[scenario_id]
	return []


func get_streak_scores(scenario_id):
	if scenario_id in streak_scores:
		return streak_scores[scenario_id]
	return []


func _ensure_leaderboard_loaded(scenario_id: int) -> void:
	if scenario_id == GameConstants.CUSTOM_SCENARIO_ID:
		return
	if scores.has(scenario_id):
		set_leaderboard(scenario_id)
		return
	set_leaderboard_loading()
	if not _scores_loading.get(scenario_id, false):
		_scores_loading[scenario_id] = true
		fetch_scores(scenario_id)


func fetch_scores(scenario_id):
	var bc = get_node_or_null("/root/BackendClient")
	var fetched_scores: Array = []
	var fetched_streaks: Array = []
	if bc != null and bc.has_method("fetch_preset_leaderboard_data"):
		var bundle: Dictionary = await bc.fetch_preset_leaderboard_data(scenario_id)
		fetched_scores = bundle.get("scores", [])
		fetched_streaks = bundle.get("streaks", [])
	elif bc != null and bc.has_method("fetch_preset_leaderboard"):
		fetched_scores = await bc.fetch_preset_leaderboard(scenario_id)
	if not is_instance_valid(self) or not is_inside_tree():
		return []
	_scores_loading.erase(scenario_id)
	scores[scenario_id] = fetched_scores
	streak_scores[scenario_id] = fetched_streaks
	if scenario_id == selected_scenario:
		set_leaderboard(scenario_id)
	return fetched_scores


func _render_custom_leaderboard(code: String) -> void:
	if _leaderboard_tab == LeaderboardTab.STREAKS:
		_populate_streak_leaderboard_tree(custom_streak_scores.get(code, []))
	else:
		_populate_leaderboard_tree(custom_scores.get(code, []))


func _ensure_custom_leaderboard_loaded(code: String) -> void:
	if code.is_empty():
		return
	if custom_scores.has(code):
		_render_custom_leaderboard(code)
		return
	set_leaderboard_loading()
	if not _custom_scores_loading.get(code, false):
		_custom_scores_loading[code] = true
		fetch_custom_scores(code)


func fetch_custom_scores(code: String):
	var bc = get_node_or_null("/root/BackendClient")
	var fetched_scores: Array = []
	var fetched_streaks: Array = []
	if bc != null and bc.has_method("fetch_custom_leaderboard_data"):
		var bundle: Dictionary = await bc.fetch_custom_leaderboard_data(code)
		fetched_scores = bundle.get("scores", [])
		fetched_streaks = bundle.get("streaks", [])
	elif bc != null and bc.has_method("fetch_custom_leaderboard"):
		fetched_scores = await bc.fetch_custom_leaderboard(code)
	if not is_instance_valid(self) or not is_inside_tree():
		return []
	_custom_scores_loading.erase(code)
	custom_scores[code] = fetched_scores
	custom_streak_scores[code] = fetched_streaks
	if selected_scenario == GameConstants.CUSTOM_SCENARIO_ID and selected_scenario_code == code:
		_render_custom_leaderboard(code)
	return fetched_scores


static func _format_short_date(ts_ms: float) -> String:
	if ts_ms <= 0.0:
		return ""
	var dt: Dictionary = Time.get_datetime_dict_from_unix_time(int(ts_ms / 1000.0))
	var m_idx: int = clampi(int(dt.get("month", 1)) - 1, 0, 11)
	var d: int = int(dt.get("day", 1))
	var yr: int = int(dt.get("year", 0))
	var cur_yr: int = int(Time.get_datetime_dict_from_system().get("year", yr))
	if yr > 0 and cur_yr > 0 and yr != cur_yr:
		return "%s '%02d" % [SHORT_MONTHS[m_idx], yr % 100]
	return "%s %d" % [SHORT_MONTHS[m_idx], d]


func _init_leaderboard_columns(leaderboard: Tree, value_title: String = "") -> TreeItem:
	leaderboard.clear()
	leaderboard.columns = 4
	leaderboard.set_column_expand(0, false)
	leaderboard.set_column_expand(1, true)
	leaderboard.set_column_expand(2, false)
	leaderboard.set_column_expand(3, false)
	leaderboard.set_column_custom_minimum_width(0, 68)
	leaderboard.set_column_custom_minimum_width(2, 152)
	leaderboard.set_column_custom_minimum_width(3, 108)
	leaderboard.set_column_title(0, "#")
	leaderboard.set_column_title(1, "Player")
	var col2_title = value_title
	if col2_title.is_empty():
		col2_title = "Best Streak" if _leaderboard_tab == LeaderboardTab.STREAKS else "Fastest Clear"
	leaderboard.set_column_title(2, col2_title)
	leaderboard.set_column_title(3, "Date")
	var root_item = leaderboard.create_item()
	leaderboard.hide_root = true
	return root_item


func _set_lb_overlay_message(msg: String) -> void:
	if not is_instance_valid(_lb_empty_overlay):
		return
	var lb_tree: Tree = $Leaderboard/Tree
	_lb_empty_overlay.visible = (not msg.is_empty()) and lb_tree.visible
	_lb_empty_overlay.text = msg
	if lb_tree.visible:
		_lb_empty_overlay.position = Vector2(32, lb_tree.position.y + 84.0)
		_lb_empty_overlay.size = Vector2(544, maxf(120.0, lb_tree.size.y - 110.0))


func set_leaderboard_loading() -> void:
	var leaderboard: Tree = $Leaderboard/Tree
	_init_leaderboard_columns(leaderboard)
	_set_lb_overlay_message("Loading win streaks..." if _leaderboard_tab == LeaderboardTab.STREAKS else "Loading scores...")


func _apply_leaderboard_row_style(row: TreeItem, rank: int, player_name: String) -> void:
	row.set_text(0, "#%d" % rank)
	row.set_text_alignment(0, HORIZONTAL_ALIGNMENT_CENTER)
	match rank:
		1:
			row.set_custom_color(0, Color("#B87A00"))
		2:
			row.set_custom_color(0, Color("#607080"))
		3:
			row.set_custom_color(0, Color("#A65B2A"))
		_:
			row.set_custom_color(0, UIStyle.INK_MUTED)

	var local_user := str(SaveManager.get_username()).strip_edges()
	var is_self := (not local_user.is_empty()) and (player_name.strip_edges().to_lower() == local_user.to_lower())
	if is_self:
		var display_self := player_name
		if display_self.length() > 11:
			display_self = display_self.substr(0, 9).strip_edges() + "..."
		row.set_text(1, "%s (You)" % display_self)
		row.set_tooltip_text(1, "%s (You)" % player_name)
	else:
		row.set_text(1, player_name)
		row.set_tooltip_text(1, player_name)
	row.set_text_alignment(2, HORIZONTAL_ALIGNMENT_RIGHT)
	row.set_text_alignment(3, HORIZONTAL_ALIGNMENT_RIGHT)
	row.set_custom_color(3, UIStyle.INK_MUTED)

	if is_self:
		var self_bg := Color(0.96, 0.77, 0.26, 0.26)
		for col in range(4):
			row.set_custom_bg_color(col, self_bg)
		row.set_custom_color(1, UIStyle.WOOD_DARK)
	elif rank % 2 == 0:
		var alt_bg := Color(0.48, 0.29, 0.16, 0.05)
		for col in range(4):
			row.set_custom_bg_color(col, alt_bg)


func _populate_leaderboard_tree(highscores: Array) -> void:
	var leaderboard: Tree = $Leaderboard/Tree
	var root_item = _init_leaderboard_columns(leaderboard, "Fastest Clear")

	if highscores.is_empty():
		_set_lb_overlay_message("No scores yet - be the first to clear!")
		return
	_set_lb_overlay_message("")

	var rank := 1
	for score in highscores:
		var row = leaderboard.create_item(root_item)
		var pname := str(score.get("player_name", ""))
		_apply_leaderboard_row_style(row, rank, pname)
		var clear_days: int = int(score.get("days_played", 0))
		if clear_days <= 0:
			clear_days = GameConstants.MAX_DAYS - int(score.get("days_left", score.get("score", 0)))
		row.set_text(2, "%d %s" % [clear_days, "day" if clear_days == 1 else "days"])
		row.set_custom_color(2, UIStyle.POP_TEXT_ON_CREAM if clear_days <= GameConstants.STAR_MASTERY_MAX_DAYS else UIStyle.INK_DARK)
		var ts = float(score.get("timestamp", 0))
		row.set_text(3, _format_short_date(ts))
		rank += 1


func _populate_streak_leaderboard_tree(streaks: Array) -> void:
	var leaderboard: Tree = $Leaderboard/Tree
	var root_item = _init_leaderboard_columns(leaderboard, "Best Streak")

	if streaks.is_empty():
		_set_lb_overlay_message("No win streaks yet - be the first!")
		return
	_set_lb_overlay_message("")

	var rank := 1
	for entry in streaks:
		var row = leaderboard.create_item(root_item)
		var pname := str(entry.get("player_name", ""))
		_apply_leaderboard_row_style(row, rank, pname)
		var best_streak: int = int(entry.get("best_streak", 0))
		row.set_text(2, "%d %s" % [best_streak, "win" if best_streak == 1 else "wins"])
		row.set_custom_color(2, UIStyle.CASH_TEXT_ON_CREAM if best_streak >= 3 else UIStyle.INK_DARK)
		var ts = float(entry.get("timestamp", 0))
		row.set_text(3, _format_short_date(ts))
		rank += 1


func set_leaderboard(scenario_id):
	if _leaderboard_tab == LeaderboardTab.STREAKS:
		_populate_streak_leaderboard_tree(get_streak_scores(scenario_id))
	else:
		_populate_leaderboard_tree(get_scores(scenario_id))


const SHORT_CODE_ALPHABET := "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"


static func encode_short_bitmask(bitmask: int) -> String:
	if bitmask <= 0:
		return ""
	var n: int = bitmask
	var chars: Array[String] = []
	while n > 0:
		chars.append(SHORT_CODE_ALPHABET[n % 36])
		n = n / 36
	chars.reverse()
	var raw = "".join(chars)
	if raw.length() > 4:
		var split_idx = raw.length() / 2
		return raw.substr(0, split_idx) + "-" + raw.substr(split_idx)
	return raw


static func decode_short_bitmask(code: String) -> int:
	var clean = code.strip_edges().to_upper().replace("-", "").replace(" ", "")
	if clean.is_empty() or clean.length() > 12:
		return -1
	var result: int = 0
	for i in range(clean.length()):
		var idx = SHORT_CODE_ALPHABET.find(clean[i])
		if idx == -1:
			return -1
		result = result * 36 + idx
	return result


func get_cat_hash(cat_selected: Array[Cat]) -> String:
	var bitmask: int = 0
	for cat in cat_selected:
		for i in range(len(all_cats)):
			if _get_filepath(all_cats[i]) == cat.resource_path:
				bitmask |= (1 << i)
				break
	return encode_short_bitmask(bitmask)


func get_cats_from_code(code):
	var trimmed = str(code).strip_edges()
	if trimmed.is_empty():
		_set_code_feedback("Paste any friend's share code to load their exact cat pool.", false, false)
		return
	var bitmask: int = -1
	# Support legacy Godot variant_to_base64 codes (always begin with "AgA")
	if trimmed.begins_with("AgA") and trimmed.length() >= 12:
		var decoded = Marshalls.base64_to_variant(trimmed)
		if decoded is int:
			bitmask = decoded
	else:
		bitmask = decode_short_bitmask(trimmed)
	if bitmask <= 0:
		_set_code_feedback("Invalid level code - check letters & numbers (A-Z, 0-9).", true, false)
		return

	var selected_cats: Array[String] = []
	for i in range(all_cats.size()):
		if (bitmask >> i) & 1:
			selected_cats.append(all_cats[i])
	if selected_cats.is_empty():
		_set_code_feedback("Invalid level code - no matching cats found.", true, false)
		return

	var canonical = encode_short_bitmask(bitmask)
	selected_is_random = false
	if selected_scenario == GameConstants.CUSTOM_SCENARIO_ID:
		custom_cat_keys = selected_cats.duplicate()
		if is_instance_valid(custom_picker):
			custom_picker.set_selected_keys(custom_cat_keys)
		var valid = is_custom_selection_valid()
		selected_scenario_code = canonical if valid else ""
		if is_instance_valid(custom_picker):
			custom_picker.set_share_code(selected_scenario_code)
		load_cat_list(selected_cats)
		if selected_cats.size() > MAX_VISIBLE_PREVIEW_CATS:
			_set_code_feedback("Code has %d cats (showing first %d) - edit pool to 12 Normal + 1–2 ★." % [selected_cats.size(), MAX_VISIBLE_PREVIEW_CATS], true, false)
		elif valid:
			if is_instance_valid(_cat_code_edit):
				_syncing_code_text = true
				_cat_code_edit.text = canonical
				_syncing_code_text = false
			_set_code_feedback("Loaded %d cats! Ready to play." % selected_cats.size(), false, true)
		else:
			var c := _get_custom_counts()
			_set_code_feedback("Incomplete code (%d/12 Normal, %d ★) - finish picking cats." % [int(c["normal"]), int(c["star"])], false, false)
		_update_custom_controls_state()
		return
	selected_scenario_code = canonical
	load_cat_list(selected_cats)


func get_scenario_id_for_list_index(index: int) -> int:
	if index >= 0 and index < GameConstants.SCENARIO_LIST_IDS.size():
		return GameConstants.SCENARIO_LIST_IDS[index]
	return index


func get_list_index_for_scenario_id(scenario_id: int) -> int:
	return GameConstants.SCENARIO_LIST_IDS.find(scenario_id)


func _on_scenario_list_item_selected(index: int) -> void:
	selected_is_random = false
	var scenario_id = get_scenario_id_for_list_index(index)
	load_scenario(scenario_id)
	set_stats(SaveManager.get_stats_for_scenario(scenario_id))
	if scenario_id != GameConstants.CUSTOM_SCENARIO_ID:
		_ensure_leaderboard_loaded(scenario_id)


func _on_button_pressed() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	if selected_scenario == GameConstants.CUSTOM_SCENARIO_ID and not is_custom_selection_valid():
		return
	emit_signal("start_game", cats_out)


func _on_text_edit_text_changed(_new_text: String = "") -> void:
	if _syncing_code_text:
		return
	if is_instance_valid(_cat_code_edit):
		var trimmed = _cat_code_edit.text.strip_edges()
		if trimmed.is_empty():
			_code_has_error = false
			_set_code_feedback("Paste any friend's share code to load their exact cat pool.", false, false)
			if selected_scenario == GameConstants.CUSTOM_SCENARIO_ID and not custom_cat_keys.is_empty():
				custom_cat_keys.clear()
				selected_is_random = false
				selected_scenario_code = ""
				if is_instance_valid(custom_picker):
					custom_picker.set_selected_keys(custom_cat_keys)
					custom_picker.set_share_code("")
				set_cats_available([])
				_update_custom_controls_state()
			return
		get_cats_from_code(trimmed)


func _on_text_edit_text_set(_new_text: String = "") -> void:
	if _syncing_code_text:
		return
	if is_instance_valid(_cat_code_edit):
		get_cats_from_code(_cat_code_edit.text)
