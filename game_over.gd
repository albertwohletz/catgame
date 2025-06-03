extends Node2D

@export var tower_size: int

signal new_game

func _ready():
	$CatTower.create_tower(tower_size)

func _on_new_game_button_pressed() -> void:
	emit_signal("new_game")
