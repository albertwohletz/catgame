extends Node2D

const UIStyle = preload("res://ui_style.gd")

enum EffectKind { WITCH_SPELL, PHOTO_FLASH, COFFEE_CUP, COFFEE_STEAM, MARACAS_SHAKE, GAMBLE_DIE, GAMBLE_2D6_DICE }

signal impact

var kind: int = EffectKind.WITCH_SPELL
var from_pos: Vector2 = Vector2.ZERO
var to_pos: Vector2 = Vector2.ZERO
var travel_duration: float = 0.34
var hold_duration: float = 0.85
var start_delay: float = 0.0
var is_self_cast: bool = false
var polaroid_texture: Texture2D = null
var polaroid_side: float = 1.0 # +1 right, -1 left
var polaroid_pop: int = 0
var polaroid_cash: int = 0
var has_polaroid_scores: bool = false
var gamble_die_roll: int = 1
var gamble_die_roll_2: int = 1
var gamble_outcome: String = ""
var gamble_2d6_badge_text: String = ""
var gamble_cash_delta: int = 0
var gamble_ghost_tex: Texture2D = null

var _elapsed: float = 0.0
var _active_time: float = 0.0
var _impact_emitted: bool = false
var _ctrl_pos: Vector2 = Vector2.ZERO
var _trail_points: Array[Vector2] = []
var _trail_points_2: Array[Vector2] = []
var _particles: Array[Dictionary] = []
var _float_label: Label = null
var _polaroid_font: Font = null
var _die_floor_y: float = 840.0
var _die_hit_x: float = 860.0
var _die_land_x: float = 1020.0
var _die2_hit_x: float = 920.0
var _die2_land_x: float = 1090.0
var _die_dir: float = 1.0
var _die_bounce1_emitted: bool = false
var _die_bounce2_emitted: bool = false

static func create_witch_spell(p_from: Vector2, p_to: Vector2, p_travel: float = 0.34, p_hold: float = 0.85) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.WITCH_SPELL
	fx.from_pos = p_from
	fx.to_pos = p_to
	fx.travel_duration = maxf(0.03, p_travel)
	fx.hold_duration = maxf(0.12, p_hold)
	fx.is_self_cast = p_from.distance_to(p_to) < 16.0
	fx.z_index = 965
	fx.add_to_group("cat_ability_effects")
	return fx

static func create_photo_flash(
	p_from: Vector2,
	p_to: Vector2,
	p_tex: Texture2D,
	p_snap_dur: float = 0.16,
	p_hold: float = 1.15,
	p_pop: int = 0,
	p_cash: int = 0,
	p_show_scores: bool = false
) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.PHOTO_FLASH
	fx.from_pos = p_from
	fx.to_pos = p_to
	fx.polaroid_texture = p_tex
	fx.polaroid_pop = p_pop
	fx.polaroid_cash = p_cash
	fx.has_polaroid_scores = p_show_scores
	fx.travel_duration = maxf(0.03, p_snap_dur)
	fx.hold_duration = maxf(0.18, p_hold)
	fx.polaroid_side = 1.0 if p_to.x < 1200.0 else -1.0
	fx.z_index = 970
	fx.add_to_group("cat_ability_effects")
	return fx

func set_polaroid_scores(p_pop: int, p_cash: int) -> void:
	polaroid_pop = p_pop
	polaroid_cash = p_cash
	has_polaroid_scores = true
	queue_redraw()

static func format_polaroid_score_parts(p_pop: int, p_cash: int) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	if p_pop != 0:
		parts.append({
			"text": ("+%d" % p_pop) if p_pop > 0 else str(p_pop),
			"kind": "pop",
		})
	if p_cash != 0:
		parts.append({
			"text": ("+%d" % p_cash) if p_cash > 0 else str(p_cash),
			"kind": "cash",
		})
	if parts.is_empty():
		parts.append({"text": "0", "kind": "pop"})
		parts.append({"text": "0", "kind": "cash"})
	return parts

static func create_coffee_cup(p_from: Vector2, p_to: Vector2, p_travel: float = 0.38, p_hold: float = 0.65, p_delay: float = 0.0) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.COFFEE_CUP
	fx.from_pos = p_from
	fx.to_pos = p_to
	fx.travel_duration = maxf(0.03, p_travel)
	fx.hold_duration = maxf(0.12, p_hold)
	fx.start_delay = maxf(0.0, p_delay)
	fx.z_index = 965
	fx.add_to_group("cat_ability_effects")
	return fx

static func create_coffee_steam(p_pos: Vector2, p_hold: float = 0.65) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.COFFEE_STEAM
	fx.from_pos = p_pos
	fx.to_pos = p_pos
	fx.travel_duration = 0.01
	fx.hold_duration = maxf(0.15, p_hold)
	fx.z_index = 965
	fx.add_to_group("cat_ability_effects")
	return fx

static func create_maracas_shake(p_pos: Vector2, p_hold: float = 0.78) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.MARACAS_SHAKE
	fx.from_pos = p_pos
	fx.to_pos = p_pos
	fx.travel_duration = 0.01
	fx.hold_duration = maxf(0.18, p_hold)
	fx.z_index = 965
	fx.add_to_group("cat_ability_effects")
	return fx

static func create_gamble_die(
	p_from: Vector2,
	p_to: Vector2,
	p_die_roll: int,
	p_outcome: String,
	p_cash_delta: int = 0,
	p_ghost_tex: Texture2D = null,
	p_roll_dur: float = 0.96,
	p_hold: float = 0.95
) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.GAMBLE_DIE
	fx.from_pos = p_from
	fx.to_pos = p_to
	fx.gamble_die_roll = clampi(p_die_roll, 1, 6)
	fx.gamble_outcome = p_outcome
	fx.gamble_cash_delta = p_cash_delta
	fx.gamble_ghost_tex = p_ghost_tex
	fx.travel_duration = maxf(0.16, p_roll_dur)
	fx.hold_duration = maxf(0.28, p_hold)
	fx._die_floor_y = clampf(maxf(p_from.y, p_to.y) + 145.0, 740.0, 910.0)
	fx._die_dir = 1.0 if p_from.x < 960.0 else -1.0
	fx._die_hit_x = clampf(p_from.x + fx._die_dir * 195.0, 280.0, 1640.0)
	fx._die_land_x = clampf(fx._die_hit_x + fx._die_dir * 160.0, 240.0, 1680.0)
	fx.z_index = 972
	fx.add_to_group("cat_ability_effects")
	return fx

static func create_gamble_2d6_dice(
	p_from: Vector2,
	p_d1: int,
	p_d2: int,
	p_outcome: String,
	p_badge_text: String,
	p_roll_dur: float = 0.94,
	p_hold: float = 1.05
) -> Node2D:
	var fx = new()
	fx.kind = EffectKind.GAMBLE_2D6_DICE
	fx.from_pos = p_from
	fx.to_pos = p_from
	fx.gamble_die_roll = clampi(p_d1, 1, 6)
	fx.gamble_die_roll_2 = clampi(p_d2, 1, 6)
	fx.gamble_outcome = p_outcome
	fx.gamble_2d6_badge_text = p_badge_text
	fx.travel_duration = maxf(0.16, p_roll_dur)
	fx.hold_duration = maxf(0.32, p_hold)
	fx._die_floor_y = clampf(p_from.y + 145.0, 740.0, 910.0)
	fx._die_dir = 1.0 if p_from.x < 960.0 else -1.0
	var center_hit_x: float = clampf(p_from.x + fx._die_dir * 190.0, 320.0, 1600.0)
	var center_land_x: float = clampf(center_hit_x + fx._die_dir * 155.0, 300.0, 1620.0)
	fx._die_hit_x = center_hit_x - 38.0
	fx._die_land_x = center_land_x - 36.0
	fx._die2_hit_x = center_hit_x + 38.0
	fx._die2_land_x = center_land_x + 36.0
	fx.z_index = 972
	fx.add_to_group("cat_ability_effects")
	return fx

func _ready() -> void:
	_compute_control_point()
	if kind == EffectKind.PHOTO_FLASH:
		_polaroid_font = UIStyle.get_font()
	elif kind == EffectKind.COFFEE_STEAM:
		_spawn_steam_puff(from_pos, 6)
		_impact_emitted = true
	elif kind == EffectKind.MARACAS_SHAKE:
		_spawn_maracas_burst()
		_impact_emitted = true
	queue_redraw()

