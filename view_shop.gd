extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const CatInHouseScript = preload("res://cat_in_house.gd")
const CatInShopScene = preload("res://cat_in_shop.tscn")
const CatInShopScript = preload("res://cat_in_shop.gd")

const MAX_EACH_NORMAL_CAT: int = 4
const BAR_TRACK_WIDTH: float = 388.0
const SCRIM_COLOR_DEEP := Color(0.094, 0.055, 0.031, 0.78)
const KNOWN_STAR_CAT_NAMES: Array[String] = [
	"Mew Cat",
	"Party Cat",
	"Alien Cat",
	"Astronaut Cat",
	"Box Cat",
	"Cat-Al-Gaib",
	"Cowboy Cat",
	"Ghostbuster Cat",
	"Hero Cat",
	"Kirby Cat",
	"Meowth",
	"Nyan Cat",
]

var shop_cards: Array[Node] = []
var _upgrade_preview_price_label: Label = null
var _upgrade_preview_unit_label: Label = null
var _upgrade_preview_check_pill: PanelContainer = null
var _upgrade_preview_portrait: Panel = null
var _upgrade_preview_stock_badge: PanelContainer = null
var _upgrade_preview_stock_label: Label = null
var _upgrade_preview_stock_sub: Label = null
var _tower_status_pill: PanelContainer = null
var _tower_status_label: Label = null

var _budget_card: Panel = null
var _budget_status_pill: PanelContainer = null
var _budget_status_label: Label = null
var _pop_val_label: Label = null
var _pop_banked_bar: ColorRect = null
var _pop_pending_bar: ColorRect = null
var _cash_val_label: Label = null
var _cash_banked_bar: ColorRect = null
var _cash_pending_bar: ColorRect = null
var _afford_summary_label: RichTextLabel = null

var _filter_buttons: Dictionary = {}
var _active_filter: String = "all"
var _search_edit: LineEdit = null
var _search_query: String = ""
var _close_btn: Button = null
var _filter_box: HBoxContainer = null

var _last_tower_size: int = 5
var _last_proj_pop: int = 0
var _last_proj_cash: int = 0
var _last_stars_owned: int = 0
var _last_busted: bool = false
var _last_can_salvage: bool = true
var _suppress_cancel_frame: int = -1

signal closed

func _ready() -> void:
	_apply_theme()

func _apply_theme() -> void:
	var font := UIStyle.get_font()
	$BackdropDim.color = SCRIM_COLOR_DEEP

	# Header bar with read-only pill + standardized top-right close button
	$HeaderPanel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 20, 4, 8, 16, 10))
	$HeaderPanel/TitleLabel.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	$HeaderPanel/TitleLabel.add_theme_font_size_override("font_size", 34)
	$HeaderPanel/BudgetSummaryLabel.add_theme_color_override("default_color", UIStyle.INK_DARK)
	UIStyle.apply_rich_text_fonts($HeaderPanel/BudgetSummaryLabel, 19, 19)
	$HeaderPanel/SubtitleLabel.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	$HeaderPanel/SubtitleLabel.add_theme_font_size_override("font_size", 16)

	var ro_pill := PanelContainer.new()
	ro_pill.name = "ReadOnlyBadge"
	ro_pill.position = Vector2(278, 21)
	ro_pill.size = Vector2(274, 36)
	ro_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ro_pill.add_theme_stylebox_override("panel", UIStyle.make_well_style(18, 10, 4))
	$HeaderPanel.add_child(ro_pill)

	var ro_lbl := Label.new()
	ro_lbl.text = "Read-Only · After Day Ends"
	ro_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ro_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ro_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	ro_lbl.add_theme_font_size_override("font_size", 14)
	if font:
		ro_lbl.add_theme_font_override("font", font)
	ro_pill.add_child(ro_lbl)

	_close_btn = UIStyle.make_close_button(_on_exit_pressed, 46, "Close (Esc)")
	_close_btn.position = Vector2(1788, 16)
	$HeaderPanel.add_child(_close_btn)

	# Left Catalog Card with recessed Chalkboard Shelf inset + Filter/Search toolbar
	$ShopCard.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 4, 10, 0, 0))
	$ShopCard/ShelfInset.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#261D17"), Color("#6B4126"), 16, 3, 0, 0, 0))
	$ShopCard/EmptyLabel.add_theme_color_override("font_color", Color("#D4C3B0"))
	$ShopCard/EmptyLabel.add_theme_font_size_override("font_size", 28)

	_setup_filter_toolbar()
	_setup_budget_sidebar_cards()
	_setup_tower_preview_card()
	_apply_responsive_layout()

	UIStyle.style_button($Exit, "cream", 36, 20)

func _setup_filter_toolbar() -> void:
	var font := UIStyle.get_font()
	_filter_box = HBoxContainer.new()
	_filter_box.name = "FilterBar"
	_filter_box.position = Vector2(20, 15)
	_filter_box.size = Vector2(990, 42)
	_filter_box.add_theme_constant_override("separation", 8)
	$ShopCard.add_child(_filter_box)

	var specs := [
		{"key": "all", "label": "All"},
		{"key": "afford", "label": "✓ Affordable"},
		{"key": "star", "label": "★ Star"},
		{"key": "active", "label": "Active"},
		{"key": "noisy", "label": "Noisy"},
		{"key": "quiet", "label": "Quiet"},
	]
	_filter_buttons.clear()
	for sp in specs:
		var btn := Button.new()
		btn.name = "Filter_" + sp["key"]
		btn.text = sp["label"]
		btn.custom_minimum_size = Vector2(0, 38)
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.focus_mode = Control.FOCUS_NONE
		if font:
			btn.add_theme_font_override("font", font)
		var key: String = sp["key"]
		btn.pressed.connect(func():
			_active_filter = key
			_refresh_filter_buttons()
			_apply_catalog_filters()
		)
		_filter_box.add_child(btn)
		_filter_buttons[key] = btn

	_search_edit = LineEdit.new()
	_search_edit.name = "SearchInput"
	_search_edit.placeholder_text = "Filter cats by name or role..."
	_search_edit.position = Vector2(1038, 14)
	_search_edit.size = Vector2(334, 42)
	_search_edit.clear_button_enabled = true
	_search_edit.add_theme_font_size_override("font_size", 16)
	_search_edit.text_changed.connect(func(new_text: String):
		_search_query = new_text
		_apply_catalog_filters()
	)
	$ShopCard.add_child(_search_edit)
	_refresh_filter_buttons()

