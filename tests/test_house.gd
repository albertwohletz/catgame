extends "res://tests/test_suite.gd"

const HouseScene = preload("res://house.tscn")
const GameConstants = preload("res://game_constants.gd")
const CatLinkEffect = preload("res://cat_link_effect.gd")
const CatAbilityEffects = preload("res://cat_ability_effects.gd")
const CatExtraEffects = preload("res://cat_extra_effects.gd")
const CatPassiveEffects = preload("res://cat_passive_effects.gd")

func get_suite_name() -> String:
	return "HouseComponentTests"

func get_tests() -> Array[String]:
	return [
		"test_house_ready_does_not_upload_manual_scores",
		"test_tower_creation_and_slot_capacity",
		"test_open_door_moves_cat_inside",
		"test_alien_cat_plays_custom_enter_sound",
		"test_trouble_bust_at_three_and_cancellation",
		"test_peek_and_kick_next_cat",
		"test_peek_and_admit_very_last_cat_outside",
		"test_fetch_very_last_cat_outside",
		"test_boot_removes_cat_from_house",
		"test_targeting_uses_cat_center_and_touch_cancel_button",
		"test_fetch_pulls_specific_cat_inside",
		"test_buff_cat_increases_popularity",
		"test_silence_cats_neutralizes_noise",
		"test_refresh_cats_resets_other_abilities_only",
		"test_bug_catcher_scores_and_returns_cat",
		"test_photographer_cat_scores_target_and_plays_sound",
		"test_star_swap_preserves_deck_and_handles_no_match",
		"test_kirby_cat_copies_active_ability_and_resets_on_cleanup",
		"test_copy_cat_copies_active_ability_only_and_keeps_own_stats",
		"test_teleport_locks_input_and_moves_all_cats_outside",
		"test_scoring_caps_popularity_and_cash",
		"test_win_game_triggers_with_four_star_cats",
		"test_end_day_ignores_duplicate_calls_and_blocks_door",
		"test_settings_audio_mute_controls",
		"test_overflow_collapse_when_extra_exceeds_tower",
		"test_extra_cat_blocks_next_button_and_overflows_on_chain_or_full_tower",
		"test_next_cat_button_disabled_and_greyed_out_when_no_more_cats",
		"test_love_cat_and_themed_link_effects",
		"test_witch_photographer_and_coffee_custom_animations",
		"test_extra_active_cat_animations",
		"test_passive_entry_and_end_day_synergy_animations",
		"test_pokemaster_summon_all_pokemon_and_edge_cases",
		"test_rave_and_dj_cat_end_day_scoring_respects_librarian_silence",
		"test_score_cat_handles_freed_sprite_mid_animation",
		"test_ability_and_hotkey_safeguards",
		"test_maracas_cat_shake_barista_librarian_and_copy_interactions",
		"test_bongo_cat_set_noise_to_two_all_levels_and_interactions",
		"test_tnr_cat_permanently_removes_quiet_cat_and_respects_restrictions",
		"test_cat_al_gaib_peek_and_bamboozle_cat_mechanics",
		"test_librarian_cat_pop_penalty_excludes_already_silenced_and_unshaken_maracas",
		"test_house_wall_color_presets_wheel_and_persistence",
		"test_cat_in_house_4a_split_pills_and_zero_hiding",
		"test_photographer_and_fetch_roomba_update_projected_hud_immediately",
		"test_schrodinger_cat_counts_as_half_in_noise_chance",
		"test_bust_salvage_pick_one_any_scoring_overflow_and_final_day",
		"test_vampire_cat_permanently_replaces_in_main_deck",
		"test_gambler_2d6_house_flow_cost_refresh_and_vfx",
		"test_exact_bust_chance_math_and_meter_transitions",
	]

func _spawn_house(deck: Array[Cat], tower_size: int = 5, start_pop: int = 0, start_cash: int = 0, day: int = 1) -> Node2D:
	var house = HouseScene.instantiate()
	house.cat_resources = deck.duplicate()
	house.cat_tower_size = tower_size
	house.total_pop = start_pop
	house.total_cash = start_cash
	house.day = day
	house.run_stats = RunStats.new()
	house.score_animation_delay = 0.05
	tree.root.add_child(house)
	return house

func _admit_specific_cat(house: Node2D, cat: Cat) -> Node:
	house.next_cat = cat
	house.cats_outside.erase(cat)
	return house.open_door()

func test_house_ready_does_not_upload_manual_scores() -> void:
	var sm = tree.root.get_node("SaveManager")
	sm.reset()
	var deck: Array[Cat] = [load_cat_copy("chill_cat")]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	assert_eq(sm.manual_uploads.size(), 0, "Entering house must not trigger manual score uploads")
	await free_node(house)

func test_tower_creation_and_slot_capacity() -> void:
	var deck: Array[Cat] = [load_cat_copy("chill_cat"), load_cat_copy("fat_cat")]
	var house = _spawn_house(deck, 7)
	await wait_frames(2)

	assert_eq(house.get_node("CatTower").sprites.size(), 7, "CatTower should build requested number of segments")
	assert_eq(house.cats_outside.size(), 2)
	assert_eq(house.cats_inside.size(), 0)
	await free_node(house)

func test_open_door_moves_cat_inside() -> void:
	var deck: Array[Cat] = [load_cat_copy("chill_cat"), load_cat_copy("fat_cat")]
	var house = _spawn_house(deck, 1)
	await wait_frames(2)

	var first = house.open_door()
	assert_not_null(first, "First cat should enter")
	assert_eq(house.cats_inside.size(), 1)
	assert_eq(house.cats_outside.size(), 1)

	var second = house.open_door()
	assert_null(second, "Tower full should prevent admitting another cat")
	assert_eq(house.cats_inside.size(), 1)
	await free_node(house)

func test_alien_cat_plays_custom_enter_sound() -> void:
	var alien = load_cat_copy("alien_cat")
	var deck: Array[Cat] = [alien]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	var alien_node = _admit_specific_cat(house, alien)
	var enter_sound = alien_node.get_node("AnimatedSprite").get_node_or_null("Enter")
	assert_not_null(enter_sound, "Alien Cat should have a custom Enter sound node")
	assert_true(enter_sound.playing, "Alien Cat custom Enter sound should play on arrival")
	await free_node(house)

func test_trouble_bust_at_three_and_cancellation() -> void:
	var n1 = load_cat_copy("troublemaker_cat")
	var n2 = load_cat_copy("troublemaker_cat")
	var q1 = load_cat_copy("quiet_cat")
	var n3 = load_cat_copy("troublemaker_cat")
	var n4 = load_cat_copy("troublemaker_cat")
	var spare = load_cat_copy("chill_cat")
	var deck: Array[Cat] = [n1, n2, q1, n3, n4, spare]
	var house = _spawn_house(deck, 6)
	await wait_frames(1)

	# Admit two noisy cats + one quiet cat -> trouble = 1 (safe)
	for cat in [n1, n2, q1]:
		_admit_specific_cat(house, cat)
	house.update_stats()
	assert_eq(house.trouble, 1, "Quiet cat should cancel 1 noise")
	assert_false(house.day_over, "Day should continue below 3 noise")

	# Admit two more noisy cats -> trouble = 3 (bust!)
	for cat in [n3, n4]:
		_admit_specific_cat(house, cat)
	house.update_stats()
	assert_eq(house.trouble, 3)
	assert_true(house.day_over, "3 noise should trigger lose_day")
	assert_true(house.bust_salvage_active, "3 noise bust enters pick-1 salvage mode")
	assert_true(house.get_node("TroublePanel").visible, "TroublePanel compact banner should be shown on noise bust")
	assert_false(house.handle_end_day_hotkey(), "Enter hotkey is blocked until player picks 1 cat")
	var ended := []
	house.scene_ended.connect(func(lost): ended.append(lost))
	# Clicking a Roomba Cat on the tower rescues +2 Pop and auto-advances to Shop
	var roomba_sp = house.cat_sprites[0]
	house._on_click_cat(roomba_sp.cat, roomba_sp)
	await tree.create_timer(0.20).timeout
	assert_eq(house.scored_pop, 2, "Picked Roomba Cat rescues +2 Pop on Noise Bust")
	assert_eq(house.total_pop, 2, "Rescued Pop is added to total_pop")
	assert_eq(ended, [true], "Picking 1 cat on bust scores it and auto-advances the busted day")
	await free_node(house)

func test_peek_and_kick_next_cat() -> void:
	var peek_cat = load_cat_copy("amogus_cat")
	var roomba = load_cat_copy("troublemaker_cat")
	var deck: Array[Cat] = [peek_cat, roomba]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	house.next_cat = peek_cat
	house.cats_outside.erase(peek_cat)
	var sprite = house.open_door()
	house._on_click_cat(peek_cat, sprite)

	assert_eq(house.next_cat, roomba, "Peek should reveal next cat at door")
	assert_true(house.get_node("Door/DoorButton").visible, "Door Kick button should be visible")
	assert_true(peek_cat.ability_used, "Peek should consume ability")

	house._on_door_button_pressed()
	assert_null(house.next_cat, "Kick button should dismiss peeked cat")
	assert_false(house.get_node("Door/DoorButton").visible, "Door Kick button should hide after kick")
	await free_node(house)

func test_peek_and_admit_very_last_cat_outside() -> void:
	var peek_cat = load_cat_copy("amogus_cat")
	var last_cat = load_cat_copy("chill_cat")
	var deck: Array[Cat] = [peek_cat, last_cat]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	var peek_node = _admit_specific_cat(house, peek_cat)
	# Only last_cat remains outside
	assert_eq(house.cats_outside.size(), 1)

	house._on_click_cat(peek_cat, peek_node)
	assert_eq(house.next_cat, last_cat)
	assert_eq(house.cats_outside.size(), 0)

	var entered = house.open_door()
	assert_not_null(entered, "Must be able to admit the last cat after peeking at it")
	assert_true(last_cat in house.cats_inside, "Peeked last cat should enter the house")
	assert_null(house.next_cat)
	await free_node(house)

func test_fetch_very_last_cat_outside() -> void:
	var fisher = load_cat_copy("fisher_cat")
	var last_star = load_cat_copy("party_cat")
	var deck: Array[Cat] = [fisher, last_star]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	var fisher_node = _admit_specific_cat(house, fisher)
	assert_eq(house.cats_outside.size(), 1)

	house._on_click_cat(fisher, fisher_node)
	house._on_view_deck_picked_cat(last_star)

	assert_true(last_star in house.cats_inside, "Fetching the very last cat outside must admit it into the house")
	assert_eq(house.cats_outside.size(), 0)
	await free_node(house)

func test_boot_removes_cat_from_house() -> void:
	var police = load_cat_copy("police_cat")
	var roomba = load_cat_copy("troublemaker_cat")
	var spare = load_cat_copy("chill_cat")
	var deck: Array[Cat] = [police, roomba, spare]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	var police_node = _admit_specific_cat(house, police)
	var roomba_node = _admit_specific_cat(house, roomba)

	house._on_click_cat(police, police_node)
	assert_true(house.targeting_ability, "Clicking Police Cat enters targeting mode")
	house._on_click_cat(roomba, roomba_node)

	assert_false(house.targeting_ability, "Targeting ends after booting")
	assert_true(police.ability_used, "Boot consumes ability")
	assert_eq(house.cats_inside.size(), 1, "Booted cat removed from house")
	assert_eq(house.cats_inside[0], police)
	await free_node(house)

func test_targeting_uses_cat_center_and_touch_cancel_button() -> void:
	var hero = load_cat_copy("hero_cat") # BOOT
	var chill = load_cat_copy("chill_cat")
	var stretch = load_cat_copy("stretch_cat")
	var deck: Array[Cat] = [hero, chill, stretch]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	var hero_node = _admit_specific_cat(house, hero)
	var chill_node = _admit_specific_cat(house, chill)
	var stretch_node = _admit_specific_cat(house, stretch)
	await wait_frames(2)

	# Idle ready active ability shows subtle silhouette glow only on interactive house cats
	assert_true(hero_node.get_node("AnimatedSprite").material is ShaderMaterial, "Unused active cat in House should have subtle idle outline")
	var idle_mat: ShaderMaterial = hero_node.get_node("AnimatedSprite").material
	var idle_width: float = idle_mat.get_shader_parameter("outline_width")
	hero_node._on_mouse_entered()
	assert_true(idle_mat.get_shader_parameter("outline_width") > idle_width + 2.0, "Hovering active cat boosts blue outline glow width")
	assert_true(idle_mat.get_shader_parameter("outline_color").a >= 0.99, "Hovering active cat sets full-strength blue glow")
	hero_node._on_mouse_exited()
	assert_eq(idle_mat.get_shader_parameter("outline_width"), idle_width, "Unhovering active cat restores subtle idle glow")
	assert_null(chill_node.get_node("AnimatedSprite").material, "Passive cat should have no idle outline")
	assert_false(chill_node.get_node("AbilityInUseRect").visible, "Legacy misaligned box must remain hidden")
	assert_false(hero_node.get_node("ScoreCat").visible, "Legacy ScoreCat box must remain hidden")

	# Start targeting with Hero Cat
	house._on_click_cat(hero, hero_node)
	assert_true(house.targeting_ability)
	assert_true(house.cancel_targeting_button.visible, "Touch Cancel button should appear while targeting")
	var expected_origin = house.to_local(hero_node.get_sprite_center_global())
	assert_eq(house.targeted_from, expected_origin, "Targeting arrow origin should anchor at cat sprite center")

	# Casting cat gets gold aura, valid targets (including multi-part Stretch Cat) get cyan outline
	var hero_mat: ShaderMaterial = hero_node.get_node("AnimatedSprite").material
	var chill_mat: ShaderMaterial = chill_node.get_node("AnimatedSprite").material
	assert_not_null(hero_mat, "Casting cat should have silhouette outline material")
	assert_not_null(chill_mat, "Valid target cat should have silhouette outline material")
	assert_true(hero_mat.get_shader_parameter("outline_color").r > 0.9, "Casting aura should be warm gold")
	assert_true(chill_mat.get_shader_parameter("outline_color").b > 0.9, "Valid target outline should be cyan")
	for part in ["Top", "Mid", "Bot"]:
		assert_true(stretch_node.get_node("AnimatedSprite/" + part).material is ShaderMaterial,
			"Stretch Cat %s segment should receive silhouette outline" % part)

	# Hovering a valid target turns outline green/gold, pops scale up, and snaps arrow tip to target center
	var base_scale: Vector2 = chill_node._base_sprite_scale
	chill_node._on_mouse_entered()
	await tree.create_timer(0.14).timeout
	assert_true(chill_mat.get_shader_parameter("outline_color").g > 0.9, "Hovered valid target turns bright green/gold")
	assert_true(chill_node.get_node("AnimatedSprite").scale.x > base_scale.x * 1.05, "Hovered valid target scales up ~10%")
	assert_eq(house.get_targeting_arrow_endpoint(), house.to_local(chill_node.get_sprite_center_global()),
		"Desktop targeting arrow should snap to hovered valid target center")

	# Touch input hides targeting arrow cleanly; mouse motion restores it
	var touch_ev = InputEventScreenTouch.new()
	touch_ev.pressed = true
	house._input(touch_ev)
	assert_false(house.should_draw_targeting_arrow(), "Touch input should hide desktop targeting arrow")
	var mouse_ev = InputEventMouseMotion.new()
	house._input(mouse_ev)
	assert_true(house.should_draw_targeting_arrow(), "Mouse input should restore desktop targeting arrow")

	# Pressing the touch cancel button cleanly cancels without consuming ability
	chill_node._on_mouse_exited()
	house.cancel_targeting_button.emit_signal("pressed")
	assert_false(house.targeting_ability, "Cancel button should exit targeting mode")
	assert_false(hero.targeting_ability, "Cancel button should clear cat targeting highlight")
	assert_false(hero.ability_used, "Canceling must not consume the ability")
	assert_false(house.cancel_targeting_button.visible, "Cancel button should hide after cancel")
	assert_null(chill_node.get_node("AnimatedSprite").material, "Target outline clears on cancel")
	await free_node(house)

func test_fetch_pulls_specific_cat_inside() -> void:
	var fisher = load_cat_copy("fisher_cat")
	var star = load_cat_copy("party_cat")
	var chill = load_cat_copy("chill_cat")
	var deck: Array[Cat] = [fisher, star, chill]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	house.next_cat = fisher
	house.cats_outside.erase(fisher)
	var fisher_node = house.open_door()

	house._on_click_cat(fisher, fisher_node)
	assert_true(house.get_node("ViewDeck").visible, "Fetch opens ViewDeck")
	house._on_view_deck_picked_cat(star)

	assert_true(fisher.ability_used, "Fetch consumes ability")
	assert_true(star in house.cats_inside, "Picked cat enters house")
	assert_false(star in house.cats_outside, "Picked cat removed from outside")
	await free_node(house)

func test_buff_cat_increases_popularity() -> void:
	var witch = load_cat_copy("witch_cat")
	var chill = load_cat_copy("chill_cat")
	var spare = load_cat_copy("fat_cat")
	var deck: Array[Cat] = [witch, chill, spare]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	var witch_node = _admit_specific_cat(house, witch)
	var chill_node = _admit_specific_cat(house, chill)

	house._on_click_cat(witch, witch_node)
	house._on_click_cat(chill, chill_node)

	assert_eq(chill.popularity, 2, "Witch Cat permanently adds +1 popularity")
	assert_true(witch.ability_used)
	await free_node(house)

func test_silence_cats_neutralizes_noise() -> void:
	var librarian = load_cat_copy("therapist_cat")
	var roomba = load_cat_copy("troublemaker_cat")
	var bongo = load_cat_copy("bongo_cat")
	var spare = load_cat_copy("chill_cat")
	var deck: Array[Cat] = [librarian, roomba, bongo, spare]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	for c in [librarian, roomba, bongo]:
		_admit_specific_cat(house, c)
	var lib_node = house.cat_sprites[0]

	house.update_stats()
	assert_eq(house.trouble, 2)

	house._on_click_cat(librarian, lib_node)
	house.update_stats()
	assert_eq(house.trouble, 0, "Librarian Cat silences all noise cats inside")
	assert_true(roomba.silenced)
	assert_true(bongo.silenced)
	await free_node(house)

func test_refresh_cats_resets_other_abilities_only() -> void:
	var coffee1 = load_cat_copy("coffee_cat")
	var coffee2 = load_cat_copy("coffee_cat")
	var police = load_cat_copy("police_cat")
	var spare = load_cat_copy("chill_cat")
	var deck: Array[Cat] = [coffee1, coffee2, police, spare]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	for c in [coffee1, coffee2, police]:
		_admit_specific_cat(house, c)
	coffee2.ability_used = true
	police.ability_used = true

	house._on_click_cat(coffee1, house.cat_sprites[0])
	assert_eq(coffee1.name, "Barista Cat", "Barista Cat resource uses updated display name")
	assert_false(police.ability_used, "Barista Cat refreshes non-Barista cat abilities")
	assert_true(coffee2.ability_used, "Barista Cat does not refresh other Barista Cats")
	assert_true(coffee1.ability_used, "Barista Cat consumes its own ability")
	await free_node(house)

func test_bug_catcher_scores_and_returns_cat() -> void:
	# 1. Scores target cat (Pop + Cash), sends it back outside, plays net VFX/sound, and works on DBZ Cat re-entry!
	var bug_catcher = load_cat_copy("bug_catcher")
	var dbz = load_cat_copy("super_saiyan_cat") # +1 permanent pop per entrance
	var bongo = load_cat_copy("bongo_cat") # +7 pop, sets noise to 2
	var fortune = load_cat_copy("fortune_cat") # +3 cash
	var deck: Array[Cat] = [bug_catcher, dbz, bongo, fortune]
	var house = _spawn_house(deck, 4)
	await wait_frames(1)

	var bc_node = _admit_specific_cat(house, bug_catcher)
	var dbz_node = _admit_specific_cat(house, dbz)
	var bongo_node = _admit_specific_cat(house, bongo)
	var fort_node = _admit_specific_cat(house, fortune)
	assert_eq(dbz.popularity, 1, "DBZ Cat enters at +1 Pop")
	assert_eq(house.trouble, 2, "Bongo Cat sets noise to 2")
	assert_eq(house.cats_outside.size(), 0, "All cats inside initially")

	# Self-targeting must be rejected and preserve charge
	house._on_click_cat(bug_catcher, bc_node)
	assert_true(house.targeting_ability, "Clicking Bug Catcher enters targeting mode")
	assert_false(house._is_valid_ability_target(bug_catcher, bug_catcher), "Bug Catcher cannot target itself")
	assert_true(house._is_valid_ability_target(bug_catcher, dbz), "Bug Catcher can target another cat on the tower")
	house._on_click_cat(bug_catcher, bc_node)
	assert_false(bug_catcher.ability_used, "Self-targeting Bug Catcher preserves charge")
	assert_true(bug_catcher in house.cats_inside)

	# Target Bongo Cat: immediately banks +7 Pop, clears its +2 enter noise, and sends it back outside!
	house._on_click_cat(bug_catcher, bc_node)
	house._on_click_cat(bongo, bongo_node)
	assert_true(bug_catcher.ability_used, "Bug Catcher consumes its ability on valid target")
	assert_eq(house.total_pop, 7, "Bug Catcher immediately banks Bongo Cat's +7 Pop")
	assert_false(bongo in house.cats_inside, "Target cat is removed from cats_inside")
	assert_true(bongo in house.cats_outside, "Target cat is sent back to cats_outside")
	assert_eq(bongo.trouble, 0, "Bongo Cat's enter noise resets when sent outside")
	assert_eq(house.trouble, 0, "House noise drops after noisy target is sent outside")
	assert_true(house.get_node("Sounds/Fish").playing, "Bug Catcher plays net/catch sound")
	assert_false(house.get_node("NextCatButton").disabled, "NextCatButton re-enables once a cat is sent outside")
	assert_eq(house.get_node("NextCatButton").text, "Next Cat (1)")
	assert_contains(house.get_node("UI/Cash").text, "+$3", "Pending Cash preview from remaining Fortune Cat stays intact")

	# Refresh Bug Catcher and bounce DBZ Cat: scores +1 Pop, sends DBZ outside, re-admitting DBZ powers it up to +2 Pop!
	bug_catcher.ability_used = false
	bc_node = house._find_sprite_for_cat(bug_catcher)
	dbz_node = house._find_sprite_for_cat(dbz)
	house._on_click_cat(bug_catcher, bc_node)
	house._on_click_cat(dbz, dbz_node)
	assert_eq(house.total_pop, 8, "Bug Catcher scores DBZ Cat's +1 Pop")
	assert_true(dbz in house.cats_outside, "DBZ Cat is sent back outside")
	assert_eq(dbz.popularity, 1, "DBZ Cat keeps its permanent Pop while outside")
	_admit_specific_cat(house, dbz)
	assert_eq(dbz.popularity, 2, "Re-admitting DBZ Cat triggers Power Up (+1 permanent Pop) a second time in one day!")

	# Bounce Fortune Cat (after another refresh): banks +$3 Cash immediately!
	bug_catcher.ability_used = false
	bc_node = house._find_sprite_for_cat(bug_catcher)
	fort_node = house._find_sprite_for_cat(fortune)
	house._on_click_cat(bug_catcher, bc_node)
	house._on_click_cat(fortune, fort_node)
	assert_eq(house.total_cash, 3, "Bug Catcher banks Fortune Cat's +$3 Cash immediately")
	assert_true(fortune in house.cats_outside)
	await free_node(house)

func test_photographer_cat_scores_target_and_plays_sound() -> void:
	var photo = load_cat_copy("photographer_cat")
	var chef = load_cat_copy("chef_cat") # +4 pop, -1 cash
	var deck: Array[Cat] = [photo, chef]
	var house = _spawn_house(deck, 5, 10, 10)
	await wait_frames(1)

	var photo_node = _admit_specific_cat(house, photo)
	var chef_node = _admit_specific_cat(house, chef)

	house._on_click_cat(photo, photo_node)
	house._on_click_cat(chef, chef_node)

	assert_true(house.get_node("Sounds/Camera").playing, "Photographer Cat should actually play Camera sound")
	await tree.create_timer(0.2).timeout
	assert_true(photo.ability_used)
	assert_eq(house.total_pop, 14, "Photographer Cat should score Chef Cat's +4 popularity")
	assert_eq(house.total_cash, 9, "Photographer Cat should score Chef Cat's -1 cash")
	assert_contains(house.get_node("UI/Popularity").text, "+5", "Mid-day score_cat must preserve pending end-of-day Popularity preview")
	assert_true(house.get_node("UI/PopBarBg/PopBarPending").visible, "Mid-day score_cat must preserve pending Popularity bar")
	assert_contains(house.get_node("UI/Cash").text, "-$2", "Mid-day score_cat must preserve pending end-of-day negative Cash preview")
	await free_node(house)

