extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const CatInHouseScript = preload("res://cat_in_house.gd")
const BuyCatSound = preload("res://sounds/kaching.mp3")
const CogIconTexture = preload("res://sprites/icons/cog.png")

@export var available_cat_types : Array[Cat]
@export var current_cats: Array[Cat]
@export var max_each_cat : int = 4
@export var cat_in_shop: PackedScene
@export var popularity : int = 0
@export var cash : int = 0
@export var cat_tower_size : int = 5
@export var day: int
const num_cats_per_row : int = 5

var cats_in_shop : Array[Node]
var _mute_btn: Button = null
var _settings_btn: Button = null
var _settings_panel: Panel = null
var _settings_mute_btn: Button = null
var _vol_slider: HSlider = null
var _meow_slider: HSlider = null
var _restart_btn: Button = null
var _exit_scenarios_btn: Button = null
var _restart_armed: bool = false
var _exit_armed: bool = false
var _undo_btn: Button = null
var _upgrade_card_btn: Button = null
var _upgrade_portrait_frame: Panel = null
var _upgrade_stock_badge: PanelContainer = null
var _upgrade_stock_label: Label = null
var _upgrade_stock_sub_label: Label = null
var _upgrade_action_row: MarginContainer = null
var _upgrade_price_label: Label = null
var _upgrade_locked_row: CenterContainer = null
var _upgrade_locked_price_label: Label = null
var _upgrade_hovered: bool = false
var _upgrade_pressed: bool = false
var _buy_sound_player: AudioStreamPlayer = null
var _undo_stack: Array[Dictionary] = []
signal scene_ended
signal restart_run
signal return_to_scenarios
	
func cat_sorter(a, b):
	# Sorts by ascending cost, tie-breaking alphabetically to match ViewShop
	if a.cost != b.cost:
		return a.cost < b.cost
	return a.name < b.name
	
func get_cat_tower_upgrade_cost(cat_tower_size):
	return min(cat_tower_size - 3, GameConstants.MAX_TOWER_UPGRADE_COST)