func _apply_responsive_layout() -> void:
	var mobile := UIStyle.is_mobile_web()
	if is_instance_valid(_close_btn):
		var csz: float = 54.0 if mobile else 46.0
		_close_btn.custom_minimum_size = Vector2(csz, csz)
		_close_btn.size = Vector2(csz, csz)
		_close_btn.position = Vector2(1782.0, 12.0) if mobile else Vector2(1788.0, 16.0)
	if is_instance_valid(_filter_box):
		_filter_box.position = Vector2(20.0, 12.0) if mobile else Vector2(20.0, 15.0)
		_filter_box.size = Vector2(990.0, 48.0 if mobile else 42.0)
	for btn in _filter_buttons.values():
		if is_instance_valid(btn):
			btn.custom_minimum_size = Vector2(0.0, 46.0 if mobile else 38.0)
	if is_instance_valid(_search_edit):
		_search_edit.position = Vector2(1024.0, 12.0) if mobile else Vector2(1038.0, 14.0)
		_search_edit.size = Vector2(348.0, 46.0) if mobile else Vector2(334.0, 42.0)
		_search_edit.add_theme_font_size_override("font_size", 18 if mobile else 16)
	_refresh_filter_buttons()

func _refresh_filter_buttons() -> void:
	var mobile := UIStyle.is_mobile_web()
	var font_sz: int = 17 if mobile else 15
	for key in _filter_buttons.keys():
		var btn: Button = _filter_buttons[key]
		if not is_instance_valid(btn):
			continue
		var active: bool = (key == _active_filter)
		var bg := UIStyle.WOOD_DARK if active else UIStyle.CREAM_BG_ALT
		var hv := Color("#5A3520") if active else Color("#FFE7BC")
		var bd := UIStyle.WOOD_DARK if active else UIStyle.WOOD_SUBTLE
		var ink := UIStyle.CREAM_BG if active else UIStyle.WOOD_DARK
		var norm_sb := UIStyle.make_panel_style(bg, bd, 18, 2, 0, 14, 4)
		var hov_sb := UIStyle.make_panel_style(hv, UIStyle.WOOD_BORDER, 18, 2, 0, 14, 4)
		btn.add_theme_stylebox_override("normal", norm_sb)
		btn.add_theme_stylebox_override("hover", hov_sb)
		btn.add_theme_stylebox_override("pressed", norm_sb)
		btn.add_theme_stylebox_override("hover_pressed", norm_sb)
		btn.add_theme_stylebox_override("disabled", norm_sb)
		btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		btn.add_theme_color_override("font_color", ink)
		btn.add_theme_color_override("font_hover_color", ink)
		btn.add_theme_color_override("font_pressed_color", ink)
		btn.add_theme_font_size_override("font_size", font_sz)

