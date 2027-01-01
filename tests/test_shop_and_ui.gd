extends "res://tests/test_suite.gd"

const ShopScene = preload("res://shop.tscn")
const UIScene = preload("res://ui.tscn")
const TooltipScene = preload("res://cat_tooltip.tscn")
const ViewDeckScene = preload("res://view_deck.tscn")
const CatInHouseScene = preload("res://cat_in_house.tscn")
const UIStyle = preload("res://ui_style.gd")

func get_suite_name() -> String:
	return "ShopAndUITests"

func get_tests() -> Array[String]:
	return [
		"test_shop_sorts_cats_and_initializes_stock",
		"test_shop_buy_regular_cat_and_sold_out",
		"test_shop_buy_star_cat_increments_owned_counter",
		"test_shop_tower_upgrade_cost_and_purchase",
		"test_shop_handles_fourteen_custom_cats_cleanly",
		"test_schrodinger_timers_stop_when_shop_or_view_deck_closes",
		"test_view_deck_emits_single_pick_or_cancel_signal",
		"test_ui_stats_formatting",
		"test_ui_hud_stat_hover_tooltips",
		"test_ui_cash_bar_tower_upgrade_markers",
		"test_cat_in_house_dbz_cat_zero_and_positive_popularity",
		"test_cat_in_house_frees_placeholder_sprite",
		"test_cat_in_house_uses_cpu_particles_and_isolated_dissolve_shader",
		"test_tooltip_positive_delay_shows_and_hides",
		"test_tooltip_zero_delay_shows_immediately",
		"test_tooltip_clamps_all_edges_and_resets_position",
		"test_bundled_ui_font_covers_all_web_symbols",
		"test_static_cats_get_basic_idle_animation_without_affecting_animated_cats",
		"test_view_deck_scrolls_sorts_and_groups_duplicates",
		"test_shop_undo_restores_cats_sold_out_and_tower_upgrades",
		"test_tap_to_inspect_tooltips_and_long_press_on_touch",
		"test_mobile_web_only_larger_house_and_shop_buttons",
		"test_house_view_shop_preview_modal_and_thresholds",
		"test_p0_ui_audit_regressions",
		"test_p2_ui_audit_regressions",
		"test_shop_view_deck_sort_filter_search_and_hit_testing",
	]

func _spawn_shop(available: Array[Cat], owned: Array[Cat], pop: int, cash: int, tower_size: int = 5, day: int = 1) -> Node2D:
	var shop = ShopScene.instantiate()
	shop.available_cat_types = available
	shop.current_cats = owned
	shop.popularity = pop
	shop.cash = cash
	shop.cat_tower_size = tower_size
	shop.day = day
	tree.root.add_child(shop)
	return shop

func test_shop_sorts_cats_and_initializes_stock() -> void:
	var cheap = load_cat_copy("fisher_cat") # cost 3
	var mid = load_cat_copy("chef_cat") # cost 5
	var star = load_cat_copy("party_cat") # cost 40
	var owned: Array[Cat] = [load_cat_copy("chef_cat"), load_cat_copy("party_cat")]

	var avail: Array[Cat] = [star, mid, cheap]
	var shop = _spawn_shop(avail, owned, 50, 10, 5, 3)
	await wait_frames(2)

	assert_eq(shop.cats_in_shop.size(), 3)
	assert_eq(shop.cats_in_shop[0].cat.name, "Fisher Cat", "Cheapest cat should be first")
	assert_eq(shop.cats_in_shop[1].cat.name, "Chef Cat")
	assert_eq(shop.cats_in_shop[2].cat.name, "Party Cat", "Most expensive cat should be last")
	assert_eq(shop.cats_in_shop[1].num_available, 3, "Owning 1 Chef Cat leaves 3 available")
	assert_null(shop.cats_in_shop[0].get_node_or_null("OwnedCountBadge"), "Duplicate top-right OwnedCountBadge removed")
	assert_false(shop.cats_in_shop[0].get_node("StockBadge/VBox/StockSubLabel").visible, "Unowned cat hides owned sub-label in StockBadge")
	assert_null(shop.cats_in_shop[1].get_node_or_null("OwnedCountBadge"), "Owned normal cat consolidates owned count into StockBadge")
	assert_true(shop.cats_in_shop[1].get_node("StockBadge/VBox/StockSubLabel").visible, "Owned normal cat shows owned count in StockBadge")
	assert_eq(shop.cats_in_shop[1].get_node("StockBadge/VBox/StockSubLabel").text, "1 owned")
	assert_eq(shop.cats_in_shop[2].num_owned, 1, "Star cat shows 1 owned")
	assert_null(shop.cats_in_shop[2].get_node_or_null("OwnedCountBadge"), "Owned star cat consolidates owned count into StockBadge")
	assert_eq(shop.cats_in_shop[2].get_node("StockBadge/VBox/StockLabel").text, "1")
	assert_eq(shop.cats_in_shop[2].get_node("StockBadge/VBox/StockSubLabel").text, "Owned")
	assert_eq(shop.cats_in_shop[2].num_available, 999, "Star cat has unlimited stock")
	await free_node(shop)

func test_shop_buy_regular_cat_and_sold_out() -> void:
	var bongo = load_cat_copy("bongo_cat") # cost 4
	var owned: Array[Cat] = [
		load_cat_copy("bongo_cat"),
		load_cat_copy("bongo_cat"),
		load_cat_copy("bongo_cat"),
	]
	var avail: Array[Cat] = [bongo]
	var shop = _spawn_shop(avail, owned, 10, 0, 5, 1)
	await wait_frames(2)

	var item = shop.cats_in_shop[0]
	assert_eq(item.num_available, 1)
	assert_null(item.get_node_or_null("OwnedCountBadge"), "Owned count consolidated into StockBadge instead of OwnedCountBadge")
	assert_true(item.get_node("StockBadge/VBox/StockSubLabel").visible, "StockSubLabel visible when owning 3 copies")
	assert_eq(item.get_node("StockBadge/VBox/StockSubLabel").text, "3 owned")
	assert_null(item.get_node_or_null("TopStatBar"), "CatInShop uses native left-side stat pills instead of tiny corner TopStatBar")
	assert_true(item.get_node("CatInHouse/PopPill").visible, "CatInShop displays big left-side PopPill")
	assert_eq(item.get_node("CatInHouse/PopPill").size, Vector2(58, 32), "CatInShop PopPill uses full 58x32 native side-pill size")
	assert_true(item.get_node("CatInHouse/NoiseBadge").visible, "CatInShop displays native NoiseBadge for Bongo Cat")
	assert_eq(item.get_node("CatInHouse/NoiseCountLabel").text, "→2", "CatInShop NoiseBadge shows →2 for Bongo Cat")
	assert_true(item.get_node("CatInHouse/AnimatedSprite").position.x > item.get_node("CatInHouse/PopPill").position.x + item.get_node("CatInHouse/PopPill").size.x + 20.0, "Cat sprite clears big left-side pills cleanly")
	assert_eq(item.get_node("StockBadge/VBox/StockLabel").text, "1 left")
	assert_true(item.get_node("StockBadge").offset_left > item.get_node("BuyButton").offset_right, "StockBadge sits cleanly to the right of BuyButton")
	assert_true(item.get_node("BuyButton/ActionRow").visible, "Affordable cat shows Option E ActionRow")
	assert_false(item.get_node("BuyButton/LockedRow").visible, "Affordable cat hides LockedRow")
	assert_eq(item.get_node("BuyButton/ActionRow/Center/HBox/PriceLabel").text, "4")
	assert_eq(item.get_node("BuyButton/ActionRow/Center/HBox/UnitLabel").text, "Pop")
	item._on_buy_button_pressed()
	await wait_frames(2)

	assert_eq(shop.popularity, 6, "Buying cost-4 cat deducts 4 popularity")
	assert_eq(shop.current_cats.size(), 4, "Purchased cat added to deck")
	assert_ne(shop.current_cats[3], bongo, "Purchased cat should be duplicated, not shared template")
	assert_eq(item.num_available, 0)
	assert_null(item.get_node_or_null("OwnedCountBadge"), "Sold-out card uses footer Owned 4/4 label instead of OwnedCountBadge")
	assert_true(item.get_node("SoldOut").visible, "SoldOut banner should appear at 0 remaining")
	assert_false(item.get_node("StockBadge").visible, "StockBadge hides when sold out")
	assert_eq(item.get_node("BuyButton").offset_right, 234.0, "Sold-out BuyButton expands across full card bottom")
	assert_false(item.get_node("BuyButton/ActionRow").visible, "ActionRow hides when sold out")
	assert_false(item.get_node("BuyButton/LockedRow").visible, "LockedRow hides when sold out")
	assert_eq(item.get_node("BuyButton").text, "Owned 4/4 · 4 Pop", "Sold-out footer retains price without duplicating SOLD OUT stamp")
	assert_true(item.get_node("BuyButton").disabled, "BuyButton should disable when sold out")
	await free_node(shop)

func test_shop_buy_star_cat_increments_owned_counter() -> void:
	var party = load_cat_copy("party_cat") # cost 40, star
	var owned: Array[Cat] = [load_cat_copy("party_cat")]
	var avail: Array[Cat] = [party]
	var shop = _spawn_shop(avail, owned, 65, 0, 5, 1)
	await wait_frames(2)

	var item = shop.cats_in_shop[0]
	assert_eq(item.num_owned, 1)
	assert_eq(item.get_node("BuyButton/CatRemaining").text, "1")
	assert_eq(item.get_node("StockBadge/VBox/StockLabel").text, "1")
	assert_eq(item.get_node("StockBadge/VBox/StockSubLabel").text, "Owned")
	assert_true(item.get_node("StockBadge/VBox/StockSubLabel").visible, "Star Cat shows Owned subtitle")
	assert_true(item.get_node("StockBadge").offset_left > item.get_node("BuyButton").offset_right, "Star Cat Owned box sits to the right of BuyButton")
	assert_true(item.get_node("BuyButton/ActionRow/Center/HBox/StarPrefix").visible, "Star Cat shows ★ prefix before price")
	assert_eq(item.get_node("BuyButton/ActionRow/Center/HBox/PriceLabel").text, "40")
	assert_eq(item.get_node("BuyButton/ActionRow/Center/HBox/UnitLabel").text, "Pop")
	assert_true(item.get_node("PortraitFrame/StarSparkles").visible, "Affordable Star Cat displays sparkles")

	item._on_buy_button_pressed()
	await wait_frames(2)

	assert_eq(shop.popularity, 25, "Buying 40-cost Star Cat leaves 25 popularity")
	assert_eq(item.num_owned, 2, "Star Cat num_owned should increment immediately on purchase")
	assert_null(item.get_node_or_null("OwnedCountBadge"), "Star Cat owned count lives in StockBadge")
	assert_eq(item.get_node("BuyButton/CatRemaining").text, "2", "Owned label should update to 2")
	assert_eq(item.get_node("StockBadge/VBox/StockLabel").text, "2")
	assert_eq(item.get_node("StockBadge/VBox/StockSubLabel").text, "Owned")
	assert_true(item.get_node("BuyButton").disabled, "BuyButton should disable when remaining pop < 40")
	assert_false(item.get_node("BuyButton/ActionRow").visible, "Unaffordable Star Cat hides ActionRow")
	assert_true(item.get_node("BuyButton/LockedRow").visible, "Unaffordable Star Cat shows muted LockedRow")
	assert_null(item.get_node("BuyButton").find_child("PadlockIcon", true, false), "Unaffordable Shop cat renders no padlock icon")
	assert_eq(item.get_node("BuyButton/LockedRow/LockBox/LockedPriceLabel").text, "40")
	assert_eq(item.get_node("BuyButton/LockedRow/LockBox/LockedUnitLabel").text, "Pop")
	assert_false(item.get_node("PortraitFrame/StarSparkles").visible, "Unaffordable Star Cat hides sparkles")
	await free_node(shop)

func test_shop_tower_upgrade_cost_and_purchase() -> void:
	var avail: Array[Cat] = [load_cat_copy("bongo_cat")]
	var owned: Array[Cat] = []
	var shop = _spawn_shop(avail, owned, 0, 20, 5, 1)
	await wait_frames(1)

	assert_eq(shop.get_cat_tower_upgrade_cost(5), 2)
	assert_eq(shop.get_cat_tower_upgrade_cost(10), 7)
	assert_eq(shop.get_cat_tower_upgrade_cost(20), 12, "Upgrade cost caps at 12")

	assert_eq(shop.get_node("ColorRect2").color, Color("#261D17"), "Shop interior uses Chalkboard Shelf backdrop")
	assert_eq(shop.get_node("UpgradeTree/StockBadge/VBox/StockLabel").text, "+1")
	assert_eq(shop.get_node("UpgradeTree/StockBadge/VBox/StockSubLabel").text, "Slot")
	assert_eq(shop.get_node("UpgradeTree/TreeLevelLabel").text, "5 → 6")
	assert_eq(shop.get_node("UpgradeTree/UpgradeTreeButton/ActionRow/Center/HBox/PriceLabel").text, "$2")
	assert_eq(shop.get_node("UpgradeTree/UpgradeTreeButton/ActionRow/Center/HBox/UnitLabel").text, "Cash")
	assert_true(shop.get_node("UpgradeTree/UpgradeTreeButton/ActionRow").visible)
	assert_false(shop.get_node("UpgradeTree/UpgradeTreeButton/LockedRow").visible)
	assert_false(shop.get_node("UpgradeTree/UpgradeTreeButton").disabled, "Upgrade button enabled when cash >= cost")
	var card_btn: Button = shop.get_node("UpgradeTree/UpgradeCardButton")
	assert_eq(card_btn.size, shop.get_node("UpgradeTree").size, "Whole UpgradeTree card should be clickable")
	assert_false(card_btn.disabled, "Full-card upgrade button enabled when cash >= cost")

	card_btn.emit_signal("pressed")
	assert_eq(shop.cat_tower_size, 6, "Clicking anywhere on UpgradeTree card increments tower size")
	assert_eq(shop.cash, 18, "Upgrade deducts $2 at level 5")
	assert_eq(shop.get_node("UpgradeTree/TreeLevelLabel").text, "6 → 7")
	assert_eq(shop.get_node("UpgradeTree/UpgradeTreeButton/ActionRow/Center/HBox/PriceLabel").text, "$3")

	shop.cash = 1
	shop.update_labels()
	assert_true(shop.get_node("UpgradeTree/UpgradeTreeButton").disabled, "Upgrade button disables when cash < cost")
	assert_false(shop.get_node("UpgradeTree/UpgradeTreeButton/ActionRow").visible, "Unaffordable Upgrade hides ActionRow")
	assert_true(shop.get_node("UpgradeTree/UpgradeTreeButton/LockedRow").visible, "Unaffordable Upgrade shows muted LockedRow")
	assert_null(shop.get_node("UpgradeTree/UpgradeTreeButton").find_child("PadlockIcon", true, false), "Unaffordable Tower Upgrade renders no padlock icon")
	assert_eq(shop.get_node("UpgradeTree/UpgradeTreeButton/LockedRow/LockBox/LockedPriceLabel").text, "$3")
	assert_eq(shop.get_node("UpgradeTree/UpgradeTreeButton/LockedRow/LockBox/LockedUnitLabel").text, "Cash")
	assert_true(card_btn.disabled, "Full-card upgrade button disables when cash < cost")
	await free_node(shop)

