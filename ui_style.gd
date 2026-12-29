extends Object

const FONT_PATH := "res://fonts/ui_font.tres"

# Unified semantic palette used across every screen (House, Shop, Scenario Select, Tooltips, Victory)
const POP_COLOR := Color("#F5C542")
const POP_OUTLINE := Color("#3B2314")
const POP_TEXT_ON_CREAM := Color("#9E6B00")
const POP_HEX_ON_CREAM := "#9E6B00"
const POP_HEX_BRIGHT := "#F5C542"

const CASH_COLOR := Color("#2ECC71")
const CASH_OUTLINE := Color("#123B22")
const CASH_TEXT_ON_CREAM := Color("#157A3D")
const CASH_HEX_ON_CREAM := "#157A3D"
const CASH_HEX_BRIGHT := "#2ECC71"

const NOISE_COLOR := Color("#E53935")
const NOISE_HEX := "#D32F2F"
const ABILITY_HEX_ON_CREAM := "#6D28D9"

const CREAM_BG := Color("#FFF7E8")
const CREAM_BG_ALT := Color("#F6E9D2")
const WOOD_BORDER := Color("#7A4B2A")
const WOOD_DARK := Color("#4A2C1A")
const INK_DARK := Color("#2E1D12")
const INK_MUTED := Color("#6E5442")

const BTN_GREEN := Color("#2EB866")
const BTN_GREEN_HOVER := Color("#38CE75")
const BTN_GREEN_PRESSED := Color("#239652")
const BTN_GREEN_BORDER := Color("#1A6E3C")

const BTN_AMBER := Color("#F0A52B")
const BTN_AMBER_HOVER := Color("#FFB840")
const BTN_AMBER_PRESSED := Color("#CC8418")
const BTN_AMBER_BORDER := Color("#8F560C")

const BTN_CORAL := Color("#E04848")
const BTN_CORAL_HOVER := Color("#F25C5C")
const BTN_CORAL_PRESSED := Color("#BD3232")
const BTN_CORAL_BORDER := Color("#871F1F")

const BTN_CREAM := Color("#FFF3DC")
const BTN_CREAM_HOVER := Color("#FFE8BE")
const BTN_CREAM_PRESSED := Color("#EBD0A0")

const BTN_DISABLED_BG := Color("#B8ACA0")
const BTN_DISABLED_BORDER := Color("#7D7369")

# -1 = auto-detect, 0 = force desktop, 1 = force mobile web (for tests/previews)
static var _mobile_web_override: int = -1

static func set_mobile_web_override(mode: int) -> void:
	_mobile_web_override = mode

static func is_mobile_web() -> bool:
	if _mobile_web_override >= 0:
		return _mobile_web_override == 1
	if not OS.has_feature("web"):
		return false
	if OS.has_feature("web_android") or OS.has_feature("web_ios"):
		return true
	if Engine.has_singleton("JavaScriptBridge"):
		var js = Engine.get_singleton("JavaScriptBridge")
		if js != null:
			var detected = js.eval(
				"(function(){ try {" +
				" var ua = navigator.userAgent || '';" +
				" if (/Android|iPhone|iPad|iPod|Mobile/i.test(ua)) return true;" +
				" if (navigator.maxTouchPoints > 1 && /MacIntel|Macintosh/i.test(ua)) return true;" +
				" if (window.matchMedia && window.matchMedia('(pointer: coarse)').matches && window.matchMedia('(hover: none)').matches) return true;" +
				" return false; } catch(e){ return false; } })()",
				true
			)
			if bool(detected):
				return true
	return false

static func get_font() -> Font:
	return ResourceLoader.load(FONT_PATH)

static func make_panel_style(
	bg: Color = CREAM_BG,
	border: Color = WOOD_BORDER,
	radius: int = 16,
	border_width: int = 3,
	shadow_size: int = 6,
	pad_x: int = 14,
	pad_y: int = 10
) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0.18, 0.10, 0.04, 0.28)
	s.shadow_size = shadow_size
	s.shadow_offset = Vector2(0, 4)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s

static func make_button_style(bg: Color, border: Color, radius: int = 18, border_width: int = 3, shadow_size: int = 4) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0.15, 0.08, 0.03, 0.28)
	s.shadow_size = shadow_size
	s.shadow_offset = Vector2(0, 3)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

