extends Cat

# +2 [color=yellow]popularity[/color] per [color=red]♫ Noise[/color].
func get_popularity(cats : Array[Cat], tree_size : int):
	# Number of positive trouble, canceled trouble does not count negatively.
	var trouble_count = 0
	for cat in cats:
		if not cat.silenced and cat.trouble > 0:
			trouble_count += 1
	return popularity + 2 * trouble_count
