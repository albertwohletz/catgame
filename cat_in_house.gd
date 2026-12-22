extends Button

@export var cat: Cat
			
signal click_cat(cat_resource, object)
@export var show_name: bool = false
@onready var particles: CPUParticles2D = $CPUParticles2D

var _dissolve_material: ShaderMaterial
var _glow_tween: Tween
var _highlight_tween: Tween
var delta_x = 0
var delta_y = 0

func play_enter_animation() -> void:
	var sprite_node = get_node_or_null("AnimatedSprite")
	if sprite_node == null:
		return
	var target_scale: Vector2 = sprite_node.scale
	sprite_node.scale = target_scale * 0.35
	var tween = create_tween()
	tween.tween_property(sprite_node, "scale", target_scale * 1.08, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite_node, "scale", target_scale, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)

func set_glow(enabled: bool, color: Color = Color(0.2, 0.95, 1.0, 0.45)) -> void:
	var rect: ColorRect = get_node_or_null("AbilityInUseRect")
	if rect == null:
		return
	if _glow_tween and _glow_tween.is_valid():
		_glow_tween.kill()
	if not enabled:
		rect.visible = false
		return
	rect.visible = true
	rect.color = Color(color.r, color.g, color.b, color.a * 0.4)
	_glow_tween = create_tween().set_loops()
	_glow_tween.tween_property(rect, "color:a", color.a, 0.55).set_ease(Tween.EASE_IN_OUT)
	_glow_tween.tween_property(rect, "color:a", color.a * 0.3, 0.55).set_ease(Tween.EASE_IN_OUT)

func flash_highlight(color: Color = Color(0.4, 0.95, 1.0, 0.75), duration: float = 0.55) -> void:
	var rect: ColorRect = get_node_or_null("AbilityInUseRect")
	if rect == null:
		return
	if _highlight_tween and _highlight_tween.is_valid():
		_highlight_tween.kill()
	rect.visible = true
	rect.color = color
	_highlight_tween = create_tween()
	_highlight_tween.tween_property(rect, "color:a", 0.0, duration).set_ease(Tween.EASE_OUT)
	_highlight_tween.tween_callback(func():
		if is_instance_valid(rect) and not (_glow_tween and _glow_tween.is_valid()):
			rect.visible = false
	)

func set_target_state(state: int) -> void:
	# state: 1 = valid target, -1 = dimmed invalid target, 0 = normal
	if state == 1:
		modulate = Color(1, 1, 1, 1)
		set_glow(true, Color(0.2, 1.0, 0.85, 0.45))
	elif state == -1:
		modulate = Color(0.65, 0.65, 0.65, 0.85)
		set_glow(false)
	else:
		modulate = Color(1, 1, 1, 1)
		set_glow(false)
	
func bounce(node, bounce_height, bounce_duration):
	var original_position = node.position

	# Bounce NoiseIcon
	var tween = create_tween().set_loops() # Loop the animation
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

func remove_button_styling():
	var style = StyleBoxEmpty.new() # An empty style box

	# Clear or override the styles
	self.add_theme_stylebox_override("hover", style)
	self.add_theme_stylebox_override("pressed", style)
	self.add_theme_stylebox_override("focus", style) #Optional, removes focus outline.

func update_labels():
	$AbilityLabel.text = ""
	if cat.trouble > 0 and not cat.silenced:
		$NoiseIcon.show()
		$NoiseIcon2.hide()
	elif cat.trouble < 0:
		$NoiseIcon2.show()
		$NoiseIcon.hide()
	else:
		$NoiseIcon.hide()
		$NoiseIcon2.hide()
		
	if cat != null and show_name:
		$CatLabel.text = cat.name
	else:
		$CatLabel.visible = false
		
	if cat.ability_used:
		$AbilityIcon.visible = false
		return
	
	match cat.ability_type:
		Cat.AbilityType.SCORE_CASH: 
			if not $CashLabel.text.ends_with("+"):
				$CashLabel.text = $CashLabel.text + '+'
		Cat.AbilityType.SCORE_POP: 
			if not $PopularityLabel.text.ends_with("+"):
				$PopularityLabel.text = $PopularityLabel.text + '+'
		Cat.AbilityType.QUANTUM_CAT:
			$CashLabel.text = str(cat.get_cash([]))
			$PopularityLabel.text = str(cat.get_popularity([], 0))


