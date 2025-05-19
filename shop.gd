extends Node2D

@export var available_cat_types : Array[Cat]
@export var current_cats: Array[Cat]
@export var max_each_cat : int = 4
@export var cat_in_shop: PackedScene
@export var popularity : int = 0
@export var cash : int = 0
@export var cat_tower_size : int = 5
@export var day: int
const num_cats_per_row : int = 5

var cats_in_shop : Array[Node]
signal scene_ended
	
func cat_sorter(a, b):
	# Sorts by ascending cost
	if a.cost < b.cost:
		return true
	return false
	
func get_cat_tower_upgrade_cost(cat_tower_size):
	return min(cat_tower_size-3, 12)

func update_labels():
	$PopularityLabel.text = str(popularity)
	$CashLabel.text = '$' + str(cash)
	$UpgradeTree.get_node("TreeUpgradeCostLabel").text = '$' + str(get_cat_tower_upgrade_cost(cat_tower_size))
	$UpgradeTree.get_node("TreeLevelLabel").text = str(cat_tower_size)
	$DayLabel.text = str(25-day)
	
	for cat_in_shop in cats_in_shop:
		if cat_in_shop.cat.cost > popularity and not cat_in_shop.cat.star:
			cat_in_shop.disable()
	
func _ready():
	# Sort cats by price
	available_cat_types.sort_custom(cat_sorter)
	var xpos = 10
	var ypos = 10
	var cat_count = 0
	for cat in available_cat_types:
		cat_count += 1
		
		# Count how many of this cat is owned
		var num_owned = 0
		for owned_cat in current_cats:
			if owned_cat.name == cat.name:
				num_owned += 1
		
		print('creating cat_in_shop_instance' + cat.name)
		var cat_shop_instance = cat_in_shop.instantiate()
		cat_shop_instance.connect("buy_cat", _on_buy_cat) # Connect
		cat_shop_instance.cat = cat
		if cat.star:
			cat_shop_instance.num_available = 999
		else:
			cat_shop_instance.num_available = max_each_cat - num_owned
			
		$ShopContainer.add_child(cat_shop_instance)
		cat_shop_instance.position.x = xpos
		cat_shop_instance.position.y = ypos
		
		#if cat.animated_sprite:
			#var cat_sprite_instance = cat.animated_sprite.instantiate()
			#var placeholder_node = cat_shop_instance.get_node("AnimatedSprite")
			#cat_sprite_instance.position = placeholder_node.position
			#cat_shop_instance.add_child(cat_sprite_instance)
			#cat_sprite_instance.play()
			#cat_shop_instance.remove_child(placeholder_node)
		#else:
			#print("Could not find animated sprite for" + cat.name)
		
		xpos += cat_shop_instance.get_size().x
		if cat_count % num_cats_per_row == 0:
			xpos = 10
			ypos += cat_shop_instance.get_size().y
		cats_in_shop.append(cat_shop_instance)
	update_labels()

func _on_buy_cat(cat : Cat):
	print("Buying " + cat.name)
	if popularity >= cat.cost:
		popularity -= cat.cost
		current_cats.append(cat.duplicate())
	
	update_labels()

func _on_end_day_pressed() -> void:
	print("_on_end_day_pressed")
	emit_signal("scene_ended") # Replace with function body.


func _on_upgrade_tree_button_pressed() -> void:
	var cost = get_cat_tower_upgrade_cost(cat_tower_size)
	if cash >= cost:
		cash -= cost
		cat_tower_size += 1
		update_labels()


func _on_view_deck_button_down() -> void:
	$ViewDeck.visible = true
	$ViewDeck.draw_cats(current_cats, false)
