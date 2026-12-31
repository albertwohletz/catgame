extends Control

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const CatInHouseScene = preload("res://cat_in_house.tscn")
const CatInHouseScript = preload("res://cat_in_house.gd")
const RunStatsGraphScript = preload("res://run_stats_graph.gd")
const CatTooltipScene = preload("res://cat_tooltip.tscn")

signal profile_saved

enum FilterMode { ALL = 0, WON = 1, UNWON = 2, STAR = 3 }
enum BadgeFilter { ALL = 0, UNLOCKED = 1, LOCKED = 2, CHALLENGE = 3 }
enum ProfileTab { CATALOGUE = 0, CAT_STATS = 1, BADGES = 2, SYNC = 3 }
enum CatStatsCategory { ALL = 0, SHOP = 1, STAR = 2, STARTER = 3 }
enum CatStatsSort { FAVORITE = 0, AVOIDED = 1, AVG_DECK = 2, POP_COPY = 3, CASH_COPY = 4, WIN_RATE = 5 }

var _catalogue_cats: Array[Cat] = []
var _cat_by_name: Dictionary = {}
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
var _tab_cat_stats_btn: Button = null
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
var _cat_stats_pane: Control = null
var _empty_filter_lbl: Label = null
var _empty_badges_lbl: Label = null
var _cat_cards: Array[Dictionary] = []

# Cat Stats tab state & widgets
var _cs_scenario_opt: OptionButton = null
var _cs_scenario_keys: Array[String] = []
var _cs_selected_scenario_key: String = "all"
var _cs_syncing_scenarios: bool = false
var _cs_category: int = CatStatsCategory.ALL
var _cs_sort: int = CatStatsSort.FAVORITE
var _cs_search_query: String = ""
var _cs_cat_filter_btns: Dictionary = {}
var _cs_sort_btns: Dictionary = {}
var _cs_search_edit: LineEdit = null
var _cs_spotlight_box: HBoxContainer = null
var _cs_insights_row: HBoxContainer = null
var _cs_table_scroll: ScrollContainer = null
var _cs_table_vbox: VBoxContainer = null
var _cs_status_box: Control = null
var _cs_status_lbl: Label = null
var _cs_retry_btn: Button = null
var _cs_empty_table_lbl: Label = null
var _cs_tooltip: PanelContainer = null
var _cs_pinned_node: Control = null
var _cs_loading: bool = false
var _cs_fetch_error: String = ""
var _cs_fetch_seq: int = 0

func _ready() -> void:
	visible = false
	z_index = UIStyle.Z_MODAL
	size = Vector2(1920, 1080)
	_build_ui()

func _exit_tree() -> void:
	UIStyle.set_modal_active(self, false)

func _input(event: InputEvent) -> void:
	if not visible or _cs_pinned_node == null:
		return
	var is_press: bool = false
	var ev_pos: Vector2 = Vector2.ZERO
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		is_press = true
		ev_pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		is_press = true
		ev_pos = event.position
	if is_press:
		if not is_instance_valid(_cs_pinned_node) or not _cs_pinned_node.get_global_rect().has_point(ev_pos):
			_hide_cs_tooltip()

func _unhandled_input(event: InputEvent) -> void:
	# Escape only (never right-click!) so LineEdit right-click Paste context menu works cleanly
	if visible and event.is_action_pressed("ui_cancel"):
		close_profile()
		get_viewport().set_input_as_handled()

func setup(cats: Array[Cat]) -> void:
	_catalogue_cats = cats.duplicate()
	_cat_by_name.clear()
	for c in _catalogue_cats:
		if c != null:
			var cname: String = RunStats.get_canonical_cat_name(c)
			if not cname.is_empty():
				_cat_by_name[cname] = c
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
	_greeting_lbl.size = Vector2(536, 40)
	_greeting_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_greeting_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_greeting_lbl.add_theme_font_size_override("font_size", 21)
	_greeting_lbl.clip_text = true
	_greeting_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	panel.add_child(_greeting_lbl)

	var hint_lbl := Label.new()
	hint_lbl.text = "Tap Save to update names · Tap outside or × to close" if UIStyle.is_mobile_web() else "Press Enter to save names · Esc to close"
	hint_lbl.position = Vector2(1040, 22)
	hint_lbl.size = Vector2(444, 40)
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_lbl.clip_text = true
	hint_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
	_save_status_lbl.clip_text = true
	_save_status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
	if SaveManager.has_signal("cat_stats_synced") and not SaveManager.cat_stats_synced.is_connected(_on_cat_stats_synced):
		SaveManager.cat_stats_synced.connect(_on_cat_stats_synced)

	# 4-Tab Segmented Bar + Context Filters (Reclaims +118px for CollectionFrame!)
	_tab_catalogue_btn = Button.new()
	_tab_catalogue_btn.name = "TabCatalogueButton"
	_tab_catalogue_btn.text = "Cat-alogue"
	_tab_catalogue_btn.position = Vector2(36, 250)
	_tab_catalogue_btn.size = Vector2(150, 46)
	_tab_catalogue_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_tab_catalogue_btn, "amber", 19, 14)
	_tab_catalogue_btn.pressed.connect(func(): set_active_tab(ProfileTab.CATALOGUE))
	panel.add_child(_tab_catalogue_btn)

	_tab_cat_stats_btn = Button.new()
	_tab_cat_stats_btn.name = "TabCatStatsButton"
	_tab_cat_stats_btn.text = "Cat Stats"
	_tab_cat_stats_btn.position = Vector2(194, 250)
	_tab_cat_stats_btn.size = Vector2(142, 46)
	_tab_cat_stats_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_tab_cat_stats_btn, "cream", 19, 14)
	_tab_cat_stats_btn.pressed.connect(func(): set_active_tab(ProfileTab.CAT_STATS))
	panel.add_child(_tab_cat_stats_btn)

	_tab_badges_btn = Button.new()
	_tab_badges_btn.name = "TabBadgesButton"
	_tab_badges_btn.text = "★ Badges"
	_tab_badges_btn.position = Vector2(344, 250)
	_tab_badges_btn.size = Vector2(186, 46)
	_tab_badges_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_tab_badges_btn, "cream", 19, 14)
	_tab_badges_btn.pressed.connect(func(): set_active_tab(ProfileTab.BADGES))
	panel.add_child(_tab_badges_btn)

	_tab_sync_btn = Button.new()
	_tab_sync_btn.name = "TabSyncButton"
	_tab_sync_btn.text = "Account & Sync"
	_tab_sync_btn.position = Vector2(538, 250)
	_tab_sync_btn.size = Vector2(196, 46)
	_tab_sync_btn.clip_text = true
	_tab_sync_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_tab_sync_btn, "cream", 18, 14)
	_tab_sync_btn.pressed.connect(func(): set_active_tab(ProfileTab.SYNC))
	panel.add_child(_tab_sync_btn)
	_tab_sync_btn.size = Vector2(196, 46)

	_catalogue_header = Label.new()
	_catalogue_header.name = "CatalogueHeader"
	_catalogue_header.text = "Won with 0 / 0 Cats"
	_catalogue_header.position = Vector2(746, 250)
	_catalogue_header.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_catalogue_header.clip_text = true
	_catalogue_header.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_catalogue_header.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_catalogue_header.add_theme_font_size_override("font_size", 19)
	panel.add_child(_catalogue_header)
	_catalogue_header.size = Vector2(250, 46)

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
	_lock_profile_filter_sizes()

	# Badges 4 Filter Buttons (replaces 500px empty void!)
	_bfilter_all_btn = _make_badge_filter_button("BadgeFilterAll", "All", Vector2(1106, 252), Vector2(84, 42), BadgeFilter.ALL)
	_bfilter_unlocked_btn = _make_badge_filter_button("BadgeFilterUnlocked", "Unlocked", Vector2(1198, 252), Vector2(138, 42), BadgeFilter.UNLOCKED)
	_bfilter_locked_btn = _make_badge_filter_button("BadgeFilterLocked", "Locked", Vector2(1344, 252), Vector2(116, 42), BadgeFilter.LOCKED)
	_bfilter_challenge_btn = _make_badge_filter_button("BadgeFilterChallenge", "★ Challenges", Vector2(1468, 252), Vector2(176, 42), BadgeFilter.CHALLENGE)
	panel.add_child(_bfilter_all_btn)
	panel.add_child(_bfilter_unlocked_btn)
	panel.add_child(_bfilter_locked_btn)
	panel.add_child(_bfilter_challenge_btn)
	_lock_badge_filter_sizes()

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

	# Tab 2: Cat Stats Analytics Pane
	_build_cat_stats_pane(cat_frame)

	# Tab 4: Dedicated Account & Sync Pane (Masked Recovery Code + Spacious Link Device!)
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

	_cs_tooltip = CatTooltipScene.instantiate()
	_cs_tooltip.name = "CatStatsTooltip"
	_cs_tooltip.tooltip_delay = 0.0
	_cs_tooltip.custom_minimum_size = Vector2(430, 0)
	add_child(_cs_tooltip)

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
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
	btn.set_meta("target_size", sz)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(btn, "cream", 17, 12)
	btn.pressed.connect(func(): set_filter_mode(mode))
	return btn

func _make_badge_filter_button(btn_name: String, label_text: String, pos: Vector2, sz: Vector2, mode: int) -> Button:
	var btn = Button.new()
	btn.name = btn_name
	btn.text = label_text
	btn.position = pos
	btn.size = sz
	btn.set_meta("target_size", sz)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(btn, "cream", 17, 12)
	btn.pressed.connect(func(): set_badge_filter(mode))
	return btn

func _lock_profile_filter_sizes() -> void:
	for btn in [_filter_all_btn, _filter_won_btn, _filter_unwon_btn, _filter_star_btn]:
		if is_instance_valid(btn) and btn.has_meta("target_size"):
			var sz: Vector2 = btn.get_meta("target_size")
			btn.size = sz

func _lock_badge_filter_sizes() -> void:
	for btn in [_bfilter_all_btn, _bfilter_unlocked_btn, _bfilter_locked_btn, _bfilter_challenge_btn]:
		if is_instance_valid(btn) and btn.has_meta("target_size"):
			var sz: Vector2 = btn.get_meta("target_size")
			btn.size = sz

func _realign_catalogue_cat_node(cat_node: Node) -> void:
	# Hide built-in StarIcon (we render clean top-left StarTag clear of top-right WinBadge)
	var star_ic := cat_node.get_node_or_null("StarIcon")
	if star_ic is CanvasItem:
		star_ic.visible = false
	# Inset internal pills cleanly and keep Pop/Cash clear below Ability/Noise orbs (Cat-Al-Gaib, Kirby Cat)
	var has_top_orb := false
	if "cat" in cat_node and cat_node.cat != null:
		has_top_orb = cat_node.cat.has_active_ability() or cat_node.cat.trouble != 0
	var orb_dy := 14.0
	var stat_dy := 24.0 if has_top_orb else 14.0
	for n_name in ["PopularityLabel", "CashLabel"]:
		var nd := cat_node.get_node_or_null(n_name)
		if nd is Control or nd is Node2D:
			nd.position.x += 18.0
			nd.position.y += stat_dy
	for n_name in ["AbilityIcon", "NoiseIcon", "NoiseIcon2"]:
		var nd := cat_node.get_node_or_null(n_name)
		if nd is Control or nd is Node2D:
			nd.position.x += 18.0
			nd.position.y += orb_dy
	if "_pop_pill" in cat_node and is_instance_valid(cat_node._pop_pill):
		cat_node._pop_pill.position += Vector2(18.0, stat_dy)
	if "_cash_pill" in cat_node and is_instance_valid(cat_node._cash_pill):
		cat_node._cash_pill.position += Vector2(18.0, stat_dy)
	if "_ability_badge" in cat_node and is_instance_valid(cat_node._ability_badge):
		cat_node._ability_badge.position += Vector2(18.0, orb_dy)
	if "_noise_badge" in cat_node and is_instance_valid(cat_node._noise_badge):
		cat_node._noise_badge.position += Vector2(18.0, orb_dy)
	if "_noise_count_label" in cat_node and is_instance_valid(cat_node._noise_count_label):
		cat_node._noise_count_label.position += Vector2(18.0, orb_dy)