func _apply_shop_theme() -> void:
	# Chalkboard Shelf interior (matches the right-side chalkboard easel)
	if has_node("ColorRect2"):
		$ColorRect2.color = Color("#261D17")

	# Awning header
	var header: Label = $ColorRect3/ShopHeaderLabel
	header.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	header.add_theme_color_override("font_outline_color", Color(1, 0.97, 0.90, 0.75))
	header.add_theme_constant_override("outline_size", 4)
	header.add_theme_font_size_override("font_size", 66)

	# Speech bubble
	if $ColorRect4 is Panel:
		$ColorRect4.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 3, 6, 14, 10))
	var bubble_lbl: RichTextLabel = $ColorRect4/ShopHeaderLabel
	UIStyle.apply_rich_text_fonts(bubble_lbl, 30, 30)
	bubble_lbl.text = "[center][color=%s]Buy more cats with\n[/color][b][color=%s]Popularity[/color][/b][color=%s]![/color][/center]" % [UIStyle.INK_HEX_DARK, UIStyle.POP_HEX_ON_CREAM, UIStyle.INK_HEX_DARK]

	# Chalkboard easel labels (unified bright gold Pop + vibrant emerald Cash)
	UIStyle.style_pop_label($PopularityText, 28, 4)
	UIStyle.style_pop_label($PopularityLabel, 54, 6)
	UIStyle.style_cash_label($CashText, 28, 4)
	UIStyle.style_cash_label($CashLabel, 54, 6)

	$Daystext.add_theme_color_override("font_color", Color("#FFF3DC"))
	$Daystext.add_theme_color_override("font_outline_color", UIStyle.WOOD_DARK)
	$Daystext.add_theme_constant_override("outline_size", 4)
	$Daystext.add_theme_font_size_override("font_size", 28)

	$DayLabel.add_theme_color_override("font_color", Color.WHITE)
	$DayLabel.add_theme_color_override("font_outline_color", UIStyle.WOOD_DARK)
	$DayLabel.add_theme_constant_override("outline_size", 6)
	$DayLabel.add_theme_font_size_override("font_size", 54)

	# Action buttons + bottom-right Mute button (consistent with House)
	var mobile = UIStyle.is_mobile_web()
	UIStyle.style_button($ViewDeckBtn, "cream", 30 if mobile else 26, 24 if mobile else 22)
	if mobile:
		$ViewDeckBtn.position = Vector2(1310, 944)
		$ViewDeckBtn.size = Vector2(238, 112)
	else:
		$ViewDeckBtn.position = Vector2(1324, 956)
		$ViewDeckBtn.size = Vector2(226, 88)
	UIStyle.style_button($EndDay, "green", 38 if mobile else 34, 24 if mobile else 22)
	if mobile:
		$EndDay.position = Vector2(1560, 944)
		$EndDay.size = Vector2(244, 112)
	else:
		$EndDay.position = Vector2(1564, 956)
		$EndDay.size = Vector2(236, 88)

	_settings_btn = Button.new()
	_settings_btn.name = "SettingsButton"
	_settings_btn.icon = CogIconTexture
	_settings_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settings_btn.expand_icon = true
	_settings_btn.tooltip_text = "Settings"
	_settings_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_settings_btn, "icon_cream", 0, 42 if mobile else 40)
	_settings_btn.add_theme_color_override("icon_normal_color", UIStyle.WOOD_DARK)
	_settings_btn.add_theme_color_override("icon_hover_color", UIStyle.WOOD_BORDER)
	_settings_btn.add_theme_color_override("icon_pressed_color", UIStyle.WOOD_DARK)
	if mobile:
		_settings_btn.position = Vector2(1812, 958)
		_settings_btn.size = Vector2(84, 84)
	else:
		_settings_btn.position = Vector2(1812, 962)
		_settings_btn.size = Vector2(80, 80)
	_settings_btn.pressed.connect(_on_settings_button_pressed)
	add_child(_settings_btn)

	_mute_btn = Button.new()
	_mute_btn.name = "MuteButton"
	_mute_btn.toggle_mode = true
	_mute_btn.button_pressed = SaveManager.is_audio_muted()
	_mute_btn.expand_icon = true
	_mute_btn.tooltip_text = "Mute / Unmute Audio"
	_mute_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var tex_on = load("res://sprites/icons/speaker.png")
	var tex_off = load("res://sprites/icons/speaker-off.png")
	_mute_btn.icon = tex_off if _mute_btn.button_pressed else tex_on
	UIStyle.style_button(_mute_btn, "icon_cream", 0, 39)
	_mute_btn.add_theme_color_override("icon_normal_color", UIStyle.WOOD_DARK)
	_mute_btn.add_theme_color_override("icon_hover_color", UIStyle.WOOD_BORDER)
	_mute_btn.add_theme_color_override("icon_pressed_color", UIStyle.NOISE_COLOR)
	_mute_btn.position = Vector2(1814, 196)
	_mute_btn.size = Vector2(78, 78)
	_mute_btn.toggled.connect(func(pressed: bool):
		set_audio_muted(pressed)
	)
	add_child(_mute_btn)

	_setup_settings_controls()

	_undo_btn = Button.new()
	_undo_btn.name = "UndoButton"
	_undo_btn.text = "← Undo"
	_undo_btn.disabled = true
	_undo_btn.position = Vector2(1310, 868) if mobile else Vector2(1324, 882)
	_undo_btn.size = Vector2(390, 62) if mobile else Vector2(376, 60)
	_undo_btn.clip_text = true
	UIStyle.style_button(_undo_btn, "amber", 24, 18)
	_undo_btn.pressed.connect(undo_last_purchase)
	add_child(_undo_btn)

	_buy_sound_player = AudioStreamPlayer.new()
	_buy_sound_player.name = "BuyCatSound"
	_buy_sound_player.stream = BuyCatSound
	_buy_sound_player.volume_db = -4.0
	add_child(_buy_sound_player)

	# Cat tower upgrade card (Chalkboard Shelf + Option B emerald button)
	var font = UIStyle.get_font()
	_upgrade_portrait_frame = Panel.new()
	_upgrade_portrait_frame.name = "PortraitFrame"
	_upgrade_portrait_frame.position = Vector2(6, 6)
	_upgrade_portrait_frame.size = Vector2(228, 174)
	_upgrade_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$UpgradeTree.add_child(_upgrade_portrait_frame)
	$UpgradeTree.move_child(_upgrade_portrait_frame, 0)

	$UpgradeTree/TowerPreview.offset_left = 108.0
	$UpgradeTree/TowerPreview.offset_top = 24.0
	$UpgradeTree/TowerPreview.offset_right = 224.0
	$UpgradeTree/TowerPreview.offset_bottom = 140.0

	$UpgradeTree/TreeLevelPill.offset_left = 14.0
	$UpgradeTree/TreeLevelPill.offset_top = 22.0
	$UpgradeTree/TreeLevelPill.offset_right = 108.0
	$UpgradeTree/TreeLevelPill.offset_bottom = 60.0

	var lvl_lbl: Label = $UpgradeTree/TreeLevelLabel
	lvl_lbl.offset_left = 14.0
	lvl_lbl.offset_top = 22.0
	lvl_lbl.offset_right = 108.0
	lvl_lbl.offset_bottom = 60.0
	lvl_lbl.add_theme_color_override("font_color", Color("#135E32"))
	lvl_lbl.add_theme_constant_override("outline_size", 0)
	lvl_lbl.add_theme_font_size_override("font_size", 20)
	if font:
		lvl_lbl.add_theme_font_override("font", font)

	var slots_cap: Label = $UpgradeTree/SlotsCaption
	slots_cap.offset_left = 14.0
	slots_cap.offset_top = 62.0
	slots_cap.offset_right = 108.0
	slots_cap.offset_bottom = 84.0
	slots_cap.add_theme_color_override("font_color", Color("#4A6655"))
	slots_cap.add_theme_constant_override("outline_size", 0)
	slots_cap.add_theme_font_size_override("font_size", 14)
	if font:
		slots_cap.add_theme_font_override("font", font)

	var upg_lbl: Label = $UpgradeTree/TreeUpgradeCostLabel2
	upg_lbl.offset_left = 10.0
	upg_lbl.offset_top = 144.0
	upg_lbl.offset_right = 230.0
	upg_lbl.offset_bottom = 176.0
	upg_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	upg_lbl.add_theme_constant_override("outline_size", 0)
	upg_lbl.add_theme_font_size_override("font_size", 20)
	if font:
		upg_lbl.add_theme_font_override("font", font)

	# Option E side slot box right beside UpgradeTreeButton ("+1 / Slot")
	_upgrade_stock_badge = PanelContainer.new()
	_upgrade_stock_badge.name = "StockBadge"
	_upgrade_stock_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_stock_badge.anchor_left = 0.0
	_upgrade_stock_badge.anchor_top = 0.0
	_upgrade_stock_badge.anchor_right = 0.0
	_upgrade_stock_badge.anchor_bottom = 0.0
	_upgrade_stock_badge.offset_left = 170.0
	_upgrade_stock_badge.offset_top = 184.0
	_upgrade_stock_badge.offset_right = 234.0
	_upgrade_stock_badge.offset_bottom = 242.0
	$UpgradeTree.add_child(_upgrade_stock_badge)

	var upg_stock_vbox := VBoxContainer.new()
	upg_stock_vbox.name = "VBox"
	upg_stock_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upg_stock_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	upg_stock_vbox.add_theme_constant_override("separation", -1)
	_upgrade_stock_badge.add_child(upg_stock_vbox)

	_upgrade_stock_label = Label.new()
	_upgrade_stock_label.name = "StockLabel"
	_upgrade_stock_label.text = "+1"
	_upgrade_stock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_stock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_upgrade_stock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_upgrade_stock_label.add_theme_font_size_override("font_size", 20)
	if font:
		_upgrade_stock_label.add_theme_font_override("font", font)
	upg_stock_vbox.add_child(_upgrade_stock_label)

	_upgrade_stock_sub_label = Label.new()
	_upgrade_stock_sub_label.name = "StockSubLabel"
	_upgrade_stock_sub_label.text = "Slot"
	_upgrade_stock_sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_stock_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_upgrade_stock_sub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_upgrade_stock_sub_label.add_theme_font_size_override("font_size", 11)
	if font:
		_upgrade_stock_sub_label.add_theme_font_override("font", font)
	upg_stock_vbox.add_child(_upgrade_stock_sub_label)

	var upg_btn: Button = $UpgradeTree/UpgradeTreeButton
	upg_btn.offset_left = 6.0
	upg_btn.offset_top = 184.0
	upg_btn.offset_right = 164.0
	upg_btn.offset_bottom = 242.0
	UIStyle.style_shop_action_button(upg_btn, "cash", 11)
	upg_btn.text = ""

	$UpgradeTree/UpgradeTreeButton/PlusOneLabel.visible = false
	$UpgradeTree/UpgradeTreeButton/SlotLabel.visible = false

	_upgrade_action_row = MarginContainer.new()
	_upgrade_action_row.name = "ActionRow"
	_upgrade_action_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_action_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	_upgrade_action_row.add_theme_constant_override("margin_left", 8)
	_upgrade_action_row.add_theme_constant_override("margin_right", 8)
	_upgrade_action_row.add_theme_constant_override("margin_top", 2)
	_upgrade_action_row.add_theme_constant_override("margin_bottom", 6)
	upg_btn.add_child(_upgrade_action_row)

	var upg_center := CenterContainer.new()
	upg_center.name = "Center"
	upg_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_action_row.add_child(upg_center)

	var upg_hbox := HBoxContainer.new()
	upg_hbox.name = "HBox"
	upg_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upg_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	upg_hbox.add_theme_constant_override("separation", 5)
	upg_center.add_child(upg_hbox)

	_upgrade_price_label = Label.new()
	_upgrade_price_label.name = "PriceLabel"
	_upgrade_price_label.text = "$2"
	_upgrade_price_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_price_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_upgrade_price_label.add_theme_color_override("font_color", Color.WHITE)
	_upgrade_price_label.add_theme_color_override("font_shadow_color", Color(0.04, 0.22, 0.10, 0.72))
	_upgrade_price_label.add_theme_constant_override("shadow_offset_x", 0)
	_upgrade_price_label.add_theme_constant_override("shadow_offset_y", 2)
	_upgrade_price_label.add_theme_constant_override("outline_size", 0)
	_upgrade_price_label.add_theme_font_size_override("font_size", 25)
	if font:
		_upgrade_price_label.add_theme_font_override("font", font)
	upg_hbox.add_child(_upgrade_price_label)

	var upg_unit := Label.new()
	upg_unit.name = "UnitLabel"
	upg_unit.text = "Cash"
	upg_unit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	upg_unit.size_flags_vertical = Control.SIZE_SHRINK_END
	upg_unit.add_theme_color_override("font_color", Color("#E6FFF0"))
	upg_unit.add_theme_color_override("font_shadow_color", Color(0.04, 0.22, 0.10, 0.72))
	upg_unit.add_theme_constant_override("shadow_offset_x", 0)
	upg_unit.add_theme_constant_override("shadow_offset_y", 2)
	upg_unit.add_theme_constant_override("outline_size", 0)
	upg_unit.add_theme_font_size_override("font_size", 15)
	if font:
		upg_unit.add_theme_font_override("font", font)
	upg_hbox.add_child(upg_unit)

	_upgrade_locked_row = CenterContainer.new()
	_upgrade_locked_row.name = "LockedRow"
	_upgrade_locked_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_locked_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	_upgrade_locked_row.visible = false
	upg_btn.add_child(_upgrade_locked_row)

	var lock_box := HBoxContainer.new()
	lock_box.name = "LockBox"
	lock_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock_box.alignment = BoxContainer.ALIGNMENT_CENTER
	lock_box.add_theme_constant_override("separation", 5)
	_upgrade_locked_row.add_child(lock_box)

	_upgrade_locked_price_label = Label.new()
	_upgrade_locked_price_label.name = "LockedPriceLabel"
	_upgrade_locked_price_label.text = "$2"
	_upgrade_locked_price_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_upgrade_locked_price_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_upgrade_locked_price_label.add_theme_color_override("font_color", Color("#8EB59E"))
	_upgrade_locked_price_label.add_theme_font_size_override("font_size", 20)
	if font:
		_upgrade_locked_price_label.add_theme_font_override("font", font)
	lock_box.add_child(_upgrade_locked_price_label)

	var lock_unit := Label.new()
	lock_unit.name = "LockedUnitLabel"
	lock_unit.text = "Cash"
	lock_unit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock_unit.size_flags_vertical = Control.SIZE_SHRINK_END
	lock_unit.add_theme_color_override("font_color", Color("#7CA38C"))
	lock_unit.add_theme_font_size_override("font_size", 13)
	if font:
		lock_unit.add_theme_font_override("font", font)
	lock_box.add_child(lock_unit)

	var help_lbl: RichTextLabel = $UpgradeTree/UpgradeHelp
	help_lbl.add_theme_stylebox_override("normal", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 14, 3, 6, 14, 12))
	help_lbl.add_theme_color_override("default_color", UIStyle.INK_DARK)
	UIStyle.apply_rich_text_fonts(help_lbl, UIStyle.TEXT_BASE, UIStyle.TEXT_BASE)
	help_lbl.text = "[b][color=%s]Cash[/color][/b] upgrades your cat tower.\nEach level lets one more cat safely sit on it." % UIStyle.CASH_HEX_ON_CREAM

	# Make the entire UpgradeTree card clickable (not only the bottom emerald button)
	_upgrade_card_btn = Button.new()
	_upgrade_card_btn.name = "UpgradeCardButton"
	_upgrade_card_btn.position = Vector2.ZERO
	_upgrade_card_btn.size = $UpgradeTree.size
	_upgrade_card_btn.focus_mode = Control.FOCUS_NONE
	_upgrade_card_btn.tooltip_text = upg_btn.tooltip_text
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		_upgrade_card_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	$UpgradeTree.add_child(_upgrade_card_btn)
	$UpgradeTree.move_child(_upgrade_card_btn, 0)
	_upgrade_card_btn.pressed.connect(_on_upgrade_tree_button_pressed)
	_upgrade_card_btn.mouse_entered.connect(_on_upgrade_tree_mouse_entered)
	_upgrade_card_btn.mouse_exited.connect(_on_upgrade_tree_mouse_exited)
	_upgrade_card_btn.button_down.connect(_on_upgrade_card_button_down)
	_upgrade_card_btn.button_up.connect(_on_upgrade_card_button_up)
	upg_btn.button_down.connect(_on_upgrade_card_button_down)
	upg_btn.button_up.connect(_on_upgrade_card_button_up)

	# Keep ViewDeck (and Settings) after all Shop controls in scene-tree order so GUI hit-testing never leaks behind overlays
	if has_node("ViewDeck"):
		move_child($ViewDeck, get_child_count() - 1)
	if is_instance_valid(_settings_panel):
		move_child(_settings_panel, get_child_count() - 1)

