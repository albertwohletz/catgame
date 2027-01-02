extends "res://tests/test_suite.gd"

func get_suite_name() -> String:
	return "CatResourceTests"

func get_tests() -> Array[String]:
	return [
		"test_all_cat_resources_load_cleanly",
		"test_all_cat_textures_and_atlas_regions_fit_mobile_webgl_limits",
		"test_base_cat_stats_and_reset",
		"test_catjam_scoring",
		"test_clown_cat_scoring",
		"test_dj_cat_scoring_and_silence",
		"test_popcorn_cat_scoring",
		"test_rave_cat_scoring",
		"test_stretch_cat_scoring",
		"test_super_saiyan_cat_power_up",
		"test_schrodinger_cat_quantum_states",
		"test_active_and_passive_ability_classification",
		"test_polymorphic_cat_hooks",
		"test_targeted_abilities_classification",
		"test_pokemaster_and_pokemon_cat_stats",
		"test_copy_cat_stats_and_copyable_abilities",
		"test_maracas_cat_stats_and_shake_rules",
		"test_bongo_cat_stats_and_set_noise_to_two_rules",
		"test_tnr_cat_stats_and_target_rules",
		"test_pirate_cat_stats",
		"test_princess_donut_stats",
		"test_cat_al_gaib_and_bamboozle_cat_stats",
		"test_librarian_cat_stats_and_silence_pop_penalty",
		"test_hangry_cat_stats_and_adjacent_targeting",
		"test_gambler_cat_stats_and_repeatable_gamble",
		"test_gambler_2d6_cat_all_outcomes_cost_and_cleanup",
		"test_vampire_cat_stats_bite_and_spawn_scaling",
	]

func test_all_cat_resources_load_cleanly() -> void:
	var dir = DirAccess.open("res://cats/")
	assert_not_null(dir, "res://cats/ directory should open")
	dir.list_dir_begin()
	var file_name = dir.get_next()
	var count = 0
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres"):
			var cat = ResourceLoader.load("res://cats/" + file_name)
			assert_true(cat is Cat, "%s should load as Cat" % file_name)
			assert_true(cat.name.length() > 0, "%s should have a non-empty name" % file_name)
			if file_name != "base_cat.tres":
				assert_not_null(cat.animated_sprite, "%s should have an animated_sprite PackedScene" % file_name)
			count += 1
		file_name = dir.get_next()
	dir.list_dir_end()
	assert_true(count >= 40, "Expected at least 40 cat .tres files, found %d" % count)

func _cats(arr: Array) -> Array[Cat]:
	var out: Array[Cat] = []
	for c in arr:
		out.append(c)
	return out

func test_all_cat_textures_and_atlas_regions_fit_mobile_webgl_limits() -> void:
	var dir = DirAccess.open("res://cats/")
	assert_not_null(dir)
	dir.list_dir_begin()
	var file_name = dir.get_next()
	var checked_frames = 0
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tscn") and file_name != "cat_tower.tscn":
			var packed: PackedScene = ResourceLoader.load("res://cats/" + file_name)
			var inst = packed.instantiate()
			var sprites: Array[AnimatedSprite2D] = []
			if inst is AnimatedSprite2D:
				sprites.append(inst)
			for child in inst.get_children():
				if child is AnimatedSprite2D:
					sprites.append(child)
			for sp in sprites:
				var sf: SpriteFrames = sp.sprite_frames
				if sf == null:
					continue
				for anim in sf.get_animation_names():
					for idx in range(sf.get_frame_count(anim)):
						var tex: Texture2D = sf.get_frame_texture(anim, idx)
						assert_not_null(tex, "%s frame %d has null texture" % [file_name, idx])
						if tex is AtlasTexture:
							var atlas_sz = tex.atlas.get_size()
							assert_true(atlas_sz.x <= 4096 and atlas_sz.y <= 4096,
								"%s atlas exceeds 4096px mobile WebGL limit: %s" % [file_name, str(atlas_sz)])
							assert_true(tex.region.position.x >= 0 and tex.region.position.y >= 0,
								"%s frame %d has negative region" % [file_name, idx])
							assert_true(tex.region.end.x <= atlas_sz.x and tex.region.end.y <= atlas_sz.y,
								"%s frame %d region %s exceeds atlas %s" % [file_name, idx, str(tex.region), str(atlas_sz)])
						elif tex != null:
							var sz = tex.get_size()
							assert_true(sz.x <= 4096 and sz.y <= 4096,
								"%s texture exceeds 4096px mobile WebGL limit: %s" % [file_name, str(sz)])
						checked_frames += 1
			inst.free()
		file_name = dir.get_next()
	dir.list_dir_end()
	assert_true(checked_frames > 1500, "Expected >1500 checked frames, got %d" % checked_frames)

func test_base_cat_stats_and_reset() -> void:
	var chill = load_cat_copy("chill_cat")
	assert_eq(chill.name, "Chill Cat")
	assert_eq(chill.get_popularity(_cats([chill]), 5), 1)
	assert_eq(chill.get_cash(_cats([chill])), 0)
	assert_eq(chill.trouble, 0)
	assert_false(chill.has_active_ability(), "Chill Cat has no active ability")

	var police = load_cat_copy("police_cat")
	assert_true(police.has_active_ability(), "Police Cat should have active ability before use")
	police.ability_used = true
	assert_false(police.has_active_ability(), "Used ability should not report active")
	police.reset_ability()
	assert_true(police.has_active_ability(), "reset_ability should restore active ability")

func test_catjam_scoring() -> void:
	var cj1 = load_cat_copy("catjam")
	var cj2 = load_cat_copy("catjam")
	var chill = load_cat_copy("chill_cat")
	assert_eq(cj1.get_popularity(_cats([cj1, chill]), 5), 2, "1 CatJam gives base 1 + 1")
	assert_eq(cj1.get_popularity(_cats([cj1, cj2, chill]), 5), 3, "2 CatJams give base 1 + 2")

func test_clown_cat_scoring() -> void:
	var clown = load_cat_copy("clown_cat")
	var chill = load_cat_copy("chill_cat")
	assert_eq(clown.get_popularity(_cats([clown, chill]), 5), 0, "Not full tower gives base 0")
	assert_eq(clown.get_popularity(_cats([]), 0), 0, "Empty list gives base 0")
	var full: Array[Cat] = [clown, chill, chill.duplicate(), chill.duplicate(), chill.duplicate()]
	assert_eq(clown.get_popularity(full, 5), 5, "Full tower gives +5 popularity")
	assert_eq(clown.get_cash(full), -1, "Clown Cat costs 1 cash")

func test_dj_cat_scoring_and_silence() -> void:
	var dj = load_cat_copy("dj_cat")
	var noisy1 = load_cat_copy("troublemaker_cat")
	var noisy2 = load_cat_copy("cookie_cat")
	var quiet = load_cat_copy("quiet_cat")
	assert_eq(dj.get_cash(_cats([dj, noisy1, noisy2, quiet])), 4, "DJ Cat gives +2 cash per active noise cat, ignoring negative trouble")
	noisy1.silenced = true
	assert_eq(dj.get_cash(_cats([dj, noisy1, noisy2, quiet])), 2, "DJ Cat ignores silenced noise cats")

