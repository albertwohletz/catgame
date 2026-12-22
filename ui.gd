extends Node2D

const GameConstants = preload("res://game_constants.gd")

signal end_day

func set_popularity(pop):
	if pop >= 0:
		$Popularity.text = "[color=#695f15]Popularity: %d / %d [/color]" % [pop, GameConstants.MAX_POPULARITY]
	else:
		$Popularity.text = "[color=red]Popularity: %d / %d [/color]" % [pop, GameConstants.MAX_POPULARITY]
	
func set_cash(cash):
	if cash >= 0:
		$Cash.text = "[color=#067d20]Cash: %d / %d[/color]" % [cash, GameConstants.MAX_CASH]
	else:
		$Cash.text = "[color=red]Cash: %d / %d[/color]" % [cash, GameConstants.MAX_CASH]
	
func update_trouble_chance(num_trouble, num_cats):
	var ratio = float(num_trouble) / float(num_cats) if num_cats > 0 else 0.0
	if ratio > 0.5:
		$TroubleChanceLabel.text = "[color=red]Trouble Chance: %s / %s[/color]" % [num_trouble, num_cats]
	elif ratio > 0.25:
		$TroubleChanceLabel.text = "[color=yellow]Trouble Chance: %s / %s[/color]" % [num_trouble, num_cats]
	else:
		$TroubleChanceLabel.text = "[color=green]Trouble Chance: %s / %s[/color]" % [num_trouble, num_cats]

func update_stats(start_popularity, start_cash, earned_pop, earned_cash, days):
	set_popularity(start_popularity)
	set_cash(start_cash)
		
	if earned_pop > 0:
		$Popularity.text = $Popularity.text + "[color=#695f15] +" + str(earned_pop) + "[/color]"
	elif earned_pop < 0:
		$Popularity.text = $Popularity.text + " [color=red]" + str(earned_pop) + "[/color]"
		
	if days >= 0:
		$Days.text = "Days: %d / %d" % [days, GameConstants.MAX_DAYS]
	if earned_cash > 0:
		$Cash.text = $Cash.text + "[color=#067d20] +" + str(earned_cash) + "[/color]"
	elif earned_cash < 0:
		$Cash.text = $Cash.text + " [color=red]"  + str(earned_cash) + "[/color]"
		
func _on_sleep_pressed() -> void:
	$Sleep.disabled = true
	end_day.emit()
