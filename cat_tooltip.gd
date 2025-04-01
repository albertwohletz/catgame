extends PanelContainer

func _ready() -> void:
	hide()
	
func show_tooltip(text: String):
	$RichTextLabel.text = text
	show()
	
func hide_tooltip():
	hide()
