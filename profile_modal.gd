extends Control

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const CatInHouseScene = preload("res://cat_in_house.tscn")
const CatInHouseScript = preload("res://cat_in_house.gd")
const RunStatsGraphScript = preload("res://run_stats_graph.gd")

signal profile_saved

enum FilterMode { ALL = 0, WON = 1, UNWON = 2, STAR = 3 }
enum BadgeFilter { ALL = 0, UNLOCKED = 1, LOCKED = 2, CHALLENGE = 3 }
enum ProfileTab { CATALOGUE = 0, BADGES = 1, SYNC = 2 }

var _catalogue_cats: Array[Cat] = []
var _grid_built: bool = false
var _filter_mode: int = FilterMode.ALL
var _badge_filter: int = BadgeFilter.ALL
var _active_tab: int = ProfileTab.CATALOGUE
var _cat_search_query: String = ""
var _recovery_revealed: bool = false
var _saved_username: String = ""
var _saved_catname: String = ""

var _greeting_lbl: Label = null
var _player_name_edit: LineEdit = null
var _cat_name_edit: LineEdit = null
var _save_btn: Button = null
var _save_status_lbl: Label = null

var _win_rate_val: Label = null
var _wl_sub_lbl: Label = null
var _scenarios_val: Label = null
var _streak_val: Label = null
var _collection_val: Label = null

var _recovery_code_lbl: Label = null
var _reveal_recovery_btn: Button = null
var _copy_recovery_btn: Button = null
var _link_code_edit: LineEdit = null
var _paste_link_btn: Button = null
var _link_device_btn: Button = null
var _link_status_lbl: Label = null

var _tab_catalogue_btn: Button = null
var _tab_badges_btn: Button = null
var _tab_sync_btn: Button = null
var _catalogue_header: Label = null
var _cat_search_edit: LineEdit = null
var _filter_all_btn: Button = null
var _filter_won_btn: Button = null
var _filter_unwon_btn: Button = null
var _filter_star_btn: Button = null
var _bfilter_all_btn: Button = null
var _bfilter_unlocked_btn: Button = null
var _bfilter_locked_btn: Button = null
var _bfilter_challenge_btn: Button = null
var _catalogue_grid: GridContainer = null
var _catalogue_scroll: ScrollContainer = null
var _badges_scroll: ScrollContainer = null
var _badges_grid: GridContainer = null
var _sync_pane: Control = null
var _empty_filter_lbl: Label = null
var _empty_badges_lbl: Label = null
var _cat_cards: Array[Dictionary] = []

func _ready() -> void:
	visible = false
	z_index = UIStyle.Z_MODAL
	size = Vector2(1920, 1080)
	_build_ui()

func _exit_tree() -> void:
	UIStyle.set_modal_active(self, false)

