extends Cat
class_name CatJam

func get_popularity(cats : Array[Cat], tree_size : int):
	# Count the number of catjams
	var catjams = 0
	for cat in cats:
		if cat.name == 'CatJam':
			catjams += 1
	return catjams + popularity
