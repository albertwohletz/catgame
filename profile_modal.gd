extends Control

const UIStyle = preload("res://ui_style.gd")
const CatInHouseScene = preload("res://cat_in_house.tscn")
const CatInHouseScript = preload("res://cat_in_house.gd")
const RunStatsGraphScript = preload("res://run_stats_graph.gd")

signal profile_saved

enum FilterMode { ALL = 0, WON = 1, UNWON = 2 }
enum ProfileTab { CATALOGUE = 0, BADGES = 1 }

var _catalogue_cats: Array[Cat] = []
var _grid_built: bool = false
var _filter_mode: int = FilterMode.ALL
var _active_tab: int = ProfileTab.CATALOGUE

var _greeting_lbl: Label = null
var _player_name_edit: LineEdit = null
var _cat_name_edit: LineEdit = null
var _save_btn: Button = null
var _save_status_lbl: Label = null

var _win_rate_val: Label = null
var _wl_val: Label = null
var _scenarios_val: Label = null
var _streak_val: Label = null

var _recovery_code_lbl: Label = null
var _recovery_help_btn: Button = null
var _recovery_help_popup: RichTextLabel = null
var _copy_recovery_btn: Button = null
var _link_code_edit: LineEdit = null
var _paste_link_btn: Button = null
var _link_device_btn: Button = null
var _link_status_lbl: Label = null

var _tab_catalogue_btn: Button = null
var _tab_badges_btn: Button = null
var _catalogue_header: Label = null
var _filter_all_btn: Button = null
var _filter_won_btn: Button = null
var _filter_unwon_btn: Button = null
var _catalogue_grid: GridContainer = null
var _catalogue_scroll: ScrollContainer = null
var _badges_scroll: ScrollContainer = null
var _badges_grid: GridContainer = null
var _empty_filter_lbl: Label = null
var _empty_badges_lbl: Label = null
var _cat_cards: Array[Dictionary] = []

func _ready() -> void:
	visible = false
	z_index = 2600
	size = Vector2(1920, 1080)
	_build_ui()

func setup(cats: Array[Cat]) -> void:
	_catalogue_cats = cats.duplicate()
	_catalogue_cats.sort_custom(func(a: Cat, b: Cat) -> bool:
		if a.star != b.star:
			return a.star
		if a.cost != b.cost:
			return a.cost < b.cost
		return a.name < b.name
	)

