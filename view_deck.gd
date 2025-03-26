extends Node2D

@export var cat_in_house: PackedScene
var sprites : Array[Node2D]

func _ready():
	pass
	
func draw_cats(cats : Array[Cat]):
	var x_pos = 0
	var y_pos = 0
	
	var cat_num = 0
	for cat in cats:
		var cat_in_house_instance = cat_in_house.instantiate()
		cat_in_house_instance.disabled = true
		cat_in_house_instance.cat = cat
		add_child(cat_in_house_instance)
		cat_in_house_instance.position.x = x_pos
		cat_in_house_instance.position.y = y_pos
		if cat.animated_sprite:
			var cat_sprite_instance = cat.animated_sprite.instantiate()
			var placeholder_node = cat_in_house_instance.get_node("AnimatedSprite")
			cat_sprite_instance.position = placeholder_node.position
			cat_in_house_instance.add_child(cat_sprite_instance)
			cat_sprite_instance.play()
			cat_in_house_instance.remove_child(placeholder_node)
		cat_num += 1
		x_pos += 220
		if cat_num % 7 == 0:
			x_pos = 0
			y_pos += 150


func _on_exit_pressed() -> void:
	self.hide()
	for sprite in sprites:
		sprite.queue_free()
	sprites = []
