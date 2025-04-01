extends Cat

func get_popularity(cats : Array[Cat], tree_size : int):
	# Number of empty spots +1
	return popularity + tree_size - len(cats)
