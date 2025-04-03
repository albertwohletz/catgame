extends Button

@export var cat: Cat
			
signal click_cat(cat_resource, object)

var delta_x = 0
var delta_y = 0

func shake():
	var bounce_height = 10.0
	var bounce_duration = 0.5
	
	var original_position = $TroubleLabel.position
	$TroubleLabel.position.x += 10

	var tween = create_tween().set_loops() # Loop the animation

	# Bounce up
	tween.tween_property($TroubleLabel, "position:y", original_position.y - bounce_height, bounce_duration).set_ease(Tween.EASE_IN_OUT)

	# Bounce down
	tween.tween_property($TroubleLabel, "position:y", original_position.y, bounce_duration).set_ease(Tween.EASE_IN_OUT)

func remove_button_styling():
	var style = StyleBoxEmpty.new() # An empty style box

	# Clear or override the styles
	self.add_theme_stylebox_override("hover", style)
	self.add_theme_stylebox_override("pressed", style)
	self.add_theme_stylebox_override("focus", style) #Optional, removes focus outline.

func update_labels():
	$PopularityLabel.text = str(cat.popularity)
	$CashLabel.text = str(cat.cash)
	
	$TroubleLabel.text = ""
	if cat.trouble > 0:
		$TroubleLabel.text = "♫"
		$TroubleLabel.modulate = Color.RED
	elif cat.trouble < 0:
		$TroubleLabel.text = "♫"
		$TroubleLabel.modulate = Color.LAWN_GREEN
		
	if cat.ability_type != Cat.AbilityType.NONE and not cat.ability_used:
		$TroubleLabel.modulate = Color.PURPLE
		
		if cat.ability_type == Cat.AbilityType.PEEK: 
			$TroubleLabel.text = "P"
		elif cat.ability_type == Cat.AbilityType.BOOT: 
			$TroubleLabel.text = "B"
		elif cat.ability_type == Cat.AbilityType.FETCH: 
			$TroubleLabel.text = "F"
		elif cat.ability_type == Cat.AbilityType.SCORE: 
			$TroubleLabel.text = "S"
		elif cat.ability_type == Cat.AbilityType.EXTRA: 
			$TroubleLabel.text = "+"
		elif cat.ability_type == Cat.AbilityType.EXTRA_2: 
			$TroubleLabel.text = "++"
		elif cat.ability_type == Cat.AbilityType.TELEPORT: 
			$TroubleLabel.text = "T"
	else:
		self.tooltip_text = ""
		remove_button_styling()
		
	if cat.ability_used:
		#$AbilityActiveRect.visible = true
		pass

func score_cat(pop : int, cash: int):
	if pop == 0 and cash == 0:
		return

	$ScoreCat.visible = true
	var meow = 0
	if meow == 0:
		$ScoreMeow1.play()
	elif meow == 1:
		$ScoreMeow2.play()
	elif meow == 2:
		$ScoreMeow3.play()
	elif meow == 3:
		$ScoreMeow4.play()
	
	# Score pop if not 0
	if pop != 0:
		$ScorePopLabel.visible = true
		
	if pop > 0:
		$ScorePopLabel.text = "+" + str(pop)
		await get_tree().create_timer(0.5).timeout
	elif pop < 0:
		$ScorePopLabel.text = str(pop)
		$ScorePopLabel.modulate = Color.RED
		await get_tree().create_timer(0.5).timeout
	$ScorePopLabel.visible = false
		
	# Score cash if not 0
	if cash != 0:
		$ScoreCashLabel.visible = true
	if cash > 0:
		$ScoreCashLabel.text = "+" + str(cash)
		await get_tree().create_timer(0.5).timeout
	elif cash < 0:
		$ScoreCashLabel.text = str(cash)
		$ScoreCashLabel.modulate = Color.RED
		await get_tree().create_timer(0.5).timeout
	$ScoreCashLabel.visible = false
		
	$ScoreCat.visible = false

func _ready():
	print('cat_in_house_ready' + cat.name)
	if cat != null:
		animate_cat()
		
func animate_cat():
	print('animate_cat' + cat.name)
	if cat.trouble > 0:
		shake()
	if cat.animated_sprite:
		var cat_sprite_instance = cat.animated_sprite.instantiate()
		var foo = $AnimatedSprite
		if $AnimatedSprite == null:
			printerr("Placeholder sprite for " + cat.name + " unexpectedly null")
			return
		cat_sprite_instance.position = $AnimatedSprite.position
		add_child(cat_sprite_instance)
		cat_sprite_instance.play()
		remove_child($AnimatedSprite)

func _process(delta):
	update_labels()

func _on_pressed() -> void:
	print('_on_pressed: ' + cat.name)
	emit_signal("click_cat", cat, self)
	
func _on_mouse_entered():
	$CatTooltip.show_tooltip('[b]' + cat.name + '[/b]' + '\n' + cat.ability_description)

func _on_mouse_exited():
	$CatTooltip.hide_tooltip()
