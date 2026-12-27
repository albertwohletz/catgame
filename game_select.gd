extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const CustomScenarioPicker = preload("res://custom_scenario_picker.gd")
const ProfileModal = preload("res://profile_modal.gd")
const CatInHouseScript = preload("res://cat_in_house.gd")

var CATS_DIRECTORY = "res://cats/"
@export var cats_out : Array[Cat]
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
var _cat_code_edit: TextEdit = null
var _paste_code_btn: Button = null
var _custom_actions_bar: Control = null
var _custom_edit_btn: Button = null
var _custom_play_random_btn: Button = null
var _custom_clear_btn: Button = null
enum LeaderboardTab { FASTEST = 0, STREAKS = 1 }

var _leaderboard_tab: int = LeaderboardTab.FASTEST
var _lb_tabs_container: Control = null
var _lb_fastest_tab_btn: Button = null
var _lb_streaks_tab_btn: Button = null
var _copy_code_btn: Button = null
var _mute_btn: Button = null
var _how_to_play_btn: Button = null
var _how_to_play_modal: Control = null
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
var meowable = true
var _user_interacted = false

signal start_game(cats)
		
var scenario_map = {
	# Act I: Increasing Cat Complexity (1 -> 5)
	0: ["chef_cat", "fortune_cat", "thief_cat", "clown_cat", "cookie_cat", "quiet_cat", "police_cat", "amogus_cat", "fisher_cat", "catjam", "popcorn_cat", "love_cat", "party_cat"],
	3: ["pirate_cat", "princess_donut", "thief_cat", "stonk_cat", "chef_cat", "spy_cat", "police_cat", "laser_pointer_cat", "headphone_cat", "stretch_cat", "bug_catcher", "party_cat", "ghostbuster_cat"],
	1: ["bongo_cat", "maracas_cat", "rave_cat", "dj_cat", "super_saiyan_cat", "coder_cat", "knife_cat", "spock_cat", "popcorn_cat", "stretch_cat", "headphone_cat", "alien_cat", "box_cat"],
	2: ["shrodinger_cat", "quiet_cat", "photographer_cat", "coffee_cat", "cookie_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat", "dj_cat", "maracas_cat", "nyan_cat", "hero_cat"],
	7: ["copy_cat", "fisher_cat", "police_cat", "quiet_cat", "coffee_cat", "photographer_cat", "shrodinger_cat", "trampoline_cat", "dj_cat", "witch_cat", "pokemaster_cat", "kirby_cat", "cowboy_cat"],
	# Act II: Increasing Combo-Assembly Difficulty (6 -> 10)
	4: ["copy_cat", "tnr_cat", "pokemaster_cat", "trampoline_cat", "bongo_cat", "catjam", "super_saiyan_cat", "knife_cat", "amogus_cat", "fortune_cat", "king_cat", "astronaut_cat", "kirby_cat"],
	9: ["tnr_cat", "trampoline_cat", "popcorn_cat", "stretch_cat", "clown_cat", "love_cat", "king_cat", "spock_cat", "pirate_cat", "quiet_cat", "pokemaster_cat", "alien_cat", "cowboy_cat"],
	10: ["pirate_cat", "princess_donut", "stonk_cat", "thief_cat", "chef_cat", "clown_cat", "catjam", "tnr_cat", "copy_cat", "laser_pointer_cat", "headphone_cat", "meowth", "ghostbuster_cat"],
	8: ["bongo_cat", "amogus_cat", "bug_catcher", "cookie_cat", "copy_cat", "coder_cat", "therapist_cat", "maracas_cat", "rave_cat", "knife_cat", "dj_cat", "nyan_cat", "party_cat"],
	11: ["tnr_cat", "copy_cat", "princess_donut", "pirate_cat", "coffee_cat", "photographer_cat", "witch_cat", "maracas_cat", "super_saiyan_cat", "bug_catcher", "fisher_cat", "stretch_cat", "cowboy_cat", "meowth"],
}
var _legacy_star_cats : Array[String] = ["cowboy_cat", "box_cat", "meowth", "ghostbuster_cat", "astronaut_cat", "nyan_cat", "hero_cat", "alien_cat", "party_cat"]
var star_cats : Array[String] = ["cowboy_cat", "box_cat", "meowth", "ghostbuster_cat", "astronaut_cat", "nyan_cat", "hero_cat", "alien_cat", "party_cat", "kirby_cat"]

var _legacy_basic_cats : Array[String] = ["chef_cat", "fortune_cat", "thief_cat", "clown_cat", "bongo_cat", "cookie_cat", "quiet_cat", "police_cat", 
	"amogus_cat", "fisher_cat", "catjam", "love_cat", "laser_pointer_cat", "stretch_cat", "spock_cat", "popcorn_cat", 
	"maracas_cat", "headphone_cat", "coder_cat", "spy_cat", "rave_cat", "knife_cat", "super_saiyan_cat", "photographer_cat", 
	"coffee_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat", "dj_cat", 
	"trampoline_cat", "bug_catcher", "shrodinger_cat"]

var basic_cats : Array[String] = ["chef_cat", "fortune_cat", "thief_cat", "clown_cat", "bongo_cat", "cookie_cat", "quiet_cat", "police_cat", 
	"amogus_cat", "fisher_cat", "catjam", "love_cat", "laser_pointer_cat", "stretch_cat", "spock_cat", "popcorn_cat", 
	"maracas_cat", "headphone_cat", "coder_cat", "spy_cat", "rave_cat", "knife_cat", "super_saiyan_cat", "photographer_cat", 
	"coffee_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat", "dj_cat", 
	"trampoline_cat", "bug_catcher", "shrodinger_cat", "stonk_cat", "pokemaster_cat", "copy_cat", "tnr_cat", "pirate_cat", "princess_donut"]

# Append newly enabled cats at the end so existing share-code bitmasks remain backwards-compatible.
var all_cats = _legacy_basic_cats + _legacy_star_cats + ["kirby_cat", "stonk_cat", "pokemaster_cat", "copy_cat", "tnr_cat", "pirate_cat", "princess_donut"]

var cat_resources = {
}

var scores = {}
var streak_scores = {}
var _scores_loading: Dictionary = {}
var custom_scores: Dictionary = {}
var custom_streak_scores: Dictionary = {}
var _custom_scores_loading: Dictionary = {}

func _get_filepath(filename):
	return CATS_DIRECTORY.path_join(filename + '.tres')

func _load_cats_in_background():
	print("loading cats in background")
	var dir = DirAccess.open(CATS_DIRECTORY)
	dir.list_dir_begin() # Initialize listing
	var file_name = dir.get_next()
	while file_name != "":
		# Skip directories, only process files
		if not dir.current_is_dir():
			if file_name.ends_with(".tres"):
				var cat_key = file_name.get_basename() # Get filename without ".tres"
				var full_path = _get_filepath(cat_key)
				ResourceLoader.load_threaded_request(full_path)
				print("loading==", full_path)
		file_name = dir.get_next()

func _input(event: InputEvent) -> void:
	if not _user_interacted and (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey):
		if event.is_pressed():
			_user_interacted = true
	if event.is_action_pressed("cancel"):
		if is_instance_valid(profile_modal) and profile_modal.visible:
			profile_modal.close_profile()
			get_viewport().set_input_as_handled()
		elif is_instance_valid(_how_to_play_modal) and _how_to_play_modal.visible:
			_how_to_play_modal.visible = false
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if _user_interacted and meowable and SaveManager.get_meow_freq() > 0.0:
		meowable = false
		$MeowPlayer.play_random_meow()
		var delay = maxf(1.2, SaveManager.get_meow_delay())
		var tempTimer = get_tree().create_timer(delay)
		tempTimer.timeout.connect(func():
			meowable = true
		)