func test_star_swap_preserves_deck_and_handles_no_match() -> void:
	var tramp = load_cat_copy("trampoline_cat")
	var chill = load_cat_copy("chill_cat")
	var star = load_cat_copy("party_cat")
	var fat = load_cat_copy("fat_cat")
	var deck: Array[Cat] = [tramp, chill, star, fat]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	var tramp_node = _admit_specific_cat(house, tramp)
	var chill_node = _admit_specific_cat(house, chill)
	# Outside: [star, fat]; Inside: [tramp, chill]

	house._on_click_cat(tramp, tramp_node)
	assert_true(tramp.targeting_ability)
	house._on_click_cat(chill, chill_node)

	assert_true(tramp.ability_used, "Successful star swap consumes ability")
	assert_false(tramp.targeting_ability, "Targeting flag resets after swap")
	assert_true(star in house.cats_inside, "Star cat should be swapped inside")
	assert_false(star in house.cats_outside, "Swapped-in star cat must be removed from outside")
	assert_true(chill in house.cats_outside, "Swapped-out cat must be returned outside")
	assert_false(chill in house.cats_inside, "Swapped-out cat must leave house")
	assert_eq(house.cats_inside.size() + house.cats_outside.size(), 4, "Total deck count must be conserved")

	# Reset ability and try swapping a non-star when no star cats remain outside
	tramp.ability_used = false
	var tramp_sprite = house.cat_sprites[0]
	house._on_click_cat(tramp, tramp_sprite)
	house._on_click_cat(tramp, tramp_sprite)
	assert_false(tramp.ability_used, "Failed star swap must not consume ability")
	assert_false(tramp.targeting_ability, "Failed star swap must still clear targeting highlight")
	assert_false(house.targeting_ability)
	await free_node(house)

func test_kirby_cat_copies_active_ability_and_resets_on_cleanup() -> void:
	# 1. Kirby Cat is a 50-Pop ★ Star Cat; copying an active cat (Witch Cat) adopts BOTH its stats & ability while staying ★ Star
	var kirby = load_cat_copy("kirby_cat")
	assert_true(kirby.star, "Kirby Cat should be a ★ Star Cat")
	assert_eq(kirby.cost, 50, "Kirby Cat should cost 50 Popularity")
	var kirby2 = load_cat_copy("kirby_cat")
	var witch = load_cat_copy("witch_cat") # 0 Pop, -1 Cash, BUFF_CAT
	var chill = load_cat_copy("chill_cat")
	var deck: Array[Cat] = [kirby, kirby2, witch, chill]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	var kirby_node = _admit_specific_cat(house, kirby)
	var kirby2_node = _admit_specific_cat(house, kirby2)
	var witch_node = _admit_specific_cat(house, witch)
	var chill_node = _admit_specific_cat(house, chill)

	# Clicking Kirby on itself or another uncopied Kirby Cat should not copy or consume ability
	house._on_click_cat(kirby, kirby_node)
	assert_true(house.targeting_ability)
	house._on_click_cat(kirby, kirby_node)
	assert_eq(kirby.ability_type, Cat.AbilityType.COPY_CAT, "Kirby cannot copy itself")
	assert_false(kirby.ability_used)

	house._on_click_cat(kirby, kirby_node)
	house._on_click_cat(kirby2, kirby2_node)
	assert_eq(kirby.ability_type, Cat.AbilityType.COPY_CAT, "Kirby cannot copy another uncopied Kirby Cat")
	assert_false(kirby.ability_used)

	# Clicking Kirby on Witch Cat copies BOTH stats (0 Pop, -1 Cash) AND BUFF_CAT, ready to use, while keeping ★ Star status
	house._on_click_cat(kirby, kirby_node)
	house._on_click_cat(witch, witch_node)
	assert_eq(kirby.ability_type, Cat.AbilityType.BUFF_CAT, "Kirby should adopt Witch Cat's BUFF_CAT ability")
	assert_eq(kirby.popularity, 0, "Kirby should adopt Witch Cat's 0 popularity")
	assert_eq(kirby.cash, -1, "Kirby should adopt Witch Cat's -1 cash")
	assert_true(kirby.star, "Star Kirby should remain a ★ Star Cat even after copying a non-star cat")
	assert_false(kirby.ability_used, "Kirby should be ready to trigger the copied ability")

	# Use Kirby's copied BUFF_CAT on Chill Cat
	house._on_click_cat(kirby, kirby_node)
	house._on_click_cat(chill, chill_node)
	assert_eq(chill.popularity, 2, "Kirby's copied BUFF_CAT should buff Chill Cat")
	assert_true(kirby.ability_used)

	# Cleanup restores Kirby's original stats & COPY_CAT ability (and preserves ★ Star)
	kirby.clean_up()
	assert_eq(kirby.ability_type, Cat.AbilityType.COPY_CAT)
	assert_eq(kirby.name, "Kirby Cat")
	assert_eq(kirby.popularity, 1, "Cleanup restores Kirby Cat's base +1 popularity")
	assert_eq(kirby.cash, 0, "Cleanup restores Kirby Cat's base 0 cash")
	assert_true(kirby.star, "Cleanup preserves Kirby Cat's ★ Star status")
	await free_node(house)

	# 2. Copying a Star Cat (Cowboy Cat: ★ Star, 0 Pop, 0 Cash, FETCH) + passive CatJam synergy + Noise + Schrödinger + EXTRA
	var k_star = load_cat_copy("kirby_cat")
	var k_jam = load_cat_copy("kirby_cat")
	var k_love = load_cat_copy("kirby_cat")
	var cowboy = load_cat_copy("cowboy_cat") # ★ Star, FETCH
	var party = load_cat_copy("party_cat") # ★ Star, passive
	var catjam = load_cat_copy("catjam") # 1+ Pop (+1 per CatJam)
	var love = load_cat_copy("love_cat") # +3 Pop, EXTRA
	var extra_spare = load_cat_copy("fat_cat") # +1 Cash
	var deck2: Array[Cat] = [k_star, k_jam, k_love, cowboy, party, catjam, love, extra_spare]
	var h2 = _spawn_house(deck2, 8)
	await wait_frames(1)

	var ks_sp = _admit_specific_cat(h2, k_star)
	var kj_sp = _admit_specific_cat(h2, k_jam)
	var kl_sp = _admit_specific_cat(h2, k_love)
	var cb_sp = _admit_specific_cat(h2, cowboy)
	var pt_sp = _admit_specific_cat(h2, party)
	var cj_sp = _admit_specific_cat(h2, catjam)
	var lv_sp = _admit_specific_cat(h2, love)
	await wait_frames(3)
	# Put extra_spare back outside so Love copy can pull it
	h2.cats_inside.erase(extra_spare)
	var outside_for_love: Array[Cat] = [extra_spare]
	h2.cats_outside = outside_for_love
	h2.display_cats(h2.cats_inside)
	ks_sp = h2._find_sprite_for_cat(k_star)
	kj_sp = h2._find_sprite_for_cat(k_jam)
	kl_sp = h2._find_sprite_for_cat(k_love)
	cb_sp = h2._find_sprite_for_cat(cowboy)
	pt_sp = h2._find_sprite_for_cat(party)
	cj_sp = h2._find_sprite_for_cat(catjam)
	lv_sp = h2._find_sprite_for_cat(love)

	# Copy Party Cat (passive ★ Star Cat) -> becomes ★ Star, shows StarIcon, loses active blue ability
	h2._on_click_cat(k_star, ks_sp)
	h2._on_click_cat(party, pt_sp)
	assert_true(k_star.star, "Kirby copying Party Cat becomes a ★ Star Cat")
	assert_eq(k_star.popularity, 0)
	assert_eq(k_star.ability_type, Cat.AbilityType.NONE)
	assert_false(k_star.has_active_ability(), "Kirby copying a passive cat no longer has an active ability")
	assert_true(ks_sp.get_node("StarIcon").visible, "Copying a Star Cat shows StarIcon on Kirby")

	# Copy CatJam -> bidirectional CatJam synergy (both real CatJam and Kirby(CatJam) score 3 Pop each!)
	h2._on_click_cat(k_jam, kj_sp)
	h2._on_click_cat(catjam, cj_sp)
	assert_eq(k_jam.ability_type, Cat.AbilityType.SCORE_POP)
	assert_eq(catjam.get_popularity(h2.cats_inside, h2.cat_tower_size), 3, "Real CatJam counts Kirby(CatJam) for +1 Pop")
	assert_eq(k_jam.get_popularity(h2.cats_inside, h2.cat_tower_size), 3, "Kirby(CatJam) scores full CatJam synergy")

	# Copy Love Cat (+3 Pop, EXTRA) -> adopts +3 Pop and immediately draws & links extra_spare!
	var count_before_love = h2.cats_inside.size()
	h2._on_click_cat(k_love, kl_sp)
	h2._on_click_cat(love, lv_sp)
	assert_eq(k_love.popularity, 3, "Kirby copying Love Cat adopts +3 Pop")
	assert_eq(k_love.ability_type, Cat.AbilityType.EXTRA)
	await tree.create_timer(0.12).timeout
	assert_eq(h2.cats_inside.size(), count_before_love + 1, "Kirby copying Love Cat triggers EXTRA draw")

	# Copy Schrödinger's Cat preserves its current alive/dead state & stats
	var sch = load_cat_copy("shrodinger_cat")
	sch.set("alive", true)
	sch.trouble = 0
	var k_sch = load_cat_copy("kirby_cat")
	assert_true(k_sch.copy_from(sch))
	assert_eq(k_sch.get_popularity([], 5), 4, "Kirby copying alive Schrödinger gets +4 Pop")
	assert_eq(k_sch.get_cash([]), 0)
	assert_eq(k_sch.trouble, 0)
	k_sch.clean_up()
	sch.set("alive", false)
	sch.trouble = 1
	assert_true(k_sch.copy_from(sch))
	assert_eq(k_sch.get_popularity([], 5), 0)
	assert_eq(k_sch.get_cash([]), 4, "Kirby copying dead Schrödinger gets +4 Cash")
	assert_eq(k_sch.trouble, 1, "Kirby copying dead Schrödinger gets 1 Noise")

	# Prior permanent Witch buff on Kirby is preserved after copying and cleaning up
	var k_buff = load_cat_copy("kirby_cat")
	k_buff.popularity += 2 # buffed from 1 -> 3
	assert_true(k_buff.copy_from(party))
	assert_eq(k_buff.popularity, 0, "While transformed into Party Cat, Kirby adopts Party Cat's 0 Pop")
	k_buff.clean_up()
	assert_eq(k_buff.popularity, 3, "Cleanup restores Kirby's prior Witch buff (+3 Pop)")

	# Booting a transformed Kirby still resets it on end_day() via _clean_up_all_day_cats()
	h2.boot_cat(k_star)
	assert_true(k_star.star, "Booted Kirby stays transformed until end of day")
	h2.end_day()
	await tree.create_timer(0.12).timeout
	assert_true(k_star.star, "end_day cleans up even booted Kirby while preserving ★ Star status")
	assert_eq(k_star.name, "Kirby Cat")
	assert_eq(k_star.popularity, 1)
	assert_eq(k_jam.name, "Kirby Cat")
	assert_eq(k_jam.star, true)
	assert_eq(k_love.name, "Kirby Cat")
	assert_eq(k_love.star, true)
	await free_node(h2)

func test_copy_cat_copies_active_ability_only_and_keeps_own_stats() -> void:
	var cc = load_cat_copy("copy_cat")
	var cc2 = load_cat_copy("copy_cat")
	var witch = load_cat_copy("witch_cat") # 0 Pop, -1 Cash, BUFF_CAT
	var hero = load_cat_copy("hero_cat") # ★ Star, 0 Pop, 0 Cash, BOOT
	var chill = load_cat_copy("chill_cat") # Passive 1 Pop
	var deck: Array[Cat] = [cc, cc2, witch, hero, chill]
	var house = _spawn_house(deck, 6)
	await wait_frames(1)

	var cc_sp = _admit_specific_cat(house, cc)
	var cc2_sp = _admit_specific_cat(house, cc2)
	var witch_sp = _admit_specific_cat(house, witch)
	var hero_sp = _admit_specific_cat(house, hero)
	var chill_sp = _admit_specific_cat(house, chill)

	# CopyCat cannot copy passive cats, itself, or another uncopied CopyCat
	house._on_click_cat(cc, cc_sp)
	assert_true(house.targeting_ability)
	house._on_click_cat(chill, chill_sp)
	assert_eq(cc.ability_type, Cat.AbilityType.COPY_CAT, "CopyCat cannot copy passive Chill Cat")
	assert_false(cc.ability_used)

	house._on_click_cat(cc, cc_sp)
	house._on_click_cat(cc2, cc2_sp)
	assert_eq(cc.ability_type, Cat.AbilityType.COPY_CAT, "CopyCat cannot copy another uncopied CopyCat")
	assert_false(cc.ability_used)

	# Copying Witch Cat adopts BUFF_CAT ONLY — keeps CopyCat's 3 Pop, 0 Cash, non-star!
	house._on_click_cat(cc, cc_sp)
	house._on_click_cat(witch, witch_sp)
	assert_eq(cc.ability_type, Cat.AbilityType.BUFF_CAT, "CopyCat should copy Witch Cat's BUFF_CAT ability")
	assert_eq(cc.name, "CopyCat (Witch Cat)")
	assert_eq(cc.popularity, 3, "CopyCat must keep its own 3 Popularity")
	assert_eq(cc.cash, 0, "CopyCat must keep its own 0 Cash (not Witch's -1)")
	assert_false(cc.star, "CopyCat remains non-star")
	assert_false(cc.ability_used, "CopyCat can immediately trigger the copied ability")

	# Cast copied BUFF_CAT on itself (permanent +1 Pop -> 4 Pop)
	house._on_click_cat(cc, cc_sp)
	house._on_click_cat(cc, cc_sp)
	assert_eq(cc.popularity, 4, "Witch buff increases CopyCat popularity to 4")
	assert_true(cc.ability_used)

	# Second CopyCat copies Hero Cat (★ Star, 0 Pop, BOOT) -> gains BOOT, stays non-star with 3 Pop!
	house._on_click_cat(cc2, cc2_sp)
	house._on_click_cat(hero, hero_sp)
	assert_eq(cc2.ability_type, Cat.AbilityType.BOOT, "CopyCat should copy Hero Cat's BOOT ability")
	assert_eq(cc2.popularity, 3, "CopyCat keeps its own 3 Popularity when copying Hero Cat")
	assert_false(cc2.star, "CopyCat must NOT become a ★ Star Cat when copying Hero Cat")

	# End-of-day cleanup restores CopyCat's COPY_CAT ability while keeping permanent Witch buffs
	house.end_day()
	await tree.create_timer(0.12).timeout
	assert_eq(cc.ability_type, Cat.AbilityType.COPY_CAT)
	assert_eq(cc.name, "CopyCat")
	assert_eq(cc.popularity, 4, "Permanent Witch buff on CopyCat persists after end_day cleanup")
	assert_eq(cc2.ability_type, Cat.AbilityType.COPY_CAT)
	assert_eq(cc2.name, "CopyCat")
	assert_eq(cc2.popularity, 3)
	assert_false(cc2.star)
	await free_node(house)

	# 2. CopyCat can copy passive scoring (DJ Cat, CatJam), quiet (-1 Noise Headphone Cat), and noisy (+1 Noise Roomba Cat) while keeping its own 3 Pop / $0 base
	var cc_dj = load_cat_copy("copy_cat")
	var cc_roomba = load_cat_copy("copy_cat")
	var cc_hp = load_cat_copy("copy_cat")
	var dj = load_cat_copy("dj_cat") # 0 Pop, 0+ Cash (+2/noise)
	var roomba = load_cat_copy("troublemaker_cat") # 2 Pop, +1 Noise
	var hp = load_cat_copy("headphone_cat") # 2 Pop, -1 Noise
	var h2 = _spawn_house([cc_dj, cc_roomba, cc_hp, dj, roomba, hp], 7)
	await wait_frames(1)

	var cc_dj_sp = _admit_specific_cat(h2, cc_dj)
	var cc_roomba_sp = _admit_specific_cat(h2, cc_roomba)
	var cc_hp_sp = _admit_specific_cat(h2, cc_hp)
	var dj_sp = _admit_specific_cat(h2, dj)
	var roomba_sp = _admit_specific_cat(h2, roomba)
	var hp_sp = _admit_specific_cat(h2, hp)
	# Roomba (+1) + Headphone (-1) => net trouble 0, active positive noise = 1
	assert_eq(h2.trouble, 0)

	# CopyCat #1 copies DJ Cat -> keeps 3 Pop, gains +2 Cash per positive noise!
	h2._on_click_cat(cc_dj, cc_dj_sp)
	h2._on_click_cat(dj, dj_sp)
	assert_eq(cc_dj.name, "CopyCat (DJ Cat)")
	assert_eq(cc_dj.ability_type, Cat.AbilityType.SCORE_CASH)
	assert_eq(cc_dj.get_popularity(h2.cats_inside, h2.cat_tower_size), 3, "CopyCat (DJ Cat) keeps its own 3 Pop")
	assert_eq(cc_dj.get_cash(h2.cats_inside), 2, "CopyCat (DJ Cat) earns +$2 from Roomba's +1 Noise")
	assert_false(cc_dj.has_active_ability(), "Copied passive DJ ability no longer glows active")

	# CopyCat #2 copies Roomba Cat -> gains +1 Noise (keeps 3 Pop), boosting BOTH DJ Cat and CopyCat (DJ Cat) to +$4!
	h2._on_click_cat(cc_roomba, cc_roomba_sp)
	h2._on_click_cat(roomba, roomba_sp)
	assert_eq(cc_roomba.name, "CopyCat (Roomba Cat)")
	assert_eq(cc_roomba.trouble, 1, "CopyCat (Roomba Cat) copies +1 Noise")
	assert_eq(cc_roomba.get_popularity(h2.cats_inside, h2.cat_tower_size), 3, "CopyCat (Roomba Cat) keeps its own 3 Pop")
	assert_eq(h2.trouble, 1, "House noise rises from 0 to 1 after copying Roomba")
	assert_true(cc_roomba_sp.get_node("NoiseIcon").visible, "CopyCat (Roomba Cat) displays red Noise icon")
	assert_eq(dj.get_cash(h2.cats_inside), 4, "DJ Cat benefits from CopyCat (Roomba Cat)'s copied +1 Noise")
	assert_eq(cc_dj.get_cash(h2.cats_inside), 4, "CopyCat (DJ Cat) also scales to +$4 with 2 positive noise sources")

	# CopyCat #3 copies Headphone Cat -> gains -1 Noise (canceling net trouble 1 -> 0, keeping 3 Pop!)
	h2._on_click_cat(cc_hp, cc_hp_sp)
	h2._on_click_cat(hp, hp_sp)
	assert_eq(cc_hp.name, "CopyCat (Headphone Cat)")
	assert_eq(cc_hp.trouble, -1, "CopyCat (Headphone Cat) copies -1 Noise")
	assert_eq(cc_hp.get_popularity(h2.cats_inside, h2.cat_tower_size), 3, "CopyCat (Headphone Cat) keeps its own 3 Pop")
	assert_eq(h2.trouble, 0, "House noise drops 1 -> 0 after copying Headphone Cat")
	assert_true(cc_hp_sp.get_node("NoiseIcon2").visible, "CopyCat (Headphone Cat) displays green Quiet icon")

	h2.end_day()
	await tree.create_timer(0.14).timeout
	assert_eq(h2.total_cash, 8, "End-of-day scores $4 from DJ Cat + $4 from CopyCat (DJ Cat)")
	assert_eq(cc_dj.ability_type, Cat.AbilityType.COPY_CAT)
	assert_eq(cc_dj.trouble, 0)
	assert_eq(cc_roomba.ability_type, Cat.AbilityType.COPY_CAT)
	assert_eq(cc_roomba.trouble, 0, "CopyCat resets copied +1 Noise on cleanup")
	assert_eq(cc_hp.ability_type, Cat.AbilityType.COPY_CAT)
	assert_eq(cc_hp.trouble, 0, "CopyCat resets copied -1 Noise on cleanup")
	await free_node(h2)

	# 3. CopyCat copying CatJam (synergy!) & copying Roomba at 2 Noise triggers 3-Noise bust
	var cc_jam = load_cat_copy("copy_cat")
	var jam = load_cat_copy("catjam") # 1 base Pop + catjam count
	var cc_bust = load_cat_copy("copy_cat")
	var r_a = load_cat_copy("troublemaker_cat")
	var r_b = load_cat_copy("troublemaker_cat")
	var h3 = _spawn_house([cc_jam, jam, cc_bust, r_a, r_b], 6)
	await wait_frames(1)

	var cc_jam_sp = _admit_specific_cat(h3, cc_jam)
	var jam_sp = _admit_specific_cat(h3, jam)
	var cc_bust_sp = _admit_specific_cat(h3, cc_bust)
	var r_a_sp = _admit_specific_cat(h3, r_a)
	_admit_specific_cat(h3, r_b)
	assert_eq(h3.trouble, 2)

	h3._on_click_cat(cc_jam, cc_jam_sp)
	h3._on_click_cat(jam, jam_sp)
	assert_eq(jam.get_popularity(h3.cats_inside, h3.cat_tower_size), 3, "CatJam counts CopyCat (CatJam) for synergy (1 + 2 = 3)")
	assert_eq(cc_jam.get_popularity(h3.cats_inside, h3.cat_tower_size), 5, "CopyCat (CatJam) scores its own 3 Pop + 2 CatJams = 5")

	h3._on_click_cat(cc_bust, cc_bust_sp)
	h3._on_click_cat(r_a, r_a_sp)
	assert_eq(h3.trouble, 3)
	assert_true(h3.day_over, "Copying Roomba's +1 Noise at 2 Noise must trigger 3-Noise bust")
	await free_node(h3)

func test_teleport_locks_input_and_moves_all_cats_outside() -> void:
	var spock = load_cat_copy("spock_cat")
	var chill = load_cat_copy("chill_cat")
	var fat = load_cat_copy("fat_cat")
	var deck: Array[Cat] = [spock, chill, fat]
	var house = _spawn_house(deck, 5)
	house.teleport_duration = 0.1
	await wait_frames(1)

	var spock_node = _admit_specific_cat(house, spock)
	_admit_specific_cat(house, chill)

	house._on_click_cat(spock, spock_node)
	# Immediately during the teleport animation:
	assert_true(spock.ability_used, "Teleport must mark ability_used before await completes")
	assert_true(house.teleporting, "Teleport must lock teleporting state during animation")
	assert_false(house.door_can_be_opened, "Door must be locked while teleporting")
	assert_null(house.open_door(), "open_door must not admit cats mid-teleport")

	await tree.create_timer(0.16).timeout
	assert_false(house.teleporting, "Teleport lock clears after animation finishes")
	assert_true(house.door_can_be_opened, "Door unlocks after teleport finishes")
	assert_eq(house.cats_inside.size(), 0, "All cats should be moved outside")
	assert_eq(house.cats_outside.size(), 3, "All 3 cats should be outside after teleport")
	assert_eq(house.cat_sprites.size(), 0, "House cat sprites cleared after teleport")
	await free_node(house)

func test_scoring_caps_popularity_and_cash() -> void:
	var fortune = load_cat_copy("fortune_cat") # +3 cash
	var box = load_cat_copy("box_cat") # +3 pop
	var spare = load_cat_copy("chill_cat")
	var deck: Array[Cat] = [fortune, box, spare]
	var house = _spawn_house(deck, 5, 64, 29)
	await wait_frames(1)

	for c in [fortune, box]:
		_admit_specific_cat(house, c)

	await house.score_cats()
	assert_eq(house.total_pop, 65, "Popularity should cap at 65")
	assert_eq(house.total_cash, 30, "Cash should cap at 30")
	await free_node(house)

