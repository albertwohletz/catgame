extends Node2D

enum LinkStyle { LOVE, ALIEN, KING, BUG_CATCHER }

signal arrived

var from_pos: Vector2 = Vector2.ZERO
var to_pos: Vector2 = Vector2.ZERO
var style: int = LinkStyle.LOVE
var travel_duration: float = 0.35
var hold_duration: float = 0.75
var fade_duration: float = 0.35
var curve_bias: float = 1.0

var _elapsed: float = 0.0
var _progress: float = 0.0
var _ribbon_alpha: float = 1.0
var _arrived_emitted: bool = false
var _ctrl_pos: Vector2 = Vector2.ZERO
var _burst_particles: Array[Dictionary] = []
var _ring_age: float = -1.0
var _ring_duration: float = 0.42

const STYLE_DATA := {
	LinkStyle.LOVE: {
		"glow": Color("#FF4D79"),
		"core": Color("#FF2E5B"),
		"highlight": Color("#FFD6E0"),
		"outline": Color("#7A0F2B"),
		"cat_flash": Color("#FF4D79"),
		"chime_pitch": 1.38,
		"particle_colors": [Color("#FF2E5B"), Color("#FF6B9D"), Color("#FF4769"), Color("#FFB3C6")],
	},
	LinkStyle.ALIEN: {
		"glow": Color("#39FF14"),
		"core": Color("#6BFF8E"),
		"highlight": Color("#E0FFE8"),
		"outline": Color("#0B4F1C"),
		"cat_flash": Color("#4DFF88"),
		"chime_pitch": 1.56,
		"particle_colors": [Color("#39FF14"), Color("#6BFF8E"), Color("#00F0FF"), Color("#D4FFE0")],
	},
	LinkStyle.KING: {
		"glow": Color("#F5C542"),
		"core": Color("#FFE066"),
		"highlight": Color("#FFF8D6"),
		"outline": Color("#6E4308"),
		"cat_flash": Color("#FFD23F"),
		"chime_pitch": 1.22,
		"particle_colors": [Color("#FFD23F"), Color("#F5C542"), Color("#FFF2A6"), Color("#FF9F1C")],
	},
	LinkStyle.BUG_CATCHER: {
		"glow": Color("#FFB84D"),
		"core": Color("#FFE082"),
		"highlight": Color("#FFF9E0"),
		"outline": Color("#6E3D08"),
		"cat_flash": Color("#FFB84D"),
		"chime_pitch": 1.46,
		"particle_colors": [Color("#FFB84D"), Color("#FFE082"), Color("#FFF3B0"), Color("#80ED99")],
	},
}

static func style_for_cat(cat: Cat) -> int:
	if cat == null:
		return LinkStyle.LOVE
	var eff = cat.get_effective_cat()
	if cat.ability_type == Cat.AbilityType.EXTRA_2 or eff.name == "King Cat":
		return LinkStyle.KING
	if cat.ability_type == Cat.AbilityType.SCORE_NEXT_CAT or cat.ability_type == Cat.AbilityType.SCORE_AND_RETURN or eff.name == "Bug Catcher":
		return LinkStyle.BUG_CATCHER
	if eff.name == "Alien Cat":
		return LinkStyle.ALIEN
	return LinkStyle.LOVE

static func get_style_config(s: int) -> Dictionary:
	return STYLE_DATA.get(s, STYLE_DATA[LinkStyle.LOVE])

func setup(p_from: Vector2, p_to: Vector2, p_style: int = LinkStyle.LOVE, p_travel: float = 0.35, p_hold: float = 0.75, p_fade: float = 0.35, p_curve_bias: float = 1.0) -> void:
	from_pos = p_from
	to_pos = p_to
	style = p_style
	travel_duration = maxf(0.02, p_travel)
	hold_duration = maxf(0.05, p_hold)
	fade_duration = maxf(0.05, p_fade)
	curve_bias = p_curve_bias
	z_index = 960
	_compute_control_point()

func _ready() -> void:
	z_index = 960
	_compute_control_point()
	queue_redraw()

