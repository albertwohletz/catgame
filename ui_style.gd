extends Object

const FONT_PATH := "res://fonts/ui_font.tres"
const BODY_FONT_PATH := "res://fonts/ui_font_body.tres"

# === Cozy Storybook v2 — Unified WCAG AA/AAA Semantic Palette ===
# Popularity (Warm Honey Gold)
const POP_COLOR := Color("#F6C844")          # 10.24:1 on SURFACE_COCOA
const POP_OUTLINE := Color("#3B2314")
const POP_TEXT_ON_CREAM := Color("#855600")  # 5.98:1 on CREAM_BG, 5.17:1 on CREAM_BG_ALT (AA)
const POP_HEX_ON_CREAM := "#855600"
const POP_HEX_BRIGHT := "#F6C844"
const POP_PILL_BG := Color("#FDE493")
const POP_PILL_INK := Color("#5E3A00")       # 8.02:1 on POP_PILL_BG (AAA)
const POP_PILL_BORDER := Color("#9E6814")

# Cash (Storybook Emerald)
const CASH_COLOR := Color("#3CD97E")         # 8.81:1 on SURFACE_COCOA
const CASH_OUTLINE := Color("#123B22")
const CASH_TEXT_ON_CREAM := Color("#136F37") # 5.93:1 on CREAM_BG, 5.13:1 on CREAM_BG_ALT (AA)
const CASH_HEX_ON_CREAM := "#136F37"
const CASH_HEX_BRIGHT := "#3CD97E"
const CASH_PILL_BG := Color("#C2F0D3")
const CASH_PILL_INK := Color("#0E4F28")      # 7.70:1 on CASH_PILL_BG (AAA)
const CASH_PILL_BORDER := Color("#1D7340")

# Noise / Danger (Unified Warm Berry Crimson)
const NOISE_COLOR := Color("#C62828")        # 5.32:1 on CREAM_BG, 4.61:1 on CREAM_BG_ALT (AA)
const NOISE_HEX := "#C62828"
const NOISE_BRIGHT := Color("#FF6B6B")       # 5.84:1 on SURFACE_COCOA (AA)
const NOISE_HEX_BRIGHT := "#FF6B6B"
const NOISE_PILL_BG := Color("#C93131")      # White text 5.29:1 (AA)
const NOISE_NEG_BG := Color("#FACDCD")
const NOISE_NEG_INK := Color("#7A1A1A")      # 7.38:1 on NOISE_NEG_BG (AAA)
const NOISE_NEG_BORDER := Color("#A82424")
const NOISE_WARN := Color("#F59E0B")

# Ability (Storybook Plum / Cyan Orb)
const ABILITY_COLOR_ON_CREAM := Color("#6624CC") # 7.40:1 on CREAM_BG (AAA)
const ABILITY_HEX_ON_CREAM := "#6624CC"
const ABILITY_BRIGHT := Color("#5EEAD4")
const ABILITY_ORB_BG := Color("#163547")
const ABILITY_ORB_BORDER := Color("#22D3EE")

# Surfaces & Ink
const CREAM_BG := Color("#FFF8EC")
const CREAM_BG_ALT := Color("#F5E7CF")
const WOOD_BORDER := Color("#7A4B2A")
const WOOD_SUBTLE := Color(0.478431, 0.294118, 0.164706, 0.32)
const WOOD_DARK := Color("#432616")          # 13.02:1 on CREAM_BG (AAA)
const SURFACE_COCOA := Color("#2F1C12")
const SURFACE_SHELF := Color("#231815")
const SCRIM_COLOR := Color(0.094118, 0.054902, 0.031373, 0.58)
const INK_DARK := Color("#2C1A10")           # 15.76:1 on CREAM_BG (AAA)
const INK_HEX_DARK := "#2C1A10"
const INK_MUTED := Color("#654B3A")          # 7.59:1 on CREAM_BG, 6.57:1 on CREAM_BG_ALT (AA+)
const INK_HEX_MUTED := "#654B3A"
const INK_ON_DARK := Color("#FFF8EC")        # 15.35:1 on SURFACE_COCOA (AAA)
const INK_PILL_LIGHT := Color("#FFFDF9")     # High-contrast warm ivory for dark translucent pills

# Unified Tactile Button Palette (all fills/inks verified WCAG AA/AAA without outline dependency)
const BTN_GREEN := Color("#198245")          # White text 4.86:1 (AA)
const BTN_GREEN_HOVER := Color("#1E944F")    # White text 3.89:1 (AA-Large bold)
const BTN_GREEN_PRESSED := Color("#136937")  # White text 6.77:1 (AA)
const BTN_GREEN_BORDER := Color("#0F522B")