func _compute_control_point() -> void:
	var mid = (from_pos + to_pos) * 0.5
	var delta = to_pos - from_pos
	var dist = delta.length()
	if kind == EffectKind.COFFEE_CUP:
		# High playful lob arc; if stacked vertically, swing right into open room too
		var lift = clampf(dist * 0.42 + 75.0, 95.0, 210.0)
		var side_x = clampf(dist * 0.55, 85.0, 150.0) if absf(delta.x) < 64.0 else 0.0
		_ctrl_pos = mid + Vector2(side_x, -lift)
	else:
		if absf(delta.x) < 64.0:
			_ctrl_pos = mid + Vector2(clampf(dist * 0.65, 92.0, 160.0), 0.0)
		else:
			_ctrl_pos = mid + Vector2(0.0, -clampf(dist * 0.30, 65.0, 130.0))

func _bezier(t: float) -> Vector2:
	var u = 1.0 - t
	return u * u * from_pos + 2.0 * u * t * _ctrl_pos + t * t * to_pos

func _spawn_witch_burst() -> void:
	var colors = [Color("#C084FC"), Color("#A855F7"), Color("#F5C542"), Color("#FDE68A"), Color("#E879F9")]
	var count = 10
	for i in range(count):
		var angle = (TAU * float(i) / float(count)) + randf_range(-0.2, 0.2)
		var speed = randf_range(75.0, 155.0)
		_particles.append({
			"kind": "star",
			"pos": to_pos + Vector2(cos(angle), sin(angle)) * randf_range(12.0, 26.0),
			"vel": Vector2(cos(angle), sin(angle)) * speed + Vector2(0.0, -24.0),
			"age": 0.0,
			"life": randf_range(0.55, 0.85) * (0.65 if travel_duration < 0.2 else 1.0),
			"size": randf_range(9.0, 16.0),
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-4.5, 4.5),
			"color": colors[i % colors.size()],
		})

	# Floating "+1 Pop" badge rising cleanly off the buffed cat
	_float_label = Label.new()
	_float_label.text = "+1 Pop"
	_float_label.z_index = 980
	_float_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.style_pop_label(_float_label, 30, 5)
	_float_label.position = to_pos + Vector2(-72.0, -56.0)
	_float_label.size = Vector2(144.0, 40.0)
	add_child(_float_label)

	var float_dur = maxf(0.28, hold_duration)
	var tw = create_tween().set_parallel(true)
	tw.tween_property(_float_label, "position:y", to_pos.y - 118.0, float_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_float_label, "modulate:a", 0.0, float_dur * 0.45).set_delay(float_dur * 0.55)

func _spawn_photo_sparkles() -> void:
	var polaroid_center = _get_polaroid_center(1.0)
	var colors = [Color("#FFFFFF"), Color("#FFF7E8"), Color("#F5C542"), Color("#BAE6FD")]
	for i in range(8):
		var angle = (TAU * float(i) / 8.0) + randf_range(-0.2, 0.2)
		var origin = to_pos if i < 4 else polaroid_center
		var speed = randf_range(55.0, 125.0)
		_particles.append({
			"kind": "star",
			"pos": origin + Vector2(cos(angle), sin(angle)) * randf_range(24.0, 44.0),
			"vel": Vector2(cos(angle), sin(angle)) * speed,
			"age": 0.0,
			"life": randf_range(0.45, 0.72) * (0.65 if travel_duration < 0.1 else 1.0),
			"size": randf_range(8.0, 14.0),
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-3.0, 3.0),
			"color": colors[i % colors.size()],
		})

func _spawn_steam_puff(origin: Vector2, count: int = 6) -> void:
	for i in range(count):
		var spread = randf_range(-34.0, 34.0)
		_particles.append({
			"kind": "steam",
			"pos": origin + Vector2(spread, randf_range(-36.0, -10.0)),
			"vel": Vector2(randf_range(-18.0, 18.0), randf_range(-78.0, -42.0)),
			"age": 0.0,
			"life": randf_range(0.50, 0.80) * (0.65 if hold_duration < 0.3 else 1.0),
			"size": randf_range(12.0, 22.0),
			"phase": randf_range(0.0, TAU),
			"color": Color("#FFF7E8"),
		})

func _spawn_coffee_impact_burst() -> void:
	_spawn_steam_puff(to_pos, 5)
	var spark_colors = [Color("#F5C542"), Color("#FFE066"), Color("#38BDF8"), Color("#FFF7E8")]
	for i in range(8):
		var angle = (TAU * float(i) / 8.0) + randf_range(-0.2, 0.2)
		var speed = randf_range(70.0, 145.0)
		_particles.append({
			"kind": "star",
			"pos": to_pos + Vector2(cos(angle), sin(angle)) * randf_range(14.0, 28.0),
			"vel": Vector2(cos(angle), sin(angle)) * speed + Vector2(0.0, -20.0),
			"age": 0.0,
			"life": randf_range(0.48, 0.74) * (0.65 if travel_duration < 0.2 else 1.0),
			"size": randf_range(8.0, 13.0),
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-5.0, 5.0),
			"color": spark_colors[i % spark_colors.size()],
		})

func _spawn_maracas_burst() -> void:
	var note_colors = [Color("#EF4444"), Color("#F5C542"), Color("#2ECC71"), Color("#FB7185")]
	for i in range(6):
		var angle = -PI * 0.92 + (PI * 0.84) * (float(i) / 5.0) + randf_range(-0.18, 0.18)
		var speed = randf_range(80.0, 150.0)
		_particles.append({
			"kind": "note",
			"pos": to_pos + Vector2(cos(angle), sin(angle)) * randf_range(16.0, 30.0),
			"vel": Vector2(cos(angle), sin(angle)) * speed + Vector2(0.0, -34.0),
			"age": 0.0,
			"life": randf_range(0.52, 0.82) * (0.65 if hold_duration < 0.35 else 1.0),
			"size": randf_range(10.0, 15.0),
			"rot": randf_range(-0.28, 0.28),
			"spin": randf_range(-2.2, 2.2),
			"color": note_colors[i % note_colors.size()],
		})

	var spark_colors = [Color("#2ECC71"), Color("#F5C542"), Color("#FFE066"), Color("#86EFAC")]
	for i in range(6):
		var angle = (TAU * float(i) / 6.0) + randf_range(-0.25, 0.25)
		var speed = randf_range(75.0, 145.0)
		_particles.append({
			"kind": "star",
			"pos": to_pos + Vector2(cos(angle), sin(angle)) * randf_range(12.0, 24.0),
			"vel": Vector2(cos(angle), sin(angle)) * speed + Vector2(0.0, -20.0),
			"age": 0.0,
			"life": randf_range(0.45, 0.72) * (0.65 if hold_duration < 0.35 else 1.0),
			"size": randf_range(8.0, 13.0),
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-5.0, 5.0),
			"color": spark_colors[i % spark_colors.size()],
		})

	_float_label = Label.new()
	_float_label.text = "+$%d" % Cat.MARACAS_SHAKE_CASH
	_float_label.z_index = 980
	_float_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.style_cash_label(_float_label, 32, 5)
	_float_label.position = to_pos + Vector2(-72.0, -58.0)
	_float_label.size = Vector2(144.0, 42.0)
	add_child(_float_label)

	var float_dur = maxf(0.28, hold_duration)
	var tw = create_tween().set_parallel(true)
	tw.tween_property(_float_label, "position:y", to_pos.y - 122.0, float_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_float_label, "modulate:a", 0.0, float_dur * 0.45).set_delay(float_dur * 0.55)

