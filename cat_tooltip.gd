extends PanelContainer

@onready var tooltip_timer = Timer.new()
@export var tooltip_delay = 1

func _ready() -> void:
	hide()
	
	add_child(tooltip_timer)
	tooltip_timer.wait_time = tooltip_delay
	tooltip_timer.timeout.connect(_on_tooltip_timer_timeout)
	
func show_tooltip(text: String):
	print('show_tooltip')
	tooltip_timer.start()
	$RichTextLabel.text = text
	
func hide_tooltip():
	print('hide_tooltip')
	tooltip_timer.stop()
	hide()

func _on_tooltip_timer_timeout():
	print('_on_tooltip_timer_timeout')
	show()