func _build_ui() -> void:
	# Clickable dim backdrop
	var dim = Button.new()
	dim.flat = false
	dim.focus_mode = Control.FOCUS_NONE
	dim.size = Vector2(1920, 1080)
	dim.pressed.connect(close_profile)
	var dim_sb = StyleBoxFlat.new()
	dim_sb.bg_color = Color(0.08, 0.05, 0.03, 0.62)
	for st in ["normal", "hover", "pressed", "focus"]:
		dim.add_theme_stylebox_override(st, dim_sb)
	add_child(dim)

	# Main Storybook card
	var panel = Panel.new()
	panel.name = "ProfilePanel"
	panel.position = Vector2(120, 56)
	panel.size = Vector2(1680, 968)
	panel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 24, 5, 16, 0, 0))
	add_child(panel)

	# Header
	var title = Label.new()
	title.text = "Profile & Cat-alogue"
	title.position = Vector2(36, 18)
	title.size = Vector2(560, 58)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title.add_theme_font_size_override("font_size", 42)
	panel.add_child(title)

	_greeting_lbl = Label.new()
	_greeting_lbl.name = "GreetingLabel"
	_greeting_lbl.position = Vector2(610, 26)
	_greeting_lbl.size = Vector2(840, 44)
	_greeting_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_greeting_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_greeting_lbl.add_theme_font_size_override("font_size", 24)
	_greeting_lbl.clip_text = true
	panel.add_child(_greeting_lbl)

	var close_btn = Button.new()
	close_btn.name = "CloseProfileButton"
	close_btn.text = "Close"
	close_btn.position = Vector2(1476, 18)
	close_btn.size = Vector2(168, 56)
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(close_btn, "green", 28, 16)
	close_btn.pressed.connect(close_profile)
	panel.add_child(close_btn)

	var div = ColorRect.new()
	div.position = Vector2(36, 88)
	div.size = Vector2(1608, 3)
	div.color = Color(0.48, 0.29, 0.16, 0.25)
	panel.add_child(div)

	# Top-Left: Editable Names Card
	var names_card = Panel.new()
	names_card.name = "NamesCard"
	names_card.position = Vector2(36, 106)
	names_card.size = Vector2(780, 168)
	names_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, Color(0.48, 0.29, 0.16, 0.45), 16, 2, 2, 0, 0))
	panel.add_child(names_card)

	var p_lbl = Label.new()
	p_lbl.text = "Leaderboard Name:"
	p_lbl.position = Vector2(20, 20)
	p_lbl.size = Vector2(236, 48)
	p_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
	p_lbl.add_theme_font_size_override("font_size", 22)
	names_card.add_child(p_lbl)

	_player_name_edit = LineEdit.new()
	_player_name_edit.name = "PlayerNameEdit"
	_player_name_edit.placeholder_text = "Enter leaderboard name..."
	_player_name_edit.max_length = 28
	_player_name_edit.position = Vector2(260, 20)
	_player_name_edit.size = Vector2(332, 48)
	_style_line_edit(_player_name_edit)
	names_card.add_child(_player_name_edit)

	var c_lbl = Label.new()
	c_lbl.text = "Favorite Cat Name:"
	c_lbl.position = Vector2(20, 88)
	c_lbl.size = Vector2(236, 48)
	c_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
	c_lbl.add_theme_font_size_override("font_size", 22)
	names_card.add_child(c_lbl)

	_cat_name_edit = LineEdit.new()
	_cat_name_edit.name = "CatNameEdit"
	_cat_name_edit.placeholder_text = "Your cat's name..."
	_cat_name_edit.max_length = 28
	_cat_name_edit.position = Vector2(260, 88)
	_cat_name_edit.size = Vector2(332, 48)
	_style_line_edit(_cat_name_edit)
	names_card.add_child(_cat_name_edit)

	_save_btn = Button.new()
	_save_btn.name = "SaveNamesButton"
	_save_btn.text = "Save"
	_save_btn.position = Vector2(612, 24)
	_save_btn.size = Vector2(146, 62)
	_save_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_save_btn, "green", 28, 16)
	_save_btn.pressed.connect(_on_save_names_pressed)
	names_card.add_child(_save_btn)

	_save_status_lbl = Label.new()
	_save_status_lbl.name = "SaveStatusLabel"
	_save_status_lbl.text = ""
	_save_status_lbl.position = Vector2(604, 96)
	_save_status_lbl.size = Vector2(162, 40)
	_save_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_save_status_lbl.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
	_save_status_lbl.add_theme_font_size_override("font_size", 20)
	names_card.add_child(_save_status_lbl)

	# Top-Right: Overall Career Stats Card
	var stats_card = Panel.new()
	stats_card.name = "CareerStatsCard"
	stats_card.position = Vector2(836, 106)
	stats_card.size = Vector2(808, 168)
	stats_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, Color(0.48, 0.29, 0.16, 0.45), 16, 2, 2, 0, 0))
	panel.add_child(stats_card)

	var tile_w = 184
	var tile_gap = 12
	var start_x = 18
	_win_rate_val = _add_stat_tile(stats_card, "Win Rate", "-", UIStyle.CASH_TEXT_ON_CREAM, start_x, tile_w)
	_wl_val = _add_stat_tile(stats_card, "Wins / Losses", "0W – 0L", UIStyle.INK_DARK, start_x + (tile_w + tile_gap), tile_w)
	_scenarios_val = _add_stat_tile(stats_card, "Scenarios", "0 / 10 ✓", UIStyle.POP_TEXT_ON_CREAM, start_x + (tile_w + tile_gap) * 2, tile_w)
	_streak_val = _add_stat_tile(stats_card, "Best Streak", "★ 0", UIStyle.POP_TEXT_ON_CREAM, start_x + (tile_w + tile_gap) * 3, tile_w)

	# Middle Strip: Permanent Recovery / Device-Link Code Card
	var link_card = Panel.new()
	link_card.name = "DeviceLinkCard"
	link_card.position = Vector2(36, 286)
	link_card.size = Vector2(1608, 70)
	link_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, Color(0.48, 0.29, 0.16, 0.45), 14, 2, 2, 0, 0))
	panel.add_child(link_card)

	var rec_cap = Label.new()
	rec_cap.text = "Recovery Code:"
	rec_cap.position = Vector2(18, 12)
	rec_cap.size = Vector2(166, 46)
	rec_cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rec_cap.add_theme_color_override("font_color", UIStyle.INK_DARK)
	rec_cap.add_theme_font_size_override("font_size", 21)
	link_card.add_child(rec_cap)

	_recovery_help_btn = Button.new()
	_recovery_help_btn.name = "RecoveryHelpButton"
	_recovery_help_btn.text = "?"
	_recovery_help_btn.focus_mode = Control.FOCUS_NONE
	_recovery_help_btn.position = Vector2(184, 19)
	_recovery_help_btn.size = Vector2(32, 32)
	_recovery_help_btn.mouse_default_cursor_shape = Control.CURSOR_HELP
	UIStyle.style_button(_recovery_help_btn, "cream", 18, 16)
	_recovery_help_btn.mouse_entered.connect(_on_recovery_help_mouse_entered)
	_recovery_help_btn.mouse_exited.connect(_on_recovery_help_mouse_exited)
	_recovery_help_btn.pressed.connect(_on_recovery_help_pressed)
	link_card.add_child(_recovery_help_btn)

	_recovery_code_lbl = Label.new()
	_recovery_code_lbl.name = "RecoveryCodeLabel"
	_recovery_code_lbl.text = "-"
	_recovery_code_lbl.position = Vector2(226, 12)
	_recovery_code_lbl.size = Vector2(278, 46)
	_recovery_code_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_recovery_code_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_recovery_code_lbl.add_theme_font_size_override("font_size", 22)
	link_card.add_child(_recovery_code_lbl)

	_copy_recovery_btn = Button.new()
	_copy_recovery_btn.name = "CopyRecoveryButton"
	_copy_recovery_btn.text = "Copy"
	_copy_recovery_btn.position = Vector2(510, 13)
	_copy_recovery_btn.size = Vector2(104, 44)
	_copy_recovery_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_copy_recovery_btn, "cream", 20, 12)
	_copy_recovery_btn.pressed.connect(_on_copy_recovery_pressed)
	link_card.add_child(_copy_recovery_btn)

	var link_sep = ColorRect.new()
	link_sep.position = Vector2(638, 12)
	link_sep.size = Vector2(2, 46)
	link_sep.color = Color(0.48, 0.29, 0.16, 0.28)
	link_card.add_child(link_sep)

	var paste_cap = Label.new()
	paste_cap.text = "Link Device:"
	paste_cap.position = Vector2(658, 12)
	paste_cap.size = Vector2(142, 46)
	paste_cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	paste_cap.add_theme_color_override("font_color", UIStyle.INK_DARK)
	paste_cap.add_theme_font_size_override("font_size", 21)
	link_card.add_child(paste_cap)

	_link_code_edit = LineEdit.new()
	_link_code_edit.name = "LinkCodeEdit"
	_link_code_edit.placeholder_text = "Paste CAT-XXXX-XXXX-XXXX..."
	_link_code_edit.max_length = 32
	_link_code_edit.position = Vector2(804, 12)
	_link_code_edit.size = Vector2(304, 46)
	_style_line_edit(_link_code_edit)
	_link_code_edit.text_submitted.connect(func(_t: String): _on_link_device_pressed())
	if _link_code_edit.get_menu() != null:
		_link_code_edit.get_menu().id_pressed.connect(_on_link_edit_menu_id_pressed)
	link_card.add_child(_link_code_edit)

	_paste_link_btn = Button.new()
	_paste_link_btn.name = "PasteLinkButton"
	_paste_link_btn.text = "Paste"
	_paste_link_btn.focus_mode = Control.FOCUS_NONE
	_paste_link_btn.position = Vector2(1118, 13)
	_paste_link_btn.size = Vector2(96, 44)
	_paste_link_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_paste_link_btn, "cream", 20, 12)
	_paste_link_btn.pressed.connect(_on_paste_link_pressed)
	link_card.add_child(_paste_link_btn)

	_link_device_btn = Button.new()
	_link_device_btn.name = "LinkDeviceButton"
	_link_device_btn.text = "Link"
	_link_device_btn.position = Vector2(1224, 13)
	_link_device_btn.size = Vector2(104, 44)
	_link_device_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_link_device_btn, "amber", 20, 12)
	_link_device_btn.pressed.connect(_on_link_device_pressed)
	link_card.add_child(_link_device_btn)

	_link_status_lbl = Label.new()
	_link_status_lbl.name = "LinkStatusLabel"
	_link_status_lbl.text = ""
	_link_status_lbl.position = Vector2(1340, 12)
	_link_status_lbl.size = Vector2(252, 46)
	_link_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_link_status_lbl.clip_text = true
	_link_status_lbl.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
	_link_status_lbl.add_theme_font_size_override("font_size", 19)
	link_card.add_child(_link_status_lbl)

	var bc = get_node_or_null("/root/BackendClient")
	if bc != null and bc.has_signal("identity_ready") and not bc.identity_ready.is_connected(_on_identity_ready):
		bc.identity_ready.connect(_on_identity_ready)
	if SaveManager.has_signal("stats_synced") and not SaveManager.stats_synced.is_connected(_on_stats_synced):
		SaveManager.stats_synced.connect(_on_stats_synced)

	# Bottom: Cat-alogue & Badges Tab Bar + Filter Controls
	_tab_catalogue_btn = Button.new()
	_tab_catalogue_btn.name = "TabCatalogueButton"
	_tab_catalogue_btn.text = "Cat-alogue"
	_tab_catalogue_btn.position = Vector2(36, 370)
	_tab_catalogue_btn.size = Vector2(186, 46)
	_tab_catalogue_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_tab_catalogue_btn, "amber", 22, 14)
	_tab_catalogue_btn.pressed.connect(func(): set_active_tab(ProfileTab.CATALOGUE))
	panel.add_child(_tab_catalogue_btn)

	_tab_badges_btn = Button.new()
	_tab_badges_btn.name = "TabBadgesButton"
	_tab_badges_btn.text = "★ Badges"
	_tab_badges_btn.position = Vector2(232, 370)
	_tab_badges_btn.size = Vector2(204, 46)
	_tab_badges_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_tab_badges_btn, "cream", 22, 14)
	_tab_badges_btn.pressed.connect(func(): set_active_tab(ProfileTab.BADGES))
	panel.add_child(_tab_badges_btn)

	_catalogue_header = Label.new()
	_catalogue_header.name = "CatalogueHeader"
	_catalogue_header.text = "Cat-alogue: Won with 0 / 0 Cats"
	_catalogue_header.position = Vector2(456, 368)
	_catalogue_header.size = Vector2(676, 48)
	_catalogue_header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_catalogue_header.clip_text = true
	_catalogue_header.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_catalogue_header.add_theme_font_size_override("font_size", 26)
	panel.add_child(_catalogue_header)

	_filter_all_btn = _make_filter_button("FilterAllButton", "All", Vector2(1148, 370), Vector2(148, 44), FilterMode.ALL)
	_filter_won_btn = _make_filter_button("FilterWonButton", "Won ✓", Vector2(1308, 370), Vector2(160, 44), FilterMode.WON)
	_filter_unwon_btn = _make_filter_button("FilterUnwonButton", "Unwon", Vector2(1480, 370), Vector2(164, 44), FilterMode.UNWON)
	panel.add_child(_filter_all_btn)
	panel.add_child(_filter_won_btn)
	panel.add_child(_filter_unwon_btn)

	# Scrollable Cat-alogue / Badges Frame
	var cat_frame = Panel.new()
	cat_frame.name = "CollectionFrame"
	cat_frame.position = Vector2(36, 426)
	cat_frame.size = Vector2(1608, 512)
	cat_frame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, Color(0.48, 0.29, 0.16, 0.35), 16, 2, 0, 0, 0))
	panel.add_child(cat_frame)

	_catalogue_scroll = ScrollContainer.new()
	_catalogue_scroll.name = "CatalogueScroll"
	_catalogue_scroll.position = Vector2(10, 10)
	_catalogue_scroll.size = Vector2(1588, 492)
	_catalogue_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cat_frame.add_child(_catalogue_scroll)

	var margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	_catalogue_scroll.add_child(margin)

	_catalogue_grid = GridContainer.new()
	_catalogue_grid.name = "CatalogueGrid"
	_catalogue_grid.columns = 7
	_catalogue_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_catalogue_grid.add_theme_constant_override("h_separation", 14)
	_catalogue_grid.add_theme_constant_override("v_separation", 14)
	margin.add_child(_catalogue_grid)

	_badges_scroll = ScrollContainer.new()
	_badges_scroll.name = "BadgesScroll"
	_badges_scroll.visible = false
	_badges_scroll.position = Vector2(10, 10)
	_badges_scroll.size = Vector2(1588, 492)
	_badges_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cat_frame.add_child(_badges_scroll)

	var b_margin = MarginContainer.new()
	b_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_margin.add_theme_constant_override("margin_left", 12)
	b_margin.add_theme_constant_override("margin_top", 12)
	b_margin.add_theme_constant_override("margin_right", 14)
	b_margin.add_theme_constant_override("margin_bottom", 14)
	_badges_scroll.add_child(b_margin)

	_badges_grid = GridContainer.new()
	_badges_grid.name = "BadgesGrid"
	_badges_grid.columns = 3
	_badges_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_badges_grid.add_theme_constant_override("h_separation", 14)
	_badges_grid.add_theme_constant_override("v_separation", 14)
	b_margin.add_child(_badges_grid)

	_empty_filter_lbl = Label.new()
	_empty_filter_lbl.visible = false
	_empty_filter_lbl.position = Vector2(40, 230)
	_empty_filter_lbl.size = Vector2(1528, 80)
	_empty_filter_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_filter_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_filter_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_empty_filter_lbl.add_theme_font_size_override("font_size", 28)
	_empty_filter_lbl.text = "No cats match this filter yet. Win a scenario to add cats to your Cat-alogue!"
	cat_frame.add_child(_empty_filter_lbl)

	_empty_badges_lbl = Label.new()
	_empty_badges_lbl.name = "EmptyBadgesLabel"
	_empty_badges_lbl.visible = false
	_empty_badges_lbl.position = Vector2(40, 220)
	_empty_badges_lbl.size = Vector2(1528, 90)
	_empty_badges_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_badges_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_badges_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_empty_badges_lbl.add_theme_font_size_override("font_size", 26)
	_empty_badges_lbl.text = "No badges discovered yet! Finish runs to uncover rare and funny end-game badges."
	cat_frame.add_child(_empty_badges_lbl)

	_recovery_help_popup = RichTextLabel.new()
	_recovery_help_popup.name = "RecoveryHelpPopup"
	_recovery_help_popup.visible = false
	_recovery_help_popup.z_index = 200
	_recovery_help_popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_recovery_help_popup.bbcode_enabled = true
	_recovery_help_popup.scroll_active = false
	_recovery_help_popup.fit_content = true
	_recovery_help_popup.position = Vector2(170, 174)
	_recovery_help_popup.size = Vector2(490, 104)
	_recovery_help_popup.add_theme_stylebox_override("normal", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 14, 3, 8, 14, 10))
	_recovery_help_popup.add_theme_color_override("default_color", UIStyle.INK_DARK)
	_recovery_help_popup.add_theme_font_size_override("normal_font_size", 20)
	_recovery_help_popup.text = "Copy this code and paste it into [b]Link Device[/b] on another browser or device to keep the same CatGame account and leaderboard profile."
	panel.add_child(_recovery_help_popup)