func _unhandled_input(event: InputEvent) -> void:
	# Escape only (never right-click!) so LineEdit right-click Paste context menu works cleanly
	if visible and event.is_action_pressed("ui_cancel"):
		close_profile()
		get_viewport().set_input_as_handled()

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
	# Unified clickable modal scrim
	var dim := UIStyle.make_modal_scrim(close_profile, Vector2(1920, 1080))
	add_child(dim)

	# Main Cozy Storybook v2 modal card
	var panel = Panel.new()
	panel.name = "ProfilePanel"
	panel.position = Vector2(120, 52)
	panel.size = Vector2(1680, 976)
	UIStyle.apply_modal_card_style(panel, 22, 0, 0)
	add_child(panel)

	# Header: Title + Compact Identity Pill + Neutral Cream Close (no green clash with Save!)
	var title = Label.new()
	title.text = "Profile & Collection"
	title.position = Vector2(36, 14)
	title.size = Vector2(440, 54)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title.add_theme_font_size_override("font_size", 38)
	panel.add_child(title)

	_greeting_lbl = Label.new()
	_greeting_lbl.name = "GreetingLabel"
	_greeting_lbl.position = Vector2(488, 22)
	_greeting_lbl.size = Vector2(560, 40)
	_greeting_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_greeting_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_greeting_lbl.add_theme_font_size_override("font_size", 21)
	_greeting_lbl.clip_text = true
	panel.add_child(_greeting_lbl)

	var hint_lbl := Label.new()
	hint_lbl.text = "Press Enter to save names · Esc to close"
	hint_lbl.position = Vector2(1040, 22)
	hint_lbl.size = Vector2(444, 40)
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	hint_lbl.add_theme_font_size_override("font_size", 17)
	panel.add_child(hint_lbl)

	var close_btn := Button.new()
	close_btn.name = "CloseProfileButton"
	close_btn.text = "× Close"
	close_btn.position = Vector2(1504, 16)
	close_btn.size = Vector2(140, 48)
	close_btn.tooltip_text = "Close Profile (Esc)"
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(close_btn, "cream", 22, 14)
	close_btn.pressed.connect(close_profile)
	panel.add_child(close_btn)

	var div := UIStyle.make_divider(1608.0, 2.0)
	div.position = Vector2(36, 76)
	panel.add_child(div)

	# Top-Left: Compact Editable Names Card (Enter-to-save + dirty state)
	var names_card = Panel.new()
	names_card.name = "NamesCard"
	names_card.position = Vector2(36, 90)
	names_card.size = Vector2(780, 146)
	names_card.add_theme_stylebox_override("panel", UIStyle.make_well_style(16, 0, 0))
	panel.add_child(names_card)

	var p_lbl = Label.new()
	p_lbl.text = "Leaderboard Name"
	p_lbl.position = Vector2(20, 12)
	p_lbl.size = Vector2(284, 28)
	p_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	p_lbl.add_theme_font_size_override("font_size", 17)
	names_card.add_child(p_lbl)

	_player_name_edit = LineEdit.new()
	_player_name_edit.name = "PlayerNameEdit"
	_player_name_edit.placeholder_text = "Enter leaderboard name..."
	_player_name_edit.max_length = 28
	_player_name_edit.position = Vector2(20, 42)
	_player_name_edit.size = Vector2(290, 48)
	_style_line_edit(_player_name_edit)
	_player_name_edit.text_changed.connect(func(_t: String): _update_save_dirty_state())
	_player_name_edit.text_submitted.connect(func(_t: String): _on_save_names_pressed())
	names_card.add_child(_player_name_edit)

	var c_lbl = Label.new()
	c_lbl.text = "Favorite Cat Name"
	c_lbl.position = Vector2(326, 12)
	c_lbl.size = Vector2(284, 28)
	c_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	c_lbl.add_theme_font_size_override("font_size", 17)
	names_card.add_child(c_lbl)

	_cat_name_edit = LineEdit.new()
	_cat_name_edit.name = "CatNameEdit"
	_cat_name_edit.placeholder_text = "Your cat's name..."
	_cat_name_edit.max_length = 28
	_cat_name_edit.position = Vector2(326, 42)
	_cat_name_edit.size = Vector2(290, 48)
	_style_line_edit(_cat_name_edit)
	_cat_name_edit.text_changed.connect(func(_t: String): _update_save_dirty_state())
	_cat_name_edit.text_submitted.connect(func(_t: String): _on_save_names_pressed())
	names_card.add_child(_cat_name_edit)

	_save_btn = Button.new()
	_save_btn.name = "SaveNamesButton"
	_save_btn.text = "Save"
	_save_btn.position = Vector2(630, 40)
	_save_btn.size = Vector2(132, 52)
	_save_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_save_btn, "green", 22, 14)
	_save_btn.pressed.connect(_on_save_names_pressed)
	names_card.add_child(_save_btn)

	_save_status_lbl = Label.new()
	_save_status_lbl.name = "SaveStatusLabel"
	_save_status_lbl.text = "Shown on scenario leaderboards & victory cards."
	_save_status_lbl.position = Vector2(20, 102)
	_save_status_lbl.size = Vector2(740, 32)
	_save_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_save_status_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_save_status_lbl.add_theme_font_size_override("font_size", 17)
	names_card.add_child(_save_status_lbl)

	# Top-Right: Overall Career Stats Card (4 crisp non-overflowing KPI tiles!)
	var stats_card = Panel.new()
	stats_card.name = "CareerStatsCard"
	stats_card.position = Vector2(836, 90)
	stats_card.size = Vector2(808, 146)
	stats_card.add_theme_stylebox_override("panel", UIStyle.make_well_style(16, 0, 0))
	panel.add_child(stats_card)

	var tile_w := 184
	var tile_gap := 12
	var start_x := 18
	var wr_tile := _add_stat_tile(stats_card, "Win Rate", "-", "0W · 0L", UIStyle.CASH_TEXT_ON_CREAM, start_x, tile_w, 30)
	_win_rate_val = wr_tile["val"]
	_wl_sub_lbl = wr_tile["sub"]

	var sc_tile := _add_stat_tile(stats_card, "Scenarios", "✓0 · ★0 · ★★0", "of 10 presets", UIStyle.WOOD_DARK, start_x + (tile_w + tile_gap), tile_w, 19)
	_scenarios_val = sc_tile["val"]

	var st_tile := _add_stat_tile(stats_card, "Best Streak", "0", "consecutive wins", UIStyle.POP_TEXT_ON_CREAM, start_x + (tile_w + tile_gap) * 2, tile_w, 30)
	_streak_val = st_tile["val"]

	var col_tile := _add_stat_tile(stats_card, "Cat-alogue", "0 / 54", "cats won with", UIStyle.ABILITY_COLOR_ON_CREAM, start_x + (tile_w + tile_gap) * 3, tile_w, 26)
	_collection_val = col_tile["val"]

	var bc = get_node_or_null("/root/BackendClient")
	if bc != null and bc.has_signal("identity_ready") and not bc.identity_ready.is_connected(_on_identity_ready):
		bc.identity_ready.connect(_on_identity_ready)
	if SaveManager.has_signal("stats_synced") and not SaveManager.stats_synced.is_connected(_on_stats_synced):
		SaveManager.stats_synced.connect(_on_stats_synced)

	# 3-Tab Segmented Bar + Context Filters (Reclaims +118px for CollectionFrame!)
	_tab_catalogue_btn = Button.new()
	_tab_catalogue_btn.name = "TabCatalogueButton"
	_tab_catalogue_btn.text = "Cat-alogue"
	_tab_catalogue_btn.position = Vector2(36, 250)
	_tab_catalogue_btn.size = Vector2(184, 46)
	_tab_catalogue_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_tab_catalogue_btn, "amber", 20, 14)
	_tab_catalogue_btn.pressed.connect(func(): set_active_tab(ProfileTab.CATALOGUE))
	panel.add_child(_tab_catalogue_btn)

	_tab_badges_btn = Button.new()
	_tab_badges_btn.name = "TabBadgesButton"
	_tab_badges_btn.text = "★ Badges"
	_tab_badges_btn.position = Vector2(228, 250)
	_tab_badges_btn.size = Vector2(198, 46)
	_tab_badges_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_tab_badges_btn, "cream", 20, 14)
	_tab_badges_btn.pressed.connect(func(): set_active_tab(ProfileTab.BADGES))
	panel.add_child(_tab_badges_btn)

	_tab_sync_btn = Button.new()
	_tab_sync_btn.name = "TabSyncButton"
	_tab_sync_btn.text = "Account & Sync"
	_tab_sync_btn.position = Vector2(434, 250)
	_tab_sync_btn.size = Vector2(210, 46)
	_tab_sync_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_tab_sync_btn, "cream", 20, 14)
	_tab_sync_btn.pressed.connect(func(): set_active_tab(ProfileTab.SYNC))
	panel.add_child(_tab_sync_btn)

	_catalogue_header = Label.new()
	_catalogue_header.name = "CatalogueHeader"
	_catalogue_header.text = "Cat-alogue: Won with 0 / 0 Cats"
	_catalogue_header.position = Vector2(660, 250)
	_catalogue_header.size = Vector2(360, 46)
	_catalogue_header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_catalogue_header.clip_text = true
	_catalogue_header.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_catalogue_header.add_theme_font_size_override("font_size", 21)
	panel.add_child(_catalogue_header)

	# Cat-alogue Search & 4 Filter Buttons (All / Won ✓ / Unwon / ★ Star)
	_cat_search_edit = LineEdit.new()
	_cat_search_edit.name = "CatalogueSearchEdit"
	_cat_search_edit.placeholder_text = "Search cats..."
	_cat_search_edit.max_length = 28
	_cat_search_edit.position = Vector2(1010, 252)
	_cat_search_edit.size = Vector2(186, 42)
	_style_line_edit(_cat_search_edit)
	_cat_search_edit.add_theme_font_size_override("font_size", 18)
	_cat_search_edit.text_changed.connect(func(txt: String):
		_cat_search_query = txt.strip_edges().to_lower()
		_refresh_catalogue_cards()
	)
	panel.add_child(_cat_search_edit)

	_filter_all_btn = _make_filter_button("FilterAllButton", "All", Vector2(1206, 252), Vector2(84, 42), FilterMode.ALL)
	_filter_won_btn = _make_filter_button("FilterWonButton", "Won ✓", Vector2(1298, 252), Vector2(114, 42), FilterMode.WON)
	_filter_unwon_btn = _make_filter_button("FilterUnwonButton", "Unwon", Vector2(1420, 252), Vector2(112, 42), FilterMode.UNWON)
	_filter_star_btn = _make_filter_button("FilterStarButton", "★ Star", Vector2(1540, 252), Vector2(104, 42), FilterMode.STAR)
	panel.add_child(_filter_all_btn)
	panel.add_child(_filter_won_btn)
	panel.add_child(_filter_unwon_btn)
	panel.add_child(_filter_star_btn)

	# Badges 4 Filter Buttons (replaces 500px empty void!)
	_bfilter_all_btn = _make_badge_filter_button("BadgeFilterAll", "All", Vector2(1106, 252), Vector2(84, 42), BadgeFilter.ALL)
	_bfilter_unlocked_btn = _make_badge_filter_button("BadgeFilterUnlocked", "Unlocked", Vector2(1198, 252), Vector2(138, 42), BadgeFilter.UNLOCKED)
	_bfilter_locked_btn = _make_badge_filter_button("BadgeFilterLocked", "Locked", Vector2(1344, 252), Vector2(116, 42), BadgeFilter.LOCKED)
	_bfilter_challenge_btn = _make_badge_filter_button("BadgeFilterChallenge", "★ Challenges", Vector2(1468, 252), Vector2(176, 42), BadgeFilter.CHALLENGE)
	panel.add_child(_bfilter_all_btn)
	panel.add_child(_bfilter_unlocked_btn)
	panel.add_child(_bfilter_locked_btn)
	panel.add_child(_bfilter_challenge_btn)

	# Spacious Collection Frame (+118px taller: 1608x640!)
	var cat_frame = Panel.new()
	cat_frame.name = "CollectionFrame"
	cat_frame.position = Vector2(36, 308)
	cat_frame.size = Vector2(1608, 638)
	cat_frame.add_theme_stylebox_override("panel", UIStyle.make_well_style(16, 0, 0))
	panel.add_child(cat_frame)

	_catalogue_scroll = ScrollContainer.new()
	_catalogue_scroll.name = "CatalogueScroll"
	_catalogue_scroll.position = Vector2(10, 10)
	_catalogue_scroll.size = Vector2(1588, 618)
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
	_badges_scroll.size = Vector2(1588, 618)
	_badges_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cat_frame.add_child(_badges_scroll)

	var b_margin = MarginContainer.new()
	b_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_margin.add_theme_constant_override("margin_left", 12)
	b_margin.add_theme_constant_override("margin_top", 12)
	b_margin.add_theme_constant_override("margin_right", 16)
	b_margin.add_theme_constant_override("margin_bottom", 14)
	_badges_scroll.add_child(b_margin)

	_badges_grid = GridContainer.new()
	_badges_grid.name = "BadgesGrid"
	_badges_grid.columns = 3
	_badges_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_badges_grid.add_theme_constant_override("h_separation", 16)
	_badges_grid.add_theme_constant_override("v_separation", 14)
	b_margin.add_child(_badges_grid)

	# Tab 3: Dedicated Account & Sync Pane (Masked Recovery Code + Spacious Link Device!)
	_build_sync_pane(cat_frame)

	_empty_filter_lbl = Label.new()
	_empty_filter_lbl.visible = false
	_empty_filter_lbl.position = Vector2(40, 260)
	_empty_filter_lbl.size = Vector2(1528, 80)
	_empty_filter_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_filter_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_filter_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_empty_filter_lbl.add_theme_font_size_override("font_size", 26)
	_empty_filter_lbl.text = "No cats match this filter yet. Win a scenario to add cats to your Cat-alogue!"
	cat_frame.add_child(_empty_filter_lbl)

	_empty_badges_lbl = Label.new()
	_empty_badges_lbl.name = "EmptyBadgesLabel"
	_empty_badges_lbl.visible = false
	_empty_badges_lbl.position = Vector2(40, 260)
	_empty_badges_lbl.size = Vector2(1528, 80)
	_empty_badges_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_badges_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_badges_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_empty_badges_lbl.add_theme_font_size_override("font_size", 26)
	_empty_badges_lbl.text = "No badges match this filter yet! Finish runs to unlock rare and challenge badges."
	cat_frame.add_child(_empty_badges_lbl)