func score_popularity_animation(popularity, animation_duration):
	if popularity == 0:
		return
	
	if popularity > 0:
		$ScorePopLabel.text = "+" + str(popularity)
		$AnimationPlayer.play("score_popularity_flash")
	elif popularity < 0:
		$ScorePopLabel.text = str(popularity)
		$ScorePopLabel.modulate = Color.RED
		$AnimationPlayer.play("score_popularity_negative_flash")
		
	$ScorePopLabel.visible = true
	await get_tree().create_timer(animation_duration).timeout	
	$ScorePopLabel.visible = false

func score_cash_animation(cash, animation_duration):
	if cash == 0:
		return
		
	$ScoreCashLabel.visible = true
	
	if cash > 0:
		$ScoreCashLabel.text = "+" + str(cash)
		$AnimationPlayer.play("score_cash_flash")
	else:
		$ScoreCashLabel.text = str(cash)
		$ScoreCashLabel.modulate = Color.RED
		$AnimationPlayer.play("score_cash_negative_flash")
		
	await get_tree().create_timer(animation_duration).timeout
	$ScoreCashLabel.visible = false
	
func _ready():
	$PopularityLabel.text = str(cat.get_popularity([], 0))
	$CashLabel.text = str(cat.get_cash([]))
		
	if cat != null:
		animate_cat()
		
	if cat.star:
		$StarIcon.show()
		bounce($StarIcon, 5, 0.5)
	else:
		$StarIcon.hide()
		
	if cat.has_power_bounce():
		var start_pos = $AnimatedSprite.position
		var freq = 10.0 / float(cat.popularity * cat.popularity)
		var mag = cat.popularity * 2
		var tween = create_tween().set_loops() # Loop the animation
		tween.tween_property($AnimatedSprite, "position:y", start_pos.y+mag, freq)
		tween.tween_property($AnimatedSprite, "position:y", start_pos.y, freq)
	
	update_ability_icon()
	refresh_display()

func update_ability_icon() -> void:
	$AbilityIcon.modulate = Color(0.960784, 0.960784, 0.862745, 1)
	$AbilityIcon.scale = Vector2(0.08, 0.08)
	match cat.ability_type:
		Cat.AbilityType.PEEK: 
			$AbilityIcon.texture = load("res://sprites/icons/peek.png")
		Cat.AbilityType.BOOT: 
			$AbilityIcon.texture = load("res://sprites/icons/kick.png")
			$AbilityIcon.modulate = Color.SADDLE_BROWN
		Cat.AbilityType.FETCH: 
			$AbilityIcon.texture = load("res://sprites/icons/fishing-pole.png")
		Cat.AbilityType.EXTRA: 
			$AbilityIcon.texture = load("res://sprites/icons/cat.png")
		Cat.AbilityType.EXTRA_2: 
			$AbilityIcon.texture = load("res://sprites/icons/meow_couple.png")
			$AbilityIcon.scale = Vector2(0.5, 0.5)
		Cat.AbilityType.TELEPORT: 
			$AbilityIcon.texture = load("res://sprites/icons/transportation-rings.png")
		Cat.AbilityType.SILENCE_CATS: 
			$AbilityIcon.texture = load("res://sprites/icons/mute.png")
		Cat.AbilityType.STAR_SWAP: 
			$AbilityIcon.texture = load("res://sprites/icons/swap.png")
		Cat.AbilityType.SCORE_NEXT_CAT: 
			$AbilityIcon.texture = load("res://sprites/icons/coffee-cup.png")
		Cat.AbilityType.SCORE_CAT:
			$AbilityIcon.texture = load("res://sprites/icons/photo-camera.png")
			$AbilityIcon.modulate = Color.BLACK
		Cat.AbilityType.BUFF_CAT:
			$AbilityIcon.texture = load("res://sprites/icons/upgrade.png")
			$AbilityIcon.modulate = Color.SKY_BLUE
		Cat.AbilityType.REFRESH_CATS:
			$AbilityIcon.texture = load("res://sprites/icons/coffee-cup.png")
		Cat.AbilityType.COPY_CAT:
			$AbilityIcon.texture = load("res://sprites/icons/swap.png")
			$AbilityIcon.modulate = Color.HOT_PINK
		
