extends PanelContainer

const UIStyle = preload("res://ui_style.gd")

@onready var tooltip_timer = Timer.new()
@export var tooltip_delay: float = 0.35
var _base_position: Vector2 = Vector2.ZERO
var _preferred_width: float = 376.0

func _ready() -> void:
	_base_position = position
	_preferred_width = max(size.x, custom_minimum_size.x, 340.0)
	add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 14, 3, 8, 16, 12))
	$RichTextLabel.add_theme_color_override("default_color", UIStyle.INK_DARK)
	hide()
	
	if tooltip_delay > 0:
		tooltip_timer.wait_time = tooltip_delay
	tooltip_timer.one_shot = true
	tooltip_timer.timeout.connect(_on_tooltip_timer_timeout)
	add_child(tooltip_timer)

func _clamp_to_viewport() -> void:
	position = _base_position
	var viewport_rect = get_viewport_rect()
	var tooltip_size = get_combined_minimum_size()
	tooltip_size.x = max(tooltip_size.x, _preferred_width)
	size = tooltip_size

	var adjusted_position = self.global_position
	if adjusted_position.x + tooltip_size.x > viewport_rect.size.x - 12.0:
		adjusted_position.x = viewport_rect.size.x - tooltip_size.x - 12.0
	if adjusted_position.x < 12.0:
		adjusted_position.x = 12.0

	if adjusted_position.y + tooltip_size.y > viewport_rect.size.y - 12.0:
		adjusted_position.y = viewport_rect.size.y - tooltip_size.y - 12.0
	if adjusted_position.y < 12.0:
		adjusted_position.y = 12.0

	self.global_position = adjusted_position

func show_tooltip(text: String):
	$RichTextLabel.text = UIStyle.remap_bbcode_for_cream(text)
	_clamp_to_viewport()
	if tooltip_delay <= 0:
		show()
		call_deferred("_clamp_to_viewport")
	else:
		tooltip_timer.wait_time = tooltip_delay
		tooltip_timer.start()
	
func hide_tooltip():
	tooltip_timer.stop()
	hide()

func _on_tooltip_timer_timeout():
	_clamp_to_viewport()
	show()
