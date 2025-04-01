extends Panel

@export var cat : Cat
@export var num_available : int

signal buy_cat(cat_resource)

func _process(delta):
	if cat == null:
		print('cat is unexpectedly null in cat_in_shop._ready')
		return
	$PopularityLabel.text = str(cat.popularity)
	$CashLabel.text = str(cat.cash)
	
	$TroubleLabel.text = ""
	if cat.trouble > 0:
		$TroubleLabel.text = "♫"
		$TroubleLabel.modulate = Color.RED
	elif cat.trouble < 0:
		$TroubleLabel.text = "♫"
		$TroubleLabel.modulate = Color.LAWN_GREEN
		
	if cat.ability_type != Cat.AbilityType.NONE:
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
		elif cat.ability_type == Cat.AbilityType.EXTRA: 
			$TroubleLabel.text = "+"
		
	if num_available > 0 or cat.ability_type == Cat.AbilityType.STAR:
		$BuyButton.text = str(cat.cost)
		$BuyButton.get_node("CatRemaining").text = str(num_available)
	else:
		$BuyButton.text = "SOLD OUT"
		$BuyButton.disabled = true
		$BuyButton.get_node("CatRemaining").visible = false
		$BuyButton.get_node("LeftLabel").visible = false
		
	$NameLabel.text = cat.name

func _on_buy_button_pressed() -> void:
	print('emiting_buy_cat')
	emit_signal("buy_cat", cat) # Emit signal with cat resource
	num_available -= 1

func disable():
	print('disabling ' + cat.name)
	$BuyButton.disabled = true
	
func _on_mouse_entered():
	print('mouse_entered' + cat.ability_description)
	$CatTooltip.show_tooltip(cat.ability_description)

func _on_mouse_exited():
	print('mouse_exited')
	$CatTooltip.hide_tooltip()
