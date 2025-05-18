extends Cat
class_name ClownCat

func get_popularity(cats : Array[Cat], tree_size : int):
	if len(cats) != tree_size or cats == []:
		return popularity
	else:
		return popularity+5
