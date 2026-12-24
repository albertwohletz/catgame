extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const RunStatsGraphScript = preload("res://run_stats_graph.gd")

@export var tower_size: int = 5
var run_stats: RunStats = null
var _stats_graph_card: Panel = null
var _stats_view: Control = null
var _showing_stats: bool = false

signal new_game
signal retry_scenario

func _ready() -> void:
	_setup_stats_view()
	_apply_theme()
	_update_stats_tab_ui()
	if tower_size > 0:
		$CatTower.create_tower(mini(tower_size, 12))

func _setup_stats_view() -> void:
	_stats_graph_card = Panel.new()
	_stats_graph_card.name = "StatsGraphCard"
	_stats_graph_card.position = Vector2(584, 216)
	_stats_graph_card.size = Vector2(1268, 644)
	_stats_graph_card.visible = false
	add_child(_stats_graph_card)

	_stats_view = RunStatsGraphScript.new()
	_stats_view.name = "StatsView"
	_stats_view.position = Vector2(12, 10)
	_stats_view.size = Vector2(1244, 624)
	_stats_graph_card.add_child(_stats_view)

func _apply_theme() -> void:
	# Dim cozy tint behind cards for crisp legibility
	var dim = get_node_or_null("BackdropDim")
	if dim is ColorRect:
		dim.color = Color(0.11, 0.06, 0.04, 0.34)

	# Title & subtitle
	var title: Label = $GameOver
	title.add_theme_color_override("font_color", Color("#F25C54"))
	title.add_theme_color_override("font_outline_color", UIStyle.WOOD_DARK)
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_font_size_override("font_size", 94)

	var sub: Label = $Subtitle
	sub.add_theme_color_override("font_color", UIStyle.CREAM_BG)
	sub.add_theme_color_override("font_outline_color", UIStyle.WOOD_DARK)
	sub.add_theme_constant_override("outline_size", 5)
	sub.add_theme_font_size_override("font_size", 28)

	# Cards
	$StatsCard.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 4, 10, 22, 18))
	$MemeFrame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color.WHITE, UIStyle.WOOD_BORDER, 22, 4, 10, 12, 12))
	if is_instance_valid(_stats_graph_card):
		_stats_graph_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 4, 10, 12, 10))
	$StatsCard/SummaryHeader.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	$StatsCard/SummaryHeader.add_theme_font_size_override("font_size", 36)
	$StatsCard/ScenarioPill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG_ALT, UIStyle.WOOD_BORDER, 12, 2, 0, 12, 4))
	$StatsCard/ScenarioPill/ScenarioName.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	$StatsCard/ScenarioPill/ScenarioName.add_theme_font_size_override("font_size", 22)
	$StatsCard/RunStatsText.add_theme_color_override("default_color", UIStyle.INK_DARK)
	$StatsCard/RunStatsText.add_theme_font_size_override("normal_font_size", 28)

	$StatsCard/CodeRow/CodeCaption.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	$StatsCard/CodeRow/CodeCaption.add_theme_font_size_override("font_size", 22)
	$StatsCard/CodeRow/CodeValue.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	$StatsCard/CodeRow/CodeValue.add_theme_font_size_override("font_size", 24)
	UIStyle.style_button($StatsCard/CodeRow/CopyCodeButton, "cream", 20, 12)

	# Action buttons
	UIStyle.style_button($RetryButton, "green", 38, 22)
	UIStyle.style_button($StatsButton, "cream", 38, 22)
	UIStyle.style_button($NewGameButton, "amber", 38, 22)

func format_duration(seconds: int) -> String:
	var clamped = max(0, seconds)
	return "%d:%02d" % [clamped / 60, clamped % 60]

