extends Node2D

@export var tower_segment: Texture2D
@export var segment_count: int = 5
@export var x_pos: int = 100
@export var y_pos_start: int = 200
@export var gap: int = 150
@export var max_height: int = 6 # How big before second level

var sprites : Array[Sprite2D]

func _ready():
	pass
	
func get_tower_node(cat_num: int) -> Sprite2D:
	var tower_sprite = sprites[cat_num]
	return tower_sprite

func show_trouble_exclamation():
	$AnimationPlayer.play("exclamation_flash")

func set_trouble(trouble):
	if trouble <= 1:
		$Pivot.get_node("NoTroubleCat").show()
		$Pivot.get_node("TroubleCat").hide()
	elif trouble == 2:
		$Pivot.get_node("NoTroubleCat").hide()
		$Pivot.get_node("TroubleCat").show()
	
func get_segment_position(top_node, segment):
	var x = top_node.position.x+top_node.texture.get_size().x/2 - 10 + (segment / max_height) * (top_node.texture.get_size().x + 65)
	var y = top_node.position.y+top_node.texture.get_size().y + (5-segment % max_height) * gap
	return Vector2(x,y)

func hide_cat():
	$Pivot.get_node("NoTroubleCat").hide()
	$Pivot.get_node("TroubleCat").hide()

func collapse(cat_in_house):
	var angry_cat = $Pivot.get_node_or_null("AngryCat")
	if angry_cat:
		angry_cat.visible = true
		if angry_cat.has_method("play"):
			angry_cat.play()
	$Pivot.get_node("NoTroubleCat").hide()
	$Pivot.get_node("TroubleCat").hide()
	
	$Pivot.get_node("Top").add_child(cat_in_house)
	var tween = create_tween().set_loops()
	tween.tween_property($Pivot, "rotation_degrees", 75, 5.0).set_ease(Tween.EASE_IN_OUT)
	var original_position = $Pivot.get_node("Top").position
	var bounce_duration = 2.0
	var bounce_height = 50
	cat_in_house.position.x = -90.0
	
	var tween2 = create_tween().set_loops() # Loop the animation
	tween2.tween_property(cat_in_house, "position:y", -300 - bounce_height, 0.2).set_ease(Tween.EASE_IN_OUT)
	tween2.tween_property(cat_in_house, "position:y", -300, 0.2).set_ease(Tween.EASE_IN_OUT)
	
func create_tower(segment_count):
	print('create_tower with ' + str(segment_count))
	for s in sprites:
		if is_instance_valid(s):
			s.queue_free()
	sprites.clear()
		
	var top_node = $Pivot.get_node("Top")

	for i in range(segment_count):
		var sprite = Sprite2D.new()
		sprite.texture = tower_segment
		sprite.position = get_segment_position(top_node, i)
		sprite.offset.y = -80 # for collapse
		
		$Pivot.add_child(sprite)
		sprites.append(sprite)