const BTN_AMBER := Color("#F6B93B")          # Dark cocoa #331B05 text 9.17:1 (AAA)
const BTN_AMBER_HOVER := Color("#FFC854")    # 10.50:1 (AAA)
const BTN_AMBER_PRESSED := Color("#D9971A")
const BTN_AMBER_BORDER := Color("#7C4704")
const BTN_AMBER_INK := Color("#331B05")

const BTN_STAR := Color("#FFE066")           # Dark cocoa #331B05 text 12.39:1 (AAA)
const BTN_STAR_HOVER := Color("#FFEC99")
const BTN_STAR_PRESSED := Color("#E5B822")
const BTN_STAR_BORDER := Color("#8A5300")

const BTN_CORAL := Color("#C93131")          # White text 5.29:1 (AA)
const BTN_CORAL_HOVER := Color("#D93B3B")    # White text 4.53:1 (AA)
const BTN_CORAL_PRESSED := Color("#A62222")
const BTN_CORAL_BORDER := Color("#781717")

const BTN_CREAM := Color("#FFF3DC")          # WOOD_DARK #432616 text 12.51:1 (AAA)
const BTN_CREAM_HOVER := Color("#FFE7BC")    # 11.40:1 (AAA)
const BTN_CREAM_PRESSED := Color("#E8CBA0")

const BTN_DISABLED_BG := Color("#CFC4B8")    # BTN_DISABLED_INK 4.69:1 (AA)
const BTN_DISABLED_BORDER := Color("#8E8175")
const BTN_DISABLED_INK := Color("#5A4E44")

const BTN_DISABLED_DARK_BG := Color("#231B16") # BTN_DISABLED_DARK_INK 5.95:1 (AA)
const BTN_DISABLED_DARK_BORDER := Color("#524238")
const BTN_DISABLED_DARK_INK := Color("#A89688")

const BTN_SOLDOUT_BG := Color("#1B1411")     # BTN_SOLDOUT_INK 5.37:1 (AA)
const BTN_SOLDOUT_BORDER := Color("#4A3B32")
const BTN_SOLDOUT_INK := Color("#9B887B")

# Keyboard / Gamepad Focus Rings
const FOCUS_RING_LIGHT := Color("#1D72B8")   # 4.79:1 on CREAM_BG (AA)
const FOCUS_RING_DARK := Color("#38BDF8")    # 7.57:1 on SURFACE_COCOA (AAA)

# 8-Step Typography Scale
const TEXT_XS := 13
const TEXT_SM := 16
const TEXT_MD := 19
const TEXT_BASE := 22
const TEXT_LG := 26
const TEXT_XL := 32
const TEXT_2XL := 42
const TEXT_HERO := 56

# Canonical Z-Index Tiers
const Z_BASE := 0
const Z_HUD := 100
const Z_VERSION_PILL := 200
const Z_OVERLAY := 1000
const Z_MODAL := 2000
const Z_TOOLTIP := 3000

# -1 = auto-detect, 0 = force desktop, 1 = force mobile web (for tests/previews)
static var _mobile_web_override: int = -1
static var _mobile_web_auto_cached: int = -1
static var _font_cache: Font = null
static var _body_font_cache: Font = null
static var _panel_style_cache: Dictionary = {}
static var _button_style_cache: Dictionary = {}
static var _shop_button_style_cache: Dictionary = {}
static var _focus_style_cache: Dictionary = {}
static var _resource_pill_cache: Dictionary = {}
static var _gold_star_icon_cache: Dictionary = {}
static var _padlock_icon_cache: Dictionary = {}
static var _active_modal_ids: Dictionary = {}
static var _modal_state_listeners: Array[Callable] = []
static var _active_tooltip_rects: Dictionary = {}

static func set_modal_active(owner: Object, active: bool) -> void:
	if owner == null:
		return
	var id := owner.get_instance_id()
	if active:
		_active_modal_ids[id] = true
		_prune_stale_modals(id)
	else:
		_active_modal_ids.erase(id)
		_prune_stale_modals(-1)
	_notify_modal_state_listeners()

static func is_any_modal_active() -> bool:
	_prune_stale_modals(-1)
	return not _active_modal_ids.is_empty()