func test_win_game_triggers_with_four_star_cats() -> void:
	var s1 = load_cat_copy("party_cat")
	var s2 = load_cat_copy("box_cat")
	var s3 = load_cat_copy("ghostbuster_cat")
	var s4 = load_cat_copy("astronaut_cat")
	var spare = load_cat_copy("chill_cat")
	var stars: Array[Cat] = [s1, s2, s3, s4, spare]
	var house = _spawn_house(stars, 5)
	await wait_frames(1)

	for c in [s1, s2, s3, s4]:
		_admit_specific_cat(house, c)

	var won := [false]
	house.win_game.connect(func(): won[0] = true)
	await house.end_day()
	assert_true(won[0], "4 star cats inside should emit win_game")
	await free_node(house)

func test_end_day_ignores_duplicate_calls_and_blocks_door() -> void:
	var chill = load_cat_copy("chill_cat")
	var fat = load_cat_copy("fat_cat")
	var deck: Array[Cat] = [chill, fat]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	_admit_specific_cat(house, chill)
	var ended_count := [0]
	var failed_flags: Array[bool] = []
	house.scene_ended.connect(func(failed: bool):
		ended_count[0] += 1
		failed_flags.append(failed)
	)

	# Fire end_day twice rapidly (simulating pressing Enter + clicking End Day while scoring)
	house.end_day()
	house.end_day()
	assert_null(house.open_door(), "Door must not open while end_day scoring is in progress")
	assert_true(house.get_node("EndDayButton").disabled, "EndDayButton disables on end_day")

	await tree.create_timer(0.2).timeout
	assert_eq(ended_count[0], 1, "scene_ended must fire exactly once despite duplicate end_day calls")
	assert_eq(failed_flags, [false])
	await free_node(house)

func test_settings_audio_mute_controls() -> void:
	var deck: Array[Cat] = [load_cat_copy("chill_cat")]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	assert_null(house.get_node_or_null("Settings/FastAnimationsToggle"), "FastAnimationsToggle should be removed from Settings")
	var mute_btn: Button = house.get_node_or_null("Settings/MuteButton")
	assert_not_null(mute_btn, "MuteButton should exist in Settings")

	mute_btn.button_pressed = true
	assert_true(AudioServer.is_bus_mute(0), "MuteButton should mute Master audio bus")
	mute_btn.button_pressed = false
	assert_false(AudioServer.is_bus_mute(0), "Unmuting should restore Master audio bus")
	await free_node(house)

func test_overflow_collapse_when_extra_exceeds_tower() -> void:
	var king = load_cat_copy("king_cat") # EXTRA_2
	var c1 = load_cat_copy("chill_cat")
	var c2 = load_cat_copy("chill_cat")
	var deck: Array[Cat] = [king, c1, c2]
	var house = _spawn_house(deck, 2)
	await wait_frames(1)

	house.next_cat = king
	house.cats_outside.erase(king)
	house.open_door()
	house.update_stats()

	assert_true(house.house_full, "King Cat with 2 outside cats and 1 free slot should overflow tower")
	assert_true(house.day_over, "Overflow should end the day as a loss")
	assert_true(house.get_node("OverflowLabel").visible, "OverflowLabel should show on collapse")
	assert_eq(house.get_node("CatTower/Pivot/Top").get_child_count(), 1, "Overflowing cat should attach to CatTower/Pivot/Top")
	await tree.create_timer(0.1).timeout
	assert_true(house.get_node("CatTower/Pivot").rotation_degrees > 0.0, "CatTower pivot should rotate during collapse")
	await free_node(house)

func test_extra_cat_blocks_next_button_and_overflows_on_chain_or_full_tower() -> void:
	# 1. NextCatButton is disabled and ignores clicks during Alien Cat's extra_cat delay (preventing double-draws or skipped overflow at N-1)
	var c1 = load_cat_copy("chill_cat")
	var alien = load_cat_copy("alien_cat")
	var c2 = load_cat_copy("chill_cat")
	var c3 = load_cat_copy("fat_cat")
	var h1 = _spawn_house([c1, alien, c2, c3], 3)
	h1.score_animation_delay = 0.08
	await wait_frames(1)

	var btn1: Button = h1.get_node("NextCatButton")
	_admit_specific_cat(h1, c1) # 1/3
	_admit_specific_cat(h1, alien) # 2/3 -> schedules extra_cat(1)
	assert_false(h1.can_open_door(), "can_open_door must be false while extra_cat chain is active")
	assert_true(btn1.disabled, "NextCatButton must disable while extra_cat chain is active")
	h1._on_next_cat_button_pressed()
	assert_eq(h1.cats_inside.size(), 2, "Clicking NextCatButton during extra_cat delay must not admit an extra manual cat")

	await tree.create_timer(0.14).timeout
	assert_eq(h1.cats_inside.size(), 3, "Alien Cat pulls the 3rd cat cleanly after its delay")
	assert_false(h1.house_full, "Alien Cat at slot N-1 with 1 pull should fit without collapsing")
	await free_node(h1)

	# 2. Chained King Cat (at N-2) -> Alien Cat (at N-1) with 2 more cats outside must collapse the tower instead of silently fizzling
	var king = load_cat_copy("king_cat") # EXTRA_2
	var alien2 = load_cat_copy("alien_cat") # EXTRA
	var f1 = load_cat_copy("chill_cat")
	var f2 = load_cat_copy("fat_cat")
	var h2 = _spawn_house([king, alien2, f1, f2], 3)
	h2.score_animation_delay = 0.05
	await wait_frames(1)

	# Force King Cat to enter at 1/3 (fits 2 pulls), then force its first pull to be Alien Cat (2/3)
	_admit_specific_cat(h2, king)
	h2.next_cat = alien2
	h2.cats_outside.erase(alien2)
	await tree.create_timer(0.20).timeout
	assert_true(h2.house_full, "Chained King Cat -> Alien Cat exceeding tower slots must collapse tower")
	assert_true(h2.day_over, "Chained overflow must end the day as a loss")
	await free_node(h2)

	# 3. Alien Cat at slot N/N with 0 cats left outside must NOT collapse the tower
	var k_fill = load_cat_copy("chill_cat")
	var alien_last = load_cat_copy("alien_cat")
	var h3 = _spawn_house([k_fill, alien_last], 2)
	h3.score_animation_delay = 0.05
	await wait_frames(1)
	_admit_specific_cat(h3, k_fill) # 1/2
	_admit_specific_cat(h3, alien_last) # 2/2 with 0 outside
	await tree.create_timer(0.10).timeout
	assert_false(h3.house_full, "Alien Cat on last slot with 0 cats outside must not collapse tower")
	assert_false(h3.day_over)
	await free_node(h3)

func test_next_cat_button_disabled_and_greyed_out_when_no_more_cats() -> void:
	# Case 1: Deck runs out even when tower still has empty slots (and peeked last cat stays enabled until admitted/kicked)
	var peek_cat = load_cat_copy("amogus_cat")
	var last_cat = load_cat_copy("chill_cat")
	var deck: Array[Cat] = [peek_cat, last_cat]
	var house = _spawn_house(deck, 5)
	await wait_frames(1)

	var btn: Button = house.get_node("NextCatButton")
	assert_false(btn.disabled, "NextCatButton starts enabled when cats are outside")
	assert_eq(btn.text, "Next Cat (2)")
	assert_eq(btn.mouse_default_cursor_shape, Control.CURSOR_POINTING_HAND)

	var peek_node = _admit_specific_cat(house, peek_cat)
	assert_false(btn.disabled, "NextCatButton stays enabled while 1 cat remains outside")
	assert_eq(btn.text, "Next Cat (1)")

	# Peek at the very last cat: cats_outside is empty, but next_cat is waiting at the door
	house._on_click_cat(peek_cat, peek_node)
	assert_eq(house.cats_outside.size(), 0)
	assert_eq(house.next_cat, last_cat)
	assert_false(btn.disabled, "NextCatButton stays enabled when a peeked last cat is waiting at the door")
	assert_false(btn.visible, "Duplicate NextCatButton hides while PeekCard is active")
	assert_eq(btn.text, "Admit Cat", "NextCatButton reads Admit Cat while peeking")
	assert_true(house.get_node("Door/PeekCard").visible, "PeekCard frames the peeked cat at the door")
	assert_true(house.get_node("Door/PeekCard/AdmitButton").visible, "PeekCard shows unified Admit button")
	assert_false(house.door_cat.get_node("PopPill").visible, "PeekCard hides floating side pills on door sprite")
	await wait_frames(1)
	var peek_card: Control = house.get_node("Door/PeekCard")
	var peek_well: Control = house.get_node("Door/PeekCard/PeekWell")
	var admit_btn: Button = house.get_node("Door/PeekCard/AdmitButton")
	var kick_btn: Button = house.get_node("Door/DoorButton")
	assert_true(kick_btn.visible, "PeekCard shows Kick button")
	# Even mid-pop-in tween, Admit and Kick scale in lockstep around the same center
	assert_true(absf(admit_btn.global_position.y - kick_btn.global_position.y) < 0.5, "Admit and Kick buttons stay Y-locked even during pop-in animation")
	# Wait for 0.16s pop-in tween to settle to scale=1.0, then verify exact pixel-flush geometry
	await tree.create_timer(0.22).timeout
	await wait_frames(1)
	assert_true(absf(admit_btn.global_position.y - kick_btn.global_position.y) < 0.5, "Admit and Kick buttons share identical Y baseline")
	assert_true(absf(admit_btn.size.y - kick_btn.size.y) < 0.5, "Admit and Kick buttons have identical height")
	assert_true(absf(admit_btn.global_position.x - peek_well.global_position.x) < 0.5, "Admit button aligns flush with PeekWell left edge")
	assert_true(absf((kick_btn.global_position.x + kick_btn.size.x) - (peek_well.global_position.x + peek_well.size.x)) < 0.5, "Kick button aligns flush with PeekWell right edge")
	assert_true(kick_btn.global_position.x - (admit_btn.global_position.x + admit_btn.size.x) >= 12.0, "Admit and Kick buttons keep clean horizontal gap")
	assert_true((peek_card.global_position.y + peek_card.size.y) - (admit_btn.global_position.y + admit_btn.size.y) >= 14.0, "Admit button keeps >= 14px bottom padding inside PeekCard")
	assert_true((peek_card.global_position.y + peek_card.size.y) - (kick_btn.global_position.y + kick_btn.size.y) >= 14.0, "Kick button keeps >= 14px bottom padding inside PeekCard")
	assert_eq(admit_btn.alignment, HORIZONTAL_ALIGNMENT_CENTER, "Admit button centers its label")
	assert_eq(kick_btn.alignment, HORIZONTAL_ALIGNMENT_CENTER, "Kick button centers its label")

	# Admit the peeked last cat -> now no cats left to let in despite empty tower slots
	house.open_door()
	assert_true(btn.visible, "NextCatButton reappears after PeekCard closes")
	assert_true(btn.disabled, "NextCatButton disables when no cats remain outside even if tower has space")
	assert_eq(btn.text, "No Cats Left")
	assert_false(house.get_node("Door/PeekCard").visible, "PeekCard hides after admitting peeked cat")
	assert_eq(btn.mouse_default_cursor_shape, Control.CURSOR_ARROW)
	await free_node(house)

	# Case 2: Kicking a peeked last cat also disables and greys out NextCatButton
	var peek2 = load_cat_copy("amogus_cat")
	var last2 = load_cat_copy("fat_cat")
	var house2 = _spawn_house([peek2, last2], 5)
	await wait_frames(1)
	var btn2: Button = house2.get_node("NextCatButton")
	var peek2_node = _admit_specific_cat(house2, peek2)
	house2._on_click_cat(peek2, peek2_node)
	assert_false(btn2.disabled)
	house2._on_door_button_pressed()
	assert_true(btn2.disabled, "Kicking the last cat outside must disable NextCatButton")
	assert_false(house2.get_node("Door/PeekCard").visible)
	assert_eq(btn2.mouse_default_cursor_shape, Control.CURSOR_ARROW)
	await free_node(house2)

	# Case 3: Tower full disables & greys out; booting a cat re-enables when cats are still outside
	var police = load_cat_copy("police_cat")
	var spare = load_cat_copy("chill_cat")
	var house3 = _spawn_house([police, spare], 1)
	await wait_frames(1)
	var btn3: Button = house3.get_node("NextCatButton")
	var police_node = _admit_specific_cat(house3, police)
	assert_true(btn3.disabled, "Full tower disables NextCatButton")
	assert_eq(btn3.mouse_default_cursor_shape, Control.CURSOR_ARROW)

	house3._on_click_cat(police, police_node)
	house3._on_click_cat(police, police_node)
	assert_false(btn3.disabled, "Booting a cat frees a slot and re-enables NextCatButton")
	assert_eq(btn3.mouse_default_cursor_shape, Control.CURSOR_POINTING_HAND)
	await free_node(house3)

	# Case 4: Teleport disables during animation, then re-enables once cats return outside
	var spock = load_cat_copy("spock_cat")
	var house4 = _spawn_house([spock], 5)
	house4.teleport_duration = 0.08
	await wait_frames(1)
	var btn4: Button = house4.get_node("NextCatButton")
	var spock_node = _admit_specific_cat(house4, spock)
	assert_true(btn4.disabled, "No cats left after admitting only cat")
	house4._on_click_cat(spock, spock_node)
	assert_true(btn4.disabled, "NextCatButton stays disabled during teleport animation")
	await tree.create_timer(0.14).timeout
	assert_false(btn4.disabled, "NextCatButton re-enables after teleport returns cats outside")
	assert_eq(btn4.text, "Next Cat (1)")
	await free_node(house4)

func test_love_cat_and_themed_link_effects() -> void:
	# Theme mapping for all 4 extra/score-next cats
	var love = load_cat_copy("love_cat")
	var alien = load_cat_copy("alien_cat")
	var king = load_cat_copy("king_cat")
	var bug = load_cat_copy("bug_catcher")
	assert_eq(CatLinkEffect.style_for_cat(love), CatLinkEffect.LinkStyle.LOVE)
	assert_eq(CatLinkEffect.style_for_cat(alien), CatLinkEffect.LinkStyle.ALIEN)
	assert_eq(CatLinkEffect.style_for_cat(king), CatLinkEffect.LinkStyle.KING)
	assert_eq(CatLinkEffect.style_for_cat(bug), CatLinkEffect.LinkStyle.BUG_CATCHER)

	# Love Cat admits next cat, spawns red heart ribbon, plays arrival chime, scores cat, and cleans up
	var chill = load_cat_copy("chill_cat") # +1 pop
	var house = _spawn_house([love, chill], 5)
	await wait_frames(1)

	_admit_specific_cat(house, love)
	# Wait for extra_cat delay (0.05s in test) so chill enters and link spawns
	await tree.create_timer(0.08).timeout
	assert_true(chill in house.cats_inside, "Love Cat should pull Chill Cat into the house")
	var active_fx = tree.get_nodes_in_group("cat_link_effects")
	assert_eq(active_fx.size(), 1, "Love Cat should spawn a CatLinkEffect connecting the two cats")
	assert_eq(active_fx[0].style, CatLinkEffect.LinkStyle.LOVE, "Love Cat link should use LOVE heart style")

	# Wait for ribbon arrival + score_lead + scoring
	await tree.create_timer(0.14).timeout
	assert_eq(house.total_pop, 1, "Love Cat should score the pulled Chill Cat")
	assert_true(active_fx[0]._arrived_emitted, "Link effect should emit arrived on reaching target cat")

	# Wait for ribbon fade + burst particles to finish and auto-free
	await tree.create_timer(0.85).timeout
	assert_eq(tree.get_nodes_in_group("cat_link_effects").size(), 0, "Link effect should queue_free after finishing")
	await free_node(house)

	# 0-stat cat (Party Cat) still spawns the Love Cat link effect and bursts cleanly
	var love2 = load_cat_copy("love_cat")
	var party = load_cat_copy("party_cat") # 0 pop, 0 cash
	var house2 = _spawn_house([love2, party], 5)
	await wait_frames(1)
	_admit_specific_cat(house2, love2)
	await tree.create_timer(0.08).timeout
	assert_true(party in house2.cats_inside, "Love Cat pulls 0-stat Party Cat inside")
	assert_eq(tree.get_nodes_in_group("cat_link_effects").size(), 1, "Link effect still plays for 0-stat pulled cats")
	await free_node(house2)

func test_witch_photographer_and_coffee_custom_animations() -> void:
	# 1. Witch Cat spell bolt on another cat + self-cast spiral
	var witch = load_cat_copy("witch_cat")
	var chill = load_cat_copy("chill_cat")
	var h1 = _spawn_house([witch, chill], 5)
	await wait_frames(1)
	var witch_node = _admit_specific_cat(h1, witch)
	var chill_node = _admit_specific_cat(h1, chill)
	h1._on_click_cat(witch, witch_node)
	h1._on_click_cat(chill, chill_node)
	var witch_fx = tree.get_nodes_in_group("cat_ability_effects")
	assert_eq(witch_fx.size(), 1, "Witch Cat spawns a WITCH_SPELL effect")
	assert_eq(witch_fx[0].kind, CatAbilityEffects.EffectKind.WITCH_SPELL)
	assert_false(witch_fx[0].is_self_cast)
	await tree.create_timer(0.10).timeout
	assert_true(witch_fx[0]._impact_emitted, "Witch spell impacts target cat")
	assert_not_null(witch_fx[0]._float_label, "Witch spell spawns +1 Pop float label on impact")

	# Self-cast test
	witch.ability_used = false
	h1._on_click_cat(witch, witch_node)
	h1._on_click_cat(witch, witch_node)
	var self_fx = tree.get_nodes_in_group("cat_ability_effects")
	assert_true(self_fx[self_fx.size() - 1].is_self_cast, "Self-casting Witch Cat flags spiral self-cast")
	await free_node(h1)

	# 2. Photographer Cat viewfinder + flash + Polaroid snapshot capturing target texture
	var photo = load_cat_copy("photographer_cat")
	var chef = load_cat_copy("chef_cat")
	var h2 = _spawn_house([photo, chef], 5, 10, 10)
	await wait_frames(1)
	var photo_node = _admit_specific_cat(h2, photo)
	var chef_node = _admit_specific_cat(h2, chef)
	h2._on_click_cat(photo, photo_node)
	h2._on_click_cat(chef, chef_node)
	var photo_fx = tree.get_nodes_in_group("cat_ability_effects")
	assert_eq(photo_fx.size(), 1, "Photographer Cat spawns a PHOTO_FLASH effect")
	assert_eq(photo_fx[0].kind, CatAbilityEffects.EffectKind.PHOTO_FLASH)
	assert_not_null(photo_fx[0].polaroid_texture, "Polaroid effect captures target cat sprite frame")
	assert_true(photo_fx[0].has_polaroid_scores, "Polaroid displays scored popularity and cash")
	assert_eq(photo_fx[0].polaroid_pop, 4, "Polaroid captures Chef Cat's +4 popularity")
	assert_eq(photo_fx[0].polaroid_cash, -1, "Polaroid captures Chef Cat's -1 cash")
	var both_parts = CatAbilityEffects.format_polaroid_score_parts(3, 2)
	assert_eq(both_parts.size(), 2, "Positive pop & cash format into two Polaroid parts")
	assert_eq(both_parts[0]["text"], "+3")
	assert_eq(both_parts[0]["kind"], "pop")
	assert_eq(both_parts[1]["text"], "+2")
	assert_eq(both_parts[1]["kind"], "cash")
	var chef_parts = CatAbilityEffects.format_polaroid_score_parts(4, -1)
	assert_eq(chef_parts[0]["text"], "+4")
	assert_eq(chef_parts[1]["text"], "-1")
	var pop_only = CatAbilityEffects.format_polaroid_score_parts(3, 0)
	assert_eq(pop_only.size(), 1, "Zero cash omits green label on Polaroid")
	assert_eq(pop_only[0]["text"], "+3")
	var cash_only = CatAbilityEffects.format_polaroid_score_parts(0, 3)
	assert_eq(cash_only.size(), 1, "Zero pop omits yellow label on Polaroid")
	assert_eq(cash_only[0]["text"], "+3")
	assert_eq(cash_only[0]["kind"], "cash")
	var zero_parts = CatAbilityEffects.format_polaroid_score_parts(0, 0)
	assert_eq(zero_parts.size(), 2, "0/0 cat displays 0 pop and 0 cash on Polaroid")
	assert_eq(zero_parts[0]["text"], "0")
	assert_eq(zero_parts[1]["text"], "0")
	await tree.create_timer(0.18).timeout
	assert_eq(h2.total_pop, 14, "Photographer scores Chef Cat on flash impact")
	assert_eq(h2.total_cash, 9)
	await free_node(h2)

	# 3. Barista Cat tosses flying mugs ONLY to spent active cats + always puffs steam on Barista Cat
	var coffee = load_cat_copy("coffee_cat")
	var spent_police = load_cat_copy("police_cat")
	var ready_sus = load_cat_copy("amogus_cat")
	var passive_chill = load_cat_copy("chill_cat")
	var h3 = _spawn_house([coffee, spent_police, ready_sus, passive_chill], 5)
	await wait_frames(1)
	var coffee_node = _admit_specific_cat(h3, coffee)
	_admit_specific_cat(h3, spent_police)
	_admit_specific_cat(h3, ready_sus)
	_admit_specific_cat(h3, passive_chill)
	spent_police.ability_used = true
	ready_sus.ability_used = false

	h3._on_click_cat(coffee, coffee_node)
	var coffee_fx = tree.get_nodes_in_group("cat_ability_effects")
	var steam_count = 0
	var cup_count = 0
	for fx in coffee_fx:
		if fx.kind == CatAbilityEffects.EffectKind.COFFEE_STEAM:
			steam_count += 1
		elif fx.kind == CatAbilityEffects.EffectKind.COFFEE_CUP:
			cup_count += 1
	assert_eq(steam_count, 1, "Barista Cat always emits a warm steam puff")
	assert_eq(cup_count, 1, "Barista Cat tosses flying mug ONLY to spent active cat (not ready or passive cats)")
	assert_false(spent_police.ability_used, "Spent Police Cat is refreshed")
	await free_node(h3)

