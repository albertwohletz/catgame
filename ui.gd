extends Node2D
signal end_day

func set_popularity(pop):
	if pop >= 0:
		$Popularity.text = "[color=#695f15]Popularity: " + str(pop) + " / 65 [/color]"
	else:
		$Popularity.text = "[color=red]Popularity: " + str(pop) + " / 65 [/color]"
	
func set_cash(cash):
	if cash >= 0:
		$Cash.text = "[color=#067d20]Cash: " + str(cash) + " / 30[/color]"
	else:
		$Cash.text = "[color=red]Cash: " + str(cash) + " / 30[/color]"
	
func update_trouble_chance(num_trouble, num_cats):
	var ratio = float(num_trouble) / float(num_cats) if num_cats > 0 else 0.0
	if ratio > 0.5:
		$TroubleChanceLabel.bbcode_text = "[color=red]Trouble Chance: %s / %s[/color]" % [num_trouble, num_cats]
	elif ratio > 0.25:
		$TroubleChanceLabel.bbcode_text = "[color=yellow]Trouble Chance: %s / %s[/color]" % [num_trouble, num_cats]
	else:
		$TroubleChanceLabel.bbcode_text = "[color=green]Trouble Chance: %s / %s[/color]" % [num_trouble, num_cats]

func update_stats(start_popularity, start_cash, earned_pop, earned_cash, days):
	set_popularity(start_popularity)
	set_cash(start_cash)
		
	if earned_pop > 0:
		$Popularity.text = $Popularity.text + "[color=#695f15] +" + str(earned_pop) + "[/color]"
	elif earned_pop < 0:
		$Popularity.text = $Popularity.text + " [color=red]" + str(earned_pop) + "[/color]"
	
	if start_cash >= 0:
		$Cash.text = "[color=#067d20]Cash: " + str(start_cash) + " / 30[/color]"
	else:
		$Cash.text = "[color=red]Cash: " + str(start_cash) + " / 30[/color]"
		
	if days >= 0:
		$Days.text = "Days: " + str(days) + " / 25"
	if earned_cash > 0:
		$Cash.text = $Cash.text + "[color=#067d20] +" + str(earned_cash) + "[/color]"
	elif earned_cash < 0:
		$Cash.text = $Cash.text + " [color=red]"  + str(earned_cash) + "[/color]"
		
func _on_sleep_pressed() -> void:
	$Sleep.disabled = true
	end_day.emit()
