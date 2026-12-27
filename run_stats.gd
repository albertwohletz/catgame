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
# Per-day timeline entries:
# {
#   "day": int,
#   "pop_earned": int,
#   "cash_earned": int,
#   "busted": bool,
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
@export var total_abilities_used: int = 0
@export var total_cats_booted: int = 0
@export var total_noise_cancelled: int = 0

static func get_canonical_cat_name(cat: Cat) -> String:
	if cat == null:
		return ""
	var raw: String = str(cat.name).strip_edges()
	if raw.begins_with("CopyCat ("):
		return "CopyCat"
	if raw.begins_with("Kirby ("):
		return "Kirby Cat"
	return raw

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
	if survived:
		risky_draws_survived += 1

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

func get_highlights(max_count: int = 3) -> Array[Dictionary]:
	var items: Array[Dictionary] = []

	var ab = get_ability_mvp()
	if not ab.is_empty():
		var uses: int = int(ab["value"])
		items.append({
			"id": "ability_mvp",
			"title": "ABILITY MVP",
			"name": str(ab["name"]),
			"detail": "%d use%s" % [uses, "" if uses == 1 else "s"],
			"badge_text": "",
			"cat": ab.get("cat", null),
			"accent": "purple",
		})

	if risky_draws_attempted > 0:
		var all_safe: bool = (risky_draws_survived == risky_draws_attempted)
		items.append({
			"id": "risked_busting",
			"title": "RISKED BUSTING",
			"name": "%d× at 2/3 Noise" % risky_draws_attempted,
			"detail": "All survived!" if all_safe else ("%d survived" % risky_draws_survived),
			"badge_text": "2/3",
			"cat": null,
			"accent": "green" if all_safe else "amber",
		})

	var booted = get_most_booted_cat()
	if not booted.is_empty():
		var kicks: int = int(booted["value"])
		items.append({
			"id": "most_booted",
			"title": "MOST BOOTED CAT",
			"name": str(booted["name"]),
			"detail": "%d× kicked" % kicks,
			"badge_text": "",
			"cat": booted.get("cat", null),
			"accent": "coral",
		})

	if items.size() < max_count:
		var culprit = get_top_troublemaker()
		if not culprit.is_empty():
			var busts: int = int(culprit["value"])
			items.append({
				"id": "troublemaker",
				"title": "BIGGEST TROUBLEMAKER",
				"name": str(culprit["name"]),
				"detail": "%d bust%s" % [busts, "" if busts == 1 else "s"],
				"badge_text": "",
				"cat": culprit.get("cat", null),
				"accent": "red",
			})

	if items.size() < max_count and total_noise_cancelled >= 3:
		var keeper = get_peacekeeper_mvp()
		if not keeper.is_empty():
			items.append({
				"id": "peacekeeper",
				"title": "PEACEKEEPER",
				"name": str(keeper["name"]),
				"detail": "%d Noise calmed" % int(keeper["value"]),
				"badge_text": "",
				"cat": keeper.get("cat", null),
				"accent": "green",
			})

	if items.size() > max_count:
		items.resize(max_count)
	return items

func _find_day_index(day_num: int) -> int:
	for i in range(daily_history.size()):
		if int(daily_history[i].get("day", -1)) == day_num:
			return i
	return -1

func record_day_house(day_num: int, pop_earned: int, cash_earned: int, busted: bool, won: bool = false, iou_type: String = "", iou_penalty: int = 0) -> Dictionary:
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
	var entry: Dictionary = {
		"day": day_num,
		"pop_earned": pop_earned,
		"cash_earned": cash_earned,
		"busted": busted,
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