func test_extra_active_cat_animations() -> void:
	# 1. Boot per-cat themes (Police, Knife, Hero) + ghost texture capture
	var police = load_cat_copy("police_cat")
	var knife = load_cat_copy("knife_cat")
	var hero = load_cat_copy("hero_cat")
	var target1 = load_cat_copy("chill_cat")
	var target2 = load_cat_copy("fat_cat")
	var target3 = load_cat_copy("chef_cat")
	var h1 = _spawn_house([police, knife, hero, target1, target2, target3], 6)
	await wait_frames(1)
	var p_sp = _admit_specific_cat(h1, police)
	var k_sp = _admit_specific_cat(h1, knife)
	var hr_sp = _admit_specific_cat(h1, hero)
	var t1_sp = _admit_specific_cat(h1, target1)
	_admit_specific_cat(h1, target2)
	_admit_specific_cat(h1, target3)

	h1._on_click_cat(police, p_sp)
	h1._on_click_cat(target1, t1_sp)
	var boot_fx = tree.get_nodes_in_group("cat_extra_effects")
	assert_eq(boot_fx.size(), 1, "Police boot spawns 1 effect")
	assert_eq(boot_fx[0].kind, CatExtraEffects.EffectKind.BOOT_POLICE, "Police uses siren boot theme")
	assert_not_null(boot_fx[0].ghost_texture, "Boot captures booted cat ghost texture")
	boot_fx[0].queue_free()
	await wait_frames(1)

	k_sp = h1._find_sprite_for_cat(knife)
	var t2_sp = h1._find_sprite_for_cat(target2)
	h1._on_click_cat(knife, k_sp)
	h1._on_click_cat(target2, t2_sp)
	boot_fx = tree.get_nodes_in_group("cat_extra_effects")
	assert_eq(boot_fx[0].kind, CatExtraEffects.EffectKind.BOOT_KNIFE, "Knife uses slash boot theme")
	boot_fx[0].queue_free()
	await wait_frames(1)

	hr_sp = h1._find_sprite_for_cat(hero)
	var t3_sp = h1._find_sprite_for_cat(target3)
	h1._on_click_cat(hero, hr_sp)
	h1._on_click_cat(target3, t3_sp)
	boot_fx = tree.get_nodes_in_group("cat_extra_effects")
	assert_eq(boot_fx[0].kind, CatExtraEffects.EffectKind.BOOT_HERO, "Hero uses golden uppercut theme")
	await free_node(h1)

	# 2. Kirby Inhale + inherits copied Knife Boot flavor
	var kirby = load_cat_copy("kirby_cat")
	var k_src = load_cat_copy("knife_cat")
	var victim = load_cat_copy("chill_cat")
	var h2 = _spawn_house([kirby, k_src, victim], 5)
	await wait_frames(1)
	var kirby_sp = _admit_specific_cat(h2, kirby)
	var ksrc_sp = _admit_specific_cat(h2, k_src)
	var vic_sp = _admit_specific_cat(h2, victim)
	h2._on_click_cat(kirby, kirby_sp)
	h2._on_click_cat(k_src, ksrc_sp)
	var kirby_fx = tree.get_nodes_in_group("cat_extra_effects")
	assert_eq(kirby_fx.size(), 1, "Kirby copy spawns KIRBY_INHALE effect")
	assert_eq(kirby_fx[0].kind, CatExtraEffects.EffectKind.KIRBY_INHALE)
	assert_false(kirby_sp.is_ditto_transformed(), "Kirby Cat keeps inhale style (not Ditto transform)")
	assert_eq(CatExtraEffects.boot_kind_for_cat(kirby), CatExtraEffects.EffectKind.BOOT_KNIFE,
		"Kirby inherits Knife boot animation theme when copying Knife Cat")
	await free_node(h2)

	# 2b. CopyCat Ditto Transform: spawns DITTO_TRANSFORM (no inhale), morphs into Ditto-colored target sprite
	var ditto_cc = load_cat_copy("copy_cat")
	var ditto_tgt = load_cat_copy("knife_cat")
	var ditto_cc2 = load_cat_copy("copy_cat")
	var stretch_tgt = load_cat_copy("stretch_cat")
	var h2b = _spawn_house([ditto_cc, ditto_tgt, ditto_cc2, stretch_tgt], 5)
	await wait_frames(1)
	var cc_sp = _admit_specific_cat(h2b, ditto_cc)
	var tgt_sp = _admit_specific_cat(h2b, ditto_tgt)
	var cc2_sp = _admit_specific_cat(h2b, ditto_cc2)
	var stretch_sp = _admit_specific_cat(h2b, stretch_tgt)
	var orig_tex: Texture2D = cc_sp.get_current_frame_texture()
	h2b._on_click_cat(ditto_cc, cc_sp)
	h2b._on_click_cat(ditto_tgt, tgt_sp)
	var ditto_fx = tree.get_nodes_in_group("cat_extra_effects")
	assert_eq(ditto_fx.size(), 1, "CopyCat spawns DITTO_TRANSFORM effect instead of KIRBY_INHALE")
	assert_eq(ditto_fx[0].kind, CatExtraEffects.EffectKind.DITTO_TRANSFORM)
	assert_true(cc_sp.is_ditto_transformed(), "CopyCat sprite enters Ditto-transformed state")
	# Wait for 0.28s morph swap to complete (or apply directly + verify shader state)
	await tree.create_timer(0.38).timeout
	await wait_frames(2)
	assert_true(is_equal_approx(cc_sp.get_ditto_amount(), 1.0), "CopyCat sets ditto_amount = 1.0 after morph")
	assert_true(cc_sp.get_current_frame_texture() != orig_tex, "CopyCat swaps its AnimatedSprite to the copied cat's sprite")
	var morphed_sprite = cc_sp.get_node("AnimatedSprite")
	assert_true(morphed_sprite.material is ShaderMaterial, "Ditto-colored CopyCat keeps ShaderMaterial attached")
	assert_true(is_equal_approx(float(morphed_sprite.material.get_shader_parameter("ditto_amount")), 1.0),
		"OutlineShader receives ditto_amount = 1.0")
	# Even after the lavender morph flash finishes and active ability is spent (no outline), Ditto recolor shader stays active!
	ditto_cc.ability_used = true
	await tree.create_timer(0.48).timeout
	await wait_frames(2)
	cc_sp.refresh_display()
	assert_true(morphed_sprite.material is ShaderMaterial, "Ditto shader persists after outline clears")
	assert_true(is_equal_approx(float(morphed_sprite.material.get_shader_parameter("ditto_amount")), 1.0),
		"Ditto shader stays at 1.0 with outline_width = 0")
	assert_true(is_equal_approx(float(morphed_sprite.material.get_shader_parameter("outline_width")), 0.0),
		"Cleared outline sets outline_width to 0 while keeping Ditto shader")

	# Multi-part sprite (StretchCat) also gets Ditto-colored across all child AnimatedSprite2Ds
	h2b._on_click_cat(ditto_cc2, cc2_sp)
	h2b._on_click_cat(stretch_tgt, stretch_sp)
	await tree.create_timer(0.38).timeout
	await wait_frames(2)
	var stretch_parts = cc2_sp._get_animated_sprites()
	assert_eq(stretch_parts.size(), 3, "CopyCat copying Stretch Cat mounts all 3 animated parts")
	for part_sp in stretch_parts:
		assert_true(part_sp.material is ShaderMaterial)
		assert_true(is_equal_approx(float(part_sp.material.get_shader_parameter("ditto_amount")), 1.0),
			"Every Stretch Cat part receives Ditto recolor shader")
	await free_node(h2b)

	# 3. Trampoline Star Swap
	var tramp = load_cat_copy("trampoline_cat")
	var chill = load_cat_copy("chill_cat")
	var star = load_cat_copy("party_cat")
	var h3 = _spawn_house([tramp, chill, star], 5)
	await wait_frames(1)
	var tramp_sp = _admit_specific_cat(h3, tramp)
	var chill_sp = _admit_specific_cat(h3, chill)
	h3._on_click_cat(tramp, tramp_sp)
	h3._on_click_cat(chill, chill_sp)
	var tramp_fx = tree.get_nodes_in_group("cat_extra_effects")
	assert_eq(tramp_fx.size(), 1, "Trampoline spawns TRAMPOLINE_SWAP effect")
	assert_eq(tramp_fx[0].kind, CatExtraEffects.EffectKind.TRAMPOLINE_SWAP)
	assert_true(tramp_fx[0].swap_to_star, "Swapping non-star to Star Cat flags star burst")
	assert_not_null(tramp_fx[0].ghost_texture, "Trampoline captures swapped-out ghost texture")
	await free_node(h3)

	# 4. Librarian Silence Wave + Quiet Cat Hush Ring (only when noise > 0)
	var lib = load_cat_copy("therapist_cat")
	var bongo = load_cat_copy("bongo_cat")
	var roomba = load_cat_copy("troublemaker_cat")
	var quiet1 = load_cat_copy("quiet_cat")
	var quiet2 = load_cat_copy("quiet_cat")
	var h4 = _spawn_house([lib, bongo, roomba, quiet1, quiet2], 6)
	await wait_frames(1)
	# First quiet cat enters when noise == 0 -> NO hush ring
	_admit_specific_cat(h4, quiet1)
	assert_eq(tree.get_nodes_in_group("cat_extra_effects").size(), 0,
		"Quiet cat does not spawn hush ring when active noise is 0")
	_admit_specific_cat(h4, bongo)
	_admit_specific_cat(h4, roomba)
	# Second quiet cat enters while active noise > 0 -> DOES spawn hush ring
	_admit_specific_cat(h4, quiet2)
	var hush_fx = tree.get_nodes_in_group("cat_extra_effects")
	assert_eq(hush_fx.size(), 1, "Quiet cat emits HUSH_RING when active noise is present")
	assert_eq(hush_fx[0].kind, CatExtraEffects.EffectKind.HUSH_RING)
	hush_fx[0].queue_free()
	await wait_frames(1)
	var lib_sp = _admit_specific_cat(h4, lib)
	h4._on_click_cat(lib, lib_sp)
	var sil_fx = tree.get_nodes_in_group("cat_extra_effects")
	assert_eq(sil_fx.size(), 1, "Librarian Cat emits SILENCE_WAVE")
	assert_eq(sil_fx[0].kind, CatExtraEffects.EffectKind.SILENCE_WAVE)
	assert_eq(sil_fx[0].extra_targets.size(), 2, "Silence wave targets both noisy cats")
	await free_node(h4)

	# 5. Fetch (Fisher vs Laser) + Peek (Sus vs Spy) + Door Kick
	var fisher = load_cat_copy("fisher_cat")
	var laser = load_cat_copy("laser_pointer_cat")
	var sus = load_cat_copy("amogus_cat")
	var spy = load_cat_copy("spy_cat")
	var pick1 = load_cat_copy("chill_cat")
	var pick2 = load_cat_copy("fat_cat")
	var door1 = load_cat_copy("chef_cat")
	var door2 = load_cat_copy("fortune_cat")
	var h5 = _spawn_house([fisher, laser, sus, spy, pick1, pick2, door1, door2], 8)
	await wait_frames(1)
	var f_sp = _admit_specific_cat(h5, fisher)
	var l_sp = _admit_specific_cat(h5, laser)
	var s_sp = _admit_specific_cat(h5, sus)
	var sp_sp = _admit_specific_cat(h5, spy)

	h5._on_click_cat(fisher, f_sp)
	h5._on_view_deck_picked_cat(pick1)
	var fx_list = tree.get_nodes_in_group("cat_extra_effects")
	assert_eq(fx_list.size(), 1, "Fisher Cat spawns FETCH_FISHER")
	assert_eq(fx_list[0].kind, CatExtraEffects.EffectKind.FETCH_FISHER)
	fx_list[0].queue_free()
	await wait_frames(1)

	h5._on_click_cat(laser, l_sp)
	h5._on_view_deck_picked_cat(pick2)
	fx_list = tree.get_nodes_in_group("cat_extra_effects")
	assert_eq(fx_list.size(), 1, "Laser Cat spawns FETCH_LASER")
	assert_eq(fx_list[0].kind, CatExtraEffects.EffectKind.FETCH_LASER)
	fx_list[0].queue_free()
	await wait_frames(1)

	h5._on_click_cat(sus, s_sp)
	fx_list = tree.get_nodes_in_group("cat_extra_effects")
	assert_eq(fx_list.size(), 1, "Sus Cat spawns PEEK_SUS")
	assert_eq(fx_list[0].kind, CatExtraEffects.EffectKind.PEEK_SUS)
	fx_list[0].queue_free()
	await wait_frames(1)

	h5._on_door_button_pressed()
	fx_list = tree.get_nodes_in_group("cat_extra_effects")
	assert_eq(fx_list.size(), 1, "Clicking Kick on Peek card spawns DOOR_KICK ghost")
	assert_eq(fx_list[0].kind, CatExtraEffects.EffectKind.DOOR_KICK)
	assert_not_null(fx_list[0].ghost_texture)
	fx_list[0].queue_free()
	await wait_frames(1)

	h5._on_click_cat(spy, sp_sp)
	fx_list = tree.get_nodes_in_group("cat_extra_effects")
	assert_eq(fx_list.size(), 1, "Spy Cat spawns PEEK_SPY")
	assert_eq(fx_list[0].kind, CatExtraEffects.EffectKind.PEEK_SPY)
	await free_node(h5)

func test_passive_entry_and_end_day_synergy_animations() -> void:
	# 1. Schrödinger's Cat quantum reveal + DBZ Cat golden aura on entry
	var schrod = load_cat_copy("shrodinger_cat")
	var dbz = load_cat_copy("super_saiyan_cat")
	var h1 = _spawn_house([schrod, dbz], 5)
	await wait_frames(1)
	_admit_specific_cat(h1, schrod)
	var pfx = tree.get_nodes_in_group("cat_passive_effects")
	assert_eq(pfx.size(), 1, "Schrödinger's Cat spawns QUANTUM_REVEAL on entry")
	assert_eq(pfx[0].kind, CatPassiveEffects.PassiveKind.QUANTUM_REVEAL)
	assert_eq(pfx[0].quantum_alive, schrod.alive, "Quantum reveal matches rolled state")
	pfx[0].queue_free()
	await wait_frames(1)

	_admit_specific_cat(h1, dbz)
	pfx = tree.get_nodes_in_group("cat_passive_effects")
	assert_eq(pfx.size(), 1, "DBZ Cat spawns DBZ_AURA on entry")
	assert_eq(pfx[0].kind, CatPassiveEffects.PassiveKind.DBZ_AURA)
	assert_eq(pfx[0].power_level, dbz.popularity)
	assert_false(pfx[0].dbz_breakthrough, "Pop 0->1 stays in Stage 0 (no tier breakthrough)")
	var dbz_sp = h1._find_sprite_for_cat(dbz)
	assert_eq(dbz_sp.get_dbz_aura_stage(), 0, "Pop 1 DBZ Cat has Stage 0 dormant aura")
	var dbz_anim: AnimatedSprite2D = dbz_sp.get_node("AnimatedSprite")
	assert_eq(dbz_anim.animation, &"dormant", "Stage 0 DBZ Cat uses Base Goku dormant normal blob face")
	assert_false(dbz_anim.is_playing(), "Stage 0 DBZ Cat pauses on clean dormant frame")
	assert_eq(dbz_anim.frame, 0)
	pfx[0].queue_free()
	await wait_frames(1)

	# Crossing Pop 3 -> 4 via entry triggers Stage 1 breakthrough + switches from dormant to golden Super Saiyan
	var dbz_bt = load_cat_copy("super_saiyan_cat")
	dbz_bt.popularity = 3
	var witch = load_cat_copy("witch_cat")
	var dbz_hi = load_cat_copy("super_saiyan_cat")
	dbz_hi.popularity = 17
	var h_dbz = _spawn_house([dbz_bt, witch, dbz_hi], 6)
	await wait_frames(1)
	_admit_specific_cat(h_dbz, dbz_bt)
	var bt_fx = tree.get_nodes_in_group("cat_passive_effects")
	assert_eq(bt_fx.size(), 1)
	assert_true(bt_fx[0].dbz_breakthrough, "Crossing Pop 3 -> 4 triggers DBZ breakthrough shockwave")
	assert_eq(bt_fx[0].dbz_stage, 1)
	var bt_sp = h_dbz._find_sprite_for_cat(dbz_bt)
	assert_eq(bt_sp.get_dbz_aura_stage(), 1)
	assert_eq(bt_sp.get_node("AnimatedSprite").animation, &"default", "Stage 1 DBZ Cat transforms to golden Super Saiyan animation")
	assert_true(bt_sp.has_node("DbzAuraBack") and bt_sp.get_node("DbzAuraBack").visible, "Stage 1 mounts visible persistent DbzAuraBack")
	bt_fx[0].queue_free()

	# Crossing Pop 17 -> 18 triggers Stage 5 Supernova + rapid sprite lightning
	_admit_specific_cat(h_dbz, dbz_hi)
	var hi_sp = h_dbz._find_sprite_for_cat(dbz_hi)
	assert_eq(hi_sp.get_dbz_aura_stage(), 5, "Pop 18 DBZ Cat enters Stage 5 Supernova")
	var hi_anim: AnimatedSprite2D = hi_sp.get_node("AnimatedSprite")
	assert_true(hi_anim.is_playing(), "Stage 5 DBZ Cat actively loops lightning frames")
	assert_true(hi_anim.speed_scale > 1.5, "Stage 5 DBZ Cat accelerates lightning playback")

	# Witch Cat buffing DBZ Cat from Pop 6 -> 7 upgrades persistent aura live to Stage 2 Super Saiyan
	dbz_bt.popularity = 6
	bt_sp.refresh_display()
	assert_eq(bt_sp.get_dbz_aura_stage(), 1)
	_admit_specific_cat(h_dbz, witch)
	var witch_sp = h_dbz._find_sprite_for_cat(witch)
	h_dbz._on_click_cat(witch, witch_sp)
	h_dbz._on_click_cat(dbz_bt, bt_sp)
	await wait_frames(2)
	assert_eq(dbz_bt.popularity, 7, "Witch Cat permanently buffs DBZ Cat to 7 Pop")
	assert_eq(bt_sp.get_dbz_aura_stage(), 2, "Witch buff upgrades DBZ Cat aura live to Stage 2 Super Saiyan")
	await free_node(h_dbz)
	await free_node(h1)

	# 2. End-Day synergy accents fire ONLY when bonuses trigger
	var rave = load_cat_copy("rave_cat")
	var dj = load_cat_copy("dj_cat")
	var jam1 = load_cat_copy("catjam")
	var jam2 = load_cat_copy("catjam")
	var popcorn = load_cat_copy("popcorn_cat")
	var chill = load_cat_copy("chill_cat")
	var clown = load_cat_copy("clown_cat")
	var bongo = load_cat_copy("bongo_cat")
	# Full 8-slot tower with active noise, 2 CatJams, Popcorn+Chill, full Clown
	var h2 = _spawn_house([rave, dj, jam1, jam2, popcorn, chill, clown, bongo], 8)
	await wait_frames(1)
	for c in [rave, dj, jam1, jam2, popcorn, chill, clown, bongo]:
		_admit_specific_cat(h2, c)
	h2.score_cats()
	await wait_frames(1)
	var pop_kinds: Array[int] = []
	for fx in tree.get_nodes_in_group("cat_passive_effects"):
		pop_kinds.append(fx.kind)
	assert_true(CatPassiveEffects.PassiveKind.SYNERGY_RAVE in pop_kinds, "Rave synergy fires with active noise")
	assert_true(CatPassiveEffects.PassiveKind.SYNERGY_CATJAM in pop_kinds, "CatJam synergy fires with 2+ CatJams")
	assert_true(CatPassiveEffects.PassiveKind.SYNERGY_POPCORN in pop_kinds, "Popcorn synergy fires with Chill Cat")
	assert_true(CatPassiveEffects.PassiveKind.SYNERGY_CLOWN in pop_kinds, "Clown confetti fires when tower is full")
	await tree.create_timer(h2.score_animation_delay + 0.04).timeout
	var cash_kinds: Array[int] = []
	for fx in tree.get_nodes_in_group("cat_passive_effects"):
		cash_kinds.append(fx.kind)
	assert_true(CatPassiveEffects.PassiveKind.SYNERGY_DJ in cash_kinds, "DJ equalizer fires with active noise")
	await free_node(h2)

	# 3. Inactive synergies stay clean (0 accents); Stretch fires when empty slots exist
	var rave_idle = load_cat_copy("rave_cat")
	var jam_solo = load_cat_copy("catjam")
	var pop_idle = load_cat_copy("popcorn_cat")
	var clown_idle = load_cat_copy("clown_cat")
	var stretch = load_cat_copy("stretch_cat")
	var h3 = _spawn_house([rave_idle, jam_solo, pop_idle, clown_idle, stretch], 8)
	await wait_frames(1)
	for c in [rave_idle, jam_solo, pop_idle, clown_idle, stretch]:
		_admit_specific_cat(h3, c)
	h3.score_cats()
	await wait_frames(1)
	var idle_kinds: Array[int] = []
	for fx in tree.get_nodes_in_group("cat_passive_effects"):
		idle_kinds.append(fx.kind)
	assert_eq(idle_kinds.size(), 1, "Only Stretch Cat (with empty slots) should emit a synergy accent here")
	assert_eq(idle_kinds[0], CatPassiveEffects.PassiveKind.SYNERGY_STRETCH)
	await free_node(h3)

func test_pokemaster_summon_all_pokemon_and_edge_cases() -> void:
	# 1. Full tower protects ability (does NOT summon and does NOT waste ability_used)
	var pm_full = load_cat_copy("pokemaster_cat")
	var h_full = _spawn_house([pm_full], 1)
	await wait_frames(1)
	var pm_full_sp = _admit_specific_cat(h_full, pm_full)
	h_full._on_click_cat(pm_full, pm_full_sp)
	assert_eq(h_full.cats_inside.size(), 1, "PokeMaster must not overflow full tower")
	assert_false(pm_full.ability_used, "Full tower must not consume PokeMaster ability")
	await free_node(h_full)

	# 2. Clicking PokeMaster with open slot summons 1 of 6 Pokemon, leaves cats_outside untouched, emits POKEBALL_SUMMON
	var pm = load_cat_copy("pokemaster_cat")
	var spare = load_cat_copy("chill_cat")
	var barista = load_cat_copy("coffee_cat")
	var kirby = load_cat_copy("kirby_cat")
	var h1 = _spawn_house([pm, barista, kirby, spare], 6)
	await wait_frames(1)
	var pm_sp = _admit_specific_cat(h1, pm)
	var bar_sp = _admit_specific_cat(h1, barista)
	var kirby_sp = _admit_specific_cat(h1, kirby)
	var outside_before = h1.cats_outside.size()

	h1._on_click_cat(pm, pm_sp)
	assert_true(pm.ability_used, "PokeMaster consumes ability on summon")
	assert_eq(h1.cats_inside.size(), 4, "PokeMaster summons a Pokemon into an additional tower slot")
	assert_eq(h1.cats_outside.size(), outside_before, "Summoned Pokemon does not pull from cats_outside")
	var fx_list = tree.get_nodes_in_group("cat_extra_effects")
	var has_pokeball = false
	for fx in fx_list:
		if fx.kind == CatExtraEffects.EffectKind.POKEBALL_SUMMON:
			has_pokeball = true
	assert_true(has_pokeball, "PokeMaster spawns POKEBALL_SUMMON animation")

	# Barista Cat refreshes PokeMaster Cat so it can summon again!
	h1._on_click_cat(barista, bar_sp)
	assert_false(pm.ability_used, "Barista Cat refreshes PokeMaster Cat")
	# Kirby Cat can copy PokeMaster Cat's SUMMON_POKEMON and summon a Pokemon too!
	h1._on_click_cat(kirby, kirby_sp)
	h1._on_click_cat(pm, pm_sp)
	assert_eq(kirby.ability_type, Cat.AbilityType.SUMMON_POKEMON, "Kirby copies SUMMON_POKEMON")
	h1._on_click_cat(kirby, kirby_sp)
	assert_eq(h1.cats_inside.size(), 5, "Kirby copying PokeMaster summons a Pokemon too")
	await free_node(h1)

	# 3. Deterministic check of Bulbasaur Vine Whip Fetch, Squirtle Water Gun Boot, Eevee Hush, Charmander Noise
	var pm2 = load_cat_copy("pokemaster_cat")
	var outside_chef = load_cat_copy("chef_cat")
	var victim = load_cat_copy("fat_cat")
	var h2 = _spawn_house([pm2, victim, outside_chef], 8)
	await wait_frames(1)
	var pm2_sp = _admit_specific_cat(h2, pm2)
	var vic_sp = _admit_specific_cat(h2, victim)

	# Bulbasaur Vine Whip Fetch
	var bulba_sp = h2.summon_pokemon_cat(pm2_sp, "bulbasaur_cat")
	assert_not_null(bulba_sp)
	var bulba = bulba_sp.cat
	assert_eq(bulba.name, "Bulbasaur Cat")
	h2._on_click_cat(bulba, bulba_sp)
	h2._on_view_deck_picked_cat(outside_chef)
	assert_true(outside_chef in h2.cats_inside, "Bulbasaur fetches cat from outside")
	var found_vine = false
	for fx in tree.get_nodes_in_group("cat_extra_effects"):
		if fx.kind == CatExtraEffects.EffectKind.FETCH_VINE:
			found_vine = true
	assert_true(found_vine, "Bulbasaur uses FETCH_VINE animation")

	# Squirtle Water Gun Boot
	var sq_sp = h2.summon_pokemon_cat(pm2_sp, "squirtle_cat")
	var sq = sq_sp.cat
	assert_eq(sq.name, "Squirtle Cat")
	h2._on_click_cat(sq, sq_sp)
	h2._on_click_cat(victim, h2._find_sprite_for_cat(victim))
	assert_false(victim in h2.cats_inside, "Squirtle boots target cat out")
	var found_wg = false
	for fx in tree.get_nodes_in_group("cat_extra_effects"):
		if fx.kind == CatExtraEffects.EffectKind.BOOT_WATERGUN:
			found_wg = true
	assert_true(found_wg, "Squirtle uses BOOT_WATERGUN animation")

	# Charmander (+6 Pop, +1 Noise) followed by Eevee (+3 Pop, -1 Noise -> cancels noise & emits HUSH_RING)
	var charm_sp = h2.summon_pokemon_cat(pm2_sp, "charmander_cat")
	assert_eq(h2.trouble, 1, "Charmander adds +1 Noise")
	assert_eq(charm_sp.cat.popularity, 6)
	var eevee_sp = h2.summon_pokemon_cat(pm2_sp, "eevee_cat")
	assert_eq(h2.trouble, 0, "Eevee cancels 1 Noise")
	assert_eq(eevee_sp.cat.popularity, 3)
	var found_hush = false
	for fx in tree.get_nodes_in_group("cat_extra_effects"):
		if fx.kind == CatExtraEffects.EffectKind.HUSH_RING:
			found_hush = true
	assert_true(found_hush, "Eevee emits HUSH_RING when cancelling active noise")
	await free_node(h2)

	# 4. Summoning Mew Cat as 4th Star Cat wins the game on End Day!
	var s1 = load_cat_copy("party_cat")
	var s2 = load_cat_copy("box_cat")
	var s3 = load_cat_copy("hero_cat")
	var pm3 = load_cat_copy("pokemaster_cat")
	var h3 = _spawn_house([s1, s2, s3, pm3], 6)
	await wait_frames(1)
	for c in [s1, s2, s3, pm3]:
		_admit_specific_cat(h3, c)
	var won := [false]
	h3.win_game.connect(func(): won[0] = true)
	h3.summon_pokemon_cat(h3._find_sprite_for_cat(pm3), "mew_cat")
	assert_eq(h3.get_node("EndDayButton").text, "★ Win Game! ★", "Mew Cat counts as 4th Star Cat")
	h3.end_day()
	assert_true(won[0], "Ending day with 3 stars + summoned Mew Cat wins the game")
	await free_node(h3)