func _compute_control_point() -> void:
	var mid = (from_pos + to_pos) * 0.5
	var delta = to_pos - from_pos
	var dist = delta.length()
	if absf(delta.x) < 64.0:
		# Stacked on the same tower column: arc gracefully into the open room on the right
		var arc_x = clampf(dist * 0.68, 96.0, 165.0) * curve_bias
		_ctrl_pos = mid + Vector2(arc_x, 0.0)
	else:
		# Spanning across tower columns: arch cleanly upward above intermediate cats
		var arc_y = -clampf(dist * 0.28, 60.0, 125.0) * curve_bias
		_ctrl_pos = mid + Vector2(0.0, arc_y)

func _bezier_point(t: float) -> Vector2:
	var u = 1.0 - t
	return u * u * from_pos + 2.0 * u * t * _ctrl_pos + t * t * to_pos

func _spawn_arrival_burst() -> void:
	var cfg = get_style_config(style)
	var colors: Array = cfg["particle_colors"]
	var count = 7
	for i in range(count):
		var angle = -PI * 0.96 + (PI * 0.92) * (float(i) / float(count - 1)) + randf_range(-0.15, 0.15)
		var speed = randf_range(88.0, 155.0)
		var life = randf_range(0.62, 0.92) * (0.65 if travel_duration < 0.2 else 1.0)
		_burst_particles.append({
			"pos": to_pos + Vector2(cos(angle), sin(angle)) * randf_range(18.0, 32.0),
			"vel": Vector2(cos(angle), sin(angle)) * speed + Vector2(0.0, -32.0),
			"age": 0.0,
			"life": maxf(0.18, life),
			"size": randf_range(9.0, 15.0),
			"rot": randf_range(-0.35, 0.35),
			"spin": randf_range(-2.2, 2.2),
			"sway_phase": randf_range(0.0, TAU),
			"color": colors[i % colors.size()],
		})
	_ring_age = 0.0

func _process(delta: float) -> void:
	_elapsed += delta

	if _elapsed < travel_duration:
		var raw_t = clampf(_elapsed / travel_duration, 0.0, 1.0)
		# Smooth ease-out cubic so the heart zips eagerly and cushions into the target
		_progress = 1.0 - pow(1.0 - raw_t, 3.0)
		_ribbon_alpha = 1.0
	else:
		_progress = 1.0
		if not _arrived_emitted:
			_arrived_emitted = true
			_spawn_arrival_burst()
			arrived.emit()
		var after_arrival = _elapsed - travel_duration
		if after_arrival < hold_duration:
			_ribbon_alpha = 1.0
		else:
			var fade_t = clampf((after_arrival - hold_duration) / fade_duration, 0.0, 1.0)
			_ribbon_alpha = 1.0 - fade_t

	if _ring_age >= 0.0:
		_ring_age += delta

	var alive_particles: Array[Dictionary] = []
	for p in _burst_particles:
		p["age"] += delta
		if p["age"] < p["life"]:
			var sway = sin(p["age"] * 7.5 + p["sway_phase"]) * 24.0
			p["pos"] += (p["vel"] + Vector2(sway, 0.0)) * delta
			p["vel"] *= pow(0.32, delta)
			p["vel"].y -= 26.0 * delta # gentle buoyant float upward
			p["rot"] += p["spin"] * delta
			alive_particles.append(p)
	_burst_particles = alive_particles

	queue_redraw()

	var total_ribbon_time = travel_duration + hold_duration + fade_duration
	if _elapsed >= total_ribbon_time and _burst_particles.is_empty():
		queue_free()

func _make_heart_points(center: Vector2, radius: float, rot: float = 0.0) -> PackedVector2Array:
	var pts = PackedVector2Array()
	var steps = 20
	var c = cos(rot)
	var s = sin(rot)
	for i in range(steps):
		var a = TAU * float(i) / float(steps)
		var sx = sin(a)
		var hx = (16.0 * sx * sx * sx) / 16.0
		var hy = -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) / 16.0
		var rx = (hx * c - hy * s) * radius
		var ry = (hx * s + hy * c) * radius
		pts.append(center + Vector2(rx, ry))
	return pts