func test_popcorn_cat_scoring() -> void:
	var popcorn = load_cat_copy("popcorn_cat")
	var chill1 = load_cat_copy("chill_cat")
	var chill2 = load_cat_copy("chill_cat")
	var fat = load_cat_copy("fat_cat")
	assert_eq(popcorn.get_popularity(_cats([popcorn, fat]), 5), 1, "Base 1 with no chill cats")
	assert_eq(popcorn.get_popularity(_cats([popcorn, chill1, chill2, fat]), 5), 3, "Base 1 + 2 chill cats")

func test_rave_cat_scoring() -> void:
	var rave = load_cat_copy("rave_cat")
	var noisy1 = load_cat_copy("troublemaker_cat")
	var noisy2 = load_cat_copy("cookie_cat")
	var quiet = load_cat_copy("quiet_cat")
	assert_eq(rave.get_popularity(_cats([rave, noisy1, noisy2, quiet]), 5), 5, "Base 1 + 2*2 for two noise cats")
	noisy1.silenced = true
	assert_eq(rave.get_popularity(_cats([rave, noisy1, noisy2, quiet]), 5), 3, "Rave Cat ignores silenced noise cats")

func test_stretch_cat_scoring() -> void:
	var stretch = load_cat_copy("stretch_cat")
	var chill = load_cat_copy("chill_cat")
	assert_eq(stretch.get_popularity(_cats([stretch]), 5), 5, "Base 1 + 4 empty spots = 5")
	assert_eq(stretch.get_popularity(_cats([stretch, chill, chill.duplicate()]), 5), 3, "Base 1 + 2 empty spots = 3")

func test_super_saiyan_cat_power_up() -> void:
	var SuperSaiyanScript = preload("res://cats/super_saiyan_cat.gd")
	var dbz = load_cat_copy("super_saiyan_cat")
	assert_eq(dbz.get_popularity(_cats([dbz]), 5), 0)
	assert_true(dbz.is_dbz_cat())
	assert_eq(dbz.get_dbz_power_stage(), 0, "0 Pop is Stage 0 Dormant")
	assert_eq(dbz.get_animation_state(), "dormant", "Stage 0 Dormant uses Base Goku normal blob face animation")
	dbz.on_enter()
	assert_eq(dbz.get_popularity(_cats([dbz]), 5), 1)
	dbz.on_enter()
	assert_eq(dbz.get_popularity(_cats([dbz]), 5), 2)
	assert_eq(dbz.get_animation_state(), "dormant", "2 Pop stays in dormant animation")
	dbz.popularity = 4
	assert_eq(dbz.get_animation_state(), "default", "4+ Pop transforms into golden Super Saiyan animation")
	dbz.popularity = 2

	# Verify exact 6-stage golden progression boundaries
	assert_eq(SuperSaiyanScript.get_stage_for_popularity(0), 0)
	assert_eq(SuperSaiyanScript.get_stage_for_popularity(3), 0, "3 Pop stays Stage 0 Dormant")
	assert_eq(SuperSaiyanScript.get_stage_for_popularity(4), 1, "4 Pop enters Stage 1 Warming Up")
	assert_eq(SuperSaiyanScript.get_stage_for_popularity(6), 1)
	assert_eq(SuperSaiyanScript.get_stage_for_popularity(7), 2, "7 Pop enters Stage 2 Super Saiyan")
	assert_eq(SuperSaiyanScript.get_stage_for_popularity(9), 2)
	assert_eq(SuperSaiyanScript.get_stage_for_popularity(10), 3, "10 Pop enters Stage 3 Ascended")
	assert_eq(SuperSaiyanScript.get_stage_for_popularity(12), 3)
	assert_eq(SuperSaiyanScript.get_stage_for_popularity(13), 4, "13 Pop enters Stage 4 Over 9000!")
	assert_eq(SuperSaiyanScript.get_stage_for_popularity(17), 4)
	assert_eq(SuperSaiyanScript.get_stage_for_popularity(18), 5, "18+ Pop enters Stage 5 Supernova")
	assert_eq(SuperSaiyanScript.get_stage_for_popularity(25), 5)

	# Verify breakthrough crossing checks
	assert_false(SuperSaiyanScript.is_breakthrough_popularity(2, 3))
	assert_true(SuperSaiyanScript.is_breakthrough_popularity(3, 4))
	assert_true(SuperSaiyanScript.is_breakthrough_popularity(6, 7))
	assert_true(SuperSaiyanScript.is_breakthrough_popularity(9, 10))
	assert_true(SuperSaiyanScript.is_breakthrough_popularity(12, 13))
	assert_false(SuperSaiyanScript.is_breakthrough_popularity(15, 16))
	assert_true(SuperSaiyanScript.is_breakthrough_popularity(17, 18))

	# CopyCat & Kirby Cat inherit DBZ stage when copying DBZ Cat
	var cc = load_cat_copy("copy_cat")
	cc.popularity = 6
	assert_false(cc.is_dbz_cat())
	assert_true(cc.copy_from(dbz))
	assert_true(cc.is_dbz_cat(), "CopyCat copying DBZ Cat becomes DBZ-powered")
	assert_eq(cc.popularity, 7, "Copying DBZ Cat adds +1 Pop")
	assert_eq(cc.get_dbz_power_stage(), 2, "CopyCat at 7 Pop enters Stage 2 Super Saiyan")

	var kirby = load_cat_copy("kirby_cat")
	dbz.popularity = 18
	assert_true(kirby.copy_from(dbz))
	assert_true(kirby.is_dbz_cat(), "Kirby copying DBZ Cat becomes DBZ-powered")
	assert_eq(kirby.get_dbz_power_stage(), 5, "Kirby copying 18 Pop DBZ Cat enters Stage 5 Supernova")

func test_schrodinger_cat_quantum_states() -> void:
	var sch = load_cat_copy("shrodinger_cat")
	sch.alive = true
	sch.trouble = 0
	assert_eq(sch.get_popularity(_cats([sch]), 5), 4, "Alive Schrödinger gives 4 popularity")
	assert_eq(sch.get_cash(_cats([sch])), 0, "Alive Schrödinger gives 0 cash")
	assert_eq(sch.get_enter_noise_chance(0), 0.5, "Schrödinger's cat contributes 0.5 noise chance when alive")
	assert_eq(sch.get_enter_noise_chance(2), 0.5, "Schrödinger's cat contributes 0.5 noise chance at 2 Noise")

	sch.shop_toggle_alive()
	assert_false(sch.alive, "shop_toggle_alive flips alive state")
	assert_eq(sch.trouble, 1, "Dead Schrödinger causes 1 noise")
	assert_eq(sch.get_popularity(_cats([sch]), 5), 0, "Dead Schrödinger gives 0 popularity")
	assert_eq(sch.get_cash(_cats([sch])), 4, "Dead Schrödinger gives 4 cash")
	assert_eq(sch.get_enter_noise_chance(0), 0.5, "Schrödinger's cat still contributes 0.5 noise chance even if trouble was 1")

	sch.silenced = true
	assert_eq(sch.get_enter_noise_chance(0), 0.0, "Silenced Schrödinger's cat contributes 0.0 noise chance")

