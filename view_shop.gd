extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const CatInHouseScript = preload("res://cat_in_house.gd")
const CatInShopScene = preload("res://cat_in_shop.tscn")

const MAX_EACH_NORMAL_CAT: int = 4

var shop_cards: Array[Node] = []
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

	var upg_panel: Panel = $TowerCard/UpgradePreview
	upg_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#3D4A3B"), UIStyle.CASH_COLOR, 14, 3, 4, 0, 0))
	$TowerCard/UpgradePreview/TreeLevelPill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#243125"), UIStyle.CASH_COLOR, 10, 2, 0, 0, 0))
	var lvl_lbl: Label = $TowerCard/UpgradePreview/TreeLevelLabel
	lvl_lbl.add_theme_color_override("font_color", UIStyle.CREAM_BG)
	lvl_lbl.add_theme_color_override("font_outline_color", UIStyle.WOOD_DARK)
	lvl_lbl.add_theme_constant_override("outline_size", 4)
	lvl_lbl.add_theme_font_size_override("font_size", 22)

	var slots_cap: Label = $TowerCard/UpgradePreview/SlotsCaption
	slots_cap.add_theme_color_override("font_color", Color("#E8D3B9"))
	slots_cap.add_theme_color_override("font_outline_color", UIStyle.WOOD_DARK)
	slots_cap.add_theme_constant_override("outline_size", 3)
	slots_cap.add_theme_font_size_override("font_size", 16)

	var upg_lbl: Label = $TowerCard/UpgradePreview/UpgradeNameLabel
	upg_lbl.add_theme_color_override("font_color", UIStyle.CREAM_BG)
	upg_lbl.add_theme_color_override("font_outline_color", UIStyle.WOOD_DARK)
	upg_lbl.add_theme_constant_override("outline_size", 3)
	upg_lbl.add_theme_font_size_override("font_size", 22)

	var upg_btn: Button = $TowerCard/UpgradePreview/UpgradeCostPill
	UIStyle.style_button(upg_btn, "shop_cash_buy", 34, 14)
	var normal_sb = upg_btn.get_theme_stylebox("normal")
	if normal_sb is StyleBoxFlat:
		normal_sb.content_margin_right = 66
		normal_sb.content_margin_left = 14
		normal_sb.content_margin_top = 4
		normal_sb.content_margin_bottom = 4
		upg_btn.add_theme_stylebox_override("hover", normal_sb)
		upg_btn.add_theme_stylebox_override("pressed", normal_sb)
	upg_btn.focus_mode = Control.FOCUS_NONE
	upg_btn.mouse_default_cursor_shape = Control.CURSOR_ARROW

	$TowerCard/UpgradePreview/UpgradeCostPill/PlusOneLabel.add_theme_color_override("font_color", UIStyle.CREAM_BG)
	$TowerCard/UpgradePreview/UpgradeCostPill/PlusOneLabel.add_theme_font_size_override("font_size", 20)
	$TowerCard/UpgradePreview/UpgradeCostPill/SlotLabel.add_theme_color_override("font_color", Color("#C7F2D6"))
	$TowerCard/UpgradePreview/UpgradeCostPill/SlotLabel.add_theme_font_size_override("font_size", 13)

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
	$TowerCard/UpgradePreview/UpgradeCostPill.text = "$%d" % upgrade_cost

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
