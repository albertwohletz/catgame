extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const RunStatsGraphScript = preload("res://run_stats_graph.gd")

@export var tower_size: int = 5
var run_stats: RunStats = null
var _stats_graph_card: Panel = null
var _stats_view: Control = null

signal new_game
signal retry_scenario

func _ready() -> void:
	_setup_stats_view()
	_apply_theme()

func _setup_stats_view() -> void:
	_stats_graph_card = Panel.new()
	_stats_graph_card.name = "StatsGraphCard"
	_stats_graph_card.position = Vector2(40, 216)
	_stats_graph_card.size = Vector2(1352, 652)
	_stats_graph_card.visible = true
	add_child(_stats_graph_card)
	if has_node("MemeFrame"):
		move_child(_stats_graph_card, $MemeFrame.get_index())

	_stats_view = RunStatsGraphScript.new()
	_stats_view.name = "StatsView"
	_stats_view.position = Vector2(12, 10)
	_stats_view.size = Vector2(1328, 632)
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
	$MemeFrame.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color.WHITE, UIStyle.WOOD_BORDER, 22, 4, 10, 12, 12))
	if is_instance_valid(_stats_graph_card):
		_stats_graph_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 22, 4, 10, 12, 10))

	$CodeRow.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 16, 3, 6, 10, 6))
	$CodeRow/CodeCaption.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	$CodeRow/CodeCaption.add_theme_font_size_override("font_size", 20)
	$CodeRow/CodeValue.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	$CodeRow/CodeValue.add_theme_font_size_override("font_size", 22)
	UIStyle.style_button($CodeRow/CopyCodeButton, "cream", 18, 10)

	# Action buttons
	UIStyle.style_button($RetryButton, "green", 38, 22)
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

	var show_code = stats.scenario == GameConstants.CUSTOM_SCENARIO_ID and not stats.scenario_code.is_empty()
	$CodeRow.visible = show_code
	if show_code:
		$CodeRow/CodeValue.text = stats.scenario_code
		$CodeRow/CopyCodeButton.text = "Copy"

	if is_instance_valid(_stats_view):
		_stats_view.set_run_stats(run_stats)
		_stats_view.set_end_badges(run_stats.get_end_badges(false, 3))
		_stats_view.visible = true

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
	$CodeRow/CopyCodeButton.text = "Copied!"
	get_tree().create_timer(1.2).timeout.connect(func():
		if is_instance_valid(self) and has_node("CodeRow/CopyCodeButton"):
			$CodeRow/CopyCodeButton.text = "Copy"
	)
