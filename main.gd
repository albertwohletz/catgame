extends Node2D

@export var house_scene: PackedScene
@export var shop_scene: PackedScene
@export var gameover_scene: PackedScene
@export var cats : Array[Cat]
@export var tree_size : int = 5
@export var popularity : int = 0
@export var cash : int = 0
@export var day : int = 1
@export var max_days : int = 25
@export var available_cat_types : Array[Cat]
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
	load_house()
	
	# Preload available cats from filesystem (slow) while the first day is going..
	get_cats_from_dir()
 
func load_house():
	print('loading house with\n' + debug_string())
	if current_scene:
		current_scene.queue_free()
	current_scene = house_scene.instantiate()
	current_scene.cat_resources = cats.duplicate()
	current_scene.cat_tower_size = tree_size
	current_scene.total_pop = popularity
	current_scene.cash = cash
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
		current_scene = gameover_scene.instantiate()
		add_child(current_scene)
	
func _on_shop_switch_scene():
	cash = current_scene.cash
	popularity = current_scene.popularity
	tree_size = current_scene.cat_tower_size
	load_house()
	day += 1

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
			else:
				print("Warning: Resource at '", resource_path, "' is not a Cat resource.")
		filename = dir.get_next()
	dir.list_dir_end()