func _on_upgrade_card_button_down() -> void:
	_upgrade_pressed = true
	_refresh_upgrade_card_visuals()

func _on_upgrade_card_button_up() -> void:
	_upgrade_pressed = false
	_refresh_upgrade_card_visuals()

func _refresh_upgrade_card_visuals() -> void:
	var upgrade_cost = get_cat_tower_upgrade_cost(cat_tower_size)
	var can_upgrade = cash >= upgrade_cost
	var upg_btn: Button = $UpgradeTree/UpgradeTreeButton
	upg_btn.disabled = not can_upgrade
	if is_instance_valid(_upgrade_card_btn):
		_upgrade_card_btn.disabled = not can_upgrade
	if is_instance_valid(_upgrade_action_row):
		_upgrade_action_row.visible = can_upgrade
	if is_instance_valid(_upgrade_locked_row):
		_upgrade_locked_row.visible = not can_upgrade

	if can_upgrade:
		var bg = Color("#162B1F") if _upgrade_pressed else (Color("#234330") if _upgrade_hovered else Color("#1B3325"))
		var border = Color("#4CE68A") if (_upgrade_hovered and not _upgrade_pressed) else UIStyle.CASH_COLOR
		var shadow = 2 if _upgrade_pressed else (7 if _upgrade_hovered else 5)
		$UpgradeTree.add_theme_stylebox_override("panel", UIStyle.make_panel_style(bg, border, 14, 3, shadow, 0, 0))
		if is_instance_valid(_upgrade_portrait_frame):
			_upgrade_portrait_frame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#E6F9EE"), Color("#269956"), 10, 2, 0, 0, 0))
		$UpgradeTree/TreeLevelPill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#C6F1D6"), Color("#238E4E"), 10, 2, 0, 0, 0))
		$UpgradeTree/TreeLevelLabel.add_theme_color_override("font_color", Color("#135E32"))
		$UpgradeTree/SlotsCaption.add_theme_color_override("font_color", Color("#3E634D"))
		$UpgradeTree/TreeUpgradeCostLabel2.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		$UpgradeTree/TowerPreview.modulate = Color.WHITE
		if is_instance_valid(_upgrade_stock_badge):
			_upgrade_stock_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#12291C"), Color("#269956"), 10, 2, 0, 4, 2))
			_upgrade_stock_label.add_theme_color_override("font_color", Color("#79F2A8"))
			if is_instance_valid(_upgrade_stock_sub_label):
				_upgrade_stock_sub_label.add_theme_color_override("font_color", Color("#64D990"))
		$UpgradeTree.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		upg_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if is_instance_valid(_upgrade_card_btn):
			_upgrade_card_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	else:
		$UpgradeTree.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#1B2821"), Color("#3B5747"), 14, 2, 0, 0, 0))
		if is_instance_valid(_upgrade_portrait_frame):
			_upgrade_portrait_frame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#D3E0D8"), Color("#779483"), 10, 2, 0, 0, 0))
		$UpgradeTree/TreeLevelPill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#C2D1C8"), Color("#7E9988"), 10, 2, 0, 0, 0))
		$UpgradeTree/TreeLevelLabel.add_theme_color_override("font_color", Color("#4B6354"))
		$UpgradeTree/SlotsCaption.add_theme_color_override("font_color", Color("#5E7366"))
		$UpgradeTree/TreeUpgradeCostLabel2.add_theme_color_override("font_color", Color("#5D6B62"))
		$UpgradeTree/TowerPreview.modulate = Color(0.84, 0.86, 0.84, 0.72)
		if is_instance_valid(_upgrade_stock_badge):
			_upgrade_stock_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#132018"), Color("#304D3C"), 10, 2, 0, 4, 2))
			_upgrade_stock_label.add_theme_color_override("font_color", Color("#7AA18B"))
			if is_instance_valid(_upgrade_stock_sub_label):
				_upgrade_stock_sub_label.add_theme_color_override("font_color", Color("#648572"))
		$UpgradeTree.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
		upg_btn.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
		if is_instance_valid(_upgrade_card_btn):
			_upgrade_card_btn.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN

