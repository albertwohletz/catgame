extends Panel

const UIStyle = preload("res://ui_style.gd")
const SpeakerIconTexture = preload("res://sprites/icons/speaker.png")
const SpeakerOffIconTexture = preload("res://sprites/icons/speaker-off.png")
const PeekIconTexture = preload("res://sprites/icons/peek.png")
const KickIconTexture = preload("res://sprites/icons/kick.png")
const FishIconTexture = preload("res://sprites/icons/fishing-pole.png")
const MuteIconTexture = preload("res://sprites/icons/mute.png")
const SwapIconTexture = preload("res://sprites/icons/swap.png")
const CameraIconTexture = preload("res://sprites/icons/photo-camera.png")
const BugNetIconTexture = preload("res://sprites/icons/bug-net.png")
const UpgradeIconTexture = preload("res://sprites/icons/upgrade.png")
const CoffeeIconTexture = preload("res://sprites/icons/coffee-cup.png")
const TeleportIconTexture = preload("res://sprites/icons/transportation-rings.png")
const ExtraCatIconTexture = preload("res://sprites/icons/cat.png")
const ExtraTwoIconTexture = preload("res://sprites/icons/meow_couple.png")

const MAX_NORMAL_STOCK: int = 4
const HOSTED_SPRITE_POS := Vector2(114.0, 74.0)
const HOSTED_SPRITE_SCALE_MULT: float = 0.67

@export var cat: Cat:
	set(value):
		cat = value
		_hosted_scale_applied = false
		var cat_node = get_node_or_null("CatInHouse")
		if cat_node != null:
			cat_node.cat = cat
		if is_node_ready():
			_apply_card_style()
			refresh_display()

@export var num_available: int:
	set(value):
		num_available = value
		if is_node_ready():
			refresh_display()

@export var num_owned: int:
	set(value):
		num_owned = value
		if is_node_ready():
			refresh_display()

@export var preview_mode: bool = false:
	set(value):
		preview_mode = value
		if is_node_ready():
			refresh_display()

@export var projected_pop: int = -1:
	set(value):
		projected_pop = value
		if is_node_ready():
			_update_visual_state()

signal buy_cat(cat_resource)

var _toggle_timer: Timer
var _can_afford: bool = true
var _card_hovered: bool = false
var _hosted_scale_applied: bool = false
var _hosted_orig_scale: Vector2 = Vector2.ONE

var _portrait_frame: Panel = null
var _top_stat_bar: HBoxContainer = null
var _left_stats: HBoxContainer = null
var _right_stats: HBoxContainer = null
var _role_center: CenterContainer = null
var _role_pill: PanelContainer = null
var _role_icon: TextureRect = null
var _role_label: Label = null
var _stock_badge: PanelContainer = null
var _stock_label: Label = null
var _stock_sub_label: Label = null
var _star_sparkles: Control = null
var _action_row: MarginContainer = null
var _preview_check_pill: PanelContainer = null
var _preview_check_label: Label = null
var _star_prefix_label: Label = null
var _price_label: Label = null
var _unit_label: Label = null
var _locked_row: CenterContainer = null
var _padlock_icon: TextureRect = null
var _locked_price_label: Label = null
var _locked_unit_label: Label = null
var _sold_out_border: Panel = null