static func style_button(btn: Button, variant: String = "green", font_size: int = 36, radius: int = 20) -> void:
	if btn == null:
		return
	btn.icon = null if variant != "icon_cream" else btn.icon
	var bg = BTN_GREEN
	var hover = BTN_GREEN_HOVER
	var pressed = BTN_GREEN_PRESSED
	var border = BTN_GREEN_BORDER
	var font_col = Color.WHITE
	var outline_col = Color(0.08, 0.28, 0.14, 0.9)

	match variant:
		"amber":
			bg = BTN_AMBER
			hover = BTN_AMBER_HOVER
			pressed = BTN_AMBER_PRESSED
			border = BTN_AMBER_BORDER
			font_col = Color.WHITE
			outline_col = Color(0.36, 0.20, 0.03, 0.95)
		"gold_win":
			bg = Color("#FFD23F")
			hover = Color("#FFE066")
			pressed = Color("#E5B320")
			border = Color("#9E6B00")
			font_col = WOOD_DARK
			outline_col = Color(1, 1, 1, 0.7)
		"coral":
			bg = BTN_CORAL
			hover = BTN_CORAL_HOVER
			pressed = BTN_CORAL_PRESSED
			border = BTN_CORAL_BORDER
			font_col = Color.WHITE
			outline_col = Color(0.38, 0.07, 0.07, 0.95)
		"cream", "icon_cream":
			bg = BTN_CREAM
			hover = BTN_CREAM_HOVER
			pressed = BTN_CREAM_PRESSED
			border = WOOD_BORDER
			font_col = WOOD_DARK
			outline_col = Color(1, 1, 1, 0.0)
		"shop_buy":
			bg = Color("#5C374C")
			hover = Color("#72455E")
			pressed = Color("#48293B")
			border = Color("#D9A84E")
			font_col = POP_COLOR
			outline_col = POP_OUTLINE
		"shop_cash_buy":
			bg = Color("#1E5236")
			hover = Color("#286B47")
			pressed = Color("#153D28")
			border = CASH_COLOR
			font_col = CASH_COLOR
			outline_col = CASH_OUTLINE

	btn.add_theme_stylebox_override("normal", make_button_style(bg, border, radius))
	btn.add_theme_stylebox_override("hover", make_button_style(hover, border, radius, 3, 6))
	btn.add_theme_stylebox_override("pressed", make_button_style(pressed, border, radius, 3, 1))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var disabled_style = make_button_style(BTN_DISABLED_BG, BTN_DISABLED_BORDER, radius, 3, 0)
	btn.add_theme_stylebox_override("disabled", disabled_style)

	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", font_col)
	btn.add_theme_color_override("font_pressed_color", font_col)
	btn.add_theme_color_override("font_focus_color", font_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.92, 0.90, 0.87, 0.85))
	if outline_col.a > 0.01:
		btn.add_theme_color_override("font_outline_color", outline_col)
		btn.add_theme_constant_override("outline_size", 4)
	else:
		btn.add_theme_constant_override("outline_size", 0)
	if font_size > 0:
		btn.add_theme_font_size_override("font_size", font_size)
	var font = get_font()
	if font:
		btn.add_theme_font_override("font", font)

static func style_pop_label(lbl: Label, font_size: int = -1, outline_size: int = 6) -> void:
	if lbl == null:
		return
	lbl.add_theme_color_override("font_color", POP_COLOR)
	lbl.add_theme_color_override("font_outline_color", POP_OUTLINE)
	lbl.add_theme_constant_override("outline_size", outline_size)
	if font_size > 0:
		lbl.add_theme_font_size_override("font_size", font_size)
	var font = get_font()
	if font:
		lbl.add_theme_font_override("font", font)

static func style_cash_label(lbl: Label, font_size: int = -1, outline_size: int = 6) -> void:
	if lbl == null:
		return
	lbl.add_theme_color_override("font_color", CASH_COLOR)
	lbl.add_theme_color_override("font_outline_color", CASH_OUTLINE)
	lbl.add_theme_constant_override("outline_size", outline_size)
	if font_size > 0:
		lbl.add_theme_font_size_override("font_size", font_size)
	var font = get_font()
	if font:
		lbl.add_theme_font_override("font", font)

