extends Node2D

@export var cat_resources : Array[Cat]
@export var cat_tower_size: int = 5
@export var total_pop: int = 0
@export var total_cash: int = 0

var popularity = 0
var cash = 0
var trouble = 0

var cats_inside : Array[Cat]
var cats_outside : Array[Cat]

signal scene_ended
		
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
	display_cat(cat, cat_pos.x, cat_pos.y)
	update_stats()

func display_cats(cat_resources : Array[Cat], x_pos : int):
	var cat_spacing = 100 # Adjust spacing as needed
	var y_pos = 100 # Adjust starting x position

	for cat_resource in cat_resources:
		display_cat(cat_resource, x_pos, y_pos)
		y_pos += 100

func display_cat(cat : Cat, x_pos: int, y_pos: int):
	if cat == null:
		print('trying to display null cat')
		return
	if cat.animated_sprite:
		var cat_instance = cat.animated_sprite.instantiate()
		add_child(cat_instance)
		cat_instance.position.x = x_pos
		cat_instance.position.y = y_pos
		cat_instance.play()
	else:
		print("Warning: Cat resource '", cat.name, "' has no animated_sprite assigned.")

func update_stats():
	popularity = 0
	cash = 0
	trouble = 0
	for cat in cats_inside:
		if cat != null:
			popularity += cat.get_popularity(cats_inside)
			cash += cat.cash
			trouble += cat.trouble
	$UI.update_stats(popularity, cash, trouble)
	$CatTower.set_trouble(trouble)
	
	if trouble >= 3:
		$TroublePanel.show()
	
func _ready():
	cats_outside = cat_resources
	$CatTower.create_tower(cat_tower_size)
	print('house_ready with ' + str(len(cats_outside)) + ' cats outside ')
	
func _process(delta):
	if Input.is_action_just_pressed("open_door"):
		open_door()

func _on_ui_end_day() -> void:
	update_stats()
	total_pop += popularity
	total_cash += cash
	print('finishing day with pop=' + str(total_pop) + ' cash=' + str(cash))
	emit_signal("scene_ended")
	
func _on_end_day_pressed() -> void:
	emit_signal("scene_ended")
