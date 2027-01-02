extends RefCounted
class_name GameSimulator

const GameConstants = preload("res://game_constants.gd")
const SimStrategyScript = preload("res://sim/sim_strategy.gd")
const CopyCatScript = preload("res://cats/copy_cat.gd")

const MAX_EACH_NORMAL_CAT: int = 4
const STARTING_TOWER_SIZE: int = 5
const STARTING_DECK_KEYS: Array[String] = [
	"chill_cat", "chill_cat", "chill_cat", "chill_cat",
	"troublemaker_cat", "troublemaker_cat", "troublemaker_cat", "troublemaker_cat",
	"fat_cat", "fat_cat",
]
const POKEMON_POOL: Array[String] = [
	"mew_cat", "pikachu_cat", "bulbasaur_cat", "squirtle_cat", "eevee_cat", "charmander_cat",
]

# Mirrors GameSelect.scenario_map so simulations match every preset scenario exactly.
const SCENARIO_MAP: Dictionary = {
	0: ["chef_cat", "fortune_cat", "thief_cat", "clown_cat", "cookie_cat", "quiet_cat", "police_cat", "amogus_cat", "fisher_cat", "catjam", "popcorn_cat", "love_cat", "party_cat"],
	3: ["pirate_cat", "princess_donut", "thief_cat", "stonk_cat", "chef_cat", "spy_cat", "police_cat", "laser_pointer_cat", "headphone_cat", "stretch_cat", "bug_catcher", "party_cat", "ghostbuster_cat"],
	1: ["spy_cat", "maracas_cat", "rave_cat", "dj_cat", "super_saiyan_cat", "bug_catcher", "knife_cat", "spock_cat", "bamboozle_cat", "stretch_cat", "headphone_cat", "alien_cat", "cat_al_gaib"],
	2: ["shrodinger_cat", "quiet_cat", "photographer_cat", "coffee_cat", "cookie_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat", "dj_cat", "maracas_cat", "vampire_cat", "nyan_cat", "hero_cat"],
	7: ["copy_cat", "fisher_cat", "police_cat", "therapist_cat", "coffee_cat", "photographer_cat", "shrodinger_cat", "trampoline_cat", "dj_cat", "witch_cat", "pokemaster_cat", "kirby_cat", "cowboy_cat"],
	4: ["copy_cat", "tnr_cat", "pokemaster_cat", "trampoline_cat", "bongo_cat", "catjam", "super_saiyan_cat", "knife_cat", "amogus_cat", "fortune_cat", "king_cat", "astronaut_cat", "kirby_cat"],
	9: ["tnr_cat", "trampoline_cat", "popcorn_cat", "stretch_cat", "clown_cat", "love_cat", "king_cat", "spock_cat", "pirate_cat", "quiet_cat", "pokemaster_cat", "hangry_cat", "alien_cat", "box_cat"],
	10: ["pirate_cat", "princess_donut", "coder_cat", "thief_cat", "chef_cat", "clown_cat", "catjam", "tnr_cat", "copy_cat", "laser_pointer_cat", "headphone_cat", "meowth", "ghostbuster_cat"],
	8: ["amogus_cat", "cookie_cat", "super_saiyan_cat", "bamboozle_cat", "bug_catcher", "rave_cat", "fisher_cat", "stretch_cat", "gambler_cat", "gambler_2d6_cat", "spock_cat", "king_cat", "cat_al_gaib", "kirby_cat"],
	11: ["tnr_cat", "copy_cat", "princess_donut", "pirate_cat", "coffee_cat", "photographer_cat", "witch_cat", "maracas_cat", "super_saiyan_cat", "bug_catcher", "fisher_cat", "stretch_cat", "cowboy_cat", "meowth"],
}

var max_days: int = GameConstants.MAX_DAYS
var _template_cache: Dictionary = {} # key -> Cat resource
var _key_by_name: Dictionary = {} # cat.name -> key

func load_cat_template(key: String) -> Cat:
	var clean = SimStrategyScript.resolve_cat_key(key)
	if _template_cache.has(clean):
		return _template_cache[clean]
	var path = "res://cats/" + clean + ".tres"
	if not ResourceLoader.exists(path):
		push_error("GameSimulator: unknown cat key '%s' (%s)" % [key, path])
		return null
	var res = ResourceLoader.load(path)
	if res is Cat:
		_template_cache[clean] = res
		_key_by_name[res.name] = clean
		return res
	return null

func instantiate_cat(key: String, rng: RandomNumberGenerator) -> Cat:
	var tmpl = load_cat_template(key)
	if tmpl == null:
		return null
	var copy: Cat = tmpl.duplicate(true)
	if copy.is_quantum() and "rng" in copy:
		var q_rng = RandomNumberGenerator.new()
		q_rng.seed = rng.randi()
		copy.set("rng", q_rng)
	return copy

func get_scenario_pool_keys(scenario_id: int) -> Array[String]:
	var result: Array[String] = []
	if SCENARIO_MAP.has(scenario_id):
		for k in SCENARIO_MAP[scenario_id]:
			result.append(str(k))
	return result

func build_pool_for_strategy(strategy: SimStrategyScript, scenario_id: int = -1, explicit_pool: Array[String] = []) -> Array[String]:
	var pool: Array[String] = []
	var seen: Dictionary = {}
	if not explicit_pool.is_empty():
		for k in explicit_pool:
			var ck = SimStrategyScript.resolve_cat_key(k)
			if not seen.has(ck) and load_cat_template(ck) != null:
				seen[ck] = true
				pool.append(ck)
	elif scenario_id >= 0 and SCENARIO_MAP.has(scenario_id):
		for k in SCENARIO_MAP[scenario_id]:
			if not seen.has(k):
				seen[k] = true
				pool.append(str(k))
	else:
		# Custom synthetic pool containing all cats referenced in strategy + fallback star cat
		for step in strategy.buy_plan:
			var ck = SimStrategyScript.resolve_cat_key(str(step.get("cat", "")))
			if not seen.has(ck) and load_cat_template(ck) != null:
				seen[ck] = true
				pool.append(ck)
		var has_star = false
		for k in pool:
			var t = load_cat_template(k)
			if t != null and t.star:
				has_star = true
				break
		if not has_star and strategy.auto_star_fallback:
			var star_key = SimStrategyScript.resolve_cat_key(strategy.fallback_star_cat) if not strategy.fallback_star_cat.is_empty() else "party_cat"
			if not seen.has(star_key) and load_cat_template(star_key) != null:
				seen[star_key] = true
				pool.append(star_key)
	return pool

func resolve_effective_buy_plan(strategy: SimStrategyScript, pool_keys: Array[String]) -> Dictionary:
	# Returns { "plan": Array[Dictionary], "warnings": Array[String] }
	var pool_set: Dictionary = {}
	var star_templates: Array[Dictionary] = []
	for k in pool_keys:
		pool_set[k] = true
		var tmpl = load_cat_template(k)
		if tmpl != null and tmpl.star:
			star_templates.append({"key": k, "cost": tmpl.cost})
	star_templates.sort_custom(func(a, b): return a["cost"] < b["cost"])

	var resolved: Array[Dictionary] = []
	var warnings: Array[String] = []
	var plan_has_star = false

	for step in strategy.buy_plan:
		var k = SimStrategyScript.resolve_cat_key(str(step.get("cat", "")))
		var count = int(step.get("count", MAX_EACH_NORMAL_CAT))
		if not pool_set.has(k):
			warnings.append("Cat '%s' is not in this scenario's shop pool (skipped)" % k)
			continue
		var tmpl = load_cat_template(k)
		if tmpl == null:
			warnings.append("Unknown cat '%s' (skipped)" % k)
			continue
		if tmpl.star:
			plan_has_star = true
		else:
			count = mini(count, MAX_EACH_NORMAL_CAT)
		resolved.append({"cat": k, "count": count})

	if not plan_has_star and strategy.auto_star_fallback and not star_templates.is_empty():
		var chosen_star: String = star_templates[0]["key"]
		if not strategy.fallback_star_cat.is_empty():
			var pref = SimStrategyScript.resolve_cat_key(strategy.fallback_star_cat)
			if pool_set.has(pref):
				chosen_star = pref
		resolved.append({"cat": chosen_star, "count": strategy.fallback_star_count})

	return {"plan": resolved, "warnings": warnings}

static func get_tower_upgrade_cost(tower_size: int) -> int:
	return mini(tower_size - 3, GameConstants.MAX_TOWER_UPGRADE_COST)

func _pick_random_cat(arr: Array[Cat], rng: RandomNumberGenerator) -> Cat:
	var idx = rng.randi_range(0, arr.size() - 1)
	var c = arr[idx]
	arr.remove_at(idx)
	return c

func _calc_noise(cats_inside: Array[Cat]) -> int:
	var n = 0
	for c in cats_inside:
		if c != null and not c.silenced:
			n += c.trouble
	return n

func _apply_librarian_silence(caster: Cat, cats_inside: Array[Cat], day_state: Dictionary) -> int:
	var newly_silenced_noisy: int = 0
	for other in cats_inside:
		if other.is_silenceable():
			if other.trouble > 0 and not other.silenced:
				newly_silenced_noisy += 1
			other.silenced = true
	caster.apply_librarian_silence_penalty(newly_silenced_noisy)
	caster.ability_used = true
	day_state["trouble"] = _calc_noise(cats_inside)
	return newly_silenced_noisy

func _calc_stars(cats_inside: Array[Cat]) -> int:
	var s = 0
	for c in cats_inside:
		if c != null and c.star:
			s += 1
	return s

func _calc_noisy_outside(cats_outside: Array[Cat], current_trouble: int = GameConstants.MAX_NOISE - 1) -> int:
	var n = 0
	for c in cats_outside:
		if c != null and not c.silenced and (c.is_quantum() or c.get_enter_noise_delta(current_trouble) > 0):
			n += 1
	return n

func _calc_expected_bust_risk(cats_outside: Array[Cat], current_trouble: int = GameConstants.MAX_NOISE - 1) -> float:
	if cats_outside.is_empty():
		return 0.0
	var expected_busts: float = 0.0
	for c in cats_outside:
		if c == null or c.silenced:
			continue
		if c.is_quantum():
			if current_trouble + 1 >= GameConstants.MAX_NOISE:
				expected_busts += 0.5
		elif current_trouble + c.get_enter_noise_delta(current_trouble) >= GameConstants.MAX_NOISE:
			expected_busts += 1.0
	return expected_busts / float(cats_outside.size())

func _can_next_draw_bust(day_state: Dictionary, trouble_override: int = -1) -> bool:
	var cats_inside: Array[Cat] = day_state["cats_inside"]
	var cats_outside: Array[Cat] = day_state["cats_outside"]
	var tower_size: int = int(day_state["tower_size"])
	var t: int = trouble_override if trouble_override >= 0 else int(day_state["trouble"])
	if cats_inside.size() >= tower_size:
		return false
	if day_state["next_cat"] != null:
		var nc: Cat = day_state["next_cat"]
		if nc.silenced:
			return false
		if nc.is_quantum():
			return t + 1 >= GameConstants.MAX_NOISE
		return t + nc.get_enter_noise_delta(t) >= GameConstants.MAX_NOISE
	if cats_outside.is_empty():
		return false
	for oc in cats_outside:
		if oc == null or oc.silenced:
			continue
		if oc.is_quantum() and t + 1 >= GameConstants.MAX_NOISE:
			return true
		if t + oc.get_enter_noise_delta(t) >= GameConstants.MAX_NOISE:
			return true
	return false

func _score_single_cat(cat: Cat, day_state: Dictionary) -> void:
	var pop = cat.get_popularity(day_state["cats_inside"], day_state["tower_size"])
	var cash = cat.get_cash(day_state["cats_inside"])
	if pop != 0:
		day_state["total_pop"] = mini(GameConstants.MAX_POPULARITY, day_state["total_pop"] + pop)
	if cash != 0:
		day_state["total_cash"] = mini(GameConstants.MAX_CASH, day_state["total_cash"] + cash)

func _admit_next_cat(day_state: Dictionary, rng: RandomNumberGenerator, immediate_score: bool = false) -> Cat:
	if day_state["trouble"] >= GameConstants.MAX_NOISE or day_state["house_full"] or day_state["day_over"]:
		return null
	var cats_inside: Array[Cat] = day_state["cats_inside"]
	var cats_outside: Array[Cat] = day_state["cats_outside"]
	if day_state["next_cat"] == null and cats_outside.is_empty():
		return null
	if cats_inside.size() >= day_state["tower_size"]:
		return null

	var cat: Cat
	if day_state["next_cat"] != null:
		cat = day_state["next_cat"]
		day_state["next_cat"] = null
	else:
		cat = _pick_random_cat(cats_outside, rng)

	var starting_trouble: int = int(day_state["trouble"])
	cat.on_enter()
	if cat.ability_type == Cat.AbilityType.SET_NOISE_TWO and not cat.silenced:
		cat.apply_bongo_enter_noise(starting_trouble)
	elif cat.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE and not cat.silenced:
		cat.apply_bamboozle_enter_noise(starting_trouble)
	cats_inside.append(cat)

	day_state["trouble"] = _calc_noise(cats_inside)
	if day_state["trouble"] >= GameConstants.MAX_NOISE:
		day_state["day_over"] = true
		day_state["lost_noise"] = true
		return cat

	if immediate_score:
		_score_single_cat(cat, day_state)

	if cat.ability_type == Cat.AbilityType.EXTRA:
		cat.ability_used = true
		_resolve_extra_cat(1, day_state, rng)
	elif cat.ability_type == Cat.AbilityType.EXTRA_2:
		cat.ability_used = true
		_resolve_extra_cat(2, day_state, rng)

	return cat

func _resolve_extra_cat(num_cat: int, day_state: Dictionary, rng: RandomNumberGenerator) -> void:
	var cats_inside: Array[Cat] = day_state["cats_inside"]
	var cats_outside: Array[Cat] = day_state["cats_outside"]
	var avail = cats_outside.size() + (1 if day_state["next_cat"] != null else 0)
	var to_draw = mini(num_cat, avail)
	if cats_inside.size() + to_draw > day_state["tower_size"]:
		day_state["house_full"] = true
		day_state["day_over"] = true
		day_state["lost_overflow"] = true
		return
	for _i in range(to_draw):
		if day_state["day_over"] or day_state["house_full"] or day_state["trouble"] >= GameConstants.MAX_NOISE:
			break
		var cur_avail = cats_outside.size() + (1 if day_state["next_cat"] != null else 0)
		if cur_avail <= 0:
			break
		if cats_inside.size() >= day_state["tower_size"]:
			day_state["house_full"] = true
			day_state["day_over"] = true
			day_state["lost_overflow"] = true
			break
		_admit_next_cat(day_state, rng, true)

static func _comb_f(n: int, r: int) -> float:
	if r < 0 or r > n:
		return 0.0
	var k: int = mini(r, n - r)
	var res: float = 1.0
	for i in range(1, k + 1):
		res = res * float(n - k + i) / float(i)
	return res

static func _prob_at_least_k_stars(total_n: int, total_stars: int, draws: int, need_k: int) -> float:
	if need_k <= 0:
		return 1.0
	if total_stars < need_k or draws < need_k or total_n <= 0:
		return 0.0
	var denom: float = _comb_f(total_n, draws)
	if denom <= 0.0:
		return 0.0
	var p_less: float = 0.0
	var max_x: int = mini(need_k - 1, mini(total_stars, draws))
	for x in range(max_x + 1):
		if draws - x <= total_n - total_stars:
			p_less += (_comb_f(total_stars, x) * _comb_f(total_n - total_stars, draws - x)) / denom
	return clampf(1.0 - p_less, 0.0, 1.0)

func _compute_day_cash_weight(day_state: Dictionary) -> float:
	if day_state.is_empty():
		return 1.4
	var cats_inside: Array[Cat] = day_state["cats_inside"]
	var cats_outside: Array[Cat] = day_state["cats_outside"]
	var tower_size: int = int(day_state["tower_size"])
	var proj_cash: int = int(day_state["total_cash"])
	for x in cats_inside:
		proj_cash += x.get_cash(cats_inside)
	if proj_cash < 0:
		return 3.5
	var deck_size: int = cats_inside.size() + cats_outside.size()
	var stars_owned: int = _calc_stars(cats_inside) + _calc_stars(cats_outside)
	return _compute_cash_weight(day_state, proj_cash, tower_size, deck_size, stars_owned)

func _eval_board_value(cats_inside: Array[Cat], day_state: Dictionary, w_c: float) -> float:
	var tower_size: int = int(day_state["tower_size"])
	var earned_pop: float = 0.0
	var earned_cash: float = 0.0
	for c in cats_inside:
		earned_pop += float(c.get_popularity(cats_inside, tower_size))
		earned_cash += float(c.get_cash(cats_inside))
	return _eval_day_terminal_value(int(day_state["total_pop"]), int(day_state["total_cash"]), earned_pop, earned_cash, w_c, 0.0)

