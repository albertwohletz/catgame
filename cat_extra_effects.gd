extends Node2D

const UIStyle = preload("res://ui_style.gd")

enum EffectKind {
	BOOT_POLICE,
	BOOT_KNIFE,
	BOOT_HERO,
	BOOT_WATERGUN,
	BOOT_GENERIC,
	KIRBY_INHALE,
	DITTO_TRANSFORM,
	TRAMPOLINE_SWAP,
	SILENCE_WAVE,
	HUSH_RING,
	FETCH_FISHER,
	FETCH_LASER,
	FETCH_VINE,
	PEEK_SUS,
	PEEK_SPY,
	PEEK_SPICE,
	DOOR_KICK,
	POKEBALL_SUMMON,
	TNR_RELEASE,
	BUG_CATCH,
}

signal impact

var kind: int = EffectKind.BOOT_GENERIC
var from_pos: Vector2 = Vector2.ZERO
var to_pos: Vector2 = Vector2.ZERO
var travel_duration: float = 0.35
var hold_duration: float = 0.55
var ghost_texture: Texture2D = null
var extra_targets: Array[Vector2] = []
var swap_to_star: bool = false
var accent_color: Color = Color("#EF4444")
var catch_pop: int = 0
var catch_cash: int = 0

var _elapsed: float = 0.0
var _impact_emitted: bool = false
var _ctrl_pos: Vector2 = Vector2.ZERO
var _particles: Array[Dictionary] = []
var _inhale_stars: Array[Dictionary] = []
var _ghost_vel: Vector2 = Vector2.ZERO
var _ghost_spin: float = 0.0
var _float_labels: Array[Label] = []

static func boot_kind_for_cat(cat: Cat) -> int:
	if cat == null:
		return EffectKind.BOOT_GENERIC
	var check_name: String = cat.name
	if cat.get("copied_from_name") != null and not str(cat.get("copied_from_name")).is_empty():
		check_name = str(cat.get("copied_from_name"))
	var lower = check_name.to_lower()
	if lower.contains("police"):
		return EffectKind.BOOT_POLICE
	if lower.contains("knife"):
		return EffectKind.BOOT_KNIFE
	if lower.contains("hero"):
		return EffectKind.BOOT_HERO
	if lower.contains("squirtle"):
		return EffectKind.BOOT_WATERGUN
	return EffectKind.BOOT_GENERIC

static func fetch_kind_for_cat(cat: Cat) -> int:
	if cat == null:
		return EffectKind.FETCH_FISHER
	var check_name: String = cat.name
	if cat.get("copied_from_name") != null and not str(cat.get("copied_from_name")).is_empty():
		check_name = str(cat.get("copied_from_name"))
	var lower = check_name.to_lower()
	if lower.contains("laser"):
		return EffectKind.FETCH_LASER
	if lower.contains("bulbasaur"):
		return EffectKind.FETCH_VINE
	return EffectKind.FETCH_FISHER

static func peek_kind_for_cat(cat: Cat) -> int:
	if cat == null:
		return EffectKind.PEEK_SUS
	var check_name: String = cat.name
	if cat.get("copied_from_name") != null and not str(cat.get("copied_from_name")).is_empty():
		check_name = str(cat.get("copied_from_name"))
	var lower_name = check_name.to_lower()
	if lower_name.contains("spy"):
		return EffectKind.PEEK_SPY
	if lower_name.contains("gaib"):
		return EffectKind.PEEK_SPICE
	return EffectKind.PEEK_SUS

static func create_boot(p_kind: int, p_from: Vector2, p_to: Vector2, p_ghost_tex: Texture2D, p_duration: float = 0.62) -> Node2D:
	var fx = new()
	fx.kind = p_kind
	fx.from_pos = p_from
	fx.to_pos = p_to
	fx.ghost_texture = p_ghost_tex
	fx.travel_duration = 0.14
	fx.hold_duration = maxf(0.18, p_duration)
	fx.z_index = 975
	fx.add_to_group("cat_extra_effects")
	return fx

static func create_kirby_inhale(p_kirby_pos: Vector2, p_target_pos: Vector2, p_inhale_dur: float = 0.44, p_hold: float = 0.42) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.KIRBY_INHALE
	fx.from_pos = p_kirby_pos
	fx.to_pos = p_target_pos
	fx.travel_duration = maxf(0.05, p_inhale_dur)
	fx.hold_duration = maxf(0.15, p_hold)
	fx.z_index = 972
	fx.add_to_group("cat_extra_effects")
	return fx

static func create_ditto_transform(p_copy_pos: Vector2, p_target_pos: Vector2, p_morph_dur: float = 0.28, p_hold: float = 0.36) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.DITTO_TRANSFORM
	fx.from_pos = p_copy_pos
	fx.to_pos = p_target_pos
	fx.travel_duration = maxf(0.06, p_morph_dur)
	fx.hold_duration = maxf(0.15, p_hold)
	fx.z_index = 972
	fx.add_to_group("cat_extra_effects")
	return fx

static func create_trampoline_swap(p_slot_pos: Vector2, p_old_tex: Texture2D, p_to_star: bool, p_duration: float = 0.68) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.TRAMPOLINE_SWAP
	fx.from_pos = p_slot_pos
	fx.to_pos = p_slot_pos
	fx.ghost_texture = p_old_tex
	fx.swap_to_star = p_to_star
	fx.travel_duration = 0.22
	fx.hold_duration = maxf(0.22, p_duration)
	fx.z_index = 975
	fx.add_to_group("cat_extra_effects")
	return fx

static func create_silence_wave(p_origin: Vector2, p_noisy_positions: Array[Vector2], p_duration: float = 0.85) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.SILENCE_WAVE
	fx.from_pos = p_origin
	fx.to_pos = p_origin
	fx.extra_targets = p_noisy_positions.duplicate()
	fx.travel_duration = 0.26
	fx.hold_duration = maxf(0.22, p_duration)
	fx.z_index = 968
	fx.add_to_group("cat_extra_effects")
	return fx

static func create_hush_ring(p_pos: Vector2, p_duration: float = 0.58) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.HUSH_RING
	fx.from_pos = p_pos
	fx.to_pos = p_pos
	fx.travel_duration = 0.01
	fx.hold_duration = maxf(0.18, p_duration)
	fx.z_index = 966
	fx.add_to_group("cat_extra_effects")
	return fx

static func create_fetch(p_kind: int, p_from: Vector2, p_to: Vector2, p_travel: float = 0.34, p_hold: float = 0.42) -> Node2D:
	var fx = new()
	fx.kind = p_kind
	fx.from_pos = p_from
	fx.to_pos = p_to
	fx.travel_duration = maxf(0.04, p_travel)
	fx.hold_duration = maxf(0.16, p_hold)
	fx.z_index = 968
	fx.add_to_group("cat_extra_effects")
	return fx

static func create_peek(p_kind: int, p_from: Vector2, p_door_pos: Vector2, p_duration: float = 0.48) -> Node2D:
	var fx = new()
	fx.kind = p_kind
	fx.from_pos = p_from
	fx.to_pos = p_door_pos
	fx.travel_duration = 0.16
	fx.hold_duration = maxf(0.16, p_duration)
	fx.z_index = 968
	fx.add_to_group("cat_extra_effects")
	return fx

static func create_door_kick(p_door_pos: Vector2, p_ghost_tex: Texture2D, p_duration: float = 0.52) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.DOOR_KICK
	fx.from_pos = p_door_pos
	fx.to_pos = p_door_pos
	fx.ghost_texture = p_ghost_tex
	fx.travel_duration = 0.01
	fx.hold_duration = maxf(0.18, p_duration)
	fx.z_index = 975
	fx.add_to_group("cat_extra_effects")
	return fx