func _apply_theme() -> void:
	# Top header
	if has_node("HeaderTitle"):
		$HeaderTitle.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		$HeaderTitle.add_theme_color_override("font_outline_color", Color(1, 0.97, 0.90, 0.85))
		$HeaderTitle.add_theme_constant_override("outline_size", 4)
	if has_node("HeaderSubtitle"):
		$HeaderSubtitle.add_theme_color_override("font_color", UIStyle.INK_MUTED)

	# Cozy cream wooden-framed cards
	for card_name in ["CatsCard", "ScenarioCard", "YourStats", "Leaderboard"]:
		var card = get_node_or_null(card_name)
		if card is Panel:
			card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 20, 4, 8, 16, 12))

	# ScenarioList styling
	var sl: ItemList = $ScenarioList
	sl.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	sl.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var selected_sb = StyleBoxFlat.new()
	selected_sb.bg_color = UIStyle.POP_COLOR
	selected_sb.border_color = UIStyle.WOOD_BORDER
	selected_sb.set_border_width_all(2)
	selected_sb.set_corner_radius_all(12)
	selected_sb.content_margin_left = 14
	selected_sb.content_margin_right = 14
	selected_sb.content_margin_top = 3
	selected_sb.content_margin_bottom = 3
	sl.add_theme_stylebox_override("selected", selected_sb)
	sl.add_theme_stylebox_override("selected_focus", selected_sb)
	sl.add_theme_stylebox_override("hovered_selected", selected_sb)
	sl.add_theme_stylebox_override("hovered_selected_focus", selected_sb)
	sl.add_theme_stylebox_override("cursor", StyleBoxEmpty.new())
	sl.add_theme_stylebox_override("cursor_unfocused", StyleBoxEmpty.new())
	var hover_sb = StyleBoxFlat.new()
	hover_sb.bg_color = UIStyle.CREAM_BG_ALT
	hover_sb.set_corner_radius_all(12)
	hover_sb.content_margin_left = 14
	hover_sb.content_margin_right = 14
	hover_sb.content_margin_top = 3
	hover_sb.content_margin_bottom = 3
	sl.add_theme_stylebox_override("hovered", hover_sb)
	sl.add_theme_color_override("font_color", UIStyle.INK_DARK)
	sl.add_theme_color_override("font_hovered_color", UIStyle.WOOD_DARK)
	sl.add_theme_color_override("font_selected_color", UIStyle.WOOD_DARK)
	sl.add_theme_color_override("font_hovered_selected_color", UIStyle.WOOD_DARK)
	sl.add_theme_color_override("guide_color", Color(0.48, 0.29, 0.16, 0.15))
	sl.add_theme_constant_override("v_separation", 3)
	sl.add_theme_font_size_override("font_size", 23)
	var font = UIStyle.get_font()
	if font:
		sl.add_theme_font_override("font", font)

	# Share code box (lives in LevelCodeCard so it never overlaps ScenarioList)
	var code_edit: TextEdit = $ScenarioCard/CatCode
	var code_sb = UIStyle.make_panel_style(Color.WHITE, UIStyle.WOOD_BORDER, 10, 2, 0, 10, 8)
	code_edit.add_theme_stylebox_override("normal", code_sb)
	code_edit.add_theme_stylebox_override("focus", UIStyle.make_panel_style(Color.WHITE, UIStyle.POP_TEXT_ON_CREAM, 10, 3, 0, 10, 8))
	code_edit.add_theme_color_override("font_color", UIStyle.INK_DARK)
	code_edit.add_theme_color_override("font_placeholder_color", UIStyle.INK_MUTED)
	code_edit.add_theme_color_override("caret_color", UIStyle.WOOD_DARK)

	# Primary Start Scenario button
	UIStyle.style_button($Button, "green", 44, 22)

	# Top-right toolbar (How to Play, Profile button, Mute) on Scenario Select
	if has_node("HeaderSubtitle"):
		$HeaderSubtitle.offset_left = 292.0
		$HeaderSubtitle.offset_right = 760.0
		$HeaderSubtitle.add_theme_font_size_override("font_size", 22)

	# Give CatsAvailable real 180x176 cell hitboxes while preserving the exact 252x194 grid stride
	if has_node("CatsAvailable"):
		$CatsAvailable.add_theme_constant_override("h_separation", 72)
		$CatsAvailable.add_theme_constant_override("v_separation", 18)

	_how_to_play_btn = Button.new()
	_how_to_play_btn.name = "HowToPlayButton"
	_how_to_play_btn.text = "? How to Play"
	_how_to_play_btn.position = Vector2(1414, 18)
	_how_to_play_btn.size = Vector2(204, 52)
	_how_to_play_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_how_to_play_btn, "cream", 22, 16)
	_how_to_play_btn.pressed.connect(open_how_to_play)
	add_child(_how_to_play_btn)

	_profile_btn = Button.new()
	_profile_btn.name = "ProfileButton"
	_profile_btn.text = "★ Profile"
	_profile_btn.position = Vector2(1632, 18)
	_profile_btn.size = Vector2(190, 52)
	_profile_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_profile_btn, "amber", 22, 16)
	_profile_btn.pressed.connect(open_profile)
	add_child(_profile_btn)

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
	UIStyle.style_button(_mute_btn, "icon_cream", 0, 28)
	_mute_btn.add_theme_color_override("icon_normal_color", UIStyle.WOOD_DARK)
	_mute_btn.add_theme_color_override("icon_hover_color", UIStyle.WOOD_BORDER)
	_mute_btn.add_theme_color_override("icon_pressed_color", UIStyle.NOISE_COLOR)
	_mute_btn.position = Vector2(1836, 16)
	_mute_btn.size = Vector2(56, 56)
	_mute_btn.toggled.connect(func(pressed: bool):
		SaveManager.set_audio_muted(pressed)
		_mute_btn.icon = tex_off if pressed else tex_on
	)
	add_child(_mute_btn)

	# Leaderboard Tree styling
	var lb: Tree = $Leaderboard/Tree
	lb.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, Color(0.48, 0.29, 0.16, 0.35), 12, 2, 0, 6, 6))
	lb.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var title_sb = StyleBoxFlat.new()
	title_sb.bg_color = UIStyle.WOOD_BORDER
	title_sb.set_corner_radius_all(8)
	title_sb.content_margin_left = 10
	title_sb.content_margin_right = 10
	title_sb.content_margin_top = 6
	title_sb.content_margin_bottom = 6
	lb.add_theme_stylebox_override("title_button_normal", title_sb)
	lb.add_theme_stylebox_override("title_button_hover", title_sb)
	lb.add_theme_stylebox_override("title_button_pressed", title_sb)
	var row_sel = StyleBoxFlat.new()
	row_sel.bg_color = Color(0.96, 0.77, 0.26, 0.35)
	row_sel.set_corner_radius_all(6)
	var row_hover = StyleBoxFlat.new()
	row_hover.bg_color = Color(0.96, 0.77, 0.26, 0.16)
	row_hover.set_corner_radius_all(6)
	lb.add_theme_stylebox_override("selected", row_sel)
	lb.add_theme_stylebox_override("selected_focus", row_sel)
	lb.add_theme_stylebox_override("hovered", row_hover)
	lb.add_theme_stylebox_override("hovered_dimmed", row_hover)
	lb.add_theme_stylebox_override("cursor", StyleBoxEmpty.new())
	lb.add_theme_stylebox_override("cursor_unfocused", StyleBoxEmpty.new())
	lb.add_theme_color_override("title_button_color", UIStyle.CREAM_BG)
	lb.add_theme_color_override("font_color", UIStyle.INK_DARK)
	lb.add_theme_color_override("font_hovered_color", UIStyle.WOOD_DARK)
	lb.add_theme_color_override("font_hovered_dimmed_color", UIStyle.WOOD_DARK)
	lb.add_theme_color_override("font_selected_color", UIStyle.WOOD_DARK)
	lb.add_theme_color_override("guide_color", Color(0.48, 0.29, 0.16, 0.14))
	lb.add_theme_font_size_override("font_size", 22)
	lb.add_theme_font_size_override("title_button_font_size", 22)
	if font:
		lb.add_theme_font_override("font", font)
		lb.add_theme_font_override("title_button_font", font)

	_setup_leaderboard_tabs()
	_setup_scenario_header_badges()

