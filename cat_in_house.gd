extends Button

const OutlineShader = preload("res://cat_outline.gdshader")
const PopularityBingSound = preload("res://sounds/popularity_bing.mp3")
const CashScoreSound = preload("res://sounds/kaching.mp3")
const SpeakerOffIcon = preload("res://sprites/icons/speaker-off.png")
const UIStyle = preload("res://ui_style.gd")
const CopyCatScript = preload("res://cats/copy_cat.gd")
const DbzAuraNodeScript = preload("res://dbz_aura_node.gd")
const GamblerChipsNodeScript = preload("res://gambler_chips_node.gd")
const LONG_PRESS_DURATION: float = 0.35
const DRAG_CANCEL_THRESHOLD: float = 16.0

enum TargetState { INVALID = -1, NORMAL = 0, VALID = 1, CASTING = 2 }
enum IdleStyle { NONE = 0, BREATHE = 1, CALM = 2, PEPPY = 3, FLOAT = 4 }

@export var cat: Cat
@export var show_name: bool = false
@export var interactive_in_house: bool = false
@export var placed_in_house: bool = false
@export var click_action_enabled: bool = false
@export var hide_overlay_badges: bool = false

signal click_cat(cat_resource, object)
signal hover_changed(cat_object, is_hovered)

@onready var particles: CPUParticles2D = $CPUParticles2D

var _dissolve_material: ShaderMaterial
var _outline_materials: Dictionary = {} # AnimatedSprite2D -> ShaderMaterial
var _base_sprite_scale: Vector2 = Vector2.ONE
var _base_sprite_pos: Vector2 = Vector2(104, 71)
var _target_state: int = TargetState.NORMAL
var _salvage_mode: bool = false
var _salvage_selected: bool = false
var _salvage_zero_yield: bool = false
var _is_hovered: bool = false
var _is_teleporting: bool = false
var _is_flashing: bool = false
var _ditto_transformed: bool = false
var _ditto_amount: float = 0.0
var _hover_scale_tween: Tween
var _enter_scale_tween: Tween
var _pop_scale_tween: Tween
var _ditto_tween: Tween
var _jitter_tween: Tween
var _flash_tween: Tween
var _star_bounce_tween: Tween
var _star_base_pos: Vector2 = Vector2.ZERO
var _ability_badge: Panel
var _spent_ability_badge: Panel
var _spent_ability_icon: TextureRect
var _silenced_badge: Panel
var _zero_yield_tag: PanelContainer
var _pop_pill: Panel
var _cash_pill: Panel
var _noise_badge: Panel
var _noise_count_label: Label
var _pop_pill_flash_tween: Tween
var _cash_pill_flash_tween: Tween
var _score_pop_tween: Tween
var _score_cash_tween: Tween
var _cash_audio_player: AudioStreamPlayer2D = null
var _pop_pill_flashing: bool = false
var _cash_pill_flashing: bool = false
var _has_live_stats: bool = false
var _live_pop: int = 0
var _live_cash: int = 0
var _banked_cash: int = 0
var _has_banked_cash: bool = false
var _gamble_cost_label: Label = null
static var _sb_pop_pos: StyleBoxFlat = null
static var _sb_pop_neg: StyleBoxFlat = null
static var _sb_pop_flash: StyleBoxFlat = null
static var _sb_cash_pos: StyleBoxFlat = null
static var _sb_cash_neg: StyleBoxFlat = null
static var _sb_cash_flash: StyleBoxFlat = null
static var _sb_neg_flash: StyleBoxFlat = null
static var _sb_ability_orb: StyleBoxFlat = null
static var _sb_spent_orb: StyleBoxFlat = null
static var _sb_noise_red: StyleBoxFlat = null
static var _sb_noise_green: StyleBoxFlat = null
static var _sb_silenced_pill: StyleBoxFlat = null
var _idle_style: int = IdleStyle.NONE
var _idle_time: float = 0.0
var _idle_blend: float = 1.0
var _idle_frame_height: float = 128.0
var _dbz_aura_back: Node2D = null
var _dbz_aura_front: Node2D = null
var _gambler_chips_node: Node2D = null
var _dbz_stage: int = 0
var _dbz_anim_time: float = 0.0
var _dbz_crackle_timer: float = 0.45
var _dbz_crackle_flash_left: float = 0.0
var _hover_scale_mult: float = 1.0:
	set(value):
		_hover_scale_mult = value
		if _idle_style != IdleStyle.NONE and not _is_override_anim_active():
			_apply_idle_transform()
static var _pokeball_icon_cache: ImageTexture = null
static var _maracas_icon_cache: ImageTexture = null
static var _tnr_icon_cache: ImageTexture = null
static var _pinned_tooltip_ref: WeakRef = null
var _tooltip_pinned: bool = false
var _long_press_timer: Timer = null
var _long_press_triggered: bool = false
var _press_origin_global: Vector2 = Vector2.ZERO
var _is_pointer_down: bool = false
var delta_x = 0
var delta_y = 0

func _get_animated_sprites() -> Array[AnimatedSprite2D]:
	var result: Array[AnimatedSprite2D] = []
	var root_sp = get_node_or_null("AnimatedSprite")
	if root_sp == null:
		return result
	if root_sp is AnimatedSprite2D:
		result.append(root_sp)
	for child in root_sp.get_children():
		if child is AnimatedSprite2D:
			result.append(child)
	return result

func _get_or_create_outline_material(sp: AnimatedSprite2D) -> ShaderMaterial:
	if _outline_materials.has(sp) and is_instance_valid(_outline_materials[sp]):
		return _outline_materials[sp]
	var mat = ShaderMaterial.new()
	mat.shader = OutlineShader
	_outline_materials[sp] = mat
	if not sp.frame_changed.is_connected(_on_sprite_frame_changed.bind(sp)):
		sp.frame_changed.connect(_on_sprite_frame_changed.bind(sp))
	_sync_sprite_outline_region(sp, mat)
	return mat

func _on_sprite_frame_changed(sp: AnimatedSprite2D) -> void:
	if _is_teleporting or not is_instance_valid(sp):
		return
	if _outline_materials.has(sp) and sp.material == _outline_materials[sp]:
		_sync_sprite_outline_region(sp, _outline_materials[sp])

func _sync_sprite_outline_region(sp: AnimatedSprite2D, mat: ShaderMaterial) -> void:
	var sf: SpriteFrames = sp.sprite_frames
	var uv_min = Vector2.ZERO
	var uv_max = Vector2.ONE
	if sf != null:
		var anim_name: StringName = sp.animation
		if anim_name == &"" or not sf.has_animation(anim_name):
			var names = sf.get_animation_names()
			if not names.is_empty():
				anim_name = names[0]
		if sf.has_animation(anim_name) and sf.get_frame_count(anim_name) > 0:
			var frame_idx = clampi(sp.frame, 0, sf.get_frame_count(anim_name) - 1)
			var tex = sf.get_frame_texture(anim_name, frame_idx)
			if tex is AtlasTexture and tex.atlas != null:
				var atlas_sz = tex.atlas.get_size()
				if atlas_sz.x > 0.0 and atlas_sz.y > 0.0:
					uv_min = tex.region.position / atlas_sz
					uv_max = tex.region.end / atlas_sz
	mat.set_shader_parameter("region_uv_min", uv_min)
	mat.set_shader_parameter("region_uv_max", uv_max)
	var root_sp = get_node_or_null("AnimatedSprite")
	var eff_scale = _base_sprite_scale.abs() if sp == root_sp else sp.scale.abs()
	if root_sp != null and root_sp != sp and root_sp is Node2D:
		eff_scale *= _base_sprite_scale.abs()
	mat.set_shader_parameter("pixel_scale", eff_scale)

func _apply_outline(color: Color, width: float, pulse_speed: float = 0.0, pulse_min: float = 0.45, tint: Color = Color(1, 1, 1, 0)) -> void:
	if _is_teleporting:
		return
	for sp in _get_animated_sprites():
		var mat = _get_or_create_outline_material(sp)
		_sync_sprite_outline_region(sp, mat)
		mat.set_shader_parameter("outline_color", color)
		mat.set_shader_parameter("outline_width", width)
		mat.set_shader_parameter("pulse_speed", pulse_speed)
		mat.set_shader_parameter("pulse_min", pulse_min)
		mat.set_shader_parameter("tint_color", tint)
		mat.set_shader_parameter("ditto_amount", _ditto_amount)
		sp.material = mat

func _clear_outline() -> void:
	if _is_teleporting:
		return
	if _ditto_amount > 0.001:
		for sp in _get_animated_sprites():
			var mat = _get_or_create_outline_material(sp)
			_sync_sprite_outline_region(sp, mat)
			mat.set_shader_parameter("outline_width", 0.0)
			mat.set_shader_parameter("tint_color", Color(1, 1, 1, 0))
			mat.set_shader_parameter("ditto_amount", _ditto_amount)
			sp.material = mat
		return
	for sp in _get_animated_sprites():
		sp.material = null

func _update_visual_highlight() -> void:
	if _is_teleporting or _is_flashing:
		return
	if _target_state == TargetState.CASTING:
		modulate = Color(1, 1, 1, 1)
		_apply_outline(Color(1.0, 0.88, 0.15, 1.0), 8.0, 5.0, 0.6, Color(1.0, 0.98, 0.82, 0.22))
	elif _target_state == TargetState.VALID:
		if _salvage_mode:
			if _is_hovered or _salvage_selected:
				modulate = Color(1, 1, 1, 1)
				_apply_outline(Color(0.24, 0.90, 0.48, 1.0), 9.0, 0.0, 1.0, Color(0.82, 1.0, 0.86, 0.22))
			elif _salvage_zero_yield:
				modulate = Color(0.92, 0.90, 0.88, 0.90)
				_apply_outline(Color(0.96, 0.65, 0.12, 0.62), 4.5, 0.0, 1.0)
			else:
				modulate = Color(1, 1, 1, 1)
				_apply_outline(Color(0.98, 0.72, 0.14, 1.0), 7.5, 3.6, 0.50, Color(1.0, 0.92, 0.58, 0.10))
		else:
			modulate = Color(1, 1, 1, 1)
			if _is_hovered:
				_apply_outline(Color(0.25, 1.0, 0.35, 1.0), 9.0, 0.0, 1.0, Color(0.8, 1.0, 0.82, 0.22))
			else:
				_apply_outline(Color(0.05, 0.95, 1.0, 1.0), 7.0, 4.5, 0.45)
	elif _target_state == TargetState.INVALID:
		modulate = Color(0.58, 0.58, 0.58, 0.82)
		_clear_outline()
	else:
		modulate = Color(1, 1, 1, 1)
		if interactive_in_house and cat != null and cat.has_active_ability():
			if _is_hovered:
				_apply_outline(Color(0.18, 0.78, 1.0, 1.0), 8.5, 0.0, 1.0, Color(0.55, 0.88, 1.0, 0.24))
			else:
				_apply_outline(Color(0.15, 0.92, 1.0, 0.85), 4.5, 2.4, 0.3)
		elif cat != null and cat.is_dbz_cat() and _dbz_stage >= 1:
			_apply_dbz_rim_glow(_dbz_stage)
		else:
			_clear_outline()

	var clickable = _target_state == TargetState.VALID or (interactive_in_house and cat != null and cat.has_active_ability() and _target_state == TargetState.NORMAL)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if clickable else Control.CURSOR_ARROW