func _get_polaroid_center(pop_t: float) -> Vector2:
	var end_offset = Vector2(polaroid_side * 108.0, -24.0)
	var start_offset = Vector2(polaroid_side * 24.0, 8.0)
	# Overshoot spring out
	var eased = 1.0 + 1.4 * pow(pop_t - 1.0, 3.0) + 0.4 * pow(pop_t - 1.0, 2.0)
	return to_pos + start_offset.lerp(end_offset, eased)

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < start_delay:
		return

	_active_time += delta

	# Travel-phase trail particle emission
	if kind == EffectKind.WITCH_SPELL and _active_time < travel_duration:
		var t = clampf(_active_time / travel_duration, 0.0, 1.0)
		var orb_pos = _get_witch_orb_pos(t)
		_trail_points.append(orb_pos)
		if _trail_points.size() > 18:
			_trail_points.pop_front()
		if randf() < 0.65:
			_particles.append({
				"kind": "star",
				"pos": orb_pos + Vector2(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0)),
				"vel": Vector2(randf_range(-24.0, 24.0), randf_range(-35.0, 10.0)),
				"age": 0.0,
				"life": randf_range(0.24, 0.42),
				"size": randf_range(5.0, 9.0),
				"rot": randf_range(0.0, TAU),
				"spin": randf_range(-4.0, 4.0),
				"color": Color("#E879F9") if randf() < 0.55 else Color("#FDE68A"),
			})
	elif kind == EffectKind.COFFEE_CUP and _active_time < travel_duration:
		var t = clampf(_active_time / travel_duration, 0.0, 1.0)
		var cup_pos = _bezier(t)
		if randf() < 0.55:
			_particles.append({
				"kind": "steam",
				"pos": cup_pos + Vector2(randf_range(-6.0, 6.0), -16.0),
				"vel": Vector2(randf_range(-12.0, 12.0), randf_range(-42.0, -20.0)),
				"age": 0.0,
				"life": randf_range(0.28, 0.48),
				"size": randf_range(7.0, 13.0),
				"phase": randf_range(0.0, TAU),
				"color": Color("#FFF7E8"),
			})
	elif (kind == EffectKind.GAMBLE_DIE or kind == EffectKind.GAMBLE_2D6_DICE) and _active_time < travel_duration:
		var t = clampf(_active_time / travel_duration, 0.0, 1.0)
		var ds: Dictionary = _get_gamble_die_state(t)
		if t < 0.42:
			_trail_points.append(ds["pos"])
			if _trail_points.size() > 14:
				_trail_points.pop_front()
			if kind == EffectKind.GAMBLE_2D6_DICE:
				var ds2: Dictionary = _get_gamble_die_state_custom(t, _die2_hit_x, _die2_land_x, gamble_die_roll_2, -_die_dir, 28.0)
				_trail_points_2.append(ds2["pos"])
				if _trail_points_2.size() > 14:
					_trail_points_2.pop_front()
		if not _die_bounce1_emitted and t >= 0.42:
			_die_bounce1_emitted = true
			_spawn_die_bounce_puff(Vector2(_die_hit_x, _die_floor_y + 20.0), 6)
			if kind == EffectKind.GAMBLE_2D6_DICE:
				_spawn_die_bounce_puff(Vector2(_die2_hit_x, _die_floor_y + 20.0), 5)
		if not _die_bounce2_emitted and t >= 0.64:
			_die_bounce2_emitted = true
			var mid_x: float = lerpf(_die_hit_x, _die_land_x, 0.52)
			_spawn_die_bounce_puff(Vector2(mid_x, _die_floor_y + 20.0), 4)
			if kind == EffectKind.GAMBLE_2D6_DICE:
				var mid_x2: float = lerpf(_die2_hit_x, _die2_land_x, 0.52)
				_spawn_die_bounce_puff(Vector2(mid_x2, _die_floor_y + 20.0), 4)

	# Impact trigger
	if not _impact_emitted and _active_time >= travel_duration:
		_impact_emitted = true
		match kind:
			EffectKind.WITCH_SPELL:
				_spawn_witch_burst()
			EffectKind.PHOTO_FLASH:
				_spawn_photo_sparkles()
			EffectKind.COFFEE_CUP:
				_spawn_coffee_impact_burst()
			EffectKind.GAMBLE_DIE:
				_spawn_gamble_die_result_burst()
			EffectKind.GAMBLE_2D6_DICE:
				_spawn_gamble_2d6_result_burst()
		impact.emit()

	# Update particles
	var alive: Array[Dictionary] = []
	for p in _particles:
		p["age"] += delta
		if p["age"] < p["life"]:
			if p["kind"] == "steam":
				var sway = sin(p["age"] * 8.0 + p["phase"]) * 18.0
				p["pos"] += (p["vel"] + Vector2(sway, 0.0)) * delta
				p["size"] += 12.0 * delta
			else:
				p["pos"] += p["vel"] * delta
				p["vel"] *= pow(0.28, delta)
				p["rot"] += p["spin"] * delta
			alive.append(p)
	_particles = alive

	queue_redraw()

	if _active_time >= travel_duration + hold_duration and _particles.is_empty():
		queue_free()

func _get_witch_orb_pos(t: float) -> Vector2:
	if is_self_cast:
		var angle = t * TAU * 1.4 - PI * 0.5
		var rad = lerpf(78.0, 8.0, t)
		return to_pos + Vector2(cos(angle), sin(angle)) * rad
	var eased = 1.0 - pow(1.0 - t, 2.5)
	return _bezier(eased)

func _draw_star(center: Vector2, outer_r: float, fill: Color, outline: Color, alpha: float, rot: float = 0.0) -> void:
	if outer_r <= 1.0 or alpha <= 0.01:
		return
	var inner_r = outer_r * 0.42
	var pts_out = PackedVector2Array()
	var pts_in = PackedVector2Array()
	for i in range(8):
		var a = rot + (PI * 0.25) * float(i)
		var r = outer_r if (i % 2 == 0) else inner_r
		pts_out.append(center + Vector2(cos(a), sin(a)) * (r * 1.24))
		pts_in.append(center + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts_out, Color(outline.r, outline.g, outline.b, outline.a * alpha))
	draw_colored_polygon(pts_in, Color(fill.r, fill.g, fill.b, fill.a * alpha))