func test_active_and_passive_ability_classification() -> void:
	var bug_catcher = load_cat_copy("bug_catcher")
	assert_eq(bug_catcher.cost, 7, "Bug Catcher costs 7 Pop")
	assert_eq(bug_catcher.popularity, 0, "Bug Catcher has 0 base Pop")
	assert_eq(bug_catcher.cash, 0, "Bug Catcher has $0 base Cash")
	assert_eq(bug_catcher.ability_type, Cat.AbilityType.SCORE_AND_RETURN, "Bug Catcher uses SCORE_AND_RETURN")
	assert_true(bug_catcher.has_active_ability(), "Bug Catcher (SCORE_AND_RETURN) must have an active clickable ability")
	assert_true(bug_catcher.targeted_ability(), "Bug Catcher (SCORE_AND_RETURN) must be a targeted ability")
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.SCORE_AND_RETURN), "CopyCat can copy SCORE_AND_RETURN")
	assert_true(KirbyCat.is_copyable_ability(Cat.AbilityType.SCORE_AND_RETURN), "Kirby Cat can copy SCORE_AND_RETURN")

	var love = load_cat_copy("love_cat")
	var alien = load_cat_copy("alien_cat")
	var king = load_cat_copy("king_cat")
	assert_false(love.has_active_ability(), "EXTRA is a passive on-enter trigger, not a clickable active ability")
	assert_false(alien.has_active_ability(), "Alien Cat EXTRA is not a clickable active ability")
	assert_false(king.has_active_ability(), "King Cat EXTRA_2 is not a clickable active ability")

func test_polymorphic_cat_hooks() -> void:
	var sch = load_cat_copy("shrodinger_cat")
	assert_true(sch.is_quantum())
	sch.alive = true
	assert_eq(sch.get_animation_state(), "alive")
	sch.shop_toggle_alive()
	assert_eq(sch.get_animation_state(), "dead")
	assert_eq(sch.trouble, 1)

	var dbz = load_cat_copy("super_saiyan_cat")
	assert_false(dbz.has_power_bounce(), "DBZ Cat at 0 pop should not bounce")
	dbz.on_enter()
	assert_true(dbz.has_power_bounce(), "DBZ Cat at >0 pop should bounce")

	var popcorn = load_cat_copy("popcorn_cat")
	var chill = load_cat_copy("chill_cat")
	var roomba = load_cat_copy("troublemaker_cat")
	assert_true(popcorn.get_synergy_highlight_color(chill).a > 0.0, "Popcorn Cat highlights Chill Cat")
	assert_eq(popcorn.get_synergy_highlight_color(roomba).a, 0.0, "Popcorn Cat does not highlight Roomba Cat")

	var dj = load_cat_copy("dj_cat")
	assert_true(dj.get_synergy_highlight_color(roomba).a > 0.0, "DJ Cat highlights noisy cat")
	roomba.silenced = true
	assert_eq(dj.get_synergy_highlight_color(roomba).a, 0.0, "DJ Cat does not highlight silenced cat")

func test_targeted_abilities_classification() -> void:
	assert_true(load_cat_copy("police_cat").targeted_ability(), "BOOT is targeted")
	assert_true(load_cat_copy("photographer_cat").targeted_ability(), "SCORE_CAT is targeted")
	assert_true(load_cat_copy("witch_cat").targeted_ability(), "BUFF_CAT is targeted")
	assert_true(load_cat_copy("trampoline_cat").targeted_ability(), "STAR_SWAP is targeted")
	assert_true(load_cat_copy("bug_catcher").targeted_ability(), "SCORE_AND_RETURN is targeted")
	assert_false(load_cat_copy("amogus_cat").targeted_ability(), "PEEK is not targeted")
	assert_false(load_cat_copy("coffee_cat").targeted_ability(), "REFRESH_CATS is not targeted")
	assert_false(load_cat_copy("therapist_cat").targeted_ability(), "SILENCE_CATS is not targeted")

func test_pokemaster_and_pokemon_cat_stats() -> void:
	var pm = load_cat_copy("pokemaster_cat")
	assert_eq(pm.name, "PokeMaster Cat")
	assert_eq(pm.cost, 8)
	assert_eq(pm.popularity, 0)
	assert_eq(pm.cash, 0)
	assert_eq(pm.trouble, 0)
	assert_eq(pm.ability_type, Cat.AbilityType.SUMMON_POKEMON)
	assert_true(pm.has_active_ability(), "PokeMaster Cat has active summon ability")
	assert_false(pm.targeted_ability(), "SUMMON_POKEMON is a direct click ability")
	assert_true(KirbyCat.is_copyable_ability(Cat.AbilityType.SUMMON_POKEMON), "Kirby Cat can copy SUMMON_POKEMON")

	var mew = load_cat_copy("mew_cat")
	assert_true(mew.star, "Mew Cat is a Star Cat")
	assert_eq(mew.popularity, 2)
	assert_eq(mew.cash, 2)
	assert_eq(mew.trouble, 0)

	var pika = load_cat_copy("pikachu_cat")
	assert_false(pika.star)
	assert_eq(pika.popularity, 0)
	assert_eq(pika.cash, 3)
	assert_eq(pika.trouble, 0)

	var bulba = load_cat_copy("bulbasaur_cat")
	assert_eq(bulba.popularity, 2)
	assert_eq(bulba.cash, 0)
	assert_eq(bulba.ability_type, Cat.AbilityType.FETCH)
	assert_true(bulba.has_active_ability())

	var squirtle = load_cat_copy("squirtle_cat")
	assert_eq(squirtle.popularity, 2)
	assert_eq(squirtle.cash, 0)
	assert_eq(squirtle.ability_type, Cat.AbilityType.BOOT)
	assert_true(squirtle.has_active_ability())
	assert_true(squirtle.targeted_ability())

	var eevee = load_cat_copy("eevee_cat")
	assert_eq(eevee.popularity, 3)
	assert_eq(eevee.cash, 0)
	assert_eq(eevee.trouble, -1)

func test_copy_cat_stats_and_copyable_abilities() -> void:
	var cc = load_cat_copy("copy_cat")
	assert_eq(cc.name, "CopyCat")
	assert_eq(cc.cost, 8)
	assert_eq(cc.popularity, 3)
	assert_eq(cc.cash, 0)
	assert_eq(cc.trouble, 0)
	assert_false(cc.star, "CopyCat is a normal (non-star) cat")
	assert_eq(cc.ability_type, Cat.AbilityType.COPY_CAT)
	assert_true(cc.has_active_ability(), "CopyCat has an active ability")
	assert_true(cc.targeted_ability(), "CopyCat uses a targeted ability")
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.BOOT))
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.FETCH))
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.SCORE_CAT))
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.SUMMON_POKEMON))
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.SCORE_CASH), "CopyCat can copy passive SCORE_CASH (DJ Cat)")
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.SCORE_POP), "CopyCat can copy passive SCORE_POP (Rave/CatJam/etc.)")
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.EXTRA), "CopyCat can copy passive EXTRA cats")
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.QUANTUM_CAT), "CopyCat can copy Schrödinger's Cat")
	assert_false(CopyCat.is_copyable_ability(Cat.AbilityType.NONE), "Vanilla AbilityType.NONE without noise is not copyable")
	assert_false(CopyCat.is_copyable_ability(Cat.AbilityType.COPY_CAT), "CopyCat cannot copy another uncopied copy cat")

	# Target-level checks: CopyCat can copy noise/quiet passive cats (Headphone, Sshhh, Roomba, Nyan) but not vanilla stat-only cats
	assert_true(cc.can_copy_target(load_cat_copy("dj_cat")), "CopyCat can target DJ Cat")
	assert_true(cc.can_copy_target(load_cat_copy("headphone_cat")), "CopyCat can target Headphone Cat (-1 Noise)")
	assert_true(cc.can_copy_target(load_cat_copy("troublemaker_cat")), "CopyCat can target Roomba Cat (+1 Noise)")
	assert_true(cc.can_copy_target(load_cat_copy("astronaut_cat")), "CopyCat can target Astronaut Cat (-1 Noise)")
	assert_false(cc.can_copy_target(load_cat_copy("chill_cat")), "CopyCat cannot target vanilla Chill Cat (no ability, 0 noise)")
	assert_false(cc.can_copy_target(load_cat_copy("fortune_cat")), "CopyCat cannot target vanilla Fortune Cat (no ability, 0 noise)")
	assert_false(cc.can_copy_target(load_cat_copy("party_cat")), "CopyCat cannot target vanilla Party Cat (no ability, 0 noise)")

	var charmander = load_cat_copy("charmander_cat")
	assert_eq(charmander.popularity, 6)
	assert_eq(charmander.cash, 0)
	assert_eq(charmander.trouble, 1)

