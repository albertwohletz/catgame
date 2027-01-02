extends Resource
class_name Cat

@export var name : String = "Unnamed Cat"
@export var cost : int = 0
@export var popularity : int = 0
@export var cash : int = 0
@export var trouble : int = 0
@export var ability_description : String = "Base Cat Does nothing."
@export var animated_sprite : PackedScene
@export var ability_used : bool # If ability has been used.
@export var star : bool
@export var silenced : bool
@export var targeting_ability : bool
@export var is_vampire_spawn : bool = false
@export var gamble_cash_boost : int = 0

enum AbilityType {NONE, STAR_SWAP, SCORE_NEXT_CAT, PEEK, BOOT, FETCH, SPECIAL, SCORE_POP, SCORE_CASH, EXTRA, EXTRA_2, TELEPORT, SCORE_CAT, REFRESH_CATS, SILENCE_CATS, BUFF_CAT, COPY_CAT, QUANTUM_CAT, SUMMON_POKEMON, SHAKE_MARACAS, SET_NOISE_TWO, REMOVE_CAT, BAMBOOZLE_NOISE, SCORE_AND_RETURN, BOOT_RANDOM_ADJACENT, GAMBLE, VAMPIRE_BITE, GAMBLE_2D6}
@export var ability_type : AbilityType

const MARACAS_SHAKE_CASH: int = 3
const MARACAS_SHAKE_NOISE: int = 1
const GAMBLE_DIE_SIDES: int = 6
const GAMBLE_BOOT_ROLL: int = 1
const GAMBLE_DELETE_ROLL: int = 1
const GAMBLE_NOISE_ROLL: int = 2
const GAMBLE_POP_1_ROLL: int = 3
const GAMBLE_CASH_1_ROLL: int = 4
const GAMBLE_CASH_2_ROLL: int = 5
const GAMBLE_DOUBLE_ROLL: int = 6
const GAMBLE_NOISE_PENALTY: int = 1
const BONGO_TARGET_NOISE: int = 2
const BONGO_MAX_ENTER_NOISE: int = 2
const BAMBOOZLE_TRIGGER_NOISE: int = 2
const LIBRARIAN_SILENCE_POP_PENALTY: int = 1
var _maracas_shaken_cash: int = 0
var _maracas_shaken_trouble: int = 0
var _gambler_cash_bonus: int = 0
var _gambler_trouble_bonus: int = 0
var _gambler_2d6_pop_bonus: int = 0
var _gambler_2d6_cash_bonus: int = 0
var _gambler_2d6_trouble_bonus: int = 0
var _gambler_2d6_rolls_used: int = 0
var _gambler_2d6_free_next: bool = false
var _bongo_entered_trouble: int = 0
var _bamboozle_entered_trouble: int = 0
var _librarian_silenced_pop_penalty: int = 0

func is_quantum() -> bool:
	return ability_type == AbilityType.QUANTUM_CAT

func get_effective_cat() -> Cat:
	return self

func has_power_bounce() -> bool:
	return false

func is_dbz_cat() -> bool:
	return false

func get_dbz_power_stage() -> int:
	return 0

func get_animation_state() -> String:
	if ability_type == AbilityType.SHAKE_MARACAS:
		return "shake" if (_maracas_shaken_cash > 0 and not silenced) else "default"
	return ""

func get_synergy_highlight_color(_other: Cat) -> Color:
	return Color(0, 0, 0, 0)

func get_stats_string() -> String:
	var stats_string = "Name: " + name + "\n"
	stats_string += "Cost: " + str(cost) + "\n"
	stats_string += "Popularity: " + str(popularity) + "\n"
	stats_string += "Cash: " + str(cash) + "\n"
	stats_string += "Ability: " + ability_description + "\n"
	return stats_string
	
func get_debug_string() -> String:
	var debug_str = "Name: " + name + "\n"
	debug_str += "Cost: " + str(cost) + "\n"
	debug_str += "Popularity: " + str(popularity) + "\n"
	debug_str += "Cash: " + str(cash) + "\n"
	debug_str += "Ability: " + ability_description + "\n"
	debug_str += "animated_sprite " + str(animated_sprite) + "\n"
	debug_str += "ability_used: " + str(ability_used)
	return debug_str

