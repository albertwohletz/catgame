extends Panel
@export var cat: Cat:
	set(value):
		cat = value
		if $CatInHouse != null:
			$CatInHouse.cat = cat
			$CatInHouse.get_node("AbilityActiveRect").visible = false

@export var num_available : int

signal buy_cat(cat_resource)

func _ready():
	print('cat_in_shop_ready' + cat.name)

func _process(delta):
	if cat == null:
		print('cat is unexpectedly null in cat_in_shop._ready')
		return

	if num_available > 0:
		$BuyButton.text = str(cat.cost)
		if not cat.star:
			$BuyButton.get_node("CatRemaining").text = str(num_available)
	else:
		$BuyButton.text = "SOLD OUT"
		$BuyButton.disabled = true
		$BuyButton.get_node("CatRemaining").visible = false
		$BuyButton.get_node("LeftLabel").visible = false
		
	$NameLabel.text = cat.name

func _on_buy_button_pressed() -> void:
	emit_signal("buy_cat", cat) # Emit signal with cat resource
	num_available -= 1

func disable():
	$BuyButton.disabled = true