func _setup_budget_sidebar_cards() -> void:
	var font := UIStyle.get_font()

	# Card 1: Projected End-of-Day Budget Card (eliminates right-side void!)
	_budget_card = Panel.new()
	_budget_card.name = "BudgetCard"
	_budget_card.position = Vector2(1452, 118)
	_budget_card.size = Vector2(432, 278)
	_budget_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 4, 10, 0, 0))
	add_child(_budget_card)

	var b_title := Label.new()
	b_title.text = "Projected Budget"
	b_title.position = Vector2(20, 14)
	b_title.size = Vector2(246, 36)
	b_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	b_title.add_theme_font_size_override("font_size", 22)
	if font:
		b_title.add_theme_font_override("font", font)
	_budget_card.add_child(b_title)

	_budget_status_pill = PanelContainer.new()
	_budget_status_pill.position = Vector2(276, 17)
	_budget_status_pill.size = Vector2(136, 30)
	_budget_status_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CASH_PILL_BG, UIStyle.CASH_PILL_BORDER, 10, 2, 0, 8, 2))
	_budget_card.add_child(_budget_status_pill)

	_budget_status_label = Label.new()
	_budget_status_label.text = "Projected"
	_budget_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_budget_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_budget_status_label.add_theme_color_override("font_color", UIStyle.CASH_PILL_INK)
	_budget_status_label.add_theme_font_size_override("font_size", 14)
	if font:
		_budget_status_label.add_theme_font_override("font", font)
	_budget_status_pill.add_child(_budget_status_label)

	# Popularity dual-segment meter
	var pop_hdr := Label.new()
	pop_hdr.text = "Popularity"
	pop_hdr.position = Vector2(22, 62)
	pop_hdr.size = Vector2(140, 26)
	pop_hdr.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
	pop_hdr.add_theme_font_size_override("font_size", 17)
	if font:
		pop_hdr.add_theme_font_override("font", font)
	_budget_card.add_child(pop_hdr)

	_pop_val_label = Label.new()
	_pop_val_label.text = "0 / 65"
	_pop_val_label.position = Vector2(160, 62)
	_pop_val_label.size = Vector2(250, 26)
	_pop_val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pop_val_label.add_theme_color_override("font_color", UIStyle.INK_DARK)
	_pop_val_label.add_theme_font_size_override("font_size", 17)
	if font:
		_pop_val_label.add_theme_font_override("font", font)
	_budget_card.add_child(_pop_val_label)

	var pop_track := Panel.new()
	pop_track.position = Vector2(22, 92)
	pop_track.size = Vector2(BAR_TRACK_WIDTH, 16)
	pop_track.clip_contents = true
	pop_track.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.SURFACE_COCOA, UIStyle.WOOD_BORDER, 8, 2, 0, 0, 0))
	_budget_card.add_child(pop_track)

	_pop_pending_bar = ColorRect.new()
	_pop_pending_bar.position = Vector2(2, 2)
	_pop_pending_bar.size = Vector2(0, 12)
	_pop_pending_bar.color = Color("#FFE47A")
	pop_track.add_child(_pop_pending_bar)

	_pop_banked_bar = ColorRect.new()
	_pop_banked_bar.position = Vector2(2, 2)
	_pop_banked_bar.size = Vector2(0, 12)
	_pop_banked_bar.color = Color("#D9A31E")
	pop_track.add_child(_pop_banked_bar)

	# Cash dual-segment meter
	var cash_hdr := Label.new()
	cash_hdr.text = "Cash"
	cash_hdr.position = Vector2(22, 126)
	cash_hdr.size = Vector2(140, 26)
	cash_hdr.add_theme_color_override("font_color", UIStyle.CASH_TEXT_ON_CREAM)
	cash_hdr.add_theme_font_size_override("font_size", 17)
	if font:
		cash_hdr.add_theme_font_override("font", font)
	_budget_card.add_child(cash_hdr)

	_cash_val_label = Label.new()
	_cash_val_label.text = "$0 / $30"
	_cash_val_label.position = Vector2(160, 126)
	_cash_val_label.size = Vector2(250, 26)
	_cash_val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_cash_val_label.add_theme_color_override("font_color", UIStyle.INK_DARK)
	_cash_val_label.add_theme_font_size_override("font_size", 17)
	if font:
		_cash_val_label.add_theme_font_override("font", font)
	_budget_card.add_child(_cash_val_label)

	var cash_track := Panel.new()
	cash_track.position = Vector2(22, 156)
	cash_track.size = Vector2(BAR_TRACK_WIDTH, 16)
	cash_track.clip_contents = true
	cash_track.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.SURFACE_COCOA, UIStyle.WOOD_BORDER, 8, 2, 0, 0, 0))
	_budget_card.add_child(cash_track)

	_cash_pending_bar = ColorRect.new()
	_cash_pending_bar.position = Vector2(2, 2)
	_cash_pending_bar.size = Vector2(0, 12)
	_cash_pending_bar.color = UIStyle.CASH_COLOR
	cash_track.add_child(_cash_pending_bar)

	_cash_banked_bar = ColorRect.new()
	_cash_banked_bar.position = Vector2(2, 2)
	_cash_banked_bar.size = Vector2(0, 12)
	_cash_banked_bar.color = UIStyle.BTN_GREEN
	cash_track.add_child(_cash_banked_bar)

	# Summary well inside BudgetCard
	var sum_well := Panel.new()
	sum_well.position = Vector2(20, 192)
	sum_well.size = Vector2(392, 66)
	sum_well.add_theme_stylebox_override("panel", UIStyle.make_well_style(12, 12, 8))
	_budget_card.add_child(sum_well)

	_afford_summary_label = RichTextLabel.new()
	_afford_summary_label.position = Vector2(12, 10)
	_afford_summary_label.size = Vector2(368, 48)
	_afford_summary_label.bbcode_enabled = true
	_afford_summary_label.scroll_active = false
	_afford_summary_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_afford_summary_label.add_theme_color_override("default_color", UIStyle.WOOD_DARK)
	UIStyle.apply_rich_text_fonts(_afford_summary_label, 16, 16)
	sum_well.add_child(_afford_summary_label)

	# Card 3: Planning Tips strip above Exit button
	var tip_card := Panel.new()
	tip_card.name = "TipCard"
	tip_card.position = Vector2(1452, 804)
	tip_card.size = Vector2(432, 116)
	tip_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, UIStyle.WOOD_BORDER, 18, 3, 6, 0, 0))
	add_child(tip_card)

	var tip_title := Label.new()
	tip_title.text = "Planning Tips"
	tip_title.position = Vector2(18, 12)
	tip_title.size = Vector2(396, 26)
	tip_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	tip_title.add_theme_font_size_override("font_size", 17)
	if font:
		tip_title.add_theme_font_override("font", font)
	tip_card.add_child(tip_title)

	var tip_body := Label.new()
	tip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_body.clip_text = true
	tip_body.position = Vector2(18, 40)
	tip_body.custom_minimum_size = Vector2(396, 66)
	tip_body.size = Vector2(396, 66)
	tip_body.text = "Hover or tap any cat card to inspect abilities. Green check pills show what you can afford at day end."
	tip_body.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	tip_body.add_theme_font_size_override("font_size", 15)
	var body_font := UIStyle.get_body_font()
	if body_font:
		tip_body.add_theme_font_override("font", body_font)
	tip_card.add_child(tip_body)
	tip_body.size = Vector2(396, 66)

