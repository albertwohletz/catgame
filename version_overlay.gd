extends CanvasLayer

const UIStyle = preload("res://ui_style.gd")

const DEFAULT_VERSION := "0.8.0.0"

var version_label: Label = null

static func get_version() -> String:
	var v: String = str(ProjectSettings.get_setting("application/config/version", DEFAULT_VERSION)).strip_edges()
	return v if not v.is_empty() else DEFAULT_VERSION

static func get_display_version() -> String:
	var v := get_version()
	return v if v.begins_with("v") else ("v" + v)

func _ready() -> void:
	layer = 100
	var root_ctrl := Control.new()
	root_ctrl.name = "VersionOverlayRoot"
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root_ctrl)

	version_label = Label.new()
	version_label.name = "VersionLabel"
	version_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	version_label.text = get_display_version()
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	version_label.anchor_left = 1.0
	version_label.anchor_top = 0.0
	version_label.anchor_right = 1.0
	version_label.anchor_bottom = 0.0
	version_label.offset_left = -220.0
	version_label.offset_top = 0.0
	version_label.offset_right = -10.0
	version_label.offset_bottom = 20.0
	version_label.add_theme_font_size_override("font_size", 13)
	version_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.85))
	version_label.add_theme_color_override("font_shadow_color", Color(0.18, 0.11, 0.06, 0.42))
	version_label.add_theme_constant_override("shadow_offset_x", 1)
	version_label.add_theme_constant_override("shadow_offset_y", 1)
	version_label.add_theme_constant_override("shadow_outline_size", 2)
	var font = UIStyle.get_font()
	if font != null:
		version_label.add_theme_font_override("font", font)
	root_ctrl.add_child(version_label)
