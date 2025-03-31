extends Node2D
signal end_day

func update_stats(popularity, cash):
	$Popularity.text = "Popularity: " + str(popularity)
	$Cash.text = "Cash: " + str(cash)

func _on_sleep_pressed() -> void:
	$Sleep.disabled = true
	end_day.emit()