func _setup_tower_preview_card() -> void:
	var font := UIStyle.get_font()
	$TowerCard.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 4, 10, 0, 0))
	$TowerCard/TowerTitle.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	$TowerCard/TowerTitle.add_theme_font_size_override("font_size", 22)

	_tower_status_pill = PanelContainer.new()
	_tower_status_pill.name = "TowerStatusPill"
	_tower_status_pill.position = Vector2(262, 15)
	_tower_status_pill.size = Vector2(152, 30)
	$TowerCard.add_child(_tower_status_pill)

	_tower_status_label = Label.new()
	_tower_status_label.text = "✓ Can Upgrade"
	_tower_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tower_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tower_status_label.add_theme_font_size_override("font_size", 13)
	if font:
		_tower_status_label.add_theme_font_override("font", font)
	_tower_status_pill.add_child(_tower_status_label)

	var upg_panel: Panel = $TowerCard/UpgradePreview
	_upgrade_preview_portrait = Panel.new()
	_upgrade_preview_portrait.name = "PortraitFrame"
	_upgrade_preview_portrait.position = Vector2(6, 6)
	_upgrade_preview_portrait.size = Vector2(228, 174)
	_upgrade_preview_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upg_panel.add_child(_upgrade_preview_portrait)
	upg_panel.move_child(_upgrade_preview_portrait, 0)

	$TowerCard/UpgradePreview/TowerPreview.offset_left = 108.0
	$TowerCard/UpgradePreview/TowerPreview.offset_top = 24.0
	$TowerCard/UpgradePreview/TowerPreview.offset_right = 224.0
	$TowerCard/UpgradePreview/TowerPreview.offset_bottom = 140.0

	$TowerCard/UpgradePreview/TreeLevelPill.offset_left = 14.0
	$TowerCard/UpgradePreview/TreeLevelPill.offset_top = 22.0
	$TowerCard/UpgradePreview/TreeLevelPill.offset_right = 108.0
	$TowerCard/UpgradePreview/TreeLevelPill.offset_bottom = 60.0

	var lvl_lbl: Label = $TowerCard/UpgradePreview/TreeLevelLabel
	lvl_lbl.offset_left = 14.0
	lvl_lbl.offset_top = 22.0
	lvl_lbl.offset_right = 108.0
	lvl_lbl.offset_bottom = 60.0
	lvl_lbl.add_theme_constant_override("outline_size", 0)
	lvl_lbl.add_theme_font_size_override("font_size", 20)
	if font:
		lvl_lbl.add_theme_font_override("font", font)

	var slots_cap: Label = $TowerCard/UpgradePreview/SlotsCaption
	slots_cap.offset_left = 14.0
	slots_cap.offset_top = 62.0
	slots_cap.offset_right = 108.0
	slots_cap.offset_bottom = 84.0
	slots_cap.add_theme_constant_override("outline_size", 0)
	slots_cap.add_theme_font_size_override("font_size", 14)
	if font:
		slots_cap.add_theme_font_override("font", font)

	var upg_lbl: Label = $TowerCard/UpgradePreview/UpgradeNameLabel
	upg_lbl.offset_left = 10.0
	upg_lbl.offset_top = 144.0
	upg_lbl.offset_right = 230.0
	upg_lbl.offset_bottom = 176.0
	upg_lbl.add_theme_constant_override("outline_size", 0)
	upg_lbl.add_theme_font_size_override("font_size", 20)
	if font:
		upg_lbl.add_theme_font_override("font", font)

	_upgrade_preview_stock_badge = PanelContainer.new()
	_upgrade_preview_stock_badge.name = "StockBadge"
	_upgrade_preview_stock_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_preview_stock_badge.offset_left = 170.0
	_upgrade_preview_stock_badge.offset_top = 184.0
	_upgrade_preview_stock_badge.offset_right = 234.0
	_upgrade_preview_stock_badge.offset_bottom = 242.0
	upg_panel.add_child(_upgrade_preview_stock_badge)

	var badge_vbox := VBoxContainer.new()
	badge_vbox.name = "VBox"
	badge_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	badge_vbox.add_theme_constant_override("separation", -1)
	_upgrade_preview_stock_badge.add_child(badge_vbox)

	_upgrade_preview_stock_label = Label.new()
	_upgrade_preview_stock_label.name = "StockLabel"
	_upgrade_preview_stock_label.text = "+1"
	_upgrade_preview_stock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_preview_stock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_upgrade_preview_stock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_upgrade_preview_stock_label.add_theme_font_size_override("font_size", 20)
	if font:
		_upgrade_preview_stock_label.add_theme_font_override("font", font)
	badge_vbox.add_child(_upgrade_preview_stock_label)

	_upgrade_preview_stock_sub = Label.new()
	_upgrade_preview_stock_sub.name = "StockSubLabel"
	_upgrade_preview_stock_sub.text = "Slot"
	_upgrade_preview_stock_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_preview_stock_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_upgrade_preview_stock_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_upgrade_preview_stock_sub.add_theme_font_size_override("font_size", 11)
	if font:
		_upgrade_preview_stock_sub.add_theme_font_override("font", font)
	badge_vbox.add_child(_upgrade_preview_stock_sub)

	var upg_btn: Button = $TowerCard/UpgradePreview/UpgradeCostPill
	upg_btn.offset_left = 6.0
	upg_btn.offset_top = 184.0
	upg_btn.offset_right = 164.0
	upg_btn.offset_bottom = 242.0
	upg_btn.focus_mode = Control.FOCUS_NONE
	upg_btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
	upg_btn.text = ""
	$TowerCard/UpgradePreview/UpgradeCostPill/PlusOneLabel.visible = false
	$TowerCard/UpgradePreview/UpgradeCostPill/SlotLabel.visible = false

	var row := MarginContainer.new()
	row.name = "ActionRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("margin_left", 6)
	row.add_theme_constant_override("margin_right", 6)
	row.add_theme_constant_override("margin_top", 2)
	row.add_theme_constant_override("margin_bottom", 4)
	upg_btn.add_child(row)

	var center := CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(center)

	var hbox := HBoxContainer.new()
	hbox.name = "HBox"
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 5)
	center.add_child(hbox)

	_upgrade_preview_check_pill = PanelContainer.new()
	_upgrade_preview_check_pill.name = "CheckPill"
	_upgrade_preview_check_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_preview_check_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_upgrade_preview_check_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.BTN_GREEN, UIStyle.BTN_GREEN_BORDER, 9, 1, 0, 4, 1))
	hbox.add_child(_upgrade_preview_check_pill)

	var chk_lbl := Label.new()
	chk_lbl.text = "✓"
	chk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chk_lbl.add_theme_color_override("font_color", Color.WHITE)
	chk_lbl.add_theme_font_size_override("font_size", 12)
	if font:
		chk_lbl.add_theme_font_override("font", font)
	_upgrade_preview_check_pill.add_child(chk_lbl)

	_upgrade_preview_price_label = Label.new()
	_upgrade_preview_price_label.name = "PriceLabel"
	_upgrade_preview_price_label.text = "$2"
	_upgrade_preview_price_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_preview_price_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_upgrade_preview_price_label.add_theme_constant_override("outline_size", 0)
	_upgrade_preview_price_label.add_theme_font_size_override("font_size", 22)
	if font:
		_upgrade_preview_price_label.add_theme_font_override("font", font)
	hbox.add_child(_upgrade_preview_price_label)

	_upgrade_preview_unit_label = Label.new()
	_upgrade_preview_unit_label.name = "UnitLabel"
	_upgrade_preview_unit_label.text = "Cash"
	_upgrade_preview_unit_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_preview_unit_label.size_flags_vertical = Control.SIZE_SHRINK_END
	_upgrade_preview_unit_label.add_theme_constant_override("outline_size", 0)
	_upgrade_preview_unit_label.add_theme_font_size_override("font_size", 14)
	if font:
		_upgrade_preview_unit_label.add_theme_font_override("font", font)
	hbox.add_child(_upgrade_preview_unit_label)

	var help_lbl: RichTextLabel = $TowerCard/TowerHintLabel
	help_lbl.add_theme_color_override("default_color", UIStyle.INK_DARK)
	UIStyle.apply_rich_text_fonts(help_lbl, 16, 16)
	help_lbl.text = "[center][b][color=%s]Cash[/color][/b] upgrades your cat tower.\nEach level lets +1 more cat safely sit on it.[/center]" % UIStyle.CASH_HEX_ON_CREAM