func test_maracas_cat_stats_and_shake_rules() -> void:
	var m = load_cat_copy("maracas_cat")
	assert_eq(m.name, "Maracas Cat")
	assert_eq(m.cost, 8)
	assert_eq(m.popularity, 2)
	assert_eq(m.cash, 0)
	assert_eq(m.trouble, 0)
	assert_eq(m.ability_type, Cat.AbilityType.SHAKE_MARACAS)
	assert_true(m.has_active_ability(), "Unshaken unsilenced Maracas Cat has active ability")
	assert_false(m.targeted_ability(), "SHAKE_MARACAS is a direct click ability")
	assert_false(m.can_be_refreshed(), "Maracas Cat cannot be refreshed by Barista Cat")
	assert_false(m.is_silenceable(), "Unshaken Maracas Cat cannot be silenced by Librarian Cat before shaking")
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.SHAKE_MARACAS), "CopyCat can copy SHAKE_MARACAS")
	assert_true(KirbyCat.is_copyable_ability(Cat.AbilityType.SHAKE_MARACAS), "Kirby Cat can copy SHAKE_MARACAS")

	assert_eq(m.get_animation_state(), "default", "Unshaken Maracas Cat starts in static default animation")
	assert_true(m.apply_maracas_shake(), "First shake succeeds")
	assert_true(m.is_silenceable(), "Shaken Maracas Cat becomes silenceable once it adds Noise")
	assert_eq(m.get_animation_state(), "shake", "Shaken Maracas Cat switches to shake animation")
	assert_eq(m.cash, 3)
	assert_eq(m.trouble, 1)
	assert_true(m.ability_used)
	assert_false(m.has_active_ability())
	assert_false(m.apply_maracas_shake(), "Cannot shake twice")

	m.silenced = true
	assert_eq(m.get_animation_state(), "default", "Silencing shaken Maracas Cat stops shake animation")
	m.silenced = false
	assert_eq(m.get_animation_state(), "shake")

	m.clean_up()
	assert_eq(m.cash, 0, "clean_up reverts shaken cash")
	assert_eq(m.trouble, 0, "clean_up reverts shaken noise")
	assert_eq(m.get_animation_state(), "default", "clean_up returns Maracas Cat to default animation")

	var m2 = load_cat_copy("maracas_cat")
	m2.silenced = true
	assert_false(m2.has_active_ability(), "Silenced Maracas Cat cannot use shake ability")
	assert_false(m2.apply_maracas_shake(), "Silenced Maracas Cat rejects shake")
	assert_eq(m2.cash, 0)
	assert_eq(m2.trouble, 0)

func test_bongo_cat_stats_and_set_noise_to_two_rules() -> void:
	var b = load_cat_copy("bongo_cat")
	assert_eq(b.name, "Bongo Cat")
	assert_eq(b.cost, 4)
	assert_eq(b.popularity, 7)
	assert_eq(b.cash, 0)
	assert_eq(b.trouble, 0)
	assert_eq(b.ability_type, Cat.AbilityType.SET_NOISE_TWO)
	assert_false(b.has_active_ability(), "SET_NOISE_TWO is a passive on-enter trigger")
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.SET_NOISE_TWO), "CopyCat can copy passive SET_NOISE_TWO")
	assert_true(KirbyCat.is_copyable_ability(Cat.AbilityType.SET_NOISE_TWO), "Kirby Cat can copy SET_NOISE_TWO")

	# Check exact delta & enter noise across all starting noise states (-2..2)
	assert_eq(b.get_enter_noise_delta(-2), 2, "Negative noise (-2) caps Bongo enter noise at +2")
	assert_eq(b.get_enter_noise_delta(-1), 2, "Negative noise (-1) caps Bongo enter noise at +2")
	assert_eq(b.get_enter_noise_delta(0), 2, "At 0 noise, Bongo adds +2")
	assert_eq(b.get_enter_noise_delta(1), 1, "At 1 noise, Bongo adds +1")
	assert_eq(b.get_enter_noise_delta(2), 0, "At 2 noise, Bongo adds +0")

	assert_eq(b.apply_bongo_enter_noise(0), 2)
	assert_eq(b.trouble, 2)
	# Rave & DJ scale with total positive noise (2 -> +4)
	var rave = load_cat_copy("rave_cat")
	var dj = load_cat_copy("dj_cat")
	assert_eq(rave.get_popularity(_cats([rave, b]), 5), 5, "Rave Cat gains +4 Pop from 2-Noise Bongo Cat (1 + 4)")
	assert_eq(dj.get_cash(_cats([dj, b])), 4, "DJ Cat gains +$4 Cash from 2-Noise Bongo Cat")
	b.silenced = true
	assert_eq(rave.get_popularity(_cats([rave, b]), 5), 1, "Rave Cat ignores silenced Bongo Cat")
	assert_eq(dj.get_cash(_cats([dj, b])), 0, "DJ Cat ignores silenced Bongo Cat")
	b.silenced = false

	assert_eq(b.apply_bongo_enter_noise(1), 1)
	assert_eq(b.trouble, 1)
	assert_eq(b.apply_bongo_enter_noise(2), 0)
	assert_eq(b.trouble, 0)
	assert_eq(b.apply_bongo_enter_noise(-1), 2)
	assert_eq(b.trouble, 2)

	b.clean_up()
	assert_eq(b.trouble, 0, "clean_up resets Bongo entered noise to 0")

