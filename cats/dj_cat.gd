extends Cat
class_name DjCat

func get_cash(cats : Array[Cat]):
	# Number of positive trouble, canceled trouble does not count negatively.
	var trouble_count = 0
	for cat in cats:
		if not cat.silenced and cat.trouble > 0:
			trouble_count += 2 * cat.trouble
	return cash + trouble_count

func get_synergy_highlight_color(other: Cat) -> Color:
	return Color(1.0, 0.3, 0.7, 0.65) if (not other.silenced and other.trouble > 0) else Color(0, 0, 0, 0)
