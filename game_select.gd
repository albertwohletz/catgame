extends Node2D

const UIStyle = preload("res://ui_style.gd")

var CATS_DIRECTORY = "res://cats/"
@export var cats_out : Array[Cat]
@export var cat_in_house: PackedScene
@export var selected_scenario: int
@export var selected_scenario_code: String
var meowable = true
var _user_interacted = false

signal start_game(cats)
		
var scenario_map = {
	0: ["chef_cat", "fortune_cat", "thief_cat", "clown_cat", "bongo_cat", "cookie_cat", "quiet_cat", "police_cat", "amogus_cat", "fisher_cat", "catjam", "love_cat", "party_cat"], 
	# Update
	1: ["laser_pointer_cat", "stretch_cat", "spock_cat", "popcorn_cat", "maracas_cat", "headphone_cat", "coder_cat", "spy_cat", "rave_cat", "knife_cat", "super_saiyan_cat", "alien_cat", "box_cat"], 
	2: ["shrodinger_cat", "quiet_cat", "photographer_cat", "coffee_cat", "cookie_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat", "dj_cat", "stonk_cat", "nyan_cat", "hero_cat"], 
	3: ["laser_pointer_cat", "thief_cat", "police_cat", "photographer_cat", "clown_cat", "chef_cat", "coder_cat", "wizard_cat", "witch_cat", "headphone_cat", "spy_cat", "meowth", "ghostbuster_cat"], 
	4: ["knife_cat","bongo_cat",
		"trampoline_cat", "stretch_cat", "amogus_cat", "bug_catcher", "maracas_cat", "catjam", "fortune_cat", "king_cat", "super_saiyan_cat", "astronaut_cat", "hero_cat"]
}
var star_cats : Array[String] = ["cowboy_cat", "box_cat", "meowth", "ghostbuster_cat", "astronaut_cat", "nyan_cat", "hero_cat", "alien_cat", "party_cat"]

var _legacy_basic_cats : Array[String] = ["chef_cat", "fortune_cat", "thief_cat", "clown_cat", "bongo_cat", "cookie_cat", "quiet_cat", "police_cat", 
	"amogus_cat", "fisher_cat", "catjam", "love_cat", "laser_pointer_cat", "stretch_cat", "spock_cat", "popcorn_cat", 
	"maracas_cat", "headphone_cat", "coder_cat", "spy_cat", "rave_cat", "knife_cat", "super_saiyan_cat", "photographer_cat", 
	"coffee_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat", "dj_cat", 
	"trampoline_cat", "bug_catcher", "shrodinger_cat"]

var basic_cats : Array[String] = ["chef_cat", "fortune_cat", "thief_cat", "clown_cat", "bongo_cat", "cookie_cat", "quiet_cat", "police_cat", 
	"amogus_cat", "fisher_cat", "catjam", "love_cat", "laser_pointer_cat", "stretch_cat", "spock_cat", "popcorn_cat", 
	"maracas_cat", "headphone_cat", "coder_cat", "spy_cat", "rave_cat", "knife_cat", "super_saiyan_cat", "photographer_cat", 
	"coffee_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat", "dj_cat", 
	"trampoline_cat", "bug_catcher", "shrodinger_cat", "kirby_cat", "stonk_cat"]

# Append newly enabled cats at the end so existing share-code bitmasks remain backwards-compatible.
var all_cats = _legacy_basic_cats + star_cats + ["kirby_cat", "stonk_cat"]

var cat_resources = {
}

var scores = {}

func _get_filepath(filename):
	return CATS_DIRECTORY.path_join(filename + '.tres')

func _load_cats_in_background():
	print("loading cats in background")
	var dir = DirAccess.open(CATS_DIRECTORY)
	dir.list_dir_begin() # Initialize listing
	var file_name = dir.get_next()
	while file_name != "":
		# Skip directories, only process files
		if not dir.current_is_dir():
			if file_name.ends_with(".tres"):
				var cat_key = file_name.get_basename() # Get filename without ".tres"
				var full_path = _get_filepath(cat_key)
				ResourceLoader.load_threaded_request(full_path)
				print("loading==", full_path)
		file_name = dir.get_next()

func _input(event: InputEvent) -> void:
	if not _user_interacted and (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey):
		if event.is_pressed():
			_user_interacted = true

func _process(delta: float) -> void:
	if _user_interacted and meowable:
		meowable = false
		$MeowPlayer.play_random_meow()
		var tempTimer = get_tree().create_timer(3)
		tempTimer.timeout.connect(func():
			meowable = true
		)

