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

func get_cat_position(cat_num: int) -> Vector2:
	var top_node = $Pivot.get_node("Top")
	var tower_sprite = sprites[cat_num]
	var pos = tower_sprite.position + position
	pos.y = pos.y - tower_sprite.texture.get_size().y / 4 - 80
	pos.x = pos.x - 95
	return pos

func set_trouble(trouble):
	if trouble <= 1:
		$Pivot.get_node("NoTroubleCat").show()
		$Pivot.get_node("TroubleCat").hide()
	elif trouble == 2:
		$Pivot.get_node("NoTroubleCat").hide()
		$Pivot.get_node("TroubleCat").show()
	
func get_segment_position(top_node, segment):
	var x = top_node.position.x+top_node.texture.get_size().x/2 - 10 + (segment / max_height) * (top_node.texture.get_size().x + 65)
	return Vector2(
			x, 
			# top_node.position.y+top_node.texture.get_size().y + (segment % max_height) * gap - 60
			top_node.position.y+top_node.texture.get_size().y + (segment % max_height) * gap - 60
		)
		
func collapse():
	var tween = create_tween().set_loops()
	tween.tween_property($Pivot, "rotation_degrees", 90, 5.0)
	
func create_tower(segment_count):
	print('create_tower with ' + str(segment_count))
		
	var top_node = $Pivot.get_node("Top")

	for i in range(segment_count):
		var sprite = Sprite2D.new()
		sprite.texture = tower_segment
		sprite.position = get_segment_position(top_node, i)
		sprite.offset.y = -80 # for collapse
		
		$Pivot.add_child(sprite)
		sprites.append(sprite)
