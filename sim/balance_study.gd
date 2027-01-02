extends SceneTree

const GameConstants = preload("res://game_constants.gd")
const SimStrategyScript = preload("res://sim/sim_strategy.gd")
const GameSimulatorScript = preload("res://sim/game_simulator.gd")

const ALL_NORMAL_CATS: Array[String] = [
	"chef_cat", "fortune_cat", "thief_cat", "clown_cat", "bongo_cat", "cookie_cat", "quiet_cat", "police_cat",
	"amogus_cat", "fisher_cat", "catjam", "love_cat", "laser_pointer_cat", "stretch_cat", "spock_cat", "popcorn_cat",
	"maracas_cat", "headphone_cat", "coder_cat", "spy_cat", "rave_cat", "knife_cat", "super_saiyan_cat", "photographer_cat",
	"coffee_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat", "dj_cat",
	"trampoline_cat", "bug_catcher", "shrodinger_cat", "stonk_cat", "pokemaster_cat", "copy_cat", "tnr_cat", "pirate_cat", "princess_donut", "bamboozle_cat", "hangry_cat", "gambler_cat", "vampire_cat", "gambler_2d6_cat",
]

const ALL_STAR_CATS: Array[String] = [
	"nyan_cat", "meowth", "alien_cat", "party_cat", "astronaut_cat", "hero_cat", "box_cat", "ghostbuster_cat", "kirby_cat", "cowboy_cat", "cat_al_gaib",
]

var sim: GameSimulatorScript

func _initialize() -> void:
	call_deferred("_run")

func _parse_args() -> Dictionary:
	var raw = OS.get_cmdline_user_args()
	var opts := {
		"study": "all", # individual | early_cash | combos | stars | scenario | all
		"scenario_num": -1, # 1..10 when study == scenario
		"out_path": "",
		"seed": 2026,
		"max_days": GameConstants.MAX_DAYS,
	}
	var i = 0
	while i < raw.size():
		match raw[i]:
			"--study":
				if i + 1 < raw.size():
					opts["study"] = raw[i + 1]
					i += 1
			"--scenario":
				if i + 1 < raw.size():
					opts["scenario_num"] = int(raw[i + 1])
					i += 1
			"--out":
				if i + 1 < raw.size():
					opts["out_path"] = raw[i + 1]
					i += 1
			"--seed":
				if i + 1 < raw.size():
					opts["seed"] = int(raw[i + 1])
					i += 1
			"--max-days":
				if i + 1 < raw.size():
					opts["max_days"] = maxi(1, int(raw[i + 1]))
					i += 1
		i += 1
	return opts

func _make_strategy(
	p_name: String,
	plan: Array[Dictionary],
	p_strict: bool = true,
	p_star_cat: String = "party_cat",
	p_buy_star_early: bool = false,
	p_min_cash: int = 0,
	p_max_tower: int = 99
) -> SimStrategyScript:
	var st = SimStrategyScript.new()
	st.name = p_name
	st.buy_plan = plan
	st.day_policy = "risk_threshold"
	st.max_bust_risk = 0.25
	st.use_abilities = true
	st.strict_order = p_strict
	st.auto_star_fallback = true
	st.fallback_star_cat = p_star_cat
	st.fallback_star_count = 99
	st.buy_star_immediately_when_affordable = p_buy_star_early
	st.upgrade_tower = true
	st.max_tower_size = p_max_tower
	st.min_cash_reserve = p_min_cash
	return st

func _plan_from_pairs(pairs: Array) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	for p in pairs:
		res.append({"cat": str(p[0]), "count": int(p[1])})
	return res

func _clone_plan(raw_plan: Array) -> Array[Dictionary]:
	var res: Array[Dictionary] = []
	for step in raw_plan:
		res.append({"cat": str(step["cat"]), "count": int(step["count"])})
	return res

func _plan_key(plan: Array[Dictionary], strict: bool, star_cat: String, buy_early: bool, min_cash: int) -> String:
	var parts: Array[String] = []
	for step in plan:
		parts.append("%s:%d" % [step["cat"], int(step["count"])])
	return "%s|%d|%s|%d|%d" % [",".join(parts), 1 if strict else 0, star_cat, 1 if buy_early else 0, min_cash]

func _eval_candidate(
	plan: Array[Dictionary],
	trials: int,
	scenario_id: int,
	strict: bool,
	star_cat: String,
	buy_early: bool,
	min_cash: int,
	seed_val: int,
	max_tower: int = 99
) -> Dictionary:
	var st = _make_strategy("cand", plan, strict, star_cat, buy_early, min_cash, max_tower)
	var res = sim.run_batch(st, trials, scenario_id, [], seed_val)
	return {
		"plan": plan.duplicate(true),
		"plan_summary": res["plan_summary"],
		"strict": strict,
		"star_cat": star_cat,
		"buy_star_early": buy_early,
		"min_cash": min_cash,
		"max_tower": max_tower,
		"win_rate_pct": res["win_rate_pct"],
		"ci_95_pct": res["ci_95_pct"],
		"wins": res["wins"],
		"trials": trials,
		"avg_win_day": res["avg_win_day"],
		"median_win_day": res["median_win_day"],
		"bust_rate_pct": res["bust_rate_pct"],
		"avg_ious": res["avg_ious"],
		"avg_final_tower": res["avg_final_tower"],
		"avg_final_deck": res["avg_final_deck"],
		"avg_stars_owned": res["avg_stars_owned"],
		"avg_fourth_star_day": res["avg_fourth_star_day"],
		"pct_reached_4_stars": res["pct_reached_4_stars"],
		"losses_under_4_stars": res["losses_under_4_stars"],
		"losses_had_4_stars": res["losses_had_4_stars"],
	}

func _score_candidate(r: Dictionary) -> float:
	# Primary objective: maximize win rate; tie-break by faster clear day and higher 4-star rate
	var wr = float(r["win_rate_pct"])
	var speed_bonus = (float(sim.max_days + 1) - float(r["avg_win_day"])) * 0.08 if float(r["avg_win_day"]) > 0.0 else 0.0
	var star_bonus = float(r["pct_reached_4_stars"]) * 0.005
	return wr + speed_bonus + star_bonus