func _apply_theme() -> void:
	# Top header
	if has_node("HeaderTitle"):
		$HeaderTitle.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		$HeaderTitle.add_theme_color_override("font_outline_color", Color(1, 0.97, 0.90, 0.85))
		$HeaderTitle.add_theme_constant_override("outline_size", 4)
	if has_node("HeaderSubtitle"):
		$HeaderSubtitle.add_theme_color_override("font_color", UIStyle.INK_MUTED)

	# Cozy cream wooden-framed cards
	for card_name in ["CatsCard", "ScenarioCard", "YourStats", "Leaderboard"]:
		var card = get_node_or_null(card_name)
		if card is Panel:
			card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 20, 4, 8, 16, 12))

	# ScenarioList styling
	var sl: ItemList = $ScenarioList
	sl.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	sl.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var selected_sb = StyleBoxFlat.new()
	selected_sb.bg_color = UIStyle.POP_COLOR
	selected_sb.border_color = UIStyle.WOOD_BORDER
	selected_sb.set_border_width_all(2)
	selected_sb.set_corner_radius_all(12)
	selected_sb.content_margin_left = 14
	selected_sb.content_margin_right = 14
	selected_sb.content_margin_top = 6
	selected_sb.content_margin_bottom = 6
	sl.add_theme_stylebox_override("selected", selected_sb)
	sl.add_theme_stylebox_override("selected_focus", selected_sb)
	sl.add_theme_stylebox_override("hovered_selected", selected_sb)
	sl.add_theme_stylebox_override("hovered_selected_focus", selected_sb)
	sl.add_theme_stylebox_override("cursor", StyleBoxEmpty.new())
	sl.add_theme_stylebox_override("cursor_unfocused", StyleBoxEmpty.new())
	var hover_sb = StyleBoxFlat.new()
	hover_sb.bg_color = UIStyle.CREAM_BG_ALT
	hover_sb.set_corner_radius_all(12)
	hover_sb.content_margin_left = 14
	hover_sb.content_margin_right = 14
	hover_sb.content_margin_top = 6
	hover_sb.content_margin_bottom = 6
	sl.add_theme_stylebox_override("hovered", hover_sb)
	sl.add_theme_color_override("font_color", UIStyle.INK_DARK)
	sl.add_theme_color_override("font_hovered_color", UIStyle.WOOD_DARK)
	sl.add_theme_color_override("font_selected_color", UIStyle.WOOD_DARK)
	sl.add_theme_color_override("font_hovered_selected_color", UIStyle.WOOD_DARK)
	sl.add_theme_color_override("guide_color", Color(0.48, 0.29, 0.16, 0.15))
	sl.add_theme_constant_override("v_separation", 10)
	sl.add_theme_font_size_override("font_size", 32)
	var font = UIStyle.get_font()
	if font:
		sl.add_theme_font_override("font", font)

	# Share code box inside ScenarioList
	var code_edit: TextEdit = $ScenarioList/CatCode
	var code_sb = UIStyle.make_panel_style(Color.WHITE, UIStyle.WOOD_BORDER, 10, 2, 0, 10, 4)
	code_edit.add_theme_stylebox_override("normal", code_sb)
	code_edit.add_theme_stylebox_override("focus", UIStyle.make_panel_style(Color.WHITE, UIStyle.POP_TEXT_ON_CREAM, 10, 3, 0, 10, 4))
	code_edit.add_theme_color_override("font_color", UIStyle.INK_DARK)
	code_edit.add_theme_color_override("font_placeholder_color", UIStyle.INK_MUTED)
	code_edit.add_theme_color_override("caret_color", UIStyle.WOOD_DARK)

	# Primary Start Scenario button
	UIStyle.style_button($Button, "green", 44, 22)

	# Leaderboard Tree styling
	var lb: Tree = $Leaderboard/Tree
	lb.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, Color(0.48, 0.29, 0.16, 0.35), 12, 2, 0, 6, 6))
	lb.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var title_sb = StyleBoxFlat.new()
	title_sb.bg_color = UIStyle.WOOD_BORDER
	title_sb.set_corner_radius_all(8)
	title_sb.content_margin_left = 10
	title_sb.content_margin_right = 10
	title_sb.content_margin_top = 6
	title_sb.content_margin_bottom = 6
	lb.add_theme_stylebox_override("title_button_normal", title_sb)
	lb.add_theme_stylebox_override("title_button_hover", title_sb)
	lb.add_theme_stylebox_override("title_button_pressed", title_sb)
	var row_sel = StyleBoxFlat.new()
	row_sel.bg_color = Color(0.96, 0.77, 0.26, 0.35)
	row_sel.set_corner_radius_all(6)
	var row_hover = StyleBoxFlat.new()
	row_hover.bg_color = Color(0.96, 0.77, 0.26, 0.16)
	row_hover.set_corner_radius_all(6)
	lb.add_theme_stylebox_override("selected", row_sel)
	lb.add_theme_stylebox_override("selected_focus", row_sel)
	lb.add_theme_stylebox_override("hovered", row_hover)
	lb.add_theme_stylebox_override("hovered_dimmed", row_hover)
	lb.add_theme_stylebox_override("cursor", StyleBoxEmpty.new())
	lb.add_theme_stylebox_override("cursor_unfocused", StyleBoxEmpty.new())
	lb.add_theme_color_override("title_button_color", UIStyle.CREAM_BG)
	lb.add_theme_color_override("font_color", UIStyle.INK_DARK)
	lb.add_theme_color_override("font_hovered_color", UIStyle.WOOD_DARK)
	lb.add_theme_color_override("font_hovered_dimmed_color", UIStyle.WOOD_DARK)
	lb.add_theme_color_override("font_selected_color", UIStyle.WOOD_DARK)
	lb.add_theme_color_override("guide_color", Color(0.48, 0.29, 0.16, 0.14))
	lb.add_theme_font_size_override("font_size", 22)
	lb.add_theme_font_size_override("title_button_font_size", 22)
	if font:
		lb.add_theme_font_override("font", font)
		lb.add_theme_font_override("title_button_font", font)