func _style_line_edit(ed: LineEdit) -> void:
	ed.add_theme_stylebox_override("normal", UIStyle.make_panel_style(Color.WHITE, UIStyle.WOOD_BORDER, 10, 2, 0, 10, 4))
	ed.add_theme_stylebox_override("focus", UIStyle.make_panel_style(Color.WHITE, UIStyle.POP_TEXT_ON_CREAM, 10, 3, 0, 10, 4))
	ed.add_theme_color_override("font_color", UIStyle.INK_DARK)
	ed.add_theme_color_override("font_placeholder_color", UIStyle.INK_MUTED)
	ed.add_theme_color_override("caret_color", UIStyle.WOOD_DARK)
	ed.add_theme_font_size_override("font_size", 22)

func _add_stat_tile(parent: Control, caption: String, initial_val: String, val_color: Color, x_pos: int, width: int) -> Label:
	var tile = Panel.new()
	tile.position = Vector2(x_pos, 18)
	tile.size = Vector2(width, 132)
	tile.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, Color(0.48, 0.29, 0.16, 0.35), 14, 2, 2, 0, 0))
	parent.add_child(tile)

	var cap = Label.new()
	cap.text = caption
	cap.position = Vector2(8, 16)
	cap.size = Vector2(width - 16, 34)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	cap.add_theme_font_size_override("font_size", 20)
	tile.add_child(cap)

	var val = Label.new()
	val.text = initial_val
	val.position = Vector2(8, 56)
	val.size = Vector2(width - 16, 56)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val.add_theme_color_override("font_color", val_color)
	val.add_theme_font_size_override("font_size", 32)
	tile.add_child(val)
	return val