func _cat_marginal_value(cat: Cat, cats_inside: Array[Cat], tower_size: int, day_state: Dictionary = {}) -> float:
	var cash_w: float = _compute_day_cash_weight(day_state) if not day_state.is_empty() else 1.4
	var is_inside: bool = cats_inside.has(cat)
	var slots_after: int = maxi(0, tower_size - cats_inside.size() - (0 if is_inside else 1))
	var trouble_now: int = int(day_state.get("trouble", _calc_noise(cats_inside)))
	var days_left: int = max_days - int(day_state.get("day", 12))

	var rave_cnt: int = 0
	var dj_cnt: int = 0
	var catjam_cnt: int = 0
	var popcorn_cnt: int = 0
	var refreshable_any_slot: int = 0
	var refreshable_needs_slot: int = 0
	var has_barista_in: bool = false
	var noisy_inside: int = 0
	var has_dbz_inside: bool = false
	var best_inside_val: float = 0.0
	for x in cats_inside:
		if x == null or x == cat:
			continue
		var xe = x.get_effective_cat()
		if xe.name == "Rave Cat":
			rave_cnt += 1
		elif xe is DjCat:
			dj_cnt += 1
		elif xe is CatJam:
			catjam_cnt += 1
		elif xe.name == "Popcorn Cat":
			popcorn_cnt += 1
		elif xe.name == "DBZ Cat":
			has_dbz_inside = true
		if x.trouble > 0 and not x.silenced:
			noisy_inside += x.trouble
		if x.ability_type == Cat.AbilityType.REFRESH_CATS and x.has_active_ability():
			has_barista_in = true
		if x.can_be_refreshed() and (x.ability_used or x.has_active_ability()):
			if x.ability_type in [Cat.AbilityType.SCORE_CAT, Cat.AbilityType.BUFF_CAT, Cat.AbilityType.VAMPIRE_BITE, Cat.AbilityType.GAMBLE, Cat.AbilityType.GAMBLE_2D6, Cat.AbilityType.SCORE_AND_RETURN, Cat.AbilityType.BOOT, Cat.AbilityType.STAR_SWAP, Cat.AbilityType.REMOVE_CAT, Cat.AbilityType.TELEPORT]:
				refreshable_any_slot += 1
			elif x.ability_type in [Cat.AbilityType.FETCH, Cat.AbilityType.PEEK, Cat.AbilityType.SUMMON_POKEMON, Cat.AbilityType.SILENCE_CATS]:
				refreshable_needs_slot += 1
		var xv: float = float(x.get_popularity(cats_inside, tower_size)) + float(x.get_cash(cats_inside)) * cash_w
		if xv > best_inside_val:
			best_inside_val = xv

	var eff = cat.get_effective_cat()
	var p: float = float(cat.get_popularity(cats_inside, tower_size))
	var c: float = float(cat.get_cash(cats_inside))
	var val: float = p + c * cash_w

	if not is_inside:
		if cat.is_quantum():
			val = 2.0 + 2.0 * cash_w + 0.5 * (float(2 * rave_cnt) + float(2 * dj_cnt) * cash_w) - 1.5
		else:
			if eff.name == "DBZ Cat":
				val += 1.0 + minf(float(maxi(0, days_left)), 10.0) * 0.55
			elif eff is CatJam:
				val += float(catjam_cnt) * 2.0 + 1.0
			elif eff.name == "Chill Cat":
				val += float(popcorn_cnt)
			elif eff is ClownCat and cats_inside.size() + 1 >= tower_size:
				val += 5.0
			if cat.trouble > 0 and not cat.silenced:
				val += float(cat.trouble) * (float(2 * rave_cnt) + float(2 * dj_cnt) * cash_w)
	else:
		# Account for aura value lost if this cat leaves the tower
		if eff is CatJam:
			val += float(catjam_cnt)
		elif eff.name == "Chill Cat":
			val += float(popcorn_cnt)
		if cat.trouble > 0 and not cat.silenced:
			val += float(cat.trouble) * (float(2 * rave_cnt) + float(2 * dj_cnt) * cash_w)

	if cat.has_active_ability():
		match cat.ability_type:
			Cat.AbilityType.SHAKE_MARACAS:
				if trouble_now < GameConstants.MAX_NOISE - 1:
					val += float(Cat.MARACAS_SHAKE_CASH) * cash_w * 0.9 + (float(2 * rave_cnt) + float(2 * dj_cnt) * cash_w) * 0.7
			Cat.AbilityType.GAMBLE:
				if trouble_now < GameConstants.MAX_NOISE - 1:
					val += (1.5 + minf(float(maxi(0, days_left)), 10.0) * 0.35) * cash_w
			Cat.AbilityType.GAMBLE_2D6:
				if trouble_now < GameConstants.MAX_NOISE - 1:
					val += 2.4 + 0.55 * cash_w
			Cat.AbilityType.SILENCE_CATS:
				if slots_after > 0:
					var sil_v: float = 40.0 if (trouble_now >= 2 and noisy_inside > 0) else (14.0 if noisy_inside > 0 else 3.0)
					if rave_cnt > 0 or dj_cnt > 0:
						sil_v *= 0.35
					val += sil_v
			Cat.AbilityType.BOOT:
				if slots_after > 0 or noisy_inside > 0:
					val += 30.0 if (trouble_now >= 2 and noisy_inside > 0 and slots_after > 0) else (8.0 if noisy_inside > 0 else 2.5)
			Cat.AbilityType.SCORE_AND_RETURN:
				val += (28.0 if (trouble_now >= 2 and noisy_inside > 0) else 9.0) + (8.0 if has_dbz_inside else 0.0)
			Cat.AbilityType.REFRESH_CATS:
				var usable_refs: int = refreshable_any_slot + (refreshable_needs_slot if slots_after > 0 else 0)
				if usable_refs > 0:
					val += float(usable_refs) * 7.5
				elif slots_after >= 2:
					val += 2.0
			Cat.AbilityType.BUFF_CAT:
				val += 2.0 + minf(float(maxi(0, days_left)), 10.0) * 0.5
			Cat.AbilityType.SCORE_CAT:
				val += maxf(3.0, best_inside_val * 0.9)
			Cat.AbilityType.REMOVE_CAT:
				val += 5.0
			Cat.AbilityType.FETCH:
				if slots_after >= 1:
					val += 7.5 if (has_barista_in or trouble_now >= 2) else 1.5
			Cat.AbilityType.STAR_SWAP:
				val += 5.5
			Cat.AbilityType.PEEK:
				if slots_after >= 1:
					val += 12.0 if trouble_now >= 2 else 3.5
			Cat.AbilityType.SUMMON_POKEMON:
				if slots_after >= 1:
					val += 5.5
			Cat.AbilityType.COPY_CAT:
				val += 8.0
			Cat.AbilityType.TELEPORT:
				val += 6.5
	elif not is_inside:
		if cat.ability_type == Cat.AbilityType.EXTRA and cats_inside.size() + 2 <= tower_size:
			val += 3.5
		elif cat.ability_type == Cat.AbilityType.EXTRA_2 and cats_inside.size() + 3 <= tower_size:
			val += 7.0

	if cat.star:
		val += 100.0
	if cat.trouble > 0 and not cat.silenced and rave_cnt == 0 and dj_cnt == 0:
		val -= 4.0
	elif cat.trouble < 0 and not cat.silenced:
		val += 3.5
	return val

func _eval_draw_outlook_ev(
	base_inside: Array[Cat],
	pool_outside: Array[Cat],
	start_trouble: int,
	day_state: Dictionary,
	strategy: SimStrategyScript,
	w_c: float,
	is_teleport_retry: bool = false
) -> float:
	var tower_size: int = int(day_state["tower_size"])
	var total_pop: int = int(day_state["total_pop"])
	var total_cash: int = int(day_state["total_cash"])
	var day: int = int(day_state["day"])
	var days_left: int = maxi(0, max_days - day)

	var base_pop: float = 0.0
	var base_cash: float = 0.0
	var base_stars: int = 0
	var rave0: int = 0
	var dj0: int = 0
	var catjam0: int = 0
	var popcorn0: int = 0
	var chill0: int = 0
	for c in base_inside:
		if c == null:
			continue
		base_pop += float(c.get_popularity(base_inside, tower_size))
		base_cash += float(c.get_cash(base_inside))
		if c.star:
			base_stars += 1
		var eff = c.get_effective_cat()
		if eff.name == "Rave Cat":
			rave0 += 1
		elif eff is DjCat:
			dj0 += 1
		elif eff is CatJam:
			catjam0 += 1
		elif eff.name == "Popcorn Cat":
			popcorn0 += 1
		elif eff.name == "Chill Cat":
			chill0 += 1

	var N: int = pool_outside.size()
	var slots_left: int = maxi(0, tower_size - base_inside.size())
	var stars_out: int = _calc_stars(pool_outside)
	var stars_needed: int = maxi(0, GameConstants.STARS_TO_WIN - base_stars)
	var can_win_pool: bool = (base_stars + stars_out >= GameConstants.STARS_TO_WIN) and stars_needed > 0

	var win_bonus: float = 0.0
	if can_win_pool:
		if day >= max_days:
			win_bonus = 10000.0
		elif day == max_days - 1:
			win_bonus = 220.0
		else:
			win_bonus = 85.0 + float(maxi(0, day - 14)) * 10.0

	if N <= 0 or slots_left <= 0:
		return _eval_day_terminal_value(total_pop, total_cash, base_pop, base_cash, w_c, 0.0)

	# Precompute exact pool-level synergies for retry averages (e.g. Rave/DJ/CatJam/Popcorn inside post_pool)
	var pool_rave: int = rave0
	var pool_dj: int = dj0
	var pool_catjam: int = catjam0
	var pool_popcorn: int = popcorn0
	var pool_chill: int = chill0
	var raw_val_sum: float = 0.0
	for oc in pool_outside:
		var eff = oc.get_effective_cat()
		if eff.name == "Rave Cat":
			pool_rave += 1
		elif eff is DjCat:
			pool_dj += 1
		elif eff is CatJam:
			pool_catjam += 1
		elif eff.name == "Popcorn Cat":
			pool_popcorn += 1
		elif eff.name == "Chill Cat":
			pool_chill += 1
		raw_val_sum += maxf(0.0, float(oc.popularity) + float(oc.cash) * w_c)
	var avg_raw_cat_val: float = raw_val_sum / float(maxi(1, N))

	var n_plus: int = 0
	var n_schrod: int = 0
	var n_bamb: int = 0
	var n_bongo: int = 0
	var n_minus: int = 0
	var n_zero: int = 0
	var n_extra: int = 0
	var n_extra2: int = 0
	var defense_reduction: float = 0.0

	var sum_pop_plus: float = 0.0
	var sum_cash_plus: float = 0.0
	var sum_ex_plus: float = 0.0
	var sum_pop_minus: float = 0.0
	var sum_cash_minus: float = 0.0
	var sum_ex_minus: float = 0.0
	var sum_pop_zero: float = 0.0
	var sum_cash_zero: float = 0.0
	var sum_ex_zero: float = 0.0

	var expected_draw_frac: float = minf(1.0, float(slots_left) / float(maxi(1, N)))
	for oc in pool_outside:
		var eff = oc.get_effective_cat()
		var p: float = float(oc.get_popularity(base_inside, tower_size))
		var ca: float = float(oc.get_cash(base_inside))
		var ex: float = 0.0

		# Account for passive scaling when drawing into a clean/partial board
		if eff.name == "DBZ Cat":
			p += 1.0
			ex += minf(float(days_left), 10.0) * 0.55
		elif eff is CatJam:
			p += float(catjam0) + float(pool_catjam - catjam0) * expected_draw_frac * 0.65
		elif eff.name == "Popcorn Cat":
			p += float(pool_chill - chill0) * expected_draw_frac * 0.65
		elif eff.name == "Chill Cat":
			p += float(popcorn0)
		elif eff is ClownCat and slots_left <= N:
			p += 2.5

		if oc.ability_type == Cat.AbilityType.EXTRA:
			n_extra += 1
			if is_teleport_retry and tower_size >= 4 and N >= 2:
				ex += avg_raw_cat_val * 0.95
		elif oc.ability_type == Cat.AbilityType.EXTRA_2:
			n_extra2 += 1
			if is_teleport_retry and tower_size >= 5 and N >= 3:
				ex += avg_raw_cat_val * 1.85

		if oc.has_active_ability():
			match oc.ability_type:
				Cat.AbilityType.SILENCE_CATS:
					defense_reduction += 0.85
				Cat.AbilityType.BOOT:
					defense_reduction += 0.60
				Cat.AbilityType.SCORE_AND_RETURN:
					defense_reduction += 0.55
					ex += 2.5
				Cat.AbilityType.PEEK:
					defense_reduction += 0.40
				Cat.AbilityType.SHAKE_MARACAS:
					ca += float(Cat.MARACAS_SHAKE_CASH) * 0.65
				Cat.AbilityType.SCORE_CAT:
					ex += maxf(2.5, avg_raw_cat_val * 1.15)
				Cat.AbilityType.BUFF_CAT:
					ex += 1.5 + minf(float(days_left), 10.0) * 0.4
				Cat.AbilityType.FETCH:
					ex += 2.2
				Cat.AbilityType.REFRESH_CATS:
					ex += 3.0
				Cat.AbilityType.SUMMON_POKEMON:
					ex += 2.0

		if oc.is_quantum():
			n_schrod += 1
			sum_pop_plus += 0.5 * float(2 * rave0)
			sum_cash_plus += 0.5 * (4.0 + float(2 * dj0))
			sum_pop_zero += 0.5 * 4.0
		elif oc.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE and not oc.silenced:
			n_bamb += 1
			n_zero += 1
			sum_pop_zero += p
			sum_cash_zero += ca
			sum_ex_zero += ex
		elif oc.ability_type == Cat.AbilityType.SET_NOISE_TWO and not oc.silenced:
			n_bongo += 1
			n_zero += 1
			sum_pop_zero += p + float(2 * rave0) * 0.7
			sum_cash_zero += ca + float(2 * dj0) * 0.7
			sum_ex_zero += ex
		elif oc.trouble > 0 and not oc.silenced:
			n_plus += 1
			var rave_sy: float = float(2 * rave0) + float(2 * (pool_rave - rave0)) * expected_draw_frac * 0.5
			var dj_sy: float = float(2 * dj0) + float(2 * (pool_dj - dj0)) * expected_draw_frac * 0.5
			sum_pop_plus += p + rave_sy
			sum_cash_plus += ca + dj_sy
			sum_ex_plus += ex
		elif oc.trouble < 0 and not oc.silenced:
			n_minus += 1
			sum_pop_minus += p
			sum_cash_minus += ca
			sum_ex_minus += ex
		else:
			n_zero += 1
			sum_pop_zero += p
			sum_cash_zero += ca
			sum_ex_zero += ex

	var max_draws: int = mini(slots_left, N)
	var p_stars: PackedFloat64Array = PackedFloat64Array()
	p_stars.resize(max_draws + 1)
	if can_win_pool:
		for d in range(max_draws + 1):
			p_stars[d] = _prob_at_least_k_stars(N, stars_out, d, stars_needed)

	var eff_n_plus_raw: float = float(n_plus) + 0.5 * float(n_schrod)
	var bongo_risk: float = float(n_bongo) * 0.55 if (eff_n_plus_raw > 0.0 or n_bamb > 0) else 0.0

	# Fast path: mathematically impossible to bust on Noise! (e.g. <= 2 active noisy cats remain after Boot/Silence!)
	if eff_n_plus_raw + bongo_risk <= float(maxi(0, GameConstants.MAX_NOISE - 1 - start_trouble)) and n_bamb == 0:
		var tot_pop_all: float = sum_pop_plus + sum_pop_minus + sum_pop_zero
		var tot_cash_all: float = sum_cash_plus + sum_cash_minus + sum_cash_zero
		var tot_ex_all: float = sum_ex_plus + sum_ex_minus + sum_ex_zero
		var frac: float = float(max_draws) / float(maxi(1, N))
		var v_all: float = _eval_day_terminal_value(
			total_pop, total_cash,
			base_pop + tot_pop_all * frac,
			base_cash + tot_cash_all * frac,
			w_c,
			tot_ex_all * frac
		) + (p_stars[max_draws] * win_bonus if can_win_pool else 0.0)
		# Small discount for last-slot EXTRA / EXTRA_2 overflow when deck exceeds tower size
		if N > slots_left and (n_extra + n_extra2) > 0:
			var p_ov: float = clampf((float(n_extra) + 2.0 * float(n_extra2)) / float(N), 0.0, 0.35)
			v_all *= (1.0 - p_ov * 0.65)
		return v_all

	# General exact backward-induction DP over (d, kp, km)
	var eff_n_plus: float = maxf(eff_n_plus_raw + bongo_risk - defense_reduction, 0.5 if (eff_n_plus_raw > 0.0) else 0.0)
	eff_n_plus = minf(eff_n_plus, float(N - n_minus))
	var eff_n_zero: float = maxf(0.0, float(N - n_minus) - eff_n_plus)

	var denom_plus: float = maxf(1.0, float(n_plus) + 0.5 * float(n_schrod))
	var avg_pop_plus: float = sum_pop_plus / denom_plus
	var avg_cash_plus: float = sum_cash_plus / denom_plus
	var avg_ex_plus: float = sum_ex_plus / denom_plus

	var avg_pop_minus: float = sum_pop_minus / maxf(1.0, float(n_minus))
	var avg_cash_minus: float = sum_cash_minus / maxf(1.0, float(n_minus))
	var avg_ex_minus: float = sum_ex_minus / maxf(1.0, float(n_minus))

	var denom_zero: float = maxf(1.0, float(n_zero) + 0.5 * float(n_schrod))
	var avg_pop_zero: float = sum_pop_zero / denom_zero
	var avg_cash_zero: float = sum_cash_zero / denom_zero
	var avg_ex_zero: float = sum_ex_zero / denom_zero

	var dp_draws: int = mini(max_draws, 12)
	var max_km: int = mini(dp_draws, n_minus)
	var max_kp: int = mini(dp_draws, mini(maxi(1, int(ceil(eff_n_plus))), max_km + maxi(0, GameConstants.MAX_NOISE - 1 - start_trouble)))
	var stride_m: int = max_km + 1
	var layer_size: int = (max_kp + 1) * stride_m

	var next_layer: PackedFloat64Array = PackedFloat64Array()
	next_layer.resize(layer_size)
	var cur_layer: PackedFloat64Array = PackedFloat64Array()
	cur_layer.resize(layer_size)

	var bamb_frac_of_zero: float = float(n_bamb) / maxf(1.0, float(n_zero)) if n_bamb > 0 else 0.0
	var always_fill: bool = strategy.day_policy == "always_fill"
	var strict_stop2: bool = strategy.day_policy == "stop_at_2_noise"

	for d in range(dp_draws, -1, -1):
		var rem_total: float = float(N - d)
		for km in range(mini(max_km, d) + 1):
			var kp_cap: int = mini(max_kp, mini(d - km, km + maxi(0, GameConstants.MAX_NOISE - 1 - start_trouble)))
			for kp in range(kp_cap + 1):
				var kz: int = d - kp - km
				var idx: int = kp * stride_m + km
				if kz < 0 or float(kz) > eff_n_zero + 1.0:
					cur_layer[idx] = 0.0
					continue
				var tau: int = start_trouble + kp - km
				if tau >= GameConstants.MAX_NOISE:
					cur_layer[idx] = 0.0
					continue

				var acc_pop: float = base_pop + float(kp) * avg_pop_plus + float(km) * avg_pop_minus + float(kz) * avg_pop_zero
				var acc_cash: float = base_cash + float(kp) * avg_cash_plus + float(km) * avg_cash_minus + float(kz) * avg_cash_zero
				var acc_ex: float = float(kp) * avg_ex_plus + float(km) * avg_ex_minus + float(kz) * avg_ex_zero
				var star_ev: float = p_stars[d] * win_bonus if can_win_pool else 0.0
				var v_stop: float = _eval_day_terminal_value(total_pop, total_cash, acc_pop, acc_cash, w_c, acc_ex) + star_ev

				var best_v: float = v_stop
				if d < dp_draws and rem_total > 0.0:
					var rem_minus: float = maxf(0.0, float(n_minus - km))
					var rem_nz: float = maxf(0.0, rem_total - rem_minus)
					var rem_plus: float = clampf(eff_n_plus - float(kp), 0.0, rem_nz)
					var rem_zero: float = maxf(0.0, rem_nz - rem_plus)

					var can_draw_here: bool = true
					if strict_stop2 and tau >= GameConstants.MAX_NOISE - 1 and (rem_plus > 0.0 or n_bamb > 0) and not (day >= max_days and can_win_pool):
						can_draw_here = false
					if can_draw_here:
						var v_draw: float = 0.0
						if rem_plus > 0.0:
							if tau + 1 < GameConstants.MAX_NOISE and kp + 1 <= max_kp:
								v_draw += (rem_plus / rem_total) * next_layer[(kp + 1) * stride_m + km]
						if rem_minus > 0.0 and km + 1 <= max_km:
							v_draw += (rem_minus / rem_total) * next_layer[kp * stride_m + (km + 1)]
						if rem_zero > 0.0:
							var p_z: float = rem_zero / rem_total
							if tau == Cat.BAMBOOZLE_TRIGGER_NOISE and bamb_frac_of_zero > 0.0:
								# BamboozleCat busts at exactly 2 Noise
								p_z *= (1.0 - bamb_frac_of_zero)
							v_draw += p_z * next_layer[idx]
						if always_fill:
							best_v = v_draw
						elif v_draw > best_v:
							best_v = v_draw

				cur_layer[idx] = best_v

		var tmp_l = next_layer
		next_layer = cur_layer
		cur_layer = tmp_l

	var root_ev: float = next_layer[0]
	if N > slots_left and (n_extra + n_extra2) > 0:
		var p_ov2: float = clampf((float(n_extra) + 2.0 * float(n_extra2)) / float(N), 0.0, 0.30)
		root_ev *= (1.0 - p_ov2 * 0.55)
	return root_ev