func _refresh_tower_preview_visuals() -> void:
	var upgrade_cost := get_tower_upgrade_cost(_last_tower_size)
	var can_upgrade := _last_proj_cash >= upgrade_cost

	var upg_panel: Panel = $TowerCard/UpgradePreview
	var upg_btn: Button = $TowerCard/UpgradePreview/UpgradeCostPill
	if can_upgrade:
		upg_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#1B3325"), UIStyle.CASH_COLOR, 14, 3, 4, 0, 0))
		_upgrade_preview_portrait.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#E6F9EE"), Color("#269956"), 10, 2, 0, 0, 0))
		$TowerCard/UpgradePreview/TreeLevelPill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#C6F1D6"), Color("#238E4E"), 10, 2, 0, 0, 0))
		$TowerCard/UpgradePreview/TreeLevelLabel.add_theme_color_override("font_color", Color("#135E32"))
		$TowerCard/UpgradePreview/SlotsCaption.add_theme_color_override("font_color", Color("#3E634D"))
		$TowerCard/UpgradePreview/UpgradeNameLabel.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		$TowerCard/UpgradePreview/TowerPreview.modulate = Color.WHITE
		_upgrade_preview_stock_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#12291C"), Color("#269956"), 10, 2, 0, 4, 2))
		_upgrade_preview_stock_label.add_theme_color_override("font_color", Color("#79F2A8"))
		_upgrade_preview_stock_sub.add_theme_color_override("font_color", Color("#64D990"))
		# Flat read-only emerald preview pill (not a 3D clickable buy button!)
		var flat_ok := UIStyle.make_panel_style(Color("#1D3626"), UIStyle.CASH_COLOR, 11, 2, 0, 8, 4)
		upg_btn.add_theme_stylebox_override("normal", flat_ok)
		upg_btn.add_theme_stylebox_override("hover", flat_ok)
		upg_btn.add_theme_stylebox_override("pressed", flat_ok)
		upg_btn.add_theme_stylebox_override("hover_pressed", flat_ok)
		upg_btn.add_theme_stylebox_override("disabled", flat_ok)
		upg_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_upgrade_preview_check_pill.visible = true
		_upgrade_preview_price_label.add_theme_color_override("font_color", Color("#E7FFF0"))
		_upgrade_preview_unit_label.add_theme_color_override("font_color", Color("#B9EBC9"))
		_tower_status_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CASH_PILL_BG, UIStyle.CASH_PILL_BORDER, 10, 2, 0, 8, 2))
		_tower_status_label.text = "✓ Can Upgrade"
		_tower_status_label.add_theme_color_override("font_color", UIStyle.CASH_PILL_INK)
	else:
		upg_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#1B2821"), Color("#3B5747"), 14, 2, 0, 0, 0))
		_upgrade_preview_portrait.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#D8E3DC"), Color("#779483"), 10, 2, 0, 0, 0))
		$TowerCard/UpgradePreview/TreeLevelPill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#C2D1C8"), Color("#7E9988"), 10, 2, 0, 0, 0))
		$TowerCard/UpgradePreview/TreeLevelLabel.add_theme_color_override("font_color", Color("#4B6354"))
		$TowerCard/UpgradePreview/SlotsCaption.add_theme_color_override("font_color", Color("#5E7366"))
		$TowerCard/UpgradePreview/UpgradeNameLabel.add_theme_color_override("font_color", Color("#5D6B62"))
		$TowerCard/UpgradePreview/TowerPreview.modulate = Color(0.84, 0.86, 0.84, 0.78)
		_upgrade_preview_stock_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#132018"), Color("#304D3C"), 10, 2, 0, 4, 2))
		_upgrade_preview_stock_label.add_theme_color_override("font_color", Color("#8EB59E"))
		_upgrade_preview_stock_sub.add_theme_color_override("font_color", Color("#749984"))
		var flat_lock := UIStyle.make_panel_style(Color("#15241B"), Color("#385845"), 11, 2, 0, 8, 4)
		upg_btn.add_theme_stylebox_override("normal", flat_lock)
		upg_btn.add_theme_stylebox_override("hover", flat_lock)
		upg_btn.add_theme_stylebox_override("pressed", flat_lock)
		upg_btn.add_theme_stylebox_override("hover_pressed", flat_lock)
		upg_btn.add_theme_stylebox_override("disabled", flat_lock)
		upg_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_upgrade_preview_check_pill.visible = false
		_upgrade_preview_price_label.add_theme_color_override("font_color", Color("#8EB59E"))
		_upgrade_preview_unit_label.add_theme_color_override("font_color", Color("#749984"))
		_tower_status_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.NOISE_NEG_BG, UIStyle.NOISE_NEG_BORDER, 10, 2, 0, 8, 2))
		_tower_status_label.text = "Need $%d" % upgrade_cost
		_tower_status_label.add_theme_color_override("font_color", UIStyle.NOISE_NEG_INK)