func _build_sync_pane(parent_frame: Control) -> void:
	_sync_pane = Control.new()
	_sync_pane.name = "SyncPane"
	_sync_pane.visible = false
	_sync_pane.position = Vector2(20, 20)
	_sync_pane.size = Vector2(1568, 598)
	parent_frame.add_child(_sync_pane)

	# Left Card: Masked Recovery Code + Reveal / Copy
	var rec_card := Panel.new()
	rec_card.name = "RecoveryCard"
	rec_card.position = Vector2(12, 24)
	rec_card.size = Vector2(758, 370)
	rec_card.add_theme_stylebox_override("panel", UIStyle.make_card_style(18, 0, 0, 3))
	_sync_pane.add_child(rec_card)

	var rec_title := Label.new()
	rec_title.text = "Your Account Recovery Code"
	rec_title.position = Vector2(28, 24)
	rec_title.size = Vector2(700, 42)
	rec_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	rec_title.add_theme_font_size_override("font_size", 28)
	rec_card.add_child(rec_title)

	var rec_desc := RichTextLabel.new()
	rec_desc.bbcode_enabled = true
	rec_desc.scroll_active = false
	rec_desc.position = Vector2(28, 76)
	rec_desc.size = Vector2(700, 88)
	rec_desc.add_theme_color_override("default_color", UIStyle.INK_MUTED)
	UIStyle.apply_rich_text_fonts(rec_desc, 20, 20)
	rec_desc.text = "Copy this code and paste it into [b]Link Another Device[/b] on another browser or device to keep the same CatGame stats, Cat-alogue, badges, and leaderboard profile."
	rec_card.add_child(rec_desc)

	var code_well := Panel.new()
	code_well.position = Vector2(28, 182)
	code_well.size = Vector2(702, 76)
	code_well.add_theme_stylebox_override("panel", UIStyle.make_well_style(14, 0, 0))
	rec_card.add_child(code_well)

	_recovery_code_lbl = Label.new()
	_recovery_code_lbl.name = "RecoveryCodeLabel"
	_recovery_code_lbl.text = "-"
	_recovery_code_lbl.position = Vector2(20, 14)
	_recovery_code_lbl.size = Vector2(416, 48)
	_recovery_code_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_recovery_code_lbl.clip_text = true
	_recovery_code_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_recovery_code_lbl.add_theme_font_size_override("font_size", 25)
	code_well.add_child(_recovery_code_lbl)

	_reveal_recovery_btn = Button.new()
	_reveal_recovery_btn.name = "RevealRecoveryButton"
	_reveal_recovery_btn.text = "Reveal"
	_reveal_recovery_btn.position = Vector2(448, 15)
	_reveal_recovery_btn.size = Vector2(114, 46)
	_reveal_recovery_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_reveal_recovery_btn, "cream", 20, 12)
	_reveal_recovery_btn.pressed.connect(func():
		_recovery_revealed = not _recovery_revealed
		_refresh_recovery_code()
	)
	code_well.add_child(_reveal_recovery_btn)

	_copy_recovery_btn = Button.new()
	_copy_recovery_btn.name = "CopyRecoveryButton"
	_copy_recovery_btn.text = "Copy"
	_copy_recovery_btn.position = Vector2(572, 15)
	_copy_recovery_btn.size = Vector2(114, 46)
	_copy_recovery_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_copy_recovery_btn, "cream", 20, 12)
	_copy_recovery_btn.pressed.connect(_on_copy_recovery_pressed)
	code_well.add_child(_copy_recovery_btn)

	var privacy_lbl := Label.new()
	privacy_lbl.text = "Masked by default so screenshots and streams stay private."
	privacy_lbl.position = Vector2(28, 276)
	privacy_lbl.size = Vector2(702, 34)
	privacy_lbl.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
	privacy_lbl.add_theme_font_size_override("font_size", 18)
	rec_card.add_child(privacy_lbl)

	# Right Card: Link Another Device (Spacious single-line LineEdit + Paste + Link)
	var link_card := Panel.new()
	link_card.name = "DeviceLinkCard"
	link_card.position = Vector2(798, 24)
	link_card.size = Vector2(758, 370)
	link_card.add_theme_stylebox_override("panel", UIStyle.make_card_style(18, 0, 0, 3))
	_sync_pane.add_child(link_card)

	var link_title := Label.new()
	link_title.text = "Link Another Device"
	link_title.position = Vector2(28, 24)
	link_title.size = Vector2(700, 42)
	link_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	link_title.add_theme_font_size_override("font_size", 28)
	link_card.add_child(link_title)

	var link_desc := RichTextLabel.new()
	link_desc.bbcode_enabled = true
	link_desc.scroll_active = false
	link_desc.position = Vector2(28, 76)
	link_desc.size = Vector2(700, 88)
	link_desc.add_theme_color_override("default_color", UIStyle.INK_MUTED)
	UIStyle.apply_rich_text_fonts(link_desc, 20, 20)
	link_desc.text = "Paste a recovery code from another device to adopt its CatGame account here. Right-click Paste, [b]Ctrl/Cmd+V[/b], and the [b]Paste[/b] button all work cleanly."
	link_card.add_child(link_desc)

	_link_code_edit = LineEdit.new()
	_link_code_edit.name = "LinkCodeEdit"
	_link_code_edit.placeholder_text = "CAT-XXXX-XXXX-XXXX"
	_link_code_edit.max_length = 32
	_link_code_edit.position = Vector2(28, 194)
	_link_code_edit.size = Vector2(448, 52)
	_style_line_edit(_link_code_edit)
	_link_code_edit.text_submitted.connect(func(_t: String): _on_link_device_pressed())
	if _link_code_edit.get_menu() != null:
		_link_code_edit.get_menu().id_pressed.connect(_on_link_edit_menu_id_pressed)
	link_card.add_child(_link_code_edit)

	_paste_link_btn = Button.new()
	_paste_link_btn.name = "PasteLinkButton"
	_paste_link_btn.text = "Paste"
	_paste_link_btn.focus_mode = Control.FOCUS_NONE
	_paste_link_btn.position = Vector2(488, 194)
	_paste_link_btn.size = Vector2(114, 52)
	_paste_link_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_paste_link_btn, "cream", 20, 12)
	_paste_link_btn.pressed.connect(_on_paste_link_pressed)
	link_card.add_child(_paste_link_btn)

	_link_device_btn = Button.new()
	_link_device_btn.name = "LinkDeviceButton"
	_link_device_btn.text = "Link"
	_link_device_btn.position = Vector2(614, 194)
	_link_device_btn.size = Vector2(116, 52)
	_link_device_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_link_device_btn, "amber", 21, 12)
	_link_device_btn.pressed.connect(_on_link_device_pressed)
	link_card.add_child(_link_device_btn)

	_link_status_lbl = Label.new()
	_link_status_lbl.name = "LinkStatusLabel"
	_link_status_lbl.text = ""
	_link_status_lbl.position = Vector2(28, 268)
	_link_status_lbl.size = Vector2(702, 40)
	_link_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_link_status_lbl.clip_text = true
	_link_status_lbl.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
	_link_status_lbl.add_theme_font_size_override("font_size", 20)
	link_card.add_child(_link_status_lbl)