func _eval_boot_replace_slot_ev(victim: Cat, day_state: Dictionary, w_c: float) -> float:
	# Exact O(N_in + N_out) 1-draw lookahead EV of booting `victim` on a full tower to draw 1 replacement
	var cats_inside: Array[Cat] = day_state["cats_inside"]
	var cats_outside: Array[Cat] = day_state["cats_outside"]
	var tower_size: int = int(day_state["tower_size"])
	var total_pop: int = int(day_state["total_pop"])
	var total_cash: int = int(day_state["total_cash"])
	var N: int = cats_outside.size()
	if N <= 0:
		return -99999.0

	var after_inside: Array[Cat] = []
	var new_trouble: int = 0
	var stars_after: int = 0
	var rave_cnt: int = 0
	var dj_cnt: int = 0
	var catjam_cnt: int = 0
	var popcorn_cnt: int = 0
	var clown_cnt: int = 0
	for x in cats_inside:
		if x == victim:
			continue
		after_inside.append(x)
		if not x.silenced:
			new_trouble += x.trouble
		if x.star:
			stars_after += 1
		var xe = x.get_effective_cat()
		if xe.name == "Rave Cat":
			rave_cnt += 1
		elif xe is DjCat:
			dj_cnt += 1
		elif xe is CatJam:
			catjam_cnt += 1
		elif xe.name == "Popcorn Cat":
			popcorn_cnt += 1
		elif xe is ClownCat:
			clown_cnt += 1

	var base_p: float = 0.0
	var base_c: float = 0.0
	for x in after_inside:
		base_p += float(x.get_popularity(after_inside, tower_size))
		base_c += float(x.get_cash(after_inside))
	# Note: once the replacement cat enters, tower is full again (size == tower_size), so Clown Cat regains its +5 Pop!
	if clown_cnt > 0 and after_inside.size() + 1 == tower_size:
		base_p += float(clown_cnt * 5)

	var stars_out: int = _calc_stars(cats_outside)
	var can_win: bool = (stars_after + stars_out >= GameConstants.STARS_TO_WIN) and stars_out > 0
	var win_star_val: float = 0.0
	if can_win:
		var need: int = GameConstants.STARS_TO_WIN - stars_after
		if need == 1:
			win_star_val = 220.0
		elif need == 2:
			win_star_val = 45.0
		else:
			win_star_val = 15.0

	var sum_ev: float = 0.0
	for oc in cats_outside:
		# Check overflow on 1 open slot when EXTRA / EXTRA_2 tries to pull more cats
		if (oc.ability_type == Cat.AbilityType.EXTRA or oc.ability_type == Cat.AbilityType.EXTRA_2) and N >= 2:
			continue # Outcome = 0.0 (overflow bust!)
		if oc.is_quantum():
			# 50% alive (+4 Pop, 0N), 50% dead (+$4 Cash, +1N)
			var ev_q: float = 0.5 * _eval_day_terminal_value(total_pop, total_cash, base_p + 4.0, base_c, w_c, 0.0)
			if new_trouble + 1 < GameConstants.MAX_NOISE:
				ev_q += 0.5 * _eval_day_terminal_value(total_pop, total_cash, base_p + float(2 * rave_cnt), base_c + 4.0 + float(2 * dj_cnt), w_c, 0.0)
			sum_ev += ev_q
			continue
		var enter_n: int = oc.get_enter_noise_delta(new_trouble)
		if new_trouble + enter_n >= GameConstants.MAX_NOISE:
			continue # Outcome = 0.0 (noise bust!)
		var ep: float = base_p + float(oc.get_popularity(after_inside, tower_size))
		var ec: float = base_c + float(oc.get_cash(after_inside))
		var bonus: float = 0.0
		var eff = oc.get_effective_cat()
		if eff.name == "DBZ Cat":
			ep += 1.0
			bonus += 3.5
		elif eff is CatJam:
			ep += float(catjam_cnt) + 1.0
		elif eff.name == "Chill Cat":
			ep += float(popcorn_cnt)
		elif eff is ClownCat and after_inside.size() + 1 == tower_size:
			ep += 5.0
		if enter_n > 0:
			ep += float(enter_n * 2 * rave_cnt)
			ec += float(enter_n * 2 * dj_cnt)
		if oc.star:
			bonus += win_star_val
		if oc.ability_type == Cat.AbilityType.SHAKE_MARACAS and oc.has_active_ability() and new_trouble < GameConstants.MAX_NOISE - 1:
			ec += float(Cat.MARACAS_SHAKE_CASH) + float(2 * dj_cnt)
			ep += float(2 * rave_cnt)
		elif oc.ability_type == Cat.AbilityType.SCORE_CAT and oc.has_active_ability():
			bonus += 5.0
		elif oc.ability_type == Cat.AbilityType.BUFF_CAT and oc.has_active_ability():
			bonus += 3.5
		sum_ev += _eval_day_terminal_value(total_pop, total_cash, ep, ec, w_c, bonus)

	return sum_ev / float(N)

func _count_unshaken_maracas(cats: Array[Cat]) -> int:
	var cnt = 0
	for c in cats:
		if c != null and c.ability_type == Cat.AbilityType.SHAKE_MARACAS and c.has_active_ability():
			cnt += 1
	return cnt

func _compute_cash_weight(day_state: Dictionary, cur_cash: int, tower_size: int, deck_size: int, stars_owned: int) -> float:
	var day: int = int(day_state["day"])
	var days_left: int = max_days - day
	if days_left <= 0:
		return 0.0
	var target_t: int = mini(maxi(deck_size + 1, 16), 20)
	if stars_owned >= GameConstants.STARS_TO_WIN:
		target_t = mini(deck_size, 22)
	var cash_needed: int = 0
	for t in range(tower_size, target_t):
		cash_needed += get_tower_upgrade_cost(t)
	cash_needed -= maxi(0, cur_cash)
	if cash_needed <= 0:
		return 0.08
	var upg_cost: float = float(get_tower_upgrade_cost(tower_size))
	var horizon: float = minf(float(days_left), 14.0)
	var raw_w: float = (horizon * 0.95) / upg_cost
	if tower_size >= deck_size - 3:
		raw_w *= 0.50
	elif tower_size >= 16:
		raw_w *= 0.65
	return clampf(raw_w, 0.15, 1.85)

func _eval_day_terminal_value(
	base_total_pop: int,
	base_total_cash: int,
	earned_pop: float,
	earned_cash: float,
	w_c: float,
	extra_bonus: float = 0.0
) -> float:
	var final_pop: float = minf(float(GameConstants.MAX_POPULARITY), float(base_total_pop) + earned_pop)
	var final_cash: float = minf(float(GameConstants.MAX_CASH), float(base_total_cash) + earned_cash)
	var eff_pop: float = final_pop - float(base_total_pop)
	var eff_cash: float = final_cash - float(base_total_cash)
	var iou_pen: float = 0.0
	if final_cash < 0.0:
		var cash_iou_pen: float = (-final_cash) * float(GameConstants.IOU_CASH_SHORTFALL_POP_PENALTY)
		iou_pen = minf(maxf(0.0, final_pop), cash_iou_pen)
	elif final_pop < 0.0:
		iou_pen = minf(maxf(0.0, final_cash), float(GameConstants.IOU_PENALTY)) * maxf(w_c, 0.5)
	return eff_pop + eff_cash * w_c - iou_pen + extra_bonus

func _cat_expected_draw_value(
	c: Cat,
	cats_inside: Array[Cat],
	tower_size: int,
	star_draw_val: float,
	rave_cnt: int,
	dj_cnt: int,
	catjam_cnt: int,
	popcorn_cnt: int
) -> Dictionary:
	var eff_c = c.get_effective_cat()
	var p: float = float(c.get_popularity(cats_inside, tower_size))
	var ca: float = float(c.get_cash(cats_inside))
	var ex: float = 0.0
	if eff_c is CatJam:
		p += float(catjam_cnt) + 1.0
	elif eff_c.name == "Chill Cat":
		p += float(popcorn_cnt)
	if c.trouble > 0 and not c.silenced:
		p += float(2 * rave_cnt)
		ca += float(2 * dj_cnt)
	if c.star:
		ex += star_draw_val
	if c.ability_type == Cat.AbilityType.BOOT:
		ex += 2.2
	elif c.ability_type == Cat.AbilityType.SILENCE_CATS:
		ex += 3.0
	elif c.ability_type == Cat.AbilityType.PEEK:
		ex += 1.0
	elif c.ability_type == Cat.AbilityType.FETCH:
		ex += 2.5 if star_draw_val < 10.0 else star_draw_val * 0.75
	elif c.ability_type == Cat.AbilityType.STAR_SWAP:
		ex += 1.5 if star_draw_val < 10.0 else star_draw_val * 0.85
	elif c.ability_type == Cat.AbilityType.SCORE_CAT:
		ex += 3.0
	elif c.ability_type == Cat.AbilityType.SCORE_AND_RETURN:
		ex += 3.0
	elif c.ability_type == Cat.AbilityType.BUFF_CAT:
		ex += 2.5
	elif c.ability_type == Cat.AbilityType.REMOVE_CAT:
		ex += 2.2
	elif c.ability_type == Cat.AbilityType.EXTRA:
		ex += 2.0
	return {"pop": p, "cash": ca, "extra_val": ex}

func _should_stop_and_shake_maracas(day_state: Dictionary) -> bool:
	var cats_inside: Array[Cat] = day_state["cats_inside"]
	var cats_outside: Array[Cat] = day_state["cats_outside"]
	var tower_size: int = int(day_state["tower_size"])
	var trouble: int = int(day_state["trouble"])
	var m0: int = _count_unshaken_maracas(cats_inside)
	if m0 <= 0 or trouble >= GameConstants.MAX_NOISE - 1:
		return false
	if trouble + m0 < GameConstants.MAX_NOISE - 1:
		return false
	var slots_left: int = tower_size - cats_inside.size()
	if slots_left <= 0 or cats_outside.is_empty():
		return false
	if day_state["next_cat"] != null:
		var nc: Cat = day_state["next_cat"]
		if nc.trouble <= 0 or nc.silenced:
			return false

	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.SILENCE_CATS and c.has_active_ability():
			return false
		if c.ability_type == Cat.AbilityType.BOOT and c.has_active_ability():
			return false
		if c.ability_type == Cat.AbilityType.SCORE_AND_RETURN and c.has_active_ability():
			return false

	var stars_in: int = _calc_stars(cats_inside)
	var stars_out: int = _calc_stars(cats_outside)
	var can_win_today: bool = (stars_in + stars_out >= GameConstants.STARS_TO_WIN) and (slots_left >= GameConstants.STARS_TO_WIN - stars_in)

	var day: int = int(day_state["day"])
	var total_pop: int = int(day_state["total_pop"])
	var total_cash: int = int(day_state["total_cash"])
	var earned_pop: int = 0
	var earned_cash: int = 0
	var rave_cnt: int = 0
	var dj_cnt: int = 0
	var catjam_cnt: int = 0
	var popcorn_cnt: int = 0
	var photo_unused: int = 0
	for c in cats_inside:
		earned_pop += c.get_popularity(cats_inside, tower_size)
		earned_cash += c.get_cash(cats_inside)
		var eff = c.get_effective_cat()
		if eff.name == "Rave Cat":
			rave_cnt += 1
		elif eff is DjCat:
			dj_cnt += 1
		elif eff is CatJam:
			catjam_cnt += 1
		elif eff.name == "Popcorn Cat":
			popcorn_cnt += 1
		if c.ability_type == Cat.AbilityType.SCORE_CAT and c.has_active_ability():
			photo_unused += 1

	var deck_size: int = cats_inside.size() + cats_outside.size()
	var stars_owned: int = stars_in + stars_out
	var w_c: float = _compute_cash_weight(day_state, total_cash + earned_cash, tower_size, deck_size, stars_owned)

	var star_draw_val: float = 0.0
	if can_win_today:
		var stars_needed: int = GameConstants.STARS_TO_WIN - stars_in
		if day >= max_days:
			star_draw_val = 400.0
		elif day >= max_days - 1:
			star_draw_val = 140.0
		elif stars_needed == 1:
			star_draw_val = 160.0
		elif stars_needed == 2:
			star_draw_val = 32.0
		else:
			star_draw_val = 10.0

	var n_plus: int = 0
	var n_schrod: int = 0
	var n_minus: int = 0
	var n_M: int = 0
	var n_zero: int = 0

	var sum_pop_plus: float = 0.0
	var sum_cash_plus: float = 0.0
	var sum_ex_plus: float = 0.0
	var sum_pop_minus: float = 0.0
	var sum_cash_minus: float = 0.0
	var sum_ex_minus: float = 0.0
	var sum_pop_zero: float = 0.0
	var sum_cash_zero: float = 0.0
	var sum_ex_zero: float = 0.0
	var sum_pop_M: float = 0.0

	for oc in cats_outside:
		if oc.is_quantum():
			n_schrod += 1
			sum_pop_plus += 0.5 * float(2 * rave_cnt)
			sum_cash_plus += 0.5 * (4.0 + float(2 * dj_cnt))
			sum_pop_zero += 0.5 * 4.0
		elif oc.get_enter_noise_delta(trouble) > 0:
			n_plus += 1
			var ev = _cat_expected_draw_value(oc, cats_inside, tower_size, star_draw_val, rave_cnt, dj_cnt, catjam_cnt, popcorn_cnt)
			sum_pop_plus += ev["pop"]
			sum_cash_plus += ev["cash"]
			sum_ex_plus += ev["extra_val"]
		elif oc.trouble < 0:
			n_minus += 1
			var ev = _cat_expected_draw_value(oc, cats_inside, tower_size, star_draw_val, rave_cnt, dj_cnt, catjam_cnt, popcorn_cnt)
			sum_pop_minus += ev["pop"]
			sum_cash_minus += ev["cash"]
			sum_ex_minus += ev["extra_val"]
		elif oc.ability_type == Cat.AbilityType.SHAKE_MARACAS and oc.has_active_ability():
			n_M += 1
			sum_pop_M += float(oc.popularity)
		else:
			n_zero += 1
			var ev = _cat_expected_draw_value(oc, cats_inside, tower_size, star_draw_val, rave_cnt, dj_cnt, catjam_cnt, popcorn_cnt)
			sum_pop_zero += ev["pop"]
			sum_cash_zero += ev["cash"]
			sum_ex_zero += ev["extra_val"]

	if n_plus == 0 and n_schrod == 0:
		return false

	var eff_n_plus: float = float(n_plus) + 0.5 * float(n_schrod)
	var eff_n_zero: float = float(n_zero) + 0.5 * float(n_schrod)

	var avg_pop_plus: float = sum_pop_plus / maxf(1.0, eff_n_plus)
	var avg_cash_plus: float = sum_cash_plus / maxf(1.0, eff_n_plus)
	var avg_ex_plus: float = sum_ex_plus / maxf(1.0, eff_n_plus)

	var avg_pop_minus: float = sum_pop_minus / maxf(1.0, float(n_minus))
	var avg_cash_minus: float = sum_cash_minus / maxf(1.0, float(n_minus))
	var avg_ex_minus: float = sum_ex_minus / maxf(1.0, float(n_minus))

	var avg_pop_zero: float = sum_pop_zero / maxf(1.0, eff_n_zero)
	var avg_cash_zero: float = sum_cash_zero / maxf(1.0, eff_n_zero)
	var avg_ex_zero: float = sum_ex_zero / maxf(1.0, eff_n_zero)
	var avg_pop_M: float = sum_pop_M / maxf(1.0, float(n_M)) if n_M > 0 else 2.0

	var shake_pop_per: float = float(2 * rave_cnt)
	var shake_cash_per: float = float(Cat.MARACAS_SHAKE_CASH) + float(2 * dj_cnt)
	var photo_shake_bonus: float = 0.0
	if photo_unused > 0:
		var best_non_m: float = 0.0
		var best_shaken_m: float = 0.0
		for x in cats_inside:
			if x.ability_type == Cat.AbilityType.SHAKE_MARACAS and x.has_active_ability():
				var mv = float(x.popularity) + float(x.cash + Cat.MARACAS_SHAKE_CASH) * w_c
				best_shaken_m = maxf(best_shaken_m, mv)
			else:
				var xv = float(x.get_popularity(cats_inside, tower_size)) + float(x.get_cash(cats_inside)) * w_c
				best_non_m = maxf(best_non_m, xv)
		if best_shaken_m > best_non_m:
			photo_shake_bonus = float(photo_unused) * (best_shaken_m - best_non_m)

	var N: int = cats_outside.size()
	var max_draws: int = mini(mini(slots_left, N), 7)
	var max_kp: int = mini(max_draws, n_plus + n_schrod)
	var max_km: int = mini(max_draws, n_minus)
	var max_kM: int = mini(max_draws, n_M)

	var stride_M: int = max_kM + 1
	var stride_m: int = (max_km + 1) * stride_M
	var layer_size: int = (max_kp + 1) * stride_m

	var next_layer: PackedFloat64Array = PackedFloat64Array()
	next_layer.resize(layer_size)
	var cur_layer: PackedFloat64Array = PackedFloat64Array()
	cur_layer.resize(layer_size)

	var v_stop_root: float = 0.0
	var v_draw_root: float = 0.0

	for d in range(max_draws, -1, -1):
		var rem_total: float = float(N - d)
		var kp_hi: int = mini(max_kp, d)
		for kp in range(kp_hi + 1):
			var km_hi: int = mini(max_km, d - kp)
			for km in range(km_hi + 1):
				var tau: int = trouble + kp - km
				var kM_hi: int = mini(max_kM, d - kp - km)
				var base_idx: int = (kp * (max_km + 1) + km) * stride_M
				if tau >= GameConstants.MAX_NOISE:
					for kM in range(kM_hi + 1):
						cur_layer[base_idx + kM] = 0.0
					continue
				for kM in range(kM_hi + 1):
					var kz: int = d - kp - km - kM
					if kz < 0 or kz > n_zero + n_schrod:
						cur_layer[base_idx + kM] = 0.0
						continue

					var acc_pop: float = float(earned_pop) + float(kp) * avg_pop_plus + float(km) * avg_pop_minus + float(kM) * avg_pop_M + float(kz) * avg_pop_zero
					var acc_cash: float = float(earned_cash) + float(kp) * avg_cash_plus + float(km) * avg_cash_minus + float(kz) * avg_cash_zero
					var acc_ex: float = float(kp) * avg_ex_plus + float(km) * avg_ex_minus + float(kz) * avg_ex_zero

					var avail_m: int = m0 + kM
					var shakes: int = mini(avail_m, maxi(0, GameConstants.MAX_NOISE - 1 - tau))
					var stop_pop: float = acc_pop + float(shakes) * shake_pop_per
					var stop_cash: float = acc_cash + float(shakes) * shake_cash_per
					var stop_ex: float = acc_ex + (photo_shake_bonus if shakes > 0 else 0.0)
					var v_stop: float = _eval_day_terminal_value(total_pop, total_cash, stop_pop, stop_cash, w_c, stop_ex)

					var best_v: float = v_stop
					if d < max_draws and rem_total > 0.0:
						var rem_minus: float = maxf(0.0, float(n_minus - km))
						var rem_M: float = maxf(0.0, float(n_M - kM))
						var rem_nz: float = maxf(0.0, rem_total - rem_minus - rem_M)
						var rem_plus: float = clampf(eff_n_plus - float(kp), 0.0, rem_nz)
						var rem_zero: float = maxf(0.0, rem_nz - rem_plus)

						var v_draw: float = 0.0
						if rem_plus > 0.0:
							var p_plus: float = rem_plus / rem_total
							if tau + 1 < GameConstants.MAX_NOISE and kp + 1 <= max_kp:
								v_draw += p_plus * next_layer[((kp + 1) * (max_km + 1) + km) * stride_M + kM]
						if rem_minus > 0.0 and km + 1 <= max_km:
							v_draw += (rem_minus / rem_total) * next_layer[(kp * (max_km + 1) + (km + 1)) * stride_M + kM]
						if rem_M > 0.0 and kM + 1 <= max_kM:
							v_draw += (rem_M / rem_total) * next_layer[base_idx + (kM + 1)]
						if rem_zero > 0.0:
							v_draw += (rem_zero / rem_total) * next_layer[base_idx + kM]

						if d == 0 and kp == 0 and km == 0 and kM == 0:
							v_stop_root = v_stop
							v_draw_root = v_draw

						if v_draw > best_v:
							best_v = v_draw

					cur_layer[base_idx + kM] = best_v

		var tmp_arr = next_layer
		next_layer = cur_layer
		cur_layer = tmp_arr

	return v_stop_root >= v_draw_root

