extends Node2D
class_name GamblerChipsNode

# Renders an increasingly large stack (and multi-stack pile) of Gambler Cat casino chips
# in the bottom-right corner of any cat permanently buffed by Gambler Cat.
# Matches the red/white/dark-outline chip art style of Gambler Cat and scales up through
# emerald, royal-blue, purple, and black-and-gold VIP chips as gamble_cash_boost grows.

const CHIP_RX: float = 15.0
const CHIP_RY: float = 6.1
const CHIP_RIM_H: float = 4.0
const CHIP_STEP_Y: float = 4.4
const OUTLINE_COL: Color = Color("#1A1412")
const SHADOW_COL: Color = Color(0.10, 0.06, 0.04, 0.28)

const TIER_PALETTES: Array[Dictionary] = [
	# 0: Signature Gambler Cat Red/White
	{"body": Color("#DC2626"), "side": Color("#A91B1B"), "stripe": Color("#FFFFFF"), "accent": Color("#1E1916"), "inlay": Color("#EF4444")},
	# 1: Emerald/Cream
	{"body": Color("#16A34A"), "side": Color("#117A37"), "stripe": Color("#FEF9C3"), "accent": Color("#14532D"), "inlay": Color("#22C55E")},
	# 2: Royal Blue/White
	{"body": Color("#2563EB"), "side": Color("#1D4ED8"), "stripe": Color("#FFFFFF"), "accent": Color("#1E3A8A"), "inlay": Color("#3B82F6")},
	# 3: Royal Purple/Gold
	{"body": Color("#7C3AED"), "side": Color("#5B21B6"), "stripe": Color("#FDE047"), "accent": Color("#3B0764"), "inlay": Color("#8B5CF6")},
	# 4: High-Roller Black/Gold VIP
	{"body": Color("#1F2937"), "side": Color("#111827"), "stripe": Color("#FACC15"), "accent": Color("#F59E0B"), "inlay": Color("#374151")},
	# 5: Solid Gold Crown Chip
	{"body": Color("#EAB308"), "side": Color("#B45309"), "stripe": Color("#FFFBEB"), "accent": Color("#78350F"), "inlay": Color("#FACC15")},
]

var cash_boost: int = 0
var compact_mode: bool = false

var _stacks: Array[Dictionary] = []
var _total_chips: int = 0
var _prev_chip_count: int = 0
var _drop_t: float = 1.0
var _sparkle_time: float = 0.0

static func compute_stack_layout(boost: int) -> Array[Dictionary]:
	if boost <= 0:
		return []

	# Total visible chips grows monotonically with boost, spreading cleanly across 1 -> 2 -> 3 stacks
	# (capped at 24 chips so even huge x2 chains stay framed on the cat tower shelf).
	var total: int = 0
	if boost <= 12:
		total = boost
	elif boost <= 24:
		total = 12 + int(ceil(float(boost - 12) / 2.0)) # 13..18
	elif boost <= 48:
		total = 18 + int(ceil(float(boost - 24) / 4.0)) # 19..24
	else:
		total = 24
	total = clampi(total, 1, 24)

	var s1: int = 0 # Back-right tall main stack
	var s2: int = 0 # Front-left secondary stack
	var s3: int = 0 # Front-right tertiary stack
	if total <= 4:
		s1 = total
	elif total <= 9:
		s2 = int(floor(float(total - 3) / 2.0)) # 1..3
		s1 = total - s2 # 4..6
	else:
		# 3-stack poker pot: main (6..11), front-left (3..8), front-right (1..5)
		s3 = clampi(int(floor(float(total - 7) / 3.0)), 1, 5)
		var rem: int = total - s3
		s2 = clampi(int(floor(float(rem) * 0.41)), 3, 8)
		s1 = clampi(rem - s2, 6, 11)
		# Adjust any rounding remainder into s1/s2
		var diff: int = total - (s1 + s2 + s3)
		if diff > 0:
			var add1: int = mini(diff, 11 - s1)
			s1 += add1
			diff -= add1
		if diff > 0:
			var add2: int = mini(diff, 8 - s2)
			s2 += add2
			diff -= add2
		if diff > 0:
			s3 = mini(5, s3 + diff)

	var result: Array[Dictionary] = []
	var order_index: int = 0
	var stack_defs: Array[Dictionary] = [
		{"base": Vector2(46.0, 48.0), "count": s1, "slot": 0},
		{"base": Vector2(21.0, 54.0), "count": s2, "slot": 1},
		{"base": Vector2(60.0, 56.0), "count": s3, "slot": 2},
	]
	for sd in stack_defs:
		var cnt: int = int(sd["count"])
		if cnt <= 0:
			continue
		var slot: int = int(sd["slot"])
		var tiers: Array[int] = []
		for i in range(cnt):
			tiers.append(_pick_chip_tier(boost, slot, i, cnt))
		result.append({
			"base": sd["base"],
			"count": cnt,
			"slot": slot,
			"tiers": tiers,
			"start_index": order_index,
		})
		order_index += cnt
	return result

