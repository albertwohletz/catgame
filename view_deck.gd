extends Node2D

const UIStyle = preload("res://ui_style.gd")
const CatInHouseScript = preload("res://cat_in_house.gd")

@export var cat_in_house: PackedScene
var sprites : Array[Node] = []
var _toggle_timers : Array[Timer] = []
var _is_pick_mode : bool = false
signal picked_cat(cat)

func _ready() -> void:
	_apply_theme()

func _apply_theme() -> void:
	$HeaderPanel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 20, 4, 8, 16, 10))
	$HeaderPanel/TitleLabel.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	$HeaderPanel/TitleLabel.add_theme_font_size_override("font_size", 38)
	$HeaderPanel/SubtitleLabel.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	$HeaderPanel/SubtitleLabel.add_theme_font_size_override("font_size", 22)

	$DeckCard.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 4, 10, 0, 0))
	$DeckCard/EmptyLabel.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	$DeckCard/EmptyLabel.add_theme_font_size_override("font_size", 32)
	UIStyle.style_button($Exit, "cream", 40, 22)

func _cat_group_key(c: Cat) -> String:
	return "%s|%d|%d|%d|%s|%d|%s|%s" % [
		c.name,
		c.popularity,
		c.cash,
		c.trouble,
		str(c.star),
		int(c.ability_type),
		str(c.ability_used),
		str(c.silenced),
	]

func _sort_deck_groups(a: Dictionary, b: Dictionary) -> bool:
	var ca: Cat = a["cat"]
	var cb: Cat = b["cat"]
	if ca.star != cb.star:
		return ca.star
	var a_act = ca.has_active_ability()
	var b_act = cb.has_active_ability()
	if a_act != b_act:
		return a_act
	if ca.cost != cb.cost:
		return ca.cost < cb.cost
	if ca.name != cb.name:
		return ca.name < cb.name
	return ca.popularity > cb.popularity

func draw_cats(cats : Array[Cat], pick_cat: bool, title_override: String = "") -> void:
	_clear_entries()
	_is_pick_mode = pick_cat

	var total_count = cats.size()
	if not title_override.is_empty():
		$HeaderPanel/TitleLabel.text = title_override
	elif pick_cat:
		$HeaderPanel/TitleLabel.text = "Pick a Cat to Fetch (%d)" % total_count
	else:
		$HeaderPanel/TitleLabel.text = "Cats Outside (%d)" % total_count

	$HeaderPanel/SubtitleLabel.text = "Tap any cat to invite it in · Hold for abilities" if pick_cat else "Sorted: ★ Star → Active → Cost  ·  Tap or hover any cat for abilities"
	$Exit.text = "Cancel Fetch" if pick_cat else "← Back"

	var grid: GridContainer = $DeckCard/DeckScroll/DeckMargin/DeckGrid
	$DeckCard/DeckScroll.scroll_vertical = 0

	if cats.is_empty():
		$DeckCard/EmptyLabel.visible = true
		return
	$DeckCard/EmptyLabel.visible = false

	# Group identical copies with ×N count badges while keeping buffed/distinct variants separate
	var grouped: Dictionary = {}
	var groups: Array[Dictionary] = []
	for c in cats:
		if c == null:
			continue
		var k = _cat_group_key(c)
		if grouped.has(k):
			grouped[k]["count"] += 1
		else:
			var entry = {"cat": c, "count": 1}
			grouped[k] = entry
			groups.append(entry)
	groups.sort_custom(_sort_deck_groups)

	for entry in groups:
		var cat: Cat = entry["cat"]
		var count: int = entry["count"]

		var slot = Panel.new()
		slot.custom_minimum_size = Vector2(204, 198)
		slot.mouse_filter = Control.MOUSE_FILTER_PASS
		var border_col = Color("#D4A024") if cat.star else Color(0.48, 0.29, 0.16, 0.42)
		var border_w = 3 if cat.star else 2
		slot.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, border_col, 14, border_w, 2, 0, 0))
		grid.add_child(slot)

		var cat_in_house_instance = cat_in_house.instantiate()
		sprites.append(cat_in_house_instance)
		cat_in_house_instance.cat = cat
		cat_in_house_instance.show_name = true
		cat_in_house_instance.mouse_filter = Control.MOUSE_FILTER_PASS
		cat_in_house_instance.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if pick_cat:
			cat_in_house_instance.click_action_enabled = true
			cat_in_house_instance.connect("click_cat", _on_click_cat)
		cat_in_house_instance.position = Vector2(20, 8)
		slot.add_child(cat_in_house_instance)

		var name_lbl = cat_in_house_instance.get_node_or_null("CatLabel")
		if name_lbl is Label:
			name_lbl.position = Vector2(-12, 134)
			name_lbl.size = Vector2(188, 50)
			name_lbl.add_theme_color_override("font_color", UIStyle.INK_DARK)
			name_lbl.add_theme_font_size_override("font_size", 19)

		if count > 1:
			var badge = Panel.new()
			badge.name = "CountBadge"
			badge.z_index = 1001
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.position = Vector2(106, 84)
			badge.size = Vector2(92, 56)
			badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.WOOD_DARK, UIStyle.CREAM_BG, 14, 3, 4, 0, 0))
			slot.add_child(badge)

			var badge_lbl = Label.new()
			badge_lbl.text = "×%d" % count
			badge_lbl.size = Vector2(92, 56)
			badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge_lbl.add_theme_color_override("font_color", UIStyle.CREAM_BG)
			badge_lbl.add_theme_font_size_override("font_size", 34)
			var ui_font = UIStyle.get_font()
			if ui_font:
				badge_lbl.add_theme_font_override("font", ui_font)
			badge.add_child(badge_lbl)

		if cat.is_quantum():
			var toggle_timer = Timer.new()
			toggle_timer.wait_time = 1.0
			toggle_timer.timeout.connect(func():
				cat.shop_toggle_alive()
				if is_instance_valid(cat_in_house_instance):
					cat_in_house_instance.refresh_display()
			)
			add_child(toggle_timer)
			toggle_timer.start()
			_toggle_timers.append(toggle_timer)

func _clear_entries() -> void:
	for timer in _toggle_timers:
		if is_instance_valid(timer):
			timer.stop()
			timer.queue_free()
	_toggle_timers.clear()
	var grid = get_node_or_null("DeckCard/DeckScroll/DeckMargin/DeckGrid")
	if grid != null:
		for child in grid.get_children():
			child.queue_free()
	for sprite in sprites:
		if is_instance_valid(sprite):
			sprite.queue_free()
	sprites = []

func clean_up() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	self.hide()
	_clear_entries()

func _on_click_cat(cat: Cat, _cat_object) -> void:
	clean_up()
	emit_signal("picked_cat", cat)

func _on_exit_pressed() -> void:
	clean_up()
	emit_signal("picked_cat", null)