static func remap_bbcode_for_cream(text: String) -> String:
	# Replace low-contrast raw colors from .tres descriptions with high-contrast Cozy Storybook palette
	return (text
		.replace("[color=yellow]", "[color=%s]" % POP_HEX_ON_CREAM)
		.replace("[color=green]", "[color=%s]" % CASH_HEX_ON_CREAM)
		.replace("[color=purple]", "[color=%s]" % ABILITY_HEX_ON_CREAM)
		.replace("[color=red]", "[color=%s]" % NOISE_HEX)
	)

static func get_challenge_gold_palette() -> Dictionary:
	return {
		"bg": Color("#FFF0B8"),
		"border": Color("#D48F00"),
		"tag": Color("#945A00"),
		"val": Color("#945A00"),
		"tile_bg": Color("#FFE17D"),
		"tile": Color("#FFE17D"),
	}

static func make_challenge_gold_style(radius: int = 12, pad_h: int = 10, pad_v: int = 6) -> StyleBoxFlat:
	var s = make_panel_style(Color("#FFF0B8"), Color("#D48F00"), radius, 3, 5, pad_h, pad_v)
	s.shadow_color = Color(0.95, 0.72, 0.06, 0.36)
	s.shadow_offset = Vector2(0, 2)
	return s

class ChallengeSparkleOverlay extends Control:
	var _t: float = 0.0
	# Normalized positions (x, y), base radius, phase offset, twinkle speed
	const SPARKLES := [
		[0.04, 0.18, 8.5, 0.2, 2.6],
		[0.14, 0.84, 6.0, 1.9, 3.1],
		[0.24, 0.14, 5.5, 3.4, 2.8],
		[0.54, 0.14, 7.0, 0.9, 2.4],
		[0.74, 0.84, 6.5, 2.6, 3.0],
		[0.86, 0.18, 9.0, 0.6, 2.5],
		[0.95, 0.76, 7.5, 1.4, 2.9],
		[0.93, 0.26, 5.0, 4.1, 3.3],
	]

	func _init() -> void:
		name = "ChallengeSparkles"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
		set_anchors_preset(Control.PRESET_FULL_RECT)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_t += delta
		queue_redraw()

	func _draw_four_point_star(center: Vector2, outer_r: float, inner_r: float, col: Color, rot: float = 0.0) -> void:
		var pts := PackedVector2Array()
		pts.resize(8)
		for i in range(8):
			var ang: float = rot + float(i) * (PI * 0.25)
			var r: float = outer_r if (i % 2 == 0) else inner_r
			pts[i] = center + Vector2(cos(ang) * r, sin(ang) * r)
		draw_colored_polygon(pts, col)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 8.0 or h <= 8.0:
			return

		# Subtle diagonal golden foil sheen gliding across the card
		var cycle: float = fmod(_t, 2.8) / 2.8
		if cycle < 0.45:
			var prog: float = cycle / 0.45
			var sx: float = lerpf(-w * 0.25, w * 1.25, prog)
			var band_w: float = maxf(26.0, w * 0.14)
			var slant: float = h * 0.45
			var sheen_pts := PackedVector2Array([
				Vector2(sx - band_w * 0.5, 0.0),
				Vector2(sx + band_w * 0.5, 0.0),
				Vector2(sx + band_w * 0.5 - slant, h),
				Vector2(sx - band_w * 0.5 - slant, h),
			])
			var sheen_alpha: float = sin(prog * PI) * 0.22
			draw_colored_polygon(sheen_pts, Color(1.0, 0.99, 0.88, sheen_alpha))

		# Twinkling 4-pointed golden & white sparkles
		for sp in SPARKLES:
			var pos := Vector2(w * float(sp[0]), h * float(sp[1]))
			var base_r: float = float(sp[2])
			var phase: float = float(sp[3])
			var spd: float = float(sp[4])
			var wave: float = 0.5 + 0.5 * sin(_t * spd + phase)
			var pulse: float = 0.35 + 0.65 * pow(wave, 1.35)
			var alpha: float = 0.30 + 0.70 * wave
			var r: float = base_r * pulse
			var rot: float = 0.12 * sin(_t * 1.2 + phase)
			draw_circle(pos, r * 1.05, Color(1.0, 0.84, 0.16, alpha * 0.26))
			_draw_four_point_star(pos, r, r * 0.30, Color(0.96, 0.68, 0.0, alpha * 0.92), rot)
			_draw_four_point_star(pos, r * 0.68, r * 0.18, Color(1.0, 1.0, 0.95, alpha), rot)

