extends Cat

# +2 [color=yellow]popularity[/color] per [color=red]♫ Noise[/color].
func get_popularity(cats : Array[Cat], tree_size : int):
	# Number of positive trouble, canceled trouble does not count negatively.
	var trouble_count = 0
	for cat in cats:
		if not cat.silenced and cat.trouble > 0:
			trouble_count += cat.trouble
	return popularity + 2 * trouble_count

func get_synergy_highlight_color(other: Cat) -> Color:
	return Color(1.0, 0.3, 0.7, 0.65) if (not other.silenced and other.trouble > 0) else Color(0, 0, 0, 0)