func _style_line_edit(ed: LineEdit) -> void:
	ed.add_theme_stylebox_override("normal", UIStyle.make_panel_style(Color.WHITE, UIStyle.WOOD_BORDER, 10, 2, 0, 10, 4))
	ed.add_theme_stylebox_override("focus", UIStyle.make_panel_style(Color.WHITE, UIStyle.FOCUS_RING_LIGHT, 10, 3, 0, 10, 4))
	ed.add_theme_color_override("font_color", UIStyle.INK_DARK)
	ed.add_theme_color_override("font_placeholder_color", UIStyle.INK_MUTED)
	ed.add_theme_color_override("caret_color", UIStyle.WOOD_DARK)
	ed.add_theme_font_size_override("font_size", 21)

func _add_stat_tile(parent: Control, caption: String, initial_val: String, sub_text: String, val_color: Color, x_pos: int, width: int, val_font_size: int = 30) -> Dictionary:
	var tile = Panel.new()
	tile.position = Vector2(x_pos, 14)
	tile.size = Vector2(width, 118)
	tile.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_SUBTLE, 14, 2, 2, 0, 0))
	parent.add_child(tile)

	var cap = Label.new()
	cap.text = caption
	cap.position = Vector2(8, 10)
	cap.size = Vector2(width - 16, 26)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	cap.add_theme_font_size_override("font_size", 17)
	tile.add_child(cap)

	var val = Label.new()
	val.text = initial_val
	val.position = Vector2(6, 38)
	val.size = Vector2(width - 12, 46)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val.clip_text = true
	val.add_theme_color_override("font_color", val_color)
	val.add_theme_font_size_override("font_size", val_font_size)
	tile.add_child(val)

	var sub = Label.new()
	sub.text = sub_text
	sub.position = Vector2(8, 86)
	sub.size = Vector2(width - 16, 24)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sub.clip_text = true
	sub.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	sub.add_theme_font_size_override("font_size", 15)
	tile.add_child(sub)
	return {"val": val, "sub": sub}