func _make_filter_button(btn_name: String, label_text: String, pos: Vector2, sz: Vector2, mode: int) -> Button:
	var btn = Button.new()
	btn.name = btn_name
	btn.text = label_text
	btn.position = pos
	btn.size = sz
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(btn, "cream", 20, 14)
	btn.pressed.connect(func(): set_filter_mode(mode))
	return btn

func _ensure_catalogue_grid_built() -> void:
	if _grid_built:
		return
	_grid_built = true
	_cat_cards.clear()
	for cat in _catalogue_cats:
		var slot = Panel.new()
		slot.custom_minimum_size = Vector2(206, 198)
		slot.mouse_filter = Control.MOUSE_FILTER_PASS
		_catalogue_grid.add_child(slot)

		var cat_node = CatInHouseScene.instantiate()
		cat_node.cat = cat
		cat_node.show_name = true
		cat_node.mouse_filter = Control.MOUSE_FILTER_PASS
		cat_node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cat_node.position = Vector2(20, 8)
		slot.add_child(cat_node)

		var name_lbl = cat_node.get_node_or_null("CatLabel")
		if name_lbl is Label:
			name_lbl.position = Vector2(-12, 134)
			name_lbl.size = Vector2(188, 50)
			name_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
			name_lbl.add_theme_font_size_override("font_size", 18)

		var win_badge = Panel.new()
		win_badge.name = "WinBadge"
		win_badge.z_index = 1001
		win_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		win_badge.position = Vector2(126, 102)
		win_badge.size = Vector2(72, 30)
		win_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#1E6B40"), UIStyle.CASH_COLOR, 10, 2, 0, 0, 0))
		slot.add_child(win_badge)

		var win_lbl = Label.new()
		win_lbl.name = "WinBadgeLabel"
		win_lbl.size = Vector2(72, 30)
		win_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		win_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		win_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		win_lbl.add_theme_color_override("font_color", UIStyle.CREAM_BG)
		win_lbl.add_theme_font_size_override("font_size", 15)
		win_badge.add_child(win_lbl)

		_cat_cards.append({
			"cat": cat,
			"slot": slot,
			"cat_node": cat_node,
			"win_badge": win_badge,
			"win_lbl": win_lbl,
		})