func test_rave_and_dj_cat_end_day_scoring_respects_librarian_silence() -> void:
	# Rave Cat (+1 base pop, +2/unsilenced noise) & DJ Cat (+0 base cash, +2/unsilenced noise)
	var librarian = load_cat_copy("therapist_cat") # 2 pop, 0 cash (-1 pop per newly-silenced noisy cat)
	var rave = load_cat_copy("rave_cat") # 1 pop, 0 cash
	var dj = load_cat_copy("dj_cat") # 0 pop, 0 cash
	var bongo_silenced = load_cat_copy("bongo_cat") # 7 pop, 0 cash, sets noise to 2 on enter
	var roomba_active = load_cat_copy("troublemaker_cat") # 2 pop, 0 cash, +1 noise
	var house = _spawn_house([librarian, rave, dj, bongo_silenced, roomba_active], 6)
	await wait_frames(1)

	var lib_sp = _admit_specific_cat(house, librarian)
	_admit_specific_cat(house, rave)
	_admit_specific_cat(house, dj)
	_admit_specific_cat(house, bongo_silenced)
	# Silence Bongo Cat (1 noisy cat -> Librarian 2 -> 1 Pop), then admit an unsilenced Roomba Cat
	house._on_click_cat(librarian, lib_sp)
	assert_true(bongo_silenced.silenced, "Bongo Cat should be silenced")
	assert_eq(librarian.popularity, 1, "Librarian loses -1 Pop for silencing 1 noisy cat (Bongo)")
	_admit_specific_cat(house, roomba_active)
	assert_false(roomba_active.silenced, "Roomba Cat admitted after silence stays noisy")

	# Expected preview & scored values:
	# Pop: Librarian(1) + Rave(1 + 2*1 = 3) + DJ(0) + Bongo(7) + Roomba(2) = 13
	# Cash: Librarian(0) + DJ(0 + 2*1 = 2) = 2
	assert_eq(rave.get_popularity(house.cats_inside, house.cat_tower_size), 3)
	assert_eq(dj.get_cash(house.cats_inside), 2)

	house.end_day()
	await tree.create_timer(house.score_animation_delay * 2 + 0.08).timeout

	assert_eq(house.total_pop, 13, "End-day scoring for Rave Cat must exclude silenced noisy cats")
	assert_eq(house.total_cash, 2, "End-day scoring for DJ Cat must exclude silenced noisy cats")
	assert_false(bongo_silenced.silenced, "Silenced flag resets during cleanup AFTER scoring finishes")
	assert_eq(librarian.popularity, 2, "Librarian Pop penalty resets during cleanup AFTER scoring finishes")
	await free_node(house)

func test_score_cat_handles_freed_sprite_mid_animation() -> void:
	# Reproduces crash when a Pop+Cash cat (e.g. buffed Witch Cat / Chef Cat) is being scored
	# and its sprite is freed mid-await by boot_cat / display_cats before the Cash phase resumes.
	var witch = load_cat_copy("witch_cat") # 0 pop, -1 cash -> buffed to +1 pop, -1 cash
	var police = load_cat_copy("police_cat")
	var photo = load_cat_copy("photographer_cat")
	var house = _spawn_house([witch, police, photo], 5, 10, 10)
	house.score_animation_delay = 0.08
	await wait_frames(1)

	var witch_sp = _admit_specific_cat(house, witch)
	var police_sp = _admit_specific_cat(house, police)
	var photo_sp = _admit_specific_cat(house, photo)

	# Buff Witch Cat (+1 pop, -1 cash), then photograph it and immediately boot it mid-scoring
	house._on_click_cat(witch, witch_sp)
	house._on_click_cat(witch, witch_sp)
	house.score_cat(witch_sp, 0.08)
	# Immediately boot Witch Cat (frees witch_sp while score_cat is awaiting between Pop and Cash!)
	house._on_click_cat(police, police_sp)
	house._on_click_cat(witch, witch_sp)
	await tree.create_timer(0.22).timeout

	assert_eq(house.total_pop, 11, "Pop phase still scored +1 cleanly")
	assert_eq(house.total_cash, 9, "Cash phase completes cleanly without freed-Object type error")
	await free_node(house)

func test_ability_and_hotkey_safeguards() -> void:
	# 1. Peek, Fetch, and Bug Catcher preserve charge on invalid state (empty outside / already peeked / full tower)
	var sus = load_cat_copy("amogus_cat")
	var spy = load_cat_copy("spy_cat")
	var fisher = load_cat_copy("fisher_cat")
	var bug = load_cat_copy("bug_catcher")
	var extra = load_cat_copy("chill_cat")
	var house = _spawn_house([sus, spy, fisher, bug, extra], 4)
	await wait_frames(1)

	var sus_sp = _admit_specific_cat(house, sus)
	var spy_sp = _admit_specific_cat(house, spy)
	var fisher_sp = _admit_specific_cat(house, fisher)
	var bug_sp = _admit_specific_cat(house, bug)
	# Tower is now full (4/4), 1 cat outside (extra)

	# Fetch when tower is full -> rejected, keeps charge
	house._on_click_cat(fisher, fisher_sp)
	assert_false(fisher.ability_used, "Fetch must not waste charge when tower is full")
	assert_false(house.get_node("ViewDeck").visible, "Fetch must not open ViewDeck when tower is full")

	# Bug Catcher enters targeting mode even on a full tower; cancelling via Esc preserves charge
	house._on_click_cat(bug, bug_sp)
	assert_true(house.targeting_ability, "Bug Catcher enters targeting mode on click")
	assert_true(house.handle_cancel_hotkey(), "Esc cancels Bug Catcher targeting")
	assert_false(bug.ability_used, "Cancelling Bug Catcher preserves charge")

	# Peek works once -> second Peek while already peeked is rejected and keeps charge!
	house._on_click_cat(sus, sus_sp)
	assert_true(sus.ability_used, "First Peek succeeds and uses charge")
	assert_not_null(house.next_cat)
	house._on_click_cat(spy, spy_sp)
	assert_false(spy.ability_used, "Second Peek while a cat is already at door must preserve charge")

	# Kick the peeked cat so outside deck is completely empty -> Peek and Fetch preserve charge
	house._on_door_button_pressed()
	house.cat_tower_size = 6 # plenty of room now, but 0 cats outside
	house._on_click_cat(spy, spy_sp)
	assert_false(spy.ability_used, "Peek with empty outside deck preserves charge")
	house._on_click_cat(fisher, fisher_sp)
	assert_false(fisher.ability_used, "Fetch with empty outside deck preserves charge")
	# Bug Catcher self-click preserves charge even with empty outside deck
	house._on_click_cat(bug, bug_sp)
	house._on_click_cat(bug, bug_sp)
	assert_false(bug.ability_used, "Bug Catcher self-click preserves charge")
	await free_node(house)

	# 2. Modal hotkey blocking & Esc dismissal (Settings and ViewDeck)
	var c1 = load_cat_copy("fisher_cat")
	var c2 = load_cat_copy("chill_cat")
	var h2 = _spawn_house([c1, c2], 5)
	await wait_frames(1)
	var f_sp = _admit_specific_cat(h2, c1)

	h2._on_settings_button_pressed()
	assert_true(h2.is_modal_open())
	assert_false(h2.handle_open_door_hotkey(), "Space blocked while Settings is open")
	assert_false(h2.handle_end_day_hotkey(), "Enter blocked while Settings is open")
	assert_eq(h2.cats_inside.size(), 1)
	assert_true(h2.handle_cancel_hotkey(), "Esc closes Settings")
	assert_false(h2.get_node("Settings").visible)

	# Open Fetch ViewDeck -> Space/Enter blocked, Esc closes and restores Fisher charge!
	h2._on_click_cat(c1, f_sp)
	assert_true(h2.get_node("ViewDeck").visible)
	assert_false(h2.handle_open_door_hotkey(), "Space blocked while ViewDeck is open")
	assert_false(h2.handle_end_day_hotkey(), "Enter blocked while ViewDeck is open")
	assert_true(h2.handle_cancel_hotkey(), "Esc closes ViewDeck")
	assert_false(h2.get_node("ViewDeck").visible)
	assert_false(c1.ability_used, "Esc canceling Fetch restores Fetch ability charge")
	await free_node(h2)

	# 3. Space safety guard when 4 ★ Star Cats are ready to win
	var s1 = load_cat_copy("party_cat")
	var s2 = load_cat_copy("party_cat")
	var s3 = load_cat_copy("party_cat")
	var s4 = load_cat_copy("party_cat")
	var bomb = load_cat_copy("troublemaker_cat")
	var h3 = _spawn_house([s1, s2, s3, s4, bomb], 6)
	await wait_frames(1)
	_admit_specific_cat(h3, s1)
	_admit_specific_cat(h3, s2)
	_admit_specific_cat(h3, s3)
	_admit_specific_cat(h3, s4)
	assert_true(h3.is_ready_to_win(), "4 Star Cats inside triggers win-ready state")
	assert_false(h3.handle_open_door_hotkey(), "Space hotkey must NOT accidentally draw more cats when 4 Stars are ready to win")
	assert_eq(h3.cats_inside.size(), 4, "Board remains safe at 4 Stars")
	var won := [false]
	h3.win_game.connect(func(): won[0] = true)
	assert_true(h3.handle_end_day_hotkey(), "Enter hotkey wins cleanly")
	assert_true(won[0], "Pressing Enter with 4 Stars emits win_game")
	await free_node(h3)

func test_maracas_cat_shake_barista_librarian_and_copy_interactions() -> void:
	# 1. Shake grants +$3 Cash & +1 Noise, updates UI/VFX/Rave/DJ synergy, resists Barista refresh, and cleans up at day end
	var maracas = load_cat_copy("maracas_cat")
	var rave = load_cat_copy("rave_cat")
	var dj = load_cat_copy("dj_cat")
	var barista = load_cat_copy("coffee_cat")
	var police = load_cat_copy("police_cat")
	var house = _spawn_house([maracas, rave, dj, barista, police], 6)
	await wait_frames(1)

	var m_sp = _admit_specific_cat(house, maracas)
	_admit_specific_cat(house, rave)
	_admit_specific_cat(house, dj)
	var b_sp = _admit_specific_cat(house, barista)
	_admit_specific_cat(house, police)
	police.ability_used = true

	assert_eq(house.trouble, 0, "Unshaken Maracas Cat enters with 0 Noise")
	assert_eq(maracas.cash, 0, "Unshaken Maracas Cat enters with $0 Cash")
	assert_eq(m_sp.get_node("CashLabel").text, "$0+", "Unshaken Maracas Cat shows $0+ cash label")
	assert_true(m_sp.get_node("CashPill").visible, "Unshaken Maracas Cat keeps $0+ pill visible")
	assert_contains(m_sp.get_cat_tooltip_text(), "$0+", "Unshaken Maracas Cat tooltip shows $0+ cash chip")
	assert_true(m_sp.get_node("AbilityIcon").visible, "Unshaken Maracas shows shake ability icon")
	assert_false(m_sp.get_node("NoiseIcon").visible, "Unshaken Maracas hides Noise icon")
	assert_eq(rave.get_popularity(house.cats_inside, house.cat_tower_size), 1, "Unshaken Maracas adds 0 bonus to Rave Cat (base 1 Pop)")
	assert_eq(dj.get_cash(house.cats_inside), 0)

	var m_anim: AnimatedSprite2D = m_sp.get_node("AnimatedSprite")
	assert_eq(m_anim.animation, &"default", "Unshaken Maracas Cat stays on default idle pose")
	assert_eq(m_anim.sprite_frames.get_frame_count(&"default"), 1, "Unshaken default pose is static (1 frame)")
	assert_eq(m_anim.sprite_frames.get_frame_count(&"shake"), 80, "Shake animation preserves all 80 maracas frames")
	assert_eq(m_anim.sprite_frames.get_animation_speed(&"shake"), 60.0, "Shake animation runs at 4x speed (60 FPS)")
	assert_true(m_sp.has_procedural_idle(), "Unshaken Maracas Cat uses gentle procedural idle")

	house._on_click_cat(maracas, m_sp)
	assert_true(maracas.ability_used, "Clicking Maracas consumes its shake ability")
	assert_eq(m_anim.animation, &"shake", "Triggering Maracas plays the shake animation")
	assert_true(m_anim.is_playing(), "Maracas shake animation is actively playing")
	assert_false(m_sp.has_procedural_idle(), "Shaking Maracas disables procedural idle")
	assert_eq(maracas.cash, 3, "Shaking Maracas grants +$3 Cash")
	assert_eq(maracas.trouble, 1, "Shaking Maracas adds +1 Noise")
	assert_eq(house.trouble, 1, "House noise increases by 1 after shaking Maracas")
	assert_eq(m_sp.get_node("CashLabel").text, "$3", "Cash label updates immediately after shaking")
	assert_true(m_sp.get_node("NoiseIcon").visible, "Noise icon appears after shaking Maracas")
	assert_false(m_sp.get_node("AbilityIcon").visible, "Ability icon hides after shaking Maracas")
	assert_eq(house.get_node("Sounds/MaracasCash").stream.resource_path, "res://sounds/maracas_shake.wav", "Maracas uses dedicated maracas shake SFX")
	assert_true(house.get_node("Sounds/MaracasCash").playing, "Maracas plays shake sound on trigger")
	# Rebuilding cat sprites mid-day must preserve the active shake animation
	house.display_cats(house.cats_inside)
	await wait_frames(1)
	var m_rebuilt_sp = house.cat_sprites[house.cats_inside.find(maracas)]
	assert_eq(m_rebuilt_sp.get_node("AnimatedSprite").animation, &"shake", "Rebuilt sprite keeps playing shake animation while shaken")
	b_sp = house.cat_sprites[house.cats_inside.find(barista)]
	var shake_fx_count = 0
	for fx in tree.get_nodes_in_group("cat_ability_effects"):
		if fx.kind == CatAbilityEffects.EffectKind.MARACAS_SHAKE:
			shake_fx_count += 1
	assert_eq(shake_fx_count, 1, "Shaking Maracas spawns MARACAS_SHAKE visual effect")
	assert_eq(rave.get_popularity(house.cats_inside, house.cat_tower_size), 3, "Shaken Maracas triggers Rave Cat +2 Pop (1 -> 3)")
	assert_eq(dj.get_cash(house.cats_inside), 2, "Shaken Maracas triggers DJ Cat +$2 Cash")

	# Barista Cat refreshes Police Cat, but MUST NOT refresh Maracas Cat
	house._on_click_cat(barista, b_sp)
	assert_false(police.ability_used, "Barista refreshes normal active cats like Police Cat")
	assert_true(maracas.ability_used, "Barista Cat must NOT refresh Maracas Cat")
	assert_false(maracas.has_active_ability())

	house.end_day()
	await tree.create_timer(0.18).timeout
	assert_eq(house.total_cash, 5, "End of day scores $3 from shaken Maracas + $2 from DJ Cat")
	assert_eq(maracas.cash, 0, "End-of-day cleanup resets Maracas Cash back to 0")
	assert_eq(maracas.trouble, 0, "End-of-day cleanup resets Maracas Noise back to 0")
	await free_node(house)

	# 2. Librarian silences shaken Maracas (keeps +$3, cancels noise) but does NOT silence unshaken Maracas
	var lib = load_cat_copy("therapist_cat")
	var m_unshaken = load_cat_copy("maracas_cat")
	var m_shaken = load_cat_copy("maracas_cat")
	var h2 = _spawn_house([lib, m_unshaken, m_shaken], 5)
	await wait_frames(1)

	var lib_sp = _admit_specific_cat(h2, lib)
	var m_un_sp = _admit_specific_cat(h2, m_unshaken)
	var m_sh_sp = _admit_specific_cat(h2, m_shaken)

	h2._on_click_cat(m_shaken, m_sh_sp)
	assert_eq(h2.trouble, 1)
	assert_eq(m_shaken.cash, 3)
	assert_eq(m_sh_sp.get_node("AnimatedSprite").animation, &"shake", "Shaken Maracas plays shake before Librarian")

	h2._on_click_cat(lib, lib_sp)
	assert_true(m_shaken.silenced, "Librarian silences already-shaken Maracas Cat")
	assert_false(m_unshaken.silenced, "Librarian must NOT silence an unshaken Maracas Cat")
	assert_eq(m_sh_sp.get_node("AnimatedSprite").animation, &"default", "Silencing shaken Maracas stops shaking animation")
	assert_eq(h2.trouble, 0, "Shaken Maracas noise is neutralized by Librarian")
	assert_eq(m_shaken.cash, 3, "Shaken Maracas keeps its +$3 Cash after being silenced")
	assert_eq(m_sh_sp.get_node("CashLabel").text, "$3", "Silenced shaken Maracas keeps $3 cash label")
	assert_eq(m_un_sp.get_node("CashLabel").text, "$0+", "Unshaken Maracas keeps $0+ cash label after Librarian")
	assert_true(m_un_sp.get_node("CashPill").visible, "Unshaken Maracas keeps CashPill visible after Librarian")
	assert_true(m_unshaken.has_active_ability(), "Unshaken Maracas can still shake after Librarian")
	assert_true(m_un_sp.get_node("AbilityIcon").visible, "Ability icon stays visible on unshaken Maracas")
	h2._on_click_cat(m_unshaken, m_un_sp)
	assert_eq(m_unshaken.cash, 3, "Clicking unshaken Maracas after Librarian grants +$3 Cash")
	assert_eq(m_unshaken.trouble, 1, "Clicking unshaken Maracas after Librarian adds +1 Noise")
	assert_eq(h2.trouble, 1, "House Noise reflects post-Librarian shake")
	await free_node(h2)

	# 3. Shaking Maracas at 2 Noise pushes Noise to 3 and busts the day
	var r1 = load_cat_copy("troublemaker_cat")
	var r2 = load_cat_copy("troublemaker_cat")
	var m_bust = load_cat_copy("maracas_cat")
	var h3 = _spawn_house([r1, r2, m_bust], 5)
	await wait_frames(1)
	_admit_specific_cat(h3, r1)
	_admit_specific_cat(h3, r2)
	var m_bust_sp = _admit_specific_cat(h3, m_bust)
	assert_eq(h3.trouble, 2)
	assert_false(h3.day_over)
	h3._on_click_cat(m_bust, m_bust_sp)
	assert_eq(h3.trouble, 3)
	assert_true(h3.day_over, "Shaking Maracas at 2 Noise must trigger 3-Noise bust")
	await free_node(h3)

	# 4. Kirby Cat & CopyCat copying Maracas Cat (including already-shaken Maracas!)
	var m_src = load_cat_copy("maracas_cat")
	var kirby = load_cat_copy("kirby_cat")
	var cc = load_cat_copy("copy_cat")
	var bar2 = load_cat_copy("coffee_cat")
	var h4 = _spawn_house([m_src, kirby, cc, bar2], 5)
	await wait_frames(1)
	var m_src_sp = _admit_specific_cat(h4, m_src)
	var k_sp = _admit_specific_cat(h4, kirby)
	var cc_sp = _admit_specific_cat(h4, cc)
	var bar2_sp = _admit_specific_cat(h4, bar2)

	# Shake source Maracas first, then Kirby & CopyCat copy it
	h4._on_click_cat(m_src, m_src_sp)
	assert_eq(m_src.cash, 3)
	assert_eq(m_src.trouble, 1)

	h4._on_click_cat(kirby, k_sp)
	h4._on_click_cat(m_src, m_src_sp)
	assert_eq(kirby.ability_type, Cat.AbilityType.SHAKE_MARACAS, "Kirby copies SHAKE_MARACAS")
	assert_eq(kirby.cash, 0, "Kirby copying an already-shaken Maracas starts unshaken at $0 Cash")
	assert_eq(kirby.trouble, 0, "Kirby copying an already-shaken Maracas starts unshaken at 0 Noise")
	assert_false(kirby.ability_used, "Kirby gets a fresh shake charge")
	assert_eq(k_sp.get_node("CashLabel").text, "$0+", "Kirby copying Maracas shows $0+ cash label before shaking")

	h4._on_click_cat(cc, cc_sp)
	h4._on_click_cat(m_src, m_src_sp)
	assert_eq(cc.ability_type, Cat.AbilityType.SHAKE_MARACAS, "CopyCat copies SHAKE_MARACAS")
	assert_eq(cc.cash, 0)
	assert_eq(cc.trouble, 0)
	assert_eq(cc_sp.get_node("CashLabel").text, "$0+", "CopyCat copying Maracas shows $0+ cash label before shaking")

	# Shake Kirby -> +$3 Cash, +1 Noise (total trouble == 2), keeps Kirby's default animation cleanly
	h4._on_click_cat(kirby, k_sp)
	assert_eq(kirby.cash, 3)
	assert_eq(kirby.trouble, 1)
	assert_eq(h4.trouble, 2)
	assert_eq(k_sp.get_node("CashLabel").text, "$3", "Kirby copying Maracas drops + suffix after shaking")
	assert_eq(k_sp.get_node("AnimatedSprite").animation, &"default", "Kirby keeps its default sprite animation when shaking copied Maracas")

	# Barista cannot refresh Kirby-as-Maracas or original Maracas
	h4._on_click_cat(bar2, bar2_sp)
	assert_true(m_src.ability_used)
	assert_true(kirby.ability_used, "Barista cannot refresh Kirby after it shakes Maracas")

	h4.end_day()
	await tree.create_timer(0.18).timeout
	assert_eq(m_src.cash, 0)
	assert_eq(m_src.trouble, 0)
	assert_eq(kirby.cash, 0, "Kirby resets cash on cleanup")
	assert_eq(kirby.trouble, 0, "Kirby resets noise on cleanup")
	assert_eq(kirby.ability_type, Cat.AbilityType.COPY_CAT)
	assert_eq(cc.cash, 0, "CopyCat resets cash on cleanup")
	assert_eq(cc.trouble, 0, "CopyCat resets noise on cleanup")
	assert_eq(cc.ability_type, Cat.AbilityType.COPY_CAT)
	await free_node(h4)

