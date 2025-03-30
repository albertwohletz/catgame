extends Cat
class_name ClownCat

func get_popularity(cats : Array[Cat], tree_size : int):
	if len(cats) == tree_size:
		return 5
	else:
		return 0