func set_active_tab(tab: int) -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_active_tab = tab
	var on_cat: bool = (_active_tab == ProfileTab.CATALOGUE)
	UIStyle.style_button(_tab_catalogue_btn, "amber" if on_cat else "cream", 22, 14)
	UIStyle.style_button(_tab_badges_btn, "cream" if on_cat else "amber", 22, 14)
	_filter_all_btn.visible = on_cat
	_filter_won_btn.visible = on_cat
	_filter_unwon_btn.visible = on_cat
	_catalogue_scroll.visible = on_cat
	_badges_scroll.visible = not on_cat
	_refresh_badges_tab()
	_refresh_catalogue_cards()

func set_filter_mode(mode: int) -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_filter_mode = mode
	UIStyle.style_button(_filter_all_btn, "amber" if mode == FilterMode.ALL else "cream", 20, 14)
	UIStyle.style_button(_filter_won_btn, "amber" if mode == FilterMode.WON else "cream", 20, 14)
	UIStyle.style_button(_filter_unwon_btn, "amber" if mode == FilterMode.UNWON else "cream", 20, 14)
	_refresh_catalogue_cards()

func _refresh_greeting() -> void:
	var uname = SaveManager.get_username().strip_edges()
	var cname = SaveManager.get_catname().strip_edges()
	if not uname.is_empty() and not cname.is_empty():
		_greeting_lbl.text = "%s  &  %s" % [uname, cname]
	elif not uname.is_empty():
		_greeting_lbl.text = "Player: %s" % uname
	elif not cname.is_empty():
		_greeting_lbl.text = "Cat: %s" % cname
	else:
		_greeting_lbl.text = "Set your leaderboard & cat names below!"

func _refresh_career_stats() -> void:
	var overall: Dictionary = SaveManager.get_overall_stats()
	var wr: int = int(overall.get("win_rate", -1))
	_win_rate_val.text = "%d%%" % wr if wr >= 0 else "-"
	_wl_val.text = "%dW – %dL" % [int(overall.get("total_wins", 0)), int(overall.get("total_losses", 0))]
	_scenarios_val.text = "%d / %d ✓" % [int(overall.get("scenarios_cleared", 0)), int(overall.get("total_presets", 10))]
	_streak_val.text = "★ %d" % int(overall.get("best_streak", 0))