static func create_pokeball_summon(p_from: Vector2, p_to: Vector2, p_accent: Color = Color("#F5C542"), p_travel: float = 0.34, p_hold: float = 0.52) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.POKEBALL_SUMMON
	fx.from_pos = p_from
	fx.to_pos = p_to
	fx.accent_color = p_accent
	fx.travel_duration = maxf(0.04, p_travel)
	fx.hold_duration = maxf(0.18, p_hold)
	fx.z_index = 976
	fx.add_to_group("cat_extra_effects")
	return fx

static func create_tnr_release(p_from: Vector2, p_to: Vector2, p_ghost_tex: Texture2D, p_duration: float = 0.72) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.TNR_RELEASE
	fx.from_pos = p_from
	fx.to_pos = p_to
	fx.ghost_texture = p_ghost_tex
	fx.travel_duration = 0.22
	fx.hold_duration = maxf(0.24, p_duration)
	fx.z_index = 975
	fx.add_to_group("cat_extra_effects")
	return fx

static func create_bug_catch(p_from: Vector2, p_to: Vector2, p_ghost_tex: Texture2D, p_pop: int = 0, p_cash: int = 0, p_duration: float = 0.72) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.BUG_CATCH
	fx.from_pos = p_from
	fx.to_pos = p_to
	fx.ghost_texture = p_ghost_tex
	fx.catch_pop = p_pop
	fx.catch_cash = p_cash
	fx.travel_duration = 0.22
	fx.hold_duration = maxf(0.24, p_duration)
	fx.z_index = 975
	fx.add_to_group("cat_extra_effects")
	return fx

func _ready() -> void:
	match kind:
		EffectKind.BOOT_POLICE, EffectKind.BOOT_KNIFE, EffectKind.BOOT_HERO, EffectKind.BOOT_WATERGUN, EffectKind.BOOT_GENERIC:
			_setup_boot()
		EffectKind.KIRBY_INHALE:
			_setup_kirby()
		EffectKind.DITTO_TRANSFORM:
			_setup_ditto_transform()
		EffectKind.TRAMPOLINE_SWAP:
			_setup_trampoline()
		EffectKind.SILENCE_WAVE:
			_setup_silence_wave()
		EffectKind.HUSH_RING:
			_setup_hush_ring()
		EffectKind.FETCH_FISHER, EffectKind.FETCH_LASER, EffectKind.FETCH_VINE:
			_setup_fetch()
		EffectKind.PEEK_SUS, EffectKind.PEEK_SPY, EffectKind.PEEK_SPICE:
			_setup_peek()
		EffectKind.DOOR_KICK:
			_setup_door_kick()
		EffectKind.POKEBALL_SUMMON:
			_setup_pokeball()
		EffectKind.TNR_RELEASE:
			_setup_tnr_release()
		EffectKind.BUG_CATCH:
			_setup_bug_catch()
	queue_redraw()

func _setup_boot() -> void:
	var push_dir = (to_pos - from_pos)
	if push_dir.length() < 12.0:
		push_dir = Vector2(1.0, -0.45)
	var horiz = 1.0 if push_dir.x >= 0.0 else -1.0
	if kind == EffectKind.BOOT_HERO:
		_ghost_vel = Vector2(horiz * 380.0, -980.0)
		_ghost_spin = horiz * 11.5
		_spawn_burst(to_pos, [Color("#F5C542"), Color("#FEF08A"), Color("#FFFFFF"), Color("#38BDF8")], 12, "star", 110.0, 240.0)
	elif kind == EffectKind.BOOT_KNIFE:
		_ghost_vel = Vector2(horiz * 780.0, -480.0)
		_ghost_spin = horiz * 13.0
		_spawn_burst(to_pos, [Color("#FFFFFF"), Color("#FCA5A5"), Color("#EF4444")], 10, "spark", 120.0, 260.0)
	elif kind == EffectKind.BOOT_POLICE:
		_ghost_vel = Vector2(horiz * 660.0, -640.0)
		_ghost_spin = horiz * 10.5
		_spawn_burst(to_pos, [Color("#EF4444"), Color("#3B82F6"), Color("#FFFFFF"), Color("#FDE047")], 11, "star", 100.0, 220.0)
	elif kind == EffectKind.BOOT_WATERGUN:
		_ghost_vel = Vector2(horiz * 760.0, -560.0)
		_ghost_spin = horiz * 11.5
		_spawn_burst(to_pos, [Color("#38BDF8"), Color("#0EA5E9"), Color("#E0F2FE"), Color("#FFFFFF")], 13, "puff", 110.0, 240.0)
	else:
		_ghost_vel = Vector2(horiz * 640.0, -620.0)
		_ghost_spin = horiz * 10.5
		_spawn_burst(to_pos, [Color("#FFB84D"), Color("#FEF08A"), Color("#FFFFFF")], 9, "star", 95.0, 210.0)
	_impact_emitted = true

func _setup_kirby() -> void:
	var colors = [Color("#FF85C0"), Color("#F472B6"), Color("#FDE047"), Color("#FFFFFF"), Color("#EC4899")]
	for i in range(14):
		var start_t = float(i) / 14.0 * 0.55
		_inhale_stars.append({
			"delay": start_t,
			"offset": Vector2(randf_range(-44.0, 44.0), randf_range(-44.0, 44.0)),
			"swirl_amp": randf_range(16.0, 42.0) * (-1.0 if i % 2 == 0 else 1.0),
			"size": randf_range(7.0, 14.0),
			"color": colors[i % colors.size()],
			"is_star": i % 3 != 0,
		})

func _setup_ditto_transform() -> void:
	# Soft lilac mimic sparkles around the target cat (no suction)
	_spawn_burst(to_pos, [Color("#CB8EEB"), Color("#E9D5FF"), Color("#F9A8D4"), Color("#FFFFFF")], 6, "star", 36.0, 88.0)

func _setup_trampoline() -> void:
	_ghost_vel = Vector2(randf_range(-90.0, 90.0), -1180.0)
	_ghost_spin = 9.5 if randf() > 0.5 else -9.5
	var burst_colors = [Color("#F5C542"), Color("#FDE68A"), Color("#FFFFFF"), Color("#38BDF8")] if swap_to_star else [Color("#FFF7E8"), Color("#E2C6A6"), Color("#FDE68A")]
	var shape = "star" if swap_to_star else "puff"
	_spawn_burst(to_pos + Vector2(0, 18), burst_colors, 12 if swap_to_star else 9, shape, 75.0, 185.0)
	_impact_emitted = true

func _setup_silence_wave() -> void:
	_spawn_shh_label(from_pos + Vector2(0, -64), "Shh!")
	for target_pt in extra_targets:
		_spawn_burst(target_pt, [Color("#5EEAD4"), Color("#99F6E4"), Color("#FFFFFF")], 6, "spark", 45.0, 105.0)
	_impact_emitted = true

func _setup_hush_ring() -> void:
	_spawn_burst(from_pos, [Color("#5EEAD4"), Color("#A7F3D0"), Color("#FFFFFF")], 6, "spark", 35.0, 85.0)
	_impact_emitted = true

func _setup_fetch() -> void:
	var mid = (from_pos + to_pos) * 0.5
	var dist = from_pos.distance_to(to_pos)
	_ctrl_pos = mid + Vector2(0.0, -clampf(dist * 0.34, 80.0, 175.0))
	if absf(to_pos.x - from_pos.x) < 64.0:
		_ctrl_pos = mid + Vector2(115.0, -60.0)

func _setup_peek() -> void:
	var colors: Array = [Color("#F59E0B"), Color("#EF4444"), Color("#FEF08A")]
	if kind == EffectKind.PEEK_SPY:
		colors = [Color("#34D399"), Color("#6EE7B7"), Color("#FFFFFF")]
	elif kind == EffectKind.PEEK_SPICE:
		colors = [Color("#38BDF8"), Color("#0EA5E9"), Color("#E0F2FE")]
	_spawn_burst(from_pos + Vector2(0, -18), colors, 8 if kind == EffectKind.PEEK_SPICE else 6, "star" if kind == EffectKind.PEEK_SPICE else "spark", 45.0, 120.0)
	if kind == EffectKind.PEEK_SUS:
		_spawn_shh_label(from_pos + Vector2(0, -62), "!", Color("#F59E0B"))
	_impact_emitted = true

