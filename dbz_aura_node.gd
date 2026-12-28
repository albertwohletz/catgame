extends Node2D
class_name DbzAuraNode

# Procedural persistent DBZ golden Super Saiyan aura with 6 distinct stages:
#   Stage 0 (0-3 Pop):   Dormant (hidden)
#   Stage 1 (4-6 Pop):   Warming Up (soft pulsing golden rim glow + gentle rising golden Ki motes)
#   Stage 2 (7-9 Pop):   Super Saiyan (organic rising flickering golden flame plumes + rising sparks)
#   Stage 3 (10-12 Pop): Ascended (multi-layer blazing flames + floating shelf pebbles + crackling blue-white lightning)
#   Stage 4 (13-17 Pop): Over 9000! (intense gold-white core bloom + subtle radiant spillover + fast lightning + swirling pebbles/streaks)
#   Stage 5 (18+ Pop):   Supernova (blazing core + luminous golden sun-halo, soft rotating rays & pulsing shockwave rings + peak lightning)

static var _soft_glow_tex: ImageTexture = null
static var _flame_wisp_tex: ImageTexture = null
static var _ray_beam_tex: ImageTexture = null

var layer_mode: String = "back" # "back" (behind sprite) or "front" (lightning/pebbles/sparks in front of lower body, below UI pills)
var stage: int = 0
var popularity: int = 0
var compact_mode: bool = false

var _time: float = 0.0
var _motes: Array[Dictionary] = []
var _pebbles: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _shockwaves: Array[Dictionary] = []
var _bolt_cooldown: float = 0.15
var _shockwave_cooldown: float = 0.25

static func _ensure_textures() -> void:
	if _soft_glow_tex == null:
		var sz := 96
		var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
		var half := float(sz - 1) * 0.5
		for y in range(sz):
			for x in range(sz):
				var dx := (float(x) - half) / half
				var dy := (float(y) - half) / half
				var r := sqrt(dx * dx + dy * dy)
				var a := 0.0
				if r < 1.0:
					a = pow(1.0 - r, 2.35)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
		_soft_glow_tex = ImageTexture.create_from_image(img)

	if _flame_wisp_tex == null:
		var w := 64
		var h := 128
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			# ny = 0 at top tip, 1 at bottom base
			var ny := float(y) / float(h - 1)
			# Teardrop flame silhouette: sharp wispy tip at top, full body at ~68%, softly rounded base
			var env_w := sin(clampf(ny, 0.0, 1.0) * PI) * pow(maxf(0.001, ny), 0.35)
			env_w = clampf(env_w * 1.18, 0.02, 1.0)
			# Gentle S-curve spine for organic licking flame look
			var spine_x := sin(ny * PI * 2.2) * 0.12 * (1.0 - ny)
			var v_fade := smoothstep(0.0, 0.22, ny) * smoothstep(1.0, 0.78, ny)
			for x in range(w):
				var nx := (float(x) / float(w - 1)) * 2.0 - 1.0 - spine_x
				var d := absf(nx) / env_w
				var a := 0.0
				if d < 1.0:
					a = pow(1.0 - d * d, 1.85) * v_fade
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
		_flame_wisp_tex = ImageTexture.create_from_image(img)

	if _ray_beam_tex == null:
		var w := 32
		var h := 128
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in range(h):
			# ny = 0 at outer tip, 1 at center origin
			var ny := float(y) / float(h - 1)
			var half_w := lerpf(0.95, 0.20, ny)
			var v_a := smoothstep(0.0, 0.45, ny) * smoothstep(1.0, 0.85, ny)
			for x in range(w):
				var nx := absf((float(x) / float(w - 1)) * 2.0 - 1.0)
				var a := 0.0
				if nx < half_w:
					a = pow(1.0 - nx / half_w, 1.8) * v_a
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
		_ray_beam_tex = ImageTexture.create_from_image(img)

func configure(p_stage: int, p_popularity: int, p_compact: bool = false) -> void:
	_ensure_textures()
	var prev_stage := stage
	stage = clampi(p_stage, 0, 5)
	popularity = maxi(0, p_popularity)
	compact_mode = p_compact
	visible = stage > 0
	set_process(stage > 0)
	if stage <= 0:
		_motes.clear()
		_pebbles.clear()
		_bolts.clear()
		_shockwaves.clear()
		queue_redraw()
		return
	if prev_stage != stage or _motes.is_empty():
		_seed_ambient_particles()
	if layer_mode == "back" and stage >= 5 and _shockwaves.is_empty():
		_spawn_shockwave(0.32)
	if layer_mode == "front" and stage >= 3 and _bolts.is_empty():
		_spawn_lightning_bolt()
	queue_redraw()

