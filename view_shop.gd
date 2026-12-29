extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const CatInHouseScript = preload("res://cat_in_house.gd")
const CatInShopScene = preload("res://cat_in_shop.tscn")

const MAX_EACH_NORMAL_CAT: int = 4

var shop_cards: Array[Node] = []
var _upgrade_preview_price_label: Label = null
signal closed

func _ready() -> void:
	_apply_theme()

func _apply_theme() -> void:
	$HeaderPanel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 20, 4, 8, 16, 10))
	$HeaderPanel/TitleLabel.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	$HeaderPanel/TitleLabel.add_theme_font_size_override("font_size", 38)
	$HeaderPanel/BudgetSummaryLabel.add_theme_color_override("default_color", UIStyle.INK_DARK)
	$HeaderPanel/BudgetSummaryLabel.add_theme_font_size_override("normal_font_size", 26)
	$HeaderPanel/BudgetSummaryLabel.add_theme_font_size_override("bold_font_size", 26)
	$HeaderPanel/SubtitleLabel.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	$HeaderPanel/SubtitleLabel.add_theme_font_size_override("font_size", 20)

	$ShopCard.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 4, 10, 0, 0))
	$ShopCard/EmptyLabel.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	$ShopCard/EmptyLabel.add_theme_font_size_override("font_size", 32)

	$TowerCard.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 4, 10, 0, 0))
	$TowerCard/TowerTitle.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	$TowerCard/TowerTitle.add_theme_font_size_override("font_size", 28)

	var font = UIStyle.get_font()
	var upg_panel: Panel = $TowerCard/UpgradePreview
	upg_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#1B3325"), UIStyle.CASH_COLOR, 14, 3, 4, 0, 0))

	var portrait := Panel.new()
	portrait.name = "PortraitFrame"
	portrait.position = Vector2(6, 6)
	portrait.size = Vector2(228, 174)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#E6F9EE"), Color("#269956"), 10, 2, 0, 0, 0))
	upg_panel.add_child(portrait)
	upg_panel.move_child(portrait, 0)

	$TowerCard/UpgradePreview/TowerPreview.offset_left = 108.0
	$TowerCard/UpgradePreview/TowerPreview.offset_top = 24.0
	$TowerCard/UpgradePreview/TowerPreview.offset_right = 224.0
	$TowerCard/UpgradePreview/TowerPreview.offset_bottom = 140.0

	$TowerCard/UpgradePreview/TreeLevelPill.offset_left = 14.0
	$TowerCard/UpgradePreview/TreeLevelPill.offset_top = 22.0
	$TowerCard/UpgradePreview/TreeLevelPill.offset_right = 108.0
	$TowerCard/UpgradePreview/TreeLevelPill.offset_bottom = 60.0
	$TowerCard/UpgradePreview/TreeLevelPill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#C6F1D6"), Color("#238E4E"), 10, 2, 0, 0, 0))

	var lvl_lbl: Label = $TowerCard/UpgradePreview/TreeLevelLabel
	lvl_lbl.offset_left = 14.0
	lvl_lbl.offset_top = 22.0
	lvl_lbl.offset_right = 108.0
	lvl_lbl.offset_bottom = 60.0
	lvl_lbl.add_theme_color_override("font_color", Color("#135E32"))
	lvl_lbl.add_theme_constant_override("outline_size", 0)
	lvl_lbl.add_theme_font_size_override("font_size", 20)
	if font:
		lvl_lbl.add_theme_font_override("font", font)

	var slots_cap: Label = $TowerCard/UpgradePreview/SlotsCaption
	slots_cap.offset_left = 14.0
	slots_cap.offset_top = 62.0
	slots_cap.offset_right = 108.0
	slots_cap.offset_bottom = 84.0
	slots_cap.add_theme_color_override("font_color", Color("#3E634D"))
	slots_cap.add_theme_constant_override("outline_size", 0)
	slots_cap.add_theme_font_size_override("font_size", 14)
	if font:
		slots_cap.add_theme_font_override("font", font)

	var upg_lbl: Label = $TowerCard/UpgradePreview/UpgradeNameLabel
	upg_lbl.offset_left = 10.0
	upg_lbl.offset_top = 144.0
	upg_lbl.offset_right = 230.0
	upg_lbl.offset_bottom = 176.0
	upg_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	upg_lbl.add_theme_constant_override("outline_size", 0)
	upg_lbl.add_theme_font_size_override("font_size", 20)
	if font:
		upg_lbl.add_theme_font_override("font", font)

	var badge := PanelContainer.new()
	badge.name = "StockBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.anchor_left = 0.0
	badge.anchor_top = 0.0
	badge.anchor_right = 0.0
	badge.anchor_bottom = 0.0
	badge.offset_left = 170.0
	badge.offset_top = 184.0
	badge.offset_right = 234.0
	badge.offset_bottom = 242.0
	badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#12291C"), Color("#269956"), 10, 2, 0, 4, 2))
	upg_panel.add_child(badge)

	var badge_vbox := VBoxContainer.new()
	badge_vbox.name = "VBox"
	badge_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	badge_vbox.add_theme_constant_override("separation", -1)
	badge.add_child(badge_vbox)

	var badge_lbl := Label.new()
	badge_lbl.name = "StockLabel"
	badge_lbl.text = "+1"
	badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_lbl.add_theme_color_override("font_color", Color("#79F2A8"))
	badge_lbl.add_theme_font_size_override("font_size", 20)
	if font:
		badge_lbl.add_theme_font_override("font", font)
	badge_vbox.add_child(badge_lbl)

	var badge_sub := Label.new()
	badge_sub.name = "StockSubLabel"
	badge_sub.text = "Slot"
	badge_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge_sub.add_theme_color_override("font_color", Color("#64D990"))
	badge_sub.add_theme_font_size_override("font_size", 11)
	if font:
		badge_sub.add_theme_font_override("font", font)
	badge_vbox.add_child(badge_sub)

	var upg_btn: Button = $TowerCard/UpgradePreview/UpgradeCostPill
	upg_btn.offset_left = 6.0
	upg_btn.offset_top = 184.0
	upg_btn.offset_right = 164.0
	upg_btn.offset_bottom = 242.0
	UIStyle.style_shop_action_button(upg_btn, "cash", 11)
	var normal_sb = upg_btn.get_theme_stylebox("normal")
	if normal_sb != null:
		upg_btn.add_theme_stylebox_override("hover", normal_sb)
		upg_btn.add_theme_stylebox_override("pressed", normal_sb)
	upg_btn.focus_mode = Control.FOCUS_NONE
	upg_btn.mouse_default_cursor_shape = Control.CURSOR_ARROW
	upg_btn.text = ""
	$TowerCard/UpgradePreview/UpgradeCostPill/PlusOneLabel.visible = false
	$TowerCard/UpgradePreview/UpgradeCostPill/SlotLabel.visible = false

	var row := MarginContainer.new()
	row.name = "ActionRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("margin_left", 8)
	row.add_theme_constant_override("margin_right", 8)
	row.add_theme_constant_override("margin_top", 2)
	row.add_theme_constant_override("margin_bottom", 6)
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

	_upgrade_preview_price_label = Label.new()
	_upgrade_preview_price_label.name = "PriceLabel"
	_upgrade_preview_price_label.text = "$2"
	_upgrade_preview_price_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_preview_price_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_upgrade_preview_price_label.add_theme_color_override("font_color", Color.WHITE)
	_upgrade_preview_price_label.add_theme_color_override("font_shadow_color", Color(0.04, 0.22, 0.10, 0.72))
	_upgrade_preview_price_label.add_theme_constant_override("shadow_offset_x", 0)
	_upgrade_preview_price_label.add_theme_constant_override("shadow_offset_y", 2)
	_upgrade_preview_price_label.add_theme_constant_override("outline_size", 0)
	_upgrade_preview_price_label.add_theme_font_size_override("font_size", 25)
	if font:
		_upgrade_preview_price_label.add_theme_font_override("font", font)
	hbox.add_child(_upgrade_preview_price_label)

	var unit := Label.new()
	unit.name = "UnitLabel"
	unit.text = "Cash"
	unit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	unit.size_flags_vertical = Control.SIZE_SHRINK_END
	unit.add_theme_color_override("font_color", Color("#E6FFF0"))
	unit.add_theme_color_override("font_shadow_color", Color(0.04, 0.22, 0.10, 0.72))
	unit.add_theme_constant_override("shadow_offset_x", 0)
	unit.add_theme_constant_override("shadow_offset_y", 2)
	unit.add_theme_constant_override("outline_size", 0)
	unit.add_theme_font_size_override("font_size", 15)
	if font:
		unit.add_theme_font_override("font", font)
	hbox.add_child(unit)

	var help_lbl: RichTextLabel = $TowerCard/TowerHintLabel
	help_lbl.add_theme_color_override("default_color", UIStyle.INK_DARK)
	help_lbl.add_theme_font_size_override("normal_font_size", 20)
	help_lbl.text = "[center][color=%s]Cash[/color] upgrades your cat tower.\nEach level lets one more cat safely sit on it.[/center]" % UIStyle.CASH_HEX_ON_CREAM

	UIStyle.style_button($Exit, "cream", 40, 22)