static func _pick_chip_tier(boost: int, slot: int, idx_in_stack: int, stack_count: int) -> int:
	# Always lead with iconic Gambler Cat red/white chips on small boosts, then layer higher
	# casino denominations as the cash boost climbs.
	if boost <= 2:
		return 0
	if boost <= 4:
		return 1 if (idx_in_stack == stack_count - 1 and boost >= 3) else 0
	if boost <= 8:
		if slot == 0 and idx_in_stack >= stack_count - 2 and boost >= 6:
			return 2
		return 1 if (idx_in_stack % 2 == 1) else 0
	if boost <= 15:
		if slot == 0 and idx_in_stack == stack_count - 1:
			return 3
		if (idx_in_stack + slot) % 3 == 0:
			return 2
		if (idx_in_stack + slot) % 3 == 1:
			return 1
		return 0
	# High-roller ($16+): black-and-gold VIP & purple stacks, crowned with solid gold!
	if slot == 0 and idx_in_stack == stack_count - 1:
		return 5 if boost >= 20 else 4
	if idx_in_stack >= stack_count - 2:
		return 4
	if (idx_in_stack + slot) % 3 == 0:
		return 3
	if (idx_in_stack + slot) % 3 == 1:
		return 2
	return 0

func get_total_chip_count() -> int:
	return _total_chips

func get_stack_count() -> int:
	return _stacks.size()

func configure(new_boost: int, compact: bool = false, animate_add: bool = false) -> void:
	var clamped_boost: int = maxi(0, new_boost)
	var old_total: int = _total_chips
	var same_boost: bool = (clamped_boost == cash_boost)
	cash_boost = clamped_boost
	compact_mode = compact
	_stacks = compute_stack_layout(cash_boost)
	_total_chips = 0
	for st in _stacks:
		_total_chips += int(st["count"])

	scale = Vector2(0.84, 0.84) if compact_mode else Vector2.ONE
	visible = _total_chips > 0

	if animate_add and _total_chips > old_total:
		_prev_chip_count = old_total
		_drop_t = 0.0
	elif not (same_boost and _drop_t < 1.0):
		_prev_chip_count = _total_chips
		_drop_t = 1.0

	set_process((_drop_t < 1.0) or (cash_boost >= 16 and visible))
	queue_redraw()

func _process(delta: float) -> void:
	var needs_redraw: bool = false
	if _drop_t < 1.0:
		_drop_t = minf(1.0, _drop_t + delta / 0.30)
		needs_redraw = true
	if cash_boost >= 16 and visible:
		_sparkle_time += delta
		needs_redraw = true
	if needs_redraw:
		queue_redraw()
	if _drop_t >= 1.0 and (cash_boost < 16 or not visible):
		set_process(false)

