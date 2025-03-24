extends Node2D
signal end_day

func update_stats(popularity, cash, trouble):
	$Popularity.text = "Popularity: " + str(popularity)
	$Cash.text = "Cash: " + str(cash)
	$Trouble.text = "Trouble: " + str(trouble)

func _on_sleep_pressed() -> void:
	print('sleeping')
	end_day.emit()