func _refresh_catalogue_cards() -> void:
	var won_count = 0
	var visible_count = 0
	for entry in _cat_cards:
		var cat: Cat = entry["cat"]
		var slot: Panel = entry["slot"]
		var cat_node: Node = entry["cat_node"]
		var win_badge: Panel = entry["win_badge"]
		var win_lbl: Label = entry["win_lbl"]

		var wins: int = SaveManager.get_cat_win_count(cat.name)
		var has_won = wins > 0
		if has_won:
			won_count += 1

		var should_show = true
		if _filter_mode == FilterMode.WON and not has_won:
			should_show = false
		elif _filter_mode == FilterMode.UNWON and has_won:
			should_show = false
		slot.visible = should_show
		if should_show:
			visible_count += 1

		if has_won:
			var border_col = Color("#D4A024") if cat.star else UIStyle.CASH_COLOR
			slot.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, border_col, 14, 3, 2, 0, 0))
			cat_node.modulate = Color.WHITE
			win_badge.visible = true
			win_lbl.text = "✓ ×%d" % wins if wins > 1 else "✓ Won"
		else:
			slot.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#EFE4D1"), Color(0.48, 0.29, 0.16, 0.26), 14, 2, 0, 0, 0))
			cat_node.modulate = Color(0.62, 0.56, 0.50, 0.62)
			win_badge.visible = false

	if _active_tab == ProfileTab.CATALOGUE:
		_catalogue_header.text = "Cat-alogue: Won with %d / %d Cats" % [won_count, _cat_cards.size()]
		_empty_filter_lbl.visible = visible_count == 0
		_empty_badges_lbl.visible = false
	else:
		_empty_filter_lbl.visible = false
	if is_instance_valid(_catalogue_scroll):
		_catalogue_scroll.scroll_vertical = 0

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

func _resolve_badge_icon_texture(meta: Dictionary) -> Texture2D:
	var icon_path: String = str(meta.get("icon_path", ""))
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		var loaded = load(icon_path)
		if loaded is Texture2D:
			return loaded
	var cat_tres: String = str(meta.get("cat_tres", ""))
	if not cat_tres.is_empty() and ResourceLoader.exists(cat_tres):
		var c = load(cat_tres)
		if c is Cat:
			return RunStatsGraphScript.get_cat_icon_texture(c)
	return null

func _make_badge_collection_card(meta: Dictionary, earned_count: int) -> PanelContainer:
	var achieved: bool = earned_count > 0
	var is_challenge: bool = str(meta.get("tier", "rare")) == "challenge"
	var pal = UIStyle.get_challenge_gold_palette() if is_challenge else _badge_palette(str(meta.get("accent", "amber")))
	var card = PanelContainer.new()
	card.name = "BadgeCard_" + str(meta.get("id", "unknown"))
	card.set_meta("achieved", achieved)
	card.custom_minimum_size = Vector2(506, 102)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var ghost_bg = Color("#EFE4D1")
	var ghost_border = Color(0.48, 0.29, 0.16, 0.24)
	var ghost_tile_bg = Color("#E5D8C2")
	var ghost_tile_border = Color(0.48, 0.29, 0.16, 0.20)
	var ghost_tag = Color(0.46, 0.36, 0.28, 0.58)
	var ghost_title = Color(0.35, 0.25, 0.18, 0.64)
	var ghost_desc = Color(0.45, 0.36, 0.29, 0.58)
	var ghost_icon_mod = Color(0.58, 0.52, 0.46, 0.46)

	if achieved and is_challenge:
		card.add_theme_stylebox_override("panel", UIStyle.make_challenge_gold_style(14, 12, 8))
	elif achieved:
		card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(pal["bg"], pal["border"], 14, 2, 2, 12, 8))
	else:
		card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(ghost_bg, ghost_border, 14, 2, 0, 12, 8))

	var hbox = HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	card.add_child(hbox)

	var tile = PanelContainer.new()
	tile.custom_minimum_size = Vector2(66, 66)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_theme_stylebox_override(
		"panel",
		UIStyle.make_panel_style(
			pal["tile"] if achieved else ghost_tile_bg,
			pal["border"] if achieved else ghost_tile_border,
			12,
			2,
			0,
			4,
			4
		)
	)
	var tex: Texture2D = _resolve_badge_icon_texture(meta)
	if tex != null:
		var tr = TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if not achieved:
			tr.modulate = ghost_icon_mod
		tile.add_child(tr)
	else:
		var bl = Label.new()
		bl.text = str(meta.get("badge_text", "★"))
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		bl.add_theme_color_override("font_color", pal["tag"] if achieved else ghost_tag)
		bl.add_theme_font_size_override("font_size", 22)
		tile.add_child(bl)
	hbox.add_child(tile)

	var mid = VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_theme_constant_override("separation", 2)
	hbox.add_child(mid)

	var tier_lbl = Label.new()
	tier_lbl.name = "TierLabel"
	tier_lbl.text = "★ BADGE" if str(meta.get("tier", "rare")) == "rare" else "★ CHALLENGE"
	tier_lbl.add_theme_color_override("font_color", pal["tag"] if achieved else ghost_tag)
	tier_lbl.add_theme_font_size_override("font_size", 12)
	mid.add_child(tier_lbl)

	var name_str: String = str(meta.get("name", ""))
	var title_lbl = Label.new()
	title_lbl.name = "BadgeNameLabel"
	title_lbl.text = name_str
	title_lbl.clip_text = true
	title_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK if achieved else ghost_title)
	title_lbl.add_theme_font_size_override("font_size", 17 if name_str.length() >= 22 else 20)
	mid.add_child(title_lbl)

	var desc_lbl = Label.new()
	desc_lbl.name = "BadgeDescLabel"
	desc_lbl.text = str(meta.get("description", ""))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED if achieved else ghost_desc)
	desc_lbl.add_theme_font_size_override("font_size", 14)
	mid.add_child(desc_lbl)

	var count_pill = PanelContainer.new()
	count_pill.name = "CountPill"
	count_pill.custom_minimum_size = Vector2(64, 42)
	count_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_panel_style(
			pal["tile"] if achieved else ghost_tile_bg,
			pal["border"] if achieved else ghost_tile_border,
			12,
			2,
			0,
			10,
			4
		)
	)
	var count_lbl = Label.new()
	count_lbl.name = "CountLabel"
	count_lbl.text = "×%d" % earned_count
	count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_lbl.add_theme_color_override("font_color", pal["tag"] if achieved else ghost_tag)
	count_lbl.add_theme_font_size_override("font_size", 20)
	count_pill.add_child(count_lbl)
	hbox.add_child(count_pill)

	return card