func test_shop_handles_fourteen_custom_cats_cleanly() -> void:
	var keys = ["bongo_cat", "fisher_cat", "police_cat", "amogus_cat", "quiet_cat", "chef_cat", "cookie_cat", "clown_cat", "catjam", "love_cat", "stonk_cat", "fortune_cat", "party_cat", "hero_cat"]
	var avail: Array[Cat] = []
	for k in keys:
		avail.append(load_cat_copy(k))
	var shop = _spawn_shop(avail, [], 20, 10, 5, 1)
	await wait_frames(2)

	assert_eq(shop.cats_in_shop.size(), 14, "Shop should instantiate all 14 custom scenario cats")
	var upgrade_rect: Rect2 = shop.get_node("UpgradeTree").get_global_rect()
	for tile in shop.cats_in_shop:
		assert_false(tile.get_global_rect().intersects(upgrade_rect), "14th custom cat must not overlap UpgradeTree in slot 15")
	await free_node(shop)

func test_schrodinger_timers_stop_when_shop_or_view_deck_closes() -> void:
	var sch = load_cat_copy("shrodinger_cat")
	var avail: Array[Cat] = [sch]
	var owned: Array[Cat] = []
	var shop = _spawn_shop(avail, owned, 10, 0, 5, 1)
	await wait_frames(2)

	var item = shop.cats_in_shop[0]
	var timer = item._toggle_timer
	assert_not_null(timer, "Shop should create child Timer for Schrödinger's cat")
	assert_false(timer.is_stopped())
	await free_node(shop)
	assert_false(is_instance_valid(timer), "Child timer frees automatically with Shop")

	var vd = ViewDeckScene.instantiate()
	tree.root.add_child(vd)
	await wait_frames(1)

	var deck: Array[Cat] = [sch]
	vd.draw_cats(deck, false)
	assert_eq(vd._toggle_timers.size(), 1, "ViewDeck creates a timer for Schrödinger's cat")
	vd.clean_up()
	await wait_frames(2)
	assert_eq(vd._toggle_timers.size(), 0, "ViewDeck clean_up stops and clears toggle timers")
	await free_node(vd)

func test_view_deck_emits_single_pick_or_cancel_signal() -> void:
	var vd = ViewDeckScene.instantiate()
	tree.root.add_child(vd)
	await wait_frames(1)

	var chill = load_cat_copy("chill_cat")
	var received: Array = []
	vd.picked_cat.connect(func(c): received.append(c))

	var deck: Array[Cat] = [chill]
	vd.draw_cats(deck, true)
	vd._on_click_cat(chill, vd.sprites[0])
	assert_eq(received.size(), 1, "Picking a cat should emit picked_cat exactly once (no trailing null)")
	assert_eq(received[0], chill)

	received.clear()
	vd.draw_cats(deck, true)
	vd._on_exit_pressed()
	assert_eq(received.size(), 1, "Closing ViewDeck should emit picked_cat(null) once")
	assert_null(received[0])
	await free_node(vd)

func test_ui_stats_formatting() -> void:
	var ui = UIScene.instantiate()
	tree.root.add_child(ui)
	await wait_frames(1)

	ui.update_stats(12, 5, 4, -2, 7)
	await wait_frames(1)
	assert_contains(ui.get_node("Popularity").text, "12 / 65")
	assert_contains(ui.get_node("Popularity").text, "+4")
	var pop_val: Label = ui.get_node("PopHeaderRow/PopValueLabel")
	var pop_delta: Control = ui.get_node("PopHeaderRow/PopDeltaPill")
	var cash_val: Label = ui.get_node("CashHeaderRow/CashValueLabel")
	var cash_delta: Control = ui.get_node("CashHeaderRow/CashDeltaPill")
	assert_eq(ui.get_node("PopHeaderRow/PopIconBadge/Label").text, "P", "Popularity header uses golden P badge instead of ★")
	assert_eq(ui.get_node("PopHeaderRow/PopTitleLabel").text, "Popularity")
	assert_false(ui.get_node("PopHeaderRow/PopTitleLabel").text.contains("★"), "Popularity header reserves ★ for Star Cats")
	assert_eq(pop_val.text, "12 / 65")
	assert_true(pop_delta.visible)
	assert_eq(ui.get_node("PopHeaderRow/PopDeltaPill/Label").text, "+4")
	assert_true(pop_delta.position.x + pop_delta.size.x < pop_val.position.x, "PopDeltaPill sits immediately to the left of PopValueLabel numerator")
	assert_true(pop_val.position.x - (pop_delta.position.x + pop_delta.size.x) >= 6.0 and pop_val.position.x - (pop_delta.position.x + pop_delta.size.x) <= 9.0, "PopDeltaPill maintains clean 6-8px gap before PopValueLabel")
	assert_contains(ui.get_node("Cash").text, "$5 / $30")
	assert_contains(ui.get_node("Cash").text, "-$2")
	assert_eq(ui.get_node("CashHeaderRow/CashIconBadge/Label").text, "$", "Cash header uses symmetric emerald $ badge")
	assert_eq(ui.get_node("CashHeaderRow/CashTitleLabel").text, "Cash")
	assert_eq(cash_val.text, "$5 / $30")
	assert_true(cash_delta.visible)
	assert_eq(ui.get_node("CashHeaderRow/CashDeltaPill/Label").text, "-$2")
	assert_true(cash_delta.position.x + cash_delta.size.x < cash_val.position.x, "CashDeltaPill sits immediately to the left of CashValueLabel numerator")
	assert_true(cash_val.position.x - (cash_delta.position.x + cash_delta.size.x) >= 6.0 and cash_val.position.x - (cash_delta.position.x + cash_delta.size.x) <= 9.0, "CashDeltaPill maintains clean 6-8px gap before CashValueLabel")
	assert_eq(ui.get_node("Days").text, "Day 7 / 25")
	assert_true(ui.get_node("PopBarBg/PopBarFill").size.x > 0.0, "Pop progress bar should fill proportionally")
	assert_true(ui.get_node("PopBarBg/PopBarPending").visible, "Pending pop bar should show when earned_pop > 0")
	assert_true(ui.get_node("CashBarBg/CashBarNeg").visible, "Negative pending cash segment should show when earned_cash < 0")
	assert_false(ui.get_node("CashHeaderRow/CashIouBadge").visible, "Projected $3 Cash does not trigger IOU warning")

	# Right-aligned value labels stay rock-steady when delta pills toggle off
	var pop_val_right: float = pop_val.position.x + pop_val.size.x
	var cash_val_right: float = cash_val.position.x + cash_val.size.x
	ui.update_stats(12, 5, 0, 0, 7)
	await wait_frames(1)
	assert_false(pop_delta.visible)
	assert_false(cash_delta.visible)
	assert_true(absf((pop_val.position.x + pop_val.size.x) - pop_val_right) < 0.5, "PopValueLabel stays anchored on right edge when delta pill hides")
	assert_true(absf((cash_val.position.x + cash_val.size.x) - cash_val_right) < 0.5, "CashValueLabel stays anchored on right edge when delta pill hides")

	ui.update_stats(12, 1, 4, -3, 7)
	await wait_frames(1)
	var cash_iou: Control = ui.get_node("CashHeaderRow/CashIouBadge")
	assert_true(cash_iou.visible, "Projected negative Cash triggers IOU warning badge")
	assert_true(cash_iou.position.x + cash_iou.size.x < cash_delta.position.x, "CashIouBadge stays to the left of CashDeltaPill")

	ui.set_house_indicators(2, 4, 6, 8)
	assert_eq(ui.get_node("StarsLabel").text, "★ 4 / 4")
	assert_eq(ui.get_node("TowerLabel").text, "Tower 6 / 8")

	ui.update_trouble_chance(3, 4)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "[color=%s]" % UIStyle.NOISE_HEX_BRIGHT)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "Risk: 3/4 (75%)")
	ui.update_trouble_chance(1, 3)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "[color=%s]" % UIStyle.POP_HEX_BRIGHT)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "Risk: 1/3 (33%)")
	ui.update_trouble_chance(1, 5)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "[color=%s]" % UIStyle.CASH_HEX_BRIGHT)
	ui.update_trouble_chance(0, 0)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "[color=%s]" % UIStyle.CASH_HEX_BRIGHT)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "Risk: 0/0")
	ui.update_trouble_chance(0.5, 4)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "[color=%s]" % UIStyle.CASH_HEX_BRIGHT)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "Risk: 0.5/4")
	ui.update_trouble_chance(1.5, 4)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "[color=%s]" % UIStyle.POP_HEX_BRIGHT)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "Risk: 1.5/4")
	ui.update_trouble_chance(2.5, 4)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "[color=%s]" % UIStyle.NOISE_HEX_BRIGHT)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "Risk: 2.5/4")
	ui.update_trouble_chance(2.0, 5)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "[color=%s]" % UIStyle.POP_HEX_BRIGHT)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "Risk: 2/5 (40%)")
	assert_false(ui.get_node("TroubleChanceLabel").text.contains("2.0/5"), "Whole float counts should format without .0")
	await free_node(ui)

func test_ui_hud_stat_hover_tooltips() -> void:
	var ui = UIScene.instantiate()
	tree.root.add_child(ui)
	await wait_frames(1)

	var tip: RichTextLabel = ui.get_node("StatTooltip")
	assert_not_null(tip, "House UI should include a StatTooltip popup")
	assert_false(tip.visible, "StatTooltip should start hidden")

	var checks := [
		["DaysHover", UIStyle.POP_HEX_ON_CREAM, "within"],
		["TowerHover", UIStyle.NOISE_HEX, "Stack Overflow"],
		["PopularityHover", UIStyle.POP_HEX_ON_CREAM, "buy new cats"],
		["CashHover", UIStyle.CASH_HEX_ON_CREAM, "upgrade your cat tower"],
		["NoiseHover", UIStyle.NOISE_HEX, "3 Noise"],
		["NoiseChanceHover", UIStyle.NOISE_HEX, "next cat you draw"],
		["StarsHover", UIStyle.POP_HEX_ON_CREAM, "4 ★ Star Cats"],
	]
	for entry in checks:
		var zone: Control = ui.get_node(entry[0])
		assert_not_null(zone, "Missing hover zone %s" % entry[0])
		zone.emit_signal("mouse_entered")
		assert_true(tip.visible, "Hovering %s should show StatTooltip" % entry[0])
		assert_true(tip.position.x >= 0.0 and tip.position.y >= 294.0, "StatTooltip docks cleanly below HUD CardBg instead of overlapping CatTower")
		assert_contains(tip.text, entry[1], "%s tooltip should use semantic color %s" % [entry[0], entry[1]])
		assert_contains(tip.text, entry[2], "%s tooltip should explain its mechanic" % entry[0])
		assert_false(tip.text.contains("—"), "%s tooltip must not contain em dashes" % entry[0])
		zone.emit_signal("mouse_exited")
		assert_false(tip.visible, "Leaving %s should hide StatTooltip" % entry[0])

	await free_node(ui)

