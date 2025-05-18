extends Node2D
signal end_day

func update_stats(start_popularity, start_cash, earned_pop, earned_cash, stars):
	$Popularity.text = "Popularity: " + str(start_popularity) + " / 65"
	if earned_pop > 0:
		$Popularity.text = $Popularity.text + "  +" + str(earned_pop)
		
	$Cash.text = "Cash: " + str(start_cash) + " / 30"
	if earned_cash > 0:
		$Cash.text = $Cash.text + "  +" + str(earned_cash)
	if stars > 0:
		$Stars.text = "Stars: " + str(stars) + " / 4"
	else:
		$Stars.text = ""
		
func _on_sleep_pressed() -> void:
	$Sleep.disabled = true
	end_day.emit()