func update_labels():
	$PopularityLabel.text = "%d / %d" % [popularity, GameConstants.MAX_POPULARITY]
	$CashLabel.text = "%d / %d" % [cash, GameConstants.MAX_CASH]
	var upgrade_cost = get_cat_tower_upgrade_cost(cat_tower_size)
	var cost_txt := "$" + str(upgrade_cost)
	$UpgradeTree/TreeLevelLabel.text = "%d → %d" % [cat_tower_size, cat_tower_size + 1]
	var upg_btn: Button = $UpgradeTree/UpgradeTreeButton
	upg_btn.text = ""
	if is_instance_valid(_upgrade_price_label):
		_upgrade_price_label.text = cost_txt
	if is_instance_valid(_upgrade_locked_price_label):
		_upgrade_locked_price_label.text = cost_txt
	$DayLabel.text = str(GameConstants.MAX_DAYS - day)
	$ViewDeckBtn.text = "View Cats (%d)" % current_cats.size()

	_refresh_upgrade_card_visuals()
	
	for cat_in_shop_card in cats_in_shop:
		if cat_in_shop_card.num_available <= 0 or cat_in_shop_card.cat.cost > popularity:
			cat_in_shop_card.disable()
		else:
			cat_in_shop_card.enable()

	if is_instance_valid(_undo_btn):
		var can_undo = not _undo_stack.is_empty()
		_undo_btn.disabled = not can_undo
		_undo_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_undo else Control.CURSOR_ARROW
		if can_undo:
			var top: Dictionary = _undo_stack[_undo_stack.size() - 1]
			_undo_btn.text = "← Undo: %s" % str(top.get("label", "Purchase"))
		else:
			_undo_btn.text = "← Undo"
	
