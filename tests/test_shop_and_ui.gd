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
	var cheap = load_cat_copy("bongo_cat") # cost 3
	var mid = load_cat_copy("chef_cat") # cost 5
	var star = load_cat_copy("party_cat") # cost 40
	var owned: Array[Cat] = [load_cat_copy("chef_cat"), load_cat_copy("party_cat")]

	var avail: Array[Cat] = [star, mid, cheap]
	var shop = _spawn_shop(avail, owned, 50, 10, 5, 3)
	await wait_frames(2)

	assert_eq(shop.cats_in_shop.size(), 3)
	assert_eq(shop.cats_in_shop[0].cat.name, "Bongo Cat", "Cheapest cat should be first")
	assert_eq(shop.cats_in_shop[1].cat.name, "Chef Cat")
	assert_eq(shop.cats_in_shop[2].cat.name, "Party Cat", "Most expensive cat should be last")
	assert_eq(shop.cats_in_shop[1].num_available, 3, "Owning 1 Chef Cat leaves 3 available")
	assert_eq(shop.cats_in_shop[2].num_owned, 1, "Star cat shows 1 owned")
	assert_eq(shop.cats_in_shop[2].num_available, 999, "Star cat has unlimited stock")
	await free_node(shop)

func test_shop_buy_regular_cat_and_sold_out() -> void:
	var bongo = load_cat_copy("bongo_cat") # cost 3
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
	item._on_buy_button_pressed()
	await wait_frames(2)

	assert_eq(shop.popularity, 7, "Buying cost-3 cat deducts 3 popularity")
	assert_eq(shop.current_cats.size(), 4, "Purchased cat added to deck")
	assert_ne(shop.current_cats[3], bongo, "Purchased cat should be duplicated, not shared template")
	assert_eq(item.num_available, 0)
	assert_true(item.get_node("SoldOut").visible, "SoldOut banner should appear at 0 remaining")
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

	item._on_buy_button_pressed()
	await wait_frames(2)

	assert_eq(shop.popularity, 25, "Buying 40-cost Star Cat leaves 25 popularity")
	assert_eq(item.num_owned, 2, "Star Cat num_owned should increment immediately on purchase")
	assert_eq(item.get_node("BuyButton/CatRemaining").text, "2", "Owned label should update to 2")
	assert_true(item.get_node("BuyButton").disabled, "BuyButton should disable when remaining pop < 40")
	await free_node(shop)

