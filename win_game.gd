extends Node2D
@export var cat_in_house: PackedScene

signal new_game

func set_stats(stats: RunStats):
	visible = true 
	var str = "Days: %d\n" % stats.days
	str += "Tower Size: %d\n" % stats.cat_tower_size
	str += "Cats: %d\n" % stats.cats.size()
	str += "Days Failed: %d\n" % stats.days_failed
	str += "Total Popularity: %d\n" % stats.total_popularity
	str += "Total Cash: %d\n" % stats.total_cash
	str += "Time: %d\n" % stats.time_seconds
	str += "Best Day (Pop): %d\n" % stats.best_pop_day
	str += "Best Day (Cash): %d\n" % stats.best_cash_day
	
	$RunStatsText.text = str

	stats.cats.sort_custom(_sort_cats_by_cost)
	
	for cat in stats.cats:
		var cat_in_house = cat_in_house.instantiate()
		cat_in_house.cat = cat
			
		$Cats.add_child(cat_in_house)

func _sort_cats_by_cost(cat_a: Cat, cat_b: Cat):
	if cat_a.cost == cat_b.cost:
		return cat_a.name < cat_b.name
	else:
		return cat_a.cost < cat_b.cost 

func _on_new_game_button_pressed() -> void:
	emit_signal("new_game")