func _ready():
	_apply_shop_theme()
	# Sort a local copy so we don't mutate main.gd's shared scenario pool
	var sorted_cats: Array[Cat] = available_cat_types.duplicate()
	sorted_cats.sort_custom(cat_sorter)
	for cat in sorted_cats:
		# Count how many of this cat is owned
		var num_owned = 0
		for owned_cat in current_cats:
			if owned_cat.name == cat.name:
				num_owned += 1
		
		print('creating cat_in_shop_instance' + cat.name)
		var cat_shop_instance = cat_in_shop.instantiate()
		cat_shop_instance.connect("buy_cat", _on_buy_cat) # Connect
		cat_shop_instance.cat = cat
		cat_shop_instance.num_owned = num_owned
		if cat.star:
			cat_shop_instance.num_available = 999
		else:
			cat_shop_instance.num_available = maxi(0, max_each_cat - num_owned)
			
		$ShopContainer.add_child(cat_shop_instance)
		cats_in_shop.append(cat_shop_instance)
	update_labels()

func _find_shop_card_for_cat(cat: Cat) -> Node:
	for card in cats_in_shop:
		if is_instance_valid(card) and card.cat == cat:
			return card
	return null

func _log_shop_action(action_type: String, payload: Dictionary = {}) -> void:
	var bc = get_node_or_null("/root/BackendClient")
	if bc != null and bc.has_method("log_action"):
		bc.log_action(day, "shop", action_type, payload)