static func get_role_badge_info(c: Cat) -> Dictionary:
	if c == null:
		return {"text": "Cat", "kind": "vanilla", "icon": null}

	if c.star:
		match c.ability_type:
			Cat.AbilityType.PEEK:
				return {"text": "★ Star · Peek", "kind": "star", "icon": PeekIconTexture}
			Cat.AbilityType.BOOT:
				return {"text": "★ Star · Boot", "kind": "star", "icon": KickIconTexture}
			Cat.AbilityType.COPY_CAT:
				return {"text": "★ Star · Copy", "kind": "star", "icon": SwapIconTexture}
			Cat.AbilityType.EXTRA:
				return {"text": "★ Star · +1 Cat", "kind": "star", "icon": ExtraCatIconTexture}
			_:
				if c.trouble < 0:
					return {"text": "★ Star · Quiet", "kind": "star", "icon": null}
				if c.trouble > 0:
					return {"text": "★ Star · Noisy", "kind": "star", "icon": null}
				if c.cash > 0:
					return {"text": "★ Star · +$%d" % c.cash, "kind": "star", "icon": null}
				if c.cash < 0:
					return {"text": "★ Star · -$%d" % abs(c.cash), "kind": "star", "icon": null}
				if c.popularity > 0:
					return {"text": "★ Star · +%d Pop" % c.popularity, "kind": "star", "icon": null}
				return {"text": "★ Win 4 to Win", "kind": "star", "icon": null}

	match c.ability_type:
		Cat.AbilityType.PEEK:
			return {"text": "Active · Peek", "kind": "active", "icon": PeekIconTexture}
		Cat.AbilityType.BOOT:
			return {"text": "Active · Boot", "kind": "active", "icon": KickIconTexture}
		Cat.AbilityType.FETCH:
			return {"text": "Active · Fetch", "kind": "active", "icon": FishIconTexture}
		Cat.AbilityType.SILENCE_CATS:
			return {"text": "Active · Silence", "kind": "active", "icon": MuteIconTexture}
		Cat.AbilityType.STAR_SWAP:
			return {"text": "Active · Swap", "kind": "active", "icon": SwapIconTexture}
		Cat.AbilityType.SCORE_CAT:
			return {"text": "Active · Score", "kind": "active", "icon": CameraIconTexture}
		Cat.AbilityType.SCORE_NEXT_CAT, Cat.AbilityType.SCORE_AND_RETURN:
			return {"text": "Active · Catch", "kind": "active", "icon": BugNetIconTexture}
		Cat.AbilityType.BUFF_CAT:
			return {"text": "Active · +1 Perm", "kind": "active", "icon": UpgradeIconTexture}
		Cat.AbilityType.REFRESH_CATS:
			return {"text": "Active · Refresh", "kind": "active", "icon": CoffeeIconTexture}
		Cat.AbilityType.TELEPORT:
			return {"text": "Active · Teleport", "kind": "active", "icon": TeleportIconTexture}
		Cat.AbilityType.COPY_CAT:
			return {"text": "Active · Copy", "kind": "active", "icon": SwapIconTexture}
		Cat.AbilityType.SUMMON_POKEMON:
			return {"text": "Active · Summon", "kind": "active", "icon": null}
		Cat.AbilityType.SHAKE_MARACAS:
			return {"text": "Active · Shake", "kind": "active", "icon": null}
		Cat.AbilityType.REMOVE_CAT:
			return {"text": "Active · Remove", "kind": "active", "icon": null}
		Cat.AbilityType.QUANTUM_CAT:
			return {"text": "Quantum · 50/50", "kind": "passive", "icon": null}
		Cat.AbilityType.EXTRA:
			return {"text": "Extra · +1 Cat", "kind": "passive", "icon": ExtraCatIconTexture}
		Cat.AbilityType.EXTRA_2:
			return {"text": "Extra · +2 Cats", "kind": "passive", "icon": ExtraTwoIconTexture}
		Cat.AbilityType.SET_NOISE_TWO:
			return {"text": "Noisy · Sets 2 ♫", "kind": "noisy", "icon": null}
		Cat.AbilityType.BAMBOOZLE_NOISE:
			return {"text": "Noisy · +1 at 2", "kind": "noisy", "icon": null}
		Cat.AbilityType.SCORE_POP:
			return {"text": "Passive · +Pop", "kind": "passive", "icon": null}
		Cat.AbilityType.SCORE_CASH:
			return {"text": "Passive · +Cash", "kind": "passive", "icon": null}

	if c.is_dbz_cat():
		return {"text": "Passive · PowerUp", "kind": "passive", "icon": null}
	if c.trouble < 0:
		return {"text": "Quiet · -1 ♫", "kind": "quiet", "icon": null}
	if c.trouble > 0:
		return {"text": "Noisy · +%d ♫" % c.trouble, "kind": "noisy", "icon": null}
	if c.cash > 0 and c.popularity <= 0:
		return {"text": "Economy · +$%d" % c.cash, "kind": "vanilla", "icon": null}
	if c.popularity >= 4:
		return {"text": "High Pop", "kind": "vanilla", "icon": null}
	return {"text": "Stats", "kind": "vanilla", "icon": null}

static func apply_role_pill_style(pill: PanelContainer, lbl: Label, icon_rect: TextureRect, kind: String) -> void:
	var bg := Color("#EFE4D2")
	var bd := Color(0.48, 0.29, 0.16, 0.32)
	var ink := Color("#5C4636")
	match kind:
		"active":
			bg = Color("#DBEAFE")
			bd = Color("#60A5FA")
			ink = Color("#1E3A8A")
		"passive":
			bg = Color("#EDE9FE")
			bd = Color("#A78BFA")
			ink = Color("#4C1D95")
		"star":
			bg = Color("#FEF08A")
			bd = Color("#CA8A04")
			ink = Color("#6B3B00")
		"noisy":
			bg = Color("#FEE2E2")
			bd = Color("#F87171")
			ink = Color("#991B1B")
		"quiet":
			bg = Color("#DCFCE7")
			bd = Color("#4ADE80")
			ink = Color("#14532D")
	pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(bg, bd, 10, 1, 0, 7, 1))
	lbl.add_theme_color_override("font_color", ink)
	if is_instance_valid(icon_rect):
		icon_rect.modulate = ink