func _make_filter_button(btn_name: String, label_text: String, pos: Vector2, sz: Vector2, mode: int) -> Button:
	var btn = Button.new()
	btn.name = btn_name
	btn.text = label_text
	btn.position = pos
	btn.size = sz
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(btn, "cream", 18, 12)
	btn.pressed.connect(func(): set_filter_mode(mode))
	return btn

func _make_badge_filter_button(btn_name: String, label_text: String, pos: Vector2, sz: Vector2, mode: int) -> Button:
	var btn = Button.new()
	btn.name = btn_name
	btn.text = label_text
	btn.position = pos
	btn.size = sz
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(btn, "cream", 18, 12)
	btn.pressed.connect(func(): set_badge_filter(mode))
	return btn

func _realign_catalogue_cat_node(cat_node: Node) -> void:
	# Hide built-in StarIcon (we render clean top-left StarTag clear of top-right WinBadge)
	var star_ic := cat_node.get_node_or_null("StarIcon")
	if star_ic is CanvasItem:
		star_ic.visible = false
	# Inset internal pills so they never touch the 3px slot border and clear top-left chip cleanly
	for n_name in ["PopularityLabel", "CashLabel"]:
		var nd := cat_node.get_node_or_null(n_name)
		if nd is Control or nd is Node2D:
			nd.position.x += 18.0
			nd.position.y += 12.0
	for n_name in ["AbilityIcon", "NoiseIcon", "NoiseIcon2"]:
		var nd := cat_node.get_node_or_null(n_name)
		if nd is Control or nd is Node2D:
			nd.position.x += 18.0
			nd.position.y += 18.0
	if "_pop_pill" in cat_node and is_instance_valid(cat_node._pop_pill):
		cat_node._pop_pill.position += Vector2(18.0, 12.0)
	if "_cash_pill" in cat_node and is_instance_valid(cat_node._cash_pill):
		cat_node._cash_pill.position += Vector2(18.0, 12.0)
	if "_ability_badge" in cat_node and is_instance_valid(cat_node._ability_badge):
		cat_node._ability_badge.position += Vector2(18.0, 18.0)
	if "_noise_badge" in cat_node and is_instance_valid(cat_node._noise_badge):
		cat_node._noise_badge.position += Vector2(18.0, 18.0)
	if "_noise_count_label" in cat_node and is_instance_valid(cat_node._noise_count_label):
		cat_node._noise_count_label.position += Vector2(18.0, 18.0)

func _ensure_catalogue_grid_built() -> void:
	if _grid_built:
		return
	_grid_built = true
	_cat_cards.clear()
	for cat in _catalogue_cats:
		var slot = Panel.new()
		slot.custom_minimum_size = Vector2(210, 206)
		slot.mouse_filter = Control.MOUSE_FILTER_PASS
		_catalogue_grid.add_child(slot)

		# Center AnimatedSprite (local x=104) -> slot x = 2 + 104 = 106 (dead-center of 210px slot!)
		var cat_node = CatInHouseScene.instantiate()
		cat_node.cat = cat
		cat_node.show_name = false
		cat_node.mouse_filter = Control.MOUSE_FILTER_PASS
		cat_node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cat_node.position = Vector2(2, 22)
		slot.add_child(cat_node)
		_realign_catalogue_cat_node(cat_node)

		# Top-left Cost / Star / Starter chip
		var tag_pill := PanelContainer.new()
		tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_pill.position = Vector2(8, 6)
		tag_pill.size = Vector2(74, 24)
		var tag_lbl := Label.new()
		tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_lbl.add_theme_font_size_override("font_size", 13)
		if cat.star:
			tag_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFE17D"), Color("#C98200"), 8, 2, 0, 4, 1))
			tag_lbl.text = "★ Star"
			tag_lbl.add_theme_color_override("font_color", Color("#7A4A00"))
		elif cat.cost > 0:
			tag_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#3F2433"), Color("#C98200"), 8, 2, 0, 4, 1))
			tag_lbl.text = "%d Pop" % cat.cost
			tag_lbl.add_theme_color_override("font_color", UIStyle.POP_COLOR)
		else:
			tag_pill.add_theme_stylebox_override("panel", UIStyle.make_well_style(8, 4, 1))
			tag_lbl.text = "Starter"
			tag_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
		tag_pill.add_child(tag_lbl)
		slot.add_child(tag_pill)

		# Top-right WinBadge (clear of cat sprite feet!)
		var win_badge = PanelContainer.new()
		win_badge.name = "WinBadge"
		win_badge.z_index = 20
		win_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		win_badge.position = Vector2(130, 6)
		win_badge.size = Vector2(72, 24)
		win_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.BTN_GREEN, UIStyle.BTN_GREEN_BORDER, 9, 2, 0, 6, 1))
		slot.add_child(win_badge)

		var win_lbl = Label.new()
		win_lbl.name = "WinBadgeLabel"
		win_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		win_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		win_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		win_lbl.add_theme_color_override("font_color", Color.WHITE)
		win_lbl.add_theme_font_size_override("font_size", 13)
		win_badge.add_child(win_lbl)

		# Crisp separate CatNameLabel at bottom (never dimmed unreadable on unwon cards!)
		var name_lbl := Label.new()
		name_lbl.name = "CardNameLabel"
		name_lbl.text = cat.name
		name_lbl.position = Vector2(8, 162)
		name_lbl.size = Vector2(194, 38)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.clip_text = true
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
		name_lbl.add_theme_font_size_override("font_size", 17)
		slot.add_child(name_lbl)

		_cat_cards.append({
			"cat": cat,
			"slot": slot,
			"cat_node": cat_node,
			"name_lbl": name_lbl,
			"win_badge": win_badge,
			"win_lbl": win_lbl,
		})

