extends Cat
class_name CatJam

func get_popularity(cats : Array[Cat], tree_size : int):
	# Count the number of catjams
	var catjams = 0
	for cat in cats:
		if cat is CatJam:
			catjams += 1
	return catjams + popularity

func get_synergy_highlight_color(other: Cat) -> Color:
	return Color(0.3, 0.95, 1.0, 0.65) if other is CatJam else Color(0, 0, 0, 0)
