extends Node2D

@export var house_scene: PackedScene
@export var shop_scene: PackedScene
@export var cats : Array[Cat]
@export var tree_size : int = 5
@export var popularity : int
@export var cash : int
@export var day : int = 1

var current_scene = null

func _ready():
	load_house()
 
func load_house():
	if current_scene:
		current_scene.queue_free()
	current_scene = house_scene.instantiate()
	current_scene.cat_resources = cats
	current_scene.cat_tower_size = 5
	current_scene.connect("scene_ended", _on_house_switch_scene) # Connect the signal.
	add_child(current_scene)

func load_shop():
	if current_scene:
		current_scene.queue_free()
	current_scene = shop_scene.instantiate()
	current_scene.popularity = popularity
	current_scene.cash = cash
	current_scene.cat_tower_size = tree_size
	current_scene.current_cats = cats
	current_scene.connect("scene_ended", _on_shop_switch_scene) # Connect the signal.
	add_child(current_scene)
	
	
func _on_house_switch_scene():
	cash = current_scene.total_cash
	popularity = current_scene.total_pop
	load_shop()
	
func _on_shop_switch_scene():
	cash = current_scene.cash
	popularity = current_scene.popularity
	load_house()