func _ensure_catalogue_grid_built() -> void:
	if _grid_built:
		return
	_grid_built = true
	_cat_cards.clear()
	for cat in _catalogue_cats:
		var slot = Panel.new()
		slot.custom_minimum_size = Vector2(210, 206)
		slot.clip_contents = true
		slot.mouse_filter = Control.MOUSE_FILTER_PASS
		_catalogue_grid.add_child(slot)

		# Center AnimatedSprite (local x=104) -> slot x = 2 + 104 = 106 (dead-center of 210px slot!)
		var cat_node = CatInHouseScene.instantiate()
		cat_node.cat = cat
		cat_node.show_name = false
		cat_node.mouse_filter = Control.MOUSE_FILTER_PASS
		cat_node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var is_tall_cat := cat.name == "Stretch Cat" or cat.name == "Hero Cat"
		if is_tall_cat:
			cat_node.scale = Vector2(0.88, 0.88)
			cat_node.position = Vector2(14, 28)
		else:
			cat_node.position = Vector2(2, 22)
		slot.add_child(cat_node)
		_realign_catalogue_cat_node(cat_node)

		# Top-left Cost / Star / Starter chip (z_index=20 above tall sprites!)
		var tag_pill := PanelContainer.new()
		tag_pill.z_index = 20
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
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
	_hide_cs_tooltip()
	_active_tab = tab
	var on_cat: bool = (_active_tab == ProfileTab.CATALOGUE)
	var on_cat_stats: bool = (_active_tab == ProfileTab.CAT_STATS)
	var on_badges: bool = (_active_tab == ProfileTab.BADGES)
	var on_sync: bool = (_active_tab == ProfileTab.SYNC)
	UIStyle.style_button(_tab_catalogue_btn, "amber" if on_cat else "cream", 19, 14)
	UIStyle.style_button(_tab_cat_stats_btn, "amber" if on_cat_stats else "cream", 19, 14)
	UIStyle.style_button(_tab_badges_btn, "amber" if on_badges else "cream", 19, 14)
	UIStyle.style_button(_tab_sync_btn, "amber" if on_sync else "cream", 18, 14)
	_tab_sync_btn.size = Vector2(196, 46)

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
	if is_instance_valid(_cat_stats_pane):
		_cat_stats_pane.visible = on_cat_stats
	_badges_scroll.visible = on_badges
	_sync_pane.visible = on_sync
	_empty_filter_lbl.visible = false
	_empty_badges_lbl.visible = false

	if on_cat:
		_catalogue_header.size.x = 258.0
		_update_cat_filter_styles()
		_refresh_catalogue_cards()
	elif on_cat_stats:
		_catalogue_header.size.x = 898.0
		_refresh_cat_stats_tab()
	elif on_badges:
		_catalogue_header.size.x = 350.0
		_update_badge_filter_styles()
		_refresh_badges_tab()
	else:
		_catalogue_header.size.x = 898.0
		_catalogue_header.text = "Account Recovery & Device Sync"
		_refresh_recovery_code()

func set_filter_mode(mode: int) -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_filter_mode = mode
	_update_cat_filter_styles()
	if _active_tab == ProfileTab.CATALOGUE:
		_refresh_catalogue_cards()

func _update_cat_filter_styles() -> void:
	UIStyle.style_button(_filter_all_btn, "amber" if _filter_mode == FilterMode.ALL else "cream", 17, 12)
	UIStyle.style_button(_filter_won_btn, "amber" if _filter_mode == FilterMode.WON else "cream", 17, 12)
	UIStyle.style_button(_filter_unwon_btn, "amber" if _filter_mode == FilterMode.UNWON else "cream", 17, 12)
	UIStyle.style_button(_filter_star_btn, "amber" if _filter_mode == FilterMode.STAR else "cream", 17, 12)
	_lock_profile_filter_sizes()

func set_badge_filter(mode: int) -> void:
	_badge_filter = mode
	_update_badge_filter_styles()
	if _active_tab == ProfileTab.BADGES:
		_refresh_badges_tab()

func _update_badge_filter_styles() -> void:
	UIStyle.style_button(_bfilter_all_btn, "amber" if _badge_filter == BadgeFilter.ALL else "cream", 17, 12)
	UIStyle.style_button(_bfilter_unlocked_btn, "amber" if _badge_filter == BadgeFilter.UNLOCKED else "cream", 17, 12)
	UIStyle.style_button(_bfilter_locked_btn, "amber" if _badge_filter == BadgeFilter.LOCKED else "cream", 17, 12)
	UIStyle.style_button(_bfilter_challenge_btn, "amber" if _badge_filter == BadgeFilter.CHALLENGE else "cream", 17, 12)
	_lock_badge_filter_sizes()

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
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK if achieved else ghost_title)
	title_lbl.add_theme_font_size_override("font_size", 18 if name_str.length() >= 22 else 20)
	mid.add_child(title_lbl)

	var full_desc: String = str(meta.get("description", ""))
	card.tooltip_text = full_desc
	var desc_lbl = Label.new()
	desc_lbl.name = "BadgeDescLabel"
	desc_lbl.text = full_desc
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.clip_text = true
	desc_lbl.max_lines_visible = 2
	desc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	desc_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED if achieved else ghost_desc)
	desc_lbl.add_theme_font_size_override("font_size", 15)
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
	var dirty := (_player_name_edit.text.strip_edges() != _saved_username) or (_cat_name_edit.text.strip_edges() != _saved_catname)
	_saved_username = SaveManager.get_username().strip_edges()
	_saved_catname = SaveManager.get_catname().strip_edges()
	if not dirty:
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
	elif _active_tab == ProfileTab.CAT_STATS:
		_refresh_cat_stats_tab()

func _on_cat_stats_synced() -> void:
	if not is_instance_valid(self) or not visible:
		return
	_cs_fetch_error = ""
	if _active_tab == ProfileTab.CAT_STATS:
		_refresh_cat_stats_tab()

func _request_cat_stats_refresh() -> void:
	var bc = get_node_or_null("/root/BackendClient")
	if bc == null or not bc.has_method("fetch_player_cat_stats"):
		return
	_cs_fetch_seq += 1
	var req_seq: int = _cs_fetch_seq
	_cs_loading = true
	_cs_fetch_error = ""
	if visible and _active_tab == ProfileTab.CAT_STATS:
		_refresh_cat_stats_tab()
	var res: Dictionary = await bc.fetch_player_cat_stats()
	if not is_instance_valid(self) or req_seq != _cs_fetch_seq:
		return
	_cs_loading = false
	if not bool(res.get("ok", false)):
		_cs_fetch_error = str(res.get("error", "Could not load cat stats."))
	else:
		_cs_fetch_error = ""
	if visible and _active_tab == ProfileTab.CAT_STATS:
		_refresh_cat_stats_tab()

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
	_hide_cs_tooltip()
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
	visible = true
	UIStyle.raise_modal(get_parent(), self)
	UIStyle.trap_modal_focus(self)
	_request_cat_stats_refresh()

func close_profile() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_hide_cs_tooltip()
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
		_cs_selected_scenario_key = "all"
		if _active_tab == ProfileTab.BADGES:
			_refresh_badges_tab()
		elif _active_tab == ProfileTab.CATALOGUE:
			_refresh_catalogue_cards()
		elif _active_tab == ProfileTab.CAT_STATS:
			_refresh_cat_stats_tab()
		_request_cat_stats_refresh()
		_link_status_lbl.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
		_link_status_lbl.text = "Device Linked ✓"
		emit_signal("profile_saved")
	else:
		_link_status_lbl.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
		_link_status_lbl.text = str(result.get("error", "Invalid code"))

# ==============================================================================
# Cat Stats Analytics Tab
# ==============================================================================

static func _is_num(v: Variant) -> bool:
	return (v is int) or (v is float)

static func _fmt_pct(v: Variant) -> String:
	if not _is_num(v):
		return "-"
	return "%d%%" % int(round(float(v) * 100.0))

static func _fmt_delta_pct(v: Variant) -> String:
	if not _is_num(v):
		return "-"
	var pct: int = int(round(float(v) * 100.0))
	if pct > 0:
		return "+%d%%" % pct
	return "%d%%" % pct

static func _fmt_avg(v: Variant, decimals: int = 2) -> String:
	if not _is_num(v):
		return "-"
	return ("%." + str(decimals) + "f") % float(v)

static func _fmt_impact(v: Variant, is_cash: bool, source: String) -> String:
	if not _is_num(v) or source == "none":
		return "-"
	var prefix: String = "~" if (source == "estimated" or source == "mixed") else ""
	var f: float = float(v)
	if is_cash:
		if f >= 0.05:
			return "%s+$%.1f" % [prefix, f]
		if f <= -0.05:
			return "%s-$%.1f" % [prefix, absf(f)]
		return "%s$0.0" % prefix
	if f >= 0.05:
		return "%s+%.1f" % [prefix, f]
	if f <= -0.05:
		return "%s-%.1f" % [prefix, absf(f)]
	return "%s0.0" % prefix

func _lookup_cat_resource(cat_name: String, cat_key: String = "") -> Cat:
	var canonical: String = RunStats.canonicalize_cat_name(cat_name)
	if _cat_by_name.has(canonical):
		return _cat_by_name[canonical]
	var clean_key: String = cat_key.strip_edges()
	if not clean_key.is_empty():
		var path: String = "res://cats/" + clean_key + ".tres"
		if ResourceLoader.exists(path):
			var loaded = load(path)
			if loaded is Cat:
				if not canonical.is_empty():
					_cat_by_name[canonical] = loaded
				return loaded
	return null

func _lookup_cat_texture(cat_name: String, cat_key: String = "") -> Texture2D:
	var c: Cat = _lookup_cat_resource(cat_name, cat_key)
	if c != null:
		return RunStatsGraphScript.get_cat_icon_texture(c)
	return null

func _hide_cs_tooltip() -> void:
	_cs_pinned_node = null
	if is_instance_valid(_cs_tooltip):
		_cs_tooltip.hide_tooltip()

func _show_cs_tooltip(anchor_ctrl: Control, tip_text: String, preferred_side: String = "bottom") -> void:
	if not visible or tip_text.is_empty() or not is_instance_valid(_cs_tooltip):
		return
	_cs_tooltip.show_tooltip_for_control(tip_text, anchor_ctrl, true, preferred_side)