static func _fmt_cash(v: int) -> String:
	return ("-$%d" % abs(v)) if v < 0 else ("$%d" % v)

static func get_tower_upgrade_cost(tower_size: int) -> int:
	return mini(tower_size - 3, GameConstants.MAX_TOWER_UPGRADE_COST)

static func format_budget_bbcode(
	banked_pop: int,
	earned_pop: int,
	banked_cash: int,
	earned_cash: int,
	busted: bool = false,
	can_salvage: bool = true
) -> String:
	var eff_pop := 0 if busted else earned_pop
	var eff_cash := 0 if busted else earned_cash
	var proj_pop := mini(GameConstants.MAX_POPULARITY, banked_pop + eff_pop)
	var proj_cash := mini(GameConstants.MAX_CASH, banked_cash + eff_cash)

	var pop_part: String
	if eff_pop > 0:
		var cap_tag := " (MAX)" if banked_pop + eff_pop >= GameConstants.MAX_POPULARITY else ""
		pop_part = "[b][color=%s]Pop:[/color][/b] %d + %d = [b][color=%s]%d%s[/color][/b]" % [
			UIStyle.POP_HEX_ON_CREAM, banked_pop, eff_pop, UIStyle.POP_HEX_ON_CREAM, proj_pop, cap_tag
		]
	elif eff_pop < 0:
		var res_col := UIStyle.NOISE_HEX if proj_pop < 0 else UIStyle.POP_HEX_ON_CREAM
		pop_part = "[b][color=%s]Pop:[/color][/b] %d - %d = [b][color=%s]%d[/color][/b]" % [
			UIStyle.POP_HEX_ON_CREAM, banked_pop, abs(eff_pop), res_col, proj_pop
		]
	else:
		pop_part = "[b][color=%s]Pop:[/color][/b] [b][color=%s]%d[/color][/b]" % [
			UIStyle.POP_HEX_ON_CREAM, UIStyle.POP_HEX_ON_CREAM, banked_pop
		]

	var cash_part: String
	if eff_cash > 0:
		var cap_tag := " (MAX)" if banked_cash + eff_cash >= GameConstants.MAX_CASH else ""
		cash_part = "[b][color=%s]Cash:[/color][/b] %s + $%d = [b][color=%s]%s%s[/color][/b]" % [
			UIStyle.CASH_HEX_ON_CREAM, _fmt_cash(banked_cash), eff_cash, UIStyle.CASH_HEX_ON_CREAM, _fmt_cash(proj_cash), cap_tag
		]
	elif eff_cash < 0:
		var res_col := UIStyle.NOISE_HEX if proj_cash < 0 else UIStyle.CASH_HEX_ON_CREAM
		cash_part = "[b][color=%s]Cash:[/color][/b] %s - $%d = [b][color=%s]%s[/color][/b]" % [
			UIStyle.CASH_HEX_ON_CREAM, _fmt_cash(banked_cash), abs(eff_cash), res_col, _fmt_cash(proj_cash)
		]
	else:
		var bank_col := UIStyle.NOISE_HEX if banked_cash < 0 else UIStyle.CASH_HEX_ON_CREAM
		cash_part = "[b][color=%s]Cash:[/color][/b] [b][color=%s]%s[/color][/b]" % [
			UIStyle.CASH_HEX_ON_CREAM, bank_col, _fmt_cash(banked_cash)
		]

	var suffix := ""
	if busted:
		suffix = "  [color=%s](Busted: pick 1 cat)[/color]" % UIStyle.NOISE_HEX if can_salvage else "  [color=%s](Busted: +0)[/color]" % UIStyle.NOISE_HEX
	return "[center]%s  ·  %s%s[/center]" % [pop_part, cash_part, suffix]

func _sort_shop_cats(a: Cat, b: Cat) -> bool:
	if a.cost != b.cost:
		return a.cost < b.cost
	return a.name < b.name

func _update_afford_summary() -> void:
	if not is_instance_valid(_afford_summary_label):
		return
	var total_cats: int = shop_cards.size()
	var afford_count: int = 0
	for card in shop_cards:
		if is_instance_valid(card) and card.cat != null:
			if card.num_available > 0 and _last_proj_pop >= card.cat.cost:
				afford_count += 1
	var salvage_note := " (+1 salvaged)" if (_last_busted and _last_can_salvage) else ""
	_afford_summary_label.text = "[center]Can afford [b][color=%s]%d of %d[/color][/b] cats%s\n[b][color=%s]★ %d / %d[/color][/b] Stars owned in deck[/center]" % [
		UIStyle.CASH_HEX_ON_CREAM, afford_count, total_cats, salvage_note,
		UIStyle.POP_HEX_ON_CREAM, _last_stars_owned, GameConstants.STARS_TO_WIN,
	]

