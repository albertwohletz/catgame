extends Node2D

const SuperSaiyanScript = preload("res://cats/super_saiyan_cat.gd")
const DbzAuraNodeScript = preload("res://dbz_aura_node.gd")

enum PassiveKind {
	QUANTUM_REVEAL,
	DBZ_AURA,
	SYNERGY_RAVE,
	SYNERGY_DJ,
	SYNERGY_CATJAM,
	SYNERGY_POPCORN,
	SYNERGY_CLOWN,
	SYNERGY_STRETCH,
}

var kind: int = PassiveKind.QUANTUM_REVEAL
var origin_pos: Vector2 = Vector2.ZERO
var duration: float = 0.72
var quantum_alive: bool = true
var power_level: int = 1
var dbz_breakthrough: bool = false
var dbz_stage: int = 0

var _elapsed: float = 0.0
var _particles: Array[Dictionary] = []
var _bolts: Array[PackedVector2Array] = []
var _q_label: Label = null

static func create_quantum_reveal(p_pos: Vector2, p_alive: bool, p_duration: float = 0.72) -> Node2D:
	var fx = new()
	fx.kind = PassiveKind.QUANTUM_REVEAL
	fx.origin_pos = p_pos
	fx.quantum_alive = p_alive
	fx.duration = maxf(0.20, p_duration)
	fx.z_index = 966
	fx.add_to_group("cat_passive_effects")
	return fx

static func create_dbz_aura(p_pos: Vector2, p_power: int = 1, p_duration: float = 0.68, p_breakthrough: bool = false, p_stage: int = -1) -> Node2D:
	var fx = new()
	fx.kind = PassiveKind.DBZ_AURA
	fx.origin_pos = p_pos
	fx.power_level = maxi(1, p_power)
	fx.dbz_breakthrough = p_breakthrough
	fx.dbz_stage = p_stage if p_stage >= 0 else SuperSaiyanScript.get_stage_for_popularity(fx.power_level)
	fx.duration = maxf(0.20, p_duration)
	fx.z_index = 964
	fx.add_to_group("cat_passive_effects")
	return fx

static func create_synergy(p_kind: int, p_pos: Vector2, p_duration: float = 0.75) -> Node2D:
	var fx = new()
	fx.kind = p_kind
	fx.origin_pos = p_pos
	fx.duration = maxf(0.20, p_duration)
	fx.z_index = 962
	fx.add_to_group("cat_passive_effects")
	return fx

func _ready() -> void:
	match kind:
		PassiveKind.QUANTUM_REVEAL:
			_setup_quantum()
		PassiveKind.DBZ_AURA:
			_setup_dbz()
		PassiveKind.SYNERGY_RAVE:
			_setup_rave()
		PassiveKind.SYNERGY_DJ:
			_setup_dj()
		PassiveKind.SYNERGY_CATJAM:
			_setup_catjam()
		PassiveKind.SYNERGY_POPCORN:
			_setup_popcorn()
		PassiveKind.SYNERGY_CLOWN:
			_setup_clown()
		PassiveKind.SYNERGY_STRETCH:
			_setup_stretch()
	queue_redraw()

func _setup_quantum() -> void:
	_q_label = Label.new()
	_q_label.text = "?"
	_q_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_q_label.size = Vector2(72, 48)
	_q_label.position = origin_pos - Vector2(36, 76)
	_q_label.z_index = 15
	_q_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_q_label.add_theme_font_size_override("font_size", 38)
	_q_label.add_theme_color_override("font_color", Color("#67E8F9"))
	_q_label.add_theme_color_override("font_outline_color", Color("#1E1B4B"))
	_q_label.add_theme_constant_override("outline_size", 7)
	add_child(_q_label)

	var cols = [Color("#F5C542"), Color("#FEF08A"), Color("#FFFFFF")] if quantum_alive else [Color("#2ECC71"), Color("#EF4444"), Color("#A7F3D0")]
	for i in range(10):
		var a = TAU * float(i) / 10.0 + randf_range(-0.2, 0.2)
		var spd = randf_range(55.0, 140.0)
		_particles.append({
			"shape": "star" if quantum_alive else "puff",
			"delay": duration * 0.36,
			"pos": origin_pos + Vector2(cos(a), sin(a)) * 12.0,
			"vel": Vector2(cos(a), sin(a)) * spd + Vector2(0, -20.0),
			"age": 0.0,
			"life": duration * 0.62,
			"size": randf_range(9.0, 15.0),
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-5.0, 5.0),
			"color": cols[i % cols.size()],
		})

