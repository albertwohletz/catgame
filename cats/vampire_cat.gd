extends Cat
class_name VampireCat

const SPAWN_POPULARITY: int = -1
const POP_PER_SPAWN: int = 1
const SPAWN_SPRITE_PATH: String = "res://cats/vampire_spawn.tscn"
const NOISY_SPAWN_SPRITE_PATH: String = "res://cats/roomba_vampire_spawn.tscn"

func get_popularity(cats: Array[Cat], _tree_size: int):
	var total: int = popularity
	for other in cats:
		if other != self and other != null and other.is_vampire_spawn:
			total += POP_PER_SPAWN
	return total

func get_synergy_highlight_color(other: Cat) -> Color:
	if other != null and other.is_vampire_spawn:
		return Color(0.95, 0.25, 0.35, 0.65)
	return Color(0, 0, 0, 0)

static func is_valid_bite_target(source_cat: Cat, candidate: Cat) -> bool:
	return Cat.is_vampire_target(source_cat, candidate)

static func make_spawn_from(target: Cat) -> Cat:
	var spawn := Cat.new()
	spawn.name = "Vampire Spawn"
	spawn.cost = target.cost
	spawn.popularity = SPAWN_POPULARITY
	spawn.cash = target.cash
	spawn.trouble = target.trouble
	spawn.star = target.star
	spawn.silenced = target.silenced
	var is_noisy_target: bool = target.trouble > 0 or target.ability_type == Cat.AbilityType.SET_NOISE_TWO or target.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE
	var sprite_path: String = NOISY_SPAWN_SPRITE_PATH if is_noisy_target else SPAWN_SPRITE_PATH
	spawn.animated_sprite = load(sprite_path) if ResourceLoader.exists(sprite_path) else target.animated_sprite
	spawn.ability_type = Cat.AbilityType.NONE
	spawn.ability_used = false
	spawn.targeting_ability = false
	spawn.is_vampire_spawn = true
	spawn.ability_description = "Turned into a Vampire Spawn. No ability; keeps noise & cash. Grants Vampire Cats [color=yellow]+1 popularity[/color] each."
	return spawn