func test_ui_cash_bar_tower_upgrade_markers() -> void:
	var UIScript = preload("res://ui.gd")
	# 1. Ground-truth cumulative threshold math across early, showcase, right-edge $30, and cost-capped 15+
	var t5 = UIScript.compute_tower_upgrade_thresholds(5)
	assert_eq(t5.size(), 6, "Tower 5 shows 6 cumulative upgrade thresholds <= $30")
	assert_eq(t5.map(func(d): return int(d["cumulative_cost"])), [2, 5, 9, 14, 20, 27])

	var t6 = UIScript.compute_tower_upgrade_thresholds(6)
	assert_eq(t6.size(), 5, "Tower 6 shows 5 cumulative upgrade thresholds <= $30")
	assert_eq(t6.map(func(d): return int(d["cumulative_cost"])), [3, 7, 12, 18, 25])

	var t7 = UIScript.compute_tower_upgrade_thresholds(7)
	assert_eq(t7.map(func(d): return int(d["cumulative_cost"])), [4, 9, 15, 22, 30], "Tower 7 hits exact $30 cap on 5th upgrade")

	var t15 = UIScript.compute_tower_upgrade_thresholds(15)
	assert_eq(t15.map(func(d): return int(d["cumulative_cost"])), [12, 24], "Tower 15+ caps per-upgrade cost at $12 -> [$12, $24]")
	var t20 = UIScript.compute_tower_upgrade_thresholds(20)
	assert_eq(t20.map(func(d): return int(d["cumulative_cost"])), [12, 24], "Tower 20 stays cost-capped at [$12, $24]")

	# 2. Live UI state transitions, $30 right-edge clamp, and marker hover updating StatTooltip
	var ui = UIScene.instantiate()
	tree.root.add_child(ui)
	await wait_frames(1)

	ui.set_tower_capacity(4, 6)
	ui.update_stats(28, 14, 5, 5, 8)
	var markers_root: Control = ui.get_node("CashUpgradeMarkers")
	assert_not_null(markers_root, "UI builds CashUpgradeMarkers container")

	var m0_hit: Control = markers_root.get_node("CashMarker_0")
	var m3_hit: Control = markers_root.get_node("CashMarker_3") # $18 Pending-Unlocked
	var m4_hit: Control = markers_root.get_node("CashMarker_4") # $25 Upcoming
	var tip: RichTextLabel = ui.get_node("StatTooltip")

	# Banked marker ($3)
	m0_hit.emit_signal("mouse_entered")
	assert_true(tip.visible, "Hovering Banked Cash marker opens StatTooltip")
	assert_contains(tip.text, "Ready", "Banked marker tooltip shows Ready status")
	assert_contains(tip.text, "6 → 7 slots", "Banked marker tooltip shows slot upgrade")
	assert_false(tip.text.contains("—"), "Marker tooltip uses no em dashes")
	m0_hit.emit_signal("mouse_exited")
	assert_false(tip.visible)

	# Pending-Unlocked marker ($18)
	m3_hit.emit_signal("mouse_entered")
	assert_true(tip.visible, "Hovering Pending-Unlocked marker opens StatTooltip")
	assert_contains(tip.text, "Unlocked Today", "Pending marker tooltip shows Unlocked Today")
	assert_false(tip.text.contains("★"), "Pending Cash marker tooltip reserves ★ for Star Cats")
	assert_contains(tip.text, "$3 + $4 + $5 + $6 = [b]$18[/b]", "Multi-upgrade tooltip includes step cost breakdown")
	assert_contains(tip.text, "6 → 10 slots")
	m3_hit.emit_signal("mouse_exited")

	# Upcoming marker ($25)
	m4_hit.emit_signal("mouse_entered")
	assert_contains(tip.text, "+$6 more Cash", "Upcoming marker shows exact shortfall ($19 -> $25 = +$6)")
	m4_hit.emit_signal("mouse_exited")

	# Negative pending (-$3 from $14 -> $11) puts $12 marker (#2) At Risk
	ui.update_stats(28, 14, 5, -3, 8)
	var m2_hit: Control = markers_root.get_node("CashMarker_2")
	m2_hit.emit_signal("mouse_entered")
	assert_contains(tip.text, "At Risk", "Negative pending dropping below banked threshold flags At Risk")
	m2_hit.emit_signal("mouse_exited")

	# Busted drops pending gains cleanly ($18 reverts from Unlocked Today to Upcoming)
	ui.update_stats(28, 14, 5, 5, 8)
	ui.set_busted(true)
	m3_hit.emit_signal("mouse_entered")
	assert_contains(tip.text, "+$4 more Cash", "Busted state forfeits pending cash so $18 needs +$4 from $14 banked")
	m3_hit.emit_signal("mouse_exited")

	# Right-edge $30 clamp on Tower Size 7 (chip stays flush <= CashBarBg right edge 548, y <= 226 above RiskPill 230)
	ui.set_tower_capacity(5, 7)
	await wait_frames(1)
	var chip30: Panel = markers_root.get_node("MarkerChip_4")
	var bar_right: float = ui.get_node("CashBarBg").position.x + ui.get_node("CashBarBg").size.x
	assert_true(chip30.position.x + chip30.size.x <= bar_right + 0.5, "$30 milestone chip clamps flush inside CashBarBg right edge")
	assert_true(chip30.position.y + chip30.size.y < ui.get_node("RiskPill").position.y, "Milestone chips stay cleanly above RiskPill")

	await free_node(ui)

func test_cat_in_house_dbz_cat_zero_and_positive_popularity() -> void:
	var dbz_zero = load_cat_copy("super_saiyan_cat")
	assert_eq(dbz_zero.popularity, 0)
	var node0 = CatInHouseScene.instantiate()
	node0.cat = dbz_zero
	tree.root.add_child(node0)
	await wait_frames(2)
	assert_not_null(node0.get_node_or_null("AnimatedSprite"), "DBZ Cat with 0 pop should instantiate cleanly")
	await free_node(node0)

	var dbz_powered = load_cat_copy("super_saiyan_cat")
	dbz_powered.on_enter()
	dbz_powered.on_enter()
	var node2 = CatInHouseScene.instantiate()
	node2.cat = dbz_powered
	tree.root.add_child(node2)
	await wait_frames(2)
	assert_not_null(node2.get_node_or_null("AnimatedSprite"), "Powered DBZ Cat should instantiate and animate")
	await free_node(node2)

func test_cat_in_house_frees_placeholder_sprite() -> void:
	var node = CatInHouseScene.instantiate()
	var placeholder = node.get_node("PlaceholderAnimatedSprite")
	assert_not_null(placeholder)
	node.cat = load_cat_copy("chill_cat")
	tree.root.add_child(node)
	await wait_frames(2)

	assert_null(node.get_node_or_null("PlaceholderAnimatedSprite"), "Placeholder should be removed from children")
	assert_false(is_instance_valid(placeholder), "PlaceholderAnimatedSprite must be freed rather than leaked")
	await free_node(node)

func test_cat_in_house_uses_cpu_particles_and_isolated_dissolve_shader() -> void:
	var a = CatInHouseScene.instantiate()
	a.cat = load_cat_copy("chill_cat")
	var b = CatInHouseScene.instantiate()
	b.cat = load_cat_copy("fat_cat")
	tree.root.add_child(a)
	tree.root.add_child(b)
	await wait_frames(2)

	assert_true(a.particles is CPUParticles2D, "CatInHouse should use mobile-safe CPUParticles2D")
	assert_null(a.get_node("AnimatedSprite").material, "Dissolve shader should not run on idle cats")
	assert_not_null(a._dissolve_material)
	assert_ne(a._dissolve_material, b._dissolve_material, "Each cat must have an isolated dissolve ShaderMaterial")
	var noise_tex = a._dissolve_material.get_shader_parameter("noise_texture")
	assert_true(noise_tex is NoiseTexture2D and noise_tex.noise != null, "Dissolve shader NoiseTexture2D must have FastNoiseLite assigned")

	a.transporter_animation(0.08)
	assert_eq(a.get_node("AnimatedSprite").material, a._dissolve_material, "Dissolve shader attaches during teleport")
	assert_null(b.get_node("AnimatedSprite").material, "Teleporting cat A must not attach material to cat B")
	await tree.create_timer(0.14).timeout
	assert_null(a.get_node("AnimatedSprite").material, "Dissolve shader detaches after teleport finishes")
	await free_node(a)
	await free_node(b)

func test_tooltip_positive_delay_shows_and_hides() -> void:
	var tt = TooltipScene.instantiate()
	tt.tooltip_delay = 0.05
	tree.root.add_child(tt)
	await wait_frames(1)

	assert_false(tt.visible)
	tt.show_tooltip("Hello cat")
	assert_eq(tt.get_node("RichTextLabel").text, "Hello cat")
	await tree.create_timer(0.1).timeout
	assert_true(tt.visible, "Tooltip should appear after delay")
	tt.hide_tooltip()
	assert_false(tt.visible, "Tooltip should hide on hide_tooltip")
	await free_node(tt)

func test_tooltip_zero_delay_shows_immediately() -> void:
	var tt = TooltipScene.instantiate()
	tt.tooltip_delay = 0
	tree.root.add_child(tt)
	await wait_frames(1)

	assert_false(tt.visible)
	tt.show_tooltip("Instant tooltip")
	assert_true(tt.visible, "Zero-delay tooltip should appear immediately without timer error")
	assert_eq(tt.get_node("RichTextLabel").text, "Instant tooltip")
	tt.hide_tooltip()
	assert_false(tt.visible)
	await free_node(tt)

func test_tooltip_clamps_all_edges_and_resets_position() -> void:
	var parent = Control.new()
	parent.position = Vector2(1800, 1000)
	var tt = TooltipScene.instantiate()
	tt.tooltip_delay = 0
	tt.anchor_right = 0.0
	tt.position = Vector2(200, 100)
	tt.custom_minimum_size = Vector2(300, 100)
	tt.size = Vector2(300, 100)
	parent.add_child(tt)
	tree.root.add_child(parent)
	await wait_frames(1)

	tt.show_tooltip("Edge test")
	var vp_size = tt.get_viewport_rect().size
	assert_true(tt.global_position.x + tt.size.x <= vp_size.x + 0.01, "Tooltip right edge clamped inside viewport")
	assert_true(tt.global_position.y + tt.size.y <= vp_size.y + 0.01, "Tooltip bottom edge clamped inside viewport")

	# Move parent to negative coords -> clamp left/top, then move to center -> restore base offset
	parent.position = Vector2(-500, -500)
	tt.show_tooltip("Neg")
	assert_true(tt.global_position.x >= 0.0, "Tooltip left edge clamped >= 0")
	assert_true(tt.global_position.y >= 0.0, "Tooltip top edge clamped >= 0")

	parent.position = Vector2(100, 100)
	tt.show_tooltip("OK")
	assert_eq(tt.position, Vector2(200, 100), "Tooltip resets to base offset when in bounds")
	await free_node(parent)

func test_bundled_ui_font_covers_all_web_symbols() -> void:
	var font = UIStyle.get_font()
	assert_true(font is FontVariation, "UI font should be a FontVariation with bundled symbol fallback")
	var fv: FontVariation = font
	var fonts_to_check: Array[Font] = []
	if fv.base_font != null:
		fonts_to_check.append(fv.base_font)
	for fb in fv.fallbacks:
		if fb != null:
			fonts_to_check.append(fb)
	assert_true(fonts_to_check.size() >= 2, "UI font must bundle base font + symbol fallback for Web")

	# Every non-ASCII symbol rendered across HUD, buttons, tooltips, graphs, and picker must exist without OS fallbacks
	var required_symbols = ["★", "☆", "♫", "♪", "✓", "←", "→", "×", "•", "·", "–", "—", "é", "ö"]
	for sym in required_symbols:
		var cp = sym.unicode_at(0)
		var covered = false
		for f in fonts_to_check:
			if f.has_char(cp):
				covered = true
				break
		assert_true(covered, "Bundled Web fonts must include glyph '%s' (U+%04X)" % [sym, cp])

	# Dynamically verify every non-ASCII glyph in game scripts/scenes/cat resources is covered by bundled fonts
	var dirs_to_scan = [
		{"dir": "res://", "exts": [".gd", ".tscn"]},
		{"dir": "res://cats/", "exts": [".tres"]},
	]
	for spec in dirs_to_scan:
		var dir = DirAccess.open(spec["dir"])
		if dir == null:
			continue
		dir.list_dir_begin()
		var fname = dir.get_next()
		while fname != "":
			if not dir.current_is_dir():
				var matches_ext = false
				for ext in spec["exts"]:
					if fname.ends_with(ext):
						matches_ext = true
						break
				if matches_ext:
					var fpath = spec["dir"] + fname
					var txt = FileAccess.get_file_as_string(fpath)
					for line in txt.split("\n"):
						var trimmed = line.strip_edges()
						if fname.ends_with(".gd") and trimmed.begins_with("#"):
							continue
						for ci in range(line.length()):
							var cp = line.unicode_at(ci)
							if cp > 127:
								var ok = false
								for f in fonts_to_check:
									if f.has_char(cp):
										ok = true
										break
								assert_true(ok, "%s uses glyph '%s' (U+%04X) missing from bundled Web fonts" % [fpath, line[ci], cp])
			fname = dir.get_next()
		dir.list_dir_end()

func test_static_cats_get_basic_idle_animation_without_affecting_animated_cats() -> void:
	var CatInHouseScript = preload("res://cat_in_house.gd")

	# 1. Static cats get tailored basic idle styles and animate smoothly without shifting anchor center
	var expected_static = {
		"alien_cat": CatInHouseScript.IdleStyle.FLOAT,
		"astronaut_cat": CatInHouseScript.IdleStyle.FLOAT,
		"mew_cat": CatInHouseScript.IdleStyle.FLOAT,
		"kirby_cat": CatInHouseScript.IdleStyle.FLOAT,
		"chill_cat": CatInHouseScript.IdleStyle.CALM,
		"quiet_cat": CatInHouseScript.IdleStyle.CALM,
		"therapist_cat": CatInHouseScript.IdleStyle.CALM,
		"spock_cat": CatInHouseScript.IdleStyle.CALM,
		"king_cat": CatInHouseScript.IdleStyle.CALM,
		"wizard_cat": CatInHouseScript.IdleStyle.CALM,
		"pikachu_cat": CatInHouseScript.IdleStyle.PEPPY,
		"amogus_cat": CatInHouseScript.IdleStyle.PEPPY,
		"clown_cat": CatInHouseScript.IdleStyle.PEPPY,
		"knife_cat": CatInHouseScript.IdleStyle.PEPPY,
		"charmander_cat": CatInHouseScript.IdleStyle.PEPPY,
		"pokemaster_cat": CatInHouseScript.IdleStyle.PEPPY,
		"chef_cat": CatInHouseScript.IdleStyle.BREATHE,
		"witch_cat": CatInHouseScript.IdleStyle.BREATHE,
		"police_cat": CatInHouseScript.IdleStyle.BREATHE,
		"bulbasaur_cat": CatInHouseScript.IdleStyle.BREATHE,
		"squirtle_cat": CatInHouseScript.IdleStyle.BREATHE,
		"eevee_cat": CatInHouseScript.IdleStyle.BREATHE,
	}
	for cat_id in expected_static.keys():
		var node = CatInHouseScene.instantiate()
		node.cat = load_cat_copy(cat_id)
		tree.root.add_child(node)
		await wait_frames(1)
		assert_true(node.has_procedural_idle(), "%s (1-frame static) should enable basic idle animation" % cat_id)
		assert_eq(node.get_idle_style(), expected_static[cat_id], "%s should use expected idle style" % cat_id)
		var center_before = node.get_sprite_center_global()
		var sp = node.get_node("AnimatedSprite")
		var scale_a = sp.scale
		var rot_a = sp.rotation
		var off_a = sp.offset
		node._process(0.45)
		assert_eq(node.get_sprite_center_global(), center_before, "%s idle must keep sprite center anchor steady" % cat_id)
		var moved = scale_a.distance_to(sp.scale) > 0.0005 or absf(rot_a - sp.rotation) > 0.0005 or off_a.distance_to(sp.offset) > 0.05
		assert_true(moved, "%s idle must visibly animate transform over time" % cat_id)
		await free_node(node)

	# 2. Multi-frame animated cats (and multi-part Stretch Cat / DBZ Cat) must NOT double-animate
	var animated_ids = ["bongo_cat", "headphone_cat", "catjam", "popcorn_cat", "rave_cat", "stretch_cat", "super_saiyan_cat", "meowth", "hero_cat", "fortune_cat"]
	for cat_id in animated_ids:
		var node = CatInHouseScene.instantiate()
		node.cat = load_cat_copy(cat_id)
		tree.root.add_child(node)
		await wait_frames(1)
		assert_false(node.has_procedural_idle(), "%s (multi-frame) should not enable procedural idle" % cat_id)
		assert_false(node.is_processing(), "%s should disable _process overhead" % cat_id)
		if cat_id == "stretch_cat":
			var stretch_sp = node.get_node("AnimatedSprite")
			assert_true(stretch_sp.z_index > 0 and stretch_sp.z_index < 950,
				"Stretch Cat sprite should render above other cats (z > 0) while staying below labels/VFX/modals (z < 950)")
		await free_node(node)

	# 3. Every single playable cat in res://cats/*.tres either has multi-frame SpriteFrames or gets procedural idle
	var dir = DirAccess.open("res://cats")
	assert_not_null(dir)
	dir.list_dir_begin()
	var fname = dir.get_next()
	while fname != "":
		if fname.ends_with(".tres") and fname != "base_cat.tres":
			var res = load("res://cats/" + fname)
			if res is Cat and res.animated_sprite != null:
				var node = CatInHouseScene.instantiate()
				node.cat = res.duplicate(true)
				tree.root.add_child(node)
				await wait_frames(1)
				var sp = node.get_node_or_null("AnimatedSprite")
				var has_multiframe = false
				for s in node._get_animated_sprites():
					if s.sprite_frames != null:
						for anim_name in s.sprite_frames.get_animation_names():
							if s.sprite_frames.get_frame_count(anim_name) > 1:
								has_multiframe = true
								break
				assert_true(has_multiframe or node.has_procedural_idle(), "%s must have either multi-frame animation or procedural idle" % fname)
				assert_not_null(sp)
				await free_node(node)
		fname = dir.get_next()
	dir.list_dir_end()