func _run_active_abilities(day_state: Dictionary, strategy: SimStrategyScript, rng: RandomNumberGenerator, end_of_day_phase: bool = false) -> bool:
	# Executes one helpful active ability if available; returns true if state changed.
	if not strategy.use_abilities or day_state["day_over"] or day_state["house_full"] or day_state["trouble"] >= GameConstants.MAX_NOISE:
		return false

	var cats_inside: Array[Cat] = day_state["cats_inside"]
	var cats_outside: Array[Cat] = day_state["cats_outside"]
	var tower_size: int = day_state["tower_size"]
	var trouble: int = day_state["trouble"]
	var stars: int = _calc_stars(cats_inside)
	var tower_full_or_done: bool = end_of_day_phase or cats_inside.size() >= tower_size or (day_state["next_cat"] == null and cats_outside.is_empty())

	# Already won — stop using abilities immediately!
	if stars >= GameConstants.STARS_TO_WIN:
		return false

	# 1. Kirby Cat & CopyCat:
	#    - CopyCat copies active/passive abilities & noise (keeps its own 3 Pop / $0 Cash / non-star)
	#    - Kirby Cat copies full stats & ability (while staying a ★ Star Cat)
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.COPY_CAT and c.has_active_ability() and c.has_method("copy_from"):
			if c is CopyCatScript:
				var best_cc_target: Cat = null
				var best_cc_score: float = -9999.0
				var cc_urgent: bool = false
				var stars_out_cc: int = _calc_stars(cats_outside)
				var has_space_cc: bool = cats_inside.size() < tower_size
				var has_noisy_cc := false
				var active_noise_cc := 0
				var dj_rave_synergy_cc := 0.0
				for x in cats_inside:
					if x.trouble > 0 and not x.silenced:
						has_noisy_cc = true
						active_noise_cc += x.trouble
					if x.ability_type == Cat.AbilityType.SCORE_CASH:
						dj_rave_synergy_cc += 2.8
					elif x.get_effective_cat().name == "Rave Cat":
						dj_rave_synergy_cc += 2.0
				var spent_active_cc := 0
				for x in cats_inside:
					if x.can_be_refreshed() and x.ability_used:
						spent_active_cc += 1
				for cand in cats_inside:
					if not c.can_copy_target(cand):
						continue
					var sc_cc := 0.0
					var urg := false
					if cand.trouble < 0:
						if trouble >= 2:
							sc_cc = 215.0
							urg = true
						elif trouble >= 1:
							sc_cc = 42.0
						else:
							sc_cc = 14.0
					elif cand.ability_type == Cat.AbilityType.NONE and cand.trouble > 0:
						# Copying +1 Noise is only useful if safe and feeding DJ/Rave cats
						if trouble + cand.trouble >= GameConstants.MAX_NOISE:
							sc_cc = -500.0
						elif dj_rave_synergy_cc > 0.0 and trouble == 0:
							sc_cc = 18.0 + dj_rave_synergy_cc * 10.0
						else:
							sc_cc = -20.0
					match cand.ability_type:
						Cat.AbilityType.SILENCE_CATS:
							if has_noisy_cc and trouble >= 2:
								sc_cc = 220.0
								urg = true
							elif has_noisy_cc:
								sc_cc = 40.0
						Cat.AbilityType.BOOT:
							if has_noisy_cc and trouble >= 2:
								sc_cc = 200.0
								urg = true
							elif not has_space_cc and stars_out_cc > 0 and not end_of_day_phase:
								sc_cc = 110.0
								urg = true
							elif has_noisy_cc:
								sc_cc = 35.0
						Cat.AbilityType.STAR_SWAP:
							if stars_out_cc > 0:
								sc_cc = 170.0
								urg = true
						Cat.AbilityType.FETCH:
							if has_space_cc and not cats_outside.is_empty():
								sc_cc = 160.0 if stars_out_cc > 0 else 85.0
								urg = true
						Cat.AbilityType.SUMMON_POKEMON:
							if has_space_cc and (trouble < 2 or (1.0 / 6.0) <= strategy.max_bust_risk):
								sc_cc = 105.0
								urg = true
						Cat.AbilityType.REFRESH_CATS:
							if spent_active_cc >= 2:
								sc_cc = 125.0
								urg = true
							elif spent_active_cc >= 1:
								sc_cc = 60.0
						Cat.AbilityType.SCORE_CAT:
							var max_cat_v = 0.0
							for x in cats_inside:
								max_cat_v = maxf(max_cat_v, float(x.get_popularity(cats_inside, tower_size)) + float(x.get_cash(cats_inside)) * 1.4)
							sc_cc = 30.0 + max_cat_v * 12.0
						Cat.AbilityType.BUFF_CAT:
							sc_cc = 58.0
						Cat.AbilityType.REMOVE_CAT:
							sc_cc = 48.0
						Cat.AbilityType.PEEK:
							if has_space_cc and day_state["next_cat"] == null and not cats_outside.is_empty():
								sc_cc = 55.0 if trouble >= 1 else 30.0
								if trouble >= 2:
									urg = true
						Cat.AbilityType.SCORE_NEXT_CAT:
							if has_space_cc and (trouble < 2 or _calc_noisy_outside(cats_outside) == 0):
								sc_cc = 52.0
								urg = true
						Cat.AbilityType.SCORE_AND_RETURN:
							if has_noisy_cc and trouble >= 2:
								sc_cc = 195.0
								urg = true
							elif cats_outside.is_empty() and day_state["next_cat"] == null:
								sc_cc = 115.0
								urg = true
							else:
								var max_sr_v = 0.0
								for x in cats_inside:
									if x != c and not x.star:
										var xv = float(x.get_popularity(cats_inside, tower_size)) + float(x.get_cash(cats_inside)) * 1.4
										if x.get_effective_cat().name == "DBZ Cat":
											xv += 6.5
										max_sr_v = maxf(max_sr_v, xv)
								sc_cc = 35.0 + max_sr_v * 11.0
								if not has_space_cc or max_sr_v >= 6.0:
									urg = true
						Cat.AbilityType.SHAKE_MARACAS:
							var has_unused_lib_cc := false
							for x in cats_inside:
								if x.ability_type == Cat.AbilityType.SILENCE_CATS and x.has_active_ability():
									has_unused_lib_cc = true
									break
							if trouble < GameConstants.MAX_NOISE - 1 or has_unused_lib_cc:
								sc_cc = 68.0 if tower_size < 17 else 22.0
						Cat.AbilityType.TELEPORT:
							if (day_state["day"] >= max_days and stars < GameConstants.STARS_TO_WIN and cats_inside.size() >= tower_size - 1) or (trouble >= 2 and stars <= 1 and cats_inside.size() <= 4):
								sc_cc = 130.0
								urg = true
							else:
								sc_cc = -50.0
						Cat.AbilityType.SCORE_CASH:
							var bonus_cash = maxi(0, cand.get_cash(cats_inside) - cand.cash)
							sc_cc = 15.0 + float(bonus_cash) * (16.0 if tower_size < 17 else 8.0)
						Cat.AbilityType.SCORE_POP:
							var bonus_pop = maxi(0, cand.get_popularity(cats_inside, tower_size) - cand.popularity)
							if cand.get_effective_cat() is CatJam:
								var cj_count = 0
								for x in cats_inside:
									if x.get_effective_cat() is CatJam:
										cj_count += 1
								bonus_pop = cj_count * 2 + 1
							elif cand.get_effective_cat().has_power_bounce() or cand.get_effective_cat().name == "DBZ Cat":
								bonus_pop = 3
							sc_cc = 14.0 + float(bonus_pop) * 11.0
						Cat.AbilityType.QUANTUM_CAT:
							var q_eff = cand.get_effective_cat()
							var q_alive = bool(q_eff.get("alive")) if ("alive" in q_eff) else true
							if q_alive:
								sc_cc = 54.0
							elif trouble < GameConstants.MAX_NOISE - 1:
								sc_cc = 60.0 if tower_size < 17 else 24.0
							else:
								sc_cc = -500.0
						Cat.AbilityType.EXTRA, Cat.AbilityType.EXTRA_2:
							var need_slots = 2 if cand.ability_type == Cat.AbilityType.EXTRA_2 else 1
							if cats_inside.size() + need_slots > tower_size:
								sc_cc = -500.0
							elif trouble < 2 or _calc_noisy_outside(cats_outside) == 0:
								sc_cc = 62.0 if need_slots == 2 else 46.0
								urg = true
						Cat.AbilityType.SET_NOISE_TWO:
							if dj_rave_synergy_cc > 0.0 and trouble <= 2:
								var added_n = clampi(Cat.BONGO_TARGET_NOISE - trouble, 0, Cat.BONGO_MAX_ENTER_NOISE)
								sc_cc = 12.0 + float(added_n) * dj_rave_synergy_cc * 9.0 if added_n > 0 else -10.0
							else:
								sc_cc = -30.0
						Cat.AbilityType.BAMBOOZLE_NOISE:
							sc_cc = -500.0 if trouble == Cat.BAMBOOZLE_TRIGGER_NOISE else -30.0
					if sc_cc > best_cc_score:
						best_cc_score = sc_cc
						best_cc_target = cand
						cc_urgent = urg
				if best_cc_target != null and best_cc_score > 10.0 and (cc_urgent or tower_full_or_done):
					c.copy_from(best_cc_target)
					if c.ability_type == Cat.AbilityType.SET_NOISE_TWO and not c.silenced:
						c.apply_bongo_enter_noise(int(day_state["trouble"]))
					elif c.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE and not c.silenced:
						c.apply_bamboozle_enter_noise(int(day_state["trouble"]))
					day_state["trouble"] = _calc_noise(cats_inside)
					if day_state["trouble"] >= GameConstants.MAX_NOISE:
						day_state["day_over"] = true
						day_state["lost_noise"] = true
						return true
					if c.ability_type == Cat.AbilityType.EXTRA:
						c.ability_used = true
						_resolve_extra_cat(1, day_state, rng)
					elif c.ability_type == Cat.AbilityType.EXTRA_2:
						c.ability_used = true
						_resolve_extra_cat(2, day_state, rng)
					return true
				continue

			var best_target: Cat = null
			var best_score: float = -9999.0
			var has_urgent_target: bool = false
			for cand in cats_inside:
				if not c.can_copy_target(cand):
					continue
				var sc = _cat_marginal_value(cand, cats_inside, tower_size)
				if cand.star and not c.star:
					sc += 180.0
					has_urgent_target = true
				elif cand.star and c.star:
					# Kirby is already a ★ Star Cat, so subtract Star weight and value only the copied stats/ability
					sc -= 80.0
				if trouble >= 2 and (cand.ability_type == Cat.AbilityType.SILENCE_CATS or cand.ability_type == Cat.AbilityType.BOOT or cand.ability_type == Cat.AbilityType.SCORE_AND_RETURN or cand.trouble < 0):
					sc += 120.0
					has_urgent_target = true
				if cand.ability_type in [Cat.AbilityType.FETCH, Cat.AbilityType.STAR_SWAP, Cat.AbilityType.BUFF_CAT, Cat.AbilityType.SUMMON_POKEMON]:
					sc += 25.0
					if c.star and cand.ability_type in [Cat.AbilityType.FETCH, Cat.AbilityType.STAR_SWAP] and _calc_stars(cats_outside) > 0:
						sc += 60.0
						has_urgent_target = true
				if trouble >= 2 and cand.trouble > 0 and cand.ability_type != Cat.AbilityType.SHAKE_MARACAS and cand.ability_type != Cat.AbilityType.SET_NOISE_TWO:
					sc -= 500.0 # Don't suicide by copying a noisy cat at 2 noise!
				if trouble == Cat.BAMBOOZLE_TRIGGER_NOISE and cand.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE:
					sc -= 500.0 # Don't suicide by copying BamboozleCat at 2 noise!
				if (cand.ability_type == Cat.AbilityType.EXTRA or cand.ability_type == Cat.AbilityType.EXTRA_2) and cats_inside.size() + (2 if cand.ability_type == Cat.AbilityType.EXTRA_2 else 1) > tower_size:
					sc -= 500.0 # Don't overflow by copying Love/Alien/King on a full tower!
				if sc > best_score:
					best_score = sc
					best_target = cand
			if best_target != null and (has_urgent_target or tower_full_or_done) and best_score > 0.5:
				c.copy_from(best_target)
				if c.ability_type == Cat.AbilityType.SET_NOISE_TWO and not c.silenced:
					c.apply_bongo_enter_noise(int(day_state["trouble"]))
				elif c.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE and not c.silenced:
					c.apply_bamboozle_enter_noise(int(day_state["trouble"]))
				day_state["trouble"] = _calc_noise(cats_inside)
				if day_state["trouble"] >= GameConstants.MAX_NOISE:
					day_state["day_over"] = true
					day_state["lost_noise"] = true
					return true
				if c.ability_type == Cat.AbilityType.EXTRA:
					c.ability_used = true
					_resolve_extra_cat(1, day_state, rng)
				elif c.ability_type == Cat.AbilityType.EXTRA_2:
					c.ability_used = true
					_resolve_extra_cat(2, day_state, rng)
				return true

	# 2. SILENCE_CATS (Librarian): silences ALL noisy/silenceable cats currently in the house at once.
	#    Only fire at 2/3 Noise when drawing an additional cat can actually cause 3/3 Noise (never waste
	#    Silence before a guaranteed-safe peeked cat, on a full tower, or when no remaining cat can bust).
	day_state["hold_board_for_noise_synergy"] = false
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.SILENCE_CATS and c.has_active_ability():
			var has_noisy: bool = false
			var rave_cnt_s: int = 0
			var dj_cnt_s: int = 0
			for other in cats_inside:
				if other.trouble > 0 and not other.silenced:
					has_noisy = true
				var oe = other.get_effective_cat()
				if oe.name == "Rave Cat":
					rave_cnt_s += 1
				elif oe is DjCat:
					dj_cnt_s += 1
			var has_unshaken_m: bool = _count_unshaken_maracas(cats_inside) > 0

			# Case A: At 1 Noise with an unshaken Maracas while still drawing (no Rave/DJ and no peeked safe cat):
			# shake Maracas first to reach 2/3 Noise so Librarian immediately silences BOTH the existing noisy cat
			# AND the shaken Maracas while keeping +$3 Cash!
			if trouble == 1 and has_unshaken_m and day_state["next_cat"] == null and _can_next_draw_bust(day_state, GameConstants.MAX_NOISE - 1) and rave_cnt_s == 0 and dj_cnt_s == 0:
				for other in cats_inside:
					if other.ability_type == Cat.AbilityType.SHAKE_MARACAS and other.has_active_ability():
						other.apply_maracas_shake()
						day_state["trouble"] = _calc_noise(cats_inside)
						return true

			# Case B: At 2/3 Noise with noisy cats inside & next draw can cause 3/3 Noise
			if has_noisy and trouble >= GameConstants.MAX_NOISE - 1 and _can_next_draw_bust(day_state):
				var should_silence: bool = (strategy.day_policy == "always_fill")
				if not should_silence:
					var stars_out_s: int = _calc_stars(cats_outside)
					if day_state["next_cat"] != null and day_state["next_cat"].star:
						stars_out_s += 1
					if stars + stars_out_s >= GameConstants.STARS_TO_WIN and stars_out_s > 0:
						should_silence = true
					else:
						# Compare keeping clean board (+2 Librarian Pop & any DJ/Rave bonus) vs paying -1 Pop/silenced cat to keep drawing
						var w_c_s: float = _compute_day_cash_weight(day_state)
						var v_keep_s: float = _eval_board_value(cats_inside, day_state, w_c_s)
						var prev_sil: Array[Cat] = []
						var newly_noisy_cnt: int = 0
						for other in cats_inside:
							if other.is_silenceable() and not other.silenced:
								if other.trouble > 0:
									newly_noisy_cnt += 1
								other.silenced = true
								prev_sil.append(other)
						var new_t_s: int = _calc_noise(cats_inside)
						var eval_pool_s: Array[Cat] = cats_outside
						if day_state["next_cat"] != null:
							eval_pool_s = cats_outside.duplicate()
							eval_pool_s.append(day_state["next_cat"])
						var ev_sil: float = _eval_draw_outlook_ev(cats_inside, eval_pool_s, new_t_s, day_state, strategy, w_c_s, false)
						ev_sil -= float(newly_noisy_cnt * Cat.LIBRARIAN_SILENCE_POP_PENALTY)
						for other in prev_sil:
							other.silenced = false
						should_silence = ev_sil > v_keep_s + 0.5
						if not should_silence:
							# We intentionally declined to silence in order to bank our clean board:
							# stop drawing cleanly instead of gambling a bust at 2/3 Noise with an unused Librarian!
							day_state["hold_board_for_noise_synergy"] = true
				if should_silence:
					_apply_librarian_silence(c, cats_inside, day_state)
					return true
			break

	# 3. BOOT (Police / Hero / Knife / Squirtle):
	#    (a) At 2+ Noise when draws remain: boot a noisy cat only if lookahead EV beats keeping the board!
	#    (b) On a full tower: lookahead EV of booting the weakest cat to open a slot and draw a replacement!
	#    (c) On clean day end with negative projected Cash: boot a negative-Cash cat if it prevents a costly I.O.U.!
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.BOOT and c.has_active_ability():
			var w_c_b: float = _compute_day_cash_weight(day_state)
			var v_keep_b: float = _eval_board_value(cats_inside, day_state, w_c_b)
			var victim: Cat = null

			# 3a. Noise relief at 2+ Noise when cats remain outside (NEVER boot noisy cats on empty deck / clean 1N!)
			if trouble >= GameConstants.MAX_NOISE - 1 and not cats_outside.is_empty():
				var stars_out_b: int = _calc_stars(cats_outside)
				var hunting_4star_b: bool = (stars + stars_out_b >= GameConstants.STARS_TO_WIN) and stars_out_b > 0
				# Only evaluate the lowest-value noisy candidate per distinct noise level (e.g. +1 vs +2 Bongo)
				var best_n1: Cat = null
				var best_n1_v: float = 99999.0
				var best_n2: Cat = null
				var best_n2_v: float = 99999.0
				for cand in cats_inside:
					if cand.trouble > 0 and not cand.silenced and not cand.star and cand != c:
						var cv: float = float(cand.get_popularity(cats_inside, tower_size)) + float(cand.get_cash(cats_inside)) * w_c_b
						if cand.trouble >= 2:
							if cv < best_n2_v:
								best_n2_v = cv
								best_n2 = cand
						else:
							if cv < best_n1_v:
								best_n1_v = cv
								best_n1 = cand
				var best_boot_ev: float = v_keep_b + (0.0 if hunting_4star_b else 0.25)
				for cand in [best_n1, best_n2]:
					if cand == null:
						continue
					var after_in: Array[Cat] = []
					for x in cats_inside:
						if x != cand:
							after_in.append(x)
					var nt: int = _calc_noise(after_in)
					var ev_b: float
					if cats_inside.size() >= tower_size:
						ev_b = _eval_boot_replace_slot_ev(cand, day_state, w_c_b)
					else:
						ev_b = _eval_draw_outlook_ev(after_in, cats_outside, nt, day_state, strategy, w_c_b, false)
					if ev_b > best_boot_ev:
						best_boot_ev = ev_b
						victim = cand

			# 3b. Full-tower lookahead slot upgrade (test only lowest-value quiet & lowest-value noisy candidates!)
			if victim == null and cats_inside.size() >= tower_size and not cats_outside.is_empty():
				var stars_out_f: int = _calc_stars(cats_outside)
				var hunting_f: bool = (stars + stars_out_f >= GameConstants.STARS_TO_WIN) and stars_out_f > 0
				var worst_q: Cat = null
				var worst_qv: float = 99999.0
				var worst_n: Cat = null
				var worst_nv: float = 99999.0
				for cand in cats_inside:
					if cand.star or cand == c or cand.has_active_ability() or cand.trouble < 0:
						continue
					var cv: float = float(cand.get_popularity(cats_inside, tower_size)) + float(cand.get_cash(cats_inside)) * w_c_b
					if cand.trouble > 0 and not cand.silenced:
						if cv < worst_nv:
							worst_nv = cv
							worst_n = cand
					else:
						if cv < worst_qv:
							worst_qv = cv
							worst_q = cand
				var best_rep_ev: float = v_keep_b + (0.1 if hunting_f else 0.5)
				for cand in [worst_q, worst_n]:
					if cand == null:
						continue
					var ev_rep: float = _eval_boot_replace_slot_ev(cand, day_state, w_c_b)
					if ev_rep > best_rep_ev:
						best_rep_ev = ev_rep
						victim = cand

			# 3c. Clean end-of-day I.O.U. avoidance: boot a negative-Cash cat if it strictly improves terminal value
			if victim == null and tower_full_or_done:
				var proj_cash_b: int = int(day_state["total_cash"])
				for x in cats_inside:
					proj_cash_b += x.get_cash(cats_inside)
				if proj_cash_b < 0:
					var best_iou_v: float = v_keep_b + 0.25
					for cand in cats_inside:
						if cand.star or cand == c:
							continue
						if cand.get_cash(cats_inside) >= 0:
							continue
						var after_iou: Array[Cat] = []
						for x in cats_inside:
							if x != cand:
								after_iou.append(x)
						var v_iou: float = _eval_board_value(after_iou, day_state, w_c_b)
						if v_iou > best_iou_v:
							best_iou_v = v_iou
							victim = cand

			if victim != null:
				victim.reset_bongo_noise()
				victim.reset_bamboozle_noise()
				cats_inside.erase(victim)
				c.ability_used = true
				day_state["trouble"] = _calc_noise(cats_inside)
				return true
			break

	# 3a. BOOT_RANDOM_ADJACENT (Hangry Cat): repeatable, boots a chosen adjacent cat (above/below), cannot boot itself
	var h_is_full: bool = cats_inside.size() >= tower_size
	var h_has_outside: bool = not cats_outside.is_empty()
	for h_idx in range(cats_inside.size()):
		var c: Cat = cats_inside[h_idx]
		if c.ability_type != Cat.AbilityType.BOOT_RANDOM_ADJACENT or not c.has_active_ability():
			continue
		var adj: Array[Cat] = Cat.get_adjacent_cats(c, cats_inside)
		if adj.is_empty():
			continue
		var w_c_h: float = _compute_day_cash_weight(day_state)
		var v_keep_h: float = _eval_board_value(cats_inside, day_state, w_c_h)
		var best_victim: Cat = null
		var best_gain: float = 0.0
		for cand in adj:
			if cand.star:
				continue
			if not end_of_day_phase and cand.has_active_ability() and cand.ability_type != Cat.AbilityType.BOOT_RANDOM_ADJACENT:
				continue
			var after_h: Array[Cat] = []
			for x in cats_inside:
				if x != cand:
					after_h.append(x)
			var nt_h: int = _calc_noise(after_h)
			var cand_val: float = float(cand.get_popularity(cats_inside, tower_size)) + float(cand.get_cash(cats_inside)) * w_c_h
			var gain: float = -9999.0
			if end_of_day_phase or not h_has_outside:
				var ev_end: float = _eval_board_value(after_h, day_state, w_c_h)
				if ev_end > v_keep_h + 0.05:
					gain = ev_end - v_keep_h
			elif h_is_full:
				var ev_full: float = _eval_boot_replace_slot_ev(cand, day_state, w_c_h)
				if ev_full > v_keep_h + 0.15:
					gain = ev_full - v_keep_h
			else:
				# 1. Pure junk noisy cat (e.g. Troublemaker) -> eat immediately while adjacent
				if cand.trouble > 0 and not cand.silenced and cand_val <= 0.5:
					gain = 20.0 - cand_val
				# 2. High noise (2/3): evaluate draw outlook after booting noisy neighbor
				elif trouble >= GameConstants.MAX_NOISE - 1 and cand.trouble > 0 and not cand.silenced:
					var ev_n: float = _eval_draw_outlook_ev(after_h, cats_outside, nt_h, day_state, strategy, w_c_h, false)
					if ev_n > v_keep_h + 0.10:
						gain = ev_n - v_keep_h
				# 3. High noise (2/3): 2-step chain through low-value neighbor to reach noisy cat 2 slots away
				elif trouble >= GameConstants.MAX_NOISE - 1 and cand_val <= 1.5 and cand.trouble >= 0:
					var cand_pos: int = cats_inside.find(cand)
					var beyond_pos: int = cand_pos - 1 if cand_pos < h_idx else cand_pos + 1
					if beyond_pos >= 0 and beyond_pos < cats_inside.size():
						var beyond: Cat = cats_inside[beyond_pos]
						if beyond.trouble > 0 and not beyond.silenced and not beyond.star:
							var after_2: Array[Cat] = []
							for x in cats_inside:
								if x != cand and x != beyond:
									after_2.append(x)
							var nt_2: int = _calc_noise(after_2)
							var ev_2: float = _eval_draw_outlook_ev(after_2, cats_outside, nt_2, day_state, strategy, w_c_h, false)
							if ev_2 > v_keep_h + 0.35:
								gain = (ev_2 - v_keep_h) * 0.85
				# 4. Immediate negative-value cat removal (e.g. negative-cash cat hurting board)
				if gain <= 0.0 and cand.trouble >= 0:
					var ev_imm: float = _eval_board_value(after_h, day_state, w_c_h)
					if ev_imm > v_keep_h + 0.05:
						gain = ev_imm - v_keep_h
				# 5. Armed top-of-tower filter: eat weak junk (like Chill Cat) that just landed on top of Hangry
				if gain <= 0.0 and h_idx == cats_inside.size() - 2 and cand == cats_inside[cats_inside.size() - 1]:
					if cand.trouble >= 0 and cand_val <= 1.25 and cats_outside.size() >= 2:
						var ev_top: float = _eval_boot_replace_slot_ev(cand, day_state, w_c_h)
						if ev_top > v_keep_h + 0.35:
							gain = ev_top - v_keep_h
			if gain > best_gain:
				best_gain = gain
				best_victim = cand
		if best_victim != null:
			best_victim.reset_bongo_noise()
			best_victim.reset_bamboozle_noise()
			cats_inside.erase(best_victim)
			day_state["trouble"] = _calc_noise(cats_inside)
			return true

	# 3b. SCORE_AND_RETURN (Bug Catcher): score another cat on the tower and send it back outside
	#     Shake Maracas proactively first if safe so we can bank its +$3 Cash and relieve its +1 Noise!
	if trouble < GameConstants.MAX_NOISE - 1:
		var has_unused_sr := false
		for sr_c in cats_inside:
			if sr_c.ability_type == Cat.AbilityType.SCORE_AND_RETURN and sr_c.has_active_ability():
				has_unused_sr = true
				break
		if has_unused_sr:
			for m in cats_inside:
				if m.ability_type == Cat.AbilityType.SHAKE_MARACAS and m.has_active_ability():
					m.apply_maracas_shake()
					day_state["trouble"] = _calc_noise(cats_inside)
					return true
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.SCORE_AND_RETURN and c.has_active_ability():
			var sr_victim = _pick_score_return_victim(c, day_state, end_of_day_phase)
			if sr_victim != null:
				_score_single_cat(sr_victim, day_state)
				sr_victim.reset_bongo_noise()
				sr_victim.reset_bamboozle_noise()
				cats_inside.erase(sr_victim)
				cats_outside.append(sr_victim)
				c.ability_used = true
				day_state["trouble"] = _calc_noise(cats_inside)
				return true

	# 4. STAR_SWAP (Trampoline): hold until 2/3 Noise (swap out a noisy cat for a Star Cat!),
	#    immediate 4★ win, or end-of-draw / full tower where swapping strictly helps.
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.STAR_SWAP and c.has_active_ability():
			var star_outside: Array[Cat] = []
			for oc in cats_outside:
				if oc.star:
					star_outside.append(oc)
			if not star_outside.is_empty():
				var any_noisy_star: bool = false
				var avg_star_val: float = 0.0
				var w_c_sw: float = _compute_day_cash_weight(day_state)
				for sc in star_outside:
					if sc.trouble > 0 and not sc.silenced:
						any_noisy_star = true
					avg_star_val += float(sc.get_popularity(cats_inside, tower_size)) + float(sc.get_cash(cats_inside)) * w_c_sw
				avg_star_val /= float(star_outside.size())

				var unused_swaps: int = 0
				for x in cats_inside:
					if x.ability_type == Cat.AbilityType.STAR_SWAP and x.has_active_ability():
						unused_swaps += 1
				var can_win_now: bool = (stars + mini(unused_swaps, star_outside.size()) >= GameConstants.STARS_TO_WIN)

				var has_noisy_inside_sw: bool = false
				for x in cats_inside:
					if not x.star and x.trouble > 0 and not x.silenced:
						has_noisy_inside_sw = true
						break

				var should_swap_now: bool = false
				var prefer_noisy_only: bool = false
				if can_win_now:
					should_swap_now = true
				elif trouble >= GameConstants.MAX_NOISE - 1 and has_noisy_inside_sw and (not cats_outside.is_empty()):
					# Prime use: at 2/3 Noise, swap a noisy cat out for a Star Cat (drops Noise AND fetches a Star!)
					should_swap_now = true
					prefer_noisy_only = true
				elif tower_full_or_done:
					if trouble >= GameConstants.MAX_NOISE - 1 and has_noisy_inside_sw:
						should_swap_now = true
						prefer_noisy_only = true
					elif (stars + star_outside.size() >= GameConstants.STARS_TO_WIN) and cats_inside.size() >= tower_size and trouble < GameConstants.MAX_NOISE - 1:
						should_swap_now = true
					elif avg_star_val > 0.25:
						# End of day: swap a 0/0 spent Trampoline (or lower-value cat) for a higher-value Star (e.g. Meowth/Alien/Ghostbuster)
						should_swap_now = true
				if not should_swap_now:
					break

				var swap_target: Cat = null
				var lowest_v: float = 99999.0
				for cand in cats_inside:
					if cand.star:
						continue
					if prefer_noisy_only and (cand.trouble <= 0 or cand.silenced):
						continue
					# If at trouble >= 2 and a noisy Star (Nyan) could enter, only swap out a noisy cat!
					if trouble >= GameConstants.MAX_NOISE - 1 and any_noisy_star and (cand.trouble <= 0 or cand.silenced):
						continue
					var v: float = _cat_marginal_value(cand, cats_inside, tower_size, day_state)
					if cand == c:
						# Spent Trampoline is just its raw stats (0/0) once this ability fires!
						v = float(cand.get_popularity(cats_inside, tower_size)) + float(cand.get_cash(cats_inside)) * w_c_sw
					elif cand.has_active_ability():
						v += 25.0
					if not prefer_noisy_only and not can_win_now and tower_full_or_done and not (stars + star_outside.size() >= GameConstants.STARS_TO_WIN):
						# On a non-winning end of day, only swap if the Star Cat strictly upgrades board score!
						if v >= avg_star_val - 0.1:
							continue
					if v < lowest_v:
						lowest_v = v
						swap_target = cand
				if swap_target != null:
					var idx = cats_inside.find(swap_target)
					var pulled: Cat = star_outside[rng.randi_range(0, star_outside.size() - 1)]
					var noise_without_target: int = 0
					for x in cats_inside:
						if x != null and x != swap_target and not x.silenced:
							noise_without_target += x.trouble
					swap_target.reset_bongo_noise()
					swap_target.reset_bamboozle_noise()
					cats_outside.erase(pulled)
					cats_outside.append(swap_target)
					cats_inside[idx] = pulled
					pulled.on_enter()
					if pulled.ability_type == Cat.AbilityType.SET_NOISE_TWO and not pulled.silenced:
						pulled.apply_bongo_enter_noise(noise_without_target)
					elif pulled.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE and not pulled.silenced:
						pulled.apply_bamboozle_enter_noise(noise_without_target)
					c.ability_used = true
					day_state["trouble"] = _calc_noise(cats_inside)
					if day_state["trouble"] >= GameConstants.MAX_NOISE:
						day_state["day_over"] = true
						day_state["lost_noise"] = true
					return true

	# 5. FETCH (Fisher / Laser / Cowboy / Bulbasaur): wait until 2/3 Noise, immediate 4★ win,
	#    or until remaining Fetch (+ Barista refresh) charges can deterministically fill every remaining slot!
	var slots_left_f: int = tower_size - cats_inside.size()
	if slots_left_f > 0 and not cats_outside.is_empty():
		var f_unused: int = 0
		var f_total: int = 0
		var b_unused_f: int = 0
		for x in cats_inside:
			if x.ability_type == Cat.AbilityType.FETCH:
				f_total += 1
				if x.has_active_ability():
					f_unused += 1
			elif x.ability_type == Cat.AbilityType.REFRESH_CATS and x.has_active_ability():
				b_unused_f += 1
		if f_unused > 0:
			var fetch_capacity: int = f_unused + b_unused_f * f_total
			var rem_to_fill: int = mini(slots_left_f, cats_outside.size())
			var safe_stars_out: int = 0
			var has_chain_piece_out: bool = false
			for oc in cats_outside:
				if oc.star and trouble + oc.get_enter_noise_delta(trouble) < GameConstants.MAX_NOISE:
					safe_stars_out += 1
				if b_unused_f > 0 and (oc.ability_type == Cat.AbilityType.FETCH or oc.ability_type == Cat.AbilityType.REFRESH_CATS):
					if trouble + oc.get_enter_noise_delta(trouble) < GameConstants.MAX_NOISE:
						var next_cap: int = (f_unused - 1) + (b_unused_f + (1 if oc.ability_type == Cat.AbilityType.REFRESH_CATS else 0)) * (f_total + (1 if oc.ability_type == Cat.AbilityType.FETCH else 0)) + (1 if oc.ability_type == Cat.AbilityType.FETCH else 0)
						if next_cap >= mini(slots_left_f - 1, cats_outside.size() - 1):
							has_chain_piece_out = true

			var can_win_by_fetch: bool = safe_stars_out > 0 and (stars + mini(fetch_capacity, mini(slots_left_f, safe_stars_out)) >= GameConstants.STARS_TO_WIN)
			var can_fill_all_slots: bool = fetch_capacity >= rem_to_fill
			var should_fetch_now: bool = (
				can_win_by_fetch
				or trouble >= GameConstants.MAX_NOISE - 1
				or can_fill_all_slots
				or has_chain_piece_out
				or end_of_day_phase
			)

			if should_fetch_now:
				var proj_cash_f: int = int(day_state["total_cash"])
				for x in cats_inside:
					proj_cash_f += x.get_cash(cats_inside)
				var noisy_out_f: int = _calc_noisy_outside(cats_outside, trouble)
				var need_noise_rescue: bool = (trouble >= GameConstants.MAX_NOISE - 1) and (slots_left_f >= 2) and (not can_fill_all_slots) and (noisy_out_f > 0)
				for c in cats_inside:
					if c.ability_type == Cat.AbilityType.FETCH and c.has_active_ability():
						var best_fetch: Cat = null
						var best_sc: float = -99999.0
						for oc in cats_outside:
							if trouble + oc.get_enter_noise_delta(trouble) >= GameConstants.MAX_NOISE:
								continue
							if oc.is_quantum() and trouble >= GameConstants.MAX_NOISE - 1:
								continue
							if (oc.ability_type == Cat.AbilityType.EXTRA or oc.ability_type == Cat.AbilityType.EXTRA_2):
								var extra_n = 2 if oc.ability_type == Cat.AbilityType.EXTRA_2 else 1
								if cats_inside.size() + 1 + extra_n > tower_size:
									continue
							var sc: float = _cat_marginal_value(oc, cats_inside, tower_size, day_state)
							if can_win_by_fetch and oc.star:
								sc += 300.0
							if need_noise_rescue and oc.trouble < 0 and not oc.silenced:
								sc += 65.0
							elif need_noise_rescue and oc.ability_type in [Cat.AbilityType.SILENCE_CATS, Cat.AbilityType.BOOT, Cat.AbilityType.SCORE_AND_RETURN]:
								sc += 35.0
							if has_chain_piece_out and not can_fill_all_slots and (oc.ability_type == Cat.AbilityType.FETCH or oc.ability_type == Cat.AbilityType.REFRESH_CATS):
								sc += 40.0
							# Avoid pulling a negative-Cash cat that creates a new I.O.U. unless winning 4★
							if not (can_win_by_fetch and oc.star) and proj_cash_f >= 0 and proj_cash_f + oc.get_cash(cats_inside) < 0:
								sc -= 6.0
							if sc > best_sc:
								best_sc = sc
								best_fetch = oc
						if best_fetch != null:
							cats_outside.erase(best_fetch)
							day_state["next_cat"] = best_fetch
							c.ability_used = true
							_admit_next_cat(day_state, rng, false)
							return true
						break

	# 6. PEEK (Sus / Spy / Cat-Al-Gaib): save Peek for high-leverage moments (2/3 Noise, tight Star hunts,
	#    overflow avoidance, or last tower slot) rather than burning it immediately at 0 Noise.
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.PEEK and c.has_active_ability():
			if day_state["next_cat"] == null and not cats_outside.is_empty() and cats_inside.size() < tower_size:
				var slots_left: int = tower_size - cats_inside.size()
				var stars_out: int = _calc_stars(cats_outside)
				var noisy_out: int = _calc_noisy_outside(cats_outside, trouble)
				var stars_needed: int = maxi(0, GameConstants.STARS_TO_WIN - stars)
				var hunting_stars: bool = (stars + stars_out >= GameConstants.STARS_TO_WIN) and stars_out > 0
				var deck_exceeds_tower: bool = cats_inside.size() + cats_outside.size() > tower_size
				var has_overflow_risk_outside: bool = false
				if slots_left <= 2 and cats_outside.size() >= 2:
					for oc in cats_outside:
						if (oc.ability_type == Cat.AbilityType.EXTRA and slots_left < 2) or (oc.ability_type == Cat.AbilityType.EXTRA_2 and slots_left < 3):
							has_overflow_risk_outside = true
							break

				var should_peek_now: bool = false
				if trouble >= GameConstants.MAX_NOISE - 1 and noisy_out > 0:
					# Prime use: at 2/3 Noise, Peek gives a 100% bust-proof draw + kicks noisy cats out of the queue!
					should_peek_now = true
				elif hunting_stars and deck_exceeds_tower and slots_left <= maxi(3, stars_needed):
					# Hunting final Star(s) on a tight tower: kick non-star filler!
					should_peek_now = true
				elif has_overflow_risk_outside:
					# Dodge Love / King / Alien overflow on a nearly-full tower!
					should_peek_now = true
				elif slots_left <= 1 and cats_outside.size() >= 2:
					# Last tower slot: dodge weak starter filler!
					should_peek_now = true
				elif end_of_day_phase and trouble >= GameConstants.MAX_NOISE - 1:
					# Stopped at 2/3 Noise: spend saved Peeks to safely push further!
					should_peek_now = true
				if not should_peek_now:
					break

				var peeked = _pick_random_cat(cats_outside, rng)
				c.ability_used = true
				var would_bust = (trouble + peeked.get_enter_noise_delta(trouble) >= GameConstants.MAX_NOISE) or (peeked.is_quantum() and not peeked.silenced and trouble + 1 >= GameConstants.MAX_NOISE)
				var would_overflow = false
				if peeked.ability_type == Cat.AbilityType.EXTRA and cats_inside.size() + 2 > tower_size:
					would_overflow = true
				elif peeked.ability_type == Cat.AbilityType.EXTRA_2 and cats_inside.size() + 3 > tower_size:
					would_overflow = true
				var bad_roomba = trouble >= 1 and peeked.get_enter_noise_delta(trouble) > 0 and peeked.cost == 0 and cats_inside.size() + 2 < tower_size
				var star_hunt_filler = hunting_stars and not peeked.star and peeked.trouble >= 0 and cats_outside.size() >= stars_needed and (peeked.cost == 0 or slots_left <= stars_needed)
				var last_slot_filler = slots_left <= 1 and not peeked.star and peeked.cost == 0 and peeked.trouble >= 0 and cats_outside.size() >= 1
				if would_bust or would_overflow or bad_roomba or star_hunt_filler or last_slot_filler:
					return true
				day_state["next_cat"] = peeked
				return true

	# 7. BUFF_CAT (Witch): hold while drawing safely (< 2 Noise) to wait for our best carry, then fire before
	#    any risky draw or at end of day (permanent Pop persists on bust!). Stack buffs onto one carry for
	#    Photographer / Bug Catcher, avoid TNR-removable starters and KirbyCat.
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.BUFF_CAT and c.has_active_ability():
			var can_wait_safely: bool = (not tower_full_or_done) and (trouble < GameConstants.MAX_NOISE - 1) and (not cats_outside.is_empty())
			if can_wait_safely:
				break
			var has_multiplier_in_deck: bool = false
			var has_tnr_in_deck: bool = false
			var deck_check: Array = day_state["deck"] if (day_state.has("deck") and day_state["deck"] is Array) else []
			if not deck_check.is_empty():
				for dc in deck_check:
					if dc is Cat:
						if dc.ability_type in [Cat.AbilityType.SCORE_CAT, Cat.AbilityType.SCORE_AND_RETURN]:
							has_multiplier_in_deck = true
						elif dc.ability_type == Cat.AbilityType.REMOVE_CAT:
							has_tnr_in_deck = true
			else:
				for dc in cats_inside:
					if dc.ability_type in [Cat.AbilityType.SCORE_CAT, Cat.AbilityType.SCORE_AND_RETURN]:
						has_multiplier_in_deck = true
					elif dc.ability_type == Cat.AbilityType.REMOVE_CAT:
						has_tnr_in_deck = true
				for dc in cats_outside:
					if dc.ability_type in [Cat.AbilityType.SCORE_CAT, Cat.AbilityType.SCORE_AND_RETURN]:
						has_multiplier_in_deck = true
					elif dc.ability_type == Cat.AbilityType.REMOVE_CAT:
						has_tnr_in_deck = true

			var best_buff: Cat = null
			var best_bscore: float = -9999.0
			for cand in cats_inside:
				var bs: float = 0.0
				var is_noisy_type: bool = (cand.trouble > 0) or (cand.ability_type in [Cat.AbilityType.SET_NOISE_TWO, Cat.AbilityType.BAMBOOZLE_NOISE])
				if not is_noisy_type:
					bs += 16.0
				if not cand.star:
					bs += 6.0
				if cand.trouble < 0:
					bs += 5.0 # Quiet / Headphone cats are fetched at 2 Noise and never booted!
				elif cand.cash > 0:
					bs += 3.0
				elif cand.cash < 0:
					bs -= 2.0 # Slight preference against -Cash cats that might be booted to dodge an I.O.U.
				if cand.get_effective_cat().name == "DBZ Cat":
					bs += 8.0 # DBZ Cat is already our top Pop carry & prime Photographer/BugCatcher target!
				if has_tnr_in_deck and cand.cost == 0 and not is_noisy_type:
					bs -= 14.0 # Don't invest permanent buffs into a Chill/Fat starter that TNRCat will delete!
				if has_multiplier_in_deck and not is_noisy_type and not (cand is KirbyCat):
					# Stack ALL Witch buffs onto ONE designated carry so Photographer / Bug Catcher multiplies every buff!
					# Strongly favor Cash-producing carries (e.g. Fortune Cat 0/$3, Donut 4/$2) so each snap pays Pop AND Cash!
					bs += float(cand.popularity) * 3.5 + float(maxi(0, cand.cash)) * 3.8
					if cand.cost > 0:
						bs += 2.0
				if cand is KirbyCat:
					bs -= 12.0 # Kirby overwrites its own stats when copying!
				if bs > best_bscore:
					best_bscore = bs
					best_buff = cand
			if best_buff != null:
				best_buff.popularity += 1
				c.ability_used = true
				return true

	# 7a. VAMPIRE_BITE (Vampire Cat): wait until safe draw window ends, then drain highest-pop plain cat into a -1 pop Vampire Spawn
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.VAMPIRE_BITE and c.has_active_ability():
			if not tower_full_or_done and trouble < GameConstants.MAX_NOISE - 1 and not cats_outside.is_empty():
				break
			var best_vamp_target: Cat = null
			var best_vscore: float = -9999.0
			for cand in cats_inside:
				if not Cat.is_vampire_target(c, cand):
					continue
				if cand.star or cand.ability_type != Cat.AbilityType.NONE:
					continue
				var eff_t = cand.get_effective_cat()
				if eff_t.name in ["Rave Cat", "Popcorn Cat", "Stretch Cat", "Clown Cat", "CatJam", "DJ Cat", "Super Saiyan Cat", "DBZ Cat", "Stonk Cat", "Fortune Cat", "Thief Cat", "Pirate Cat", "Quiet Cat", "Headphone Cat"]:
					continue
				var vs: float = 10.0 + float(maxi(0, cand.popularity)) * 5.0 + (4.0 if cand.cost == 0 else 0.0)
				if vs > best_vscore:
					best_vscore = vs
					best_vamp_target = cand
			if best_vamp_target != null:
				c.popularity += maxi(0, best_vamp_target.popularity)
				var spawn: Cat = VampireCat.make_spawn_from(best_vamp_target)
				var ti: int = cats_inside.find(best_vamp_target)
				if ti != -1:
					cats_inside[ti] = spawn
				if day_state.has("deck") and day_state["deck"] is Array:
					var di: int = day_state["deck"].find(best_vamp_target)
					if di != -1:
						day_state["deck"][di] = spawn
				c.ability_used = true
				return true

	# 7b. SHAKE_MARACAS (Maracas Cat): once done drawing, safely shake before Photographer so +$3 and Rave/DJ synergy score!
	if tower_full_or_done and trouble < GameConstants.MAX_NOISE - 1:
		for c in cats_inside:
			if c.ability_type == Cat.AbilityType.SHAKE_MARACAS and c.has_active_ability():
				c.apply_maracas_shake()
				day_state["trouble"] = _calc_noise(cats_inside)
				return true

	# 7c. GAMBLE (Gambler Cat): Roll-First d6 (once/day, refreshable by Coffee):
	# 1 Auto-boot highest Pop+Cash cat today · 2 Gambler +1 Noise today · 3 +1 Pop perm (Pop>0) ·
	# 4 +$1 Cash perm (Cash>0) · 5 +$2 Cash perm (Cash>0) · 6 Double Cash perm (Cash>0)
	if tower_full_or_done and trouble < GameConstants.MAX_NOISE - 1 and stars < GameConstants.STARS_TO_WIN:
		var day_now_g: int = int(day_state.get("day", 1))
		for c in cats_inside:
			if c.ability_type != Cat.AbilityType.GAMBLE or not c.has_active_ability():
				continue
			if cats_inside.size() < 2 or day_now_g >= max_days:
				continue
			var cash_targets: Array[Cat] = []
			var pop_targets: Array[Cat] = []
			for x in cats_inside:
				if x != c:
					if x.cash > 0:
						cash_targets.append(x)
					if x.popularity > 0:
						pop_targets.append(x)
			if cash_targets.is_empty() and pop_targets.is_empty():
				continue
			var d: int = rng.randi_range(1, Cat.GAMBLE_DIE_SIDES)
			c.ability_used = true
			if d == Cat.GAMBLE_BOOT_ROLL:
				var tied: Array[Cat] = Cat.pick_highest_pop_cash_cats(cats_inside, tower_size)
				if not tied.is_empty():
					var victim_b: Cat = tied[rng.randi_range(0, tied.size() - 1)]
					victim_b.reset_bongo_noise()
					victim_b.reset_bamboozle_noise()
					victim_b.reset_gamble_2d6_effects()
					cats_inside.erase(victim_b)
			elif d == Cat.GAMBLE_NOISE_ROLL:
				c.apply_gamble_noise()
			elif d == Cat.GAMBLE_POP_1_ROLL:
				if not pop_targets.is_empty():
					var best_pt: Cat = null
					var best_ps: float = -9999.0
					for cand in pop_targets:
						var ps: float = float(cand.popularity)
						if cand.is_dbz_cat():
							ps += 25.0
						elif cand.name == "Chill Cat":
							ps -= 20.0
						elif cand.star:
							ps += 10.0
						elif cand.trouble > 0:
							ps -= 5.0
						if ps > best_ps:
							best_ps = ps
							best_pt = cand
					if best_pt != null:
						c.apply_gamble_buff_to_target(best_pt, d)
			elif d == Cat.GAMBLE_CASH_1_ROLL or d == Cat.GAMBLE_CASH_2_ROLL:
				if not cash_targets.is_empty():
					var best_ct: Cat = null
					var best_cs: float = -9999.0
					for cand in cash_targets:
						var cs: float = float(cand.cash) * 2.5
						if cand.cash >= 16:
							cs -= 30.0
						if cand.trouble > 0:
							cs -= 4.0
						if cs > best_cs:
							best_cs = cs
							best_ct = cand
					if best_ct != null:
						c.apply_gamble_buff_to_target(best_ct, d)
			else:
				if not cash_targets.is_empty():
					var best_x2: Cat = null
					var best_x2_c: int = -1
					for cand in cash_targets:
						if cand.cash > best_x2_c:
							best_x2_c = cand.cash
							best_x2 = cand
					if best_x2 != null:
						c.apply_gamble_buff_to_target(best_x2, d)
			day_state["trouble"] = _calc_noise(cats_inside)
			return true

	# 7d. GAMBLE_2D6 (2d6 GamblerCat): untargeted repeatable 2d6 (costs $0, $1, $2... banked cash today)
	if tower_full_or_done and stars < GameConstants.STARS_TO_WIN:
		var banked_cash_g2: int = int(day_state["total_cash"])
		var upg_cost_g2: int = get_tower_upgrade_cost(tower_size)
		var pending_pop_g2: int = 0
		var pending_cash_g2: int = 0
		for x in cats_inside:
			pending_pop_g2 += x.get_popularity(cats_inside, tower_size)
			pending_cash_g2 += x.get_cash(cats_inside)
		for c in cats_inside:
			if c.ability_type != Cat.AbilityType.GAMBLE_2D6 or c.silenced:
				continue
			var roll_cost: int = c.get_gamble_2d6_next_cost()
			if roll_cost > banked_cash_g2 or roll_cost > 2:
				continue
			var should_roll: bool = false
			if roll_cost == 0:
				if trouble <= 1:
					should_roll = true
				elif trouble == 2 and pending_pop_g2 < 10 and pending_cash_g2 < 5:
					should_roll = true
			elif roll_cost >= 1:
				if trouble <= 1 and (banked_cash_g2 - roll_cost >= upg_cost_g2 or (roll_cost == 1 and tower_size >= 11) or (roll_cost == 2 and tower_size >= 14) or banked_cash_g2 >= 22):
					should_roll = true
			if should_roll:
				if roll_cost > 0:
					day_state["total_cash"] = banked_cash_g2 - roll_cost
				var g2_res: Dictionary = c.apply_gamble_2d6_roll(rng.randi_range(1, Cat.GAMBLE_DIE_SIDES), rng.randi_range(1, Cat.GAMBLE_DIE_SIDES))
				if bool(g2_res.get("refresh_others", false)):
					for other in cats_inside:
						if other != c and other.ability_type != Cat.AbilityType.GAMBLE_2D6 and other.can_be_refreshed():
							other.ability_used = false
				day_state["trouble"] = _calc_noise(cats_inside)
				if int(day_state["trouble"]) >= GameConstants.MAX_NOISE:
					day_state["lost_noise"] = true
					day_state["day_over"] = true
				return true

	# 8. SCORE_CAT (Photographer): snap the highest-value cat once done drawing, balancing Cash (IOU & tower growth) vs Pop
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.SCORE_CAT and c.has_active_ability():
			if tower_full_or_done:
				var projected_cash: int = day_state["total_cash"]
				for x in cats_inside:
					projected_cash += x.get_cash(cats_inside)
				var need_cash_for_iou: bool = projected_cash < 0
				var want_tower_cash: bool = tower_size < 17 and projected_cash < 20
				var cash_weight: float = 4.0 if need_cash_for_iou else (1.5 if want_tower_cash else 0.15)
				var pop_weight: float = 0.2 if need_cash_for_iou else 1.0
				var best_snap: Cat = null
				var best_snap_v: float = -9999.0
				for cand in cats_inside:
					var p = cand.get_popularity(cats_inside, tower_size)
					var ca = cand.get_cash(cats_inside)
					var v = float(p) * pop_weight + float(ca) * cash_weight
					if p < 0 and not want_tower_cash and not need_cash_for_iou:
						v -= 50.0 # Never spam negative-Pop snaps (e.g. Stonk) once tower is already large
					if v > best_snap_v:
						best_snap_v = v
						best_snap = cand
				if best_snap != null and best_snap_v > 0.0:
					_score_single_cat(best_snap, day_state)
					c.ability_used = true
					return true

	# 9. SCORE_NEXT_CAT (Bug Catcher): use when safe & room on tower
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.SCORE_NEXT_CAT and c.has_active_ability():
			var has_next = day_state["next_cat"] != null or not cats_outside.is_empty()
			if has_next and cats_inside.size() < tower_size:
				var safe_next = trouble < 2 or _calc_noisy_outside(cats_outside, trouble) == 0 or strategy.day_policy == "always_fill"
				if not safe_next and day_state["next_cat"] != null and day_state["next_cat"].get_enter_noise_delta(trouble) <= 0:
					safe_next = true
				if safe_next:
					c.ability_used = true
					_admit_next_cat(day_state, rng, true)
					return true

	# 10. SUMMON_POKEMON (PokeMaster): summon whenever a slot is free and safe (Charmander has 1/6 chance of +1 Noise)
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.SUMMON_POKEMON and c.has_active_ability():
			if cats_inside.size() < tower_size and (trouble < 2 or strategy.day_policy == "always_fill" or (strategy.day_policy == "risk_threshold" and (1.0 / 6.0) <= strategy.max_bust_risk)):
				var pid = POKEMON_POOL[rng.randi_range(0, POKEMON_POOL.size() - 1)]
				var poke = instantiate_cat(pid, rng)
				c.ability_used = true
				if poke != null:
					poke.on_enter()
					cats_inside.append(poke)
					day_state["trouble"] = _calc_noise(cats_inside)
					if day_state["trouble"] >= GameConstants.MAX_NOISE:
						day_state["day_over"] = true
						day_state["lost_noise"] = true
				return true

	# 10b. REMOVE_CAT (TNRCat): permanently remove weak quiet starters / obsolete econ (or clutter at 4★) before Barista refreshes
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.REMOVE_CAT and c.has_active_ability():
			var pick_rm := _find_best_tnr_target(c, day_state, end_of_day_phase)
			if not pick_rm.is_empty():
				var victim_rm: Cat = pick_rm["target"]
				victim_rm.reset_bongo_noise()
				victim_rm.reset_bamboozle_noise()
				cats_inside.erase(victim_rm)
				if day_state.has("deck") and day_state["deck"] is Array:
					day_state["deck"].erase(victim_rm)
				c.ability_used = true
				day_state["trouble"] = _calc_noise(cats_inside)
				return true

	# 11. REFRESH_CATS (Barista): wait as late as safely possible to hit the maximum number of targets!
	#     Exceptions to fire mid-draw: (a) unlocks immediate 4★ win, (b) unlocks deterministic full-tower Fetch fill,
	#     (c) at 2/3 Noise unlocks a spent defensive/safe-draw ability, or (d) zero refreshable cats remain outside
	#     and no unspent refreshables are waiting inside.
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.REFRESH_CATS and c.has_active_ability():
			var spent_count: int = 0
			var unspent_refreshable_in: int = 0
			var spent_fetches_b: int = 0
			var unused_fetches_b: int = 0
			var total_fetches_b: int = 0
			var other_baristas_b: int = 0
			var has_spent_defense: bool = false
			var has_spent_star_win_tool: bool = false
			var stars_out_bar: int = _calc_stars(cats_outside)
			var slots_left_bar: int = tower_size - cats_inside.size()
			var has_safe_out_bar: bool = false
			for oc in cats_outside:
				if trouble + oc.get_enter_noise_delta(trouble) < GameConstants.MAX_NOISE:
					has_safe_out_bar = true
					break

			for other in cats_inside:
				if other == c:
					continue
				if other.ability_type == Cat.AbilityType.REFRESH_CATS and other.has_active_ability():
					other_baristas_b += 1
				if other.ability_type == Cat.AbilityType.FETCH:
					total_fetches_b += 1
					if other.ability_used:
						spent_fetches_b += 1
					elif other.has_active_ability():
						unused_fetches_b += 1
				if other.can_be_refreshed():
					if other.has_gamble_2d6_spent_rolls():
						spent_count += 1
					elif other.ability_used:
						var tmp = other.ability_used
						other.ability_used = false
						if other.has_active_ability():
							spent_count += 1
							if other.ability_type in [Cat.AbilityType.SILENCE_CATS, Cat.AbilityType.BOOT, Cat.AbilityType.SCORE_AND_RETURN, Cat.AbilityType.PEEK]:
								has_spent_defense = true
							elif other.ability_type == Cat.AbilityType.STAR_SWAP and stars_out_bar > 0:
								has_spent_defense = true
								has_spent_star_win_tool = true
							elif other.ability_type == Cat.AbilityType.FETCH and has_safe_out_bar and slots_left_bar > 0:
								has_spent_defense = true
								if stars_out_bar > 0:
									has_spent_star_win_tool = true
						other.ability_used = tmp
					elif other.has_active_ability():
						unspent_refreshable_in += 1

			if spent_count <= 0:
				continue

			var refreshable_out: int = 0
			for oc in cats_outside:
				if oc.can_be_refreshed() and oc.has_active_ability():
					refreshable_out += 1

			var should_refresh: bool = false
			if tower_full_or_done:
				should_refresh = true
			elif has_spent_star_win_tool and (stars + stars_out_bar >= GameConstants.STARS_TO_WIN) and (stars + mini(spent_count, stars_out_bar) >= GameConstants.STARS_TO_WIN):
				# Immediate 4★ win chain!
				should_refresh = true
			elif spent_fetches_b > 0 and unused_fetches_b == 0 and slots_left_bar > 0 and not cats_outside.is_empty():
				# Many Baristas + Fishing Cats: refresh when refreshed Fetches fill every remaining open slot!
				var post_fetch_cap: int = total_fetches_b + other_baristas_b * total_fetches_b
				if post_fetch_cap >= mini(slots_left_bar, cats_outside.size()):
					should_refresh = true
			elif trouble >= GameConstants.MAX_NOISE - 1 and has_spent_defense and _calc_noisy_outside(cats_outside, trouble) > 0 and not cats_outside.is_empty():
				# At 2/3 Noise with no unused defense left: refresh spent defense to keep drawing safely!
				should_refresh = true
			elif refreshable_out == 0 and unspent_refreshable_in == 0:
				# No more refreshable cats exist outside and every refreshable cat inside is already spent!
				should_refresh = true

			if should_refresh:
				for other in cats_inside:
					if other.can_be_refreshed():
						other.ability_used = false
						if other.has_gamble_2d6_spent_rolls():
							other.reset_gamble_2d6_cost()
				c.ability_used = true
				return true
			break

	# 12. TELEPORT (Wizard / Vulcan): EV-driven day retry!
	#     Evaluates exact expected value of resetting to 0 Noise vs keeping/continuing the current board,
	#     factoring in DBZ/Love/King/Alien re-entry synergies, Boot/Librarian permanently removed/silenced noise,
	#     pre-teleport value extraction (Photographer/Silence/Boot/Barista), and 4★ hypergeometric win odds!
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.TELEPORT and c.has_active_ability():
			var risky_mid_draw: bool = (not end_of_day_phase) and trouble >= GameConstants.MAX_NOISE - 1 and _calc_noisy_outside(cats_outside, trouble) > 0 and cats_inside.size() < tower_size
			if not end_of_day_phase and not risky_mid_draw:
				break

			var w_c_tp: float = _compute_day_cash_weight(day_state)
			# Baseline EV if we do NOT teleport right now
			var ev_stay: float
			if end_of_day_phase:
				ev_stay = _eval_board_value(cats_inside, day_state, w_c_tp)
			else:
				ev_stay = _eval_draw_outlook_ev(cats_inside, cats_outside, trouble, day_state, strategy, w_c_tp, false)

			# Simulate pre-teleport Silence / Boot (which persist across Teleport!) when computing retry pool
			var pre_silence_cat: Cat = null
			var pre_boot_cat: Cat = null
			var pre_boot_victim: Cat = null
			var pre_photo_cat: Cat = null
			var pre_barista_cat: Cat = null
			var has_unsilenced_noisy_in: bool = false
			for x in cats_inside:
				if x.trouble > 0 and not x.silenced:
					has_unsilenced_noisy_in = true
				if pre_silence_cat == null and x.ability_type == Cat.AbilityType.SILENCE_CATS and x.has_active_ability():
					pre_silence_cat = x
				if pre_boot_cat == null and x.ability_type == Cat.AbilityType.BOOT and x.has_active_ability():
					pre_boot_cat = x
				if pre_photo_cat == null and x.ability_type == Cat.AbilityType.SCORE_CAT and x.has_active_ability():
					pre_photo_cat = x
				if pre_barista_cat == null and x.ability_type == Cat.AbilityType.REFRESH_CATS and x.has_active_ability():
					pre_barista_cat = x

			if pre_boot_cat != null and pre_silence_cat == null and has_unsilenced_noisy_in:
				var worst_nv_tp: float = 99999.0
				for cand in cats_inside:
					if cand.trouble > 0 and not cand.silenced and not cand.star and cand != pre_boot_cat:
						var nv: float = float(cand.get_popularity(cats_inside, tower_size)) + float(cand.get_cash(cats_inside)) * w_c_tp
						if nv < worst_nv_tp:
							worst_nv_tp = nv
							pre_boot_victim = cand

			# Build projected post-teleport pool (temporarily marking c used & pre-silenced cats silenced)
			var post_pool: Array[Cat] = []
			for oc in cats_outside:
				post_pool.append(oc)
			var temp_silenced: Array[Cat] = []
			for ic in cats_inside:
				if ic == pre_boot_victim:
					continue
				if pre_silence_cat != null and has_unsilenced_noisy_in and ic.is_silenceable() and not ic.silenced:
					ic.silenced = true
					temp_silenced.append(ic)
				post_pool.append(ic)

			c.ability_used = true
			var ev_retry: float = _eval_draw_outlook_ev([] as Array[Cat], post_pool, 0, day_state, strategy, w_c_tp, true)
			c.ability_used = false
			for ic in temp_silenced:
				ic.silenced = false

			# Check if retry is zero-bust-risk or 4★ win-hunting (lower hysteresis margin!)
			var active_noisy_post: int = 0
			var has_bamb_post: bool = false
			var stars_post: int = 0
			for pc in post_pool:
				if pc.star:
					stars_post += 1
				if pc.silenced:
					continue
				if pc.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE:
					has_bamb_post = true
				elif pc.is_quantum() or (pc.trouble > 0 and pc.ability_type != Cat.AbilityType.SET_NOISE_TWO):
					active_noisy_post += 1
			var zero_bust_retry: bool = (active_noisy_post <= 2 and not has_bamb_post)
			var hunting_stars_tp: bool = (stars_post >= GameConstants.STARS_TO_WIN and stars < GameConstants.STARS_TO_WIN)
			var margin: float = 0.05 if (zero_bust_retry or hunting_stars_tp) else 0.9

			if ev_retry > ev_stay + margin:
				# Pre-teleport value extraction! Any banked score, silence, boot, or refresh persists across Teleport!
				if pre_photo_cat != null:
					var best_sn: Cat = null
					var best_sn_v: float = 0.0
					for cand in cats_inside:
						var sv: float = float(cand.get_popularity(cats_inside, tower_size)) + float(cand.get_cash(cats_inside)) * w_c_tp
						if sv > best_sn_v:
							best_sn_v = sv
							best_sn = cand
					if best_sn != null:
						_score_single_cat(best_sn, day_state)
						pre_photo_cat.ability_used = true
						return true
				if pre_silence_cat != null and has_unsilenced_noisy_in:
					_apply_librarian_silence(pre_silence_cat, cats_inside, day_state)
					return true
				if pre_boot_victim != null and pre_boot_cat != null:
					pre_boot_victim.reset_bongo_noise()
					pre_boot_victim.reset_bamboozle_noise()
					cats_inside.erase(pre_boot_victim)
					pre_boot_cat.ability_used = true
					day_state["trouble"] = _calc_noise(cats_inside)
					return true
				if pre_barista_cat != null:
					var any_spent_pre: bool = false
					for other in cats_inside:
						if other != c and other.can_be_refreshed() and other.ability_used:
							any_spent_pre = true
							break
					if any_spent_pre:
						for other in cats_inside:
							if other.can_be_refreshed():
								other.ability_used = false
						pre_barista_cat.ability_used = true
						return true

				c.ability_used = true
				while not cats_inside.is_empty():
					var moved = cats_inside.pop_front()
					moved.reset_bongo_noise()
					moved.reset_bamboozle_noise()
					cats_outside.append(moved)
				day_state["trouble"] = 0
				return true
			break

	return false