static func build_stat_chips(c: Cat, left_box: HBoxContainer, right_box: HBoxContainer, font: Font, include_star_chip: bool = true) -> void:
	for ch in left_box.get_children():
		ch.queue_free()
	for ch in right_box.get_children():
		ch.queue_free()
	if c == null:
		return

	var pop_val: int = c.get_popularity([], 0) if c.is_quantum() else c.popularity
	var cash_val: int = c.get_cash([]) if c.is_quantum() else c.cash
	var show_pop_plus: bool = (c.ability_type == Cat.AbilityType.SCORE_POP)
	var show_cash_plus: bool = (c.ability_type == Cat.AbilityType.SCORE_CASH) or (c.ability_type == Cat.AbilityType.SHAKE_MARACAS and not c.ability_used and not c.silenced)

	if pop_val != 0 or show_pop_plus:
		var pop_txt: String = ("+%d" % pop_val) if pop_val > 0 else str(pop_val)
		if show_pop_plus:
			pop_txt += "+"
		var p_style := UIStyle.make_resource_pill_style("pop_neg" if pop_val < 0 else "pop")
		var p_ink := UIStyle.NOISE_NEG_INK if pop_val < 0 else UIStyle.POP_PILL_INK
		left_box.add_child(_make_mini_chip(pop_txt, p_style, p_ink, font, null))

	if cash_val != 0 or show_cash_plus:
		var cash_txt: String = ("+$%d" % cash_val) if cash_val > 0 else (("-$%d" % abs(cash_val)) if cash_val < 0 else "$0")
		if show_cash_plus:
			cash_txt += "+"
		var c_style := UIStyle.make_resource_pill_style("cash_neg" if cash_val < 0 else "cash")
		var c_ink := UIStyle.NOISE_NEG_INK if cash_val < 0 else UIStyle.CASH_PILL_INK
		left_box.add_child(_make_mini_chip(cash_txt, c_style, c_ink, font, null))

	# Noise / Quiet pill on top-right
	if c.trouble > 0 and not c.silenced:
		var n_txt := ("×%d" % c.trouble) if c.trouble > 1 else ""
		right_box.add_child(_make_mini_chip(n_txt, UIStyle.make_resource_pill_style("noise"), Color.WHITE, font, SpeakerIconTexture))
	elif c.trouble < 0:
		right_box.add_child(_make_mini_chip("-1", UIStyle.make_resource_pill_style("quiet"), Color.WHITE, font, SpeakerOffIconTexture))
	elif c.ability_type == Cat.AbilityType.SET_NOISE_TWO and not c.silenced:
		right_box.add_child(_make_mini_chip("→2", UIStyle.make_resource_pill_style("noise"), Color.WHITE, font, SpeakerIconTexture))
	elif c.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE and not c.silenced:
		right_box.add_child(_make_mini_chip("@2", UIStyle.make_resource_pill_style("noise"), Color.WHITE, font, SpeakerIconTexture))

	if include_star_chip and c.star:
		var star_sb := UIStyle.make_panel_style(UIStyle.BTN_STAR, Color("#9A6000"), 9, 2, 0, 5, 1)
		right_box.add_child(_make_mini_chip("★", star_sb, Color("#4A2800"), font, null))

static func _make_mini_chip(text: String, style: StyleBoxFlat, ink: Color, font: Font, icon_tex: Texture2D) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.custom_minimum_size = Vector2(24, 22)
	var sb: StyleBoxFlat = style.duplicate()
	sb.content_margin_left = 5
	sb.content_margin_right = 5
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	sb.set_corner_radius_all(8)
	sb.shadow_size = 1
	sb.shadow_offset = Vector2(0, 1)
	pc.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 3)
	pc.add_child(hb)

	if icon_tex != null:
		var tr := TextureRect.new()
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.texture = icon_tex
		tr.custom_minimum_size = Vector2(13, 13)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.modulate = ink
		hb.add_child(tr)

	if not text.is_empty():
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.text = text
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", ink)
		l.add_theme_constant_override("outline_size", 0)
		l.add_theme_font_size_override("font_size", 13)
		if font:
			l.add_theme_font_override("font", font)
		hb.add_child(l)
	return pc

func cat_toggle():
	if cat != null and cat.has_method("shop_toggle_alive"):
		cat.shop_toggle_alive()
		if $CatInHouse != null:
			$CatInHouse.refresh_display()
		_sync_hosted_cat_visuals()
		_refresh_top_stat_bar()