func _style_header_badge_button(btn: Button, text_color: Color, border_color: Color, bg_color: Color = UIStyle.CREAM_BG_ALT, hover_bg: Color = Color("#FFF0CC")) -> void:
	var normal_sb = UIStyle.make_panel_style(bg_color, border_color, 12, 2, 0, 8, 4)
	var hover_sb = UIStyle.make_panel_style(hover_bg, border_color, 12, 2, 2, 8, 4)
	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", hover_sb)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", text_color)
	btn.add_theme_color_override("font_pressed_color", text_color)
	btn.add_theme_color_override("font_focus_color", text_color)
	btn.add_theme_font_size_override("font_size", 19)
	var font = UIStyle.get_font()
	if font:
		btn.add_theme_font_override("font", font)

static func _point_to_seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq <= 0.00001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func _create_gold_star_icon(sz: int = 24) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(float(sz) * 0.5, float(sz) * 0.53)
	var outer_r := float(sz) * 0.405
	var inner_r := float(sz) * 0.175
	var outline_w := 1.75
	var verts: Array[Vector2] = []
	for i in range(10):
		var ang := -PI * 0.5 + float(i) * (PI / 5.0)
		var rad := outer_r if (i % 2 == 0) else inner_r
		verts.append(center + Vector2(cos(ang) * rad, sin(ang) * rad))

	var gold_top := Color("#FFF380")
	var gold_mid := Color("#FFD42A")
	var gold_bot := Color("#E59500")
	var outline_col := Color("#5C3200")
	var samples := 3
	var inv_samples := 1.0 / float(samples)
	var inv_total := 1.0 / float(samples * samples)

	for y in range(sz):
		for x in range(sz):
			var r_acc := 0.0
			var g_acc := 0.0
			var b_acc := 0.0
			var a_acc := 0.0
			for sy in range(samples):
				for sx in range(samples):
					var p := Vector2(float(x) + (float(sx) + 0.5) * inv_samples, float(y) + (float(sy) + 0.5) * inv_samples)
					var inside := false
					var min_d := 999.0
					var j := 9
					for i in range(10):
						var vi := verts[i]
						var vj := verts[j]
						if ((vi.y > p.y) != (vj.y > p.y)) and (p.x < (vj.x - vi.x) * (p.y - vi.y) / (vj.y - vi.y) + vi.x):
							inside = not inside
						var d := _point_to_seg_dist(p, vj, vi)
						if d < min_d:
							min_d = d
						j = i
					var col := Color(0, 0, 0, 0)
					if inside:
						var gy := clampf((p.y - (center.y - outer_r)) / (outer_r * 1.85), 0.0, 1.0)
						col = gold_top.lerp(gold_mid, gy * 2.0) if gy < 0.5 else gold_mid.lerp(gold_bot, (gy - 0.5) * 2.0)
					elif min_d <= outline_w:
						col = outline_col
					r_acc += col.r * col.a
					g_acc += col.g * col.a
					b_acc += col.b * col.a
					a_acc += col.a
			var out_a := a_acc * inv_total
			if out_a > 0.004:
				img.set_pixel(x, y, Color(r_acc / a_acc, g_acc / a_acc, b_acc / a_acc, out_a))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)

func _setup_scenario_header_badges() -> void:
	if is_instance_valid(_cleared_badge_btn):
		return
	if _gold_star_icon == null:
		_gold_star_icon = _create_gold_star_icon(24)

	if has_node("ScenarioCard/ScenarioHeader"):
		$ScenarioCard/ScenarioHeader.text = "Scenarios"
		$ScenarioCard/ScenarioHeader.offset_top = 8.0
		$ScenarioCard/ScenarioHeader.offset_bottom = 46.0
		$ScenarioCard/ScenarioHeader.offset_right = 186.0
		$ScenarioCard/ScenarioHeader.add_theme_font_size_override("font_size", 30)

	var cleared_tip = "[b][color=%s]✓ Cleared:[/color][/b] Win a scenario within %d days." % [UIStyle.CASH_HEX_ON_CREAM, GameConstants.MAX_DAYS]
	var mastered_tip = "[b][color=#4A2C1A]★ Mastered:[/color][/b] Cleared in %d days or fewer (%d+ days left)." % [
		GameConstants.STAR_MASTERY_MAX_DAYS,
		GameConstants.MAX_DAYS - GameConstants.STAR_MASTERY_MAX_DAYS,
	]
	var gold_tip = "[b][color=%s]★ Gold Star:[/color][/b] Beat a scenario twice in a row in %d days or fewer." % [
		UIStyle.POP_HEX_ON_CREAM,
		GameConstants.STAR_MASTERY_MAX_DAYS,
	]

	_cleared_badge_btn = Button.new()
	_cleared_badge_btn.name = "ClearedBadge"
	_cleared_badge_btn.text = "(0 / %d ✓)" % GameConstants.PRESET_SCENARIO_IDS.size()
	_cleared_badge_btn.focus_mode = Control.FOCUS_NONE
	_cleared_badge_btn.mouse_default_cursor_shape = Control.CURSOR_HELP
	_cleared_badge_btn.position = Vector2(192, 10)
	_cleared_badge_btn.size = Vector2(148, 34)
	_style_header_badge_button(_cleared_badge_btn, UIStyle.CASH_TEXT_ON_CREAM, Color(0.18, 0.52, 0.30, 0.55))
	_cleared_badge_btn.mouse_entered.connect(func(): _show_scenario_badge_tooltip("cleared_header", cleared_tip, _cleared_badge_btn.global_position))
	_cleared_badge_btn.mouse_exited.connect(func(): _hide_scenario_badge_tooltip("cleared_header"))
	_cleared_badge_btn.pressed.connect(func():
		if _badge_tooltip_key == "cleared_header" and is_instance_valid(_scenario_badge_tooltip) and _scenario_badge_tooltip.visible:
			_hide_scenario_badge_tooltip("cleared_header")
		else:
			_show_scenario_badge_tooltip("cleared_header", cleared_tip, _cleared_badge_btn.global_position)
	)
	$ScenarioCard.add_child(_cleared_badge_btn)

	_mastered_badge_btn = Button.new()
	_mastered_badge_btn.name = "MasteredBadge"
	_mastered_badge_btn.text = "(0 / %d ★)" % GameConstants.PRESET_SCENARIO_IDS.size()
	_mastered_badge_btn.focus_mode = Control.FOCUS_NONE
	_mastered_badge_btn.mouse_default_cursor_shape = Control.CURSOR_HELP
	_mastered_badge_btn.position = Vector2(348, 10)
	_mastered_badge_btn.size = Vector2(148, 34)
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

	_gold_mastered_badge_btn = Button.new()
	_gold_mastered_badge_btn.name = "GoldMasteredBadge"
	_gold_mastered_badge_btn.text = ""
	_gold_mastered_badge_btn.focus_mode = Control.FOCUS_NONE
	_gold_mastered_badge_btn.mouse_default_cursor_shape = Control.CURSOR_HELP
	_gold_mastered_badge_btn.position = Vector2(504, 10)
	_gold_mastered_badge_btn.size = Vector2(158, 34)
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

	_gold_mastered_badge_rtl = RichTextLabel.new()
	_gold_mastered_badge_rtl.name = "GoldBadgeLabel"
	_gold_mastered_badge_rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gold_mastered_badge_rtl.bbcode_enabled = true
	_gold_mastered_badge_rtl.scroll_active = false
	_gold_mastered_badge_rtl.position = Vector2(0, 4)
	_gold_mastered_badge_rtl.size = Vector2(158, 28)
	_gold_mastered_badge_rtl.add_theme_font_size_override("normal_font_size", 19)
	var badge_font = UIStyle.get_font()
	if badge_font:
		_gold_mastered_badge_rtl.add_theme_font_override("normal_font", badge_font)
	_gold_mastered_badge_btn.add_child(_gold_mastered_badge_rtl)

	_scenario_badge_tooltip = RichTextLabel.new()
	_scenario_badge_tooltip.name = "ScenarioBadgeTooltip"
	_scenario_badge_tooltip.visible = false
	_scenario_badge_tooltip.top_level = true
	_scenario_badge_tooltip.z_index = 2500
	_scenario_badge_tooltip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scenario_badge_tooltip.bbcode_enabled = true
	_scenario_badge_tooltip.scroll_active = false
	_scenario_badge_tooltip.fit_content = true
	_scenario_badge_tooltip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scenario_badge_tooltip.size = Vector2(400, 0)
	_scenario_badge_tooltip.add_theme_stylebox_override("normal", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 14, 3, 8, 14, 10))
	_scenario_badge_tooltip.add_theme_color_override("default_color", UIStyle.INK_DARK)
	_scenario_badge_tooltip.add_theme_font_size_override("normal_font_size", 20)
	_scenario_badge_tooltip.add_theme_font_size_override("bold_font_size", 20)
	var font = UIStyle.get_font()
	if font:
		_scenario_badge_tooltip.add_theme_font_override("normal_font", font)
		_scenario_badge_tooltip.add_theme_font_override("bold_font", font)
	add_child(_scenario_badge_tooltip)

	var sl: ItemList = $ScenarioList
	sl.icon_scale = 1.0
	sl.add_theme_constant_override("h_separation", 6)
	if not sl.gui_input.is_connected(_on_scenario_list_gui_input):
		sl.gui_input.connect(_on_scenario_list_gui_input)
	if not sl.mouse_exited.is_connected(_on_scenario_list_mouse_exited):
		sl.mouse_exited.connect(_on_scenario_list_mouse_exited)