func _draw_coffee_mug(center: Vector2, scale_f: float, rot: float, alpha: float) -> void:
	var xform = Transform2D(rot, Vector2(scale_f, scale_f), 0.0, center)
	draw_set_transform_matrix(xform)

	var wood = Color(0.29, 0.17, 0.10, alpha)
	var cream = Color(1.0, 0.97, 0.91, alpha)
	var cream_shade = Color(0.92, 0.85, 0.74, alpha)
	var coffee = Color(0.32, 0.17, 0.08, alpha)
	var foam = Color(0.98, 0.92, 0.80, alpha)

	# Handle (right side)
	draw_arc(Vector2(17.0, 2.0), 10.0, -PI * 0.45, PI * 0.45, 14, wood, 6.5, true)
	draw_arc(Vector2(17.0, 2.0), 10.0, -PI * 0.45, PI * 0.45, 14, cream, 3.2, true)

	# Mug body with rounded cozy outline
	var body_out = PackedVector2Array([
		Vector2(-19, -14), Vector2(19, -14), Vector2(16, 17), Vector2(10, 21), Vector2(-10, 21), Vector2(-16, 17)
	])
	var body_in = PackedVector2Array([
		Vector2(-16, -12), Vector2(16, -12), Vector2(13.5, 15), Vector2(8.5, 18.5), Vector2(-8.5, 18.5), Vector2(-13.5, 15)
	])
	var shade_strip = PackedVector2Array([
		Vector2(4, -10), Vector2(15, -10), Vector2(13, 14.5), Vector2(8, 18), Vector2(3, 18)
	])
	draw_colored_polygon(body_out, wood)
	draw_colored_polygon(body_in, cream)
	draw_colored_polygon(shade_strip, cream_shade)

	# Cute terracotta band stripe on mug
	draw_line(Vector2(-14, 3), Vector2(14, 3), Color(0.84, 0.48, 0.24, alpha), 5.0, true)

	# Dark espresso top rim + latte foam swirl
	var rim_pts = PackedVector2Array()
	for i in range(18):
		var a = TAU * float(i) / 18.0
		rim_pts.append(Vector2(cos(a) * 16.0, -12.0 + sin(a) * 5.0))
	draw_colored_polygon(rim_pts, wood)
	var coffee_pts = PackedVector2Array()
	for i in range(18):
		var a = TAU * float(i) / 18.0
		coffee_pts.append(Vector2(cos(a) * 13.5, -12.0 + sin(a) * 3.8))
	draw_colored_polygon(coffee_pts, coffee)
	draw_circle(Vector2(-2.0, -12.0), 3.0, foam)
	draw_circle(Vector2(3.0, -12.5), 2.0, foam)

	# Tiny wavy steam wisp right above mug
	var steam_pts = PackedVector2Array([
		Vector2(-4, -19), Vector2(-7, -25), Vector2(-2, -31), Vector2(-5, -36)
	])
	draw_polyline(steam_pts, Color(1.0, 0.98, 0.94, 0.85 * alpha), 2.8, true)

	draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_witch_spell() -> void:
	if _active_time < travel_duration:
		var t = clampf(_active_time / travel_duration, 0.0, 1.0)
		var orb = _get_witch_orb_pos(t)
		if _trail_points.size() >= 2:
			var pts = PackedVector2Array(_trail_points)
			draw_polyline(pts, Color(0.66, 0.33, 0.97, 0.36), 18.0, true)
			draw_polyline(pts, Color(0.82, 0.52, 1.0, 0.92), 8.0, true)
			draw_polyline(pts, Color(1.0, 0.93, 0.65, 0.85), 3.0, true)
		# Glowing arcane orb + spinning star core
		draw_circle(orb, 22.0, Color(0.66, 0.33, 0.97, 0.36))
		draw_circle(orb, 13.0, Color(0.85, 0.58, 1.0, 0.95))
		_draw_star(orb, 14.0, Color("#FDE68A"), Color("#581C87"), 1.0, _active_time * 9.0)
	else:
		# Spinning mystic magic rune circle around buffed cat
		var after = _active_time - travel_duration
		var rune_dur = minf(0.68, hold_duration)
		if after < rune_dur:
			var rt = clampf(after / rune_dur, 0.0, 1.0)
			var alpha = (1.0 - pow(rt, 1.6)) * 0.92
			var rad = lerpf(36.0, 76.0, 1.0 - pow(1.0 - rt, 2.5))
			var rot = after * 2.8
			draw_arc(to_pos, rad, 0.0, TAU, 32, Color(0.66, 0.33, 0.97, alpha * 0.45), 10.0, true)
			draw_arc(to_pos, rad, 0.0, TAU, 32, Color(0.96, 0.77, 0.26, alpha), 3.2, true)
			draw_arc(to_pos, rad * 0.74, 0.0, TAU, 28, Color(0.85, 0.58, 1.0, alpha * 0.85), 2.2, true)
			# Rotating twin rune triangles (mystic 6-point hexagram)
			for tri_idx in range(2):
				var pts = PackedVector2Array()
				var base_a = rot + float(tri_idx) * (PI / 3.0)
				for k in range(4):
					var a = base_a + float(k % 3) * (TAU / 3.0)
					pts.append(to_pos + Vector2(cos(a), sin(a)) * (rad * 0.72))
				draw_polyline(pts, Color(0.99, 0.90, 0.54, alpha * 0.80), 2.2, true)