static func create_challenge_sparkle_overlay() -> Control:
	return ChallengeSparkleOverlay.new()

static func _point_to_seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq <= 0.00001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)

static func create_gold_star_icon(sz: int = 24) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(float(sz) * 0.5, float(sz) * 0.53)
	var outer_r := float(sz) * 0.405
	var inner_r := float(sz) * 0.175
	var outline_w := maxf(1.5, float(sz) * 0.072)
	var verts: Array[Vector2] = []
	for i in range(10):
		var ang := -PI * 0.5 + float(i) * (PI / 5.0)
		var rad := outer_r if (i % 2 == 0) else inner_r
		verts.append(center + Vector2(cos(ang) * rad, sin(ang) * rad))

	var gold_top := Color("#FFF380")
	var gold_mid := Color("#FFD42A")
	var gold_bot := Color("#E59500")
	var outline_col := Color("#5C3200")
	var samples := 3
	var inv_samples := 1.0 / float(samples)
	var inv_total := 1.0 / float(samples * samples)

	for y in range(sz):
		for x in range(sz):
			var r_acc := 0.0
			var g_acc := 0.0
			var b_acc := 0.0
			var a_acc := 0.0
			for sy in range(samples):
				for sx in range(samples):
					var p := Vector2(float(x) + (float(sx) + 0.5) * inv_samples, float(y) + (float(sy) + 0.5) * inv_samples)
					var inside := false
					var min_d := 999.0
					var j := 9
					for i in range(10):
						var vi := verts[i]
						var vj := verts[j]
						if ((vi.y > p.y) != (vj.y > p.y)) and (p.x < (vj.x - vi.x) * (p.y - vi.y) / (vj.y - vi.y) + vi.x):
							inside = not inside
						var d := _point_to_seg_dist(p, vj, vi)
						if d < min_d:
							min_d = d
						j = i
					var col := Color(0, 0, 0, 0)
					if inside:
						var gy := clampf((p.y - (center.y - outer_r)) / (outer_r * 1.85), 0.0, 1.0)
						col = gold_top.lerp(gold_mid, gy * 2.0) if gy < 0.5 else gold_mid.lerp(gold_bot, (gy - 0.5) * 2.0)
					elif min_d <= outline_w:
						col = outline_col
					r_acc += col.r * col.a
					g_acc += col.g * col.a
					b_acc += col.b * col.a
					a_acc += col.a
			var out_a := a_acc * inv_total
			if out_a > 0.004:
				img.set_pixel(x, y, Color(r_acc / a_acc, g_acc / a_acc, b_acc / a_acc, out_a))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)

static var _padlock_icon_cache: Dictionary = {}

static func make_tactile_button_style(
	bg: Color,
	border: Color,
	radius: int = 11,
	border_side: int = 2,
	border_bottom: int = 6,
	shadow_size: int = 4,
	shadow_col: Color = Color(0.15, 0.08, 0.03, 0.32)
) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = border_side
	s.border_width_top = border_side
	s.border_width_right = border_side
	s.border_width_bottom = border_bottom
	s.set_corner_radius_all(radius)
	s.shadow_color = shadow_col
	s.shadow_size = shadow_size
	s.shadow_offset = Vector2(0, 2)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 4
	s.content_margin_bottom = 6
	return s

