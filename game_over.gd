extends Node2D

@export var tower_size: int

func _ready():
	$CatTower.create_tower(tower_size)
