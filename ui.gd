extends Node2D

func update_stats(popularity, cash, trouble):
	$Popularity.text = "Popularity: " + str(popularity)
	$Cash.text = "Cash: " + str(cash)
	$Trouble.text = "Trouble: " + str(trouble)
