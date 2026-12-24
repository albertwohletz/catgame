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