func _setup_dbz() -> void:
	var spark_count = (16 + dbz_stage * 3) if dbz_breakthrough else mini(16, 6 + dbz_stage * 2)
	var cols = [Color("#F5C542"), Color("#FEF08A"), Color("#FDE047"), Color("#FFFFFF")]
	for i in range(spark_count):
		if dbz_breakthrough:
			var a := TAU * float(i) / float(spark_count) + randf_range(-0.18, 0.18)
			var spd := randf_range(95.0, 215.0 + float(dbz_stage) * 18.0)
			_particles.append({
				"shape": "spark",
				"delay": randf_range(0.0, duration * 0.12),
				"pos": origin_pos + Vector2(cos(a), sin(a)) * 18.0,
				"vel": Vector2(cos(a) * spd, sin(a) * spd - 36.0),
				"age": 0.0,
				"life": randf_range(0.42, 0.72),
				"size": randf_range(10.0, 18.0),
				"rot": a,
				"spin": 0.0,
				"color": cols[i % cols.size()],
			})
		else:
			_particles.append({
				"shape": "spark",
				"delay": randf_range(0.0, duration * 0.25),
				"pos": origin_pos + Vector2(randf_range(-42.0, 42.0), randf_range(10.0, 48.0)),
				"vel": Vector2(randf_range(-24.0, 24.0), randf_range(-175.0, -95.0)),
				"age": 0.0,
				"life": randf_range(0.28, 0.50),
				"size": randf_range(7.0, 13.0),
				"rot": -PI * 0.5,
				"spin": 0.0,
				"color": cols[i % cols.size()],
			})

	# Breakthrough bolts radiating outward when hitting Super Saiyan (Stage 2+) or higher
	if dbz_breakthrough and dbz_stage >= 2:
		var bolt_count := mini(6, 2 + dbz_stage)
		for b_i in range(bolt_count):
			var base_a := TAU * float(b_i) / float(bolt_count) + randf_range(-0.22, 0.22)
			var pts := PackedVector2Array()
			for s in range(5):
				var frac := float(s) / 4.0
				var r := 22.0 + frac * (76.0 + float(dbz_stage) * 10.0)
				var jitter := Vector2(randf_range(-11.0, 11.0), randf_range(-11.0, 11.0)) if (s > 0 and s < 4) else Vector2.ZERO
				pts.append(origin_pos + Vector2(cos(base_a), sin(base_a)) * r + jitter)
			_bolts.append(pts)

func _setup_rave() -> void:
	var cols = [Color("#F43F5E"), Color("#22D3EE"), Color("#E879F9"), Color("#FDE047")]
	for i in range(8):
		var a = TAU * float(i) / 8.0 + 0.3
		_particles.append({
			"shape": "spark",
			"delay": 0.0,
			"pos": origin_pos + Vector2(cos(a), sin(a)) * 16.0,
			"vel": Vector2(cos(a), sin(a)) * randf_range(65.0, 130.0),
			"age": 0.0,
			"life": duration * 0.85,
			"size": randf_range(8.0, 13.0),
			"rot": a,
			"spin": 2.0,
			"color": cols[i % cols.size()],
		})

func _setup_dj() -> void:
	var cols = [Color("#2ECC71"), Color("#E879F9"), Color("#6EE7B7")]
	for i in range(6):
		_particles.append({
			"shape": "note",
			"delay": float(i) * 0.05,
			"pos": origin_pos + Vector2(randf_range(-42.0, 42.0), randf_range(-24.0, 10.0)),
			"vel": Vector2(randf_range(-18.0, 18.0), randf_range(-65.0, -35.0)),
			"age": 0.0,
			"life": duration * 0.78,
			"size": randf_range(0.85, 1.15),
			"rot": 0.0,
			"spin": 0.0,
			"color": cols[i % cols.size()],
		})