func test_bongo_cat_set_noise_to_two_all_levels_and_interactions() -> void:
	# 1. Entering at 0 -> +2 Noise, second Bongo at 2 -> +0 Noise (no bust!), dynamic Noise Chance, Rave/DJ synergy, UI badges
	var b1 = load_cat_copy("bongo_cat")
	var b2 = load_cat_copy("bongo_cat")
	var rave = load_cat_copy("rave_cat")
	var dj = load_cat_copy("dj_cat")
	var chill = load_cat_copy("chill_cat")
	var house = _spawn_house([b1, b2, rave, dj, chill], 6)
	await wait_frames(1)

	# Before any Bongo enters (trouble == 0), both outside Bongos count in calculate_trouble_chance()
	assert_eq(house.calculate_trouble_chance(), 2, "At 0 Noise, outside Bongo Cats count as noise-adding draws")

	_admit_specific_cat(house, rave)
	_admit_specific_cat(house, dj)
	var speaker_tex = preload("res://sprites/icons/speaker.png")

	var b1_sp = _admit_specific_cat(house, b1)
	assert_eq(b1.trouble, 2, "Bongo entering at 0 Noise adds +2 Noise")
	assert_eq(house.trouble, 2, "House noise jumps 0 -> 2")
	assert_false(house.day_over, "Jumping 0 -> 2 must NOT bust")
	assert_true(house.get_node("Sounds/Alert").playing, "Jumping 0 -> 2 triggers 2-Noise warning alert")
	assert_true(b1_sp.get_node("NoiseIcon").visible)
	assert_eq(b1_sp.get_node("NoiseIcon").texture, speaker_tex, "Bongo Cat uses standard speaker Noise icon in House")
	assert_true(b1_sp.get_node("NoiseCountLabel").visible, "2-Noise Bongo displays x2 badge")
	assert_eq(b1_sp.get_node("NoiseCountLabel").text, "×2")
	assert_eq(rave.get_popularity(house.cats_inside, house.cat_tower_size), 5, "Rave Cat gains +4 Pop from 2-Noise Bongo (1 + 4)")
	assert_eq(dj.get_cash(house.cats_inside), 4, "DJ Cat gains +$4 Cash from 2-Noise Bongo")

	# Now at 2 Noise, the remaining outside Bongo Cat adds +0 Noise -> Noise Chance drops to 0!
	assert_eq(house.calculate_trouble_chance(), 0, "At 2 Noise, outside Bongo Cat cannot bust and counts as 0 in Noise Chance")

	var b2_sp = _admit_specific_cat(house, b2)
	assert_eq(b2.trouble, 0, "Bongo entering at 2 Noise adds +0 Noise")
	assert_eq(house.trouble, 2, "House noise stays at 2 (no bust!)")
	assert_false(house.day_over, "Second Bongo entering at 2 Noise must NOT bust")
	assert_false(b2_sp.get_node("NoiseIcon").visible, "0-Noise Bongo hides Noise icon in house")
	assert_false(b2_sp.get_node("NoiseCountLabel").visible)

	house.end_day()
	assert_false(b2_sp.get_node("NoiseIcon").visible, "0-Noise Bongo keeps Noise icon hidden during end-of-day scoring")
	await tree.create_timer(0.18).timeout
	assert_eq(b1.trouble, 0, "End-of-day cleanup resets Bongo entered noise back to 0")
	assert_eq(b2.trouble, 0)
	await free_node(house)

	# 2. Entering at 1 Noise -> +1 Noise, and entering at negative noise (-1 and -2) caps at +2 Noise!
	var r1 = load_cat_copy("troublemaker_cat")
	var b_from_1 = load_cat_copy("bongo_cat")
	var h2 = _spawn_house([r1, b_from_1], 5)
	await wait_frames(1)
	var r1_sp = _admit_specific_cat(h2, r1)
	assert_eq(h2.trouble, 1)
	assert_eq(r1_sp.get_node("NoiseIcon").texture, speaker_tex, "Regular noisy cats use standard speaker icon")
	var bf1_sp = _admit_specific_cat(h2, b_from_1)
	assert_eq(b_from_1.trouble, 1, "Bongo entering at 1 Noise adds +1 Noise")
	assert_eq(h2.trouble, 2)
	assert_true(bf1_sp.get_node("NoiseIcon").visible)
	assert_eq(bf1_sp.get_node("NoiseIcon").texture, speaker_tex, "1-Noise Bongo displays standard speaker icon")
	assert_false(bf1_sp.get_node("NoiseCountLabel").visible, "1-Noise Bongo shows speaker without x2 badge")
	h2.boot_cat(b_from_1)
	assert_eq(b_from_1.trouble, 0, "Booting Bongo Cat resets its entered noise immediately")
	await free_node(h2)

	var hp1 = load_cat_copy("headphone_cat")
	var hp2 = load_cat_copy("headphone_cat")
	var b_neg1 = load_cat_copy("bongo_cat")
	var h3 = _spawn_house([hp1, b_neg1], 5)
	await wait_frames(1)
	_admit_specific_cat(h3, hp1)
	assert_eq(h3.trouble, -1)
	_admit_specific_cat(h3, b_neg1)
	assert_eq(b_neg1.trouble, 2, "Bongo entering at -1 Noise caps at +2 Noise")
	assert_eq(h3.trouble, 1, "-1 + 2 = 1 Noise")
	await free_node(h3)

	var b_neg2 = load_cat_copy("bongo_cat")
	var h4 = _spawn_house([hp1.duplicate(true), hp2, b_neg2], 5)
	await wait_frames(1)
	_admit_specific_cat(h4, h4.cats_outside[0])
	_admit_specific_cat(h4, hp2)
	assert_eq(h4.trouble, -2)
	_admit_specific_cat(h4, b_neg2)
	assert_eq(b_neg2.trouble, 2, "Bongo entering at -2 Noise caps at +2 Noise")
	assert_eq(h4.trouble, 0, "-2 + 2 = 0 Noise")
	await free_node(h4)

	# 3. Kirby copying Bongo at 2 Noise adds +0 Noise (safe!); copying after Librarian silence at 0 Noise sets noise to 2!
	var b_src = load_cat_copy("bongo_cat")
	var k1 = load_cat_copy("kirby_cat")
	var k2 = load_cat_copy("kirby_cat")
	var lib = load_cat_copy("therapist_cat")
	var h5 = _spawn_house([b_src, k1, k2, lib], 6)
	await wait_frames(1)
	var bs_sp = _admit_specific_cat(h5, b_src)
	var k1_sp = _admit_specific_cat(h5, k1)
	var k2_sp = _admit_specific_cat(h5, k2)
	var lib_sp = _admit_specific_cat(h5, lib)
	assert_eq(h5.trouble, 2)

	# Kirby 1 copies Bongo while house is at 2 Noise -> +0 Noise, no bust!
	h5._on_click_cat(k1, k1_sp)
	h5._on_click_cat(b_src, bs_sp)
	assert_eq(k1.ability_type, Cat.AbilityType.SET_NOISE_TWO)
	assert_eq(k1.popularity, 7)
	assert_eq(k1.trouble, 0, "Kirby copying Bongo at 2 Noise adds +0 Noise")
	assert_eq(h5.trouble, 2)
	assert_false(h5.day_over, "Kirby copying Bongo at 2 Noise must NOT bust")

	# Librarian silences Bongo -> house drops to 0 Noise; Kirby 2 copies Bongo -> jumps 0 -> 2!
	h5._on_click_cat(lib, lib_sp)
	assert_eq(h5.trouble, 0)
	h5._on_click_cat(k2, k2_sp)
	h5._on_click_cat(b_src, bs_sp)
	assert_eq(k2.trouble, 2, "Kirby copying Bongo at 0 Noise sets noise to 2 (+2)")
	assert_eq(h5.trouble, 2)
	assert_eq(k2_sp.get_node("NoiseIcon").texture, speaker_tex, "Kirby copying Bongo uses standard speaker Noise icon")

	h5.end_day()
	await tree.create_timer(0.18).timeout
	assert_eq(b_src.trouble, 0)
	assert_eq(k1.trouble, 0)
	assert_eq(k2.trouble, 0)
	assert_eq(k2.ability_type, Cat.AbilityType.COPY_CAT)
	await free_node(h5)

	# 4. Non-house card (Shop / Deck / Peek) shows red speaker + "→2" badge and tooltip
	var CatInHouseScene = preload("res://cat_in_house.tscn")
	var card = CatInHouseScene.instantiate()
	card.cat = load_cat_copy("bongo_cat")
	card.interactive_in_house = false
	tree.root.add_child(card)
	await wait_frames(1)
	assert_true(card.get_node("NoiseIcon").visible, "Shop/Deck Bongo shows Noise speaker icon")
	assert_eq(card.get_node("NoiseIcon").texture, speaker_tex, "Shop/Deck Bongo uses standard speaker texture")
	assert_true(card.get_node("NoiseCountLabel").visible, "Shop/Deck Bongo shows ->2 badge")
	assert_eq(card.get_node("NoiseCountLabel").text, "→2")
	assert_contains(card.get_cat_tooltip_text(), "Sets Noise to 2")
	assert_contains(card.get_cat_tooltip_text(), "[color=red]Noise[/color] < 0")
	await free_node(card)

func test_tnr_cat_permanently_removes_quiet_cat_and_respects_restrictions() -> void:
	var tnr = load_cat_copy("tnr_cat")
	var chill = load_cat_copy("chill_cat")
	var fat = load_cat_copy("fat_cat")
	var roomba = load_cat_copy("troublemaker_cat")
	var party = load_cat_copy("party_cat")
	var barista = load_cat_copy("coffee_cat")
	var pm = load_cat_copy("pokemaster_cat")
	var deck: Array[Cat] = [tnr, chill, fat, roomba, party, barista, pm]
	var house = _spawn_house(deck, 10)
	await wait_frames(1)

	var tnr_sp = _admit_specific_cat(house, tnr)
	var chill_sp = _admit_specific_cat(house, chill)
	var fat_sp = _admit_specific_cat(house, fat)
	var roomba_sp = _admit_specific_cat(house, roomba)
	var party_sp = _admit_specific_cat(house, party)
	var barista_sp = _admit_specific_cat(house, barista)
	var pm_sp = _admit_specific_cat(house, pm)
	var poke_sp = house.summon_pokemon_cat(pm_sp, "pikachu_cat")
	assert_not_null(poke_sp, "Summoned Pikachu should appear in house")
	var poke_cat: Cat = poke_sp.cat

	# Enter targeting mode with TNRCat and check target validity
	house._on_click_cat(tnr, tnr_sp)
	assert_true(house.targeting_ability, "TNRCat should enter targeting mode")
	assert_true(house._is_valid_ability_target(tnr, chill), "Chill Cat should be a valid TNR target")
	assert_true(house._is_valid_ability_target(tnr, fat), "Fat Cat should be a valid TNR target")
	assert_false(house._is_valid_ability_target(tnr, tnr), "TNRCat cannot target itself")
	assert_false(house._is_valid_ability_target(tnr, roomba), "Noisy Roomba Cat is not a valid TNR target")
	assert_false(house._is_valid_ability_target(tnr, party), "Star Party Cat is not a valid TNR target")
	assert_false(house._is_valid_ability_target(tnr, poke_cat), "Temporary summoned Pokemon is not in permanent deck")

	# Clicking an invalid target (Roomba) must NOT consume ability or remove Roomba
	house._on_click_cat(roomba, roomba_sp)
	assert_false(tnr.ability_used, "Clicking invalid target must not consume TNRCat ability")
	assert_true(house.cats_inside.has(roomba), "Roomba must remain in house")
	assert_eq(house.permanently_removed_cats.size(), 0)

	# Clicking a valid quiet cat (Chill Cat) removes it from house & permanent deck
	house._on_click_cat(tnr, tnr_sp)
	house._on_click_cat(chill, chill_sp)
	assert_true(tnr.ability_used, "TNRCat ability should be used after valid removal")
	assert_false(house.cats_inside.has(chill), "Chill Cat must be removed from cats_inside")
	assert_false(house.cat_resources.has(chill), "Chill Cat must be removed from house cat_resources")
	assert_true(house.permanently_removed_cats.has(chill), "Chill Cat must be recorded in permanently_removed_cats")
	assert_true(tree.get_nodes_in_group("cat_extra_effects").size() >= 1, "TNR release animation should spawn")

	# Barista Cat refreshes TNRCat so it can remove Fat Cat too
	var refreshed_barista_sp = house._find_sprite_for_cat(barista)
	house._on_click_cat(barista, refreshed_barista_sp)
	assert_false(tnr.ability_used, "Barista Cat should refresh TNRCat")
	var live_tnr_sp = house._find_sprite_for_cat(tnr)
	var live_fat_sp = house._find_sprite_for_cat(fat)
	house._on_click_cat(tnr, live_tnr_sp)
	house._on_click_cat(fat, live_fat_sp)
	assert_true(house.permanently_removed_cats.has(fat), "Refreshed TNRCat should remove Fat Cat permanently")
	assert_eq(house.permanently_removed_cats.size(), 2)
	await free_node(house)

	# Verify Main persists permanent deck removal across days & restores on restart_current_run()
	var MainScene = preload("res://main.tscn")
	var main = MainScene.instantiate()
	tree.root.add_child(main)
	await wait_frames(2)
	var tnr_main = load_cat_copy("tnr_cat")
	main.cats.append(tnr_main)
	var starting_deck_count = main.cats.size()
	var avail_tnr: Array[Cat] = [load_cat_copy("tnr_cat"), load_cat_copy("party_cat")]
	main._on_start_game_start_game(avail_tnr)
	await wait_frames(2)

	var h = main.current_scene
	var target_chill: Cat = null
	for c in h.cats_outside:
		if c.name == "Chill Cat":
			target_chill = c
			break
	assert_not_null(target_chill, "Starting deck should contain Chill Cat")
	var m_tnr_sp = _admit_specific_cat(h, tnr_main)
	var m_chill_sp = _admit_specific_cat(h, target_chill)
	h._on_click_cat(tnr_main, m_tnr_sp)
	h._on_click_cat(target_chill, m_chill_sp)
	assert_true(h.permanently_removed_cats.has(target_chill))

	# End Day -> Shop: main.cats must permanently exclude removed Chill Cat
	main._on_house_switch_scene(false)
	await wait_frames(2)
	assert_eq(main.cats.size(), starting_deck_count - 1, "Main deck count must decrease by 1 permanently after day ends")
	assert_false(main.cats.has(target_chill), "Removed Chill Cat must not remain in Main.cats")

	# Restart Run restores the fresh 10-cat starting deck
	main.restart_current_run()
	await wait_frames(2)
	assert_eq(main.cats.size(), 10, "Restarting run restores full 10-cat starting deck")

func test_vampire_cat_permanently_replaces_in_main_deck() -> void:
	var main = load("res://main.tscn").instantiate()
	tree.root.add_child(main)
	await wait_frames(2)
	var vamp = load_cat_copy("vampire_cat")
	assert_eq(vamp.cost, 7, "Vampire Cat should cost 7")
	main.cats.append(vamp)
	var deck_count: int = main.cats.size()
	var avail: Array[Cat] = [load_cat_copy("vampire_cat"), load_cat_copy("party_cat")]
	main._on_start_game_start_game(avail)
	await wait_frames(2)

	var h = main.current_scene
	var target_roomba: Cat = null
	for c in h.cats_outside:
		if c.name == "Roomba Cat":
			target_roomba = c
			break
	assert_not_null(target_roomba, "Starting deck should contain Roomba Cat")
	var v_sp = _admit_specific_cat(h, vamp)
	var r_sp = _admit_specific_cat(h, target_roomba)
	h._on_click_cat(vamp, v_sp)
	h._on_click_cat(target_roomba, r_sp)

	assert_eq(vamp.popularity, 2, "Vampire Cat permanently steals Roomba's 2 pop")
	assert_true(h.permanently_replaced_cats.has(target_roomba), "Replaced target recorded in permanently_replaced_cats")
	var spawn: Cat = h.permanently_replaced_cats[target_roomba]
	assert_true(spawn.is_vampire_spawn, "Replacement must be a Vampire Spawn")
	assert_eq(spawn.popularity, -1, "Vampire Spawn has -1 pop")
	assert_eq(spawn.trouble, 1, "Vampire Spawn keeps Roomba's noise")

	# End day -> Shop: main.cats must permanently contain the Vampire Spawn instead of Roomba Cat
	main._on_house_switch_scene(false)
	await wait_frames(2)
	assert_eq(main.cats.size(), deck_count, "Deck size stays the same when converting to Vampire Spawn")
	assert_false(main.cats.has(target_roomba), "Original Roomba Cat must be replaced in main.cats")
	assert_true(main.cats.has(spawn), "Vampire Spawn must persist in main.cats after day ends")
	assert_eq(vamp.popularity, 2, "Vampire Cat keeps stolen pop in main.cats")
	await free_node(main)

func test_cat_al_gaib_peek_and_bamboozle_cat_mechanics() -> void:
	# 1. Cat-Al-Gaib: Star Cat with PEEK ability, PEEK_SPICE effect, and Barista refresh
	var gaib = load_cat_copy("cat_al_gaib")
	var barista = load_cat_copy("coffee_cat")
	var bam1 = load_cat_copy("bamboozle_cat")
	var bam2 = load_cat_copy("bamboozle_cat")
	var bam3 = load_cat_copy("bamboozle_cat")
	var r1 = load_cat_copy("troublemaker_cat")
	var r2 = load_cat_copy("troublemaker_cat")
	var h = _spawn_house([gaib, barista, bam1, bam2, bam3, r1, r2], 8)
	await wait_frames(1)

	assert_eq(CatExtraEffects.peek_kind_for_cat(gaib), CatExtraEffects.EffectKind.PEEK_SPICE, "Cat-Al-Gaib uses PEEK_SPICE visual effect")

	# At 0 Noise: only the 2 Roombas count in calculate_trouble_chance(), NOT the 3 BamboozleCats
	assert_eq(h.calculate_trouble_chance(), 2, "At 0 Noise, BamboozleCats do not count in Noise Chance")
	var gaib_sp = _admit_specific_cat(h, gaib)
	var barista_sp = _admit_specific_cat(h, barista)
	var bam1_sp = _admit_specific_cat(h, bam1)
	assert_eq(bam1.trouble, 0, "BamboozleCat entering at 0 Noise adds 0 Noise")
	assert_eq(h.trouble, 0)
	assert_false(bam1_sp.get_node("NoiseIcon").visible, "0-Noise BamboozleCat hides NoiseIcon in house")

	# Bring Noise to 1: remaining BamboozleCats still do NOT count in Noise Chance, and entering adds 0 Noise
	_admit_specific_cat(h, r1)
	assert_eq(h.trouble, 1)
	assert_eq(h.calculate_trouble_chance(), 1, "At 1 Noise, only Roomba counts in Noise Chance (not BamboozleCats)")
	var bam2_sp = _admit_specific_cat(h, bam2)
	assert_eq(bam2.trouble, 0, "BamboozleCat entering at 1 Noise adds 0 Noise")
	assert_eq(h.trouble, 1)
	assert_false(bam2_sp.get_node("NoiseIcon").visible)

	# Bring Noise to 2: remaining outside BamboozleCat NOW counts in Noise Chance!
	_admit_specific_cat(h, r2)
	assert_eq(h.trouble, 2)
	assert_eq(h.calculate_trouble_chance(), 1, "At 2 Noise, outside BamboozleCat counts in Noise Chance")

	# Use Cat-Al-Gaib's PEEK ability -> reveals bam3 at the door!
	h._on_click_cat(gaib, gaib_sp)
	assert_true(gaib.ability_used, "Cat-Al-Gaib Peek marks ability_used")
	assert_eq(h.next_cat, bam3, "Cat-Al-Gaib peeks the remaining BamboozleCat at the door")
	# Barista refreshes Cat-Al-Gaib!
	h._on_click_cat(barista, barista_sp)
	assert_false(gaib.ability_used, "Barista refreshes Cat-Al-Gaib's Peek ability")

	# Admit peeked BamboozleCat at 2 Noise -> BAMBOOZLED!
	h.open_door()
	await wait_frames(1)
	assert_eq(bam3.trouble, 1, "BamboozleCat entering at 2 Noise adds +1 Noise")
	assert_eq(h.trouble, 3)
	assert_true(h.day_over, "BamboozleCat entering at 2 Noise busts the day")
	assert_true(h.bamboozled_bust, "House flags bamboozled_bust = true")
	assert_true(h.get_node("TroublePanel").visible)
	assert_eq(h.get_node("TroublePanel/TroubleCard/BustTitle").text, "BAMBOOZLED!", "Noise bust banner shows BAMBOOZLED!")
	assert_contains(h.get_node("TroublePanel/TroubleCard/BustSubtitle").text, "BamboozleCat")

	h.end_day()
	await tree.create_timer(0.18).timeout
	assert_eq(bam3.trouble, 0, "Cleanup resets BamboozleCat entered trouble back to 0")
	await free_node(h)

	# 2. Normal Roomba bust still shows "You woke me up!!" (not BAMBOOZLED!)
	var h_norm = _spawn_house([load_cat_copy("troublemaker_cat"), load_cat_copy("troublemaker_cat"), load_cat_copy("troublemaker_cat")], 5)
	await wait_frames(1)
	for _i in range(3):
		h_norm.open_door()
	await wait_frames(1)
	assert_true(h_norm.day_over)
	assert_false(h_norm.bamboozled_bust)
	assert_eq(h_norm.get_node("TroublePanel/TroubleCard/BustTitle").text, "You woke me up!!")
	await free_node(h_norm)

	# 3. Shop/Deck BamboozleCat card shows red NoiseIcon + "@2" badge + tooltip, and RunStatsGraph shows BAMBOOZLED
	var CatInHouseScene = preload("res://cat_in_house.tscn")
	var card = CatInHouseScene.instantiate()
	card.cat = load_cat_copy("bamboozle_cat")
	card.interactive_in_house = false
	tree.root.add_child(card)
	await wait_frames(1)
	assert_true(card.get_node("NoiseIcon").visible, "Shop/Deck BamboozleCat shows Noise speaker icon")
	assert_true(card.get_node("NoiseCountLabel").visible, "Shop/Deck BamboozleCat shows @2 badge")
	assert_eq(card.get_node("NoiseCountLabel").text, "@2")
	assert_contains(card.get_cat_tooltip_text(), "+1 Noise at 2/3")
	await free_node(card)

	var RunStatsGraphScript = preload("res://run_stats_graph.gd")
	var rs = RunStats.new()
	rs.record_day_house(4, 0, 0, true, false, "", 0, "bamboozled")
	var graph = RunStatsGraphScript.new()
	tree.root.add_child(graph)
	graph.set_run_stats(rs)
	await wait_frames(1)
	assert_contains(graph.build_day_tooltip_text(0), "× BAMBOOZLED", "Timeline tooltip displays BAMBOOZLED for bamboozled bust")
	await free_node(graph)

func test_librarian_cat_pop_penalty_excludes_already_silenced_and_unshaken_maracas() -> void:
	var lib1 = load_cat_copy("therapist_cat")
	var lib2 = load_cat_copy("therapist_cat")
	var copy = load_cat_copy("copy_cat")
	var r1 = load_cat_copy("troublemaker_cat")
	var r2 = load_cat_copy("troublemaker_cat")
	var r3 = load_cat_copy("troublemaker_cat")
	var m_unshaken = load_cat_copy("maracas_cat")
	var house = _spawn_house([lib1, lib2, copy, r1, r2, r3, m_unshaken], 8)
	await wait_frames(1)

	var lib1_sp = _admit_specific_cat(house, lib1)
	var lib2_sp = _admit_specific_cat(house, lib2)
	var copy_sp = _admit_specific_cat(house, copy)
	_admit_specific_cat(house, r1)
	_admit_specific_cat(house, r2)
	_admit_specific_cat(house, m_unshaken)

	# 1. lib1 silences r1, r2 (noisy) and leaves m_unshaken (0 noise) unsilenced -> -2 Pop penalty (2 -> 0)
	house._on_click_cat(lib1, lib1_sp)
	assert_true(r1.silenced and r2.silenced)
	assert_false(m_unshaken.silenced, "Librarian does not silence unshaken 0-noise Maracas")
	assert_eq(lib1.popularity, 0, "Librarian loses -2 Pop for 2 noisy cats, ignoring unshaken 0-noise Maracas")
	assert_eq(lib1_sp.get_node("PopularityLabel").text, "0", "Librarian label updates immediately after silence")

	# 2. lib2 silences again with zero newly-silenced noisy cats -> stays at +2 Pop!
	house._on_click_cat(lib2, lib2_sp)
	assert_eq(lib2.popularity, 2, "Second Librarian takes 0 Pop penalty for already-silenced cats")

	# 3. CopyCat copies Librarian, r3 enters (+1 noise), CopyCat silences r3 -> CopyCat loses -1 Pop (3 -> 2)
	house._on_click_cat(copy, copy_sp)
	house._on_click_cat(lib1, lib1_sp)
	_admit_specific_cat(house, r3)
	house._on_click_cat(copy, copy_sp)
	assert_true(r3.silenced)
	assert_eq(copy.popularity, 2, "CopyCat copying Librarian loses -1 Pop for silencing 1 new noisy cat")

	house.end_day()
	await tree.create_timer(house.score_animation_delay * 2 + 0.08).timeout
	assert_eq(lib1.popularity, 2, "lib1 Pop restores to 2 after cleanup")
	assert_eq(copy.popularity, 3, "CopyCat Pop restores to 3 after cleanup")
	await free_node(house)