func _tnr_is_protected_utility(c: Cat) -> bool:
	if c.trouble < 0:
		return true
	return c.ability_type in [
		Cat.AbilityType.SILENCE_CATS, Cat.AbilityType.BOOT, Cat.AbilityType.PEEK,
		Cat.AbilityType.FETCH, Cat.AbilityType.STAR_SWAP, Cat.AbilityType.SCORE_CAT,
		Cat.AbilityType.SCORE_AND_RETURN, Cat.AbilityType.REFRESH_CATS, Cat.AbilityType.SUMMON_POKEMON,
		Cat.AbilityType.COPY_CAT, Cat.AbilityType.TELEPORT, Cat.AbilityType.BUFF_CAT,
		Cat.AbilityType.EXTRA, Cat.AbilityType.EXTRA_2,
	]

func _is_safe_to_return_victim(cand: Cat, caster: Cat, cats_inside: Array[Cat], cats_outside: Array[Cat], tower_size: int, trouble: int, empty_outside: bool) -> bool:
	if cand == null or cand == caster or cand.star:
		return false
	if cand.has_active_ability():
		return false
	if cand.ability_type == Cat.AbilityType.EXTRA and not empty_outside and cats_inside.size() >= tower_size - 1:
		return false
	if cand.ability_type == Cat.AbilityType.EXTRA_2 and not empty_outside and cats_inside.size() >= tower_size - 2:
		return false
	if empty_outside:
		var new_t = trouble - (0 if cand.silenced else cand.trouble)
		var enter_delta = 0
		if not cand.silenced:
			if cand.ability_type == Cat.AbilityType.SET_NOISE_TWO:
				enter_delta = clampi(Cat.BONGO_TARGET_NOISE - new_t, 0, Cat.BONGO_MAX_ENTER_NOISE)
			elif cand.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE:
				enter_delta = 1 if new_t == Cat.BAMBOOZLE_TRIGGER_NOISE else 0
			else:
				enter_delta = cand.trouble
		if new_t + enter_delta >= GameConstants.MAX_NOISE:
			return false
	return true