func _ensure_chalkboard_chrome() -> void:
	if is_instance_valid(_portrait_frame):
		return

	var font = UIStyle.get_font()

	# Warm parchment inner portrait panel sitting behind CatInHouse + NameLabel + RoleBadge
	_portrait_frame = Panel.new()
	_portrait_frame.name = "PortraitFrame"
	_portrait_frame.position = Vector2(6, 6)
	_portrait_frame.size = Vector2(228, 174)
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_portrait_frame)
	move_child(_portrait_frame, 0)

	# Full-portrait hit area eliminates the 36px name dead zone!
	if has_node("CatInHouse"):
		$CatInHouse.offset_left = 6.0
		$CatInHouse.offset_top = 6.0
		$CatInHouse.offset_right = 234.0
		$CatInHouse.offset_bottom = 180.0
		if not $CatInHouse.mouse_entered.is_connected(_on_card_hover_enter):
			$CatInHouse.mouse_entered.connect(_on_card_hover_enter)
		if not $CatInHouse.mouse_exited.is_connected(_on_card_hover_exit):
			$CatInHouse.mouse_exited.connect(_on_card_hover_exit)

	# Dedicated Top Stat Rail (0px collision with centered sprite!)
	_top_stat_bar = HBoxContainer.new()
	_top_stat_bar.name = "TopStatBar"
	_top_stat_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_stat_bar.position = Vector2(11, 10)
	_top_stat_bar.size = Vector2(218, 24)
	_top_stat_bar.add_theme_constant_override("separation", 4)
	add_child(_top_stat_bar)

	_left_stats = HBoxContainer.new()
	_left_stats.name = "LeftStats"
	_left_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_stats.add_theme_constant_override("separation", 4)
	_top_stat_bar.add_child(_left_stats)

	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_stat_bar.add_child(spacer)

	_right_stats = HBoxContainer.new()
	_right_stats.name = "RightStats"
	_right_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_stats.add_theme_constant_override("separation", 4)
	_top_stat_bar.add_child(_right_stats)

	# Single-line auto-fitted NameLabel (never overflows onto BuyButton!)
	$NameLabel.offset_left = 10.0
	$NameLabel.offset_top = 126.0
	$NameLabel.offset_right = 230.0
	$NameLabel.offset_bottom = 150.0
	$NameLabel.autowrap_mode = TextServer.AUTOWRAP_OFF
	$NameLabel.clip_text = true
	$NameLabel.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	$NameLabel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 1-Line semantic Role / Ability Micro-Tag beneath NameLabel
	_role_center = CenterContainer.new()
	_role_center.name = "RoleBadge"
	_role_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_role_center.position = Vector2(10, 152)
	_role_center.size = Vector2(220, 23)
	add_child(_role_center)

	_role_pill = PanelContainer.new()
	_role_pill.name = "RolePill"
	_role_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_role_center.add_child(_role_pill)

	var role_hb := HBoxContainer.new()
	role_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	role_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	role_hb.add_theme_constant_override("separation", 4)
	_role_pill.add_child(role_hb)

	_role_icon = TextureRect.new()
	_role_icon.name = "RoleIcon"
	_role_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_role_icon.custom_minimum_size = Vector2(12, 12)
	_role_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_role_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_role_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_role_icon.visible = false
	role_hb.add_child(_role_icon)

	_role_label = Label.new()
	_role_label.name = "RoleLabel"
	_role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_role_label.add_theme_constant_override("outline_size", 0)
	_role_label.add_theme_font_size_override("font_size", 12)
	if font:
		_role_label.add_theme_font_override("font", font)
	role_hb.add_child(_role_label)

	# Keep BuyButton aligned cleanly at bottom
	$BuyButton.offset_left = 6.0
	$BuyButton.offset_top = 184.0
	$BuyButton.offset_right = 164.0
	$BuyButton.offset_bottom = 242.0
	$BuyButton.tooltip_text = ""
	if not $BuyButton.mouse_entered.is_connected(_on_card_hover_enter):
		$BuyButton.mouse_entered.connect(_on_card_hover_enter)
	if not $BuyButton.mouse_exited.is_connected(_on_card_hover_exit):
		$BuyButton.mouse_exited.connect(_on_card_hover_exit)

	# Side stock box right beside BuyButton ("3 left" + "1 owned" / Star "2 / Owned")
	_stock_badge = PanelContainer.new()
	_stock_badge.name = "StockBadge"
	_stock_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stock_badge.anchor_left = 0.0
	_stock_badge.anchor_top = 0.0
	_stock_badge.anchor_right = 0.0
	_stock_badge.anchor_bottom = 0.0
	_stock_badge.offset_left = 170.0
	_stock_badge.offset_top = 184.0
	_stock_badge.offset_right = 234.0
	_stock_badge.offset_bottom = 242.0
	add_child(_stock_badge)

	var stock_vbox := VBoxContainer.new()
	stock_vbox.name = "VBox"
	stock_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stock_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	stock_vbox.add_theme_constant_override("separation", 0)
	_stock_badge.add_child(stock_vbox)

	_stock_label = Label.new()
	_stock_label.name = "StockLabel"
	_stock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stock_label.add_theme_font_size_override("font_size", 15)
	if font:
		_stock_label.add_theme_font_override("font", font)
	stock_vbox.add_child(_stock_label)

	_stock_sub_label = Label.new()
	_stock_sub_label.name = "StockSubLabel"
	_stock_sub_label.text = "Owned"
	_stock_sub_label.visible = false
	_stock_sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stock_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stock_sub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stock_sub_label.add_theme_font_size_override("font_size", 10)
	if font:
		_stock_sub_label.add_theme_font_override("font", font)
	stock_vbox.add_child(_stock_sub_label)

	# Sparkle overlay for affordable Star Cats
	_star_sparkles = UIStyle.create_challenge_sparkle_overlay()
	_star_sparkles.name = "StarSparkles"
	_star_sparkles.visible = false
	_star_sparkles.z_index = 20
	_portrait_frame.add_child(_star_sparkles)

	# Keep legacy BuyButton/CatRemaining & LeftLabel hidden for compatibility
	$BuyButton/CatRemaining.visible = false
	$BuyButton/LeftLabel.visible = false
	$BuyButton/CatRemaining.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$BuyButton/LeftLabel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# BuyButton ActionRow ("5 Pop" / "★ 40 Pop" / Preview "✓ 5 Pop")
	_action_row = MarginContainer.new()
	_action_row.name = "ActionRow"
	_action_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	_action_row.add_theme_constant_override("margin_left", 6)
	_action_row.add_theme_constant_override("margin_right", 6)
	_action_row.add_theme_constant_override("margin_top", 2)
	_action_row.add_theme_constant_override("margin_bottom", 4)
	$BuyButton.add_child(_action_row)

	var center := CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_row.add_child(center)

	var hbox := HBoxContainer.new()
	hbox.name = "HBox"
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 4)
	center.add_child(hbox)

	_preview_check_pill = PanelContainer.new()
	_preview_check_pill.name = "PreviewCheck"
	_preview_check_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_check_pill.visible = false
	_preview_check_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_preview_check_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.BTN_GREEN, UIStyle.BTN_GREEN_BORDER, 9, 1, 0, 4, 1))
	hbox.add_child(_preview_check_pill)

	_preview_check_label = Label.new()
	_preview_check_label.text = "✓"
	_preview_check_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_check_label.add_theme_color_override("font_color", Color.WHITE)
	_preview_check_label.add_theme_font_size_override("font_size", 12)
	if font:
		_preview_check_label.add_theme_font_override("font", font)
	_preview_check_pill.add_child(_preview_check_label)

	_star_prefix_label = Label.new()
	_star_prefix_label.name = "StarPrefix"
	_star_prefix_label.text = "★"
	_star_prefix_label.visible = false
	_star_prefix_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_star_prefix_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_star_prefix_label.add_theme_color_override("font_color", UIStyle.BTN_AMBER_INK)
	_star_prefix_label.add_theme_font_size_override("font_size", 18)
	if font:
		_star_prefix_label.add_theme_font_override("font", font)
	hbox.add_child(_star_prefix_label)

	_price_label = Label.new()
	_price_label.name = "PriceLabel"
	_price_label.text = "0"
	_price_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_price_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_price_label.add_theme_color_override("font_color", UIStyle.BTN_AMBER_INK)
	_price_label.add_theme_font_size_override("font_size", 26)
	if font:
		_price_label.add_theme_font_override("font", font)
	hbox.add_child(_price_label)

	_unit_label = Label.new()
	_unit_label.name = "UnitLabel"
	_unit_label.text = "Pop"
	_unit_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_unit_label.size_flags_vertical = Control.SIZE_SHRINK_END
	_unit_label.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_unit_label.add_theme_font_size_override("font_size", 15)
	if font:
		_unit_label.add_theme_font_override("font", font)
	hbox.add_child(_unit_label)

	# Quiet recessed locked row (padlock + dimmed "9 Pop") when unaffordable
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
	lock_box.add_theme_constant_override("separation", 5)
	_locked_row.add_child(lock_box)

	_padlock_icon = TextureRect.new()
	_padlock_icon.name = "PadlockIcon"
	_padlock_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_padlock_icon.texture = UIStyle.create_padlock_icon(24)
	_padlock_icon.custom_minimum_size = Vector2(16, 16)
	_padlock_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_padlock_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_padlock_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_padlock_icon.modulate = UIStyle.BTN_DISABLED_DARK_INK
	lock_box.add_child(_padlock_icon)

	_locked_price_label = Label.new()
	_locked_price_label.name = "LockedPriceLabel"
	_locked_price_label.text = "0"
	_locked_price_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_locked_price_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_locked_price_label.add_theme_color_override("font_color", UIStyle.BTN_DISABLED_DARK_INK)
	_locked_price_label.add_theme_font_size_override("font_size", 20)
	if font:
		_locked_price_label.add_theme_font_override("font", font)
	lock_box.add_child(_locked_price_label)

	_locked_unit_label = Label.new()
	_locked_unit_label.name = "LockedUnitLabel"
	_locked_unit_label.text = "Pop"
	_locked_unit_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_locked_unit_label.size_flags_vertical = Control.SIZE_SHRINK_END
	_locked_unit_label.add_theme_color_override("font_color", UIStyle.BTN_SOLDOUT_INK)
	_locked_unit_label.add_theme_font_size_override("font_size", 13)
	if font:
		_locked_unit_label.add_theme_font_override("font", font)
	lock_box.add_child(_locked_unit_label)

	# Single clean SoldOut diagonal portrait ribbon
	$SoldOut.color = Color(0, 0, 0, 0)
	$SoldOut.offset_left = 18.0
	$SoldOut.offset_top = 62.0
	$SoldOut.offset_right = 222.0
	$SoldOut.offset_bottom = 100.0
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

	# Ensure NameLabel & TopStatBar & RoleBadge render cleanly above CatInHouse
	move_child(_top_stat_bar, get_child_count() - 1)
	move_child($NameLabel, get_child_count() - 1)
	move_child(_role_center, get_child_count() - 1)
	move_child($SoldOut, get_child_count() - 1)

