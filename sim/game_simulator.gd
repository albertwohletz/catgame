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
	1: ["bongo_cat", "maracas_cat", "rave_cat", "dj_cat", "super_saiyan_cat", "coder_cat", "knife_cat", "spock_cat", "popcorn_cat", "stretch_cat", "headphone_cat", "alien_cat", "box_cat"],
	2: ["shrodinger_cat", "quiet_cat", "photographer_cat", "coffee_cat", "cookie_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat", "dj_cat", "maracas_cat", "nyan_cat", "hero_cat"],
	7: ["copy_cat", "fisher_cat", "police_cat", "quiet_cat", "coffee_cat", "photographer_cat", "shrodinger_cat", "trampoline_cat", "dj_cat", "witch_cat", "pokemaster_cat", "kirby_cat", "cowboy_cat"],
	4: ["copy_cat", "tnr_cat", "pokemaster_cat", "trampoline_cat", "bongo_cat", "catjam", "super_saiyan_cat", "knife_cat", "amogus_cat", "fortune_cat", "king_cat", "astronaut_cat", "kirby_cat"],
	9: ["tnr_cat", "trampoline_cat", "popcorn_cat", "stretch_cat", "clown_cat", "love_cat", "king_cat", "spock_cat", "pirate_cat", "quiet_cat", "pokemaster_cat", "alien_cat", "cowboy_cat"],
	10: ["pirate_cat", "princess_donut", "stonk_cat", "thief_cat", "chef_cat", "clown_cat", "catjam", "tnr_cat", "copy_cat", "laser_pointer_cat", "headphone_cat", "meowth", "ghostbuster_cat"],
	8: ["bongo_cat", "amogus_cat", "bug_catcher", "cookie_cat", "bamboozle_cat", "coder_cat", "therapist_cat", "maracas_cat", "rave_cat", "knife_cat", "dj_cat", "nyan_cat", "cat_al_gaib"],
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

func _calc_stars(cats_inside: Array[Cat]) -> int:
	var s = 0
	for c in cats_inside:
		if c != null and c.star:
			s += 1
	return s

func _calc_noisy_outside(cats_outside: Array[Cat], current_trouble: int = GameConstants.MAX_NOISE - 1) -> int:
	var n = 0
	for c in cats_outside:
		if c != null and not c.silenced and c.get_enter_noise_delta(current_trouble) > 0:
			n += 1
	return n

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
		_admit_next_cat(day_state, rng, true)

