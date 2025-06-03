extends Cat
class_name DjCat

func get_cash(cats : Array[Cat]):
	# Number of positive trouble, canceled trouble does not count negatively.
	var trouble_count = 0
	for cat in cats:
		if not cat.silenced and cat.trouble > 0:
				trouble_count += 2
	return cash + trouble_count