func _attach_cs_tooltip(ctrl: Control, tip_text: String, preferred_side: String = "bottom", pass_scroll: bool = false) -> void:
	if tip_text.is_empty():
		return
	ctrl.mouse_filter = Control.MOUSE_FILTER_PASS if pass_scroll else Control.MOUSE_FILTER_STOP
	ctrl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ctrl.set_meta("tooltip_text", tip_text)
	ctrl.mouse_entered.connect(func():
		if _cs_pinned_node == null:
			_show_cs_tooltip(ctrl, tip_text, preferred_side)
	)
	ctrl.mouse_exited.connect(func():
		if _cs_pinned_node != ctrl and is_instance_valid(_cs_tooltip):
			_cs_tooltip.hide_tooltip()
	)
	ctrl.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
			if _cs_pinned_node == ctrl and is_instance_valid(_cs_tooltip) and _cs_tooltip.visible:
				_hide_cs_tooltip()
			else:
				_cs_pinned_node = ctrl
				_show_cs_tooltip(ctrl, tip_text, preferred_side)
	)

func _clear_container_children(box: Node) -> void:
	if not is_instance_valid(box):
		return
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()

func _style_cs_pill_group(btn_map: Dictionary, active_key: int, font_sz: int = 15) -> void:
	var font = UIStyle.get_font()
	for key in btn_map.keys():
		var btn: Button = btn_map[key]
		if not is_instance_valid(btn):
			continue
		var active: bool = (int(key) == active_key)
		var bg: Color = UIStyle.WOOD_DARK if active else UIStyle.CREAM_BG
		var hv: Color = Color("#5A3520") if active else Color("#FFE7BC")
		var bd: Color = UIStyle.WOOD_DARK if active else UIStyle.WOOD_SUBTLE
		var ink: Color = UIStyle.CREAM_BG if active else UIStyle.WOOD_DARK
		btn.add_theme_stylebox_override("normal", UIStyle.make_panel_style(bg, bd, 14, 2, 0, 10, 4))
		btn.add_theme_stylebox_override("hover", UIStyle.make_panel_style(hv, UIStyle.WOOD_BORDER, 14, 2, 0, 10, 4))
		btn.add_theme_stylebox_override("pressed", UIStyle.make_panel_style(bg, bd, 14, 2, 0, 10, 4))
		btn.add_theme_stylebox_override("focus", UIStyle.make_focus_ring_style(14, false))
		btn.add_theme_color_override("font_color", ink)
		btn.add_theme_color_override("font_hover_color", ink)
		btn.add_theme_color_override("font_pressed_color", ink)
		btn.add_theme_color_override("font_focus_color", ink)
		btn.add_theme_font_size_override("font_size", font_sz)
		if font:
			btn.add_theme_font_override("font", font)

func _build_cat_stats_pane(parent_frame: Control) -> void:
	var font = UIStyle.get_font()
	_cat_stats_pane = Control.new()
	_cat_stats_pane.name = "CatStatsPane"
	_cat_stats_pane.visible = false
	_cat_stats_pane.position = Vector2(14, 12)
	_cat_stats_pane.size = Vector2(1580, 614)
	parent_frame.add_child(_cat_stats_pane)

	var content_root := Control.new()
	content_root.name = "CatStatsContent"
	content_root.position = Vector2.ZERO
	content_root.size = Vector2(1580, 614)
	_cat_stats_pane.add_child(content_root)

	# 1. Top Spotlight Strip (4 equal cards: Favorite, Most Avoided, Top Pop/Copy, Top Cash/Copy)
	_cs_spotlight_box = HBoxContainer.new()
	_cs_spotlight_box.name = "SpotlightRow"
	_cs_spotlight_box.position = Vector2(0, 0)
	_cs_spotlight_box.size = Vector2(1580, 118)
	_cs_spotlight_box.add_theme_constant_override("separation", 14)
	content_root.add_child(_cs_spotlight_box)

	# 2. Secondary Insights & Honors Strip
	var insights_well := PanelContainer.new()
	insights_well.name = "InsightsStrip"
	insights_well.position = Vector2(0, 124)
	insights_well.size = Vector2(1580, 42)
	insights_well.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_SUBTLE, 12, 2, 0, 10, 4))
	content_root.add_child(insights_well)

	_cs_insights_row = HBoxContainer.new()
	_cs_insights_row.name = "InsightsRow"
	_cs_insights_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cs_insights_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cs_insights_row.add_theme_constant_override("separation", 8)
	insights_well.add_child(_cs_insights_row)

	# 3. Controls Row: Scenario Selector + Category Filter Pills + Search + Sort Pills
	var controls_row := Control.new()
	controls_row.name = "ControlsRow"
	controls_row.position = Vector2(0, 174)
	controls_row.size = Vector2(1580, 42)
	content_root.add_child(controls_row)

	_cs_scenario_opt = OptionButton.new()
	_cs_scenario_opt.name = "ScenarioOption"
	_cs_scenario_opt.position = Vector2(0, 1)
	_cs_scenario_opt.size = Vector2(252, 40)
	_cs_scenario_opt.clip_text = true
	_cs_scenario_opt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_cs_scenario_opt, "cream", 16, 10)
	var opt_popup: PopupMenu = _cs_scenario_opt.get_popup()
	if opt_popup != null:
		opt_popup.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 10, 2, 6, 8, 6))
		opt_popup.add_theme_color_override("font_color", UIStyle.INK_DARK)
		opt_popup.add_theme_color_override("font_hover_color", UIStyle.WOOD_DARK)
		opt_popup.add_theme_font_size_override("font_size", 16)
		if font:
			opt_popup.add_theme_font_override("font", font)
	_cs_scenario_opt.item_selected.connect(_on_cs_scenario_selected)
	controls_row.add_child(_cs_scenario_opt)

	var cat_filter_bar := HBoxContainer.new()
	cat_filter_bar.name = "CategoryFilterBar"
	cat_filter_bar.position = Vector2(262, 3)
	cat_filter_bar.size = Vector2(314, 36)
	cat_filter_bar.add_theme_constant_override("separation", 6)
	controls_row.add_child(cat_filter_bar)

	var cat_specs: Array = [
		{"key": CatStatsCategory.ALL, "name": "CatFilterAll", "label": "All"},
		{"key": CatStatsCategory.SHOP, "name": "CatFilterShop", "label": "Shop"},
		{"key": CatStatsCategory.STAR, "name": "CatFilterStar", "label": "★ Star"},
		{"key": CatStatsCategory.STARTER, "name": "CatFilterStarter", "label": "Starters"},
	]
	_cs_cat_filter_btns.clear()
	for sp in cat_specs:
		var btn := Button.new()
		btn.name = str(sp["name"])
		btn.text = str(sp["label"])
		btn.custom_minimum_size = Vector2(0, 34)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var cat_k: int = int(sp["key"])
		btn.pressed.connect(func(): set_cat_stats_category(cat_k))
		cat_filter_bar.add_child(btn)
		_cs_cat_filter_btns[cat_k] = btn

	_cs_search_edit = LineEdit.new()
	_cs_search_edit.name = "CatStatsSearchEdit"
	_cs_search_edit.placeholder_text = "Search cat..."
	_cs_search_edit.max_length = 28
	_cs_search_edit.position = Vector2(586, 1)
	_cs_search_edit.size = Vector2(184, 40)
	_style_line_edit(_cs_search_edit)
	_cs_search_edit.add_theme_font_size_override("font_size", 16)
	_cs_search_edit.text_changed.connect(func(txt: String):
		_cs_search_query = txt.strip_edges().to_lower()
		_refresh_cat_stats_table()
	)
	controls_row.add_child(_cs_search_edit)

	var sort_bar := HBoxContainer.new()
	sort_bar.name = "SortBar"
	sort_bar.position = Vector2(780, 3)
	sort_bar.size = Vector2(800, 36)
	sort_bar.alignment = BoxContainer.ALIGNMENT_END
	sort_bar.add_theme_constant_override("separation", 5)
	controls_row.add_child(sort_bar)

	var sort_lbl := Label.new()
	sort_lbl.text = "Sort:"
	sort_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sort_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	sort_lbl.add_theme_font_size_override("font_size", 15)
	if font:
		sort_lbl.add_theme_font_override("font", font)
	sort_bar.add_child(sort_lbl)

	var sort_specs: Array = [
		{"key": CatStatsSort.FAVORITE, "name": "SortFavorite", "label": "Favorite"},
		{"key": CatStatsSort.AVOIDED, "name": "SortAvoided", "label": "Avoided"},
		{"key": CatStatsSort.AVG_DECK, "name": "SortAvgDeck", "label": "Avg Deck"},
		{"key": CatStatsSort.POP_COPY, "name": "SortPopCopy", "label": "Pop/Copy"},
		{"key": CatStatsSort.CASH_COPY, "name": "SortCashCopy", "label": "Cash/Copy"},
		{"key": CatStatsSort.WIN_RATE, "name": "SortWinRate", "label": "Win %"},
	]
	_cs_sort_btns.clear()
	for sp in sort_specs:
		var btn := Button.new()
		btn.name = str(sp["name"])
		btn.text = str(sp["label"])
		btn.custom_minimum_size = Vector2(0, 34)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var sort_k: int = int(sp["key"])
		btn.pressed.connect(func(): set_cat_stats_sort(sort_k))
		sort_bar.add_child(btn)
		_cs_sort_btns[sort_k] = btn

	_style_cs_pill_group(_cs_cat_filter_btns, _cs_category, 15)
	_style_cs_pill_group(_cs_sort_btns, _cs_sort, 15)

	# 4. Table Header Bar
	var hdr_bar := Panel.new()
	hdr_bar.name = "TableHeader"
	hdr_bar.position = Vector2(0, 224)
	hdr_bar.size = Vector2(1580, 32)
	hdr_bar.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.WOOD_BORDER, UIStyle.WOOD_DARK, 10, 1, 0, 0, 0))
	content_root.add_child(hdr_bar)

	var col_specs: Array = [
		{"text": "Cat", "x": 14, "w": 294, "align": HORIZONTAL_ALIGNMENT_LEFT, "sort": -1},
		{"text": "Offered", "x": 312, "w": 88, "align": HORIZONTAL_ALIGNMENT_CENTER, "sort": -1},
		{"text": "Pick %", "x": 404, "w": 96, "align": HORIZONTAL_ALIGNMENT_CENTER, "sort": CatStatsSort.FAVORITE},
		{"text": "Avg Deck", "x": 504, "w": 112, "align": HORIZONTAL_ALIGNMENT_CENTER, "sort": CatStatsSort.AVG_DECK},
		{"text": "Win %", "x": 620, "w": 96, "align": HORIZONTAL_ALIGNMENT_CENTER, "sort": CatStatsSort.WIN_RATE},
		{"text": "WR ±", "x": 720, "w": 96, "align": HORIZONTAL_ALIGNMENT_CENTER, "sort": -1},
		{"text": "Pop / Copy", "x": 820, "w": 156, "align": HORIZONTAL_ALIGNMENT_RIGHT, "sort": CatStatsSort.POP_COPY},
		{"text": "Cash / Copy", "x": 980, "w": 160, "align": HORIZONTAL_ALIGNMENT_RIGHT, "sort": CatStatsSort.CASH_COPY},
		{"text": "Buy Day", "x": 1148, "w": 108, "align": HORIZONTAL_ALIGNMENT_CENTER, "sort": -1},
		{"text": "MVPs", "x": 1260, "w": 118, "align": HORIZONTAL_ALIGNMENT_CENTER, "sort": -1},
		{"text": "Scenarios", "x": 1384, "w": 172, "align": HORIZONTAL_ALIGNMENT_RIGHT, "sort": -1},
	]
	for col in col_specs:
		var clbl := Label.new()
		clbl.text = str(col["text"])
		clbl.position = Vector2(float(col["x"]), 0)
		clbl.size = Vector2(float(col["w"]), 32)
		var col_align: HorizontalAlignment = col["align"]
		clbl.horizontal_alignment = col_align
		clbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		clbl.add_theme_color_override("font_color", UIStyle.CREAM_BG)
		clbl.add_theme_font_size_override("font_size", 15)
		if font:
			clbl.add_theme_font_override("font", font)
		var sort_key: int = int(col["sort"])
		if sort_key >= 0:
			clbl.mouse_filter = Control.MOUSE_FILTER_STOP
			clbl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			clbl.gui_input.connect(func(ev: InputEvent):
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
					set_cat_stats_sort(sort_key)
			)
		hdr_bar.add_child(clbl)

	# 5. Scrollable Cat Stats Rows
	_cs_table_scroll = ScrollContainer.new()
	_cs_table_scroll.name = "CatStatsScroll"
	_cs_table_scroll.position = Vector2(0, 260)
	_cs_table_scroll.size = Vector2(1580, 352)
	_cs_table_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cs_table_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	var cs_sb: VScrollBar = _cs_table_scroll.get_v_scroll_bar()
	if cs_sb != null:
		cs_sb.custom_minimum_size = Vector2(12, 0)
		cs_sb.value_changed.connect(func(_v: float): _hide_cs_tooltip())
	content_root.add_child(_cs_table_scroll)

	_cs_table_vbox = VBoxContainer.new()
	_cs_table_vbox.name = "CatStatsRows"
	_cs_table_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cs_table_vbox.add_theme_constant_override("separation", 5)
	_cs_table_scroll.add_child(_cs_table_vbox)

	_cs_empty_table_lbl = Label.new()
	_cs_empty_table_lbl.name = "CatStatsEmptyFilterLabel"
	_cs_empty_table_lbl.visible = false
	_cs_empty_table_lbl.position = Vector2(40, 380)
	_cs_empty_table_lbl.size = Vector2(1500, 64)
	_cs_empty_table_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cs_empty_table_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cs_empty_table_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_cs_empty_table_lbl.add_theme_font_size_override("font_size", 22)
	_cs_empty_table_lbl.text = "No cats match this scenario or filter."
	content_root.add_child(_cs_empty_table_lbl)

	# Empty / Loading / Offline overlay state
	_cs_status_box = Control.new()
	_cs_status_box.name = "CatStatsStatusBox"
	_cs_status_box.visible = false
	_cs_status_box.position = Vector2(0, 0)
	_cs_status_box.size = Vector2(1580, 614)
	_cat_stats_pane.add_child(_cs_status_box)

	_cs_status_lbl = Label.new()
	_cs_status_lbl.name = "CatStatsStatusLabel"
	_cs_status_lbl.position = Vector2(140, 210)
	_cs_status_lbl.size = Vector2(1300, 96)
	_cs_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cs_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cs_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cs_status_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_cs_status_lbl.add_theme_font_size_override("font_size", 24)
	_cs_status_lbl.text = "Loading your Cat Stats..."
	_cs_status_box.add_child(_cs_status_lbl)

	_cs_retry_btn = Button.new()
	_cs_retry_btn.name = "CatStatsRetryButton"
	_cs_retry_btn.text = "Retry Sync"
	_cs_retry_btn.visible = false
	_cs_retry_btn.position = Vector2(706, 320)
	_cs_retry_btn.size = Vector2(168, 48)
	_cs_retry_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_cs_retry_btn, "amber", 20, 14)
	_cs_retry_btn.pressed.connect(_request_cat_stats_refresh)
	_cs_status_box.add_child(_cs_retry_btn)