func _ease_out_bounce(x: float) -> float:
	if x < 1.0 / 2.75:
		return 7.5625 * x * x
	elif x < 2.0 / 2.75:
		var t := x - 1.5 / 2.75
		return 7.5625 * t * t + 0.75
	elif x < 2.5 / 2.75:
		var t := x - 2.25 / 2.75
		return 7.5625 * t * t + 0.9375
	else:
		var t := x - 2.625 / 2.75
		return 7.5625 * t * t + 0.984375

func _draw() -> void:
	if _stacks.is_empty():
		return

	# 1. Soft grounding shadows beneath each stack
	for st in _stacks:
		var base: Vector2 = st["base"]
		_draw_ellipse_filled(base + Vector2(0.0, CHIP_RIM_H + 1.8), CHIP_RX * 1.08, CHIP_RY * 1.12, SHADOW_COL)

	# 2. Draw stacks back-to-front, bottom-to-top
	for st in _stacks:
		var base: Vector2 = st["base"]
		var cnt: int = int(st["count"])
		var slot: int = int(st["slot"])
		var tiers: Array = st["tiers"]
		var start_idx: int = int(st["start_index"])
		for i in range(cnt):
			var global_idx: int = start_idx + i
			var jitter_x: float = sin(float(i) * 2.35 + float(slot) * 1.7) * 1.15
			var pos: Vector2 = base + Vector2(jitter_x, -float(i) * CHIP_STEP_Y)
			var alpha: float = 1.0
			if _drop_t < 1.0 and global_idx >= _prev_chip_count:
				var stagger: float = clampf((_drop_t - float(global_idx - _prev_chip_count) * 0.06) / 0.75, 0.0, 1.0)
				var b: float = _ease_out_bounce(stagger)
				pos.y -= (1.0 - b) * 24.0
				alpha = clampf(stagger * 3.0, 0.0, 1.0)
			var tier_id: int = clampi(int(tiers[i]), 0, TIER_PALETTES.size() - 1)
			_draw_chip(pos, CHIP_RX, CHIP_RY, CHIP_RIM_H, TIER_PALETTES[tier_id], alpha)

	# 3. High-roller golden glints for huge boosts ($16+)
	if cash_boost >= 16 and not _stacks.is_empty():
		var top_st: Dictionary = _stacks[0]
		var top_pos: Vector2 = top_st["base"] + Vector2(0.0, -float(int(top_st["count"]) - 1) * CHIP_STEP_Y - 5.0)
		var glint_count: int = 3 if cash_boost >= 24 else 2
		for g in range(glint_count):
			var phase: float = fmod(_sparkle_time * 1.45 + float(g) * 0.37, 1.0)
			var pulse: float = sin(phase * PI)
			if pulse <= 0.05:
				continue
			var gx: float = top_pos.x + cos(float(g) * 2.3 + _sparkle_time * 0.4) * 13.0
			var gy: float = top_pos.y - phase * 11.0 + sin(float(g) * 1.9) * 4.0
			var r: float = (2.6 + 2.4 * pulse)
			var gc := Color(1.0, 0.94, 0.55, 0.88 * pulse)
			draw_line(Vector2(gx - r, gy), Vector2(gx + r, gy), gc, 1.4, true)
			draw_line(Vector2(gx, gy - r), Vector2(gx, gy + r), gc, 1.4, true)

func _draw_ellipse_filled(center: Vector2, rx: float, ry: float, col: Color, segs: int = 20) -> void:
	var pts := PackedVector2Array()
	pts.resize(segs)
	for i in range(segs):
		var a := TAU * float(i) / float(segs)
		pts[i] = center + Vector2(cos(a) * rx, sin(a) * ry)
	draw_colored_polygon(pts, col)

func _draw_ellipse_outline(center: Vector2, rx: float, ry: float, col: Color, width: float = 1.4, segs: int = 20) -> void:
	var pts := PackedVector2Array()
	pts.resize(segs + 1)
	for i in range(segs + 1):
		var a := TAU * float(i) / float(segs)
		pts[i] = center + Vector2(cos(a) * rx, sin(a) * ry)
	draw_polyline(pts, col, width, true)