func _score_return_victim_value(cand: Cat, cats_inside: Array[Cat], tower_size: int, cash_w: float, is_full_or_empty: bool) -> float:
	var eff = cand.get_effective_cat()
	var p = float(cand.get_popularity(cats_inside, tower_size))
	var ca = float(cand.get_cash(cats_inside))
	var v = p + ca * cash_w
	if eff.name == "DBZ Cat":
		v += 6.5
	if not is_full_or_empty:
		if eff is CatJam or eff.name in ["Rave Cat", "Popcorn Cat"] or eff is DjCat:
			v -= 8.0
	return v

func _pick_score_return_victim(caster: Cat, day_state: Dictionary, end_of_day_phase: bool) -> Cat:
	var cats_inside: Array[Cat] = day_state["cats_inside"]
	var cats_outside: Array[Cat] = day_state["cats_outside"]
	var tower_size: int = int(day_state["tower_size"])
	var trouble: int = int(day_state["trouble"])
	var empty_outside: bool = cats_outside.is_empty() and day_state["next_cat"] == null
	var tower_full: bool = cats_inside.size() >= tower_size

	for x in cats_inside:
		if x.ability_type == Cat.AbilityType.SHAKE_MARACAS and x.has_active_ability() and trouble < GameConstants.MAX_NOISE - 1:
			return null

	# If we just bounced DBZ Cat (or a strong quiet cat) into an empty outside, let it re-enter before spending another charge
	if cats_outside.size() == 1 and day_state["next_cat"] == null and not tower_full and trouble < GameConstants.MAX_NOISE - 1:
		var solo_out = cats_outside[0]
		if solo_out.get_effective_cat().name == "DBZ Cat" or (solo_out.trouble <= 0 and solo_out.cost >= 5):
			return null

	var proj_cash: int = int(day_state["total_cash"])
	for x in cats_inside:
		proj_cash += x.get_cash(cats_inside)
	var need_iou_cash: bool = proj_cash < 0
	var want_tower_cash: bool = tower_size < 17 and proj_cash < 20
	var cash_w: float = 3.5 if need_iou_cash else (1.45 if want_tower_cash else 0.35)

	var unused_barista := false
	var unused_sr_cnt := 0
	for x in cats_inside:
		if x.ability_type == Cat.AbilityType.REFRESH_CATS and x.has_active_ability():
			unused_barista = true
		elif x.ability_type == Cat.AbilityType.SCORE_AND_RETURN and x.has_active_ability():
			unused_sr_cnt += 1

	var stars_in := _calc_stars(cats_inside)
	var stars_out := _calc_stars(cats_outside)
	var hunting_stars_tight: bool = (stars_in + stars_out >= GameConstants.STARS_TO_WIN) and stars_out > 0 and (cats_inside.size() + cats_outside.size() > tower_size)

	# 1. Empty outside: 100% guaranteed instant re-draw for double-scoring / DBZ scaling!
	if empty_outside:
		var best_e: Cat = null
		var best_ev: float = -99999.0
		for cand in cats_inside:
			if not _is_safe_to_return_victim(cand, caster, cats_inside, cats_outside, tower_size, trouble, true):
				continue
			if cand.trouble < 0 and trouble >= 2:
				continue
			var v = _score_return_victim_value(cand, cats_inside, tower_size, cash_w, true)
			if cand.get_popularity(cats_inside, tower_size) < 0 and not want_tower_cash and not need_iou_cash:
				v -= 50.0
			if v > best_ev:
				best_ev = v
				best_e = cand
		if best_e != null and best_ev > 0.5:
			return best_e
		return null

	# 2. Noise relief at trouble >= 2: bank noisy cat's score & drop noise to keep drawing safely
	if trouble >= 2:
		var best_noisy: Cat = null
		var best_nv: float = -99999.0
		for cand in cats_inside:
			if cand.trouble > 0 and not cand.silenced and not cand.star:
				if not _is_safe_to_return_victim(cand, caster, cats_inside, cats_outside, tower_size, trouble, false):
					continue
				var v = _score_return_victim_value(cand, cats_inside, tower_size, cash_w, false)
				if cand.ability_type == Cat.AbilityType.SET_NOISE_TWO:
					v += 7.0
				else:
					v += float(cand.trouble) * 2.5
				if v > best_nv:
					best_nv = v
					best_noisy = cand
		if best_noisy != null:
			return best_noisy

	# 3. DBZ Cat mid-day scaling synergy
	if not end_of_day_phase and not hunting_stars_tight and (trouble < 2 or _calc_noisy_outside(cats_outside, trouble) == 0):
		var best_dbz: Cat = null
		var best_dbz_pop: int = -1
		for cand in cats_inside:
			if cand.get_effective_cat().name == "DBZ Cat" and _is_safe_to_return_victim(cand, caster, cats_inside, cats_outside, tower_size, trouble, false):
				if cand.popularity > best_dbz_pop:
					best_dbz_pop = cand.popularity
					best_dbz = cand
		if best_dbz != null:
			var slots_after = (tower_size - cats_inside.size()) + 1
			if slots_after >= 2 or tower_full or unused_barista or unused_sr_cnt >= 2:
				return best_dbz

	# 4. Full tower slot recycling when safe to draw 1 more cat
	if tower_full and (trouble < 2 or _calc_noisy_outside(cats_outside, trouble) == 0):
		var best_slot: Cat = null
		var best_sv: float = -99999.0
		for cand in cats_inside:
			if not _is_safe_to_return_victim(cand, caster, cats_inside, cats_outside, tower_size, trouble, false):
				continue
			if cand.trouble < 0:
				continue
			var v = _score_return_victim_value(cand, cats_inside, tower_size, cash_w, false)
			if cand.trouble > 0 and not cand.silenced and cand.ability_type != Cat.AbilityType.SET_NOISE_TWO:
				v -= 2.0
			elif cand.ability_type == Cat.AbilityType.SET_NOISE_TWO:
				v += 3.0
			if v > best_sv:
				best_sv = v
				best_slot = cand
		if best_slot != null and best_sv > 0.5:
			return best_slot

	# 5. Barista / multi-Bug-Catcher mid-day engine
	if not end_of_day_phase and not hunting_stars_tight and trouble < 2 and (unused_barista or unused_sr_cnt >= 2):
		var best_eng: Cat = null
		var best_eng_v: float = -99999.0
		for cand in cats_inside:
			if not _is_safe_to_return_victim(cand, caster, cats_inside, cats_outside, tower_size, trouble, false):
				continue
			if cand.trouble < 0:
				continue
			var v = _score_return_victim_value(cand, cats_inside, tower_size, cash_w, false)
			if cand.trouble > 0 and not cand.silenced and cand.ability_type != Cat.AbilityType.SET_NOISE_TWO:
				v -= 1.0
			if v > best_eng_v:
				best_eng_v = v
				best_eng = cand
		if best_eng != null and best_eng_v >= 3.5:
			return best_eng

	return null

