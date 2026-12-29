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
			refresh_display()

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
var _can_afford: bool = true

var _portrait_frame: Panel = null
var _stock_badge: PanelContainer = null
var _stock_label: Label = null
var _star_sparkles: Control = null
var _action_row: MarginContainer = null
var _action_label: Label = null
var _price_pill: PanelContainer = null
var _price_label: Label = null
var _locked_row: CenterContainer = null
var _padlock_icon: TextureRect = null
var _locked_price_label: Label = null
var _sold_out_border: Panel = null

func cat_toggle():
	if cat != null and cat.has_method("shop_toggle_alive"):
		cat.shop_toggle_alive()
		if $CatInHouse != null:
			$CatInHouse.refresh_display()

func _ensure_chalkboard_chrome() -> void:
	if is_instance_valid(_portrait_frame):
		return

	var font = UIStyle.get_font()

	# Warm parchment inner portrait panel sitting behind CatInHouse + NameLabel
	_portrait_frame = Panel.new()
	_portrait_frame.name = "PortraitFrame"
	_portrait_frame.position = Vector2(6, 6)
	_portrait_frame.size = Vector2(228, 174)
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_portrait_frame)
	move_child(_portrait_frame, 0)

	# Keep CatInHouse + NameLabel + BuyButton aligned inside the Chalkboard Shelf card
	if has_node("CatInHouse"):
		$CatInHouse.offset_left = 36.0
		$CatInHouse.offset_top = 12.0
		$CatInHouse.offset_right = 216.0
		$CatInHouse.offset_bottom = 148.0

	$NameLabel.offset_left = 10.0
	$NameLabel.offset_top = 144.0
	$NameLabel.offset_right = 230.0
	$NameLabel.offset_bottom = 176.0

	$BuyButton.offset_left = 6.0
	$BuyButton.offset_top = 184.0
	$BuyButton.offset_right = 234.0
	$BuyButton.offset_bottom = 242.0

	# Stock / owned corner badge inside PortraitFrame
	# Normal cats: View-Deck-style "×3" stamp in bottom-right above NameLabel
	# Star cats: "3 Owned" pill in top-right
	_stock_badge = PanelContainer.new()
	_stock_badge.name = "StockBadge"
	_stock_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stock_badge.z_index = 1001
	_stock_badge.anchor_left = 1.0
	_stock_badge.anchor_top = 0.0
	_stock_badge.anchor_right = 1.0
	_stock_badge.anchor_bottom = 0.0
	_stock_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_stock_badge.offset_top = 100.0
	_stock_badge.offset_right = -12.0
	add_child(_stock_badge)

	_stock_label = Label.new()
	_stock_label.name = "StockLabel"
	_stock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stock_label.add_theme_font_size_override("font_size", 26)
	if font:
		_stock_label.add_theme_font_override("font", font)
	_stock_badge.add_child(_stock_label)

	# Sparkle overlay for affordable Star Cats
	_star_sparkles = UIStyle.create_challenge_sparkle_overlay()
	_star_sparkles.name = "StarSparkles"
	_star_sparkles.visible = false
	_star_sparkles.z_index = 20
	_portrait_frame.add_child(_star_sparkles)

	# Keep legacy BuyButton/CatRemaining & LeftLabel nodes hidden (still synced for compatibility)
	$BuyButton/CatRemaining.visible = false
	$BuyButton/LeftLabel.visible = false
	$BuyButton/CatRemaining.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$BuyButton/LeftLabel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Option B BuyButton content: left "Buy" / "Buy ★" verb + right dark-espresso inset price pill
	_action_row = MarginContainer.new()
	_action_row.name = "ActionRow"
	_action_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	_action_row.add_theme_constant_override("margin_left", 16)
	_action_row.add_theme_constant_override("margin_right", 8)
	_action_row.add_theme_constant_override("margin_top", 6)
	_action_row.add_theme_constant_override("margin_bottom", 10)
	$BuyButton.add_child(_action_row)

	var hbox := HBoxContainer.new()
	hbox.name = "HBox"
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 6)
	_action_row.add_child(hbox)

	_action_label = Label.new()
	_action_label.name = "ActionLabel"
	_action_label.text = "Buy"
	_action_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_action_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_action_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_action_label.add_theme_color_override("font_color", Color("#361A04"))
	_action_label.add_theme_font_size_override("font_size", 21)
	if font:
		_action_label.add_theme_font_override("font", font)
	hbox.add_child(_action_label)

	_price_pill = PanelContainer.new()
	_price_pill.name = "PricePill"
	_price_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_price_pill.custom_minimum_size = Vector2(62, 36)
	_price_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_price_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(
		Color("#4A2804"),
		Color("#7C4704"),
		8,
		1,
		0,
		10,
		2
	))
	hbox.add_child(_price_pill)

	_price_label = Label.new()
	_price_label.name = "PriceLabel"
	_price_label.text = "0"
	_price_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_price_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_price_label.add_theme_color_override("font_color", Color("#FFE066"))
	_price_label.add_theme_font_size_override("font_size", 23)
	if font:
		_price_label.add_theme_font_override("font", font)
	_price_pill.add_child(_price_label)

	# Quiet recessed locked row (padlock + dimmed cost) when unaffordable
	_locked_row = CenterContainer.new()
	_locked_row.name = "LockedRow"
	_locked_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_locked_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	_locked_row.visible = false
	$BuyButton.add_child(_locked_row)

	var lock_box := HBoxContainer.new()
	lock_box.name = "LockBox"
	lock_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock_box.alignment = BoxContainer.ALIGNMENT_CENTER
	lock_box.add_theme_constant_override("separation", 7)
	_locked_row.add_child(lock_box)

	_padlock_icon = TextureRect.new()
	_padlock_icon.name = "PadlockIcon"
	_padlock_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_padlock_icon.texture = UIStyle.create_padlock_icon(24)
	_padlock_icon.custom_minimum_size = Vector2(18, 18)
	_padlock_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_padlock_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_padlock_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_padlock_icon.modulate = Color("#9C8778")
	lock_box.add_child(_padlock_icon)

	_locked_price_label = Label.new()
	_locked_price_label.name = "LockedPriceLabel"
	_locked_price_label.text = "0"
	_locked_price_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_locked_price_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_locked_price_label.add_theme_color_override("font_color", Color("#9C8778"))
	_locked_price_label.add_theme_font_size_override("font_size", 21)
	if font:
		_locked_price_label.add_theme_font_override("font", font)
	lock_box.add_child(_locked_price_label)

	# Polish SoldOut ribbon with rounded burgundy fill + warm gold trim
	$SoldOut.color = Color(0, 0, 0, 0)
	_sold_out_border = Panel.new()
	_sold_out_border.name = "SoldOutBorder"
	_sold_out_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sold_out_border.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sold_out_border.add_theme_stylebox_override("panel", UIStyle.make_panel_style(
		Color(0.29, 0.09, 0.08, 0.94),
		UIStyle.POP_COLOR,
		6,
		2,
		4,
		0,
		0
	))
	$SoldOut.add_child(_sold_out_border)
	$SoldOut.move_child(_sold_out_border, 0)

	$SoldOut/Label.add_theme_color_override("font_color", UIStyle.CREAM_BG)
	$SoldOut/Label.add_theme_color_override("font_outline_color", Color("#1C0A08"))
	$SoldOut/Label.add_theme_constant_override("outline_size", 4)
	$SoldOut/Label.add_theme_font_size_override("font_size", 21)