func has_active_ability():
	if ability_used:
		return false
	if ability_type == AbilityType.SHAKE_MARACAS and silenced:
		return false
	return ability_type in [
		AbilityType.STAR_SWAP,
		AbilityType.SCORE_NEXT_CAT,
		AbilityType.PEEK, 
		AbilityType.BOOT, 
		AbilityType.FETCH, 
		AbilityType.TELEPORT, 
		AbilityType.SCORE_CAT, 
		AbilityType.REFRESH_CATS, 
		AbilityType.SILENCE_CATS, 
		AbilityType.COPY_CAT, 
		AbilityType.BUFF_CAT,
		AbilityType.SUMMON_POKEMON,
		AbilityType.SHAKE_MARACAS,
		AbilityType.REMOVE_CAT,
		AbilityType.SCORE_AND_RETURN,
		AbilityType.BOOT_RANDOM_ADJACENT,
		AbilityType.GAMBLE,
		AbilityType.GAMBLE_2D6,
		AbilityType.VAMPIRE_BITE]

func can_be_refreshed() -> bool:
	return ability_type != AbilityType.REFRESH_CATS and ability_type != AbilityType.SHAKE_MARACAS and ability_type != AbilityType.BOOT_RANDOM_ADJACENT

static func get_adjacent_cats(source_cat: Cat, cats_list: Array) -> Array[Cat]:
	var result: Array[Cat] = []
	if source_cat == null:
		return result
	var idx: int = cats_list.find(source_cat)
	if idx == -1:
		return result
	if idx - 1 >= 0 and cats_list[idx - 1] is Cat:
		result.append(cats_list[idx - 1])
	if idx + 1 < cats_list.size() and cats_list[idx + 1] is Cat:
		result.append(cats_list[idx + 1])
	return result

static func is_adjacent_boot_target(source_cat: Cat, candidate: Cat, cats_list: Array) -> bool:
	if source_cat == null or candidate == null or candidate == source_cat:
		return false
	return get_adjacent_cats(source_cat, cats_list).has(candidate)

func is_silenceable() -> bool:
	return trouble > 0

func apply_maracas_shake() -> bool:
	if ability_type != AbilityType.SHAKE_MARACAS or ability_used or silenced:
		return false
	cash += MARACAS_SHAKE_CASH
	trouble += MARACAS_SHAKE_NOISE
	_maracas_shaken_cash += MARACAS_SHAKE_CASH
	_maracas_shaken_trouble += MARACAS_SHAKE_NOISE
	ability_used = true
	return true

static func is_gamble_target(source_cat: Cat, candidate: Cat) -> bool:
	if candidate == null or candidate == source_cat:
		return false
	return candidate.cash > 0

static func get_gamble_roll_outcome(die_roll: int) -> String:
	match clampi(die_roll, 1, GAMBLE_DIE_SIDES):
		GAMBLE_BOOT_ROLL:
			return "boot"
		GAMBLE_NOISE_ROLL:
			return "noise"
		GAMBLE_POP_1_ROLL:
			return "pop_1"
		GAMBLE_CASH_1_ROLL:
			return "cash_1"
		GAMBLE_CASH_2_ROLL:
			return "cash_2"
		_:
			return "double"

static func is_gamble_roll_target(source_cat: Cat, candidate: Cat, die_roll: int) -> bool:
	if candidate == null or candidate == source_cat:
		return false
	if die_roll == GAMBLE_POP_1_ROLL:
		return candidate.popularity > 0
	if die_roll in [GAMBLE_CASH_1_ROLL, GAMBLE_CASH_2_ROLL, GAMBLE_DOUBLE_ROLL]:
		return candidate.cash > 0
	return false

static func pick_highest_pop_cash_cats(cats_list: Array, tree_size: int) -> Array[Cat]:
	var typed_cats: Array[Cat] = []
	for item in cats_list:
		if item is Cat:
			typed_cats.append(item)
	var max_sum: int = -999999
	var best: Array[Cat] = []
	for c in typed_cats:
		var s: int = c.get_popularity(typed_cats, tree_size) + c.get_cash(typed_cats)
		if s > max_sum:
			max_sum = s
			best = [c]
		elif s == max_sum:
			best.append(c)
	return best