func test_tnr_cat_stats_and_target_rules() -> void:
	var tnr = load_cat_copy("tnr_cat")
	assert_eq(tnr.name, "TNRCat")
	assert_eq(tnr.cost, 8)
	assert_eq(tnr.popularity, -1)
	assert_eq(tnr.cash, -1)
	assert_eq(tnr.trouble, 0)
	assert_false(tnr.star, "TNRCat is a normal (non-star) cat")
	assert_eq(tnr.ability_type, Cat.AbilityType.REMOVE_CAT)
	assert_true(tnr.has_active_ability(), "TNRCat has an active ability")
	assert_true(tnr.targeted_ability(), "REMOVE_CAT is a targeted ability")
	assert_true(tnr.can_be_refreshed(), "TNRCat can be refreshed by Barista Cat")
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.REMOVE_CAT), "CopyCat can copy REMOVE_CAT")
	assert_true(KirbyCat.is_copyable_ability(Cat.AbilityType.REMOVE_CAT), "Kirby Cat can copy REMOVE_CAT")

	var chill = load_cat_copy("chill_cat")
	var fat = load_cat_copy("fat_cat")
	var quiet = load_cat_copy("quiet_cat")
	var tnr2 = load_cat_copy("tnr_cat")
	var roomba = load_cat_copy("troublemaker_cat")
	var cookie = load_cat_copy("cookie_cat")
	var bongo = load_cat_copy("bongo_cat")
	var maracas = load_cat_copy("maracas_cat")
	var party = load_cat_copy("party_cat")

	assert_true(Cat.is_removable_quiet_target(tnr, chill), "Chill Cat is a valid quiet target")
	assert_true(Cat.is_removable_quiet_target(tnr, fat), "Fat Cat is a valid quiet target")
	assert_true(Cat.is_removable_quiet_target(tnr, quiet), "Quiet Cat (-1 Noise) is a valid quiet target")
	assert_true(Cat.is_removable_quiet_target(tnr, tnr2), "Another TNRCat is a valid quiet target")
	assert_true(Cat.is_removable_quiet_target(tnr, maracas), "Unshaken Maracas Cat (0 Noise) is a valid quiet target")

	assert_false(Cat.is_removable_quiet_target(tnr, tnr), "TNRCat cannot target itself")
	assert_false(Cat.is_removable_quiet_target(tnr, roomba), "TNRCat cannot remove noisy Roomba Cat")
	roomba.silenced = true
	assert_false(Cat.is_removable_quiet_target(tnr, roomba), "TNRCat cannot remove silenced Roomba Cat")
	assert_false(Cat.is_removable_quiet_target(tnr, cookie), "TNRCat cannot remove noisy Cookie Cat")
	assert_false(Cat.is_removable_quiet_target(tnr, bongo), "TNRCat cannot remove Bongo Cat (SET_NOISE_TWO)")
	maracas.apply_maracas_shake()
	assert_false(Cat.is_removable_quiet_target(tnr, maracas), "TNRCat cannot remove shaken Maracas Cat (+1 Noise)")
	assert_false(Cat.is_removable_quiet_target(tnr, party), "TNRCat cannot remove Star Cats")

func test_pirate_cat_stats() -> void:
	var p = load_cat_copy("pirate_cat")
	assert_eq(p.name, "Pirate Cat")
	assert_eq(p.cost, 6)
	assert_eq(p.popularity, -3)
	assert_eq(p.cash, 5)
	assert_eq(p.trouble, 0)
	assert_false(p.star, "Pirate Cat is a normal (non-star) cat")
	assert_eq(p.ability_type, Cat.AbilityType.NONE)
	assert_false(p.has_active_ability(), "Pirate Cat has no active ability")
	assert_not_null(p.animated_sprite, "Pirate Cat links its sprite scene")

func test_princess_donut_stats() -> void:
	var d = load_cat_copy("princess_donut")
	assert_eq(d.name, "Princess Donut")
	assert_eq(d.cost, 7)
	assert_eq(d.popularity, 7)
	assert_eq(d.cash, -3)
	assert_eq(d.trouble, 0)
	assert_false(d.star, "Princess Donut is a normal (non-star) cat")
	assert_eq(d.ability_type, Cat.AbilityType.NONE)
	assert_false(d.has_active_ability(), "Princess Donut has no active ability")
	assert_not_null(d.animated_sprite, "Princess Donut links its sprite scene")

func test_cat_al_gaib_and_bamboozle_cat_stats() -> void:
	var gaib = load_cat_copy("cat_al_gaib")
	assert_eq(gaib.name, "Cat-Al-Gaib")
	assert_eq(gaib.cost, 45)
	assert_eq(gaib.popularity, 1)
	assert_eq(gaib.cash, 0)
	assert_eq(gaib.trouble, 0)
	assert_true(gaib.star, "Cat-Al-Gaib is a Star Cat")
	assert_eq(gaib.ability_type, Cat.AbilityType.PEEK)
	assert_true(gaib.has_active_ability(), "Cat-Al-Gaib has active Peek ability")
	assert_false(gaib.targeted_ability(), "PEEK is untargeted")
	assert_true(gaib.can_be_refreshed(), "Cat-Al-Gaib can be refreshed by Barista Cat")
	assert_not_null(gaib.animated_sprite, "Cat-Al-Gaib links its sprite scene")

	var bam = load_cat_copy("bamboozle_cat")
	assert_eq(bam.name, "BamboozleCat")
	assert_eq(bam.cost, 6)
	assert_eq(bam.popularity, 1)
	assert_eq(bam.cash, 2)
	assert_eq(bam.trouble, 0)
	assert_false(bam.star, "BamboozleCat is a normal (non-star) cat")
	assert_eq(bam.ability_type, Cat.AbilityType.BAMBOOZLE_NOISE)
	assert_false(bam.has_active_ability(), "BAMBOOZLE_NOISE is a passive on-enter trigger")
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.BAMBOOZLE_NOISE), "CopyCat can copy BAMBOOZLE_NOISE")
	assert_true(KirbyCat.is_copyable_ability(Cat.AbilityType.BAMBOOZLE_NOISE), "Kirby Cat can copy BAMBOOZLE_NOISE")
	assert_not_null(bam.animated_sprite, "BamboozleCat links its sprite scene")

	var tnr = load_cat_copy("tnr_cat")
	assert_false(Cat.is_removable_quiet_target(tnr, bam), "TNRCat cannot remove BamboozleCat")

	assert_eq(bam.get_enter_noise_delta(-1), 0, "BamboozleCat adds 0 noise at -1")
	assert_eq(bam.get_enter_noise_delta(0), 0, "BamboozleCat adds 0 noise at 0")
	assert_eq(bam.get_enter_noise_delta(1), 0, "BamboozleCat adds 0 noise at 1")
	assert_eq(bam.get_enter_noise_delta(2), 1, "BamboozleCat adds +1 noise at exactly 2")
	assert_eq(bam.get_enter_noise_delta(3), 0, "BamboozleCat adds 0 noise at 3")

	assert_eq(bam.apply_bamboozle_enter_noise(0), 0)
	assert_eq(bam.trouble, 0)
	assert_eq(bam.apply_bamboozle_enter_noise(1), 0)
	assert_eq(bam.trouble, 0)
	assert_eq(bam.apply_bamboozle_enter_noise(2), 1)
	assert_eq(bam.trouble, 1)
	bam.clean_up()
	assert_eq(bam.trouble, 0, "clean_up resets BamboozleCat entered noise back to 0")

