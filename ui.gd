extends Node2D
signal end_day

func update_stats(start_popularity, start_cash, earned_pop, earned_cash, days):
	$Popularity.text = "Popularity: " + str(start_popularity) + " / 65"
	if earned_pop > 0:
		$Popularity.text = $Popularity.text + "  +" + str(earned_pop)
		
	$Cash.text = "Cash: " + str(start_cash) + " / 30"
	$Days.text = "Days: " + str(days) + " / 25"
	if earned_cash > 0:
		$Cash.text = $Cash.text + "  +" + str(earned_cash)
		
func _on_sleep_pressed() -> void:
	$Sleep.disabled = true
	end_day.emit()