func _show_scenario_badge_tooltip(key: String, bbcode_text: String, anchor_global: Vector2) -> void:
	if not is_instance_valid(_scenario_badge_tooltip):
		return
	_badge_tooltip_key = key
	var tip_w: float = 390.0 if key.begins_with("gold_row_") else (340.0 if key.begins_with("star_row_") else 420.0)
	_scenario_badge_tooltip.size = Vector2(tip_w, 0.0)
	_scenario_badge_tooltip.text = bbcode_text
	var tip_h: float = maxf(46.0, _scenario_badge_tooltip.get_content_height() + 22.0)
	var vp_w: float = get_viewport_rect().size.x if get_viewport() != null else 1920.0
	var x: float = clampf(anchor_global.x, 12.0, maxf(12.0, vp_w - tip_w - 12.0))
	var y: float = maxf(12.0, anchor_global.y - tip_h - 8.0)
	_scenario_badge_tooltip.global_position = Vector2(x, y)
	_scenario_badge_tooltip.visible = true

func _hide_scenario_badge_tooltip(key: String = "") -> void:
	if not is_instance_valid(_scenario_badge_tooltip):
		return
	if not key.is_empty() and _badge_tooltip_key != key:
		return
	_badge_tooltip_key = ""
	_scenario_badge_tooltip.visible = false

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
			var star_tip = "[b][color=#4A2C1A]★[/color][/b] Mastered: Cleared in %d days" % GameConstants.STAR_MASTERY_MAX_DAYS
			_show_scenario_badge_tooltip("star_row_%d" % idx, star_tip, anchor)
			return
	_restore_muted_star_row_tooltip()
	if _badge_tooltip_key.begins_with("star_row_") or _badge_tooltip_key.begins_with("gold_row_"):
		_hide_scenario_badge_tooltip()

func _on_scenario_list_mouse_exited() -> void:
	_restore_muted_star_row_tooltip()
	if _badge_tooltip_key.begins_with("star_row_") or _badge_tooltip_key.begins_with("gold_row_"):
		_hide_scenario_badge_tooltip()

func _setup_leaderboard_tabs() -> void:
	if is_instance_valid(_lb_tabs_container):
		return
	_lb_tabs_container = Control.new()
	_lb_tabs_container.name = "LeaderboardTabs"
	_lb_tabs_container.position = Vector2(18, 68)
	_lb_tabs_container.size = Vector2(572, 40)
	$Leaderboard.add_child(_lb_tabs_container)

	_lb_fastest_tab_btn = Button.new()
	_lb_fastest_tab_btn.name = "FastestTabButton"
	_lb_fastest_tab_btn.text = "Fastest Clear"
	_lb_fastest_tab_btn.tooltip_text = "Fewest days to beat this scenario"
	_lb_fastest_tab_btn.position = Vector2(0, 0)
	_lb_fastest_tab_btn.size = Vector2(280, 40)
	_lb_fastest_tab_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_lb_fastest_tab_btn.pressed.connect(func(): set_leaderboard_tab(LeaderboardTab.FASTEST))
	_lb_tabs_container.add_child(_lb_fastest_tab_btn)

	_lb_streaks_tab_btn = Button.new()
	_lb_streaks_tab_btn.name = "StreaksTabButton"
	_lb_streaks_tab_btn.text = "Win Streaks"
	_lb_streaks_tab_btn.tooltip_text = "Most consecutive wins on this scenario"
	_lb_streaks_tab_btn.position = Vector2(292, 0)
	_lb_streaks_tab_btn.size = Vector2(280, 40)
	_lb_streaks_tab_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_lb_streaks_tab_btn.pressed.connect(func(): set_leaderboard_tab(LeaderboardTab.STREAKS))
	_lb_tabs_container.add_child(_lb_streaks_tab_btn)

	_update_leaderboard_tab_styles()