func _cat_marginal_value(cat: Cat, cats_inside: Array[Cat], tower_size: int) -> float:
	var p = float(cat.get_popularity(cats_inside, tower_size))
	var c = float(cat.get_cash(cats_inside))
	var val = p + c * 1.4
	if cat.ability_type == Cat.AbilityType.SHAKE_MARACAS and cat.has_active_ability():
		val += float(Cat.MARACAS_SHAKE_CASH) * 1.1
	if cat.star:
		val += 100.0
	if cat.trouble > 0 and not cat.silenced:
		val -= 4.0
	elif cat.trouble < 0:
		val += 3.0
	return val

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
				if trouble >= 2 and (cand.ability_type == Cat.AbilityType.SILENCE_CATS or cand.ability_type == Cat.AbilityType.BOOT or cand.trouble < 0):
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

	# 2. SILENCE_CATS (Librarian): shake Maracas first if safe so Librarian silences the +1 Noise while keeping +$3 Cash!
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.SILENCE_CATS and c.has_active_ability():
			var has_noisy = false
			for other in cats_inside:
				if other.trouble > 0 and not other.silenced:
					has_noisy = true
					break
			var has_unshaken_m = _count_unshaken_maracas(cats_inside) > 0
			if (has_noisy and (trouble >= 2 or tower_full_or_done)) or (has_unshaken_m and tower_full_or_done):
				if trouble < GameConstants.MAX_NOISE - 1:
					for other in cats_inside:
						if other.ability_type == Cat.AbilityType.SHAKE_MARACAS and other.has_active_ability():
							other.apply_maracas_shake()
							day_state["trouble"] = _calc_noise(cats_inside)
							return true
				for other in cats_inside:
					if other.is_silenceable():
						other.silenced = true
				c.ability_used = true
				day_state["trouble"] = _calc_noise(cats_inside)
				return true

	# 3. BOOT (Police / Hero / Knife / Squirtle): boot noisy cats at trouble >= 2 (or >= 1 when tight), or boot filler when hunting 4★ / avoiding I.O.U.
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.BOOT and c.has_active_ability():
			var victim: Cat = null
			if trouble >= 2 or (trouble >= 1 and tower_full_or_done):
				var worst_val: float = 99999.0
				for cand in cats_inside:
					if cand.trouble > 0 and not cand.silenced and not cand.star:
						var v = float(cand.get_popularity(cats_inside, tower_size)) + float(cand.get_cash(cats_inside)) * 1.4
						if v < worst_val:
							worst_val = v
							victim = cand
			elif cats_inside.size() >= tower_size and _calc_stars(cats_outside) > 0 and not end_of_day_phase:
				# Free a slot on a full tower to keep hunting Star Cats!
				var worst_filler: float = 99999.0
				for cand in cats_inside:
					if not cand.star and cand != c:
						var v = _cat_marginal_value(cand, cats_inside, tower_size)
						if v < worst_filler:
							worst_filler = v
							victim = cand
			if victim != null:
				cats_inside.erase(victim)
				c.ability_used = true
				day_state["trouble"] = _calc_noise(cats_inside)
				return true

	# 4. STAR_SWAP (Trampoline): swap a non-star cat inside for a Star Cat outside (avoiding Nyan noise bust at trouble == 2)
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.STAR_SWAP and c.has_active_ability():
			var star_outside: Array[Cat] = []
			for oc in cats_outside:
				if oc.star:
					star_outside.append(oc)
			if not star_outside.is_empty():
				var any_noisy_star = false
				for sc in star_outside:
					if sc.trouble > 0:
						any_noisy_star = true
						break
				var swap_target: Cat = null
				var lowest_v: float = 99999.0
				for cand in cats_inside:
					if not cand.star:
						# If at trouble == 2 and a noisy Star (Nyan) could enter, only swap out a noisy cat!
						if trouble >= 2 and any_noisy_star and (cand.trouble <= 0 or cand.silenced):
							continue
						var v = _cat_marginal_value(cand, cats_inside, tower_size)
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

	# 5. FETCH (Fisher / Laser / Cowboy / Bulbasaur): pull Star Cat, Quiet cat (if trouble >= 2), or highest-value safe cat
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.FETCH and c.has_active_ability():
			if cats_inside.size() < tower_size and not cats_outside.is_empty():
				var best_fetch: Cat = null
				var best_sc: float = -9999.0
				for oc in cats_outside:
					if trouble >= 2 and oc.get_enter_noise_delta(trouble) > 0:
						continue
					if (oc.ability_type == Cat.AbilityType.EXTRA or oc.ability_type == Cat.AbilityType.EXTRA_2):
						var extra_n = 2 if oc.ability_type == Cat.AbilityType.EXTRA_2 else 1
						if cats_inside.size() + 1 + extra_n > tower_size:
							continue
					var sc = _cat_marginal_value(oc, cats_inside, tower_size)
					if trouble >= 2 and oc.trouble < 0:
						sc += 60.0
					if sc > best_sc:
						best_sc = sc
						best_fetch = oc
				if best_fetch != null:
					cats_outside.erase(best_fetch)
					day_state["next_cat"] = best_fetch
					c.ability_used = true
					_admit_next_cat(day_state, rng, false)
					return true

	# 6. PEEK (Sus / Spy): peek next cat; kick if it would bust, overflow, add bad noise, or waste a slot during a Star hunt
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.PEEK and c.has_active_ability():
			if day_state["next_cat"] == null and not cats_outside.is_empty() and cats_inside.size() < tower_size:
				var peeked = _pick_random_cat(cats_outside, rng)
				c.ability_used = true
				var would_bust = trouble + peeked.get_enter_noise_delta(trouble) >= GameConstants.MAX_NOISE
				var would_overflow = false
				if peeked.ability_type == Cat.AbilityType.EXTRA and cats_inside.size() + 2 > tower_size:
					would_overflow = true
				elif peeked.ability_type == Cat.AbilityType.EXTRA_2 and cats_inside.size() + 3 > tower_size:
					would_overflow = true
				var bad_roomba = trouble >= 1 and peeked.trouble > 0 and peeked.cost == 0 and cats_inside.size() + 2 < tower_size
				var star_hunt_filler = _calc_stars(cats_outside) >= 2 and not peeked.star and peeked.cost == 0 and peeked.trouble >= 0 and cats_outside.size() >= 2
				if would_bust or would_overflow or bad_roomba or star_hunt_filler:
					return true
				day_state["next_cat"] = peeked
				return true

	# 7. BUFF_CAT (Witch): permanently buff a non-noisy, non-star core cat (wait for a good target or end of day)
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.BUFF_CAT and c.has_active_ability():
			var best_buff: Cat = null
			var best_bscore: float = -9999.0
			for cand in cats_inside:
				var bs = 0.0
				if cand.trouble <= 0:
					bs += 12.0
				if not cand.star:
					bs += 6.0
				if cand.trouble < 0 or cand.cash > 0:
					bs += 3.0
				if cand is KirbyCat:
					bs -= 4.0
				if bs > best_bscore:
					best_bscore = bs
					best_buff = cand
			if best_buff != null and (best_bscore >= 15.0 or tower_full_or_done):
				best_buff.popularity += 1
				c.ability_used = true
				return true

	# 7b. SHAKE_MARACAS (Maracas Cat): once done drawing, safely shake before Photographer so +$3 and Rave/DJ synergy score!
	if tower_full_or_done and trouble < GameConstants.MAX_NOISE - 1:
		for c in cats_inside:
			if c.ability_type == Cat.AbilityType.SHAKE_MARACAS and c.has_active_ability():
				c.apply_maracas_shake()
				day_state["trouble"] = _calc_noise(cats_inside)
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

	# 11. REFRESH_CATS (Barista): wait if unspent deferred Photographers are waiting; trigger once >= 2 active cats spent or done drawing
	var has_waiting_photo := false
	if not tower_full_or_done:
		for other in cats_inside:
			if other.ability_type == Cat.AbilityType.SCORE_CAT and other.has_active_ability():
				has_waiting_photo = true
				break
	if not has_waiting_photo:
		for c in cats_inside:
			if c.ability_type == Cat.AbilityType.REFRESH_CATS and c.has_active_ability():
				var spent_count = 0
				for other in cats_inside:
					if other.can_be_refreshed() and other.ability_used:
						var tmp = other.ability_used
						other.ability_used = false
						if other.has_active_ability():
							spent_count += 1
						other.ability_used = tmp
				if spent_count >= 2 or (spent_count >= 1 and tower_full_or_done):
					for other in cats_inside:
						if other.can_be_refreshed():
							other.ability_used = false
					c.ability_used = true
					return true

	# 12. TELEPORT (Wizard / Vulcan): emergency reset when at 2 Noise with low value or final-day miss
	for c in cats_inside:
		if c.ability_type == Cat.AbilityType.TELEPORT and c.has_active_ability():
			var should_eject = false
			if day_state["day"] >= max_days and stars < GameConstants.STARS_TO_WIN and cats_inside.size() >= tower_size - 1:
				should_eject = true
			elif trouble >= 2 and stars <= 1 and cats_inside.size() <= 4 and _calc_noisy_outside(cats_outside) > 0:
				should_eject = true
			if should_eject:
				c.ability_used = true
				while not cats_inside.is_empty():
					var moved = cats_inside.pop_front()
					moved.reset_bongo_noise()
					moved.reset_bamboozle_noise()
					cats_outside.append(moved)
				day_state["trouble"] = 0
				return true

	return false