func apply_gamble_noise() -> int:
	if ability_type != AbilityType.GAMBLE:
		return 0
	trouble += GAMBLE_NOISE_PENALTY
	_gambler_trouble_bonus += GAMBLE_NOISE_PENALTY
	return GAMBLE_NOISE_PENALTY

func apply_gamble_buff_to_target(target: Cat, die_roll: int) -> Dictionary:
	if ability_type != AbilityType.GAMBLE or not is_gamble_roll_target(self, target, die_roll):
		return {"applied": false, "die_roll": die_roll, "outcome": "", "pop_delta": 0, "cash_delta": 0}
	if die_roll == GAMBLE_POP_1_ROLL:
		target.popularity += 1
		return {"applied": true, "die_roll": die_roll, "outcome": "pop_1", "pop_delta": 1, "cash_delta": 0}
	if die_roll == GAMBLE_CASH_1_ROLL:
		target.cash += 1
		target.gamble_cash_boost += 1
		return {"applied": true, "die_roll": die_roll, "outcome": "cash_1", "pop_delta": 0, "cash_delta": 1}
	if die_roll == GAMBLE_CASH_2_ROLL:
		target.cash += 2
		target.gamble_cash_boost += 2
		return {"applied": true, "die_roll": die_roll, "outcome": "cash_2", "pop_delta": 0, "cash_delta": 2}
	var doubled_gain: int = target.cash
	target.cash *= 2
	target.gamble_cash_boost += doubled_gain
	return {"applied": true, "die_roll": die_roll, "outcome": "double", "pop_delta": 0, "cash_delta": doubled_gain}

func apply_gamble_to_target(target: Cat, die_roll: int = -1) -> Dictionary:
	if ability_type != AbilityType.GAMBLE:
		return {"applied": false, "die_roll": 0, "outcome": "", "removed": false, "booted": false, "pop_delta": 0, "cash_delta": 0, "noise_delta": 0}
	var d: int = (randi() % GAMBLE_DIE_SIDES) + 1 if die_roll < 1 else clampi(die_roll, 1, GAMBLE_DIE_SIDES)
	if d == GAMBLE_BOOT_ROLL:
		return {"applied": true, "die_roll": d, "outcome": "boot", "removed": false, "booted": true, "pop_delta": 0, "cash_delta": 0, "noise_delta": 0}
	if d == GAMBLE_NOISE_ROLL:
		var nd: int = apply_gamble_noise()
		return {"applied": true, "die_roll": d, "outcome": "noise", "removed": false, "booted": false, "pop_delta": 0, "cash_delta": 0, "noise_delta": nd}
	var b: Dictionary = apply_gamble_buff_to_target(target, d)
	b["removed"] = false
	b["booted"] = false
	b["noise_delta"] = 0
	return b

func reset_gamble_effects() -> void:
	if _gambler_cash_bonus != 0:
		cash -= _gambler_cash_bonus
		_gambler_cash_bonus = 0
	if _gambler_trouble_bonus != 0:
		trouble -= _gambler_trouble_bonus
		_gambler_trouble_bonus = 0
	reset_gamble_2d6_effects()

func get_gamble_2d6_next_cost() -> int:
	if _gambler_2d6_free_next:
		return 0
	return _gambler_2d6_rolls_used

func has_gamble_2d6_spent_rolls() -> bool:
	return ability_type == AbilityType.GAMBLE_2D6 and _gambler_2d6_rolls_used > 0

func reset_gamble_2d6_cost() -> void:
	_gambler_2d6_rolls_used = 0
	_gambler_2d6_free_next = false

func reset_gamble_2d6_effects() -> void:
	if _gambler_2d6_pop_bonus != 0:
		popularity -= _gambler_2d6_pop_bonus
		_gambler_2d6_pop_bonus = 0
	if _gambler_2d6_cash_bonus != 0:
		cash -= _gambler_2d6_cash_bonus
		_gambler_2d6_cash_bonus = 0
	if _gambler_2d6_trouble_bonus != 0:
		trouble -= _gambler_2d6_trouble_bonus
		_gambler_2d6_trouble_bonus = 0
	reset_gamble_2d6_cost()