func _update_leaderboard_tab_styles() -> void:
	if is_instance_valid(_lb_fastest_tab_btn):
		UIStyle.style_button(_lb_fastest_tab_btn, "amber" if _leaderboard_tab == LeaderboardTab.FASTEST else "cream", 20, 12)
	if is_instance_valid(_lb_streaks_tab_btn):
		UIStyle.style_button(_lb_streaks_tab_btn, "amber" if _leaderboard_tab == LeaderboardTab.STREAKS else "cream", 20, 12)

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
	# Empty-state prompt centered inside CatsCard when Custom Scenario has 0 cats picked.
	# Added BEFORE custom_picker with MOUSE_FILTER_IGNORE so it can never intercept picker clicks.
	_custom_empty_prompt = Control.new()
	_custom_empty_prompt.name = "CustomEmptyPrompt"
	_custom_empty_prompt.visible = false
	_custom_empty_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_custom_empty_prompt.position = Vector2(28, 84)
	_custom_empty_prompt.size = Vector2(1864, 412)
	add_child(_custom_empty_prompt)

	var empty_title = Label.new()
	empty_title.text = "Build Your Own Cat House!"
	empty_title.position = Vector2(0, 108)
	empty_title.size = Vector2(1864, 48)
	empty_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	empty_title.add_theme_font_size_override("font_size", 38)
	_custom_empty_prompt.add_child(empty_title)

	var empty_sub = Label.new()
	empty_sub.text = "Pick any 12 Normal Cats and 1–2 ★ Star Cats, or paste a Level Code below."
	empty_sub.position = Vector2(0, 164)
	empty_sub.size = Vector2(1864, 38)
	empty_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty_sub.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	empty_sub.add_theme_font_size_override("font_size", 24)
	_custom_empty_prompt.add_child(empty_sub)

	var empty_pick_btn = Button.new()
	empty_pick_btn.name = "EmptyPickCatsButton"
	empty_pick_btn.text = "Pick Custom Cats"
	empty_pick_btn.position = Vector2(578, 232)
	empty_pick_btn.size = Vector2(340, 74)
	empty_pick_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(empty_pick_btn, "amber", 32, 18)
	empty_pick_btn.pressed.connect(open_custom_picker)
	_custom_empty_prompt.add_child(empty_pick_btn)

	var empty_play_random_btn = Button.new()
	empty_play_random_btn.name = "EmptyPlayRandomButton"
	empty_play_random_btn.text = "Play Random"
	empty_play_random_btn.position = Vector2(946, 232)
	empty_play_random_btn.size = Vector2(340, 74)
	empty_play_random_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(empty_play_random_btn, "green", 32, 18)
	empty_play_random_btn.pressed.connect(_on_play_random_pressed)
	_custom_empty_prompt.add_child(empty_play_random_btn)

	# Dedicated Level Code bar (sits in the Start button slot when Custom Scenario is empty,
	# and moves into the bottom of YourStats once a valid custom scenario is loaded so ScenarioList is never covered).
	_level_code_card = Panel.new()
	_level_code_card.name = "LevelCodeCard"
	_level_code_card.visible = false
	_level_code_card.position = Vector2(28, 960)
	_level_code_card.size = Vector2(688, 92)
	_level_code_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 20, 4, 8, 0, 0))
	add_child(_level_code_card)

	_cat_code_lbl = $ScenarioCard/CatCodeLabel
	_cat_code_edit = $ScenarioCard/CatCode
	_cat_code_lbl.reparent(_level_code_card, false)
	_cat_code_edit.reparent(_level_code_card, false)
	_cat_code_lbl.visible = true
	_cat_code_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_cat_code_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cat_code_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_cat_code_lbl.add_theme_font_size_override("font_size", 24)
	_cat_code_edit.visible = true
	_cat_code_edit.placeholder_text = "Paste Level Code..."
	_cat_code_edit.add_theme_font_size_override("font_size", 23)

	_paste_code_btn = Button.new()
	_paste_code_btn.name = "PasteCodeButton"
	_paste_code_btn.text = "Paste"
	_paste_code_btn.focus_mode = Control.FOCUS_NONE
	_paste_code_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_paste_code_btn, "cream", 20, 12)
	_paste_code_btn.pressed.connect(_on_paste_code_pressed)
	_level_code_card.add_child(_paste_code_btn)

	_copy_code_btn = Button.new()
	_copy_code_btn.name = "CopyCodeButton"
	_copy_code_btn.text = "Copy"
	_copy_code_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_copy_code_btn, "cream", 20, 12)
	_copy_code_btn.pressed.connect(_on_copy_code_pressed)
	_level_code_card.add_child(_copy_code_btn)

	# Compact custom controls shown at the bottom of YourStats ONLY once a valid custom scenario is built
	_custom_actions_bar = Control.new()
	_custom_actions_bar.name = "CustomActionsBar"
	_custom_actions_bar.visible = false
	_custom_actions_bar.position = Vector2(22, 344)
	_custom_actions_bar.size = Vector2(480, 178)
	$YourStats.add_child(_custom_actions_bar)

	var actions_div = ColorRect.new()
	actions_div.position = Vector2(2, 12)
	actions_div.size = Vector2(476, 3)
	actions_div.color = Color(0.48, 0.29, 0.16, 0.24)
	_custom_actions_bar.add_child(actions_div)

	_custom_edit_btn = Button.new()
	_custom_edit_btn.name = "EditCustomCatsButton"
	_custom_edit_btn.text = "Edit Cats"
	_custom_edit_btn.position = Vector2(0, 114)
	_custom_edit_btn.size = Vector2(166, 52)
	_custom_edit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_custom_edit_btn, "amber", 21, 14)
	_custom_edit_btn.pressed.connect(open_custom_picker)
	_custom_actions_bar.add_child(_custom_edit_btn)

	_custom_play_random_btn = Button.new()
	_custom_play_random_btn.name = "CustomPlayRandomButton"
	_custom_play_random_btn.text = "Play Random"
	_custom_play_random_btn.position = Vector2(176, 114)
	_custom_play_random_btn.size = Vector2(186, 52)
	_custom_play_random_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_custom_play_random_btn, "cream", 21, 14)
	_custom_play_random_btn.pressed.connect(_on_play_random_pressed)
	_custom_actions_bar.add_child(_custom_play_random_btn)

	_custom_clear_btn = Button.new()
	_custom_clear_btn.name = "CustomClearButton"
	_custom_clear_btn.text = "Clear"
	_custom_clear_btn.position = Vector2(372, 114)
	_custom_clear_btn.size = Vector2(108, 52)
	_custom_clear_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_custom_clear_btn, "coral", 21, 14)
	_custom_clear_btn.pressed.connect(func(): custom_picker.clear_selection())
	_custom_actions_bar.add_child(_custom_clear_btn)

	# Build the full-screen Custom Cat Picker overlay LAST so it is always topmost in GUI hit-testing!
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
	_setup_profile_modal()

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

func open_profile() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_hide_scenario_badge_tooltip()
	if is_instance_valid(profile_modal):
		profile_modal.open_profile()

