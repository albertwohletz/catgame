class_name RunStats
extends Resource

@export var days: int = 0
@export var cats: Array[Cat] = []
@export var cat_tower_size: int = 0
@export var days_failed: int = 0
@export var total_popularity: int = 0
@export var total_cash: int = 0
@export var time_seconds: int = 0
@export var best_pop_day: int = 0
@export var best_cash_day: int = 0
@export var scenario: int = 0
@export var scenario_code: String = ""
@export var is_random_scenario: bool = false
@export var shop_cats: Array[String] = []
@export var random_win_streak: int = 0
@export var random_best_streak: int = 0
@export var scenario_win_streak: int = 0
@export var scenario_best_streak: int = 0
@export var scenario_fast_streak: int = 0
@export var first_mastered: bool = false
@export var first_gold_starred: bool = false
# Per-day timeline entries:
# {
#   "day": int,
#   "pop_earned": int,
#   "cash_earned": int,
#   "busted": bool,
#   "bust_reason": String, # "", "noise", "overflow", or "bamboozled"
#   "salvaged_cat": Cat,
#   "salvaged_cat_name": String,
#   "won": bool,
#   "iou_type": String, # "", "cash", or "pop"
#   "iou_penalty": int,
#   "cats_bought": Array[Cat],
#   "tower_upgrades": int,
# }
@export var daily_history: Array[Dictionary] = []

# Per-cat run aggregates (keyed by canonical cat name so CopyCat/Kirby credit themselves)
@export var cat_pop_totals: Dictionary = {}
@export var cat_cash_totals: Dictionary = {}
@export var cat_ability_uses: Dictionary = {}
@export var cat_boot_counts: Dictionary = {}
@export var cat_bust_counts: Dictionary = {}
@export var cat_noise_cancelled: Dictionary = {}
var cat_templates: Dictionary = {}

# Push-your-luck and aggregate run highlights
@export var risky_draws_attempted: int = 0
@export var risky_draws_survived: int = 0
@export var noise_two_risky_admits: int = 0
@export var current_risky_streak: int = 0
@export var best_risky_streak: int = 0
@export var total_abilities_used: int = 0
@export var total_cats_booted: int = 0
@export var total_noise_cancelled: int = 0

# Novel / funny end-game badge triggers
@export var winning_stars: int = 0
@export var winning_board_cats: Array[Cat] = []
@export var won_with_mew: bool = false
@export var max_stars_on_final_day: int = 0
@export var tower_collapses: int = 0
@export var jenga_culprit_name: String = ""
@export var maracas_busts: int = 0
@export var triple_roomba_starts: int = 0
@export var day_one_triple_roomba: bool = false
@export var first_cat_busts: int = 0
@export var first_cat_bust_name: String = ""
@export var max_single_cat_base_pop: int = 0
@export var max_single_cat_base_pop_name: String = ""
@export var quantum_noisy_rolls: int = 0
@export var quantum_pop_rolls: int = 0
@export var copied_species_seen: Dictionary = {}
@export var copy_actor_name: String = ""
@export var max_barista_refresh: int = 0
@export var barista_actor_name: String = ""
@export var hangry_boots: int = 0
@export var starter_cats_vampired: int = 0
@export var max_single_cat_base_cash: int = 0
@export var max_single_cat_base_cash_name: String = ""
@export var gamble_cats_deleted: int = 0

const STARTER_CAT_NAMES: Array[String] = ["Chill Cat", "Roomba Cat", "Fat Cat"]
const TOTAL_STARTER_CATS: int = 10

static func canonicalize_cat_name(raw_name: String) -> String:
	var raw: String = raw_name.strip_edges()
	if raw.begins_with("CopyCat ("):
		return "CopyCat"
	if raw.begins_with("Kirby ("):
		return "Kirby Cat"
	return raw

static func get_canonical_cat_name(cat: Cat) -> String:
	if cat == null:
		return ""
	return canonicalize_cat_name(str(cat.name))

static func is_starter_cat(cat: Cat) -> bool:
	if cat == null or cat.is_vampire_spawn:
		return false
	return STARTER_CAT_NAMES.has(get_canonical_cat_name(cat))

func _remember_cat_template(cat: Cat, canonical_name: String) -> void:
	if cat == null or canonical_name.is_empty():
		return
	if not cat_templates.has(canonical_name):
		cat_templates[canonical_name] = cat

func _count_deck_copies(canonical_name: String) -> int:
	var count: int = 0
	for c in cats:
		if c != null and get_canonical_cat_name(c) == canonical_name:
			count += 1
	return count

func _find_template_for_name(canonical_name: String) -> Cat:
	if cat_templates.has(canonical_name) and cat_templates[canonical_name] is Cat:
		return cat_templates[canonical_name]
	for c in cats:
		if c != null and get_canonical_cat_name(c) == canonical_name:
			return c
	return null

func _get_cat_for_badge(canonical_name: String, fallback_tres: String = "") -> Cat:
	if not canonical_name.is_empty():
		var found = _find_template_for_name(canonical_name)
		if found != null:
			return found
	if not fallback_tres.is_empty() and ResourceLoader.exists(fallback_tres):
		var res = load(fallback_tres)
		if res is Cat:
			return res
	return null

func record_cat_score(cat: Cat, pop: int, cash: int) -> void:
	var key = get_canonical_cat_name(cat)
	if key.is_empty():
		return
	_remember_cat_template(cat, key)
	if pop != 0:
		cat_pop_totals[key] = int(cat_pop_totals.get(key, 0)) + pop
	if cash != 0:
		cat_cash_totals[key] = int(cat_cash_totals.get(key, 0)) + cash

func record_ability_use(cat: Cat) -> void:
	var key = get_canonical_cat_name(cat)
	if key.is_empty():
		return
	_remember_cat_template(cat, key)
	cat_ability_uses[key] = int(cat_ability_uses.get(key, 0)) + 1
	total_abilities_used += 1

func record_cat_booted(cat: Cat) -> void:
	var key = get_canonical_cat_name(cat)
	if key.is_empty():
		return
	_remember_cat_template(cat, key)
	cat_boot_counts[key] = int(cat_boot_counts.get(key, 0)) + 1
	total_cats_booted += 1

func record_cat_bust(cat: Cat) -> void:
	var key = get_canonical_cat_name(cat)
	if key.is_empty():
		return
	_remember_cat_template(cat, key)
	cat_bust_counts[key] = int(cat_bust_counts.get(key, 0)) + 1

func record_noise_cancelled(cat: Cat, amount: int) -> void:
	if amount <= 0:
		return
	var key = get_canonical_cat_name(cat)
	if key.is_empty():
		return
	_remember_cat_template(cat, key)
	cat_noise_cancelled[key] = int(cat_noise_cancelled.get(key, 0)) + amount
	total_noise_cancelled += amount

func record_risky_draw(survived: bool) -> void:
	risky_draws_attempted += 1
	noise_two_risky_admits += 1
	if survived:
		risky_draws_survived += 1
		current_risky_streak += 1
		best_risky_streak = maxi(best_risky_streak, current_risky_streak)
	else:
		current_risky_streak = 0

func record_noise_two_risky_admit() -> void:
	noise_two_risky_admits += 1

func record_won_with_mew(mew_cat: Cat) -> void:
	won_with_mew = true
	if mew_cat != null:
		_remember_cat_template(mew_cat, get_canonical_cat_name(mew_cat))

func record_final_day_stars(stars_in_house: int) -> void:
	max_stars_on_final_day = maxi(max_stars_on_final_day, stars_in_house)

func record_tower_collapse(culprit: Cat = null) -> void:
	tower_collapses += 1
	if culprit != null:
		var key = get_canonical_cat_name(culprit)
		if not key.is_empty():
			_remember_cat_template(culprit, key)
			if jenga_culprit_name.is_empty():
				jenga_culprit_name = key

func record_maracas_bust(maracas_cat: Cat = null) -> void:
	maracas_busts += 1
	if maracas_cat != null:
		_remember_cat_template(maracas_cat, get_canonical_cat_name(maracas_cat))

func record_triple_roomba_start(roomba_cat: Cat = null) -> void:
	triple_roomba_starts += 1
	if roomba_cat != null:
		_remember_cat_template(roomba_cat, get_canonical_cat_name(roomba_cat))