func set_stats(stats: RunStats) -> void:
	run_stats = stats
	visible = true
	if stats == null:
		return

	tower_size = max(1, stats.cat_tower_size)
	$CatTower.create_tower(mini(tower_size, 12))

	var scenario_name: String = GameConstants.SCENARIO_NAMES.get(stats.scenario, "Scenario %d" % (stats.scenario + 1))
	$StatsCard/ScenarioPill/ScenarioName.text = scenario_name

	var star_owned = 0
	for c in stats.cats:
		if c != null and c.star:
			star_owned += 1

	var lines: Array[String] = []
	lines.append("[color=#6E5442]Days Played:[/color]  %d / %d" % [stats.days, GameConstants.MAX_DAYS])
	lines.append("[color=#6E5442]★ Star Cats Owned:[/color]  [color=%s]%d / %d[/color]" % [UIStyle.POP_HEX_ON_CREAM, star_owned, GameConstants.STARS_TO_WIN])
	lines.append("[color=#6E5442]Tower Size:[/color]  %d slots" % stats.cat_tower_size)
	lines.append("[color=#6E5442]Deck Size:[/color]  %d cats" % stats.cats.size())
	lines.append("[color=#6E5442]Days Busted:[/color]  [color=%s]%d[/color]" % [UIStyle.NOISE_HEX, stats.days_failed])
	lines.append("[color=#6E5442]Total Popularity:[/color]  [color=%s]%d[/color]" % [UIStyle.POP_HEX_ON_CREAM, stats.total_popularity])
	lines.append("[color=#6E5442]Total Cash:[/color]  [color=%s]$%d[/color]" % [UIStyle.CASH_HEX_ON_CREAM, stats.total_cash])
	lines.append("[color=#6E5442]Best Day:[/color]  [color=%s]%d Pop[/color]  ·  [color=%s]$%d[/color]" % [UIStyle.POP_HEX_ON_CREAM, stats.best_pop_day, UIStyle.CASH_HEX_ON_CREAM, stats.best_cash_day])
	lines.append("[color=#6E5442]Time:[/color]  %s" % format_duration(stats.time_seconds))
	$StatsCard/RunStatsText.text = "\n".join(lines)

	var show_code = stats.scenario == GameConstants.CUSTOM_SCENARIO_ID and not stats.scenario_code.is_empty()
	$StatsCard/CodeRow.visible = show_code
	if show_code:
		$StatsCard/CodeRow/CodeValue.text = stats.scenario_code
		$StatsCard/CodeRow/CopyCodeButton.text = "Copy"

	if is_instance_valid(_stats_view):
		_stats_view.set_run_stats(run_stats)
	show_stats_tab(false)

func show_stats_tab(enabled: bool) -> void:
	_showing_stats = enabled
	_update_stats_tab_ui()

func is_showing_stats() -> bool:
	return _showing_stats

func _update_stats_tab_ui() -> void:
	if has_node("StatsCard"):
		$StatsCard.visible = not _showing_stats
	if has_node("MemeFrame"):
		$MemeFrame.visible = not _showing_stats
	if is_instance_valid(_stats_graph_card):
		_stats_graph_card.visible = _showing_stats
	if is_instance_valid(_stats_view) and not _showing_stats:
		_stats_view.dismiss_tooltip()
	if has_node("StatsButton"):
		$StatsButton.text = "← Summary" if _showing_stats else "Stats"

func _on_stats_button_pressed() -> void:
	show_stats_tab(not _showing_stats)

func _on_retry_button_pressed() -> void:
	if is_instance_valid(_stats_view):
		_stats_view.dismiss_tooltip()
	visible = false
	emit_signal("retry_scenario")

func _on_new_game_button_pressed() -> void:
	if is_instance_valid(_stats_view):
		_stats_view.dismiss_tooltip()
	emit_signal("new_game")

func _on_copy_code_button_pressed() -> void:
	if run_stats == null or run_stats.scenario_code.is_empty():
		return
	DisplayServer.clipboard_set(run_stats.scenario_code)
	$StatsCard/CodeRow/CopyCodeButton.text = "Copied!"
	get_tree().create_timer(1.2).timeout.connect(func():
		if is_instance_valid(self) and has_node("StatsCard/CodeRow/CopyCodeButton"):
			$StatsCard/CodeRow/CopyCodeButton.text = "Copy"
	)
