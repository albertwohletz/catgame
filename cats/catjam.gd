extends Cat

func get_popularity(cats : Array[Cat]):
	# Count the number of catjams
	var catjams = 0
	for cat in cats:
		if cat.name == 'CatJam':
			catjams += 1
	return catjams