func record_day_one_triple_roomba(roomba_cat: Cat = null) -> void:
	day_one_triple_roomba = true
	if roomba_cat != null:
		_remember_cat_template(roomba_cat, get_canonical_cat_name(roomba_cat))

func record_first_cat_bust(opening_cat: Cat = null) -> void:
	first_cat_busts += 1
	if opening_cat != null:
		var key = get_canonical_cat_name(opening_cat)
		if not key.is_empty():
			_remember_cat_template(opening_cat, key)
			if first_cat_bust_name.is_empty():
				first_cat_bust_name = key

func record_cat_base_pop(cat: Cat) -> void:
	if cat == null:
		return
	if cat.popularity > max_single_cat_base_pop:
		max_single_cat_base_pop = cat.popularity
		var key = get_canonical_cat_name(cat)
		max_single_cat_base_pop_name = key
		_remember_cat_template(cat, key)

func record_quantum_roll(cat: Cat, was_noisy: bool) -> void:
	if cat != null:
		_remember_cat_template(cat, get_canonical_cat_name(cat))
	if was_noisy:
		quantum_noisy_rolls += 1
	else:
		quantum_pop_rolls += 1

func record_copy_species(actor_cat: Cat, target_name: String) -> void:
	var clean_target: String = target_name.strip_edges()
	if not clean_target.is_empty():
		copied_species_seen[clean_target] = true
	if actor_cat != null:
		var actor_key = get_canonical_cat_name(actor_cat)
		_remember_cat_template(actor_cat, actor_key)
		if copy_actor_name.is_empty():
			copy_actor_name = actor_key

func record_barista_refresh(barista_cat: Cat, refreshed_count: int) -> void:
	if refreshed_count > max_barista_refresh:
		max_barista_refresh = refreshed_count
	if barista_cat != null:
		var key = get_canonical_cat_name(barista_cat)
		_remember_cat_template(barista_cat, key)
		if barista_actor_name.is_empty():
			barista_actor_name = key

func record_hangry_boot(caster_cat: Cat = null) -> void:
	hangry_boots += 1
	if caster_cat != null:
		_remember_cat_template(caster_cat, get_canonical_cat_name(caster_cat))

func record_vampire_bite(source_cat: Cat, target_cat: Cat) -> void:
	if source_cat != null:
		_remember_cat_template(source_cat, get_canonical_cat_name(source_cat))
	if is_starter_cat(target_cat):
		starter_cats_vampired += 1

func record_cat_base_cash(cat: Cat) -> void:
	if cat == null:
		return
	if cat.cash > max_single_cat_base_cash:
		max_single_cat_base_cash = cat.cash
		var key = get_canonical_cat_name(cat)
		max_single_cat_base_cash_name = key
		_remember_cat_template(cat, key)

func record_gamble_delete(deleted_cat: Cat = null, gambler_cat: Cat = null) -> void:
	gamble_cats_deleted += 1
	if deleted_cat != null:
		_remember_cat_template(deleted_cat, get_canonical_cat_name(deleted_cat))
	if gambler_cat != null:
		_remember_cat_template(gambler_cat, get_canonical_cat_name(gambler_cat))

func get_iou_count() -> int:
	var total: int = 0
	for d in daily_history:
		if not str(d.get("iou_type", "")).is_empty():
			total += 1
	return total

func get_deck_star_count() -> int:
	var total: int = 0
	for c in cats:
		if c != null and c.star:
			total += 1
	return total

func get_winning_star_cats() -> Array[Cat]:
	var out: Array[Cat] = []
	for c in winning_board_cats:
		if c != null and c.star:
			out.append(c)
	if not out.is_empty():
		return out
	for c in cats:
		if c != null and c.star:
			out.append(c)
	return out

func _pick_top_entry(totals: Dictionary) -> Dictionary:
	var best_name: String = ""
	var best_val: int = 0
	var keys = totals.keys()
	keys.sort()
	for k in keys:
		var name_str: String = str(k)
		var val: int = int(totals[k])
		if val > best_val:
			best_val = val
			best_name = name_str
	if best_val <= 0 or best_name.is_empty():
		return {}
	return {
		"name": best_name,
		"value": best_val,
		"copies": _count_deck_copies(best_name),
		"cat": _find_template_for_name(best_name),
	}

func get_pop_mvp() -> Dictionary:
	return _pick_top_entry(cat_pop_totals)

func get_cash_mvp() -> Dictionary:
	return _pick_top_entry(cat_cash_totals)

func get_ability_mvp() -> Dictionary:
	return _pick_top_entry(cat_ability_uses)

func get_most_booted_cat() -> Dictionary:
	return _pick_top_entry(cat_boot_counts)

func get_top_troublemaker() -> Dictionary:
	return _pick_top_entry(cat_bust_counts)

func get_peacekeeper_mvp() -> Dictionary:
	return _pick_top_entry(cat_noise_cancelled)

func get_total_cats_bought() -> int:
	var total: int = 0
	for d in daily_history:
		var cb = d.get("cats_bought", [])
		if cb is Array:
			total += cb.size()
	return total

func _make_badge_item(id: String, name_txt: String, subtitle: String, pill: String, cat_obj: Cat, badge_text: String, accent: String, tier: String, icon_tex: Texture2D = null, tooltip_txt: String = "") -> Dictionary:
	return {
		"id": id,
		"kind": "badge",
		"tier": tier,
		"title": "BADGE" if tier == "rare" else "CHALLENGE",
		"name": name_txt,
		"subtitle": subtitle,
		"detail": pill,
		"badge_text": badge_text,
		"cat": cat_obj,
		"icon_texture": icon_tex,
		"accent": accent,
		"tooltip": tooltip_txt if not tooltip_txt.is_empty() else ("[b]%s[/b]\n%s" % [name_txt, subtitle]),
	}