func _find_best_tnr_target(caster: Cat, day_state: Dictionary, end_of_day_phase: bool) -> Dictionary:
	var cats_inside: Array[Cat] = day_state["cats_inside"]
	var cats_outside: Array[Cat] = day_state["cats_outside"]
	var tower_size: int = int(day_state["tower_size"])
	var day_num: int = int(day_state["day"])
	var tower_full_or_done: bool = end_of_day_phase or cats_inside.size() >= tower_size or (day_state["next_cat"] == null and cats_outside.is_empty())

	var deck_list: Array = day_state["deck"] if (day_state.has("deck") and day_state["deck"] is Array) else []
	var has_deck_ref: bool = not deck_list.is_empty()
	var all_deck: Array[Cat] = []
	if has_deck_ref:
		for x in deck_list:
			if x is Cat:
				all_deck.append(x)
	else:
		for x in cats_inside:
			all_deck.append(x)
		for x in cats_outside:
			all_deck.append(x)

	var n_quiet := 0
	var n_anti := 0
	var stars_in_deck := 0
	var starters_left := 0
	var total_pop := 0
	var total_cash := 0
	var tax_cash := 0
	var shop_pop_cats := 0
	var has_popcorn := false
	for x in all_deck:
		var eff = x.get_effective_cat()
		if x.trouble < 0:
			n_quiet += 1
		if x.ability_type == Cat.AbilityType.SILENCE_CATS or x.ability_type == Cat.AbilityType.BOOT:
			n_anti += 1
		if x.star:
			stars_in_deck += 1
		if x.cost == 0 and x.trouble <= 0:
			starters_left += 1
		if eff.name == "Popcorn Cat":
			has_popcorn = true
		var ep := maxi(0, int(x.popularity))
		if eff is ClownCat or eff is CatJam or eff.is_quantum() or eff.name in ["Rave Cat", "Stretch Cat", "Popcorn Cat", "DBZ Cat", "Photographer Cat", "Witch Cat", "CopyCat", "Laser Pointer Cat", "Pokemaster Cat", "Love Cat", "Spock Cat"]:
			ep = maxi(ep, 3)
		var ec := maxi(0, int(x.cash))
		if eff is DjCat:
			ec = maxi(ec, 4)
		elif eff.ability_type == Cat.AbilityType.SHAKE_MARACAS:
			ec = maxi(ec, 3)
		elif eff.is_quantum() or eff.name in ["Chef Cat", "Thief Cat"]:
			ec = maxi(ec, 2)
		total_pop += ep
		total_cash += ec
		if x.cash < 0:
			tax_cash += -x.cash
		if x.cost > 0 and not x.star and ep >= 2:
			shop_pop_cats += 1

	# Guard Clown Cat: don't break a full tree at end-of-day when < 4 stars
	if end_of_day_phase and stars_in_deck < GameConstants.STARS_TO_WIN and cats_inside.size() == tower_size:
		for x in cats_inside:
			if x.get_effective_cat() is ClownCat:
				return {}

	var has_strong_anti: bool = n_quiet >= 2 or (n_quiet + n_anti >= 2)
	var cash_floor: int = 3 + tax_cash
	var deck_size: int = all_deck.size()
	var best_target: Cat = null
	var best_score: float = -9999.0
	var best_urgent: bool = false

	for cand in cats_inside:
		if not Cat.is_removable_quiet_target(caster, cand):
			continue
		if has_deck_ref and not deck_list.has(cand):
			continue
		var eff = cand.get_effective_cat()
		var ep := maxi(0, int(cand.popularity))
		if eff is ClownCat or eff is CatJam or eff.is_quantum() or eff.name in ["Rave Cat", "Stretch Cat", "Popcorn Cat", "DBZ Cat", "Photographer Cat", "Witch Cat", "CopyCat", "Laser Pointer Cat", "Pokemaster Cat", "Love Cat", "Spock Cat"]:
			ep = maxi(ep, 3)
		var ec := maxi(0, int(cand.cash))
		if eff is DjCat:
			ec = maxi(ec, 4)
		elif eff.ability_type == Cat.AbilityType.SHAKE_MARACAS:
			ec = maxi(ec, 3)
		elif eff.is_quantum() or eff.name in ["Chef Cat", "Thief Cat"]:
			ec = maxi(ec, 2)
		var rem_pop: int = total_pop - ep
		var rem_cash: int = total_cash - ec
		var sc: float = -9999.0
		var urgent: bool = false

		if cats_inside.size() >= tower_size and _calc_stars(cats_outside) > 0 and not end_of_day_phase:
			if stars_in_deck >= GameConstants.STARS_TO_WIN and not _tnr_is_protected_utility(cand):
				sc = 180.0 + (20.0 if cand.cost == 0 else 0.0)
				urgent = true
			elif cand.cost == 0 and (rem_pop >= 4 or stars_in_deck >= 3) and not (has_popcorn and cand.name == "Chill Cat"):
				sc = 140.0 + (10.0 if cand.cash > 0 else 0.0)
				urgent = true

		if sc < 0.0:
			if stars_in_deck >= GameConstants.STARS_TO_WIN:
				if not _tnr_is_protected_utility(cand):
					if cand.ability_type == Cat.AbilityType.REMOVE_CAT:
						sc = 145.0
					elif cand.cost == 0:
						sc = 150.0 + (5.0 if cand.cash > 0 else 0.0)
					else:
						sc = 135.0
			else:
				if cand.ability_type == Cat.AbilityType.REMOVE_CAT:
					if starters_left == 0 and (stars_in_deck >= 2 or day_num >= 14):
						sc = 95.0
				elif _tnr_is_protected_utility(cand):
					continue
				elif cand.cost == 0:
					if cand.cash > 0 and cand.popularity <= 0:
						if rem_cash >= cash_floor:
							sc = 105.0
					elif cand.popularity > 0 and cand.cash <= 0 and not has_popcorn:
						var pop_floor := 5 if has_strong_anti else 7
						if rem_pop >= pop_floor or stars_in_deck >= 3 or (rem_pop >= 4 and shop_pop_cats >= 2 and day_num >= 9):
							sc = 96.0
				elif ep == 0 and ec > 0:
					if (stars_in_deck >= 3 and tower_size >= 12 and rem_cash >= tax_cash) or ((tower_size >= deck_size - 1 or tower_size >= 16) and day_num >= 13 and rem_cash >= cash_floor):
						sc = 84.0 - float(ec) * 1.5

		if sc > best_score:
			best_score = sc
			best_target = cand
			best_urgent = urgent

	if best_target != null and best_score > 0.5 and (best_urgent or tower_full_or_done):
		return {"target": best_target, "score": best_score}
	return {}