func test_house_wall_color_presets_wheel_and_persistence() -> void:
	var sm = tree.root.get_node("SaveManager")
	var bc = tree.root.get_node("BackendClient")
	sm.reset()
	bc.reset()

	# Reset to default Soft Sage Green (#8CA98C) and verify constants + normalization
	assert_eq(GameConstants.DEFAULT_WALL_COLOR, "#8CA98C", "Default wall color must be Soft Sage Green")
	assert_eq(GameConstants.WALL_COLOR_PRESETS.size(), 20, "Must expose exactly 20 curated wall color presets")
	assert_eq(GameConstants.normalize_wall_color("526980"), "#526980")
	assert_eq(GameConstants.normalize_wall_color("not-a-color"), "#8CA98C")
	assert_eq(GameConstants.get_wall_color_preset_name("#8CA98C"), "Soft Sage Green")
	assert_eq(GameConstants.get_wall_color_preset_name("#123456"), "Custom")

	var house = _spawn_house([load_cat_copy("chill_cat")], 5)
	await wait_frames(1)

	# 1. Verify 2-layer house background and default Soft Sage Green tint
	var bg: Sprite2D = house.get_node_or_null("Background")
	assert_not_null(bg, "Background Sprite2D must exist")
	assert_not_null(bg.get_node_or_null("RoomForeground"), "RoomForeground layer must exist")
	assert_eq("#" + bg.self_modulate.to_html(false).to_upper(), "#8CA98C", "Default wall tint must be Soft Sage Green")

	# 2. Verify all 20 preset buttons exist inside Settings and clicking one tints wall + persists + syncs DB
	var presets_grid = house.get_node_or_null("Settings/WallColorPresets")
	assert_not_null(presets_grid, "Settings must contain WallColorPresets grid")
	assert_eq(presets_grid.get_child_count(), 20, "WallColorPresets grid must contain 20 swatch buttons")

	var navy_btn: Button = presets_grid.get_node_or_null("Swatch_526980")
	assert_not_null(navy_btn, "Deep Slate Navy preset button must exist")
	navy_btn.pressed.emit()
	assert_eq(sm.get_wall_color(), "#526980", "Clicking preset updates SaveManager wall color")
	assert_eq("#" + bg.self_modulate.to_html(false).to_upper(), "#526980", "Clicking preset updates Background self_modulate")
	assert_eq(navy_btn.text, "✓", "Active preset shows checkmark")
	assert_contains(house.get_node("Settings/WallColorValueLabel").text, "Deep Slate Navy")
	assert_true("#526980" in bc.synced_wall_colors, "Selecting a preset syncs wall color to BackendClient")

	# 3. Verify Color Wheel toggle + custom hex selection updates wall live and flushes on close
	var wheel_btn: Button = house.get_node_or_null("Settings/ColorWheelButton")
	var wheel_panel: Panel = house.get_node_or_null("WallColorWheelPanel")
	var picker: ColorPicker = house.get_node_or_null("WallColorWheelPanel/WallColorPicker")
	assert_not_null(wheel_btn)
	assert_not_null(wheel_panel)
	assert_not_null(picker)
	assert_false(wheel_panel.visible, "Color wheel starts closed")
	wheel_btn.button_pressed = true
	assert_true(wheel_panel.visible, "Toggling ColorWheelButton opens floating Color Wheel")

	picker.color = Color.html("#AB45CD")
	picker.color_changed.emit(picker.color)
	assert_eq(sm.get_wall_color(), "#AB45CD", "Custom color wheel selection persists in SaveManager")
	assert_eq("#" + bg.self_modulate.to_html(false).to_upper(), "#AB45CD", "Custom color updates wall live")
	assert_contains(house.get_node("Settings/WallColorValueLabel").text, "Custom (#AB45CD)")

	# 4. Closing Settings hides Color Wheel & flushes custom color to backend; Reset restores Soft Sage Green
	house._on_exit_settings_pressed()
	assert_false(wheel_panel.visible, "Closing Settings closes Color Wheel popup")
	assert_true("#AB45CD" in bc.synced_wall_colors, "Closing Settings flushes custom wall color to BackendClient")
	var reset_btn: Button = house.get_node("Settings/WallColorResetButton")
	reset_btn.pressed.emit()
	assert_eq(sm.get_wall_color(), "#8CA98C", "Reset restores Soft Sage Green")

	# 5. Remote stats restore updates live house wall via wall_color_changed signal
	sm.apply_remote_stats({"wall_color": "#C4846F"}, false)
	assert_eq(sm.get_wall_color(), "#C4846F", "apply_remote_stats restores valid remote wall_color")
	assert_eq("#" + bg.self_modulate.to_html(false).to_upper(), "#C4846F", "Live house listens to wall_color_changed signal")

	await free_node(house)

func test_cat_in_house_4a_split_pills_and_zero_hiding() -> void:
	var fortune = load_cat_copy("fortune_cat")     # 0 Pop, +3 Cash
	var love = load_cat_copy("love_cat")           # +3 Pop, 0 Cash
	var party = load_cat_copy("party_cat")         # 0 Pop, 0 Cash, Star
	var clown = load_cat_copy("clown_cat")         # 0+ Pop, -1 Cash
	var pirate = load_cat_copy("pirate_cat")       # -3 Pop, +5 Cash
	var cookie = load_cat_copy("cookie_cat")       # +4 Pop, +3 Cash, +1 Noise
	var bongo = load_cat_copy("bongo_cat")         # +6 Pop, 0 Cash, x2 Noise at 0 noise
	var quiet = load_cat_copy("quiet_cat")         # 0 Pop, 0 Cash, -1 Quiet
	var gaib = load_cat_copy("cat_al_gaib")        # +1 Pop, 0 Cash, Star + Peek Ability
	var lib = load_cat_copy("therapist_cat")       # +2 Pop -> 0 Pop after silencing 2 noisy cats

	var deck: Array[Cat] = [bongo, quiet, cookie, fortune, love, party, clown, pirate, gaib, lib]
	var house = _spawn_house(deck, 12)
	await wait_frames(1)

	var bongo_sp = _admit_specific_cat(house, bongo)
	var quiet_sp = _admit_specific_cat(house, quiet)
	var cookie_sp = _admit_specific_cat(house, cookie)
	var fortune_sp = _admit_specific_cat(house, fortune)
	var love_sp = _admit_specific_cat(house, love)
	var party_sp = _admit_specific_cat(house, party)
	var clown_sp = _admit_specific_cat(house, clown)
	var pirate_sp = _admit_specific_cat(house, pirate)
	var gaib_sp = _admit_specific_cat(house, gaib)
	var lib_sp = _admit_specific_cat(house, lib)
	await wait_frames(1)

	# 1. Zero hiding: Fortune hides Pop, Love hides Cash, Party hides both
	assert_false(fortune_sp.get_node("PopPill").visible, "0-Pop Fortune hides PopPill")
	assert_false(fortune_sp.get_node("PopularityLabel").visible, "0-Pop Fortune hides PopularityLabel")
	assert_true(fortune_sp.get_node("CashPill").visible, "Positive-Cash Fortune shows CashPill")
	assert_eq(fortune_sp.get_node("CashLabel").text, "$3")

	assert_true(love_sp.get_node("PopPill").visible, "Positive-Pop Love shows PopPill")
	assert_eq(love_sp.get_node("PopularityLabel").text, "3")
	assert_false(love_sp.get_node("CashPill").visible, "0-Cash Love hides CashPill")
	assert_false(love_sp.get_node("CashLabel").visible, "0-Cash Love hides CashLabel")

	assert_false(party_sp.get_node("PopPill").visible, "0/0 Party hides PopPill")
	assert_false(party_sp.get_node("CashPill").visible, "0/0 Party hides CashPill")
	assert_true(party_sp.get_node("StarIcon").visible, "Party keeps StarIcon visible")

	# 2. 0+ Pop (Clown) must NEVER be hidden; negative Pop (Pirate) & negative Cash (Clown) format cleanly
	assert_true(clown_sp.get_node("PopPill").visible, "0+ Clown keeps PopPill visible")
	assert_eq(clown_sp.get_node("PopularityLabel").text, "0+")
	assert_true(clown_sp.get_node("CashPill").visible, "Negative-Cash Clown shows CashPill")
	assert_eq(clown_sp.get_node("CashLabel").text, "-$1")

	assert_true(pirate_sp.get_node("PopPill").visible, "Negative-Pop Pirate shows PopPill")
	assert_eq(pirate_sp.get_node("PopularityLabel").text, "-3")
	assert_eq(pirate_sp.get_node("CashLabel").text, "$5")

	# 3. Repeated refresh_display() must remain idempotent (never duplicates $ or +)
	cookie_sp.refresh_display()
	cookie_sp.refresh_display()
	clown_sp.refresh_display()
	clown_sp.refresh_display()
	assert_eq(cookie_sp.get_node("CashLabel").text, "$3", "Repeated refresh_display does not duplicate $")
	assert_eq(clown_sp.get_node("CashLabel").text, "-$1", "Repeated refresh_display keeps -$1 stable")
	assert_eq(clown_sp.get_node("PopularityLabel").text, "0+", "Repeated refresh_display keeps 0+ stable")

	# 4. Corner badge separation & multi-noise capsule sizing
	assert_true(cookie_sp.get_node("NoiseBadge").visible, "Noisy Cookie shows red NoiseBadge")
	assert_eq(cookie_sp.get_node("NoiseBadge").size, Vector2(32, 32), "1-Noise pill is a 32x32 circle")
	assert_true(quiet_sp.get_node("NoiseBadge").visible, "Quiet Sshhh shows green NoiseBadge")
	assert_eq(quiet_sp.get_node("NoiseBadge").size, Vector2(32, 32), "Quiet pill is a 32x32 circle")
	assert_true(bongo_sp.get_node("NoiseBadge").visible, "2-Noise Bongo shows expanded NoiseBadge capsule")
	assert_true(bongo_sp.get_node("NoiseBadge").size.x > 50.0, "x2 Noise capsule expands leftward cleanly")
	assert_eq(bongo_sp.get_node("NoiseCountLabel").text, "×2")
	assert_true(gaib_sp.get_node("AbilityBadge").visible, "Active Cat-Al-Gaib shows top-left cyan AbilityBadge")
	assert_true(gaib_sp.get_node("AbilityBadge").position.x < 40.0 and gaib_sp.get_node("AbilityBadge").position.y >= 6.0 and gaib_sp.get_node("AbilityBadge").position.y < 30.0, "AbilityBadge sits cleanly inside top-left without spilling above card edge")
	assert_true(cookie_sp.get_node("NoiseBadge").position.x < 40.0 and cookie_sp.get_node("NoiseBadge").position.y >= 6.0 and cookie_sp.get_node("NoiseBadge").position.y < 30.0, "NoiseBadge shares the clean top-left slot with AbilityBadge")

	# 5. Dynamic mid-day hide when Librarian drops from 2 Pop to 0 Pop after silencing 2 noisy cats
	assert_true(lib_sp.get_node("PopPill").visible, "Librarian starts with 2 Pop pill visible")
	house._on_click_cat(lib, lib_sp)
	assert_eq(lib_sp.get_node("PopularityLabel").text, "0")
	assert_false(lib_sp.get_node("PopPill").visible, "Librarian hides PopPill when Pop drops to 0")
	assert_false(bongo_sp.get_node("NoiseBadge").visible, "Silenced Bongo hides NoiseBadge")
	assert_false(cookie_sp.get_node("NoiseBadge").visible, "Silenced Cookie hides NoiseBadge")
	assert_true(bongo_sp.get_node("SilencedBadge").visible, "Silenced Bongo displays SilencedBadge")
	assert_eq(bongo_sp.get_node("SilencedBadge/SilencedIcon").size, Vector2(18, 18), "SilencedIcon stays clamped inside 32x32 SilencedBadge")
	assert_true(cookie_sp.get_node("SilencedBadge").visible, "Silenced Cookie displays SilencedBadge")
	assert_true(lib_sp.get_node("SpentAbilityBadge").visible, "Spent Librarian displays SpentAbilityBadge")

	# 6. Scoring Pop & Cash flashes the corresponding left pills and restores cleanly
	assert_false(cookie_sp.is_pop_pill_flashing())
	assert_false(cookie_sp.is_cash_pill_flashing())
	cookie_sp.score_popularity_animation(0, 0.08)
	assert_false(cookie_sp.is_pop_pill_flashing(), "0 Pop must not flash PopPill")
	cookie_sp.score_popularity_animation(4, 0.08)
	assert_true(cookie_sp.is_pop_pill_flashing(), "Positive Pop scoring flashes PopPill")
	assert_false(cookie_sp.is_cash_pill_flashing(), "Pop scoring does not flash CashPill")
	clown_sp.score_cash_animation(-1, 0.08)
	assert_true(clown_sp.is_cash_pill_flashing(), "Negative Cash scoring flashes CashPill")
	fortune_sp.score_cash_animation(3, 0.08)
	assert_true(fortune_sp.is_cash_pill_flashing(), "Positive Cash scoring flashes CashPill")
	await tree.create_timer(0.14).timeout
	assert_false(cookie_sp.is_pop_pill_flashing(), "PopPill flash finishes and clears flag")
	assert_false(clown_sp.is_cash_pill_flashing(), "Negative CashPill flash finishes and clears flag")
	assert_false(fortune_sp.is_cash_pill_flashing(), "Positive CashPill flash finishes and clears flag")
	assert_eq(cookie_sp.get_node("PopPill").scale, Vector2.ONE, "PopPill scale resets cleanly after flash")
	assert_eq(fortune_sp.get_node("CashPill").scale, Vector2.ONE, "CashPill scale resets cleanly after flash")

	await free_node(house)

func test_photographer_and_fetch_roomba_update_projected_hud_immediately() -> void:
	# Reproduces live-speed (score_animation_delay = 1.3s) Photographer Cat on a Pop+Cash cat
	# (Witch-buffed DJ Cat) followed immediately by Fetch Roomba Cat, View Shop, and Win Game!
	var dj = load_cat_copy("dj_cat") # 0 pop, 0+ cash (+2/noise)
	dj.popularity = 5 # Witch-buffed so DJ Cat has BOTH Pop (+5) and Cash (+$2 / +$4)
	var photo = load_cat_copy("photographer_cat") # 1 pop, -1 cash
	var witch = load_cat_copy("witch_cat") # 0 pop, -1 cash
	var fat = load_cat_copy("fat_cat") # 0 pop, +1 cash
	var roomba1 = load_cat_copy("troublemaker_cat") # 2 pop, +1 noise
	var roomba2 = load_cat_copy("troublemaker_cat") # 2 pop, +1 noise
	var cowboy = load_cat_copy("cowboy_cat") # 0 pop, 0 cash, star, FETCH
	var sus = load_cat_copy("amogus_cat") # PEEK
	var chill = load_cat_copy("chill_cat")
	var deck: Array[Cat] = [dj, photo, witch, fat, roomba1, roomba2, cowboy, sus, chill]
	var house = _spawn_house(deck, 10, 40, 20)
	house.score_animation_delay = 1.3 # Real gameplay timing!
	await wait_frames(1)

	var dj_sp = _admit_specific_cat(house, dj)
	var photo_sp = _admit_specific_cat(house, photo)
	_admit_specific_cat(house, witch)
	_admit_specific_cat(house, fat)
	_admit_specific_cat(house, roomba1)
	var cowboy_sp = _admit_specific_cat(house, cowboy)
	var sus_sp = _admit_specific_cat(house, sus)
	# Board before photo: DJ (5 pop, $2), Photo (1 pop, -$1), Witch (-$1), Fat (+$1), Roomba1 (2 pop), Cowboy (0), Sus (2 pop)
	# Projected Pop = 5 + 1 + 2 + 2 = +10; Projected Cash = 2 - 1 - 1 + 1 = +1
	assert_eq(dj_sp.get_node("CashLabel").text, "$2+")
	assert_contains(dj_sp.get_cat_tooltip_text(), "+$2+", "In-house DJ Cat tooltip displays live synergy Cash matching its pill")
	assert_contains(dj_sp.get_cat_tooltip_text(), "Live Synergy", "In-house DJ Cat tooltip shows live synergy breakdown")
	assert_contains(house.get_node("UI/Popularity").text, "40 / 65")
	assert_contains(house.get_node("UI/Popularity").text, "+10")
	assert_contains(house.get_node("UI/Cash").text, "$20 / $30")
	assert_contains(house.get_node("UI/Cash").text, "+$1")

	# 1. Photographer snaps Witch-buffed DJ Cat -> BOTH Pop (+5) and Cash (+$2) must update HUD IMMEDIATELY
	# (not lag 1.46s / 2.76s behind while the Polaroid & Pop/Cash animations play!)
	house._on_click_cat(photo, photo_sp)
	house._on_click_cat(dj, dj_sp)
	assert_eq(house.total_pop, 45, "Photographer commits Pop immediately")
	assert_eq(house.total_cash, 22, "Photographer commits Cash immediately (no 1.3s split behind Pop)")
	assert_contains(house.get_node("UI/Popularity").text, "45 / 65", "HUD banked Pop updates immediately on snap")
	assert_contains(house.get_node("UI/Popularity").text, "+10", "HUD keeps projected Pop delta immediately on snap")
	assert_contains(house.get_node("UI/Cash").text, "$22 / $30", "HUD banked Cash updates immediately on snap")
	assert_contains(house.get_node("UI/Cash").text, "+$1", "HUD keeps projected Cash delta immediately on snap")
	assert_true(house.get_node("UI/CashBarBg/CashBarPending").visible, "Cash pending bar remains visible")
	assert_true(photo_sp.get_node("SpentAbilityBadge").visible, "Spent active cat shows SpentAbilityBadge in house")

	# 2. Peek Chill Cat at the door, then Fetch Roomba #2 via Cowboy Cat ->
	# Peeked Chill stays at the door, DJ jumps to $4+, and projected Cash jumps immediately from +1 to +3!
	house.next_cat = chill
	house.cats_outside.erase(chill)
	house._on_click_cat(cowboy, cowboy_sp)
	house._on_view_deck_picked_cat(roomba2)
	assert_eq(house.next_cat, chill, "Fetching another cat must not overwrite or drop a peeked cat at the door")
	assert_eq(dj_sp.get_node("CashLabel").text, "$4+", "DJ Cat badge updates immediately to $4+ after fetching Roomba")
	assert_contains(house.get_node("UI/Cash").text, "$22 / $30", "Banked Cash stays 22 after fetching Roomba")
	assert_contains(house.get_node("UI/Cash").text, "+$3", "Projected Cash updates immediately from +1 to +3 with DJ Cat's new value")
	assert_contains(house.get_node("UI/Popularity").text, "+12", "Projected Pop updates immediately (+2 from Roomba2)")

	# 3. View Shop opened while Photographer animations are still running shows exact up-to-date totals
	house.view_shop()
	var budget_txt: String = house.get_node("ViewShop/HeaderPanel/BudgetSummaryLabel").text
	assert_contains(budget_txt, "45 + 12", "View Shop shows live banked + projected Pop")
	assert_contains(budget_txt, "$22 + $3", "View Shop shows live banked + projected Cash")

	# 4. Direct score_cat with 1.3s delay also updates BOTH Pop & Cash on HUD & open View Shop immediately!
	house.score_cat(dj_sp, 1.3)
	assert_eq(house.total_pop, 50)
	assert_eq(house.total_cash, 26)
	assert_contains(house.get_node("UI/Popularity").text, "50 / 65")
	assert_contains(house.get_node("UI/Cash").text, "$26 / $30")
	assert_contains(house.get_node("UI/Cash").text, "+$3")
	var live_budget_txt: String = house.get_node("ViewShop/HeaderPanel/BudgetSummaryLabel").text
	assert_contains(live_budget_txt, "$26 + $3", "Open View Shop budget updates live when score_cat runs")

	# Suppress unused variable warning for sus_sp
	assert_not_null(sus_sp)
	house.get_node("ViewShop").clean_up()
	await free_node(house)

func test_schrodinger_cat_counts_as_half_in_noise_chance() -> void:
	var sch1 = load_cat_copy("shrodinger_cat")
	var sch2 = load_cat_copy("shrodinger_cat")
	var roomba = load_cat_copy("troublemaker_cat")
	var chill = load_cat_copy("chill_cat")
	# Simulate a Schrödinger's cat that previously rolled dead (trouble = 1) vs alive (trouble = 0)
	sch1.alive = true
	sch1.trouble = 0
	sch2.alive = false
	sch2.trouble = 1

	var house = _spawn_house([sch1, sch2, roomba, chill], 6)
	await wait_frames(1)

	# 2 Schrödinger's cats (0.5 + 0.5) + 1 Roomba (1.0) = 2.0 / 4 -> formatted as "Risk: 2/4"
	assert_eq(house.calculate_trouble_chance(), 2.0, "Two Schrödingers + Roomba equals 2.0 noise chance")
	assert_contains(house.get_node("UI/TroubleChanceLabel").text, "Risk: 2/4")
	assert_false(house.get_node("UI/TroubleChanceLabel").text.contains("2.0"), "Whole noise chance renders without .0")

	# Admit one Schrödinger -> force alive = true so noise stays 0 (< 2) while testing Risk: mode
	_admit_specific_cat(house, sch1)
	sch1.alive = true
	sch1.trouble = 0
	house.update_stats()
	assert_eq(house.calculate_trouble_chance(), 1.5, "One Schrödinger + Roomba equals 1.5 noise chance")
	assert_contains(house.get_node("UI/TroubleChanceLabel").text, "Risk: 1.5/3")

	# Admit Roomba -> total noise = 1 (< 2), only 1 Schrödinger (whose trouble was 1!) + 1 Chill left -> Risk: 0.5/2
	_admit_specific_cat(house, roomba)
	assert_eq(house.calculate_trouble_chance(), 0.5, "Single outside Schrödinger equals 0.5 noise chance even if trouble was 1")
	assert_contains(house.get_node("UI/TroubleChanceLabel").text, "Risk: 0.5/2")

	# If sch1 had rolled dead (noise == 2), meter switches to Bust Chance: 25% (0.5 / 2)
	sch1.alive = false
	sch1.trouble = 1
	house.update_stats()
	assert_contains(house.get_node("UI/TroubleChanceLabel").text, "Bust Chance: 25%")

	# If Schrödinger outside was silenced, it contributes 0.0 noise chance (Bust Chance: 0% at 2 noise, Risk: 0/2 at 1 noise)
	sch2.silenced = true
	house.update_stats()
	assert_eq(house.calculate_trouble_chance(), 0.0, "Silenced outside Schrödinger equals 0.0 noise chance")
	assert_contains(house.get_node("UI/TroubleChanceLabel").text, "Bust Chance: 0%")
	sch1.alive = true
	sch1.trouble = 0
	house.update_stats()
	assert_contains(house.get_node("UI/TroubleChanceLabel").text, "Risk: 0/2")

	await free_node(house)

