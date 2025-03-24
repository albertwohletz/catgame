extends Node2D

@export var available_cat_types : Array[Cat]
@export var current_cats: Array[Cat]
@export var max_each_cat : int = 4
@export var cat_in_shop: PackedScene
@export var cat_resource_folder: String = "res://cats/"
@export var popularity : int = 0
@export var cash : int = 0
@export var cat_tower_size : int = 0

signal scene_ended

func get_cats_from_dir():
	var dir = DirAccess.open(cat_resource_folder)
	dir.list_dir_begin()
	var filename = dir.get_next()
	while filename != "":
		if filename.get_extension() == "tres" and filename != "base_cat.tres":
			var resource_path = cat_resource_folder + filename
			var resource = load(resource_path)
			if resource is Cat: # Make sure the resource is a Cat
				if resource.cost > 0: # 0 cost cats can't be bought.
					available_cat_types.append(resource)
				print("added cat resource" + resource.name + " from " + filename)
			else:
				print("Warning: Resource at '", resource_path, "' is not a Cat resource.")
		filename = dir.get_next()
	dir.list_dir_end()
	
func cat_sorter(a, b):
	# Sorts by ascending cost
	if a.cost < b.cost:
		return true
	return false
	
func update_labels():
	$PopularityLabel.text = 'Popularity: ' + str(popularity)
	$CashLabel.text = '$' + str(cash)
	$UpgradeTree.get_node("TreeUpgradeCostLabel").text = '$' + str(cat_tower_size-3)
	$UpgradeTree.get_node("TreeLevelLabel").text = str(cat_tower_size)
	
func _ready():
	get_cats_from_dir()
	
	# Sort cats by price
	available_cat_types.sort_custom(cat_sorter)
	var xpos = 100
	var ypos = 100
	const num_cats_per_row = 5
	for cat in available_cat_types:
		var cat_instance = cat_in_shop.instantiate()
		
		cat_instance.connect("buy_cat", _on_buy_cat) # Connect
		cat_instance.cat = cat
		$ShopContainer.add_child(cat_instance)
		cat_instance.position.x = xpos
		cat_instance.position.y = ypos
		if cat.animated_sprite:
			var cat_sprite_instance = cat.animated_sprite.instantiate()
			cat_instance.add_child(cat_sprite_instance)
			cat_sprite_instance.play()
		else:
			print("Could not find animated sprite for" + cat.name)
		
		xpos += 220
		if xpos >= 220*num_cats_per_row+100:
			xpos = 100
			ypos += 300

func _on_buy_cat(cat : Cat):
	print("Buying " + cat.name)
	if popularity >= cat.cost:
		popularity -= cat.cost
		current_cats.append(cat)
	
	update_labels()

func _on_end_day_pressed() -> void:
	emit_signal("scene_ended") # Replace with function body.


func _on_upgrade_tree_button_pressed() -> void:
	var cost = cat_tower_size-3
	if popularity >= cost:
		popularity -= cost
		cat_tower_size += 1
		update_labels()