func _setup_catjam() -> void:
	var cols = [Color("#22D3EE"), Color("#F5C542"), Color("#67E8F9")]
	for i in range(5):
		var side = -1.0 if i % 2 == 0 else 1.0
		_particles.append({
			"shape": "note",
			"delay": float(i) * 0.06,
			"pos": origin_pos + Vector2(side * randf_range(20.0, 44.0), randf_range(-34.0, 6.0)),
			"vel": Vector2(side * randf_range(12.0, 28.0), randf_range(-78.0, -48.0)),
			"age": 0.0,
			"life": duration * 0.80,
			"size": randf_range(0.95, 1.25),
			"rot": 0.0,
			"spin": 0.0,
			"color": cols[i % cols.size()],
		})

func _setup_popcorn() -> void:
	var cols = [Color("#FEF3C7"), Color("#FDE68A"), Color("#FFFBEB")]
	for i in range(9):
		_particles.append({
			"shape": "kernel",
			"delay": float(i) * 0.035,
			"pos": origin_pos + Vector2(randf_range(-30.0, 30.0), randf_range(-14.0, 14.0)),
			"vel": Vector2(randf_range(-75.0, 75.0), randf_range(-185.0, -110.0)),
			"age": 0.0,
			"life": duration * 0.82,
			"size": randf_range(6.5, 9.5),
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-6.0, 6.0),
			"color": cols[i % cols.size()],
		})

func _setup_clown() -> void:
	var cols = [Color("#EF4444"), Color("#F5C542"), Color("#22D3EE"), Color("#A855F7"), Color("#2ECC71"), Color("#FB7185")]
	for i in range(14):
		var a = randf_range(-PI * 0.92, -PI * 0.08)
		var spd = randf_range(80.0, 175.0)
		_particles.append({
			"shape": "confetti",
			"delay": 0.0,
			"pos": origin_pos + Vector2(randf_range(-18.0, 18.0), -18.0),
			"vel": Vector2(cos(a), sin(a)) * spd,
			"age": 0.0,
			"life": duration * 0.92,
			"size": randf_range(8.0, 13.0),
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-9.0, 9.0),
			"color": cols[i % cols.size()],
		})

func _setup_stretch() -> void:
	var cols = [Color("#38BDF8"), Color("#FDE047"), Color("#FFFFFF")]
	for i in range(6):
		_particles.append({
			"shape": "star",
			"delay": float(i) * 0.045,
			"pos": origin_pos + Vector2(randf_range(-36.0, 36.0), randf_range(-12.0, 22.0)),
			"vel": Vector2(0.0, randf_range(-115.0, -70.0)),
			"age": 0.0,
			"life": duration * 0.78,
			"size": randf_range(8.0, 13.0),
			"rot": 0.0,
			"spin": 3.0,
			"color": cols[i % cols.size()],
		})

func _process(delta: float) -> void:
	_elapsed += delta

	# Quantum "?" collapse update
	if kind == PassiveKind.QUANTUM_REVEAL and is_instance_valid(_q_label):
		var collapse_t = duration * 0.36
		if _elapsed < collapse_t:
			_q_label.position.x = origin_pos.x - 36.0 + sin(_elapsed * 55.0) * 5.0
			_q_label.add_theme_color_override("font_color", Color("#67E8F9") if int(floor(_elapsed * 22.0)) % 2 == 0 else Color("#C084FC"))
		else:
			var post_t = clampf((_elapsed - collapse_t) / maxf(0.05, duration - collapse_t), 0.0, 1.0)
			_q_label.text = "+4 Pop" if quantum_alive else "+$4 ♫"
			_q_label.size.x = 130.0
			_q_label.position.x = origin_pos.x - 65.0
			_q_label.position.y -= 32.0 * delta
			_q_label.add_theme_font_size_override("font_size", 28)
			_q_label.add_theme_color_override("font_color", Color("#F5C542") if quantum_alive else Color("#2ECC71"))
			_q_label.modulate.a = 1.0 - maxf(0.0, (post_t - 0.55) / 0.45)

	for p in _particles:
		if _elapsed < p["delay"]:
			continue
		p["age"] += delta
		p["pos"] += p["vel"] * delta
		if p["shape"] == "kernel" or p["shape"] == "confetti":
			p["vel"].y += (340.0 if p["shape"] == "kernel" else 185.0) * delta
			p["vel"].x *= pow(0.45, delta)
		elif p["shape"] == "spark":
			p["vel"] *= pow(0.35, delta)
		elif p["shape"] == "note":
			p["pos"].x += sin(_elapsed * 12.0 + p["delay"] * 20.0) * 28.0 * delta
		p["rot"] += p["spin"] * delta

	queue_redraw()
	if _elapsed >= duration:
		queue_free()

