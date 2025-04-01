extends Cat

# +2 [color=yellow]popularity[/color] per [color=red]♫ Noise[/color].
func get_popularity(cats : Array[Cat], tree_size : int):
	var pop = popularity
	for cat in cats:
		if cat.name == 'Chill Cat':
			# TODO: Highlight chill cat when scoring.
			pop += 1
	return pop