func test_view_deck_scrolls_sorts_and_groups_duplicates() -> void:
	var vd = ViewDeckScene.instantiate()
	tree.root.add_child(vd)
	await wait_frames(1)

	assert_true(vd.get_node("DeckCard/DeckScroll") is ScrollContainer, "ViewDeck must use a ScrollContainer for large decks")
	var chill1 = load_cat_copy("chill_cat")
	var chill2 = load_cat_copy("chill_cat")
	var buffed_chill = load_cat_copy("chill_cat")
	buffed_chill.popularity += 2
	var police = load_cat_copy("police_cat") # active
	var alien = load_cat_copy("alien_cat") # star
	var deck: Array[Cat] = [chill1, police, chill2, alien, buffed_chill]

	vd.draw_cats(deck, true, "Pick a Cat to Fetch (5)")
	await wait_frames(1)
	assert_eq(vd.get_node("HeaderPanel/TitleLabel").text, "Pick a Cat to Fetch (5)")
	assert_eq(vd.get_node("Exit").text, "Cancel Fetch")

	# Identical Chill Cats group into 1 card (×2), while buffed Chill Cat stays separate -> 4 cards total
	assert_eq(vd.sprites.size(), 4, "Identical copies should group while buffed variants remain separate")
	# Sorted order: ★ Star (Alien) -> Active (Police) -> Cost/Name (buffed Chill -> base Chill)
	assert_eq(vd.sprites[0].cat.name, "Alien Cat", "Star cats sort first in ViewDeck")
	assert_eq(vd.sprites[1].cat.name, "Police Cat", "Active ability cats sort before passive cats")
	assert_eq(vd.sprites[2].cat.popularity, 3, "Buffed Chill Cat sorts ahead of unbuffed copies")
	assert_eq(vd.sprites[3].cat.popularity, 1)

	# CountBadge appears on the grouped Chill Cat slot (×2) as a compact non-occluding corner pill
	var grouped_slot = vd.sprites[3].get_parent()
	assert_null(grouped_slot.get_node_or_null("TopStatBar"), "ViewDeck uses native left-side stat pills instead of tiny corner TopStatBar")
	assert_true(vd.sprites[3].get_node("PopPill").visible, "ViewDeck displays big left-side PopPill")
	assert_eq(vd.sprites[3].get_node("PopPill").size, Vector2(58, 32), "ViewDeck PopPill uses full 58x32 native side-pill size")
	var badge = grouped_slot.get_node_or_null("CountBadge")
	assert_not_null(badge, "Duplicate cat stack should display ×N CountBadge")
	assert_eq(badge.size, Vector2(46, 26), "ViewDeck CountBadge uses compact corner pill dimensions")
	var badge_lbl: Label = badge.get_child(0)
	assert_eq(badge_lbl.get_theme_font_size("font_size"), 15, "ViewDeck CountBadge font fits compact corner pill")
	await free_node(vd)

func test_shop_undo_restores_cats_sold_out_and_tower_upgrades() -> void:
	var bongo = load_cat_copy("bongo_cat") # cost 4
	var avail: Array[Cat] = [bongo]
	# Already own 3 -> only 1 left so buying triggers SOLD OUT
	var owned: Array[Cat] = [load_cat_copy("bongo_cat"), load_cat_copy("bongo_cat"), load_cat_copy("bongo_cat")]
	var shop = _spawn_shop(avail, owned, 5, 5, 5, 1)
	await wait_frames(2)

	var undo_btn: Button = shop.get_node("UndoButton")
	assert_true(undo_btn.disabled, "Undo starts disabled before any purchase")
	assert_not_null(shop.get_node_or_null("BuyCatSound"), "Shop has BuyCatSound AudioStreamPlayer")

	var card = shop.cats_in_shop[0]
	var view_btn: Button = shop.get_node("ViewDeckBtn")
	assert_eq(view_btn.text, "View Cats (3)", "Shop View Cats shows initial deck count")
	card._on_buy_button_pressed()
	assert_eq(shop.popularity, 1)
	assert_eq(shop.current_cats.size(), 4)
	assert_eq(view_btn.text, "View Cats (4)", "Shop View Cats count increments on buy")
	assert_eq(card.num_available, 0)
	assert_true(card.get_node("SoldOut").visible, "Buying last copy marks Sold Out")
	assert_false(undo_btn.disabled, "Undo enables after buying cat")
	assert_contains(undo_btn.text, "Bongo Cat")

	# Also upgrade tower (cost $2)
	shop._on_upgrade_tree_button_pressed()
	assert_eq(shop.cat_tower_size, 6)
	assert_eq(shop.cash, 3)
	assert_contains(undo_btn.text, "Tower")

	# Undo #1 reverts tower upgrade
	assert_true(shop.undo_last_purchase())
	assert_eq(shop.cat_tower_size, 5, "Undo restores tower size")
	assert_eq(shop.cash, 5, "Undo refunds tower Cash")
	assert_contains(undo_btn.text, "Bongo Cat")

	# Undo #2 reverts cat purchase and clears Sold Out!
	assert_true(shop.undo_last_purchase())
	assert_eq(shop.popularity, 5, "Undo refunds cat Popularity")
	assert_eq(shop.current_cats.size(), 3, "Undo removes purchased cat from deck")
	assert_eq(view_btn.text, "View Cats (3)", "Shop View Cats count decrements on undo")
	assert_eq(card.num_available, 1, "Undo restores remaining stock")
	assert_false(card.get_node("SoldOut").visible, "Undo clears Sold Out badge")
	assert_false(card.get_node("BuyButton").disabled, "Undo re-enables affordable cat button")
	assert_true(undo_btn.disabled, "Undo disables again when stack is empty")
	await free_node(shop)

func test_tap_to_inspect_tooltips_and_long_press_on_touch() -> void:
	var CatInHouseScript = preload("res://cat_in_house.gd")
	var GameSelectScene = preload("res://game_select.tscn")
	var HouseScene = preload("res://house.tscn")

	# 1. GameSelect: cats have full hitboxes (not 0x0) and single tap toggles pinned unclipped tooltips
	var gs = GameSelectScene.instantiate()
	tree.root.add_child(gs)
	await wait_frames(2)

	var grid: GridContainer = gs.get_node("CatsAvailable")
	assert_true(grid.get_child_count() >= 7, "Scenario 0 should display cats in CatsAvailable")
	var c0 = grid.get_child(0)
	var c1 = grid.get_child(1)
	var c6 = grid.get_child(6) # Rightmost column in row 1
	assert_true(c0.size.x >= 180.0 and c0.size.y >= 140.0, "GameSelect CatInHouse must have a real tappable hitbox")
	assert_eq(int(round(c1.position.x - c0.position.x)), 252, "GameSelect column stride stays 252px")

	# Tap c0 -> tooltip immediately pins & displays
	c0._on_pressed()
	await wait_frames(1)
	assert_true(c0.is_tooltip_pinned(), "Tapping cat in Scenario Select should pin tooltip")
	assert_true(c0.get_node("CatTooltip").visible, "Tapped cat tooltip should appear immediately")
	assert_true(c0.get_node("CatTooltip").top_level, "Pinned tooltip floats top_level above grids/scroll containers")

	# Tap c6 (right edge) -> switches pinned tooltip cleanly & flips left inside viewport
	c6._on_pressed()
	await wait_frames(2)
	assert_false(c0.is_tooltip_pinned(), "Tapping second cat dismisses first cat's pinned tooltip")
	assert_false(c0.get_node("CatTooltip").visible)
	assert_true(c6.is_tooltip_pinned())
	var tt6 = c6.get_node("CatTooltip")
	assert_true(tt6.visible)
	var vp_size = tt6.get_viewport_rect().size
	assert_true(tt6.global_position.x >= 12.0 and tt6.global_position.x + tt6.size.x <= vp_size.x - 12.0 + 0.5, "Right-edge tapped tooltip clamps cleanly inside viewport")
	assert_true(tt6.global_position.x < c6.global_position.x, "Right-edge tapped tooltip flips to the left of the cat")

	# Tap c6 again -> toggles off
	c6._on_pressed()
	assert_false(c6.is_tooltip_pinned(), "Tapping same cat again dismisses tooltip")
	assert_false(tt6.visible)

	# Tap c0, then simulate touch outside -> dismisses tooltip
	c0._on_pressed()
	assert_true(c0.is_tooltip_pinned())
	var touch_out = InputEventScreenTouch.new()
	touch_out.pressed = true
	touch_out.position = Vector2(10, 10)
	c0._input(touch_out)
	assert_false(c0.is_tooltip_pinned(), "Tapping outside dismisses pinned tooltip")
	assert_false(c0.get_node("CatTooltip").visible)

	# Profile / Cat-alogue cards are tappable (not disabled)
	gs.open_profile()
	await wait_frames(1)
	var cat_card_node = gs.profile_modal._cat_cards[0]["cat_node"]
	assert_false(cat_card_node.disabled, "Profile Cat-alogue cats must not be disabled so touch taps work")
	cat_card_node._on_pressed()
	assert_true(cat_card_node.is_tooltip_pinned(), "Tapping Cat-alogue cat opens pinned tooltip")
	gs.profile_modal.close_profile()
	assert_false(cat_card_node.is_tooltip_pinned(), "Closing Profile dismisses pinned tooltip")

	# Custom Scenario Picker: short tap toggles selection; long-press pins tooltip without toggling
	gs.open_custom_picker()
	await wait_frames(1)
	var picker = gs.custom_picker
	var test_key = "bongo_cat"
	var tile_info = picker._tiles[test_key]
	var tile_btn: Button = tile_info["button"]
	assert_false(test_key in picker.get_selected_keys())
	tile_btn.emit_signal("button_down")
	picker._on_picker_long_press_timeout()
	tile_btn.emit_signal("button_up")
	tile_btn.emit_signal("pressed")
	assert_true(picker._shared_tooltip.visible, "Long-pressing Custom Scenario tile shows ability tooltip")
	assert_false(test_key in picker.get_selected_keys(), "Long-press inspect must not toggle selection on release")
	tile_btn.emit_signal("pressed")
	assert_true(test_key in picker.get_selected_keys(), "Short tap in Custom Scenario Picker still toggles selection")
	picker.close_picker()
	await free_node(gs)

	# 2. Shop: tapping cat sprite inspects stats without buying; buying dismisses tooltip
	var bongo = load_cat_copy("bongo_cat")
	var shop_avail: Array[Cat] = [bongo]
	var shop_owned: Array[Cat] = []
	var shop = _spawn_shop(shop_avail, shop_owned, 10, 0, 5, 1)
	await wait_frames(2)
	var shop_cat_node = shop.cats_in_shop[0].get_node("CatInHouse")
	shop_cat_node._on_pressed()
	assert_true(shop_cat_node.is_tooltip_pinned(), "Tapping cat sprite in Shop pins stats tooltip")
	assert_eq(shop.popularity, 10, "Tapping cat sprite in Shop must not buy the cat")
	shop.cats_in_shop[0]._on_buy_button_pressed()
	assert_false(shop_cat_node.is_tooltip_pinned(), "Buying cat dismisses pinned tooltip")
	assert_eq(shop.popularity, 6)
	await free_node(shop)

	# 3. ViewDeck: browse mode taps inspect; fetch mode short tap picks, long-press inspects without picking
	var vd = ViewDeckScene.instantiate()
	tree.root.add_child(vd)
	await wait_frames(1)
	var browse_cats: Array[Cat] = [load_cat_copy("police_cat")]
	vd.draw_cats(browse_cats, false)
	await wait_frames(1)
	var browse_node = vd.sprites[0]
	assert_false(browse_node.disabled, "ViewDeck browse mode must allow taps for tooltips")
	browse_node._on_pressed()
	assert_true(browse_node.is_tooltip_pinned(), "Tapping cat in ViewDeck browse mode pins tooltip")

	var picked: Array = []
	vd.picked_cat.connect(func(c): picked.append(c))
	vd.draw_cats(browse_cats, true)
	await wait_frames(1)
	var pick_node = vd.sprites[0]
	pick_node._on_button_down()
	pick_node._on_long_press_timeout()
	pick_node._on_button_up()
	pick_node._on_pressed()
	assert_true(pick_node.is_tooltip_pinned(), "Long-pressing in Fetch picker pins tooltip")
	assert_eq(picked.size(), 0, "Long-pressing in Fetch picker must not pick the cat")
	pick_node._on_pressed()
	assert_eq(picked.size(), 1, "Short tap in Fetch picker picks the cat")
	await free_node(vd)

	# 4. House: passive cat taps inspect immediately; active cat short-tap activates, long-press inspects
	var house = HouseScene.instantiate()
	var h_cats: Array[Cat] = [load_cat_copy("chill_cat"), load_cat_copy("police_cat")]
	house.cat_resources = h_cats
	house.cat_tower_size = 5
	tree.root.add_child(house)
	await wait_frames(2)
	house.next_cat = h_cats[0]
	var chill_sp = house.open_door()
	house.next_cat = h_cats[1]
	var police_sp = house.open_door()
	await wait_frames(1)

	chill_sp._on_pressed()
	assert_true(chill_sp.is_tooltip_pinned(), "Tapping passive cat in House pins tooltip immediately")
	assert_false(house.targeting_ability)

	# Long-press Police Cat -> pins tooltip without entering targeting mode
	police_sp._on_button_down()
	police_sp._on_long_press_timeout()
	police_sp._on_button_up()
	police_sp._on_pressed()
	assert_true(police_sp.is_tooltip_pinned(), "Long-pressing active cat in House pins tooltip")
	assert_false(house.targeting_ability, "Long-pressing active cat must not trigger its ability")

	# Short tap Police Cat -> dismisses tooltip and enters targeting mode
	police_sp._on_pressed()
	assert_false(police_sp.is_tooltip_pinned())
	assert_true(house.targeting_ability, "Short tap on active cat triggers its ability normally")
	CatInHouseScript.dismiss_all_pinned_tooltips()
	await free_node(house)

