extends PanelContainer

@onready var tooltip_timer = Timer.new()
@export var tooltip_delay: float = 1.0

func _ready() -> void:
	hide()
	
	if tooltip_delay > 0:
		tooltip_timer.wait_time = tooltip_delay
	tooltip_timer.one_shot = true
	tooltip_timer.timeout.connect(_on_tooltip_timer_timeout)
	add_child(tooltip_timer)
	
func show_tooltip(text: String):
	var viewport_rect = get_viewport_rect()
	var tooltip_size = self.size
	
	# Create a new variable for the adjusted position
	var adjusted_position = self.global_position
	
	# Adjust if it goes off the right edge
	if self.global_position.x + tooltip_size.x > viewport_rect.size.x:
		adjusted_position.x = viewport_rect.size.x - tooltip_size.x

	# Adjust if it goes off the bottom edge
	if self.global_position.y + tooltip_size.y > viewport_rect.size.y:
		adjusted_position.y = viewport_rect.size.y - tooltip_size.y

	# Apply the adjusted position
	self.global_position = adjusted_position
	$RichTextLabel.text = text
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
