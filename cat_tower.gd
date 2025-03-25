extends Node2D

@export var tower_segment: Texture2D
@export var segment_count: int = 5
@export var x_pos: int = 100
@export var y_pos_start: int = 200
@export var gap: int = 150
@export var max_height: int = 8 # How big before second level

var sprites : Array[Sprite2D]

func _ready():
	pass

func get_cat_position(cat_num: int) -> Vector2:
	var top_node = get_node("Top")
	var tower_sprite = sprites[cat_num]
	var pos = tower_sprite.position
	pos.y = pos.y - tower_sprite.texture.get_size().y / 4 - 80
	pos.x = pos.x - 145
	return pos

func set_trouble(trouble):
	$LotsTroubleCat.hide()
	$SomeTroubleCat.hide()
	$NoTroubleCat.hide()
	
	if trouble <= 0:
		$NoTroubleCat.show()
	elif trouble == 1:
		$SomeTroubleCat.show()
	elif trouble == 2:
		$LotsTroubleCat.show()
	
func get_segment_position(top_node, segment):
	var x = top_node.position.x+top_node.texture.get_size().x/2 - 10 + (segment / max_height) * (top_node.texture.get_size().x + 100)
	return Vector2(
			x, 
			top_node.position.y+top_node.texture.get_size().y + (segment % max_height) * gap - 60
		)
	
func create_tower(segment_count):
	print('create_tower with ' + str(segment_count))

	if not tower_segment:
		printerr("TowerSegment Texture2D is not assigned.")
		return
		
	if not has_node("Top"):
		print("Child node 'Top' not found.")
		return
		
	var top_node = get_node("Top")

	for i in range(segment_count):
		var sprite = Sprite2D.new()
		sprite.texture = tower_segment
		sprite.position = get_segment_position(top_node, i)
		
		#sprite.position = Vector2(0, i * tower_segment.get_height()) # Stack vertically upwards
		add_child(sprite)
		sprites.append(sprite)