func test_bust_salvage_pick_one_any_scoring_overflow_and_final_day() -> void:
	# 1. Noise Bust: DJ Cat counts all 3 Noise (+$6), CatJam counts all 3 CatJams (+3 Pop),
	#    hover previews live stats on banner & HUD, and busting cat itself is pickable.
	var cj1 = load_cat_copy("catjam")
	var cj2 = load_cat_copy("catjam")
	var cj3 = load_cat_copy("catjam")
	var dj = load_cat_copy("dj_cat")
	var r1 = load_cat_copy("troublemaker_cat")
	var r2 = load_cat_copy("troublemaker_cat")
	var r3 = load_cat_copy("troublemaker_cat")
	var h1 = _spawn_house([cj1, cj2, cj3, dj, r1, r2, r3], 8, 10, 4, 3)
	await wait_frames(1)
	for c in [cj1, cj2, cj3, dj, r1, r2, r3]:
		_admit_specific_cat(h1, c)
	assert_true(h1.day_over, "3 noise triggers bust")
	assert_true(h1.bust_salvage_active, "Bust enters pick-1 salvage mode")
	assert_eq(h1.cat_sprites.size(), 7)
	for sp in h1.cat_sprites:
		assert_true(sp.is_valid_target(), "Every cat on the tower (including busting Roomba) is pickable")

	# Hover CatJam -> banner previews +4 P (base 1 + 3 CatJams on tower)
	var cj_sp = h1.cat_sprites[0]
	h1._on_cat_hover_changed(cj_sp, true)
	assert_contains(h1.get_node("TroublePanel/TroubleCard/BustSubtitle").text, "+4 P", "Hovering CatJam previews synergy Pop counting all 3 CatJams")

	# Hover DJ Cat -> banner previews +$6 Cash (counts all 3 Noise on tower!)
	var dj_sp = h1.cat_sprites[3]
	h1._on_cat_hover_changed(dj_sp, true)
	assert_contains(h1.get_node("TroublePanel/TroubleCard/BustSubtitle").text, "+$6 Cash", "Hovering DJ Cat previews +$6 Cash at 3 Noise")
	assert_contains(h1.get_node("UI/Cash").text, "+$6", "Hovering DJ Cat previews +$6 Cash in right-rail HUD")

	var cj_start_x: float = cj_sp.position.x
	var dj_start_x: float = dj_sp.position.x
	var ended1 := []
	h1.scene_ended.connect(func(lost): ended1.append(lost))
	h1._on_click_cat(dj, dj_sp)
	await tree.create_timer(0.22).timeout
	assert_eq(h1.salvaged_cat, dj)
	assert_eq(h1.scored_cash, 6, "Picking DJ Cat at 3 Noise scores +$6 Cash")
	assert_eq(h1.total_cash, 10, "Rescued Cash added to banked total_cash")
	assert_eq(h1.scored_pop, 0)
	assert_true(absf(cj_sp.position.x - cj_start_x) > 100.0, "Other cats flee off the tower while rescued cat scores")
	assert_true(absf(dj_sp.position.x - dj_start_x) < 1.0, "Rescued cat stays on its perch while others flee")
	assert_eq(ended1, [true], "Noise bust auto-advances after concurrent score + flee animation")
	await free_node(h1)

	# 2. Active / Enter abilities (Love Cat, King Cat, Alien Cat) do NOT fire on bust salvage
	var love = load_cat_copy("love_cat")
	var king = load_cat_copy("king_cat")
	var alien = load_cat_copy("alien_cat")
	var n1 = load_cat_copy("troublemaker_cat")
	var n2 = load_cat_copy("troublemaker_cat")
	var n3 = load_cat_copy("troublemaker_cat")
	var extra1 = load_cat_copy("chill_cat")
	var extra2 = load_cat_copy("fat_cat")
	var h2 = _spawn_house([love, king, alien, n1, n2, n3, extra1, extra2], 8, 5, 2, 4)
	await wait_frames(1)
	# Place Love/King/Alien/Roombas without triggering extra_cat chains during setup
	h2.cats_outside.erase(love)
	h2.cats_inside.append(love)
	h2.display_cat_new(love, 0)
	h2.cats_outside.erase(king)
	h2.cats_inside.append(king)
	h2.display_cat_new(king, 1)
	h2.cats_outside.erase(alien)
	h2.cats_inside.append(alien)
	h2.display_cat_new(alien, 2)
	for n in [n1, n2, n3]:
		_admit_specific_cat(h2, n)
	assert_true(h2.bust_salvage_active)
	var inside_before: int = h2.cats_inside.size()
	var outside_before: int = h2.cats_outside.size()
	var ended2 := []
	h2.scene_ended.connect(func(lost): ended2.append(lost))
	h2._on_click_cat(love, h2.cat_sprites[0])
	await tree.create_timer(0.22).timeout
	assert_eq(h2.scored_pop, 3, "Picking Love Cat scores only its base +3 Pop")
	assert_eq(h2.scored_cash, 0)
	assert_eq(h2.cats_inside.size(), inside_before, "Love Cat must NOT summon an extra cat on bust salvage")
	assert_eq(h2.cats_outside.size(), outside_before, "cats_outside unchanged when picking Love Cat on bust")
	assert_eq(ended2, [true])
	await free_node(h2)

	# 3. Tower Crash (Stack Overflow) also lets player pick 1 cat (CatJam counts all CatJams) before collapsing
	var oc1 = load_cat_copy("catjam")
	var oc2 = load_cat_copy("catjam")
	var oc3 = load_cat_copy("chill_cat")
	var oc4 = load_cat_copy("fat_cat")
	var oc5 = load_cat_copy("cookie_cat")
	var oc6 = load_cat_copy("chill_cat")
	var h3 = _spawn_house([oc1, oc2, oc3, oc4, oc5, oc6], 5, 8, 1, 5)
	await wait_frames(1)
	for c in [oc1, oc2, oc3, oc4, oc5]:
		_admit_specific_cat(h3, c)
	h3._trigger_tower_overflow(oc5)
	assert_true(h3.house_full, "Tower overflow sets house_full")
	assert_true(h3.bust_salvage_active, "Tower overflow enters pick-1 salvage mode")
	assert_true(h3.get_node("OverflowCard").visible, "Compact OverflowCard banner shown on tower crash")
	assert_true(absf(h3.get_node("CatTower/Pivot").rotation_degrees) < 10.0, "Tower stays upright (wobbling) until player picks 1 cat")
	var ended3 := []
	h3.scene_ended.connect(func(lost): ended3.append(lost))
	h3._on_click_cat(oc1, h3.cat_sprites[0])
	await tree.create_timer(0.25).timeout
	assert_eq(h3.scored_pop, 3, "Picked CatJam on Tower Crash counts both CatJams on tower (1 + 2 = +3 Pop)")
	assert_eq(h3.total_pop, 11)
	assert_true(h3.get_node("CatTower/Pivot").rotation_degrees > 10.0, "Tower collapses after rescued cat scores")
	assert_eq(ended3, [true], "Tower Crash auto-advances after score + collapse beat")
	await free_node(h3)

	# 4. Final Day (Day 25) bust skips pick-1 salvage and auto-advances straight to Game Over
	var f1 = load_cat_copy("troublemaker_cat")
	var f2 = load_cat_copy("troublemaker_cat")
	var f3 = load_cat_copy("troublemaker_cat")
	var h4 = _spawn_house([f1, f2, f3], 5, 12, 3, GameConstants.MAX_DAYS)
	await wait_frames(1)
	var ended4 := []
	h4.scene_ended.connect(func(lost): ended4.append(lost))
	for c in [f1, f2, f3]:
		_admit_specific_cat(h4, c)
	assert_true(h4.day_over, "Day 25 3-noise bust ends the day")
	assert_false(h4.bust_salvage_active, "Day 25 bust skips pick-1 salvage mode")
	await tree.create_timer(0.22).timeout
	assert_eq(h4.scored_pop, 0, "Day 25 bust scores 0 salvaged Pop")
	assert_eq(h4.scored_cash, 0, "Day 25 bust scores 0 salvaged Cash")
	assert_eq(ended4, [true], "Day 25 bust auto-advances directly to Game Over")
	await free_node(h4)

func test_gambler_2d6_house_flow_cost_refresh_and_vfx() -> void:
	var g2 = load_cat_copy("gambler_2d6_cat")
	var police = load_cat_copy("police_cat")
	var barista = load_cat_copy("coffee_cat")
	var house = _spawn_house([g2, police, barista], 5, 0, 1, 2)
	await wait_frames(1)

	var g2_sp = _admit_specific_cat(house, g2)
	_admit_specific_cat(house, police)
	var bar_sp = _admit_specific_cat(house, barista)
	police.ability_used = true
	house.refresh_ui()

	# Roll 1 ($0 free): forced 3+4=7 (+3 Pop today), total_cash stays $1
	var r1: Dictionary = house._play_gamble_2d6_roll_animation(g2, g2_sp, 3, 4)
	assert_true(bool(r1["started"]))
	assert_eq(house.total_cash, 1, "First roll is free ($0)")
	await tree.create_timer(0.28).timeout
	assert_eq(g2.popularity, 3, "Lucky 7 adds +3 pending Pop")
	assert_eq(g2.get_gamble_2d6_next_cost(), 1, "Next roll escalates to $1")
	assert_false(g2.ability_used, "2d6 GamblerCat stays repeatable")

	# Roll 2 ($1 paid): forced 4+6=10 (Buy the Bar -> refreshes Police Cat + +2 Pop)
	var r2: Dictionary = house._play_gamble_2d6_roll_animation(g2, g2_sp, 4, 6)
	assert_true(bool(r2["started"]))
	assert_eq(house.total_cash, 0, "Second roll deducts $1 banked Cash immediately")
	await tree.create_timer(0.28).timeout
	assert_eq(g2.popularity, 5, "Buy the Bar adds +2 Pop (3 + 2 = 5)")
	assert_false(police.ability_used, "Buy the Bar refreshes other non-Gambler cats")
	assert_eq(g2.get_gamble_2d6_next_cost(), 2, "Next roll escalates to $2")

	# Roll 3 ($2 needed, $0 banked): rejected!
	var r3: Dictionary = house._play_gamble_2d6_roll_animation(g2, g2_sp, 6, 6)
	assert_false(bool(r3["started"]), "Cannot roll when banked Cash < next cost")

	# Barista resets 2d6 GamblerCat's roll cost back to $0
	house._on_click_cat(barista, bar_sp)
	assert_eq(g2.get_gamble_2d6_next_cost(), 0, "Barista Cat resets 2d6 GamblerCat roll cost to $0")
	await free_node(house)

func _assert_prob_approx(actual: float, expected: float, label: String, eps: float = 1e-6) -> void:
	assert_true(absf(actual - expected) <= eps, "%s: expected %.6f, got %.6f" % [label, expected, actual])

func test_exact_bust_chance_math_and_meter_transitions() -> void:
	var HouseScript = preload("res://house.gd")
	var UIStyle = preload("res://ui_style.gd")

	# 1. 2 Noise: [King, Roomba, Chill, Chill] with 5 spots -> 1/4 direct + (1/4)*(2/3) chain = 5/12 (42%)
	var b1: Dictionary = HouseScript.compute_bust_breakdown(
		[load_cat_copy("king_cat"), load_cat_copy("troublemaker_cat"), load_cat_copy("chill_cat"), load_cat_copy("chill_cat")],
		2, 5
	)
	_assert_prob_approx(float(b1["total_prob"]), 5.0 / 12.0, "2-noise King+Roomba+2Chill total")
	_assert_prob_approx(float(b1["direct_noise_prob"]), 0.25, "2-noise King+Roomba+2Chill direct noise")
	_assert_prob_approx(float(b1["chain_noise_prob"]), 1.0 / 6.0, "2-noise King+Roomba+2Chill chain noise")
	_assert_prob_approx(float(b1["overflow_prob"]), 0.0, "2-noise King+Roomba+2Chill overflow")
	assert_true(bool(b1["show_bust_mode"]))

	# 2. Order dependence: 2 Noise [King, Roomba, Sshhh], 5 spots -> Roomba(1/3) + King(1/3 * 1/2) = 1/2 (50%)
	var b2: Dictionary = HouseScript.compute_bust_breakdown(
		[load_cat_copy("king_cat"), load_cat_copy("troublemaker_cat"), load_cat_copy("quiet_cat")],
		2, 5
	)
	_assert_prob_approx(float(b2["total_prob"]), 0.5, "2-noise King+Roomba+Sshhh order-dependent bust")
	_assert_prob_approx(float(b2["direct_noise_prob"]), 1.0 / 3.0, "Direct Roomba 1/3")
	_assert_prob_approx(float(b2["chain_noise_prob"]), 1.0 / 6.0, "King->Roomba-before-Sshhh 1/6")

	# 3. 0 Noise chain bust: [King, Bongo, Roomba, Chill], 5 spots -> King(1/4) -> Bongo(1/3) -> Roomba(1/2) = 1/24
	var b3: Dictionary = HouseScript.compute_bust_breakdown(
		[load_cat_copy("king_cat"), load_cat_copy("bongo_cat"), load_cat_copy("troublemaker_cat"), load_cat_copy("chill_cat")],
		0, 5
	)
	_assert_prob_approx(float(b3["total_prob"]), 1.0 / 24.0, "0-noise King->Bongo->Roomba chain bust")
	_assert_prob_approx(float(b3["direct_noise_prob"]), 0.0, "No direct noise bust at 0 noise")
	_assert_prob_approx(float(b3["chain_noise_prob"]), 1.0 / 24.0, "Chain noise bust 1/24")
	assert_true(bool(b3["show_bust_mode"]), "0-noise chain noise bust triggers Bust Chance mode")

	# 4. 1 Noise Bamboozle chain order: [King, Roomba, Bamboozle], 5 spots -> King(1/3) * (Roomba-then-Bamboozle 1/2) = 1/6
	var b4: Dictionary = HouseScript.compute_bust_breakdown(
		[load_cat_copy("king_cat"), load_cat_copy("troublemaker_cat"), load_cat_copy("bamboozle_cat")],
		1, 5
	)
	_assert_prob_approx(float(b4["total_prob"]), 1.0 / 6.0, "1-noise King->Roomba->Bamboozle bust")

	# 5. Tower overflow exact cases + empty-deck non-overflow
	var ov_love: Dictionary = HouseScript.compute_bust_breakdown(
		[load_cat_copy("love_cat"), load_cat_copy("chill_cat")], 0, 1
	)
	_assert_prob_approx(float(ov_love["overflow_prob"]), 0.5, "1 spot left + Love+Chill overflows 50%")
	assert_true(bool(ov_love["show_bust_mode"]))

	var ov_last_love: Dictionary = HouseScript.compute_bust_breakdown([load_cat_copy("love_cat")], 0, 1)
	_assert_prob_approx(float(ov_last_love["total_prob"]), 0.0, "Love as very last cat outside cannot overflow")
	assert_false(bool(ov_last_love["show_bust_mode"]), "Safe 0-noise last Love stays in Risk mode")

	var ov_king_2spots: Dictionary = HouseScript.compute_bust_breakdown(
		[load_cat_copy("king_cat"), load_cat_copy("chill_cat"), load_cat_copy("chill_cat")], 0, 2
	)
	_assert_prob_approx(float(ov_king_2spots["direct_overflow_prob"]), 1.0 / 3.0, "2 spots left + King+2Chill direct overflow 1/3")

	var ov_king_1left: Dictionary = HouseScript.compute_bust_breakdown(
		[load_cat_copy("king_cat"), load_cat_copy("chill_cat")], 0, 2
	)
	_assert_prob_approx(float(ov_king_1left["total_prob"]), 0.0, "2 spots left + King+1Chill does not overflow")
	assert_false(bool(ov_king_1left["show_bust_mode"]))

	# Nested King -> King overflow: 4 spots left, [King, King, Chill, Chill, Chill] -> (2/5)*(1/4 + 3/4*1/3) = 1/5
	var ov_nested: Dictionary = HouseScript.compute_bust_breakdown(
		[load_cat_copy("king_cat"), load_cat_copy("king_cat"), load_cat_copy("chill_cat"), load_cat_copy("chill_cat"), load_cat_copy("chill_cat")],
		0, 4
	)
	_assert_prob_approx(float(ov_nested["chain_overflow_prob"]), 0.2, "Nested King->King overflow at 4 spots is exactly 1/5")
	_assert_prob_approx(float(ov_nested["direct_overflow_prob"]), 0.0, "No direct overflow at 4 spots")
	assert_true(bool(ov_nested["show_bust_mode"]))

	# Empty-deck termination in nested chain: 3 spots left, [King, Love, Chill] -> 0% overflow!
	var ov_empty_stop: Dictionary = HouseScript.compute_bust_breakdown(
		[load_cat_copy("king_cat"), load_cat_copy("love_cat"), load_cat_copy("chill_cat")], 0, 3
	)
	_assert_prob_approx(float(ov_empty_stop["total_prob"]), 0.0, "3 cats total for 3 spots cannot overflow even with King+Love")
	assert_false(bool(ov_empty_stop["show_bust_mode"]))

	# 6. Combined direct Noise + direct Overflow split: 2 Noise, 2 spots, [King, Roomba, Chill, Chill] -> 25% Noise + 25% Overflow = 50%
	var b6: Dictionary = HouseScript.compute_bust_breakdown(
		[load_cat_copy("king_cat"), load_cat_copy("troublemaker_cat"), load_cat_copy("chill_cat"), load_cat_copy("chill_cat")],
		2, 2
	)
	_assert_prob_approx(float(b6["noise_prob"]), 0.25, "2-noise 2-spots King+Roomba+2Chill noise prob 25%")
	_assert_prob_approx(float(b6["overflow_prob"]), 0.25, "2-noise 2-spots King+Roomba+2Chill overflow prob 25%")
	_assert_prob_approx(float(b6["total_prob"]), 0.5, "2-noise 2-spots King+Roomba+2Chill total 50%")

	# 7. Nested combined Noise + Overflow split: 2 Noise, 3 spots, [King, Love, Roomba, Chill] -> 1/2 Noise + 1/6 Overflow = 2/3
	var b7: Dictionary = HouseScript.compute_bust_breakdown(
		[load_cat_copy("king_cat"), load_cat_copy("love_cat"), load_cat_copy("troublemaker_cat"), load_cat_copy("chill_cat")],
		2, 3
	)
	_assert_prob_approx(float(b7["noise_prob"]), 0.5, "Nested King+Love+Roomba+Chill noise prob 1/2")
	_assert_prob_approx(float(b7["overflow_prob"]), 1.0 / 6.0, "Nested King+Love+Roomba+Chill overflow prob 1/6")
	_assert_prob_approx(float(b7["total_prob"]), 2.0 / 3.0, "Nested King+Love+Roomba+Chill total 2/3")

	# 8. King + Roomba at 2 noise with 2 spots & only 2 cats outside: 100% Noise Bust (0% Overflow)
	var b8: Dictionary = HouseScript.compute_bust_breakdown(
		[load_cat_copy("king_cat"), load_cat_copy("troublemaker_cat")], 2, 2
	)
	_assert_prob_approx(float(b8["noise_prob"]), 1.0, "2-noise 2-spots [King, Roomba] is 100% noise bust")
	_assert_prob_approx(float(b8["overflow_prob"]), 0.0, "2-noise 2-spots [King, Roomba] has 0% overflow")

	# 9. Schrödinger 50/50 inside King chain: 2 Noise, 5 spots, [King, Schrödinger, Chill] -> 1/6 direct + 1/6 chain = 1/3
	var b9: Dictionary = HouseScript.compute_bust_breakdown(
		[load_cat_copy("king_cat"), load_cat_copy("shrodinger_cat"), load_cat_copy("chill_cat")], 2, 5
	)
	_assert_prob_approx(float(b9["total_prob"]), 1.0 / 3.0, "2-noise [King, Schrödinger, Chill] is 1/3")

	# 10. Returned +2 noise cat (e.g. 2d6 GamblerCat) at 1 noise -> 50% direct noise bust
	var g2_noisy = load_cat_copy("gambler_2d6_cat")
	g2_noisy.trouble = 2
	var b10: Dictionary = HouseScript.compute_bust_breakdown([g2_noisy, load_cat_copy("chill_cat")], 1, 5)
	_assert_prob_approx(float(b10["direct_noise_prob"]), 0.5, "+2 noise cat outside at 1 noise gives 50% direct bust")

	# 11. Live House UI integration: Risk -> Bust Chance (King+Roomba), Peek ignores next_cat, 0 cats at 2 noise, Tower Full fallback
	var r_in1 = load_cat_copy("troublemaker_cat")
	var r_in2 = load_cat_copy("troublemaker_cat")
	var sus = load_cat_copy("amogus_cat")
	var king = load_cat_copy("king_cat")
	var r_out = load_cat_copy("troublemaker_cat")
	var c1 = load_cat_copy("chill_cat")
	var c2 = load_cat_copy("chill_cat")
	var house = _spawn_house([r_in1, r_in2, sus, king, r_out, c1, c2], 6)
	await wait_frames(1)

	# At 0 noise with 6 open spots and only 1 King + 3 Roombas? Wait: 3 Roombas + King at 0 noise has 0% bust (King draws at most 2 Roombas -> noise 2!)
	assert_contains(house.get_node("UI/TroubleChanceLabel").text, "Risk: 3/7 (43%)")

	# Admit 2 Roombas -> Noise = 2, 4 open spots, outside = [Sus, King, Roomba, Chill, Chill] (5 cats)
	# Direct Roomba: 1/5 = 0.2; King(1/5) draws 2 of 4 {Sus, Roomba, Chill, Chill} -> 2/4 = 0.5 -> +0.1; Total = 0.3 (30%)
	_admit_specific_cat(house, r_in1)
	_admit_specific_cat(house, r_in2)
	assert_contains(house.get_node("UI/TroubleChanceLabel").text, "Bust Chance: 30%")
	assert_contains(house.get_node("UI/TroubleChanceLabel").text, "[color=%s]" % UIStyle.POP_HEX_BRIGHT)

	# Hover NoiseChanceHover -> detailed Bust Chance tooltip with direct + chain breakdown
	var tip: RichTextLabel = house.get_node("UI/StatTooltip")
	var zone: Control = house.get_node("UI/NoiseChanceHover")
	zone.emit_signal("mouse_entered")
	assert_true(tip.visible)
	var tip_plain: String = tip.get_parsed_text()
	assert_contains(tip_plain, "Bust Chance (30%)")
	assert_contains(tip_plain, "Noise Bust (3/3): 30%")
	assert_contains(tip_plain, "20% direct")
	assert_contains(tip_plain, "10% via extra-cat chains")
	assert_false(tip.text.contains("—"), "Bust Chance tooltip must not contain em dashes")
	zone.emit_signal("mouse_exited")

	# Peek a Roomba -> pill computes over remaining unpeeked cats_outside (ignores next_cat)
	_admit_specific_cat(house, sus)
	house.cats_outside.erase(r_out)
	house.next_cat = r_out
	house.update_stats()
	# Remaining outside = [King, Chill, Chill] at 2 noise, 3 spots left -> 0% bust!
	assert_contains(house.get_node("UI/TroubleChanceLabel").text, "Bust Chance: 0%")
	assert_contains(house.get_node("UI/TroubleChanceLabel").text, "[color=%s]" % UIStyle.CASH_HEX_BRIGHT)

	# Restore Roomba to outside and fill Tower to 6/6 -> Tower Full falls back to Risk:
	house.next_cat = null
	house.cats_outside.append(r_out)
	_admit_specific_cat(house, c1)
	_admit_specific_cat(house, c2)
	var c3 = load_cat_copy("chill_cat")
	house.cats_inside.append(c3)
	house.update_stats()
	# Now cats_inside.size() == 6 == cat_tower_size, outside = [King, Roomba] -> falls back to Risk: 1/2 (50%)
	assert_contains(house.get_node("UI/TroubleChanceLabel").text, "Risk: 1/2 (50%)")

	# Empty outside at 2 noise with open spot -> Bust Chance: 0%
	house.cats_inside.erase(c3)
	house.cats_outside.clear()
	house.update_stats()
	assert_contains(house.get_node("UI/TroubleChanceLabel").text, "Bust Chance: 0%")
	await free_node(house)

	# 12. Performance sanity check on extreme Crowded House 26-cat deck
	var big_deck: Array[Cat] = []
	for _i in range(4):
		big_deck.append(load_cat_copy("love_cat"))
		big_deck.append(load_cat_copy("alien_cat"))
		big_deck.append(load_cat_copy("king_cat"))
		big_deck.append(load_cat_copy("troublemaker_cat"))
		big_deck.append(load_cat_copy("quiet_cat"))
	for _j in range(6):
		big_deck.append(load_cat_copy("chill_cat"))
	var t0: int = Time.get_ticks_usec()
	var b_big: Dictionary = HouseScript.compute_bust_breakdown(big_deck, 1, 10)
	var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	assert_true(float(b_big["total_prob"]) > 0.02 and float(b_big["total_prob"]) < 0.04, "Extreme 26-cat Crowded House bust prob ~3.01%")
	assert_true(elapsed_ms < 250.0, "Extreme 26-cat Crowded House DP completes quickly (took %.2f ms)" % elapsed_ms)
