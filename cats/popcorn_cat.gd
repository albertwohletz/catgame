extends Cat

func get_popularity(cats : Array[Cat], tree_size : int):
	var pop = popularity
	for cat in cats:
		if cat != null and cat.get_effective_cat().name == 'Chill Cat':
			pop += 1
	return pop

func get_synergy_highlight_color(other: Cat) -> Color:
	return Color(1.0, 0.85, 0.2, 0.65) if (other != null and other.get_effective_cat().name == "Chill Cat") else Color(0, 0, 0, 0)