static func get_gamble_2d6_outcome_info(total: int) -> Dictionary:
	match clampi(total, 2, 12):
		2:
			return {"outcome": "snake_eyes", "title": "Snake Eyes", "short": "+2 ♫ Noise"}
		3:
			return {"outcome": "bad_beat", "title": "Bad Beat", "short": "+1 ♫ Noise"}
		4:
			return {"outcome": "house_tax", "title": "House Tax", "short": "-$1 Cash"}
		5:
			return {"outcome": "comp_spin", "title": "Comp Spin", "short": "+1 Pop & Free Roll"}
		6:
			return {"outcome": "side_bet", "title": "Side Bet", "short": "+$2 Cash"}
		7:
			return {"outcome": "lucky_7", "title": "Lucky 7", "short": "+3 Pop"}
		8:
			return {"outcome": "double_down", "title": "Double Down", "short": "+2 Pop, +$1"}
		9:
			return {"outcome": "hot_streak", "title": "Hot Streak", "short": "+5 Pop"}
		10:
			return {"outcome": "buy_bar", "title": "Buy the Bar", "short": "Refresh All +2 Pop"}
		11:
			return {"outcome": "yo_leven", "title": "Yo-Leven!", "short": "+4 Pop & Perm +$1"}
		_:
			return {"outcome": "boxcars", "title": "BOXCARS!", "short": "+10 Pop, Perm +2P/+$2"}

func apply_gamble_2d6_roll(d1: int = -1, d2: int = -1) -> Dictionary:
	if ability_type != AbilityType.GAMBLE_2D6:
		return {
			"applied": false, "d1": 0, "d2": 0, "total": 0, "roll_cost": 0, "outcome": "",
			"pop_delta": 0, "cash_delta": 0, "noise_delta": 0,
			"perm_pop_delta": 0, "perm_cash_delta": 0, "free_next": false, "refresh_others": false,
		}
	var r1: int = (randi() % GAMBLE_DIE_SIDES) + 1 if d1 < 1 else clampi(d1, 1, GAMBLE_DIE_SIDES)
	var r2: int = (randi() % GAMBLE_DIE_SIDES) + 1 if d2 < 1 else clampi(d2, 1, GAMBLE_DIE_SIDES)
	var total: int = r1 + r2
	var roll_cost: int = get_gamble_2d6_next_cost()
	if _gambler_2d6_free_next:
		_gambler_2d6_free_next = false
	else:
		_gambler_2d6_rolls_used += 1

	var pop_d: int = 0
	var cash_d: int = 0
	var noise_d: int = 0
	var perm_pop_d: int = 0
	var perm_cash_d: int = 0
	var free_next: bool = false
	var refresh_others: bool = false
	var info: Dictionary = get_gamble_2d6_outcome_info(total)

	match total:
		2:
			noise_d = 2
			trouble += 2
			_gambler_2d6_trouble_bonus += 2
		3:
			noise_d = 1
			trouble += 1
			_gambler_2d6_trouble_bonus += 1
		4:
			cash_d = -1
			cash -= 1
			_gambler_2d6_cash_bonus -= 1
		5:
			pop_d = 1
			popularity += 1
			_gambler_2d6_pop_bonus += 1
			_gambler_2d6_free_next = true
			free_next = true
		6:
			cash_d = 2
			cash += 2
			_gambler_2d6_cash_bonus += 2
		7:
			pop_d = 3
			popularity += 3
			_gambler_2d6_pop_bonus += 3
		8:
			pop_d = 2
			cash_d = 1
			popularity += 2
			_gambler_2d6_pop_bonus += 2
			cash += 1
			_gambler_2d6_cash_bonus += 1
		9:
			pop_d = 5
			popularity += 5
			_gambler_2d6_pop_bonus += 5
		10:
			pop_d = 2
			popularity += 2
			_gambler_2d6_pop_bonus += 2
			refresh_others = true
		11:
			pop_d = 4
			perm_cash_d = 1
			popularity += 4
			_gambler_2d6_pop_bonus += 4
			cash += 1
			gamble_cash_boost += 1
		_:
			pop_d = 10
			perm_pop_d = 2
			perm_cash_d = 2
			popularity += 12
			_gambler_2d6_pop_bonus += 10
			cash += 2
			gamble_cash_boost += 2

	return {
		"applied": true,
		"d1": r1,
		"d2": r2,
		"total": total,
		"roll_cost": roll_cost,
		"outcome": str(info["outcome"]),
		"pop_delta": pop_d,
		"cash_delta": cash_d,
		"noise_delta": noise_d,
		"perm_pop_delta": perm_pop_d,
		"perm_cash_delta": perm_cash_d,
		"free_next": free_next,
		"refresh_others": refresh_others,
	}

