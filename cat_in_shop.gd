extends Panel

const UIStyle = preload("res://ui_style.gd")
const PeekIconTexture = preload("res://sprites/icons/peek.png")
const KickIconTexture = preload("res://sprites/icons/kick.png")
const FishIconTexture = preload("res://sprites/icons/fishing-pole.png")
const MuteIconTexture = preload("res://sprites/icons/mute.png")
const SwapIconTexture = preload("res://sprites/icons/swap.png")
const CameraIconTexture = preload("res://sprites/icons/photo-camera.png")
const BugNetIconTexture = preload("res://sprites/icons/bug-net.png")
const UpgradeIconTexture = preload("res://sprites/icons/upgrade.png")
const DiceIconTexture = preload("res://sprites/icons/dice.png")
const CoffeeIconTexture = preload("res://sprites/icons/coffee-cup.png")
const TeleportIconTexture = preload("res://sprites/icons/transportation-rings.png")
const ExtraCatIconTexture = preload("res://sprites/icons/cat.png")
const ExtraTwoIconTexture = preload("res://sprites/icons/meow_couple.png")

const MAX_NORMAL_STOCK: int = 4
const SHOP_HOSTED_LAYOUT := {
	"pill_left_x": 8.0,
	"pop_y": 44.0,
	"cash_y": 80.0,
	"top_badge_cy": 24.0,
	"star_pos": Vector2(202.0, 24.0),
	"star_scale": 0.62,
	"sprite_pos_pills": Vector2(142.0, 65.0),
	"sprite_pos_center": Vector2(114.0, 65.0),
	"sprite_scale_pills": 0.78,
	"sprite_scale_center": 0.80,
}

@export var cat: Cat:
	set(value):
		cat = value
		var cat_node = get_node_or_null("CatInHouse")
		if cat_node != null:
			if cat_node.has_meta("_hosted_orig_scale"):
				cat_node.remove_meta("_hosted_orig_scale")
			cat_node.cat = cat
			cat_node.show_name = false
			if cat_node.is_node_ready():
				cat_node.update_ability_icon()
				cat_node.refresh_display()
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

var _portrait_frame: Panel = null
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
			Cat.AbilityType.FETCH:
				return {"text": "★ Star · Fetch", "kind": "star", "icon": FishIconTexture}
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
				return {"text": "★ 4 to Win", "kind": "star", "icon": null}

	if c.is_dbz_cat():
		return {"text": "Passive · PowerUp", "kind": "passive", "icon": null}

	match c.ability_type:
		Cat.AbilityType.PEEK:
			return {"text": "Active · Peek", "kind": "active", "icon": PeekIconTexture}
		Cat.AbilityType.BOOT:
			return {"text": "Active · Boot", "kind": "active", "icon": KickIconTexture}
		Cat.AbilityType.BOOT_RANDOM_ADJACENT:
			return {"text": "Repeat · Adj Boot", "kind": "active", "icon": KickIconTexture}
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
		Cat.AbilityType.VAMPIRE_BITE:
			return {"text": "Active · Bite", "kind": "active", "icon": UpgradeIconTexture}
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
		Cat.AbilityType.GAMBLE:
			return {"text": "Active · Gamble", "kind": "active", "icon": DiceIconTexture}
		Cat.AbilityType.GAMBLE_2D6:
			return {"text": "Active · 2d6", "kind": "active", "icon": DiceIconTexture}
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
	pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(bg, bd, 10, 1, 0, 6, 1))
	lbl.add_theme_color_override("font_color", ink)
	if is_instance_valid(icon_rect):
		icon_rect.modulate = ink