func _on_buy_cat(cat : Cat):
	CatInHouseScript.dismiss_all_pinned_tooltips()
	print("Buying " + cat.name)
	if popularity >= cat.cost:
		popularity -= cat.cost
		var bought_copy: Cat = cat.duplicate()
		current_cats.append(bought_copy)
		_undo_stack.append({
			"type": "cat",
			"cat_copy": bought_copy,
			"cost": cat.cost,
			"card": _find_shop_card_for_cat(cat),
			"label": cat.name,
		})
		_log_shop_action("buy_cat", {
			"cat": cat.name,
			"cost": cat.cost,
			"pop_after": popularity,
		})
		if is_instance_valid(_buy_sound_player):
			_buy_sound_player.play()
	
	update_labels()

func undo_last_purchase() -> bool:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	if _undo_stack.is_empty():
		return false
	var last: Dictionary = _undo_stack.pop_back()
	if last.get("type") == "cat":
		popularity += int(last.get("cost", 0))
		var bought_copy = last.get("cat_copy")
		if bought_copy != null:
			current_cats.erase(bought_copy)
		var card = last.get("card")
		if card != null and is_instance_valid(card):
			card.num_owned = max(0, card.num_owned - 1)
			if not card.cat.star:
				card.num_available += 1
			card.refresh_display()
	elif last.get("type") == "tower":
		cash += int(last.get("cost", 0))
		cat_tower_size = int(last.get("prev_size", cat_tower_size - 1))
	_log_shop_action("undo_purchase", {
		"undone_type": str(last.get("type", "")),
		"label": str(last.get("label", "")),
		"refund": int(last.get("cost", 0)),
	})
	update_labels()
	return true

func get_purchased_summary() -> Dictionary:
	var cats_bought: Array[Cat] = []
	var tower_upgrades: int = 0
	for item in _undo_stack:
		var item_type = str(item.get("type", ""))
		if item_type == "cat":
			var bought_copy = item.get("cat_copy")
			if bought_copy is Cat:
				cats_bought.append(bought_copy)
		elif item_type == "tower":
			tower_upgrades += 1
	return {
		"cats": cats_bought,
		"tower_upgrades": tower_upgrades,
	}

func _sync_audio_controls() -> void:
	var is_muted = SaveManager.is_audio_muted()
	var tex_on = load("res://sprites/icons/speaker.png")
	var tex_off = load("res://sprites/icons/speaker-off.png")
	if is_instance_valid(_mute_btn):
		_mute_btn.set_pressed_no_signal(is_muted)
		_mute_btn.icon = tex_off if is_muted else tex_on
	if is_instance_valid(_settings_mute_btn):
		_settings_mute_btn.set_pressed_no_signal(is_muted)
		_settings_mute_btn.icon = tex_off if is_muted else tex_on
	if is_instance_valid(_vol_slider):
		_vol_slider.set_value_no_signal(0.0 if is_muted else SaveManager.get_master_volume())

func set_audio_muted(muted: bool) -> void:
	SaveManager.set_audio_muted(muted)
	_sync_audio_controls()

func set_master_volume(linear: float) -> void:
	SaveManager.set_master_volume(linear)
	_sync_audio_controls()

func _reset_run_control_confirmations() -> void:
	_restart_armed = false
	_exit_armed = false
	if is_instance_valid(_restart_btn):
		_restart_btn.text = "Restart Run"
	if is_instance_valid(_exit_scenarios_btn):
		_exit_scenarios_btn.text = "Back to Scenarios"
		_exit_scenarios_btn.tooltip_text = (
			"Return to Scenario List (counts as a loss on Day %d+)" % GameConstants.MIN_LOSS_ON_EXIT_DAY
			if day >= GameConstants.MIN_LOSS_ON_EXIT_DAY
			else "Return to Scenario List (no loss on Day 1)"
		)