func _setup_door_kick() -> void:
	_ghost_vel = Vector2(680.0, -540.0)
	_ghost_spin = 11.0
	_spawn_burst(from_pos, [Color("#FFF7E8"), Color("#E2C6A6"), Color("#FDBA74")], 9, "puff", 70.0, 165.0)
	_impact_emitted = true

func _setup_pokeball() -> void:
	var mid = (from_pos + to_pos) * 0.5
	var delta = to_pos - from_pos
	var dist = delta.length()
	var lift = clampf(dist * 0.42 + 85.0, 105.0, 210.0)
	var side_x = clampf(dist * 0.65, 115.0, 175.0) if absf(delta.x) < 64.0 else 0.0
	_ctrl_pos = mid + Vector2(side_x, -lift)

func _setup_tnr_release() -> void:
	var dir_x = 1.0 if to_pos.x >= from_pos.x else -1.0
	_ghost_vel = Vector2(dir_x * 260.0, -340.0)
	_ghost_spin = dir_x * 3.0
	_spawn_shh_label(to_pos + Vector2(0, -68), "Released!", Color("#6EE7B7"))
	_spawn_burst(to_pos, [Color("#34D399"), Color("#A7F3D0"), Color("#CBD5E1"), Color("#FFFFFF")], 12, "star", 80.0, 190.0)
	_impact_emitted = true

func _setup_bug_catch() -> void:
	_ghost_vel = Vector2(360.0, -360.0)
	_ghost_spin = 3.6
	if catch_pop != 0 and catch_cash != 0:
		var pop_txt = ("+%d" % catch_pop) if catch_pop > 0 else ("%d" % catch_pop)
		var cash_txt = ("+$%d" % catch_cash) if catch_cash > 0 else ("-$%d" % absi(catch_cash))
		_spawn_shh_label(to_pos + Vector2(-36, -70), pop_txt, Color("#F5C542") if catch_pop > 0 else Color("#EF4444"))
		_spawn_shh_label(to_pos + Vector2(38, -70), cash_txt, Color("#2ECC71") if catch_cash > 0 else Color("#EF4444"))
	elif catch_pop != 0:
		var pop_txt = ("+%d" % catch_pop) if catch_pop > 0 else ("%d" % catch_pop)
		_spawn_shh_label(to_pos + Vector2(0, -70), pop_txt, Color("#F5C542") if catch_pop > 0 else Color("#EF4444"))
	elif catch_cash != 0:
		var cash_txt = ("+$%d" % catch_cash) if catch_cash > 0 else ("-$%d" % absi(catch_cash))
		_spawn_shh_label(to_pos + Vector2(0, -70), cash_txt, Color("#2ECC71") if catch_cash > 0 else Color("#EF4444"))
	else:
		_spawn_shh_label(to_pos + Vector2(0, -70), "Outside!", Color("#6EE7B7"))
	_spawn_burst(to_pos, [Color("#5CE1A8"), Color("#F5C542"), Color("#A7F3D0"), Color("#FFFFFF")], 12, "star", 80.0, 195.0)
	_impact_emitted = true

func _spawn_burst(center: Vector2, colors: Array, count: int, shape: String, min_spd: float, max_spd: float) -> void:
	for i in range(count):
		var angle = (TAU * float(i) / float(max(1, count))) + randf_range(-0.22, 0.22)
		var spd = randf_range(min_spd, max_spd)
		_particles.append({
			"shape": shape,
			"pos": center + Vector2(cos(angle), sin(angle)) * randf_range(6.0, 20.0),
			"vel": Vector2(cos(angle), sin(angle)) * spd + Vector2(0.0, -30.0),
			"age": 0.0,
			"life": randf_range(0.32, 0.58),
			"size": randf_range(8.0, 17.0) if shape != "puff" else randf_range(12.0, 24.0),
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-6.0, 6.0),
			"color": colors[i % colors.size()],
		})

func _spawn_shh_label(pos: Vector2, txt: String, col: Color = Color("#99F6E4")) -> void:
	var lbl = Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.size = Vector2(120, 44)
	lbl.position = pos - Vector2(60, 22)
	lbl.z_index = 20
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color("#1F2937"))
	lbl.add_theme_constant_override("outline_size", 7)
	add_child(lbl)
	_float_labels.append(lbl)

func _bezier(t: float) -> Vector2:
	var u = 1.0 - t
	return u * u * from_pos + 2.0 * u * t * _ctrl_pos + t * t * to_pos

func _process(delta: float) -> void:
	_elapsed += delta

	# Trigger delayed impacts for multi-phase effects
	if not _impact_emitted and _elapsed >= travel_duration:
		_impact_emitted = true
		match kind:
			EffectKind.KIRBY_INHALE:
				_spawn_burst(from_pos, [Color("#FF85C0"), Color("#F472B6"), Color("#FDE047"), Color("#FFFFFF")], 14, "star", 95.0, 215.0)
			EffectKind.DITTO_TRANSFORM:
				_spawn_burst(from_pos, [Color("#CB8EEB"), Color("#E9D5FF"), Color("#F9A8D4"), Color("#FFFFFF")], 10, "puff", 55.0, 145.0)
				_spawn_burst(from_pos, [Color("#E9D5FF"), Color("#F9A8D4"), Color("#FDE047"), Color("#FFFFFF")], 8, "star", 85.0, 185.0)
			EffectKind.FETCH_FISHER:
				_spawn_burst(to_pos, [Color("#38BDF8"), Color("#BAE6FD"), Color("#FFFFFF"), Color("#F5C542")], 10, "puff", 70.0, 165.0)
			EffectKind.FETCH_LASER:
				_spawn_burst(to_pos, [Color("#EF4444"), Color("#FCA5A5"), Color("#FFFFFF")], 9, "spark", 70.0, 160.0)
			EffectKind.FETCH_VINE:
				_spawn_burst(to_pos, [Color("#4ADE80"), Color("#16A34A"), Color("#BBF7D0"), Color("#FDE047")], 12, "star", 75.0, 175.0)
			EffectKind.POKEBALL_SUMMON:
				_spawn_burst(to_pos, [Color("#FFFFFF"), Color("#EF4444"), accent_color, Color("#FEF08A")], 14, "star", 95.0, 225.0)
		emit_signal("impact")

	# Update particles
	for p in _particles:
		p["age"] += delta
		p["pos"] += p["vel"] * delta
		if p["shape"] == "puff":
			p["vel"] *= pow(0.08, delta)
			p["pos"].y -= 28.0 * delta
		else:
			p["vel"] *= pow(0.18, delta)
			p["vel"].y += 140.0 * delta
		p["rot"] += p["spin"] * delta

	# Float labels gently upward
	for lbl in _float_labels:
		if is_instance_valid(lbl):
			lbl.position.y -= 36.0 * delta
			var total = travel_duration + hold_duration
			var p = clampf(_elapsed / maxf(0.05, total), 0.0, 1.0)
			lbl.modulate.a = 1.0 - maxf(0.0, (p - 0.55) / 0.45)

	queue_redraw()
	if _elapsed >= travel_duration + hold_duration:
		queue_free()

func _draw_star(center: Vector2, outer_r: float, inner_r: float, points: int, rot: float, col: Color) -> void:
	var pts = PackedVector2Array()
	var total = points * 2
	for i in range(total):
		var r = outer_r if i % 2 == 0 else inner_r
		var a = rot + (TAU * float(i) / float(total))
		pts.append(center + Vector2(cos(a) * r, sin(a) * r))
	draw_colored_polygon(pts, col)