func _draw_heart(center: Vector2, radius: float, fill: Color, outline: Color, alpha: float, rot: float = 0.0) -> void:
	if radius <= 1.0 or alpha <= 0.01:
		return
	var out_col = Color(outline.r, outline.g, outline.b, outline.a * alpha)
	var fill_col = Color(fill.r, fill.g, fill.b, fill.a * alpha)
	draw_colored_polygon(_make_heart_points(center, radius * 1.18, rot), out_col)
	draw_colored_polygon(_make_heart_points(center, radius, rot), fill_col)
	var glint_offset = Vector2(-radius * 0.34, -radius * 0.24).rotated(rot)
	draw_circle(center + glint_offset, maxf(1.5, radius * 0.22), Color(1.0, 0.97, 0.98, 0.85 * alpha))

func _draw_star(center: Vector2, outer_r: float, fill: Color, outline: Color, alpha: float, rot: float = 0.0) -> void:
	if outer_r <= 1.0 or alpha <= 0.01:
		return
	var inner_r = outer_r * 0.42
	var pts_out = PackedVector2Array()
	var pts_in = PackedVector2Array()
	for i in range(8):
		var a = rot + (PI * 0.25) * float(i)
		var r_base = outer_r if (i % 2 == 0) else inner_r
		pts_out.append(center + Vector2(cos(a), sin(a)) * (r_base * 1.22))
		pts_in.append(center + Vector2(cos(a), sin(a)) * r_base)
	draw_colored_polygon(pts_out, Color(outline.r, outline.g, outline.b, outline.a * alpha))
	draw_colored_polygon(pts_in, Color(fill.r, fill.g, fill.b, fill.a * alpha))
	draw_circle(center, outer_r * 0.28, Color(1.0, 1.0, 1.0, 0.85 * alpha))

func _draw_crown(center: Vector2, radius: float, fill: Color, outline: Color, alpha: float, rot: float = 0.0) -> void:
	if radius <= 1.0 or alpha <= 0.01:
		return
	var raw = [
		Vector2(-1.0, 0.55),
		Vector2(-1.12, -0.52),
		Vector2(-0.48, 0.0),
		Vector2(0.0, -0.82),
		Vector2(0.48, 0.0),
		Vector2(1.12, -0.52),
		Vector2(1.0, 0.55),
	]
	var pts_out = PackedVector2Array()
	var pts_in = PackedVector2Array()
	for v in raw:
		pts_out.append(center + (v * (radius * 1.18)).rotated(rot))
		pts_in.append(center + (v * radius).rotated(rot))
	draw_colored_polygon(pts_out, Color(outline.r, outline.g, outline.b, outline.a * alpha))
	draw_colored_polygon(pts_in, Color(fill.r, fill.g, fill.b, fill.a * alpha))
	draw_circle(center + Vector2(0.0, radius * 0.16).rotated(rot), maxf(2.0, radius * 0.2), Color(0.92, 0.18, 0.26, alpha))

func _draw_firefly(center: Vector2, radius: float, fill: Color, outline: Color, alpha: float, rot: float = 0.0) -> void:
	if radius <= 1.0 or alpha <= 0.01:
		return
	draw_circle(center, radius * 1.45, Color(fill.r, fill.g, fill.b, 0.34 * alpha))
	draw_circle(center, radius * 0.95, Color(outline.r, outline.g, outline.b, 0.75 * alpha))
	draw_circle(center, radius * 0.76, Color(fill.r, fill.g, fill.b, alpha))
	draw_circle(center + Vector2(-radius * 0.18, -radius * 0.18).rotated(rot), radius * 0.34, Color(1.0, 1.0, 0.95, 0.92 * alpha))

func _draw_emblem(center: Vector2, radius: float, fill: Color, outline: Color, alpha: float, rot: float = 0.0) -> void:
	match style:
		LinkStyle.LOVE:
			_draw_heart(center, radius, fill, outline, alpha, rot)
		LinkStyle.ALIEN:
			_draw_star(center, radius, fill, outline, alpha, rot)
		LinkStyle.KING:
			_draw_crown(center, radius, fill, outline, alpha, rot)
		LinkStyle.BUG_CATCHER:
			_draw_firefly(center, radius, fill, outline, alpha, rot)

