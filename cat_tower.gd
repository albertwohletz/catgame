extends Node2D

@export var tower_segment: Texture2D
@export var segment_count: int = 5
@export var x_pos: int = 100
@export var y_pos_start: int = 200
@export var gap: int = 150

func _ready():
	pass

func get_cat_position(cat_num: int) -> Vector2:
	var pos = Vector2()
	var top_node = get_node("Top")
	pos.x = top_node.position.x+top_node.texture.get_size().x/2 + 30;
	pos.y = top_node.position.y+top_node.texture.get_size().y + cat_num * gap - 140;
	return pos

func set_trouble(trouble):
	$LotsTroubleCat.hide()
	$SomeTroubleCat.hide()
	$NoTroubleCat.hide()
	
	if trouble == 0:
		$NoTroubleCat.show()
	elif trouble == 1:
		$SomeTroubleCat.show()
	elif trouble == 2:
		$LotsTroubleCat.show()
	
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
		sprite.position = Vector2(
			top_node.position.x+top_node.texture.get_size().x/2 - 10, 
			top_node.position.y+top_node.texture.get_size().y + i * gap - 60
		) # Stack vertically upwards
		
		#sprite.position = Vector2(0, i * tower_segment.get_height()) # Stack vertically upwards
		add_child(sprite)