func _on_card_hover_enter() -> void:
	_card_hovered = true
	_update_visual_state()

func _on_card_hover_exit() -> void:
	_card_hovered = false
	_update_visual_state()

func _sync_hosted_cat_visuals() -> void:
	var cih = get_node_or_null("CatInHouse")
	if cih == null:
		return

	# Hide CatInHouse's legacy left-side pills/orbs/noise/star (rendered cleanly in TopStatBar instead!)
	for child_name in ["PopPill", "CashPill", "PopularityLabel", "CashLabel", "AbilityBadge", "AbilityIcon", "NoiseBadge", "NoiseIcon", "NoiseIcon2", "NoiseCountLabel", "StarIcon", "CatLabel"]:
		var n = cih.get_node_or_null(child_name)
		if n != null:
			n.visible = false

	# Center & cleanly fit AnimatedSprite inside PortraitFrame (cx=120 in 240px card)
	var sp = cih.get_node_or_null("AnimatedSprite")
	if sp != null and sp is Node2D:
		if not _hosted_scale_applied:
			_hosted_orig_scale = cih._base_sprite_scale if ("_base_sprite_scale" in cih) else sp.scale
			_hosted_scale_applied = true
		var scaled: Vector2 = _hosted_orig_scale * HOSTED_SPRITE_SCALE_MULT
		if "_base_sprite_pos" in cih:
			cih._base_sprite_pos = HOSTED_SPRITE_POS
		if "_base_sprite_scale" in cih:
			cih._base_sprite_scale = scaled
		sp.position = HOSTED_SPRITE_POS
		sp.scale = scaled
		if "_dbz_aura_back" in cih and is_instance_valid(cih._dbz_aura_back):
			cih._dbz_aura_back.position = HOSTED_SPRITE_POS
		if "_dbz_aura_front" in cih and is_instance_valid(cih._dbz_aura_front):
			cih._dbz_aura_front.position = HOSTED_SPRITE_POS

