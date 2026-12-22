extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")

signal end_day

const BAR_INNER_WIDTH := 522.0

var _pip_off_style: StyleBoxFlat
var _pip_warn_style: StyleBoxFlat
var _pip_danger_style: StyleBoxFlat
var _stars_normal_style: StyleBoxFlat
var _stars_win_style: StyleBoxFlat

func _ready() -> void:
	$CardBg.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 18, 4, 8, 0, 0))
	$DaysPill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, UIStyle.WOOD_BORDER, 12, 2, 0, 0, 0))
	_stars_normal_style = UIStyle.make_panel_style(UIStyle.WOOD_DARK, UIStyle.WOOD_BORDER, 12, 2, 0, 0, 0)
	_stars_win_style = UIStyle.make_panel_style(Color("#5C3D00"), UIStyle.POP_COLOR, 12, 3, 4, 0, 0)
	$StarsPill.add_theme_stylebox_override("panel", _stars_normal_style)
	UIStyle.style_pop_label($StarsLabel, 26, 4)

	var track_style = UIStyle.make_panel_style(Color("#3D2417"), UIStyle.WOOD_BORDER, 8, 2, 0, 0, 0)
	$PopBarBg.add_theme_stylebox_override("panel", track_style)
	$CashBarBg.add_theme_stylebox_override("panel", track_style)
	$RiskPill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#3D2417"), UIStyle.WOOD_BORDER, 12, 2, 0, 0, 0))

	# Consistent bright gold & emerald with crisp dark outlines matching every cat sprite
	$Popularity.add_theme_color_override("font_outline_color", UIStyle.POP_OUTLINE)
	$Popularity.add_theme_constant_override("outline_size", 5)
	$Cash.add_theme_color_override("font_outline_color", UIStyle.CASH_OUTLINE)
	$Cash.add_theme_constant_override("outline_size", 5)

	_pip_off_style = UIStyle.make_panel_style(Color("#E3D3BC"), UIStyle.WOOD_BORDER, 17, 2, 0, 0, 0)
	_pip_warn_style = UIStyle.make_panel_style(Color("#FF9800"), Color("#8F4B00"), 17, 2, 0, 0, 0)
	_pip_danger_style = UIStyle.make_panel_style(UIStyle.NOISE_COLOR, Color("#7F1D1D"), 17, 2, 0, 0, 0)
	set_house_indicators(0, 0)

func _update_bar(fill_rect: ColorRect, pending_rect: ColorRect, current: int, delta: int, max_val: int) -> void:
	var cur_ratio = clampf(float(current) / float(max_val), 0.0, 1.0)
	var proj_ratio = clampf(float(current + delta) / float(max_val), 0.0, 1.0)
	fill_rect.size.x = BAR_INNER_WIDTH * cur_ratio
	pending_rect.size.x = BAR_INNER_WIDTH * max(cur_ratio, proj_ratio)
	pending_rect.visible = delta > 0

func set_popularity(pop):
	if pop >= 0:
		$Popularity.text = "[color=%s]Popularity: %d / %d[/color]" % [UIStyle.POP_HEX_BRIGHT, pop, GameConstants.MAX_POPULARITY]
	else:
		$Popularity.text = "[color=%s]Popularity: %d / %d[/color]" % [UIStyle.NOISE_HEX, pop, GameConstants.MAX_POPULARITY]
	_update_bar($PopBarBg/PopBarFill, $PopBarBg/PopBarPending, pop, 0, GameConstants.MAX_POPULARITY)
	
func set_cash(cash):
	if cash >= 0:
		$Cash.text = "[color=%s]Cash: %d / %d[/color]" % [UIStyle.CASH_HEX_BRIGHT, cash, GameConstants.MAX_CASH]
	else:
		$Cash.text = "[color=%s]Cash: %d / %d[/color]" % [UIStyle.NOISE_HEX, cash, GameConstants.MAX_CASH]
	_update_bar($CashBarBg/CashBarFill, $CashBarBg/CashBarPending, cash, 0, GameConstants.MAX_CASH)
	
func update_trouble_chance(num_trouble, num_cats):
	var ratio = float(num_trouble) / float(num_cats) if num_cats > 0 else 0.0
	if ratio > 0.5:
		$TroubleChanceLabel.text = "[color=red]Noise Chance: %s / %s[/color]" % [num_trouble, num_cats]
	elif ratio > 0.25:
		$TroubleChanceLabel.text = "[color=yellow]Noise Chance: %s / %s[/color]" % [num_trouble, num_cats]
	else:
		$TroubleChanceLabel.text = "[color=green]Noise Chance: %s / %s[/color]" % [num_trouble, num_cats]

func set_house_indicators(trouble: int, stars: int) -> void:
	var clamped_trouble = clampi(trouble, 0, GameConstants.MAX_NOISE)
	var pips = [$NoisePips/Pip1, $NoisePips/Pip2, $NoisePips/Pip3]
	for i in range(pips.size()):
		if i < clamped_trouble:
			pips[i].add_theme_stylebox_override("panel", _pip_danger_style if clamped_trouble >= 2 else _pip_warn_style)
		else:
			pips[i].add_theme_stylebox_override("panel", _pip_off_style)

	$StarsLabel.text = "★ %d / %d" % [stars, GameConstants.STARS_TO_WIN]
	$StarsPill.add_theme_stylebox_override("panel", _stars_win_style if stars >= GameConstants.STARS_TO_WIN else _stars_normal_style)

func update_stats(start_popularity, start_cash, earned_pop, earned_cash, days):
	set_popularity(start_popularity)
	set_cash(start_cash)
		
	if earned_pop > 0:
		$Popularity.text += " [color=%s]+%d[/color]" % [UIStyle.POP_HEX_BRIGHT, earned_pop]
	elif earned_pop < 0:
		$Popularity.text += " [color=%s]%d[/color]" % [UIStyle.NOISE_HEX, earned_pop]
	_update_bar($PopBarBg/PopBarFill, $PopBarBg/PopBarPending, start_popularity, earned_pop, GameConstants.MAX_POPULARITY)
		
	if days >= 0:
		$Days.text = "Days: %d / %d" % [days, GameConstants.MAX_DAYS]
	if earned_cash > 0:
		$Cash.text += " [color=%s]+%d[/color]" % [UIStyle.CASH_HEX_BRIGHT, earned_cash]
	elif earned_cash < 0:
		$Cash.text += " [color=%s]%d[/color]" % [UIStyle.NOISE_HEX, earned_cash]
	_update_bar($CashBarBg/CashBarFill, $CashBarBg/CashBarPending, start_cash, earned_cash, GameConstants.MAX_CASH)
		
func _on_sleep_pressed() -> void:
	$Sleep.disabled = true
	end_day.emit()
