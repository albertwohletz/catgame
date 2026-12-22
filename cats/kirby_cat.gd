extends Cat
class_name KirbyCat

const BASE_NAME := "Kirby Cat"
const BASE_DESC := "[color=purple]Copy[/color] another cat's active ability for the day."

var copied_from_name: String = ""

static func is_copyable_ability(ab_type: int) -> bool:
	return ab_type in [
		AbilityType.STAR_SWAP,
		AbilityType.SCORE_NEXT_CAT,
		AbilityType.PEEK,
		AbilityType.BOOT,
		AbilityType.FETCH,
		AbilityType.TELEPORT,
		AbilityType.SCORE_CAT,
		AbilityType.REFRESH_CATS,
		AbilityType.SILENCE_CATS,
		AbilityType.BUFF_CAT,
		AbilityType.SUMMON_POKEMON,
	]

func copy_from(target: Cat) -> bool:
	if target == null or target == self:
		return false
	if not is_copyable_ability(target.ability_type):
		return false
	copied_from_name = target.name
	ability_type = target.ability_type
	name = "Kirby (" + target.name + ")"
	ability_description = target.ability_description
	ability_used = false
	return true

func clean_up():
	copied_from_name = ""
	ability_type = Cat.AbilityType.COPY_CAT
	name = BASE_NAME
	ability_description = BASE_DESC
