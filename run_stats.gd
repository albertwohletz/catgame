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