# =====================================================================
# STUDY 1: Individual Normal Cat Screening (all 36 cats + Party Cat)
# =====================================================================
func _run_study_individual(base_seed: int) -> Dictionary:
	var t0 = Time.get_ticks_msec()
	var per_cat: Array[Dictionary] = []

	# Also run 540 random 3-cat decks (each cat appears ~45 times) to measure average marginal win rate
	var rng = RandomNumberGenerator.new()
	rng.seed = base_seed + 101
	var rand_sum: Dictionary = {}
	var rand_cnt: Dictionary = {}
	var rand_top_hits: Dictionary = {}
	for k in ALL_NORMAL_CATS:
		rand_sum[k] = 0.0
		rand_cnt[k] = 0
		rand_top_hits[k] = 0

	var random_deck_results: Array[Dictionary] = []
	for i in range(540):
		var picked: Array[String] = []
		while picked.size() < 3:
			var cand = ALL_NORMAL_CATS[rng.randi_range(0, ALL_NORMAL_CATS.size() - 1)]
			if not (cand in picked):
				picked.append(cand)
		# Sort cheaper/cash cats earlier as a sensible neutral ordering
		picked.sort_custom(func(a, b):
			var ta = sim.load_cat_template(a)
			var tb = sim.load_cat_template(b)
			var sa = (10 if ta.cash > 0 else 0) - ta.cost
			var sb = (10 if tb.cash > 0 else 0) - tb.cost
			return sa > sb
		)
		var plan = _plan_from_pairs([[picked[0], 3], [picked[1], 3], [picked[2], 3]])
		var r = _eval_candidate(plan, 60, -1, false, "party_cat", false, 0, base_seed + 5000 + i * 71)
		random_deck_results.append({"cats": picked, "wr": r["win_rate_pct"]})
		for k in picked:
			rand_sum[k] += float(r["win_rate_pct"])
			rand_cnt[k] += 1
			if float(r["win_rate_pct"]) >= 65.0:
				rand_top_hits[k] += 1

	var overall_rand_avg = 0.0
	for rd in random_deck_results:
		overall_rand_avg += float(rd["wr"])
	overall_rand_avg /= float(maxi(1, random_deck_results.size()))

	for idx in range(ALL_NORMAL_CATS.size()):
		var k = ALL_NORMAL_CATS[idx]
		var tmpl = sim.load_cat_template(k)
		var solo = _eval_candidate(_plan_from_pairs([[k, 4]]), 200, -1, true, "party_cat", false, 0, base_seed + idx * 13)

		var wf_a = _eval_candidate(_plan_from_pairs([["fortune_cat", 3], [k, 3]]), 200, -1, false, "party_cat", false, 0, base_seed + 1000 + idx * 17)
		var wf_b = _eval_candidate(_plan_from_pairs([[k, 3], ["fortune_cat", 3]]), 200, -1, false, "party_cat", false, 0, base_seed + 1000 + idx * 17)
		var with_cash = wf_a if float(wf_a["win_rate_pct"]) >= float(wf_b["win_rate_pct"]) else wf_b

		var wp_a = _eval_candidate(_plan_from_pairs([[k, 3], ["chef_cat", 3]]), 200, -1, false, "party_cat", false, 0, base_seed + 2000 + idx * 19)
		var wp_b = _eval_candidate(_plan_from_pairs([["chef_cat", 3], [k, 3]]), 200, -1, false, "party_cat", false, 0, base_seed + 2000 + idx * 19)
		var with_pop = wp_a if float(wp_a["win_rate_pct"]) >= float(wp_b["win_rate_pct"]) else wp_b

		var r_avg = float(rand_sum[k]) / float(maxi(1, int(rand_cnt[k])))
		var r_lift = r_avg - overall_rand_avg
		var composite = float(solo["win_rate_pct"]) * 0.25 + float(with_cash["win_rate_pct"]) * 0.30 + float(with_pop["win_rate_pct"]) * 0.25 + r_avg * 0.20

		per_cat.append({
			"key": k,
			"name": tmpl.name,
			"cost": tmpl.cost,
			"pop": tmpl.popularity,
			"cash": tmpl.cash,
			"noise": tmpl.trouble,
			"ability_type": tmpl.ability_type,
			"solo_wr": solo["win_rate_pct"],
			"with_fortune_wr": with_cash["win_rate_pct"],
			"with_chef_wr": with_pop["win_rate_pct"],
			"random_3cat_avg_wr": r_avg,
			"random_3cat_lift": r_lift,
			"random_appearances": int(rand_cnt[k]),
			"random_65plus_hits": int(rand_top_hits[k]),
			"composite_score": composite,
		})

	per_cat.sort_custom(func(a, b): return float(a["composite_score"]) > float(b["composite_score"]))
	return {
		"study": "individual_cats",
		"overall_random_3cat_avg_wr": overall_rand_avg,
		"cats": per_cat,
		"elapsed_ms": Time.get_ticks_msec() - t0,
	}