func set_cat_stats_category(cat_mode: int) -> void:
	_hide_cs_tooltip()
	_cs_category = cat_mode
	_style_cs_pill_group(_cs_cat_filter_btns, _cs_category, 15)
	if _active_tab == ProfileTab.CAT_STATS:
		_refresh_cat_stats_table()

func set_cat_stats_sort(sort_mode: int) -> void:
	_hide_cs_tooltip()
	_cs_sort = sort_mode
	_style_cs_pill_group(_cs_sort_btns, _cs_sort, 15)
	if _active_tab == ProfileTab.CAT_STATS:
		_refresh_cat_stats_table()

func set_cat_stats_scenario(scenario_key: String) -> void:
	_hide_cs_tooltip()
	_cs_selected_scenario_key = scenario_key if not scenario_key.is_empty() else "all"
	if is_instance_valid(_cs_scenario_opt):
		var idx: int = _cs_scenario_keys.find(_cs_selected_scenario_key)
		if idx >= 0:
			_cs_syncing_scenarios = true
			_cs_scenario_opt.select(idx)
			_cs_syncing_scenarios = false
	if _active_tab == ProfileTab.CAT_STATS:
		_refresh_cat_stats_tab()

func _on_cs_scenario_selected(idx: int) -> void:
	if _cs_syncing_scenarios:
		return
	if idx >= 0 and idx < _cs_scenario_keys.size():
		_hide_cs_tooltip()
		_cs_selected_scenario_key = _cs_scenario_keys[idx]
		_refresh_cat_stats_tab()

func _get_cached_cat_stats() -> Dictionary:
	if SaveManager.has_method("get_cat_stats"):
		var d = SaveManager.get_cat_stats()
		if d is Dictionary:
			return d
	return {}

func _get_effective_cat_entry(cat_entry: Dictionary, scenario_key: String) -> Dictionary:
	if scenario_key == "all" or scenario_key.is_empty():
		return cat_entry
	var by_sc = cat_entry.get("by_scenario", null)
	if not (by_sc is Dictionary) or not by_sc.has(scenario_key):
		return {}
	var sc_raw = by_sc.get(scenario_key, null)
	if not (sc_raw is Dictionary):
		return {}
	if int(sc_raw.get("runs_offered", 0)) <= 0 and int(sc_raw.get("runs_picked", 0)) <= 0 and int(sc_raw.get("impact_runs", 0)) <= 0:
		return {}
	var merged: Dictionary = cat_entry.duplicate(false)
	for int_field in [
		"runs_offered",
		"runs_picked",
		"runs_bought",
		"total_final_copies",
		"wins_with",
		"runs_without",
		"wins_without",
		"impact_runs",
	]:
		merged[int_field] = int(sc_raw.get(int_field, 0))
	for nullable_field in [
		"avg_final_deck_copies",
		"avg_copies_when_picked",
		"pick_rate",
		"win_rate_with",
		"win_rate_without",
		"win_rate_delta",
		"avg_win_days",
		"avg_pop_per_copy",
		"avg_cash_per_copy",
		"avg_pop_per_copy_per_day",
		"avg_cash_per_copy_per_day",
		"avg_first_buy_day",
	]:
		merged[nullable_field] = sc_raw.get(nullable_field, null)
	merged["impact_source"] = str(sc_raw.get("impact_source", "none"))
	return merged

func _populate_cs_scenarios(data: Dictionary) -> void:
	if not is_instance_valid(_cs_scenario_opt):
		return
	_cs_syncing_scenarios = true
	_cs_scenario_opt.clear()
	_cs_scenario_keys.clear()
	var raw_scenarios = data.get("scenarios", [])
	if raw_scenarios is Array and not raw_scenarios.is_empty():
		for item in raw_scenarios:
			if not (item is Dictionary):
				continue
			var key: String = str(item.get("key", ""))
			var label: String = str(item.get("label", key))
			var runs_n: int = int(item.get("runs", 0))
			if key.is_empty():
				continue
			_cs_scenario_keys.append(key)
			_cs_scenario_opt.add_item("%s (%d)" % [label, runs_n] if runs_n > 0 else label)
	if _cs_scenario_keys.is_empty():
		_cs_scenario_keys.append("all")
		_cs_scenario_opt.add_item("All Scenarios")
	var sel_idx: int = _cs_scenario_keys.find(_cs_selected_scenario_key)
	if sel_idx < 0:
		sel_idx = 0
		_cs_selected_scenario_key = _cs_scenario_keys[0]
	_cs_scenario_opt.select(sel_idx)
	_cs_syncing_scenarios = false

func _compute_active_spotlights(data: Dictionary, scenario_key: String) -> Dictionary:
	if scenario_key == "all" or scenario_key.is_empty():
		var raw_sp = data.get("spotlights", {})
		return raw_sp if (raw_sp is Dictionary) else {}

	var raw_cats = data.get("cats", [])
	var pool: Array[Dictionary] = []
	if raw_cats is Array:
		for raw in raw_cats:
			if not (raw is Dictionary):
				continue
			var category: String = str(raw.get("category", "shop"))
			if category != "shop" and category != "star":
				continue
			var eff: Dictionary = _get_effective_cat_entry(raw, scenario_key)
			if not eff.is_empty() and int(eff.get("runs_offered", 0)) > 0:
				pool.append(eff)

	var min_off: int = 1
	for cand in [3, 2, 1]:
		var cnt: int = 0
		for e in pool:
			if int(e.get("runs_offered", 0)) >= cand:
				cnt += 1
		if cnt >= 2:
			min_off = cand
			break

	var favs: Array[Dictionary] = []
	var avoided: Array[Dictionary] = []
	for e in pool:
		if int(e.get("runs_offered", 0)) < min_off:
			continue
		if int(e.get("runs_picked", 0)) > 0:
			favs.append(e)
		if _is_num(e.get("pick_rate", null)) and float(e.get("pick_rate", 1.0)) < 1.0:
			avoided.append(e)

	favs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: float = float(a.get("pick_rate", -1.0)) if _is_num(a.get("pick_rate", null)) else -1.0
		var pb: float = float(b.get("pick_rate", -1.0)) if _is_num(b.get("pick_rate", null)) else -1.0
		if not is_equal_approx(pa, pb):
			return pa > pb
		var ca: float = float(a.get("avg_final_deck_copies", 0.0)) if _is_num(a.get("avg_final_deck_copies", null)) else 0.0
		var cb: float = float(b.get("avg_final_deck_copies", 0.0)) if _is_num(b.get("avg_final_deck_copies", null)) else 0.0
		if not is_equal_approx(ca, cb):
			return ca > cb
		var rpa: int = int(a.get("runs_picked", 0))
		var rpb: int = int(b.get("runs_picked", 0))
		if rpa != rpb:
			return rpa > rpb
		return str(a.get("name", "")) < str(b.get("name", ""))
	)
	if favs.size() > 3:
		favs.resize(3)

	avoided.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa: float = float(a.get("pick_rate", 2.0)) if _is_num(a.get("pick_rate", null)) else 2.0
		var pb: float = float(b.get("pick_rate", 2.0)) if _is_num(b.get("pick_rate", null)) else 2.0
		if not is_equal_approx(pa, pb):
			return pa < pb
		var ca: float = float(a.get("avg_final_deck_copies", 999.0)) if _is_num(a.get("avg_final_deck_copies", null)) else 999.0
		var cb: float = float(b.get("avg_final_deck_copies", 999.0)) if _is_num(b.get("avg_final_deck_copies", null)) else 999.0
		if not is_equal_approx(ca, cb):
			return ca < cb
		var roa: int = int(a.get("runs_offered", 0))
		var rob: int = int(b.get("runs_offered", 0))
		if roa != rob:
			return roa > rob
		return str(a.get("name", "")) < str(b.get("name", ""))
	)
	if avoided.size() > 3:
		avoided.resize(3)

	var pos_pop_pool: Array[Dictionary] = []
	var pos_cash_pool: Array[Dictionary] = []
	for e in pool:
		var src: String = str(e.get("impact_source", "none"))
		if src != "none" and int(e.get("impact_runs", 0)) > 0:
			var pv = e.get("avg_pop_per_copy", null)
			if _is_num(pv) and float(pv) > 0.0:
				pos_pop_pool.append(e)
			var cv = e.get("avg_cash_per_copy", null)
			if _is_num(cv) and float(cv) > 0.0:
				pos_cash_pool.append(e)

	var pop_ge2: int = 0
	for e in pos_pop_pool:
		if int(e.get("impact_runs", 0)) >= 2:
			pop_ge2 += 1
	var min_pop_imp: int = 2 if pop_ge2 >= 3 else 1
	var top_pop: Array[Dictionary] = []
	for e in pos_pop_pool:
		if int(e.get("impact_runs", 0)) >= min_pop_imp:
			top_pop.append(e)
	top_pop.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var va: float = float(a.get("avg_pop_per_copy", -9999.0))
		var vb: float = float(b.get("avg_pop_per_copy", -9999.0))
		if not is_equal_approx(va, vb):
			return va > vb
		var ra: int = int(a.get("impact_runs", 0))
		var rb: int = int(b.get("impact_runs", 0))
		if ra != rb:
			return ra > rb
		return str(a.get("name", "")) < str(b.get("name", ""))
	)
	if top_pop.size() > 3:
		top_pop.resize(3)

	var cash_ge2: int = 0
	for e in pos_cash_pool:
		if int(e.get("impact_runs", 0)) >= 2:
			cash_ge2 += 1
	var min_cash_imp: int = 2 if cash_ge2 >= 3 else 1
	var top_cash: Array[Dictionary] = []
	for e in pos_cash_pool:
		if int(e.get("impact_runs", 0)) >= min_cash_imp:
			top_cash.append(e)
	top_cash.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var va: float = float(a.get("avg_cash_per_copy", -9999.0))
		var vb: float = float(b.get("avg_cash_per_copy", -9999.0))
		if not is_equal_approx(va, vb):
			return va > vb
		var ra: int = int(a.get("impact_runs", 0))
		var rb: int = int(b.get("impact_runs", 0))
		if ra != rb:
			return ra > rb
		return str(a.get("name", "")) < str(b.get("name", ""))
	)
	if top_cash.size() > 3:
		top_cash.resize(3)

	return {
		"favorites": favs,
		"most_avoided": avoided,
		"top_pop_impact": top_pop,
		"top_cash_impact": top_cash,
	}

