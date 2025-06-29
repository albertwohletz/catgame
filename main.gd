extends Node2D

@export var house_scene: PackedScene
@export var shop_scene: PackedScene
@export var cats : Array[Cat] # Starting deck
@export var available_cat_types : Array[Cat] # Cats avaialable in shop.
@export var tree_size : int = 5
@export var popularity : int = 0
@export var cash : int = 0
@export var day : int = 1
@export var max_days : int = 25
@export var cat_resource_folder: String = "res://cats/"
var lost_last_day : bool

var run_stats : RunStats
var start_time : float

var current_scene = null

func _ready():
	run_stats = RunStats.new()
	#
	#SilentWolf.configure({
		#"api_key": "erQ8FXnIYz9wGcl3GyKk21e0g0r9Nr6I7mQkd8dI",
		#"game_id": "catgame1",
		#"game_version": "1.0",
		#"log_level": 1
	#})
	#
	#var sw_result: Dictionary = await SilentWolf.Scores.save_score("al_test", 1234, "scenario_1").sw_save_score_complete
	#print("Score persisted successfully: " + str(sw_result.score_id))
	#
	#var sw_result2: Dictionary = await SilentWolf.Scores.get_scores().sw_get_scores_complete
	#print("Scores: " + str(sw_result2.scores))

 
func load_house():
	if current_scene:
		current_scene.queue_free()
	current_scene = house_scene.instantiate()
	current_scene.cat_resources = cats.duplicate()
	current_scene.cat_tower_size = tree_size
	current_scene.total_pop = popularity
	current_scene.total_cash = cash
	current_scene.run_stats = run_stats
	current_scene.day = day
	current_scene.connect("scene_ended", _on_house_switch_scene)
	current_scene.connect("win_game", win_game)
	add_child(current_scene)

func load_shop():
	if current_scene:
		current_scene.queue_free()
	current_scene = shop_scene.instantiate()
	current_scene.popularity = popularity
	current_scene.cash = cash
	current_scene.cat_tower_size = tree_size
	current_scene.current_cats = cats
	current_scene.available_cat_types = available_cat_types
	current_scene.day = day
	current_scene.connect("scene_ended", _on_shop_switch_scene) # Connect the signal.
	add_child(current_scene)

func win_game():
	current_scene.queue_free()
	run_stats.days = day
	run_stats.cats = cats
	run_stats.time_seconds = int(Time.get_unix_time_from_system() - start_time)
	run_stats.cat_tower_size = tree_size

	$WinGame.set_stats(run_stats)
	SaveManager.update_after_game(run_stats.scenario, true, day)
	
func _on_house_switch_scene(lost: bool):
	if lost:
		run_stats.days_failed += 1 
		lost_last_day = true
	else:
		lost_last_day = false
	cash = current_scene.total_cash
	popularity = current_scene.total_pop
	
	run_stats.total_popularity += current_scene.scored_pop
	run_stats.total_cash += current_scene.scored_cash
	run_stats.best_pop_day = max(run_stats.best_pop_day, current_scene.scored_pop)
	run_stats.best_cash_day = max(run_stats.best_cash_day, current_scene.scored_cash)
	
	if cash < 0:
		current_scene.queue_free()
		$IOUScene.show()
		$IOUScene.get_node("UI").update_stats(popularity, cash, max(-1 * popularity, -10), -1 * cash, -1)
		await get_tree().create_timer(5).timeout
		$IOUScene.hide()
		popularity = max(popularity - 10, 0)
		cash = 0
	elif popularity < 0:
		current_scene.queue_free()
		$IOUScene.show()
		$IOUScene.get_node("UI").update_stats(popularity, cash, -1 * popularity, max(-1 * cash, -10), -1)
		await get_tree().create_timer(5).timeout
		$IOUScene.hide()
		cash = max(cash - 10, 0)
		popularity = 0
	
	if day <= max_days:
		load_shop()
	else:
		$GameOver.visible = true
		SaveManager.update_after_game(run_stats.scenario, false, 0)
	
func _on_shop_switch_scene():
	cash = current_scene.cash
	popularity = current_scene.popularity
	tree_size = current_scene.cat_tower_size
	load_house()
	day += 1


func _on_start_game_start_game(cats: Variant) -> void:
	available_cat_types = cats
	run_stats.scenario = $StartGame.selected_scenario
	$StartGame.queue_free()
	start_time = Time.get_unix_time_from_system()
	load_house()


func _on_win_game_new_game() -> void:
	get_tree().reload_current_scene()

func _on_game_over_new_game() -> void:
	get_tree().reload_current_scene()