# =====================================================================
# STUDY 2: Early Cash Hypothesis & Tower Capacity Impact
# =====================================================================
func _run_study_early_cash(base_seed: int) -> Dictionary:
	var t0 = Time.get_ticks_msec()
	var trials = 800

	var experiments: Array[Dictionary] = [
		# Compare Cash-first vs Cheap-Pop-first vs Quiet-first vs No-Cash (all with Party Cat)
		{"group": "opener_order", "label": "Cash First: Coder×3 -> Quiet×2 -> Chef×3", "plan": [["coder_cat", 3], ["quiet_cat", 2], ["chef_cat", 3]], "strict": true},
		{"group": "opener_order", "label": "Cash First: Cookie×3 -> Quiet×2 -> Chef×3", "plan": [["cookie_cat", 3], ["quiet_cat", 2], ["chef_cat", 3]], "strict": true},
		{"group": "opener_order", "label": "Cash First: Fortune×3 -> Quiet×2 -> Chef×3", "plan": [["fortune_cat", 3], ["quiet_cat", 2], ["chef_cat", 3]], "strict": true},
		{"group": "opener_order", "label": "Cash First: Stonk×3 -> Quiet×2 -> Chef×3", "plan": [["stonk_cat", 3], ["quiet_cat", 2], ["chef_cat", 3]], "strict": true},
		{"group": "opener_order", "label": "Cash First: Thief×3 -> Quiet×2 -> Chef×3", "plan": [["thief_cat", 3], ["quiet_cat", 2], ["chef_cat", 3]], "strict": true},
		{"group": "opener_order", "label": "Cash First: Maracas×3 -> Quiet×2 -> Chef×3", "plan": [["maracas_cat", 3], ["quiet_cat", 2], ["chef_cat", 3]], "strict": true},
		{"group": "opener_order", "label": "Pop First: Chef×2 -> Fortune×3 -> Quiet×2", "plan": [["chef_cat", 2], ["fortune_cat", 3], ["quiet_cat", 2]], "strict": true},
		{"group": "opener_order", "label": "Pop First: Bongo×2 -> Fortune×3 -> Quiet×2", "plan": [["bongo_cat", 2], ["fortune_cat", 3], ["quiet_cat", 2]], "strict": true},
		{"group": "opener_order", "label": "Pop First: Stretch×2 -> Fortune×3 -> Quiet×2", "plan": [["stretch_cat", 2], ["fortune_cat", 3], ["quiet_cat", 2]], "strict": true},
		{"group": "opener_order", "label": "Pop First: Love×2 -> Fortune×3 -> Quiet×2", "plan": [["love_cat", 2], ["fortune_cat", 3], ["quiet_cat", 2]], "strict": true},
		{"group": "opener_order", "label": "Quiet First: Quiet×2 -> Fortune×3 -> Chef×3", "plan": [["quiet_cat", 2], ["fortune_cat", 3], ["chef_cat", 3]], "strict": true},
		{"group": "opener_order", "label": "No Cash Cats: Bongo×3 -> Quiet×3 -> CatJam×4", "plan": [["bongo_cat", 3], ["quiet_cat", 3], ["catjam", 4]], "strict": false},
		{"group": "opener_order", "label": "No Cash Cats: Love×3 -> Quiet×3 -> Rave×3", "plan": [["love_cat", 3], ["quiet_cat", 3], ["rave_cat", 3]], "strict": false},
		{"group": "opener_order", "label": "No Cash Cats: Chef×3 -> Quiet×3 -> Stretch×3", "plan": [["chef_cat", 3], ["quiet_cat", 3], ["stretch_cat", 3]], "strict": false},
		{"group": "opener_order", "label": "No Cash Cats: Fisher×3 -> Quiet×2 -> Bongo×3", "plan": [["fisher_cat", 3], ["quiet_cat", 2], ["bongo_cat", 3]], "strict": false},
		{"group": "opener_order", "label": "Pure Cash Rush: Cookie×4 -> Fortune×3", "plan": [["cookie_cat", 4], ["fortune_cat", 3]], "strict": false},
		{"group": "opener_order", "label": "Pure Cash Rush: Coder×4 -> Fortune×3", "plan": [["coder_cat", 4], ["fortune_cat", 3]], "strict": false},
	]

	var opener_results: Array[Dictionary] = []
	for i in range(experiments.size()):
		var ex = experiments[i]
		var r = _eval_candidate(_plan_from_pairs(ex["plan"]), trials, -1, bool(ex["strict"]), "party_cat", false, 0, base_seed + i * 37)
		r["label"] = ex["label"]
		opener_results.append(r)
	opener_results.sort_custom(func(a, b): return float(a["win_rate_pct"]) > float(b["win_rate_pct"]))

	# Tower size cap sensitivity on a strong Fortune+Quiet+Rave deck
	var tower_caps: Array[Dictionary] = []
	for cap in [5, 7, 9, 11, 13, 16, 20, 99]:
		var r = _eval_candidate(
			_plan_from_pairs([["fortune_cat", 3], ["quiet_cat", 3], ["rave_cat", 3]]),
			trials, -1, false, "party_cat", false, 0, base_seed + 9900 + cap, cap
		)
		r["tower_cap"] = cap
		tower_caps.append(r)

	return {
		"study": "early_cash",
		"opener_results": opener_results,
		"tower_cap_sensitivity": tower_caps,
		"elapsed_ms": Time.get_ticks_msec() - t0,
	}