func _draw_photo_flash() -> void:
	var after = _active_time - travel_duration

	# 1. Camera viewfinder brackets snapping inward
	var vf_life = travel_duration + minf(0.28, hold_duration * 0.35)
	if _active_time < vf_life:
		var snap_t = clampf(_active_time / travel_duration, 0.0, 1.0)
		var eased_snap = 1.0 - pow(1.0 - snap_t, 3.0)
		var half = lerpf(92.0, 62.0, eased_snap)
		var vf_alpha = 1.0 if _active_time < travel_duration else clampf(1.0 - after / 0.28, 0.0, 1.0)
		var arm = 22.0
		var corners = [
			[Vector2(-half, -half + arm), Vector2(-half, -half), Vector2(-half + arm, -half)],
			[Vector2(half - arm, -half), Vector2(half, -half), Vector2(half, -half + arm)],
			[Vector2(-half, half - arm), Vector2(-half, half), Vector2(-half + arm, half)],
			[Vector2(half - arm, half), Vector2(half, half), Vector2(half, half - arm)],
		]
		for c in corners:
			var pts = PackedVector2Array([to_pos + c[0], to_pos + c[1], to_pos + c[2]])
			draw_polyline(pts, Color(0.18, 0.11, 0.07, 0.75 * vf_alpha), 7.5, true)
			draw_polyline(pts, Color(1.0, 1.0, 1.0, vf_alpha), 3.8, true)
		# Crisp center focus crosshair + red shutter dot
		draw_circle(to_pos + Vector2(half - 12.0, -half + 12.0), 4.5, Color(0.95, 0.22, 0.22, vf_alpha))
		draw_line(to_pos + Vector2(-9, 0), to_pos + Vector2(9, 0), Color(1, 1, 1, 0.7 * vf_alpha), 2.0, true)
		draw_line(to_pos + Vector2(0, -9), to_pos + Vector2(0, 9), Color(1, 1, 1, 0.7 * vf_alpha), 2.0, true)

	if after < 0.0:
		return

	# 2. Bright radial camera flash starburst right on impact
	var flash_dur = minf(0.32, hold_duration * 0.45)
	if after < flash_dur:
		var ft = clampf(after / flash_dur, 0.0, 1.0)
		var f_alpha = pow(1.0 - ft, 1.5)
		var burst_r = lerpf(48.0, 118.0, ft)
		draw_circle(to_pos, burst_r * 0.72, Color(1.0, 0.99, 0.92, f_alpha * 0.55))
		draw_circle(to_pos, burst_r * 0.42, Color(1.0, 1.0, 1.0, f_alpha * 0.92))
		# 8 crisp lens flare rays
		for i in range(8):
			var a = float(i) * (PI * 0.25) + 0.18
			var ray_len = burst_r * (1.05 if i % 2 == 0 else 0.72)
			draw_line(to_pos, to_pos + Vector2(cos(a), sin(a)) * ray_len, Color(1.0, 0.99, 0.88, f_alpha * 0.9), 4.5 if i % 2 == 0 else 2.5, true)
		draw_arc(to_pos, burst_r * 0.92, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, f_alpha * 0.75), 3.5, true)

	# 3. Tilted Polaroid snapshot card popping out beside the photographed cat!
	var p_pop = clampf(after / minf(0.24, hold_duration * 0.3), 0.0, 1.0)
	var fade_start = hold_duration * 0.68
	var p_alpha = 1.0 if after < fade_start else clampf(1.0 - (after - fade_start) / maxf(0.08, hold_duration - fade_start), 0.0, 1.0)
	if p_alpha > 0.01:
		var p_center = _get_polaroid_center(p_pop) + Vector2(0.0, -18.0 * clampf(after / hold_duration, 0.0, 1.0))
		var tilt = polaroid_side * 0.17 * p_pop
		var sc = lerpf(0.35, 1.0, minf(1.0, p_pop * 1.15))
		var xform = Transform2D(tilt, Vector2(sc, sc), 0.0, p_center)
		draw_set_transform_matrix(xform)

		var card_rect = Rect2(-52, -56, 104, 118)
		var shadow_rect = Rect2(-49, -52, 104, 118)
		var photo_rect = Rect2(-43, -47, 86, 76)

		draw_rect(shadow_rect, Color(0.18, 0.10, 0.04, 0.30 * p_alpha), true)
		draw_rect(card_rect, Color(1.0, 0.97, 0.91, p_alpha), true)
		draw_rect(card_rect, Color(0.48, 0.29, 0.16, 0.95 * p_alpha), false, 3.0)

		# Warm cozy sky/room backdrop inside the Polaroid window
		draw_rect(photo_rect, Color(0.99, 0.85, 0.56, p_alpha), true)
		if polaroid_texture != null:
			var tex_sz = polaroid_texture.get_size()
			if tex_sz.x > 0.0 and tex_sz.y > 0.0:
				var fit = minf(74.0 / tex_sz.x, 68.0 / tex_sz.y)
				var draw_sz = tex_sz * fit
				var dst = Rect2(-draw_sz.x * 0.5, -9.0 - draw_sz.y * 0.5, draw_sz.x, draw_sz.y)
				draw_texture_rect(polaroid_texture, dst, false, Color(1, 1, 1, p_alpha))
		draw_rect(photo_rect, Color(0.48, 0.29, 0.16, 0.55 * p_alpha), false, 2.0)

		# Subtle white developing-flash glaze fading out over the photo
		var glaze_alpha = clampf(1.0 - after / 0.35, 0.0, 1.0) * 0.75 * p_alpha
		if glaze_alpha > 0.01:
			draw_rect(photo_rect, Color(1.0, 1.0, 1.0, glaze_alpha), true)

		# Popularity (yellow) and Cash (green) created, printed along the bottom Polaroid margin
		if has_polaroid_scores:
			_draw_polaroid_scores(p_alpha)
			_draw_star(Vector2(41, -44), 6.2, Color("#F5C542"), Color("#4A2C1A"), p_alpha, 0.2)
		else:
			_draw_star(Vector2(28, 45), 7.5, Color("#F5C542"), Color("#4A2C1A"), p_alpha, 0.2)

		draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_polaroid_scores(p_alpha: float) -> void:
	var font: Font = _polaroid_font if _polaroid_font != null else UIStyle.get_font()
	if font == null:
		return
	var parts: Array[Dictionary] = format_polaroid_score_parts(polaroid_pop, polaroid_cash)
	var font_size: int = 21
	var gap: float = 10.0
	var max_w: float = 90.0
	var widths: Array[float] = []
	var total_w: float = 0.0

	while font_size >= 14:
		widths.clear()
		total_w = 0.0
		for i in range(parts.size()):
			var w: float = font.get_string_size(str(parts[i]["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			widths.append(w)
			total_w += w
		if parts.size() > 1:
			total_w += gap * float(parts.size() - 1)
		if total_w <= max_w:
			break
		font_size -= 1
		gap = maxf(6.0, gap - 1.0)

	# Optically center digits vertically inside the bottom cream strip (y = 29..62, mid = 45.5)
	var baseline_y: float = 45.5 + font.get_ascent(font_size) * 0.36
	var cur_x: float = -total_w * 0.5
	var outline_px: int = 4 if font_size >= 18 else 3
	for i in range(parts.size()):
		var txt: String = str(parts[i]["text"])
		var is_pop: bool = str(parts[i]["kind"]) == "pop"
		var fill_base: Color = UIStyle.POP_COLOR if is_pop else UIStyle.CASH_COLOR
		var out_base: Color = UIStyle.POP_OUTLINE if is_pop else UIStyle.CASH_OUTLINE
		var fill_col = Color(fill_base.r, fill_base.g, fill_base.b, fill_base.a * p_alpha)
		var out_col = Color(out_base.r, out_base.g, out_base.b, out_base.a * p_alpha)
		var pos = Vector2(cur_x, baseline_y)
		draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline_px, out_col)
		draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, fill_col)
		cur_x += widths[i] + gap

func _draw_coffee_cup() -> void:
	if _active_time < travel_duration:
		var t = clampf(_active_time / travel_duration, 0.0, 1.0)
		var cup_pos = _bezier(t)
		# Soft warm dotted espresso arc trail behind the flying mug
		var steps = 12
		for i in range(steps):
			var st = t * (float(i) / float(steps))
			var sp = _bezier(st)
			var a = (float(i) / float(steps)) * 0.65
			draw_circle(sp, 3.8, Color(0.96, 0.77, 0.26, a))
		var rot = sin(t * PI * 2.0) * 0.28 + lerpf(-0.25, 0.22, t)
		var bounce_s = 1.0 + 0.16 * sin(t * PI)
		_draw_coffee_mug(cup_pos, bounce_s, rot, 1.0)
	else:
		# Golden-cyan recharge ripple ring around the woken-up cat
		var after = _active_time - travel_duration
		var ring_dur = minf(0.42, hold_duration)
		if after < ring_dur:
			var rt = clampf(after / ring_dur, 0.0, 1.0)
			var rad = lerpf(22.0, 84.0, 1.0 - pow(1.0 - rt, 2.0))
			var alpha = (1.0 - rt) * 0.85
			draw_arc(to_pos, rad, 0.0, TAU, 28, Color(0.96, 0.77, 0.26, alpha), 5.0 * (1.0 - rt * 0.4), true)
			draw_arc(to_pos, rad * 0.82, 0.0, TAU, 28, Color(0.22, 0.88, 1.0, alpha * 0.85), 2.8, true)

func _draw_music_note(center: Vector2, sz: float, fill: Color, outline: Color, alpha: float, rot: float = 0.0) -> void:
	if sz <= 1.0 or alpha <= 0.01:
		return
	var xform = Transform2D(rot, Vector2.ONE, 0.0, center)
	draw_set_transform_matrix(xform)
	var out_c = Color(outline.r, outline.g, outline.b, outline.a * alpha)
	var fill_c = Color(fill.r, fill.g, fill.b, fill.a * alpha)
	var head_r = sz * 0.42
	# Oval notehead + dark outline
	draw_circle(Vector2(-sz * 0.12, sz * 0.30), head_r * 1.28, out_c)
	draw_circle(Vector2(-sz * 0.12, sz * 0.30), head_r, fill_c)
	# Stem + upbeat eighth-note flag
	var stem_x = sz * 0.22
	var stem_bot = Vector2(stem_x, sz * 0.24)
	var stem_top = Vector2(stem_x, -sz * 0.78)
	var flag_pts = PackedVector2Array([
		stem_top,
		Vector2(stem_x + sz * 0.44, -sz * 0.48),
		Vector2(stem_x + sz * 0.52, -sz * 0.12),
	])
	draw_line(stem_bot, stem_top, out_c, maxf(3.8, sz * 0.28), true)
	draw_polyline(flag_pts, out_c, maxf(3.6, sz * 0.26), true)
	draw_line(stem_bot, stem_top, fill_c, maxf(2.0, sz * 0.15), true)
	draw_polyline(flag_pts, fill_c, maxf(2.0, sz * 0.15), true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_maracas_shake() -> void:
	var ring_dur = minf(0.48, hold_duration)
	if _active_time < ring_dur:
		var rt = clampf(_active_time / ring_dur, 0.0, 1.0)
		var rad = lerpf(24.0, 88.0, 1.0 - pow(1.0 - rt, 2.2))
		var alpha = (1.0 - rt) * 0.88
		draw_arc(to_pos, rad, 0.0, TAU, 30, Color(0.18, 0.80, 0.44, alpha), 5.0 * (1.0 - rt * 0.4), true)
		draw_arc(to_pos, rad * 0.80, 0.0, TAU, 28, Color(0.96, 0.77, 0.26, alpha * 0.90), 3.0, true)
		# Festive acoustic rattle arcs on left and right
		var wave_r = lerpf(42.0, 96.0, rt)
		draw_arc(to_pos, wave_r, -0.55, 0.55, 14, Color(0.94, 0.27, 0.27, alpha * 0.85), 3.6, true)
		draw_arc(to_pos, wave_r, PI - 0.55, PI + 0.55, 14, Color(0.94, 0.27, 0.27, alpha * 0.85), 3.6, true)

func _draw() -> void:
	if _elapsed < start_delay:
		return

	match kind:
		EffectKind.WITCH_SPELL:
			_draw_witch_spell()
		EffectKind.PHOTO_FLASH:
			_draw_photo_flash()
		EffectKind.COFFEE_CUP:
			_draw_coffee_cup()
		EffectKind.MARACAS_SHAKE:
			_draw_maracas_shake()
		EffectKind.GAMBLE_DIE:
			_draw_gamble_die()
		EffectKind.GAMBLE_2D6_DICE:
			_draw_gamble_2d6_dice()

	# Draw shared particles (stars, musical notes & steam wisps)
	for p in _particles:
		var lt = clampf(p["age"] / p["life"], 0.0, 1.0)
		var alpha = 1.0 - pow(lt, 1.6)
		if p["kind"] == "steam":
			var c: Color = p["color"]
			draw_circle(p["pos"], p["size"], Color(c.r, c.g, c.b, 0.45 * alpha))
			draw_circle(p["pos"] + Vector2(-3.0, -2.0), p["size"] * 0.62, Color(1.0, 1.0, 1.0, 0.55 * alpha))
		elif p["kind"] == "note":
			var c: Color = p["color"]
			var sz = p["size"] * (1.0 - 0.18 * lt)
			_draw_music_note(p["pos"], sz, c, Color("#4A2C1A"), alpha, p["rot"])
		else:
			var c: Color = p["color"]
			var out_c = Color("#4A2C1A") if kind != EffectKind.WITCH_SPELL else Color("#4C1D95")
			var sz = p["size"] * (1.0 - 0.25 * lt)
			_draw_star(p["pos"], sz, c, out_c, alpha, p["rot"])

func _get_gamble_die_state(t: float) -> Dictionary:
	return _get_gamble_die_state_custom(t, _die_hit_x, _die_land_x, gamble_die_roll, _die_dir, 0.0)

func _get_gamble_die_state_custom(t: float, hit_x: float, land_x: float, target_face: int, spin_dir: float, extra_arc: float) -> Dictionary:
	# 3-stage trajectory:
	#   [0.00..0.42] Toss high into the air from from_pos and fall to floor at (hit_x, _die_floor_y)
	#   [0.42..0.64] First bounce along floor
	#   [0.64..1.00] Small second hop + rolling deceleration to rest at (land_x, _die_floor_y)
	var mid_x: float = lerpf(hit_x, land_x, 0.52)
	var pos: Vector2
	var rot: float = 0.0
	var sx: float = 1.0
	var sy: float = 1.0
	var face: int = target_face
	var height: float = 0.0

	if t < 0.42:
		var u: float = clampf(t / 0.42, 0.0, 1.0)
		var x: float = lerpf(from_pos.x, hit_x, u)
		var peak_y: float = minf(from_pos.y, _die_floor_y - 160.0) - (235.0 + extra_arc)
		var inv: float = 1.0 - u
		var y: float = inv * inv * from_pos.y + 2.0 * inv * u * peak_y + u * u * _die_floor_y
		pos = Vector2(x, y)
		height = maxf(0.0, _die_floor_y - y)
		rot = spin_dir * u * TAU * 2.15
		face = ((int(floor(u * 11.0)) + target_face) % 6) + 1
	elif t < 0.64:
		var u: float = clampf((t - 0.42) / 0.22, 0.0, 1.0)
		var x: float = lerpf(hit_x, mid_x, u)
		var arc: float = sin(u * PI) * (76.0 + extra_arc * 0.35)
		pos = Vector2(x, _die_floor_y - arc)
		height = arc
		rot = spin_dir * (TAU * 2.15 + u * TAU * 0.95)
		if u < 0.16:
			var sq: float = 1.0 - (u / 0.16)
			sx = 1.0 + 0.18 * sq
			sy = 1.0 - 0.16 * sq
		face = ((int(floor(u * 5.0)) + target_face + 2) % 6) + 1
	else:
		var u: float = clampf((t - 0.64) / 0.36, 0.0, 1.0)
		var eased_x: float = 1.0 - pow(1.0 - u, 2.0)
		var x: float = lerpf(mid_x, land_x, eased_x)
		var hop: float = sin((u / 0.44) * PI) * 24.0 if u < 0.44 else 0.0
		pos = Vector2(x, _die_floor_y - hop)
		height = hop
		var start_rot: float = spin_dir * TAU * 3.10
		var end_rot: float = spin_dir * TAU * 4.00
		var rot_ease: float = 1.0 - pow(1.0 - u, 2.4)
		rot = lerpf(start_rot, end_rot, rot_ease)
		if u < 0.12:
			var sq: float = 1.0 - (u / 0.12)
			sx = 1.0 + 0.10 * sq
			sy = 1.0 - 0.10 * sq
		if u < 0.68:
			face = ((int(floor(u * 4.5)) + target_face + 4) % 6) + 1
		else:
			face = target_face

	return {"pos": pos, "rot": rot, "sx": sx, "sy": sy, "face": face, "height": height}

func _spawn_die_bounce_puff(origin: Vector2, count: int = 5) -> void:
	for i in range(count):
		var spread: float = randf_range(-24.0, 24.0)
		_particles.append({
			"kind": "steam",
			"pos": origin + Vector2(spread, randf_range(-4.0, 4.0)),
			"vel": Vector2(spread * 2.2, randf_range(-52.0, -22.0)),
			"age": 0.0,
			"life": randf_range(0.24, 0.42),
			"size": randf_range(6.0, 11.0),
			"phase": randf_range(0.0, TAU),
			"color": Color("#FFF3D6"),
		})

func _spawn_gamble_die_result_burst() -> void:
	var land_pos := Vector2(_die_land_x, _die_floor_y)
	var badge_text := ""
	var is_bad: bool = gamble_outcome in ["delete", "boot", "noise"]
	var is_pop: bool = gamble_outcome == "pop_1"
	var is_fizzle: bool = gamble_outcome == "fizzle"

	match gamble_outcome:
		"delete", "boot":
			badge_text = "%d · BOOTED!" % gamble_die_roll if gamble_outcome == "boot" else "%d · REMOVED!" % gamble_die_roll
			for i in range(10):
				var angle: float = (TAU * float(i) / 10.0) + randf_range(-0.2, 0.2)
				var speed: float = randf_range(65.0, 145.0)
				_particles.append({
					"kind": "steam" if i % 2 == 0 else "star",
					"pos": land_pos + Vector2(cos(angle), sin(angle)) * 18.0,
					"vel": Vector2(cos(angle), sin(angle)) * speed + Vector2(0.0, -28.0),
					"age": 0.0,
					"life": randf_range(0.48, 0.78),
					"size": randf_range(10.0, 16.0),
					"rot": randf_range(0.0, TAU),
					"spin": randf_range(-4.0, 4.0),
					"phase": randf_range(0.0, TAU),
					"color": Color("#EF4444") if i % 2 == 1 else Color("#FCA5A5"),
				})
		"noise":
			badge_text = "%d · +1 ♫ Today" % gamble_die_roll
			for i in range(7):
				var angle: float = -PI * 0.9 + (PI * 0.8) * (float(i) / 6.0)
				_particles.append({
					"kind": "note",
					"pos": land_pos + Vector2(cos(angle), sin(angle)) * 18.0,
					"vel": Vector2(cos(angle), sin(angle)) * randf_range(75.0, 140.0) + Vector2(0.0, -32.0),
					"age": 0.0,
					"life": randf_range(0.50, 0.80),
					"size": randf_range(10.0, 15.0),
					"rot": randf_range(-0.25, 0.25),
					"spin": randf_range(-2.2, 2.2),
					"color": Color("#EF4444") if i % 2 == 0 else Color("#F97316"),
				})
		"fizzle":
			badge_text = "%d · No Target" % gamble_die_roll
			_spawn_die_bounce_puff(land_pos, 6)
		"pop_1":
			badge_text = "%d · +1 Pop! Pick Cat" % gamble_die_roll
			var pop_cols = [Color("#FACC15"), Color("#FDE047"), Color("#FB923C"), Color("#FFF7E8")]
			for i in range(10):
				var angle: float = (TAU * float(i) / 10.0) + randf_range(-0.2, 0.2)
				_particles.append({
					"kind": "star",
					"pos": land_pos + Vector2(cos(angle), sin(angle)) * 14.0,
					"vel": Vector2(cos(angle), sin(angle)) * randf_range(70.0, 145.0) + Vector2(0.0, -22.0),
					"age": 0.0,
					"life": randf_range(0.45, 0.74),
					"size": randf_range(8.0, 14.0),
					"rot": randf_range(0.0, TAU),
					"spin": randf_range(-4.5, 4.5),
					"color": pop_cols[i % pop_cols.size()],
				})
		"double":
			badge_text = "%d · 2× CASH! Pick Cat" % gamble_die_roll if gamble_cash_delta <= 0 else "%d · 2× CASH! (+$%d)" % [gamble_die_roll, gamble_cash_delta]
			var gold_cols = [Color("#FACC15"), Color("#FFE066"), Color("#2ECC71"), Color("#FFF7E8")]
			for i in range(14):
				var angle: float = (TAU * float(i) / 14.0) + randf_range(-0.15, 0.15)
				_particles.append({
					"kind": "star",
					"pos": land_pos + Vector2(cos(angle), sin(angle)) * 16.0,
					"vel": Vector2(cos(angle), sin(angle)) * randf_range(85.0, 175.0) + Vector2(0.0, -28.0),
					"age": 0.0,
					"life": randf_range(0.55, 0.88),
					"size": randf_range(10.0, 16.0),
					"rot": randf_range(0.0, TAU),
					"spin": randf_range(-5.5, 5.5),
					"color": gold_cols[i % gold_cols.size()],
				})
		_:
			var gain: int = 2 if gamble_outcome == "cash_2" else maxi(1, gamble_cash_delta)
			badge_text = "%d · +$%d! Pick Cat" % [gamble_die_roll, gain]
			var win_cols = [Color("#2ECC71"), Color("#86EFAC"), Color("#FACC15"), Color("#FFF7E8")]
			for i in range(9):
				var angle: float = (TAU * float(i) / 9.0) + randf_range(-0.2, 0.2)
				_particles.append({
					"kind": "star",
					"pos": land_pos + Vector2(cos(angle), sin(angle)) * 14.0,
					"vel": Vector2(cos(angle), sin(angle)) * randf_range(70.0, 145.0) + Vector2(0.0, -22.0),
					"age": 0.0,
					"life": randf_range(0.45, 0.74),
					"size": randf_range(8.0, 14.0),
					"rot": randf_range(0.0, TAU),
					"spin": randf_range(-4.5, 4.5),
					"color": win_cols[i % win_cols.size()],
				})

	_float_label = Label.new()
	_float_label.text = badge_text
	_float_label.z_index = 982
	_float_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.style_cash_label(_float_label, 30 if gamble_outcome == "double" else 28, 5)
	if is_bad:
		_float_label.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
		_float_label.add_theme_color_override("font_outline_color", Color("#3B0A0A"))
	elif is_fizzle:
		_float_label.add_theme_color_override("font_color", Color("#E2E8F0"))
		_float_label.add_theme_color_override("font_outline_color", Color("#334155"))
	elif is_pop or gamble_outcome == "double":
		_float_label.add_theme_color_override("font_color", Color("#FDE047"))
		_float_label.add_theme_color_override("font_outline_color", Color("#4A2C1A"))
	_float_label.position = land_pos + Vector2(-150.0, -78.0)
	_float_label.size = Vector2(300.0, 44.0)
	add_child(_float_label)

	var float_dur: float = maxf(0.32, hold_duration)
	var tw = create_tween().set_parallel(true)
	tw.tween_property(_float_label, "position:y", land_pos.y - 142.0, float_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_float_label, "modulate:a", 0.0, float_dur * 0.35).set_delay(float_dur * 0.65)

func _draw_die_body(center: Vector2, half: float, rot: float, sx: float, sy: float, face: int, alpha: float, highlight_col: Color = Color(0, 0, 0, 0)) -> void:
	if alpha <= 0.01:
		return
	var xform = Transform2D(rot, Vector2(sx, sy), 0.0, center)
	draw_set_transform_matrix(xform)

	# Optional outcome glow halo behind the settled die
	if highlight_col.a > 0.01:
		var glow_r := Rect2(-half - 7.0, -half - 7.0, (half + 7.0) * 2.0, (half + 7.0) * 2.0)
		draw_rect(glow_r, Color(highlight_col.r, highlight_col.g, highlight_col.b, highlight_col.a * alpha), true)

	# Warm dark outline + 3D bottom lip bevel + creamy ivory face
	var out_rect := Rect2(-half - 3.0, -half - 3.0, (half + 3.0) * 2.0, (half + 3.0) * 2.0)
	var lip_rect := Rect2(-half, -half + 3.0, half * 2.0, half * 2.0)
	var face_rect := Rect2(-half, -half, half * 2.0, half * 2.0 - 3.0)
	draw_rect(out_rect, Color(0.24, 0.15, 0.10, alpha), true)
	draw_rect(lip_rect, Color(0.84, 0.78, 0.66, alpha), true)
	draw_rect(face_rect, Color(1.0, 0.99, 0.95, alpha), true)

	# Authentic d6 pip layout
	var off: float = half * 0.50
	var pip_r: float = half * 0.19
	var pip_col: Color = Color(0.86, 0.15, 0.15, alpha) if face == 1 else (Color(0.82, 0.48, 0.02, alpha) if face == 6 and highlight_col.a > 0.01 else Color(0.14, 0.15, 0.18, alpha))
	var pips: Array[Vector2] = []
	match face:
		1:
			pips = [Vector2(0, 0)]
			pip_r = half * 0.25
		2:
			pips = [Vector2(-off, -off), Vector2(off, off)]
		3:
			pips = [Vector2(-off, -off), Vector2(0, 0), Vector2(off, off)]
		4:
			pips = [Vector2(-off, -off), Vector2(off, -off), Vector2(-off, off), Vector2(off, off)]
		5:
			pips = [Vector2(-off, -off), Vector2(off, -off), Vector2(0, 0), Vector2(-off, off), Vector2(off, off)]
		_:
			pips = [Vector2(-off, -off), Vector2(off, -off), Vector2(-off, 0), Vector2(off, 0), Vector2(-off, off), Vector2(off, off)]
	for pt in pips:
		draw_circle(pt + Vector2(0.0, -1.5), pip_r, pip_col)

	draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_gamble_die() -> void:
	var half: float = 28.0
	if _active_time < travel_duration:
		var t: float = clampf(_active_time / travel_duration, 0.0, 1.0)
		var ds: Dictionary = _get_gamble_die_state(t)
		var pos: Vector2 = ds["pos"]
		var height: float = float(ds["height"])

		# Soft toss arc trail during the airborne throw
		if _trail_points.size() > 1 and t < 0.55:
			var trail_fade: float = clampf(1.0 - (t - 0.35) / 0.20, 0.0, 1.0)
			for i in range(_trail_points.size()):
				var frac: float = float(i + 1) / float(_trail_points.size())
				draw_circle(_trail_points[i], 3.2 * frac, Color(0.98, 0.80, 0.10, 0.55 * frac * trail_fade))

		# Ground drop shadow on the floor directly beneath the die
		var sh_scale: float = clampf(1.0 - height / 420.0, 0.28, 1.0)
		var sh_xform = Transform2D(0.0, Vector2(sh_scale * 1.15, sh_scale * 0.34), 0.0, Vector2(pos.x, _die_floor_y + half + 4.0))
		draw_set_transform_matrix(sh_xform)
		draw_circle(Vector2.ZERO, half, Color(0.10, 0.06, 0.03, 0.36 * sh_scale))
		draw_set_transform_matrix(Transform2D.IDENTITY)

		_draw_die_body(pos, half, float(ds["rot"]), float(ds["sx"]), float(ds["sy"]), int(ds["face"]), 1.0)
	else:
		var after: float = _active_time - travel_duration
		var ht: float = clampf(after / maxf(0.18, hold_duration), 0.0, 1.0)
		var land_pos := Vector2(_die_land_x, _die_floor_y)
		var fade_alpha: float = clampf((1.0 - ht) / 0.28, 0.0, 1.0) if ht > 0.72 else 1.0

		# Crisp settle pop (1.0 -> 1.22 -> 1.06)
		var pop_s: float = 1.06 + 0.18 * sin(minf(1.0, after / 0.22) * PI)

		# Ground shadow under settled die
		var sh_xform = Transform2D(0.0, Vector2(1.15 * pop_s, 0.34), 0.0, Vector2(land_pos.x, _die_floor_y + half + 4.0))
		draw_set_transform_matrix(sh_xform)
		draw_circle(Vector2.ZERO, half, Color(0.10, 0.06, 0.03, 0.38 * fade_alpha))
		draw_set_transform_matrix(Transform2D.IDENTITY)

		# Outcome glow ring expanding around the landed die
		var ring_col: Color = Color("#EF4444") if gamble_outcome == "delete" else (Color("#F97316") if gamble_outcome == "noise" else (Color("#FACC15") if gamble_outcome == "double" else Color("#2ECC71")))
		var ring_dur: float = minf(0.45, hold_duration)
		if after < ring_dur:
			var rt: float = clampf(after / ring_dur, 0.0, 1.0)
			var rad: float = lerpf(24.0, 88.0 if gamble_outcome == "double" else 70.0, 1.0 - pow(1.0 - rt, 2.2))
			draw_arc(land_pos, rad, 0.0, TAU, 28, Color(ring_col.r, ring_col.g, ring_col.b, (1.0 - rt) * 0.90), 5.0 * (1.0 - rt * 0.4), true)

		# Ghost vanish at target cat if roll == 1 deleted it
		if gamble_outcome == "delete" and gamble_ghost_tex != null and after < 0.55:
			var gt: float = clampf(after / 0.55, 0.0, 1.0)
			var g_pos := to_pos + Vector2(0.0, -gt * 48.0)
			var g_sz: float = 96.0 * (1.0 - gt * 0.25)
			draw_texture_rect(gamble_ghost_tex, Rect2(g_pos - Vector2(g_sz * 0.5, g_sz * 0.5), Vector2(g_sz, g_sz)), false, Color(1.0, 0.45, 0.45, (1.0 - gt) * 0.80))

		_draw_die_body(land_pos, half, 0.0, pop_s, pop_s, gamble_die_roll, fade_alpha, Color(ring_col.r, ring_col.g, ring_col.b, 0.42))

func _get_gamble_2d6_color() -> Color:
	match gamble_outcome:
		"snake_eyes", "bad_beat":
			return Color("#EF4444")
		"house_tax":
			return Color("#F97316")
		"side_bet", "double_down", "comp_spin":
			return Color("#2ECC71")
		"buy_bar":
			return Color("#C084FC")
		_:
			return Color("#FACC15")

func _spawn_gamble_2d6_result_burst() -> void:
	var land_center := Vector2((_die_land_x + _die2_land_x) * 0.5, _die_floor_y)
	var is_noise: bool = gamble_outcome in ["snake_eyes", "bad_beat"]
	var is_bad: bool = is_noise or gamble_outcome == "house_tax"
	var is_jackpot: bool = gamble_outcome in ["boxcars", "yo_leven"]
	var p_count: int = 16 if gamble_outcome == "boxcars" else (11 if is_jackpot or gamble_outcome == "buy_bar" else 9)
	var accent: Color = _get_gamble_2d6_color()
	for i in range(p_count):
		var angle: float = (TAU * float(i) / float(p_count)) + randf_range(-0.18, 0.18)
		var speed: float = randf_range(75.0, 175.0 if gamble_outcome == "boxcars" else 145.0)
		var p_kind: String = "note" if is_noise else ("steam" if gamble_outcome == "house_tax" and i % 2 == 0 else "star")
		var p_col: Color = accent if i % 2 == 0 else (Color("#FFF7E8") if not is_bad else Color("#FCA5A5"))
		_particles.append({
			"kind": p_kind,
			"pos": land_center + Vector2(cos(angle), sin(angle)) * 22.0,
			"vel": Vector2(cos(angle), sin(angle)) * speed + Vector2(0.0, -28.0),
			"age": 0.0,
			"life": randf_range(0.48, 0.85),
			"size": randf_range(9.0, 16.0 if is_jackpot else 14.0),
			"rot": randf_range(0.0, TAU),
			"spin": randf_range(-5.0, 5.0),
			"phase": randf_range(0.0, TAU),
			"color": p_col,
		})

	_float_label = Label.new()
	_float_label.text = gamble_2d6_badge_text
	_float_label.z_index = 982
	_float_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.style_cash_label(_float_label, 30 if is_jackpot else 27, 5)
	if is_bad:
		_float_label.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
		_float_label.add_theme_color_override("font_outline_color", Color("#3B0A0A"))
	elif gamble_outcome == "buy_bar":
		_float_label.add_theme_color_override("font_color", Color("#E9D5FF"))
		_float_label.add_theme_color_override("font_outline_color", Color("#3B0764"))
	elif gamble_outcome in ["lucky_7", "hot_streak", "yo_leven", "boxcars"]:
		_float_label.add_theme_color_override("font_color", Color("#FDE047"))
		_float_label.add_theme_color_override("font_outline_color", Color("#4A2C1A"))
	_float_label.position = land_center + Vector2(-210.0, -82.0)
	_float_label.size = Vector2(420.0, 46.0)
	add_child(_float_label)

	var float_dur: float = maxf(0.36, hold_duration)
	var tw = create_tween().set_parallel(true)
	tw.tween_property(_float_label, "position:y", land_center.y - 148.0, float_dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_float_label, "modulate:a", 0.0, float_dur * 0.35).set_delay(float_dur * 0.65)

func _draw_gamble_2d6_dice() -> void:
	var half: float = 26.0
	if _active_time < travel_duration:
		var t: float = clampf(_active_time / travel_duration, 0.0, 1.0)
		var ds1: Dictionary = _get_gamble_die_state_custom(t, _die_hit_x, _die_land_x, gamble_die_roll, _die_dir, 0.0)
		var ds2: Dictionary = _get_gamble_die_state_custom(t, _die2_hit_x, _die2_land_x, gamble_die_roll_2, -_die_dir, 28.0)

		if t < 0.55:
			var trail_fade: float = clampf(1.0 - (t - 0.35) / 0.20, 0.0, 1.0)
			for tr_list in [_trail_points, _trail_points_2]:
				for i in range(tr_list.size()):
					var frac: float = float(i + 1) / float(tr_list.size())
					draw_circle(tr_list[i], 3.0 * frac, Color(0.22, 0.74, 0.97, 0.50 * frac * trail_fade))

		for ds in [ds1, ds2]:
			var pos: Vector2 = ds["pos"]
			var height: float = float(ds["height"])
			var sh_scale: float = clampf(1.0 - height / 420.0, 0.28, 1.0)
			var sh_xform = Transform2D(0.0, Vector2(sh_scale * 1.15, sh_scale * 0.34), 0.0, Vector2(pos.x, _die_floor_y + half + 4.0))
			draw_set_transform_matrix(sh_xform)
			draw_circle(Vector2.ZERO, half, Color(0.10, 0.06, 0.03, 0.34 * sh_scale))
			draw_set_transform_matrix(Transform2D.IDENTITY)
			_draw_die_body(pos, half, float(ds["rot"]), float(ds["sx"]), float(ds["sy"]), int(ds["face"]), 1.0)
	else:
		var after: float = _active_time - travel_duration
		var ht: float = clampf(after / maxf(0.18, hold_duration), 0.0, 1.0)
		var fade_alpha: float = clampf((1.0 - ht) / 0.28, 0.0, 1.0) if ht > 0.72 else 1.0
		var pop_s: float = 1.06 + 0.18 * sin(minf(1.0, after / 0.22) * PI)
		var ring_col: Color = _get_gamble_2d6_color()
		var land_1 := Vector2(_die_land_x, _die_floor_y)
		var land_2 := Vector2(_die2_land_x, _die_floor_y)
		var land_mid := (land_1 + land_2) * 0.5

		var ring_dur: float = minf(0.48, hold_duration)
		if after < ring_dur:
			var rt: float = clampf(after / ring_dur, 0.0, 1.0)
			var rad: float = lerpf(36.0, 108.0 if gamble_outcome == "boxcars" else 88.0, 1.0 - pow(1.0 - rt, 2.2))
			draw_arc(land_mid, rad, 0.0, TAU, 32, Color(ring_col.r, ring_col.g, ring_col.b, (1.0 - rt) * 0.90), 5.0 * (1.0 - rt * 0.4), true)

		for pair in [[land_1, gamble_die_roll], [land_2, gamble_die_roll_2]]:
			var lp: Vector2 = pair[0]
			var face: int = int(pair[1])
			var sh_xform = Transform2D(0.0, Vector2(1.15 * pop_s, 0.34), 0.0, Vector2(lp.x, _die_floor_y + half + 4.0))
			draw_set_transform_matrix(sh_xform)
			draw_circle(Vector2.ZERO, half, Color(0.10, 0.06, 0.03, 0.36 * fade_alpha))
			draw_set_transform_matrix(Transform2D.IDENTITY)
			_draw_die_body(lp, half, 0.0, pop_s, pop_s, face, fade_alpha, Color(ring_col.r, ring_col.g, ring_col.b, 0.42))
