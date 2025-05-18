# Doesn't work
extends Cat
class_name KirbyCat

var kirby_copy_used = false
var copied_cat : Cat
var original : Cat

func copy_cat(cat):
	# name, cost, popularity, cash, trouble, ability_description
	name = 'Kirby Cat (' + cat.name + ')'

func use_ability(target = null):
	if kirby_copy_used:
		return
	kirby_copy_used = true
	ability_type = target.ability_type
	name = 'Kirby Cat (' + target.name + ')'

func clean_up():
	ability_type = Cat.AbilityType.COPY_CAT

func get_popularity(cats : Array[Cat], tree_size : int):
	if copied_cat:
		return copied_cat.get_popularity(cats, tree_size)
	else:
		return popularity

func get_cash(cats : Array[Cat]):
	if copied_cat:
		return copied_cat.get_cash(cats)
	else:
		return cash