# =====================================================================
# STUDY 3: Best & Worst 3–5 Cat Combos (Normal Cats + Neutral Party Cat)
# =====================================================================
func _run_study_combos(base_seed: int) -> Dictionary:
	var t0 = Time.get_ticks_msec()
	var rng = RandomNumberGenerator.new()
	rng.seed = base_seed + 303

	var seen_keys: Dictionary = {}
	var candidates: Array[Dictionary] = [] # { cats: Array[String], plan, strict, wr, ... }

	# Curated archetype seeds (3, 4, and 5 cats) + broad random coverage
	var seeded_plans: Array = [
		# 3-cat archetypes
		[["cookie_cat", 4], ["quiet_cat", 3], ["catjam", 4]],
		[["cookie_cat", 4], ["quiet_cat", 2], ["love_cat", 3]],
		[["cookie_cat", 3], ["quiet_cat", 3], ["rave_cat", 3]],
		[["cookie_cat", 4], ["headphone_cat", 3], ["love_cat", 3]],
		[["coder_cat", 4], ["quiet_cat", 3], ["rave_cat", 3]],
		[["coder_cat", 4], ["quiet_cat", 3], ["love_cat", 3]],
		[["coder_cat", 3], ["quiet_cat", 2], ["bongo_cat", 3]],
		[["coder_cat", 3], ["therapist_cat", 2], ["dj_cat", 2]],
		[["fortune_cat", 4], ["quiet_cat", 4], ["rave_cat", 4]],
		[["fortune_cat", 3], ["quiet_cat", 2], ["love_cat", 4]],
		[["fortune_cat", 3], ["quiet_cat", 2], ["catjam", 4]],
		[["fortune_cat", 3], ["bongo_cat", 3], ["quiet_cat", 3]],
		[["bongo_cat", 2], ["cookie_cat", 4], ["quiet_cat", 3]],
		[["bongo_cat", 2], ["coder_cat", 4], ["quiet_cat", 3]],
		[["bongo_cat", 2], ["stonk_cat", 3], ["quiet_cat", 3]],
		[["stretch_cat", 2], ["cookie_cat", 4], ["quiet_cat", 3]],
		[["stretch_cat", 2], ["coder_cat", 3], ["love_cat", 3]],
		[["love_cat", 3], ["cookie_cat", 4], ["quiet_cat", 3]],
		[["love_cat", 3], ["coder_cat", 3], ["king_cat", 3]],
		[["maracas_cat", 4], ["quiet_cat", 3], ["rave_cat", 3]],
		[["maracas_cat", 4], ["quiet_cat", 3], ["love_cat", 3]],
		[["maracas_cat", 3], ["therapist_cat", 2], ["king_cat", 2]],
		[["shrodinger_cat", 4], ["quiet_cat", 2], ["love_cat", 3]],
		[["shrodinger_cat", 4], ["cookie_cat", 3], ["quiet_cat", 2]],
		[["fisher_cat", 3], ["cookie_cat", 4], ["quiet_cat", 2]],
		[["fisher_cat", 2], ["coder_cat", 3], ["love_cat", 3]],
		[["amogus_cat", 3], ["cookie_cat", 4], ["love_cat", 3]],
		[["thief_cat", 3], ["bongo_cat", 3], ["quiet_cat", 3]],
		[["stonk_cat", 3], ["quiet_cat", 2], ["rave_cat", 3]],
		[["stonk_cat", 3], ["bongo_cat", 3], ["quiet_cat", 3]],
		[["cookie_cat", 4], ["trampoline_cat", 2], ["quiet_cat", 2]],
		[["cookie_cat", 4], ["pokemaster_cat", 2], ["quiet_cat", 2]],
		[["cookie_cat", 4], ["photographer_cat", 2], ["quiet_cat", 2]],
		[["cookie_cat", 4], ["bug_catcher", 3], ["quiet_cat", 2]],
		[["cookie_cat", 4], ["police_cat", 2], ["love_cat", 3]],
		[["cookie_cat", 3], ["witch_cat", 2], ["coffee_cat", 2]],
		[["cookie_cat", 3], ["photographer_cat", 3], ["coffee_cat", 3]],
		[["quiet_cat", 4], ["dj_cat", 3], ["rave_cat", 3]],
		[["bongo_cat", 3], ["dj_cat", 3], ["rave_cat", 3]],
		[["cookie_cat", 4], ["dj_cat", 2], ["rave_cat", 3]],
		[["chef_cat", 3], ["fortune_cat", 3], ["quiet_cat", 2]],
		[["clown_cat", 3], ["cookie_cat", 3], ["quiet_cat", 2]],
		[["popcorn_cat", 3], ["cookie_cat", 3], ["quiet_cat", 2]],
		# 4-cat archetypes
		[["cookie_cat", 3], ["therapist_cat", 3], ["photographer_cat", 4], ["coffee_cat", 2]],
		[["stonk_cat", 3], ["quiet_cat", 3], ["photographer_cat", 3], ["coffee_cat", 3]],
		[["fortune_cat", 3], ["quiet_cat", 3], ["photographer_cat", 3], ["coffee_cat", 3]],
		[["shrodinger_cat", 3], ["quiet_cat", 3], ["photographer_cat", 3], ["coffee_cat", 3]],
		[["cookie_cat", 4], ["quiet_cat", 2], ["love_cat", 3], ["fisher_cat", 2]],
		[["cookie_cat", 4], ["quiet_cat", 2], ["love_cat", 3], ["trampoline_cat", 2]],
		[["cookie_cat", 4], ["quiet_cat", 2], ["catjam", 4], ["fisher_cat", 2]],
		[["cookie_cat", 3], ["coder_cat", 3], ["quiet_cat", 3], ["love_cat", 3]],
		[["cookie_cat", 4], ["quiet_cat", 3], ["rave_cat", 3], ["dj_cat", 2]],
		[["bongo_cat", 2], ["coder_cat", 3], ["quiet_cat", 3], ["love_cat", 3]],
		[["stretch_cat", 2], ["cookie_cat", 4], ["quiet_cat", 2], ["trampoline_cat", 2]],
		[["maracas_cat", 3], ["cookie_cat", 3], ["quiet_cat", 3], ["king_cat", 2]],
		[["coder_cat", 3], ["quiet_cat", 2], ["king_cat", 2], ["trampoline_cat", 2]],
		# 5-cat archetypes
		[["cookie_cat", 3], ["coder_cat", 2], ["quiet_cat", 3], ["love_cat", 2], ["trampoline_cat", 2]],
		[["stretch_cat", 2], ["cookie_cat", 3], ["quiet_cat", 2], ["fisher_cat", 2], ["trampoline_cat", 2]],
	]

	# Add 180 random 3-cat, 90 random 4-cat, and 60 random 5-cat decks for broad unbiased discovery (including worst combos!)
	for size_spec in [[3, 180], [4, 90], [5, 60]]:
		var k_size: int = int(size_spec[0])
		var n_samples: int = int(size_spec[1])
		for _s in range(n_samples):
			var picked: Array[String] = []
			while picked.size() < k_size:
				var ck = ALL_NORMAL_CATS[rng.randi_range(0, ALL_NORMAL_CATS.size() - 1)]
				if not (ck in picked):
					picked.append(ck)
			picked.sort_custom(func(a, b):
				var ta = sim.load_cat_template(a)
				var tb = sim.load_cat_template(b)
				var sa = (10 if ta.cash > 0 else 0) - ta.cost
				var sb = (10 if tb.cash > 0 else 0) - tb.cost
				return sa > sb
			)
			var pairs: Array = []
			for ck in picked:
				pairs.append([ck, 2 if k_size >= 4 else 3])
			seeded_plans.append(pairs)

	# Stage 1: Screen all candidates at 80 trials
	for idx in range(seeded_plans.size()):
		var plan = _plan_from_pairs(seeded_plans[idx])
		var key = _plan_key(plan, false, "party_cat", false, 0)
		if seen_keys.has(key):
			continue
		seen_keys[key] = true
		var r = _eval_candidate(plan, 80, -1, false, "party_cat", false, 0, base_seed + idx * 29)
		r["combo_size"] = plan.size()
		candidates.append(r)

	# Stage 2: Local mutation / hill-climb around top 10 combos of each size (3, 4, 5)
	var refined: Array[Dictionary] = []
	for target_sz in [3, 4, 5]:
		var bucket: Array[Dictionary] = []
		for c in candidates:
			if int(c["combo_size"]) == target_sz:
				bucket.append(c)
		bucket.sort_custom(func(a, b): return _score_candidate(a) > _score_candidate(b))

		var top_seeds = bucket.slice(0, mini(8, bucket.size()))
		for s_idx in range(top_seeds.size()):
			var base_plan: Array[Dictionary] = _clone_plan(top_seeds[s_idx]["plan"])
			# Try strict vs opportunistic and tweaking copy counts ±1
			var variants: Array[Dictionary] = [
				{"plan": _clone_plan(base_plan), "strict": false},
				{"plan": _clone_plan(base_plan), "strict": true},
			]
			for pos in range(base_plan.size()):
				for delta in [-1, 1]:
					var np := _clone_plan(base_plan)
					var nc = clampi(int(np[pos]["count"]) + delta, 1, 4)
					if nc != int(np[pos]["count"]):
						np[pos]["count"] = nc
						variants.append({"plan": np, "strict": false})
			for v_idx in range(variants.size()):
				var vp := _clone_plan(variants[v_idx]["plan"])
				var vstrict = bool(variants[v_idx]["strict"])
				var vk = _plan_key(vp, vstrict, "party_cat", false, 0)
				if seen_keys.has(vk) and v_idx > 0:
					continue
				seen_keys[vk] = true
				var rr = _eval_candidate(vp, 180, -1, vstrict, "party_cat", false, 0, base_seed + 80000 + target_sz * 1000 + s_idx * 50 + v_idx)
				rr["combo_size"] = target_sz
				refined.append(rr)

	# Combine and confirm Top 6 Best for each size (3, 4, 5) + Bottom 10 Worst at 500-800 trials
	var all_evaluated: Array[Dictionary] = []
	all_evaluated.append_array(candidates)
	all_evaluated.append_array(refined)
	var best_by_size: Dictionary = {}
	for sz in [3, 4, 5]:
		var b: Array[Dictionary] = []
		var seen_catsets: Dictionary = {}
		for c in all_evaluated:
			if int(c["combo_size"]) == sz:
				b.append(c)
		b.sort_custom(func(a, b2): return _score_candidate(a) > _score_candidate(b2))
		var top_confirmed: Array[Dictionary] = []
		for item in b:
			var cat_names: Array[String] = []
			for st in item["plan"]:
				cat_names.append(str(st["cat"]))
			cat_names.sort()
			var cset_key = ",".join(cat_names)
			if seen_catsets.has(cset_key):
				continue
			seen_catsets[cset_key] = true
			var conf = _eval_candidate(_clone_plan(item["plan"]), 800, -1, bool(item["strict"]), "party_cat", false, 0, base_seed + 99000 + sz * 100 + top_confirmed.size())
			conf["combo_size"] = sz
			top_confirmed.append(conf)
			if top_confirmed.size() >= 6:
				break
		top_confirmed.sort_custom(func(a, b2): return _score_candidate(a) > _score_candidate(b2))
		best_by_size[str(sz)] = top_confirmed

	# Worst combos (from the unbiased random sample, confirmed at 500 trials)
	var worst_pool: Array[Dictionary] = []
	worst_pool.append_array(candidates)
	worst_pool.sort_custom(func(a, b2): return _score_candidate(a) < _score_candidate(b2))
	var worst_confirmed: Array[Dictionary] = []
	var seen_worst: Dictionary = {}
	for item in worst_pool:
		var cat_names: Array[String] = []
		for st in item["plan"]:
			cat_names.append(str(st["cat"]))
		cat_names.sort()
		var ck = ",".join(cat_names)
		if seen_worst.has(ck):
			continue
		seen_worst[ck] = true
		var conf = _eval_candidate(_clone_plan(item["plan"]), 500, -1, bool(item["strict"]), "party_cat", false, 0, base_seed + 120000 + worst_confirmed.size())
		conf["combo_size"] = int(item["combo_size"])
		worst_confirmed.append(conf)
		if worst_confirmed.size() >= 10:
			break
	worst_confirmed.sort_custom(func(a, b2): return _score_candidate(a) < _score_candidate(b2))

	return {
		"study": "combos_3_to_5",
		"total_evaluated": all_evaluated.size(),
		"best_by_size": best_by_size,
		"worst_combos": worst_confirmed,
		"elapsed_ms": Time.get_ticks_msec() - t0,
	}