func _setup_how_to_play_modal() -> void:
	_how_to_play_modal = Control.new()
	_how_to_play_modal.name = "HowToPlayModal"
	_how_to_play_modal.visible = false
	_how_to_play_modal.z_index = 2500
	_how_to_play_modal.size = Vector2(1920, 1080)
	add_child(_how_to_play_modal)

	var dim = Button.new()
	dim.flat = false
	dim.focus_mode = Control.FOCUS_NONE
	dim.size = Vector2(1920, 1080)
	dim.pressed.connect(func(): _how_to_play_modal.visible = false)
	var dim_sb = StyleBoxFlat.new()
	dim_sb.bg_color = Color(0.08, 0.05, 0.03, 0.62)
	for st in ["normal", "hover", "pressed", "focus"]:
		dim.add_theme_stylebox_override(st, dim_sb)
	_how_to_play_modal.add_child(dim)

	var card = Panel.new()
	card.name = "HowToPlayCard"
	card.position = Vector2(360, 90)
	card.size = Vector2(1200, 900)
	card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 24, 5, 16, 0, 0))
	_how_to_play_modal.add_child(card)

	var title = Label.new()
	title.text = "How to Play CatGame"
	title.position = Vector2(32, 22)
	title.size = Vector2(1136, 62)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title.add_theme_font_size_override("font_size", 46)
	card.add_child(title)

	var div = ColorRect.new()
	div.position = Vector2(44, 96)
	div.size = Vector2(1112, 3)
	div.color = Color(0.48, 0.29, 0.16, 0.28)
	card.add_child(div)

	var body = RichTextLabel.new()
	body.name = "HowToPlayBody"
	body.bbcode_enabled = true
	body.scroll_active = false
	body.position = Vector2(48, 114)
	body.size = Vector2(1104, 672)
	body.add_theme_color_override("default_color", UIStyle.INK_DARK)
	body.add_theme_font_size_override("normal_font_size", 24)
	body.add_theme_font_size_override("bold_font_size", 25)
	body.text = "\n".join([
		"[b]★ Goal:[/b] Invite [color=%s]4 ★ Star Cats[/color] onto your Cat Tower at the same time before [b]Day 25[/b] runs out, then click [color=%s]★ Win Game! ★[/color]." % [UIStyle.POP_HEX_ON_CREAM, UIStyle.POP_HEX_ON_CREAM],
		"",
		"[b]• Push Your Luck Each Day:[/b] Click [b]Next Cat[/b] (or press [b]Space[/b]) to draw a random cat from your deck onto the tower. Click [b]End Day[/b] (or [b]Enter[/b]) anytime to score every cat's [color=%s]Popularity[/color] and [color=%s]Cash[/color]." % [UIStyle.POP_HEX_ON_CREAM, UIStyle.CASH_HEX_ON_CREAM],
		"",
		"[b]• Don't Bust![/b]  Hitting [color=%s]3 ♫ Noise[/color] wakes the top cat, and overflowing your tower slots collapses the tower. Either way you earn [color=%s]0 Pop & $0[/color] for the day! (Quiet cats cancel 1 ♫ Noise.)" % [UIStyle.NOISE_HEX, UIStyle.NOISE_HEX],
		"",
		"[b]• Le Chet Shoppe:[/b] Spend [color=%s]Popularity[/color] to recruit new cats into your deck and spend [color=%s]Cash[/color] to add slots to your Cat Tower. Use [b]← Undo[/b] if you misclick!" % [UIStyle.POP_HEX_ON_CREAM, UIStyle.CASH_HEX_ON_CREAM],
		"",
		"[b]• Active Abilities:[/b] Cats glowing [b]blue[/b] on your tower have clickable abilities (tap or hover any cat, or hold an active cat, to read its effect).",
		"",
		"[b]• I.O.U. Debt:[/b] Ending a day below 0 Cash costs [color=%s]-%d Popularity per -$1 Cash[/color] shortfall (below 0 Popularity costs [color=%s]-$%d Cash[/color])." % [UIStyle.NOISE_HEX, GameConstants.IOU_CASH_SHORTFALL_POP_PENALTY, UIStyle.NOISE_HEX, GameConstants.IOU_PENALTY],
		"",
		"[b]• Starting Deck:[/b] Every run begins with 10 cats: 4 Chill Cats (+1 Pop), 4 noisy Roomba Cats (+2 Pop, ♫ Noise), and 2 Fat Cats (+$1 Cash).",
	])
	card.add_child(body)

	var close_btn = Button.new()
	close_btn.name = "CloseHowToPlayButton"
	close_btn.text = "Got It!"
	close_btn.position = Vector2(460, 804)
	close_btn.size = Vector2(280, 68)
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(close_btn, "green", 34, 18)
	close_btn.pressed.connect(func(): _how_to_play_modal.visible = false)
	card.add_child(close_btn)

func open_how_to_play() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_hide_scenario_badge_tooltip()
	if is_instance_valid(_how_to_play_modal):
		_how_to_play_modal.move_to_front()
		_how_to_play_modal.visible = true

func _on_copy_code_pressed() -> void:
	if not is_instance_valid(_cat_code_edit):
		return
	var code = _cat_code_edit.text.strip_edges()
	if code.is_empty():
		return
	DisplayServer.clipboard_set(code)
	if is_instance_valid(_copy_code_btn):
		_copy_code_btn.text = "Copied!"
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
		_cat_code_edit.text = cleaned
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
	if is_instance_valid(custom_picker):
		custom_picker.set_selected_keys(custom_cat_keys)
		custom_picker.set_share_code(selected_scenario_code if is_custom_selection_valid() else "")
		custom_picker.move_to_front()
		custom_picker.open_picker()
		_update_custom_controls_state()

func is_custom_selection_valid() -> bool:
	if is_instance_valid(custom_picker):
		return custom_picker.is_selection_valid()
	var n = 0
	var s = 0
	for k in custom_cat_keys:
		if k in star_cats:
			s += 1
		elif k in basic_cats:
			n += 1
	return n == GameConstants.CUSTOM_NORMAL_COUNT \
		and s >= GameConstants.CUSTOM_MIN_STAR_COUNT \
		and s <= GameConstants.CUSTOM_MAX_STAR_COUNT

func _on_custom_selection_changed(keys: Array[String]) -> void:
	custom_cat_keys = keys.duplicate()
	selected_is_random = is_instance_valid(custom_picker) and custom_picker.last_selection_was_pure_random
	if selected_scenario == GameConstants.CUSTOM_SCENARIO_ID:
		_refresh_custom_preview()

func _refresh_custom_preview() -> void:
	var code = load_cat_list(custom_cat_keys) if not custom_cat_keys.is_empty() else ""
	if custom_cat_keys.is_empty():
		set_cats_available([])
	selected_scenario_code = code
	if is_instance_valid(_cat_code_edit) and _cat_code_edit.text != code:
		_syncing_code_text = true
		_cat_code_edit.text = code
		_syncing_code_text = false
	if is_instance_valid(custom_picker):
		custom_picker.set_share_code(code if is_custom_selection_valid() else "")
	_update_custom_controls_state()

func _layout_level_code_card(compact_in_stats: bool) -> void:
	if not is_instance_valid(_level_code_card):
		return
	if compact_in_stats:
		_level_code_card.position = Vector2(760, 882)
		_level_code_card.size = Vector2(480, 62)
		_level_code_card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		if is_instance_valid(_cat_code_lbl):
			_cat_code_lbl.text = "Code:"
			_cat_code_lbl.position = Vector2(0, 8)
			_cat_code_lbl.size = Vector2(76, 46)
			_cat_code_lbl.add_theme_font_size_override("font_size", 21)
		if is_instance_valid(_cat_code_edit):
			_cat_code_edit.position = Vector2(80, 8)
			_cat_code_edit.size = Vector2(228, 46)
			_cat_code_edit.add_theme_font_size_override("font_size", 21)
		if is_instance_valid(_paste_code_btn):
			_paste_code_btn.position = Vector2(316, 8)
			_paste_code_btn.size = Vector2(78, 46)
			UIStyle.style_button(_paste_code_btn, "cream", 18, 10)
		if is_instance_valid(_copy_code_btn):
			_copy_code_btn.position = Vector2(402, 8)
			_copy_code_btn.size = Vector2(78, 46)
			UIStyle.style_button(_copy_code_btn, "cream", 18, 10)
	else:
		_level_code_card.position = Vector2(28, 960)
		_level_code_card.size = Vector2(688, 92)
		_level_code_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 20, 4, 8, 0, 0))
		if is_instance_valid(_cat_code_lbl):
			_cat_code_lbl.text = "Level Code:"
			_cat_code_lbl.position = Vector2(18, 21)
			_cat_code_lbl.size = Vector2(148, 50)
			_cat_code_lbl.add_theme_font_size_override("font_size", 24)
		if is_instance_valid(_cat_code_edit):
			_cat_code_edit.position = Vector2(172, 21)
			_cat_code_edit.size = Vector2(310, 50)
			_cat_code_edit.add_theme_font_size_override("font_size", 23)
		if is_instance_valid(_paste_code_btn):
			_paste_code_btn.position = Vector2(492, 21)
			_paste_code_btn.size = Vector2(88, 50)
			UIStyle.style_button(_paste_code_btn, "cream", 20, 12)
		if is_instance_valid(_copy_code_btn):
			_copy_code_btn.position = Vector2(588, 21)
			_copy_code_btn.size = Vector2(82, 50)
			UIStyle.style_button(_copy_code_btn, "cream", 20, 12)