func _refresh_top_stat_bar() -> void:
	if not is_instance_valid(_left_stats) or not is_instance_valid(_right_stats):
		return
	build_stat_chips(cat, _left_stats, _right_stats, UIStyle.get_font(), true)

func _apply_card_style() -> void:
	_ensure_chalkboard_chrome()
	var font = UIStyle.get_font()
	$NameLabel.add_theme_constant_override("outline_size", 0)
	var nm_len: int = cat.name.length() if cat != null else 0
	var nm_sz: int = 18 if nm_len <= 13 else (16 if nm_len <= 16 else 14)
	$NameLabel.add_theme_font_size_override("font_size", nm_sz)
	if font:
		$NameLabel.add_theme_font_override("font", font)

	if cat != null and is_instance_valid(_role_pill):
		var role_info: Dictionary = get_role_badge_info(cat)
		_role_label.text = str(role_info.get("text", "Stats"))
		var ic: Texture2D = role_info.get("icon", null)
		if ic != null:
			_role_icon.texture = ic
			_role_icon.visible = true
		else:
			_role_icon.visible = false
		apply_role_pill_style(_role_pill, _role_label, _role_icon, str(role_info.get("kind", "vanilla")))

func _is_preview_affordable() -> bool:
	if cat == null:
		return true
	if projected_pop >= 0:
		return projected_pop >= cat.cost
	return _can_afford

