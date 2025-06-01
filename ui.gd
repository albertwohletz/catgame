extends Node2D
signal end_day

func update_stats(start_popularity, start_cash, earned_pop, earned_cash, days):
	if start_popularity >= 0:
		$Popularity.text = "[color=#695f15]Popularity: " + str(start_popularity) + " / 65 [/color]"
	else:
		$Popularity.text = "[color=red]Popularity: " + str(start_popularity) + " / 65 [/color]"
		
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
