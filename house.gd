extends Node2D

@export var cat_resources : Array[Cat]
@export var cat_tower_size: int = 3

var cats_inside : Array[Cat]
var cats_outside : Array[Cat]
		
func open_door():
	if cats_outside.is_empty():
		print("There are no cats outside!")
		return
	if cat_tower_size <= len(cats_inside):
		print("Cat Tower is full!")
		return
		
	# Pick a random cat from outside
	var cat = cats_outside.pick_random()
	cats_outside.erase(cat)
	cats_inside.append(cat)
	var cat_pos = $CatTower.get_cat_position(len(cats_inside) - 1)
	$CatDisplay.display_cat(cat, cat_pos.x, cat_pos.y)
	update_stats()

func update_stats():
	var popularity = 0
	var cash = 0
	var trouble = 0
	
	for cat in cats_inside:
		popularity += cat.popularity
		cash += cat.cash
		trouble += cat.trouble
		
	print('updating stats to...')
	$UI.update_stats(popularity, cash, trouble)
	
func _ready():
	cats_outside = cat_resources
	$CatTower.create_tower(cat_tower_size)
	
func _process(delta):
	if Input.is_action_just_pressed("open_door"):
		open_door()