func set_active_tab(tab: int) -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_active_tab = tab
	var on_cat: bool = (_active_tab == ProfileTab.CATALOGUE)
	var on_badges: bool = (_active_tab == ProfileTab.BADGES)
	var on_sync: bool = (_active_tab == ProfileTab.SYNC)
	UIStyle.style_button(_tab_catalogue_btn, "amber" if on_cat else "cream", 20, 14)
	UIStyle.style_button(_tab_badges_btn, "amber" if on_badges else "cream", 20, 14)
	UIStyle.style_button(_tab_sync_btn, "amber" if on_sync else "cream", 20, 14)

	_cat_search_edit.visible = on_cat
	_filter_all_btn.visible = on_cat
	_filter_won_btn.visible = on_cat
	_filter_unwon_btn.visible = on_cat
	_filter_star_btn.visible = on_cat

	_bfilter_all_btn.visible = on_badges
	_bfilter_unlocked_btn.visible = on_badges
	_bfilter_locked_btn.visible = on_badges
	_bfilter_challenge_btn.visible = on_badges

	_catalogue_scroll.visible = on_cat
	_badges_scroll.visible = on_badges
	_sync_pane.visible = on_sync
	_empty_filter_lbl.visible = false
	_empty_badges_lbl.visible = false

	if on_cat:
		_update_cat_filter_styles()
		_refresh_catalogue_cards()
	elif on_badges:
		_update_badge_filter_styles()
		_refresh_badges_tab()
	else:
		_catalogue_header.text = "Account Recovery & Device Sync"
		_refresh_recovery_code()

func set_filter_mode(mode: int) -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_filter_mode = mode
	_update_cat_filter_styles()
	if _active_tab == ProfileTab.CATALOGUE:
		_refresh_catalogue_cards()

func _update_cat_filter_styles() -> void:
	UIStyle.style_button(_filter_all_btn, "amber" if _filter_mode == FilterMode.ALL else "cream", 18, 12)
	UIStyle.style_button(_filter_won_btn, "amber" if _filter_mode == FilterMode.WON else "cream", 18, 12)
	UIStyle.style_button(_filter_unwon_btn, "amber" if _filter_mode == FilterMode.UNWON else "cream", 18, 12)
	UIStyle.style_button(_filter_star_btn, "amber" if _filter_mode == FilterMode.STAR else "cream", 18, 12)

func set_badge_filter(mode: int) -> void:
	_badge_filter = mode
	_update_badge_filter_styles()
	if _active_tab == ProfileTab.BADGES:
		_refresh_badges_tab()

func _update_badge_filter_styles() -> void:
	UIStyle.style_button(_bfilter_all_btn, "amber" if _badge_filter == BadgeFilter.ALL else "cream", 18, 12)
	UIStyle.style_button(_bfilter_unlocked_btn, "amber" if _badge_filter == BadgeFilter.UNLOCKED else "cream", 18, 12)
	UIStyle.style_button(_bfilter_locked_btn, "amber" if _badge_filter == BadgeFilter.LOCKED else "cream", 18, 12)
	UIStyle.style_button(_bfilter_challenge_btn, "amber" if _badge_filter == BadgeFilter.CHALLENGE else "cream", 18, 12)

func _update_save_dirty_state() -> void:
	if not is_instance_valid(_save_btn):
		return
	var cur_u := _player_name_edit.text.strip_edges()
	var cur_c := _cat_name_edit.text.strip_edges()
	var dirty := (cur_u != _saved_username) or (cur_c != _saved_catname)
	_save_btn.disabled = not dirty
	if dirty:
		_save_btn.text = "Save"
		_save_status_lbl.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
		_save_status_lbl.text = "Unsaved changes - press Enter or click Save."
	else:
		_save_btn.text = "Saved ✓"
		_save_status_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
		_save_status_lbl.text = "Shown on scenario leaderboards & victory cards."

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
	_wl_sub_lbl.text = "%dW · %dL" % [int(overall.get("total_wins", 0)), int(overall.get("total_losses", 0))]

	var cleared := 0
	var mastered := 0
	var gold := 0
	for sid in GameConstants.PRESET_SCENARIO_IDS:
		var st = SaveManager.get_stats_for_scenario(sid)
		if st != null and int(st.get("wins", 0)) > 0:
			cleared += 1
			if GameConstants.is_scenario_gold_mastered(st):
				mastered += 1
				gold += 1
			elif GameConstants.is_scenario_mastered(st):
				mastered += 1
	_scenarios_val.text = "✓%d · ★%d · ★★%d" % [cleared, mastered, gold]
	_streak_val.text = "%d" % int(overall.get("best_streak", 0))

	var won_cats_n := 0
	for entry in _cat_cards:
		if SaveManager.get_cat_win_count(entry["cat"].name) > 0:
			won_cats_n += 1
	var total_cats_n := _cat_cards.size() if not _cat_cards.is_empty() else _catalogue_cats.size()
	_collection_val.text = "%d / %d" % [won_cats_n, total_cats_n]