func test_mobile_web_only_larger_house_and_shop_buttons() -> void:
	var HouseScene = preload("res://house.tscn")

	# 1. Desktop (default) must NOT enlarge buttons
	UIStyle.set_mobile_web_override(-1)
	assert_false(UIStyle.is_mobile_web(), "Desktop headless/native must not be detected as mobile web")

	var desktop_house = HouseScene.instantiate()
	var d_cats: Array[Cat] = [load_cat_copy("chill_cat"), load_cat_copy("bongo_cat")]
	desktop_house.cat_resources = d_cats
	desktop_house.cat_tower_size = 5
	tree.root.add_child(desktop_house)
	await wait_frames(2)

	var d_end: Button = desktop_house.get_node("EndDayButton")
	var d_next: Button = desktop_house.get_node("NextCatButton")
	var d_view: Button = desktop_house.get_node("ViewDeckButton")
	var d_shop: Button = desktop_house.get_node("ViewShopButton")
	var d_speed: Button = desktop_house.get_node("SpeedToggleButton")
	var d_settings: Button = desktop_house.get_node("SettingsButton")
	var d_end_size = d_end.size
	var d_next_size = d_next.size
	var d_view_size = d_view.size
	var d_shop_size = d_shop.size
	assert_eq(d_end.position, Vector2(1328, 354), "Desktop End Day docks directly below HUD card in 568px right rail")
	assert_eq(d_end_size, Vector2(568, 72), "Desktop End Day fills unified 568px right rail")
	assert_eq(d_next.position, Vector2(1328, 860), "Desktop Next Cat sits directly above bottom utility bar")
	assert_eq(d_next_size, Vector2(568, 88), "Desktop Next Cat fills unified 568px right rail")
	assert_true(d_next.position.y - (d_end.position.y + d_end.size.y) >= 400.0, "Desktop keeps generous vertical separation between End Day and Next Cat")
	assert_true(d_next.get_node("KeycapBadge").visible, "Desktop Next Cat shows Space keycap badge")
	assert_true(d_end.get_node("KeycapBadge").visible, "Desktop End Day shows Enter keycap badge")
	var d_peek_card: Control = desktop_house.get_node("Door/PeekCard")
	var d_peek_rect = Rect2(desktop_house.get_node("Door").position + d_peek_card.position, d_peek_card.size)
	assert_eq(d_peek_rect.position, Vector2(1328, 464), "Desktop PeekCard centers vertically between End Day and Next Cat")
	assert_false(d_peek_rect.intersects(Rect2(d_end.position, d_end.size)), "Desktop PeekCard does not overlap End Day")
	assert_false(d_peek_rect.intersects(Rect2(d_next.position, d_next.size)), "Desktop PeekCard does not overlap Next Cat")
	desktop_house._update_end_day_button(0, 4, 7)
	assert_eq(d_end.text, "End Day (+4 P, +$7)", "End Day button uses P instead of ★ for Popularity")
	assert_false(d_end.text.contains("★"), "End Day non-win text reserves ★ for Star Cats")
	assert_eq(d_view.position, Vector2(1328, 964), "Desktop View Cats aligns with bottom-left of unified rail")
	assert_eq(d_view_size, Vector2(194, 72), "Desktop View Cats uses uniform 72px utility bar height")
	assert_eq(d_shop.position, Vector2(1534, 964), "Desktop View Shop sits right next to View Cats")
	assert_eq(d_shop_size, Vector2(194, 72), "Desktop View Shop uses uniform 72px utility bar height")
	assert_eq(d_speed.size, Vector2(72, 72), "Desktop Speed toggle matches uniform 72px utility bar height")
	for spd_mode in ["1x", "2x", "fast"]:
		desktop_house._apply_speed_mode(spd_mode, false)
		assert_eq(d_speed.size, Vector2(72, 72), "Desktop Speed toggle stays 72x72 in %s mode" % spd_mode)
	assert_eq(d_settings.size, Vector2(72, 72), "Desktop Settings matches uniform 72px utility bar height")
	assert_eq(d_view.text, "View Cats (2)", "Desktop View Cats shows live outside cat count")
	var d_bread: Control = desktop_house.get_node_or_null("ScenarioBreadcrumb")
	assert_not_null(d_bread, "House displays top-right ScenarioBreadcrumb eyebrow above HUD card")
	var d_ui_card_rect = Rect2(desktop_house.get_node("UI").position + Vector2(0, 8), Vector2(568, 286))
	var d_bread_rect = Rect2(d_bread.position, d_bread.size)
	assert_eq(d_bread.position.x, 1328.0, "ScenarioBreadcrumb aligns flush with 568px top-right HUD rail")
	assert_eq(d_bread.size.x, 568.0, "ScenarioBreadcrumb spans 568px top-right HUD rail")
	assert_true(d_bread_rect.end.y < d_ui_card_rect.position.y, "ScenarioBreadcrumb sits cleanly above UI HUD card with zero overlap")
	assert_true(d_ui_card_rect.end.y < d_end.position.y, "Desktop End Day sits cleanly below UI HUD card")
	var d_target_banner: Control = desktop_house.get_node("TargetingBanner")
	assert_true(d_target_banner.position.x + d_target_banner.size.x < d_bread.position.x, "ScenarioBreadcrumb stays clear of TargetingBanner")
	assert_false(Rect2(d_view.position, d_view.size).intersects(Rect2(d_shop.position, d_shop.size)), "Desktop View Cats and View Shop do not overlap")
	assert_false(Rect2(d_shop.position, d_shop.size).intersects(Rect2(d_speed.position, d_speed.size)), "Desktop View Shop and Speed toggle do not overlap")
	assert_false(Rect2(d_speed.position, d_speed.size).intersects(Rect2(d_settings.position, d_settings.size)), "Desktop Speed toggle and Settings do not overlap")
	var d_end_font = d_end.get_theme_font_size("font_size")
	var d_next_font = d_next.get_theme_font_size("font_size")
	var d_view_font = d_view.get_theme_font_size("font_size")
	var d_shop_font = d_shop.get_theme_font_size("font_size")
	await free_node(desktop_house)

	var desktop_shop = _spawn_shop([load_cat_copy("bongo_cat")], d_cats.duplicate(), 20, 10)
	await wait_frames(2)
	var d_shop_view: Button = desktop_shop.get_node("ViewDeckBtn")
	var d_shop_end: Button = desktop_shop.get_node("EndDay")
	var d_shop_view_size = d_shop_view.size
	var d_shop_end_size = d_shop_end.size
	assert_eq(d_shop_view.text, "View Cats (2)", "Desktop Shop View Cats shows deck count")
	assert_eq(d_shop_view_size, Vector2(226, 88), "Desktop Shop View Cats button keeps original size")
	assert_eq(d_shop_end_size, Vector2(236, 88), "Desktop Shop Next Day button keeps original size")
	assert_false(Rect2(d_shop_view.position, d_shop_view.size).intersects(Rect2(d_shop_end.position, d_shop_end.size)), "Desktop Shop View Cats does not overlap Next Day")
	await free_node(desktop_shop)

	# 2. Mobile Web mode enlarges touch targets vertically, aligns flush to 568px right rail, hides keycaps, and prevents overlaps
	UIStyle.set_mobile_web_override(1)
	assert_true(UIStyle.is_mobile_web())

	var mobile_house = HouseScene.instantiate()
	var m_cats: Array[Cat] = [
		load_cat_copy("party_cat"),
		load_cat_copy("party_cat"),
		load_cat_copy("party_cat"),
		load_cat_copy("party_cat"),
		load_cat_copy("chill_cat"),
	]
	mobile_house.cat_resources = m_cats
	mobile_house.cat_tower_size = 6
	tree.root.add_child(mobile_house)
	await wait_frames(2)

	var m_end: Button = mobile_house.get_node("EndDayButton")
	var m_next: Button = mobile_house.get_node("NextCatButton")
	var m_view: Button = mobile_house.get_node("ViewDeckButton")
	var m_shop: Button = mobile_house.get_node("ViewShopButton")
	var m_speed: Button = mobile_house.get_node("SpeedToggleButton")
	var m_settings: Button = mobile_house.get_node("SettingsButton")

	assert_eq(m_end.position, Vector2(1328, 340), "Mobile End Day docks directly under HUD flush to 568px right rail")
	assert_eq(m_end.size, Vector2(568, 96), "Mobile End Day uses 568x96 touch target")
	assert_eq(m_next.position, Vector2(1328, 802), "Mobile Next Cat sits above single-row utility bar flush to 568px right rail")
	assert_eq(m_next.size, Vector2(568, 124), "Mobile Next Cat uses 568x124 touch target")
	assert_true(m_next.position.y - (m_end.position.y + m_end.size.y) >= 350.0, "Mobile keeps wide separation (~366px) between End Day and Next Cat")
	assert_false(m_next.has_node("KeycapBadge") and m_next.get_node("KeycapBadge").visible, "Mobile Next Cat hides Space keycap badge")
	assert_false(m_end.has_node("KeycapBadge") and m_end.get_node("KeycapBadge").visible, "Mobile End Day hides Enter keycap badge")
	assert_eq(m_view.position, Vector2(1328, 940), "Mobile View Cats starts flush at x=1328 under Next Cat")
	assert_eq(m_view.size, Vector2(214, 96), "Mobile View Cats uses 214x96 target")
	assert_eq(m_shop.position, Vector2(1550, 940), "Mobile View Shop aligns cleanly beside View Cats")
	assert_eq(m_shop.size, Vector2(178, 96), "Mobile View Shop uses 178x96 target")
	for spd_mode in ["1x", "2x", "fast"]:
		mobile_house._apply_speed_mode(spd_mode, false)
		assert_eq(m_speed.position, Vector2(1736, 940), "Mobile Speed toggle stays aligned in %s mode" % spd_mode)
		assert_eq(m_speed.size, Vector2(76, 96), "Mobile Speed toggle stays 76x96 in %s mode" % spd_mode)
	assert_eq(m_settings.position, Vector2(1820, 940), "Mobile Settings aligns flush at right rail edge")
	assert_eq(m_settings.size, Vector2(76, 96), "Mobile Settings uses 76x96 target")
	assert_eq(m_settings.position.x + m_settings.size.x, 1896.0, "Mobile utility bar aligns flush to right rail edge x=1896")
	assert_true(m_view.position.y + m_view.size.y <= 1036.0, "Mobile bottom utility row clears bottom-right VersionPill (y=1052)")

	assert_true(m_end.size.x >= d_end_size.x and m_end.size.y > d_end_size.y, "Mobile web End Day button is taller than desktop")
	assert_true(m_next.size.x >= d_next_size.x and m_next.size.y > d_next_size.y, "Mobile web Next Cat button is taller than desktop")
	assert_true(m_view.size.x > d_view_size.x and m_view.size.y > d_view_size.y, "Mobile web View Cats button is larger")
	assert_true(m_shop.size.y > d_shop_size.y, "Mobile web View Shop button is taller")
	assert_true(m_end.get_theme_font_size("font_size") > d_end_font, "Mobile web End Day uses larger font")
	assert_true(m_next.get_theme_font_size("font_size") > d_next_font, "Mobile web Next Cat uses larger font")
	assert_true(m_view.get_theme_font_size("font_size") > d_view_font, "Mobile web View Cats uses larger font")
	assert_true(m_shop.get_theme_font_size("font_size") > d_shop_font, "Mobile web View Shop uses larger font")

	# Non-overlap checks: UI card, End Day, Peek card, Next Cat, View Cats, View Shop, Speed, Settings
	var end_rect = Rect2(m_end.position, m_end.size)
	var next_rect = Rect2(m_next.position, m_next.size)
	var view_rect = Rect2(m_view.position, m_view.size)
	var shop_rect = Rect2(m_shop.position, m_shop.size)
	var speed_rect = Rect2(m_speed.position, m_speed.size)
	var settings_rect = Rect2(m_settings.position, m_settings.size)
	var ui_rect = Rect2(mobile_house.get_node("UI").position + Vector2(0, 8), Vector2(568, 286))
	var m_bread: Control = mobile_house.get_node("ScenarioBreadcrumb")
	var bread_rect = Rect2(m_bread.position, m_bread.size)
	var peek_card: Control = mobile_house.get_node("Door/PeekCard")
	var peek_rect = Rect2(mobile_house.get_node("Door").position + peek_card.position, peek_card.size)

	assert_eq(peek_rect.position, Vector2(1328, 442), "Mobile PeekCard centers vertically between End Day and Next Cat")
	assert_false(bread_rect.intersects(ui_rect), "Mobile ScenarioBreadcrumb must not overlap UI HUD card")
	assert_false(ui_rect.intersects(peek_rect), "Mobile UI HUD card must not overlap Peek card")
	assert_false(end_rect.intersects(ui_rect), "Mobile End Day must not overlap UI HUD card")
	assert_false(end_rect.intersects(peek_rect), "Mobile End Day must not overlap Peek card")
	assert_false(next_rect.intersects(peek_rect), "Mobile Next Cat must not overlap Peek card")
	assert_false(next_rect.intersects(view_rect), "Mobile Next Cat must not overlap View Cats")
	assert_false(next_rect.intersects(shop_rect), "Mobile Next Cat must not overlap View Shop")
	assert_false(view_rect.intersects(shop_rect), "Mobile View Cats must not overlap View Shop")
	assert_false(shop_rect.intersects(speed_rect), "Mobile View Shop must not overlap Speed button")
	assert_false(speed_rect.intersects(settings_rect), "Mobile Speed button must not overlap Settings button")

	# Touch StatTooltip overlays End Day while inspecting a stat, and tapping outside CardBg dismisses it without clicking through to End Day
	var m_ui = mobile_house.get_node("UI")
	var m_tip: RichTextLabel = m_ui.get_node("StatTooltip")
	var cash_hover: Control = m_ui.get_node("CashHover")
	var open_touch := InputEventScreenTouch.new()
	open_touch.index = 0
	open_touch.pressed = true
	open_touch.position = Vector2(50, 20)
	cash_hover.emit_signal("gui_input", open_touch)
	assert_true(m_tip.visible, "Tapping HUD stat opens StatTooltip on touch")
	assert_eq(m_tip.mouse_filter, Control.MOUSE_FILTER_STOP, "Touch-pinned StatTooltip blocks pass-through clicks")

	# Tapping a different stat inside CardBg switches tooltip without dismissing
	var switch_touch_global := InputEventScreenTouch.new()
	switch_touch_global.index = 1
	switch_touch_global.pressed = true
	switch_touch_global.position = m_ui.position + Vector2(60, 248) # inside CardBg (NoiseHover)
	m_ui._input(switch_touch_global)
	assert_true(m_tip.visible, "Tap inside CardBg leaves touch-pinned StatTooltip open for stat switching")

	# Tapping over EndDayButton (outside CardBg) dismisses StatTooltip and blocks emulated mouse click-through
	var end_center: Vector2 = m_end.position + m_end.size * 0.5
	var dismiss_touch := InputEventScreenTouch.new()
	dismiss_touch.index = 2
	dismiss_touch.pressed = true
	dismiss_touch.position = end_center
	m_ui.get_viewport().push_input(dismiss_touch)
	var emu_click := InputEventMouseButton.new()
	emu_click.button_index = MOUSE_BUTTON_LEFT
	emu_click.pressed = true
	emu_click.device = InputEvent.DEVICE_ID_EMULATION
	emu_click.position = end_center
	m_ui.get_viewport().push_input(emu_click)
	var emu_release := InputEventMouseButton.new()
	emu_release.button_index = MOUSE_BUTTON_LEFT
	emu_release.pressed = false
	emu_release.device = InputEvent.DEVICE_ID_EMULATION
	emu_release.position = end_center
	m_ui.get_viewport().push_input(emu_release)
	await wait_frames(1)
	assert_false(m_tip.visible, "Tapping over End Day while StatTooltip is open dismisses StatTooltip")
	assert_eq(m_tip.mouse_filter, Control.MOUSE_FILTER_IGNORE, "Dismissed StatTooltip resets mouse_filter to IGNORE")
	assert_false(mobile_house.ending_day, "Dismissing StatTooltip must not click through and trigger End Day")

	# Dynamic restyling (inline payout, 4★ Win state & Bust state) sizes mobile End Day text cleanly without expanding height
	mobile_house._update_end_day_button(0, 12, 4)
	assert_eq(m_end.text, "End Day (+12 P, +$4)", "Mobile End Day displays inline pending payout")
	assert_eq(m_end.get_theme_font_size("font_size"), 34, "Mobile End Day uses 34px font when showing pending payout")
	assert_eq(m_end.size, Vector2(568, 96), "Mobile End Day keeps fixed 568x96 height with pending payout")
	mobile_house._update_end_day_button(4)
	assert_eq(m_end.text, "★ Win Game! ★")
	assert_eq(m_end.position, Vector2(1328, 340), "Win Game stays in the exact same docked position as End Day")
	assert_eq(m_end.get_theme_font_size("font_size"), 40, "Win state uses 40px mobile End Day font size")
	assert_eq(m_end.size, Vector2(568, 96), "Mobile End Day keeps fixed 568x96 height in Win state")
	mobile_house._update_end_day_button(0)
	assert_eq(m_end.text, "End Day")
	assert_eq(m_end.get_theme_font_size("font_size"), 38, "Plain End Day uses 38px mobile font size")
	mobile_house.lose_day(true)
	assert_eq(m_end.get_theme_font_size("font_size"), 38, "Bust state uses 38px mobile End Day font size")
	assert_eq(m_end.size, Vector2(568, 96), "Mobile End Day keeps fixed 568x96 height in Bust state")
	await free_node(mobile_house)

	var mobile_shop = _spawn_shop([load_cat_copy("bongo_cat")], d_cats.duplicate(), 20, 10)
	await wait_frames(2)
	var m_shop_view: Button = mobile_shop.get_node("ViewDeckBtn")
	var m_shop_end: Button = mobile_shop.get_node("EndDay")
	assert_true(m_shop_view.size.y > 88.0, "Mobile web Shop View Cats button is taller")
	assert_true(m_shop_end.size.y > 88.0, "Mobile web Shop Next Day button is taller")
	assert_false(Rect2(m_shop_view.position, m_shop_view.size).intersects(Rect2(m_shop_end.position, m_shop_end.size)))
	await free_node(mobile_shop)

	UIStyle.set_mobile_web_override(-1)