func _evaluate_end_badges(won: bool) -> Dictionary:
	var rare: Array[Dictionary] = []
	var challenges: Array[Dictionary] = []

	# --- Tier 1 & 2: Rare, novel, or funny events ---
	if won and won_with_mew:
		rare.append(_make_badge_item(
			"mew_miracle",
			"Mew Miracle",
			"Won with a summoned Mew Cat!",
			"★ Mew",
			_get_cat_for_badge("Mew Cat", "res://cats/mew_cat.tres"),
			"★",
			"purple",
			"rare",
			null,
			"[b]Mew Miracle[/b]\nWon the game with a PokeMaster-summoned Mew Cat on your winning Star board."
		))

	if won and days >= 25:
		rare.append(_make_badge_item(
			"buzzer_beater",
			"Buzzer Beater",
			"Won on the very last day!",
			"Day 25",
			null,
			"25",
			"amber",
			"rare",
			null,
			"[b]Buzzer Beater[/b]\nClutched the win on Day 25, the very last day before your owner returned."
		))

	if not won and (max_stars_on_final_day >= 3 or get_deck_star_count() >= 4):
		var sc_sub: String = "Hit 3/4 Stars on Day 25!" if max_stars_on_final_day >= 3 else ("Had %d ★ Cats in deck!" % get_deck_star_count())
		var sc_tip: String = "[b]So Close![/b]\nReached Day 25 with 3 of 4 Star Cats in the house." if max_stars_on_final_day >= 3 else ("[b]So Close![/b]\nRan out of days while holding %d Star Cats in your deck." % get_deck_star_count())
		rare.append(_make_badge_item(
			"so_close",
			"So Close!",
			sc_sub,
			"3/4 ★" if max_stars_on_final_day >= 3 else ("%d ★" % get_deck_star_count()),
			null,
			"3/4",
			"amber",
			"rare",
			null,
			sc_tip
		))

	if tower_collapses > 0:
		var jm_sub: String = "Tower collapsed & still won!" if won else ("Collapsed tower %d×" % tower_collapses)
		var jm_tip: String = "[b]Jenga Master[/b]\nOverflowed the Cat Tower %d time%s%s." % [
			tower_collapses,
			"" if tower_collapses == 1 else "s",
			" and still won the run" if won else "",
		]
		rare.append(_make_badge_item(
			"jenga_master",
			"Jenga Master",
			jm_sub,
			"%d×" % tower_collapses if tower_collapses > 1 else "Crash!",
			_get_cat_for_badge(jenga_culprit_name),
			"×",
			"coral",
			"rare",
			null,
			jm_tip
		))

	if maracas_busts > 0:
		var mb_sub: String = "Busted on a Maracas shake!" if maracas_busts == 1 else ("Busted %d× shaking Maracas!" % maracas_busts)
		rare.append(_make_badge_item(
			"shook_too_hard",
			"Shook Too Hard",
			mb_sub,
			"♫ Bust",
			_get_cat_for_badge("Maracas Cat", "res://cats/maracas_cat.tres"),
			"♫",
			"coral",
			"rare",
			null,
			"[b]Shook Too Hard[/b]\nBusted a day by shaking Maracas Cat at 2/3 Noise (%d time%s)." % [maracas_busts, "" if maracas_busts == 1 else "s"]
		))

	if day_one_triple_roomba:
		rare.append(_make_badge_item(
			"what_are_the_odds",
			"What are the odds?",
			"First 3 draws of Day 1 were all Roomba Cats!",
			"Day 1 · 3×",
			_get_cat_for_badge("Roomba Cat", "res://cats/troublemaker_cat.tres"),
			"1/30",
			"coral",
			"rare",
			null,
			"[b]What are the odds?[/b]\nDrew 3 Roomba Cats as your very first 3 draws on Day 1 (a 1-in-30 opening!)."
		))

	if first_cat_busts > 0:
		var esc_sub: String = "Busted a day on the very first cat!" if first_cat_busts == 1 else ("Busted on the 1st cat %d×!" % first_cat_busts)
		var esc_cat_name: String = first_cat_bust_name if not first_cat_bust_name.is_empty() else "King Cat"
		rare.append(_make_badge_item(
			"that_escalated_quickly",
			"That escalated quickly",
			esc_sub,
			"1st Cat" if first_cat_busts == 1 else ("%d×" % first_cat_busts),
			_get_cat_for_badge(esc_cat_name, "res://cats/king_cat.tres"),
			"1st",
			"red",
			"rare",
			null,
			"[b]That escalated quickly[/b]\nBusted a day on your very first cat drawn via an extra-cat chain%s." % ("" if first_cat_busts == 1 else (" (%d times)" % first_cat_busts))
		))

	if triple_roomba_starts > 0:
		var tr_sub: String = "First 3 draws were all Roomba Cats!" if triple_roomba_starts == 1 else ("3 opening Roombas %d×!" % triple_roomba_starts)
		rare.append(_make_badge_item(
			"bamboozled",
			"BAMBOOZLED",
			tr_sub,
			"3× Roomba" if triple_roomba_starts == 1 else ("%d×" % triple_roomba_starts),
			_get_cat_for_badge("Roomba Cat", "res://cats/troublemaker_cat.tres"),
			"3×♫",
			"coral",
			"rare",
			null,
			"[b]BAMBOOZLED[/b]\nDrew 3 Roomba Cats as your very first 3 draws of a day (%d time%s)." % [triple_roomba_starts, "" if triple_roomba_starts == 1 else "s"]
		))

	if won and winning_stars >= 5:
		rare.append(_make_badge_item(
			"star_studded",
			"Star-Studded",
			"Won with %d Star Cats on the tower!" % winning_stars,
			"%d ★" % winning_stars,
			null,
			"%d★" % winning_stars,
			"pop",
			"rare",
			null,
			"[b]Star-Studded[/b]\nEnded the winning day with %d Star Cats on the tower instead of stopping at 4." % winning_stars
		))

	var iou_cnt: int = get_iou_count()
	var iou_tex: Texture2D = load("res://sprites/cats/meow_iou.png") if ResourceLoader.exists("res://sprites/cats/meow_iou.png") else null
	if won and iou_cnt >= 1:
		rare.append(_make_badge_item(
			"debt_collector",
			"Debt Collector",
			"Paid %d I.O.U. & still won!" % iou_cnt if iou_cnt == 1 else ("Paid %d I.O.U.s & still won!" % iou_cnt),
			"IOU ×%d" % iou_cnt,
			null,
			"IOU",
			"amber",
			"rare",
			iou_tex,
			"[b]Debt Collector[/b]\nEnded %d day%s with negative Cash or Popularity (paying an I.O.U. penalty) and still won." % [iou_cnt, "" if iou_cnt == 1 else "s"]
		))
	elif not won and iou_cnt >= 2:
		rare.append(_make_badge_item(
			"debt_spiral",
			"Debt Spiral",
			"Hit with %d I.O.U. penalties" % iou_cnt,
			"IOU ×%d" % iou_cnt,
			null,
			"IOU",
			"red",
			"rare",
			iou_tex,
			"[b]Debt Spiral[/b]\nEnded %d days with negative Cash or Popularity, triggering repeated I.O.U. penalties." % iou_cnt
		))

	if max_single_cat_base_pop >= 10:
		var pow_cat_name: String = max_single_cat_base_pop_name if not max_single_cat_base_pop_name.is_empty() else "A cat"
		rare.append(_make_badge_item(
			"over_9000",
			"Over 9000!",
			"%s reached %d base Pop!" % [pow_cat_name, max_single_cat_base_pop],
			"%d Pop" % max_single_cat_base_pop,
			_get_cat_for_badge(max_single_cat_base_pop_name),
			"9K+",
			"pop",
			"rare",
			null,
			"[b]Over 9000![/b]\nPermanently powered up %s to %d base Popularity (10+ required)." % [pow_cat_name, max_single_cat_base_pop]
		))

	if quantum_noisy_rolls >= 4:
		rare.append(_make_badge_item(
			"quantum_cursed",
			"Quantum Cursed",
			"Schrödinger rolled noisy %d×!" % quantum_noisy_rolls,
			"%d× ♫" % quantum_noisy_rolls,
			_get_cat_for_badge("Schrödinger's cat", "res://cats/shrodinger_cat.tres"),
			"?",
			"coral",
			"rare",
			null,
			"[b]Quantum Cursed[/b]\nSchrödinger's cat rolled its noisy Cash outcome %d times across the run (4+ required)." % quantum_noisy_rolls
		))
	elif quantum_pop_rolls >= 4 and quantum_noisy_rolls == 0:
		rare.append(_make_badge_item(
			"quantum_blessed",
			"Quantum Blessed",
			"Schrödinger rolled Pop %d/%d!" % [quantum_pop_rolls, quantum_pop_rolls],
			"%d/%d" % [quantum_pop_rolls, quantum_pop_rolls],
			_get_cat_for_badge("Schrödinger's cat", "res://cats/shrodinger_cat.tres"),
			"?",
			"green",
			"rare",
			null,
			"[b]Quantum Blessed[/b]\nSchrödinger's cat rolled its quiet Popularity outcome %d out of %d times with zero noisy rolls." % [quantum_pop_rolls, quantum_pop_rolls]
		))

	if copied_species_seen.size() >= 3:
		var form_names: Array = copied_species_seen.keys()
		form_names.sort()
		var forms_str: String = ", ".join(form_names)
		rare.append(_make_badge_item(
			"identity_crisis",
			"Identity Crisis",
			"Copied %d different cat types!" % copied_species_seen.size(),
			"%d forms" % copied_species_seen.size(),
			_get_cat_for_badge(copy_actor_name if not copy_actor_name.is_empty() else "CopyCat", "res://cats/copy_cat.tres"),
			"×%d" % copied_species_seen.size(),
			"purple",
			"rare",
			null,
			"[b]Identity Crisis[/b]\nCopied %d different cat types in one run: %s." % [copied_species_seen.size(), forms_str]
		))

	if max_barista_refresh >= 3:
		rare.append(_make_badge_item(
			"overcaffeinated",
			"Overcaffeinated",
			"Barista refreshed %d cats in one sip!" % max_barista_refresh,
			"%d cats" % max_barista_refresh,
			_get_cat_for_badge(barista_actor_name if not barista_actor_name.is_empty() else "Barista Cat", "res://cats/coffee_cat.tres"),
			"×%d" % max_barista_refresh,
			"amber",
			"rare",
			null,
			"[b]Overcaffeinated[/b]\nBarista Cat refreshed %d already-used cat abilities in a single activation (3+ required)." % max_barista_refresh
		))

	var photo_uses: int = int(cat_ability_uses.get("Photographer Cat", 0))
	if photo_uses >= 5:
		rare.append(_make_badge_item(
			"paparazzi",
			"Paparazzi",
			"Snapped %d cat photos!" % photo_uses,
			"%d pics" % photo_uses,
			_get_cat_for_badge("Photographer Cat", "res://cats/photographer_cat.tres"),
			"PIC",
			"purple",
			"rare",
			null,
			"[b]Paparazzi[/b]\nUsed Photographer Cat's camera %d times across the run (5+ required)." % photo_uses
		))

	if hangry_boots > 25:
		rare.append(_make_badge_item(
			"hangriest_cat",
			"Hangriest Cat",
			"Hangry Cat booted %d cats!" % hangry_boots,
			"%d boots" % hangry_boots,
			_get_cat_for_badge("Hangry Cat", "res://cats/hangry_cat.tres"),
			">25",
			"coral",
			"rare",
			null,
			"[b]Hangriest Cat[/b]\nBooted %d cats with Hangry Cat across the run (over 25 required)." % hangry_boots
		))

	if starter_cats_vampired >= TOTAL_STARTER_CATS:
		rare.append(_make_badge_item(
			"spawn_camper",
			"Spawn Camper",
			"Turned all 10 starter cats into Spawn!",
			"10/10",
			_get_cat_for_badge("Vampire Cat", "res://cats/vampire_cat.tres"),
			"10/10",
			"purple",
			"rare",
			null,
			"[b]Spawn Camper[/b]\nTurned all 10 starter cats (4 Chill, 4 Roomba, 2 Fat) into Vampire Spawn."
		))

	if max_single_cat_base_cash >= 30:
		var rich_cat_name: String = max_single_cat_base_cash_name if not max_single_cat_base_cash_name.is_empty() else "A cat"
		rare.append(_make_badge_item(
			"know_when_to_hold_em",
			"Know When to Hold 'Em",
			"%s reached $%d Cash!" % [rich_cat_name, max_single_cat_base_cash],
			"$%d" % max_single_cat_base_cash,
			_get_cat_for_badge("Gambler Cat", "res://cats/gambler_cat.tres"),
			"$30+",
			"green",
			"rare",
			null,
			"[b]Know When to Hold 'Em[/b]\nGambled %s up to $%d base Cash ($30+ required)." % [rich_cat_name, max_single_cat_base_cash]
		))

	if gamble_cats_deleted >= 2:
		rare.append(_make_badge_item(
			"know_when_to_fold_em",
			"Know When to Fold 'Em",
			"Gambler deleted %d cats from deck!" % gamble_cats_deleted,
			"%d lost" % gamble_cats_deleted,
			_get_cat_for_badge("Gambler Cat", "res://cats/gambler_cat.tres"),
			"×%d" % gamble_cats_deleted,
			"red",
			"rare",
			null,
			"[b]Know When to Fold 'Em[/b]\nRolled a 1 with Gambler Cat and permanently deleted %d cats from your deck (2+ required)." % gamble_cats_deleted
		))

	if best_risky_streak >= 9:
		rare.append(_make_badge_item(
			"nine_lives",
			"Nine Lives",
			"Survived %d risky draws in a row!" % best_risky_streak,
			"%d streak" % best_risky_streak,
			null,
			"9×",
			"green",
			"rare",
			null,
			"[b]Nine Lives[/b]\nMade %d risky draw%s at 2/3 Noise and survived %d of them (best streak: %d in a row; 9+ required)." % [
				risky_draws_attempted,
				"" if risky_draws_attempted == 1 else "s",
				risky_draws_survived,
				best_risky_streak,
			]
		))
	elif best_risky_streak >= 4:
		rare.append(_make_badge_item(
			"risk_taker",
			"Risk Taker",
			"Survived %d risky draws in a row!" % best_risky_streak,
			"%d streak" % best_risky_streak,
			null,
			"%d×" % best_risky_streak,
			"amber",
			"rare",
			null,
			"[b]Risk Taker[/b]\nMade %d risky draw%s at 2/3 Noise and survived %d of them (best streak: %d in a row; 4 to 8 required)." % [
				risky_draws_attempted,
				"" if risky_draws_attempted == 1 else "s",
				risky_draws_survived,
				best_risky_streak,
			]
		))

	if won and days_failed >= 4:
		rare.append(_make_badge_item(
			"bustin_feel_good",
			"Bustin' Makes Me Feel Good",
			"Won despite %d busted days!" % days_failed,
			"%d busts" % days_failed,
			_get_cat_for_badge("Ghostbuster Cat", "res://cats/ghostbuster_cat.tres"),
			"×%d" % days_failed,
			"coral",
			"rare",
			null,
			"[b]Bustin' Makes Me Feel Good[/b]\nPulled off the win despite failing %d days to busts or tower crashes (4+ required)." % days_failed
		))

	if won and total_abilities_used == 0 and days > 0:
		rare.append(_make_badge_item(
			"no_buttons",
			"No Buttons Needed",
			"Won with 0 active abilities used!",
			"0 clicks",
			null,
			"0",
			"green",
			"rare",
			null,
			"[b]No Buttons Needed[/b]\nWon the entire run without clicking a single active cat ability."
		))

	var never_risked_at_two: bool = (risky_draws_attempted == 0 and noise_two_risky_admits == 0)
	if never_risked_at_two and ((won and days > 0) or (not won and days >= 25 and days_failed == 0)):
		var scaredy_tex: Texture2D = load("res://sprites/meow_sweats2.png") if ResourceLoader.exists("res://sprites/meow_sweats2.png") else null
		rare.append(_make_badge_item(
			"scaredy_cat",
			"Scaredy Cat",
			"Never admitted a cat at 2/3 Noise!" if won else "Too scared to draw at 2/3 Noise!",
			"0 risks",
			null,
			"0×",
			"amber",
			"rare",
			scaredy_tex,
			"[b]Scaredy Cat[/b]\nNever admitted a cat when Noise was 2/3 while noisy cats remained outside. Safe draws with 0 noisy cats left do not break this."
		))

	if won and days > 0 and days <= 20:
		rare.append(_make_badge_item(
			"speedrunner",
			"Speedrunner",
			"Cleared in %d days!" % days,
			"%d days" % days,
			null,
			"%dd" % days,
			"pop",
			"rare",
			null,
			"[b]Speedrunner[/b]\nWon the scenario in %d days (20 days or fewer)." % days
		))

	var roomba_boots: int = int(cat_boot_counts.get("Roomba Cat", 0))
	if roomba_boots >= 5:
		rare.append(_make_badge_item(
			"bouncer",
			"Bouncer",
			"Kicked Roomba Cat out %d times!" % roomba_boots,
			"%d×" % roomba_boots,
			_get_cat_for_badge("Roomba Cat", "res://cats/troublemaker_cat.tres"),
			"×%d" % roomba_boots,
			"coral",
			"rare",
			null,
			"[b]Bouncer[/b]\nBooted or door-kicked Roomba Cat %d times across the run (5+ required)." % roomba_boots
		))

	if cats.size() >= 25:
		rare.append(_make_badge_item(
			"cat_hoarder",
			"Cat Hoarder",
			"Finished with %d cats in deck!" % cats.size(),
			"%d cats" % cats.size(),
			null,
			"%d" % cats.size(),
			"purple",
			"rare",
			null,
			"[b]Cat Hoarder[/b]\nBuilt a huge deck of %d cats by the end of the run (25+ required)." % cats.size()
		))

	if cat_tower_size >= 20:
		rare.append(_make_badge_item(
			"skyscraper",
			"Skyscraper",
			"Built a %d-slot Cat Tower!" % cat_tower_size,
			"%d slots" % cat_tower_size,
			null,
			"%d" % cat_tower_size,
			"amber",
			"rare",
			null,
			"[b]Skyscraper[/b]\nUpgraded your Cat Tower to %d slots (20+ required)." % cat_tower_size
		))

	if not won and days_failed >= 6:
		rare.append(_make_badge_item(
			"bust_magnet",
			"Bust Magnet",
			"Busted or crashed %d days" % days_failed,
			"%d busts" % days_failed,
			_get_cat_for_badge("Roomba Cat", "res://cats/troublemaker_cat.tres"),
			"×%d" % days_failed,
			"red",
			"rare",
			null,
			"[b]Bust Magnet[/b]\nFailed %d days across the run from busts or tower crashes (6+ required)." % days_failed
		))

	# --- Tier 3: Playstyle & Streak Challenges ---
	if won and is_random_scenario and random_win_streak >= 10:
		challenges.append(_make_badge_item(
			"random_streak_10",
			"Master of Chaos",
			"%d consecutive Random wins!" % random_win_streak,
			"%d streak" % random_win_streak,
			null,
			"10×",
			"pop",
			"challenge",
			null,
			"[b]Master of Chaos[/b]\nWon %d consecutive Random Scenarios in a row (10+ required)." % random_win_streak
		))

	if won and is_random_scenario and random_win_streak >= 5:
		challenges.append(_make_badge_item(
			"random_streak_5",
			"Chaos Tamer",
			"%d consecutive Random wins!" % random_win_streak,
			"%d streak" % random_win_streak,
			null,
			"5×",
			"pop",
			"challenge",
			null,
			"[b]Chaos Tamer[/b]\nWon %d consecutive Random Scenarios in a row (5+ required)." % random_win_streak
		))

	if won and days > 0 and days <= 15:
		challenges.append(_make_badge_item(
			"fastest_in_west",
			"Fastest Cat in the West",
			"Cleared in just %d days!" % days,
			"%d days" % days,
			_get_cat_for_badge("Cowboy Cat", "res://cats/cowboy_cat.tres"),
			"%dd" % days,
			"pop",
			"challenge",
			null,
			"[b]Fastest Cat in the West[/b]\nWon the scenario in %d days (15 days or fewer)." % days
		))

	if won and days_failed == 0 and days > 0:
		challenges.append(_make_badge_item(
			"untouchable",
			"Untouchable",
			"Zero busts all run!",
			"0 busts",
			null,
			"✓",
			"green",
			"challenge",
			null,
			"[b]Untouchable[/b]\nCompleted the entire winning run with 0 noise busts and 0 tower crashes."
		))

	if won and cat_tower_size > 0 and cat_tower_size <= 8 and cats.size() > 0 and cats.size() <= 14:
		challenges.append(_make_badge_item(
			"ultimate_meowist",
			"Ultimate Meowist Challenge",
			"Won with %d slots & %d cats!" % [cat_tower_size, cats.size()],
			"%ds · %dc" % [cat_tower_size, cats.size()],
			null,
			"8/14",
			"pop",
			"challenge",
			null,
			"[b]Ultimate Meowist Challenge[/b]\nCompleted both Tiny House (%d tower slots, 8 or fewer) and Minimalist (%d cats in deck, 14 or fewer) in the same winning run!" % [cat_tower_size, cats.size()]
		))

	if won and cat_tower_size > 0 and cat_tower_size <= 8:
		challenges.append(_make_badge_item(
			"tiny_house",
			"Tiny House",
			"Won with only %d tower slots!" % cat_tower_size,
			"%d slots" % cat_tower_size,
			null,
			"%d" % cat_tower_size,
			"amber",
			"challenge",
			null,
			"[b]Tiny House[/b]\nWon the run with a Cat Tower of only %d slots (8 slots or fewer)." % cat_tower_size
		))

	if won and cats.size() > 0 and cats.size() <= 14:
		challenges.append(_make_badge_item(
			"minimalist",
			"Minimalist",
			"Won with just %d cats in deck!" % cats.size(),
			"%d cats" % cats.size(),
			null,
			"%d" % cats.size(),
			"green",
			"challenge",
			null,
			"[b]Minimalist[/b]\nWon the run with a lean deck of only %d cats (14 or fewer)." % cats.size()
		))

	if won and is_random_scenario:
		challenges.append(_make_badge_item(
			"random_win_1",
			"Wild Card",
			"Beat a Random Scenario!",
			"Random",
			null,
			"1×",
			"pop",
			"challenge",
			null,
			"[b]Wild Card[/b]\nBeat a Random Scenario%s." % ((" (%d win streak)" % random_win_streak) if random_win_streak >= 2 else "")
		))

	return {"rare": rare, "challenges": challenges}

