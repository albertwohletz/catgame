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
		elif cat.ability_type == Cat.AbilityType.SPECIAL: 
			$TroubleLabel.text = "*"
		elif cat.ability_type == Cat.AbilityType.SCORE: 
			$TroubleLabel.text = "S"
		self.tooltip_text = cat.ability_description
	else:
		self.tooltip_text = ""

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
