extends PanelContainer

const UIStyle = preload("res://ui_style.gd")

const VIEWPORT_MARGIN := 12.0
const ANCHOR_GAP := 10.0
const PANEL_PAD_X := 16.0
const PANEL_PAD_TOP := 12.0
const PANEL_PAD_BOTTOM := 14.0

@onready var tooltip_timer = Timer.new()
@export var tooltip_delay: float = 0.35
var _base_position: Vector2 = Vector2.ZERO
var _preferred_width: float = 360.0
var _use_global_anchor: bool = false
var _global_anchor: Vector2 = Vector2.ZERO
var _avoid_rect: Rect2 = Rect2()
var _preferred_side: String = "right"

func _ready() -> void:
	_base_position = position
	# Respect caller custom_minimum_size.x (e.g. 320 or 420) instead of always clamping up to baked 376px
	if custom_minimum_size.x > 0.0:
		_preferred_width = custom_minimum_size.x
	elif size.x > 0.0:
		_preferred_width = size.x
	else:
		_preferred_width = 360.0

	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = UIStyle.Z_TOOLTIP

	add_theme_stylebox_override("panel", UIStyle.make_tooltip_style(int(PANEL_PAD_X), int(PANEL_PAD_TOP), int(PANEL_PAD_BOTTOM)))

	var rtl: RichTextLabel = $RichTextLabel
	rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rtl.add_theme_color_override("default_color", UIStyle.INK_DARK)
	_apply_responsive_typography()
	hide()

	if tooltip_delay > 0.0:
		tooltip_timer.wait_time = tooltip_delay
	tooltip_timer.one_shot = true
	tooltip_timer.timeout.connect(_on_tooltip_timer_timeout)
	add_child(tooltip_timer)

func _apply_responsive_typography() -> void:
	var rtl: RichTextLabel = get_node_or_null("RichTextLabel")
	if rtl == null:
		return
	var norm_sz := int(UIStyle.mobile_scale(20.0, 24.0))
	var bold_sz := int(UIStyle.mobile_scale(24.0, 28.0))
	UIStyle.apply_rich_text_fonts(rtl, norm_sz, bold_sz)
	rtl.add_theme_font_size_override("italics_font_size", norm_sz)
	rtl.add_theme_font_size_override("bold_italics_font_size", bold_sz)

func _resolve_target_width() -> float:
	var base_w := custom_minimum_size.x if custom_minimum_size.x > 0.0 else maxf(_preferred_width, 280.0)
	return UIStyle.mobile_scale(base_w, maxf(base_w, 460.0))

func _measure_tooltip_size() -> Vector2:
	var target_w := _resolve_target_width()
	var rtl: RichTextLabel = $RichTextLabel
	var inner_w := maxf(180.0, target_w - PANEL_PAD_X * 2.0)
	rtl.custom_minimum_size = Vector2(inner_w, 0.0)
	rtl.size = Vector2(inner_w, 0.0)
	var content_h := float(rtl.get_content_height())
	var min_sz := get_combined_minimum_size()
	var w := maxf(target_w, min_sz.x)
	var measured_h := content_h + PANEL_PAD_TOP + PANEL_PAD_BOTTOM + 8.0
	var h := maxf(measured_h, min_sz.y)
	if h < 48.0:
		h = 48.0
	return Vector2(w, h)

func _compute_side_pos(side: String, tooltip_size: Vector2, vp: Vector2) -> Vector2:
	var max_x := maxf(VIEWPORT_MARGIN, vp.x - tooltip_size.x - VIEWPORT_MARGIN)
	var max_y := maxf(VIEWPORT_MARGIN, vp.y - tooltip_size.y - VIEWPORT_MARGIN)
	var center_x := _avoid_rect.position.x + (_avoid_rect.size.x - tooltip_size.x) * 0.5
	var aligned_y := clampf(_global_anchor.y, VIEWPORT_MARGIN, max_y)
	match side:
		"left":
			return Vector2(_avoid_rect.position.x - tooltip_size.x - ANCHOR_GAP, aligned_y)
		"top":
			return Vector2(clampf(center_x, VIEWPORT_MARGIN, max_x), _avoid_rect.position.y - tooltip_size.y - ANCHOR_GAP)
		"bottom":
			return Vector2(clampf(center_x, VIEWPORT_MARGIN, max_x), _avoid_rect.end.y + ANCHOR_GAP)
		_:
			return Vector2(_avoid_rect.end.x + ANCHOR_GAP, aligned_y)

func _fits_viewport(pos: Vector2, sz: Vector2, vp: Vector2) -> bool:
	return (
		pos.x >= VIEWPORT_MARGIN
		and pos.y >= VIEWPORT_MARGIN
		and pos.x + sz.x <= vp.x - VIEWPORT_MARGIN
		and pos.y + sz.y <= vp.y - VIEWPORT_MARGIN
	)