func _refresh_badges_tab() -> void:
	if not is_instance_valid(_badges_grid):
		return
	for ch in _badges_grid.get_children():
		_badges_grid.remove_child(ch)
		ch.queue_free()

	var catalog: Array[Dictionary] = RunStats.get_badge_catalog()
	var earned_map: Dictionary = SaveManager.get_earned_badges() if SaveManager.has_method("get_earned_badges") else {}
	var catalog_by_id: Dictionary = {}
	var order_index: Dictionary = {}
	for i in range(catalog.size()):
		var bid: String = str(catalog[i]["id"])
		catalog_by_id[bid] = catalog[i]
		order_index[bid] = i

	var discovered: Array[Dictionary] = []
	var discovered_ids: Dictionary = {}
	var total_times: int = 0
	for raw_id in earned_map.keys():
		var bid: String = str(raw_id).strip_edges().to_lower()
		var cnt: int = int(earned_map[raw_id])
		if cnt <= 0:
			continue
		total_times += cnt
		discovered_ids[bid] = true
		var meta: Dictionary
		if catalog_by_id.has(bid):
			meta = catalog_by_id[bid]
		else:
			meta = {
				"id": bid,
				"name": bid.replace("_", " ").capitalize(),
				"description": "End-game badge earned during a run.",
				"cat_tres": "",
				"icon_path": "",
				"badge_text": "★",
				"accent": "amber",
				"tier": "rare",
			}
		discovered.append({
			"meta": meta,
			"count": cnt,
			"order": int(order_index.get(bid, 9999)),
		})

	discovered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["count"]) != int(b["count"]):
			return int(a["count"]) > int(b["count"])
		return int(a["order"]) < int(b["order"])
	)

	var disc_count: int = discovered.size()
	var total_catalog: int = catalog.size()
	if is_instance_valid(_tab_badges_btn):
		_tab_badges_btn.text = "★ Badges (%d)" % disc_count if disc_count > 0 else "★ Badges"

	# Show achieved badges on top, then all unachieved badges below in ghostly form
	for entry in discovered:
		_badges_grid.add_child(_make_badge_collection_card(entry["meta"], int(entry["count"])))
	for meta in catalog:
		var bid: String = str(meta["id"])
		if not discovered_ids.has(bid):
			_badges_grid.add_child(_make_badge_collection_card(meta, 0))

	if _active_tab == ProfileTab.BADGES:
		if total_times > disc_count:
			_catalogue_header.text = "Badges: %d / %d Seen  ·  %d Total" % [disc_count, total_catalog, total_times]
		else:
			_catalogue_header.text = "Badges: %d / %d Seen" % [disc_count, total_catalog]
		_empty_badges_lbl.visible = false
		_empty_filter_lbl.visible = false
	else:
		_empty_badges_lbl.visible = false
	if is_instance_valid(_badges_scroll):
		_badges_scroll.scroll_vertical = 0
	if is_instance_valid(_badges_scroll):
		_badges_scroll.scroll_vertical = 0

func _on_identity_ready(_code: String) -> void:
	_refresh_recovery_code()

func _on_stats_synced() -> void:
	if not is_instance_valid(self) or not visible:
		return
	_player_name_edit.text = SaveManager.get_username()
	_cat_name_edit.text = SaveManager.get_catname()
	_refresh_greeting()
	_refresh_career_stats()
	_refresh_badges_tab()
	_refresh_catalogue_cards()

func _refresh_recovery_code() -> void:
	if not is_instance_valid(_recovery_code_lbl):
		return
	var bc = get_node_or_null("/root/BackendClient")
	var code: String = ""
	if bc != null and bc.has_method("get_recovery_code"):
		code = str(bc.get_recovery_code()).strip_edges()
	if code.is_empty():
		_recovery_code_lbl.text = "Offline / Not Linked"
		if is_instance_valid(_copy_recovery_btn):
			_copy_recovery_btn.disabled = true
	else:
		_recovery_code_lbl.text = code
		if is_instance_valid(_copy_recovery_btn):
			_copy_recovery_btn.disabled = false