func _ready() -> void:
	_ensure_textures()
	_time = randf() * TAU * 3.0
	set_process(stage > 0)

func _scale_factor() -> float:
	var base := 0.72 if compact_mode else 1.0
	if stage == 4:
		var extra := clampf(float(popularity - 13) * 0.015, 0.0, 0.06)
		return base * (1.16 + extra)
	if stage >= 5:
		var extra := clampf(float(popularity - 18) * 0.012, 0.0, 0.08)
		return base * (1.22 + extra)
	return base

func _seed_ambient_particles() -> void:
	_motes.clear()
	_pebbles.clear()
	var sc := _scale_factor()
	if layer_mode == "back":
		var mote_target: int = 0
		match stage:
			1: mote_target = 6
			2: mote_target = 10
			3: mote_target = 14
			4: mote_target = 20
			5: mote_target = 24
		for _i in range(mote_target):
			_motes.append(_make_mote(true, sc))
	else:
		var front_motes: int = 0
		match stage:
			1: front_motes = 2
			2: front_motes = 4
			3: front_motes = 6
			4: front_motes = 9
			5: front_motes = 11
		for _i in range(front_motes):
			_motes.append(_make_mote(true, sc))

		var pebble_target: int = 0
		match stage:
			3: pebble_target = 5
			4: pebble_target = 7
			5: pebble_target = 9
		for _i in range(pebble_target):
			_pebbles.append(_make_pebble(true, sc))

func _make_mote(random_age: bool, sc: float) -> Dictionary:
	var spread_x := (38.0 + float(stage) * 5.5) * sc
	var is_streak := stage >= 4 and randf() < (0.48 if stage == 4 else 0.62)
	var life := randf_range(0.50, 0.95) if is_streak else randf_range(0.85, 1.55)
	var age := randf_range(0.0, life) if random_age else 0.0
	var vy := -randf_range(75.0, 138.0) * sc if is_streak else -randf_range(26.0, 58.0) * sc
	var x0 := randf_range(-spread_x, spread_x)
	var y0 := randf_range(22.0, 48.0) * sc
	var col := Color("#FFFBEB") if (stage >= 4 and randf() < 0.42) else (Color("#FEF08A") if randf() < 0.55 else Color("#F5B816"))
	return {
		"x": x0,
		"y": y0 + vy * age,
		"vx": randf_range(-9.0, 9.0),
		"vy": vy,
		"age": age,
		"life": life,
		"size": randf_range(2.2, 4.2) * (1.12 if stage >= 4 else 1.0),
		"streak": is_streak,
		"streak_len": randf_range(11.0, 22.0) * sc,
		"phase": randf() * TAU,
		"color": col,
	}

func _make_pebble(random_age: bool, sc: float) -> Dictionary:
	# Floating shelf debris rising gently along left/right flanks so cat face stays crystal clear
	var side := -1.0 if randf() < 0.5 else 1.0
	var x_mag := randf_range(34.0, 56.0 + float(stage - 3) * 6.0) * sc
	var life := randf_range(1.25, 2.2)
	var age := randf_range(0.0, life) if random_age else 0.0
	var vy := -randf_range(18.0, 38.0) * sc
	var y0 := randf_range(34.0, 54.0) * sc
	var shade := randf()
	var col := Color("#8B6342") if shade < 0.45 else (Color("#5E412C") if shade < 0.8 else Color("#B3885E"))
	return {
		"x": side * x_mag,
		"y": y0 + vy * age,
		"vy": vy,
		"age": age,
		"life": life,
		"rx": randf_range(3.2, 5.4),
		"ry": randf_range(2.2, 3.8),
		"rot": randf_range(0.0, TAU),
		"spin": randf_range(-2.6, 2.6),
		"sway_phase": randf() * TAU,
		"color": col,
	}