func _animate_hover_scale(hovered: bool) -> void:
	var root_sp = get_node_or_null("AnimatedSprite")
	if root_sp == null:
		return
	if hovered and _enter_scale_tween and _enter_scale_tween.is_valid():
		_enter_scale_tween.kill()
	if hovered and _pop_scale_tween and _pop_scale_tween.is_valid():
		_pop_scale_tween.kill()
	if _hover_scale_tween and _hover_scale_tween.is_valid():
		_hover_scale_tween.kill()
	var target_mult = 1.12 if hovered else 1.0
	_hover_scale_tween = create_tween()
	if _idle_style != IdleStyle.NONE:
		_hover_scale_tween.tween_property(self, "_hover_scale_mult", target_mult, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		_hover_scale_mult = target_mult
		_hover_scale_tween.tween_property(root_sp, "scale", _base_sprite_scale * target_mult, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func has_procedural_idle() -> bool:
	return _idle_style != IdleStyle.NONE

func get_idle_style() -> int:
	return _idle_style

func _is_override_anim_active() -> bool:
	if _is_teleporting:
		return true
	if _enter_scale_tween and _enter_scale_tween.is_valid() and _enter_scale_tween.is_running():
		return true
	if _pop_scale_tween and _pop_scale_tween.is_valid() and _pop_scale_tween.is_running():
		return true
	if _ditto_tween and _ditto_tween.is_valid() and _ditto_tween.is_running():
		return true
	if _jitter_tween and _jitter_tween.is_valid() and _jitter_tween.is_running():
		return true
	return false

func _is_static_sprite() -> bool:
	if cat == null or cat.has_power_bounce() or cat.is_dbz_cat():
		return false
	var sprites = _get_animated_sprites()
	if sprites.is_empty():
		return false
	for sp in sprites:
		var sf: SpriteFrames = sp.sprite_frames
		if sf == null:
			continue
		var anim_name: StringName = sp.animation
		if anim_name == &"" or not sf.has_animation(anim_name):
			var names = sf.get_animation_names()
			if names.is_empty():
				continue
			anim_name = names[0]
		if sf.has_animation(anim_name) and sf.get_frame_count(anim_name) > 1:
			return false
	return true

func _pick_idle_style_for_cat(c: Cat) -> int:
	if c == null:
		return IdleStyle.BREATHE
	var lower = c.name.to_lower()
	if lower.contains("alien") or lower.contains("astronaut") or lower.contains("kirby") or lower == "mew cat" or lower.begins_with("mew "):
		return IdleStyle.FLOAT
	if lower.contains("chill") or lower.contains("sshhh") or lower.contains("librarian") or lower.contains("vulcan") or lower.contains("king") or lower.contains("wizard") or lower.contains("schr") or lower.contains("gaib"):
		return IdleStyle.CALM
	if lower.contains("pikachu") or lower.contains("sus") or lower.contains("clown") or lower.contains("knife") or lower.contains("charmander") or lower.contains("pokemaster") or lower.contains("bamboozle"):
		return IdleStyle.PEPPY
	return IdleStyle.BREATHE

func _update_process_enabled() -> void:
	set_process(_idle_style != IdleStyle.NONE or _dbz_stage > 0)

func _apply_dbz_rim_glow(stage: int) -> void:
	match stage:
		1:
			_apply_outline(Color("#F5C542", 0.78), 4.2, 2.6, 0.45, Color(1.0, 0.94, 0.65, 0.02))
		2:
			_apply_outline(Color("#FACC15", 0.90), 5.8, 4.0, 0.50, Color(1.0, 0.94, 0.60, 0.04))
		3:
			_apply_outline(Color("#FDE047", 0.96), 7.2, 5.5, 0.55, Color(1.0, 0.96, 0.68, 0.05))
		4:
			_apply_outline(Color("#FEF08A", 1.0), 9.0, 7.5, 0.62, Color(1.0, 0.97, 0.78, 0.07))
		_:
			_apply_outline(Color("#FFFBEB", 1.0), 10.5, 9.5, 0.70, Color(1.0, 0.99, 0.86, 0.09))

func get_dbz_aura_stage() -> int:
	return _dbz_stage

func _is_dbz_lightning_sheet(sp: AnimatedSprite2D) -> bool:
	if sp == null or sp.sprite_frames == null:
		return false
	return sp.sprite_frames.has_animation(&"default") and sp.sprite_frames.get_frame_count(&"default") == 8

func _sync_dbz_sprite_lightning() -> void:
	if cat == null or not cat.is_dbz_cat():
		return
	var root_sp = get_node_or_null("AnimatedSprite")
	if not (root_sp is AnimatedSprite2D) or not _is_dbz_lightning_sheet(root_sp):
		return
	match _dbz_stage:
		0:
			if root_sp.sprite_frames.has_animation(&"dormant"):
				root_sp.animation = &"dormant"
			else:
				root_sp.animation = &"default"
			root_sp.pause()
			root_sp.frame = 0
			root_sp.speed_scale = 1.0
		1:
			root_sp.animation = &"default"
			root_sp.pause()
			root_sp.frame = 0
			root_sp.speed_scale = 1.0
		2:
			root_sp.animation = &"default"
			root_sp.pause()
			if _dbz_crackle_flash_left <= 0.0:
				root_sp.frame = 0
			root_sp.speed_scale = 1.0
		3:
			root_sp.animation = &"default"
			root_sp.speed_scale = 0.85
			if not root_sp.is_playing():
				root_sp.play()
		4:
			root_sp.animation = &"default"
			root_sp.speed_scale = 1.35
			if not root_sp.is_playing():
				root_sp.play()
		_:
			root_sp.animation = &"default"
			root_sp.speed_scale = 1.75
			if not root_sp.is_playing():
				root_sp.play()

func refresh_dbz_aura() -> void:
	var is_dbz: bool = (cat != null and cat.is_dbz_cat())
	var new_stage: int = cat.get_dbz_power_stage() if is_dbz else 0
	var compact: bool = not (placed_in_house or interactive_in_house)
	_dbz_stage = new_stage

	if is_dbz and new_stage > 0:
		if not is_instance_valid(_dbz_aura_back):
			_dbz_aura_back = DbzAuraNodeScript.new()
			_dbz_aura_back.name = "DbzAuraBack"
			_dbz_aura_back.layer_mode = "back"
			_dbz_aura_back.z_index = 0
			_dbz_aura_back.position = _base_sprite_pos
			add_child(_dbz_aura_back)
			move_child(_dbz_aura_back, 0)
		if not is_instance_valid(_dbz_aura_front):
			_dbz_aura_front = DbzAuraNodeScript.new()
			_dbz_aura_front.name = "DbzAuraFront"
			_dbz_aura_front.layer_mode = "front"
			_dbz_aura_front.z_index = 2
			_dbz_aura_front.position = _base_sprite_pos
			add_child(_dbz_aura_front)
		_dbz_aura_back.configure(new_stage, cat.popularity, compact)
		_dbz_aura_front.configure(new_stage, cat.popularity, compact)
	else:
		if is_instance_valid(_dbz_aura_back):
			_dbz_aura_back.configure(0, 0, compact)
		if is_instance_valid(_dbz_aura_front):
			_dbz_aura_front.configure(0, 0, compact)
		var root_sp = get_node_or_null("AnimatedSprite")
		if root_sp is AnimatedSprite2D and not _is_override_anim_active():
			root_sp.position = _base_sprite_pos
			root_sp.scale = _base_sprite_scale * _hover_scale_mult

	_sync_dbz_sprite_lightning()
	_update_process_enabled()
	_update_visual_highlight()

func refresh_gambler_chips(animate_add: bool = false) -> void:
	var boost: int = cat.gamble_cash_boost if cat != null else 0
	var compact: bool = not (placed_in_house or interactive_in_house)
	if boost > 0:
		if not is_instance_valid(_gambler_chips_node):
			_gambler_chips_node = GamblerChipsNodeScript.new()
			_gambler_chips_node.name = "GamblerChips"
			_gambler_chips_node.z_index = 4
			add_child(_gambler_chips_node)
		_gambler_chips_node.position = _base_sprite_pos
		_gambler_chips_node.configure(boost, compact, animate_add)
	else:
		if is_instance_valid(_gambler_chips_node):
			_gambler_chips_node.queue_free()
			_gambler_chips_node = null

func play_dbz_breakthrough_flash(stage: int = 1) -> void:
	var flash_col := Color("#FFFBEB") if stage >= 3 else Color("#FEF08A")
	play_caffeine_jitter(flash_col, 0.62)

func _apply_dbz_motion(delta: float) -> void:
	var root_sp = get_node_or_null("AnimatedSprite")
	if not (root_sp is AnimatedSprite2D):
		return
	_dbz_anim_time += delta
	# Stage 2: occasional quick sprite lightning crackle between clean frames
	if _dbz_stage == 2 and _is_dbz_lightning_sheet(root_sp):
		if _dbz_crackle_flash_left > 0.0:
			_dbz_crackle_flash_left -= delta
			if _dbz_crackle_flash_left <= 0.0:
				root_sp.frame = 0
		else:
			_dbz_crackle_timer -= delta
			if _dbz_crackle_timer <= 0.0:
				root_sp.frame = 1 if (int(floor(_dbz_anim_time * 10.0)) % 2 == 0) else 4
				_dbz_crackle_flash_left = 0.095
				_dbz_crackle_timer = randf_range(0.55, 1.15)

	if _is_override_anim_active():
		return

	var compact: bool = not (placed_in_house or interactive_in_house)
	var motion_scale: float = 0.65 if compact else 1.0
	var lift: float = 0.0
	var tremble := Vector2.ZERO
	var sx := 1.0
	var sy := 1.0

	match _dbz_stage:
		1:
			# Calm gentle energy breathing on the shelf
			var b := sin(_dbz_anim_time * 3.0)
			sx = 1.0 - 0.015 * b
			sy = 1.0 + 0.022 * b
		2:
			# Gentle DBZ levitation hover
			lift = (-4.0 + sin(_dbz_anim_time * 3.4) * 2.4) * motion_scale
		3:
			# Higher levitation + subtle micro-hum
			lift = (-6.0 + sin(_dbz_anim_time * 4.2) * 2.4) * motion_scale
			tremble = Vector2(sin(_dbz_anim_time * 38.0) * 0.55, cos(_dbz_anim_time * 43.0) * 0.40) * motion_scale
		4:
			# Elevated hover + tight capped high-energy power-tremble
			lift = (-8.0 + sin(_dbz_anim_time * 5.0) * 2.1) * motion_scale
			tremble = Vector2(sin(_dbz_anim_time * 49.0) * 1.55, cos(_dbz_anim_time * 57.0) * 1.10) * motion_scale
		_:
			# Supernova peak hover + capped intense energy rumble
			lift = (-9.0 + sin(_dbz_anim_time * 5.6) * 2.0) * motion_scale
			tremble = Vector2(sin(_dbz_anim_time * 61.0) * 2.1, cos(_dbz_anim_time * 69.0) * 1.5) * motion_scale

	root_sp.position = _base_sprite_pos + Vector2(tremble.x, lift + tremble.y)
	root_sp.scale = Vector2(_base_sprite_scale.x * _hover_scale_mult * sx, _base_sprite_scale.y * _hover_scale_mult * sy)
	var aura_pos := _base_sprite_pos + Vector2(0.0, lift * 0.65)
	if is_instance_valid(_dbz_aura_back):
		_dbz_aura_back.position = aura_pos
	if is_instance_valid(_dbz_aura_front):
		_dbz_aura_front.position = aura_pos

func _refresh_idle_animation_state() -> void:
	var new_style = _pick_idle_style_for_cat(cat) if _is_static_sprite() else IdleStyle.NONE
	if new_style == _idle_style:
		_update_process_enabled()
		return
	_idle_style = new_style
	_update_process_enabled()
	var root_sp = get_node_or_null("AnimatedSprite")
	if _idle_style == IdleStyle.NONE:
		if root_sp is AnimatedSprite2D:
			root_sp.offset = Vector2.ZERO
			root_sp.rotation = 0.0
			if not _is_override_anim_active() and _dbz_stage <= 0:
				root_sp.scale = _base_sprite_scale * _hover_scale_mult
	elif not _is_override_anim_active():
		_apply_idle_transform()

func _apply_idle_transform() -> void:
	var root_sp = get_node_or_null("AnimatedSprite")
	if not (root_sp is AnimatedSprite2D):
		return
	var b = clampf(_idle_blend, 0.0, 1.0)
	var sx = 1.0
	var sy = 1.0
	var rot = 0.0
	var off_y = 0.0
	var safe_scale_y = maxf(absf(_base_sprite_scale.y), 0.2)
	match _idle_style:
		IdleStyle.CALM:
			var omega = 2.35
			var s = sin(_idle_time * omega)
			var sway = sin(_idle_time * (omega * 0.5))
			sx = 1.0 - 0.025 * s * b
			sy = 1.0 + 0.033 * s * b
			rot = 0.033 * sway * b
			off_y = -((sy - 1.0) / maxf(sy, 0.5)) * (_idle_frame_height * 0.46)
		IdleStyle.PEPPY:
			var omega = 3.85
			var s = sin(_idle_time * omega)
			var sway = sin(_idle_time * (omega * 0.5))
			var hop = maxf(0.0, s)
			sx = 1.0 - 0.036 * s * b
			sy = 1.0 + 0.046 * s * b
			rot = 0.055 * sway * b
			var base_plant = -((sy - 1.0) / maxf(sy, 0.5)) * (_idle_frame_height * 0.46)
			off_y = base_plant - (hop * 1.8 * b / safe_scale_y)
		IdleStyle.FLOAT:
			var omega = 2.65
			var s = sin(_idle_time * omega)
			var sway = sin(_idle_time * (omega * 0.5) + 0.7)
			sx = 1.0 + 0.018 * s * b
			sy = 1.0 + 0.022 * s * b
			rot = 0.056 * sway * b
			off_y = (-4.2 * s * b) / safe_scale_y
		_:
			var omega = 2.95
			var s = sin(_idle_time * omega)
			var sway = sin(_idle_time * (omega * 0.5))
			sx = 1.0 - 0.032 * s * b
			sy = 1.0 + 0.042 * s * b
			rot = 0.046 * sway * b
			off_y = -((sy - 1.0) / maxf(sy, 0.5)) * (_idle_frame_height * 0.46)

	root_sp.scale = Vector2(_base_sprite_scale.x * _hover_scale_mult * sx, _base_sprite_scale.y * _hover_scale_mult * sy)
	root_sp.rotation = rot
	root_sp.offset = Vector2(0.0, off_y)

func _process(delta: float) -> void:
	if _idle_style == IdleStyle.NONE and _dbz_stage <= 0:
		set_process(false)
		return
	if _dbz_stage > 0:
		_apply_dbz_motion(delta)
	if _idle_style == IdleStyle.NONE:
		return
	_idle_time += delta
	var root_sp = get_node_or_null("AnimatedSprite")
	if not (root_sp is AnimatedSprite2D):
		return
	if _is_override_anim_active():
		_idle_blend = 0.0
		root_sp.offset = root_sp.offset.lerp(Vector2.ZERO, minf(1.0, delta * 14.0))
		root_sp.rotation = lerpf(root_sp.rotation, 0.0, minf(1.0, delta * 14.0))
		return
	_idle_blend = minf(1.0, _idle_blend + delta * 5.0)
	_apply_idle_transform()

func get_sprite_center_global() -> Vector2:
	var root_sp = get_node_or_null("AnimatedSprite")
	if root_sp is Node2D:
		return root_sp.global_position
	return global_position + Vector2(104, 71)

func play_enter_animation() -> void:
	var sprite_node = get_node_or_null("AnimatedSprite")
	if sprite_node == null:
		return
	_idle_blend = 0.0
	var target_scale: Vector2 = _base_sprite_scale
	sprite_node.scale = target_scale * 0.35
	if _enter_scale_tween and _enter_scale_tween.is_valid():
		_enter_scale_tween.kill()
	_enter_scale_tween = create_tween()
	_enter_scale_tween.tween_property(sprite_node, "scale", target_scale * 1.08, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_enter_scale_tween.tween_property(sprite_node, "scale", target_scale, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func play_link_pop(color: Color, flash_duration: float = 0.55) -> void:
	flash_highlight(color, flash_duration)
	var sprite_node = get_node_or_null("AnimatedSprite")
	if sprite_node == null:
		return
	_idle_blend = 0.0
	var base = _base_sprite_scale
	if _enter_scale_tween and _enter_scale_tween.is_valid():
		_enter_scale_tween.kill()
	if _pop_scale_tween and _pop_scale_tween.is_valid():
		_pop_scale_tween.kill()
	var squash = Vector2(base.x * 1.18, base.y * 0.86)
	var stretch = Vector2(base.x * 0.90, base.y * 1.16)
	_pop_scale_tween = create_tween()
	_pop_scale_tween.tween_property(sprite_node, "scale", squash, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pop_scale_tween.tween_property(sprite_node, "scale", stretch, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_scale_tween.tween_property(sprite_node, "scale", base, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func play_caffeine_jitter(color: Color = Color("#F5C542"), flash_duration: float = 0.55) -> void:
	play_link_pop(color, flash_duration)
	var sprite_node = get_node_or_null("AnimatedSprite")
	if sprite_node == null:
		return
	if _jitter_tween and _jitter_tween.is_valid():
		_jitter_tween.kill()
		sprite_node.position = _base_sprite_pos
	var p = _base_sprite_pos
	_jitter_tween = create_tween()
	_jitter_tween.tween_property(sprite_node, "position", p + Vector2(7, -4), 0.035)
	_jitter_tween.tween_property(sprite_node, "position", p + Vector2(-7, -2), 0.035)
	_jitter_tween.tween_property(sprite_node, "position", p + Vector2(6, -5), 0.035)
	_jitter_tween.tween_property(sprite_node, "position", p + Vector2(-5, -1), 0.035)
	_jitter_tween.tween_property(sprite_node, "position", p + Vector2(3, -3), 0.035)
	_jitter_tween.tween_property(sprite_node, "position", p, 0.045)

func play_drop_in_animation(drop_height: float = 175.0, duration: float = 0.28) -> void:
	var sprite_node = get_node_or_null("AnimatedSprite")
	if sprite_node == null:
		return
	_idle_blend = 0.0
	var base_p = _base_sprite_pos
	var base_s = _base_sprite_scale
	if _enter_scale_tween and _enter_scale_tween.is_valid():
		_enter_scale_tween.kill()
	if _jitter_tween and _jitter_tween.is_valid():
		_jitter_tween.kill()
	sprite_node.position = base_p - Vector2(0.0, drop_height)
	sprite_node.scale = Vector2(base_s.x * 0.86, base_s.y * 1.18)
	_jitter_tween = create_tween()
	_jitter_tween.tween_property(sprite_node, "position", base_p, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_jitter_tween.tween_property(sprite_node, "scale", Vector2(base_s.x * 1.20, base_s.y * 0.82), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_jitter_tween.tween_property(sprite_node, "scale", base_s, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func play_kirby_inhale_squash(inhale_duration: float = 0.44) -> void:
	var sprite_node = get_node_or_null("AnimatedSprite")
	if sprite_node == null:
		return
	_idle_blend = 0.0
	var base_s = _base_sprite_scale
	if _pop_scale_tween and _pop_scale_tween.is_valid():
		_pop_scale_tween.kill()
	var dur = maxf(0.08, inhale_duration)
	_pop_scale_tween = create_tween()
	_pop_scale_tween.tween_property(sprite_node, "scale", Vector2(base_s.x * 1.12, base_s.y * 1.08), dur * 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pop_scale_tween.tween_property(sprite_node, "scale", Vector2(base_s.x * 1.18, base_s.y * 0.94), dur * 0.56).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Cute puffed-cheek gulp right before swallow burst
	_pop_scale_tween.tween_property(sprite_node, "scale", Vector2(base_s.x * 1.24, base_s.y * 1.16), dur * 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_scale_tween.tween_property(sprite_node, "scale", base_s, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func is_ditto_transformed() -> bool:
	return _ditto_transformed

func get_ditto_amount() -> float:
	return _ditto_amount

func apply_ditto_form(target_scene: PackedScene) -> void:
	if target_scene == null:
		return
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
		_is_flashing = false
	var old_sp = get_node_or_null("AnimatedSprite")
	var old_idx: int = -1
	var base_p: Vector2 = _base_sprite_pos
	if old_sp != null:
		old_idx = old_sp.get_index()
		remove_child(old_sp)
		old_sp.queue_free()
	_outline_materials.clear()

	var new_sp = target_scene.instantiate()
	new_sp.name = "AnimatedSprite"
	new_sp.position = base_p
	add_child(new_sp)
	if old_idx >= 0 and old_idx < get_child_count():
		move_child(new_sp, old_idx)

	if new_sp is AnimatedSprite2D:
		var sprite_v2 = get_animated_sprite_original_frame_size(new_sp)
		if sprite_v2.y > 0.0:
			_idle_frame_height = sprite_v2.y
		if sprite_v2.x > 0 and sprite_v2.y > 0 and (sprite_v2.x != 128 or sprite_v2.y != 128):
			new_sp.scale = Vector2(128.0 / sprite_v2.x, 128.0 / sprite_v2.y)
	_base_sprite_scale = new_sp.scale
	_base_sprite_pos = base_p

	var anim_state = cat.get_animation_state() if cat != null else ""
	if new_sp is AnimatedSprite2D and not anim_state.is_empty() and new_sp.sprite_frames and new_sp.sprite_frames.has_animation(anim_state):
		new_sp.play(anim_state)
	elif new_sp.has_method("play"):
		new_sp.play()

	_ditto_transformed = true
	_ditto_amount = 1.0
	_refresh_idle_animation_state()
	refresh_dbz_aura()
	refresh_gambler_chips()
	_sync_salvage_badges()
	_refresh_live_tooltip()

func play_ditto_transform(target_scene: PackedScene, morph_duration: float = 0.28) -> void:
	var sprite_node = get_node_or_null("AnimatedSprite")
	if sprite_node == null:
		apply_ditto_form(target_scene)
		return
	_idle_blend = 0.0
	_ditto_transformed = true
	if _enter_scale_tween and _enter_scale_tween.is_valid():
		_enter_scale_tween.kill()
	if _pop_scale_tween and _pop_scale_tween.is_valid():
		_pop_scale_tween.kill()
	if _ditto_tween and _ditto_tween.is_valid():
		_ditto_tween.kill()

	var base_s = _base_sprite_scale
	var dur = maxf(0.08, morph_duration)
	_ditto_tween = create_tween()
	# Jelly wobble & melt before swapping into the Ditto-colored target form
	_ditto_tween.tween_property(sprite_node, "scale", Vector2(base_s.x * 1.24, base_s.y * 0.78), dur * 0.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_ditto_tween.tween_property(sprite_node, "scale", Vector2(base_s.x * 0.80, base_s.y * 1.22), dur * 0.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_ditto_tween.tween_property(sprite_node, "scale", Vector2(base_s.x * 1.16, base_s.y * 0.64), dur * 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_ditto_tween.tween_callback(func():
		if not is_inside_tree():
			return
		apply_ditto_form(target_scene)
		flash_highlight(Color("#CB8EEB"), 0.42)
		var morphed_sp = get_node_or_null("AnimatedSprite")
		if morphed_sp == null:
			return
		var new_base = _base_sprite_scale
		morphed_sp.scale = Vector2(new_base.x * 0.68, new_base.y * 1.28)
		_ditto_tween = create_tween()
		_ditto_tween.tween_property(morphed_sp, "scale", Vector2(new_base.x * 1.15, new_base.y * 0.88), 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_ditto_tween.tween_property(morphed_sp, "scale", new_base, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	)

func get_current_frame_texture() -> Texture2D:
	var sprites = _get_animated_sprites()
	for sp in sprites:
		var sf: SpriteFrames = sp.sprite_frames
		if sf == null:
			continue
		var anim_name: StringName = sp.animation
		if anim_name == &"" or not sf.has_animation(anim_name):
			var names = sf.get_animation_names()
			if names.is_empty():
				continue
			anim_name = names[0]
		if sf.has_animation(anim_name) and sf.get_frame_count(anim_name) > 0:
			var idx = clampi(sp.frame, 0, sf.get_frame_count(anim_name) - 1)
			var tex = sf.get_frame_texture(anim_name, idx)
			if tex != null:
				return tex
	return null

func set_glow(enabled: bool, color: Color = Color(0.2, 0.95, 1.0, 1.0)) -> void:
	if enabled:
		_apply_outline(color, 4.5, 4.0, 0.45)
	else:
		_update_visual_highlight()

func flash_highlight(color: Color = Color(0.4, 0.95, 1.0, 1.0), duration: float = 0.55) -> void:
	if _is_teleporting:
		return
	var sprites = _get_animated_sprites()
	if sprites.is_empty():
		return
	if _flash_tween and _flash_tween.is_valid():
		_flash_tween.kill()
	_is_flashing = true
	var start_outline = Color(color.r, color.g, color.b, 1.0)
	var start_tint = Color(color.r, color.g, color.b, 0.28)
	_apply_outline(start_outline, 5.5, 0.0, 1.0, start_tint)
	_flash_tween = create_tween().set_parallel(true)
	for sp in sprites:
		var mat = _get_or_create_outline_material(sp)
		_flash_tween.tween_property(mat, "shader_parameter/outline_color:a", 0.0, duration).set_ease(Tween.EASE_OUT)
		_flash_tween.tween_property(mat, "shader_parameter/tint_color:a", 0.0, duration).set_ease(Tween.EASE_OUT)
	_flash_tween.chain().tween_callback(func():
		_is_flashing = false
		if is_inside_tree():
			_update_visual_highlight()
	)

func set_target_state(state: int) -> void:
	# state: CASTING (2), VALID (1), NORMAL (0), INVALID (-1)
	_target_state = state
	if state != TargetState.VALID:
		_salvage_mode = false
		_salvage_selected = false
		_salvage_zero_yield = false
		_sync_salvage_badges()
	if state != TargetState.NORMAL and not _salvage_mode and _tooltip_pinned:
		unpin_tap_tooltip()
	if state != TargetState.VALID:
		_animate_hover_scale(false)
	elif _is_hovered or _salvage_selected:
		_animate_hover_scale(true)
	_update_visual_highlight()

func _sync_salvage_badges() -> void:
	if is_instance_valid(_zero_yield_tag):
		_zero_yield_tag.visible = _salvage_mode and _salvage_zero_yield and not hide_overlay_badges
	if is_instance_valid(_ability_badge):
		if _salvage_mode:
			_ability_badge.add_theme_stylebox_override("panel", _sb_spent_orb)
			_ability_badge.modulate = Color(1, 1, 1, 0.62)
		else:
			_ability_badge.add_theme_stylebox_override("panel", _sb_ability_orb)
			_ability_badge.modulate = Color.WHITE
	if has_node("AbilityIcon"):
		if _salvage_mode:
			$AbilityIcon.modulate = Color(0.82, 0.78, 0.74, 0.55)
		elif cat != null:
			update_ability_icon()

func set_bust_salvage_state(active: bool, is_zero_yield: bool = false, is_selected: bool = false) -> void:
	_salvage_mode = active
	_salvage_zero_yield = active and is_zero_yield
	_salvage_selected = active and is_selected
	_target_state = TargetState.VALID if active else TargetState.NORMAL
	if not active and _tooltip_pinned:
		unpin_tap_tooltip()
	_sync_salvage_badges()
	_animate_hover_scale(active and (_is_hovered or _salvage_selected))
	_update_visual_highlight()

func is_valid_target() -> bool:
	return _target_state == TargetState.VALID

func bounce(node, bounce_height, bounce_duration):
	var original_position = node.position

	var tween = create_tween().set_loops()
	tween.tween_property(node, "position:y", original_position.y - bounce_height / 2, bounce_duration).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(node, "position:y", original_position.y + bounce_height / 2, bounce_duration).set_ease(Tween.EASE_IN_OUT)

func _apply_material_to_sprite(node: Node, mat: Material) -> void:
	if node is CanvasItem:
		node.material = mat
	for child in node.get_children():
		if child is CanvasItem:
			child.material = mat

func transporter_animation(animation_duration: float = 3.0) -> void:
	var sprite_node = get_node_or_null("AnimatedSprite")
	if sprite_node == null:
		printerr("Can't teleport null $AnimatedSprite")
		return
	if _dissolve_material == null:
		return
		
	print("transporter_animation...")
	_is_teleporting = true
	_dissolve_material.set_shader_parameter("dissolve_amount", 0.0)
	_apply_material_to_sprite(sprite_node, _dissolve_material)

	var tween = create_tween()
	tween.tween_property(_dissolve_material, "shader_parameter/dissolve_amount", 1.0, animation_duration).from(0.0)
	tween.set_ease(Tween.EASE_IN)

	particles.emitting = true
	await get_tree().create_timer(animation_duration).timeout
	if not is_inside_tree():
		return
	
	particles.emitting = false
	_dissolve_material.set_shader_parameter("dissolve_amount", 0.0)
	_apply_material_to_sprite(sprite_node, null)
	_is_teleporting = false
	_update_visual_highlight()

func remove_button_styling():
	var style = StyleBoxEmpty.new()

	self.add_theme_stylebox_override("hover", style)
	self.add_theme_stylebox_override("pressed", style)
	self.add_theme_stylebox_override("focus", style)

static func _ensure_pill_styles() -> void:
	if _sb_pop_pos != null:
		return
	_sb_pop_pos = UIStyle.make_resource_pill_style("pop")
	_sb_pop_neg = UIStyle.make_resource_pill_style("pop_neg")
	_sb_cash_pos = UIStyle.make_resource_pill_style("cash")
	_sb_cash_neg = UIStyle.make_resource_pill_style("cash_neg")
	_sb_pop_flash = UIStyle.make_resource_pill_style("pop_flash")
	_sb_cash_flash = UIStyle.make_resource_pill_style("cash_flash")
	_sb_neg_flash = UIStyle.make_resource_pill_style("neg_flash")
	_sb_ability_orb = UIStyle.make_resource_pill_style("ability_orb")
	_sb_spent_orb = UIStyle.make_panel_style(Color(0.28, 0.23, 0.20, 0.90), Color("#B8ACA0"), 16, 2, 2, 0, 0)
	_sb_noise_red = UIStyle.make_resource_pill_style("noise")
	_sb_noise_green = UIStyle.make_resource_pill_style("quiet")
	_sb_silenced_pill = UIStyle.make_panel_style(Color("#5C524B"), Color("#D4C3B0"), 16, 2, 2, 0, 0)

static func _strip_cash_prefix(raw: String) -> String:
	var s = raw.strip_edges()
	if s.begins_with("-$"):
		return "-" + s.substr(2)
	if s.begins_with("$"):
		return s.substr(1)
	return s

static func _format_cash_display(raw_no_dollar: String) -> String:
	var s = _strip_cash_prefix(raw_no_dollar)
	if s.begins_with("-"):
		return "-$" + s.substr(1)
	return "$" + s

func _apply_split_pills_visuals() -> void:
	_ensure_pill_styles()
	if hide_overlay_badges:
		$PopularityLabel.visible = false
		$CashLabel.visible = false
		if is_instance_valid(_pop_pill):
			_pop_pill.visible = false
		if is_instance_valid(_cash_pill):
			_cash_pill.visible = false
		return
	var pop_txt: String = $PopularityLabel.text.strip_edges()
	var pop_is_zero: bool = (pop_txt == "0" or pop_txt.is_empty())
	var pop_is_neg: bool = pop_txt.begins_with("-")
	$PopularityLabel.visible = (not pop_is_zero) or _pop_pill_flashing
	if is_instance_valid(_pop_pill):
		_pop_pill.visible = (not pop_is_zero) or _pop_pill_flashing
		if not pop_is_zero and not _pop_pill_flashing:
			_pop_pill.add_theme_stylebox_override("panel", _sb_pop_neg if pop_is_neg else _sb_pop_pos)
	if not pop_is_zero:
		$PopularityLabel.add_theme_color_override("font_color", UIStyle.NOISE_NEG_INK if pop_is_neg else UIStyle.POP_PILL_INK)
		var pop_sz: int = 18 if pop_txt.length() >= 3 else 21
		$PopularityLabel.add_theme_font_size_override("font_size", pop_sz)

	var cash_raw: String = _strip_cash_prefix($CashLabel.text)
	var cash_txt: String = _format_cash_display(cash_raw)
	$CashLabel.text = cash_txt
	var cash_is_zero: bool = (cash_raw == "0" or cash_raw.is_empty())
	var cash_is_neg: bool = cash_raw.begins_with("-")
	$CashLabel.visible = (not cash_is_zero) or _cash_pill_flashing
	if is_instance_valid(_cash_pill):
		_cash_pill.visible = (not cash_is_zero) or _cash_pill_flashing
		if not cash_is_zero and not _cash_pill_flashing:
			_cash_pill.add_theme_stylebox_override("panel", _sb_cash_neg if cash_is_neg else _sb_cash_pos)
	if not cash_is_zero:
		$CashLabel.add_theme_color_override("font_color", UIStyle.NOISE_NEG_INK if cash_is_neg else UIStyle.CASH_PILL_INK)
		var cash_sz: int = 16 if cash_txt.length() >= 4 else (18 if cash_txt.length() == 3 else 20)
		$CashLabel.add_theme_font_size_override("font_size", cash_sz)

func _refresh_live_tooltip() -> void:
	if cat == null or not has_node("CatTooltip"):
		return
	if not (_is_hovered or _tooltip_pinned):
		return
	var tt = $CatTooltip
	if tt.visible or (tt.tooltip_timer != null and not tt.tooltip_timer.is_stopped()):
		tt._apply_text(_build_tooltip_text())

func set_live_stats(live_pop: int, live_cash: int, banked_cash: int = -1) -> void:
	_has_live_stats = true
	_live_pop = live_pop
	_live_cash = live_cash
	if banked_cash >= 0:
		_banked_cash = banked_cash
		_has_banked_cash = true
	_refresh_live_tooltip()

func _has_clickable_active_ability_type() -> bool:
	if cat == null:
		return false
	return cat.ability_type in [
		Cat.AbilityType.PEEK,
		Cat.AbilityType.BOOT,
		Cat.AbilityType.FETCH,
		Cat.AbilityType.TELEPORT,
		Cat.AbilityType.SILENCE_CATS,
		Cat.AbilityType.STAR_SWAP,
		Cat.AbilityType.SCORE_NEXT_CAT,
		Cat.AbilityType.SCORE_AND_RETURN,
		Cat.AbilityType.SCORE_CAT,
		Cat.AbilityType.BUFF_CAT,
		Cat.AbilityType.VAMPIRE_BITE,
		Cat.AbilityType.REFRESH_CATS,
		Cat.AbilityType.COPY_CAT,
		Cat.AbilityType.SUMMON_POKEMON,
		Cat.AbilityType.REMOVE_CAT,
		Cat.AbilityType.GAMBLE,
		Cat.AbilityType.GAMBLE_2D6,
	]

func _layout_noise_pill(show_noisy: bool, show_quiet: bool, count_text: String) -> void:
	_ensure_pill_styles()
	if hide_overlay_badges:
		$NoiseIcon.visible = false
		$NoiseIcon2.visible = false
		if is_instance_valid(_noise_badge):
			_noise_badge.visible = false
		if is_instance_valid(_noise_count_label):
			_noise_count_label.visible = false
		if is_instance_valid(_spent_ability_badge):
			_spent_ability_badge.visible = false
		if is_instance_valid(_silenced_badge):
			_silenced_badge.visible = false
		return
	var is_in_house: bool = placed_in_house or interactive_in_house
	var ability_shown: bool = cat != null and cat.has_active_ability() and not cat.ability_used and not (cat.ability_type == Cat.AbilityType.SHAKE_MARACAS and cat.silenced)
	var show_spent_ability: bool = is_in_house and cat != null and cat.ability_used and _has_clickable_active_ability_type() and not ability_shown
	var show_silenced: bool = is_in_house and cat != null and cat.silenced and (cat.trouble > 0 or cat.ability_type == Cat.AbilityType.SHAKE_MARACAS)
	var left_slot_taken: bool = ability_shown or show_spent_ability
	var anchor := Vector2(48.0, 25.0) if left_slot_taken else Vector2(10.0, 25.0)

	if is_instance_valid(_spent_ability_badge):
		_spent_ability_badge.visible = show_spent_ability
		if show_spent_ability:
			_spent_ability_badge.position = Vector2(-5.0, 10.0)
			if is_instance_valid(_spent_ability_icon):
				_spent_ability_icon.texture = $AbilityIcon.texture

	if is_instance_valid(_silenced_badge):
		_silenced_badge.visible = show_silenced
		if show_silenced:
			_silenced_badge.position = anchor - Vector2(16.0, 16.0)

	var show_any: bool = show_noisy or show_quiet
	var has_count: bool = show_noisy and not count_text.is_empty()
	$NoiseIcon.visible = show_noisy
	$NoiseIcon2.visible = show_quiet
	if is_instance_valid(_noise_badge):
		_noise_badge.visible = show_any
		if show_any:
			_noise_badge.add_theme_stylebox_override("panel", _sb_noise_red if show_noisy else _sb_noise_green)
			if has_count:
				# Left-aligned with the Pop/Cash pills (-19) so multi-noise capsules stay inside every card & slot
				var cap_w: float = 68.0 if count_text.length() >= 2 else 60.0
				var left_x: float = (anchor.x - 16.0) if left_slot_taken else -19.0
				_noise_badge.position = Vector2(left_x, anchor.y - 16.0)
				_noise_badge.size = Vector2(cap_w, 32.0)
				$NoiseIcon.position = Vector2(left_x + 15.0, anchor.y)
				if is_instance_valid(_noise_count_label):
					_noise_count_label.visible = true
					_noise_count_label.text = count_text
					_noise_count_label.position = Vector2(left_x + 25.0, anchor.y - 14.0)
					_noise_count_label.size = Vector2(cap_w - 29.0, 28.0)
			else:
				_noise_badge.position = anchor - Vector2(16.0, 16.0)
				_noise_badge.size = Vector2(32.0, 32.0)
				$NoiseIcon.position = anchor
				$NoiseIcon2.position = anchor
				if is_instance_valid(_noise_count_label):
					_noise_count_label.visible = false
					_noise_count_label.text = ""
	elif is_instance_valid(_noise_count_label):
		_noise_count_label.visible = has_count
		_noise_count_label.text = count_text

func update_labels():
	$AbilityLabel.text = ""
	var is_in_house = placed_in_house or interactive_in_house
	var show_noisy := false
	var show_quiet := false
	var noise_count_txt := ""
	if cat.trouble > 0 and not cat.silenced:
		show_noisy = true
		if cat.trouble > 1:
			noise_count_txt = "×%d" % cat.trouble
	elif cat.trouble < 0:
		show_quiet = true
	elif not is_in_house and cat.ability_type == Cat.AbilityType.SET_NOISE_TWO and not cat.silenced:
		show_noisy = true
		noise_count_txt = "→2"
	elif not is_in_house and cat.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE and not cat.silenced:
		show_noisy = true
		noise_count_txt = "@2"
	_layout_noise_pill(show_noisy, show_quiet, noise_count_txt)

	if cat != null and show_name:
		$CatLabel.text = cat.name
	else:
		$CatLabel.visible = false

	var cash_raw: String = _strip_cash_prefix($CashLabel.text)
	if cat.ability_used or (cat.ability_type == Cat.AbilityType.SHAKE_MARACAS and cat.silenced):
		if cat.ability_type == Cat.AbilityType.SHAKE_MARACAS and cash_raw.ends_with("+"):
			cash_raw = cash_raw.trim_suffix("+")
		$CashLabel.text = cash_raw
		$AbilityIcon.visible = false
		if is_instance_valid(_ability_badge):
			_ability_badge.visible = false
		_apply_split_pills_visuals()
		return

	match cat.ability_type:
		Cat.AbilityType.SCORE_CASH, Cat.AbilityType.SHAKE_MARACAS:
			if not cash_raw.ends_with("+"):
				cash_raw = cash_raw + "+"
			$CashLabel.text = cash_raw
		Cat.AbilityType.SCORE_POP:
			if not $PopularityLabel.text.ends_with("+"):
				$PopularityLabel.text = $PopularityLabel.text + "+"
		Cat.AbilityType.QUANTUM_CAT:
			$CashLabel.text = str(cat.get_cash([]))
			$PopularityLabel.text = str(cat.get_popularity([], 0))
	_apply_split_pills_visuals()

func _flash_stat_pill(is_cash: bool, amount: int, duration: float) -> void:
	_ensure_pill_styles()
	var pill: Panel = _cash_pill if is_cash else _pop_pill
	var lbl: Label = $CashLabel if is_cash else $PopularityLabel
	if not is_instance_valid(pill) or not is_instance_valid(lbl):
		return

	if is_cash:
		if _cash_pill_flash_tween and _cash_pill_flash_tween.is_valid():
			_cash_pill_flash_tween.kill()
		_cash_pill_flashing = true
	else:
		if _pop_pill_flash_tween and _pop_pill_flash_tween.is_valid():
			_pop_pill_flash_tween.kill()
		_pop_pill_flashing = true

	var flash_sb: StyleBoxFlat
	var start_mod: Color
	if amount < 0:
		flash_sb = _sb_neg_flash
		start_mod = Color(1.42, 1.05, 1.05, 1.0)
	elif is_cash:
		flash_sb = _sb_cash_flash
		start_mod = Color(1.12, 1.46, 1.20, 1.0)
	else:
		flash_sb = _sb_pop_flash
		start_mod = Color(1.44, 1.36, 1.05, 1.0)

	pill.visible = true
	lbl.visible = true
	pill.pivot_offset = pill.size * 0.5
	lbl.pivot_offset = lbl.size * 0.5
	pill.add_theme_stylebox_override("panel", flash_sb)
	pill.scale = Vector2.ONE
	lbl.scale = Vector2.ONE
	pill.modulate = start_mod
	lbl.modulate = start_mod

	var dur: float = maxf(0.05, duration)
	var up_t: float = minf(0.09, dur * 0.25)
	var down_t: float = maxf(0.03, dur - up_t)
	var peak_scale := Vector2(1.24, 1.24)

	var tw = create_tween()
	tw.set_parallel(true)
	tw.tween_property(pill, "scale", peak_scale, up_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", peak_scale, up_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().set_parallel(true)
	tw.tween_property(pill, "scale", Vector2.ONE, down_t).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector2.ONE, down_t).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(pill, "modulate", Color.WHITE, down_t).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate", Color.WHITE, down_t).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func():
		if is_cash:
			_cash_pill_flashing = false
		else:
			_pop_pill_flashing = false
		if is_inside_tree():
			pill.scale = Vector2.ONE
			lbl.scale = Vector2.ONE
			pill.modulate = Color.WHITE
			lbl.modulate = Color.WHITE
			_apply_split_pills_visuals()
	)
	if is_cash:
		_cash_pill_flash_tween = tw
	else:
		_pop_pill_flash_tween = tw

func is_pop_pill_flashing() -> bool:
	return _pop_pill_flashing

func is_cash_pill_flashing() -> bool:
	return _cash_pill_flashing

func _layout_score_popups() -> void:
	var pop_vis: bool = $ScorePopLabel.visible
	var cash_vis: bool = $ScoreCashLabel.visible
	if pop_vis and cash_vis:
		$ScorePopLabel.position.x = -14.0
		$ScorePopLabel.size = Vector2(98.0, 52.0)
		$ScorePopLabel.pivot_offset = $ScorePopLabel.size * 0.5
		$ScoreCashLabel.position.x = 84.0
		$ScoreCashLabel.size = Vector2(102.0, 52.0)
		$ScoreCashLabel.pivot_offset = $ScoreCashLabel.size * 0.5
	elif pop_vis:
		$ScorePopLabel.position.x = 10.0
		$ScorePopLabel.size = Vector2(160.0, 52.0)
		$ScorePopLabel.pivot_offset = $ScorePopLabel.size * 0.5
	elif cash_vis:
		$ScoreCashLabel.position.x = 10.0
		$ScoreCashLabel.size = Vector2(160.0, 52.0)
		$ScoreCashLabel.pivot_offset = $ScoreCashLabel.size * 0.5

func _animate_score_popup(lbl: Label, is_cash: bool, duration: float) -> void:
	var base_y: float = -22.0
	lbl.position.y = base_y
	lbl.scale = Vector2(0.84, 0.84)
	lbl.pivot_offset = lbl.size * 0.5
	if is_cash and _score_cash_tween and _score_cash_tween.is_valid():
		_score_cash_tween.kill()
	elif not is_cash and _score_pop_tween and _score_pop_tween.is_valid():
		_score_pop_tween.kill()
	var dur: float = maxf(0.08, duration)
	var pop_in: float = minf(0.12, dur * 0.25)
	var float_t: float = maxf(0.05, dur - pop_in)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2(1.06, 1.06), pop_in).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:y", base_y - 6.0, pop_in).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().set_parallel(true)
	tw.tween_property(lbl, "scale", Vector2.ONE, minf(0.12, float_t)).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position:y", base_y - 12.0, float_t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if is_cash:
		_score_cash_tween = tw
	else:
		_score_pop_tween = tw

func score_popularity_animation(popularity, animation_duration):
	if popularity == 0:
		return

	if popularity > 0:
		$ScorePopLabel.text = "+" + str(popularity)
		$ScorePopLabel.modulate = Color.WHITE
		$ScorePopLabel.add_theme_color_override("font_color", UIStyle.POP_COLOR)
		$ScorePopLabel.add_theme_color_override("font_outline_color", UIStyle.POP_OUTLINE)
		flash_highlight(Color(1.0, 0.88, 0.2, 1.0), animation_duration)
	elif popularity < 0:
		$ScorePopLabel.text = str(popularity)
		$ScorePopLabel.modulate = Color.WHITE
		$ScorePopLabel.add_theme_color_override("font_color", UIStyle.NOISE_BRIGHT)
		$ScorePopLabel.add_theme_color_override("font_outline_color", Color("#4A0E0E"))
		flash_highlight(Color(1.0, 0.2, 0.2, 1.0), animation_duration)
	_flash_stat_pill(false, int(popularity), float(animation_duration))
	$AudioStreamPlayer2D.stream = PopularityBingSound
	$AudioStreamPlayer2D.play()

	$ScorePopLabel.visible = true
	_layout_score_popups()
	_animate_score_popup($ScorePopLabel, false, float(animation_duration))
	await get_tree().create_timer(animation_duration).timeout
	if not is_inside_tree():
		return
	$ScorePopLabel.visible = false
	$ScorePopLabel.position.y = -22.0
	$ScorePopLabel.scale = Vector2.ONE
	_layout_score_popups()

func score_cash_animation(cash, animation_duration):
	if cash == 0:
		return

	$ScoreCashLabel.visible = true

	if cash > 0:
		$ScoreCashLabel.text = "+$%d" % int(cash)
		$ScoreCashLabel.modulate = Color.WHITE
		$ScoreCashLabel.add_theme_color_override("font_color", UIStyle.CASH_COLOR)
		$ScoreCashLabel.add_theme_color_override("font_outline_color", UIStyle.CASH_OUTLINE)
		flash_highlight(Color(0.15, 0.95, 0.35, 1.0), animation_duration)
		if is_instance_valid(_cash_audio_player):
			_cash_audio_player.stream = CashScoreSound
			_cash_audio_player.play()
	else:
		$ScoreCashLabel.text = "-$%d" % abs(int(cash))
		$ScoreCashLabel.modulate = Color.WHITE
		$ScoreCashLabel.add_theme_color_override("font_color", UIStyle.NOISE_BRIGHT)
		$ScoreCashLabel.add_theme_color_override("font_outline_color", Color("#4A0E0E"))
		flash_highlight(Color(1.0, 0.2, 0.2, 1.0), animation_duration)
	_flash_stat_pill(true, int(cash), float(animation_duration))
	_layout_score_popups()
	_animate_score_popup($ScoreCashLabel, true, float(animation_duration))

	await get_tree().create_timer(animation_duration).timeout
	if not is_inside_tree():
		return
	$ScoreCashLabel.visible = false
	$ScoreCashLabel.position.y = -22.0
	$ScoreCashLabel.scale = Vector2.ONE
	_layout_score_popups()
	
func _ready():
	set_process(false)
	focus_mode = Control.FOCUS_NONE
	if not disabled:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_long_press_timer = Timer.new()
	_long_press_timer.wait_time = LONG_PRESS_DURATION
	_long_press_timer.one_shot = true
	_long_press_timer.timeout.connect(_on_long_press_timeout)
	add_child(_long_press_timer)
	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)
	_ensure_pill_styles()
	$PopularityLabel.text = str(cat.get_popularity([], 0))
	$CashLabel.text = str(cat.get_cash([]))
	var badge_font = UIStyle.get_font()
	if badge_font:
		$PopularityLabel.add_theme_font_override("font", badge_font)
		$CashLabel.add_theme_font_override("font", badge_font)
	$PopularityLabel.add_theme_constant_override("outline_size", 0)
	$CashLabel.add_theme_constant_override("outline_size", 0)
	UIStyle.style_pop_label($ScorePopLabel, 38, 5)
	UIStyle.style_cash_label($ScoreCashLabel, 38, 5)
	$ScorePopLabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	$ScorePopLabel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	$ScoreCashLabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	$ScoreCashLabel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	$CatLabel.add_theme_color_override("font_color", UIStyle.INK_DARK)
	$CatTooltip.tooltip_delay = 0.35 if interactive_in_house else 0.15
	$ScoreCat.visible = false
	$AbilityInUseRect.visible = false

	_cash_audio_player = AudioStreamPlayer2D.new()
	_cash_audio_player.name = "CashAudioPlayer"
	_cash_audio_player.volume_db = -6.0
	add_child(_cash_audio_player)

	# Outlined high-contrast gold star icon so stars never fade on light walls
	$StarIcon.texture = UIStyle.create_gold_star_icon(64)
	$StarIcon.position = Vector2(156, 26)
	$StarIcon.scale = Vector2(0.75, 0.75)

	$PopularityLabel.z_index = 31
	$CashLabel.z_index = 31
	$AbilityIcon.z_index = 31
	$NoiseIcon.z_index = 31
	$NoiseIcon2.z_index = 31
	$StarIcon.z_index = 31
	$ScorePopLabel.z_index = 33
	$ScoreCashLabel.z_index = 33

	_pop_pill = Panel.new()
	_pop_pill.name = "PopPill"
	_pop_pill.visible = false
	_pop_pill.z_index = 30
	_pop_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pop_pill.position = Vector2(-19, 47)
	_pop_pill.size = Vector2(58, 32)
	_pop_pill.add_theme_stylebox_override("panel", _sb_pop_pos)
	add_child(_pop_pill)

	_cash_pill = Panel.new()
	_cash_pill.name = "CashPill"
	_cash_pill.visible = false
	_cash_pill.z_index = 30
	_cash_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cash_pill.position = Vector2(-19, 83)
	_cash_pill.size = Vector2(58, 32)
	_cash_pill.add_theme_stylebox_override("panel", _sb_cash_pos)
	add_child(_cash_pill)

	_ability_badge = Panel.new()
	_ability_badge.name = "AbilityBadge"
	_ability_badge.visible = false
	_ability_badge.z_index = 30
	_ability_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ability_badge.position = $AbilityIcon.position - Vector2(18, 18)
	_ability_badge.size = Vector2(36, 36)
	_ability_badge.add_theme_stylebox_override("panel", _sb_ability_orb)
	add_child(_ability_badge)

	_spent_ability_badge = Panel.new()
	_spent_ability_badge.name = "SpentAbilityBadge"
	_spent_ability_badge.visible = false
	_spent_ability_badge.z_index = 30
	_spent_ability_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spent_ability_badge.position = Vector2(-5, 10)
	_spent_ability_badge.size = Vector2(30, 30)
	_spent_ability_badge.add_theme_stylebox_override("panel", _sb_spent_orb)
	add_child(_spent_ability_badge)

	_spent_ability_icon = TextureRect.new()
	_spent_ability_icon.name = "SpentIcon"
	_spent_ability_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_spent_ability_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_spent_ability_icon.custom_minimum_size = Vector2(18, 18)
	_spent_ability_icon.position = Vector2(6, 6)
	_spent_ability_icon.size = Vector2(18, 18)
	_spent_ability_icon.modulate = Color(0.82, 0.78, 0.74, 0.55)
	_spent_ability_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spent_ability_badge.add_child(_spent_ability_icon)

	var spent_chk_bg := Panel.new()
	spent_chk_bg.name = "SpentCheck"
	spent_chk_bg.position = Vector2(18, 18)
	spent_chk_bg.size = Vector2(15, 15)
	spent_chk_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spent_chk_bg.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#5A4E44"), UIStyle.CREAM_BG, 8, 1, 0, 0, 0))
	_spent_ability_badge.add_child(spent_chk_bg)

	var spent_chk_lbl := Label.new()
	spent_chk_lbl.text = "✓"
	spent_chk_lbl.position = Vector2(0, -1)
	spent_chk_lbl.size = Vector2(15, 16)
	spent_chk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	spent_chk_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	spent_chk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spent_chk_lbl.add_theme_color_override("font_color", UIStyle.CREAM_BG)
	spent_chk_lbl.add_theme_font_size_override("font_size", 10)
	if badge_font:
		spent_chk_lbl.add_theme_font_override("font", badge_font)
	spent_chk_bg.add_child(spent_chk_lbl)

	_silenced_badge = Panel.new()
	_silenced_badge.name = "SilencedBadge"
	_silenced_badge.visible = false
	_silenced_badge.z_index = 30
	_silenced_badge.clip_contents = true
	_silenced_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_silenced_badge.position = Vector2(-6, 9)
	_silenced_badge.size = Vector2(32, 32)
	_silenced_badge.add_theme_stylebox_override("panel", _sb_silenced_pill)
	add_child(_silenced_badge)

	var sil_ic := TextureRect.new()
	sil_ic.name = "SilencedIcon"
	sil_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sil_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sil_ic.custom_minimum_size = Vector2(18, 18)
	sil_ic.texture = SpeakerOffIcon
	sil_ic.position = Vector2(7, 7)
	sil_ic.size = Vector2(18, 18)
	sil_ic.modulate = Color("#EFE5D8")
	sil_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_silenced_badge.add_child(sil_ic)
	sil_ic.size = Vector2(18, 18)

	var sil_slash := ColorRect.new()
	sil_slash.name = "SilencedSlash"
	sil_slash.color = Color("#FF6B6B")
	sil_slash.position = Vector2(7, 23)
	sil_slash.size = Vector2(22, 3)
	sil_slash.rotation_degrees = -45.0
	sil_slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_silenced_badge.add_child(sil_slash)

	_noise_badge = Panel.new()
	_noise_badge.name = "NoiseBadge"
	_noise_badge.visible = false
	_noise_badge.z_index = 30
	_noise_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_noise_badge.position = $NoiseIcon.position - Vector2(16, 16)
	_noise_badge.size = Vector2(32, 32)
	_noise_badge.add_theme_stylebox_override("panel", _sb_noise_red)
	add_child(_noise_badge)

	_noise_count_label = Label.new()
	_noise_count_label.name = "NoiseCountLabel"
	_noise_count_label.visible = false
	_noise_count_label.z_index = 32
	_noise_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_noise_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_noise_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_noise_count_label.position = $NoiseIcon.position + Vector2(20, -14)
	_noise_count_label.size = Vector2(40, 28)
	_noise_count_label.add_theme_color_override("font_color", Color("#FFFFFF"))
	_noise_count_label.add_theme_color_override("font_outline_color", Color("#6B1111"))
	_noise_count_label.add_theme_constant_override("outline_size", 2)
	_noise_count_label.add_theme_font_size_override("font_size", 18)
	if badge_font:
		_noise_count_label.add_theme_font_override("font", badge_font)
	add_child(_noise_count_label)

	_zero_yield_tag = PanelContainer.new()
	_zero_yield_tag.name = "ZeroYieldTag"
	_zero_yield_tag.visible = false
	_zero_yield_tag.z_index = 32
	_zero_yield_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zero_yield_tag.position = Vector2(56, 118)
	_zero_yield_tag.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color(0.184, 0.110, 0.071, 0.88), Color(1.0, 0.973, 0.925, 0.35), 10, 1, 0, 8, 2))
	var zero_lbl := Label.new()
	zero_lbl.name = "Label"
	zero_lbl.text = "0 Yield"
	zero_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zero_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	zero_lbl.add_theme_color_override("font_color", Color("#D4C3B0"))
	zero_lbl.add_theme_font_size_override("font_size", 12)
	if badge_font:
		zero_lbl.add_theme_font_override("font", badge_font)
	_zero_yield_tag.add_child(zero_lbl)
	add_child(_zero_yield_tag)
		
	if cat != null:
		animate_cat()
		
	_star_base_pos = $StarIcon.position
	_sync_star_icon()

	_dbz_anim_time = randf() * TAU * 3.0
	update_ability_icon()
	refresh_display()

static func _get_pokeball_icon_texture() -> ImageTexture:
	if _pokeball_icon_cache != null:
		return _pokeball_icon_cache
	var sz = 64
	var img = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c = Vector2(31.5, 31.5)
	for y in range(sz):
		for x in range(sz):
			var d = Vector2(float(x), float(y)) - c
			var r = d.length()
			if r > 29.5:
				continue
			if r > 25.5:
				img.set_pixel(x, y, Color("#231815"))
			elif r <= 6.2:
				img.set_pixel(x, y, Color("#FFFFFF"))
			elif r <= 10.2:
				img.set_pixel(x, y, Color("#231815"))
			elif absf(d.y) <= 3.2:
				img.set_pixel(x, y, Color("#231815"))
			elif d.y < 0.0:
				img.set_pixel(x, y, Color("#EF4444"))
			else:
				img.set_pixel(x, y, Color("#FFFBF2"))
	_pokeball_icon_cache = ImageTexture.create_from_image(img)
	return _pokeball_icon_cache

static func _get_maracas_icon_texture() -> ImageTexture:
	if _maracas_icon_cache != null:
		return _maracas_icon_cache
	var sz = 64
	var img = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var center = Vector2(31.5, 32.5)
	var outline_c = Color("#231815")
	var wood_c = Color("#E5A95E")
	var wood_shade = Color("#C2813B")
	var gold_c = Color("#F5C542")
	var green_c = Color("#2ECC71")
	var glint_c = Color("#FFFBF2")

	# Draw back maraca (+angle) then front maraca (-angle) as festive crossed maracas
	for side_idx in range(2):
		var angle = 0.56 if side_idx == 0 else -0.56
		var head_col = Color("#F97316") if side_idx == 0 else Color("#EF4444")
		var cos_a = cos(-angle)
		var sin_a = sin(-angle)
		for y in range(sz):
			for x in range(sz):
				var dx = float(x) - center.x
				var dy = float(y) - center.y
				var lx = dx * cos_a - dy * sin_a
				var ly = dx * sin_a + dy * cos_a

				# Oval gourd head centered at (0, -11)
				var hx = lx / 11.2
				var hy = (ly + 11.0) / 13.8
				var head_d2 = hx * hx + hy * hy
				var in_head_out = head_d2 <= 1.24
				var in_head_in = head_d2 <= 0.83

				# Tapered wooden handle from y=1..24 with rounded pommel
				var handle_hw = lerpf(2.8, 3.6, clampf((ly - 1.0) / 23.0, 0.0, 1.0))
				var in_handle_out = ly >= 0.0 and ly <= 25.0 and absf(lx) <= handle_hw + 2.2
				var in_handle_in = ly >= 1.0 and ly <= 22.8 and absf(lx) <= handle_hw

				if in_head_in:
					var col = head_col
					if absf(ly + 11.0) <= 2.4:
						col = gold_c
					elif absf(ly + 5.8) <= 1.5:
						col = green_c
					elif Vector2(lx + 3.8, ly + 16.0).length() <= 2.6:
						col = glint_c
					img.set_pixel(x, y, col)
				elif in_handle_in and not in_head_out:
					img.set_pixel(x, y, wood_shade if lx > 0.8 else wood_c)
				elif in_head_out or in_handle_out:
					img.set_pixel(x, y, outline_c)

	_maracas_icon_cache = ImageTexture.create_from_image(img)
	return _maracas_icon_cache

static func _get_tnr_icon_texture() -> ImageTexture:
	if _tnr_icon_cache != null:
		return _tnr_icon_cache
	var sz = 64
	var img = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline_c = Color("#231815")
	var steel_c = Color("#CBD5E1")
	var steel_dark = Color("#64748B")
	var bg_c = Color("#1E293B", 0.55)
	var mint_c = Color("#34D399")
	var mint_hi = Color("#A7F3D0")

	# Compact rectangular wire trap-cage (x: 10..53, y: 18..51) with open angled top-left release flap
	for y in range(18, 52):
		for x in range(10, 54):
			var on_border = x <= 14 or x >= 49 or y <= 22 or y >= 47
			var on_bar = (x >= 22 and x <= 25) or (x >= 32 and x <= 35) or (x >= 42 and x <= 45)
			if on_border or on_bar:
				var is_edge = x == 10 or x == 53 or y == 18 or y == 51
				img.set_pixel(x, y, outline_c if is_edge else (steel_c if (x + y) % 3 != 0 else steel_dark))
			else:
				img.set_pixel(x, y, bg_c)

	# Little emerald upward-right release arrow above the open trap door
	for y in range(6, 20):
		for x in range(18, 46):
			var dx = float(x) - 32.0
			var dy = float(y) - 13.0
			var in_shaft = absf(dx) <= 3.5 and dy >= -1.0 and dy <= 6.0
			var in_head = dy >= -7.0 and dy <= 0.0 and absf(dx) <= (dy + 7.5) * 1.15
			if in_shaft or in_head:
				var edge = (in_head and absf(absf(dx) - (dy + 7.5) * 1.15) < 1.6) or dy < -5.8
				img.set_pixel(x, y, outline_c if edge else (mint_hi if dy < -2.0 else mint_c))

	_tnr_icon_cache = ImageTexture.create_from_image(img)
	return _tnr_icon_cache

func update_ability_icon() -> void:
	$AbilityIcon.modulate = Color(1.0, 0.98, 0.92, 1.0)
	$AbilityIcon.scale = Vector2(0.045, 0.045)
	var lower_name = cat.name.to_lower() if cat != null else ""
	match cat.ability_type:
		Cat.AbilityType.PEEK: 
			$AbilityIcon.texture = load("res://sprites/icons/peek.png")
		Cat.AbilityType.BOOT: 
			$AbilityIcon.texture = load("res://sprites/icons/kick.png")
			$AbilityIcon.modulate = Color("#38BDF8") if lower_name.contains("squirtle") else Color("#FFB84D")
		Cat.AbilityType.BOOT_RANDOM_ADJACENT:
			$AbilityIcon.texture = load("res://sprites/icons/kick.png")
			$AbilityIcon.modulate = Color("#F97316")
		Cat.AbilityType.FETCH: 
			$AbilityIcon.texture = load("res://sprites/icons/fishing-pole.png")
			if lower_name.contains("bulbasaur"):
				$AbilityIcon.modulate = Color("#4ADE80")
		Cat.AbilityType.EXTRA: 
			$AbilityIcon.texture = load("res://sprites/icons/cat.png")
		Cat.AbilityType.EXTRA_2: 
			$AbilityIcon.texture = load("res://sprites/icons/meow_couple.png")
			$AbilityIcon.scale = Vector2(0.19, 0.19)
		Cat.AbilityType.TELEPORT: 
			$AbilityIcon.texture = load("res://sprites/icons/transportation-rings.png")
		Cat.AbilityType.SILENCE_CATS: 
			$AbilityIcon.texture = load("res://sprites/icons/mute.png")
		Cat.AbilityType.STAR_SWAP: 
			$AbilityIcon.texture = load("res://sprites/icons/swap.png")
		Cat.AbilityType.SCORE_NEXT_CAT, Cat.AbilityType.SCORE_AND_RETURN:
			$AbilityIcon.texture = load("res://sprites/icons/bug-net.png")
			$AbilityIcon.modulate = Color("#5CE1A8")
		Cat.AbilityType.SCORE_CAT:
			$AbilityIcon.texture = load("res://sprites/icons/photo-camera.png")
			$AbilityIcon.modulate = Color("#FFF7E8")
		Cat.AbilityType.BUFF_CAT:
			$AbilityIcon.texture = load("res://sprites/icons/upgrade.png")
			$AbilityIcon.modulate = Color.SKY_BLUE
		Cat.AbilityType.VAMPIRE_BITE:
			$AbilityIcon.texture = load("res://sprites/icons/upgrade.png")
			$AbilityIcon.modulate = Color("#DC2626")
		Cat.AbilityType.REFRESH_CATS:
			$AbilityIcon.texture = load("res://sprites/icons/coffee-cup.png")
		Cat.AbilityType.COPY_CAT:
			$AbilityIcon.texture = load("res://sprites/icons/swap.png")
			$AbilityIcon.modulate = Color("#D896FF") if (cat is CopyCatScript) else Color.HOT_PINK
		Cat.AbilityType.SUMMON_POKEMON:
			$AbilityIcon.texture = _get_pokeball_icon_texture()
			$AbilityIcon.scale = Vector2(0.38, 0.38)
			$AbilityIcon.modulate = Color.WHITE
		Cat.AbilityType.SHAKE_MARACAS:
			$AbilityIcon.texture = _get_maracas_icon_texture()
			$AbilityIcon.scale = Vector2(0.38, 0.38)
			$AbilityIcon.modulate = Color.WHITE
		Cat.AbilityType.GAMBLE:
			$AbilityIcon.texture = load("res://sprites/icons/dice.png")
			$AbilityIcon.modulate = Color("#FACC15")
		Cat.AbilityType.GAMBLE_2D6:
			$AbilityIcon.texture = load("res://sprites/icons/dice.png")
			$AbilityIcon.modulate = Color("#38BDF8")
		Cat.AbilityType.REMOVE_CAT:
			$AbilityIcon.texture = _get_tnr_icon_texture()
			$AbilityIcon.scale = Vector2(0.38, 0.38)
			$AbilityIcon.modulate = Color.WHITE
		
func get_animated_sprite_original_frame_size(sprite: AnimatedSprite2D) -> Vector2:
	if not sprite:
		printerr("Error: AnimatedSprite2D node is null.")
		return Vector2.ZERO

	var sprite_frames: SpriteFrames = sprite.sprite_frames
	if not sprite_frames:
		print_rich("[color=orange]Warning:[/color] AnimatedSprite2D '", sprite.name, "' does not have a SpriteFrames resource assigned.")
		return Vector2.ZERO

	var animation_name: StringName = sprite.animation
	if animation_name == "" or not sprite_frames.has_animation(animation_name):
		var anim_names = sprite_frames.get_animation_names()
		if anim_names.is_empty():
			print_rich("[color=orange]Warning:[/color] SpriteFrames in '", sprite.name, "' has no animations defined.")
			return Vector2.ZERO
		animation_name = anim_names[0]

	if sprite_frames.get_frame_count(animation_name) == 0:
		print_rich("[color=orange]Warning:[/color] Animation '", animation_name, "' in '", sprite.name, "' has no frames.")
		return Vector2.ZERO

	var frame_texture: Texture2D = sprite_frames.get_frame_texture(animation_name, 0)
	if not frame_texture:
		print_rich("[color=orange]Warning:[/color] Could not retrieve texture for the first frame of animation '", animation_name, "' in '", sprite.name, "'.")
		return Vector2.ZERO

	return frame_texture.get_size()

func animate_cat():
	var sprite_scene: PackedScene = cat.animated_sprite
	if cat is CopyCatScript and cat.get_effective_cat() != cat and cat.get_effective_cat().animated_sprite != null:
		sprite_scene = cat.get_effective_cat().animated_sprite
		_ditto_transformed = true
		_ditto_amount = 1.0
	if sprite_scene:
		var cat_sprite_instance = sprite_scene.instantiate()
		if $PlaceholderAnimatedSprite == null:
			printerr("Placeholder sprite for " + cat.name + " unexpectedly null")
			return
		var placeholder = $PlaceholderAnimatedSprite
		if placeholder.material is ShaderMaterial:
			_dissolve_material = placeholder.material.duplicate()
		cat_sprite_instance.position = placeholder.position
		cat_sprite_instance.name = "AnimatedSprite"
		add_child(cat_sprite_instance)
		if cat_sprite_instance is AnimatedSprite2D:
			var sprite_v2 = get_animated_sprite_original_frame_size(cat_sprite_instance)
			if sprite_v2.y > 0.0:
				_idle_frame_height = sprite_v2.y
			if sprite_v2.x > 0 and sprite_v2.y > 0 and (sprite_v2.x != 128 or sprite_v2.y != 128):
				cat_sprite_instance.scale = Vector2(128.0 / sprite_v2.x, 128.0 / sprite_v2.y)
		_base_sprite_scale = cat_sprite_instance.scale
		_base_sprite_pos = cat_sprite_instance.position
		_idle_time = randf() * TAU * 4.0
		_idle_blend = 1.0
				
		var anim_state = cat.get_animation_state()
		if cat_sprite_instance is AnimatedSprite2D and not anim_state.is_empty() and cat_sprite_instance.sprite_frames and cat_sprite_instance.sprite_frames.has_animation(anim_state):
			cat_sprite_instance.play(anim_state)
		else:
			cat_sprite_instance.play()
		remove_child(placeholder)
		placeholder.queue_free()
		_refresh_idle_animation_state()

func _sync_star_icon() -> void:
	if hide_overlay_badges:
		if _star_bounce_tween and _star_bounce_tween.is_valid():
			_star_bounce_tween.kill()
			_star_bounce_tween = null
		$StarIcon.hide()
		return
	if cat != null and cat.star:
		if not $StarIcon.visible:
			$StarIcon.position = _star_base_pos
			$StarIcon.show()
		if _star_bounce_tween == null or not _star_bounce_tween.is_valid():
			$StarIcon.position = _star_base_pos
			_star_bounce_tween = create_tween().set_loops()
			_star_bounce_tween.tween_property($StarIcon, "position:y", _star_base_pos.y - 2.5, 0.5).set_ease(Tween.EASE_IN_OUT)
			_star_bounce_tween.tween_property($StarIcon, "position:y", _star_base_pos.y + 2.5, 0.5).set_ease(Tween.EASE_IN_OUT)
	else:
		if _star_bounce_tween and _star_bounce_tween.is_valid():
			_star_bounce_tween.kill()
			_star_bounce_tween = null
		$StarIcon.position = _star_base_pos
		$StarIcon.hide()

func refresh_display() -> void:
	if cat == null:
		return
	update_labels()
	_sync_star_icon()
	if cat.ability_used:
		cat.targeting_ability = false
	
	$AbilityIcon.visible = (not hide_overlay_badges) and cat.has_active_ability()
	if is_instance_valid(_ability_badge):
		_ability_badge.visible = $AbilityIcon.visible
	_sync_gamble_2d6_cost_badge()
	
	var anim_state = cat.get_animation_state()
	if not anim_state.is_empty():
		var sp = get_node_or_null("AnimatedSprite")
		if sp is AnimatedSprite2D and sp.sprite_frames and sp.sprite_frames.has_animation(anim_state):
			if sp.animation != anim_state or not sp.is_playing():
				sp.play(anim_state)

	_refresh_idle_animation_state()
	refresh_dbz_aura()
	refresh_gambler_chips()
	_sync_salvage_badges()
	_refresh_live_tooltip()

func _sync_gamble_2d6_cost_badge() -> void:
	var is_in_house: bool = placed_in_house or interactive_in_house
	var show_cost: bool = is_in_house and (not hide_overlay_badges) and cat != null and cat.ability_type == Cat.AbilityType.GAMBLE_2D6 and cat.has_active_ability()
	if not show_cost:
		if is_instance_valid(_gamble_cost_label):
			_gamble_cost_label.visible = false
		return
	if not is_instance_valid(_gamble_cost_label):
		_gamble_cost_label = Label.new()
		_gamble_cost_label.name = "Gamble2D6CostLabel"
		_gamble_cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_gamble_cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_gamble_cost_label.z_index = 14
		UIStyle.style_cash_label(_gamble_cost_label, 14, 3)
		add_child(_gamble_cost_label)
	var next_c: int = cat.get_gamble_2d6_next_cost()
	var can_afford: bool = (not _has_banked_cash) or (_banked_cash >= next_c)
	_gamble_cost_label.text = "$0" if next_c == 0 else "$%d" % next_c
	_gamble_cost_label.position = Vector2(-13.0, 39.0)
	_gamble_cost_label.size = Vector2(46.0, 20.0)
	_gamble_cost_label.visible = true
	if can_afford:
		_gamble_cost_label.add_theme_color_override("font_color", Color("#86EFAC") if next_c == 0 else Color("#FDE047"))
		$AbilityIcon.modulate = Color("#38BDF8")
	else:
		_gamble_cost_label.add_theme_color_override("font_color", Color("#FCA5A5"))
		$AbilityIcon.modulate = Color("#94A3B8")

static func dismiss_all_pinned_tooltips(except_node: Node = null) -> void:
	if _pinned_tooltip_ref == null:
		return
	var prev = _pinned_tooltip_ref.get_ref()
	if prev != null and is_instance_valid(prev) and prev != except_node:
		prev.unpin_tap_tooltip()
	elif prev == null or not is_instance_valid(prev):
		_pinned_tooltip_ref = null

func _get_canvas_rect() -> Rect2:
	var eff_size = size
	if eff_size.x <= 1.0 or eff_size.y <= 1.0:
		eff_size = Vector2(180.0, 140.0)
	return get_global_transform_with_canvas() * Rect2(Vector2.ZERO, eff_size)

func _contains_viewport_point(viewport_pos: Vector2) -> bool:
	var local_pos = get_global_transform_with_canvas().affine_inverse() * viewport_pos
	var eff_size = size if (size.x > 1.0 and size.y > 1.0) else Vector2(180.0, 140.0)
	return Rect2(Vector2.ZERO, eff_size).has_point(local_pos)

func _is_actionable_click() -> bool:
	if _target_state != TargetState.NORMAL:
		return true
	if interactive_in_house:
		return cat != null and cat.has_active_ability()
	return click_action_enabled

func is_tooltip_pinned() -> bool:
	return _tooltip_pinned

func pin_tap_tooltip() -> void:
	if cat == null or not is_inside_tree():
		return
	dismiss_all_pinned_tooltips(self)
	_tooltip_pinned = true
	_pinned_tooltip_ref = weakref(self)
	var cat_rect = _get_canvas_rect()
	var anchor = Vector2(cat_rect.end.x + 8.0, cat_rect.position.y + 4.0)
	var avoid_rect = Rect2(cat_rect.position.x - 26.0, cat_rect.position.y, cat_rect.size.x + 36.0, cat_rect.size.y)
	$CatTooltip.show_tooltip_immediate(_build_tooltip_text(), anchor, avoid_rect)

func unpin_tap_tooltip() -> void:
	_tooltip_pinned = false
	if _pinned_tooltip_ref != null and _pinned_tooltip_ref.get_ref() == self:
		_pinned_tooltip_ref = null
	if has_node("CatTooltip"):
		$CatTooltip.hide_tooltip()

func toggle_tap_tooltip() -> void:
	if _tooltip_pinned:
		unpin_tap_tooltip()
	else:
		pin_tap_tooltip()

func _is_blocked_by_modal() -> bool:
	return (placed_in_house or interactive_in_house) and UIStyle.is_any_modal_active()

func _on_button_down() -> void:
	if _is_blocked_by_modal():
		return
	_is_pointer_down = true
	_long_press_triggered = false
	_press_origin_global = get_viewport().get_mouse_position() if get_viewport() != null else Vector2.ZERO
	if _is_actionable_click() and (_target_state == TargetState.NORMAL or _salvage_mode) and is_instance_valid(_long_press_timer):
		_long_press_timer.wait_time = LONG_PRESS_DURATION
		_long_press_timer.start()

func _on_button_up() -> void:
	_is_pointer_down = false
	if is_instance_valid(_long_press_timer):
		_long_press_timer.stop()

func _on_long_press_timeout() -> void:
	if not _is_pointer_down or not is_visible_in_tree():
		return
	_long_press_triggered = true
	pin_tap_tooltip()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed and _is_pointer_down:
		if _contains_viewport_point(event.position):
			_press_origin_global = event.position
	if _is_pointer_down and is_instance_valid(_long_press_timer) and not _long_press_timer.is_stopped():
		if event is InputEventScreenDrag or event is InputEventMouseMotion:
			if event.position.distance_to(_press_origin_global) > DRAG_CANCEL_THRESHOLD:
				_long_press_timer.stop()
				_is_pointer_down = false
	if not _tooltip_pinned:
		return
	if event is InputEventScreenDrag:
		if not _is_pointer_down or event.position.distance_to(_press_origin_global) > DRAG_CANCEL_THRESHOLD:
			unpin_tap_tooltip()
		return
	if event is InputEventScreenTouch and event.pressed:
		if not _contains_viewport_point(event.position):
			unpin_tap_tooltip()
	elif event is InputEventMouseButton and event.pressed:
		if not _contains_viewport_point(event.position):
			unpin_tap_tooltip()
	elif event.is_action_pressed("cancel") or event.is_action_pressed("ui_cancel"):
		unpin_tap_tooltip()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_is_pointer_down = false
		if is_instance_valid(_long_press_timer):
			_long_press_timer.stop()
		if _tooltip_pinned:
			unpin_tap_tooltip()
		elif has_node("CatTooltip"):
			$CatTooltip.hide_tooltip()

func _exit_tree() -> void:
	if _pinned_tooltip_ref != null and _pinned_tooltip_ref.get_ref() == self:
		_pinned_tooltip_ref = null

func _on_pressed() -> void:
	if _is_blocked_by_modal():
		return
	if is_instance_valid(_long_press_timer):
		_long_press_timer.stop()
	if _long_press_triggered:
		_long_press_triggered = false
		return
	if not _is_actionable_click():
		toggle_tap_tooltip()
		return
	dismiss_all_pinned_tooltips()
	$CatTooltip.hide_tooltip()
	emit_signal("click_cat", cat, self)
	
func _build_tooltip_text() -> String:
	var header = "[b]%s[/b]" % cat.name
	if cat.star:
		header += "  [color=%s]★ Star[/color]" % UIStyle.POP_HEX_ON_CREAM

	var is_in_house: bool = (placed_in_house or interactive_in_house) and _has_live_stats
	var chips: Array[String] = []
	var base_pop: int = cat.popularity
	var base_cash: int = cat.cash
	var pop_val: int = _live_pop if is_in_house else base_pop
	var cash_val: int = _live_cash if is_in_house else base_cash
	if pop_val != 0 or cat.ability_type == Cat.AbilityType.SCORE_POP:
		var pop_txt = ("+%d" % pop_val) if pop_val > 0 else str(pop_val)
		if cat.ability_type == Cat.AbilityType.SCORE_POP:
			pop_txt += "+"
		chips.append("[color=%s]%s P[/color]" % [UIStyle.POP_HEX_ON_CREAM if pop_val >= 0 else UIStyle.NOISE_HEX, pop_txt])
	var can_gain_cash_plus = cat.ability_type == Cat.AbilityType.SCORE_CASH or (cat.ability_type == Cat.AbilityType.SHAKE_MARACAS and not cat.ability_used and not cat.silenced)
	if cash_val != 0 or can_gain_cash_plus:
		var cash_txt = ("+$%d" % cash_val) if cash_val > 0 else ("-$%d" % abs(cash_val) if cash_val < 0 else "$0")
		if can_gain_cash_plus:
			cash_txt += "+"
		chips.append("[color=%s]%s[/color]" % [UIStyle.CASH_HEX_ON_CREAM if cash_val >= 0 else UIStyle.NOISE_HEX, cash_txt])
	if cat.trouble > 0:
		var noise_prefix = "♫ ×%d Noise" % cat.trouble if cat.trouble > 1 else "♫ Noise"
		var noise_txt = "%s (Silenced)" % noise_prefix if cat.silenced else noise_prefix
		chips.append("[color=%s]%s[/color]" % [UIStyle.NOISE_HEX, noise_txt])
	elif cat.trouble < 0:
		chips.append("[color=%s]Quiet (-1 ♫)[/color]" % UIStyle.CASH_HEX_ON_CREAM)
	elif cat.ability_type == Cat.AbilityType.SET_NOISE_TWO:
		chips.append("[color=%s]♫ Sets Noise to 2[/color]" % UIStyle.NOISE_HEX)
	elif cat.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE:
		chips.append("[color=%s]♫ +1 Noise at 2/3[/color]" % UIStyle.NOISE_HEX)
	elif cat.ability_type == Cat.AbilityType.SHAKE_MARACAS and cat.silenced:
		chips.append("[color=%s]Silenced[/color]" % UIStyle.NOISE_HEX)
	if is_in_house and cat.ability_type == Cat.AbilityType.GAMBLE_2D6:
		var next_c: int = cat.get_gamble_2d6_next_cost()
		var affordable: bool = (not _has_banked_cash) or (_banked_cash >= next_c)
		if next_c == 0:
			chips.append("[color=%s]Next roll: FREE ($0)[/color]" % UIStyle.CASH_HEX_ON_CREAM)
		elif affordable:
			chips.append("[color=%s]Next roll: $%d Cash[/color]" % [UIStyle.POP_HEX_ON_CREAM, next_c])
		else:
			chips.append("[color=%s]Next roll: $%d (Need Cash)[/color]" % [UIStyle.NOISE_HEX, next_c])
	if is_in_house and cat.ability_used and _has_clickable_active_ability_type():
		chips.append("[color=#654B3A]✓ Ability Used[/color]")

	var lines: Array[String] = [header]
	if not chips.is_empty():
		lines.append("[font_size=19]%s[/font_size]" % "  ·  ".join(chips))

	if is_in_house and cat.ability_type != Cat.AbilityType.QUANTUM_CAT:
		var live_parts: Array[String] = []
		var pop_diff: int = pop_val - base_pop
		if pop_diff != 0:
			var b_str := ("+%d" % base_pop) if base_pop > 0 else str(base_pop)
			var d_str := ("+%d bonus" % pop_diff) if pop_diff > 0 else ("%d penalty" % pop_diff)
			var p_str := ("+%d" % pop_val) if pop_val > 0 else str(pop_val)
			live_parts.append("%s P (base %s, %s)" % [p_str, b_str, d_str])
		var cash_diff: int = cash_val - base_cash
		if cash_diff != 0:
			var bc_str := ("+$%d" % base_cash) if base_cash > 0 else ("-$%d" % abs(base_cash) if base_cash < 0 else "$0")
			var dc_str := ("+$%d bonus" % cash_diff) if cash_diff > 0 else ("-$%d penalty" % abs(cash_diff))
			var c_str := ("+$%d" % cash_val) if cash_val > 0 else ("-$%d" % abs(cash_val) if cash_val < 0 else "$0")
			live_parts.append("%s Cash (base %s, %s)" % [c_str, bc_str, dc_str])
		if not live_parts.is_empty():
			var net_pos := (pop_diff + cash_diff) >= 0
			var live_col := UIStyle.CASH_HEX_ON_CREAM if net_pos else UIStyle.NOISE_HEX
			var live_lbl := "Live Synergy" if net_pos else "Live Stats"
			lines.append("[font_size=17][b][color=%s]%s:[/color][/b] %s[/font_size]" % [live_col, live_lbl, "  ·  ".join(live_parts)])

	var desc = cat.ability_description.strip_edges()
	if not desc.is_empty():
		lines.append(desc)
	return "\n".join(lines)

func get_cat_tooltip_text() -> String:
	return _build_tooltip_text()

func _on_mouse_entered():
	if _is_blocked_by_modal():
		return
	_is_hovered = true
	if _target_state == TargetState.VALID:
		_animate_hover_scale(true)
		_update_visual_highlight()
	elif interactive_in_house and cat != null and cat.has_active_ability():
		_update_visual_highlight()
	emit_signal("hover_changed", self, true)
	dismiss_all_pinned_tooltips(self)
	if not _tooltip_pinned and cat != null and (_target_state == TargetState.NORMAL or _salvage_mode):
		var cat_rect = _get_canvas_rect()
		var anchor = Vector2(cat_rect.end.x + 8.0, cat_rect.position.y + 4.0)
		var avoid_rect = Rect2(cat_rect.position.x - 26.0, cat_rect.position.y, cat_rect.size.x + 36.0, cat_rect.size.y)
		$CatTooltip.show_tooltip_at_global(_build_tooltip_text(), anchor, avoid_rect, false)

func _on_mouse_exited():
	_is_hovered = false
	if is_instance_valid(_long_press_timer):
		_long_press_timer.stop()
	if _target_state == TargetState.VALID:
		_animate_hover_scale(_salvage_selected)
		_update_visual_highlight()
	elif interactive_in_house and cat != null and cat.has_active_ability():
		_update_visual_highlight()
	emit_signal("hover_changed", self, false)
	if not _tooltip_pinned:
		$CatTooltip.hide_tooltip()
