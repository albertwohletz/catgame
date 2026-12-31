extends CanvasLayer

const UIStyle = preload("res://ui_style.gd")

const DEFAULT_VERSION := "0.8.17.0"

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
	version_pill.offset_left = -104.0
	version_pill.offset_top = -28.0
	version_pill.offset_right = -10.0
	version_pill.offset_bottom = -6.0

	# Slim 22px translucent warm cocoa pill: #FFFDF9 on rgba(47, 28, 18, 0.84) >= 9.0:1 AAA
	var pill_bg := Color(UIStyle.SURFACE_COCOA.r, UIStyle.SURFACE_COCOA.g, UIStyle.SURFACE_COCOA.b, 0.84)
	var pill_border := Color(UIStyle.CREAM_BG.r, UIStyle.CREAM_BG.g, UIStyle.CREAM_BG.b, 0.22)
	var pill_sb := UIStyle.make_panel_style(pill_bg, pill_border, 999, 1, 3, 10, 2)
	pill_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.22)
	pill_sb.shadow_offset = Vector2(0, 1)
	version_pill.add_theme_stylebox_override("panel", pill_sb)
	root_ctrl.add_child(version_pill)

	version_label = Label.new()
	version_label.name = "VersionLabel"
	version_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	version_label.text = get_display_version()
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	version_label.add_theme_font_size_override("font_size", UIStyle.TEXT_XS)
	version_label.add_theme_color_override("font_color", UIStyle.INK_PILL_LIGHT)
	var font = UIStyle.get_body_font()
	if font != null:
		version_label.add_theme_font_override("font", font)
	version_pill.add_child(version_label)

	UIStyle.register_modal_state_listener(_on_modal_state_changed)
	_on_modal_state_changed(UIStyle.is_any_modal_active())

func _on_modal_state_changed(any_modal_open: bool) -> void:
	if is_instance_valid(version_pill):
		var pill_rect := Rect2(version_pill.global_position, version_pill.size)
		if pill_rect.size.x <= 0.0 or pill_rect.size.y <= 0.0:
			var vp_sz := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1920.0, 1080.0)
			pill_rect = Rect2(vp_sz.x - 104.0, vp_sz.y - 28.0, 94.0, 22.0)
		var overlaps_tip := UIStyle.does_any_tooltip_intersect(pill_rect)
		version_pill.visible = (not any_modal_open) and (not overlaps_tip)