func get_end_badges(won: bool, max_count: int = 3) -> Array[Dictionary]:
	var eval = _evaluate_end_badges(won)
	var rare: Array[Dictionary] = eval["rare"]
	var challenges: Array[Dictionary] = eval["challenges"]
	var out: Array[Dictionary] = []
	var unlimited: bool = max_count <= 0
	var top_limit: int = 3 if unlimited else max_count
	# Completed challenges always earn a featured spot first
	if not challenges.is_empty() and top_limit > 0:
		out.append(challenges[0])
	var has_fastest: bool = not out.is_empty() and str(out[0].get("id", "")) == "fastest_in_west"
	for item in rare:
		if out.size() >= top_limit:
			break
		if has_fastest and str(item.get("id", "")) == "speedrunner":
			continue
		out.append(item)
	if unlimited or out.size() < max_count:
		var used_ids: Dictionary = {}
		for existing in out:
			used_ids[str(existing.get("id", ""))] = true
		for item in challenges + rare:
			if not unlimited and out.size() >= max_count:
				break
			var bid: String = str(item.get("id", ""))
			if not used_ids.has(bid):
				used_ids[bid] = true
				out.append(item)
	return out

func get_all_earned_badge_ids(won: bool) -> Array[String]:
	var eval = _evaluate_end_badges(won)
	var out: Array[String] = []
	var seen: Dictionary = {}
	for group in [eval["rare"], eval["challenges"]]:
		for item in group:
			var bid: String = str(item.get("id", "")).strip_edges().to_lower()
			if not bid.is_empty() and not seen.has(bid):
				seen[bid] = true
				out.append(bid)
	return out

