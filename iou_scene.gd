extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")

signal countdown_finished

var _anim_t: float = 0.0
var _yikes_base_pos: Vector2 = Vector2(500, 524)
var _iou_base_pos: Vector2 = Vector2(1420, 524)

var _countdown_active: bool = false
var _countdown_paused: bool = false
var _countdown_hovered: bool = false
var _countdown_duration: float = 5.0
var _countdown_remaining: float = 5.0

var _top_tag_pill: PanelContainer = null
var _day_context_lbl: Label = null
var _ledger_row: HBoxContainer = null
var _left_card: PanelContainer = null
var _left_key_lbl: Label = null
var _left_val_rtl: RichTextLabel = null
var _left_chip_pill: PanelContainer = null
var _left_chip_lbl: Label = null
var _formula_pill: PanelContainer = null
var _formula_lbl: Label = null
var _right_card: PanelContainer = null
var _right_key_lbl: Label = null
var _right_val_rtl: RichTextLabel = null
var _right_chip_pill: PanelContainer = null
var _right_chip_lbl: Label = null
var _stamp_panel: PanelContainer = null
var _speaker_lbl: Label = null
var _progress_track: ColorRect = null
var _progress_fill: ColorRect = null
var _timer_lbl: Label = null
var _pause_btn: Button = null

func _ready() -> void:
	z_index = UIStyle.Z_OVERLAY
	_yikes_base_pos = $MeowYikes.position
	_iou_base_pos = $MeowIou.position
	_build_redesign_ui()
	_apply_theme()
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()

func _exit_tree() -> void:
	UIStyle.set_modal_active(self, false)

func _on_visibility_changed() -> void:
	UIStyle.set_modal_active(self, is_visible_in_tree())

func _process(delta: float) -> void:
	if not visible:
		return
	_anim_t += delta
	$MeowYikes.rotation = sin(_anim_t * 3.0) * 0.045
	$MeowYikes.position.y = _yikes_base_pos.y + sin(_anim_t * 4.5) * 3.0
	$MeowIou.position.y = _iou_base_pos.y + sin(_anim_t * 2.6 + 0.8) * 6.0

	if _countdown_active:
		if not UIStyle.is_mobile_web() and has_node("ActionPanel"):
			_countdown_hovered = $ActionPanel.get_global_rect().has_point(get_viewport().get_mouse_position())
		else:
			_countdown_hovered = false
		if not _countdown_paused and not _countdown_hovered:
			_countdown_remaining = maxf(0.0, _countdown_remaining - delta)
			_update_countdown_ui()
			if _countdown_remaining <= 0.0:
				_countdown_active = false
				countdown_finished.emit()
		else:
			_update_countdown_ui()

