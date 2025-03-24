extends Node2D

@export var available_cat_types : Array[Cat]
@export var current_cats: Array[Cat]
@export var max_each_cat : int = 4
@export var cat_in_shop: PackedScene
@export var popularity : int = 0
@export var cash : int = 0
@export var cat_tower_size : int = 0

signal scene_ended

	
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
	update_labels()
	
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
	if cash >= cost:
		cash -= cost
		cat_tower_size += 1
		update_labels()
