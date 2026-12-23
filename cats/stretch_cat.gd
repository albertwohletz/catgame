extends Node2D

func _ready():
	z_index = 20
	$Top.play()
	$Mid.play()
	$Bot.play()
	
func play():
	$Top.play()
	$Mid.play()
	$Bot.play()