# =====================================================================
# STUDY 4: All 9 Star Cats Head-to-Head Benchmark
# =====================================================================
func _run_study_stars(base_seed: int) -> Dictionary:
	var t0 = Time.get_ticks_msec()
	var cores: Array[Dictionary] = [
		{"id": "rich_balanced", "label": "Balanced Cash+Pop (Cookie×3, Fortune×2, Quiet×2)", "plan": [["cookie_cat", 3], ["fortune_cat", 2], ["quiet_cat", 2]]},
		{"id": "low_cash", "label": "Low-Cash Deck (Chef×3, Quiet×2, Bongo×2)", "plan": [["chef_cat", 3], ["quiet_cat", 2], ["bongo_cat", 2]]},
		{"id": "noisy_high_pop", "label": "Noisy High-Pop (Bongo×3, Cookie×3, Rave×2)", "plan": [["bongo_cat", 3], ["cookie_cat", 3], ["rave_cat", 2]]},
	]
	var results: Array[Dictionary] = []
	for s_idx in range(ALL_STAR_CATS.size()):
		var sk = ALL_STAR_CATS[s_idx]
		var tmpl = sim.load_cat_template(sk)
		var entry: Dictionary = {
			"key": sk,
			"name": tmpl.name,
			"cost": tmpl.cost,
			"pop": tmpl.popularity,
			"cash": tmpl.cash,
			"noise": tmpl.trouble,
			"ability_type": tmpl.ability_type,
			"cores": {},
		}
		var avg_wr = 0.0
		var avg_day = 0.0
		var day_cnt = 0
		for c_idx in range(cores.size()):
			var core = cores[c_idx]
			var r = _eval_candidate(_plan_from_pairs(core["plan"]), 800, -1, false, sk, false, 0, base_seed + s_idx * 100 + c_idx * 13)
			entry["cores"][core["id"]] = r
			avg_wr += float(r["win_rate_pct"])
			if float(r["avg_win_day"]) > 0.0:
				avg_day += float(r["avg_win_day"])
				day_cnt += 1
		entry["avg_wr"] = avg_wr / float(cores.size())
		entry["avg_win_day"] = (avg_day / float(day_cnt)) if day_cnt > 0 else 0.0
		results.append(entry)

	results.sort_custom(func(a, b): return float(a["avg_wr"]) > float(b["avg_wr"]))
	return {
		"study": "star_cats",
		"star_cats": results,
		"elapsed_ms": Time.get_ticks_msec() - t0,
	}

# =====================================================================
# STUDY 5: Per-Scenario Buy-Order Optimizer (Role-Seeded + Diverse Beam)
# =====================================================================
func _arch_key(plan: Array[Dictionary], star_k: String) -> String:
	var seen_c: Dictionary = {}
	var cnames: Array[String] = []
	for st in plan:
		var ck := str(st["cat"])
		if not seen_c.has(ck):
			seen_c[ck] = true
			cnames.append(ck)
	cnames.sort()
	return "%s|%s" % [",".join(cnames), star_k]

func _top_distinct_archetypes(pool_list: Array[Dictionary], limit: int) -> Array[Dictionary]:
	var sorted: Array[Dictionary] = []
	sorted.append_array(pool_list)
	sorted.sort_custom(func(a, b): return _score_candidate(a) > _score_candidate(b))
	var out: Array[Dictionary] = []
	var seen_a: Dictionary = {}
	for item in sorted:
		var ak = _arch_key(_clone_plan(item["plan"]), str(item["star_cat"]))
		if seen_a.has(ak):
			continue
		seen_a[ak] = true
		out.append(item)
		if out.size() >= limit:
			break
	return out

func _default_copies_for_cat(cat_key: String, role: String = "") -> int:
	if cat_key in ["catjam", "amogus_cat", "knife_cat", "vampire_cat", "hangry_cat"]:
		return 4
	if role == "add":
		return 2
	return 3