func test_shop_tower_upgrade_cost_and_purchase() -> void:
	var avail: Array[Cat] = [load_cat_copy("bongo_cat")]
	var owned: Array[Cat] = []
	var shop = _spawn_shop(avail, owned, 0, 20, 5, 1)
	await wait_frames(1)

	assert_eq(shop.get_cat_tower_upgrade_cost(5), 2)
	assert_eq(shop.get_cat_tower_upgrade_cost(10), 7)
	assert_eq(shop.get_cat_tower_upgrade_cost(20), 12, "Upgrade cost caps at 12")

	assert_eq(shop.get_node("UpgradeTree/TreeLevelLabel").text, "5 → 6")
	assert_eq(shop.get_node("UpgradeTree/UpgradeTreeButton").text, "$2")
	assert_false(shop.get_node("UpgradeTree/UpgradeTreeButton").disabled, "Upgrade button enabled when cash >= cost")

	shop._on_upgrade_tree_button_pressed()
	assert_eq(shop.cat_tower_size, 6, "Tower size increments on upgrade")
	assert_eq(shop.cash, 18, "Upgrade deducts $2 at level 5")
	assert_eq(shop.get_node("UpgradeTree/TreeLevelLabel").text, "6 → 7")
	assert_eq(shop.get_node("UpgradeTree/UpgradeTreeButton").text, "$3")

	shop.cash = 1
	shop.update_labels()
	assert_true(shop.get_node("UpgradeTree/UpgradeTreeButton").disabled, "Upgrade button disables when cash < cost")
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
	assert_contains(ui.get_node("Popularity").text, "12 / 65")
	assert_contains(ui.get_node("Popularity").text, "+4")
	assert_contains(ui.get_node("Cash").text, "5 / 30")
	assert_contains(ui.get_node("Cash").text, "-2")
	assert_eq(ui.get_node("Days").text, "Days: 7 / 25")
	assert_true(ui.get_node("PopBarBg/PopBarFill").size.x > 0.0, "Pop progress bar should fill proportionally")
	assert_true(ui.get_node("PopBarBg/PopBarPending").visible, "Pending pop bar should show when earned_pop > 0")

	ui.set_house_indicators(2, 4)
	assert_eq(ui.get_node("StarsLabel").text, "★ 4 / 4")

	ui.update_trouble_chance(3, 4)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "[color=red]")
	assert_contains(ui.get_node("TroubleChanceLabel").text, "3 / 4")
	ui.update_trouble_chance(1, 3)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "[color=yellow]")
	assert_contains(ui.get_node("TroubleChanceLabel").text, "1 / 3")
	ui.update_trouble_chance(1, 5)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "[color=green]")
	ui.update_trouble_chance(0, 0)
	assert_contains(ui.get_node("TroubleChanceLabel").text, "[color=green]")
	assert_contains(ui.get_node("TroubleChanceLabel").text, "0 / 0")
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

	# Every non-ASCII symbol rendered across HUD, buttons, tooltips, and picker must exist without OS fallbacks
	var required_symbols = ["★", "☆", "♫", "♪", "✓", "←", "→", "×", "•", "·", "–", "—", "é", "ö"]
	for sym in required_symbols:
		var cp = sym.unicode_at(0)
		var covered = false
		for f in fonts_to_check:
			if f.has_char(cp):
				covered = true
				break
		assert_true(covered, "Bundled Web fonts must include glyph '%s' (U+%04X)" % [sym, cp])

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
						var anim = s.animation
						if anim == &"" or not s.sprite_frames.has_animation(anim):
							var names = s.sprite_frames.get_animation_names()
							if not names.is_empty():
								anim = names[0]
						if s.sprite_frames.has_animation(anim) and s.sprite_frames.get_frame_count(anim) > 1:
							has_multiframe = true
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

	# CountBadge appears on the grouped Chill Cat slot (×2)
	var grouped_slot = vd.sprites[3].get_parent()
	var badge = grouped_slot.get_node_or_null("CountBadge")
	assert_not_null(badge, "Duplicate cat stack should display ×N CountBadge")
	await free_node(vd)

func test_shop_undo_restores_cats_sold_out_and_tower_upgrades() -> void:
	var bongo = load_cat_copy("bongo_cat") # cost 3
	var avail: Array[Cat] = [bongo]
	# Already own 3 -> only 1 left so buying triggers SOLD OUT
	var owned: Array[Cat] = [load_cat_copy("bongo_cat"), load_cat_copy("bongo_cat"), load_cat_copy("bongo_cat")]
	var shop = _spawn_shop(avail, owned, 5, 5, 5, 1)
	await wait_frames(2)

	var undo_btn: Button = shop.get_node("UndoButton")
	assert_true(undo_btn.disabled, "Undo starts disabled before any purchase")
	assert_not_null(shop.get_node_or_null("BuyCatSound"), "Shop has BuyCatSound AudioStreamPlayer")

	var card = shop.cats_in_shop[0]
	card._on_buy_button_pressed()
	assert_eq(shop.popularity, 2)
	assert_eq(shop.current_cats.size(), 4)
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
	assert_eq(card.num_available, 1, "Undo restores remaining stock")
	assert_false(card.get_node("SoldOut").visible, "Undo clears Sold Out badge")
	assert_false(card.get_node("BuyButton").disabled, "Undo re-enables affordable cat button")
	assert_true(undo_btn.disabled, "Undo disables again when stack is empty")
	await free_node(shop)
