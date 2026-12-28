extends Panel

const UIStyle = preload("res://ui_style.gd")

@export var cat: Cat:
	set(value):
		cat = value
		var cat_node = get_node_or_null("CatInHouse")
		if cat_node != null:
			cat_node.cat = cat
		if is_node_ready():
			_apply_card_style()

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
@export var preview_mode : bool = false:
	set(value):
		preview_mode = value
		if is_node_ready():
			refresh_display()

signal buy_cat(cat_resource)

var _toggle_timer: Timer

func cat_toggle():
	if cat != null and cat.has_method("shop_toggle_alive"):
		cat.shop_toggle_alive()
		if $CatInHouse != null:
			$CatInHouse.refresh_display()

func _apply_card_style() -> void:
	var is_star = cat != null and cat.star
	var bg = Color("#6A3F53") if is_star else Color("#5E384B")
	var border = Color("#E6B84C") if is_star else Color("#8F5E55")
	var border_w = 3 if is_star else 2
	add_theme_stylebox_override("panel", UIStyle.make_panel_style(bg, border, 14, border_w, 4, 0, 0))

	$NameLabel.add_theme_color_override("font_color", UIStyle.CREAM_BG)
	$NameLabel.add_theme_color_override("font_outline_color", UIStyle.WOOD_DARK)
	$NameLabel.add_theme_constant_override("outline_size", 3)
	$NameLabel.add_theme_font_size_override("font_size", 22)

	var rem: RichTextLabel = $BuyButton/CatRemaining
	var left_lbl: RichTextLabel = $BuyButton/LeftLabel
	rem.add_theme_color_override("default_color", UIStyle.CREAM_BG)
	rem.add_theme_font_size_override("normal_font_size", 20)
	rem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_lbl.add_theme_color_override("default_color", Color("#E8D3B9"))
	left_lbl.add_theme_font_size_override("normal_font_size", 13)
	left_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	$SoldOut/Label.add_theme_color_override("font_color", UIStyle.CREAM_BG)
	$SoldOut/Label.add_theme_color_override("font_outline_color", Color("#1C0A08"))
	$SoldOut/Label.add_theme_constant_override("outline_size", 4)
	$SoldOut/Label.add_theme_font_size_override("font_size", 22)

func _style_buy_button(sold_out: bool) -> void:
	var font_sz = 22 if sold_out else 36
	UIStyle.style_button($BuyButton, "shop_buy", font_sz, 14)
	var right_pad = 14 if sold_out else 66
	for state_name in ["normal", "hover", "pressed", "disabled"]:
		var sb = $BuyButton.get_theme_stylebox(state_name)
		if sb is StyleBoxFlat:
			sb.content_margin_right = right_pad
			sb.content_margin_left = 14
			sb.content_margin_top = 4
			sb.content_margin_bottom = 4
	
func _ready():
	print('cat_in_shop_ready' + cat.name)
	_apply_card_style()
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
		$SoldOut.visible = false
		_style_buy_button(false)
		$BuyButton.text = str(cat.cost)
		$BuyButton/CatRemaining.visible = true
		$BuyButton/LeftLabel.visible = true
		if cat.star:
			$BuyButton.get_node("CatRemaining").text = str(num_owned)
			$BuyButton.get_node("LeftLabel").text = "Owned"
		else:
			$BuyButton.get_node("CatRemaining").text = str(num_available)
			$BuyButton.get_node("LeftLabel").text = "Left"
		if preview_mode:
			$BuyButton.disabled = false
			$BuyButton.focus_mode = Control.FOCUS_NONE
			$BuyButton.tooltip_text = ""
			$BuyButton.mouse_default_cursor_shape = Control.CURSOR_ARROW
			# Keep full-brightness non-interactive pill look in preview mode
			var normal_sb = $BuyButton.get_theme_stylebox("normal")
			if normal_sb != null:
				$BuyButton.add_theme_stylebox_override("hover", normal_sb)
				$BuyButton.add_theme_stylebox_override("pressed", normal_sb)
			$BuyButton/CatRemaining.add_theme_color_override("default_color", UIStyle.CREAM_BG)
			$BuyButton/LeftLabel.add_theme_color_override("default_color", Color("#E8D3B9"))
	else:
		_style_buy_button(true)
		$BuyButton.text = "SOLD OUT"
		$BuyButton.disabled = true
		$BuyButton.tooltip_text = ""
		$BuyButton.mouse_default_cursor_shape = Control.CURSOR_ARROW if preview_mode else Control.CURSOR_FORBIDDEN
		$BuyButton.get_node("CatRemaining").visible = false
		$BuyButton.get_node("LeftLabel").visible = false
		$SoldOut.visible = true
		
	$NameLabel.text = cat.name


func _on_buy_button_pressed() -> void:
	if preview_mode or num_available <= 0:
		return
	emit_signal("buy_cat", cat) # Emit signal with cat resource
	num_owned += 1
	if not cat.star:
		num_available -= 1
	refresh_display()

func enable() -> void:
	if num_available <= 0:
		disable()
		return
	$SoldOut.visible = false
	$BuyButton.disabled = false
	$BuyButton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	$BuyButton/CatRemaining.add_theme_color_override("default_color", UIStyle.CREAM_BG)
	$BuyButton/LeftLabel.add_theme_color_override("default_color", Color("#E8D3B9"))
	$BuyButton/CatRemaining.modulate = Color.WHITE
	$BuyButton/LeftLabel.modulate = Color.WHITE

func disable():
	$BuyButton.disabled = true
	$BuyButton.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
	$BuyButton/CatRemaining.add_theme_color_override("default_color", Color("#3B2E26"))
	$BuyButton/LeftLabel.add_theme_color_override("default_color", Color("#4D3E34"))
	$BuyButton/CatRemaining.modulate = Color.WHITE
	$BuyButton/LeftLabel.modulate = Color.WHITE