func _ready() -> void:
	_apply_theme()
	SilentWolf.configure({
		"api_key": "erQ8FXnIYz9wGcl3GyKk21e0g0r9Nr6I7mQkd8dI",
		"game_id": "catgame1",
		"game_version": "1.0",
		"log_level": 1
	})
	
	$ScenarioList.select(0)
	_on_scenario_list_item_selected(0)
	
	var max_unlocked_scenario : int= SaveManager.get_max_unlocked_scenario()
	max_unlocked_scenario = 6
	for i in range(6):
		if i > max_unlocked_scenario:
			$ScenarioList.set_item_disabled(i, true)
		else:
			await fetch_scores(i)
			if i == 0:	
				set_leaderboard(0)
	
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

func add_cat(cat : Cat):
	var cat_in_house_instance = cat_in_house.instantiate()
	cat_in_house_instance.cat = cat
	cat_in_house_instance.show_name = true
	$CatsAvailable.add_child(cat_in_house_instance)
	var name_lbl = cat_in_house_instance.get_node_or_null("CatLabel")
	if name_lbl is Label:
		name_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
		name_lbl.add_theme_font_size_override("font_size", 20)

func set_cats_available(cats : Array[Cat]):
	clear_node_children($CatsAvailable)
	cats_out = cats
	var x = 100
	var y = 100
	for cat in cats:
		if cat != null:
			add_cat(cat)

func load_cat(cat_name):
	if cat_name in cat_resources:
		return cat_resources[cat_name]

	var filepath = _get_filepath(cat_name)
	var cat = ResourceLoader.load(filepath)
	cat_resources[cat_name] = cat
	return cat
	
func load_cats(cats_list) -> Array[Cat]:
	var cats : Array[Cat]
	for cat_name in cats_list:
		var cat = load_cat(cat_name)
		cats.append(cat)
	return cats
	
func load_scenario(scenario_id: int) :
	var cats_list = []
	if scenario_id == 5:
		var cats = basic_cats.duplicate()
		cats.shuffle()
		cats_list.append_array(cats.slice(0,11))
		var star = star_cats.duplicate()
		star.shuffle()
		cats_list.append_array(star.slice(0,2))
	else:
		$ScenarioList/CatCode.visible = false
		if has_node("ScenarioList/CatCodeLabel"):
			$ScenarioList/CatCodeLabel.visible = false
		cats_list = scenario_map[scenario_id]
	var code = load_cat_list(cats_list)
	selected_scenario = scenario_id
	if scenario_id == 5:
		selected_scenario_code = code
		$ScenarioList/CatCode.visible = true
		if has_node("ScenarioList/CatCodeLabel"):
			$ScenarioList/CatCodeLabel.visible = true
		$ScenarioList/CatCode.text = code