func _clamp_to_viewport() -> void:
	if not is_inside_tree():
		return
	var vp := get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1920.0, 1080.0)

	var tooltip_size := _measure_tooltip_size()
	size = tooltip_size

	var adjusted_position: Vector2
	if _use_global_anchor:
		if _avoid_rect.size.x > 0.0 and _avoid_rect.size.y > 0.0:
			var order: Array[String]
			match _preferred_side:
				"left":
					order = ["left", "right", "top", "bottom"]
				"top":
					order = ["top", "bottom", "right", "left"]
				"bottom":
					order = ["bottom", "top", "right", "left"]
				_:
					order = ["right", "left", "top", "bottom"]

			var chosen := false
			var best_pos := _global_anchor
			var best_overlap := INF
			for side in order:
				var cand := _compute_side_pos(side, tooltip_size, vp)
				if _fits_viewport(cand, tooltip_size, vp):
					adjusted_position = cand
					chosen = true
					break
				var clamped_cand := Vector2(
					clampf(cand.x, VIEWPORT_MARGIN, maxf(VIEWPORT_MARGIN, vp.x - tooltip_size.x - VIEWPORT_MARGIN)),
					clampf(cand.y, VIEWPORT_MARGIN, maxf(VIEWPORT_MARGIN, vp.y - tooltip_size.y - VIEWPORT_MARGIN))
				)
				var inter := Rect2(clamped_cand, tooltip_size).intersection(_avoid_rect)
				var overlap_area := inter.size.x * inter.size.y
				if overlap_area < best_overlap:
					best_overlap = overlap_area
					best_pos = clamped_cand
			if not chosen:
				adjusted_position = best_pos
		else:
			adjusted_position = _global_anchor
	else:
		position = _base_position
		adjusted_position = self.global_position

	adjusted_position.x = clampf(adjusted_position.x, VIEWPORT_MARGIN, maxf(VIEWPORT_MARGIN, vp.x - tooltip_size.x - VIEWPORT_MARGIN))
	adjusted_position.y = clampf(adjusted_position.y, VIEWPORT_MARGIN, maxf(VIEWPORT_MARGIN, vp.y - tooltip_size.y - VIEWPORT_MARGIN))
	self.global_position = adjusted_position
	if visible:
		UIStyle.set_tooltip_rect(self, Rect2(self.global_position, self.size))

func _apply_text(text: String) -> void:
	_apply_responsive_typography()
	$RichTextLabel.text = UIStyle.remap_bbcode_for_cream(text)
	reset_size()
	_clamp_to_viewport()

func show_tooltip(text: String) -> void:
	_use_global_anchor = false
	_avoid_rect = Rect2()
	_preferred_side = "right"
	top_level = false
	z_index = UIStyle.Z_TOOLTIP
	_apply_text(text)
	if tooltip_delay <= 0.0:
		tooltip_timer.stop()
		show()
		UIStyle.set_tooltip_rect(self, Rect2(self.global_position, self.size))
		call_deferred("_clamp_to_viewport")
	else:
		tooltip_timer.wait_time = tooltip_delay
		tooltip_timer.start()

func show_tooltip_at_global(text: String, anchor_global: Vector2, avoid_rect: Rect2 = Rect2(), immediate: bool = false, preferred_side: String = "right") -> void:
	_use_global_anchor = true
	_global_anchor = anchor_global
	_avoid_rect = avoid_rect
	_preferred_side = preferred_side
	top_level = true
	z_index = UIStyle.Z_TOOLTIP
	_apply_text(text)
	if immediate or tooltip_delay <= 0.0:
		tooltip_timer.stop()
		show()
		UIStyle.set_tooltip_rect(self, Rect2(self.global_position, self.size))
		call_deferred("_clamp_to_viewport")
	else:
		tooltip_timer.wait_time = tooltip_delay
		tooltip_timer.start()

func show_tooltip_immediate(text: String, anchor_global: Vector2 = Vector2.INF, avoid_rect: Rect2 = Rect2(), preferred_side: String = "right") -> void:
	if anchor_global != Vector2.INF:
		show_tooltip_at_global(text, anchor_global, avoid_rect, true, preferred_side)
		return
	_use_global_anchor = false
	_avoid_rect = Rect2()
	_preferred_side = preferred_side
	top_level = false
	z_index = UIStyle.Z_TOOLTIP
	tooltip_timer.stop()
	_apply_text(text)
	show()
	UIStyle.set_tooltip_rect(self, Rect2(self.global_position, self.size))
	call_deferred("_clamp_to_viewport")

func show_tooltip_for_control(text: String, target: Control, immediate: bool = false, preferred_side: String = "right") -> void:
	if target == null or not target.is_inside_tree():
		return
	var avoid := target.get_global_rect()
	var anchor := Vector2(avoid.end.x + ANCHOR_GAP, avoid.position.y) if preferred_side != "left" else Vector2(avoid.position.x - ANCHOR_GAP, avoid.position.y)
	show_tooltip_at_global(text, anchor, avoid, immediate, preferred_side)

func hide_tooltip() -> void:
	tooltip_timer.stop()
	hide()
	UIStyle.set_tooltip_rect(self, Rect2())
	_use_global_anchor = false
	_avoid_rect = Rect2()
	_preferred_side = "right"
	top_level = false
	z_index = UIStyle.Z_TOOLTIP
	position = _base_position

func _exit_tree() -> void:
	UIStyle.set_tooltip_rect(self, Rect2())

func _on_tooltip_timer_timeout() -> void:
	_clamp_to_viewport()
	show()
	UIStyle.set_tooltip_rect(self, Rect2(self.global_position, self.size))
	call_deferred("_clamp_to_viewport")
