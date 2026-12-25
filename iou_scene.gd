extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")

func _ready() -> void:
	_apply_theme()

func _apply_theme() -> void:
	$PenaltyCard.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.NOISE_COLOR, 22, 4, 10, 20, 14))
	$PenaltyCard/PenaltyTitle.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
	$PenaltyCard/PenaltyTitle.add_theme_color_override("font_outline_color", UIStyle.WOOD_DARK)
	$PenaltyCard/PenaltyTitle.add_theme_constant_override("outline_size", 6)
	$PenaltyCard/PenaltyTitle.add_theme_font_size_override("font_size", 52)

	$PenaltyCard/PenaltyDetail.add_theme_color_override("default_color", UIStyle.INK_DARK)
	$PenaltyCard/PenaltyDetail.add_theme_font_size_override("normal_font_size", 30)

	$QuoteCard.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 24, 4, 12, 24, 18))
	$Label.add_theme_color_override("font_color", UIStyle.INK_DARK)
	$Label.add_theme_font_size_override("font_size", 36)

	UIStyle.style_button($Button, "green", 40, 20)

func set_penalty(is_cash_debt: bool, current_pop: int, current_cash: int, penalty: int = -1) -> void:
	if is_cash_debt:
		if penalty < 0:
			penalty = GameConstants.get_cash_iou_penalty(current_cash)
		var new_pop = max(current_pop - penalty, 0)
		var actual_loss = current_pop - new_pop
		$PenaltyCard/PenaltyTitle.text = "I.O.U. Cash Debt!  (-%d Popularity)" % penalty
		$PenaltyCard/PenaltyDetail.text = "[center]Your [color=%s]Cash[/color] dropped to [color=%s]-$%d[/color] (-%d Pop/$1)!  Wiped to [color=%s]$0[/color]  →  [color=%s]-%d Popularity[/color] ([color=%s]%d → %d[/color])[/center]" % [
			UIStyle.CASH_HEX_ON_CREAM,
			UIStyle.NOISE_HEX,
			abs(current_cash),
			GameConstants.IOU_CASH_SHORTFALL_POP_PENALTY,
			UIStyle.CASH_HEX_ON_CREAM,
			UIStyle.NOISE_HEX,
			actual_loss if actual_loss > 0 else penalty,
			UIStyle.POP_HEX_ON_CREAM,
			current_pop,
			new_pop,
		]
	else:
		if penalty < 0:
			penalty = GameConstants.IOU_PENALTY
		var new_cash = max(current_cash - penalty, 0)
		var actual_loss = current_cash - new_cash
		$PenaltyCard/PenaltyTitle.text = "I.O.U. Popularity Debt!  (-$%d Cash)" % penalty
		$PenaltyCard/PenaltyDetail.text = "[center]Your [color=%s]Popularity[/color] dropped to [color=%s]-%d[/color]!  Debt wiped to [color=%s]0[/color]  →  [color=%s]-$%d Cash[/color] ([color=%s]$%d → $%d[/color])[/center]" % [
			UIStyle.POP_HEX_ON_CREAM,
			UIStyle.NOISE_HEX,
			abs(current_pop),
			UIStyle.POP_HEX_ON_CREAM,
			UIStyle.NOISE_HEX,
			actual_loss if actual_loss > 0 else penalty,
			UIStyle.CASH_HEX_ON_CREAM,
			current_cash,
			new_cash,
		]