func _apply_card_style() -> void:
	_ensure_chalkboard_chrome()
	var font = UIStyle.get_font()
	$NameLabel.add_theme_constant_override("outline_size", 0)
	$NameLabel.add_theme_font_size_override("font_size", 20)
	if font:
		$NameLabel.add_theme_font_override("font", font)

	# Keep StarIcon cleanly behind and nestled just below the top-right "X Owned" pill
	if has_node("CatInHouse/StarIcon"):
		if cat != null and cat.star:
			var star_pos := Vector2(150.0, 48.0)
			$CatInHouse/StarIcon.scale = Vector2(0.085, 0.085)
			if "_star_base_pos" in $CatInHouse:
				if $CatInHouse._star_base_pos != star_pos:
					$CatInHouse._star_base_pos = star_pos
					$CatInHouse/StarIcon.position = star_pos
					if "_star_bounce_tween" in $CatInHouse and $CatInHouse._star_bounce_tween and $CatInHouse._star_bounce_tween.is_valid():
						$CatInHouse._star_bounce_tween.kill()
						$CatInHouse._star_bounce_tween = null
					if $CatInHouse.is_node_ready():
						$CatInHouse.refresh_display()
			else:
				$CatInHouse/StarIcon.position = star_pos

func _update_visual_state() -> void:
	if cat == null or not is_instance_valid(_portrait_frame):
		return

	var is_star: bool = bool(cat.star)
	var is_sold_out: bool = num_available <= 0
	var is_active: bool = (not is_sold_out) and (_can_afford or preview_mode)

	# 1. Outer Chalkboard Shelf card + inner Parchment portrait frame
	if is_sold_out:
		add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#2A211C"), Color("#4D3B30"), 14, 2, 0, 0, 0))
		_portrait_frame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#DDD0BE"), Color("#8C7865"), 10, 2, 0, 0, 0))
		$CatInHouse.modulate = Color(0.72, 0.70, 0.68, 0.44)
		$NameLabel.add_theme_color_override("font_color", Color("#7A6758"))
	elif is_star:
		if is_active:
			var star_outer := UIStyle.make_panel_style(Color("#463214"), UIStyle.POP_COLOR, 14, 3, 6, 0, 0)
			star_outer.shadow_color = Color(0.96, 0.77, 0.26, 0.34)
			add_theme_stylebox_override("panel", star_outer)
			_portrait_frame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFF3C2"), Color("#D4900A"), 10, 2, 0, 0, 0))
			$CatInHouse.modulate = Color.WHITE
			$NameLabel.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		else:
			add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#362917"), Color("#8C6D2E"), 14, 3, 0, 0, 0))
			_portrait_frame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#E6DAB4"), Color("#A88743"), 10, 2, 0, 0, 0))
			$CatInHouse.modulate = Color(0.84, 0.82, 0.78, 0.76)
			$NameLabel.add_theme_color_override("font_color", Color("#6B5842"))
	else:
		if is_active:
			add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#332720"), Color("#6E4B35"), 14, 2, 4, 0, 0))
			_portrait_frame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, Color("#966B4B"), 10, 2, 0, 0, 0))
			$CatInHouse.modulate = Color.WHITE
			$NameLabel.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		else:
			add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#2A211C"), Color("#4D3B30"), 14, 2, 0, 0, 0))
			_portrait_frame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#DDD0BE"), Color("#8C7865"), 10, 2, 0, 0, 0))
			$CatInHouse.modulate = Color(0.84, 0.82, 0.78, 0.74)
			$NameLabel.add_theme_color_override("font_color", Color("#6B5849"))

	_star_sparkles.visible = is_star and is_active

	# 2. Stock / Owned badge:
	# - Star Cats: "3 Owned" pill in the top-right
	# - Normal Cats: View-Deck-style "×3" badge in the bottom-right above NameLabel
	if is_sold_out:
		_stock_badge.visible = false
	else:
		_stock_badge.visible = true
		if is_star:
			_stock_badge.offset_top = 9.0
			_stock_badge.offset_right = -10.0
			_stock_badge.custom_minimum_size = Vector2.ZERO
			_stock_label.text = "%d Owned" % num_owned
			_stock_label.add_theme_font_size_override("font_size", 17)
			var sb_bg := Color("#9E6500") if is_active else Color("#755A2E")
			var sb_bd := Color("#FFE47A") if is_active else Color("#B89E68")
			_stock_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(sb_bg, sb_bd, 999, 2, 2, 10, 3))
			_stock_label.add_theme_color_override("font_color", Color("#FFF9DB") if is_active else Color("#E6D9BE"))
		else:
			_stock_badge.offset_top = 98.0
			_stock_badge.offset_right = -12.0
			_stock_badge.custom_minimum_size = Vector2(58, 0)
			_stock_label.text = "×%d" % num_available
			_stock_label.add_theme_font_size_override("font_size", 26)
			var is_last := num_available == 1
			var sb_bg: Color
			var sb_bd: Color
			var sb_txt: Color
			if is_last:
				sb_bg = Color("#A93226") if is_active else Color("#6E342D")
				sb_bd = Color("#FFD9C0") if is_active else Color("#C9A79B")
				sb_txt = UIStyle.CREAM_BG if is_active else Color("#E8D7CE")
			else:
				sb_bg = UIStyle.WOOD_DARK if is_active else Color("#5E4B3E")
				sb_bd = UIStyle.CREAM_BG if is_active else Color("#C4B4A2")
				sb_txt = UIStyle.CREAM_BG if is_active else Color("#DFD3C3")
			_stock_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(sb_bg, sb_bd, 12, 3, 4, 10, 2))
			_stock_label.add_theme_color_override("font_color", sb_txt)
		_stock_badge.reset_size()

	# 3. Option B BuyButton styling & content
	if is_sold_out:
		UIStyle.style_shop_action_button($BuyButton, "sold_out", 11)
		$BuyButton.text = "SOLD OUT"
		$BuyButton.disabled = true
		$BuyButton.tooltip_text = ""
		$BuyButton.mouse_default_cursor_shape = Control.CURSOR_ARROW if preview_mode else Control.CURSOR_FORBIDDEN
		_action_row.visible = false
		_locked_row.visible = false
		$SoldOut.visible = true
	else:
		$SoldOut.visible = false
		UIStyle.style_shop_action_button($BuyButton, "star" if is_star else "cat", 11)
		$BuyButton.text = ""
		_price_label.text = str(cat.cost)
		_locked_price_label.text = str(cat.cost)

		if preview_mode:
			$BuyButton.disabled = false
			$BuyButton.focus_mode = Control.FOCUS_NONE
			$BuyButton.tooltip_text = ""
			$BuyButton.mouse_default_cursor_shape = Control.CURSOR_ARROW
			var normal_sb = $BuyButton.get_theme_stylebox("normal")
			if normal_sb != null:
				$BuyButton.add_theme_stylebox_override("hover", normal_sb)
				$BuyButton.add_theme_stylebox_override("pressed", normal_sb)
			_action_label.text = "★ Cost" if is_star else "Cost"
			_action_row.visible = true
			_locked_row.visible = false
		elif _can_afford:
			$BuyButton.disabled = false
			$BuyButton.tooltip_text = "Click to buy!"
			$BuyButton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			_action_label.text = "Buy ★" if is_star else "Buy"
			_action_row.visible = true
			_locked_row.visible = false
		else:
			$BuyButton.disabled = true
			$BuyButton.tooltip_text = "Need %d Popularity" % cat.cost
			$BuyButton.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
			_action_row.visible = false
			_locked_row.visible = true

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
	_apply_card_style()
	# Keep hidden legacy stock labels updated for compatibility
	if cat.star:
		$BuyButton/CatRemaining.text = str(num_owned)
		$BuyButton/LeftLabel.text = "Owned"
	else:
		$BuyButton/CatRemaining.text = str(num_available)
		$BuyButton/LeftLabel.text = "Left"
	$NameLabel.text = cat.name
	_update_visual_state()

func _on_buy_button_pressed() -> void:
	if preview_mode or num_available <= 0:
		return
	emit_signal("buy_cat", cat)
	num_owned += 1
	if not cat.star:
		num_available -= 1
	refresh_display()

func enable() -> void:
	if num_available <= 0:
		disable()
		return
	_can_afford = true
	if is_node_ready():
		_update_visual_state()

func disable():
	_can_afford = false
	if is_node_ready():
		_update_visual_state()
