extends Node2D

@export var cat : Cat

signal buy_cat(cat_resource)

func _ready():
	if cat == null:
		print('cat is unexpectedly null')
		return
	$PopularityLabel.text = str(cat.popularity)
	$CashLabel.text = str(cat.cash)
	
	$TroubleLabel.text = ""
	if cat.trouble > 0:
		$TroubleLabel.text = "T"
		$TroubleLabel.modulate = Color.RED
	elif cat.trouble < 0:
		print(cat.name + 'has negative trouble')
		$TroubleLabel.text = "T"
		$TroubleLabel.modulate = Color.LAWN_GREEN
		
	if cat.ability_type != Cat.AbilityType.NONE:
		print(cat.name + 'has ability')
		$TroubleLabel.modulate = Color.PURPLE
		
		if cat.ability_type == Cat.AbilityType.PEEK: 
			$TroubleLabel.text = "P"
		elif cat.ability_type == Cat.AbilityType.BOOT: 
			$TroubleLabel.text = "B"
		elif cat.ability_type == Cat.AbilityType.FETCH: 
			$TroubleLabel.text = "F"
		elif cat.ability_type == Cat.AbilityType.SPECIAL: 
			$TroubleLabel.text = "*"
		
	$BuyButton.text = '$' + str(cat.cost)
	$NameLabel.text = cat.name


func _on_buy_button_pressed() -> void:
	emit_signal("buy_cat", cat) # Emit signal with cat resource