static func set_tooltip_rect(owner: Object, rect: Rect2) -> void:
	if owner == null:
		return
	var id := owner.get_instance_id()
	if rect.size.x > 0.0 and rect.size.y > 0.0:
		_active_tooltip_rects[id] = rect
		_prune_stale_modals(-1, id)
	else:
		_active_tooltip_rects.erase(id)
		_prune_stale_modals(-1)
	_notify_modal_state_listeners()

static func does_any_tooltip_intersect(test_rect: Rect2) -> bool:
	_prune_stale_modals(-1)
	for r in _active_tooltip_rects.values():
		if r is Rect2 and r.intersects(test_rect):
			return true
	return false

static func register_modal_state_listener(cb: Callable) -> void:
	if cb.is_valid() and not _modal_state_listeners.has(cb):
		_modal_state_listeners.append(cb)

static func _prune_stale_modals(skip_modal_id: int = -1, skip_tip_id: int = -1) -> void:
	var dead_ids: Array = []
	for id in _active_modal_ids.keys():
		if id == skip_modal_id:
			continue
		if not is_instance_id_valid(id):
			dead_ids.append(id)
		else:
			var obj := instance_from_id(id)
			if obj is CanvasItem and (not obj.is_inside_tree() or not obj.is_visible_in_tree()):
				dead_ids.append(id)
	for id in dead_ids:
		_active_modal_ids.erase(id)
	var dead_tips: Array = []
	for id in _active_tooltip_rects.keys():
		if id == skip_tip_id:
			continue
		if not is_instance_id_valid(id):
			dead_tips.append(id)
		else:
			var obj := instance_from_id(id)
			if obj is CanvasItem and (not obj.is_inside_tree() or not obj.is_visible_in_tree()):
				dead_tips.append(id)
	for id in dead_tips:
		_active_tooltip_rects.erase(id)

static func _notify_modal_state_listeners() -> void:
	var any_open := not _active_modal_ids.is_empty()
	var valid_cbs: Array[Callable] = []
	for cb in _modal_state_listeners:
		if cb.is_valid():
			valid_cbs.append(cb)
			cb.call(any_open)
	_modal_state_listeners = valid_cbs

static func set_mobile_web_override(mode: int) -> void:
	_mobile_web_override = mode
	_mobile_web_auto_cached = -1

static func is_mobile_web() -> bool:
	if _mobile_web_override >= 0:
		return _mobile_web_override == 1
	if _mobile_web_auto_cached >= 0:
		return _mobile_web_auto_cached == 1
	if not OS.has_feature("web"):
		_mobile_web_auto_cached = 0
		return false
	if OS.has_feature("web_android") or OS.has_feature("web_ios"):
		_mobile_web_auto_cached = 1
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
				_mobile_web_auto_cached = 1
				return true
	_mobile_web_auto_cached = 0
	return false

static func mobile_scale(desktop_val: float, mobile_val: float) -> float:
	return mobile_val if is_mobile_web() else desktop_val

static func get_font() -> Font:
	if _font_cache == null:
		_font_cache = ResourceLoader.load(FONT_PATH)
	return _font_cache

static func get_body_font() -> Font:
	if _body_font_cache == null:
		_body_font_cache = ResourceLoader.load(BODY_FONT_PATH)
	return _body_font_cache if _body_font_cache != null else get_font()

static func apply_rich_text_fonts(rtl: RichTextLabel, normal_size: int = -1, bold_size: int = -1) -> void:
	if rtl == null:
		return
	var body_f := get_body_font()
	var bold_f := get_font()
	if body_f != null:
		rtl.add_theme_font_override("normal_font", body_f)
		rtl.add_theme_font_override("italics_font", body_f)
	if bold_f != null:
		rtl.add_theme_font_override("bold_font", bold_f)
		rtl.add_theme_font_override("bold_italics_font", bold_f)
	if normal_size > 0:
		rtl.add_theme_font_size_override("normal_font_size", normal_size)
	if bold_size > 0:
		rtl.add_theme_font_size_override("bold_font_size", bold_size)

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
	s.shadow_color = Color(0.172549, 0.101961, 0.0627451, 0.24)
	s.shadow_size = shadow_size
	s.shadow_offset = Vector2(0, 4 if shadow_size > 0 else 0)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s

