extends Node2D

@export var cat_in_house: PackedScene
var sprites : Array[Node]
signal picked_cat(cat)

func _ready():
	pass
	
func draw_cats(cats : Array[Cat], pick_cat: bool):
	var x_pos = 20
	var y_pos = 20
	
	var cat_num = 0
	for cat in cats:
		var cat_in_house_instance = cat_in_house.instantiate()
		sprites.append(cat_in_house_instance)
		
		if pick_cat:
			cat_in_house_instance.connect("click_cat", _on_click_cat)
		if not pick_cat:
			cat_in_house_instance.disabled = true
		cat_in_house_instance.cat = cat
		add_child(cat_in_house_instance)
		cat_in_house_instance.position.x = x_pos
		cat_in_house_instance.position.y = y_pos
		cat_num += 1
		x_pos += 220
		if cat_num % 7 == 0:
			x_pos = 20
			y_pos += 150
	
		if cat.name == "Schrödinger's cat":
			cat_toggle(cat)
		
func cat_toggle(cat):
	print('cat_toggle')
	cat.shop_toggle_alive()
	var tempTimer = get_tree().create_timer(1)
	tempTimer.timeout.connect(func(): 
		cat_toggle(cat)
	)

func clean_up():
	self.hide()
	for sprite in sprites:
		sprite.queue_free()
	sprites = []
	emit_signal("picked_cat", null)

func _on_click_cat(cat: Cat, cat_object):
	emit_signal("picked_cat", cat)
	clean_up()

func _on_exit_pressed() -> void:
	clean_up()