func _build_redesign_ui() -> void:
	# 1. Top tag row inside PenaltyCard
	var top_bar := HBoxContainer.new()
	top_bar.name = "TopTagRow"
	top_bar.position = Vector2(36, 12)
	top_bar.size = Vector2(1488, 34)
	$PenaltyCard.add_child(top_bar)

	_top_tag_pill = PanelContainer.new()
	_top_tag_pill.name = "DebtBadgePill"
	_top_tag_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.NOISE_COLOR, UIStyle.NOISE_COLOR, 14, 0, 0, 14, 4))
	var tag_lbl := Label.new()
	tag_lbl.text = "! I.O.U. DEBT COLLECTOR"
	tag_lbl.add_theme_color_override("font_color", Color.WHITE)
	tag_lbl.add_theme_font_size_override("font_size", 16)
	_top_tag_pill.add_child(tag_lbl)
	top_bar.add_child(_top_tag_pill)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer)

	_day_context_lbl = Label.new()
	_day_context_lbl.name = "DayContextLabel"
	_day_context_lbl.text = "End of Day Overdraft Settled"
	_day_context_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_day_context_lbl.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_day_context_lbl.add_theme_font_size_override("font_size", 18)
	top_bar.add_child(_day_context_lbl)

	# 2. Itemized Before -> After Ledger Row inside PenaltyCard
	_ledger_row = HBoxContainer.new()
	_ledger_row.name = "LedgerRow"
	_ledger_row.position = Vector2(36, 114)
	_ledger_row.size = Vector2(1488, 88)
	_ledger_row.add_theme_constant_override("separation", 18)
	$PenaltyCard.add_child(_ledger_row)

	var left_built := _make_ledger_card("LeftLedgerCard", "CASH BALANCE")
	_left_card = left_built["card"]
	_left_key_lbl = left_built["key"]
	_left_val_rtl = left_built["val"]
	_left_chip_pill = left_built["chip_pill"]
	_left_chip_lbl = left_built["chip_lbl"]
	_ledger_row.add_child(_left_card)

	_formula_pill = PanelContainer.new()
	_formula_pill.name = "FormulaPill"
	_formula_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_formula_pill.add_theme_stylebox_override("panel", UIStyle.make_well_style(20, 18, 10))
	_formula_lbl = Label.new()
	_formula_lbl.text = "-$3 × 7 P/$1"
	_formula_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_formula_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_formula_lbl.add_theme_font_size_override("font_size", 20)
	_formula_pill.add_child(_formula_lbl)
	_ledger_row.add_child(_formula_pill)

	var right_built := _make_ledger_card("RightLedgerCard", "POPULARITY")
	_right_card = right_built["card"]
	_right_key_lbl = right_built["key"]
	_right_val_rtl = right_built["val"]
	_right_chip_pill = right_built["chip_pill"]
	_right_chip_lbl = right_built["chip_lbl"]
	_ledger_row.add_child(_right_card)

	# 3. Centered "I.O.U. PAID" stamp between the two cats
	_stamp_panel = PanelContainer.new()
	_stamp_panel.name = "IouStamp"
	_stamp_panel.position = Vector2(820, 480)
	_stamp_panel.size = Vector2(280, 82)
	_stamp_panel.pivot_offset = Vector2(140, 41)
	_stamp_panel.rotation_degrees = -7.0
	_stamp_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp_panel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color(1.0, 0.973, 0.925, 0.94), UIStyle.NOISE_COLOR, 14, 4, 8, 18, 10))
	var stamp_lbl := Label.new()
	stamp_lbl.text = "I.O.U. PAID"
	stamp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stamp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stamp_lbl.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
	stamp_lbl.add_theme_font_size_override("font_size", 32)
	_stamp_panel.add_child(stamp_lbl)
	add_child(_stamp_panel)
	move_child(_stamp_panel, $MeowIou.get_index())

	# 4. Speaker label inside QuoteCard
	_speaker_lbl = Label.new()
	_speaker_lbl.name = "SpeakerLabel"
	_speaker_lbl.text = "DEBT COLLECTOR CAT"
	_speaker_lbl.position = Vector2(40, 20)
	_speaker_lbl.size = Vector2(420, 30)
	_speaker_lbl.add_theme_color_override("font_color", UIStyle.POP_TEXT_ON_CREAM)
	_speaker_lbl.add_theme_font_size_override("font_size", 18)
	$QuoteCard.add_child(_speaker_lbl)

	# 5. Progress bar & Pause row inside ActionPanel (outside speech bubble)
	_progress_track = ColorRect.new()
	_progress_track.name = "CountdownTrack"
	_progress_track.position = Vector2(26, 158)
	_progress_track.size = Vector2(372, 10)
	_progress_track.color = Color(1.0, 0.97, 0.92, 0.16)
	_progress_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$ActionPanel.add_child(_progress_track)

	_progress_fill = ColorRect.new()
	_progress_fill.name = "CountdownFill"
	_progress_fill.position = Vector2(0, 0)
	_progress_fill.size = Vector2(372, 10)
	_progress_fill.color = UIStyle.POP_COLOR
	_progress_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_track.add_child(_progress_fill)

	var timer_row := HBoxContainer.new()
	timer_row.name = "TimerRow"
	timer_row.position = Vector2(26, 182)
	timer_row.size = Vector2(372, 54)
	timer_row.add_theme_constant_override("separation", 10)
	$ActionPanel.add_child(timer_row)

	_timer_lbl = Label.new()
	_timer_lbl.name = "TimerLabel"
	_timer_lbl.text = "Auto in 5.0s · Hover pauses"
	_timer_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timer_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timer_lbl.add_theme_color_override("font_color", Color("#D4C3B0"))
	_timer_lbl.add_theme_font_size_override("font_size", 17)
	timer_row.add_child(_timer_lbl)

	_pause_btn = Button.new()
	_pause_btn.name = "PauseButton"
	_pause_btn.text = "Pause"
	var mob_touch: bool = UIStyle.is_mobile_web()
	_pause_btn.custom_minimum_size = Vector2(132, 58) if mob_touch else Vector2(114, 46)
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_pause_btn.pressed.connect(_on_pause_pressed)
	timer_row.add_child(_pause_btn)

	if has_node("Button"):
		$Button.focus_mode = Control.FOCUS_NONE