static func get_badge_catalog() -> Array[Dictionary]:
	return [
		{
			"id": "mew_miracle",
			"name": "Mew Miracle",
			"description": "Won with a PokeMaster-summoned Mew Cat on your winning Star board.",
			"cat_tres": "res://cats/mew_cat.tres",
			"icon_path": "",
			"badge_text": "★",
			"accent": "purple",
			"tier": "rare",
		},
		{
			"id": "buzzer_beater",
			"name": "Buzzer Beater",
			"description": "Clutched a win on Day 25, the very last day.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "25",
			"accent": "amber",
			"tier": "rare",
		},
		{
			"id": "so_close",
			"name": "So Close!",
			"description": "Lost on Day 25 with 3/4 Star Cats in the house or 4+ in your deck.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "3/4",
			"accent": "amber",
			"tier": "rare",
		},
		{
			"id": "jenga_master",
			"name": "Jenga Master",
			"description": "Collapsed the Cat Tower by overflowing its available slots.",
			"cat_tres": "res://cats/king_cat.tres",
			"icon_path": "",
			"badge_text": "×",
			"accent": "coral",
			"tier": "rare",
		},
		{
			"id": "shook_too_hard",
			"name": "Shook Too Hard",
			"description": "Busted a day by shaking Maracas Cat at 2/3 Noise.",
			"cat_tres": "res://cats/maracas_cat.tres",
			"icon_path": "",
			"badge_text": "♫",
			"accent": "coral",
			"tier": "rare",
		},
		{
			"id": "what_are_the_odds",
			"name": "What are the odds?",
			"description": "Drew 3 Roomba Cats as your very first 3 draws on Day 1.",
			"cat_tres": "res://cats/troublemaker_cat.tres",
			"icon_path": "",
			"badge_text": "1/30",
			"accent": "coral",
			"tier": "rare",
		},
		{
			"id": "that_escalated_quickly",
			"name": "That escalated quickly",
			"description": "Busted a day on your very first cat drawn (e.g. a King Cat chain reaction).",
			"cat_tres": "res://cats/king_cat.tres",
			"icon_path": "",
			"badge_text": "1st",
			"accent": "red",
			"tier": "rare",
		},
		{
			"id": "bamboozled",
			"name": "BAMBOOZLED",
			"description": "Drew 3 Roomba Cats as your very first 3 draws of a day.",
			"cat_tres": "res://cats/troublemaker_cat.tres",
			"icon_path": "",
			"badge_text": "3×♫",
			"accent": "coral",
			"tier": "rare",
		},
		{
			"id": "star_studded",
			"name": "Star-Studded",
			"description": "Ended a winning day with 5 or more Star Cats on the tower.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "5★",
			"accent": "pop",
			"tier": "rare",
		},
		{
			"id": "debt_collector",
			"name": "Debt Collector",
			"description": "Paid an I.O.U. penalty (negative Cash or Pop) and still won.",
			"cat_tres": "",
			"icon_path": "res://sprites/cats/meow_iou.png",
			"badge_text": "IOU",
			"accent": "amber",
			"tier": "rare",
		},
		{
			"id": "debt_spiral",
			"name": "Debt Spiral",
			"description": "Triggered 2 or more I.O.U. penalties during a lost run.",
			"cat_tres": "",
			"icon_path": "res://sprites/cats/meow_iou.png",
			"badge_text": "IOU",
			"accent": "red",
			"tier": "rare",
		},
		{
			"id": "over_9000",
			"name": "Over 9000!",
			"description": "Permanently powered a single cat up to 10+ base Popularity.",
			"cat_tres": "res://cats/super_saiyan_cat.tres",
			"icon_path": "",
			"badge_text": "9K+",
			"accent": "pop",
			"tier": "rare",
		},
		{
			"id": "quantum_cursed",
			"name": "Quantum Cursed",
			"description": "Schrödinger's cat rolled its noisy Cash outcome 4+ times in one run.",
			"cat_tres": "res://cats/shrodinger_cat.tres",
			"icon_path": "",
			"badge_text": "?",
			"accent": "coral",
			"tier": "rare",
		},
		{
			"id": "quantum_blessed",
			"name": "Quantum Blessed",
			"description": "Schrödinger's cat rolled Pop 4+ times in a run with zero noisy rolls.",
			"cat_tres": "res://cats/shrodinger_cat.tres",
			"icon_path": "",
			"badge_text": "?",
			"accent": "green",
			"tier": "rare",
		},
		{
			"id": "identity_crisis",
			"name": "Identity Crisis",
			"description": "CopyCat or Kirby Cat copied 3+ different cat types in a single run.",
			"cat_tres": "res://cats/copy_cat.tres",
			"icon_path": "",
			"badge_text": "×3",
			"accent": "purple",
			"tier": "rare",
		},
		{
			"id": "overcaffeinated",
			"name": "Overcaffeinated",
			"description": "Barista Cat refreshed 3+ already-used abilities in a single activation.",
			"cat_tres": "res://cats/coffee_cat.tres",
			"icon_path": "",
			"badge_text": "×3",
			"accent": "amber",
			"tier": "rare",
		},
		{
			"id": "paparazzi",
			"name": "Paparazzi",
			"description": "Used Photographer Cat's camera 5+ times in one run.",
			"cat_tres": "res://cats/photographer_cat.tres",
			"icon_path": "",
			"badge_text": "PIC",
			"accent": "purple",
			"tier": "rare",
		},
		{
			"id": "hangriest_cat",
			"name": "Hangriest Cat",
			"description": "Booted over 25 cats with Hangry Cat in one run.",
			"cat_tres": "res://cats/hangry_cat.tres",
			"icon_path": "",
			"badge_text": ">25",
			"accent": "coral",
			"tier": "rare",
		},
		{
			"id": "spawn_camper",
			"name": "Spawn Camper",
			"description": "Turned all 10 starter cats into Vampire Spawn in one run.",
			"cat_tres": "res://cats/vampire_cat.tres",
			"icon_path": "",
			"badge_text": "10/10",
			"accent": "purple",
			"tier": "rare",
		},
		{
			"id": "know_when_to_hold_em",
			"name": "Know When to Hold 'Em",
			"description": "Made a single cat reach $30 or more Cash with Gambler Cat.",
			"cat_tres": "res://cats/gambler_cat.tres",
			"icon_path": "",
			"badge_text": "$30+",
			"accent": "green",
			"tier": "rare",
		},
		{
			"id": "know_when_to_fold_em",
			"name": "Know When to Fold 'Em",
			"description": "Permanently deleted 2 or more cats from your deck with Gambler Cat.",
			"cat_tres": "res://cats/gambler_cat.tres",
			"icon_path": "",
			"badge_text": "×2",
			"accent": "red",
			"tier": "rare",
		},
		{
			"id": "nine_lives",
			"name": "Nine Lives",
			"description": "Survived 9 or more risky 2/3 Noise draws in a row.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "9×",
			"accent": "green",
			"tier": "rare",
		},
		{
			"id": "risk_taker",
			"name": "Risk Taker",
			"description": "Survived 4 to 8 risky 2/3 Noise draws in a row.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "4×",
			"accent": "amber",
			"tier": "rare",
		},
		{
			"id": "bustin_feel_good",
			"name": "Bustin' Makes Me Feel Good",
			"description": "Won a run despite failing 4 or more days to busts or crashes.",
			"cat_tres": "res://cats/ghostbuster_cat.tres",
			"icon_path": "",
			"badge_text": "×4",
			"accent": "coral",
			"tier": "rare",
		},
		{
			"id": "no_buttons",
			"name": "No Buttons Needed",
			"description": "Won an entire run without clicking any active cat ability.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "0",
			"accent": "green",
			"tier": "rare",
		},
		{
			"id": "scaredy_cat",
			"name": "Scaredy Cat",
			"description": "Never admitted a cat at 2/3 Noise while noisy cats remained outside.",
			"cat_tres": "",
			"icon_path": "res://sprites/meow_sweats2.png",
			"badge_text": "0×",
			"accent": "amber",
			"tier": "rare",
		},
		{
			"id": "speedrunner",
			"name": "Speedrunner",
			"description": "Won a scenario in 20 days or fewer.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "20d",
			"accent": "pop",
			"tier": "rare",
		},
		{
			"id": "bouncer",
			"name": "Bouncer",
			"description": "Booted or door-kicked Roomba Cat 5+ times in one run.",
			"cat_tres": "res://cats/troublemaker_cat.tres",
			"icon_path": "",
			"badge_text": "×5",
			"accent": "coral",
			"tier": "rare",
		},
		{
			"id": "cat_hoarder",
			"name": "Cat Hoarder",
			"description": "Finished a run with 25 or more cats in your deck.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "25",
			"accent": "purple",
			"tier": "rare",
		},
		{
			"id": "skyscraper",
			"name": "Skyscraper",
			"description": "Upgraded your Cat Tower to 20 or more slots.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "20",
			"accent": "amber",
			"tier": "rare",
		},
		{
			"id": "bust_magnet",
			"name": "Bust Magnet",
			"description": "Failed 6 or more days during a lost run.",
			"cat_tres": "res://cats/troublemaker_cat.tres",
			"icon_path": "",
			"badge_text": "×6",
			"accent": "red",
			"tier": "rare",
		},
		{
			"id": "fastest_in_west",
			"name": "Fastest Cat in the West",
			"description": "Won a scenario in 15 days or fewer.",
			"cat_tres": "res://cats/cowboy_cat.tres",
			"icon_path": "",
			"badge_text": "15d",
			"accent": "pop",
			"tier": "challenge",
		},
		{
			"id": "untouchable",
			"name": "Untouchable",
			"description": "Won an entire run with 0 noise busts and 0 tower crashes.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "✓",
			"accent": "green",
			"tier": "challenge",
		},
		{
			"id": "ultimate_meowist",
			"name": "Ultimate Meowist Challenge",
			"description": "Won with a Cat Tower of 8 slots or fewer and a deck of 14 or fewer cats.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "8/14",
			"accent": "pop",
			"tier": "challenge",
		},
		{
			"id": "tiny_house",
			"name": "Tiny House",
			"description": "Won with a Cat Tower of 8 slots or fewer.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "8",
			"accent": "amber",
			"tier": "challenge",
		},
		{
			"id": "minimalist",
			"name": "Minimalist",
			"description": "Won with a lean deck of 14 or fewer cats.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "14",
			"accent": "green",
			"tier": "challenge",
		},
		{
			"id": "random_win_1",
			"name": "Wild Card",
			"description": "Beat a Random Scenario.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "1×",
			"accent": "pop",
			"tier": "challenge",
		},
		{
			"id": "random_streak_5",
			"name": "Chaos Tamer",
			"description": "Win 5 consecutive Random Scenarios in a row.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "5×",
			"accent": "pop",
			"tier": "challenge",
		},
		{
			"id": "random_streak_10",
			"name": "Master of Chaos",
			"description": "Win 10 consecutive Random Scenarios in a row.",
			"cat_tres": "",
			"icon_path": "",
			"badge_text": "10×",
			"accent": "pop",
			"tier": "challenge",
		},
	]