static func layout_hosted_cat_with_side_pills(cih: Node, cfg: Dictionary) -> void:
	if cih == null:
		return
	cih.show_name = false
	var cat_lbl = cih.get_node_or_null("CatLabel")
	if cat_lbl != null:
		cat_lbl.visible = false

	var left_x: float = float(cfg.get("pill_left_x", 8.0))
	var pop_y: float = float(cfg.get("pop_y", 44.0))
	var cash_y: float = float(cfg.get("cash_y", 80.0))
	var top_cy: float = float(cfg.get("top_badge_cy", 24.0))
	var pill_w: float = 58.0
	var pill_cx: float = left_x + pill_w * 0.5

	var pop_pill = cih.get_node_or_null("PopPill")
	var pop_lbl = cih.get_node_or_null("PopularityLabel")
	var cash_pill = cih.get_node_or_null("CashPill")
	var cash_lbl = cih.get_node_or_null("CashLabel")
	var ability_badge = cih.get_node_or_null("AbilityBadge")
	var ability_icon = cih.get_node_or_null("AbilityIcon")
	var noise_badge = cih.get_node_or_null("NoiseBadge")
	var noise_icon = cih.get_node_or_null("NoiseIcon")
	var noise_icon2 = cih.get_node_or_null("NoiseIcon2")
	var noise_cnt = cih.get_node_or_null("NoiseCountLabel")
	var star_icon = cih.get_node_or_null("StarIcon")

	if pop_pill != null:
		pop_pill.position = Vector2(left_x, pop_y)
		pop_pill.size = Vector2(pill_w, 32.0)
	if pop_lbl != null:
		pop_lbl.position = Vector2(left_x, pop_y)
		pop_lbl.size = Vector2(pill_w, 32.0)
	if cash_pill != null:
		cash_pill.position = Vector2(left_x, cash_y)
		cash_pill.size = Vector2(pill_w, 32.0)
	if cash_lbl != null:
		cash_lbl.position = Vector2(left_x, cash_y)
		cash_lbl.size = Vector2(pill_w, 32.0)

	var ab_vis: bool = (ability_badge != null and ability_badge.visible) or (ability_icon != null and ability_icon.visible)
	var ns_vis: bool = noise_badge != null and noise_badge.visible
	var has_ns_cnt: bool = ns_vis and noise_cnt != null and noise_cnt.visible and not str(noise_cnt.text).is_empty()

	if ab_vis and ns_vis:
		if ability_badge != null:
			ability_badge.position = Vector2(left_x - 2.0, top_cy - 18.0)
			ability_badge.size = Vector2(36.0, 36.0)
		if ability_icon != null:
			ability_icon.position = Vector2(left_x + 16.0, top_cy)
		var ns_left: float = left_x + 36.0
		if has_ns_cnt:
			var cap_w: float = 68.0 if str(noise_cnt.text).length() >= 2 else 60.0
			noise_badge.position = Vector2(ns_left, top_cy - 16.0)
			noise_badge.size = Vector2(cap_w, 32.0)
			if noise_icon != null:
				noise_icon.position = Vector2(ns_left + 15.0, top_cy)
			noise_cnt.position = Vector2(ns_left + 25.0, top_cy - 14.0)
			noise_cnt.size = Vector2(cap_w - 29.0, 28.0)
		else:
			noise_badge.position = Vector2(ns_left, top_cy - 16.0)
			noise_badge.size = Vector2(32.0, 32.0)
			if noise_icon != null:
				noise_icon.position = Vector2(ns_left + 16.0, top_cy)
			if noise_icon2 != null:
				noise_icon2.position = Vector2(ns_left + 16.0, top_cy)
	elif ab_vis:
		if ability_badge != null:
			ability_badge.position = Vector2(pill_cx - 18.0, top_cy - 18.0)
			ability_badge.size = Vector2(36.0, 36.0)
		if ability_icon != null:
			ability_icon.position = Vector2(pill_cx, top_cy)
	elif ns_vis:
		if has_ns_cnt:
			var cap_w: float = 68.0 if str(noise_cnt.text).length() >= 2 else 60.0
			noise_badge.position = Vector2(left_x, top_cy - 16.0)
			noise_badge.size = Vector2(cap_w, 32.0)
			if noise_icon != null:
				noise_icon.position = Vector2(left_x + 15.0, top_cy)
			noise_cnt.position = Vector2(left_x + 25.0, top_cy - 14.0)
			noise_cnt.size = Vector2(cap_w - 29.0, 28.0)
		else:
			noise_badge.position = Vector2(pill_cx - 16.0, top_cy - 16.0)
			noise_badge.size = Vector2(32.0, 32.0)
			if noise_icon != null:
				noise_icon.position = Vector2(pill_cx, top_cy)
			if noise_icon2 != null:
				noise_icon2.position = Vector2(pill_cx, top_cy)

	if star_icon != null:
		var star_pos: Vector2 = cfg.get("star_pos", Vector2(202.0, 24.0))
		var star_sc: float = float(cfg.get("star_scale", 0.62))
		star_icon.scale = Vector2(star_sc, star_sc)
		var base_changed: bool = ("_star_base_pos" in cih) and (cih._star_base_pos != star_pos)
		if "_star_base_pos" in cih:
			cih._star_base_pos = star_pos
		if base_changed:
			if "_star_bounce_tween" in cih and cih._star_bounce_tween != null and cih._star_bounce_tween.is_valid():
				cih._star_bounce_tween.kill()
				cih._star_bounce_tween = null
			star_icon.position = star_pos
			if cih.has_method("_sync_star_icon"):
				cih._sync_star_icon()

	var has_left: bool = ab_vis or ns_vis or (pop_pill != null and pop_pill.visible) or (cash_pill != null and cash_pill.visible)
	if not has_left and "cat" in cih and cih.cat != null and cih.cat.is_quantum():
		has_left = true

	var target_pos: Vector2 = cfg.get("sprite_pos_pills", Vector2(142.0, 65.0)) if has_left else cfg.get("sprite_pos_center", Vector2(114.0, 65.0))
	var target_mult: float = float(cfg.get("sprite_scale_pills", 0.78)) if has_left else float(cfg.get("sprite_scale_center", 0.80))

	var sp = cih.get_node_or_null("AnimatedSprite")
	if sp != null and sp is Node2D:
		if not cih.has_meta("_hosted_orig_scale"):
			var orig_s: Vector2 = cih._base_sprite_scale if ("_base_sprite_scale" in cih) else sp.scale
			cih.set_meta("_hosted_orig_scale", orig_s)
		var base_orig: Vector2 = cih.get_meta("_hosted_orig_scale")
		var scaled: Vector2 = base_orig * target_mult
		if "_base_sprite_pos" in cih:
			cih._base_sprite_pos = target_pos
		if "_base_sprite_scale" in cih:
			cih._base_sprite_scale = scaled
		sp.position = target_pos
		sp.scale = scaled
		if "_dbz_aura_back" in cih and is_instance_valid(cih._dbz_aura_back):
			cih._dbz_aura_back.position = target_pos
		if "_dbz_aura_front" in cih and is_instance_valid(cih._dbz_aura_front):
			cih._dbz_aura_front.position = target_pos