func _draw() -> void:
	var cfg = get_style_config(style)
	var glow: Color = cfg["glow"]
	var core: Color = cfg["core"]
	var hl: Color = cfg["highlight"]
	var outline: Color = cfg["outline"]

	# 1. Curved glowing ribbon
	if _ribbon_alpha > 0.01 and _progress > 0.01:
		var pulse = 0.86 + 0.14 * sin(_elapsed * 10.0)
		var segments = 24
		var pts = PackedVector2Array()
		for i in range(segments + 1):
			var t = _progress * (float(i) / float(segments))
			pts.append(_bezier_point(t))

		draw_polyline(pts, Color(glow.r, glow.g, glow.b, 0.36 * pulse * _ribbon_alpha), 18.0, true)
		draw_polyline(pts, Color(core.r, core.g, core.b, 0.95 * _ribbon_alpha), 8.5, true)
		draw_polyline(pts, Color(hl.r, hl.g, hl.b, 0.82 * _ribbon_alpha), 3.0, true)

		# Subtle origin glow dot
		draw_circle(from_pos, 11.0 * pulse, Color(glow.r, glow.g, glow.b, 0.48 * _ribbon_alpha))
		draw_circle(from_pos, 5.5, Color(hl.r, hl.g, hl.b, 0.92 * _ribbon_alpha))

		# Theme-specific accent beads / rings along the drawn curve
		if style == LinkStyle.ALIEN:
			for k in range(3):
				var ring_t = fmod(_elapsed * 1.8 + float(k) * 0.33, 1.0) * _progress
				var rp = _bezier_point(ring_t)
				draw_arc(rp, 12.0 + 3.0 * pulse, 0.0, TAU, 16, Color(hl.r, hl.g, hl.b, 0.72 * _ribbon_alpha), 2.5, true)
		elif style == LinkStyle.LOVE:
			for k in range(1, 4):
				var dot_t = float(k) * 0.25
				if dot_t < _progress - 0.06:
					var dp = _bezier_point(dot_t)
					draw_circle(dp, 4.5, Color(hl.r, hl.g, hl.b, 0.85 * _ribbon_alpha))
		else:
			for k in range(1, 4):
				var spark_t = fmod(_elapsed * 1.1 + float(k) * 0.28, 1.0) * _progress
				var sp = _bezier_point(spark_t)
				draw_circle(sp, 4.0 * pulse, Color(hl.r, hl.g, hl.b, 0.85 * _ribbon_alpha))

		# Zipping head emblem while traveling, then gentle pulsing emblem at curve apex during hold
		if _progress < 1.0:
			var head_pos = _bezier_point(_progress)
			var prev_pos = _bezier_point(maxf(0.0, _progress - 0.04))
			var tilt = clampf((head_pos - prev_pos).angle() * 0.15, -0.35, 0.35)
			_draw_emblem(head_pos, 18.0, core, outline, _ribbon_alpha, tilt)
		else:
			var apex = _bezier_point(0.5)
			var beat = 1.0 + 0.14 * sin(_elapsed * 11.0)
			_draw_emblem(apex, 15.0 * beat, core, outline, _ribbon_alpha, 0.0)

	# 2. Arrival ripple ring around target cat
	if _ring_age >= 0.0 and _ring_age < _ring_duration:
		var rt = _ring_age / _ring_duration
		var radius = lerpf(24.0, 88.0, 1.0 - pow(1.0 - rt, 2.0))
		var r_alpha = (1.0 - rt) * 0.82
		draw_arc(to_pos, radius, 0.0, TAU, 28, Color(glow.r, glow.g, glow.b, r_alpha), 5.0 * (1.0 - rt * 0.5), true)
		draw_arc(to_pos, radius * 0.84, 0.0, TAU, 28, Color(hl.r, hl.g, hl.b, r_alpha * 0.7), 2.5, true)

	# 3. Floating arrival burst particles (mini hearts / stars / sparkles)
	for p in _burst_particles:
		var life_t = clampf(p["age"] / p["life"], 0.0, 1.0)
		var p_alpha = 1.0 - pow(life_t, 1.8)
		var pop_scale = 1.0 + 0.22 * sin(minf(life_t * 4.0, 1.0) * PI)
		var sz = p["size"] * pop_scale * (1.0 - 0.25 * life_t)
		var p_col: Color = p["color"]
		if style == LinkStyle.KING:
			_draw_star(p["pos"], sz * 0.85, p_col, outline, p_alpha, p["rot"])
		else:
			_draw_emblem(p["pos"], sz, p_col, outline, p_alpha, p["rot"])