func _refresh_catalogue_cards() -> void:
	var won_count = 0
	var visible_count = 0
	for entry in _cat_cards:
		var cat: Cat = entry["cat"]
		var slot: Panel = entry["slot"]
		var cat_node: Node = entry["cat_node"]
		var name_lbl: Label = entry["name_lbl"]
		var win_badge: Control = entry["win_badge"]
		var win_lbl: Label = entry["win_lbl"]

		var wins: int = SaveManager.get_cat_win_count(cat.name)
		var has_won = wins > 0
		if has_won:
			won_count += 1

		var should_show = true
		if not _cat_search_query.is_empty() and not cat.name.to_lower().contains(_cat_search_query):
			should_show = false
		if should_show:
			if _filter_mode == FilterMode.WON and not has_won:
				should_show = false
			elif _filter_mode == FilterMode.UNWON and has_won:
				should_show = false
			elif _filter_mode == FilterMode.STAR and not cat.star:
				should_show = false
		slot.visible = should_show
		if should_show:
			visible_count += 1

		if has_won:
			var border_col = Color("#C98200") if cat.star else UIStyle.CASH_PILL_BORDER
			slot.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, border_col, 14, 3, 2, 0, 0))
			cat_node.modulate = Color.WHITE
			name_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
			win_badge.visible = true
			win_lbl.text = "✓ ×%d" % wins if wins > 1 else "✓ Won"
		else:
			slot.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#EFE4D1"), Color(0.48, 0.29, 0.16, 0.24), 14, 2, 0, 0, 0))
			cat_node.modulate = Color(0.60, 0.54, 0.48, 0.56)
			name_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
			win_badge.visible = false

	if is_instance_valid(_collection_val):
		_collection_val.text = "%d / %d" % [won_count, _cat_cards.size()]

	if _active_tab == ProfileTab.CATALOGUE:
		_catalogue_header.text = "Won with %d / %d Cats" % [won_count, _cat_cards.size()]
		_empty_filter_lbl.visible = visible_count == 0
		_empty_badges_lbl.visible = false
	if is_instance_valid(_catalogue_scroll):
		_catalogue_scroll.scroll_vertical = 0

static func _badge_palette(accent: String) -> Dictionary:
	match accent:
		"pop":
			return {"bg": Color("#FFF8E1"), "border": Color("#C98200"), "tag": UIStyle.POP_TEXT_ON_CREAM, "tile": Color("#FFF2C2")}
		"cash", "green":
			return {"bg": Color("#ECFBF1"), "border": Color("#1D7340"), "tag": UIStyle.CASH_TEXT_ON_CREAM, "tile": Color("#D7F5E3")}
		"purple":
			return {"bg": Color("#F6EEFE"), "border": Color("#7C3AED"), "tag": UIStyle.ABILITY_COLOR_ON_CREAM, "tile": Color("#EAD9FD")}
		"coral", "red":
			return {"bg": Color("#FFF0EE"), "border": Color("#C62828"), "tag": UIStyle.NOISE_COLOR, "tile": Color("#FFE0DC")}
		_:
			return {"bg": Color("#FFF4E0"), "border": Color("#C98200"), "tag": UIStyle.POP_TEXT_ON_CREAM, "tile": Color("#FDE6BC")}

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
	card.custom_minimum_size = Vector2(490, 112)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var ghost_bg = Color("#EFE4D1")
	var ghost_border = Color(0.48, 0.29, 0.16, 0.24)
	var ghost_tile_bg = Color("#E5D8C2")
	var ghost_tile_border = Color(0.48, 0.29, 0.16, 0.22)
	var ghost_tag = Color(0.42, 0.32, 0.25, 0.72)
	var ghost_title = Color(0.32, 0.22, 0.16, 0.78)
	var ghost_desc = Color(0.40, 0.31, 0.25, 0.72)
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
	tile.custom_minimum_size = Vector2(70, 70)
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
	tier_lbl.add_theme_font_size_override("font_size", 14)
	mid.add_child(tier_lbl)

	var name_str: String = str(meta.get("name", ""))
	var title_lbl = Label.new()
	title_lbl.name = "BadgeNameLabel"
	title_lbl.text = name_str
	title_lbl.clip_text = true
	title_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK if achieved else ghost_title)
	title_lbl.add_theme_font_size_override("font_size", 18 if name_str.length() >= 22 else 20)
	mid.add_child(title_lbl)

	var desc_lbl = Label.new()
	desc_lbl.name = "BadgeDescLabel"
	desc_lbl.text = str(meta.get("description", ""))
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED if achieved else ghost_desc)
	desc_lbl.add_theme_font_size_override("font_size", 16)
	mid.add_child(desc_lbl)

	var count_pill = PanelContainer.new()
	count_pill.name = "CountPill"
	count_pill.custom_minimum_size = Vector2(62, 44)
	count_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count_pill.add_theme_stylebox_override(
		"panel",
		UIStyle.make_panel_style(
			pal["tile"] if achieved else ghost_tile_bg,
			pal["border"] if achieved else ghost_tile_border,
			12,
			2,
			0,
			8,
			4
		)
	)
	if achieved:
		var count_lbl = Label.new()
		count_lbl.name = "CountLabel"
		count_lbl.text = "×%d" % earned_count
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		count_lbl.add_theme_color_override("font_color", pal["tag"])
		count_lbl.add_theme_font_size_override("font_size", 20)
		count_pill.add_child(count_lbl)
	else:
		# Crisp padlock icon on locked cards (instead of noisy "×0"!)
		var lock_tr := TextureRect.new()
		lock_tr.name = "LockIcon"
		lock_tr.texture = UIStyle.create_padlock_icon(22)
		lock_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lock_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		lock_tr.custom_minimum_size = Vector2(22, 22)
		lock_tr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lock_tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lock_tr.modulate = ghost_tag
		count_pill.add_child(lock_tr)
	hbox.add_child(count_pill)

	if achieved and is_challenge:
		card.add_child(UIStyle.create_challenge_sparkle_overlay())

	return card

