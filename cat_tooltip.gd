extends PanelContainer

@onready var tooltip_timer = Timer.new()
@export var tooltip_delay: float = 1.0
var _base_position: Vector2 = Vector2.ZERO

func _ready() -> void:
	_base_position = position
	hide()
	
	if tooltip_delay > 0:
		tooltip_timer.wait_time = tooltip_delay
	tooltip_timer.one_shot = true
	tooltip_timer.timeout.connect(_on_tooltip_timer_timeout)
	add_child(tooltip_timer)
	
func show_tooltip(text: String):
	$RichTextLabel.text = text
	position = _base_position
	var viewport_rect = get_viewport_rect()
	var tooltip_size = self.size
	
	# Create a new variable for the adjusted position
	var adjusted_position = self.global_position
	
	# Adjust if it goes off the right or left edges
	if adjusted_position.x + tooltip_size.x > viewport_rect.size.x:
		adjusted_position.x = viewport_rect.size.x - tooltip_size.x
	if adjusted_position.x < 0:
		adjusted_position.x = 0

	# Adjust if it goes off the bottom or top edges
	if adjusted_position.y + tooltip_size.y > viewport_rect.size.y:
		adjusted_position.y = viewport_rect.size.y - tooltip_size.y
	if adjusted_position.y < 0:
		adjusted_position.y = 0

	# Apply the adjusted position
	self.global_position = adjusted_position
	if tooltip_delay <= 0:
		show()
	else:
		tooltip_timer.wait_time = tooltip_delay
		tooltip_timer.start()
	
func hide_tooltip():
	tooltip_timer.stop()
	hide()

func _on_tooltip_timer_timeout():
	show()
