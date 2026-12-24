extends Cat
class_name CopyCat

const BASE_NAME := "CopyCat"
const BASE_DESC := "[color=purple]Copy[/color] another cat's active ability for the day."

const ACTIVE_COPYABLE := [
	Cat.AbilityType.STAR_SWAP,
	Cat.AbilityType.SCORE_NEXT_CAT,
	Cat.AbilityType.PEEK,
	Cat.AbilityType.BOOT,
	Cat.AbilityType.FETCH,
	Cat.AbilityType.TELEPORT,
	Cat.AbilityType.SCORE_CAT,
	Cat.AbilityType.REFRESH_CATS,
	Cat.AbilityType.SILENCE_CATS,
	Cat.AbilityType.BUFF_CAT,
	Cat.AbilityType.SUMMON_POKEMON,
	Cat.AbilityType.SHAKE_MARACAS,
]

var copied_from_name: String = ""

static func is_copyable_ability(ab_type: int) -> bool:
	return ab_type in ACTIVE_COPYABLE

func can_copy_target(target: Cat) -> bool:
	if target == null or target == self:
		return false
	return is_copyable_ability(target.ability_type)

func copy_from(target: Cat) -> bool:
	if not can_copy_target(target):
		return false
	var display_source_name: String = target.name
	if "copied_from_name" in target and not str(target.get("copied_from_name")).is_empty():
		display_source_name = str(target.get("copied_from_name"))
	copied_from_name = display_source_name
	name = "CopyCat (" + display_source_name + ")"
	ability_type = target.ability_type
	ability_description = target.ability_description
	ability_used = false
	return true

func clean_up():
	super.clean_up()
	copied_from_name = ""
	ability_type = Cat.AbilityType.COPY_CAT
	name = BASE_NAME
	ability_description = BASE_DESC
	silenced = false
	ability_used = false
