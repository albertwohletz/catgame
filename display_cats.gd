extends Node

func display_cats(cat_resources : Array[Cat], x_pos : int):
	var cat_spacing = 100 # Adjust spacing as needed
	var y_pos = 100 # Adjust starting x position

	for cat_resource in cat_resources:
		display_cat(cat_resource, x_pos, y_pos)
		y_pos += 100

func display_cat(cat : Cat, x_pos: int, y_pos: int):
	if cat.animated_sprite:
		var cat_instance = cat.animated_sprite.instantiate()
		add_child(cat_instance)
		cat_instance.position.x = x_pos
		cat_instance.position.y = y_pos
		cat_instance.play()
	else:
		print("Warning: Cat resource '", cat.name, "' has no animated_sprite assigned.")