func _make_cs_spotlight_card(card_name: String, tag_text: String, accent: String, items: Array, mode: String) -> PanelContainer:
	var pal: Dictionary = _badge_palette(accent)
	var card := PanelContainer.new()
	card.name = card_name
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(pal["bg"], pal["border"], 14, 2, 2, 12, 8))

	var top_item: Dictionary = items[0] if (not items.is_empty() and items[0] is Dictionary) else {}
	var has_item: bool = not top_item.is_empty()
	var cat_name: String = str(top_item.get("name", "No data yet")) if has_item else "Not enough runs"

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 10)
	card.add_child(hbox)

	var tile := PanelContainer.new()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.custom_minimum_size = Vector2(56, 56)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_theme_stylebox_override("panel", UIStyle.make_panel_style(pal["tile"], pal["border"], 11, 2, 0, 4, 4))
	var top_key: String = str(top_item.get("key", ""))
	if top_key.is_empty():
		top_key = str(top_item.get("icon", "")).get_basename()
	var tex: Texture2D = _lookup_cat_texture(cat_name, top_key) if has_item else null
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
		var ph := Label.new()
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ph.text = "★" if mode == "favorite" else ("×" if mode == "avoided" else ("P" if mode == "pop" else "$"))
		ph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ph.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ph.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ph.add_theme_color_override("font_color", pal["tag"])
		ph.add_theme_font_size_override("font_size", 22)
		tile.add_child(ph)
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
	tag.add_theme_color_override("font_color", pal["tag"])
	tag.add_theme_font_size_override("font_size", 12)
	mid.add_child(tag)

	var name_lbl := Label.new()
	name_lbl.name = "SpotlightCatName"
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.text = cat_name
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK if has_item else UIStyle.INK_MUTED)
	name_lbl.add_theme_font_size_override("font_size", 19)
	mid.add_child(name_lbl)

	var sub_txt: String = "Play more runs to unlock"
	var hero_val: String = "-"
	var hero_col: Color = pal["tag"] if has_item else UIStyle.INK_MUTED
	if has_item:
		if mode == "favorite" or mode == "avoided":
			hero_val = _fmt_pct(top_item.get("pick_rate", null))
			var avg_c: String = _fmt_avg(top_item.get("avg_final_deck_copies", null), 2)
			var picked_n: int = int(top_item.get("runs_picked", 0))
			var off_n: int = int(top_item.get("runs_offered", 0))
			sub_txt = "%s avg · %d/%d runs" % [avg_c, picked_n, off_n]
		elif mode == "pop":
			var src_p: String = str(top_item.get("impact_source", "exact"))
			var pv = top_item.get("avg_pop_per_copy", null)
			hero_val = _fmt_impact(pv, false, src_p)
			if _is_num(pv) and float(pv) < -0.05:
				hero_col = UIStyle.NOISE_COLOR
			sub_txt = "per copy · %d runs" % int(top_item.get("impact_runs", 0))
		else:
			var src_c: String = str(top_item.get("impact_source", "exact"))
			var cv = top_item.get("avg_cash_per_copy", null)
			hero_val = _fmt_impact(cv, true, src_c)
			if _is_num(cv) and float(cv) < -0.05:
				hero_col = UIStyle.NOISE_COLOR
			sub_txt = "per copy · %d runs" % int(top_item.get("impact_runs", 0))

	var sub_lbl := Label.new()
	sub_lbl.name = "SpotlightSubLabel"
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_lbl.text = sub_txt
	sub_lbl.clip_text = true
	sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sub_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	sub_lbl.add_theme_font_size_override("font_size", 14)
	mid.add_child(sub_lbl)

	if items.size() > 1:
		var runners: Array[String] = []
		for i in range(1, mini(3, items.size())):
			if items[i] is Dictionary:
				runners.append(str(items[i].get("name", "")))
		if not runners.is_empty():
			var next_lbl := Label.new()
			next_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			next_lbl.text = "Next: " + ", ".join(runners)
			next_lbl.clip_text = true
			next_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			next_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
			next_lbl.add_theme_font_size_override("font_size", 12)
			mid.add_child(next_lbl)

	var val_lbl := Label.new()
	val_lbl.name = "SpotlightValue"
	val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	val_lbl.text = hero_val
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	val_lbl.add_theme_color_override("font_color", hero_col)
	val_lbl.add_theme_font_size_override("font_size", 21)
	hbox.add_child(val_lbl)

	# Full Top-3 hover/click tooltip
	if has_item:
		var lines: Array[String] = ["[b]%s[/b]" % tag_text]
		var any_est: bool = false
		for i in range(mini(3, items.size())):
			if not (items[i] is Dictionary):
				continue
			var it: Dictionary = items[i]
			var iname: String = str(it.get("name", ""))
			if mode == "favorite" or mode == "avoided":
				lines.append("%d. [b]%s[/b] · %s pick · %s avg deck (%d/%d runs)" % [
					i + 1,
					iname,
					_fmt_pct(it.get("pick_rate", null)),
					_fmt_avg(it.get("avg_final_deck_copies", null), 2),
					int(it.get("runs_picked", 0)),
					int(it.get("runs_offered", 0)),
				])
			elif mode == "pop":
				var isrc: String = str(it.get("impact_source", "exact"))
				if isrc == "estimated" or isrc == "mixed":
					any_est = true
				lines.append("%d. [b]%s[/b] · %s Pop/copy · %s Cash/copy (%d runs)" % [
					i + 1,
					iname,
					_fmt_impact(it.get("avg_pop_per_copy", null), false, isrc),
					_fmt_impact(it.get("avg_cash_per_copy", null), true, isrc),
					int(it.get("impact_runs", 0)),
				])
			else:
				var csrc: String = str(it.get("impact_source", "exact"))
				if csrc == "estimated" or csrc == "mixed":
					any_est = true
				lines.append("%d. [b]%s[/b] · %s Cash/copy · %s Pop/copy (%d runs)" % [
					i + 1,
					iname,
					_fmt_impact(it.get("avg_cash_per_copy", null), true, csrc),
					_fmt_impact(it.get("avg_pop_per_copy", null), false, csrc),
					int(it.get("impact_runs", 0)),
				])
		if any_est:
			lines.append("[color=%s]~ Includes estimated historical run impact.[/color]" % UIStyle.POP_HEX_ON_CREAM)
		_attach_cs_tooltip(card, "\n".join(lines), "bottom", false)
	return card

func _make_cs_insight_pill(pill_name: String, text_str: String, accent_col: Color, tip_text: String) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.name = pill_name
	pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, UIStyle.WOOD_SUBTLE, 9, 1, 0, 10, 2))
	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = text_str
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.add_theme_color_override("font_color", accent_col)
	lbl.add_theme_font_size_override("font_size", 14)
	pill.add_child(lbl)
	if not tip_text.is_empty():
		_attach_cs_tooltip(pill, tip_text, "bottom", false)
	return pill

