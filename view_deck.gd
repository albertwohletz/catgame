extends Node2D

@export var cat_in_house: PackedScene
var sprites : Array[Node]
signal picked_cat(cat)

func _ready():
	pass
	
func draw_cats(cats : Array[Cat], pick_cat: bool):
	if pick_cat:
		$House.visible = false
	else:
		$House.visible = true
		
	var x_pos = 0
	var y_pos = 0
	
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
		#if cat.animated_sprite:
			#var cat_sprite_instance = cat.animated_sprite.instantiate()
			#var placeholder_node = cat_in_house_instance.get_node("AnimatedSprite")
			#if placeholder_node != null:
				#printerr("No placeholder node for" + str(cat_sprite_instance))
				#cat_sprite_instance.position = placeholder_node.position
			#cat_in_house_instance.add_child(cat_sprite_instance)
			#cat_sprite_instance.play()
			#cat_in_house_instance.remove_child(placeholder_node)
		cat_num += 1
		x_pos += 220
		if cat_num % 7 == 0:
			x_pos = 0
			y_pos += 150

func clean_up():
	self.hide()
	for sprite in sprites:
		sprite.queue_free()
	sprites = []

func _on_click_cat(cat: Cat, cat_object):
	emit_signal("picked_cat", cat)
	clean_up()

func _on_exit_pressed() -> void:
	clean_up()
