extends Node2D

const GameConstants = preload("res://game_constants.gd")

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
	return min(cat_tower_size - 3, GameConstants.MAX_TOWER_UPGRADE_COST)

func update_labels():
	$PopularityLabel.text = "%d/%d" % [popularity, GameConstants.MAX_POPULARITY]
	$CashLabel.text = "%d / %d" % [cash, GameConstants.MAX_CASH]
	$UpgradeTree.get_node("TreeUpgradeCostLabel").text = '$' + str(get_cat_tower_upgrade_cost(cat_tower_size))
	$UpgradeTree.get_node("TreeLevelLabel").text = str(cat_tower_size)
	$DayLabel.text = str(GameConstants.MAX_DAYS - day)
	
	for cat_in_shop in cats_in_shop:
		if cat_in_shop.cat.cost > popularity:
			cat_in_shop.disable()
	
func _ready():
	# Sort cats by price
	available_cat_types.sort_custom(cat_sorter)
	for cat in available_cat_types:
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
			cat_shop_instance.num_owned = num_owned
			cat_shop_instance.num_available = 999
		else:
			cat_shop_instance.num_available = max_each_cat - num_owned
			
		$ShopContainer.add_child(cat_shop_instance)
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
		$UpgradeSound.play()
		$UpgradeSound2.play()

func _on_view_deck_btn_pressed() -> void:
	$ViewDeck.visible = true
	$ViewDeck.draw_cats(current_cats, false)


func _on_upgrade_tree_mouse_entered() -> void:
	$UpgradeTree.get_node("UpgradeHelp").visible = true

func _on_upgrade_tree_mouse_exited() -> void:
	$UpgradeTree.get_node("UpgradeHelp").visible = false


func _on_upgrade_tree_button_mouse_entered() -> void:
	$UpgradeTree.get_node("UpgradeHelp").visible = true