func _draw_ghost_sprite(pos: Vector2, rot: float, scale_f: float, alpha: float) -> void:
	if ghost_texture == null or alpha <= 0.01:
		return
	var tex_sz = ghost_texture.get_size()
	if tex_sz.x <= 0.0 or tex_sz.y <= 0.0:
		return
	var fit = 116.0 / maxf(tex_sz.x, tex_sz.y)
	var draw_sz = tex_sz * fit * scale_f
	draw_set_transform(pos, rot, Vector2.ONE)
	draw_texture_rect(ghost_texture, Rect2(-draw_sz * 0.5, draw_sz), false, Color(1.0, 1.0, 1.0, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_particles() -> void:
	for p in _particles:
		var t = clampf(p["age"] / maxf(0.01, p["life"]), 0.0, 1.0)
		if t >= 1.0:
			continue
		var alpha = 1.0 - t * t
		var col: Color = p["color"]
		col.a *= alpha
		var sz: float = p["size"] * (1.0 - 0.35 * t if p["shape"] != "puff" else (0.75 + 0.65 * t))
		if p["shape"] == "star":
			_draw_star(p["pos"], sz, sz * 0.42, 4, p["rot"], col)
		elif p["shape"] == "puff":
			draw_circle(p["pos"], sz * 0.55, col)
		else:
			var dir = Vector2(cos(p["rot"]), sin(p["rot"]))
			draw_line(p["pos"] - dir * sz * 0.65, p["pos"] + dir * sz * 0.65, col, 3.5, true)
			draw_circle(p["pos"], 2.8, col)

func _draw_boot() -> void:
	var total = travel_duration + hold_duration
	var t = clampf(_elapsed / maxf(0.05, total), 0.0, 1.0)

	# 1. Theme-specific impact flourish right at the booted slot
	if _elapsed < 0.38:
		var ft = clampf(_elapsed / 0.38, 0.0, 1.0)
		var fa = 1.0 - ft
		match kind:
			EffectKind.BOOT_POLICE:
				# Red & blue flashing siren beams alternating cleanly
				var flash_idx = int(floor(_elapsed * 18.0)) % 2
				var col_a = Color("#EF4444", fa * 0.85) if flash_idx == 0 else Color("#3B82F6", fa * 0.85)
				var col_b = Color("#3B82F6", fa * 0.85) if flash_idx == 0 else Color("#EF4444", fa * 0.85)
				draw_arc(to_pos, 26.0 + ft * 68.0, 0.0, PI, 20, col_a, 7.0 * fa + 2.0, true)
				draw_arc(to_pos, 26.0 + ft * 68.0, PI, TAU, 20, col_b, 7.0 * fa + 2.0, true)
				draw_circle(to_pos + Vector2(-24, -46), 13.0 * fa, col_a)
				draw_circle(to_pos + Vector2(24, -46), 13.0 * fa, col_b)
			EffectKind.BOOT_KNIFE:
				# Crisp diagonal anime slash swoosh
				var slash_dir = Vector2(1.0, -0.78).normalized()
				var perp = Vector2(-slash_dir.y, slash_dir.x)
				var len_f = 95.0 * (0.55 + 0.55 * sin(minf(1.0, ft * 1.4) * PI))
				var w = 14.0 * fa
				var pts = PackedVector2Array([
					to_pos - slash_dir * len_f,
					to_pos + perp * w,
					to_pos + slash_dir * len_f,
					to_pos - perp * w,
				])
				draw_colored_polygon(pts, Color(0.95, 0.18, 0.24, fa * 0.78))
				var core = PackedVector2Array([
					to_pos - slash_dir * (len_f * 0.9),
					to_pos + perp * (w * 0.45),
					to_pos + slash_dir * (len_f * 0.9),
					to_pos - perp * (w * 0.45),
				])
				draw_colored_polygon(core, Color(1.0, 1.0, 1.0, fa * 0.95))
			EffectKind.BOOT_HERO:
				# Golden star uppercut shockwave + upward speed lines
				var r = 24.0 + ft * 82.0
				draw_arc(to_pos, r, 0.0, TAU, 28, Color("#F5C542", fa * 0.92), 6.5 * fa + 1.5, true)
				_draw_star(to_pos + Vector2(0, -16.0 * ft), 38.0 * fa, 16.0 * fa, 5, ft * 2.5, Color("#FEF08A", fa * 0.9))
				for i in range(-2, 3):
					var lx = to_pos.x + float(i) * 24.0
					draw_line(Vector2(lx, to_pos.y + 30.0 - ft * 60.0), Vector2(lx, to_pos.y - 45.0 - ft * 120.0), Color("#38BDF8", fa * 0.72), 3.0, true)
			EffectKind.BOOT_WATERGUN:
				# Pressurized Squirtle Water Gun hydro jet + foamy splash!
				var dir = to_pos - from_pos
				var dist = maxf(1.0, dir.length())
				var n = dir / dist
				var perp = Vector2(-n.y, n.x)
				var pts = PackedVector2Array()
				var segs = 16
				for i in range(segs + 1):
					var u = float(i) / float(segs)
					var wave = sin(u * 14.0 - _elapsed * 32.0) * 6.5 * sin(u * PI)
					pts.append(from_pos.lerp(to_pos, u) + perp * wave)
				draw_polyline(pts, Color("#0284C7", fa * 0.78), 18.0 * fa + 4.0, true)
				draw_polyline(pts, Color("#38BDF8", fa * 0.92), 11.0 * fa + 2.5, true)
				draw_polyline(pts, Color("#E0F2FE", fa * 0.96), 4.5 * fa + 1.0, true)
				draw_arc(to_pos, 26.0 + ft * 74.0, 0.0, TAU, 26, Color("#38BDF8", fa * 0.92), 6.0 * fa + 1.5, true)
				draw_circle(to_pos, 22.0 * fa, Color("#E0F2FE", fa * 0.7))
			_:
				var r = 22.0 + ft * 65.0
				draw_arc(to_pos, r, 0.0, TAU, 24, Color("#FFB84D", fa * 0.85), 5.0 * fa + 1.5, true)

	# 2. Spinning ghost of the booted cat flying off-screen with gravity
	var g_pos = to_pos + _ghost_vel * _elapsed + Vector2(0.0, 920.0 * _elapsed * _elapsed)
	var g_rot = _ghost_spin * _elapsed
	var g_scale = lerpf(1.05, 0.55, t)
	var g_alpha = 1.0 - maxf(0.0, (t - 0.55) / 0.45)
	_draw_ghost_sprite(g_pos, g_rot, g_scale, g_alpha)
	_draw_particles()

func _draw_kirby_inhale() -> void:
	var dir_to_target = (to_pos - from_pos)
	var dist = dir_to_target.length()
	var n = dir_to_target.normalized() if dist > 1.0 else Vector2(1.0, 0.0)
	var perp = Vector2(-n.y, n.x)
	# Mouth sits cleanly below Kirby Cat's eyes (y + 25 on 128x128 sprite), nudged sideways/downward only
	var mouth_pos = from_pos + Vector2(n.x * 5.0, 25.0 + maxf(0.0, n.y * 4.0))

	if _elapsed < travel_duration:
		var p = clampf(_elapsed / maxf(0.01, travel_duration), 0.0, 1.0)
		# Open wide during 0..0.82, then snap shut on gulp 0.82..1.0
		var open_f: float
		if p < 0.18:
			open_f = p / 0.18
		elif p < 0.82:
			open_f = 1.0 + 0.08 * sin(p * 26.0)
		else:
			open_f = maxf(0.0, 1.0 - (p - 0.82) / 0.18)

		# 1. Curved wind suction ribbons flowing from target into Kirby's open mouth
		var ribbon_count = 4
		for r in range(ribbon_count):
			var spread = (float(r) - 1.5) * 28.0
			var pts = PackedVector2Array()
			var segs = 16
			for s in range(segs + 1):
				var u = float(s) / float(segs)
				var base_pt = to_pos.lerp(mouth_pos, u)
				var wave = sin(u * PI) * spread * (1.0 - u * 0.72)
				var flutter = sin(u * 10.0 - _elapsed * 22.0 + float(r) * 1.5) * 7.0 * (1.0 - u)
				pts.append(base_pt + perp * (wave + flutter))
			var col = Color("#FFF0F7", 0.55 * open_f) if r % 2 == 0 else Color("#F472B6", 0.62 * open_f)
			draw_polyline(pts, col, 4.5 if r % 2 == 0 else 6.0, true)

		# 2. Swirling stars/sparkles getting sucked straight into Kirby's mouth
		for st in _inhale_stars:
			var local_t = clampf((p - st["delay"]) / maxf(0.15, 0.85 - st["delay"]), 0.0, 1.0)
			if local_t <= 0.0 or local_t >= 1.0:
				continue
			var ease_in = local_t * local_t
			var start_p = to_pos + st["offset"]
			var cur = start_p.lerp(mouth_pos, ease_in) + perp * (sin(local_t * PI) * st["swirl_amp"] * (1.0 - ease_in))
			var sz = st["size"] * (1.0 - 0.65 * ease_in)
			var col: Color = st["color"]
			col.a = minf(1.0, local_t * 3.0) * (1.0 - maxf(0.0, (local_t - 0.85) / 0.15))
			if st["is_star"]:
				_draw_star(cur, sz, sz * 0.45, 5, _elapsed * 9.0, col)
			else:
				draw_circle(cur, sz * 0.5, col)

		# 3. Kirby's wide-open cute pink/crimson inhale mouth right on its face!
		if open_f > 0.04:
			var rx = 22.0 * open_f
			var ry = 19.0 * open_f
			# Puffed blush cheeks around the wide-open mouth
			draw_circle(from_pos + Vector2(-38.0, 17.0), 10.0 * open_f, Color("#FF74B8", 0.55 * open_f))
			draw_circle(from_pos + Vector2(38.0, 17.0), 10.0 * open_f, Color("#FF74B8", 0.55 * open_f))

			# Outer crimson rim & deep maroon interior
			var rim_pts = PackedVector2Array()
			var inner_pts = PackedVector2Array()
			for i in range(24):
				var a = TAU * float(i) / 24.0
				rim_pts.append(mouth_pos + Vector2(cos(a) * (rx + 3.0), sin(a) * (ry + 3.0)))
				inner_pts.append(mouth_pos + Vector2(cos(a) * rx, sin(a) * ry))

			# Rounded pink tongue sitting neatly in bottom half of mouth (simple non-crossing polygon!)
			var tongue_pts = PackedVector2Array()
			for i in range(15):
				var ta = PI * 0.12 + (PI * 0.76) * float(i) / 14.0 # right -> bottom -> left
				tongue_pts.append(mouth_pos + Vector2(cos(ta) * (rx * 0.80), sin(ta) * (ry * 0.86)))
			for i in range(1, 10):
				var u = float(i) / 10.0 # left -> right along arched upper edge of tongue
				var tx = lerpf(-rx * 0.74, rx * 0.74, u)
				var arch = -sin(u * PI) * (ry * 0.24)
				tongue_pts.append(mouth_pos + Vector2(tx, ry * 0.24 + arch))

			draw_colored_polygon(rim_pts, Color("#881337", 0.96))
			draw_colored_polygon(inner_pts, Color("#4C0519", 0.98))
			draw_colored_polygon(tongue_pts, Color("#FB7185", 0.98))
			# Cute tiny white suction ring in front of the mouth
			draw_arc(mouth_pos + n * 18.0, 13.0 * open_f, -0.8, 0.8, 10, Color(1.0, 1.0, 1.0, 0.65 * open_f), 3.0, true)
	else:
		# Transform star-burst pop right after gulp!
		var ht = clampf((_elapsed - travel_duration) / maxf(0.05, hold_duration), 0.0, 1.0)
		var ring_a = 1.0 - ht
		draw_arc(from_pos, 26.0 + ht * 88.0, 0.0, TAU, 30, Color("#F472B6", ring_a * 0.92), 7.0 * ring_a + 1.5, true)
		draw_arc(from_pos, 18.0 + ht * 64.0, 0.0, TAU, 26, Color("#FDE047", ring_a * 0.85), 4.0 * ring_a + 1.0, true)
		if ht < 0.45:
			var flash_a = 1.0 - (ht / 0.45)
			draw_circle(from_pos, 52.0 * (0.7 + 0.5 * (ht / 0.45)), Color(1.0, 0.82, 0.94, flash_a * 0.55))

	_draw_particles()

func _draw_ditto_transform() -> void:
	if _elapsed < travel_duration:
		var p = clampf(_elapsed / maxf(0.01, travel_duration), 0.0, 1.0)
		# Gentle shimmer ring around the target cat being mimicked (no suction!)
		var target_ring_a = sin(p * PI) * 0.72
		draw_arc(to_pos, 34.0 + p * 26.0, 0.0, TAU, 28, Color("#CB8EEB", target_ring_a), 4.5, true)
		draw_arc(to_pos, 24.0 + p * 16.0, 0.0, TAU, 22, Color("#F9A8D4", target_ring_a * 0.75), 2.5, true)

		# Bubbly wobbly Ditto goo cloud swelling right over CopyCat as it melts and morphs
		var swell = sin(p * PI * 0.85)
		var base_r = lerpf(24.0, 62.0, swell)
		var blob_a = clampf(p * 2.2, 0.0, 0.88)
		var lobe_count = 7
		for i in range(lobe_count):
			var a = TAU * float(i) / float(lobe_count) + _elapsed * 5.2
			var wobble = 1.0 + 0.16 * sin(_elapsed * 22.0 + float(i) * 1.9)
			var offset = Vector2(cos(a), sin(a)) * (base_r * 0.42 * wobble)
			var lobe_r = base_r * (0.46 if i % 2 == 0 else 0.38)
			var col = Color("#CB8EEB", blob_a) if i % 2 == 0 else Color("#DFB3F7", blob_a * 0.92)
			draw_circle(from_pos + offset, lobe_r, col)
		draw_circle(from_pos, base_r * 0.68, Color("#E9D5FF", blob_a * 0.95))
		draw_circle(from_pos + Vector2(-12.0, -10.0), base_r * 0.24, Color("#FFFFFF", blob_a * 0.52))
	else:
		# Poof! Morph complete — lavender & blush-pink shimmer rings radiate outward
		var ht = clampf((_elapsed - travel_duration) / maxf(0.05, hold_duration), 0.0, 1.0)
		var ring_a = 1.0 - ht
		draw_arc(from_pos, 28.0 + ht * 82.0, 0.0, TAU, 30, Color("#CB8EEB", ring_a * 0.90), 6.5 * ring_a + 1.5, true)
		draw_arc(from_pos, 18.0 + ht * 58.0, 0.0, TAU, 26, Color("#F9A8D4", ring_a * 0.82), 4.0 * ring_a + 1.0, true)
		if ht < 0.42:
			var flash_a = 1.0 - (ht / 0.42)
			draw_circle(from_pos, 54.0 * (0.75 + 0.45 * (ht / 0.42)), Color("#E9D5FF", flash_a * 0.58))

	_draw_particles()

func _draw_trampoline_swap() -> void:
	var total = travel_duration + hold_duration
	var t = clampf(_elapsed / maxf(0.05, total), 0.0, 1.0)

	# 1. Cartoon coiled spring + trampoline pad popping under the slot
	if _elapsed < 0.52:
		var st = clampf(_elapsed / 0.52, 0.0, 1.0)
		var sa = 1.0 - maxf(0.0, (st - 0.55) / 0.45)
		var bounce_h = 34.0 + sin(st * PI * 3.0) * 18.0 * (1.0 - st)
		var base_y = to_pos.y + 62.0
		var top_y = base_y - maxf(10.0, bounce_h)
		# Coiled zigzag spring
		var coil_pts = PackedVector2Array()
		var zigzags = 6
		for i in range(zigzags + 1):
			var u = float(i) / float(zigzags)
			var y = lerpf(base_y, top_y, u)
			var x = to_pos.x + (0.0 if (i == 0 or i == zigzags) else (-20.0 if i % 2 == 1 else 20.0))
			coil_pts.append(Vector2(x, y))
		draw_polyline(coil_pts, Color("#475569", sa * 0.95), 5.5, true)
		draw_polyline(coil_pts, Color("#CBD5E1", sa * 0.95), 2.5, true)
		# Red/cream trampoline pad at top of spring
		var pad_col = Color("#F59E0B", sa) if swap_to_star else Color("#EF4444", sa)
		draw_line(Vector2(to_pos.x - 46.0, top_y), Vector2(to_pos.x + 46.0, top_y), Color("#3B2314", sa), 11.0, true)
		draw_line(Vector2(to_pos.x - 42.0, top_y), Vector2(to_pos.x + 42.0, top_y), pad_col, 6.5, true)

	# 2. Old swapped-out cat rocketing straight upward off-screen!
	var g_pos = to_pos + _ghost_vel * _elapsed + Vector2(0.0, 420.0 * _elapsed * _elapsed)
	var g_rot = _ghost_spin * _elapsed
	var g_alpha = 1.0 - maxf(0.0, (t - 0.45) / 0.45)
	_draw_ghost_sprite(g_pos, g_rot, lerpf(1.0, 0.72, t), g_alpha)

	# 3. Golden star burst ring when landing a Star Cat
	if _elapsed < 0.46:
		var lt = clampf(_elapsed / 0.46, 0.0, 1.0)
		var ring_col = Color("#F5C542", (1.0 - lt) * 0.9) if swap_to_star else Color("#FFF7E8", (1.0 - lt) * 0.8)
		draw_arc(to_pos, 26.0 + lt * 78.0, 0.0, TAU, 28, ring_col, 6.0 * (1.0 - lt) + 1.5, true)

	_draw_particles()

func _draw_mute_note(center: Vector2, scale_f: float, alpha: float) -> void:
	var col_bg = Color(0.11, 0.25, 0.27, alpha * 0.92)
	var col_ring = Color("#5EEAD4", alpha)
	var col_slash = Color("#F87171", alpha)
	var r = 20.0 * scale_f
	draw_circle(center, r, col_bg)
	draw_arc(center, r, 0.0, TAU, 22, col_ring, 3.0, true)
	# Simple crisp musical note inside circle
	var note_col = Color("#F8FAFC", alpha)
	draw_circle(center + Vector2(-4.0, 5.0) * scale_f, 4.2 * scale_f, note_col)
	draw_line(center + Vector2(-0.5, 5.0) * scale_f, center + Vector2(-0.5, -8.5) * scale_f, note_col, 2.5 * scale_f, true)
	draw_line(center + Vector2(-0.5, -8.5) * scale_f, center + Vector2(7.5, -5.5) * scale_f, note_col, 3.0 * scale_f, true)
	# Crisp diagonal mute slash
	draw_line(center + Vector2(-r * 0.68, -r * 0.68), center + Vector2(r * 0.68, r * 0.68), col_slash, 3.8 * scale_f, true)

func _draw_silence_wave() -> void:
	var total = travel_duration + hold_duration
	var t = clampf(_elapsed / maxf(0.05, total), 0.0, 1.0)
	# 3 expanding concentric calm mint-teal "Shh!" ripples radiating from Librarian Cat
	for i in range(3):
		var rt = clampf((_elapsed - float(i) * 0.09) / 0.58, 0.0, 1.0)
		if rt <= 0.0 or rt >= 1.0:
			continue
		var a = (1.0 - rt) * 0.85
		draw_arc(from_pos, 26.0 + rt * 195.0, 0.0, TAU, 36, Color("#5EEAD4", a), 5.5 * (1.0 - rt) + 1.5, true)

	# Soft wave arcs & floating crossed-out mute badges popping on every silenced cat
	for target_pt in extra_targets:
		var reach_t = clampf(_elapsed / maxf(0.05, travel_duration), 0.0, 1.0)
		if reach_t < 1.0:
			var cur = from_pos.lerp(target_pt, reach_t)
			draw_circle(cur, 9.0, Color("#99F6E4", 0.85 * (1.0 - reach_t * 0.4)))
			draw_line(from_pos.lerp(target_pt, maxf(0.0, reach_t - 0.25)), cur, Color("#5EEAD4", 0.65), 4.0, true)
		else:
			var ht = clampf((_elapsed - travel_duration) / maxf(0.05, hold_duration), 0.0, 1.0)
			var pop_s = lerpf(0.55, 1.12, minf(1.0, ht * 4.5))
			var badge_a = 1.0 - maxf(0.0, (ht - 0.55) / 0.45)
			var badge_pos = target_pt + Vector2(0.0, -56.0 - ht * 22.0)
			draw_arc(target_pt, 28.0 + ht * 44.0, 0.0, TAU, 24, Color("#5EEAD4", (1.0 - ht) * 0.72), 3.5, true)
			_draw_mute_note(badge_pos, pop_s, badge_a)

	_draw_particles()

func _draw_hush_ring() -> void:
	var t = clampf(_elapsed / maxf(0.05, hold_duration), 0.0, 1.0)
	var a = 1.0 - t
	draw_arc(from_pos, 24.0 + t * 88.0, 0.0, TAU, 28, Color("#5EEAD4", a * 0.9), 5.5 * a + 1.5, true)
	draw_arc(from_pos, 14.0 + t * 56.0, 0.0, TAU, 24, Color("#A7F3D0", a * 0.7), 3.0 * a + 1.0, true)
	_draw_mute_note(from_pos + Vector2(0.0, -52.0 - t * 24.0), 0.95, 1.0 - maxf(0.0, (t - 0.5) / 0.5))
	_draw_particles()

func _draw_fetch_fisher() -> void:
	var total = travel_duration + hold_duration
	var fade_a = 1.0 - maxf(0.0, (_elapsed - travel_duration) / maxf(0.05, hold_duration))
	var cast_t = clampf(_elapsed / maxf(0.02, travel_duration), 0.0, 1.0)

	# Curved translucent fishing line from Fisher Cat to the fetched cat
	var pts = PackedVector2Array()
	var segs = 22
	for i in range(segs + 1):
		var u = (float(i) / float(segs)) * cast_t
		pts.append(_bezier(u))
	if pts.size() >= 2:
		draw_polyline(pts, Color(0.85, 0.95, 1.0, 0.82 * fade_a), 3.0, true)
		draw_polyline(pts, Color(1.0, 1.0, 1.0, 0.95 * fade_a), 1.4, true)

	# Cute red-and-white fishing bobber + golden hook at the tip
	var tip = _bezier(cast_t)
	if fade_a > 0.05:
		draw_arc(tip + Vector2(0, 12), 8.0, 0.0, PI, 12, Color("#F5C542", fade_a), 3.0, true)
		draw_circle(tip, 10.5, Color("#1E293B", fade_a))
		draw_circle(tip, 8.5, Color("#FFFFFF", fade_a))
		draw_arc(tip, 6.2, PI, TAU, 12, Color("#EF4444", fade_a), 5.5, true)

	if cast_t >= 1.0:
		var ht = clampf((_elapsed - travel_duration) / maxf(0.05, hold_duration), 0.0, 1.0)
		draw_arc(to_pos, 22.0 + ht * 68.0, 0.0, TAU, 24, Color("#38BDF8", (1.0 - ht) * 0.85), 4.5 * (1.0 - ht) + 1.0, true)
	_draw_particles()

func _draw_fetch_laser() -> void:
	var total = travel_duration + hold_duration
	var p = clampf(_elapsed / maxf(0.05, total), 0.0, 1.0)
	var fade_a = 1.0 - maxf(0.0, (p - 0.55) / 0.45)
	var beam_t = clampf(_elapsed / maxf(0.02, travel_duration * 0.7), 0.0, 1.0)
	# Zippy jittering red dot near target
	var jitter = Vector2(sin(_elapsed * 38.0) * 14.0, cos(_elapsed * 46.0) * 10.0) * (1.0 - p * 0.65)
	var dot_pos = from_pos.lerp(to_pos, beam_t) + jitter * beam_t

	# Vivid glowing red laser beam
	draw_line(from_pos, dot_pos, Color(1.0, 0.15, 0.18, 0.32 * fade_a), 12.0, true)
	draw_line(from_pos, dot_pos, Color(1.0, 0.25, 0.28, 0.88 * fade_a), 4.2, true)
	draw_line(from_pos, dot_pos, Color(1.0, 0.92, 0.92, 0.95 * fade_a), 1.6, true)

	# Glowing red laser pointer dot
	draw_circle(dot_pos, 18.0 * fade_a, Color(1.0, 0.12, 0.15, 0.35 * fade_a))
	draw_circle(dot_pos, 8.5, Color("#EF4444", fade_a))
	draw_circle(dot_pos, 4.0, Color("#FFFFFF", fade_a))
	_draw_particles()

func _draw_peek() -> void:
	var total = travel_duration + hold_duration
	var p = clampf(_elapsed / maxf(0.05, total), 0.0, 1.0)
	var a = 1.0 - maxf(0.0, (p - 0.45) / 0.55)
	var scan_t = clampf(_elapsed / maxf(0.02, travel_duration), 0.0, 1.0)
	var cur = from_pos.lerp(to_pos, scan_t)

	var col = Color("#F59E0B") if kind == EffectKind.PEEK_SUS else (Color("#38BDF8") if kind == EffectKind.PEEK_SPICE else Color("#34D399"))
	var glow = Color(col.r, col.g, col.b, 0.35 * a)
	var core = Color(col.r, col.g, col.b, 0.92 * a)
	# Dashed stealth/scan beam toward the door
	draw_line(from_pos, cur, glow, 10.0, true)
	draw_line(from_pos, cur, core, 3.2, true)

	# Magnifying-glass / radar ring popping at the door
	if scan_t >= 0.85:
		var rt = clampf((_elapsed - travel_duration * 0.85) / maxf(0.05, hold_duration), 0.0, 1.0)
		var ring_a = 1.0 - rt
		var r = 24.0 + rt * 52.0
		draw_arc(to_pos, r, 0.0, TAU, 26, Color(col.r, col.g, col.b, ring_a * 0.9), 4.5, true)
		if kind == EffectKind.PEEK_SPY:
			# Stealth crosshair sweep inside spyglass
			draw_line(to_pos + Vector2(-r * 0.65, 0), to_pos + Vector2(r * 0.65, 0), Color("#A7F3D0", ring_a * 0.8), 2.2, true)
			draw_line(to_pos + Vector2(0, -r * 0.65), to_pos + Vector2(0, r * 0.65), Color("#A7F3D0", ring_a * 0.8), 2.2, true)
		elif kind == EffectKind.PEEK_SPICE:
			# Luminous prescience inner ring & star gleam
			draw_arc(to_pos, r * 0.55, 0.0, TAU, 22, Color("#BAE6FD", ring_a * 0.85), 2.8, true)
			_draw_star(to_pos, 10.0 * (1.0 - rt * 0.4), 4.0 * (1.0 - rt * 0.4), 4, rt * 1.4, Color("#E0F2FE", ring_a * 0.95))
	_draw_particles()

func _draw_door_kick() -> void:
	var t = clampf(_elapsed / maxf(0.05, hold_duration), 0.0, 1.0)
	var g_pos = from_pos + _ghost_vel * _elapsed + Vector2(0.0, 880.0 * _elapsed * _elapsed)
	var g_rot = _ghost_spin * _elapsed
	var g_alpha = 1.0 - maxf(0.0, (t - 0.5) / 0.5)
	_draw_ghost_sprite(g_pos, g_rot, lerpf(0.95, 0.52, t), g_alpha)
	_draw_particles()

func _draw_fetch_vine() -> void:
	var fade_a = 1.0 - maxf(0.0, (_elapsed - travel_duration) / maxf(0.05, hold_duration))
	var cast_t = clampf(_elapsed / maxf(0.02, travel_duration), 0.0, 1.0)
	var delta = to_pos - from_pos
	var n = delta.normalized() if delta.length() > 1.0 else Vector2(0.0, -1.0)
	var perp = Vector2(-n.y, n.x)

	# Twin lush curving emerald vines whipping from Bulbasaur Cat to grab the fetched cat
	for v in range(2):
		var sign_v = -1.0 if v == 0 else 1.0
		var pts = PackedVector2Array()
		var segs = 22
		for i in range(segs + 1):
			var u = (float(i) / float(segs)) * cast_t
			var base = _bezier(u)
			var curl = sin(u * PI * 2.2 + float(v) * 1.4 - _elapsed * 8.0) * 14.0 * sin(u * PI)
			pts.append(base + perp * (sign_v * 10.0 * sin(u * PI) + curl))
		if pts.size() >= 2:
			draw_polyline(pts, Color("#14532D", 0.92 * fade_a), 9.5, true)
			draw_polyline(pts, Color("#22C55E", 0.96 * fade_a), 5.5, true)
			draw_polyline(pts, Color("#86EFAC", 0.85 * fade_a), 2.0, true)
			# Tiny cute leaves sprouting along the vine
			for li in [6, 12, 18]:
				if li < pts.size():
					var lp = pts[li]
					var leaf_dir = (perp * sign_v + n * 0.35).normalized()
					var leaf_tip = lp + leaf_dir * 16.0
					var side = Vector2(-leaf_dir.y, leaf_dir.x) * 6.0
					draw_colored_polygon(PackedVector2Array([lp, lp + leaf_dir * 8.0 + side, leaf_tip, lp + leaf_dir * 8.0 - side]), Color("#16A34A", 0.95 * fade_a))

	# Leafy grab wrap ring around fetched cat on arrival
	if cast_t >= 0.88:
		var ht = clampf((_elapsed - travel_duration * 0.88) / maxf(0.05, hold_duration), 0.0, 1.0)
		var ring_a = (1.0 - ht) * 0.92
		draw_arc(to_pos, 48.0 - ht * 8.0, 0.0, TAU, 26, Color("#15803D", ring_a), 7.5, true)
		draw_arc(to_pos, 48.0 - ht * 8.0, 0.0, TAU, 26, Color("#4ADE80", ring_a), 3.8, true)
	_draw_particles()

func _draw_pokeball(center: Vector2, radius: float, rot: float, alpha: float) -> void:
	draw_set_transform(center, rot, Vector2.ONE)
	var rim = Color("#231815", alpha)
	var red = Color("#EF4444", alpha)
	var white = Color("#FFFBF2", alpha)
	# Outer dark rim
	draw_circle(Vector2.ZERO, radius + 3.0, rim)
	# Bottom white hemisphere
	draw_circle(Vector2.ZERO, radius, white)
	# Top red hemisphere
	var top_pts = PackedVector2Array()
	for i in range(19):
		var a = PI + PI * float(i) / 18.0
		top_pts.append(Vector2(cos(a) * radius, sin(a) * radius))
	draw_colored_polygon(top_pts, red)
	# Gloss highlight on top red dome
	draw_circle(Vector2(-radius * 0.34, -radius * 0.38), radius * 0.22, Color(1.0, 0.85, 0.85, alpha * 0.65))
	# Center black band & white Pokeball button
	draw_line(Vector2(-radius, 0.0), Vector2(radius, 0.0), rim, maxf(3.5, radius * 0.24), true)
	draw_circle(Vector2.ZERO, radius * 0.34, rim)
	draw_circle(Vector2.ZERO, radius * 0.20, white)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_pokeball_summon() -> void:
	if _elapsed < travel_duration:
		var p = clampf(_elapsed / maxf(0.01, travel_duration), 0.0, 1.0)
		var ball_pos = _bezier(p)
		# Trailing red-and-white energy streak behind thrown Pokeball
		var trail_pts = PackedVector2Array()
		for i in range(10):
			var u = maxf(0.0, p - float(9 - i) * 0.032)
			trail_pts.append(_bezier(u))
		if trail_pts.size() >= 2:
			draw_polyline(trail_pts, Color("#EF4444", 0.45), 11.0, true)
			draw_polyline(trail_pts, Color("#FFFFFF", 0.80), 4.5, true)
		var bounce_r = 18.0 * (1.0 + 0.14 * sin(p * PI))
		_draw_pokeball(ball_pos, bounce_r, p * TAU * 2.2, 1.0)
	else:
		# Classic bright red-white Pokeball summon burst + Pokemon-tinted aura ring!
		var ht = clampf((_elapsed - travel_duration) / maxf(0.05, hold_duration), 0.0, 1.0)
		var a = 1.0 - ht
		if ht < 0.42:
			var flash_a = 1.0 - (ht / 0.42)
			draw_circle(to_pos, 58.0 * (0.65 + 0.65 * (ht / 0.42)), Color(1.0, 0.92, 0.92, flash_a * 0.82))
			draw_circle(to_pos, 38.0 * (0.8 + 0.4 * (ht / 0.42)), Color(1.0, 0.30, 0.30, flash_a * 0.55))
		draw_arc(to_pos, 26.0 + ht * 86.0, 0.0, TAU, 30, Color(accent_color.r, accent_color.g, accent_color.b, a * 0.95), 7.0 * a + 1.5, true)
		draw_arc(to_pos, 18.0 + ht * 58.0, 0.0, TAU, 26, Color(1.0, 1.0, 1.0, a * 0.88), 4.0 * a + 1.0, true)
	_draw_particles()

func _draw_tnr_release() -> void:
	var total = travel_duration + hold_duration
	var t = clampf(_elapsed / maxf(0.05, total), 0.0, 1.0)
	var release_t = clampf((_elapsed - travel_duration) / maxf(0.05, hold_duration), 0.0, 1.0)

	# 1. Trapped cat gently lifts & hops away cleanly after brief cage capture flash
	if _elapsed < travel_duration:
		var ct = clampf(_elapsed / maxf(0.01, travel_duration), 0.0, 1.0)
		_draw_ghost_sprite(to_pos, sin(ct * PI * 3.0) * 0.08, 1.0 - 0.08 * ct, 1.0)
		var half_w = 54.0
		var half_h = 46.0
		var cage_rect = Rect2(to_pos - Vector2(half_w, half_h), Vector2(half_w * 2.0, half_h * 2.0))
		var bar_a = clampf(ct * 1.8, 0.0, 0.95)
		draw_rect(cage_rect, Color("#CBD5E1", bar_a), false, 5.0)
		for bi in range(1, 5):
			var bx = cage_rect.position.x + cage_rect.size.x * float(bi) / 5.0
			draw_line(Vector2(bx, cage_rect.position.y), Vector2(bx, cage_rect.end.y), Color("#94A3B8", bar_a), 4.0, true)
	else:
		var pos = to_pos + _ghost_vel * (release_t * 0.55) + Vector2(0.0, 320.0 * release_t * release_t * 0.35)
		var alpha = clampf(1.0 - release_t * 1.15, 0.0, 1.0)
		var sc = maxf(0.25, 0.92 * (1.0 - release_t * 0.65))
		_draw_ghost_sprite(pos, _ghost_spin * release_t * 0.25, sc, alpha)
		# Expanding emerald release ring
		var ring_a = (1.0 - release_t) * 0.85
		draw_arc(to_pos, 32.0 + release_t * 72.0, 0.0, TAU, 28, Color("#34D399", ring_a), 5.0 * (1.0 - release_t) + 1.5, true)

	_draw_particles()

func _draw_bug_catch() -> void:
	var release_t = clampf((_elapsed - travel_duration) / maxf(0.05, hold_duration), 0.0, 1.0)
	if _elapsed < travel_duration:
		var ct = clampf(_elapsed / maxf(0.01, travel_duration), 0.0, 1.0)
		_draw_ghost_sprite(to_pos, sin(ct * PI * 3.0) * 0.09, 1.0 - 0.08 * ct, 1.0)
		var rim_a = clampf(ct * 1.9, 0.0, 0.95)
		var rim_r = 52.0 - 6.0 * ct
		# Wooden net handle angling from caster side toward target
		var handle_dir = (from_pos - to_pos).normalized()
		if handle_dir.length() < 0.1:
			handle_dir = Vector2(-0.7, 0.7).normalized()
		draw_line(to_pos + handle_dir * rim_r, to_pos + handle_dir * (rim_r + 58.0), Color("#A16207", rim_a), 8.0, true)
		draw_line(to_pos + handle_dir * rim_r, to_pos + handle_dir * (rim_r + 58.0), Color("#D97706", rim_a), 4.0, true)
		# Mint butterfly net hoop + light cross-mesh
		draw_circle(to_pos, rim_r, Color("#5CE1A8", rim_a * 0.18))
		for mi in range(-2, 3):
			var off = float(mi) * 16.0
			var half_span = sqrt(maxf(0.0, rim_r * rim_r - off * off))
			draw_line(to_pos + Vector2(off, -half_span), to_pos + Vector2(off, half_span), Color("#A7F3D0", rim_a * 0.55), 2.0, true)
			draw_line(to_pos + Vector2(-half_span, off), to_pos + Vector2(half_span, off), Color("#A7F3D0", rim_a * 0.55), 2.0, true)
		draw_arc(to_pos, rim_r, 0.0, TAU, 28, Color("#10B981", rim_a), 5.5, true)
		draw_arc(to_pos, rim_r, 0.0, TAU, 28, Color("#6EE7B7", rim_a), 2.5, true)
	else:
		var pos = to_pos + _ghost_vel * (release_t * 0.58) + Vector2(0.0, 340.0 * release_t * release_t * 0.35)
		var alpha = clampf(1.0 - release_t * 1.15, 0.0, 1.0)
		var sc = maxf(0.28, 0.94 * (1.0 - release_t * 0.60))
		_draw_ghost_sprite(pos, _ghost_spin * release_t * 0.28, sc, alpha)
		var ring_a = (1.0 - release_t) * 0.88
		draw_arc(to_pos, 32.0 + release_t * 76.0, 0.0, TAU, 28, Color("#5CE1A8", ring_a), 5.0 * (1.0 - release_t) + 1.5, true)
	_draw_particles()

func _draw() -> void:
	match kind:
		EffectKind.BOOT_POLICE, EffectKind.BOOT_KNIFE, EffectKind.BOOT_HERO, EffectKind.BOOT_WATERGUN, EffectKind.BOOT_GENERIC:
			_draw_boot()
		EffectKind.KIRBY_INHALE:
			_draw_kirby_inhale()
		EffectKind.DITTO_TRANSFORM:
			_draw_ditto_transform()
		EffectKind.TRAMPOLINE_SWAP:
			_draw_trampoline_swap()
		EffectKind.SILENCE_WAVE:
			_draw_silence_wave()
		EffectKind.HUSH_RING:
			_draw_hush_ring()
		EffectKind.FETCH_FISHER:
			_draw_fetch_fisher()
		EffectKind.FETCH_LASER:
			_draw_fetch_laser()
		EffectKind.FETCH_VINE:
			_draw_fetch_vine()
		EffectKind.PEEK_SUS, EffectKind.PEEK_SPY, EffectKind.PEEK_SPICE:
			_draw_peek()
		EffectKind.DOOR_KICK:
			_draw_door_kick()
		EffectKind.POKEBALL_SUMMON:
			_draw_pokeball_summon()
		EffectKind.TNR_RELEASE:
			_draw_tnr_release()
		EffectKind.BUG_CATCH:
			_draw_bug_catch()
