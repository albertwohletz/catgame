extends Cat
class_name KirbyCat

const SuperSaiyanScript = preload("res://cats/super_saiyan_cat.gd")
const BASE_NAME := "Kirby Cat"
const BASE_DESC := "Have 4 star cats on your cat tree to win the game! [color=purple]Copy[/color] another cat on the tree (stats & ability) for the day."

var copied_from_name: String = ""
var _copied_template: Cat = null
var _has_copied: bool = false
var _base_popularity: int = 1
var _base_cash: int = 0
var _base_trouble: int = 0
var _base_star: bool = true
var _copied_base_popularity: int = 0

static func is_copyable_ability(ab_type: int) -> bool:
	return ab_type != AbilityType.COPY_CAT

func can_copy_target(target: Cat) -> bool:
	if target == null or target == self:
		return false
	return is_copyable_ability(target.ability_type)

func get_effective_cat() -> Cat:
	return _copied_template if _copied_template != null else self

func copy_from(target: Cat) -> bool:
	if not can_copy_target(target):
		return false
	if not _has_copied:
		_base_popularity = popularity
		_base_cash = cash
		_base_trouble = trouble
		_base_star = star
		_has_copied = true

	var base_target_pop: int = target.popularity
	var base_target_cash: int = target.cash
	var base_target_trouble: int = target.trouble
	if target.ability_type == AbilityType.SHAKE_MARACAS:
		base_target_cash -= target._maracas_shaken_cash
		base_target_trouble -= target._maracas_shaken_trouble
	elif target.ability_type == AbilityType.GAMBLE:
		base_target_cash -= target._gambler_cash_bonus
		base_target_trouble -= target._gambler_trouble_bonus
	elif target.ability_type == AbilityType.GAMBLE_2D6:
		base_target_pop -= target._gambler_2d6_pop_bonus
		base_target_cash -= target._gambler_2d6_cash_bonus
		base_target_trouble -= target._gambler_2d6_trouble_bonus
	elif target.ability_type == AbilityType.SET_NOISE_TWO:
		base_target_trouble -= target._bongo_entered_trouble
	elif target.ability_type == AbilityType.BAMBOOZLE_NOISE:
		base_target_trouble -= target._bamboozle_entered_trouble

	var effective_star: bool = _base_star or target.star
	var effective_source: Cat = target.get_effective_cat()
	_copied_template = effective_source.duplicate(true)
	_copied_template.popularity = base_target_pop
	_copied_template.cash = base_target_cash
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
	_copied_template.star = effective_star
	_copied_template.silenced = false
	if effective_source.is_quantum():
		_copied_template.set("alive", effective_source.get("alive"))

	var display_source_name: String = target.name
	if "copied_from_name" in target and not str(target.get("copied_from_name")).is_empty():
		display_source_name = str(target.get("copied_from_name"))
	copied_from_name = display_source_name
	name = "Kirby (" + display_source_name + ")"
	popularity = base_target_pop
	cash = base_target_cash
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
	star = effective_star
	silenced = false
	ability_type = target.ability_type
	ability_description = target.ability_description
	ability_used = false
	_copied_base_popularity = popularity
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

func is_quantum() -> bool:
	return false

func clean_up():
	super.clean_up()
	if _has_copied:
		var buff_delta = maxi(0, popularity - _copied_base_popularity)
		popularity = _base_popularity + buff_delta
		cash = _base_cash
		trouble = _base_trouble
		star = _base_star
		_has_copied = false
	copied_from_name = ""
	_copied_template = null
	_copied_base_popularity = 0
	ability_type = Cat.AbilityType.COPY_CAT
	name = BASE_NAME
	ability_description = BASE_DESC
	silenced = false
	ability_used = false