func get_animated_sprite_original_frame_size(sprite: AnimatedSprite2D) -> Vector2:
	if not sprite:
		printerr("Error: AnimatedSprite2D node is null.")
		return Vector2.ZERO

	var sprite_frames: SpriteFrames = sprite.sprite_frames
	if not sprite_frames:
		print_rich("[color=orange]Warning:[/color] AnimatedSprite2D '", sprite.name, "' does not have a SpriteFrames resource assigned.")
		return Vector2.ZERO

	var animation_name: StringName = sprite.animation # Get current animation
	if animation_name == "" or not sprite_frames.has_animation(animation_name):
		# If no animation is set or the set animation doesn't exist,
		# try to get the first animation in the list.
		var anim_names = sprite_frames.get_animation_names()
		if anim_names.is_empty():
			print_rich("[color=orange]Warning:[/color] SpriteFrames in '", sprite.name, "' has no animations defined.")
			return Vector2.ZERO
		animation_name = anim_names[0]
		print_rich("[color=gray_light]Info:[/color] AnimatedSprite2D '", sprite.name, "' has no active animation or it's invalid. Using first available animation '", animation_name, "' for size check.")

	if sprite_frames.get_frame_count(animation_name) == 0:
		print_rich("[color=orange]Warning:[/color] Animation '", animation_name, "' in '", sprite.name, "' has no frames.")
		return Vector2.ZERO

	var frame_texture: Texture2D = sprite_frames.get_frame_texture(animation_name, 0)
	if not frame_texture:
		print_rich("[color=orange]Warning:[/color] Could not retrieve texture for the first frame of animation '", animation_name, "' in '", sprite.name, "'.")
		return Vector2.ZERO

	return frame_texture.get_size()

func animate_cat():
	if cat.animated_sprite:
		var cat_sprite_instance = cat.animated_sprite.instantiate()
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
			if (sprite_v2.x != 128 or sprite_v2.y != 128):
				cat_sprite_instance.scale = Vector2(128.0/sprite_v2.x, 128.0/sprite_v2.y)
				
		cat_sprite_instance.play()
		remove_child(placeholder)
		placeholder.queue_free()

	
func refresh_display() -> void:
	if cat == null:
		return
	update_labels()
	if cat.ability_used:
		cat.targeting_ability = false
		
	if cat.targeting_ability:
		if $AnimationPlayer.current_animation != "ability_active":
			$AnimationPlayer.play("ability_active")
	elif $AnimationPlayer.current_animation == "ability_active":
		$AnimationPlayer.stop()
	
	$AbilityIcon.visible = cat.has_active_ability()
	
	var anim_state = cat.get_animation_state()
	if not anim_state.is_empty():
		var sp = get_node_or_null("AnimatedSprite")
		if sp and sp.animation != anim_state:
			sp.play(anim_state)

func _on_pressed() -> void:
	$CatTooltip.hide_tooltip()
	emit_signal("click_cat", cat, self)
	
func _on_mouse_entered():
	$CatTooltip.show_tooltip('[b]' + cat.name + '[/b]' + '\n' + cat.ability_description)

func _on_mouse_exited():
	$CatTooltip.hide_tooltip()