func _run_study_scenario(scenario_num: int, base_seed: int) -> Dictionary:
	var t0 = Time.get_ticks_msec()
	var sid: int = GameConstants.PRESET_SCENARIO_IDS[scenario_num - 1]
	var pool: Array[String] = sim.get_scenario_pool_keys(sid)

	var normals: Array[String] = []
	var stars: Array[String] = []
	for k in pool:
		var t = sim.load_cat_template(k)
		if t.star:
			stars.append(k)
		else:
			normals.append(k)
	stars.sort_custom(func(a, b): return sim.load_cat_template(a).cost < sim.load_cat_template(b).cost)

	# Classify normal cats by tactical role so 3-piece Cash + Pop + Control engines are seeded directly
	var cash_cats: Array[String] = []
	var pop_cats: Array[String] = []
	var ctrl_cats: Array[String] = []
	var quiet_cats: Array[String] = []
	for k in normals:
		var t = sim.load_cat_template(k)
		if t.cash > 0 or t.ability_type in [Cat.AbilityType.SHAKE_MARACAS, Cat.AbilityType.GAMBLE, Cat.AbilityType.GAMBLE_2D6] or k in ["dj_cat", "shrodinger_cat"]:
			cash_cats.append(k)
		if t.popularity >= 2 or t.ability_type in [
			Cat.AbilityType.SCORE_POP, Cat.AbilityType.EXTRA, Cat.AbilityType.EXTRA_2,
			Cat.AbilityType.SCORE_CAT, Cat.AbilityType.BUFF_CAT, Cat.AbilityType.SUMMON_POKEMON,
			Cat.AbilityType.VAMPIRE_BITE
		] or k in ["shrodinger_cat", "copy_cat"]:
			pop_cats.append(k)
		if t.trouble < 0 or t.ability_type in [
			Cat.AbilityType.SILENCE_CATS, Cat.AbilityType.BOOT, Cat.AbilityType.BOOT_RANDOM_ADJACENT, Cat.AbilityType.PEEK,
			Cat.AbilityType.FETCH, Cat.AbilityType.STAR_SWAP, Cat.AbilityType.TELEPORT,
			Cat.AbilityType.REFRESH_CATS, Cat.AbilityType.COPY_CAT, Cat.AbilityType.REMOVE_CAT,
			Cat.AbilityType.SCORE_AND_RETURN
		]:
			ctrl_cats.append(k)
		if t.trouble < 0:
			quiet_cats.append(k)

	var seen: Dictionary = {}
	var eval_counter: Array[int] = [0]

	var eval_unique = func(plan: Array[Dictionary], trials: int, strict: bool, star_k: String, buy_early: bool, min_cash: int, s_offset: int) -> Dictionary:
		var key = _plan_key(plan, strict, star_k, buy_early, min_cash)
		if seen.has(key):
			return {}
		seen[key] = true
		eval_counter[0] += 1
		return _eval_candidate(plan, trials, sid, strict, star_k, buy_early, min_cash, base_seed + sid * 10000 + s_offset)

	var best_overall: Array[Dictionary] = []
	print("SCEN %d: cash=%d pop=%d ctrl=%d stars=%d" % [scenario_num, cash_cats.size(), pop_cats.size(), ctrl_cats.size(), stars.size()])

	# Stage 1A: Screen compact 1-cat rush cores & 2-cat cores (crucial for tight clocks like 20 days)
	var core_2_pool: Array[String] = []
	for k in normals:
		if k in cash_cats or k in quiet_cats or k in ["knife_cat", "therapist_cat", "pokemaster_cat", "super_saiyan_cat", "catjam", "love_cat", "king_cat", "coffee_cat", "photographer_cat", "bongo_cat", "chef_cat", "stretch_cat", "popcorn_cat", "bug_catcher", "wizard_cat", "spock_cat"]:
			if not (k in core_2_pool):
				core_2_pool.append(k)
	for k in core_2_pool:
		for sk in stars:
			for cnt in [3, 4]:
				var r_solo = eval_unique.call(_plan_from_pairs([[k, cnt]]), 50, true, sk, false, 0, eval_counter[0] * 5)
				if not r_solo.is_empty():
					best_overall.append(r_solo)
	for i in range(core_2_pool.size()):
		for j in range(i + 1, core_2_pool.size()):
			var a = core_2_pool[i]
			var b = core_2_pool[j]
			var ta = sim.load_cat_template(a)
			var tb = sim.load_cat_template(b)
			var first_k = a if (ta.cash > tb.cash or (ta.cash == tb.cash and ta.cost <= tb.cost)) else b
			var second_k = b if first_k == a else a
			for sk in stars:
				var r = eval_unique.call(_plan_from_pairs([[first_k, _default_copies_for_cat(first_k)], [second_k, _default_copies_for_cat(second_k)]]), 50, false, sk, false, 0, eval_counter[0] * 7)
				if not r.is_empty():
					best_overall.append(r)
				if sim.max_days <= 22:
					var r_lean = eval_unique.call(_plan_from_pairs([[first_k, 2], [second_k, 2]]), 50, true, sk, false, 0, eval_counter[0] * 7)
					if not r_lean.is_empty():
						best_overall.append(r_lean)

	# Stage 1B: Direct 3-Cat Role Triples (Cash + Pop + Control) — eliminates greedy 2-cat pruning blind spot!
	var tri_pool: Array[Dictionary] = []
	var seen_tri_sets: Dictionary = {}
	for ca in cash_cats:
		for po in pop_cats:
			if po == ca:
				continue
			for ct in ctrl_cats:
				if ct == ca or ct == po:
					continue
				var tnames: Array[String] = [ca, po, ct]
				tnames.sort()
				var tkey = ",".join(tnames)
				if seen_tri_sets.has(tkey):
					continue
				seen_tri_sets[tkey] = true

				var ca_cnt = _default_copies_for_cat(ca)
				var po_cnt = _default_copies_for_cat(po)
				var ct_cnt = _default_copies_for_cat(ct)
				for sk in stars:
					# Interleaved DJ + Quiet order (2 Quiet -> 3 DJ -> 4 Quiet -> Pop) when applicable
					if ca == "dj_cat" and ct in quiet_cats:
						var r_dj = eval_unique.call(_plan_from_pairs([[ct, 2], ["dj_cat", 3], [ct, 4], [po, po_cnt]]), 50, true, sk, false, 0, eval_counter[0] * 11)
						if not r_dj.is_empty():
							tri_pool.append(r_dj)
							best_overall.append(r_dj)
					# Standard strict economy-first order: Cash -> Pop -> Control (prevents cheap utility from blocking Fortune/Stonk!)
					var r1 = eval_unique.call(_plan_from_pairs([[ca, ca_cnt], [po, po_cnt], [ct, ct_cnt]]), 50, true, sk, false, 0, eval_counter[0] * 11)
					if not r1.is_empty():
						tri_pool.append(r1)
						best_overall.append(r1)
					# Also test opportunistic Cash -> Control -> Pop (helps Cookie/Spy/Stonk + Quiet/Librarian openers)
					var r2 = eval_unique.call(_plan_from_pairs([[ca, ca_cnt], [ct, ct_cnt], [po, po_cnt]]), 50, false, sk, false, 0, eval_counter[0] * 11)
					if not r2.is_empty():
						tri_pool.append(r2)
						best_overall.append(r2)

	# Stage 1C: Seed dedicated Active-Combo Triples (Barista + Photographer/PokeMaster/Witch/BugCatcher/Vampire/Gambler + Cash/Control)
	if "coffee_cat" in normals:
		for act_k in ["photographer_cat", "pokemaster_cat", "witch_cat", "bug_catcher", "vampire_cat", "gambler_cat", "gambler_2d6_cat"]:
			if not (act_k in normals):
				continue
			for sup_k in normals:
				if sup_k == "coffee_cat" or sup_k == act_k:
					continue
				if not (sup_k in cash_cats or sup_k in ctrl_cats or sup_k == "super_saiyan_cat"):
					continue
				for sk in stars:
					var r_ac = eval_unique.call(_plan_from_pairs([[sup_k, 3], [act_k, 3], ["coffee_cat", 2]]), 50, false, sk, false, 0, eval_counter[0] * 13)
					if not r_ac.is_empty():
						tri_pool.append(r_ac)
						best_overall.append(r_ac)

	# Stage 2A: Expand Top 10 DISTINCT 3-cat archetypes (+ top 4 2-cat cores) into 4-cat plans (75 trials)
	print("SCEN %d: Stage 1 done (evals=%d, ms=%d)" % [scenario_num, eval_counter[0], Time.get_ticks_msec() - t0])
	var expand_3_seeds = _top_distinct_archetypes(tri_pool, 10)
	var top_2_seeds = _top_distinct_archetypes(best_overall, 4)
	for s2 in top_2_seeds:
		if _clone_plan(s2["plan"]).size() == 2:
			expand_3_seeds.append(s2)

	var quad_pool: Array[Dictionary] = []
	for seed_idx in range(expand_3_seeds.size()):
		var seed_r = expand_3_seeds[seed_idx]
		var bp: Array[Dictionary] = _clone_plan(seed_r["plan"])
		var sk: String = str(seed_r["star_cat"])
		var b_strict: bool = bool(seed_r["strict"])
		var used := {}
		for st in bp:
			used[str(st["cat"])] = true
		for add_k in normals:
			if used.has(add_k):
				continue
			# Test all 4 canonical acquisition archetypes:
			# 1) Mid/Late 1x  2) Mid/Late 2x/4x  3) Early 1x  4) Early 4x (for top seeds)
			var late_counts: Array[int] = [1, 4]
			var def_add: int = _default_copies_for_cat(add_k, "add")
			if not (def_add in late_counts):
				late_counts.append(def_add)
			for cnt in late_counts:
				var np_end := _clone_plan(bp)
				np_end.append({"cat": add_k, "count": cnt})
				var rq1 = eval_unique.call(np_end, 75, b_strict, sk, false, 0, eval_counter[0] * 17)
				if not rq1.is_empty():
					quad_pool.append(rq1)
					best_overall.append(rq1)
				if b_strict and cnt == def_add:
					var rq2 = eval_unique.call(np_end, 75, false, sk, false, 0, eval_counter[0] * 17)
					if not rq2.is_empty():
						quad_pool.append(rq2)
						best_overall.append(rq2)
			# Early 1x and (for top 4 seeds) Early 4x: buy add_k first before core
			var early_counts: Array[int] = [1]
			if seed_idx < 4:
				early_counts.append(4)
			for ecnt in early_counts:
				var np_start: Array[Dictionary] = [{"cat": add_k, "count": ecnt}]
				for st in bp:
					np_start.append({"cat": str(st["cat"]), "count": int(st["count"])})
				var rq_e = eval_unique.call(np_start, 75, false, sk, false, 0, eval_counter[0] * 17)
				if not rq_e.is_empty():
					quad_pool.append(rq_e)
					best_overall.append(rq_e)

	# Stage 2B: Expand Top 5 DISTINCT 4-cat builds into 5-cat builds (including post-Star Fisher/Trampoline/Police!)
	var expand_4_seeds = _top_distinct_archetypes(quad_pool, 5)
	for seed_r in expand_4_seeds:
		var bp: Array[Dictionary] = _clone_plan(seed_r["plan"])
		var sk: String = str(seed_r["star_cat"])
		var b_strict: bool = bool(seed_r["strict"])
		var used := {}
		for st in bp:
			used[str(st["cat"])] = true
		for add_k in normals:
			if used.has(add_k):
				continue
			if not (add_k in ctrl_cats or add_k in pop_cats):
				continue
			var np5 := _clone_plan(bp)
			np5.append({"cat": add_k, "count": 2})
			var r5 = eval_unique.call(np5, 75, b_strict, sk, false, 0, eval_counter[0] * 19)
			if not r5.is_empty():
				best_overall.append(r5)
			# Also test adding Star-hunting utility AFTER buying 4 Stars (e.g. ... -> Party×4 -> Fisher×2 -> Party×∞)
			if add_k in ["fisher_cat", "trampoline_cat", "police_cat", "knife_cat", "laser_pointer_cat"]:
				var np_post := _clone_plan(bp)
				np_post.append({"cat": sk, "count": 4})
				np_post.append({"cat": add_k, "count": 2})
				np_post.append({"cat": sk, "count": 99})
				var r_post = eval_unique.call(np_post, 75, true, sk, false, 0, eval_counter[0] * 19)
				if not r_post.is_empty():
					best_overall.append(r_post)

	# Stage 3: Hill-climb Top 8 DISTINCT archetypes (strict, buy_star_early, min_cash, alt Star, copy counts 1..4, swaps, pruning)
	print("SCEN %d: Stage 2 done (evals=%d, ms=%d)" % [scenario_num, eval_counter[0], Time.get_ticks_msec() - t0])
	var hill_pool: Array[Dictionary] = []
	var hill_seeds = _top_distinct_archetypes(best_overall, 8)
	for hs_idx in range(hill_seeds.size()):
		var hs = hill_seeds[hs_idx]
		var bp: Array[Dictionary] = _clone_plan(hs["plan"])
		var sk: String = str(hs["star_cat"])
		var best_local: Dictionary = hs
		var best_local_score: float = _score_candidate(hs)

		# 1. Tweak strict × buy_star_early
		for strict_opt in [false, true]:
			for early_opt in [false, true]:
				var r1 = eval_unique.call(bp, 140, strict_opt, sk, early_opt, 0, eval_counter[0] * 23)
				if not r1.is_empty():
					hill_pool.append(r1)
					if _score_candidate(r1) > best_local_score:
						best_local_score = _score_candidate(r1)
						best_local = r1

		var l_strict: bool = bool(best_local["strict"])
		var l_early: bool = bool(best_local["buy_star_early"])

		# 2. Cash reserve for negative-cash cats (Meowth/Librarian/Witch/Chef)
		if "meowth" in stars or "chef_cat" in normals or "witch_cat" in normals or "therapist_cat" in normals:
			for mc in [3, 5]:
				var r_cash = eval_unique.call(bp, 140, l_strict, sk, l_early, mc, eval_counter[0] * 23)
				if not r_cash.is_empty():
					hill_pool.append(r_cash)

		# 3. Alternate Star Cat in pool
		for alt_sk in stars:
			if alt_sk != sk:
				var r_alt = eval_unique.call(bp, 140, l_strict, alt_sk, l_early, 0, eval_counter[0] * 23)
				if not r_alt.is_empty():
					hill_pool.append(r_alt)

		# 4. Tweak each normal step's copy count (1..4) using best local strict/early flags
		for pos in range(bp.size()):
			var ck = str(bp[pos]["cat"])
			if sim.load_cat_template(ck).star:
				continue
			for cnt in [1, 2, 3, 4]:
				if cnt == int(bp[pos]["count"]):
					continue
				var np := _clone_plan(bp)
				np[pos]["count"] = cnt
				var rc = eval_unique.call(np, 140, l_strict, sk, l_early, 0, eval_counter[0] * 23)
				if not rc.is_empty():
					hill_pool.append(rc)

		# 5. Swap adjacent steps in order (testing both strict and best local flags)
		for pos in range(bp.size() - 1):
			if sim.load_cat_template(str(bp[pos]["cat"])).star or sim.load_cat_template(str(bp[pos + 1]["cat"])).star:
				continue
			var np := _clone_plan(bp)
			var tmp = np[pos]
			np[pos] = np[pos + 1]
			np[pos + 1] = tmp
			var rs = eval_unique.call(np, 140, true, sk, l_early, 0, eval_counter[0] * 23)
			if not rs.is_empty():
				hill_pool.append(rs)

		# 6. Try pruning 1 normal step (leaner tempo rush!)
		if bp.size() >= 2:
			for pos in range(bp.size()):
				if sim.load_cat_template(str(bp[pos]["cat"])).star:
					continue
				var np_pruned: Array[Dictionary] = []
				for j in range(bp.size()):
					if j != pos:
						np_pruned.append({"cat": str(bp[j]["cat"]), "count": int(bp[j]["count"])})
				if not np_pruned.is_empty():
					var rp = eval_unique.call(np_pruned, 140, l_strict, sk, l_early, 0, eval_counter[0] * 23)
					if not rp.is_empty():
						hill_pool.append(rp)

		# 7. Try interleaving a cheap early opener (e.g. Sus×2 or Sshhh×2 before expensive Cash cat)
		if bp.size() >= 3 and sim.load_cat_template(str(bp[0]["cat"])).cost >= 8:
			for pos in range(1, bp.size()):
				var ck = str(bp[pos]["cat"])
				var ct = sim.load_cat_template(ck)
				if not ct.star and ct.cost <= 5 and int(bp[pos]["count"]) >= 3:
					var np_int: Array[Dictionary] = [{"cat": ck, "count": 2}]
					for st in bp:
						np_int.append({"cat": str(st["cat"]), "count": int(st["count"])})
					var ri = eval_unique.call(np_int, 140, true, sk, l_early, 0, eval_counter[0] * 23)
					if not ri.is_empty():
						hill_pool.append(ri)
					break

		# 8. Top-5 Buy Order 1-for-1 Cat Substitution: swap each slot in a proven buy order for every other pool cat
		# (catches blind spots like Fortune -> Stonk/Gambler or CatJam -> Vampire×4 without needing to seed from scratch)
		if hs_idx < 5:
			var used_sub := {}
			for st in bp:
				used_sub[str(st["cat"])] = true
			for pos in range(bp.size()):
				if sim.load_cat_template(str(bp[pos]["cat"])).star:
					continue
				for sub_k in normals:
					if used_sub.has(sub_k):
						continue
					var sub_counts: Array[int] = [1, 4]
					var def_sub: int = _default_copies_for_cat(sub_k)
					if not (def_sub in sub_counts):
						sub_counts.append(def_sub)
					for scnt in sub_counts:
						var np_sub := _clone_plan(bp)
						np_sub[pos] = {"cat": sub_k, "count": scnt}
						var r_sub = eval_unique.call(np_sub, 75, l_strict, sk, l_early, 0, eval_counter[0] * 29)
						if not r_sub.is_empty():
							hill_pool.append(r_sub)

	# Stage 4: Re-evaluate top 6 DISTINCT cat-set archetypes at 1,000 trials for rock-solid CIs!
	print("SCEN %d: Stage 3 done (evals=%d, ms=%d)" % [scenario_num, eval_counter[0], Time.get_ticks_msec() - t0])
	var finalists_pool: Array[Dictionary] = []
	finalists_pool.append_array(best_overall)
	finalists_pool.append_array(hill_pool)
	var top_distinct = _top_distinct_archetypes(finalists_pool, 6)

	var confirmed: Array[Dictionary] = []
	for cand in top_distinct:
		var cplan := _clone_plan(cand["plan"])
		var cr = _eval_candidate(
			cplan, 1000, sid,
			bool(cand["strict"]), str(cand["star_cat"]), bool(cand["buy_star_early"]), int(cand["min_cash"]),
			base_seed + 500000 + sid * 1000 + confirmed.size() * 31
		)
		confirmed.append(cr)
	confirmed.sort_custom(func(a, b): return _score_candidate(a) > _score_candidate(b))

	return {
		"study": "scenario_opt",
		"max_days": sim.max_days,
		"scenario_num": scenario_num,
		"scenario_id": sid,
		"scenario_name": GameConstants.SCENARIO_NAMES.get(sid, "Scenario %d" % scenario_num),
		"difficulty": GameConstants.SCENARIO_DIFFICULTY.get(sid, ""),
		"pool_keys": pool,
		"star_cats": stars,
		"candidates_evaluated": eval_counter[0],
		"best": confirmed[0] if not confirmed.is_empty() else {},
		"top_builds": confirmed,
		"elapsed_ms": Time.get_ticks_msec() - t0,
	}