func test_house_view_shop_preview_modal_and_thresholds() -> void:
	var HouseScene = preload("res://house.tscn")
	var house = HouseScene.instantiate()

	# Build a realistic mid-day state: 4 owned Fortune Cats (SOLD OUT), 1 transformed CopyCat,
	# 1 Party Cat (Star), 1 Schrödinger's cat in shop pool, and banked + pending Pop/Cash.
	var copy_c = load_cat_copy("copy_cat")
	var cookie_c = load_cat_copy("cookie_cat")
	copy_c.copy_from(cookie_c) # Transforms copy_c.name -> "CopyCat (Cookie Cat)"
	assert_true(copy_c.name.begins_with("CopyCat ("), "CopyCat transforms its display name mid-day")

	var deck: Array[Cat] = [
		load_cat_copy("fortune_cat"),
		load_cat_copy("fortune_cat"),
		load_cat_copy("fortune_cat"),
		load_cat_copy("fortune_cat"),
		load_cat_copy("party_cat"),
		copy_c,
		load_cat_copy("chill_cat"),
	]
	var pool: Array[Cat] = [
		load_cat_copy("party_cat"),       # cost 40 (Star, 1 owned)
		load_cat_copy("fortune_cat"),     # cost 9 (4 owned -> SOLD OUT)
		load_cat_copy("copy_cat"),        # cost 8 (1 transformed copy owned -> 3 left!)
		load_cat_copy("shrodinger_cat"),  # cost 5 (0 owned -> 4 left, creates toggle timer)
	]

	house.cat_resources = deck
	house.available_shop_cats = pool
	house.cat_tower_size = 7
	house.total_pop = 12
	house.total_cash = 4
	house.day = 3
	tree.root.add_child(house)
	await wait_frames(2)

	# Put Fortune Cat (+0 pop, +3 cash) and Cookie Cat (+4 pop, +3 cash) inside so pending is +4 pop, +6 cash
	var in_fort = load_cat_copy("fortune_cat")
	var in_cook = load_cat_copy("cookie_cat")
	house.cats_inside.append(in_fort)
	house.cats_inside.append(in_cook)
	# Also ensure transformed copy_c is inside (so it's counted via cats_inside)
	house.cats_outside.erase(copy_c)
	house.cats_inside.append(copy_c) # CopyCat has base 3 pop, 0 cash

	var view_shop_btn: Button = house.get_node("ViewShopButton")
	var view_shop = house.get_node("ViewShop")
	assert_eq(view_shop_btn.text, "View Shop")
	assert_false(view_shop.visible)

	# Open via button
	view_shop_btn.emit_signal("pressed")
	await wait_frames(2)
	assert_true(view_shop.visible, "ViewShop opens when ViewShopButton is pressed")
	assert_false(house.get_node("UI").visible, "House HUD hides while ViewShop is open")
	assert_true(house.is_modal_open(), "is_modal_open returns true while ViewShop is visible")
	assert_false(house.handle_open_door_hotkey(), "Space blocked while ViewShop is open")
	assert_false(house.handle_end_day_hotkey(), "Enter blocked while ViewShop is open")

	# Verify sorting by ascending cost (Schrödinger 5 -> CopyCat 8 -> Fortune 9 -> Party 40)
	assert_eq(view_shop.shop_cards.size(), 4, "All 4 shop cats rendered in preview")
	assert_eq(view_shop.shop_cards[0].cat.name, "Schrödinger's cat")
	assert_eq(view_shop.shop_cards[1].cat.name, "CopyCat")
	assert_eq(view_shop.shop_cards[2].cat.name, "Fortune Cat")
	assert_eq(view_shop.shop_cards[3].cat.name, "Party Cat")

	# Verify remaining stock, SOLD OUT, Star Owned, and non-dimmed full-brightness read-only pills
	assert_eq(view_shop.shop_cards[0].num_available, 4, "Unowned cat shows 4 left")
	assert_null(view_shop.shop_cards[0].get_node_or_null("OwnedCountBadge"), "Preview card removes duplicate OwnedCountBadge")
	assert_false(view_shop.shop_cards[0].get_node("StockBadge/VBox/StockSubLabel").visible, "Unowned preview card hides StockSubLabel")
	assert_false(view_shop.shop_cards[0].get_node("BuyButton").disabled, "Preview card stays full brightness")
	assert_eq(view_shop.shop_cards[1].num_available, 3, "Transformed CopyCat still counts as 1 owned -> 3 left")
	assert_true(view_shop.shop_cards[1].get_node("StockBadge/VBox/StockSubLabel").visible, "Owned preview card shows StockSubLabel")
	assert_eq(view_shop.shop_cards[1].get_node("StockBadge/VBox/StockSubLabel").text, "1 owned", "Preview card shows 1 owned in StockBadge")
	assert_eq(view_shop.shop_cards[2].num_available, 0, "4+ owned Fortune Cats show 0 left")
	assert_eq(view_shop.shop_cards[2].get_node("BuyButton").text, "Owned 5/4 · 9 Pop", "Sold-out preview card shows total owned count in footer (4 outside + 1 inside)")
	assert_true(view_shop.shop_cards[2].get_node("SoldOut").visible, "Sold-out cat displays SOLD OUT stamp")
	assert_eq(view_shop.shop_cards[3].num_owned, 1, "Star cat shows 1 owned")
	assert_false(view_shop.shop_cards[3].get_node("BuyButton").disabled, "Unaffordable Star Cat is NOT dimmed in preview")
	assert_null(view_shop.shop_cards[3].get_node("BuyButton").find_child("PadlockIcon", true, false), "Unaffordable ViewShop cat renders no padlock icon")

	# Clicking price button in preview mode must NOT emit buy_cat or reduce stock
	var bought: Array = []
	view_shop.shop_cards[0].connect("buy_cat", func(c): bought.append(c))
	view_shop.shop_cards[0].get_node("BuyButton").emit_signal("pressed")
	assert_eq(bought.size(), 0, "Preview mode must not emit buy_cat")
	assert_eq(view_shop.shop_cards[0].num_available, 4, "Preview mode must not decrement stock")

	# Verify Cat Tower Upgrade preview (tower_size 7 -> 8, cost = 7 - 3 = $4)
	assert_eq(view_shop.get_node("TowerCard/UpgradePreview/TreeLevelLabel").text, "7 → 8")
	assert_eq(view_shop.get_node("TowerCard/UpgradePreview/UpgradeCostPill/ActionRow/Center/HBox/PriceLabel").text, "$4")
	assert_eq(view_shop.get_node("TowerCard/UpgradePreview/UpgradeCostPill/ActionRow/Center/HBox/UnitLabel").text, "Cash")
	assert_null(view_shop.get_node("TowerCard/UpgradePreview/UpgradeCostPill").find_child("LockIcon", true, false), "ViewShop Tower Upgrade preview renders no padlock icon")

	# Verify live header Pop & Cash summary (12 + 7 = 19, $4 + $6 = $10)
	var budget_txt: String = view_shop.get_node("HeaderPanel/BudgetSummaryLabel").text
	assert_true(budget_txt.contains("12 + 7 ="), "Header shows banked + pending Pop: " + budget_txt)
	assert_true(budget_txt.contains("19"), "Header shows projected Pop total: " + budget_txt)
	assert_true(budget_txt.contains("$4 + $6 ="), "Header shows banked + pending Cash: " + budget_txt)
	assert_true(budget_txt.contains("$10"), "Header shows projected Cash total: " + budget_txt)

	# Verify Schrödinger timer exists while open and cleans up when closed via Esc
	assert_true(is_instance_valid(view_shop.shop_cards[0]._toggle_timer), "Schrödinger card animates in preview")
	assert_true(house.handle_cancel_hotkey(), "Esc closes ViewShop")
	await wait_frames(2)
	assert_false(view_shop.visible, "ViewShop hidden after Esc")
	assert_eq(view_shop.shop_cards.size(), 0, "Closing ViewShop clears cards and timers")
	assert_true(house.get_node("UI").visible, "House HUD restored when closing ViewShop on active day")

	# Verify busted day state: indicates pick-1 salvage and keeps HUD visible after closing
	house.lose_day(true)
	view_shop_btn.emit_signal("pressed")
	await wait_frames(2)
	var bust_budget: String = view_shop.get_node("HeaderPanel/BudgetSummaryLabel").text
	assert_true(bust_budget.contains("Busted: pick 1 cat"), "Busted header clearly indicates pick-1 salvage: " + bust_budget)
	view_shop.get_node("Exit").emit_signal("pressed")
	await wait_frames(2)
	assert_false(view_shop.visible)
	assert_true(house.get_node("UI").visible, "House HUD stays visible on busted day with banked totals after closing ViewShop")

	await free_node(house)