func _make_ledger_card(node_name: String, key_text: String) -> Dictionary:
	var card := PanelContainer.new()
	card.name = node_name
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UIStyle.make_well_style(14, 18, 10))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	card.add_child(hbox)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vbox.add_theme_constant_override("separation", 2)
	hbox.add_child(vbox)

	var k := Label.new()
	k.text = key_text
	k.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	k.add_theme_font_size_override("font_size", 15)
	vbox.add_child(k)

	var val := RichTextLabel.new()
	val.bbcode_enabled = true
	val.fit_content = true
	val.scroll_active = false
	val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	val.add_theme_color_override("default_color", UIStyle.INK_DARK)
	val.add_theme_font_size_override("normal_font_size", 28)
	val.add_theme_font_size_override("bold_font_size", 28)
	vbox.add_child(val)

	var chip_pill := PanelContainer.new()
	chip_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CASH_PILL_BG, UIStyle.CASH_PILL_BORDER, 12, 2, 0, 12, 4))
	var chip_lbl := Label.new()
	chip_lbl.text = "Debt Wiped"
	chip_lbl.add_theme_color_override("font_color", UIStyle.CASH_PILL_INK)
	chip_lbl.add_theme_font_size_override("font_size", 17)
	chip_pill.add_child(chip_lbl)
	hbox.add_child(chip_pill)

	return {
		"card": card,
		"key": k,
		"val": val,
		"chip_pill": chip_pill,
		"chip_lbl": chip_lbl,
	}

func _apply_theme() -> void:
	$PenaltyCard.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.NOISE_COLOR, 22, 4, 12, 20, 14))
	$PenaltyCard/PenaltyTitle.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
	$PenaltyCard/PenaltyTitle.add_theme_color_override("font_outline_color", UIStyle.WOOD_DARK)
	$PenaltyCard/PenaltyTitle.add_theme_constant_override("outline_size", 4)
	$PenaltyCard/PenaltyTitle.add_theme_font_size_override("font_size", 40)

	$PenaltyCard/PenaltyDetail.add_theme_color_override("default_color", UIStyle.INK_MUTED)
	UIStyle.apply_rich_text_fonts($PenaltyCard/PenaltyDetail, 21, 21)

	$QuoteCard.add_theme_stylebox_override("panel", UIStyle.make_card_style(22, 24, 18, 4))
	if has_node("QuoteCard/TailFill"):
		$QuoteCard/TailFill.color = UIStyle.CREAM_BG
	if has_node("QuoteCard/TailOutline"):
		$QuoteCard/TailOutline.default_color = UIStyle.WOOD_BORDER
	$Label.add_theme_color_override("font_color", UIStyle.INK_DARK)
	$Label.add_theme_font_size_override("font_size", 32)

	$ActionPanel.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.SURFACE_COCOA, UIStyle.WOOD_BORDER, 22, 3, 12, 18, 16))
	UIStyle.style_button($Button, "green", 28, 18)
	if is_instance_valid(_pause_btn):
		UIStyle.style_button(_pause_btn, "cream", 18, 12)

func _on_action_hover_entered() -> void:
	_countdown_hovered = true
	_update_countdown_ui()

func _on_action_hover_exited() -> void:
	_countdown_hovered = false
	_update_countdown_ui()

func _on_pause_pressed() -> void:
	_countdown_paused = not _countdown_paused
	if is_instance_valid(_pause_btn):
		_pause_btn.text = "Resume" if _countdown_paused else "Pause"
	_update_countdown_ui()

func start_countdown(seconds: float = 5.0) -> void:
	_countdown_duration = maxf(0.5, seconds)
	_countdown_remaining = _countdown_duration
	_countdown_active = true
	_countdown_paused = false
	_countdown_hovered = false
	if is_instance_valid(_pause_btn):
		_pause_btn.text = "Pause"
	_update_countdown_ui()