# 3-Tier Surface Helpers (Cozy Storybook v2)
static func make_card_style(radius: int = 18, pad_x: int = 16, pad_y: int = 12, border_width: int = 3) -> StyleBoxFlat:
	var key := "card_%d_%d_%d_%d" % [radius, pad_x, pad_y, border_width]
	if not _panel_style_cache.has(key):
		_panel_style_cache[key] = make_panel_style(CREAM_BG, WOOD_BORDER, radius, border_width, 6, pad_x, pad_y)
	return _panel_style_cache[key]

static func make_well_style(radius: int = 12, pad_x: int = 12, pad_y: int = 8) -> StyleBoxFlat:
	var key := "well_%d_%d_%d" % [radius, pad_x, pad_y]
	if not _panel_style_cache.has(key):
		_panel_style_cache[key] = make_panel_style(CREAM_BG_ALT, WOOD_SUBTLE, radius, 2, 0, pad_x, pad_y)
	return _panel_style_cache[key]

static func make_modal_card_style(radius: int = 22, pad_x: int = 24, pad_y: int = 20) -> StyleBoxFlat:
	var key := "modal_%d_%d_%d" % [radius, pad_x, pad_y]
	if not _panel_style_cache.has(key):
		var s := make_panel_style(CREAM_BG, WOOD_BORDER, radius, 4, 18, pad_x, pad_y)
		s.shadow_color = Color(0.094118, 0.054902, 0.031373, 0.45)
		s.shadow_offset = Vector2(0, 8)
		_panel_style_cache[key] = s
	return _panel_style_cache[key]

static func apply_modal_card_style(panel: Control, radius: int = 22, pad_x: int = 0, pad_y: int = 0) -> void:
	if panel == null:
		return
	panel.add_theme_stylebox_override("panel", make_modal_card_style(radius, pad_x, pad_y))

static func make_tooltip_style(pad_x: int = 16, pad_top: int = 12, pad_bottom: int = 14) -> StyleBoxFlat:
	var key := "tooltip_%d_%d_%d" % [pad_x, pad_top, pad_bottom]
	if not _panel_style_cache.has(key):
		var sb := make_panel_style(CREAM_BG, WOOD_BORDER, 16, 3, 12, pad_x, pad_top)
		sb.border_width_bottom = 5
		sb.content_margin_bottom = pad_bottom
		sb.shadow_color = Color(0.12549, 0.0705882, 0.0392157, 0.34)
		sb.shadow_offset = Vector2(0, 5)
		_panel_style_cache[key] = sb
	return _panel_style_cache[key]

# Atomically enforces reverse-scene-tree order [..., scrim, modal, ...extras] at the top of host
# so modal controls ALWAYS win GUI hit-testing over their own scrim and sibling HUD controls.
static func raise_modal(host: Node, modal: Control, scrim: Control = null, extras: Array = []) -> void:
	if modal == null:
		return
	var target_host: Node = host if host != null else modal.get_parent()
	if target_host == null:
		return
	var ordered: Array[Node] = []
	if scrim != null and is_instance_valid(scrim) and scrim.get_parent() == target_host:
		ordered.append(scrim)
	if is_instance_valid(modal) and modal.get_parent() == target_host:
		ordered.append(modal)
	for extra in extras:
		if extra is Node and is_instance_valid(extra) and extra.get_parent() == target_host and not ordered.has(extra):
			ordered.append(extra)
	for item in ordered:
		target_host.move_child(item, target_host.get_child_count() - 1)
	if modal.visible:
		set_modal_active(modal, true)

static func _collect_focusable_controls(node: Node, out: Array[Control]) -> void:
	if node == null:
		return
	if node is CanvasItem and not node.visible:
		return
	if node is Control:
		var ctrl := node as Control
		var is_disabled_btn := (ctrl is BaseButton and (ctrl as BaseButton).disabled)
		if ctrl.focus_mode == Control.FOCUS_ALL and not is_disabled_btn:
			out.append(ctrl)
	for ch in node.get_children():
		_collect_focusable_controls(ch, out)

# Loops keyboard Tab / Shift+Tab focus strictly among visible, enabled focusable descendants of modal.
static func trap_modal_focus(modal: Control, initial_focus: Control = null) -> void:
	if modal == null or not is_instance_valid(modal):
		return
	var focusables: Array[Control] = []
	_collect_focusable_controls(modal, focusables)
	var count := focusables.size()
	if count == 0:
		return
	for i in range(count):
		var cur := focusables[i]
		var nxt := focusables[(i + 1) % count]
		var prv := focusables[(i - 1 + count) % count]
		cur.focus_next = cur.get_path_to(nxt)
		cur.focus_previous = cur.get_path_to(prv)
	if modal.is_inside_tree() and modal.is_visible_in_tree():
		var vp := modal.get_viewport()
		var current_owner: Control = vp.gui_get_focus_owner() if vp != null else null
		var inside_modal := current_owner != null and (current_owner == modal or modal.is_ancestor_of(current_owner))
		if initial_focus != null and is_instance_valid(initial_focus) and focusables.has(initial_focus):
			initial_focus.grab_focus()
		elif not inside_modal and not is_mobile_web():
			var preferred: Control = focusables[0]
			for c in focusables:
				if not (c is LineEdit) and not (c is TextEdit):
					preferred = c
					break
			preferred.grab_focus()

