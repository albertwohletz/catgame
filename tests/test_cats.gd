extends "res://tests/test_suite.gd"

func get_suite_name() -> String:
	return "CatResourceTests"

func get_tests() -> Array[String]:
	return [
		"test_all_cat_resources_load_cleanly",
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
		"test_targeted_abilities_classification",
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
	var noisy2 = load_cat_copy("bongo_cat")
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
	var dbz = load_cat_copy("super_saiyan_cat")
	assert_eq(dbz.get_popularity(_cats([dbz]), 5), 0)
	dbz.on_enter()
	assert_eq(dbz.get_popularity(_cats([dbz]), 5), 1)
	dbz.on_enter()
	assert_eq(dbz.get_popularity(_cats([dbz]), 5), 2)

func test_schrodinger_cat_quantum_states() -> void:
	var sch = load_cat_copy("shrodinger_cat")
	sch.alive = true
	sch.trouble = 0
	assert_eq(sch.get_popularity(_cats([sch]), 5), 4, "Alive Schrödinger gives 4 popularity")
	assert_eq(sch.get_cash(_cats([sch])), 0, "Alive Schrödinger gives 0 cash")

	sch.shop_toggle_alive()
	assert_false(sch.alive, "shop_toggle_alive flips alive state")
	assert_eq(sch.trouble, 1, "Dead Schrödinger causes 1 noise")
	assert_eq(sch.get_popularity(_cats([sch]), 5), 0, "Dead Schrödinger gives 0 popularity")
	assert_eq(sch.get_cash(_cats([sch])), 4, "Dead Schrödinger gives 4 cash")

func test_active_and_passive_ability_classification() -> void:
	var bug_catcher = load_cat_copy("bug_catcher")
	assert_true(bug_catcher.has_active_ability(), "Bug Catcher (SCORE_NEXT_CAT) must have an active clickable ability")

	var love = load_cat_copy("love_cat")
	var alien = load_cat_copy("alien_cat")
	var king = load_cat_copy("king_cat")
	assert_false(love.has_active_ability(), "EXTRA is a passive on-enter trigger, not a clickable active ability")
	assert_false(alien.has_active_ability(), "Alien Cat EXTRA is not a clickable active ability")
	assert_false(king.has_active_ability(), "King Cat EXTRA_2 is not a clickable active ability")

func test_targeted_abilities_classification() -> void:
	assert_true(load_cat_copy("police_cat").targeted_ability(), "BOOT is targeted")
	assert_true(load_cat_copy("photographer_cat").targeted_ability(), "SCORE_CAT is targeted")
	assert_true(load_cat_copy("witch_cat").targeted_ability(), "BUFF_CAT is targeted")
	assert_true(load_cat_copy("trampoline_cat").targeted_ability(), "STAR_SWAP is targeted")
	assert_false(load_cat_copy("amogus_cat").targeted_ability(), "PEEK is not targeted")
	assert_false(load_cat_copy("coffee_cat").targeted_ability(), "REFRESH_CATS is not targeted")
	assert_false(load_cat_copy("therapist_cat").targeted_ability(), "SILENCE_CATS is not targeted")