func _on_recovery_help_mouse_entered() -> void:
	if is_instance_valid(_recovery_help_popup):
		_recovery_help_popup.visible = true

func _on_recovery_help_mouse_exited() -> void:
	if is_instance_valid(_recovery_help_popup):
		_recovery_help_popup.visible = false

func _on_recovery_help_pressed() -> void:
	if is_instance_valid(_recovery_help_popup):
		_recovery_help_popup.visible = not _recovery_help_popup.visible

func open_profile() -> void:
	_ensure_catalogue_grid_built()
	_player_name_edit.text = SaveManager.get_username()
	_cat_name_edit.text = SaveManager.get_catname()
	_save_status_lbl.text = ""
	if is_instance_valid(_link_status_lbl):
		_link_status_lbl.text = ""
	if is_instance_valid(_link_code_edit):
		_link_code_edit.text = ""
	if is_instance_valid(_recovery_help_popup):
		_recovery_help_popup.visible = false
	_refresh_greeting()
	_refresh_career_stats()
	_refresh_recovery_code()
	set_filter_mode(_filter_mode)
	set_active_tab(_active_tab)
	move_to_front()
	visible = true

func close_profile() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	if is_instance_valid(_recovery_help_popup):
		_recovery_help_popup.visible = false
	var bc = get_node_or_null("/root/BackendClient")
	if bc != null and bc.has_method("clear_pending_paste"):
		bc.clear_pending_paste()
	visible = false

func _on_save_names_pressed() -> void:
	var new_user = _player_name_edit.text.strip_edges()
	var new_cat = _cat_name_edit.text.strip_edges()
	SaveManager.save_username(new_user)
	SaveManager.save_catname(new_cat)
	_refresh_greeting()
	_save_status_lbl.text = "Saved ✓"
	var bc = get_node_or_null("/root/BackendClient")
	if bc != null and bc.has_method("sync_profile"):
		await bc.sync_profile(new_user, new_cat)
		if not is_instance_valid(self):
			return
	emit_signal("profile_saved")

func _on_copy_recovery_pressed() -> void:
	var bc = get_node_or_null("/root/BackendClient")
	if bc == null or not bc.has_method("get_recovery_code"):
		return
	var code = str(bc.get_recovery_code()).strip_edges()
	if code.is_empty():
		return
	DisplayServer.clipboard_set(code)
	_copy_recovery_btn.text = "Copied!"
	get_tree().create_timer(1.4).timeout.connect(func():
		if is_instance_valid(self) and is_instance_valid(_copy_recovery_btn):
			_copy_recovery_btn.text = "Copy"
	)

func _on_link_edit_menu_id_pressed(menu_id: int) -> void:
	if menu_id == LineEdit.MENU_PASTE and OS.has_feature("web"):
		_on_paste_link_pressed()

func _on_paste_link_pressed() -> void:
	if not is_instance_valid(_link_code_edit):
		return
	var bc = get_node_or_null("/root/BackendClient")
	if OS.has_feature("web") and bc != null and bc.has_method("request_web_paste"):
		bc.request_web_paste(Callable(self, "_apply_pasted_link_code"), "Paste Recovery Code", "CAT-XXXX-XXXX-XXXX")
	else:
		_apply_pasted_link_code(DisplayServer.clipboard_get())

func _apply_pasted_link_code(raw_text: String) -> void:
	if not is_instance_valid(_link_code_edit):
		return
	var cleaned: String = raw_text.replace("\r", "").replace("\n", "").replace("\t", "").strip_edges()
	if cleaned.is_empty():
		if is_instance_valid(_link_status_lbl):
			_link_status_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
			_link_status_lbl.text = "Clipboard empty"
		return
	_link_code_edit.text = cleaned
	_link_code_edit.grab_focus()
	_link_code_edit.caret_column = _link_code_edit.text.length()
	if is_instance_valid(_link_status_lbl):
		_link_status_lbl.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
		_link_status_lbl.text = "Pasted! Click Link"

func _on_link_device_pressed() -> void:
	if not is_instance_valid(_link_code_edit):
		return
	var code = _link_code_edit.text.strip_edges()
	if code.is_empty():
		_link_status_lbl.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
		_link_status_lbl.text = "Enter a code first"
		return
	var bc = get_node_or_null("/root/BackendClient")
	if bc == null or not bc.has_method("recover_account"):
		_link_status_lbl.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
		_link_status_lbl.text = "Backend unavailable"
		return
	_link_device_btn.disabled = true
	_link_status_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_link_status_lbl.text = "Linking..."
	var result: Dictionary = await bc.recover_account(code)
	if not is_instance_valid(self):
		return
	_link_device_btn.disabled = false
	if bool(result.get("ok", false)):
		_player_name_edit.text = SaveManager.get_username()
		_cat_name_edit.text = SaveManager.get_catname()
		_link_code_edit.text = ""
		_refresh_greeting()
		_refresh_career_stats()
		_refresh_badges_tab()
		_refresh_catalogue_cards()
		_refresh_recovery_code()
		_link_status_lbl.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
		_link_status_lbl.text = "Device Linked ✓"
		emit_signal("profile_saved")
	else:
		_link_status_lbl.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
		_link_status_lbl.text = str(result.get("error", "Invalid code"))