func _update_custom_controls_state() -> void:
	var is_custom = selected_scenario == GameConstants.CUSTOM_SCENARIO_ID
	var custom_valid = is_custom and is_custom_selection_valid() and not selected_scenario_code.is_empty()
	# Always keep ScenarioList full height so "Custom Scenario" is never covered by the Level Code bar
	$ScenarioList.size.y = 368.0

	var lb_tree: Tree = $Leaderboard/Tree
	if not is_custom:
		$Leaderboard.visible = true
		if is_instance_valid(_lb_tabs_container):
			_lb_tabs_container.visible = true
			_lb_tabs_container.position = Vector2(18, 68)
			_lb_tabs_container.size = Vector2(572, 40)
			if is_instance_valid(_lb_fastest_tab_btn):
				_lb_fastest_tab_btn.size = Vector2(280, 40)
			if is_instance_valid(_lb_streaks_tab_btn):
				_lb_streaks_tab_btn.size = Vector2(280, 40)
		lb_tree.visible = true
		lb_tree.position = Vector2(18, 116)
		lb_tree.size = Vector2(572, 400)
		$Leaderboard/StatsLabel.scroll_active = false
		$Leaderboard/StatsLabel.add_theme_font_size_override("normal_font_size", 32)
		$Leaderboard/StatsLabel.text = "Scenario Leaderboard"
	elif custom_valid:
		$Leaderboard.visible = true
		if is_instance_valid(_lb_tabs_container):
			_lb_tabs_container.visible = true
			_lb_tabs_container.position = Vector2(18, 68)
			_lb_tabs_container.size = Vector2(572, 40)
			if is_instance_valid(_lb_fastest_tab_btn):
				_lb_fastest_tab_btn.size = Vector2(280, 40)
			if is_instance_valid(_lb_streaks_tab_btn):
				_lb_streaks_tab_btn.size = Vector2(280, 40)
		lb_tree.visible = true
		lb_tree.position = Vector2(18, 116)
		lb_tree.size = Vector2(572, 400)
		$Leaderboard/StatsLabel.scroll_active = false
		$Leaderboard/StatsLabel.add_theme_font_size_override("normal_font_size", 26)
		$Leaderboard/StatsLabel.text = "Custom Leaderboard · %s" % selected_scenario_code
	else:
		# Hide bottom-right Custom Builder card when Custom Scenario is empty (redundant with main card)
		$Leaderboard.visible = false
		if is_instance_valid(_lb_tabs_container):
			_lb_tabs_container.visible = false
		lb_tree.visible = false

	var picker_open = is_instance_valid(custom_picker) and custom_picker.visible
	if is_instance_valid(_custom_empty_prompt):
		_custom_empty_prompt.visible = is_custom and custom_cat_keys.is_empty() and not picker_open

	if is_instance_valid(_level_code_card):
		_level_code_card.visible = is_custom
		if is_custom:
			_layout_level_code_card(custom_valid)

	if is_instance_valid(_custom_actions_bar):
		_custom_actions_bar.visible = custom_valid

	if is_instance_valid(_copy_code_btn):
		var has_code = is_custom and is_instance_valid(_cat_code_edit) and not _cat_code_edit.text.strip_edges().is_empty()
		_copy_code_btn.visible = is_custom
		_copy_code_btn.disabled = not has_code
		_copy_code_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if has_code else Control.CURSOR_ARROW

	if is_custom:
		var valid = is_custom_selection_valid()
		$Button.visible = valid
		$Button.disabled = not valid
		$Button.text = "Start Scenario"
		$Button.add_theme_font_size_override("font_size", 44)
		$Button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if valid else Control.CURSOR_ARROW

		if custom_valid:
			_ensure_custom_leaderboard_loaded(selected_scenario_code)
	else:
		$Button.visible = true
		$Button.disabled = false
		$Button.text = "Start Scenario"
		$Button.add_theme_font_size_override("font_size", 44)
		$Button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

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
	if st == null:
		return false
	var wins: int = int(st.get("wins", 0))
	var fastest: int = int(st.get("fastest_clear", -1))
	return wins > 0 and fastest > 0 and fastest <= GameConstants.STAR_MASTERY_MAX_DAYS

static func is_scenario_gold_mastered(st: Variant) -> bool:
	if st == null:
		return false
	var wins: int = int(st.get("wins", 0))
	var best_fast: int = int(st.get("best_fast_streak", 0))
	return wins > 0 and best_fast >= GameConstants.GOLD_STAR_STREAK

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
		if gold_mastered:
			var win_word = "win" if wins == 1 else "wins"
			var gold_txt = "Gold Star: Cleared twice in a row in %d days (%d %s, best: %d days)" % [GameConstants.STAR_MASTERY_MAX_DAYS, wins, win_word, fastest]
			sl.set_item_tooltip(i, "%s · %s" % [diff, gold_txt] if not diff.is_empty() else gold_txt)
		elif mastered:
			var win_word = "win" if wins == 1 else "wins"
			var mast_txt = "Mastered: Cleared in %d days (%d %s, best: %d days)" % [GameConstants.STAR_MASTERY_MAX_DAYS, wins, win_word, fastest]
			sl.set_item_tooltip(i, "%s · %s" % [diff, mast_txt] if not diff.is_empty() else mast_txt)
		elif wins > 0:
			var win_word = "win" if wins == 1 else "wins"
			var clear_txt = "Cleared (%d %s, best: %d days)" % [wins, win_word, fastest] if fastest > 0 else "Cleared (%d %s)" % [wins, win_word]
			sl.set_item_tooltip(i, "%s · %s" % [diff, clear_txt] if not diff.is_empty() else clear_txt)
		else:
			sl.set_item_tooltip(i, "Difficulty: %s · Not cleared yet" % diff if not diff.is_empty() else "")
	if has_node("ScenarioCard/ScenarioHeader"):
		$ScenarioCard/ScenarioHeader.text = "Scenarios"
	if is_instance_valid(_cleared_badge_btn):
		_cleared_badge_btn.text = "(%d / %d ✓)" % [cleared_presets, total_presets]
	if is_instance_valid(_mastered_badge_btn):
		_mastered_badge_btn.text = "(%d / %d ★)" % [mastered_presets, total_presets]
	if is_instance_valid(_gold_mastered_badge_rtl):
		_gold_mastered_badge_rtl.text = "[center][color=#8A5600](%d / %d [/color][outline_size=4][outline_color=#5C3200][color=#FFE047]★[/color][/outline_color][/outline_size][color=#8A5600])[/color][/center]" % [gold_presets, total_presets]
	
func clear_node_children(target_node: Node):
	# Basic check to ensure the target node is valid
	if not is_instance_valid(target_node):
		push_warning("Target node is not valid. Cannot clear children.")
		return

	print("Clearing all children of node: ", target_node.name)
	# Iterate through the children of the specified target_node
	for child in target_node.get_children():
		child.queue_free()
	print("All children of %s queued for deletion." % target_node.name)

func add_cat(cat : Cat):
	var cat_in_house_instance = cat_in_house.instantiate()
	cat_in_house_instance.cat = cat
	cat_in_house_instance.show_name = true
	cat_in_house_instance.custom_minimum_size = Vector2(180, 176)
	$CatsAvailable.add_child(cat_in_house_instance)
	var name_lbl = cat_in_house_instance.get_node_or_null("CatLabel")
	if name_lbl is Label:
		name_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
		name_lbl.add_theme_font_size_override("font_size", 20)

func set_cats_available(cats : Array[Cat]):
	CatInHouseScript.dismiss_all_pinned_tooltips()
	clear_node_children($CatsAvailable)
	cats_out = cats
	var x = 100
	var y = 100
	for cat in cats:
		if cat != null:
			add_cat(cat)

func load_cat(cat_name):
	if cat_name in cat_resources:
		return cat_resources[cat_name]

	var filepath = _get_filepath(cat_name)
	var cat = ResourceLoader.load(filepath)
	cat_resources[cat_name] = cat
	return cat
	
func load_cats(cats_list) -> Array[Cat]:
	var cats : Array[Cat]
	for cat_name in cats_list:
		var cat = load_cat(cat_name)
		cats.append(cat)
	return cats
	