func _run() -> void:
	sim = GameSimulatorScript.new()
	var opts = _parse_args()
	sim.max_days = int(opts["max_days"])
	var out: Dictionary = {}
	var seed_val = int(opts["seed"])

	match str(opts["study"]):
		"individual":
			out = _run_study_individual(seed_val)
		"early_cash":
			out = _run_study_early_cash(seed_val)
		"combos":
			out = _run_study_combos(seed_val)
		"stars":
			out = _run_study_stars(seed_val)
		"scenario":
			out = _run_study_scenario(int(opts["scenario_num"]), seed_val)
		"all":
			out = {
				"individual": _run_study_individual(seed_val),
				"early_cash": _run_study_early_cash(seed_val),
				"combos": _run_study_combos(seed_val),
				"stars": _run_study_stars(seed_val),
				"scenarios": [],
			}
			for sn in range(1, 11):
				out["scenarios"].append(_run_study_scenario(sn, seed_val))

	var json_txt = JSON.stringify(out, "\t")
	if not str(opts["out_path"]).is_empty():
		var out_path := str(opts["out_path"])
		var base_dir := out_path.get_base_dir()
		if not base_dir.is_empty():
			DirAccess.make_dir_recursive_absolute(base_dir)
		var f = FileAccess.open(out_path, FileAccess.WRITE)
		if f != null:
			f.store_string(json_txt)
			f.close()
			print("SAVED_STUDY:", out_path, " (", out.get("elapsed_ms", 0), " ms)")
		else:
			printerr("Failed to write: " + out_path)
	else:
		print(json_txt)

	quit(0)