func _draw_star(center: Vector2, outer_r: float, inner_r: float, points: int, rot: float, col: Color) -> void:
	var pts = PackedVector2Array()
	var total = points * 2
	for i in range(total):
		var r = outer_r if i % 2 == 0 else inner_r
		var a = rot + (TAU * float(i) / float(total))
		pts.append(center + Vector2(cos(a) * r, sin(a) * r))
	draw_colored_polygon(pts, col)

func _draw_note(center: Vector2, sc: float, col: Color) -> void:
	var outline = Color(0.12, 0.08, 0.16, col.a * 0.9)
	draw_circle(center + Vector2(-4.0, 5.0) * sc, 5.8 * sc, outline)
	draw_circle(center + Vector2(-4.0, 5.0) * sc, 4.2 * sc, col)
	draw_line(center + Vector2(-0.5, 5.0) * sc, center + Vector2(-0.5, -9.5) * sc, outline, 4.2 * sc, true)
	draw_line(center + Vector2(-0.5, 5.0) * sc, center + Vector2(-0.5, -9.5) * sc, col, 2.4 * sc, true)
	draw_line(center + Vector2(-0.5, -9.5) * sc, center + Vector2(8.0, -6.0) * sc, outline, 4.6 * sc, true)
	draw_line(center + Vector2(-0.5, -9.5) * sc, center + Vector2(8.0, -6.0) * sc, col, 2.8 * sc, true)

func _draw_particles() -> void:
	for p in _particles:
		if _elapsed < p["delay"]:
			continue
		var t = clampf(p["age"] / maxf(0.01, p["life"]), 0.0, 1.0)
		if t >= 1.0:
			continue
		var a = 1.0 - t * t
		var col: Color = p["color"]
		col.a *= a
		var sz: float = p["size"]
		match p["shape"]:
			"star":
				_draw_star(p["pos"], sz * (1.0 - 0.3 * t), sz * 0.42, 4, p["rot"], col)
			"puff":
				draw_circle(p["pos"], sz * (0.65 + 0.45 * t), col)
			"spark":
				var d = Vector2(cos(p["rot"]), sin(p["rot"]))
				draw_line(p["pos"] - d * sz * 0.7, p["pos"] + d * sz * 0.7, col, 3.2, true)
				draw_circle(p["pos"], 2.5, col)
			"note":
				_draw_note(p["pos"], sz, col)
			"kernel":
				var outline = Color("#92400E", a * 0.85)
				draw_circle(p["pos"], sz * 0.65, outline)
				draw_circle(p["pos"] + Vector2(-2.2, -1.8), sz * 0.45, col)
				draw_circle(p["pos"] + Vector2(2.4, -1.0), sz * 0.42, col)
				draw_circle(p["pos"] + Vector2(0.0, 2.2), sz * 0.45, col)
			"confetti":
				var d = Vector2(cos(p["rot"]), sin(p["rot"]))
				draw_line(p["pos"] - d * sz * 0.55, p["pos"] + d * sz * 0.55, col, 4.5, true)