func load_scenario(scenario_id: int) :
	selected_scenario = scenario_id
	if scenario_id == GameConstants.CUSTOM_SCENARIO_ID:
		if is_instance_valid(custom_picker):
			custom_picker.set_selected_keys(custom_cat_keys)
		_refresh_custom_preview()
		return

	var cats_list = scenario_map[scenario_id]
	load_cat_list(cats_list)
	_update_custom_controls_state()

func sort_cost(a : Cat, b : Cat):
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
		
	var stats_label = $YourStats/Stats
	var lines: Array[String] = []
	lines.append("[color=#6E5442]Wins:[/color]  [color=%s]%d[/color]" % [UIStyle.CASH_HEX_ON_CREAM, current_stats["wins"]])
	lines.append("[color=#6E5442]Losses:[/color]  [color=%s]%d[/color]" % [UIStyle.NOISE_HEX, current_stats["losses"]])
	
	if current_stats["wins"] > 0:
		lines.append("[color=#6E5442]Current Streak:[/color]  [color=%s]%d[/color]" % [UIStyle.POP_HEX_ON_CREAM, current_stats["current_streak"]])
		lines.append("[color=#6E5442]Best Streak:[/color]  [color=%s]%d[/color]" % [UIStyle.POP_HEX_ON_CREAM, current_stats["best_streak"]])
		lines.append("[color=#6E5442]Fastest Clear:[/color]  [color=%s]%d days[/color]" % [UIStyle.POP_HEX_ON_CREAM, current_stats["fastest_clear"]])
	else:
		lines.append("\n[font_size=24][color=#8C7360]Beat this scenario to track streaks & fastest clear![/color][/font_size]")
	if selected_scenario == GameConstants.CUSTOM_SCENARIO_ID and SaveManager.has_method("get_random_current_streak"):
		var r_cur: int = SaveManager.get_random_current_streak()
		var r_best: int = SaveManager.get_random_best_streak()
		if r_cur > 0 or r_best > 0:
			lines.append("[color=#6E5442]Random Streak:[/color]  [color=%s]%d[/color] [color=#8C7360](Best: %d)[/color]" % [UIStyle.POP_HEX_ON_CREAM, r_cur, r_best])
	stats_label.text = "\n".join(lines)

func get_scores(scenario_id):
	if scenario_id in scores:
		return scores[scenario_id]
	else:
		return []

func get_streak_scores(scenario_id):
	if scenario_id in streak_scores:
		return streak_scores[scenario_id]
	else:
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

func _init_leaderboard_columns(leaderboard: Tree, value_title: String = "") -> TreeItem:
	leaderboard.clear()
	leaderboard.set_column_expand(0, true)
	leaderboard.set_column_expand(1, false)
	leaderboard.set_column_expand(2, true)
	leaderboard.set_column_expand_ratio(0, 3)
	leaderboard.set_column_expand_ratio(2, 2)
	leaderboard.set_column_custom_minimum_width(1, 175)
	leaderboard.set_column_title(0, "Name")
	var col1_title = value_title
	if col1_title.is_empty():
		col1_title = "Best Streak" if _leaderboard_tab == LeaderboardTab.STREAKS else "Fastest Clear"
	leaderboard.set_column_title(1, col1_title)
	leaderboard.set_column_title(2, "Date")
	var root_item = leaderboard.create_item()
	leaderboard.hide_root = true
	return root_item

func set_leaderboard_loading() -> void:
	var leaderboard: Tree = $Leaderboard/Tree
	var root_item = _init_leaderboard_columns(leaderboard)
	var loading_row = leaderboard.create_item(root_item)
	loading_row.set_text(0, "Loading streaks..." if _leaderboard_tab == LeaderboardTab.STREAKS else "Loading scores...")
	loading_row.set_text(1, "...")
	loading_row.set_text(2, "")
	loading_row.set_custom_color(0, UIStyle.INK_MUTED)
	loading_row.set_custom_color(1, UIStyle.INK_MUTED)

func _populate_leaderboard_tree(highscores: Array) -> void:
	var leaderboard: Tree = $Leaderboard/Tree
	var root_item = _init_leaderboard_columns(leaderboard, "Fastest Clear")

	if highscores.is_empty():
		var empty_row = leaderboard.create_item(root_item)
		empty_row.set_text(0, "No scores yet. Be the first!")
		empty_row.set_text(1, "-")
		empty_row.set_text(2, "")
		empty_row.set_custom_color(0, UIStyle.INK_MUTED)
		empty_row.set_custom_color(1, UIStyle.INK_MUTED)
		return
	
	for score in highscores:
		var new_score = leaderboard.create_item(root_item)
		new_score.set_text(0, str(score.get("player_name", "")))
		var clear_days: int = int(score.get("days_played", 0))
		if clear_days <= 0:
			clear_days = GameConstants.MAX_DAYS - int(score.get("days_left", score.get("score", 0)))
		new_score.set_text(1, "%d %s" % [clear_days, "day" if clear_days == 1 else "days"])
		var ts = float(score.get("timestamp", 0))
		new_score.set_text(2, Time.get_date_string_from_unix_time(ts / 1000.0) if ts > 0.0 else "")

func _populate_streak_leaderboard_tree(streaks: Array) -> void:
	var leaderboard: Tree = $Leaderboard/Tree
	var root_item = _init_leaderboard_columns(leaderboard, "Best Streak")

	if streaks.is_empty():
		var empty_row = leaderboard.create_item(root_item)
		empty_row.set_text(0, "No streaks yet. Be the first!")
		empty_row.set_text(1, "-")
		empty_row.set_text(2, "")
		empty_row.set_custom_color(0, UIStyle.INK_MUTED)
		empty_row.set_custom_color(1, UIStyle.INK_MUTED)
		return

	for entry in streaks:
		var row = leaderboard.create_item(root_item)
		row.set_text(0, str(entry.get("player_name", "")))
		var best_streak: int = int(entry.get("best_streak", 0))
		row.set_text(1, "%d %s" % [best_streak, "win" if best_streak == 1 else "wins"])
		var ts = float(entry.get("timestamp", 0))
		row.set_text(2, Time.get_date_string_from_unix_time(ts / 1000.0) if ts > 0.0 else "")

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

func get_cat_hash(cat_selected : Array[Cat]) -> String:
	var bitmask: int = 0
	for cat in cat_selected:
		for i in range(len(all_cats)):
			if _get_filepath(all_cats[i]) == cat.resource_path:
				bitmask |= (1 << i)
				break
	return encode_short_bitmask(bitmask)

func get_cats_from_code(code): # -> Array[Cat]:
	var trimmed = str(code).strip_edges()
	if trimmed.is_empty():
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
		return
	
	var selected_cats: Array[String] = []
	for i in range(all_cats.size()):
		if (bitmask >> i) & 1:
			selected_cats.append(all_cats[i])
	if selected_cats.is_empty():
		return
	var canonical = encode_short_bitmask(bitmask)
	selected_scenario_code = canonical
	selected_is_random = false
	if selected_scenario == GameConstants.CUSTOM_SCENARIO_ID:
		custom_cat_keys = selected_cats.duplicate()
		if is_instance_valid(custom_picker):
			custom_picker.set_selected_keys(custom_cat_keys)
			custom_picker.set_share_code(canonical if is_custom_selection_valid() else "")
		load_cat_list(selected_cats)
		_update_custom_controls_state()
		return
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

func _on_text_edit_text_changed() -> void:
	if _syncing_code_text:
		return
	if is_instance_valid(_cat_code_edit):
		get_cats_from_code(_cat_code_edit.text)


func _on_text_edit_text_set() -> void:
	if _syncing_code_text:
		return
	if is_instance_valid(_cat_code_edit):
		get_cats_from_code(_cat_code_edit.text)