func get_stat_highlights(max_count: int = 3, suppress_ids: Dictionary = {}) -> Array[Dictionary]:
	var items: Array[Dictionary] = []

	var ab = get_ability_mvp()
	if not ab.is_empty() and not suppress_ids.has("ability_mvp"):
		var uses: int = int(ab["value"])
		items.append({
			"id": "ability_mvp",
			"kind": "stat",
			"title": "ABILITY MVP",
			"name": str(ab["name"]),
			"subtitle": "",
			"detail": "%d use%s" % [uses, "" if uses == 1 else "s"],
			"badge_text": "",
			"cat": ab.get("cat", null),
			"accent": "purple",
			"tooltip": "[b]Ability MVP[/b]\nActivated %s's ability %d time%s (%d total active abilities used this run)." % [
				str(ab["name"]),
				uses,
				"" if uses == 1 else "s",
				total_abilities_used,
			],
		})

	if risky_draws_attempted > 0 and not suppress_ids.has("risked_busting"):
		var all_safe: bool = (risky_draws_survived == risky_draws_attempted)
		items.append({
			"id": "risked_busting",
			"kind": "stat",
			"title": "RISKED BUSTING",
			"name": "%d× at 2/3 Noise" % risky_draws_attempted,
			"subtitle": "",
			"detail": "All survived!" if all_safe else ("%d survived" % risky_draws_survived),
			"badge_text": "2/3",
			"cat": null,
			"accent": "green" if all_safe else "amber",
			"tooltip": "[b]Risked Busting[/b]\nMade %d risky draw%s at 2/3 Noise and survived %d of them (best streak: %d in a row)." % [
				risky_draws_attempted,
				"" if risky_draws_attempted == 1 else "s",
				risky_draws_survived,
				best_risky_streak,
			],
		})

	var booted = get_most_booted_cat()
	if not booted.is_empty() and not suppress_ids.has("most_booted"):
		var kicks: int = int(booted["value"])
		items.append({
			"id": "most_booted",
			"kind": "stat",
			"title": "MOST BOOTED CAT",
			"name": str(booted["name"]),
			"subtitle": "",
			"detail": "%d× kicked" % kicks,
			"badge_text": "",
			"cat": booted.get("cat", null),
			"accent": "coral",
			"tooltip": "[b]Most Booted Cat[/b]\nBooted or door-kicked %s %d time%s (%d total kicks/boots this run)." % [
				str(booted["name"]),
				kicks,
				"" if kicks == 1 else "s",
				total_cats_booted,
			],
		})

	if items.size() < max_count and not suppress_ids.has("troublemaker"):
		var culprit = get_top_troublemaker()
		if not culprit.is_empty():
			var busts: int = int(culprit["value"])
			items.append({
				"id": "troublemaker",
				"kind": "stat",
				"title": "BIGGEST TROUBLEMAKER",
				"name": str(culprit["name"]),
				"subtitle": "",
				"detail": "%d bust%s" % [busts, "" if busts == 1 else "s"],
				"badge_text": "",
				"cat": culprit.get("cat", null),
				"accent": "red",
				"tooltip": "[b]Biggest Troublemaker[/b]\n%s triggered %d day bust%s or tower crash%s across the run." % [
					str(culprit["name"]),
					busts,
					"" if busts == 1 else "s",
					"" if busts == 1 else "es",
				],
			})

	if items.size() < max_count and total_noise_cancelled >= 3 and not suppress_ids.has("peacekeeper"):
		var keeper = get_peacekeeper_mvp()
		if not keeper.is_empty():
			items.append({
				"id": "peacekeeper",
				"kind": "stat",
				"title": "PEACEKEEPER",
				"name": str(keeper["name"]),
				"subtitle": "",
				"detail": "%d Noise calmed" % int(keeper["value"]),
				"badge_text": "",
				"cat": keeper.get("cat", null),
				"accent": "green",
				"tooltip": "[b]Peacekeeper[/b]\n%s neutralized %d Noise across the run (%d total Noise cancelled)." % [
					str(keeper["name"]),
					int(keeper["value"]),
					total_noise_cancelled,
				],
			})

	if items.size() > max_count:
		items.resize(max_count)
	return items

