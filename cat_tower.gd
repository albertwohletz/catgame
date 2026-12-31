extends Node2D

const UIStyle = preload("res://ui_style.gd")

@export var tower_segment: Texture2D
@export var segment_count: int = 5
@export var x_pos: int = 100
@export var y_pos_start: int = 200
@export var gap: int = 150
@export var max_height: int = 6 # How big before second level

var sprites : Array[Sprite2D]
var _overflow_wobble_tween: Tween = null
var _overflow_bounce_tween: Tween = null
var _collapse_tween: Tween = null
var _overflow_cat_node: Node = null

func _ready():
	var exclaim = get_node_or_null("Pivot/Exclamation")
	if exclaim is Label:
		exclaim.text = "! 2/3 NOISE !"
		exclaim.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		exclaim.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		exclaim.add_theme_stylebox_override("normal", UIStyle.make_panel_style(UIStyle.NOISE_PILL_BG, UIStyle.CREAM_BG, 10, 2, 4, 10, 4))
		exclaim.add_theme_color_override("font_color", Color.WHITE)
		exclaim.add_theme_constant_override("outline_size", 0)
		exclaim.add_theme_font_size_override("font_size", 18)
		var f := UIStyle.get_font()
		if f != null:
			exclaim.add_theme_font_override("font", f)
	
func get_tower_node(cat_num: int) -> Sprite2D:
	var tower_sprite = sprites[cat_num]
	return tower_sprite

func show_trouble_exclamation():
	$AnimationPlayer.play("exclamation_flash")

func set_trouble(trouble):
	var exclaim = $Pivot.get_node_or_null("Exclamation")
	if trouble <= 1:
		if has_node("AnimationPlayer"):
			$AnimationPlayer.stop()
		$Pivot.get_node("NoTroubleCat").show()
		$Pivot.get_node("TroubleCat").hide()
		if exclaim != null:
			exclaim.hide()
	elif trouble == 2:
		$Pivot.get_node("NoTroubleCat").hide()
		$Pivot.get_node("TroubleCat").show()
		if exclaim != null:
			exclaim.show()
	else:
		if has_node("AnimationPlayer"):
			$AnimationPlayer.stop()
		if exclaim != null:
			exclaim.hide()
	
func get_segment_position(top_node, segment):
	var x = top_node.position.x+top_node.texture.get_size().x/2 - 10 + (segment / max_height) * (top_node.texture.get_size().x + 65)
	var y = top_node.position.y+top_node.texture.get_size().y + (5-segment % max_height) * gap
	return Vector2(x,y)

func hide_cat():
	if has_node("AnimationPlayer"):
		$AnimationPlayer.stop()
	$Pivot.get_node("NoTroubleCat").hide()
	$Pivot.get_node("TroubleCat").hide()
	var exclaim = $Pivot.get_node_or_null("Exclamation")
	if exclaim != null:
		exclaim.hide()

func start_overflow_warning(cat_in_house: Node = null) -> void:
	if has_node("AnimationPlayer"):
		$AnimationPlayer.stop()
	var angry_cat = $Pivot.get_node_or_null("AngryCat")
	$Pivot.get_node("NoTroubleCat").hide()
	if angry_cat:
		angry_cat.visible = true
		if angry_cat.has_method("play"):
			angry_cat.play()
		$Pivot.get_node("TroubleCat").hide()
	else:
		# Keep the wincing topper cat visible beside the bouncing overflow cat instead of leaving an empty gap
		var t_cat: Node2D = $Pivot.get_node("TroubleCat")
		t_cat.position.x = -34.0
		t_cat.show()
	var exclaim = $Pivot.get_node_or_null("Exclamation")
	if exclaim != null:
		exclaim.hide()

	if _overflow_bounce_tween != null and _overflow_bounce_tween.is_valid():
		_overflow_bounce_tween.kill()
		_overflow_bounce_tween = null
	if is_instance_valid(_overflow_cat_node):
		_overflow_cat_node.queue_free()
		_overflow_cat_node = null

	if cat_in_house != null:
		_overflow_cat_node = cat_in_house
		if "hide_overlay_badges" in cat_in_house:
			cat_in_house.hide_overlay_badges = true
		if cat_in_house is Control:
			cat_in_house.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cat_in_house.z_index = 25
		cat_in_house.scale = Vector2(0.76, 0.76)
		var top_node: Node2D = $Pivot.get_node("Top")
		top_node.add_child(cat_in_house)
		var bounce_height := 18.0
		var base_y := -136.0
		if top_node.is_inside_tree():
			var min_local_y := 18.0 + bounce_height - top_node.global_position.y
			base_y = maxf(base_y, min_local_y)
		cat_in_house.position = Vector2(-22.0, base_y)
		_overflow_bounce_tween = create_tween().set_loops()
		_overflow_bounce_tween.tween_property(cat_in_house, "position:y", base_y - bounce_height, 0.2).set_ease(Tween.EASE_IN_OUT)
		_overflow_bounce_tween.tween_property(cat_in_house, "position:y", base_y, 0.2).set_ease(Tween.EASE_IN_OUT)

	if _overflow_wobble_tween != null and _overflow_wobble_tween.is_valid():
		_overflow_wobble_tween.kill()
	_overflow_wobble_tween = create_tween().set_loops()
	_overflow_wobble_tween.tween_property($Pivot, "rotation_degrees", 1.35, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_overflow_wobble_tween.tween_property($Pivot, "rotation_degrees", -1.35, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func trigger_collapse(duration: float = 1.2) -> void:
	if _overflow_wobble_tween != null and _overflow_wobble_tween.is_valid():
		_overflow_wobble_tween.kill()
		_overflow_wobble_tween = null
	if _collapse_tween != null and _collapse_tween.is_valid():
		_collapse_tween.kill()
	var dur := maxf(0.05, duration)
	_collapse_tween = create_tween()
	_collapse_tween.tween_property($Pivot, "rotation_degrees", 75.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func collapse(cat_in_house):
	start_overflow_warning(cat_in_house)
	trigger_collapse(1.25)
	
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
