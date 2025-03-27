extends Button

@export var cat : Cat
signal click_cat(cat_resource, object)

func update_labels():
	$PopularityLabel.text = str(cat.popularity)
	$CashLabel.text = str(cat.cash)
	
	$TroubleLabel.text = ""
	if cat.trouble > 0:
		$TroubleLabel.text = "T"
		$TroubleLabel.modulate = Color.RED
	elif cat.trouble < 0:
		$TroubleLabel.text = "T"
		$TroubleLabel.modulate = Color.LAWN_GREEN
		
	if cat.ability_type != Cat.AbilityType.NONE and not cat.ability_used:
		$TroubleLabel.modulate = Color.PURPLE
		
		if cat.ability_type == Cat.AbilityType.PEEK: 
			$TroubleLabel.text = "P"
		elif cat.ability_type == Cat.AbilityType.BOOT: 
			$TroubleLabel.text = "B"
		elif cat.ability_type == Cat.AbilityType.FETCH: 
			$TroubleLabel.text = "F"
		elif cat.ability_type == Cat.AbilityType.STAR: 
			$TroubleLabel.text = "*"
		elif cat.ability_type == Cat.AbilityType.SCORE: 
			$TroubleLabel.text = "S"
		self.tooltip_text = cat.ability_description
	else:
		self.tooltip_text = ""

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
	if cat == null:
		print('cat is unexpectedly null in cat_in_house._ready')
		return
	else:
		update_labels()

	
func _on_pressed() -> void:
	emit_signal("click_cat", cat, self)
	$AbilityActiveRect.visible = true
	
func ability_done():
	$AbilityActiveRect.visible = false
	cat.ability_used = true
	update_labels()
