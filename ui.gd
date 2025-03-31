extends Node2D
signal end_day

func update_stats(popularity, cash):
	$Popularity.text = "Popularity: " + str(popularity) + " / 65"
	$Cash.text = "Cash: " + str(cash) + " / 30"

func _on_sleep_pressed() -> void:
	$Sleep.disabled = true
	end_day.emit()