static func get_tower_upgrade_cost(tower_size: int) -> int:
	return mini(tower_size - 3, GameConstants.MAX_TOWER_UPGRADE_COST)

static func format_budget_bbcode(
	banked_pop: int,
	earned_pop: int,
	banked_cash: int,
	earned_cash: int,
	busted: bool = false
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
		cash_part = "[b][color=%s]Cash:[/color][/b] $%d + $%d = [b][color=%s]$%d%s[/color][/b]" % [
			UIStyle.CASH_HEX_ON_CREAM, banked_cash, eff_cash, UIStyle.CASH_HEX_ON_CREAM, proj_cash, cap_tag
		]
	elif eff_cash < 0:
		var res_col := UIStyle.NOISE_HEX if proj_cash < 0 else UIStyle.CASH_HEX_ON_CREAM
		cash_part = "[b][color=%s]Cash:[/color][/b] $%d - $%d = [b][color=%s]$%d[/color][/b]" % [
			UIStyle.CASH_HEX_ON_CREAM, banked_cash, abs(eff_cash), res_col, proj_cash
		]
	else:
		cash_part = "[b][color=%s]Cash:[/color][/b] [b][color=%s]$%d[/color][/b]" % [
			UIStyle.CASH_HEX_ON_CREAM, UIStyle.CASH_HEX_ON_CREAM, banked_cash
		]

	var suffix := "  [color=%s](Busted: +0 today)[/color]" % UIStyle.NOISE_HEX if busted else ""
	return "[center]%s   ·   %s%s[/center]" % [pop_part, cash_part, suffix]

func _sort_shop_cats(a: Cat, b: Cat) -> bool:
	if a.cost != b.cost:
		return a.cost < b.cost
	return a.name < b.name

func update_budget_summary(
	banked_pop: int,
	earned_pop: int,
	banked_cash: int,
	earned_cash: int,
	busted: bool = false
) -> void:
	$HeaderPanel/BudgetSummaryLabel.text = format_budget_bbcode(
		banked_pop, earned_pop, banked_cash, earned_cash, busted
	)

func open_shop_preview(
	available_cats: Array[Cat],
	owned_counts: Dictionary,
	tower_size: int,
	banked_pop: int,
	earned_pop: int,
	banked_cash: int,
	earned_cash: int,
	busted: bool = false
) -> void:
	_clear_entries()

	update_budget_summary(banked_pop, earned_pop, banked_cash, earned_cash, busted)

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

	if sorted_cats.is_empty():
		$ShopCard/EmptyLabel.visible = true
		return
	$ShopCard/EmptyLabel.visible = false

	for cat_res in sorted_cats:
		var display_cat: Cat = cat_res.duplicate(true)
		var owned: int = int(owned_counts.get(display_cat.name, 0))
		var card = CatInShopScene.instantiate()
		card.preview_mode = true
		card.cat = display_cat
		card.num_owned = owned
		if display_cat.star:
			card.num_available = 999
		else:
			card.num_available = maxi(0, MAX_EACH_NORMAL_CAT - owned)
		grid.add_child(card)
		shop_cards.append(card)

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
			child.queue_free()

func clean_up() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	self.hide()
	_clear_entries()

func _on_exit_pressed() -> void:
	clean_up()
	emit_signal("closed")

func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_exit_pressed()
	elif event is InputEventScreenTouch and event.pressed:
		_on_exit_pressed()