func test_librarian_cat_stats_and_silence_pop_penalty() -> void:
	var lib = load_cat_copy("therapist_cat")
	assert_eq(lib.name, "Librarian Cat")
	assert_eq(lib.cost, 8)
	assert_eq(lib.popularity, 2)
	assert_eq(lib.cash, 0)
	assert_eq(lib.trouble, 0)
	assert_eq(lib.ability_type, Cat.AbilityType.SILENCE_CATS)

	assert_eq(lib.apply_librarian_silence_penalty(0), 0)
	assert_eq(lib.popularity, 2)
	assert_eq(lib.apply_librarian_silence_penalty(2), 2)
	assert_eq(lib.popularity, 0, "Silencing 2 noisy cats drops Librarian from 2 to 0 Pop today")
	assert_eq(lib.apply_librarian_silence_penalty(1), 1)
	assert_eq(lib.popularity, -1, "Additional silenced noisy cat drops Librarian further to -1 Pop today")

	lib.clean_up()
	assert_eq(lib.popularity, 2, "clean_up restores Librarian Cat back to +2 Pop")

func test_hangry_cat_stats_and_adjacent_targeting() -> void:
	var hangry = load_cat_copy("hangry_cat")
	assert_eq(hangry.name, "Hangry Cat")
	assert_eq(hangry.cost, 6)
	assert_eq(hangry.popularity, 4)
	assert_eq(hangry.cash, -1)
	assert_eq(hangry.trouble, 1)
	assert_eq(hangry.ability_type, Cat.AbilityType.BOOT_RANDOM_ADJACENT)
	assert_true(hangry.has_active_ability(), "Hangry Cat has an active ability")
	assert_true(hangry.targeted_ability(), "Hangry Cat ability targets an adjacent cat")
	assert_false(hangry.can_be_refreshed(), "Hangry Cat is repeatable so does not need refresh")
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.BOOT_RANDOM_ADJACENT), "CopyCat can copy BOOT_RANDOM_ADJACENT")
	assert_true(KirbyCat.is_copyable_ability(Cat.AbilityType.BOOT_RANDOM_ADJACENT), "Kirby Cat can copy BOOT_RANDOM_ADJACENT")

	var a = load_cat_copy("chill_cat")
	var b = load_cat_copy("fat_cat")
	var c = load_cat_copy("troublemaker_cat")
	var adj_solo: Array[Cat] = Cat.get_adjacent_cats(hangry, [hangry])
	assert_eq(adj_solo.size(), 0, "Solo Hangry Cat has no adjacent targets")
	var adj_bot: Array[Cat] = Cat.get_adjacent_cats(hangry, [hangry, a, b])
	assert_eq(adj_bot.size(), 1, "Bottom Hangry Cat has 1 adjacent target")
	assert_eq(adj_bot[0], a, "Bottom Hangry Cat only targets cat above")
	var tower_mid: Array[Cat] = [a, hangry, b, c]
	var adj_mid: Array[Cat] = Cat.get_adjacent_cats(hangry, tower_mid)
	assert_eq(adj_mid.size(), 2, "Middle Hangry Cat has 2 adjacent targets")
	assert_eq(adj_mid[0], a, "Middle Hangry Cat includes cat below")
	assert_eq(adj_mid[1], b, "Middle Hangry Cat includes cat above")
	assert_false(adj_mid.has(hangry), "Hangry Cat cannot target itself")
	assert_true(Cat.is_adjacent_boot_target(hangry, a, tower_mid), "Adjacent cat below is valid target")
	assert_true(Cat.is_adjacent_boot_target(hangry, b, tower_mid), "Adjacent cat above is valid target")
	assert_false(Cat.is_adjacent_boot_target(hangry, c, tower_mid), "Non-adjacent cat is invalid target")
	assert_false(Cat.is_adjacent_boot_target(hangry, hangry, tower_mid), "Hangry Cat cannot target itself")

