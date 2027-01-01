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

enum AbilityType {NONE, STAR_SWAP, SCORE_NEXT_CAT, PEEK, BOOT, FETCH, SPECIAL, SCORE_POP, SCORE_CASH, EXTRA, EXTRA_2, TELEPORT, SCORE_CAT, REFRESH_CATS, SILENCE_CATS, BUFF_CAT, COPY_CAT, QUANTUM_CAT, SUMMON_POKEMON, SHAKE_MARACAS, SET_NOISE_TWO, REMOVE_CAT, BAMBOOZLE_NOISE, SCORE_AND_RETURN, BOOT_RANDOM_ADJACENT, GAMBLE}
@export var ability_type : AbilityType

const MARACAS_SHAKE_CASH: int = 3
const MARACAS_SHAKE_NOISE: int = 1
const GAMBLE_CASH_GAIN: int = 4
const GAMBLE_SUCCESS_CHANCE: float = 0.65
const GAMBLE_NOISE_PENALTY: int = 1
const BONGO_TARGET_NOISE: int = 2
const BONGO_MAX_ENTER_NOISE: int = 2
const BAMBOOZLE_TRIGGER_NOISE: int = 2
const LIBRARIAN_SILENCE_POP_PENALTY: int = 1
var _maracas_shaken_cash: int = 0
var _maracas_shaken_trouble: int = 0
var _gambler_cash_bonus: int = 0
var _gambler_trouble_bonus: int = 0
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
	if ability_type == AbilityType.GAMBLE and silenced:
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
		AbilityType.GAMBLE]

func can_be_refreshed() -> bool:
	return ability_type != AbilityType.REFRESH_CATS and ability_type != AbilityType.SHAKE_MARACAS and ability_type != AbilityType.BOOT_RANDOM_ADJACENT and ability_type != AbilityType.GAMBLE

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

func apply_gamble(roll: float = -1.0) -> Dictionary:
	if ability_type != AbilityType.GAMBLE or silenced:
		return {"applied": false, "won": false, "cash_delta": 0, "noise_delta": 0}
	var r: float = randf() if roll < 0.0 else roll
	if r < GAMBLE_SUCCESS_CHANCE:
		cash += GAMBLE_CASH_GAIN
		_gambler_cash_bonus += GAMBLE_CASH_GAIN
		return {"applied": true, "won": true, "cash_delta": GAMBLE_CASH_GAIN, "noise_delta": 0}
	trouble += GAMBLE_NOISE_PENALTY
	_gambler_trouble_bonus += GAMBLE_NOISE_PENALTY
	return {"applied": true, "won": false, "cash_delta": 0, "noise_delta": GAMBLE_NOISE_PENALTY}

func reset_gamble_effects() -> void:
	if _gambler_cash_bonus != 0:
		cash -= _gambler_cash_bonus
		_gambler_cash_bonus = 0
	if _gambler_trouble_bonus != 0:
		trouble -= _gambler_trouble_bonus
		_gambler_trouble_bonus = 0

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
		AbilityType.SCORE_CAT, 
		AbilityType.BUFF_CAT,
		AbilityType.STAR_SWAP,
		AbilityType.COPY_CAT,
		AbilityType.REMOVE_CAT,
		AbilityType.SCORE_AND_RETURN]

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
	
