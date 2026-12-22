extends Node2D

const UIStyle = preload("res://ui_style.gd")

@export var cat_in_house: PackedScene
var sprites : Array[Node]
var _toggle_timers : Array[Timer] = []
signal picked_cat(cat)

func _ready():
	UIStyle.style_button($Exit, "cream", 42, 22)
	
func draw_cats(cats : Array[Cat], pick_cat: bool):
	_clear_entries()
	var x_pos = 58
	var y_pos = 32
	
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
		x_pos += 225
		if cat_num % 7 == 0:
			x_pos = 58
			y_pos += 160
	
		if cat.is_quantum():
			var toggle_timer = Timer.new()
			toggle_timer.wait_time = 1.0
			toggle_timer.timeout.connect(func():
				cat.shop_toggle_alive()
				if is_instance_valid(cat_in_house_instance):
					cat_in_house_instance.refresh_display()
			)
			add_child(toggle_timer)
			toggle_timer.start()
			_toggle_timers.append(toggle_timer)

func _clear_entries():
	for timer in _toggle_timers:
		if is_instance_valid(timer):
			timer.stop()
			timer.queue_free()
	_toggle_timers.clear()
	for sprite in sprites:
		if is_instance_valid(sprite):
			sprite.queue_free()
	sprites = []

func clean_up():
	self.hide()
	_clear_entries()

func _on_click_cat(cat: Cat, cat_object):
	clean_up()
	emit_signal("picked_cat", cat)

func _on_exit_pressed() -> void:
	clean_up()
	emit_signal("picked_cat", null)