static func make_modal_scrim(on_pressed: Callable = Callable(), scrim_size: Vector2 = Vector2(1920, 1080)) -> Button:
	var dim := Button.new()
	dim.name = "ModalScrim"
	dim.flat = false
	dim.focus_mode = Control.FOCUS_NONE
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.position = Vector2.ZERO
	dim.size = scrim_size
	var key := "scrim_sb"
	if not _panel_style_cache.has(key):
		var sb := StyleBoxFlat.new()
		sb.bg_color = SCRIM_COLOR
		_panel_style_cache[key] = sb
	var dim_sb: StyleBoxFlat = _panel_style_cache[key]
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		dim.add_theme_stylebox_override(st, dim_sb)
	if on_pressed.is_valid():
		dim.pressed.connect(on_pressed)
	return dim

static func make_close_button(on_pressed: Callable = Callable(), sz: int = 44, tooltip: String = "Close (Esc)") -> Button:
	var btn := Button.new()
	btn.name = "CloseButton"
	btn.custom_minimum_size = Vector2(sz, sz)
	btn.tooltip_text = tooltip
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	style_button(btn, "close_circle", maxi(18, int(sz * 0.48)), int(sz * 0.5))
	btn.text = "×"
	btn.size = Vector2(sz, sz)
	btn.ready.connect(func(): btn.size = Vector2(sz, sz))
	if on_pressed.is_valid():
		btn.pressed.connect(on_pressed)
	return btn

static func make_divider(width: float = 0.0, height: float = 2.0) -> ColorRect:
	var div := ColorRect.new()
	div.name = "Divider"
	div.color = Color(0.478431, 0.294118, 0.164706, 0.24)
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if width > 0.0:
		div.size = Vector2(width, height)
		div.custom_minimum_size = Vector2(width, height)
	else:
		div.custom_minimum_size = Vector2(0, height)
		div.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return div

static func make_focus_ring_style(radius: int = 16, dark_context: bool = false) -> StyleBoxFlat:
	var key := "focus_%d_%d" % [radius, 1 if dark_context else 0]
	if _focus_style_cache.has(key):
		return _focus_style_cache[key]
	var s := StyleBoxFlat.new()
	s.draw_center = false
	s.border_color = FOCUS_RING_DARK if dark_context else FOCUS_RING_LIGHT
	s.set_border_width_all(3)
	s.set_corner_radius_all(radius + 2)
	s.expand_margin_left = 3.0
	s.expand_margin_top = 3.0
	s.expand_margin_right = 3.0
	s.expand_margin_bottom = 3.0
	_focus_style_cache[key] = s
	return s