func test_p0_ui_audit_regressions() -> void:
	# 1. Shop/ViewDeck.z_index must sit strictly below UIStyle.Z_TOOLTIP so Deck tooltips stay visible from Shop
	var shop = _spawn_shop([load_cat_copy("bongo_cat")], [load_cat_copy("chill_cat")], 20, 10)
	await wait_frames(1)
	assert_true(shop.get_node("ViewDeck").z_index < UIStyle.Z_TOOLTIP, "Shop/ViewDeck z_index must be below CatTooltip Z_TOOLTIP")
	await free_node(shop)

	# 2. CatTooltip RichTextLabel must ignore mouse events and render at UIStyle.Z_TOOLTIP
	var tt = TooltipScene.instantiate()
	tree.root.add_child(tt)
	await wait_frames(1)
	assert_eq(tt.z_index, UIStyle.Z_TOOLTIP, "CatTooltip uses canonical Z_TOOLTIP tier")
	assert_eq(tt.mouse_filter, Control.MOUSE_FILTER_IGNORE, "CatTooltip root ignores mouse")
	assert_eq(tt.get_node("RichTextLabel").mouse_filter, Control.MOUSE_FILTER_IGNORE, "CatTooltip RichTextLabel must ignore mouse to prevent hover flicker")
	await free_node(tt)

	# 3. House Settings modal has click-blocking scrim and toggles UIStyle modal registry cleanly
	var HouseScene = preload("res://house.tscn")
	var house = HouseScene.instantiate()
	var h_cats: Array[Cat] = [load_cat_copy("chill_cat"), load_cat_copy("bongo_cat")]
	house.cat_resources = h_cats
	house.cat_tower_size = 5
	tree.root.add_child(house)
	await wait_frames(2)
	var scrim = house.get_node_or_null("SettingsScrim")
	assert_not_null(scrim, "House Settings includes full-viewport modal scrim")
	assert_eq(scrim.mouse_filter, Control.MOUSE_FILTER_STOP, "SettingsScrim blocks click-through")
	house.get_node("SettingsButton").emit_signal("pressed")
	await wait_frames(1)
	assert_true(scrim.visible and house.get_node("Settings").visible, "Opening Settings shows scrim and panel")
	assert_true(UIStyle.is_any_modal_active(), "Opening Settings marks modal active")
	scrim.emit_signal("pressed")
	await wait_frames(1)
	assert_false(scrim.visible or house.get_node("Settings").visible, "Clicking scrim dismisses Settings")
	assert_false(UIStyle.is_any_modal_active(), "Closing Settings clears modal active state")
	await free_node(house)

	# 4. WinGame NamePopup has modal scrim & WinGame exposes retry_scenario signal on Play Again
	var WinScene = preload("res://win_game.tscn")
	var wg = WinScene.instantiate()
	tree.root.add_child(wg)
	await wait_frames(1)
	var np_scrim = wg.get_node_or_null("NamePopupScrim")
	assert_not_null(np_scrim, "WinGame NamePopup includes modal scrim")
	assert_eq(np_scrim.mouse_filter, Control.MOUSE_FILTER_STOP, "NamePopupScrim blocks click-through")
	assert_true(wg.has_signal("retry_scenario"), "WinGame exposes retry_scenario signal")
	var retried := [false]
	var went_scenarios := [false]
	wg.retry_scenario.connect(func(): retried[0] = true)
	wg.new_game.connect(func(): went_scenarios[0] = true)
	assert_eq(wg.get_node("FooterButtons/ReplayButton").text, "Play Again")
	wg.get_node("FooterButtons/ReplayButton").emit_signal("pressed")
	assert_true(retried[0], "WinGame Play Again (ReplayButton) emits retry_scenario")
	wg.get_node("FooterButtons/NewGameButton").emit_signal("pressed")
	assert_true(went_scenarios[0], "WinGame Scenarios (NewGameButton) emits new_game")
	await free_node(wg)

	# 5. ViewDeck quantum cat visual toggle must NOT mutate live deck Cat resource
	var vd = ViewDeckScene.instantiate()
	tree.root.add_child(vd)
	await wait_frames(1)
	var live_sch = load_cat_copy("shrodinger_cat")
	live_sch.alive = true
	live_sch.trouble = 0
	var deck: Array[Cat] = [live_sch]
	vd.draw_cats(deck, false)
	await wait_frames(1)
	for t in vd._toggle_timers:
		t.emit_signal("timeout")
	assert_true(live_sch.alive and live_sch.trouble == 0, "ViewDeck Schrödinger preview toggle must not mutate live deck cat")
	vd.clean_up()
	await free_node(vd)