func test_gambler_cat_stats_and_repeatable_gamble() -> void:
	var g = load_cat_copy("gambler_cat")
	assert_eq(g.name, "Gambler Cat")
	assert_eq(g.cost, 5)
	assert_eq(g.popularity, 0)
	assert_eq(g.cash, 1)
	assert_eq(g.trouble, 0)
	assert_eq(g.ability_type, Cat.AbilityType.GAMBLE)
	assert_true(g.has_active_ability(), "Gambler Cat has an active ability")
	assert_false(g.targeted_ability(), "Gambler Cat rolls first before targeting")
	assert_true(g.can_be_refreshed(), "Gambler Cat can be refreshed by Coffee Cat")
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.GAMBLE), "CopyCat can copy GAMBLE")
	assert_true(KirbyCat.is_copyable_ability(Cat.AbilityType.GAMBLE), "Kirby Cat can copy GAMBLE")

	var chill = load_cat_copy("chill_cat")
	var fat = load_cat_copy("fat_cat")
	var g2 = load_cat_copy("gambler_cat")
	# Roll 3 targets Pop > 0; Rolls 4-6 target Cash > 0 (including another Gambler Cat!)
	assert_false(Cat.is_gamble_roll_target(g, g, Cat.GAMBLE_CASH_1_ROLL), "Cannot target self")
	assert_true(Cat.is_gamble_roll_target(g, chill, Cat.GAMBLE_POP_1_ROLL), "Roll 3 can target Pop > 0 cat")
	assert_false(Cat.is_gamble_roll_target(g, fat, Cat.GAMBLE_POP_1_ROLL), "Roll 3 cannot target 0-Pop Fat Cat")
	assert_false(Cat.is_gamble_roll_target(g, chill, Cat.GAMBLE_CASH_1_ROLL), "Roll 4 cannot target 0-Cash Chill Cat")
	assert_true(Cat.is_gamble_roll_target(g, fat, Cat.GAMBLE_CASH_1_ROLL), "Roll 4 can target Fat Cat (+1 cash)")
	assert_true(Cat.is_gamble_roll_target(g, g2, Cat.GAMBLE_DOUBLE_ROLL), "Roll 6 can target another Gambler Cat (+1 base cash)")

	# Highest Pop+Cash selection for Roll 1
	var fortune = load_cat_copy("fortune_cat")
	var highest: Array[Cat] = Cat.pick_highest_pop_cash_cats([chill, fat, fortune], 5)
	assert_eq(highest.size(), 1)
	assert_eq(highest[0], fortune, "Fortune Cat (+$3) has highest Pop+Cash")

	# Roll 3: +1 permanent Pop
	var r3: Dictionary = g.apply_gamble_buff_to_target(chill, Cat.GAMBLE_POP_1_ROLL)
	assert_true(bool(r3["applied"]) and str(r3["outcome"]) == "pop_1")
	assert_eq(chill.popularity, 2)

	# Roll 4: +$1 permanent cash
	var r4: Dictionary = g.apply_gamble_buff_to_target(fat, Cat.GAMBLE_CASH_1_ROLL)
	assert_true(bool(r4["applied"]) and str(r4["outcome"]) == "cash_1")
	assert_eq(fat.cash, 2)
	assert_eq(fat.gamble_cash_boost, 1, "gamble_cash_boost tracks +1 roll")

	# Roll 5: +$2 permanent cash
	var r5: Dictionary = g.apply_gamble_buff_to_target(fat, Cat.GAMBLE_CASH_2_ROLL)
	assert_true(bool(r5["applied"]) and str(r5["outcome"]) == "cash_2")
	assert_eq(fat.cash, 4)
	assert_eq(fat.gamble_cash_boost, 3, "gamble_cash_boost tracks +2 roll")

	# Roll 6: double permanent cash
	var r6: Dictionary = g.apply_gamble_buff_to_target(fat, Cat.GAMBLE_DOUBLE_ROLL)
	assert_true(bool(r6["applied"]) and str(r6["outcome"]) == "double")
	assert_eq(fat.cash, 8)
	assert_eq(int(r6["cash_delta"]), 4)
	assert_eq(fat.gamble_cash_boost, 7, "gamble_cash_boost tracks doubled gain (+4)")

	# Roll 2: +1 TEMPORARY noise on Gambler Cat (clears on clean_up!)
	var r2: Dictionary = g.apply_gamble_to_target(null, Cat.GAMBLE_NOISE_ROLL)
	assert_true(bool(r2["applied"]) and str(r2["outcome"]) == "noise")
	assert_eq(g.trouble, 1)
	assert_eq(fat.gamble_cash_boost, 7, "Noise roll does not alter target gamble_cash_boost")

	# Roll 1: signals boot of highest Pop+Cash cat
	var r1: Dictionary = g.apply_gamble_to_target(null, Cat.GAMBLE_BOOT_ROLL)
	assert_true(bool(r1["applied"]) and bool(r1["booted"]) and str(r1["outcome"]) == "boot")

	# CopyCat & Kirby copy Gambler Cat
	var cc = load_cat_copy("copy_cat")
	assert_true(cc.copy_from(g), "CopyCat copies Gambler Cat")
	assert_eq(cc.ability_type, Cat.AbilityType.GAMBLE)
	var kirby = load_cat_copy("kirby_cat")
	assert_true(kirby.copy_from(g), "Kirby copies Gambler Cat")
	assert_eq(kirby.ability_type, Cat.AbilityType.GAMBLE)

	# clean_up clears temporary gamble noise while preserving target's permanent pop/cash buffs
	g.clean_up()
	fat.clean_up()
	chill.clean_up()
	assert_eq(g.trouble, 0, "Temporary gamble noise clears on clean_up")
	assert_eq(chill.popularity, 2, "Target pop buff persists across clean_up")
	assert_eq(fat.cash, 8, "Target cash buffs persist across clean_up")
	assert_eq(fat.gamble_cash_boost, 7, "Target gamble_cash_boost persists across clean_up")

	# Verify poker chip stack scales monotonically in chip count and stack count with cash boost
	var chips_script = load("res://gambler_chips_node.gd")
	var chips_node = chips_script.new()
	chips_node.configure(0, false, false)
	assert_eq(chips_node.get_total_chip_count(), 0, "No chips when boost is 0")
	assert_false(chips_node.visible)
	chips_node.configure(1, false, false)
	assert_eq(chips_node.get_total_chip_count(), 1)
	assert_eq(chips_node.get_stack_count(), 1)
	assert_true(chips_node.visible)
	chips_node.configure(4, false, false)
	assert_eq(chips_node.get_total_chip_count(), 4)
	assert_eq(chips_node.get_stack_count(), 1)
	chips_node.configure(6, false, true)
	assert_eq(chips_node.get_total_chip_count(), 6)
	assert_eq(chips_node.get_stack_count(), 2, "Boost +6 expands to 2 chip stacks")
	chips_node.configure(12, false, true)
	assert_eq(chips_node.get_total_chip_count(), 12)
	assert_eq(chips_node.get_stack_count(), 3, "Boost +12 expands to 3 chip stacks")
	chips_node.configure(40, false, false)
	assert_true(chips_node.get_total_chip_count() > 12, "Huge boosts grow larger chip mountain")
	assert_eq(chips_node.get_stack_count(), 3)
	chips_node.free()

	# Verify dice throw animation node instantiates cleanly
	var fx_script = load("res://cat_ability_effects.gd")
	var fx = fx_script.create_gamble_die(Vector2(400, 500), Vector2(400, 620), 6, "double", 5)
	assert_not_null(fx, "create_gamble_die returns an effect node")
	assert_eq(int(fx.gamble_die_roll), 6)
	fx.free()

func test_vampire_cat_stats_bite_and_spawn_scaling() -> void:
	var v1 = load_cat_copy("vampire_cat")
	var v2 = load_cat_copy("vampire_cat")
	assert_eq(v1.name, "Vampire Cat")
	assert_eq(v1.cost, 7)
	assert_eq(v1.popularity, 0)
	assert_eq(v1.cash, 0)
	assert_eq(v1.trouble, 0)
	assert_eq(v1.ability_type, Cat.AbilityType.VAMPIRE_BITE)
	assert_true(v1.has_active_ability(), "Vampire Cat has an active ability")
	assert_true(v1.targeted_ability(), "Vampire Cat ability is targeted")
	assert_true(v1.can_be_refreshed(), "Vampire Cat can be refreshed by Coffee Cat")

	var chill = load_cat_copy("chill_cat")
	var roomba = load_cat_copy("troublemaker_cat")
	var fat = load_cat_copy("fat_cat")
	var thief = load_cat_copy("thief_cat")

	assert_false(Cat.is_vampire_target(v1, v1), "Cannot target self")
	assert_false(Cat.is_vampire_target(v1, v2), "Cannot target another Vampire Cat")
	assert_true(Cat.is_vampire_target(v1, fat), "Can target 0-pop Fat Cat")
	assert_true(Cat.is_vampire_target(v1, thief), "Can target negative-pop Thief Cat")
	assert_true(Cat.is_vampire_target(v1, chill), "Can target Chill Cat (1 pop)")
	assert_true(Cat.is_vampire_target(v1, roomba), "Can target Roomba Cat (2 pop, 1 noise)")

	# Bite Roomba Cat: Vampire gains +2 perm pop, Roomba becomes -1 pop Vampire Spawn keeping noise=1 and no ability
	v1.popularity += maxi(0, roomba.popularity)
	var spawn_r: Cat = VampireCat.make_spawn_from(roomba)
	assert_eq(v1.popularity, 2, "Vampire Cat permanently gained Roomba's 2 pop")
	assert_true(spawn_r.is_vampire_spawn, "Converted cat is marked as Vampire Spawn")
	assert_eq(spawn_r.popularity, -1, "Vampire Spawn has -1 pop")
	assert_eq(spawn_r.trouble, 1, "Vampire Spawn keeps noise")
	assert_eq(spawn_r.ability_type, Cat.AbilityType.NONE, "Vampire Spawn has no ability")
	assert_false(Cat.is_vampire_target(v1, spawn_r), "Cannot target Vampire Spawn again")
	assert_not_null(v1.animated_sprite, "Vampire Cat has Dracula sprite scene")
	assert_not_null(spawn_r.animated_sprite, "Bitten noise cat has gothic Roomba sprite scene")
	assert_true(v1.animated_sprite.resource_path.ends_with("vampire_cat.tscn"), "Vampire Cat uses vampire_cat.tscn")
	assert_true(spawn_r.animated_sprite.resource_path.ends_with("roomba_vampire_spawn.tscn"), "Bitten Roomba Cat uses roomba_vampire_spawn.tscn")

	# Tribal scaling: each Vampire Cat gets +1 pop per Vampire Spawn in house
	var spawn_c: Cat = VampireCat.make_spawn_from(chill)
	assert_not_null(spawn_c.animated_sprite, "Bitten quiet cat has gothic Vampire Spawn sprite scene")
	assert_true(spawn_c.animated_sprite.resource_path.ends_with("vampire_spawn.tscn"), "Bitten Chill Cat uses vampire_spawn.tscn")
	var house_cats: Array[Cat] = [v1, v2, spawn_r, spawn_c]
	assert_eq(v1.get_popularity(house_cats, 5), 4, "v1 has 2 base + 2 from Spawns = 4")
	assert_eq(v2.get_popularity(house_cats, 5), 2, "v2 has 0 base + 2 from Spawns = 2")

