extends Panel
@export var cat: Cat:
	set(value):
		cat = value
		if $CatInHouse != null:
			$CatInHouse.cat = cat

@export var num_available : int
@export var num_owned : int

signal buy_cat(cat_resource)

func cat_toggle():
	cat.shop_toggle_alive()
	var tempTimer = get_tree().create_timer(1.0)
	tempTimer.timeout.connect(cat_toggle)
	
func _ready():
	print('cat_in_shop_ready' + cat.name)
	
	if cat.name == "Schrödinger's cat":
		var tempTimer = get_tree().create_timer(0.2)
		tempTimer.timeout.connect(cat_toggle)
			
func _process(delta):
	if cat == null:
		print('cat is unexpectedly null in cat_in_shop._ready')
		return

	if num_available > 0:
		$BuyButton.text = str(cat.cost)
		if cat.star:
			$BuyButton.get_node("CatRemaining").text = str(num_owned)
			$BuyButton.get_node("LeftLabel").text = "Owned"
		else:
			$BuyButton.get_node("CatRemaining").text = str(num_available)
	else:
		$BuyButton.text = "SOLD OUT"
		$BuyButton.disabled = true
		$BuyButton.get_node("CatRemaining").visible = false
		$BuyButton.get_node("LeftLabel").visible = false
		$SoldOut.visible = true
		
	$NameLabel.text = cat.name


func _on_buy_button_pressed() -> void:
	if num_available <= 0:
		return
	emit_signal("buy_cat", cat) # Emit signal with cat resource
	num_owned += 1
	if not cat.star:
		num_available -= 1

func disable():
	$BuyButton.disabled = true
	$BuyButton.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