func _draw_chip(center: Vector2, rx: float, ry: float, rim_h: float, pal: Dictionary, alpha: float) -> void:
	if alpha <= 0.01:
		return
	var body_c: Color = pal["body"]
	var side_c: Color = pal["side"]
	var stripe_c: Color = pal["stripe"]
	var accent_c: Color = pal["accent"]
	var inlay_c: Color = pal["inlay"]
	var out_c: Color = OUTLINE_COL
	body_c.a *= alpha
	side_c.a *= alpha
	stripe_c.a *= alpha
	accent_c.a *= alpha
	inlay_c.a *= alpha
	out_c.a *= alpha

	# Side cylinder body (front lower half-arc from 0..PI)
	var segs: int = 16
	var side_pts := PackedVector2Array()
	for i in range(segs + 1):
		var a := PI * float(i) / float(segs)
		side_pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	for i in range(segs, -1, -1):
		var a := PI * float(i) / float(segs)
		side_pts.append(center + Vector2(cos(a) * rx, sin(a) * ry + rim_h))
	draw_colored_polygon(side_pts, side_c)

	# Alternating edge stripes on the visible front rim (matching Gambler Cat's chips)
	var rim_stripes: Array[Vector2] = [
		Vector2(0.14 * PI, 0.28 * PI),
		Vector2(0.43 * PI, 0.57 * PI),
		Vector2(0.72 * PI, 0.86 * PI),
	]
	for si in range(rim_stripes.size()):
		var a0: float = rim_stripes[si].x
		var a1: float = rim_stripes[si].y
		var scol: Color = stripe_c if si != 1 else accent_c
		var sp := PackedVector2Array([
			center + Vector2(cos(a0) * rx, sin(a0) * ry),
			center + Vector2(cos(a1) * rx, sin(a1) * ry),
			center + Vector2(cos(a1) * rx, sin(a1) * ry + rim_h),
			center + Vector2(cos(a0) * rx, sin(a0) * ry + rim_h),
		])
		draw_colored_polygon(sp, scol)

	# Side bottom outline
	var bot_arc := PackedVector2Array()
	for i in range(segs + 1):
		var a := PI * float(i) / float(segs)
		bot_arc.append(center + Vector2(cos(a) * rx, sin(a) * ry + rim_h))
	draw_polyline(bot_arc, out_c, 1.35, true)
	draw_line(center + Vector2(-rx, 0.0), center + Vector2(-rx, rim_h), out_c, 1.35, true)
	draw_line(center + Vector2(rx, 0.0), center + Vector2(rx, rim_h), out_c, 1.35, true)

	# Top oval face
	_draw_ellipse_filled(center, rx, ry, body_c, 20)

	# 6 radial edge notches around the top rim
	for n in range(6):
		var mid_a: float = float(n) * (TAU / 6.0) + 0.22
		var half_w: float = 0.20
		var a0: float = mid_a - half_w
		var a1: float = mid_a + half_w
		var r_in: float = 0.66
		var notch := PackedVector2Array([
			center + Vector2(cos(a0) * rx * r_in, sin(a0) * ry * r_in),
			center + Vector2(cos(a0) * rx * 0.98, sin(a0) * ry * 0.98),
			center + Vector2(cos(a1) * rx * 0.98, sin(a1) * ry * 0.98),
			center + Vector2(cos(a1) * rx * r_in, sin(a1) * ry * r_in),
		])
		draw_colored_polygon(notch, stripe_c)

	# Crisp inner medallion + top outer outline
	_draw_ellipse_filled(center, rx * 0.62, ry * 0.62, inlay_c, 16)
	_draw_ellipse_outline(center, rx * 0.62, ry * 0.62, accent_c, 1.1, 16)
	_draw_ellipse_outline(center, rx, ry, out_c, 1.35, 20)