func _draw_quantum() -> void:
	var collapse_t = duration * 0.36
	if _elapsed < collapse_t:
		var gt = _elapsed / maxf(0.01, collapse_t)
		var jitter = Vector2(sin(_elapsed * 64.0) * 4.0, cos(_elapsed * 52.0) * 3.0)
		var box_sz = lerpf(118.0, 84.0, gt)
		var rect = Rect2(origin_pos + jitter - Vector2(box_sz, box_sz) * 0.5, Vector2(box_sz, box_sz))
		var col = Color("#67E8F9", 0.88) if int(floor(_elapsed * 20.0)) % 2 == 0 else Color("#C084FC", 0.88)
		draw_rect(rect, Color(col.r, col.g, col.b, 0.14), true)
		draw_rect(rect, col, false, 3.5)
	else:
		var pt = clampf((_elapsed - collapse_t) / maxf(0.05, duration - collapse_t), 0.0, 1.0)
		var ring_col = Color("#F5C542", (1.0 - pt) * 0.9) if quantum_alive else Color("#2ECC71", (1.0 - pt) * 0.9)
		draw_arc(origin_pos, 24.0 + pt * 76.0, 0.0, TAU, 28, ring_col, 5.5 * (1.0 - pt) + 1.5, true)
	_draw_particles()

func _draw_dbz_aura() -> void:
	DbzAuraNodeScript._ensure_textures()
	var t: float = clampf(_elapsed / maxf(0.05, duration), 0.0, 1.0)
	var a: float = sin(t * PI)
	var stage_boost: float = 0.80 + float(dbz_stage) * 0.10 + (0.24 if dbz_breakthrough else 0.0)
	var glow_r: float = 64.0 * stage_boost

	# Soft luminous golden entrance surge (never washes out DBZ Cat's face!)
	if DbzAuraNodeScript._soft_glow_tex != null:
		var outer_rect := Rect2(origin_pos.x - glow_r * 1.15, origin_pos.y - glow_r * 1.15, glow_r * 2.3, glow_r * 2.3)
		draw_texture_rect(DbzAuraNodeScript._soft_glow_tex, outer_rect, false, Color("#F59E0B", a * (0.48 if dbz_breakthrough else 0.28)))
		var mid_rect := Rect2(origin_pos.x - glow_r * 0.82, origin_pos.y - glow_r * 0.82, glow_r * 1.64, glow_r * 1.64)
		draw_texture_rect(DbzAuraNodeScript._soft_glow_tex, mid_rect, false, Color("#FDE047", a * (0.55 if dbz_breakthrough else 0.30)))

	# Rising soft flame flare wisps on entry
	if DbzAuraNodeScript._flame_wisp_tex != null:
		var wisp_count: int = 7 if dbz_breakthrough else 5
		var wisp_h: float = (96.0 if dbz_breakthrough else 74.0) * stage_boost * (0.7 + 0.45 * a)
		var wisp_w: float = (34.0 if dbz_breakthrough else 28.0) * stage_boost
		for i in range(wisp_count):
			var frac: float = (float(i) / float(wisp_count - 1)) * 2.0 - 1.0
			var px: float = origin_pos.x + frac * 34.0 * stage_boost
			var py: float = origin_pos.y + 42.0 * stage_boost - t * 22.0
			draw_set_transform(Vector2(px, py), frac * 0.22, Vector2.ONE)
			draw_texture_rect(DbzAuraNodeScript._flame_wisp_tex, Rect2(-wisp_w * 0.5, -wisp_h, wisp_w, wisp_h), false, Color("#FDE047", a * (0.52 if dbz_breakthrough else 0.32)))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if dbz_breakthrough:
		# Bright white-gold core flash right on breakthrough impact
		var flash_a: float = pow(maxf(0.0, 1.0 - t * 2.3), 2.0)
		if flash_a > 0.01 and DbzAuraNodeScript._soft_glow_tex != null:
			var fr: float = glow_r * (0.95 + t * 0.75)
			draw_texture_rect(DbzAuraNodeScript._soft_glow_tex, Rect2(origin_pos.x - fr, origin_pos.y - fr, fr * 2.0, fr * 2.0), false, Color("#FFFBEB", flash_a * 0.85))
		# Double expanding golden-white DBZ shockwave rings!
		var ring1_r: float = 26.0 + t * (104.0 + float(dbz_stage) * 12.0)
		var ring1_a: float = (1.0 - t) * (1.0 - t) * 0.94
		draw_arc(origin_pos, ring1_r, 0.0, TAU, 40, Color("#FDE047", ring1_a), 6.5 * (1.0 - t) + 1.8, true)
		draw_arc(origin_pos, ring1_r * 0.95, 0.0, TAU, 40, Color("#FFFBEB", ring1_a * 0.88), 2.5 * (1.0 - t) + 1.0, true)
		if t > 0.14:
			var t2: float = clampf((t - 0.14) / 0.86, 0.0, 1.0)
			var ring2_r: float = 20.0 + t2 * (84.0 + float(dbz_stage) * 10.0)
			var ring2_a: float = (1.0 - t2) * (1.0 - t2) * 0.80
			draw_arc(origin_pos, ring2_r, 0.0, TAU, 36, Color("#F59E0B", ring2_a), 4.5 * (1.0 - t2) + 1.2, true)
		# Crisp crackling breakthrough lightning bolts
		if not _bolts.is_empty() and t < 0.72:
			var ba: float = (1.0 - t / 0.72)
			for pts in _bolts:
				draw_polyline(pts, Color("#38BDF8", ba * 0.68), 5.2, true)
				draw_polyline(pts, Color("#FFFFFF", ba * 0.98), 2.0, true)

	_draw_particles()