func get_highlights(max_count: int = 3) -> Array[Dictionary]:
	# Preserve pure stat highlights helper behavior when called directly
	return get_stat_highlights(max_count)

func get_victory_highlights(max_count: int = 3) -> Array[Dictionary]:
	# Completed Challenges always feature first in Run Highlights (in gold with sparkles!).
	# Top 3 slots keep the exact priority ranking: up to 2 slots for top Challenge + top rare Badge,
	# followed by deduplicated Stat Highlight(s). When max_count <= 0 (or > 3), all remaining
	# earned Challenges and Badges are appended in priority order below the top 3 so players can
	# scroll down to see every badge earned on the run.
	var eval = _evaluate_end_badges(true)
	var rare: Array[Dictionary] = eval["rare"]
	var challenges: Array[Dictionary] = eval["challenges"]

	var unlimited: bool = max_count <= 0
	var top_limit: int = 3 if unlimited else mini(3, max_count)

	var chosen_badges: Array[Dictionary] = []
	var max_badges: int = mini(2, top_limit)
	var has_fastest: bool = false
	for ch in challenges:
		if str(ch.get("id", "")) == "fastest_in_west":
			has_fastest = true
			break
	if not challenges.is_empty() and max_badges > 0:
		chosen_badges.append(challenges[0])

	for b in rare:
		if chosen_badges.size() >= max_badges:
			break
		if has_fastest and str(b.get("id", "")) == "speedrunner":
			continue
		chosen_badges.append(b)

	var suppress: Dictionary = {}
	var ab_mvp = get_ability_mvp()
	var booted_mvp = get_most_booted_cat()
	for b in chosen_badges:
		match str(b.get("id", "")):
			"nine_lives", "risk_taker":
				suppress["risked_busting"] = true
			"bouncer":
				if str(booted_mvp.get("name", "")) == "Roomba Cat":
					suppress["most_booted"] = true
			"paparazzi":
				if str(ab_mvp.get("name", "")) == "Photographer Cat":
					suppress["ability_mvp"] = true
			"hangriest_cat":
				if str(ab_mvp.get("name", "")) == "Hangry Cat":
					suppress["ability_mvp"] = true
			"bustin_feel_good", "jenga_master", "shook_too_hard", "what_are_the_odds", "that_escalated_quickly", "bamboozled":
				suppress["troublemaker"] = true

	var out: Array[Dictionary] = []
	for b in chosen_badges:
		out.append(b)
	var remaining_top: int = top_limit - out.size()
	if remaining_top > 0:
		for st in get_stat_highlights(remaining_top, suppress):
			out.append(st)

	var used_ids: Dictionary = {}
	for existing in out:
		used_ids[str(existing.get("id", ""))] = true

	# If still room in the top 3 (e.g. a passive win with no stat highlights), fill cleanly
	if out.size() < top_limit:
		for b in challenges + rare:
			if out.size() >= top_limit:
				break
			var bid = str(b.get("id", ""))
			if has_fastest and bid == "speedrunner":
				continue
			if not used_ids.has(bid):
				used_ids[bid] = true
				out.append(b)

	# Append all remaining earned Challenges (first) and Rare Badges in priority order
	if unlimited or out.size() < max_count:
		for b in challenges + rare:
			if not unlimited and out.size() >= max_count:
				break
			var bid = str(b.get("id", ""))
			if has_fastest and bid == "speedrunner":
				continue
			if not used_ids.has(bid):
				used_ids[bid] = true
				out.append(b)
	return out

