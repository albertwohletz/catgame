extends Node2D

var meows : Array[Node]
@export var meow_delay = 0.2
var meowable = true

func _ready() -> void:
	meows = get_children()
	
func play_random_meow():
	if meowable:
		meowable = false
		
		var meow = meows.pick_random()
		meow.play()
		
		var tempTimer = get_tree().create_timer(meow_delay)
		tempTimer.timeout.connect(func():
			meowable = true
		)
		