func _update_visual_state() -> void:
	if cat == null or not is_instance_valid(_portrait_frame):
		return

	var is_star: bool = bool(cat.star)
	var is_sold_out: bool = num_available <= 0
	var preview_ok: bool = _is_preview_affordable()
	var is_active: bool = (not is_sold_out) and (preview_ok if preview_mode else _can_afford)
	# In Read-Only Shop Preview, keep non-sold-out portraits at full brightness (only the footer price badge indicates projected affordability)
	var portrait_bright: bool = (not is_sold_out) and (preview_mode or _can_afford)
	var show_hover_glow: bool = _card_hovered and (not is_sold_out) and (preview_mode or _can_afford)

	# 1. Outer Chalkboard Shelf card + inner Parchment portrait frame
	if is_sold_out:
		add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#251C18"), Color("#4A392F"), 14, 2, 0, 0, 0))
		_portrait_frame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#DDD0BE"), Color("#8C7865"), 10, 2, 0, 0, 0))
		$CatInHouse.modulate = Color(0.72, 0.70, 0.68, 0.44)
		$NameLabel.add_theme_color_override("font_color", Color("#7A6758"))
	elif is_star:
		if portrait_bright:
			var bd := Color("#FFE88A") if show_hover_glow else UIStyle.POP_COLOR
			var star_outer := UIStyle.make_panel_style(Color("#463214"), bd, 14, 3, 7 if show_hover_glow else 5, 0, 0)
			star_outer.shadow_color = Color(0.96, 0.77, 0.26, 0.42 if show_hover_glow else 0.30)
			add_theme_stylebox_override("panel", star_outer)
			_portrait_frame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFF3C2"), Color("#D4900A"), 10, 2, 0, 0, 0))
			$CatInHouse.modulate = Color.WHITE
			$NameLabel.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		else:
			var bd_l := Color("#B8913D") if show_hover_glow else Color("#8C6D2E")
			add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#362917"), bd_l, 14, 3, 0, 0, 0))
			_portrait_frame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#E9DDB8"), Color("#A88743"), 10, 2, 0, 0, 0))
			$CatInHouse.modulate = Color(0.88, 0.86, 0.82, 0.76)
			$NameLabel.add_theme_color_override("font_color", Color("#6B5842"))
	else:
		if portrait_bright:
			var bd_n := UIStyle.POP_COLOR if show_hover_glow else Color("#6E4B35")
			add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#332720"), bd_n, 14, 2, 6 if show_hover_glow else 4, 0, 0))
			_portrait_frame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, Color("#966B4B"), 10, 2, 0, 0, 0))
			$CatInHouse.modulate = Color.WHITE
			$NameLabel.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		else:
			var bd_nl := Color("#786050") if show_hover_glow else Color("#4D3B30")
			add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#271E19"), bd_nl, 14, 2, 0, 0, 0))
			_portrait_frame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#DDD0BE"), Color("#8C7865"), 10, 2, 0, 0, 0))
			$CatInHouse.modulate = Color(0.88, 0.86, 0.82, 0.74)
			$NameLabel.add_theme_color_override("font_color", Color("#655243"))

	_star_sparkles.visible = is_star and portrait_bright

	# 2. Side StockBadge ("3 left" + "1 owned" when owned > 0; Star Cats: "2 / Owned")
	if is_sold_out:
		_stock_badge.visible = false
		$BuyButton.offset_right = 234.0
	else:
		_stock_badge.visible = true
		$BuyButton.offset_right = 164.0
		if is_star:
			_stock_label.text = str(num_owned)
			_stock_label.add_theme_font_size_override("font_size", 19)
			_stock_sub_label.text = "Owned"
			_stock_sub_label.visible = true
			var sb_bg := Color("#3D2B10") if is_active else Color("#2B2012")
			var sb_bd := Color("#C4911F") if is_active else Color("#6B5326")
			var sb_txt := Color("#FFE47A") if is_active else Color("#B8A070")
			var sb_sub := Color("#E8CD6B") if is_active else Color("#9E895E")
			_stock_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(sb_bg, sb_bd, 10, 2, 0, 4, 2))
			_stock_label.add_theme_color_override("font_color", sb_txt)
			_stock_sub_label.add_theme_color_override("font_color", sb_sub)
		else:
			_stock_label.text = "%d left" % num_available
			_stock_label.add_theme_font_size_override("font_size", 14 if num_owned > 0 else 15)
			_stock_sub_label.text = "%d owned" % num_owned
			_stock_sub_label.visible = num_owned > 0
			var is_last := num_available == 1
			var sb_bg: Color
			var sb_bd: Color
			var sb_txt: Color
			var sb_sub: Color
			if is_last:
				sb_bg = Color("#4F1B17") if is_active else Color("#361816")
				sb_bd = Color("#E06B5E") if is_active else Color("#7D3C35")
				sb_txt = Color("#FFD9C0") if is_active else Color("#C79990")
				sb_sub = Color("#F5B8AA") if is_active else Color("#A8847D")
			else:
				sb_bg = Color("#241A14") if is_active else Color("#1D1612")
				sb_bd = Color("#6E4B35") if is_active else Color("#46362C")
				sb_txt = UIStyle.CREAM_BG if is_active else Color("#A69282")
				sb_sub = Color("#D4C3B0") if is_active else Color("#8C7A6C")
			_stock_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(sb_bg, sb_bd, 10, 2, 0, 3, 2))
			_stock_label.add_theme_color_override("font_color", sb_txt)
			_stock_sub_label.add_theme_color_override("font_color", sb_sub)

	# 3. Footer BuyButton / Preview Price Tag / Sold Out (retaining original price!)
	$BuyButton.tooltip_text = ""
	if is_sold_out:
		UIStyle.style_shop_action_button($BuyButton, "sold_out", 11, 15)
		var owned_disp: int = maxi(num_owned, MAX_NORMAL_STOCK)
		$BuyButton.text = "Owned %d/%d · %d Pop" % [owned_disp, MAX_NORMAL_STOCK, cat.cost]
		$BuyButton.disabled = true
		$BuyButton.mouse_default_cursor_shape = Control.CURSOR_ARROW if preview_mode else Control.CURSOR_FORBIDDEN
		_action_row.visible = false
		_locked_row.visible = false
		$SoldOut.visible = true
	elif preview_mode:
		$SoldOut.visible = false
		$BuyButton.text = ""
		$BuyButton.disabled = false
		$BuyButton.focus_mode = Control.FOCUS_NONE
		$BuyButton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_star_prefix_label.visible = is_star
		_price_label.text = str(cat.cost)
		_price_label.add_theme_font_size_override("font_size", 21 if is_star else 22)
		_locked_price_label.text = str(cat.cost)

		# Flat non-beveled read-only Price Tag reflecting projected budget!
		if preview_ok:
			var flat_ok := UIStyle.make_panel_style(Color("#1D3626"), UIStyle.CASH_COLOR, 11, 2, 0, 8, 4)
			var flat_ok_hv := UIStyle.make_panel_style(Color("#244530"), Color("#6EE7A8"), 11, 2, 0, 8, 4)
			$BuyButton.add_theme_stylebox_override("normal", flat_ok)
			$BuyButton.add_theme_stylebox_override("hover", flat_ok_hv)
			$BuyButton.add_theme_stylebox_override("pressed", flat_ok_hv)
			$BuyButton.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			_preview_check_pill.visible = true
			_star_prefix_label.add_theme_color_override("font_color", UIStyle.POP_COLOR)
			_price_label.add_theme_color_override("font_color", Color("#E7FFF0"))
			_unit_label.add_theme_color_override("font_color", Color("#B9EBC9"))
			_action_row.visible = true
			_locked_row.visible = false
		else:
			var flat_lock := UIStyle.make_panel_style(Color("#1E1714"), Color("#4D3C32"), 11, 2, 0, 8, 4)
			var flat_lock_hv := UIStyle.make_panel_style(Color("#271F1B"), Color("#6E5648"), 11, 2, 0, 8, 4)
			$BuyButton.add_theme_stylebox_override("normal", flat_lock)
			$BuyButton.add_theme_stylebox_override("hover", flat_lock_hv)
			$BuyButton.add_theme_stylebox_override("pressed", flat_lock_hv)
			$BuyButton.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			_preview_check_pill.visible = false
			_action_row.visible = false
			_locked_row.visible = true
	else:
		$SoldOut.visible = false
		UIStyle.style_shop_action_button($BuyButton, "star" if is_star else "cat", 11)
		$BuyButton.text = ""
		_preview_check_pill.visible = false
		_star_prefix_label.visible = is_star
		_star_prefix_label.add_theme_color_override("font_color", UIStyle.BTN_AMBER_INK)
		_price_label.add_theme_color_override("font_color", UIStyle.BTN_AMBER_INK)
		_unit_label.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		_price_label.text = str(cat.cost)
		_price_label.add_theme_font_size_override("font_size", 24 if is_star else 26)
		_locked_price_label.text = str(cat.cost)

		if _can_afford:
			$BuyButton.disabled = false
			$BuyButton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			_action_row.visible = true
			_locked_row.visible = false
		else:
			$BuyButton.disabled = true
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
	_sync_hosted_cat_visuals()
	_refresh_top_stat_bar()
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
	if preview_mode:
		if has_node("CatInHouse"):
			$CatInHouse.toggle_tap_tooltip()
		return
	if num_available <= 0:
		return
	emit_signal("buy_cat", cat)
	num_owned += 1
	if not cat.star:
		num_available -= 1
	refresh_display()

func set_can_afford(affordable: bool) -> void:
	if affordable:
		enable()
	else:
		disable()

func set_projected_pop(pop: int) -> void:
	projected_pop = pop
	if is_node_ready():
		_update_visual_state()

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