func _spawn_lightning_bolt() -> void:
	var sc := _scale_factor()
	var radius := (44.0 + float(stage - 3) * 7.5) * sc
	var start_ang := randf_range(-PI * 0.92, PI * 0.92)
	var arc_span := randf_range(0.60, 1.25) * (-1.0 if randf() < 0.5 else 1.0)
	var segs := 4 if stage >= 4 else 3
	var pts := PackedVector2Array()
	for i in range(segs + 1):
		var frac := float(i) / float(segs)
		var ang := start_ang + arc_span * frac
		var r := radius * randf_range(0.80, 1.15)
		var pt := Vector2(cos(ang) * r * 0.95, sin(ang) * r * 1.02 - 4.0)
		if i > 0 and i < segs:
			pt += Vector2(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0)) * sc
		pts.append(pt)
	_bolts.append({
		"pts": pts,
		"age": 0.0,
		"life": randf_range(0.10, 0.17),
		"width": 3.2 if stage >= 5 else (2.7 if stage == 4 else 2.2),
	})

func _spawn_shockwave(initial_age: float = 0.0) -> void:
	_shockwaves.append({
		"age": initial_age,
		"life": 1.35,
	})

func _process(delta: float) -> void:
	if stage <= 0:
		set_process(false)
		return
	_time += delta
	var sc := _scale_factor()

	for i in range(_motes.size()):
		var m := _motes[i]
		m["age"] = float(m["age"]) + delta
		if float(m["age"]) >= float(m["life"]):
			_motes[i] = _make_mote(false, sc)
		else:
			m["y"] = float(m["y"]) + float(m["vy"]) * delta
			m["x"] = float(m["x"]) + (float(m["vx"]) + sin(_time * 4.5 + float(m["phase"])) * 9.0) * delta

	for i in range(_pebbles.size()):
		var p := _pebbles[i]
		p["age"] = float(p["age"]) + delta
		if float(p["age"]) >= float(p["life"]):
			_pebbles[i] = _make_pebble(false, sc)
		else:
			p["y"] = float(p["y"]) + float(p["vy"]) * delta
			p["x"] = float(p["x"]) + sin(_time * 3.2 + float(p["sway_phase"])) * 6.0 * delta
			p["rot"] = float(p["rot"]) + float(p["spin"]) * delta

	if layer_mode == "front" and stage >= 3:
		_bolt_cooldown -= delta
		if _bolt_cooldown <= 0.0:
			_spawn_lightning_bolt()
			if stage >= 5 and randf() < 0.55:
				_spawn_lightning_bolt()
			match stage:
				3: _bolt_cooldown = randf_range(0.28, 0.52)
				4: _bolt_cooldown = randf_range(0.14, 0.28)
				_: _bolt_cooldown = randf_range(0.08, 0.16)
		for i in range(_bolts.size() - 1, -1, -1):
			_bolts[i]["age"] = float(_bolts[i]["age"]) + delta
			if float(_bolts[i]["age"]) >= float(_bolts[i]["life"]):
				_bolts.remove_at(i)

	if layer_mode == "back" and stage >= 5:
		_shockwave_cooldown -= delta
		if _shockwave_cooldown <= 0.0:
			_spawn_shockwave(0.0)
			_shockwave_cooldown = 1.25
		for i in range(_shockwaves.size() - 1, -1, -1):
			_shockwaves[i]["age"] = float(_shockwaves[i]["age"]) + delta
			if float(_shockwaves[i]["age"]) >= float(_shockwaves[i]["life"]):
				_shockwaves.remove_at(i)

	queue_redraw()

func _draw_soft_glow(center: Vector2, rx: float, ry: float, col: Color) -> void:
	if _soft_glow_tex == null or col.a <= 0.004:
		return
	draw_texture_rect(_soft_glow_tex, Rect2(center.x - rx, center.y - ry, rx * 2.0, ry * 2.0), false, col)