func cat_toggle():
	if cat != null and cat.has_method("shop_toggle_alive"):
		cat.shop_toggle_alive()
		if $CatInHouse != null:
			$CatInHouse.refresh_display()
		_sync_hosted_cat_visuals()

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
		$CatInHouse.show_name = false
		$CatInHouse.offset_left = 6.0
		$CatInHouse.offset_top = 6.0
		$CatInHouse.offset_right = 234.0
		$CatInHouse.offset_bottom = 180.0
		if not $CatInHouse.mouse_entered.is_connected(_on_card_hover_enter):
			$CatInHouse.mouse_entered.connect(_on_card_hover_enter)
		if not $CatInHouse.mouse_exited.is_connected(_on_card_hover_exit):
			$CatInHouse.mouse_exited.connect(_on_card_hover_exit)

	# Single-line auto-fitted NameLabel (never overflows onto BuyButton!)
	$NameLabel.z_index = 35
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
	_role_label.add_theme_font_size_override("font_size", 13)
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
	_stock_sub_label.add_theme_font_size_override("font_size", 11)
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

	# Quiet recessed unaffordable row (dimmed "9 Pop") when unaffordable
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

	# Single clean SoldOut diagonal portrait ribbon raised cleanly above left Pop/Cash pills
	$SoldOut.color = Color(0, 0, 0, 0)
	$SoldOut.offset_left = 72.0
	$SoldOut.offset_top = 44.0
	$SoldOut.offset_right = 228.0
	$SoldOut.offset_bottom = 80.0
	$SoldOut.pivot_offset = Vector2(78.0, 18.0)
	$SoldOut.rotation = -0.13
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

	$SoldOut/Label.offset_right = 156.0
	$SoldOut/Label.offset_bottom = 36.0
	$SoldOut/Label.add_theme_color_override("font_color", UIStyle.CREAM_BG)
	$SoldOut/Label.add_theme_color_override("font_outline_color", Color("#1C0A08"))
	$SoldOut/Label.add_theme_constant_override("outline_size", 4)
	$SoldOut/Label.add_theme_font_size_override("font_size", 19)

	# Ensure NameLabel & RoleBadge render cleanly above CatInHouse and below SoldOut
	_role_center.z_index = 35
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
	var cfg := SHOP_HOSTED_LAYOUT.duplicate()
	if cat != null and cat.star:
		# Keep full-size StarIcon top-right and gently nudge wide Star sprites clear of both left pills and StarIcon
		cfg["star_pos"] = Vector2(204.0, 22.0)
		cfg["star_scale"] = 0.60
		cfg["sprite_pos_pills"] = Vector2(136.0, 69.0)
		cfg["sprite_scale_pills"] = 0.72
	layout_hosted_cat_with_side_pills(cih, cfg)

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

	# 2. Side StockBadge ("3 left" + "1 owned" / Star Cats: "2 / Owned")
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
			_stock_sub_label.add_theme_font_size_override("font_size", 11)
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
			var show_owned_sub := num_owned > 0
			_stock_label.add_theme_font_size_override("font_size", 14 if show_owned_sub else 15)
			_stock_sub_label.text = "%d owned" % num_owned
			_stock_sub_label.add_theme_font_size_override("font_size", 11)
			_stock_sub_label.visible = show_owned_sub
			var is_last := num_available == 1
			var sb_bg: Color
			var sb_bd: Color
			var sb_txt: Color
			var sb_sub_txt: Color
			if is_last:
				sb_bg = Color("#4F1B17") if is_active else Color("#361816")
				sb_bd = Color("#E06B5E") if is_active else Color("#7D3C35")
				sb_txt = Color("#FFD9C0") if is_active else Color("#C79990")
				sb_sub_txt = Color("#F5B8A8") if is_active else Color("#B0837B")
			else:
				sb_bg = Color("#241A14") if is_active else Color("#1D1612")
				sb_bd = Color("#6E4B35") if is_active else Color("#46362C")
				sb_txt = UIStyle.CREAM_BG if is_active else Color("#A69282")
				sb_sub_txt = Color("#DEC8B0") if is_active else Color("#8F7C6E")
			_stock_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(sb_bg, sb_bd, 10, 2, 0, 3, 2))
			_stock_label.add_theme_color_override("font_color", sb_txt)
			_stock_sub_label.add_theme_color_override("font_color", sb_sub_txt)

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
			$BuyButton.add_theme_stylebox_override("hover_pressed", flat_ok_hv)
			$BuyButton.add_theme_stylebox_override("disabled", flat_ok)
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
			$BuyButton.add_theme_stylebox_override("hover_pressed", flat_lock_hv)
			$BuyButton.add_theme_stylebox_override("disabled", flat_lock)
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
		$CatInHouse.show_name = false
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