func _find_day_index(day_num: int) -> int:
	for i in range(daily_history.size()):
		if int(daily_history[i].get("day", -1)) == day_num:
			return i
	return -1

func record_day_house(day_num: int, pop_earned: int, cash_earned: int, busted: bool, won: bool = false, iou_type: String = "", iou_penalty: int = 0, bust_reason: String = "", salvaged_cat: Cat = null) -> Dictionary:
	var idx = _find_day_index(day_num)
	var existing_cats: Array[Cat] = []
	var existing_upgrades: int = 0
	if idx != -1:
		var prev = daily_history[idx]
		var prev_cats = prev.get("cats_bought", [])
		for c in prev_cats:
			if c is Cat:
				existing_cats.append(c)
		existing_upgrades = int(prev.get("tower_upgrades", 0))
	var salvaged_name: String = get_canonical_cat_name(salvaged_cat) if salvaged_cat != null else ""
	if salvaged_cat != null and not salvaged_name.is_empty():
		_remember_cat_template(salvaged_cat, salvaged_name)
	var entry: Dictionary = {
		"day": day_num,
		"pop_earned": pop_earned,
		"cash_earned": cash_earned,
		"busted": busted,
		"bust_reason": bust_reason,
		"salvaged_cat": salvaged_cat,
		"salvaged_cat_name": salvaged_name,
		"won": won,
		"iou_type": iou_type,
		"iou_penalty": iou_penalty,
		"cats_bought": existing_cats,
		"tower_upgrades": existing_upgrades,
	}
	if idx != -1:
		daily_history[idx] = entry
	else:
		daily_history.append(entry)
	return entry

func record_day_shop(day_num: int, cats_bought: Array, tower_upgrades: int) -> Dictionary:
	var typed_cats: Array[Cat] = []
	for c in cats_bought:
		if c is Cat:
			typed_cats.append(c)
	var idx = _find_day_index(day_num)
	if idx == -1:
		var created = record_day_house(day_num, 0, 0, false, false, "")
		created["cats_bought"] = typed_cats
		created["tower_upgrades"] = max(0, tower_upgrades)
		return created
	daily_history[idx]["cats_bought"] = typed_cats
	daily_history[idx]["tower_upgrades"] = max(0, tower_upgrades)
	return daily_history[idx]

func get_day_entry(day_num: int) -> Dictionary:
	var idx = _find_day_index(day_num)
	if idx == -1:
		return {}
	return daily_history[idx]

static func _serialize_cat_int_map(totals: Dictionary, positive_only: bool = false) -> Dictionary:
	var out: Dictionary = {}
	var keys = totals.keys()
	keys.sort()
	for k in keys:
		var cname: String = canonicalize_cat_name(str(k))
		if cname.is_empty():
			continue
		var val: int = int(totals[k])
		if positive_only and val <= 0:
			continue
		out[cname] = int(out.get(cname, 0)) + val
	if positive_only:
		var cleaned: Dictionary = {}
		for ck in out.keys():
			if int(out[ck]) > 0:
				cleaned[ck] = int(out[ck])
		return cleaned
	return out

func to_backend_summary_dict(won: bool = true) -> Dictionary:
	var pop_mvp_raw: Dictionary = get_pop_mvp()
	var cash_mvp_raw: Dictionary = get_cash_mvp()
	var pop_mvp: Dictionary = {}
	if not pop_mvp_raw.is_empty():
		pop_mvp = {
			"name": str(pop_mvp_raw.get("name", "")),
			"value": int(pop_mvp_raw.get("value", 0)),
			"copies": int(pop_mvp_raw.get("copies", 0)),
		}
	var cash_mvp: Dictionary = {}
	if not cash_mvp_raw.is_empty():
		cash_mvp = {
			"name": str(cash_mvp_raw.get("name", "")),
			"value": int(cash_mvp_raw.get("value", 0)),
			"copies": int(cash_mvp_raw.get("copies", 0)),
		}

	var raw_highlights: Array[Dictionary] = get_victory_highlights(0) if won else get_end_badges(false, 0)
	var highlights_out: Array[Dictionary] = []
	for item in raw_highlights:
		var cat_obj = item.get("cat", null)
		highlights_out.append({
			"id": str(item.get("id", "")),
			"kind": str(item.get("kind", "stat")),
			"tier": str(item.get("tier", "")),
			"title": str(item.get("title", "")),
			"name": str(item.get("name", "")),
			"subtitle": str(item.get("subtitle", "")),
			"detail": str(item.get("detail", "")),
			"badge_text": str(item.get("badge_text", "")),
			"accent": str(item.get("accent", "amber")),
			"cat_name": get_canonical_cat_name(cat_obj) if cat_obj is Cat else "",
			"tooltip": str(item.get("tooltip", "")),
		})

	var streak_label: String = "Random Streak:" if is_random_scenario else "Win Streak:"
	var streak_current: int = random_win_streak if is_random_scenario else scenario_win_streak
	var streak_best: int = random_best_streak if is_random_scenario else scenario_best_streak

	return {
		"pop_mvp": pop_mvp,
		"cash_mvp": cash_mvp,
		"highlights": highlights_out,
		"first_mastered": bool(first_mastered),
		"first_gold_starred": bool(first_gold_starred),
		"streak_label": streak_label,
		"streak_current": int(streak_current),
		"streak_best": int(streak_best),
		"winning_stars": int(winning_stars),
		"risky_draws_attempted": int(risky_draws_attempted),
		"risky_draws_survived": int(risky_draws_survived),
		"best_risky_streak": int(best_risky_streak),
		"total_abilities_used": int(total_abilities_used),
		"total_cats_booted": int(total_cats_booted),
		"total_noise_cancelled": int(total_noise_cancelled),
		"day_one_triple_roomba": bool(day_one_triple_roomba),
		"first_cat_busts": int(first_cat_busts),
		"first_cat_bust_name": str(first_cat_bust_name),
		"hangry_boots": int(hangry_boots),
		"starter_cats_vampired": int(starter_cats_vampired),
		"max_single_cat_base_cash": int(max_single_cat_base_cash),
		"max_single_cat_base_cash_name": str(max_single_cat_base_cash_name),
		"gamble_cats_deleted": int(gamble_cats_deleted),
		"cat_pop_totals": _serialize_cat_int_map(cat_pop_totals, false),
		"cat_cash_totals": _serialize_cat_int_map(cat_cash_totals, false),
		"cat_ability_uses": _serialize_cat_int_map(cat_ability_uses, true),
		"cat_boot_counts": _serialize_cat_int_map(cat_boot_counts, true),
		"cat_bust_counts": _serialize_cat_int_map(cat_bust_counts, true),
		"cat_noise_cancelled": _serialize_cat_int_map(cat_noise_cancelled, true),
	}

func to_backend_days_array() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for raw in daily_history:
		if not (raw is Dictionary):
			continue
		var bought_names: Array[String] = []
		var raw_bought = raw.get("cats_bought", [])
		if raw_bought is Array:
			for c in raw_bought:
				if c is Cat and not str(c.name).is_empty():
					bought_names.append(str(c.name))
				elif c is String and not str(c).strip_edges().is_empty():
					bought_names.append(str(c).strip_edges())
		out.append({
			"day_num": int(raw.get("day", out.size() + 1)),
			"starting_pop": 0,
			"starting_cash": 0,
			"starting_tower_size": 5,
			"starting_deck_size": 0,
			"pop_earned": int(raw.get("pop_earned", 0)),
			"cash_earned": int(raw.get("cash_earned", 0)),
			"busted": bool(raw.get("busted", false)),
			"bust_reason": str(raw.get("bust_reason", "")),
			"salvaged_cat": str(raw.get("salvaged_cat_name", "")),
			"won": bool(raw.get("won", false)),
			"stars_in_house": int(winning_stars) if bool(raw.get("won", false)) else 0,
			"cats_admitted": 0,
			"final_noise": 0,
			"iou_type": str(raw.get("iou_type", "")),
			"iou_penalty": int(raw.get("iou_penalty", 0)),
			"cats_bought": bought_names,
			"tower_upgrades": int(raw.get("tower_upgrades", 0)),
			"duration_ms": 0,
		})
	return out
