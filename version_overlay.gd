extends CanvasLayer

const UIStyle = preload("res://ui_style.gd")

const DEFAULT_VERSION := "0.8.15.0"

var version_pill: PanelContainer = null
var version_label: Label = null

static func get_version() -> String:
	var v: String = str(ProjectSettings.get_setting("application/config/version", DEFAULT_VERSION)).strip_edges()
	return v if not v.is_empty() else DEFAULT_VERSION

static func get_display_version() -> String:
	var v := get_version()
	return v if v.begins_with("v") else ("v" + v)

func _ready() -> void:
	# Layer 1 sits above base gameplay/backgrounds while hiding cleanly whenever a modal opens
	layer = 1

	var root_ctrl := Control.new()
	root_ctrl.name = "VersionOverlayRoot"
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.z_index = UIStyle.Z_VERSION_PILL
	add_child(root_ctrl)

	version_pill = PanelContainer.new()
	version_pill.name = "VersionPill"
	version_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	version_pill.anchor_left = 1.0
	version_pill.anchor_top = 1.0
	version_pill.anchor_right = 1.0
	version_pill.anchor_bottom = 1.0
	version_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	version_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version_pill.offset_left = -112.0
	version_pill.offset_top = -34.0
	version_pill.offset_right = -12.0
	version_pill.offset_bottom = -8.0

	# Translucent warm cocoa pill: #FFFDF9 on rgba(44, 26, 16, 0.84) >= 9.07:1 AAA on any background
	var pill_sb := StyleBoxFlat.new()
	pill_sb.bg_color = Color(0.172549, 0.101961, 0.0627451, 0.84)
	pill_sb.border_color = Color(1.0, 0.972549, 0.92549, 0.22)
	pill_sb.set_border_width_all(1)
	pill_sb.set_corner_radius_all(999)
	pill_sb.content_margin_left = 11.0
	pill_sb.content_margin_right = 11.0
	pill_sb.content_margin_top = 3.0
	pill_sb.content_margin_bottom = 3.0
	pill_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.24)
	pill_sb.shadow_size = 4
	pill_sb.shadow_offset = Vector2(0, 2)
	version_pill.add_theme_stylebox_override("panel", pill_sb)
	root_ctrl.add_child(version_pill)

	version_label = Label.new()
	version_label.name = "VersionLabel"
	version_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	version_label.text = get_display_version()
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	version_label.add_theme_font_size_override("font_size", 14)
	version_label.add_theme_color_override("font_color", Color("#FFFDF9"))
	var font = UIStyle.get_body_font()
	if font != null:
		version_label.add_theme_font_override("font", font)
	version_pill.add_child(version_label)

	UIStyle.register_modal_state_listener(_on_modal_state_changed)
	_on_modal_state_changed(UIStyle.is_any_modal_active())

func _on_modal_state_changed(any_modal_open: bool) -> void:
	if is_instance_valid(version_pill):
		var pill_rect := Rect2(version_pill.global_position, version_pill.size)
		var overlaps_tip := UIStyle.does_any_tooltip_intersect(pill_rect) if pill_rect.size.x > 0.0 else false
		version_pill.visible = (not any_modal_open) and (not overlaps_tip)
