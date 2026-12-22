extends Panel
@export var cat: Cat:
	set(value):
		cat = value
		var cat_node = get_node_or_null("CatInHouse")
		if cat_node != null:
			cat_node.cat = cat

@export var num_available : int:
	set(value):
		num_available = value
		if is_node_ready():
			refresh_display()
@export var num_owned : int:
	set(value):
		num_owned = value
		if is_node_ready():
			refresh_display()

signal buy_cat(cat_resource)

var _toggle_timer: Timer

func cat_toggle():
	if cat != null and cat.has_method("shop_toggle_alive"):
		cat.shop_toggle_alive()
		if $CatInHouse != null:
			$CatInHouse.refresh_display()
	
func _ready():
	print('cat_in_shop_ready' + cat.name)
	if $CatInHouse != null:
		$CatInHouse.cat = cat
		$CatInHouse.refresh_display()
	refresh_display()
	
	if cat != null and cat.is_quantum():
		_toggle_timer = Timer.new()
		_toggle_timer.wait_time = 1.0
		_toggle_timer.timeout.connect(cat_toggle)
		add_child(_toggle_timer)
		_toggle_timer.start()

func refresh_display() -> void:
	if cat == null:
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
	refresh_display()

func disable():
	$BuyButton.disabled = true
	$BuyButton.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