func _setup_settings_controls() -> void:
	_settings_panel = Panel.new()
	_settings_panel.name = "Settings"
	_settings_panel.visible = false
	_settings_panel.z_index = 3500
	_settings_panel.position = Vector2(560, 228)
	_settings_panel.size = Vector2(800, 608)
	_settings_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 4, 14, 0, 0))
	add_child(_settings_panel)

	var title_lbl = Label.new()
	title_lbl.name = "Label"
	title_lbl.text = "Settings"
	title_lbl.position = Vector2(24, 22)
	title_lbl.size = Vector2(752, 74)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title_lbl.add_theme_font_size_override("font_size", 54)
	_settings_panel.add_child(title_lbl)

	var divider = ColorRect.new()
	divider.position = Vector2(36, 108)
	divider.size = Vector2(728, 3)
	divider.color = Color(0.48, 0.29, 0.16, 0.28)
	_settings_panel.add_child(divider)

	var meow_lbl = Label.new()
	meow_lbl.name = "Label2"
	meow_lbl.text = "Meow Frequency"
	meow_lbl.position = Vector2(52, 148)
	meow_lbl.size = Vector2(368, 52)
	meow_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	meow_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
	meow_lbl.add_theme_font_size_override("font_size", 34)
	_settings_panel.add_child(meow_lbl)

	_meow_slider = HSlider.new()
	_meow_slider.name = "MeowFreq"
	_meow_slider.min_value = 0.0
	_meow_slider.max_value = 10.0
	_meow_slider.step = 1.0
	_meow_slider.value = SaveManager.get_meow_freq()
	_meow_slider.position = Vector2(448, 156)
	_meow_slider.size = Vector2(296, 36)
	_meow_slider.value_changed.connect(_on_meow_freq_value_changed)
	_settings_panel.add_child(_meow_slider)

	var vol_label = Label.new()
	vol_label.text = "Master Volume"
	vol_label.position = Vector2(52, 246)
	vol_label.size = Vector2(368, 52)
	vol_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vol_label.add_theme_color_override("font_color", UIStyle.INK_DARK)
	vol_label.add_theme_font_size_override("font_size", 34)
	_settings_panel.add_child(vol_label)

	_vol_slider = HSlider.new()
	_vol_slider.name = "MasterVolumeSlider"
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.05
	_vol_slider.value = 0.0 if SaveManager.is_audio_muted() else SaveManager.get_master_volume()
	_vol_slider.position = Vector2(448, 256)
	_vol_slider.size = Vector2(220, 32)
	_vol_slider.value_changed.connect(set_master_volume)
	_settings_panel.add_child(_vol_slider)

	_settings_mute_btn = Button.new()
	_settings_mute_btn.name = "MuteButton"
	_settings_mute_btn.toggle_mode = true
	_settings_mute_btn.button_pressed = SaveManager.is_audio_muted()
	_settings_mute_btn.expand_icon = true
	var tex_on = load("res://sprites/icons/speaker.png")
	var tex_off = load("res://sprites/icons/speaker-off.png")
	_settings_mute_btn.icon = tex_off if _settings_mute_btn.button_pressed else tex_on
	UIStyle.style_button(_settings_mute_btn, "icon_cream", 0, 12)
	_settings_mute_btn.add_theme_color_override("icon_normal_color", UIStyle.WOOD_DARK)
	_settings_mute_btn.add_theme_color_override("icon_hover_color", UIStyle.WOOD_BORDER)
	_settings_mute_btn.add_theme_color_override("icon_pressed_color", UIStyle.NOISE_COLOR)
	_settings_mute_btn.position = Vector2(684, 244)
	_settings_mute_btn.size = Vector2(60, 52)
	_settings_mute_btn.toggled.connect(func(pressed: bool):
		set_audio_muted(pressed)
	)
	_settings_panel.add_child(_settings_mute_btn)

	var controls_label = Label.new()
	controls_label.name = "ControlsHint"
	controls_label.text = "Space: Next Cat  ·  Enter: End Day  ·  Esc / Right-Click: Cancel"
	controls_label.position = Vector2(36, 336)
	controls_label.size = Vector2(728, 38)
	controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_label.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	controls_label.add_theme_font_size_override("font_size", 21)
	_settings_panel.add_child(controls_label)

	var run_divider = ColorRect.new()
	run_divider.position = Vector2(36, 394)
	run_divider.size = Vector2(728, 3)
	run_divider.color = Color(0.48, 0.29, 0.16, 0.22)
	_settings_panel.add_child(run_divider)

	_restart_btn = Button.new()
	_restart_btn.name = "RestartRunButton"
	_restart_btn.text = "Restart Run"
	_restart_btn.position = Vector2(48, 418)
	_restart_btn.size = Vector2(334, 68)
	_restart_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_restart_btn, "amber", 28, 16)
	_restart_btn.pressed.connect(func():
		if not _restart_armed:
			_restart_armed = true
			_exit_armed = false
			_restart_btn.text = "Confirm Restart?"
			if is_instance_valid(_exit_scenarios_btn):
				_exit_scenarios_btn.text = "Back to Scenarios"
		else:
			_reset_run_control_confirmations()
			_settings_panel.hide()
			emit_signal("restart_run")
	)
	_settings_panel.add_child(_restart_btn)

	_exit_scenarios_btn = Button.new()
	_exit_scenarios_btn.name = "BackToScenariosButton"
	_exit_scenarios_btn.text = "Back to Scenarios"
	_exit_scenarios_btn.position = Vector2(418, 418)
	_exit_scenarios_btn.size = Vector2(334, 68)
	_exit_scenarios_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_exit_scenarios_btn, "coral", 28, 16)
	_exit_scenarios_btn.pressed.connect(func():
		if not _exit_armed:
			_exit_armed = true
			_restart_armed = false
			_exit_scenarios_btn.text = "Confirm (Loss)?" if day >= GameConstants.MIN_LOSS_ON_EXIT_DAY else "Confirm Exit?"
			if is_instance_valid(_restart_btn):
				_restart_btn.text = "Restart Run"
		else:
			_reset_run_control_confirmations()
			_settings_panel.hide()
			emit_signal("return_to_scenarios")
	)
	_settings_panel.add_child(_exit_scenarios_btn)
	_reset_run_control_confirmations()

	var exit_btn = Button.new()
	exit_btn.name = "ExitSettings"
	exit_btn.text = "Close"
	exit_btn.position = Vector2(592, 518)
	exit_btn.size = Vector2(160, 62)
	exit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(exit_btn, "green", 30, 16)
	exit_btn.pressed.connect(_on_exit_settings_pressed)
	_settings_panel.add_child(exit_btn)

