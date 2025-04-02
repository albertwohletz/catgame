extends Node2D

var CATS_DIRECTORY = "res://cats/"
@export var cats_out : Array[Cat]

signal start_game(cats)
		
var scenario_map = {
	0: ["chef_cat", "fortune_cat", "thief_cat", "clown_cat", "bongo_cat", "cookie_cat", "quiet_cat", "police_cat", "amogus_cat", "fisher_cat", "catjam", "love_cat", "party_cat"], 
	# Update
	1: ["laser_pointer_cat", "stretch_cat", "spock_cat", "popcorn_cat", "maracas_cat", "headphone_cat", "coder_cat", "spy_cat", "rave_cat", "knife_cat", "super_saiyan_cat", "party_cat", "cowboy_cat", "box_cat"], 
	2: ["bongo_cat", "quiet_cat", "photographer_cat", "kirby_cat", "cookie_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat", "dj_cat", "nyan_cat", "hero_cat"], 
	3: ["laser_pointer_cat", "thief_cat", "police_cat", "photographer_cat", "clown_cat", "chef_cat", "coder_cat", "wizard_cat", "witch_cat", "headphone_cat", "spy_cat", "meowth", "ghostbuster_cat"], 
	# NeedsMagician and wherewolf and cupid
	4: ["stretch_cat", "amogus_cat", "bug_catcher", "maracas_cat", "catjam", "fortune_cat", "king_cat", "super_saiyan_cat", "astronaut_cat", "hero_cat"]
}

var cat_resources = {
}

func _get_filepath(filename):
	return CATS_DIRECTORY.path_join(filename + '.tres')

func _load_cats_in_background():
	var dir = DirAccess.open(CATS_DIRECTORY)
	dir.list_dir_begin() # Initialize listing
	var file_name = dir.get_next()
	while file_name != "":
		# Skip directories, only process files
		if not dir.current_is_dir():
			if file_name.ends_with(".tres"):
				var cat_key = file_name.get_basename() # Get filename without ".tres"
				var full_path = _get_filepath(cat_key)
				# cat_resources[cat_key] = ResourceLoader.load_threaded_request(full_path)
				ResourceLoader.load_threaded_request(full_path)
		file_name = dir.get_next()

func _ready() -> void:
	_load_cats_in_background()
	
func clear_node_children(target_node: Node):
	# Basic check to ensure the target node is valid
	if not is_instance_valid(target_node):
		push_warning("Target node is not valid. Cannot clear children.")
		return

	print("Clearing all children of node: ", target_node.name)
	# Iterate through the children of the specified target_node
	for child in target_node.get_children():
		child.queue_free()
	print("All children of %s queued for deletion." % target_node.name)

func set_cats_available(cats : Array[Cat]):
	clear_node_children($CatsAvailable)
	cats_out = cats
	var x = 100
	var y = 100
	for cat in cats:
		if cat.animated_sprite == null:
			printerr("No animated sprite for " + cat.name)
		else:
			var cat_sprite_instance = cat.animated_sprite.instantiate()
			cat_sprite_instance.play()
			cat_sprite_instance.position.x = x
			cat_sprite_instance.position.y = y
			$CatsAvailable.add_child(cat_sprite_instance)
		
		# Label for Cat.
		var my_label = Label.new()
		my_label.text = cat.name
		my_label.position = Vector2(x-50, y+50)
		my_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		my_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var settings = LabelSettings.new()
		settings.font_size = 24
		settings.font_color = Color.BLACK
		my_label.label_settings = settings
		
		$CatsAvailable.add_child(my_label)
		x+=170

func load_cat(cat_name):
	if cat_name in cat_resources:
		return cat_resources[cat_name]

	var filepath = _get_filepath(cat_name)
	var status = ResourceLoader.load_threaded_get_status(filepath)
	match status:
		ResourceLoader.ThreadLoadStatus.THREAD_LOAD_LOADED:
			cat_resources[cat_name] = ResourceLoader.load_threaded_get(filepath)
			return cat_resources[cat_name]
		ResourceLoader.ThreadLoadStatus.THREAD_LOAD_IN_PROGRESS:
			printerr("THREAD_LOAD_IN_PROGRESS: ", cat_name)
		ResourceLoader.ThreadLoadStatus.THREAD_LOAD_FAILED:
			printerr("Error: THREAD_LOAD_FAILED: ", cat_name)
		ResourceLoader.ThreadLoadStatus.THREAD_LOAD_INVALID_RESOURCE:
			printerr("Error: THREAD_LOAD_INVALID_RESOURCE: ", cat_name)
		_:
			printerr("Error: Unknown load status for key: ", cat_name)
	return null
	
func load_cats(cats_list) -> Array[Cat]:
	var cats : Array[Cat]
	for cat_name in cats_list:
		var cat = load_cat(cat_name)
		while cat == null:
			cat = load_cat(cat_name)
		cats.append(cat)
	return cats
	
func load_scenario(scenario_id: int) :
	var cats_list = scenario_map[scenario_id]
	var cats = load_cats(cats_list)
	set_cats_available(cats)

func _on_scenario_list_item_selected(index: int) -> void:
	load_scenario(index)

func _on_button_pressed() -> void:
	emit_signal("start_game", cats_out)