func _tnr_is_protected_utility(c: Cat) -> bool:
	if c.trouble < 0:
		return true
	return c.ability_type in [
		Cat.AbilityType.SILENCE_CATS, Cat.AbilityType.BOOT, Cat.AbilityType.PEEK,
		Cat.AbilityType.FETCH, Cat.AbilityType.STAR_SWAP, Cat.AbilityType.SCORE_CAT,
		Cat.AbilityType.REFRESH_CATS, Cat.AbilityType.SUMMON_POKEMON, Cat.AbilityType.COPY_CAT,
		Cat.AbilityType.TELEPORT, Cat.AbilityType.BUFF_CAT, Cat.AbilityType.EXTRA, Cat.AbilityType.EXTRA_2,
	]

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

	# If we peeked a safe cat, always admit it!
	if day_state["next_cat"] != null:
		var nc: Cat = day_state["next_cat"]
		if int(day_state["trouble"]) + nc.get_enter_noise_delta(int(day_state["trouble"])) < GameConstants.MAX_NOISE:
			return true

	# Optimal stopping check: decide whether shaking Maracas Cat to 2 Noise beats drawing another cat
	if strategy.use_abilities and strategy.day_policy != "always_fill" and _should_stop_and_shake_maracas(day_state):
		return false

	match strategy.day_policy:
		"always_fill":
			return true
		"stop_at_2_noise":
			if day_state["trouble"] < GameConstants.MAX_NOISE - 1:
				return true
			var noisy_out = _calc_noisy_outside(cats_outside)
			if noisy_out == 0:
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
			var noisy_out = _calc_noisy_outside(cats_outside)
			var risk = float(noisy_out) / float(cats_outside.size())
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
		while step_guard < 128 and not day_state["day_over"]:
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

		if busted:
			if day_state["lost_overflow"] or day_state["house_full"]:
				run_state["overflow_busts"] += 1
			else:
				run_state["noise_busts"] += 1
		else:
			# End-of-day scoring (exact per-cat cap matching house.gd:1462 & 1476)
			var inside: Array[Cat] = day_state["cats_inside"]
			var t_size: int = day_state["tower_size"]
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