func _rebuild_cs_insights_strip(data: Dictionary) -> void:
	_clear_container_children(_cs_insights_row)
	var sp: Dictionary = data.get("spotlights", {}) if (data.get("spotlights", {}) is Dictionary) else {}
	var play: Dictionary = data.get("playstyle", {}) if (data.get("playstyle", {}) is Dictionary) else {}
	var pairs = data.get("synergy_pairs", [])
	var max_days_n: int = int(data.get("max_days", GameConstants.MAX_DAYS))

	# 1. Carry / Trap Cat pill
	var carry = sp.get("biggest_carry", null)
	var trap = sp.get("trap_cat", null)
	var carry_txt: String = "Carry: -"
	var carry_lines: Array[String] = ["[b]Win-Rate Impact (Carry vs. Trap)[/b]"]
	if carry is Dictionary and not carry.is_empty():
		carry_txt = "Carry: %s (%s)" % [str(carry.get("name", "")), _fmt_delta_pct(carry.get("win_rate_delta", null))]
		carry_lines.append("[color=%s]Biggest Carry:[/color] [b]%s[/b] · %s WR with vs %s without (%s, %d/%d runs)" % [
			UIStyle.CASH_HEX_ON_CREAM,
			str(carry.get("name", "")),
			_fmt_pct(carry.get("win_rate_with", null)),
			_fmt_pct(carry.get("win_rate_without", null)),
			_fmt_delta_pct(carry.get("win_rate_delta", null)),
			int(carry.get("runs_picked", 0)),
			int(carry.get("runs_offered", 0)),
		])
	else:
		carry_lines.append("Biggest Carry: Need more runs both with & without a cat.")
	if trap is Dictionary and not trap.is_empty():
		carry_lines.append("[color=%s]Guilty Pleasure / Trap:[/color] [b]%s[/b] · %s pick, %s WR with vs %s without (%s)" % [
			UIStyle.NOISE_HEX,
			str(trap.get("name", "")),
			_fmt_pct(trap.get("pick_rate", null)),
			_fmt_pct(trap.get("win_rate_with", null)),
			_fmt_pct(trap.get("win_rate_without", null)),
			_fmt_delta_pct(trap.get("win_rate_delta", null)),
		])
	_cs_insights_row.add_child(_make_cs_insight_pill("CarryPill", carry_txt, UIStyle.CASH_TEXT_ON_CREAM if (carry is Dictionary and not carry.is_empty()) else UIStyle.INK_MUTED, "\n".join(carry_lines)))

	# 2. Signature Opener & Favorite Star pill
	var opener = sp.get("signature_opener", null)
	var fav_star = sp.get("favorite_star", null)
	var opener_txt: String = "Opener: -"
	var opener_lines: Array[String] = ["[b]Draft Preferences[/b]"]
	if opener is Dictionary and not opener.is_empty():
		opener_txt = "Opener: %s (D%s)" % [str(opener.get("name", "")), _fmt_avg(opener.get("avg_first_buy_day", null), 1)]
		opener_lines.append("Signature Opener (Days 1-3): [b]%s[/b] · %d early picks (avg Day %s)" % [
			str(opener.get("name", "")),
			int(opener.get("opener_picks", 0)),
			_fmt_avg(opener.get("avg_first_buy_day", null), 1),
		])
	else:
		opener_lines.append("Signature Opener: Buy a cat on Days 1-3 in 2+ runs.")
	if fav_star is Dictionary and not fav_star.is_empty():
		if opener_txt == "Opener: -":
			opener_txt = "★ Star: %s (%s)" % [str(fav_star.get("name", "")), _fmt_pct(fav_star.get("pick_rate", null))]
		opener_lines.append("Favorite ★ Star Cat: [b]%s[/b] · %s pick · %s avg deck (%s WR)" % [
			str(fav_star.get("name", "")),
			_fmt_pct(fav_star.get("pick_rate", null)),
			_fmt_avg(fav_star.get("avg_final_deck_copies", null), 2),
			_fmt_pct(fav_star.get("win_rate_with", null)),
		])
	_cs_insights_row.add_child(_make_cs_insight_pill("OpenerPill", opener_txt, UIStyle.POP_TEXT_ON_CREAM if opener_txt != "Opener: -" else UIStyle.INK_MUTED, "\n".join(opener_lines)))

	# 3. Signature Synergy Duos pill
	var duo_txt: String = "Top Duo: -"
	var duo_lines: Array[String] = ["[b]Signature Cat Duos[/b]"]
	if pairs is Array and not pairs.is_empty() and pairs[0] is Dictionary:
		var p0: Dictionary = pairs[0]
		duo_txt = "Duo: %s + %s (%s)" % [str(p0.get("cat_a", "")), str(p0.get("cat_b", "")), _fmt_pct(p0.get("win_rate", null))]
		for i in range(mini(5, pairs.size())):
			if pairs[i] is Dictionary:
				var pr: Dictionary = pairs[i]
				duo_lines.append("%d. [b]%s + %s[/b] · %d runs · %s WR" % [
					i + 1,
					str(pr.get("cat_a", "")),
					str(pr.get("cat_b", "")),
					int(pr.get("runs", 0)),
					_fmt_pct(pr.get("win_rate", null)),
				])
	else:
		duo_lines.append("Draft the same pair of shop cats in 2+ runs to track signature duos.")
	_cs_insights_row.add_child(_make_cs_insight_pill("DuoPill", duo_txt, UIStyle.ABILITY_COLOR_ON_CREAM if duo_txt != "Top Duo: -" else UIStyle.INK_MUTED, "\n".join(duo_lines)))

	# 4. House Honors pill (Most Activated, Bust Culprit, Most Kicked, Buyer's Remorse)
	var m_act = sp.get("most_activated", null)
	var m_bust = sp.get("biggest_bust_culprit", null)
	var m_kick = sp.get("most_kicked", null)
	var m_rem = sp.get("buyers_remorse", null)
	var honors_txt: String = "House Honors"
	var honor_lines: Array[String] = ["[b]House Action Honors[/b]"]
	if m_act is Dictionary and not m_act.is_empty():
		honors_txt = "Most Used: %s (%d×)" % [str(m_act.get("name", "")), int(m_act.get("ability_uses", 0))]
		honor_lines.append("Most Activated: [b]%s[/b] (%d uses)" % [str(m_act.get("name", "")), int(m_act.get("ability_uses", 0))])
	if m_bust is Dictionary and not m_bust.is_empty():
		if honors_txt == "House Honors":
			honors_txt = "Top Busts: %s (%d×)" % [str(m_bust.get("name", "")), int(m_bust.get("bust_triggers", 0))]
		honor_lines.append("Biggest Bust Culprit: [b]%s[/b] (%d busts)" % [str(m_bust.get("name", "")), int(m_bust.get("bust_triggers", 0))])
	if m_kick is Dictionary and not m_kick.is_empty():
		honor_lines.append("Most Booted / Kicked: [b]%s[/b] (%d×)" % [str(m_kick.get("name", "")), int(m_kick.get("kicks_or_boots", 0))])
	if m_rem is Dictionary and not m_rem.is_empty():
		honor_lines.append("Buyer's Remorse: [b]%s[/b] (%d/%d undone, %s)" % [
			str(m_rem.get("name", "")),
			int(m_rem.get("undo_count", 0)),
			int(m_rem.get("buy_count", 0)),
			_fmt_pct(m_rem.get("undo_rate", null)),
		])
	if honor_lines.size() == 1:
		honor_lines.append("Play runs with active abilities, kicks, or undos to unlock honors.")
	_cs_insights_row.add_child(_make_cs_insight_pill("HonorsPill", honors_txt, UIStyle.WOOD_DARK if honor_lines.size() > 1 else UIStyle.INK_MUTED, "\n".join(honor_lines)))

	# 5. Playstyle & Attribution Summary pill
	var deck_s: String = _fmt_avg(play.get("avg_final_deck_size", null), 1)
	var buys_s: String = _fmt_avg(play.get("avg_cats_bought", null), 1)
	var tower_s: String = _fmt_avg(play.get("avg_tower_size", null), 1)
	var play_txt: String = "Deck %s · Buys %s · Tower %s" % [deck_s, buys_s, tower_s]
	var exact_n: int = int(data.get("runs_with_exact_impact", 0))
	var est_n: int = int(data.get("runs_with_estimated_impact", 0))
	var play_lines: Array[String] = [
		"[b]Playstyle Profile (%d-Day Run Window)[/b]" % max_days_n,
		"Avg Final Deck: [b]%s[/b] cats · Avg Bought: [b]%s[/b] · Avg Tower: [b]%s[/b] slots" % [deck_s, buys_s, tower_s],
		"Shop Cats Drafted: [b]%d / %d[/b]" % [int(play.get("unique_shop_cats_drafted", 0)), int(play.get("total_shop_cats", 51))],
		"Impact Attribution: [b]%d[/b] exact runs · [b]%d[/b] ~estimated historical runs" % [exact_n, est_n],
	]
	_cs_insights_row.add_child(_make_cs_insight_pill("PlaystylePill", play_txt, UIStyle.INK_DARK, "\n".join(play_lines)))

func _build_cat_row_tooltip(eff: Dictionary, raw_entry: Dictionary, scenarios_list: Array) -> String:
	var cname: String = str(eff.get("name", ""))
	var category: String = str(eff.get("category", "shop"))
	var cost: int = int(eff.get("cost", 0))
	var tag_str: String = "★ Star (%d Pop)" % cost if category == "star" else ("Starter" if category == "starter" else ("Summon" if category == "summon" else "%d Pop" % cost))
	var lines: Array[String] = ["[b]%s[/b]  ·  %s" % [cname, tag_str]]

	var off_n: int = int(eff.get("runs_offered", 0))
	var pick_n: int = int(eff.get("runs_picked", 0))
	lines.append("Drafted: [b]%s[/b] (%d / %d runs)  ·  Avg Final Deck: [b]%s[/b] (%s when picked)" % [
		_fmt_pct(eff.get("pick_rate", null)),
		pick_n,
		off_n,
		_fmt_avg(eff.get("avg_final_deck_copies", null), 2),
		_fmt_avg(eff.get("avg_copies_when_picked", null), 2),
	])

	var wr_w: String = _fmt_pct(eff.get("win_rate_with", null))
	var wr_wo: String = _fmt_pct(eff.get("win_rate_without", null))
	var wr_d: String = _fmt_delta_pct(eff.get("win_rate_delta", null))
	var win_days: String = _fmt_avg(eff.get("avg_win_days", null), 1)
	lines.append("Win Rate: [b]%s[/b] with vs %s without (%s)  ·  Avg Win: %s days" % [wr_w, wr_wo, wr_d, win_days])

	var isrc: String = str(eff.get("impact_source", "none"))
	var pop_s: String = _fmt_impact(eff.get("avg_pop_per_copy", null), false, isrc)
	var cash_s: String = _fmt_impact(eff.get("avg_cash_per_copy", null), true, isrc)
	var pop_d: String = _fmt_impact(eff.get("avg_pop_per_copy_per_day", null), false, isrc)
	var cash_d: String = _fmt_impact(eff.get("avg_cash_per_copy_per_day", null), true, isrc)
	var src_note: String = "exact" if isrc == "exact" else ("~estimated" if isrc == "estimated" else ("mixed exact/~est" if isrc == "mixed" else "no data"))
	lines.append("Impact / Copy: [color=%s]%s Pop[/color], [color=%s]%s Cash[/color] (%s, %d runs)" % [
		UIStyle.POP_HEX_ON_CREAM,
		pop_s,
		UIStyle.CASH_HEX_ON_CREAM,
		cash_s,
		src_note,
		int(eff.get("impact_runs", 0)),
	])
	if pop_d != "-" or cash_d != "-":
		lines.append("Per Copy / Day: %s Pop/d · %s Cash/d" % [pop_d, cash_d])

	var buy_day: String = _fmt_avg(eff.get("avg_first_buy_day", null), 1)
	var openers: int = int(raw_entry.get("opener_picks", 0))
	var p_mvps: int = int(raw_entry.get("pop_mvp_count", 0))
	var c_mvps: int = int(raw_entry.get("cash_mvp_count", 0))
	if buy_day != "-" or openers > 0 or p_mvps > 0 or c_mvps > 0:
		lines.append("Buy Day: %s (%d openers)  ·  MVPs: %d Pop · %d Cash" % [
			("Day " + buy_day) if buy_day != "-" else "-",
			openers,
			p_mvps,
			c_mvps,
		])

	var ab_u: int = int(raw_entry.get("ability_uses", 0))
	var busts: int = int(raw_entry.get("bust_triggers", 0))
	var kicks: int = int(raw_entry.get("kicks_or_boots", 0))
	var undos: int = int(raw_entry.get("undo_count", 0))
	if ab_u > 0 or busts > 0 or kicks > 0 or undos > 0:
		lines.append("House Actions: %d abilities · %d busts · %d kicks/boots · %d undos" % [ab_u, busts, kicks, undos])

	# Per-scenario final deck breakdown
	var by_sc = raw_entry.get("by_scenario", null)
	if by_sc is Dictionary and not by_sc.is_empty():
		var sc_lines: Array[String] = []
		var seen_keys: Dictionary = {}
		for sc_meta in scenarios_list:
			if not (sc_meta is Dictionary):
				continue
			var sk: String = str(sc_meta.get("key", ""))
			if sk == "all" or not by_sc.has(sk):
				continue
			seen_keys[sk] = true
			var sb = by_sc[sk]
			if sb is Dictionary:
				var sb_off: int = int(sb.get("runs_offered", 0))
				var sb_imp: int = int(sb.get("impact_runs", 0))
				if sb_off > 0 or sb_imp > 0:
					var slbl: String = str(sb.get("scenario_name", sc_meta.get("label", sk)))
					if sb_off > 0:
						sc_lines.append("• %s: [b]%s[/b] avg deck · %s pick (%d/%d) · %s WR" % [
							slbl,
							_fmt_avg(sb.get("avg_final_deck_copies", null), 2),
							_fmt_pct(sb.get("pick_rate", null)),
							int(sb.get("runs_picked", 0)),
							sb_off,
							_fmt_pct(sb.get("win_rate_with", null)),
						])
					else:
						var sb_src: String = str(sb.get("impact_source", "none"))
						sc_lines.append("• %s: %d scored %s · %s Pop/copy · %s Cash/copy" % [
							slbl,
							sb_imp,
							"run" if sb_imp == 1 else "runs",
							_fmt_impact(sb.get("avg_pop_per_copy", null), false, sb_src),
							_fmt_impact(sb.get("avg_cash_per_copy", null), true, sb_src),
						])
		var extra_keys = by_sc.keys()
		extra_keys.sort()
		for sk in extra_keys:
			var sk_s: String = str(sk)
			if seen_keys.has(sk_s):
				continue
			var sb = by_sc[sk]
			if sb is Dictionary:
				var sb_off: int = int(sb.get("runs_offered", 0))
				var sb_imp: int = int(sb.get("impact_runs", 0))
				if sb_off > 0 or sb_imp > 0:
					var slbl: String = str(sb.get("scenario_name", sk_s))
					if sb_off > 0:
						sc_lines.append("• %s: [b]%s[/b] avg deck · %s pick (%d/%d)" % [
							slbl,
							_fmt_avg(sb.get("avg_final_deck_copies", null), 2),
							_fmt_pct(sb.get("pick_rate", null)),
							int(sb.get("runs_picked", 0)),
							sb_off,
						])
					else:
						var sb_src: String = str(sb.get("impact_source", "none"))
						sc_lines.append("• %s: %d scored %s · %s Pop/copy · %s Cash/copy" % [
							slbl,
							sb_imp,
							"run" if sb_imp == 1 else "runs",
							_fmt_impact(sb.get("avg_pop_per_copy", null), false, sb_src),
							_fmt_impact(sb.get("avg_cash_per_copy", null), true, sb_src),
						])
		if not sc_lines.is_empty():
			lines.append("\n[b]By Scenario (Avg Final Deck):[/b]")
			for i in range(mini(6, sc_lines.size())):
				lines.append(sc_lines[i])
			if sc_lines.size() > 6:
				lines.append("... +%d more scenarios" % (sc_lines.size() - 6))

	return "\n".join(lines)