func get_enter_noise_delta(current_trouble: int) -> int:
	if silenced:
		return 0
	if ability_type == AbilityType.SET_NOISE_TWO:
		return clampi(BONGO_TARGET_NOISE - current_trouble, 0, BONGO_MAX_ENTER_NOISE)
	if ability_type == AbilityType.BAMBOOZLE_NOISE:
		return 1 if current_trouble == BAMBOOZLE_TRIGGER_NOISE else 0
	return trouble

func get_enter_noise_chance(current_trouble: int) -> float:
	if silenced:
		return 0.0
	if is_quantum():
		return 0.5
	return 1.0 if get_enter_noise_delta(current_trouble) > 0 else 0.0

func apply_bongo_enter_noise(current_trouble: int) -> int:
	if ability_type != AbilityType.SET_NOISE_TWO:
		return 0
	reset_bongo_noise()
	var added: int = clampi(BONGO_TARGET_NOISE - current_trouble, 0, BONGO_MAX_ENTER_NOISE)
	trouble += added
	_bongo_entered_trouble = added
	return added

func reset_bongo_noise() -> void:
	if _bongo_entered_trouble != 0:
		trouble -= _bongo_entered_trouble
		_bongo_entered_trouble = 0

func apply_bamboozle_enter_noise(current_trouble: int) -> int:
	if ability_type != AbilityType.BAMBOOZLE_NOISE:
		return 0
	reset_bamboozle_noise()
	var added: int = 1 if current_trouble == BAMBOOZLE_TRIGGER_NOISE else 0
	trouble += added
	_bamboozle_entered_trouble = added
	return added

func reset_bamboozle_noise() -> void:
	if _bamboozle_entered_trouble != 0:
		trouble -= _bamboozle_entered_trouble
		_bamboozle_entered_trouble = 0

func apply_librarian_silence_penalty(newly_silenced_noisy_count: int) -> int:
	if ability_type != AbilityType.SILENCE_CATS or newly_silenced_noisy_count <= 0:
		return 0
	var penalty: int = newly_silenced_noisy_count * LIBRARIAN_SILENCE_POP_PENALTY
	popularity -= penalty
	_librarian_silenced_pop_penalty += penalty
	return penalty

func reset_ability():
	ability_used = false

func get_popularity(cats : Array[Cat], tree_size : int):
	return popularity

func get_cash(cats : Array[Cat]):
	return cash

# Called when cat enters the house
func on_enter():
	pass
	
func targeted_ability():
	return ability_type in [
		AbilityType.BOOT, 
		AbilityType.BOOT_RANDOM_ADJACENT,
		AbilityType.SCORE_CAT, 
		AbilityType.BUFF_CAT,
		AbilityType.STAR_SWAP,
		AbilityType.COPY_CAT,
		AbilityType.REMOVE_CAT,
		AbilityType.SCORE_AND_RETURN,
		AbilityType.VAMPIRE_BITE]

static func is_vampire_target(source_cat: Cat, candidate: Cat) -> bool:
	if candidate == null or candidate == source_cat:
		return false
	if candidate.is_vampire_spawn:
		return false
	if candidate.ability_type == AbilityType.VAMPIRE_BITE:
		return false
	return true

static func is_removable_quiet_target(source_cat: Cat, candidate: Cat) -> bool:
	if candidate == null or candidate == source_cat:
		return false
	if candidate.star:
		return false
	if candidate.trouble > 0 or candidate.ability_type == AbilityType.SET_NOISE_TWO or candidate.ability_type == AbilityType.BAMBOOZLE_NOISE:
		return false
	return true
		
# Called at end of day
func clean_up():
	if _maracas_shaken_cash != 0:
		cash -= _maracas_shaken_cash
		_maracas_shaken_cash = 0
	if _maracas_shaken_trouble != 0:
		trouble -= _maracas_shaken_trouble
		_maracas_shaken_trouble = 0
	reset_gamble_effects()
	reset_bongo_noise()
	reset_bamboozle_noise()
	if _librarian_silenced_pop_penalty != 0:
		popularity += _librarian_silenced_pop_penalty
		_librarian_silenced_pop_penalty = 0
	