func _draw_rave() -> void:
	var t = clampf(_elapsed / maxf(0.05, duration), 0.0, 1.0)
	var a = sin(t * PI)
	var cols = [Color("#F43F5E", a * 0.65), Color("#22D3EE", a * 0.65), Color("#E879F9", a * 0.65)]
	for i in range(3):
		var ang = -PI * 0.75 + float(i) * 0.55 + sin(_elapsed * 14.0 + float(i)) * 0.22
		var end_pt = origin_pos + Vector2(cos(ang), sin(ang)) * 96.0
		draw_line(origin_pos, end_pt, cols[i], 6.0, true)
		draw_line(origin_pos, end_pt, Color(1.0, 1.0, 1.0, a * 0.7), 2.0, true)
	_draw_particles()

func _draw_dj() -> void:
	var t = clampf(_elapsed / maxf(0.05, duration), 0.0, 1.0)
	var a = sin(t * PI)
	# Crisp 5-bar mini equalizer above DJ Cat
	var base = origin_pos + Vector2(-34.0, -56.0)
	for i in range(5):
		var h = 10.0 + absf(sin(_elapsed * 16.0 + float(i) * 1.1)) * 22.0
		var bx = base.x + float(i) * 17.0
		var col = Color("#2ECC71", a * 0.92) if i % 2 == 0 else Color("#E879F9", a * 0.92)
		draw_rect(Rect2(bx - 5.0, base.y - h, 10.0, h), col, true)
	_draw_particles()

func _draw_stretch() -> void:
	var t = clampf(_elapsed / maxf(0.05, duration), 0.0, 1.0)
	var a = (1.0 - t) * 0.9
	# Three light upward sky-gold chevrons
	for i in range(3):
		var cy = origin_pos.y - 26.0 - float(i) * 18.0 - t * 34.0
		var col = Color("#38BDF8", a) if i % 2 == 0 else Color("#FDE047", a)
		draw_line(Vector2(origin_pos.x - 20.0, cy + 9.0), Vector2(origin_pos.x, cy), col, 3.5, true)
		draw_line(Vector2(origin_pos.x, cy), Vector2(origin_pos.x + 20.0, cy + 9.0), col, 3.5, true)
	_draw_particles()

func _draw() -> void:
	match kind:
		PassiveKind.QUANTUM_REVEAL:
			_draw_quantum()
		PassiveKind.DBZ_AURA:
			_draw_dbz_aura()
		PassiveKind.SYNERGY_RAVE:
			_draw_rave()
		PassiveKind.SYNERGY_DJ:
			_draw_dj()
		PassiveKind.SYNERGY_STRETCH:
			_draw_stretch()
		_:
			_draw_particles()