func _make_cs_table_row(eff: Dictionary, raw_entry: Dictionary, row_idx: int, min_offered: int, scenarios_list: Array) -> Panel:
	var font = UIStyle.get_font()
	var row := Panel.new()
	var cname: String = str(eff.get("name", ""))
	var ckey: String = str(eff.get("key", ""))
	row.name = "CatStatRow_" + (ckey if not ckey.is_empty() else cname).replace(" ", "_")
	row.set_meta("cat_name", cname)
	row.custom_minimum_size = Vector2(1560, 44)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row_bg: Color = UIStyle.CREAM_BG if (row_idx % 2 == 0) else Color("#FBF1DF")
	row.add_theme_stylebox_override("panel", UIStyle.make_panel_style(row_bg, Color(0.48, 0.29, 0.16, 0.18), 9, 1, 0, 0, 0))

	# Portrait icon
	var tex: Texture2D = _lookup_cat_texture(cname, ckey)
	if tex != null:
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.position = Vector2(10, 5)
		tr.size = Vector2(34, 34)
		row.add_child(tr)

	# Name
	var name_lbl := Label.new()
	name_lbl.name = "NameLabel"
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.text = cname
	name_lbl.position = Vector2(52, 0)
	name_lbl.size = Vector2(178, 44)
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	name_lbl.add_theme_font_size_override("font_size", 16)
	if font:
		name_lbl.add_theme_font_override("font", font)
	row.add_child(name_lbl)

	# Category / Cost chip
	var category: String = str(eff.get("category", "shop"))
	var cost: int = int(eff.get("cost", 0))
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.position = Vector2(234, 10)
	chip.size = Vector2(72, 24)
	var chip_lbl := Label.new()
	chip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip_lbl.add_theme_font_size_override("font_size", 12)
	if category == "star":
		chip.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFE17D"), Color("#C98200"), 7, 1, 0, 4, 1))
		chip_lbl.text = "★ Star"
		chip_lbl.add_theme_color_override("font_color", Color("#7A4A00"))
	elif category == "starter":
		chip.add_theme_stylebox_override("panel", UIStyle.make_well_style(7, 4, 1))
		chip_lbl.text = "Starter"
		chip_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	elif category == "summon":
		chip.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#EAD9FD"), Color("#7C3AED"), 7, 1, 0, 4, 1))
		chip_lbl.text = "Summon"
		chip_lbl.add_theme_color_override("font_color", UIStyle.ABILITY_COLOR_ON_CREAM)
	else:
		chip.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#3F2433"), Color("#C98200"), 7, 1, 0, 4, 1))
		chip_lbl.text = "%d Pop" % cost
		chip_lbl.add_theme_color_override("font_color", UIStyle.POP_COLOR)
	chip.add_child(chip_lbl)
	row.add_child(chip)

	var make_cell = func(cell_name: String, txt: String, x_pos: float, width: float, align: HorizontalAlignment, col: Color, fsz: int = 16) -> void:
		var lbl := Label.new()
		lbl.name = cell_name
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.text = txt
		lbl.position = Vector2(x_pos, 0)
		lbl.size = Vector2(width, 44)
		lbl.horizontal_alignment = align
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.clip_text = true
		lbl.add_theme_color_override("font_color", col)
		lbl.add_theme_font_size_override("font_size", fsz)
		if font:
			lbl.add_theme_font_override("font", font)
		row.add_child(lbl)

	var off_n: int = int(eff.get("runs_offered", 0))
	var pick_raw = eff.get("pick_rate", null)
	var pick_col: Color = UIStyle.INK_MUTED
	if _is_num(pick_raw) and off_n > 0:
		var pf: float = float(pick_raw)
		if pf >= 0.65:
			pick_col = UIStyle.CASH_TEXT_ON_CREAM
		elif pf >= 0.35:
			pick_col = UIStyle.POP_TEXT_ON_CREAM
		elif pf <= 0.20 and off_n >= min_offered and category != "starter":
			pick_col = UIStyle.NOISE_COLOR
		else:
			pick_col = UIStyle.INK_DARK

	var wr_raw = eff.get("win_rate_with", null)
	var wr_col: Color = UIStyle.INK_MUTED
	if _is_num(wr_raw):
		wr_col = UIStyle.CASH_TEXT_ON_CREAM if float(wr_raw) >= 0.60 else UIStyle.INK_DARK

	var wd_raw = eff.get("win_rate_delta", null)
	var wd_col: Color = UIStyle.INK_MUTED
	if _is_num(wd_raw):
		var df: float = float(wd_raw)
		if df >= 0.05:
			wd_col = UIStyle.CASH_TEXT_ON_CREAM
		elif df <= -0.05:
			wd_col = UIStyle.NOISE_COLOR
		else:
			wd_col = UIStyle.INK_DARK

	var isrc: String = str(eff.get("impact_source", "none"))
	var pop_raw = eff.get("avg_pop_per_copy", null)
	var pop_str: String = _fmt_impact(pop_raw, false, isrc)
	var pop_col: Color = UIStyle.INK_MUTED
	if pop_str != "-":
		pop_col = UIStyle.NOISE_COLOR if float(pop_raw) < -0.05 else UIStyle.POP_TEXT_ON_CREAM

	var cash_raw = eff.get("avg_cash_per_copy", null)
	var cash_str: String = _fmt_impact(cash_raw, true, isrc)
	var cash_col: Color = UIStyle.INK_MUTED
	if cash_str != "-":
		cash_col = UIStyle.NOISE_COLOR if float(cash_raw) < -0.05 else UIStyle.CASH_TEXT_ON_CREAM

	var buy_raw = eff.get("avg_first_buy_day", null)
	var buy_str: String = "Starter" if category == "starter" else (("D" + _fmt_avg(buy_raw, 1)) if _is_num(buy_raw) else "-")

	var p_mvps: int = int(raw_entry.get("pop_mvp_count", 0))
	var c_mvps: int = int(raw_entry.get("cash_mvp_count", 0))
	var mvp_parts: Array[String] = []
	if p_mvps > 0:
		mvp_parts.append("%dP" % p_mvps)
	if c_mvps > 0:
		mvp_parts.append("%d$" % c_mvps)
	var mvp_str: String = " · ".join(mvp_parts) if not mvp_parts.is_empty() else "-"

	var by_sc = raw_entry.get("by_scenario", {})
	var sc_count: int = 0
	if by_sc is Dictionary:
		for sk in by_sc.keys():
			if by_sc[sk] is Dictionary and (int(by_sc[sk].get("runs_offered", 0)) > 0 or int(by_sc[sk].get("impact_runs", 0)) > 0):
				sc_count += 1
	var sc_str: String = "%d scen. · Info" % sc_count if sc_count > 0 else "No runs yet"

	make_cell.call("OfferedLabel", str(off_n) if off_n > 0 else "-", 312.0, 88.0, HORIZONTAL_ALIGNMENT_CENTER, UIStyle.INK_DARK if off_n > 0 else UIStyle.INK_MUTED)
	make_cell.call("PickRateLabel", _fmt_pct(pick_raw), 404.0, 96.0, HORIZONTAL_ALIGNMENT_CENTER, pick_col)
	make_cell.call("AvgDeckLabel", _fmt_avg(eff.get("avg_final_deck_copies", null), 2) if off_n > 0 else "-", 504.0, 112.0, HORIZONTAL_ALIGNMENT_CENTER, UIStyle.WOOD_DARK if off_n > 0 else UIStyle.INK_MUTED)
	make_cell.call("WinRateLabel", _fmt_pct(wr_raw), 620.0, 96.0, HORIZONTAL_ALIGNMENT_CENTER, wr_col)
	make_cell.call("WinDeltaLabel", _fmt_delta_pct(wd_raw), 720.0, 96.0, HORIZONTAL_ALIGNMENT_CENTER, wd_col)
	make_cell.call("PopCopyLabel", pop_str, 820.0, 156.0, HORIZONTAL_ALIGNMENT_RIGHT, pop_col)
	make_cell.call("CashCopyLabel", cash_str, 980.0, 160.0, HORIZONTAL_ALIGNMENT_RIGHT, cash_col)
	make_cell.call("BuyDayLabel", buy_str, 1148.0, 108.0, HORIZONTAL_ALIGNMENT_CENTER, UIStyle.INK_MUTED if buy_str == "-" or buy_str == "Starter" else UIStyle.INK_DARK, 15)
	make_cell.call("MvpLabel", mvp_str, 1260.0, 118.0, HORIZONTAL_ALIGNMENT_CENTER, UIStyle.POP_TEXT_ON_CREAM if mvp_str != "-" else UIStyle.INK_MUTED, 15)
	make_cell.call("ScenariosLabel", sc_str, 1384.0, 172.0, HORIZONTAL_ALIGNMENT_RIGHT, UIStyle.INK_MUTED, 14)

	var tip: String = _build_cat_row_tooltip(eff, raw_entry, scenarios_list)
	_attach_cs_tooltip(row, tip, "top", true)
	return row