func sort_cost(a : Cat, b : Cat):
	if a.cost == b.cost:
		return a.name < b.name
	if a.cost < b.cost:
		return true
	return false


func load_cat_list(cats_list) -> String:
	var cats = load_cats(cats_list)
	cats.sort_custom(sort_cost)
	set_cats_available(cats)
	return get_cat_hash(cats)

func set_stats(current_stats):
	if current_stats == null:
		printerr("Could not load stats")
		return
		
	var stats_label = $YourStats/Stats
	var lines: Array[String] = []
	lines.append("[color=#6E5442]Wins:[/color]  [color=%s]%d[/color]" % [UIStyle.CASH_HEX_ON_CREAM, current_stats["wins"]])
	lines.append("[color=#6E5442]Losses:[/color]  [color=%s]%d[/color]" % [UIStyle.NOISE_HEX, current_stats["losses"]])
	
	if current_stats["wins"] > 0:
		lines.append("[color=#6E5442]Current Streak:[/color]  [color=%s]%d[/color]" % [UIStyle.POP_HEX_ON_CREAM, current_stats["current_streak"]])
		lines.append("[color=#6E5442]Best Streak:[/color]  [color=%s]%d[/color]" % [UIStyle.POP_HEX_ON_CREAM, current_stats["best_streak"]])
		lines.append("[color=#6E5442]Fastest Clear:[/color]  [color=%s]%d days[/color]" % [UIStyle.POP_HEX_ON_CREAM, current_stats["fastest_clear"]])
	else:
		lines.append("\n[font_size=24][color=#8C7360]Beat this scenario to track streaks & fastest clear![/color][/font_size]")
	stats_label.text = "\n".join(lines)

func get_scores(scenario_id):
	if scenario_id in scores:
		return scores[scenario_id]
	else:
		return []

func fetch_scores(scenario_id):
	var sw_result = await SilentWolf.Scores.get_scores(0, "scenario_" + str(scenario_id+1)).sw_get_scores_complete
	scores[scenario_id] = sw_result.scores
	print('scores_fetched', scenario_id, sw_result.scores)
	if scenario_id == selected_scenario:
		set_leaderboard(scenario_id)
	return sw_result.scores

			
func set_leaderboard(scenario_id):
	var leaderboard = $Leaderboard/Tree
	leaderboard.clear()
	leaderboard.set_column_expand(1, false)
	leaderboard.set_column_expand(2, true)
	leaderboard.set_column_expand(0, true)
	
	leaderboard.set_column_title(0, "Name")
	leaderboard.set_column_title(1, "Days Left")
	leaderboard.set_column_title(2, "Date")
	
	var root = leaderboard.create_item()
	leaderboard.hide_root = true

	var highscores = get_scores(scenario_id)
	
	for score in highscores:
		var new_score = leaderboard.create_item(root)

		# Set the text for each column in the new row
		new_score.set_text(0, score["player_name"]) # Column 0 is 'Name'
		new_score.set_text(1, str(int(score["score"])))    # Column 1 is 'Score'
		new_score.set_text(2, Time.get_date_string_from_unix_time(score["timestamp"] / 1000.0)) # Column 2 is 'Date'
	

func get_cat_hash(cat_selected : Array[Cat]) -> String:
	var bitmask = 0
	for cat in cat_selected:
		for i in range(len(all_cats)):
			if _get_filepath(all_cats[i]) == cat.resource_path:
				bitmask |= (1 << i)
				break
			
				
	var code = Marshalls.variant_to_base64(bitmask)
	return code

func get_cats_from_code(code): # -> Array[Cat]:
	var trimmed = str(code).strip_edges()
	if trimmed.is_empty():
		return
	var bitmask = Marshalls.base64_to_variant(trimmed)
	if not (bitmask is int):
		return
	
	var selected_cats: Array[String] = []
	for i in range(all_cats.size()):
		if (bitmask >> i) & 1:
			selected_cats.append(all_cats[i])
	if selected_cats.is_empty():
		return
	selected_scenario_code = trimmed
	load_cat_list(selected_cats)


func _on_scenario_list_item_selected(index: int) -> void:
	load_scenario(index)
	set_stats(SaveManager.get_stats_for_scenario(index))
	set_leaderboard(index)

func _on_button_pressed() -> void:
	emit_signal("start_game", cats_out)

func _on_text_edit_text_changed() -> void:
	get_cats_from_code($ScenarioList/CatCode.text)


func _on_text_edit_text_set() -> void:
	get_cats_from_code($ScenarioList/CatCode.text)
