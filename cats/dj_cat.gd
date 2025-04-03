extends Cat
class_name DjCat

func get_cash(cats : Array[Cat]):
	# Number of positive trouble, canceled trouble does not count negatively.
	var trouble_count = 0
	for cat in cats:
		if cat.trouble > 0:
			trouble_count += 1
	return cash + 2 * trouble_count