func _update_badge_tab_button_count() -> void:
	var earned_map: Dictionary = SaveManager.get_earned_badges() if SaveManager.has_method("get_earned_badges") else {}
	var disc := 0
	for k in earned_map.keys():
		if int(earned_map[k]) > 0:
			disc += 1
	if is_instance_valid(_tab_badges_btn):
		_tab_badges_btn.text = "★ Badges (%d)" % disc if disc > 0 else "★ Badges"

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

	var rendered_count := 0
	for entry in discovered:
		var is_ch: bool = str(entry["meta"].get("tier", "rare")) == "challenge"
		if _badge_filter == BadgeFilter.LOCKED:
			continue
		if _badge_filter == BadgeFilter.CHALLENGE and not is_ch:
			continue
		_badges_grid.add_child(_make_badge_collection_card(entry["meta"], int(entry["count"])))
		rendered_count += 1

	for meta in catalog:
		var bid: String = str(meta["id"])
		if discovered_ids.has(bid):
			continue
		var is_ch: bool = str(meta.get("tier", "rare")) == "challenge"
		if _badge_filter == BadgeFilter.UNLOCKED:
			continue
		if _badge_filter == BadgeFilter.CHALLENGE and not is_ch:
			continue
		_badges_grid.add_child(_make_badge_collection_card(meta, 0))
		rendered_count += 1

	if _active_tab == ProfileTab.BADGES:
		if total_times > disc_count:
			_catalogue_header.text = "%d / %d Unlocked · %d Total" % [disc_count, total_catalog, total_times]
		else:
			_catalogue_header.text = "%d / %d Unlocked" % [disc_count, total_catalog]
		_empty_badges_lbl.visible = rendered_count == 0
		_empty_filter_lbl.visible = false
	if is_instance_valid(_badges_scroll):
		_badges_scroll.scroll_vertical = 0

func _on_identity_ready(_code: String) -> void:
	_refresh_recovery_code()

func _on_stats_synced() -> void:
	if not is_instance_valid(self) or not visible:
		return
	_saved_username = SaveManager.get_username().strip_edges()
	_saved_catname = SaveManager.get_catname().strip_edges()
	_player_name_edit.text = _saved_username
	_cat_name_edit.text = _saved_catname
	_update_save_dirty_state()
	_refresh_greeting()
	_refresh_career_stats()
	_update_badge_tab_button_count()
	if _active_tab == ProfileTab.BADGES:
		_refresh_badges_tab()
	elif _active_tab == ProfileTab.CATALOGUE:
		_refresh_catalogue_cards()

static func _mask_recovery_code(code: String) -> String:
	var trimmed := code.strip_edges()
	if trimmed.length() <= 8:
		return "••••••••"
	var parts := trimmed.split("-")
	if parts.size() >= 4:
		return "%s-••••-••••-%s" % [parts[0], parts[parts.size() - 1]]
	return trimmed.substr(0, 4) + "••••••••" + trimmed.substr(trimmed.length() - 4)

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
		if is_instance_valid(_reveal_recovery_btn):
			_reveal_recovery_btn.disabled = true
	else:
		_recovery_code_lbl.text = code if _recovery_revealed else _mask_recovery_code(code)
		if is_instance_valid(_copy_recovery_btn):
			_copy_recovery_btn.disabled = false
		if is_instance_valid(_reveal_recovery_btn):
			_reveal_recovery_btn.disabled = false
			_reveal_recovery_btn.text = "Hide" if _recovery_revealed else "Reveal"

func open_profile() -> void:
	_ensure_catalogue_grid_built()
	_saved_username = SaveManager.get_username().strip_edges()
	_saved_catname = SaveManager.get_catname().strip_edges()
	_player_name_edit.text = _saved_username
	_cat_name_edit.text = _saved_catname
	_recovery_revealed = false
	_update_save_dirty_state()
	if is_instance_valid(_link_status_lbl):
		_link_status_lbl.text = ""
	if is_instance_valid(_link_code_edit):
		_link_code_edit.text = ""
	_refresh_greeting()
	_refresh_career_stats()
	_update_badge_tab_button_count()
	_refresh_recovery_code()
	set_active_tab(_active_tab)
	move_to_front()
	visible = true
	UIStyle.set_modal_active(self, true)

func close_profile() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	var bc = get_node_or_null("/root/BackendClient")
	if bc != null and bc.has_method("clear_pending_paste"):
		bc.clear_pending_paste()
	visible = false
	UIStyle.set_modal_active(self, false)

func _on_save_names_pressed() -> void:
	var new_user = _player_name_edit.text.strip_edges()
	var new_cat = _cat_name_edit.text.strip_edges()
	SaveManager.save_username(new_user)
	SaveManager.save_catname(new_cat)
	_saved_username = new_user
	_saved_catname = new_cat
	_refresh_greeting()
	_save_btn.disabled = true
	_save_btn.text = "Saved ✓"
	_save_status_lbl.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
	_save_status_lbl.text = "Saved ✓ Profile updated!"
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
	_copy_recovery_btn.text = "Copied ✓"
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
		_link_status_lbl.text = "Pasted! Click Link or press Enter."

func _on_link_device_pressed() -> void:
	if not is_instance_valid(_link_code_edit):
		return
	var code = _link_code_edit.text.strip_edges()
	if code.is_empty():
		_link_status_lbl.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
		_link_status_lbl.text = "Enter a recovery code first."
		return
	var bc = get_node_or_null("/root/BackendClient")
	if bc == null or not bc.has_method("recover_account"):
		_link_status_lbl.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
		_link_status_lbl.text = "Backend unavailable."
		return
	_link_device_btn.disabled = true
	_link_status_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_link_status_lbl.text = "Linking..."
	var result: Dictionary = await bc.recover_account(code)
	if not is_instance_valid(self):
		return
	_link_device_btn.disabled = false
	if bool(result.get("ok", false)):
		_saved_username = SaveManager.get_username().strip_edges()
		_saved_catname = SaveManager.get_catname().strip_edges()
		_player_name_edit.text = _saved_username
		_cat_name_edit.text = _saved_catname
		_link_code_edit.text = ""
		_update_save_dirty_state()
		_refresh_greeting()
		_refresh_career_stats()
		_update_badge_tab_button_count()
		_refresh_recovery_code()
		if _active_tab == ProfileTab.BADGES:
			_refresh_badges_tab()
		elif _active_tab == ProfileTab.CATALOGUE:
			_refresh_catalogue_cards()
		_link_status_lbl.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
		_link_status_lbl.text = "Device Linked ✓"
		emit_signal("profile_saved")
	else:
		_link_status_lbl.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
		_link_status_lbl.text = str(result.get("error", "Invalid code"))