func _push_left_click(vp: Viewport, pt: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pt
	down.global_position = pt
	vp.push_input(down)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pt
	up.global_position = pt
	vp.push_input(up)

func test_p2_ui_audit_regressions() -> void:
	var prev_root_size: Vector2i = tree.root.size
	tree.root.size = Vector2i(1920, 1080)

	# 1. Shared UIStyle / ui_theme.tres / CatTooltip / circular close button regressions
	var ui_theme: Theme = preload("res://ui_theme.tres")
	assert_not_null(ui_theme.get_stylebox("hover_pressed", "Button"), "ui_theme.tres defines Button/styles/hover_pressed")
	assert_not_null(ui_theme.get_icon("grabber", "HSlider"), "ui_theme.tres defines Cozy Storybook HSlider grabber icon")
	assert_not_null(ui_theme.get_icon("grabber_highlight", "HSlider"), "ui_theme.tres defines Cozy Storybook HSlider grabber_highlight icon")

	var b1 := Button.new()
	var b2 := Button.new()
	UIStyle.style_button(b1, "cream", 20, 14)
	UIStyle.style_button(b2, "cream", 20, 14)
	assert_eq(b1.get_theme_stylebox("normal"), b2.get_theme_stylebox("normal"), "UIStyle.style_button caches StyleBoxFlat across matching buttons")
	assert_true(b1.has_theme_stylebox_override("hover_pressed"), "UIStyle.style_button sets hover_pressed override")
	b1.free()
	b2.free()

	var close40 := UIStyle.make_close_button(Callable(), 40)
	var close44 := UIStyle.make_close_button(Callable(), 44)
	tree.root.add_child(close40)
	tree.root.add_child(close44)
	await wait_frames(1)
	assert_eq(close40.size, Vector2(40, 40), "make_close_button(40) stays exact 40x40 circle")
	assert_eq(close44.size, Vector2(44, 44), "make_close_button(44) stays exact 44x44 circle")
	await free_node(close40)
	await free_node(close44)

	UIStyle.set_mobile_web_override(1)
	var mob_tt = TooltipScene.instantiate()
	mob_tt.tooltip_delay = 0.0
	tree.root.add_child(mob_tt)
	await wait_frames(1)
	mob_tt.show_tooltip_at_global("[b]Mobile Cat[/b]\nReads cleanly on phone viewports.", Vector2(400, 300))
	await wait_frames(1)
	assert_true(mob_tt.size.x >= 460.0, "CatTooltip widens to >=460px on mobile web")
	assert_eq(mob_tt.get_node("RichTextLabel").get_theme_font_size("normal_font_size"), 24, "CatTooltip scales body font to 24px on mobile web")
	mob_tt.hide_tooltip()
	await free_node(mob_tt)
	UIStyle.set_mobile_web_override(-1)

	# 2. P0-1 Real Viewport.push_input clicks inside House/Settings + UIStyle.raise_modal & trap_modal_focus
	var HouseScene = preload("res://house.tscn")
	var house = HouseScene.instantiate()
	var mew = load_cat_copy("mew_cat")
	var dj = load_cat_copy("dj_cat")
	var roomba = load_cat_copy("troublemaker_cat")
	var chill = load_cat_copy("chill_cat")
	var h_cats: Array[Cat] = [mew, dj, roomba, chill]
	var h_pool: Array[Cat] = [load_cat_copy("bongo_cat"), load_cat_copy("party_cat")]
	house.cat_resources = h_cats
	house.available_shop_cats = h_pool
	house.cat_tower_size = 6
	tree.root.add_child(house)
	await wait_frames(2)

	var prev_speed: String = house._load_speed_mode()
	house._apply_speed_mode("1x", false)
	house.get_node("SettingsButton").emit_signal("pressed")
	await wait_frames(1)
	var scrim: Control = house.get_node("SettingsScrim")
	var settings_panel: Control = house.get_node("Settings")
	assert_true(scrim.visible and settings_panel.visible, "House Settings and scrim open cleanly")
	assert_true(scrim.get_index() < settings_panel.get_index(), "P0-1: SettingsScrim must sit BEFORE Settings in scene-tree order")
	var speed_2x: Button = settings_panel.get_node("SpeedButton_2x")
	var wheel_btn: Button = settings_panel.get_node("ColorWheelButton")
	assert_false(speed_2x.focus_next.is_empty(), "UIStyle.trap_modal_focus wires circular focus_next inside Settings")
	assert_false(speed_2x.focus_previous.is_empty(), "UIStyle.trap_modal_focus wires circular focus_previous inside Settings")

	# Real Viewport.push_input click on SpeedButton_2x must NOT be eaten by SettingsScrim
	_push_left_click(house.get_viewport(), speed_2x.get_global_rect().get_center())
	await wait_frames(1)
	assert_true(settings_panel.visible, "P0-1: Clicking SpeedButton_2x via Viewport.push_input keeps Settings open")
	assert_eq(house._load_speed_mode(), "2x", "P0-1: Real click inside House/Settings activates SpeedButton_2x")

	# Real Viewport.push_input click on ColorWheelButton opens WallColorWheelPanel above Settings
	_push_left_click(house.get_viewport(), wheel_btn.get_global_rect().get_center())
	await wait_frames(1)
	assert_true(settings_panel.visible, "P0-1: Clicking ColorWheelButton keeps Settings open")
	assert_true(house._wall_color_wheel_panel.visible, "P0-1: Real click on ColorWheelButton opens WallColorWheelPanel")
	assert_true(house._wall_color_wheel_panel.get_index() > settings_panel.get_index(), "WallColorWheelPanel sits above Settings in tree order")

	# Real Viewport.push_input click on Settings Close X closes Settings cleanly
	_push_left_click(house.get_viewport(), house._settings_close_x.get_global_rect().get_center())
	await wait_frames(1)
	assert_false(settings_panel.visible or scrim.visible, "P0-1: Clicking Close X dismisses House/Settings")
	assert_false(UIStyle.is_any_modal_active(), "Closing House/Settings clears modal active registry")
	house._apply_speed_mode(prev_speed, false)

	# 3. VersionPill slim bounds & modal yield on ViewDeck, ViewShop, and IOUScene
	var vo = tree.root.get_node_or_null("VersionOverlay")
	assert_not_null(vo)
	var vpill: PanelContainer = vo.version_pill
	assert_eq(vpill.offset_top, -28.0, "Slim VersionPill top offset is -28px")
	assert_eq(vpill.offset_bottom, -6.0, "Slim VersionPill bottom offset is -6px")
	assert_eq(vpill.offset_left, -104.0, "Slim VersionPill left offset is -104px")
	assert_eq(vpill.offset_right, -10.0, "Slim VersionPill right offset is -10px")
	assert_true(vpill.visible, "VersionPill visible when no modal is open")

	house.get_node("ViewDeckButton").emit_signal("pressed")
	await wait_frames(1)
	assert_false(vpill.visible, "VersionPill hides while ViewDeck modal is open")
	house.get_node("ViewDeck")._on_exit_pressed()
	await wait_frames(1)
	assert_true(vpill.visible, "VersionPill restores when ViewDeck closes")

	house.get_node("ViewShopButton").emit_signal("pressed")
	await wait_frames(1)
	assert_false(vpill.visible, "VersionPill hides while ViewShop modal is open")
	house.get_node("ViewShop")._on_exit_pressed()
	await wait_frames(1)
	assert_true(vpill.visible, "VersionPill restores when ViewShop closes")

	# 4. PeekCard 0px clipping on Mew Cat + live DJ Cat CatTooltip refresh on noise draw
	var peek_only: Array[Cat] = [mew]
	house.cats_outside = peek_only
	house.show_next_cat()
	await wait_frames(2)
	assert_eq(house.get_node("Door/PeekCard/PeekCatName").text, "Mew Cat", "PeekCard displays Mew Cat")
	var peek_well: Control = house.get_node("Door/PeekCard/PeekWell")
	var peek_desc: RichTextLabel = house.get_node("Door/PeekCard/PeekDesc")
	assert_true(peek_desc.get_content_height() <= int(ceil(peek_desc.size.y)) + 1, "PeekCard Mew Cat description fits with 0px vertical clipping")
	assert_true(peek_desc.position.y + peek_desc.size.y <= peek_well.position.y + peek_well.size.y + 0.5, "PeekCard PeekDesc stays inside PeekWell")
	house.clear_next_cat()

	house.cats_outside.assign([dj, roomba, chill])
	house.next_cat = dj
	house.cats_outside.erase(dj)
	house.open_door()
	await wait_frames(2)
	var dj_sp = house.cat_sprites[0]
	assert_eq(dj_sp.cat.name, "DJ Cat", "First admitted cat is DJ Cat")
	var dj_tt = dj_sp.get_node("CatTooltip")
	dj_tt.tooltip_delay = 0.0
	dj_sp._on_mouse_entered()
	await wait_frames(1)
	assert_true(dj_tt.visible, "Hovering DJ Cat shows CatTooltip")
	var before_tip: String = dj_tt.get_node("RichTextLabel").text
	assert_false(before_tip.contains("+$2"), "DJ Cat tooltip does not show +$2 at 0 Noise: " + before_tip)
	house.next_cat = roomba
	house.cats_outside.erase(roomba)
	house.open_door()
	await wait_frames(2)
	var after_tip: String = dj_tt.get_node("RichTextLabel").text
	assert_true(after_tip.contains("+$2"), "DJ Cat CatTooltip updates live to +$2 when Roomba enters without re-hovering: " + after_tip)
	dj_sp._on_mouse_exited()
	await free_node(house)

	# 5. ViewDeck trouble-aware Noise Risk math (Schrödinger 0.5 + Bongo at trouble=0 vs trouble=2)
	var vd = ViewDeckScene.instantiate()
	tree.root.add_child(vd)
	await wait_frames(1)
	var risk_deck: Array[Cat] = [
		load_cat_copy("shrodinger_cat"),
		load_cat_copy("bongo_cat"),
		load_cat_copy("chill_cat"),
		load_cat_copy("chill_cat"),
	]
	vd.draw_cats(risk_deck, false, "", 0)
	await wait_frames(1)
	assert_eq(vd._risk_pct_label.text, "38%", "At trouble=0, Schrödinger(0.5) + Bongo(1.0) / 4 = 38%")
	assert_contains(vd._risk_desc_label.text, "1.5 expected noisy / 4 outside")
	vd.draw_cats(risk_deck, false, "", 2)
	await wait_frames(1)
	assert_eq(vd._risk_pct_label.text, "13%", "At trouble=2, Bongo is safe (0.0) so Schrödinger(0.5) / 4 = 13%")
	assert_contains(vd._risk_desc_label.text, "0.5 expected noisy / 4 outside")
	assert_contains(vd._risk_sub_label.text, "1 safe at 2/3")
	vd.clean_up()
	await free_node(vd)

	# 6. IOUScene dual-debt "0 P Lost" (no "--3 Pop"), FOCUS_NONE, and VersionPill modal hide
	var IouScene = preload("res://iou_scene.tscn")
	var iou = IouScene.instantiate()
	tree.root.add_child(iou)
	await wait_frames(1)
	assert_false(vpill.visible, "VersionPill hides while IOUScene is visible")
	iou.set_penalty(true, 0, -2, 6, 3, false)
	var iou_title: String = iou.get_node("PenaltyCard/PenaltyTitle").text
	assert_contains(iou_title, "0 P Lost", "Dual-debt IOU at 0 Pop renders '0 P Lost' cleanly")
	assert_false(iou_title.contains("--"), "Dual-debt IOU never renders double-minus '--': " + iou_title)
	assert_eq(iou.get_node("Button").focus_mode, Control.FOCUS_NONE, "IOUScene Continue button disables keyboard focus trap")
	assert_eq(iou._pause_btn.focus_mode, Control.FOCUS_NONE, "IOUScene Pause button disables Space focus trap")
	await free_node(iou)
	await wait_frames(1)
	assert_true(vpill.visible, "VersionPill restores after IOUScene exits tree")

	# 7. WinGame FooterButtons non-collision & NamePopup GlareOverlay order + max_length=28
	var WinScene = preload("res://win_game.tscn")
	var wg = WinScene.instantiate()
	tree.root.add_child(wg)
	await wait_frames(1)
	var wg_footer: HBoxContainer = wg.get_node("FooterButtons")
	var wg_share: Button = wg.get_node("FooterButtons/ShareButton")
	var wg_scn: Button = wg.get_node("FooterButtons/NewGameButton")
	var wg_rep: Button = wg.get_node("FooterButtons/ReplayButton")
	assert_true(wg_share.clip_text, "WinGame ShareButton clips feedback text cleanly")
	assert_true(wg_share.get_global_rect().end.x < wg_scn.get_global_rect().position.x, "WinGame ShareButton never collides with NewGameButton")
	assert_true(wg_scn.get_global_rect().end.x < wg_rep.get_global_rect().position.x, "WinGame NewGameButton never collides with ReplayButton")
	assert_true(wg_footer.position.y + wg_footer.size.y <= 1036.0, "WinGame FooterButtons clears slim VersionPill")
	var np = wg.get_node("NamePopup")
	var h_edit: LineEdit = np.get_node("HumanName/TextEdit")
	var c_edit: LineEdit = np.get_node("CatName/TextEdit")
	assert_eq(h_edit.max_length, 28, "NamePopup HumanName enforces max_length=28")
	assert_eq(c_edit.max_length, 28, "NamePopup CatName enforces max_length=28")
	h_edit.text = "Mochi"
	h_edit.emit_signal("text_changed", "Mochi")
	assert_eq(np.get_node("CharCountLabel").text, "5 / 28", "NamePopup live char counter tracks input length")
	var glare_overlay: Control = np.get_node("GlareOverlay")
	var glare_cat: Node = np.get_node("GlareCat")
	var np_close: Control = np.get_node("CloseNamePopupButton")
	assert_true(glare_overlay.get_index() > np_close.get_index(), "NamePopup GlareOverlay sits above CloseNamePopupButton to block click-through")
	assert_true(glare_cat.get_index() > glare_overlay.get_index(), "NamePopup GlareCat sits above GlareOverlay")
	await free_node(wg)

	# 8. RunStats Bust Salvage salvaged_cat recording & backend serialization
	var rs := RunStats.new()
	var chef_salvaged := load_cat_copy("chef_cat")
	rs.record_day_house(4, 4, 0, true, false, "", 0, "noise", chef_salvaged)
	var day4: Dictionary = rs.get_day_entry(4)
	assert_eq(day4.get("salvaged_cat"), chef_salvaged, "RunStats stores salvaged_cat Cat reference")
	assert_eq(str(day4.get("salvaged_cat_name", "")), "Chef Cat", "RunStats stores canonical salvaged_cat_name")
	var days_arr: Array[Dictionary] = rs.to_backend_days_array()
	assert_eq(days_arr.size(), 1)
	assert_eq(str(days_arr[0].get("salvaged_cat", "")), "Chef Cat", "RunStats.to_backend_days_array serializes salvaged_cat")

	# 9. Menu 34px mastery badges & 40x40 circular Quick Settings close button
	var GameSelectScene = preload("res://game_select.tscn")
	var gs = GameSelectScene.instantiate()
	tree.root.add_child(gs)
	await wait_frames(2)
	var b_clr: Button = gs.get_node("ScenarioCard/ClearedBadge")
	var b_mst: Button = gs.get_node("ScenarioCard/MasteredBadge")
	var b_gld: Button = gs.get_node("ScenarioCard/GoldMasteredBadge")
	assert_eq(b_clr.size.y, 34.0, "Menu ClearedBadge locks to 34px height")
	assert_eq(b_mst.size.y, 34.0, "Menu MasteredBadge locks to 34px height")
	assert_eq(b_gld.size.y, 34.0, "Menu GoldMasteredBadge locks to 34px height")
	assert_true(b_clr.position.y + b_clr.size.y < 54.0, "34px mastery badges clear y=54 header divider")
	gs.get_node("SettingsButton").emit_signal("pressed")
	await wait_frames(1)
	var gs_card: Panel = gs._settings_popover.get_node("SettingsCard")
	var gs_close: Button = null
	for ch in gs_card.get_children():
		if ch is Button and ch.text == "×":
			gs_close = ch
			break
	assert_not_null(gs_close, "Menu Quick Settings mounts circular Close button")
	assert_eq(gs_close.size, Vector2(40, 40), "Menu Quick Settings close button stays exact 40x40 circle")
	gs_close.emit_signal("pressed")
	await wait_frames(1)
	assert_false(UIStyle.is_any_modal_active(), "Closing Menu Quick Settings clears modal registry")
	await free_node(gs)

	tree.root.size = prev_root_size

func _find_topmost_gui_control_at(node: Node, pt: Vector2) -> Control:
	if node is CanvasItem and not node.visible:
		return null
	for i in range(node.get_child_count() - 1, -1, -1):
		var hit := _find_topmost_gui_control_at(node.get_child(i), pt)
		if hit != null:
			return hit
	if node is Control and node.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		if node.get_global_rect().has_point(pt):
			return node
	return null

func _get_deck_grid_cat_names(vd: Node) -> Array[String]:
	var names: Array[String] = []
	var grid: GridContainer = vd.get_node("DeckCard/DeckScroll/DeckMargin/DeckGrid")
	for slot in grid.get_children():
		var name_lbl: Label = slot.get_node_or_null("DeckNameLabel")
		if name_lbl != null:
			names.append(name_lbl.text)
	return names

func test_shop_view_deck_sort_filter_search_and_hit_testing() -> void:
	var avail: Array[Cat] = [load_cat_copy("bongo_cat"), load_cat_copy("party_cat")]
	var owned: Array[Cat] = [
		load_cat_copy("party_cat"),       # Star, 0 Pop, $0
		load_cat_copy("fisher_cat"),      # Active, 0 Pop, $0
		load_cat_copy("chef_cat"),        # +4 Pop, -$1 Cash
		load_cat_copy("fortune_cat"),     # 0 Pop, +$3 Cash
		load_cat_copy("troublemaker_cat"),# +2 Pop, $0 Cash
		load_cat_copy("chill_cat"),       # +1 Pop, $0 Cash
	]
	var shop = _spawn_shop(avail, owned, 20, 10, 5, 2)
	await wait_frames(2)

	# Open ViewDeck exactly the way a player does from Shop
	shop.get_node("ViewDeckBtn").emit_signal("pressed")
	await wait_frames(2)

	var vd = shop.get_node("ViewDeck")
	assert_true(vd.visible, "ViewDeck opens from Shop ViewDeckBtn")

	# Verify no visible Control in Shop sits after ViewDeck to steal GUI clicks
	var vd_idx: int = vd.get_index()
	for i in range(vd_idx + 1, shop.get_child_count()):
		var sib = shop.get_child(i)
		if sib is Control and sib.visible:
			assert_eq(sib.mouse_filter, Control.MOUSE_FILTER_IGNORE, "Visible sibling '%s' after Shop/ViewDeck must not intercept mouse clicks" % sib.name)

	# Exact Godot scene-tree GUI hit-test check on Sort pills, Close X, Filter chips, SearchInput, and Back button
	var sort_default: Button = vd.get_node("HeaderPanel/SortBar/Sort_default")
	var sort_pop: Button = vd.get_node("HeaderPanel/SortBar/Sort_pop")
	var sort_cash: Button = vd.get_node("HeaderPanel/SortBar/Sort_cash")
	var close_btn: Button = vd._close_btn
	var filter_all: Button = vd.get_node("DeckCard/FilterBar/Filter_all")
	var filter_star: Button = vd.get_node("DeckCard/FilterBar/Filter_star")
	var search_edit: LineEdit = vd.get_node("DeckCard/SearchInput")
	var exit_btn: Button = vd.get_node("Exit")

	assert_eq(vd.get_node("HeaderPanel/SortBar/SortLabel").text, "Sort:", "ViewDeck header displays Sort: label")
	assert_eq(_find_topmost_gui_control_at(shop, sort_default.get_global_rect().get_center()), sort_default, "Sort_default must be topmost hit-test target in Shop ViewDeck")
	assert_eq(_find_topmost_gui_control_at(shop, sort_pop.get_global_rect().get_center()), sort_pop, "Sort_pop must be topmost hit-test target in Shop ViewDeck")
	assert_eq(_find_topmost_gui_control_at(shop, sort_cash.get_global_rect().get_center()), sort_cash, "Sort_cash must be topmost hit-test target in Shop ViewDeck")
	assert_eq(_find_topmost_gui_control_at(shop, close_btn.get_global_rect().get_center()), close_btn, "Close X button must be topmost hit-test target in Shop ViewDeck")
	assert_eq(_find_topmost_gui_control_at(shop, filter_star.get_global_rect().get_center()), filter_star, "Filter_star must be topmost hit-test target in Shop ViewDeck")
	assert_eq(_find_topmost_gui_control_at(shop, search_edit.get_global_rect().get_center()), search_edit, "SearchInput must be topmost hit-test target in Shop ViewDeck")
	assert_eq(_find_topmost_gui_control_at(shop, exit_btn.get_global_rect().get_center()), exit_btn, "Back button center must not be occluded by Shop controls")
	var exit_right_pt := Vector2(exit_btn.get_global_rect().end.x - 24.0, exit_btn.get_global_rect().get_center().y)
	assert_eq(_find_topmost_gui_control_at(shop, exit_right_pt), exit_btn, "Back button right edge must not be occluded by Shop SettingsButton")

	# Verify Default -> Pop -> Cash -> Default sorting actually reorders rendered DeckGrid cards
	var default_order := _get_deck_grid_cat_names(vd)
	assert_eq(default_order.size(), 6, "All 6 distinct deck cats render in Shop ViewDeck")
	assert_eq(default_order[0], "Party Cat", "Default sort places Star Cat first")
	assert_eq(default_order[1], "Fisher Cat", "Default sort places Active Cat second")

	sort_pop.emit_signal("pressed")
	await wait_frames(1)
	var pop_order := _get_deck_grid_cat_names(vd)
	assert_eq(pop_order.size(), 6)
	assert_eq(pop_order[0], "Chef Cat", "Pop sort places +4 Pop Chef Cat first")
	assert_eq(pop_order[1], "Roomba Cat", "Pop sort places +2 Pop Roomba Cat second")
	assert_eq(pop_order[2], "Chill Cat", "Pop sort places +1 Pop Chill Cat third")

	sort_cash.emit_signal("pressed")
	await wait_frames(1)
	var cash_order := _get_deck_grid_cat_names(vd)
	assert_eq(cash_order.size(), 6)
	assert_eq(cash_order[0], "Fortune Cat", "Cash sort places +$3 Fortune Cat first")
	assert_eq(cash_order[5], "Chef Cat", "Cash sort places -$1 Chef Cat last")

	sort_default.emit_signal("pressed")
	await wait_frames(1)
	assert_eq(_get_deck_grid_cat_names(vd), default_order, "Clicking Default restores original Default sort order")

	# Verify Filter chips and Search work from Shop ViewDeck
	filter_star.emit_signal("pressed")
	await wait_frames(1)
	assert_eq(_get_deck_grid_cat_names(vd), ["Party Cat"], "Star filter narrows grid to Star cats")
	filter_all.emit_signal("pressed")
	await wait_frames(1)
	assert_eq(_get_deck_grid_cat_names(vd).size(), 6, "All filter restores full grid")

	search_edit.text = "fortune"
	search_edit.emit_signal("text_changed", "fortune")
	await wait_frames(1)
	assert_eq(_get_deck_grid_cat_names(vd), ["Fortune Cat"], "Search filters rendered deck grid")

	await free_node(shop)

	# Bonus check: ViewDeck and ViewShop opened from House must not be occluded by House bottom-right controls (e.g. SpeedToggleButton)
	var HouseScene = preload("res://house.tscn")
	var house = HouseScene.instantiate()
	house.cat_resources = owned.duplicate()
	house.available_shop_cats = avail.duplicate()
	house.cat_tower_size = 5
	tree.root.add_child(house)
	await wait_frames(2)

	house.get_node("ViewDeckButton").emit_signal("pressed")
	await wait_frames(2)
	var h_vd = house.get_node("ViewDeck")
	var h_exit: Button = h_vd.get_node("Exit")
	var h_exit_speed_pt := Vector2(1776.0, 996.0)
	assert_eq(_find_topmost_gui_control_at(house, h_exit_speed_pt), h_exit, "House ViewDeck Back button must not be occluded by SpeedToggleButton")
	h_vd._on_exit_pressed()
	await wait_frames(1)

	house.get_node("ViewShopButton").emit_signal("pressed")
	await wait_frames(2)
	var h_vs = house.get_node("ViewShop")
	var h_vs_exit: Button = h_vs.get_node("Exit")
	assert_eq(_find_topmost_gui_control_at(house, h_exit_speed_pt), h_vs_exit, "House ViewShop Back button must not be occluded by SpeedToggleButton")
	await free_node(house)