func test_gambler_2d6_cat_all_outcomes_cost_and_cleanup() -> void:
	var g = load_cat_copy("gambler_2d6_cat")
	assert_eq(g.name, "2d6 GamblerCat")
	assert_eq(g.cost, 7)
	assert_eq(g.popularity, 0)
	assert_eq(g.cash, 1)
	assert_eq(g.trouble, 0)
	assert_eq(g.ability_type, Cat.AbilityType.GAMBLE_2D6)
	assert_true(g.has_active_ability(), "2d6 GamblerCat has active ability")
	assert_false(g.targeted_ability(), "2d6 GamblerCat is untargeted")
	assert_true(g.can_be_refreshed(), "2d6 GamblerCat can be refreshed by Barista Cat")
	assert_true(CopyCat.is_copyable_ability(Cat.AbilityType.GAMBLE_2D6))
	assert_true(KirbyCat.is_copyable_ability(Cat.AbilityType.GAMBLE_2D6))
	assert_eq(g.get_gamble_2d6_next_cost(), 0, "First roll of day is $0")

	# Verify all 11 unique sums (2..12) on fresh copies + escalating cost & Comp Spin free roll
	var expected_outcomes: Dictionary = {
		2: "snake_eyes", 3: "bad_beat", 4: "house_tax", 5: "comp_spin",
		6: "side_bet", 7: "lucky_7", 8: "double_down", 9: "hot_streak",
		10: "buy_bar", 11: "yo_leven", 12: "boxcars",
	}
	var seen_outcomes: Dictionary = {}
	for total in range(2, 13):
		var c = load_cat_copy("gambler_2d6_cat")
		var d1: int = mini(6, maxi(1, total - 1))
		var d2: int = total - d1
		var r: Dictionary = c.apply_gamble_2d6_roll(d1, d2)
		assert_true(bool(r["applied"]), "Roll %d applied" % total)
		assert_eq(int(r["total"]), total)
		assert_eq(str(r["outcome"]), expected_outcomes[total])
		assert_false(seen_outcomes.has(str(r["outcome"])), "Each sum 2..12 has a unique outcome")
		seen_outcomes[str(r["outcome"])] = true
		match total:
			2:
				assert_eq(c.trouble, 2)
			3:
				assert_eq(c.trouble, 1)
			4:
				assert_eq(c.cash, 0) # base 1 - 1
			5:
				assert_eq(c.popularity, 1)
				assert_eq(c.get_gamble_2d6_next_cost(), 0, "Comp Spin makes next roll $0")
			6:
				assert_eq(c.cash, 3) # base 1 + 2
			7:
				assert_eq(c.popularity, 3)
			8:
				assert_eq(c.popularity, 2)
				assert_eq(c.cash, 2) # base 1 + 1
			9:
				assert_eq(c.popularity, 5)
			10:
				assert_eq(c.popularity, 2)
				assert_true(bool(r["refresh_others"]))
			11:
				assert_eq(c.popularity, 4)
				assert_eq(c.cash, 2) # base 1 + perm 1
				assert_eq(c.gamble_cash_boost, 1)
			12:
				assert_eq(c.popularity, 12) # temp 10 + perm 2
				assert_eq(c.cash, 3) # base 1 + perm 2
				assert_eq(c.gamble_cash_boost, 2)

	# Escalating cost ladder: $0 -> $1 -> (roll 5 Comp Spin -> $0 without advancing) -> $2 -> Barista reset -> $0
	var r0: Dictionary = g.apply_gamble_2d6_roll(3, 4) # 7 (+3 Pop), costs $0
	assert_eq(int(r0["roll_cost"]), 0)
	assert_eq(g.get_gamble_2d6_next_cost(), 1)
	var r1: Dictionary = g.apply_gamble_2d6_roll(2, 3) # 5 (Comp Spin), costs $1, next is $0
	assert_eq(int(r1["roll_cost"]), 1)
	assert_eq(g.get_gamble_2d6_next_cost(), 0, "Comp Spin waives next roll cost")
	var r_free: Dictionary = g.apply_gamble_2d6_roll(5, 6) # 11 (+4 Pop, perm +$1), costs $0, does not advance ladder beyond 2
	assert_eq(int(r_free["roll_cost"]), 0)
	assert_eq(g.get_gamble_2d6_next_cost(), 2, "Ladder resumes at $2 after Comp Spin")
	var r2: Dictionary = g.apply_gamble_2d6_roll(6, 6) # 12 (+10 Pop, perm +2P/+$2), costs $2
	assert_eq(int(r2["roll_cost"]), 2)
	assert_eq(g.get_gamble_2d6_next_cost(), 3)
	assert_true(g.has_gamble_2d6_spent_rolls())
	g.reset_gamble_2d6_cost()
	assert_eq(g.get_gamble_2d6_next_cost(), 0, "Barista cost reset returns to $0")

	# End-of-day clean_up strips temporary Pop/Cash/Noise while preserving permanent 11/12 buffs
	g.apply_gamble_2d6_roll(1, 1) # +2 temp noise
	assert_eq(g.trouble, 2)
	g.clean_up()
	assert_eq(g.trouble, 0, "Temporary 2d6 noise resets on clean_up")
	assert_eq(g.popularity, 2, "Permanent +2 Pop from Boxcars persists")
	assert_eq(g.cash, 4, "Base $1 + perm $1 (11) + perm $2 (12) = $4 persists")
	assert_eq(g.gamble_cash_boost, 3, "Poker chip boost persists")
	assert_eq(g.get_gamble_2d6_next_cost(), 0, "Roll cost resets on clean_up")

	# CopyCat & Kirby copy clean base stats and fresh $0 counter
	g.apply_gamble_2d6_roll(4, 5) # +5 temp pop, cost now $1
	var copy = load_cat_copy("copy_cat")
	assert_true(copy.copy_from(g))
	assert_eq(copy.ability_type, Cat.AbilityType.GAMBLE_2D6)
	assert_eq(copy.get_gamble_2d6_next_cost(), 0, "CopyCat starts with fresh $0 roll cost")
	var kirby = load_cat_copy("kirby_cat")
	assert_true(kirby.copy_from(g))
	assert_eq(kirby.popularity, 2, "Kirby strips temporary 2d6 Pop when copying")
	assert_eq(kirby.cash, 4, "Kirby keeps permanent cash when copying")
	assert_eq(kirby.get_gamble_2d6_next_cost(), 0)

	# 2-dice VFX instantiates cleanly
	var fx_script = load("res://cat_ability_effects.gd")
	var fx = fx_script.create_gamble_2d6_dice(Vector2(300, 500), 6, 6, "boxcars", "6+6 = 12 · BOXCARS!", 0.2, 0.2)
	assert_not_null(fx)
	fx.free()