func stop_countdown() -> void:
	_countdown_active = false
	_countdown_paused = false
	_countdown_hovered = false

func _update_countdown_ui() -> void:
	if not is_instance_valid(_progress_fill) or not is_instance_valid(_timer_lbl):
		return
	var frac: float = clampf(_countdown_remaining / maxf(0.1, _countdown_duration), 0.0, 1.0)
	_progress_fill.size.x = _progress_track.size.x * frac
	if not _countdown_active:
		_timer_lbl.text = "Tap Continue" if UIStyle.is_mobile_web() else "Press Space or click Continue"
	elif _countdown_paused:
		_timer_lbl.text = "Paused at %.1fs" % _countdown_remaining
	elif _countdown_hovered:
		_timer_lbl.text = "Paused on hover (%.1fs)" % _countdown_remaining
	else:
		var hint_txt: String = "Tap Pause" if UIStyle.is_mobile_web() else "Hover pauses"
		_timer_lbl.text = "Auto in %.1fs · %s" % [_countdown_remaining, hint_txt]

func set_penalty(is_cash_debt: bool, current_pop: int, current_cash: int, penalty: int = -1, day_num: int = 0, is_final_day: bool = false) -> void:
	var final_day_n: int = day_num if day_num > 0 else GameConstants.MAX_DAYS
	$Button.text = ("See Day %d Results →" % final_day_n) if is_final_day else "Continue to Shop →"
	if is_cash_debt:
		if penalty < 0:
			penalty = GameConstants.get_cash_iou_penalty(current_cash)
		var new_pop: int = max(current_pop - penalty, 0)
		var actual_loss: int = max(0, current_pop - new_pop)
		var is_capped: bool = actual_loss < penalty
		if is_instance_valid(_day_context_lbl):
			var d_prefix := ("Day %d / %d · " % [day_num, GameConstants.MAX_DAYS]) if day_num > 0 else ""
			_day_context_lbl.text = "%s%s" % [d_prefix, "Final Reckoning (No Shop)" if is_final_day else "Cash Overdraft Settled"]
		if is_capped:
			if actual_loss == 0:
				$PenaltyCard/PenaltyTitle.text = "Cash Overdraft · 0 P Lost (-%d Popularity Floored at 0)" % penalty
			else:
				$PenaltyCard/PenaltyTitle.text = "Cash Overdraft · -%d P (-%d Popularity Floored at 0)" % [actual_loss, penalty]
		else:
			$PenaltyCard/PenaltyTitle.text = "Cash Overdraft Settled · -%d Popularity" % penalty

		if is_instance_valid(_left_card):
			_left_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#ECFBF1"), UIStyle.CASH_PILL_BORDER, 14, 2, 0, 18, 10))
			_left_key_lbl.text = "CASH BALANCE"
			_left_val_rtl.text = "[color=%s]-$%d[/color]  →  [b][color=%s]$0[/color][/b]" % [UIStyle.NOISE_HEX, abs(current_cash), UIStyle.CASH_HEX_ON_CREAM]
			_left_chip_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CASH_PILL_BG, UIStyle.CASH_PILL_BORDER, 12, 2, 0, 12, 4))
			_left_chip_lbl.add_theme_color_override("font_color", UIStyle.CASH_PILL_INK)
			_left_chip_lbl.text = "Debt Wiped"

			_formula_lbl.text = "-$%d × %d P/$1" % [abs(current_cash), GameConstants.IOU_CASH_SHORTFALL_POP_PENALTY]

			_right_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFF8E1"), UIStyle.POP_PILL_BORDER, 14, 2, 0, 18, 10))
			_right_key_lbl.text = "POPULARITY (P)"
			_right_val_rtl.text = "[color=%s]%d P[/color]  →  [b][color=%s]%d P[/color][/b]" % [UIStyle.POP_HEX_ON_CREAM, current_pop, UIStyle.NOISE_HEX if new_pop == 0 else UIStyle.POP_HEX_ON_CREAM, new_pop]
			_right_chip_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.NOISE_NEG_BG, UIStyle.NOISE_NEG_BORDER, 12, 2, 0, 12, 4))
			_right_chip_lbl.add_theme_color_override("font_color", UIStyle.NOISE_NEG_INK)
			if is_capped:
				_right_chip_lbl.text = "0 P (floored)" if actual_loss == 0 else ("-%d P (floored)" % actual_loss)
			else:
				_right_chip_lbl.text = "-%d P" % penalty

		var cap_note := ("  ([color=%s]-%d P penalty capped at 0[/color])" % [UIStyle.POP_HEX_ON_CREAM, penalty]) if is_capped else ""
		$PenaltyCard/PenaltyDetail.text = "[center]Cash [color=%s]-$%d → $0[/color]  ·  Popularity [color=%s]%d → %d[/color]%s[/center]" % [
			UIStyle.CASH_HEX_ON_CREAM,
			abs(current_cash),
			UIStyle.POP_HEX_ON_CREAM,
			current_pop,
			new_pop,
			cap_note,
		]
	else:
		if penalty < 0:
			penalty = GameConstants.IOU_PENALTY
		var new_cash: int = max(current_cash - penalty, 0)
		var actual_loss: int = max(0, current_cash - new_cash)
		var is_capped: bool = actual_loss < penalty
		if is_instance_valid(_day_context_lbl):
			var d_prefix := ("Day %d / %d · " % [day_num, GameConstants.MAX_DAYS]) if day_num > 0 else ""
			_day_context_lbl.text = "%s%s" % [d_prefix, "Final Reckoning (No Shop)" if is_final_day else "Popularity Overdraft Settled"]
		if is_capped:
			if actual_loss == 0:
				$PenaltyCard/PenaltyTitle.text = "Popularity Overdraft · $0 Lost (-$%d Cash Floored at $0)" % penalty
			else:
				$PenaltyCard/PenaltyTitle.text = "Popularity Overdraft · -$%d (-$%d Cash Floored at $0)" % [actual_loss, penalty]
		else:
			$PenaltyCard/PenaltyTitle.text = "Popularity Overdraft Settled · -$%d Cash" % penalty

		if is_instance_valid(_left_card):
			_left_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FFF8E1"), UIStyle.POP_PILL_BORDER, 14, 2, 0, 18, 10))
			_left_key_lbl.text = "POPULARITY (P)"
			_left_val_rtl.text = "[color=%s]-%d P[/color]  →  [b][color=%s]0 P[/color][/b]" % [UIStyle.NOISE_HEX, abs(current_pop), UIStyle.POP_HEX_ON_CREAM]
			_left_chip_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.POP_PILL_BG, UIStyle.POP_PILL_BORDER, 12, 2, 0, 12, 4))
			_left_chip_lbl.add_theme_color_override("font_color", UIStyle.POP_PILL_INK)
			_left_chip_lbl.text = "Debt Wiped"

			_formula_lbl.text = "Flat -$%d Cash Fee" % penalty

			_right_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#ECFBF1"), UIStyle.CASH_PILL_BORDER, 14, 2, 0, 18, 10))
			_right_key_lbl.text = "CASH BALANCE"
			_right_val_rtl.text = "[color=%s]$%d[/color]  →  [b][color=%s]$%d[/color][/b]" % [UIStyle.CASH_HEX_ON_CREAM, current_cash, UIStyle.NOISE_HEX if new_cash == 0 else UIStyle.CASH_HEX_ON_CREAM, new_cash]
			_right_chip_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.NOISE_NEG_BG, UIStyle.NOISE_NEG_BORDER, 12, 2, 0, 12, 4))
			_right_chip_lbl.add_theme_color_override("font_color", UIStyle.NOISE_NEG_INK)
			if is_capped:
				_right_chip_lbl.text = "$0 (floored)" if actual_loss == 0 else ("-$%d (floored)" % actual_loss)
			else:
				_right_chip_lbl.text = "-$%d Cash" % penalty

		var cap_note := ("  ([color=%s]-$%d Cash penalty capped at $0[/color])" % [UIStyle.POP_HEX_ON_CREAM, penalty]) if is_capped else ""
		$PenaltyCard/PenaltyDetail.text = "[center]Popularity [color=%s]-%d → 0[/color]  ·  Cash [color=%s]$%d → $%d[/color]%s[/center]" % [
			UIStyle.POP_HEX_ON_CREAM,
			abs(current_pop),
			UIStyle.CASH_HEX_ON_CREAM,
			current_cash,
			new_cash,
			cap_note,
		]
