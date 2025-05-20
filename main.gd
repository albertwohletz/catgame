extends Node2D

@export var house_scene: PackedScene
@export var shop_scene: PackedScene
@export var cats : Array[Cat] # Starting deck
@export var available_cat_types : Array[Cat] # Cats avaialable in shop.
@export var tree_size : int = 5
@export var popularity : int = 0
@export var cash : int = 0
@export var day : int = 1
@export var max_days : int = 25
@export var cat_resource_folder: String = "res://cats/"

var current_scene = null

func debug_string():
	var s = 'Num Cats: ' + str(len(cats)) + "\n"
	s += "TreeSize: " + str(tree_size) + "\n"
	s += "Popularity: " + str(popularity) + "\n"
	s += "Cash: " + str(cash) + "\n"
	s += "Day: " + str(day) + "\n"
	return s

func _ready():
	pass
 
func load_house():
	print('loading house with\n' + debug_string())
	if current_scene:
		current_scene.queue_free()
	current_scene = house_scene.instantiate()
	current_scene.cat_resources = cats.duplicate()
	current_scene.cat_tower_size = tree_size
	current_scene.total_pop = popularity
	current_scene.total_cash = cash
	current_scene.day = day
	current_scene.connect("scene_ended", _on_house_switch_scene) # Connect the signal.
	add_child(current_scene)

func load_shop():
	print('loading shop with\n' + debug_string())
	if current_scene:
		current_scene.queue_free()
	current_scene = shop_scene.instantiate()
	current_scene.popularity = popularity
	current_scene.cash = cash
	current_scene.cat_tower_size = tree_size
	current_scene.current_cats = cats
	current_scene.available_cat_types = available_cat_types
	current_scene.day = day
	current_scene.connect("scene_ended", _on_shop_switch_scene) # Connect the signal.
	add_child(current_scene)
	
	
func _on_house_switch_scene():
	cash = current_scene.total_cash
	popularity = current_scene.total_pop
	if day < max_days:
		load_shop()
	else:
		$GameOver.visible = true
	
func _on_shop_switch_scene():
	cash = current_scene.cash
	popularity = current_scene.popularity
	tree_size = current_scene.cat_tower_size
	load_house()
	day += 1


func _on_start_game_start_game(cats: Variant) -> void:
	available_cat_types = cats
	$StartGame.queue_free()
	load_house()