func _on_settings_button_pressed() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_reset_run_control_confirmations()
	if is_instance_valid(_meow_slider):
		_meow_slider.set_value_no_signal(SaveManager.get_meow_freq())
	_sync_audio_controls()
	if is_instance_valid(_settings_panel):
		_settings_panel.visible = not _settings_panel.visible
		if _settings_panel.visible:
			move_child(_settings_panel, get_child_count() - 1)

func _on_exit_settings_pressed() -> void:
	_reset_run_control_confirmations()
	if is_instance_valid(_settings_panel):
		_settings_panel.hide()

func _on_meow_freq_value_changed(value: float) -> void:
	SaveManager.set_meow_freq(value)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel"):
		if is_instance_valid(_settings_panel) and _settings_panel.visible:
			_on_exit_settings_pressed()
			get_viewport().set_input_as_handled()
		elif has_node("ViewDeck") and $ViewDeck.visible:
			$ViewDeck._on_exit_pressed()
			get_viewport().set_input_as_handled()

func _on_end_day_pressed() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	print("_on_end_day_pressed")
	var summary = get_purchased_summary()
	var bought_names: Array[String] = []
	for c in summary.get("cats", []):
		if c is Cat:
			bought_names.append(c.name)
	_log_shop_action("shop_end", {
		"cats_bought": bought_names,
		"tower_upgrades": int(summary.get("tower_upgrades", 0)),
		"pop_left": popularity,
		"cash_left": cash,
	})
	emit_signal("scene_ended") # Replace with function body.


func _on_upgrade_tree_button_pressed() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	var cost = get_cat_tower_upgrade_cost(cat_tower_size)
	if cash >= cost:
		var prev_size = cat_tower_size
		cash -= cost
		cat_tower_size += 1
		_undo_stack.append({
			"type": "tower",
			"cost": cost,
			"prev_size": prev_size,
			"label": "Tower +1 Slot",
		})
		_log_shop_action("upgrade_tower", {
			"new_size": cat_tower_size,
			"cost": cost,
			"cash_after": cash,
		})
		update_labels()
		$UpgradeSound.play()
		$UpgradeSound2.play()

func _on_view_deck_btn_pressed() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	_on_exit_settings_pressed()
	move_child($ViewDeck, get_child_count() - 1)
	$ViewDeck.visible = true
	$ViewDeck.draw_cats(current_cats, false, "Your Deck (%d)" % current_cats.size())


func _on_upgrade_tree_mouse_entered() -> void:
	_upgrade_hovered = true
	_refresh_upgrade_card_visuals()
	$UpgradeTree.get_node("UpgradeHelp").visible = true

func _on_upgrade_tree_mouse_exited() -> void:
	if Rect2(Vector2.ZERO, $UpgradeTree.size).has_point($UpgradeTree.get_local_mouse_position()):
		return
	_upgrade_hovered = false
	_upgrade_pressed = false
	_refresh_upgrade_card_visuals()
	$UpgradeTree.get_node("UpgradeHelp").visible = false


func _on_upgrade_tree_button_mouse_entered() -> void:
	_upgrade_hovered = true
	_refresh_upgrade_card_visuals()
	$UpgradeTree.get_node("UpgradeHelp").visible = true