static func style_shop_action_button(btn: Button, variant: String = "cat", radius: int = 11) -> void:
	if btn == null:
		return
	var normal_sb: StyleBoxFlat
	var hover_sb: StyleBoxFlat
	var pressed_sb: StyleBoxFlat
	var disabled_sb: StyleBoxFlat
	var font_col := Color("#361A04")
	var disabled_font_col := Color("#9C8778")

	match variant:
		"star":
			normal_sb = make_tactile_button_style(Color("#FFE46B"), Color("#7A4700"), radius, 2, 6, 7, Color(0.96, 0.77, 0.26, 0.45))
			hover_sb = make_tactile_button_style(Color("#FFF099"), Color("#7A4700"), radius, 2, 7, 10, Color(0.96, 0.77, 0.26, 0.62))
			pressed_sb = make_tactile_button_style(Color("#E6B522"), Color("#7A4700"), radius, 2, 2, 2, Color(0.4, 0.22, 0.0, 0.3))
			disabled_sb = make_tactile_button_style(Color("#241D14"), Color("#6E5528"), radius, 2, 2, 0, Color(0, 0, 0, 0))
		"cash":
			normal_sb = make_tactile_button_style(Color("#27B863"), Color("#10542B"), radius, 2, 6, 5, Color(0.18, 0.80, 0.44, 0.32))
			hover_sb = make_tactile_button_style(Color("#3BE07F"), Color("#10542B"), radius, 2, 7, 8, Color(0.18, 0.80, 0.44, 0.48))
			pressed_sb = make_tactile_button_style(Color("#1D944E"), Color("#10542B"), radius, 2, 2, 1, Color(0.06, 0.28, 0.14, 0.3))
			disabled_sb = make_tactile_button_style(Color("#132119"), Color("#304D3C"), radius, 2, 2, 0, Color(0, 0, 0, 0))
			font_col = Color.WHITE
			disabled_font_col = Color("#7AA18B")
		"sold_out":
			normal_sb = make_tactile_button_style(Color("#1C1512"), Color("#544035"), radius, 2, 2, 0, Color(0, 0, 0, 0))
			hover_sb = normal_sb
			pressed_sb = normal_sb
			disabled_sb = normal_sb
			font_col = Color("#826B5E")
			disabled_font_col = Color("#826B5E")
		_:
			normal_sb = make_tactile_button_style(Color("#F8BE32"), Color("#7C4704"), radius, 2, 6, 4, Color(0.96, 0.77, 0.26, 0.26))
			hover_sb = make_tactile_button_style(Color("#FFD65C"), Color("#7C4704"), radius, 2, 7, 7, Color(0.96, 0.77, 0.26, 0.44))
			pressed_sb = make_tactile_button_style(Color("#DF9714"), Color("#7C4704"), radius, 2, 2, 1, Color(0.35, 0.18, 0.02, 0.3))
			disabled_sb = make_tactile_button_style(Color("#1E1713"), Color("#4A392F"), radius, 2, 2, 0, Color(0, 0, 0, 0))

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", font_col)
	btn.add_theme_color_override("font_pressed_color", font_col)
	btn.add_theme_color_override("font_focus_color", font_col)
	btn.add_theme_color_override("font_disabled_color", disabled_font_col)
	btn.add_theme_constant_override("outline_size", 0)
	btn.add_theme_font_size_override("font_size", 18)
	var font = get_font()
	if font:
		btn.add_theme_font_override("font", font)

static func create_padlock_icon(sz: int = 24) -> ImageTexture:
	if _padlock_icon_cache.has(sz):
		return _padlock_icon_cache[sz]
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var s := float(sz)
	var samples := 3
	var inv_s := 1.0 / float(samples)
	var inv_tot := 1.0 / float(samples * samples)
	for y in range(sz):
		for x in range(sz):
			var alpha_sum := 0.0
			for sy in range(samples):
				for sx in range(samples):
					var u := (float(x) + (float(sx) + 0.5) * inv_s) / s
					var v := (float(y) + (float(sy) + 0.5) * inv_s) / s
					var hit := false
					# Rounded body rectangle: u in [0.18, 0.82], v in [0.46, 0.90]
					var bx := clampf(u, 0.25, 0.75)
					var by := clampf(v, 0.53, 0.83)
					if Vector2(u - bx, v - by).length() <= 0.075:
						# Cut out tiny keyhole in center
						var kh_circle := Vector2(u - 0.5, v - 0.65).length() <= 0.065
						var kh_stem := absf(u - 0.5) <= 0.032 and v >= 0.65 and v <= 0.79
						if not kh_circle and not kh_stem:
							hit = true
					# Shackle arch: top semicircle centered at (0.5, 0.36) + vertical legs down to 0.48
					if not hit and v <= 0.49:
						var d_arch := Vector2(u - 0.5, v - 0.35).length()
						if v <= 0.35 and d_arch >= 0.145 and d_arch <= 0.245:
							hit = true
						elif v > 0.35 and v <= 0.49 and (absf(u - 0.305) <= 0.05 or absf(u - 0.695) <= 0.05):
							hit = true
					if hit:
						alpha_sum += 1.0
			var a := alpha_sum * inv_tot
			if a > 0.01:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	var tex := ImageTexture.create_from_image(img)
	_padlock_icon_cache[sz] = tex
	return tex