func update_budget_summary(
	banked_pop: int,
	earned_pop: int,
	banked_cash: int,
	earned_cash: int,
	busted: bool = false,
	can_salvage: bool = true
) -> void:
	_last_busted = busted
	_last_can_salvage = can_salvage
	$HeaderPanel/BudgetSummaryLabel.text = format_budget_bbcode(
		banked_pop, earned_pop, banked_cash, earned_cash, busted, can_salvage
	)
	var eff_pop := 0 if busted else earned_pop
	var eff_cash := 0 if busted else earned_cash
	_last_proj_pop = mini(GameConstants.MAX_POPULARITY, banked_pop + eff_pop)
	_last_proj_cash = mini(GameConstants.MAX_CASH, banked_cash + eff_cash)

	if is_instance_valid(_budget_status_label):
		var at_cap := (banked_pop + eff_pop >= GameConstants.MAX_POPULARITY) or (banked_cash + eff_cash >= GameConstants.MAX_CASH)
		if busted and can_salvage:
			_budget_status_label.text = "Bust · Pick 1"
			_budget_status_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FEF08A"), Color("#CA8A04"), 10, 2, 0, 8, 2))
			_budget_status_label.add_theme_color_override("font_color", Color("#6B3B00"))
		elif busted:
			_budget_status_label.text = "Busted (+0)"
			_budget_status_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.NOISE_PILL_BG, UIStyle.CREAM_BG, 10, 2, 0, 8, 2))
			_budget_status_label.add_theme_color_override("font_color", Color.WHITE)
		elif _last_proj_cash < 0 or _last_proj_pop < 0:
			_budget_status_label.text = "Cash IOU" if _last_proj_cash < 0 else "At Risk"
			_budget_status_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.NOISE_NEG_BG, UIStyle.NOISE_NEG_BORDER, 10, 2, 0, 8, 2))
			_budget_status_label.add_theme_color_override("font_color", UIStyle.NOISE_NEG_INK)
		elif at_cap:
			_budget_status_label.text = "At Cap"
			_budget_status_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.POP_PILL_BG, UIStyle.POP_PILL_BORDER, 10, 2, 0, 8, 2))
			_budget_status_label.add_theme_color_override("font_color", UIStyle.POP_PILL_INK)
		else:
			_budget_status_label.text = "Projected"
			_budget_status_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CASH_PILL_BG, UIStyle.CASH_PILL_BORDER, 10, 2, 0, 8, 2))
			_budget_status_label.add_theme_color_override("font_color", UIStyle.CASH_PILL_INK)

		var inner_w := BAR_TRACK_WIDTH - 4.0
		var pop_bank_ratio := clampf(float(banked_pop) / float(GameConstants.MAX_POPULARITY), 0.0, 1.0)
		var pop_proj_ratio := clampf(float(_last_proj_pop) / float(GameConstants.MAX_POPULARITY), 0.0, 1.0)
		_pop_banked_bar.size.x = inner_w * minf(pop_bank_ratio, pop_proj_ratio)
		if eff_pop < 0:
			_pop_pending_bar.color = UIStyle.NOISE_COLOR
			var pop_neg_w := inner_w * maxf(pop_bank_ratio, clampf(abs(float(_last_proj_pop)) / float(GameConstants.MAX_POPULARITY), 0.0, 1.0))
			_pop_pending_bar.size.x = maxf(10.0, pop_neg_w) if _last_proj_pop < 0 else (inner_w * pop_bank_ratio)
		else:
			_pop_pending_bar.color = Color("#FFE47A")
			_pop_pending_bar.size.x = inner_w * maxf(pop_bank_ratio, pop_proj_ratio)
		_pop_val_label.add_theme_color_override("font_color", UIStyle.NOISE_COLOR if _last_proj_pop < 0 else UIStyle.INK_DARK)
		if busted and can_salvage:
			_pop_val_label.text = "%d + 1 cat / %d" % [banked_pop, GameConstants.MAX_POPULARITY]
		elif eff_pop > 0:
			_pop_val_label.text = "%d + %d = %d / %d" % [banked_pop, eff_pop, _last_proj_pop, GameConstants.MAX_POPULARITY]
		elif eff_pop < 0:
			_pop_val_label.text = "%d - %d = %d / %d" % [banked_pop, abs(eff_pop), _last_proj_pop, GameConstants.MAX_POPULARITY]
		else:
			_pop_val_label.text = "%d / %d" % [_last_proj_pop, GameConstants.MAX_POPULARITY]

		var cash_bank_ratio := clampf(float(banked_cash) / float(GameConstants.MAX_CASH), 0.0, 1.0)
		var cash_proj_ratio := clampf(float(_last_proj_cash) / float(GameConstants.MAX_CASH), 0.0, 1.0)
		_cash_banked_bar.size.x = inner_w * minf(cash_bank_ratio, cash_proj_ratio)
		if eff_cash < 0 or _last_proj_cash < 0:
			_cash_pending_bar.color = UIStyle.NOISE_COLOR
			var cash_neg_ratio := maxf(cash_bank_ratio, clampf(abs(float(_last_proj_cash)) / float(GameConstants.MAX_CASH), 0.0, 1.0))
			_cash_pending_bar.size.x = maxf(10.0, inner_w * cash_neg_ratio) if _last_proj_cash < 0 else (inner_w * cash_bank_ratio)
		else:
			_cash_pending_bar.color = UIStyle.CASH_COLOR
			_cash_pending_bar.size.x = inner_w * maxf(cash_bank_ratio, cash_proj_ratio)
		_cash_val_label.add_theme_color_override("font_color", UIStyle.NOISE_COLOR if _last_proj_cash < 0 else UIStyle.INK_DARK)
		if busted and can_salvage:
			_cash_val_label.text = "%s + 1 cat / $%d" % [_fmt_cash(banked_cash), GameConstants.MAX_CASH]
		elif eff_cash > 0:
			_cash_val_label.text = "%s + $%d = %s / $%d" % [_fmt_cash(banked_cash), eff_cash, _fmt_cash(_last_proj_cash), GameConstants.MAX_CASH]
		elif eff_cash < 0:
			_cash_val_label.text = "%s - $%d = %s / $%d" % [_fmt_cash(banked_cash), abs(eff_cash), _fmt_cash(_last_proj_cash), GameConstants.MAX_CASH]
		else:
			_cash_val_label.text = "%s / $%d" % [_fmt_cash(_last_proj_cash), GameConstants.MAX_CASH]

	for card in shop_cards:
		if is_instance_valid(card) and card.has_method("set_projected_pop"):
			card.set_projected_pop(_last_proj_pop)

	_refresh_tower_preview_visuals()
	_update_afford_summary()
	_apply_catalog_filters()