func _should_draw_another_cat(day_state: Dictionary, strategy: SimStrategyScript) -> bool:
	if day_state["day_over"] or day_state["house_full"] or day_state["trouble"] >= GameConstants.MAX_NOISE:
		return false
	var cats_inside: Array[Cat] = day_state["cats_inside"]
	var cats_outside: Array[Cat] = day_state["cats_outside"]
	if cats_inside.size() >= day_state["tower_size"]:
		return false
	if day_state["next_cat"] == null and cats_outside.is_empty():
		return false
	# Stop immediately if we already have 4 ★ Stars on the tower (WIN!)
	if _calc_stars(cats_inside) >= GameConstants.STARS_TO_WIN:
		return false

	if strategy.custom_should_draw_fn.is_valid():
		return bool(strategy.custom_should_draw_fn.call(day_state, self))

	# If we peeked a guaranteed-safe cat, always admit it!
	if day_state["next_cat"] != null:
		var nc: Cat = day_state["next_cat"]
		var nc_safe: bool = nc.silenced or ((not nc.is_quantum()) and (int(day_state["trouble"]) + nc.get_enter_noise_delta(int(day_state["trouble"])) < GameConstants.MAX_NOISE))
		if nc_safe:
			return true

	# If Librarian deliberately kept a clean 2-Noise DJ/Rave board rather than silencing, stop cleanly instead of busting
	if day_state.get("hold_board_for_noise_synergy", false) and int(day_state["trouble"]) >= GameConstants.MAX_NOISE - 1 and _can_next_draw_bust(day_state):
		return false

	# Optimal stopping check: decide whether shaking Maracas Cat to 2 Noise beats drawing another cat
	if strategy.use_abilities and strategy.day_policy != "always_fill" and _should_stop_and_shake_maracas(day_state):
		return false

	match strategy.day_policy:
		"always_fill":
			return true
		"stop_at_2_noise":
			if day_state["trouble"] < GameConstants.MAX_NOISE - 1:
				return true
			if not _can_next_draw_bust(day_state):
				return true
			# On final day, push for 4 stars if enough stars remain outside!
			if day_state["day"] >= max_days:
				var stars_in = _calc_stars(cats_inside)
				var stars_out = _calc_stars(cats_outside)
				return stars_in + stars_out >= GameConstants.STARS_TO_WIN and cats_inside.size() + (GameConstants.STARS_TO_WIN - stars_in) <= day_state["tower_size"]
			return false
		"risk_threshold":
			if day_state["trouble"] < GameConstants.MAX_NOISE - 1:
				return true
			if cats_outside.is_empty():
				return false
			var risk = _calc_expected_bust_risk(cats_outside, int(day_state["trouble"]))
			if day_state["day"] >= max_days - 1:
				var stars_in = _calc_stars(cats_inside)
				var stars_out = _calc_stars(cats_outside)
				var slots_left = day_state["tower_size"] - cats_inside.size()
				if stars_in + stars_out >= GameConstants.STARS_TO_WIN and slots_left >= GameConstants.STARS_TO_WIN - stars_in:
					if day_state["day"] >= max_days or risk <= 0.45:
						return true
			return risk <= strategy.max_bust_risk
		_:
			return true

func _run_shop_phase(run_state: Dictionary, effective_plan: Array[Dictionary], pool_keys: Array[String], strategy: SimStrategyScript, rng: RandomNumberGenerator) -> void:
	if strategy.custom_shop_fn.is_valid():
		strategy.custom_shop_fn.call(run_state, self)
		return

	# 1. Tower upgrades with Cash
	if strategy.upgrade_tower:
		while run_state["tower_size"] < strategy.max_tower_size:
			var upg_cost = get_tower_upgrade_cost(run_state["tower_size"])
			if run_state["cash"] - upg_cost >= strategy.min_cash_reserve:
				run_state["cash"] -= upg_cost
				run_state["tower_size"] += 1
			else:
				break

	# Helper to buy a cat key if stock & popularity allow
	var owned_by_key: Dictionary = run_state["owned_by_key"]
	var try_buy = func(cat_key: String) -> bool:
		var tmpl = load_cat_template(cat_key)
		if tmpl == null:
			return false
		var owned_n = int(owned_by_key.get(cat_key, 0))
		if not tmpl.star and owned_n >= MAX_EACH_NORMAL_CAT:
			return false
		if run_state["popularity"] < tmpl.cost:
			return false
		run_state["popularity"] -= tmpl.cost
		var new_cat = instantiate_cat(cat_key, rng)
		run_state["deck"].append(new_cat)
		owned_by_key[cat_key] = owned_n + 1
		if tmpl.star:
			run_state["stars_owned"] += 1
			if run_state["first_star_day"] < 0:
				run_state["first_star_day"] = run_state["day"]
			if run_state["stars_owned"] == GameConstants.STARS_TO_WIN and run_state["fourth_star_day"] < 0:
				run_state["fourth_star_day"] = run_state["day"]
		return true

	# Optional: buy cheapest Star Cat in pool immediately whenever affordable
	if strategy.buy_star_immediately_when_affordable:
		var star_keys: Array[String] = []
		for k in pool_keys:
			var t = load_cat_template(k)
			if t != null and t.star:
				star_keys.append(k)
		star_keys.sort_custom(func(a, b): return load_cat_template(a).cost < load_cat_template(b).cost)
		if not star_keys.is_empty():
			while try_buy.call(star_keys[0]):
				pass

	# 2. Execute buy_plan with Popularity
	var safety = 0
	while safety < 64:
		safety += 1
		var bought_any = false
		for step in effective_plan:
			var k: String = str(step["cat"])
			var target_count: int = int(step["count"])
			var tmpl = load_cat_template(k)
			if tmpl == null:
				continue
			var cap = target_count if tmpl.star else mini(target_count, MAX_EACH_NORMAL_CAT)
			var cur_owned = int(owned_by_key.get(k, 0))
			if cur_owned >= cap:
				continue
			# This is the highest-priority unfinished step!
			if run_state["popularity"] >= tmpl.cost:
				if try_buy.call(k):
					bought_any = true
					break
			elif strategy.strict_order:
				# Strict order: save Popularity for this unfinished step instead of buying later steps
				return
		if not bought_any:
			break

func _pick_bust_salvage_cat(day_state: Dictionary) -> Cat:
	var inside: Array[Cat] = day_state["cats_inside"]
	if inside.is_empty():
		return null
	var t_size: int = int(day_state["tower_size"])
	var cur_pop: int = int(day_state["total_pop"])
	var cur_cash: int = int(day_state["total_cash"])
	var upg_cost: int = get_tower_upgrade_cost(t_size)
	var cash_weight: float = 2.4 if t_size < 11 else (1.5 if t_size < 15 else 0.7)

	var best_cat: Cat = null
	var best_val: float = -1e9
	for c in inside:
		if c == null:
			continue
		var p: int = c.get_popularity(inside, t_size)
		var ca: int = c.get_cash(inside)
		var proj_pop: int = mini(GameConstants.MAX_POPULARITY, cur_pop + p)
		var proj_cash: int = mini(GameConstants.MAX_CASH, cur_cash + ca)
		var eff_p: int = proj_pop - cur_pop
		var eff_c: int = proj_cash - cur_cash
		var val: float = float(eff_p) + float(eff_c) * cash_weight
		if eff_c > 0 and cur_cash < upg_cost and proj_cash >= upg_cost and t_size < 16:
			val += 2.5
		if proj_cash < 0:
			val -= float(GameConstants.get_cash_iou_penalty(proj_cash)) + 100.0
		elif proj_pop < 0:
			val -= float(GameConstants.IOU_PENALTY) * cash_weight + 100.0
		if val > best_val:
			best_val = val
			best_cat = c
	return best_cat

func simulate_single_run(strategy: SimStrategyScript, pool_keys: Array[String], effective_plan: Array[Dictionary], seed_val: int) -> Dictionary:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_val

	var deck: Array[Cat] = []
	var owned_by_key: Dictionary = {}
	for k in STARTING_DECK_KEYS:
		deck.append(instantiate_cat(k, rng))
		owned_by_key[k] = int(owned_by_key.get(k, 0)) + 1

	var run_state: Dictionary = {
		"deck": deck,
		"owned_by_key": owned_by_key,
		"tower_size": STARTING_TOWER_SIZE,
		"popularity": 0,
		"cash": 0,
		"day": 1,
		"stars_owned": 0,
		"first_star_day": -1,
		"fourth_star_day": -1,
		"noise_busts": 0,
		"overflow_busts": 0,
		"ious": 0,
	}

	var won = false
	var final_day = max_days

	for day_num in range(1, max_days + 1):
		run_state["day"] = day_num
		for c in deck:
			c.ability_used = false
			c.targeting_ability = false
			c.silenced = false

		var day_state: Dictionary = {
			"day": day_num,
			"tower_size": run_state["tower_size"],
			"deck": deck,
			"cats_inside": [] as Array[Cat],
			"cats_outside": deck.duplicate() as Array[Cat],
			"next_cat": null,
			"trouble": 0,
			"house_full": false,
			"day_over": false,
			"lost_noise": false,
			"lost_overflow": false,
			"total_pop": run_state["popularity"],
			"total_cash": run_state["cash"],
		}

		# Day loop: interleave active abilities and drawing cats
		var step_guard = 0
		while step_guard < 256 and not day_state["day_over"]:
			step_guard += 1
			if _calc_stars(day_state["cats_inside"]) >= GameConstants.STARS_TO_WIN and day_state["trouble"] < GameConstants.MAX_NOISE and not day_state["house_full"]:
				break
			if _run_active_abilities(day_state, strategy, rng, false):
				continue
			if _should_draw_another_cat(day_state, strategy):
				_admit_next_cat(day_state, rng, false)
				continue
			# Done drawing — trigger deferred end-of-draw abilities (Kirby, Photographer, Barista, Witch)
			if _run_active_abilities(day_state, strategy, rng, true):
				continue
			break

		var busted = day_state["trouble"] >= GameConstants.MAX_NOISE or day_state["house_full"]
		if not busted and _calc_stars(day_state["cats_inside"]) >= GameConstants.STARS_TO_WIN:
			won = true
			final_day = day_num
			for c in deck:
				c.silenced = false
				c.clean_up()
			break

		var inside: Array[Cat] = day_state["cats_inside"]
		var t_size: int = day_state["tower_size"]
		if busted:
			if day_state["lost_overflow"] or day_state["house_full"]:
				run_state["overflow_busts"] += 1
			else:
				run_state["noise_busts"] += 1
			# Pick-1-any bust salvage (both Noise Bust & Tower Crash, skipped on final day)
			if day_num < max_days and not inside.is_empty():
				var salvage_cat: Cat = _pick_bust_salvage_cat(day_state)
				if salvage_cat != null:
					var sp: int = salvage_cat.get_popularity(inside, t_size)
					var sc: int = salvage_cat.get_cash(inside)
					if sp != 0:
						day_state["total_pop"] = mini(GameConstants.MAX_POPULARITY, day_state["total_pop"] + sp)
					if sc != 0:
						day_state["total_cash"] = mini(GameConstants.MAX_CASH, day_state["total_cash"] + sc)
		else:
			# End-of-day scoring (exact per-cat cap matching house.gd:1462 & 1476)
			for c in inside:
				var p = c.get_popularity(inside, t_size)
				if p != 0:
					day_state["total_pop"] = mini(GameConstants.MAX_POPULARITY, day_state["total_pop"] + p)
			for c in inside:
				var ca = c.get_cash(inside)
				day_state["total_cash"] = mini(GameConstants.MAX_CASH, day_state["total_cash"] + ca)

		for c in deck:
			c.silenced = false
			c.clean_up()

		run_state["popularity"] = day_state["total_pop"]
		run_state["cash"] = day_state["total_cash"]

		# Exact I.O.U. penalty logic matching main.gd
		if run_state["cash"] < 0:
			run_state["ious"] += 1
			var cash_iou_pen: int = GameConstants.get_cash_iou_penalty(run_state["cash"])
			run_state["popularity"] = maxi(run_state["popularity"] - cash_iou_pen, 0)
			run_state["cash"] = 0
		elif run_state["popularity"] < 0:
			run_state["ious"] += 1
			run_state["cash"] = maxi(run_state["cash"] - GameConstants.IOU_PENALTY, 0)
			run_state["popularity"] = 0

		if day_num < max_days:
			_run_shop_phase(run_state, effective_plan, pool_keys, strategy, rng)

	return {
		"won": won,
		"days_played": final_day,
		"noise_busts": run_state["noise_busts"],
		"overflow_busts": run_state["overflow_busts"],
		"ious": run_state["ious"],
		"final_tower": run_state["tower_size"],
		"final_deck": deck.size(),
		"stars_owned": run_state["stars_owned"],
		"first_star_day": run_state["first_star_day"],
		"fourth_star_day": run_state["fourth_star_day"],
		"owned_by_key": owned_by_key,
	}

func run_batch(
	strategy: SimStrategyScript,
	trials: int = 1000,
	scenario_id: int = -1,
	explicit_pool: Array[String] = [],
	base_seed: int = 1337
) -> Dictionary:
	var t0 = Time.get_ticks_msec()
	var pool_keys = build_pool_for_strategy(strategy, scenario_id, explicit_pool)
	var plan_info = resolve_effective_buy_plan(strategy, pool_keys)
	var effective_plan: Array[Dictionary] = plan_info["plan"]
	var warnings: Array[String] = plan_info["warnings"]

	var wins: int = 0
	var win_days: Array[int] = []
	var total_days: int = 0
	var total_noise_busts: int = 0
	var total_overflow_busts: int = 0
	var total_ious: int = 0
	var total_final_tower: int = 0
	var total_final_deck: int = 0
	var total_stars_owned: int = 0
	var first_star_days: Array[int] = []
	var fourth_star_days: Array[int] = []
	var losses_under_4_stars: int = 0
	var losses_had_4_stars: int = 0

	for i in range(trials):
		var r = simulate_single_run(strategy, pool_keys, effective_plan, base_seed + i)
		total_days += int(r["days_played"])
		total_noise_busts += int(r["noise_busts"])
		total_overflow_busts += int(r["overflow_busts"])
		total_ious += int(r["ious"])
		total_final_tower += int(r["final_tower"])
		total_final_deck += int(r["final_deck"])
		total_stars_owned += int(r["stars_owned"])
		if int(r["first_star_day"]) > 0:
			first_star_days.append(int(r["first_star_day"]))
		if int(r["fourth_star_day"]) > 0:
			fourth_star_days.append(int(r["fourth_star_day"]))
		if r["won"]:
			wins += 1
			win_days.append(int(r["days_played"]))
		else:
			if int(r["stars_owned"]) >= GameConstants.STARS_TO_WIN:
				losses_had_4_stars += 1
			else:
				losses_under_4_stars += 1

	win_days.sort()
	var p = float(wins) / float(maxi(1, trials))
	var ci_95 = 1.96 * sqrt(p * (1.0 - p) / float(maxi(1, trials)))
	var avg_win_day = _avg_int_array(win_days)
	var median_win_day = float(win_days[win_days.size() / 2]) if not win_days.is_empty() else 0.0
	var fastest_win = win_days[0] if not win_days.is_empty() else 0
	var slowest_win = win_days[win_days.size() - 1] if not win_days.is_empty() else 0
	var total_busts = total_noise_busts + total_overflow_busts
	var elapsed_ms = Time.get_ticks_msec() - t0

	return {
		"strategy_name": strategy.name,
		"scenario_id": scenario_id,
		"scenario_name": GameConstants.SCENARIO_NAMES.get(scenario_id, "Custom Pool") if scenario_id >= 0 else "Custom Pool",
		"pool_keys": pool_keys,
		"effective_plan": effective_plan,
		"plan_summary": strategy.describe_plan(effective_plan),
		"day_policy": strategy.day_policy,
		"strict_order": strategy.strict_order,
		"use_abilities": strategy.use_abilities,
		"warnings": warnings,
		"trials": trials,
		"wins": wins,
		"losses": trials - wins,
		"win_rate": p,
		"win_rate_pct": p * 100.0,
		"ci_95_pct": ci_95 * 100.0,
		"avg_win_day": avg_win_day,
		"median_win_day": median_win_day,
		"fastest_win_day": fastest_win,
		"slowest_win_day": slowest_win,
		"avg_days_played": float(total_days) / float(maxi(1, trials)),
		"bust_rate_pct": (float(total_busts) / float(maxi(1, total_days))) * 100.0,
		"avg_noise_busts": float(total_noise_busts) / float(maxi(1, trials)),
		"avg_overflow_busts": float(total_overflow_busts) / float(maxi(1, trials)),
		"avg_ious": float(total_ious) / float(maxi(1, trials)),
		"avg_final_tower": float(total_final_tower) / float(maxi(1, trials)),
		"avg_final_deck": float(total_final_deck) / float(maxi(1, trials)),
		"avg_stars_owned": float(total_stars_owned) / float(maxi(1, trials)),
		"avg_first_star_day": _avg_int_array(first_star_days),
		"avg_fourth_star_day": _avg_int_array(fourth_star_days),
		"pct_reached_4_stars": (float(fourth_star_days.size()) / float(maxi(1, trials))) * 100.0,
		"losses_under_4_stars": losses_under_4_stars,
		"losses_had_4_stars": losses_had_4_stars,
		"elapsed_ms": elapsed_ms,
	}

static func _avg_int_array(arr: Array[int]) -> float:
	if arr.is_empty():
		return 0.0
	var s = 0
	for v in arr:
		s += v
	return float(s) / float(arr.size())
