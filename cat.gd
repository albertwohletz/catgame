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

enum AbilityType {NONE, STAR_SWAP, SCORE_NEXT_CAT, PEEK, BOOT, FETCH, SPECIAL, SCORE_POP, SCORE_CASH, EXTRA, EXTRA_2, TELEPORT, SCORE_CAT, REFRESH_CATS, SILENCE_CATS, BUFF_CAT, COPY_CAT, QUANTUM_CAT}
@export var ability_type : AbilityType

# Function to be overridden by individual cat types
func use_ability(target = null):
	if target == null and target_ability:
		return target_ability()
		
	print(name, " used its ability.")
	pass # Base cat ability does nothing.

func target_ability():
	print(name, " targeting its ability")
	pass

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
		AbilityType.BUFF_CAT]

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
		AbilityType.COPY_CAT]
		
# Called at end of day
func clean_up():
	pass
	
