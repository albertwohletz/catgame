extends Cat
class_name CopyCat

const SuperSaiyanScript = preload("res://cats/super_saiyan_cat.gd")

const BASE_NAME := "CopyCat"
const BASE_DESC := "[color=purple]Copy[/color] another cat's ability (active, passive, or noise) for the day."

var copied_from_name: String = ""
var _copied_template: Cat = null
var _has_copied: bool = false
var _base_trouble: int = 0

static func is_copyable_ability(ab_type: int) -> bool:
	return ab_type != Cat.AbilityType.NONE and ab_type != Cat.AbilityType.COPY_CAT

func can_copy_target(target: Cat) -> bool:
	if target == null or target == self:
		return false
	if target.ability_type == Cat.AbilityType.COPY_CAT:
		return false
	return target.ability_type != Cat.AbilityType.NONE or target.trouble != 0

func get_effective_cat() -> Cat:
	return _copied_template if _copied_template != null else self

func copy_from(target: Cat) -> bool:
	if not can_copy_target(target):
		return false
	if not _has_copied:
		_base_trouble = trouble
		_has_copied = true

	var base_target_trouble: int = target.trouble
	if target.ability_type == AbilityType.SHAKE_MARACAS:
		base_target_trouble -= target._maracas_shaken_trouble
	elif target.ability_type == AbilityType.GAMBLE:
		base_target_trouble -= target._gambler_trouble_bonus
	elif target.ability_type == AbilityType.GAMBLE_2D6:
		base_target_trouble -= target._gambler_2d6_trouble_bonus
	elif target.ability_type == AbilityType.SET_NOISE_TWO:
		base_target_trouble -= target._bongo_entered_trouble
	elif target.ability_type == AbilityType.BAMBOOZLE_NOISE:
		base_target_trouble -= target._bamboozle_entered_trouble

	var effective_source: Cat = target.get_effective_cat()
	_copied_template = effective_source.duplicate(true)
	_copied_template.popularity = popularity
	_copied_template.cash = cash
	_copied_template.trouble = base_target_trouble
	_copied_template._maracas_shaken_cash = 0
	_copied_template._maracas_shaken_trouble = 0
	_copied_template._gambler_cash_bonus = 0
	_copied_template._gambler_trouble_bonus = 0
	_copied_template._gambler_2d6_pop_bonus = 0
	_copied_template._gambler_2d6_cash_bonus = 0
	_copied_template._gambler_2d6_trouble_bonus = 0
	_copied_template._gambler_2d6_rolls_used = 0
	_copied_template._gambler_2d6_free_next = false
	_copied_template._bongo_entered_trouble = 0
	_copied_template._bamboozle_entered_trouble = 0
	_copied_template._librarian_silenced_pop_penalty = 0
	_copied_template.star = star
	_copied_template.silenced = false
	if effective_source.is_quantum():
		_copied_template.set("alive", effective_source.get("alive"))

	var display_source_name: String = target.name
	if "copied_from_name" in target and not str(target.get("copied_from_name")).is_empty():
		display_source_name = str(target.get("copied_from_name"))
	copied_from_name = display_source_name
	name = "CopyCat (" + display_source_name + ")"
	# Keep CopyCat's own base popularity, cash, and non-star status; copy ability & noise!
	trouble = base_target_trouble
	_maracas_shaken_cash = 0
	_maracas_shaken_trouble = 0
	_gambler_cash_bonus = 0
	_gambler_trouble_bonus = 0
	_gambler_2d6_pop_bonus = 0
	_gambler_2d6_cash_bonus = 0
	_gambler_2d6_trouble_bonus = 0
	_gambler_2d6_rolls_used = 0
	_gambler_2d6_free_next = false
	_bongo_entered_trouble = 0
	_bamboozle_entered_trouble = 0
	_librarian_silenced_pop_penalty = 0
	silenced = false
	ability_type = target.ability_type
	if target.ability_type == Cat.AbilityType.NONE and target.star:
		if base_target_trouble < 0:
			ability_description = "Cancels one [color=red]♫ Noise[/color]."
		elif base_target_trouble > 0:
			ability_description = "Causes [color=red]♫ Noise[/color]."
		else:
			ability_description = target.ability_description
	else:
		ability_description = target.ability_description
	ability_used = false
	# Copying DBZ Cat's Power Up passive grants +1 permanent Pop immediately
	if effective_source is SuperSaiyanScript:
		popularity += 1
	return true

func get_popularity(cats: Array[Cat], tree_size: int):
	if _copied_template != null:
		_copied_template.popularity = popularity
		_copied_template.silenced = silenced
		return _copied_template.get_popularity(cats, tree_size)
	return popularity

func get_cash(cats: Array[Cat]):
	if _copied_template != null:
		_copied_template.cash = cash
		_copied_template.silenced = silenced
		return _copied_template.get_cash(cats)
	return cash

func get_synergy_highlight_color(other: Cat) -> Color:
	if _copied_template != null:
		return _copied_template.get_synergy_highlight_color(other)
	return super.get_synergy_highlight_color(other)

func is_quantum() -> bool:
	return false

func is_dbz_cat() -> bool:
	return _copied_template != null and _copied_template.is_dbz_cat()

func get_dbz_power_stage() -> int:
	if not is_dbz_cat():
		return 0
	return SuperSaiyanScript.get_stage_for_popularity(popularity)

func has_power_bounce() -> bool:
	return is_dbz_cat() and popularity > 0

func get_animation_state() -> String:
	if is_dbz_cat():
		return "dormant" if get_dbz_power_stage() == 0 else "default"
	if _copied_template != null:
		return _copied_template.get_animation_state()
	return super.get_animation_state()

func clean_up():
	super.clean_up()
	if _has_copied:
		trouble = _base_trouble
		_has_copied = false
	copied_from_name = ""
	_copied_template = null
	ability_type = Cat.AbilityType.COPY_CAT
	name = BASE_NAME
	ability_description = BASE_DESC
	silenced = false
	ability_used = false