func _draw_flame_wisp(base_pos: Vector2, w: float, h: float, tilt: float, col: Color) -> void:
	if _flame_wisp_tex == null or col.a <= 0.004:
		return
	draw_set_transform(base_pos, tilt, Vector2.ONE)
	draw_texture_rect(_flame_wisp_tex, Rect2(-w * 0.5, -h, w, h), false, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_back_layer() -> void:
	var sc := _scale_factor()
	var pulse := 0.5 + 0.5 * sin(_time * (3.0 + float(stage) * 1.15))

	# Stage 5 Supernova: soft rotating golden solar rays + luminous halo ring + pulsing shockwave rings
	if stage >= 5:
		var ray_scale := 0.76 if compact_mode else 1.0
		var ray_len := 88.0 * sc * ray_scale
		var ray_w := 26.0 * sc * ray_scale
		var ray_count := 10
		var rot_base := _time * 0.42
		for i in range(ray_count):
			var ang := rot_base + TAU * float(i) / float(ray_count)
			var len_mod := ray_len * (0.92 + 0.14 * sin(_time * 3.8 + float(i) * 1.5))
			draw_set_transform(Vector2(0.0, -4.0), ang, Vector2.ONE)
			draw_texture_rect(_ray_beam_tex, Rect2(-ray_w * 0.5, -len_mod, ray_w, len_mod), false, Color("#FEF08A", 0.24 + 0.10 * pulse))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Luminous Supernova sun-halo ring
		draw_arc(Vector2(0.0, -4.0), 62.0 * sc * ray_scale, 0.0, TAU, 40, Color("#F59E0B", 0.28 + 0.12 * pulse), 6.0, true)
		draw_arc(Vector2(0.0, -4.0), 62.0 * sc * ray_scale, 0.0, TAU, 40, Color("#FFFBEB", 0.46 + 0.18 * pulse), 2.2, true)
		for sw in _shockwaves:
			var t := clampf(float(sw["age"]) / maxf(0.05, float(sw["life"])), 0.0, 1.0)
			var sw_r := (36.0 + t * 52.0) * sc * ray_scale
			var sw_a := (1.0 - t) * (1.0 - t) * 0.72
			draw_arc(Vector2(0.0, -4.0), sw_r, 0.0, TAU, 40, Color("#FDE047", sw_a), 4.5 * (1.0 - t) + 1.4, true)
			draw_arc(Vector2(0.0, -4.0), sw_r * 0.96, 0.0, TAU, 40, Color("#FFFBEB", sw_a * 0.85), 1.8, true)

	# Smooth multi-stop golden atmospheric bloom (Stages 1-5) — soft feathered edges, zero harsh lines!
	var outer_rx: float = (56.0 + float(stage) * 7.5) * sc * (0.96 + 0.07 * pulse)
	var outer_ry: float = (62.0 + float(stage) * 8.5) * sc * (0.96 + 0.07 * pulse)
	var amber_a: float = clampf(0.24 + float(stage) * 0.09 + 0.06 * pulse, 0.0, 0.76)
	var gold_a: float = clampf(0.20 + float(stage) * 0.10 + 0.07 * pulse, 0.0, 0.82)
	var core_a: float = clampf(0.10 + float(stage) * 0.11 + 0.06 * pulse, 0.0, 0.78)

	# Warm amber outer radiance (reads vividly even on bright cream/sage backgrounds!)
	_draw_soft_glow(Vector2(0.0, -4.0), outer_rx * 1.15, outer_ry * 1.15, Color("#E58E00", amber_a * 0.65))
	# Rich Super Saiyan gold mid bloom
	_draw_soft_glow(Vector2(0.0, -6.0), outer_rx * 0.88, outer_ry * 0.92, Color("#FACC15", gold_a))
	# Hot lemon-white core right behind the cat
	_draw_soft_glow(Vector2(0.0, -5.0), outer_rx * 0.58, outer_ry * 0.64, Color("#FFFBEB", core_a))

	# Shelf ground glow pool beneath levitating DBZ Cat (Stages 3-5)
	if stage >= 3:
		var pool_rx := (42.0 + float(stage - 3) * 8.0) * sc * (0.95 + 0.08 * pulse)
		var pool_ry := (14.0 + float(stage - 3) * 2.5) * sc
		_draw_soft_glow(Vector2(0.0, 50.0 * sc), pool_rx, pool_ry, Color("#F59E0B", 0.36 + float(stage - 3) * 0.10))
		_draw_soft_glow(Vector2(0.0, 50.0 * sc), pool_rx * 0.65, pool_ry * 0.65, Color("#FEF08A", 0.45 + float(stage - 3) * 0.10))

	# Organic upward-licking Super Saiyan Ki flame plumes (Stages 2-5)
	if stage >= 2:
		var plume_count := 5 + stage * 2 # Stage 2: 9, Stage 3: 11, Stage 4: 13, Stage 5: 15
		var base_span_x := (36.0 + float(stage - 2) * 5.0) * sc
		var base_h := (98.0 + float(stage - 2) * 14.0) * sc
		var base_w := (34.0 + float(stage - 2) * 4.5) * sc
		var spd := 6.5 + float(stage) * 1.5

		# Pass 1: Outer warm amber-gold flames
		for i in range(plume_count):
			var frac := (float(i) / float(plume_count - 1)) * 2.0 - 1.0 # -1 .. +1
			var arch := 1.0 - frac * frac * 0.36 # taller in center, hugging shoulders on sides
			var wave := sin(_time * spd + float(i) * 1.73)
			var wave2 := cos(_time * (spd * 1.41) - float(i) * 1.17)
			var px := frac * base_span_x + wave * 3.5 * sc
			var py := (48.0 - (1.0 - absf(frac)) * 4.0) * sc
			var h := base_h * arch * (0.90 + 0.15 * wave + 0.07 * wave2)
			var w := base_w * (0.88 + 0.14 * wave2)
			var tilt := frac * 0.22 + wave * 0.06
			var flame_a := (0.34 + float(stage - 2) * 0.07) * (0.85 + 0.15 * wave)
			_draw_flame_wisp(Vector2(px, py), w * 1.18, h * 1.08, tilt, Color("#F59E0B", flame_a * 0.85))
			_draw_flame_wisp(Vector2(px, py), w * 0.84, h * 0.94, tilt * 0.85, Color("#FDE047", flame_a))
			if stage >= 3:
				_draw_flame_wisp(Vector2(px * 0.72, py - 2.0 * sc), w * 0.52, h * 0.76, tilt * 0.65, Color("#FFFBEB", flame_a * (0.72 if stage >= 4 else 0.48)))

	_draw_motes()

func _draw_front_layer() -> void:
	# Floating shelf pebbles (Stages 3-5)
	for p in _pebbles:
		var t := clampf(float(p["age"]) / maxf(0.05, float(p["life"])), 0.0, 1.0)
		var alpha := sin(t * PI) * 0.94
		var center := Vector2(float(p["x"]), float(p["y"]))
		var rx := float(p["rx"])
		var ry := float(p["ry"])
		var rot := float(p["rot"])
		var ca := cos(rot)
		var sa := sin(rot)
		var local_pts := [
			Vector2(-rx, -ry * 0.2),
			Vector2(-rx * 0.2, -ry),
			Vector2(rx * 0.95, -ry * 0.35),
			Vector2(rx * 0.6, ry * 0.9),
			Vector2(-rx * 0.65, ry * 0.75),
		]
		var poly := PackedVector2Array()
		for lp in local_pts:
			poly.append(center + Vector2(lp.x * ca - lp.y * sa, lp.x * sa + lp.y * ca))
		var base_c: Color = p["color"]
		draw_colored_polygon(poly, Color(base_c.r, base_c.g, base_c.b, alpha))
		draw_polyline(poly, Color("#FDE047", alpha * 0.75), 1.4, true)

	_draw_motes()

	# Crackling procedural blue-white Ki lightning arcs (Stages 3-5)
	for b in _bolts:
		var t := clampf(float(b["age"]) / maxf(0.02, float(b["life"])), 0.0, 1.0)
		var alpha := 1.0 - t * 0.65
		var pts: PackedVector2Array = b["pts"]
		var w := float(b["width"])
		draw_polyline(pts, Color("#38BDF8", alpha * 0.65), w * 2.2, true)
		draw_polyline(pts, Color("#BAE6FD", alpha * 0.96), w, true)
		draw_polyline(pts, Color("#FFFFFF", alpha), maxf(1.2, w * 0.48), true)

func _draw_motes() -> void:
	for m in _motes:
		var t := clampf(float(m["age"]) / maxf(0.05, float(m["life"])), 0.0, 1.0)
		var alpha := sin(t * PI) * (0.92 if layer_mode == "back" else 0.80)
		var col: Color = m["color"]
		var pos := Vector2(float(m["x"]), float(m["y"]))
		if bool(m["streak"]):
			var slen := float(m["streak_len"]) * (0.65 + 0.5 * (1.0 - t))
			draw_line(pos, pos + Vector2(0.0, slen), Color(col.r, col.g, col.b, alpha * 0.88), 2.3, true)
			draw_line(pos, pos + Vector2(0.0, slen * 0.55), Color(1.0, 1.0, 1.0, alpha * 0.80), 1.1, true)
		else:
			var r := float(m["size"]) * (0.75 + 0.45 * (1.0 - t))
			_draw_soft_glow(pos, r * 2.2, r * 2.2, Color(col.r, col.g, col.b, alpha * 0.45))
			draw_circle(pos, r, Color(col.r, col.g, col.b, alpha))

func _draw() -> void:
	if stage <= 0:
		return
	if layer_mode == "back":
		_draw_back_layer()
	else:
		_draw_front_layer()