func _refresh_cat_stats_table() -> void:
	if not is_instance_valid(_cs_table_vbox):
		return
	_hide_cs_tooltip()
	_clear_container_children(_cs_table_vbox)

	var data: Dictionary = _get_cached_cat_stats()
	var raw_cats = data.get("cats", [])
	var scenarios_list: Array = data.get("scenarios", []) if (data.get("scenarios", []) is Array) else []
	var min_offered: int = int(data.get("min_offered_threshold", 3))
	var entries: Array[Dictionary] = []

	if raw_cats is Array:
		for raw in raw_cats:
			if not (raw is Dictionary):
				continue
			var category: String = str(raw.get("category", "shop"))
			if _cs_category == CatStatsCategory.SHOP and category != "shop":
				continue
			elif _cs_category == CatStatsCategory.STAR and category != "star":
				continue
			elif _cs_category == CatStatsCategory.STARTER and category != "starter":
				continue
			var cname: String = str(raw.get("name", ""))
			if not _cs_search_query.is_empty() and not cname.to_lower().contains(_cs_search_query):
				continue
			var eff: Dictionary = _get_effective_cat_entry(raw, _cs_selected_scenario_key)
			if eff.is_empty():
				continue
			entries.append({"eff": eff, "raw": raw})

	var sort_mode: int = _cs_sort
	var deprioritize_starters: bool = (_cs_category != CatStatsCategory.STARTER) and (sort_mode == CatStatsSort.FAVORITE or sort_mode == CatStatsSort.AVOIDED)

	entries.sort_custom(func(wrap_a: Dictionary, wrap_b: Dictionary) -> bool:
		var a: Dictionary = wrap_a["eff"]
		var b: Dictionary = wrap_b["eff"]
		var cat_a: String = str(a.get("category", "shop"))
		var cat_b: String = str(b.get("category", "shop"))
		var off_a: int = int(a.get("runs_offered", 0))
		var off_b: int = int(b.get("runs_offered", 0))
		var imp_a: int = int(a.get("impact_runs", 0))
		var imp_b: int = int(b.get("impact_runs", 0))

		if deprioritize_starters:
			var st_a: bool = (cat_a == "starter" or cat_a == "summon")
			var st_b: bool = (cat_b == "starter" or cat_b == "summon")
			if st_a != st_b:
				return not st_a

		if sort_mode != CatStatsSort.POP_COPY and sort_mode != CatStatsSort.CASH_COPY:
			var has_data_a: bool = off_a > 0 or imp_a > 0
			var has_data_b: bool = off_b > 0 or imp_b > 0
			if has_data_a != has_data_b:
				return has_data_a

		match sort_mode:
			CatStatsSort.AVOIDED:
				var pa: float = float(a.get("pick_rate", 2.0)) if _is_num(a.get("pick_rate", null)) else 2.0
				var pb: float = float(b.get("pick_rate", 2.0)) if _is_num(b.get("pick_rate", null)) else 2.0
				if not is_equal_approx(pa, pb):
					return pa < pb
				var da: float = float(a.get("avg_final_deck_copies", 999.0)) if _is_num(a.get("avg_final_deck_copies", null)) else 999.0
				var db: float = float(b.get("avg_final_deck_copies", 999.0)) if _is_num(b.get("avg_final_deck_copies", null)) else 999.0
				if not is_equal_approx(da, db):
					return da < db
				if off_a != off_b:
					return off_a > off_b
			CatStatsSort.AVG_DECK:
				var da: float = float(a.get("avg_final_deck_copies", -1.0)) if _is_num(a.get("avg_final_deck_copies", null)) else -1.0
				var db: float = float(b.get("avg_final_deck_copies", -1.0)) if _is_num(b.get("avg_final_deck_copies", null)) else -1.0
				if not is_equal_approx(da, db):
					return da > db
				var pa: float = float(a.get("pick_rate", -1.0)) if _is_num(a.get("pick_rate", null)) else -1.0
				var pb: float = float(b.get("pick_rate", -1.0)) if _is_num(b.get("pick_rate", null)) else -1.0
				if not is_equal_approx(pa, pb):
					return pa > pb
			CatStatsSort.POP_COPY:
				var has_a: bool = imp_a > 0 and _is_num(a.get("avg_pop_per_copy", null)) and str(a.get("impact_source", "none")) != "none"
				var has_b: bool = imp_b > 0 and _is_num(b.get("avg_pop_per_copy", null)) and str(b.get("impact_source", "none")) != "none"
				if has_a != has_b:
					return has_a
				if has_a:
					var va: float = float(a.get("avg_pop_per_copy", 0.0))
					var vb: float = float(b.get("avg_pop_per_copy", 0.0))
					if not is_equal_approx(va, vb):
						return va > vb
				if imp_a != imp_b:
					return imp_a > imp_b
			CatStatsSort.CASH_COPY:
				var has_a: bool = imp_a > 0 and _is_num(a.get("avg_cash_per_copy", null)) and str(a.get("impact_source", "none")) != "none"
				var has_b: bool = imp_b > 0 and _is_num(b.get("avg_cash_per_copy", null)) and str(b.get("impact_source", "none")) != "none"
				if has_a != has_b:
					return has_a
				if has_a:
					var va: float = float(a.get("avg_cash_per_copy", 0.0))
					var vb: float = float(b.get("avg_cash_per_copy", 0.0))
					if not is_equal_approx(va, vb):
						return va > vb
				if imp_a != imp_b:
					return imp_a > imp_b
			CatStatsSort.WIN_RATE:
				var has_a: bool = _is_num(a.get("win_rate_with", null))
				var has_b: bool = _is_num(b.get("win_rate_with", null))
				if has_a != has_b:
					return has_a
				if has_a:
					var wa: float = float(a.get("win_rate_with", 0.0))
					var wb: float = float(b.get("win_rate_with", 0.0))
					if not is_equal_approx(wa, wb):
						return wa > wb
					var rpa: int = int(a.get("runs_picked", 0))
					var rpb: int = int(b.get("runs_picked", 0))
					if rpa != rpb:
						return rpa > rpb
			_:
				var pa: float = float(a.get("pick_rate", -1.0)) if _is_num(a.get("pick_rate", null)) else -1.0
				var pb: float = float(b.get("pick_rate", -1.0)) if _is_num(b.get("pick_rate", null)) else -1.0
				if not is_equal_approx(pa, pb):
					return pa > pb
				var da: float = float(a.get("avg_final_deck_copies", -1.0)) if _is_num(a.get("avg_final_deck_copies", null)) else -1.0
				var db: float = float(b.get("avg_final_deck_copies", -1.0)) if _is_num(b.get("avg_final_deck_copies", null)) else -1.0
				if not is_equal_approx(da, db):
					return da > db
				var rpa: int = int(a.get("runs_picked", 0))
				var rpb: int = int(b.get("runs_picked", 0))
				if rpa != rpb:
					return rpa > rpb

		return str(a.get("name", "")) < str(b.get("name", ""))
	)

	for i in range(entries.size()):
		_cs_table_vbox.add_child(_make_cs_table_row(entries[i]["eff"], entries[i]["raw"], i, min_offered, scenarios_list))

	if is_instance_valid(_cs_empty_table_lbl):
		_cs_empty_table_lbl.visible = entries.is_empty()
	if is_instance_valid(_cs_table_scroll):
		_cs_table_scroll.scroll_vertical = 0

func _refresh_cat_stats_tab() -> void:
	if not is_instance_valid(_cat_stats_pane):
		return
	_hide_cs_tooltip()
	var content_root: Control = _cat_stats_pane.get_node_or_null("CatStatsContent")
	var data: Dictionary = _get_cached_cat_stats()
	var completed_runs: int = int(data.get("completed_runs", 0)) if not data.is_empty() else 0

	if data.is_empty():
		if is_instance_valid(content_root):
			content_root.visible = false
		if is_instance_valid(_cs_status_box):
			_cs_status_box.visible = true
		if _cs_loading:
			_catalogue_header.text = "Cat Stats · Syncing..."
			_cs_status_lbl.text = "Loading your Cat Stats from run history..."
			_cs_retry_btn.visible = false
		else:
			_catalogue_header.text = "Cat Stats · Offline"
			if not _cs_fetch_error.is_empty():
				_cs_status_lbl.text = "Cat Stats require an online synced account (%s)." % _cs_fetch_error
			else:
				_cs_status_lbl.text = "Cat Stats sync automatically from your online run history."
			_cs_retry_btn.visible = true
		return

	if completed_runs <= 0:
		if is_instance_valid(content_root):
			content_root.visible = false
		if is_instance_valid(_cs_status_box):
			_cs_status_box.visible = true
		_catalogue_header.text = "Cat Stats · 0 Completed Runs"
		_cs_status_lbl.text = "Finish a run (win or loss) to unlock your Favorites, Most Avoided, and Per-Copy Cat Impact!"
		_cs_retry_btn.visible = false
		return

	if is_instance_valid(content_root):
		content_root.visible = true
	if is_instance_valid(_cs_status_box):
		_cs_status_box.visible = false

	_populate_cs_scenarios(data)

	var exact_n: int = int(data.get("runs_with_exact_impact", 0))
	var est_n: int = int(data.get("runs_with_estimated_impact", 0))
	var max_days_n: int = int(data.get("max_days", GameConstants.MAX_DAYS))
	var impact_tag: String = ""
	if exact_n > 0 and est_n > 0:
		impact_tag = " · %d exact, %d ~est." % [exact_n, est_n]
	elif est_n > 0:
		impact_tag = " · ~est. historical impact"
	elif exact_n > 0:
		impact_tag = " · exact impact"
	_catalogue_header.text = "%d Completed %s · %d-Day Impact%s" % [
		completed_runs,
		"Run" if completed_runs == 1 else "Runs",
		max_days_n,
		impact_tag,
	]

	# Rebuild Spotlight Strip (reacts dynamically to selected scenario!)
	_clear_container_children(_cs_spotlight_box)
	var sp: Dictionary = _compute_active_spotlights(data, _cs_selected_scenario_key)
	var favs: Array = sp.get("favorites", []) if (sp.get("favorites", []) is Array) else []
	var avoided: Array = sp.get("most_avoided", []) if (sp.get("most_avoided", []) is Array) else []
	var top_pop: Array = sp.get("top_pop_impact", []) if (sp.get("top_pop_impact", []) is Array) else []
	var top_cash: Array = sp.get("top_cash_impact", []) if (sp.get("top_cash_impact", []) is Array) else []

	_cs_spotlight_box.add_child(_make_cs_spotlight_card("SpotlightFavoriteCard", "FAVORITE CAT", "amber", favs, "favorite"))
	_cs_spotlight_box.add_child(_make_cs_spotlight_card("SpotlightAvoidedCard", "MOST AVOIDED", "coral", avoided, "avoided"))
	_cs_spotlight_box.add_child(_make_cs_spotlight_card("SpotlightPopCard", "TOP POP / COPY", "pop", top_pop, "pop"))
	_cs_spotlight_box.add_child(_make_cs_spotlight_card("SpotlightCashCard", "TOP CASH / COPY", "green", top_cash, "cash"))

	# Rebuild Secondary Insights & Table
	_rebuild_cs_insights_strip(data)
	_style_cs_pill_group(_cs_cat_filter_btns, _cs_category, 15)
	_style_cs_pill_group(_cs_sort_btns, _cs_sort, 15)
	_refresh_cat_stats_table()