func _apply_catalog_filters() -> void:
	if shop_cards.is_empty():
		return
	var q := _search_query.strip_edges().to_lower()
	var visible_count: int = 0
	for card in shop_cards:
		if not is_instance_valid(card) or card.cat == null:
			continue
		var c: Cat = card.cat
		var matches_filter := true
		match _active_filter:
			"afford":
				matches_filter = card.num_available > 0 and _last_proj_pop >= c.cost
			"star":
				matches_filter = c.star
			"active":
				matches_filter = c.has_active_ability()
			"noisy":
				matches_filter = c.trouble > 0 or c.is_quantum() or c.ability_type == Cat.AbilityType.SET_NOISE_TWO or c.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE
			"quiet":
				matches_filter = c.trouble < 0
		var matches_search := true
		if not q.is_empty():
			var role_txt := str(CatInShopScript.get_role_badge_info(c).get("text", "")).to_lower()
			matches_search = c.name.to_lower().contains(q) or role_txt.contains(q) or c.ability_description.to_lower().contains(q)
		card.visible = matches_filter and matches_search
		if card.visible:
			visible_count += 1

	if visible_count == 0:
		$ShopCard/EmptyLabel.text = "No cats match the current filter."
		$ShopCard/EmptyLabel.visible = true
	else:
		$ShopCard/EmptyLabel.visible = false

func open_shop_preview(
	available_cats: Array[Cat],
	owned_counts: Dictionary,
	tower_size: int,
	banked_pop: int,
	earned_pop: int,
	banked_cash: int,
	earned_cash: int,
	busted: bool = false,
	can_salvage: bool = true
) -> void:
	# Raise ViewShop to the end of its parent's child list so background House Controls never intercept clicks
	var p := get_parent()
	if p != null:
		p.move_child(self, p.get_child_count() - 1)
	self.visible = true
	UIStyle.set_modal_active(self, true)
	_apply_responsive_layout()
	_clear_entries()
	_active_filter = "all"
	_search_query = ""
	if is_instance_valid(_search_edit):
		_search_edit.text = ""
	_refresh_filter_buttons()

	_last_tower_size = tower_size
	var upgrade_cost := get_tower_upgrade_cost(tower_size)
	$TowerCard/UpgradePreview/TreeLevelLabel.text = "%d → %d" % [tower_size, tower_size + 1]
	$TowerCard/UpgradePreview/UpgradeCostPill.text = ""
	if is_instance_valid(_upgrade_preview_price_label):
		_upgrade_preview_price_label.text = "$%d" % upgrade_cost

	var grid: GridContainer = $ShopCard/ShopScroll/ShopMargin/ShopGrid
	$ShopCard/ShopScroll.scroll_vertical = 0

	var sorted_cats: Array[Cat] = []
	for c in available_cats:
		if c != null:
			sorted_cats.append(c)
	sorted_cats.sort_custom(_sort_shop_cats)

	# Count owned Star Cats across both shop pool AND summoned / non-shop Stars (e.g., Mew Cat)
	var counted_stars: Dictionary = {}
	_last_stars_owned = 0
	for c in sorted_cats:
		if c.star and not counted_stars.has(c.name):
			counted_stars[c.name] = true
			_last_stars_owned += int(owned_counts.get(c.name, 0))
	for star_name in KNOWN_STAR_CAT_NAMES:
		if not counted_stars.has(star_name):
			counted_stars[star_name] = true
			_last_stars_owned += int(owned_counts.get(star_name, 0))

	if sorted_cats.is_empty():
		$ShopCard/EmptyLabel.text = "No shop cats available in this scenario."
		$ShopCard/EmptyLabel.visible = true
		update_budget_summary(banked_pop, earned_pop, banked_cash, earned_cash, busted, can_salvage)
		return
	$ShopCard/EmptyLabel.visible = false

	var eff_pop := 0 if busted else earned_pop
	var proj_pop := mini(GameConstants.MAX_POPULARITY, banked_pop + eff_pop)

	for cat_res in sorted_cats:
		var display_cat: Cat = cat_res.duplicate(true)
		var owned: int = int(owned_counts.get(display_cat.name, 0))
		var card = CatInShopScene.instantiate()
		card.preview_mode = true
		card.projected_pop = proj_pop
		card.cat = display_cat
		card.num_owned = owned
		if display_cat.star:
			card.num_available = 999
		else:
			card.num_available = maxi(0, MAX_EACH_NORMAL_CAT - owned)
		grid.add_child(card)
		shop_cards.append(card)

	update_budget_summary(banked_pop, earned_pop, banked_cash, earned_cash, busted, can_salvage)

func _clear_entries() -> void:
	for card in shop_cards:
		if is_instance_valid(card):
			if "_toggle_timer" in card and is_instance_valid(card._toggle_timer):
				card._toggle_timer.stop()
				card._toggle_timer.queue_free()
			card.queue_free()
	shop_cards.clear()
	var grid = get_node_or_null("ShopCard/ShopScroll/ShopMargin/ShopGrid")
	if grid != null:
		for child in grid.get_children():
			grid.remove_child(child)
			child.queue_free()

func clean_up() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	self.hide()
	UIStyle.set_modal_active(self, false)
	_clear_entries()

func _exit_tree() -> void:
	UIStyle.set_modal_active(self, false)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if is_instance_valid(_search_edit) and _search_edit.has_focus():
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			if not _search_edit.text.is_empty():
				_search_edit.text = ""
				_search_query = ""
				_apply_catalog_filters()
			_search_edit.release_focus()
			_suppress_cancel_frame = Engine.get_process_frames()
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# Prevent right-click (part of legacy 'cancel' action) from dismissing ViewShop or breaking Search Paste
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()

func _on_exit_pressed() -> void:
	if _suppress_cancel_frame == Engine.get_process_frames():
		return
	clean_up()
	emit_signal("closed")

func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_exit_pressed()
	elif event is InputEventScreenTouch and event.pressed:
		_on_exit_pressed()