static func make_tactile_button_style(
	bg: Color,
	border: Color,
	radius: int = 14,
	border_side: int = 2,
	border_bottom: int = 4,
	shadow_size: int = 4,
	shadow_col: Color = Color(0.172549, 0.101961, 0.0627451, 0.24),
	pad_x: int = 14,
	pad_top: int = 8,
	pad_bottom: int = 10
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
	s.shadow_offset = Vector2(0, 2 if shadow_size > 0 else 0)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_top
	s.content_margin_bottom = pad_bottom
	return s

static func make_button_style(bg: Color, border: Color, radius: int = 16, border_width: int = 2, shadow_size: int = 4) -> StyleBoxFlat:
	return make_tactile_button_style(bg, border, radius, border_width, maxi(border_width + 2, 4), shadow_size)

static func style_button(btn: Button, variant: String = "green", font_size: int = 36, radius: int = 20) -> void:
	if btn == null:
		return
	# Strip legacy bitmap button textures while preserving real icons (cog, speaker, clipboard, etc.)
	if btn.icon != null and btn.icon.resource_path.contains("sprites/buttons/CGB02-"):
		btn.icon = null
	var bg := BTN_GREEN
	var hover := BTN_GREEN_HOVER
	var pressed := BTN_GREEN_PRESSED
	var border := BTN_GREEN_BORDER
	var font_col := Color.WHITE
	var shadow_col := Color(0.06, 0.28, 0.14, 0.28)
	var is_icon := (variant == "icon_cream")
	var is_close := (variant == "close_circle")

	match variant:
		"amber":
			bg = BTN_AMBER
			hover = BTN_AMBER_HOVER
			pressed = BTN_AMBER_PRESSED
			border = BTN_AMBER_BORDER
			font_col = BTN_AMBER_INK
			shadow_col = Color(0.45, 0.26, 0.03, 0.26)
		"gold_win", "star":
			bg = BTN_STAR
			hover = BTN_STAR_HOVER
			pressed = BTN_STAR_PRESSED
			border = BTN_STAR_BORDER
			font_col = BTN_AMBER_INK
			shadow_col = Color(0.68, 0.45, 0.04, 0.34)
		"coral":
			bg = BTN_CORAL
			hover = BTN_CORAL_HOVER
			pressed = BTN_CORAL_PRESSED
			border = BTN_CORAL_BORDER
			font_col = Color.WHITE
			shadow_col = Color(0.38, 0.07, 0.07, 0.30)
		"cream", "icon_cream", "close_circle":
			bg = BTN_CREAM
			hover = BTN_CREAM_HOVER
			pressed = BTN_CREAM_PRESSED
			border = WOOD_BORDER
			font_col = WOOD_DARK
			shadow_col = Color(0.17, 0.10, 0.06, 0.22)

	var cache_key := "%s_%d" % [variant, radius]
	var styles: Dictionary
	if _button_style_cache.has(cache_key):
		styles = _button_style_cache[cache_key]
	else:
		var px := 0 if is_close else (8 if is_icon else 14)
		var pt := 0 if is_close else (6 if is_icon else 7)
		var pb := 0 if is_close else (8 if is_icon else 9)
		var bevel_n := 3 if is_close else 4
		var bevel_h := 4 if is_close else 5
		styles = {
			"normal": make_tactile_button_style(bg, border, radius, 2, bevel_n, 4, shadow_col, px, pt, pb),
			"hover": make_tactile_button_style(hover, border, radius, 2, bevel_h, 6, shadow_col, px, maxi(pt - 1, 0), pb + (0 if is_close else 1)),
			"pressed": make_tactile_button_style(pressed, border, radius, 2, 1, 1, shadow_col, px, pt + (1 if is_close else 2), maxi(pb - 2, 0)),
			"hover_pressed": make_tactile_button_style(hover, border, radius, 2, 2, 3, shadow_col, px, pt + (0 if is_close else 1), maxi(pb - 1, 0)),
			"disabled": make_tactile_button_style(BTN_DISABLED_BG, BTN_DISABLED_BORDER, radius, 2, 2, 0, Color(0, 0, 0, 0), px, pt, pb),
		}
		_button_style_cache[cache_key] = styles

	btn.add_theme_stylebox_override("normal", styles["normal"])
	btn.add_theme_stylebox_override("hover", styles["hover"])
	btn.add_theme_stylebox_override("pressed", styles["pressed"])
	btn.add_theme_stylebox_override("hover_pressed", styles["hover_pressed"])
	btn.add_theme_stylebox_override("disabled", styles["disabled"])
	btn.add_theme_stylebox_override("focus", make_focus_ring_style(radius, false))

	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", font_col)
	btn.add_theme_color_override("font_pressed_color", font_col)
	btn.add_theme_color_override("font_hover_pressed_color", font_col)
	btn.add_theme_color_override("font_focus_color", font_col)
	btn.add_theme_color_override("font_disabled_color", BTN_DISABLED_INK)
	btn.add_theme_constant_override("outline_size", 0)
	if font_size > 0:
		btn.add_theme_font_size_override("font_size", font_size)
	var font = get_font()
	if font:
		btn.add_theme_font_override("font", font)

static func style_shop_action_button(btn: Button, variant: String = "cat", radius: int = 11, font_size: int = 18) -> void:
	if btn == null:
		return
	var font_col := BTN_AMBER_INK
	var disabled_font_col := BTN_DISABLED_DARK_INK
	match variant:
		"cash":
			font_col = Color.WHITE
			disabled_font_col = Color("#8EB59E")
		"sold_out":
			font_col = BTN_SOLDOUT_INK
			disabled_font_col = BTN_SOLDOUT_INK

	var cache_key := "%s_%d" % [variant, radius]
	var styles: Dictionary
	if _shop_button_style_cache.has(cache_key):
		styles = _shop_button_style_cache[cache_key]
	else:
		var normal_sb: StyleBoxFlat
		var hover_sb: StyleBoxFlat
		var pressed_sb: StyleBoxFlat
		var disabled_sb: StyleBoxFlat
		match variant:
			"star":
				normal_sb = make_tactile_button_style(BTN_STAR, BTN_STAR_BORDER, radius, 2, 5, 6, Color(0.96, 0.77, 0.26, 0.42), 10, 4, 6)
				hover_sb = make_tactile_button_style(BTN_STAR_HOVER, BTN_STAR_BORDER, radius, 2, 6, 9, Color(0.96, 0.77, 0.26, 0.56), 10, 3, 7)
				pressed_sb = make_tactile_button_style(BTN_STAR_PRESSED, BTN_STAR_BORDER, radius, 2, 1, 1, Color(0.4, 0.22, 0.0, 0.28), 10, 6, 4)
				disabled_sb = make_tactile_button_style(BTN_DISABLED_DARK_BG, Color("#6E5528"), radius, 2, 2, 0, Color(0, 0, 0, 0), 10, 5, 5)
			"cash":
				normal_sb = make_tactile_button_style(BTN_GREEN, BTN_GREEN_BORDER, radius, 2, 5, 5, Color(0.10, 0.51, 0.27, 0.34), 10, 4, 6)
				hover_sb = make_tactile_button_style(BTN_GREEN_HOVER, BTN_GREEN_BORDER, radius, 2, 6, 8, Color(0.12, 0.58, 0.31, 0.46), 10, 3, 7)
				pressed_sb = make_tactile_button_style(BTN_GREEN_PRESSED, BTN_GREEN_BORDER, radius, 2, 1, 1, Color(0.06, 0.28, 0.14, 0.28), 10, 6, 4)
				disabled_sb = make_tactile_button_style(Color("#15241B"), Color("#385845"), radius, 2, 2, 0, Color(0, 0, 0, 0), 10, 5, 5)
			"sold_out":
				normal_sb = make_tactile_button_style(BTN_SOLDOUT_BG, BTN_SOLDOUT_BORDER, radius, 2, 2, 0, Color(0, 0, 0, 0), 10, 5, 5)
				hover_sb = normal_sb
				pressed_sb = normal_sb
				disabled_sb = normal_sb
			_:
				normal_sb = make_tactile_button_style(BTN_AMBER, BTN_AMBER_BORDER, radius, 2, 5, 4, Color(0.96, 0.77, 0.26, 0.26), 10, 4, 6)
				hover_sb = make_tactile_button_style(BTN_AMBER_HOVER, BTN_AMBER_BORDER, radius, 2, 6, 7, Color(0.96, 0.77, 0.26, 0.42), 10, 3, 7)
				pressed_sb = make_tactile_button_style(BTN_AMBER_PRESSED, BTN_AMBER_BORDER, radius, 2, 1, 1, Color(0.35, 0.18, 0.02, 0.28), 10, 6, 4)
				disabled_sb = make_tactile_button_style(BTN_DISABLED_DARK_BG, BTN_DISABLED_DARK_BORDER, radius, 2, 2, 0, Color(0, 0, 0, 0), 10, 5, 5)
		styles = {
			"normal": normal_sb,
			"hover": hover_sb,
			"pressed": pressed_sb,
			"hover_pressed": hover_sb,
			"disabled": disabled_sb,
		}
		_shop_button_style_cache[cache_key] = styles

	btn.add_theme_stylebox_override("normal", styles["normal"])
	btn.add_theme_stylebox_override("hover", styles["hover"])
	btn.add_theme_stylebox_override("pressed", styles["pressed"])
	btn.add_theme_stylebox_override("hover_pressed", styles["hover_pressed"])
	btn.add_theme_stylebox_override("disabled", styles["disabled"])
	btn.add_theme_stylebox_override("focus", make_focus_ring_style(radius, true))
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", font_col)
	btn.add_theme_color_override("font_pressed_color", font_col)
	btn.add_theme_color_override("font_hover_pressed_color", font_col)
	btn.add_theme_color_override("font_focus_color", font_col)
	btn.add_theme_color_override("font_disabled_color", disabled_font_col)
	btn.add_theme_constant_override("outline_size", 0)
	if font_size > 0:
		btn.add_theme_font_size_override("font_size", font_size)
	var font = get_font()
	if font:
		btn.add_theme_font_override("font", font)

# Unified Resource Pill StyleBox Factory (replaces inline StyleBoxFlat duplicates in CatInHouse)
static func make_resource_pill_style(kind: String) -> StyleBoxFlat:
	if _resource_pill_cache.has(kind):
		return _resource_pill_cache[kind]
	var s := StyleBoxFlat.new()
	match kind:
		"pop":
			s.bg_color = POP_PILL_BG
			s.border_color = POP_PILL_BORDER
			s.set_border_width_all(2)
			s.set_corner_radius_all(10)
			s.shadow_color = Color(0.11, 0.067, 0.039, 0.26)
			s.shadow_size = 3
			s.shadow_offset = Vector2(0, 2)
		"pop_neg":
			s.bg_color = Color("#FCD6C2")
			s.border_color = NOISE_NEG_BORDER
			s.set_border_width_all(2)
			s.set_corner_radius_all(10)
			s.shadow_color = Color(0.11, 0.067, 0.039, 0.26)
			s.shadow_size = 3
			s.shadow_offset = Vector2(0, 2)
		"cash":
			s.bg_color = CASH_PILL_BG
			s.border_color = CASH_PILL_BORDER
			s.set_border_width_all(2)
			s.set_corner_radius_all(10)
			s.shadow_color = Color(0.11, 0.067, 0.039, 0.26)
			s.shadow_size = 3
			s.shadow_offset = Vector2(0, 2)
		"cash_neg":
			s.bg_color = NOISE_NEG_BG
			s.border_color = NOISE_NEG_BORDER
			s.set_border_width_all(2)
			s.set_corner_radius_all(10)
			s.shadow_color = Color(0.11, 0.067, 0.039, 0.26)
			s.shadow_size = 3
			s.shadow_offset = Vector2(0, 2)
		"pop_flash":
			s.bg_color = Color("#FFF49E")
			s.border_color = Color("#FFFBE0")
			s.set_border_width_all(3)
			s.set_corner_radius_all(10)
			s.shadow_color = Color("#F6C844", 0.95)
			s.shadow_size = 11
			s.shadow_offset = Vector2.ZERO
		"cash_flash":
			s.bg_color = Color("#7FFFB0")
			s.border_color = Color("#EBFFF2")
			s.set_border_width_all(3)
			s.set_corner_radius_all(10)
			s.shadow_color = Color("#3CD97E", 0.95)
			s.shadow_size = 11
			s.shadow_offset = Vector2.ZERO
		"neg_flash":
			s.bg_color = Color("#FF8080")
			s.border_color = Color("#FFE8E8")
			s.set_border_width_all(3)
			s.set_corner_radius_all(10)
			s.shadow_color = Color("#C93131", 0.95)
			s.shadow_size = 11
			s.shadow_offset = Vector2.ZERO
		"ability_orb":
			s.bg_color = ABILITY_ORB_BG
			s.border_color = ABILITY_ORB_BORDER
			s.set_border_width_all(3)
			s.set_corner_radius_all(18)
			s.shadow_color = Color("#22D3EE", 0.72)
			s.shadow_size = 6
			s.shadow_offset = Vector2(0, 1)
		"noise":
			s.bg_color = NOISE_PILL_BG
			s.border_color = CREAM_BG
			s.set_border_width_all(2)
			s.set_corner_radius_all(16)
			s.shadow_color = Color(0, 0, 0, 0.28)
			s.shadow_size = 3
			s.shadow_offset = Vector2(0, 2)
		"quiet":
			s.bg_color = BTN_GREEN
			s.border_color = CREAM_BG
			s.set_border_width_all(2)
			s.set_corner_radius_all(16)
			s.shadow_color = Color(0, 0, 0, 0.28)
			s.shadow_size = 3
			s.shadow_offset = Vector2(0, 2)
		_:
			s = make_well_style(10, 8, 4)
	_resource_pill_cache[kind] = s
	return s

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
	# Replace low-contrast raw colors from .tres descriptions with WCAG AA Cozy Storybook v2 palette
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
		"tag": Color("#7A4A00"),
		"val": Color("#7A4A00"),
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
	if _gold_star_icon_cache.has(sz):
		return _gold_star_icon_cache[sz]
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
	var tex := ImageTexture.create_from_image(img)
	_gold_star_icon_cache[sz] = tex
	return tex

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
