extends Node2D

const GameConstants = preload("res://game_constants.gd")
const UIStyle = preload("res://ui_style.gd")
const CatLinkEffect = preload("res://cat_link_effect.gd")
const CatAbilityEffects = preload("res://cat_ability_effects.gd")
const CatExtraEffects = preload("res://cat_extra_effects.gd")
const CopyCatScript = preload("res://cats/copy_cat.gd")
const KirbyCatScript = preload("res://cats/kirby_cat.gd")
const SuperSaiyanScript = preload("res://cats/super_saiyan_cat.gd")
const CatPassiveEffects = preload("res://cat_passive_effects.gd")
const CatInHouseScript = preload("res://cat_in_house.gd")
const LinkChimeSound = preload("res://sounds/popularity_bing.mp3")
const TowerCrashSound = preload("res://sounds/hammer_wood.mp3")
const MaracasShakeSound = preload("res://sounds/maracas_shake.wav")

const POKEMON_POOL: Array[String] = [
	"mew_cat",
	"pikachu_cat",
	"bulbasaur_cat",
	"squirtle_cat",
	"eevee_cat",
	"charmander_cat",
]

@export var cat_resources : Array[Cat]
@export var available_shop_cats : Array[Cat] = []
@export var cat_tower_size: int = 5
@export var total_pop: int = 0
@export var total_cash: int = 0
@export var cat_in_house: PackedScene
@export var day: int
@export var run_stats: RunStats

var trouble = 0
var house_full : bool = false
var bamboozled_bust : bool = false
var _day_draws_taken : int = 0
var _day_opening_roombas : int = 0
var _day_manual_draws : int = 0
var _day_first_cat : Cat = null
var _day_abilities_triggered : int = 0

const SPEED_PREF_PATH := "user://anim_speed.cfg"
const BASE_SCORE_ANIMATION_DELAY := 1.3
const BASE_TELEPORT_DURATION := 3.0
const BASE_EXTRA_CAT_DELAY := 0.45
const BASE_LINK_TRAVEL_DURATION := 0.35
static var _saved_speed_mode: String = ""

var targeting_ability = false
var targeting_cat : Cat
var _targeting_source_sprite : Node = null
var _fetching_source_sprite : Node = null
var _fetching_source_cat : Cat = null
var targeted_from : Vector2
var mouse_position = Vector2(0, 0)
var cancel_targeting_button : Button
var _targeting_banner : PanelContainer = null
var _targeting_avatar : TextureRect = null
var _targeting_kicker : Label = null
var _targeting_prompt : RichTextLabel = null
var _hovered_target_sprite : Node = null
var _last_input_was_touch : bool = false
var _targeting_overlay : Node2D = null
var _peek_card : Panel = null
var _peek_well : Panel = null
var _peek_well_bottom : float = 262.0
var _peek_tween : Tween = null
var _peek_deck_label : Label = null
var _peek_name_label : Label = null
var _peek_chips_box : HFlowContainer = null
var _peek_desc_label : RichTextLabel = null
var _peek_admit_btn : Button = null
var _peek_admit_keycap : Panel = null
var _scenario_breadcrumb : PanelContainer = null
var _scenario_name_label : Label = null
var _scenario_diff_pill : PanelContainer = null
var _scenario_diff_label : Label = null
var _speed_toggle_btn : Button = null
var _next_cat_keycap : Panel = null
var _end_day_keycap : Panel = null
var _next_cat_win_deemphasized : bool = false
var _scoring_banner : PanelContainer = null
var _scoring_banner_label : Label = null
var _overflow_card : Panel = null
var _overflow_scrim : ColorRect = null
var _bust_summary_label : Label = null
var _overflow_summary_label : Label = null
var _bust_banner_badge : PanelContainer = null
var _bust_banner_badge_label : Label = null
var _bust_badge_dash_overlay : Control = null
var _overflow_banner_badge : PanelContainer = null
var _overflow_banner_badge_label : Label = null
var _overflow_badge_dash_overlay : Control = null
var _salvage_card : Panel = null
var _salvage_kicker_pill : PanelContainer = null
var _salvage_kicker_label : Label = null
var _salvage_count_label : Label = null
var _salvage_portrait : TextureRect = null
var _salvage_name_label : Label = null
var _salvage_chips_box : HFlowContainer = null
var _salvage_synergy_label : RichTextLabel = null
var _salvage_confirm_btn : Button = null
var bust_salvage_active : bool = false
var bust_salvage_resolving : bool = false
var salvaged_cat : Cat = null
var _bust_is_noise : bool = false
var _hovered_salvage_sprite : Node = null
var _selected_salvage_sprite : Node = null
var _touch_salvage_preview_sprite : Node = null
var _crash_sound_player : AudioStreamPlayer = null
var _end_day_win_styled : bool = false
var _restart_armed : bool = false
var _exit_armed : bool = false
var _restart_btn : Button = null
var _exit_scenarios_btn : Button = null
var _mute_btn : Button = null
var _vol_slider : HSlider = null
var _meow_val_label : Label = null
var _vol_val_label : Label = null
var _speed_buttons : Dictionary = {}
var _settings_scrim : Button = null
var _settings_close_x : Button = null
var _settings_subtitle : Label = null
var _settings_header_divider : ColorRect = null
var _settings_footer_divider : ColorRect = null
var _wall_color_label : Label = null
var _wall_color_preview : Panel = null
var _wall_swatch_buttons : Dictionary = {}
var _wall_color_wheel_btn : Button = null
var _wall_color_reset_btn : Button = null
var _wall_color_wheel_panel : Panel = null
var _wall_color_picker : ColorPicker = null
var _wall_color_sync_timer : Timer = null
var _wall_color_dirty_for_backend : bool = false
var _updating_wall_color_ui : bool = false
var _ui_was_visible_before_shop : bool = true

var cats_inside : Array[Cat]
var cats_outside : Array[Cat]
var permanently_removed_cats : Array[Cat] = []
var permanently_replaced_cats : Dictionary = {}
var cat_sprites : Array[Node] = []
var next_cat : Cat
var door_cat : Node

var door_can_be_opened : bool = true
var timer_cancelled : bool = false
var teleporting : bool = false
var score_animation_delay = 1.3
var teleport_duration = 3.0
var _extra_cat_delay: float = 0.45
var _link_travel_duration: float = 0.35
var _active_extra_chains: int = 0
var _active_gamble_rolls: int = 0
var _pending_gamble_roll: int = 0
var _rolling_2d6_cats: Array[Cat] = []
var _link_chime_player: AudioStreamPlayer = null
var _maracas_sound_player: AudioStreamPlayer = null

var scored_pop = 0 # How much pop was scored today (used for stats)
var scored_cash = 0 # How much cash was scored today (used for stats)
var winning_day_pop: int = 0
var winning_day_cash: int = 0
var _has_winning_day_score: bool = false
var day_over : bool = false
var ending_day : bool = false

signal scene_ended(day_failed)
signal click_cat(cat_resource, object)
signal win_game
signal restart_run
signal return_to_scenarios
		
func get_next_cat() -> Cat:
	if next_cat:
		return next_cat
		
	var cat = cats_outside.pick_random()
	cats_outside.erase(cat)
	return cat

func _get_effective_extra_delay() -> float:
	return minf(_extra_cat_delay, maxf(0.03, score_animation_delay))

func _get_effective_link_travel() -> float:
	return minf(_link_travel_duration, maxf(0.03, score_animation_delay))

func _trigger_tower_overflow(source_cat: Cat = null) -> void:
	house_full = true
	if run_stats != null:
		run_stats.record_tower_collapse(source_cat)
		if source_cat != null:
			run_stats.record_cat_bust(source_cat)
	refresh_ui()

func extra_cat(num_cat : int, source_cat_node: Node = null):
	_active_extra_chains += 1
	door_can_be_opened = false
	timer_cancelled = true
	_update_next_cat_button()
	var source_cat: Cat = null
	if is_instance_valid(source_cat_node) and "cat" in source_cat_node and source_cat_node.cat != null:
		source_cat = source_cat_node.cat
	var available_outside = len(cats_outside) + (1 if next_cat != null else 0)
	num_cat = min(num_cat, available_outside)
	if len(cats_inside) + num_cat > cat_tower_size:
		_trigger_tower_overflow(source_cat)
	else:
		for i in range(num_cat):
			var wait_time = _get_effective_extra_delay()
			await get_tree().create_timer(wait_time).timeout
			if not is_inside_tree() or day_over or ending_day or house_full or trouble >= GameConstants.MAX_NOISE:
				break
			if not has_cats_to_admit():
				break
			if len(cats_inside) >= cat_tower_size:
				_trigger_tower_overflow(source_cat)
				break
			var curve_bias = 1.0 + float(i) * 0.42
			var live_source: Node = source_cat_node if is_instance_valid(source_cat_node) else _find_sprite_for_cat(source_cat)
			score_next_cat(live_source, curve_bias, true)

	_active_extra_chains = max(0, _active_extra_chains - 1)
	if _active_extra_chains == 0 and _active_gamble_rolls == 0 and _pending_gamble_roll == 0 and not teleporting and not ending_day:
		door_can_be_opened = true
		timer_cancelled = false
	refresh_ui()
		
func _log_house_action(action_type: String, payload: Dictionary = {}) -> void:
	var bc = get_node_or_null("/root/BackendClient")
	if bc != null and bc.has_method("log_action"):
		bc.log_action(day, "house", action_type, payload)

func open_door(forced_cat: Cat = null, from_extra_chain: bool = false):
	CatInHouseScript.dismiss_all_pinned_tooltips()
	var starting_trouble = trouble
	if trouble >= GameConstants.MAX_NOISE or house_full or day_over or ending_day or teleporting or _active_gamble_rolls > 0 or _pending_gamble_roll > 0:
		return
	var is_forced: bool = (forced_cat != null)
	if not is_forced and next_cat == null and cats_outside.is_empty():
		print("There are no cats outside!")
		return
	if cat_tower_size <= len(cats_inside):
		print("Cat Tower is full!")
		return

	var was_peeked: bool = (not is_forced) and (next_cat != null)
	var has_noise_outside: bool = calculate_trouble_chance() > 0.0
	var was_risky_draw: bool = (
		starting_trouble == GameConstants.MAX_NOISE - 1
		and not was_peeked
		and not is_forced
		and has_noise_outside
	)
	var was_scaredy_disqualifier: bool = false
	if starting_trouble == GameConstants.MAX_NOISE - 1:
		if is_forced:
			was_scaredy_disqualifier = forced_cat.get_enter_noise_chance(starting_trouble) > 0.0
		elif not was_peeked:
			was_scaredy_disqualifier = has_noise_outside
		elif next_cat != null:
			was_scaredy_disqualifier = next_cat.get_enter_noise_chance(starting_trouble) > 0.0
	var cat: Cat
	if is_forced:
		cat = forced_cat
	else:
		cat = get_next_cat()
		clear_next_cat()
	
	cat.on_enter()
	if cat.ability_type == Cat.AbilityType.SET_NOISE_TWO and not cat.silenced:
		cat.apply_bongo_enter_noise(starting_trouble)
	elif cat.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE and not cat.silenced:
		cat.apply_bamboozle_enter_noise(starting_trouble)
		
	cats_inside.append(cat)

	var noise_after: int = 0
	var stars_after: int = 0
	for c in cats_inside:
		if c != null:
			if not c.silenced:
				noise_after += c.trouble
			if c.star:
				stars_after += 1
	if noise_after >= GameConstants.MAX_NOISE and cat.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE and cat._bamboozle_entered_trouble > 0:
		bamboozled_bust = true
	if not from_extra_chain:
		_day_manual_draws += 1
		if _day_manual_draws == 1:
			_day_first_cat = cat
	_day_draws_taken += 1
	if _day_draws_taken <= 3 and RunStats.get_canonical_cat_name(cat) == "Roomba Cat":
		_day_opening_roombas += 1
		if _day_draws_taken == 3 and _day_opening_roombas == 3 and run_stats != null:
			run_stats.record_triple_roomba_start(cat)
			if day == 1:
				run_stats.record_day_one_triple_roomba(cat)
	if run_stats != null:
		run_stats.record_cat_base_pop(cat)
		run_stats.record_cat_base_cash(cat)
		if cat.is_quantum():
			run_stats.record_quantum_roll(cat, cat.trouble > 0)
		if day >= GameConstants.MAX_DAYS:
			run_stats.record_final_day_stars(stars_after)
		if not cat.silenced and cat.trouble < 0 and starting_trouble > 0:
			run_stats.record_noise_cancelled(cat, mini(starting_trouble, -cat.trouble))
		if noise_after >= GameConstants.MAX_NOISE:
			run_stats.record_cat_bust(cat)
	_log_house_action("open_door", {
		"cat": cat.name,
		"was_peeked": was_peeked,
		"cats_inside": cats_inside.size(),
		"tower_size": cat_tower_size,
		"noise_before": starting_trouble,
		"noise_after": noise_after,
		"stars": stars_after,
		"cats_outside_left": cats_outside.size(),
	})
	
	var cat_in_house = display_cat_new(cat, len(cats_inside) - 1)
	cat_in_house.play_enter_animation()
	var animated_sprite = cat_in_house.get_node_or_null("AnimatedSprite")
	var enter_sound = animated_sprite.get_node_or_null("Enter") if animated_sprite else null
	if enter_sound:
		enter_sound.play()
	elif starting_trouble < GameConstants.MAX_NOISE - 1 and starting_trouble + (0 if cat.silenced else cat.trouble) == GameConstants.MAX_NOISE - 1:
		$Sounds/Alert.play()
		$CatTower.show_trouble_exclamation()
	else:
		$MeowPlayer.play_random_meow()
	
	if cat.ability_type == Cat.AbilityType.EXTRA:
		extra_cat(1, cat_in_house)
		cat.ability_used = true
	elif cat.ability_type == Cat.AbilityType.EXTRA_2:
		extra_cat(2, cat_in_house)
		cat.ability_used = true

	if run_stats != null:
		if was_risky_draw:
			run_stats.record_risky_draw(noise_after < GameConstants.MAX_NOISE and not house_full)
		elif was_scaredy_disqualifier:
			run_stats.record_noise_two_risky_admit()

	_play_entry_passive_animations(cat, cat_in_house, starting_trouble > 0)
	
	refresh_ui()
	return cat_in_house

func display_cats(cat_resources : Array[Cat]):
	for cat in cat_sprites:
		cat.queue_free()
	cat_sprites = []
	var i = 0
	for cat_resource in cat_resources:
		var cat_in_house = display_cat_new(cat_resource, i)
		i = i+1

func display_cat_new(cat : Cat, cat_index : int):
	var cat_in_house_instance = cat_in_house.instantiate()
	cat_in_house_instance.interactive_in_house = true
	cat_in_house_instance.placed_in_house = true
	cat_in_house_instance.connect("click_cat", _on_click_cat)
	cat_in_house_instance.connect("hover_changed", _on_cat_hover_changed)
	cat_in_house_instance.cat = cat
	cat_in_house_instance.position = Vector2(-85, -220)
	var tower_sprite = $CatTower.get_tower_node(cat_index)
	tower_sprite.add_child(cat_in_house_instance)
	
	cat_sprites.append(cat_in_house_instance)
	return cat_in_house_instance

func boot_cat(cat: Cat):
	if run_stats != null:
		run_stats.record_cat_booted(cat)
	cat.reset_bongo_noise()
	cat.reset_bamboozle_noise()
	cat.reset_gamble_2d6_effects()
	cats_inside.erase(cat)
	display_cats(cats_inside)
	refresh_ui()

func can_remove_cat_from_deck(source_cat: Cat, target: Cat) -> bool:
	return Cat.is_removable_quiet_target(source_cat, target) and cat_resources.has(target)

func can_vampire_bite(source_cat: Cat, target: Cat) -> bool:
	return Cat.is_vampire_target(source_cat, target) and cats_inside.has(target)

func vampire_bite_cat(source_cat: Cat, target: Cat) -> Dictionary:
	if not can_vampire_bite(source_cat, target):
		return {"ok": false}
	var stolen_pop: int = maxi(0, target.popularity)
	source_cat.popularity += stolen_pop
	var spawn: Cat = VampireCat.make_spawn_from(target)
	var inside_idx: int = cats_inside.find(target)
	if inside_idx != -1:
		cats_inside[inside_idx] = spawn
	var deck_idx: int = cat_resources.find(target)
	if deck_idx != -1:
		cat_resources[deck_idx] = spawn
	permanently_replaced_cats[target] = spawn
	if run_stats != null:
		run_stats.record_cat_base_pop(source_cat)
		run_stats.record_cat_base_pop(spawn)
		run_stats.record_cat_base_cash(spawn)
		run_stats.record_vampire_bite(source_cat, target)
	display_cats(cats_inside)
	refresh_ui()
	return {"ok": true, "stolen_pop": stolen_pop, "spawn": spawn}

func remove_cat_from_deck(source_cat: Cat, target: Cat) -> bool:
	if not can_remove_cat_from_deck(source_cat, target):
		return false
	if not cats_inside.has(target):
		return false
	target.reset_bongo_noise()
	target.reset_bamboozle_noise()
	target.reset_gamble_2d6_effects()
	cats_inside.erase(target)
	cat_resources.erase(target)
	if not permanently_removed_cats.has(target):
		permanently_removed_cats.append(target)
	display_cats(cats_inside)
	refresh_ui()
	return true

func can_gamble_target(source_cat: Cat, target: Cat) -> bool:
	if _pending_gamble_roll > 0:
		return Cat.is_gamble_roll_target(source_cat, target, _pending_gamble_roll) and cats_inside.has(target)
	return Cat.is_gamble_target(source_cat, target) and cats_inside.has(target)

func _has_valid_gamble_targets(source_cat: Cat, die_roll: int) -> bool:
	for cand in cats_inside:
		if Cat.is_gamble_roll_target(source_cat, cand, die_roll):
			return true
	return false

func gamble_boot_highest_cat(source_cat: Cat = null, source_node: Node = null) -> Cat:
	var tied: Array[Cat] = Cat.pick_highest_pop_cash_cats(cats_inside, cat_tower_size)
	if tied.is_empty():
		return null
	var victim: Cat = tied[randi() % tied.size()]
	var victim_sprite = _find_sprite_for_cat(victim)
	var boot_from = to_local(source_node.get_sprite_center_global()) if (is_instance_valid(source_node) and source_node.has_method("get_sprite_center_global")) else Vector2(200, 500)
	var boot_to = to_local(victim_sprite.get_sprite_center_global()) if (is_instance_valid(victim_sprite) and victim_sprite.has_method("get_sprite_center_global")) else boot_from + Vector2(100, 0)
	var boot_tex: Texture2D = victim_sprite.get_current_frame_texture() if (is_instance_valid(victim_sprite) and victim_sprite.has_method("get_current_frame_texture")) else null
	if run_stats != null:
		run_stats.record_gamble_delete(victim, source_cat)
	boot_cat(victim)
	$Sounds/Kick.play()
	_play_boot_animation(source_cat, boot_from, boot_to, boot_tex)
	return victim

func _play_gamble_roll_animation(
	source_cat: Cat,
	source_node: Node,
	forced_roll: int = -1
) -> void:
	var pre_roll: int = (randi() % Cat.GAMBLE_DIE_SIDES) + 1 if forced_roll < 1 else clampi(forced_roll, 1, Cat.GAMBLE_DIE_SIDES)
	var base_outcome: String = Cat.get_gamble_roll_outcome(pre_roll)
	var will_fizzle: bool = (pre_roll >= Cat.GAMBLE_POP_1_ROLL) and not _has_valid_gamble_targets(source_cat, pre_roll)
	var visual_outcome: String = "fizzle" if will_fizzle else base_outcome
	var from_pt: Vector2 = to_local(source_node.get_sprite_center_global()) if (is_instance_valid(source_node) and source_node.has_method("get_sprite_center_global")) else Vector2(400, 500)
	var speed_scale: float = clampf(score_animation_delay / 0.50, 0.25, 1.35) if score_animation_delay > 0.0 else 0.22
	var roll_dur: float = 0.96 * speed_scale
	var hold_dur: float = 0.95 * speed_scale
	_active_gamble_rolls += 1
	$EndDayButton.disabled = true
	_update_next_cat_button()
	if is_instance_valid(source_node) and source_node.has_method("play_link_pop"):
		source_node.play_link_pop(Color("#FACC15"), 0.35)
	$Sounds/Fish.play()
	var fx = CatAbilityEffects.create_gamble_die(from_pt, from_pt, pre_roll, visual_outcome, 0, null, roll_dur, hold_dur)
	add_child(fx)
	var source_ref = weakref(source_node)
	fx.impact.connect(func():
		_active_gamble_rolls = maxi(0, _active_gamble_rolls - 1)
		if not is_inside_tree():
			return
		var live_source = source_ref.get_ref()
		if pre_roll == Cat.GAMBLE_BOOT_ROLL:
			var booted_cat = gamble_boot_highest_cat(source_cat, live_source)
			if run_stats != null:
				run_stats.record_ability_use(source_cat)
			_log_house_action("use_ability", {
				"source_cat": source_cat.name if source_cat != null else "Gambler Cat",
				"ability": Cat.AbilityType.keys()[Cat.AbilityType.GAMBLE],
				"die_roll": pre_roll,
				"outcome": "boot",
				"target_cat": booted_cat.name if booted_cat != null else "",
			})
			if _active_gamble_rolls == 0 and _pending_gamble_roll == 0 and not ending_day and not day_over and not bust_salvage_active:
				$EndDayButton.disabled = false
			refresh_ui()
		elif pre_roll == Cat.GAMBLE_NOISE_ROLL:
			var starting_trouble: int = trouble
			var nd: int = source_cat.apply_gamble_noise() if source_cat != null else 0
			if starting_trouble == 1 and source_cat != null and not source_cat.silenced:
				$CatTower.show_trouble_exclamation()
			if run_stats != null and source_cat != null and not source_cat.silenced and starting_trouble + nd >= GameConstants.MAX_NOISE:
				run_stats.record_cat_bust(source_cat)
			$Sounds/Alert.play()
			if is_instance_valid(live_source) and live_source.has_method("play_link_pop"):
				live_source.play_link_pop(Color("#EF4444"), 0.45)
			if run_stats != null:
				run_stats.record_ability_use(source_cat)
			_log_house_action("use_ability", {
				"source_cat": source_cat.name if source_cat != null else "Gambler Cat",
				"ability": Cat.AbilityType.keys()[Cat.AbilityType.GAMBLE],
				"die_roll": pre_roll,
				"outcome": "noise",
				"target_cat": source_cat.name if source_cat != null else "",
			})
			if _active_gamble_rolls == 0 and _pending_gamble_roll == 0 and not ending_day and not day_over and not bust_salvage_active:
				$EndDayButton.disabled = false
			refresh_ui()
		else:
			if not _has_valid_gamble_targets(source_cat, pre_roll):
				if run_stats != null:
					run_stats.record_ability_use(source_cat)
				_log_house_action("use_ability", {
					"source_cat": source_cat.name if source_cat != null else "Gambler Cat",
					"ability": Cat.AbilityType.keys()[Cat.AbilityType.GAMBLE],
					"die_roll": pre_roll,
					"outcome": "fizzle",
				})
				if _active_gamble_rolls == 0 and _pending_gamble_roll == 0 and not ending_day and not day_over and not bust_salvage_active:
					$EndDayButton.disabled = false
				refresh_ui()
				return
			$Sounds/StarSwap.play()
			_pending_gamble_roll = pre_roll
			targeting_ability = true
			_hovered_target_sprite = null
			_targeting_source_sprite = live_source if is_instance_valid(live_source) else _find_sprite_for_cat(source_cat)
			if is_instance_valid(_targeting_source_sprite) and _targeting_source_sprite.has_method("get_sprite_center_global"):
				targeted_from = to_local(_targeting_source_sprite.get_sprite_center_global())
			else:
				targeted_from = from_pt
			mouse_position = get_local_mouse_position()
			targeting_cat = source_cat
			if source_cat != null:
				source_cat.targeting_ability = true
			_update_target_highlights(source_cat)
			$ToolTip.hide_tooltip()
			_show_targeting_banner(source_cat, _targeting_source_sprite)
			if cancel_targeting_button:
				cancel_targeting_button.visible = false
			refresh_ui()
			_redraw_targeting_overlay()
	)

func _play_gamble_2d6_roll_animation(
	source_cat: Cat,
	source_node: Node,
	forced_d1: int = -1,
	forced_d2: int = -1
) -> Dictionary:
	var roll_cost: int = source_cat.get_gamble_2d6_next_cost()
	if roll_cost > total_cash:
		_reject_ability_click(source_node)
		return {"started": false}
	if roll_cost > 0:
		total_cash -= roll_cost
		$UI.set_cash(total_cash)

	var d1: int = (randi() % Cat.GAMBLE_DIE_SIDES) + 1 if forced_d1 < 1 else clampi(forced_d1, 1, Cat.GAMBLE_DIE_SIDES)
	var d2: int = (randi() % Cat.GAMBLE_DIE_SIDES) + 1 if forced_d2 < 1 else clampi(forced_d2, 1, Cat.GAMBLE_DIE_SIDES)
	var total: int = d1 + d2
	var info: Dictionary = Cat.get_gamble_2d6_outcome_info(total)
	var badge_text: String = "%d+%d = %d · %s (%s)" % [d1, d2, total, str(info["title"]), str(info["short"])]
	var from_pt: Vector2 = to_local(source_node.get_sprite_center_global()) if (is_instance_valid(source_node) and source_node.has_method("get_sprite_center_global")) else Vector2(400, 500)
	var speed_scale: float = clampf(score_animation_delay / 0.50, 0.25, 1.35) if score_animation_delay > 0.0 else 0.22
	var roll_dur: float = 0.94 * speed_scale
	var hold_dur: float = 1.05 * speed_scale

	_rolling_2d6_cats.append(source_cat)
	_active_gamble_rolls += 1
	$EndDayButton.disabled = true
	_update_next_cat_button()
	if is_instance_valid(source_node) and source_node.has_method("play_link_pop"):
		source_node.play_link_pop(Color("#38BDF8"), 0.35)
	$Sounds/Fish.play()

	var fx = CatAbilityEffects.create_gamble_2d6_dice(from_pt, d1, d2, str(info["outcome"]), badge_text, roll_dur, hold_dur)
	add_child(fx)
	var source_ref = weakref(source_node)
	fx.impact.connect(func():
		_rolling_2d6_cats.erase(source_cat)
		_active_gamble_rolls = maxi(0, _active_gamble_rolls - 1)
		if not is_inside_tree():
			return
		var live_source = source_ref.get_ref()
		var starting_trouble: int = trouble
		var res: Dictionary = source_cat.apply_gamble_2d6_roll(d1, d2) if source_cat != null else {}
		if bool(res.get("applied", false)):
			var nd: int = int(res.get("noise_delta", 0))
			if nd > 0:
				if starting_trouble + nd == GameConstants.MAX_NOISE - 1 and not source_cat.silenced:
					$CatTower.show_trouble_exclamation()
				if run_stats != null and not source_cat.silenced and starting_trouble + nd >= GameConstants.MAX_NOISE:
					run_stats.record_cat_bust(source_cat)
				$Sounds/Alert.play()
				if is_instance_valid(live_source) and live_source.has_method("play_link_pop"):
					live_source.play_link_pop(Color("#EF4444"), 0.45)
			elif bool(res.get("refresh_others", false)):
				var refreshed_sprites: Array[Node] = []
				for sprite in cat_sprites:
					var other: Cat = sprite.cat
					if other != null and other != source_cat and other.ability_type != Cat.AbilityType.GAMBLE_2D6 and other.can_be_refreshed():
						var was_used: bool = other.ability_used
						other.ability_used = false
						if was_used and other.has_active_ability():
							refreshed_sprites.append(sprite)
				if not refreshed_sprites.is_empty():
					$Sounds/Coffee.play()
					_play_coffee_refresh_animation(live_source if is_instance_valid(live_source) else source_node, refreshed_sprites)
				else:
					$Sounds/StarSwap.play()
				if is_instance_valid(live_source) and live_source.has_method("play_link_pop"):
					live_source.play_link_pop(Color("#C084FC"), 0.45)
			elif int(res.get("perm_cash_delta", 0)) > 0 or int(res.get("perm_pop_delta", 0)) > 0:
				if run_stats != null:
					if int(res.get("perm_cash_delta", 0)) > 0:
						run_stats.record_cat_base_cash(source_cat)
					if int(res.get("perm_pop_delta", 0)) > 0:
						run_stats.record_cat_base_pop(source_cat)
				if is_instance_valid(live_source) and live_source.has_method("refresh_gambler_chips"):
					live_source.refresh_gambler_chips(true)
				$Sounds/StarSwap.play()
				if is_instance_valid(live_source) and live_source.has_method("play_link_pop"):
					live_source.play_link_pop(Color("#FACC15"), 0.50)
			elif int(res.get("cash_delta", 0)) < 0:
				if is_instance_valid(live_source) and live_source.has_method("play_link_pop"):
					live_source.play_link_pop(Color("#F97316"), 0.40)
			else:
				$Sounds/StarSwap.play()
				if is_instance_valid(live_source) and live_source.has_method("play_link_pop"):
					var pcol: Color = Color("#2ECC71") if int(res.get("cash_delta", 0)) > 0 and int(res.get("pop_delta", 0)) == 0 else Color("#FACC15")
					live_source.play_link_pop(pcol, 0.42)

			if run_stats != null:
				run_stats.record_ability_use(source_cat)
			_log_house_action("use_ability", {
				"source_cat": source_cat.name if source_cat != null else "2d6 GamblerCat",
				"ability": Cat.AbilityType.keys()[Cat.AbilityType.GAMBLE_2D6],
				"d1": d1,
				"d2": d2,
				"total": total,
				"roll_cost": roll_cost,
				"outcome": str(res.get("outcome", "")),
			})
		if _active_gamble_rolls == 0 and _pending_gamble_roll == 0 and not ending_day and not day_over and not bust_salvage_active:
			$EndDayButton.disabled = false
		refresh_ui()
	)
	return {"started": true, "d1": d1, "d2": d2, "total": total, "roll_cost": roll_cost}

func can_score_and_return(source_cat: Cat, target: Cat) -> bool:
	return target != null and target != source_cat and cats_inside.has(target)

func score_and_return_cat(source_cat: Cat, target: Cat) -> Dictionary:
	if not can_score_and_return(source_cat, target):
		return {"ok": false}
	if run_stats != null:
		run_stats.record_cat_base_pop(target)
		run_stats.record_cat_base_cash(target)
	var pop: int = target.get_popularity(cats_inside, cat_tower_size)
	var cash: int = target.get_cash(cats_inside)
	if pop != 0:
		total_pop = min(GameConstants.MAX_POPULARITY, total_pop + pop)
		scored_pop += pop
	if cash != 0:
		total_cash = min(GameConstants.MAX_CASH, total_cash + cash)
		scored_cash += cash
	if run_stats != null and (pop != 0 or cash != 0):
		run_stats.record_cat_score(target, pop, cash)
	target.reset_bongo_noise()
	target.reset_bamboozle_noise()
	target.reset_gamble_2d6_effects()
	cats_inside.erase(target)
	cats_outside.append(target)
	display_cats(cats_inside)
	refresh_ui()
	return {"ok": true, "pop": pop, "cash": cash}
	
func show_next_cat(source_node: Node = null):
	if next_cat == null and not cats_outside.is_empty():
		if has_node("UI") and $UI.has_method("hide_stat_tooltip"):
			$UI.hide_stat_tooltip()
		next_cat = get_next_cat()
		var cat_in_house_instance = cat_in_house.instantiate()
		cat_in_house_instance.cat = next_cat
		cat_in_house_instance.hide_overlay_badges = true
		door_cat = cat_in_house_instance
		$Door.get_node("DoorCat").add_child(door_cat)
		_refresh_peek_card_details(next_cat)
		var kick_btn: Control = $Door/DoorButton
		var door_cat_ctrl: Control = $Door/DoorCat
		if is_instance_valid(_peek_admit_btn):
			_peek_admit_btn.visible = true
		kick_btn.visible = true
		if is_instance_valid(_peek_card):
			if _peek_tween != null and _peek_tween.is_valid():
				_peek_tween.kill()
			var peek_center: Vector2 = _peek_card.position + _peek_card.size * 0.5
			_peek_card.visible = true
			_peek_card.pivot_offset = _peek_card.size * 0.5
			kick_btn.pivot_offset = peek_center - kick_btn.position
			door_cat_ctrl.pivot_offset = peek_center - door_cat_ctrl.position
			_peek_card.scale = Vector2(0.84, 0.84)
			kick_btn.scale = Vector2(0.84, 0.84)
			door_cat_ctrl.scale = Vector2(0.84, 0.84)
			_peek_tween = create_tween()
			_peek_tween.set_parallel(true)
			_peek_tween.tween_property(_peek_card, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_peek_tween.tween_property(kick_btn, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_peek_tween.tween_property(door_cat_ctrl, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if is_instance_valid(source_node):
			_play_peek_animation(source_node)
		refresh_ui()
	
# Used to pick a cat from outside
func pick_cat():
	if not cats_outside.is_empty():
		view_deck(true)

func _spawn_cat_link_effect(source_node: Node, target_node: Node, curve_bias: float = 1.0) -> Node2D:
	if not is_instance_valid(source_node) or not is_instance_valid(target_node):
		return null
	var link_style = CatLinkEffect.style_for_cat(source_node.cat)
	var cfg = CatLinkEffect.get_style_config(link_style)
	var flash_col: Color = cfg["cat_flash"]
	var travel = _get_effective_link_travel()
	var hold = maxf(0.55, score_animation_delay * 0.72)
	if score_animation_delay < 0.2:
		hold = maxf(0.08, score_animation_delay * 1.6)
	var fade = minf(0.35, maxf(0.05, score_animation_delay * 0.4))

	if source_node.has_method("play_link_pop"):
		source_node.play_link_pop(flash_col, maxf(0.45, travel + 0.25))

	var from_pt = to_local(source_node.get_sprite_center_global())
	var to_pt = to_local(target_node.get_sprite_center_global())
	var fx = CatLinkEffect.new()
	fx.add_to_group("cat_link_effects")
	fx.setup(from_pt, to_pt, link_style, travel, hold, fade, curve_bias)
	add_child(fx)

	var target_ref = weakref(target_node)
	var target_cat: Cat = target_node.cat
	fx.arrived.connect(func():
		if not is_inside_tree():
			return
		if is_instance_valid(_link_chime_player):
			_link_chime_player.pitch_scale = cfg["chime_pitch"]
			_link_chime_player.play()
		var live_target = target_ref.get_ref()
		if live_target == null or not is_instance_valid(live_target):
			live_target = _find_sprite_for_cat(target_cat)
		if is_instance_valid(live_target) and live_target.has_method("play_link_pop"):
			live_target.play_link_pop(flash_col, maxf(0.45, score_animation_delay * 0.45))
		var score_lead = minf(0.18, travel * 0.52)
		await get_tree().create_timer(score_lead).timeout
		if not is_inside_tree() or day_over:
			return
		var score_target = target_ref.get_ref()
		if score_target == null or not is_instance_valid(score_target):
			score_target = _find_sprite_for_cat(target_cat)
		if is_instance_valid(score_target):
			score_cat(score_target, score_animation_delay)
	)
	return fx

func score_next_cat(source_cat_node: Node = null, curve_bias: float = 1.0, from_extra_chain: bool = false):
	var cat_in_house = open_door(null, from_extra_chain)
	if cat_in_house:
		if is_instance_valid(source_cat_node):
			_spawn_cat_link_effect(source_cat_node, cat_in_house, curve_bias)
		else:
			score_cat(cat_in_house, score_animation_delay)

func star_swap(cat: Cat) -> bool:
	# Get a random cat outside with the opposite star status.
	var candidates: Array[Cat] = []
	for outside_cat in cats_outside:
		if outside_cat.star != cat.star:
			candidates.append(outside_cat)
	if candidates.is_empty():
		return false

	var index = cats_inside.find(cat)
	if index == -1:
		return false

	var outside_cat: Cat = candidates.pick_random()
	var noise_without_swapped: int = 0
	for c in cats_inside:
		if c != null and c != cat and not c.silenced:
			noise_without_swapped += c.trouble
	cat.reset_bongo_noise()
	cat.reset_bamboozle_noise()
	cats_outside.erase(outside_cat)
	cats_outside.append(cat)
	cats_inside[index] = outside_cat
	outside_cat.on_enter()
	if outside_cat.ability_type == Cat.AbilityType.SET_NOISE_TWO and not outside_cat.silenced:
		outside_cat.apply_bongo_enter_noise(noise_without_swapped)
	elif outside_cat.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE and not outside_cat.silenced:
		outside_cat.apply_bamboozle_enter_noise(noise_without_swapped)
		if noise_without_swapped + outside_cat._bamboozle_entered_trouble >= GameConstants.MAX_NOISE and outside_cat._bamboozle_entered_trouble > 0:
			bamboozled_bust = true
	display_cats(cats_inside)
	return true
	
func _play_witch_buff_animation(source_node: Node, target_node: Node, dbz_breakthrough: bool = false, dbz_stage: int = 0) -> void:
	if not is_instance_valid(target_node):
		return
	var to_pt = to_local(target_node.get_sprite_center_global())
	var from_pt = to_local(source_node.get_sprite_center_global()) if is_instance_valid(source_node) else to_pt
	var travel = minf(0.34, maxf(0.03, score_animation_delay))
	var hold = maxf(0.22, minf(0.90, score_animation_delay * 0.72))
	if is_instance_valid(source_node) and source_node.has_method("play_link_pop"):
		source_node.play_link_pop(Color("#A855F7"), maxf(0.40, travel + 0.2))
	var target_ref = weakref(target_node)
	var fx = CatAbilityEffects.create_witch_spell(from_pt, to_pt, travel, hold)
	add_child(fx)
	fx.impact.connect(func():
		if not is_inside_tree():
			return
		var live_target = target_ref.get_ref()
		if live_target != null and is_instance_valid(live_target):
			if live_target.has_method("refresh_dbz_aura"):
				live_target.refresh_dbz_aura()
			if dbz_breakthrough:
				var bt_pos = to_local(live_target.get_sprite_center_global())
				var bt_pop = live_target.cat.popularity if live_target.cat != null else 4
				add_child(CatPassiveEffects.create_dbz_aura(bt_pos, bt_pop, 0.88, true, dbz_stage))
				if live_target.has_method("play_dbz_breakthrough_flash"):
					live_target.play_dbz_breakthrough_flash(dbz_stage)
			elif live_target.has_method("play_link_pop"):
				live_target.play_link_pop(Color("#C084FC"), maxf(0.50, hold * 0.65))
	)

func _play_photographer_animation(source_node: Node, target_node: Node) -> void:
	$Sounds/Camera.play()
	if not is_instance_valid(target_node):
		return
	var to_pt = to_local(target_node.get_sprite_center_global())
	var from_pt = to_local(source_node.get_sprite_center_global()) if is_instance_valid(source_node) else to_pt
	if is_instance_valid(source_node) and source_node.has_method("play_link_pop"):
		source_node.play_link_pop(Color("#FFF7E8"), 0.35)
	var snap_tex: Texture2D = target_node.get_current_frame_texture() if target_node.has_method("get_current_frame_texture") else null
	var snap_dur = minf(0.16, maxf(0.03, score_animation_delay))
	var hold_dur = maxf(0.20, minf(1.45, score_animation_delay * 1.05))
	var target_ref = weakref(target_node)
	var target_cat: Cat = target_node.cat
	# Commit the photographed score immediately so HUD, View Shop, and fast follow-up
	# actions (Fetch, Boot, View Shop, End Day / Win Game) never see stale values or lose Cash.
	var scored: Dictionary = _apply_cat_score_immediately(target_cat)
	var scored_p: int = int(scored["pop"])
	var scored_c: int = int(scored["cash"])
	var fx = CatAbilityEffects.create_photo_flash(from_pt, to_pt, snap_tex, snap_dur, hold_dur, scored_p, scored_c, true)
	add_child(fx)
	fx.impact.connect(func():
		if not is_inside_tree():
			return
		var live_target = target_ref.get_ref()
		if live_target == null or not is_instance_valid(live_target):
			live_target = _find_sprite_for_cat(target_cat)
		if not is_instance_valid(live_target):
			return
		if live_target.has_method("play_link_pop"):
			live_target.play_link_pop(Color("#FFFFFF"), 0.38)
		_play_score_cat_animations(live_target, target_cat, scored_p, scored_c, score_animation_delay)
	)

func _play_coffee_refresh_animation(source_node: Node, refreshed_sprites: Array[Node]) -> void:
	var from_pt = to_local(source_node.get_sprite_center_global()) if is_instance_valid(source_node) else Vector2(200, 500)
	if is_instance_valid(source_node) and source_node.has_method("play_link_pop"):
		source_node.play_link_pop(Color("#F5C542"), 0.45)
	var hold = maxf(0.22, minf(0.68, score_animation_delay * 0.55))
	var steam_fx = CatAbilityEffects.create_coffee_steam(from_pt, hold)
	add_child(steam_fx)

	var travel = minf(0.38, maxf(0.03, score_animation_delay))
	var stagger = 0.06
	for i in range(refreshed_sprites.size()):
		var target_sp = refreshed_sprites[i]
		if not is_instance_valid(target_sp):
			continue
		var to_pt = to_local(target_sp.get_sprite_center_global())
		var cup_ref = weakref(target_sp)
		var cup_fx = CatAbilityEffects.create_coffee_cup(from_pt, to_pt, travel, hold, float(i) * stagger)
		add_child(cup_fx)
		cup_fx.impact.connect(func():
			if not is_inside_tree():
				return
			if is_instance_valid(_link_chime_player):
				_link_chime_player.pitch_scale = 1.50
				_link_chime_player.play()
			var live_sp = cup_ref.get_ref()
			if live_sp != null and is_instance_valid(live_sp) and live_sp.has_method("play_caffeine_jitter"):
				live_sp.play_caffeine_jitter(Color("#F5C542"), 0.55)
		)

func _find_sprite_for_cat(target: Cat) -> Node:
	for sp in cat_sprites:
		if is_instance_valid(sp) and sp.cat == target:
			return sp
	return null

func _play_boot_animation(caster_cat: Cat, caster_pos: Vector2, target_pos: Vector2, target_tex: Texture2D) -> void:
	var boot_kind = CatExtraEffects.boot_kind_for_cat(caster_cat)
	var fx = CatExtraEffects.create_boot(boot_kind, caster_pos, target_pos, target_tex, 0.62)
	add_child(fx)
	var new_caster_sp = _find_sprite_for_cat(caster_cat)
	if is_instance_valid(new_caster_sp) and new_caster_sp.has_method("play_link_pop"):
		var col = Color("#3B82F6")
		if boot_kind == CatExtraEffects.EffectKind.BOOT_HERO:
			col = Color("#F5C542")
		elif boot_kind == CatExtraEffects.EffectKind.BOOT_KNIFE:
			col = Color("#EF4444")
		elif boot_kind == CatExtraEffects.EffectKind.BOOT_WATERGUN:
			col = Color("#38BDF8")
		new_caster_sp.play_link_pop(col, 0.35)

func _play_tnr_remove_animation(caster_cat: Cat, caster_pos: Vector2, target_pos: Vector2, target_tex: Texture2D) -> void:
	var fx = CatExtraEffects.create_tnr_release(caster_pos, target_pos, target_tex, 0.72)
	add_child(fx)
	var new_caster_sp = _find_sprite_for_cat(caster_cat)
	if is_instance_valid(new_caster_sp) and new_caster_sp.has_method("play_link_pop"):
		new_caster_sp.play_link_pop(Color("#34D399"), 0.40)

func _play_bug_catch_animation(caster_cat: Cat, caster_pos: Vector2, target_pos: Vector2, target_tex: Texture2D, scored_p: int, scored_c: int) -> void:
	var fx = CatExtraEffects.create_bug_catch(caster_pos, target_pos, target_tex, scored_p, scored_c, 0.72)
	add_child(fx)
	var new_caster_sp = _find_sprite_for_cat(caster_cat)
	if is_instance_valid(new_caster_sp) and new_caster_sp.has_method("play_link_pop"):
		new_caster_sp.play_link_pop(Color("#5CE1A8"), 0.40)

func _play_kirby_copy_animation(kirby_sprite: Node, target_sprite: Node) -> void:
	if not is_instance_valid(kirby_sprite):
		return
	var k_pos = to_local(kirby_sprite.get_sprite_center_global())
	var t_pos = to_local(target_sprite.get_sprite_center_global()) if is_instance_valid(target_sprite) else k_pos + Vector2(120, 0)
	var inhale_dur = 0.46
	var hold_dur = 0.42
	var fx = CatExtraEffects.create_kirby_inhale(k_pos, t_pos, inhale_dur, hold_dur)
	add_child(fx)
	if kirby_sprite.has_method("play_kirby_inhale_squash"):
		kirby_sprite.play_kirby_inhale_squash(inhale_dur)
	if is_instance_valid(target_sprite) and target_sprite.has_method("play_link_pop"):
		target_sprite.play_link_pop(Color("#F472B6"), inhale_dur)
	var kirby_ref = weakref(kirby_sprite)
	fx.impact.connect(func():
		if not is_inside_tree():
			return
		if is_instance_valid(_link_chime_player):
			_link_chime_player.pitch_scale = 1.42
			_link_chime_player.play()
		var live_kirby = kirby_ref.get_ref()
		if live_kirby != null and is_instance_valid(live_kirby) and live_kirby.has_method("play_link_pop"):
			var pop_col = Color("#C78BE8") if (live_kirby.cat is CopyCatScript) else Color("#FF85C0")
			live_kirby.play_link_pop(pop_col, 0.45)
	)

func _play_ditto_transform_animation(copy_sprite: Node, target_sprite: Node) -> void:
	if not is_instance_valid(copy_sprite):
		return
	var c_pos = to_local(copy_sprite.get_sprite_center_global())
	var t_pos = to_local(target_sprite.get_sprite_center_global()) if is_instance_valid(target_sprite) else c_pos + Vector2(120, 0)
	var morph_dur = 0.28
	var hold_dur = 0.36
	var fx = CatExtraEffects.create_ditto_transform(c_pos, t_pos, morph_dur, hold_dur)
	add_child(fx)

	var target_scene: PackedScene = null
	if copy_sprite.cat != null:
		var eff = copy_sprite.cat.get_effective_cat()
		if eff != null and eff.animated_sprite != null:
			target_scene = eff.animated_sprite
	if target_scene == null and is_instance_valid(target_sprite) and target_sprite.cat != null:
		target_scene = target_sprite.cat.animated_sprite

	if copy_sprite.has_method("play_ditto_transform"):
		copy_sprite.play_ditto_transform(target_scene, morph_dur)
	elif copy_sprite.has_method("apply_ditto_form"):
		copy_sprite.apply_ditto_form(target_scene)

	if is_instance_valid(target_sprite) and target_sprite.has_method("play_link_pop"):
		target_sprite.play_link_pop(Color("#CB8EEB"), 0.32)

	fx.impact.connect(func():
		if not is_inside_tree():
			return
		if is_instance_valid(_link_chime_player):
			_link_chime_player.pitch_scale = 1.32
			_link_chime_player.play()
	)

func _play_trampoline_swap_animation(caster_cat: Cat, slot_idx: int, slot_pos: Vector2, old_tex: Texture2D) -> void:
	if slot_idx < 0 or slot_idx >= cat_sprites.size():
		return
	var new_sp = cat_sprites[slot_idx]
	var to_star = is_instance_valid(new_sp) and new_sp.cat != null and new_sp.cat.star
	var fx = CatExtraEffects.create_trampoline_swap(slot_pos, old_tex, to_star, 0.68)
	add_child(fx)
	if is_instance_valid(new_sp):
		if new_sp.has_method("play_drop_in_animation"):
			new_sp.play_drop_in_animation(175.0, 0.28)
		new_sp.flash_highlight(Color("#F5C542") if to_star else Color("#FFF7E8"), 0.45)
		_play_entry_passive_animations(new_sp.cat, new_sp, trouble > 0)
	var caster_sp = _find_sprite_for_cat(caster_cat)
	if is_instance_valid(caster_sp) and caster_sp.has_method("play_link_pop"):
		caster_sp.play_link_pop(Color("#F59E0B"), 0.35)

func _play_silence_animation(source_node: Node, silenced_sprites: Array[Node]) -> void:
	var origin = to_local(source_node.get_sprite_center_global()) if is_instance_valid(source_node) else Vector2(200, 500)
	if is_instance_valid(source_node) and source_node.has_method("play_link_pop"):
		source_node.play_link_pop(Color("#5EEAD4"), 0.45)
	var pts: Array[Vector2] = []
	for sp in silenced_sprites:
		if is_instance_valid(sp):
			pts.append(to_local(sp.get_sprite_center_global()))
			sp.flash_highlight(Color(0.37, 0.92, 0.83, 0.8), 0.55)
	var fx = CatExtraEffects.create_silence_wave(origin, pts, 0.82)
	add_child(fx)

func _play_maracas_shake_animation(source_node: Node) -> void:
	if not is_instance_valid(source_node):
		return
	var pos = to_local(source_node.get_sprite_center_global())
	if source_node.has_method("play_caffeine_jitter"):
		source_node.play_caffeine_jitter(Color("#2ECC71"), 0.50)
	var hold = maxf(0.24, minf(0.82, score_animation_delay * 0.65))
	var fx = CatAbilityEffects.create_maracas_shake(pos, hold)
	add_child(fx)

func _play_fetch_animation(source_cat: Cat, source_node: Node, admitted_node: Node) -> void:
	if not is_instance_valid(admitted_node):
		return
	var to_pt = to_local(admitted_node.get_sprite_center_global())
	var from_pt = to_local(source_node.get_sprite_center_global()) if is_instance_valid(source_node) else (to_pt + Vector2(-180, -40))
	var fetch_kind = CatExtraEffects.fetch_kind_for_cat(source_cat)
	var fx = CatExtraEffects.create_fetch(fetch_kind, from_pt, to_pt, 0.32, 0.42)
	add_child(fx)
	var col = Color("#38BDF8")
	if fetch_kind == CatExtraEffects.EffectKind.FETCH_LASER:
		col = Color("#EF4444")
	elif fetch_kind == CatExtraEffects.EffectKind.FETCH_VINE:
		col = Color("#4ADE80")
	if is_instance_valid(source_node) and source_node.has_method("play_link_pop"):
		source_node.play_link_pop(col, 0.38)
	if admitted_node.has_method("play_link_pop"):
		admitted_node.play_link_pop(col, 0.45)

static func _pokemon_accent_color(pokemon_id: String) -> Color:
	match pokemon_id:
		"mew_cat":
			return Color("#F472B6")
		"pikachu_cat":
			return Color("#FACC15")
		"bulbasaur_cat":
			return Color("#4ADE80")
		"squirtle_cat":
			return Color("#38BDF8")
		"eevee_cat":
			return Color("#FDE68A")
		"charmander_cat":
			return Color("#FB923C")
		_:
			return Color("#EF4444")

func summon_pokemon_cat(source_node: Node = null, forced_pokemon_id: String = "") -> Node:
	if day_over or ending_day or len(cats_inside) >= cat_tower_size:
		return null
	var chosen_id: String = forced_pokemon_id if not forced_pokemon_id.is_empty() else POKEMON_POOL.pick_random()
	var res = load("res://cats/" + chosen_id + ".tres")
	if not (res is Cat):
		printerr("Failed to load Pokemon cat resource: " + chosen_id)
		return null
	var pokemon: Cat = res.duplicate(true)
	pokemon.ability_used = false
	pokemon.targeting_ability = false
	pokemon.silenced = false

	var starting_trouble = trouble
	pokemon.on_enter()
	cats_inside.append(pokemon)
	var pokemon_node = display_cat_new(pokemon, len(cats_inside) - 1)
	var poke_sp = pokemon_node.get_node_or_null("AnimatedSprite")
	var to_pt = to_local(pokemon_node.get_sprite_center_global())
	var from_pt = to_local(source_node.get_sprite_center_global()) if is_instance_valid(source_node) else (to_pt + Vector2(-140, 60))
	var accent = _pokemon_accent_color(chosen_id)
	var travel = 0.34
	var hold = 0.52
	if poke_sp != null:
		poke_sp.visible = false

	if starting_trouble == 1 and pokemon.trouble == 1:
		$Sounds/Alert.play()
		$CatTower.show_trouble_exclamation()
	else:
		$Sounds/StarSwap.play()

	if is_instance_valid(source_node) and source_node.has_method("play_link_pop"):
		source_node.play_link_pop(Color("#EF4444"), 0.40)
	var ball_fx = CatExtraEffects.create_pokeball_summon(from_pt, to_pt, accent, travel, hold)
	add_child(ball_fx)
	var poke_ref = weakref(pokemon_node)
	var reveal_pokemon = func():
		if not is_inside_tree():
			return
		var node = poke_ref.get_ref()
		if node != null and is_instance_valid(node):
			var sp = node.get_node_or_null("AnimatedSprite")
			if sp != null and not sp.visible:
				sp.visible = true
				node.play_enter_animation()
				if node.has_method("play_link_pop"):
					node.play_link_pop(accent, 0.48)
		if is_instance_valid(_link_chime_player):
			_link_chime_player.pitch_scale = 1.32
			_link_chime_player.play()
	ball_fx.impact.connect(reveal_pokemon)
	ball_fx.tree_exiting.connect(func():
		var node = poke_ref.get_ref()
		if node != null and is_instance_valid(node):
			var sp = node.get_node_or_null("AnimatedSprite")
			if sp != null:
				sp.visible = true
	)

	_play_entry_passive_animations(pokemon, pokemon_node, starting_trouble > 0)
	refresh_ui()
	return pokemon_node

func _play_peek_animation(source_node: Node) -> void:
	if not is_instance_valid(source_node):
		return
	var from_pt = to_local(source_node.get_sprite_center_global())
	var door_pt = to_local($Door.get_node("DoorCat").global_position + Vector2(95, 70))
	var peek_kind = CatExtraEffects.peek_kind_for_cat(source_node.cat)
	var fx = CatExtraEffects.create_peek(peek_kind, from_pt, door_pt, 0.48)
	add_child(fx)
	var col = Color("#34D399") if peek_kind == CatExtraEffects.EffectKind.PEEK_SPY else Color("#F59E0B")
	if source_node.has_method("play_link_pop"):
		source_node.play_link_pop(col, 0.36)

func _play_entry_passive_animations(cat: Cat, cat_node: Node, had_active_noise: bool) -> void:
	if cat == null or not is_instance_valid(cat_node):
		return
	var pos = to_local(cat_node.get_sprite_center_global())
	if cat.trouble < 0 and had_active_noise:
		var hush = CatExtraEffects.create_hush_ring(pos, 0.58)
		add_child(hush)
		cat_node.flash_highlight(Color("#5EEAD4"), 0.48)
	if cat.is_quantum():
		var is_alive = bool(cat.get("alive"))
		var q_fx = CatPassiveEffects.create_quantum_reveal(pos, is_alive, 0.72)
		add_child(q_fx)
		cat_node.flash_highlight(Color("#F5C542") if is_alive else Color("#2ECC71"), 0.50)
	if cat.has_power_bounce():
		var prev_pop: int = cat.popularity - 1
		var is_breakthrough: bool = cat.is_dbz_cat() and SuperSaiyanScript.is_breakthrough_popularity(prev_pop, cat.popularity)
		var dbz_stage: int = cat.get_dbz_power_stage()
		var dbz_fx = CatPassiveEffects.create_dbz_aura(pos, cat.popularity, 0.88 if is_breakthrough else 0.62, is_breakthrough, dbz_stage)
		add_child(dbz_fx)
		if cat_node.has_method("refresh_dbz_aura"):
			cat_node.refresh_dbz_aura()
		if is_breakthrough and cat_node.has_method("play_dbz_breakthrough_flash"):
			cat_node.play_dbz_breakthrough_flash(dbz_stage)
		elif cat_node.has_method("play_link_pop"):
			cat_node.play_link_pop(Color("#F5C542"), 0.45)
	if cat.ability_type == Cat.AbilityType.SET_NOISE_TWO and cat.trouble > 0 and not cat.silenced:
		if cat.trouble >= 2 and cat_node.has_method("play_caffeine_jitter"):
			cat_node.play_caffeine_jitter(Color("#EF4444"), 0.48)
		elif cat_node.has_method("play_link_pop"):
			cat_node.play_link_pop(Color("#EF4444"), 0.40)

func _play_synergy_accent_for(cat_node: Variant, is_cash_phase: bool) -> void:
	if not is_instance_valid(cat_node) or cat_node.cat == null:
		return
	var c: Cat = cat_node.cat
	var lower = c.get_effective_cat().name.to_lower()
	var syn_kind = -1
	if not is_cash_phase:
		var eff_pop = c.get_popularity(cats_inside, cat_tower_size)
		if lower.contains("rave") and eff_pop > c.popularity:
			syn_kind = CatPassiveEffects.PassiveKind.SYNERGY_RAVE
		elif lower.contains("catjam") and eff_pop >= c.popularity + 2:
			syn_kind = CatPassiveEffects.PassiveKind.SYNERGY_CATJAM
		elif lower.contains("popcorn") and eff_pop > c.popularity:
			syn_kind = CatPassiveEffects.PassiveKind.SYNERGY_POPCORN
		elif lower.contains("clown") and eff_pop > c.popularity:
			syn_kind = CatPassiveEffects.PassiveKind.SYNERGY_CLOWN
		elif lower.contains("stretch") and eff_pop > c.popularity:
			syn_kind = CatPassiveEffects.PassiveKind.SYNERGY_STRETCH
	else:
		var eff_cash = c.get_cash(cats_inside)
		if lower.contains("dj") and eff_cash > c.cash:
			syn_kind = CatPassiveEffects.PassiveKind.SYNERGY_DJ
	if syn_kind != -1:
		var pos = to_local(cat_node.get_sprite_center_global())
		var dur = maxf(0.22, minf(0.82, score_animation_delay * 0.72))
		var fx = CatPassiveEffects.create_synergy(syn_kind, pos, dur)
		add_child(fx)

func _on_click_cat(cat: Cat, cat_object):
	if bust_salvage_active and not bust_salvage_resolving:
		if is_instance_valid(cat_object) and cat_object.is_valid_target() and cat != null:
			if _is_salvage_touch_mode():
				if _touch_salvage_preview_sprite != cat_object:
					_select_touch_salvage_preview(cat_object)
					return
			_resolve_bust_salvage_pick(cat, cat_object)
		return
	if teleporting or ending_day or day_over or _active_gamble_rolls > 0:
		return
	# We are actively targeting an ability, use on clicked cat.
	if targeting_ability:
		print(targeting_cat.name + ' is using ' + str(targeting_cat.ability_type) + ' on ' + cat.name)
		var caster_sprite = _targeting_source_sprite
		var log_src_name: String = targeting_cat.name
		var log_ab_name: String = Cat.AbilityType.keys()[targeting_cat.ability_type]
		var log_target_name: String = cat.name
		var ab_succeeded: bool = false
		var ab_counted_day_trigger: bool = false
		
		match targeting_cat.ability_type:
			Cat.AbilityType.BOOT:
				var boot_caster = targeting_cat
				var boot_from = to_local(caster_sprite.get_sprite_center_global()) if is_instance_valid(caster_sprite) else Vector2(200, 500)
				var boot_to = to_local(cat_object.get_sprite_center_global()) if is_instance_valid(cat_object) else boot_from + Vector2(100, 0)
				var boot_tex: Texture2D = cat_object.get_current_frame_texture() if (is_instance_valid(cat_object) and cat_object.has_method("get_current_frame_texture")) else null
				boot_cat(cat)
				$Sounds/Kick.play()
				targeting_cat.ability_used = true
				ab_succeeded = true
				_play_boot_animation(boot_caster, boot_from, boot_to, boot_tex)
			Cat.AbilityType.BOOT_RANDOM_ADJACENT:
				if Cat.is_adjacent_boot_target(targeting_cat, cat, cats_inside):
					var boot_caster = targeting_cat
					var boot_from = to_local(caster_sprite.get_sprite_center_global()) if is_instance_valid(caster_sprite) else Vector2(200, 500)
					var boot_to = to_local(cat_object.get_sprite_center_global()) if is_instance_valid(cat_object) else boot_from + Vector2(100, 0)
					var boot_tex: Texture2D = cat_object.get_current_frame_texture() if (is_instance_valid(cat_object) and cat_object.has_method("get_current_frame_texture")) else null
					boot_cat(cat)
					if run_stats != null:
						run_stats.record_hangry_boot(boot_caster)
					$Sounds/Kick.play()
					ab_succeeded = true
					_play_boot_animation(boot_caster, boot_from, boot_to, boot_tex)
			Cat.AbilityType.SCORE_CAT:
				targeting_cat.ability_used = true
				ab_succeeded = true
				_play_photographer_animation(caster_sprite, cat_object)
			Cat.AbilityType.BUFF_CAT:
				targeting_cat.ability_used = true
				ab_succeeded = true
				var prev_buff_pop: int = cat.popularity
				cat.popularity += 1
				var dbz_bt: bool = cat.is_dbz_cat() and SuperSaiyanScript.is_breakthrough_popularity(prev_buff_pop, cat.popularity)
				var dbz_st: int = cat.get_dbz_power_stage() if cat.is_dbz_cat() else 0
				if is_instance_valid(cat_object) and cat_object.has_method("refresh_dbz_aura"):
					cat_object.refresh_dbz_aura()
				if run_stats != null:
					run_stats.record_cat_base_pop(cat)
				$Sounds/BuffCat.play()
				_play_witch_buff_animation(caster_sprite, cat_object, dbz_bt, dbz_st)
			Cat.AbilityType.VAMPIRE_BITE:
				var vb_res: Dictionary = vampire_bite_cat(targeting_cat, cat)
				if bool(vb_res.get("ok", false)):
					targeting_cat.ability_used = true
					ab_succeeded = true
					$Sounds/BuffCat.play()
				else:
					targeting_cat.ability_used = false
			Cat.AbilityType.STAR_SWAP:
				var swap_idx = cats_inside.find(cat)
				var swap_pos = to_local(cat_object.get_sprite_center_global()) if is_instance_valid(cat_object) else Vector2(400, 400)
				var old_tex: Texture2D = cat_object.get_current_frame_texture() if (is_instance_valid(cat_object) and cat_object.has_method("get_current_frame_texture")) else null
				if star_swap(cat):
					targeting_cat.ability_used = true
					ab_succeeded = true
					$Sounds/StarSwap.play()
					_play_trampoline_swap_animation(targeting_cat, swap_idx, swap_pos, old_tex)
				else:
					targeting_cat.ability_used = false
			Cat.AbilityType.COPY_CAT:
				var had_noise_before_copy = trouble > 0
				var trouble_before_copy = trouble
				if targeting_cat.has_method("copy_from") and targeting_cat.copy_from(cat):
					ab_succeeded = true
					_day_abilities_triggered += 1
					ab_counted_day_trigger = true
					if run_stats != null:
						var copied_src: String = str(targeting_cat.get("copied_from_name")) if ("copied_from_name" in targeting_cat) else cat.name
						run_stats.record_copy_species(targeting_cat, copied_src)
						run_stats.record_cat_base_pop(targeting_cat)
						run_stats.record_cat_base_cash(targeting_cat)
					$Sounds/BuffCat.play()
					if targeting_cat.ability_type == Cat.AbilityType.SET_NOISE_TWO and not targeting_cat.silenced:
						targeting_cat.apply_bongo_enter_noise(trouble_before_copy)
					elif targeting_cat.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE and not targeting_cat.silenced:
						targeting_cat.apply_bamboozle_enter_noise(trouble_before_copy)
						if trouble_before_copy + targeting_cat._bamboozle_entered_trouble >= GameConstants.MAX_NOISE and targeting_cat._bamboozle_entered_trouble > 0:
							bamboozled_bust = true
					if not targeting_cat.silenced and targeting_cat.trouble > 0 and trouble_before_copy < GameConstants.MAX_NOISE - 1 and trouble_before_copy + targeting_cat.trouble == GameConstants.MAX_NOISE - 1:
						$Sounds/Alert.play()
						$CatTower.show_trouble_exclamation()
					if run_stats != null and not targeting_cat.silenced:
						if targeting_cat.trouble < 0 and trouble_before_copy > 0:
							run_stats.record_noise_cancelled(targeting_cat, mini(trouble_before_copy, -targeting_cat.trouble))
						elif trouble_before_copy + targeting_cat.trouble >= GameConstants.MAX_NOISE:
							run_stats.record_cat_bust(targeting_cat)
					var kirby_sp = _find_sprite_for_cat(targeting_cat)
					if is_instance_valid(kirby_sp):
						kirby_sp.update_ability_icon()
						if targeting_cat is CopyCatScript:
							_play_ditto_transform_animation(kirby_sp, cat_object)
						else:
							_play_kirby_copy_animation(kirby_sp, cat_object)
						if targeting_cat.is_dbz_cat():
							var copy_st: int = targeting_cat.get_dbz_power_stage()
							if kirby_sp.has_method("refresh_dbz_aura"):
								kirby_sp.refresh_dbz_aura()
							add_child(CatPassiveEffects.create_dbz_aura(
								to_local(kirby_sp.get_sprite_center_global()),
								targeting_cat.popularity,
								0.84 if copy_st >= 1 else 0.56,
								copy_st >= 1,
								copy_st
							))
						if targeting_cat.trouble < 0 and had_noise_before_copy:
							var hush = CatExtraEffects.create_hush_ring(to_local(kirby_sp.get_sprite_center_global()), 0.58)
							add_child(hush)
						if targeting_cat.ability_type == Cat.AbilityType.EXTRA:
							extra_cat(1, kirby_sp)
							targeting_cat.ability_used = true
						elif targeting_cat.ability_type == Cat.AbilityType.EXTRA_2:
							extra_cat(2, kirby_sp)
							targeting_cat.ability_used = true
				else:
					targeting_cat.ability_used = false
			Cat.AbilityType.REMOVE_CAT:
				var tnr_caster = targeting_cat
				var tnr_from = to_local(caster_sprite.get_sprite_center_global()) if is_instance_valid(caster_sprite) else Vector2(200, 500)
				var tnr_to = to_local(cat_object.get_sprite_center_global()) if is_instance_valid(cat_object) else tnr_from + Vector2(100, 0)
				var tnr_tex: Texture2D = cat_object.get_current_frame_texture() if (is_instance_valid(cat_object) and cat_object.has_method("get_current_frame_texture")) else null
				if remove_cat_from_deck(tnr_caster, cat):
					$Sounds/StarSwap.play()
					targeting_cat.ability_used = true
					ab_succeeded = true
					_play_tnr_remove_animation(tnr_caster, tnr_from, tnr_to, tnr_tex)
				else:
					targeting_cat.ability_used = false
			Cat.AbilityType.GAMBLE:
				var g_caster = targeting_cat
				if not can_gamble_target(g_caster, cat):
					_reject_ability_click(cat_object)
					return
				var roll_used: int = _pending_gamble_roll
				var prev_pop_g: int = cat.popularity
				var g_res: Dictionary = g_caster.apply_gamble_buff_to_target(cat, roll_used)
				if bool(g_res.get("applied", false)):
					_pending_gamble_roll = 0
					ab_succeeded = true
					var g_out: String = str(g_res.get("outcome", ""))
					if g_out == "pop_1":
						if is_instance_valid(cat_object) and cat_object.has_method("refresh_dbz_aura"):
							cat_object.refresh_dbz_aura()
						if run_stats != null:
							run_stats.record_cat_base_pop(cat)
						$Sounds/BuffCat.play()
						if cat.is_dbz_cat() and SuperSaiyanScript.is_breakthrough_popularity(prev_pop_g, cat.popularity):
							_play_witch_buff_animation(caster_sprite, cat_object, true, cat.get_dbz_power_stage())
						elif is_instance_valid(cat_object) and cat_object.has_method("play_link_pop"):
							cat_object.play_link_pop(Color("#FACC15"), 0.45)
					else:
						if run_stats != null:
							run_stats.record_cat_base_cash(cat)
						if is_instance_valid(cat_object) and cat_object.has_method("refresh_gambler_chips"):
							cat_object.refresh_gambler_chips(true)
						$Sounds/StarSwap.play()
						if is_instance_valid(cat_object) and cat_object.has_method("play_link_pop"):
							var pop_col: Color = Color("#FACC15") if g_out == "double" else Color("#2ECC71")
							cat_object.play_link_pop(pop_col, 0.45)
					if _active_gamble_rolls == 0 and not ending_day and not day_over and not bust_salvage_active:
						$EndDayButton.disabled = false
			Cat.AbilityType.SCORE_AND_RETURN:
				var bc_caster = targeting_cat
				var bc_from = to_local(caster_sprite.get_sprite_center_global()) if is_instance_valid(caster_sprite) else Vector2(200, 500)
				var bc_to = to_local(cat_object.get_sprite_center_global()) if is_instance_valid(cat_object) else bc_from + Vector2(100, 0)
				var bc_tex: Texture2D = cat_object.get_current_frame_texture() if (is_instance_valid(cat_object) and cat_object.has_method("get_current_frame_texture")) else null
				var bc_res: Dictionary = score_and_return_cat(bc_caster, cat)
				if bool(bc_res.get("ok", false)):
					$Sounds/Fish.play()
					if (int(bc_res.get("pop", 0)) != 0 or int(bc_res.get("cash", 0)) != 0) and is_instance_valid(_link_chime_player):
						_link_chime_player.pitch_scale = 1.42
						_link_chime_player.play()
					targeting_cat.ability_used = true
					ab_succeeded = true
					_play_bug_catch_animation(bc_caster, bc_from, bc_to, bc_tex, int(bc_res.get("pop", 0)), int(bc_res.get("cash", 0)))
				else:
					targeting_cat.ability_used = false

		if ab_succeeded:
			if not ab_counted_day_trigger:
				_day_abilities_triggered += 1
			if run_stats != null:
				run_stats.record_ability_use(targeting_cat)
			_log_house_action("use_ability", {
				"source_cat": log_src_name,
				"ability": log_ab_name,
				"target_cat": log_target_name,
			})

		targeting_cat.targeting_ability = false
		targeting_cat = null
		_targeting_source_sprite = null
		targeting_ability = false
		_hovered_target_sprite = null
		_clear_target_highlights()
		if is_instance_valid(_targeting_banner):
			_targeting_banner.visible = false
		if cancel_targeting_button:
			cancel_targeting_button.visible = false
		$ToolTip.hide_tooltip()
		refresh_ui()
		_redraw_targeting_overlay()
		return
	
	if not cat.has_active_ability():
		return
	print('===>' + cat.name + ' using ability' + cat.AbilityType.keys()[cat.ability_type])
	
	# We are trying to use a cat's ability.
	if cat.targeted_ability():
		if cat.ability_type == Cat.AbilityType.BOOT_RANDOM_ADJACENT and Cat.get_adjacent_cats(cat, cats_inside).is_empty():
			_reject_ability_click(cat_object)
			return
		print(cat.name + ' is targeting an ability')
		targeting_ability = true
		_hovered_target_sprite = null
		_targeting_source_sprite = cat_object
		if is_instance_valid(cat_object) and cat_object.has_method("get_sprite_center_global"):
			targeted_from = to_local(cat_object.get_sprite_center_global())
		else:
			targeted_from = get_local_mouse_position()
		mouse_position = get_local_mouse_position()
		targeting_cat = cat
		cat_object.cat.targeting_ability = true
		_update_target_highlights(cat)
		$ToolTip.hide_tooltip()
		_show_targeting_banner(cat, cat_object)
		refresh_ui()
		_redraw_targeting_overlay()
		return
	
	var untargeted_payload: Dictionary = {
		"source_cat": cat.name,
		"ability": Cat.AbilityType.keys()[cat.ability_type],
	}
	var should_log_untargeted: bool = true
	var untargeted_counted_day_trigger: bool = false
	match cat.ability_type:
		Cat.AbilityType.PEEK:
			if next_cat != null or cats_outside.is_empty():
				_reject_ability_click(cat_object)
				return
			show_next_cat(cat_object)
			if next_cat != null:
				untargeted_payload["target_cat"] = next_cat.name
		Cat.AbilityType.FETCH:
			if len(cats_inside) >= cat_tower_size or cats_outside.is_empty():
				_reject_ability_click(cat_object)
				return
			should_log_untargeted = false
			targeting_cat = cat
			_fetching_source_cat = cat
			_fetching_source_sprite = cat_object
			pick_cat()
		Cat.AbilityType.TELEPORT:
			_day_abilities_triggered += 1
			if run_stats != null:
				run_stats.record_ability_use(cat)
			_log_house_action("use_ability", untargeted_payload)
			should_log_untargeted = false
			cat.ability_used = true
			teleporting = true
			door_can_be_opened = false
			timer_cancelled = true
			_update_next_cat_button()
			while not cats_inside.is_empty():
				var c = cats_inside.front()
				c.reset_bongo_noise()
				c.reset_bamboozle_noise()
				c.reset_gamble_2d6_effects()
				cats_outside.append(c)
				cats_inside.erase(c)
			
			$Sounds/TransporterSound.play()
			for cat_in_house in cat_sprites:
				cat_in_house.transporter_animation(teleport_duration)
			
			await get_tree().create_timer(teleport_duration).timeout
			if not is_inside_tree():
				return
				
			display_cats(cats_inside)
			teleporting = false
			door_can_be_opened = true
			timer_cancelled = false
			refresh_ui()
		Cat.AbilityType.REFRESH_CATS:
			$Sounds/Coffee.play()
			var refreshed_sprites: Array[Node] = []
			for sprite in cat_sprites:
				var c: Cat = sprite.cat
				# Can't refresh Barista Cats or Maracas Cats.
				if c.can_be_refreshed():
					var was_used = c.ability_used
					var was_2d6_spent = c.has_gamble_2d6_spent_rolls()
					c.ability_used = false
					if was_2d6_spent:
						c.reset_gamble_2d6_cost()
					if (was_used or was_2d6_spent) and c.has_active_ability():
						refreshed_sprites.append(sprite)
			if run_stats != null and refreshed_sprites.size() > 0:
				run_stats.record_barista_refresh(cat, refreshed_sprites.size())
			untargeted_payload["refreshed_count"] = refreshed_sprites.size()
			_play_coffee_refresh_animation(cat_object, refreshed_sprites)
		Cat.AbilityType.SILENCE_CATS:
			$Sounds/Shh.play()
			var silenced_sprites: Array[Node] = []
			var noise_silenced: int = 0
			var newly_silenced_noisy_cats: int = 0
			for sprite in cat_sprites:
				var c: Cat = sprite.cat
				if c.is_silenceable():
					if not c.silenced:
						silenced_sprites.append(sprite)
						if c.trouble > 0:
							noise_silenced += c.trouble
							newly_silenced_noisy_cats += 1
					c.silenced = true
			cat.apply_librarian_silence_penalty(newly_silenced_noisy_cats)
			if run_stats != null and noise_silenced > 0:
				run_stats.record_noise_cancelled(cat, noise_silenced)
			untargeted_payload["silenced_count"] = silenced_sprites.size()
			untargeted_payload["pop_penalty"] = newly_silenced_noisy_cats
			_play_silence_animation(cat_object, silenced_sprites)
		Cat.AbilityType.SCORE_NEXT_CAT:
			if not can_open_door():
				_reject_ability_click(cat_object)
				return
			_day_abilities_triggered += 1
			untargeted_counted_day_trigger = true
			score_next_cat(cat_object)
		Cat.AbilityType.SUMMON_POKEMON:
			if len(cats_inside) >= cat_tower_size:
				_reject_ability_click(cat_object)
				return
			_day_abilities_triggered += 1
			untargeted_counted_day_trigger = true
			var poke_node = summon_pokemon_cat(cat_object)
			if poke_node != null and "cat" in poke_node and poke_node.cat != null:
				untargeted_payload["target_cat"] = poke_node.cat.name
		Cat.AbilityType.SHAKE_MARACAS:
			var starting_trouble = trouble
			if not cat.apply_maracas_shake():
				_reject_ability_click(cat_object)
				return
			if is_instance_valid(_maracas_sound_player):
				_maracas_sound_player.play()
			if starting_trouble == 1 and cat.trouble > 0 and not cat.silenced:
				$Sounds/Alert.play()
				$CatTower.show_trouble_exclamation()
			if run_stats != null and not cat.silenced and starting_trouble + cat.trouble >= GameConstants.MAX_NOISE:
				run_stats.record_cat_bust(cat)
				run_stats.record_maracas_bust(cat)
			_play_maracas_shake_animation(cat_object)
		Cat.AbilityType.GAMBLE:
			if cats_inside.size() < 2:
				_reject_ability_click(cat_object)
				return
			should_log_untargeted = false
			_day_abilities_triggered += 1
			cat.ability_used = true
			_play_gamble_roll_animation(cat, cat_object)
			refresh_ui()
			return
		Cat.AbilityType.GAMBLE_2D6:
			if cat in _rolling_2d6_cats or total_cash < cat.get_gamble_2d6_next_cost():
				_reject_ability_click(cat_object)
				return
			should_log_untargeted = false
			_day_abilities_triggered += 1
			_play_gamble_2d6_roll_animation(cat, cat_object)
			refresh_ui()
			return
		_:
			should_log_untargeted = false
			printerr("Unimplemented cat ability for " + cat.name + " : " + str(cat.ability_type))
	if should_log_untargeted:
		if not untargeted_counted_day_trigger:
			_day_abilities_triggered += 1
		if run_stats != null:
			run_stats.record_ability_use(cat)
		_log_house_action("use_ability", untargeted_payload)
	cat.ability_used = true
	refresh_ui()

func _reject_ability_click(cat_object: Node) -> void:
	if is_instance_valid(cat_object) and cat_object.has_method("play_link_pop"):
		cat_object.play_link_pop(Color("#EF4444"), 0.30)
	
const BUST_PROB_EPS := 1e-12
const _BUST_NOISE_FIXED := 0
const _BUST_NOISE_QUANTUM := 1
const _BUST_NOISE_BONGO := 2
const _BUST_NOISE_BAMBOOZLE := 3

func calculate_trouble_chance() -> float:
	var trouble_count: float = 0.0
	for cat in cats_outside:
		if cat != null:
			trouble_count += cat.get_enter_noise_chance(trouble)
	return trouble_count

static func _solve_bust_dp(
	noise: int,
	pending: int,
	spots: int,
	rem: int,
	counts: PackedInt32Array,
	b_kind: PackedInt32Array,
	b_val: PackedInt32Array,
	b_extra: PackedInt32Array,
	can_int_key: bool,
	memo: Dictionary
) -> Array:
	if pending <= 0 or rem <= 0:
		return [0.0, 0.0]
	if spots <= 0:
		return [0.0, 1.0]

	var k: int = counts.size()
	var has_extra: bool = false
	var total_pos: int = 0
	var bongo_cnt: int = 0
	var has_bamb: bool = false
	var has_direct_at_two: bool = false
	for i in range(k):
		var c: int = counts[i]
		if c <= 0:
			continue
		if b_extra[i] > 0:
			has_extra = true
		var kind: int = b_kind[i]
		if kind == _BUST_NOISE_FIXED:
			if b_val[i] > 0:
				total_pos += b_val[i] * c
				has_direct_at_two = true
		elif kind == _BUST_NOISE_QUANTUM:
			total_pos += c
			has_direct_at_two = true
		elif kind == _BUST_NOISE_BONGO:
			bongo_cnt += c
		elif kind == _BUST_NOISE_BAMBOOZLE:
			has_bamb = true
			has_direct_at_two = true

	if pending == 1 and not has_extra:
		var nb: float = 0.0
		for i in range(k):
			var c: int = counts[i]
			if c <= 0:
				continue
			var kind: int = b_kind[i]
			if kind == _BUST_NOISE_FIXED:
				if noise + b_val[i] >= GameConstants.MAX_NOISE:
					nb += float(c)
			elif kind == _BUST_NOISE_QUANTUM:
				if noise + 1 >= GameConstants.MAX_NOISE:
					nb += 0.5 * float(c)
			elif kind == _BUST_NOISE_BAMBOOZLE:
				if noise == Cat.BAMBOOZLE_TRIGGER_NOISE:
					nb += float(c)
		return [nb / float(rem), 0.0]

	var can_noise_bust: bool = false
	if noise >= GameConstants.MAX_NOISE - 1:
		can_noise_bust = has_direct_at_two
	else:
		var max_after_bongo: int = mini(Cat.BONGO_TARGET_NOISE, noise + Cat.BONGO_MAX_ENTER_NOISE * bongo_cnt) if bongo_cnt > 0 else noise
		can_noise_bust = (max_after_bongo + total_pos >= GameConstants.MAX_NOISE) or (has_bamb and max_after_bongo + total_pos >= Cat.BAMBOOZLE_TRIGGER_NOISE)

	if pending > spots and rem > spots and not can_noise_bust:
		return [0.0, 1.0]
	if not can_noise_bust:
		if rem <= spots:
			return [0.0, 0.0]
		if not has_extra and pending <= spots:
			return [0.0, 0.0]

	var key: Variant
	if can_int_key and noise >= -16 and noise <= 15 and pending < 64:
		var packed: int = (noise + 16) | (pending << 5)
		var shift: int = 11
		for i in range(k):
			packed |= (counts[i] << shift)
			shift += 6
		key = packed
	else:
		var parts: PackedStringArray = PackedStringArray()
		parts.resize(k + 2)
		parts[0] = str(noise)
		parts[1] = str(pending)
		for i in range(k):
			parts[i + 2] = str(counts[i])
		key = ",".join(parts)

	if memo.has(key):
		return memo[key]

	var tot_n: float = 0.0
	var tot_o: float = 0.0
	var inv_rem: float = 1.0 / float(rem)
	var rem_after: int = rem - 1
	var spots_after: int = spots - 1

	for i in range(k):
		var c: int = counts[i]
		if c <= 0:
			continue
		var p: float = float(c) * inv_rem
		var kind: int = b_kind[i]
		var extra: int = b_extra[i]
		counts[i] = c - 1

		if kind == _BUST_NOISE_QUANTUM:
			for step in range(2):
				var w: float = p * 0.5
				var nnoise: int = noise + step
				if nnoise >= GameConstants.MAX_NOISE:
					tot_n += w
				else:
					var npending: int = pending - 1
					if extra > 0:
						var added: int = mini(extra, rem_after)
						if added > spots_after:
							tot_o += w
							continue
						npending += added
					if npending > 0 and rem_after > 0:
						if spots_after <= 0:
							tot_o += w
						else:
							var sub: Array = _solve_bust_dp(nnoise, npending, spots_after, rem_after, counts, b_kind, b_val, b_extra, can_int_key, memo)
							tot_n += w * float(sub[0])
							tot_o += w * float(sub[1])
		else:
			var nnoise: int = noise
			if kind == _BUST_NOISE_FIXED:
				nnoise = noise + b_val[i]
			elif kind == _BUST_NOISE_BONGO:
				nnoise = noise + clampi(Cat.BONGO_TARGET_NOISE - noise, 0, Cat.BONGO_MAX_ENTER_NOISE)
			elif kind == _BUST_NOISE_BAMBOOZLE:
				nnoise = noise + (1 if noise == Cat.BAMBOOZLE_TRIGGER_NOISE else 0)
			if nnoise >= GameConstants.MAX_NOISE:
				tot_n += p
			else:
				var npending: int = pending - 1
				var immediate_ov: bool = false
				if extra > 0:
					var added: int = mini(extra, rem_after)
					if added > spots_after:
						tot_o += p
						immediate_ov = true
					else:
						npending += added
				if not immediate_ov and npending > 0 and rem_after > 0:
					if spots_after <= 0:
						tot_o += p
					else:
						var sub: Array = _solve_bust_dp(nnoise, npending, spots_after, rem_after, counts, b_kind, b_val, b_extra, can_int_key, memo)
						tot_n += p * float(sub[0])
						tot_o += p * float(sub[1])

		counts[i] = c

	var res: Array = [tot_n, tot_o]
	memo[key] = res
	return res

static func compute_bust_breakdown(outside_cats: Array, current_trouble: int, spots_left: int) -> Dictionary:
	var valid_cats: Array[Cat] = []
	for item in outside_cats:
		if item is Cat:
			valid_cats.append(item)

	var total_outside: int = valid_cats.size()
	var res: Dictionary = {
		"total_prob": 0.0,
		"noise_prob": 0.0,
		"overflow_prob": 0.0,
		"direct_noise_prob": 0.0,
		"chain_noise_prob": 0.0,
		"direct_overflow_prob": 0.0,
		"chain_overflow_prob": 0.0,
		"current_trouble": current_trouble,
		"spots_left": maxi(0, spots_left),
		"cats_outside_count": total_outside,
		"fixed_noisy_count": 0,
		"schrodinger_count": 0,
		"bongo_count": 0,
		"bamboozle_count": 0,
		"quiet_count": 0,
		"extra1_count": 0,
		"extra2_count": 0,
		"show_bust_mode": false,
	}

	if current_trouble >= GameConstants.MAX_NOISE or spots_left <= 0:
		return res
	if total_outside <= 0:
		res["show_bust_mode"] = (current_trouble == GameConstants.MAX_NOISE - 1)
		return res

	var bucket_index: Dictionary = {}
	var b_kind: PackedInt32Array = PackedInt32Array()
	var b_val: PackedInt32Array = PackedInt32Array()
	var b_extra: PackedInt32Array = PackedInt32Array()
	var counts: PackedInt32Array = PackedInt32Array()

	for c in valid_cats:
		var kind: int = _BUST_NOISE_FIXED
		var val: int = 0
		if not c.silenced:
			if c.is_quantum():
				kind = _BUST_NOISE_QUANTUM
				res["schrodinger_count"] = int(res["schrodinger_count"]) + 1
			elif c.ability_type == Cat.AbilityType.SET_NOISE_TWO:
				kind = _BUST_NOISE_BONGO
				res["bongo_count"] = int(res["bongo_count"]) + 1
			elif c.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE:
				kind = _BUST_NOISE_BAMBOOZLE
				res["bamboozle_count"] = int(res["bamboozle_count"]) + 1
			else:
				val = c.trouble
				if val > 0:
					res["fixed_noisy_count"] = int(res["fixed_noisy_count"]) + 1
				elif val < 0:
					res["quiet_count"] = int(res["quiet_count"]) + 1

		var extra: int = 0
		if c.ability_type == Cat.AbilityType.EXTRA:
			extra = 1
			res["extra1_count"] = int(res["extra1_count"]) + 1
		elif c.ability_type == Cat.AbilityType.EXTRA_2:
			extra = 2
			res["extra2_count"] = int(res["extra2_count"]) + 1

		var bkey: String = "%d:%d:%d" % [kind, val, extra]
		if bucket_index.has(bkey):
			var idx: int = int(bucket_index[bkey])
			counts[idx] = counts[idx] + 1
		else:
			var idx: int = counts.size()
			bucket_index[bkey] = idx
			b_kind.append(kind)
			b_val.append(val)
			b_extra.append(extra)
			counts.append(1)

	var k: int = counts.size()
	var max_cnt: int = 0
	for i in range(k):
		if counts[i] > max_cnt:
			max_cnt = counts[i]
	var can_int_key: bool = (k <= 8 and max_cnt < 64)

	var memo: Dictionary = {}
	var direct_noise_prob: float = 0.0
	var chain_noise_prob: float = 0.0
	var direct_overflow_prob: float = 0.0
	var chain_overflow_prob: float = 0.0
	var inv_total: float = 1.0 / float(total_outside)
	var rem_after: int = total_outside - 1
	var spots_after: int = spots_left - 1

	for i in range(k):
		var c: int = counts[i]
		if c <= 0:
			continue
		var p: float = float(c) * inv_total
		var kind: int = b_kind[i]
		var extra: int = b_extra[i]
		counts[i] = c - 1

		if kind == _BUST_NOISE_QUANTUM:
			for step in range(2):
				var w: float = p * 0.5
				var nnoise: int = current_trouble + step
				if nnoise >= GameConstants.MAX_NOISE:
					direct_noise_prob += w
				elif extra > 0:
					var added: int = mini(extra, rem_after)
					if added > spots_after:
						direct_overflow_prob += w
					elif added > 0 and rem_after > 0:
						var sub: Array = _solve_bust_dp(nnoise, added, spots_after, rem_after, counts, b_kind, b_val, b_extra, can_int_key, memo)
						chain_noise_prob += w * float(sub[0])
						chain_overflow_prob += w * float(sub[1])
		else:
			var nnoise: int = current_trouble
			if kind == _BUST_NOISE_FIXED:
				nnoise = current_trouble + b_val[i]
			elif kind == _BUST_NOISE_BONGO:
				nnoise = current_trouble + clampi(Cat.BONGO_TARGET_NOISE - current_trouble, 0, Cat.BONGO_MAX_ENTER_NOISE)
			elif kind == _BUST_NOISE_BAMBOOZLE:
				nnoise = current_trouble + (1 if current_trouble == Cat.BAMBOOZLE_TRIGGER_NOISE else 0)
			if nnoise >= GameConstants.MAX_NOISE:
				direct_noise_prob += p
			elif extra > 0:
				var added: int = mini(extra, rem_after)
				if added > spots_after:
					direct_overflow_prob += p
				elif added > 0 and rem_after > 0:
					var sub: Array = _solve_bust_dp(nnoise, added, spots_after, rem_after, counts, b_kind, b_val, b_extra, can_int_key, memo)
					chain_noise_prob += p * float(sub[0])
					chain_overflow_prob += p * float(sub[1])

		counts[i] = c

	var noise_prob: float = clampf(direct_noise_prob + chain_noise_prob, 0.0, 1.0)
	var overflow_prob: float = clampf(direct_overflow_prob + chain_overflow_prob, 0.0, 1.0)
	var total_prob: float = clampf(noise_prob + overflow_prob, 0.0, 1.0)
	res["direct_noise_prob"] = clampf(direct_noise_prob, 0.0, 1.0)
	res["chain_noise_prob"] = clampf(chain_noise_prob, 0.0, 1.0)
	res["direct_overflow_prob"] = clampf(direct_overflow_prob, 0.0, 1.0)
	res["chain_overflow_prob"] = clampf(chain_overflow_prob, 0.0, 1.0)
	res["noise_prob"] = noise_prob
	res["overflow_prob"] = overflow_prob
	res["total_prob"] = total_prob
	res["show_bust_mode"] = (total_prob > BUST_PROB_EPS) or (current_trouble == GameConstants.MAX_NOISE - 1)
	return res

func calculate_bust_breakdown() -> Dictionary:
	var open_spots: int = 0 if house_full else maxi(0, cat_tower_size - cats_inside.size())
	return compute_bust_breakdown(cats_outside, int(trouble), open_spots)

func calculate_bust_chance() -> float:
	return float(calculate_bust_breakdown().get("total_prob", 0.0))
	
func update_stats():
	if day_over:
		return
	trouble = 0
	var earned_pop = 0
	var earned_cash = 0
	var stars = 0
	for cat in cats_inside:
		if cat != null:
			if not cat.silenced:
				trouble += cat.trouble
			earned_pop += cat.get_popularity(cats_inside, cat_tower_size)
			earned_cash += cat.get_cash(cats_inside)
			if cat.star:
				stars += 1
			
	$UI.update_stats(total_pop, total_cash, earned_pop, earned_cash, day)
	$UI.set_house_indicators(trouble, stars, cats_inside.size(), cat_tower_size)
	$CatTower.set_trouble(trouble)
	$UI.update_trouble_chance(calculate_trouble_chance(), len(cats_outside))
	_refresh_scenario_breadcrumb()
	if has_node("ViewShop") and $ViewShop.visible and $ViewShop.has_method("update_budget_summary"):
		$ViewShop.update_budget_summary(total_pop, earned_pop, total_cash, earned_cash, false, day < GameConstants.MAX_DAYS)
	_update_end_day_button(stars, earned_pop, earned_cash)
	
	if trouble >= GameConstants.MAX_NOISE:
		lose_day(true)
	elif house_full:
		lose_day(false)

func _format_cat_salvage_stats(cat: Cat) -> String:
	if cat == null:
		return "0 P"
	var p: int = cat.get_popularity(cats_inside, cat_tower_size)
	var c: int = cat.get_cash(cats_inside)
	var parts: Array[String] = []
	if p != 0:
		parts.append(("+%d P" % p) if p > 0 else ("%d P" % p))
	if c != 0:
		parts.append(("+$%d Cash" % c) if c > 0 else ("-$%d Cash" % abs(c)))
	if parts.is_empty():
		return "0 P · $0 Cash"
	return " · ".join(parts)

func _is_salvage_touch_mode() -> bool:
	return _last_input_was_touch or UIStyle.is_mobile_web()

func _make_dashed_pill_overlay(line_color: Color, radius: float = 18.0) -> Control:
	var overlay := Control.new()
	overlay.name = "DashedBorderOverlay"
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(func():
		var sz := overlay.size
		if sz.x < 8.0 or sz.y < 8.0:
			return
		var r := minf(radius, minf(sz.x, sz.y) * 0.5 - 1.5)
		var inset := 1.5
		var pts: PackedVector2Array = PackedVector2Array()
		var segs_per_corner := 6
		var corners := [
			[Vector2(sz.x - inset - r, inset + r), -PI * 0.5, 0.0],
			[Vector2(sz.x - inset - r, sz.y - inset - r), 0.0, PI * 0.5],
			[Vector2(inset + r, sz.y - inset - r), PI * 0.5, PI],
			[Vector2(inset + r, inset + r), PI, PI * 1.5],
		]
		for c_info in corners:
			var center: Vector2 = c_info[0]
			var a0: float = c_info[1]
			var a1: float = c_info[2]
			for s in range(segs_per_corner + 1):
				var ang := lerpf(a0, a1, float(s) / float(segs_per_corner))
				pts.append(center + Vector2(cos(ang), sin(ang)) * r)
		if pts.size() < 2:
			return
		pts.append(pts[0])
		var dash_len := 7.0
		var gap_len := 5.0
		var drawing := true
		var rem := dash_len
		for i in range(pts.size() - 1):
			var p0 := pts[i]
			var p1 := pts[i + 1]
			var seg_vec := p1 - p0
			var seg_len := seg_vec.length()
			if seg_len <= 0.001:
				continue
			var dir := seg_vec / seg_len
			var pos := 0.0
			while pos < seg_len:
				var step := minf(rem, seg_len - pos)
				if drawing:
					overlay.draw_line(p0 + dir * pos, p0 + dir * (pos + step), line_color, 2.0, true)
				pos += step
				rem -= step
				if rem <= 0.001:
					drawing = not drawing
					rem = dash_len if drawing else gap_len
	)
	overlay.resized.connect(overlay.queue_redraw)
	return overlay

func _style_bust_badge(badge: PanelContainer, lbl: Label, text: String, kind: String) -> void:
	if not is_instance_valid(badge) or not is_instance_valid(lbl):
		return
	lbl.text = text
	var dash: Control = badge.get_node_or_null("DashedBorderOverlay")
	var card: Panel = badge.get_parent() as Panel
	match kind:
		"saved":
			badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CASH_PILL_BG, UIStyle.CASH_PILL_BORDER, 18, 2, 0, 14, 6))
			lbl.add_theme_color_override("font_color", UIStyle.CASH_PILL_INK)
			lbl.add_theme_font_size_override("font_size", 16)
			if is_instance_valid(dash):
				dash.visible = false
			if is_instance_valid(card):
				card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.CASH_PILL_BORDER, 18, 3, 12, 0, 0))
		"gameover":
			badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.SURFACE_COCOA, UIStyle.NOISE_COLOR, 18, 2, 0, 14, 6))
			lbl.add_theme_color_override("font_color", UIStyle.CREAM_BG)
			lbl.add_theme_font_size_override("font_size", 16)
			if is_instance_valid(dash):
				dash.visible = false
			if is_instance_valid(card):
				card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.NOISE_COLOR, 18, 3, 12, 0, 0))
		_:
			# Calm non-button dashed amber status tag (never mimics clickable TargetingBanner Cancel button)
			badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FEF3C7"), Color(0.788, 0.510, 0.0, 0.0), 18, 0, 0, 14, 6))
			lbl.add_theme_color_override("font_color", Color("#7A4A00"))
			lbl.add_theme_font_size_override("font_size", 15)
			if is_instance_valid(dash):
				dash.visible = true
				dash.queue_redraw()
			if is_instance_valid(card):
				card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, Color("#C98200"), 18, 3, 12, 0, 0))

func _find_best_salvage_sprite() -> Node:
	var best_sp: Node = null
	var best_score: float = -INF
	for sp in cat_sprites:
		if not is_instance_valid(sp) or sp.cat == null:
			continue
		var p: int = sp.cat.get_popularity(cats_inside, cat_tower_size)
		var c: int = sp.cat.get_cash(cats_inside)
		var val: float = float(p) + float(c) * 1.35
		if best_sp == null or val > best_score:
			best_score = val
			best_sp = sp
	return best_sp

func _build_salvage_synergy_text(cat: Cat, live_pop: int, live_cash: int) -> String:
	if cat == null:
		return ""
	if live_pop == 0 and live_cash == 0:
		if cat.star:
			return "[color=#7A4A00]★ Star Cat scores 0 P · $0 Cash on bust — consider picking a higher-scoring cat![/color]"
		return "[color=%s]0 P · $0 Cash — consider picking a higher-scoring cat on the tower.[/color]" % UIStyle.NOISE_HEX
	var parts: Array[String] = []
	var pop_diff: int = live_pop - cat.popularity
	if pop_diff != 0 and cat.ability_type != Cat.AbilityType.QUANTUM_CAT:
		var pd_str := ("+%d bonus" % pop_diff) if pop_diff > 0 else ("%d penalty" % pop_diff)
		parts.append("Pop: base %d (%s)" % [cat.popularity, pd_str])
	var cash_diff: int = live_cash - cat.cash
	if cash_diff != 0 and cat.ability_type != Cat.AbilityType.QUANTUM_CAT:
		var cd_str := ("+$%d bonus" % cash_diff) if cash_diff > 0 else ("-$%d penalty" % abs(cash_diff))
		parts.append("Cash: base $%d (%s)" % [cat.cash, cd_str])
	if not parts.is_empty():
		var col := UIStyle.CASH_HEX_ON_CREAM if (pop_diff + cash_diff) >= 0 else UIStyle.NOISE_HEX
		return "[b][color=%s]Live Synergy:[/color][/b] %s" % [col, " · ".join(parts)]
	if live_pop < 0 or live_cash < 0:
		return "[color=%s]Net negative yield — double-check before rescuing.[/color]" % UIStyle.NOISE_HEX
	if cat.has_active_ability():
		return "Active abilities are disabled on bust; only base & synergy stats score."
	var raw_desc := cat.ability_description.strip_edges()
	if not raw_desc.is_empty():
		return UIStyle.remap_bbcode_for_cream(raw_desc)
	return "Steady score rescue toward Shop upgrades."

func _refresh_salvage_card() -> void:
	if not is_instance_valid(_salvage_card):
		return
	var active_sp: Node = _hovered_salvage_sprite if is_instance_valid(_hovered_salvage_sprite) else (_touch_salvage_preview_sprite if is_instance_valid(_touch_salvage_preview_sprite) else _selected_salvage_sprite)
	if not is_instance_valid(active_sp) or active_sp.cat == null:
		active_sp = _find_best_salvage_sprite()
	if is_instance_valid(_salvage_count_label):
		_salvage_count_label.text = "%d cat%s on tower" % [cats_inside.size(), "" if cats_inside.size() == 1 else "s"]

	if bust_salvage_resolving and salvaged_cat != null:
		if is_instance_valid(_salvage_kicker_pill) and is_instance_valid(_salvage_kicker_label):
			_salvage_kicker_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CASH_PILL_BG, UIStyle.CASH_PILL_BORDER, 14, 2, 0, 12, 3))
			_salvage_kicker_label.text = "✓ SALVAGE CONFIRMED"
			_salvage_kicker_label.add_theme_color_override("font_color", UIStyle.CASH_PILL_INK)
		if is_instance_valid(_salvage_confirm_btn):
			_salvage_confirm_btn.text = "Scoring %s..." % salvaged_cat.name
			_salvage_confirm_btn.disabled = true
			UIStyle.style_button(_salvage_confirm_btn, "cream", 22, 14)
		return

	var touch_mode := _is_salvage_touch_mode()
	if is_instance_valid(_salvage_kicker_pill) and is_instance_valid(_salvage_kicker_label):
		_salvage_kicker_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FEF3C7"), Color("#C98200"), 14, 2, 0, 14, 4))
		_salvage_kicker_label.text = "SALVAGE PREVIEW · TAP A CAT" if touch_mode else "SALVAGE PREVIEW · HOVER OR CLICK"
		_salvage_kicker_label.add_theme_color_override("font_color", Color("#7A4A00"))

	if not is_instance_valid(active_sp) or active_sp.cat == null:
		return

	var c: Cat = active_sp.cat
	var lp: int = c.get_popularity(cats_inside, cat_tower_size)
	var lc: int = c.get_cash(cats_inside)
	if is_instance_valid(_salvage_portrait) and active_sp.has_method("get_current_frame_texture"):
		_salvage_portrait.texture = active_sp.get_current_frame_texture()
	if is_instance_valid(_salvage_name_label):
		_salvage_name_label.text = c.name
	if is_instance_valid(_salvage_chips_box):
		for ch in _salvage_chips_box.get_children():
			_salvage_chips_box.remove_child(ch)
			ch.queue_free()
		if c.star:
			_salvage_chips_box.add_child(_make_peek_chip("★ Star", Color("#FFE17D"), Color("#C98200"), Color("#7A4A00")))
		if lp != 0:
			var neg_p := lp < 0
			var pt := ("+%d P" % lp) if lp > 0 else ("%d P" % lp)
			_salvage_chips_box.add_child(_make_peek_chip(pt, UIStyle.NOISE_NEG_BG if neg_p else UIStyle.POP_PILL_BG, UIStyle.NOISE_NEG_BORDER if neg_p else UIStyle.POP_PILL_BORDER, UIStyle.NOISE_NEG_INK if neg_p else UIStyle.POP_PILL_INK))
		if lc != 0:
			var neg_c := lc < 0
			var ct := ("+$%d Cash" % lc) if lc > 0 else ("-$%d Cash" % abs(lc))
			_salvage_chips_box.add_child(_make_peek_chip(ct, UIStyle.NOISE_NEG_BG if neg_c else UIStyle.CASH_PILL_BG, UIStyle.NOISE_NEG_BORDER if neg_c else UIStyle.CASH_PILL_BORDER, UIStyle.NOISE_NEG_INK if neg_c else UIStyle.CASH_PILL_INK))
		if lp == 0 and lc == 0:
			_salvage_chips_box.add_child(_make_peek_chip("0 Yield", UIStyle.NOISE_NEG_BG, UIStyle.NOISE_NEG_BORDER, UIStyle.NOISE_NEG_INK))
	if is_instance_valid(_salvage_synergy_label):
		_salvage_synergy_label.text = _build_salvage_synergy_text(c, lp, lc)
	if is_instance_valid(_salvage_confirm_btn):
		var yield_str := _format_cat_salvage_stats(c)
		var is_warn := (lp + lc) <= 0
		_salvage_confirm_btn.disabled = false
		_salvage_confirm_btn.clip_text = true
		_salvage_confirm_btn.text = ("! Rescue %s (%s)" if is_warn else "✓ Rescue %s (%s)") % [c.name, yield_str]
		var btn_font := 20 if _salvage_confirm_btn.text.length() > 28 else 22
		UIStyle.style_button(_salvage_confirm_btn, "amber" if is_warn else "green", btn_font, 14)

func _select_touch_salvage_preview(cat_object: Node) -> void:
	_touch_salvage_preview_sprite = cat_object
	_selected_salvage_sprite = cat_object
	for sp in cat_sprites:
		if is_instance_valid(sp) and sp.cat != null:
			var lp: int = sp.cat.get_popularity(cats_inside, cat_tower_size)
			var lc: int = sp.cat.get_cash(cats_inside)
			if sp.has_method("set_bust_salvage_state"):
				sp.set_bust_salvage_state(true, lp == 0 and lc == 0, sp == cat_object)
	_update_bust_banner_prompt()

func _on_salvage_confirm_pressed() -> void:
	if not bust_salvage_active or bust_salvage_resolving:
		return
	var target_sp: Node = _touch_salvage_preview_sprite if is_instance_valid(_touch_salvage_preview_sprite) else (_hovered_salvage_sprite if is_instance_valid(_hovered_salvage_sprite) else _selected_salvage_sprite)
	if not is_instance_valid(target_sp) or target_sp.cat == null:
		target_sp = _find_best_salvage_sprite()
	if is_instance_valid(target_sp) and target_sp.cat != null:
		_resolve_bust_salvage_pick(target_sp.cat, target_sp)

func _update_bust_banner_prompt() -> void:
	var sub_lbl: Label = null
	var badge: PanelContainer = null
	var badge_lbl: Label = null
	if _bust_is_noise:
		sub_lbl = $TroublePanel.get_node_or_null("TroubleCard/BustSubtitle") as Label
		badge = _bust_banner_badge
		badge_lbl = _bust_banner_badge_label
	else:
		sub_lbl = _overflow_card.get_node_or_null("OverflowSubtitle") as Label if is_instance_valid(_overflow_card) else null
		badge = _overflow_banner_badge
		badge_lbl = _overflow_banner_badge_label

	if bust_salvage_resolving and salvaged_cat != null:
		if is_instance_valid(sub_lbl):
			sub_lbl.text = "Saved %s (%s)!" % [salvaged_cat.name, _format_cat_salvage_stats(salvaged_cat)]
		_style_bust_badge(badge, badge_lbl, "✓ RESCUED!", "saved")
		_refresh_salvage_card()
		return

	var preview_sp: Node = _hovered_salvage_sprite if is_instance_valid(_hovered_salvage_sprite) else _touch_salvage_preview_sprite
	if bust_salvage_active and is_instance_valid(preview_sp) and preview_sp.cat != null:
		var hc: Cat = preview_sp.cat
		var hp: int = hc.get_popularity(cats_inside, cat_tower_size)
		var hc_cash: int = hc.get_cash(cats_inside)
		if is_instance_valid(sub_lbl):
			if _is_salvage_touch_mode() and preview_sp == _touch_salvage_preview_sprite:
				sub_lbl.text = "Tap %s again or Rescue below: %s" % [hc.name, _format_cat_salvage_stats(hc)]
			else:
				sub_lbl.text = "Click %s to still score: %s" % [hc.name, _format_cat_salvage_stats(hc)]
		_style_bust_badge(badge, badge_lbl, "SALVAGE · 1 PICK", "pick")
		$UI.update_stats(total_pop, total_cash, hp, hc_cash, day)
		_refresh_salvage_card()
		return

	if bust_salvage_active:
		if is_instance_valid(sub_lbl):
			var verb := "Tap" if _is_salvage_touch_mode() else "Click"
			if _bust_is_noise and bamboozled_bust:
				sub_lbl.text = "BamboozleCat struck at 2/3 Noise! %s any 1 cat on the tower to still score." % verb
			elif _bust_is_noise:
				sub_lbl.text = "Too much Noise (3 / 3)! %s any 1 cat on the tower to still score." % verb
			else:
				sub_lbl.text = "Tower capacity exceeded! %s any 1 cat to rescue before it topples." % verb
		_style_bust_badge(badge, badge_lbl, "SALVAGE · 1 PICK", "pick")
		$UI.set_popularity(total_pop)
		$UI.set_cash(total_cash)
		$UI.set_busted(true)
		_refresh_salvage_card()

func _enter_bust_salvage_mode() -> void:
	bust_salvage_active = true
	bust_salvage_resolving = false
	salvaged_cat = null
	_hovered_salvage_sprite = null
	_touch_salvage_preview_sprite = null
	_selected_salvage_sprite = _find_best_salvage_sprite()
	for sp in cat_sprites:
		if is_instance_valid(sp) and sp.cat != null:
			var live_pop: int = sp.cat.get_popularity(cats_inside, cat_tower_size)
			var live_cash: int = sp.cat.get_cash(cats_inside)
			sp.get_node("PopularityLabel").text = str(live_pop)
			sp.get_node("CashLabel").text = str(live_cash)
			if sp.has_method("set_live_stats"):
				sp.set_live_stats(live_pop, live_cash)
			sp.interactive_in_house = false
			if sp.has_method("set_bust_salvage_state"):
				sp.set_bust_salvage_state(true, live_pop == 0 and live_cash == 0, false)
			else:
				sp.set_target_state(CatInHouseScript.TargetState.VALID)
			sp.refresh_display()
	$EndDayButton.text = "Pick 1 Cat"
	UIStyle.style_button($EndDayButton, "coral", _get_end_day_font_size(26), _get_end_day_radius())
	$EndDayButton.disabled = true
	# Replace the two stacked disabled grey rail bars with the live Salvage Preview Card
	$EndDayButton.visible = false
	$NextCatButton.visible = false
	if is_instance_valid(_salvage_card):
		_salvage_card.visible = true
	_update_bust_banner_prompt()

func _play_noise_scatter_animation(rescued_sprite: Node, duration: float) -> void:
	var dur := maxf(0.02, duration)
	var scatter_idx := 0
	for sp in cat_sprites:
		if not is_instance_valid(sp):
			continue
		if sp == rescued_sprite:
			var base_y: float = sp.position.y
			var hop_tw := create_tween()
			hop_tw.tween_property(sp, "position:y", base_y - 22.0, dur * 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			hop_tw.tween_property(sp, "position:y", base_y, dur * 0.40).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			continue
		# Send cats in the left columns leaping across the room toward the door so the flee is super visible
		var gx: float = sp.get_sprite_center_global().x if sp.has_method("get_sprite_center_global") else 220.0
		var dir: float = 1.0 if (gx < 520.0 or scatter_idx % 3 != 0) else -1.0
		var stagger: float = minf(dur * 0.24, float(scatter_idx) * minf(0.04, dur * 0.06))
		var move_dur: float = maxf(0.02, dur - stagger)
		var dx: float = dir * (480.0 + float((scatter_idx * 97) % 260))
		var hop_up: float = -90.0 - float((scatter_idx * 31) % 60)
		var drop_y: float = 140.0 + float((scatter_idx * 43) % 100)
		var start_pos: Vector2 = sp.position
		var tw := create_tween().set_parallel(true)
		tw.tween_property(sp, "position:x", start_pos.x + dx, move_dur).set_delay(stagger).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		var y_tw := create_tween()
		if stagger > 0.0:
			y_tw.tween_interval(stagger)
		y_tw.tween_property(sp, "position:y", start_pos.y + hop_up, move_dur * 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		y_tw.tween_property(sp, "position:y", start_pos.y + drop_y, move_dur * 0.68).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(sp, "rotation_degrees", dir * (26.0 + float((scatter_idx * 17) % 24)), move_dur).set_delay(stagger)
		tw.tween_property(sp, "modulate:a", 0.0, move_dur * 0.72).set_delay(stagger + move_dur * 0.28)
		scatter_idx += 1

func _resolve_bust_salvage_pick(chosen_cat: Cat, chosen_sprite: Node) -> void:
	if not bust_salvage_active or bust_salvage_resolving:
		return
	CatInHouseScript.dismiss_all_pinned_tooltips()
	bust_salvage_active = false
	bust_salvage_resolving = true
	salvaged_cat = chosen_cat
	_hovered_salvage_sprite = null
	_touch_salvage_preview_sprite = null
	_selected_salvage_sprite = chosen_sprite

	if has_node("ViewDeckButton"):
		$ViewDeckButton.disabled = true
	if has_node("ViewShopButton"):
		$ViewShopButton.disabled = true
	$EndDayButton.text = "Scoring..."
	$EndDayButton.disabled = true

	for sp in cat_sprites:
		if is_instance_valid(sp):
			sp.set_target_state(CatInHouseScript.TargetState.CASTING if sp == chosen_sprite else CatInHouseScript.TargetState.NORMAL)

	_update_bust_banner_prompt()

	if run_stats != null:
		run_stats.record_cat_base_pop(chosen_cat)
		run_stats.record_cat_base_cash(chosen_cat)
	var scored: Dictionary = _apply_cat_score_immediately(chosen_cat)
	var spop: int = int(scored.get("pop", 0))
	var scash: int = int(scored.get("cash", 0))
	if spop != 0 or scash != 0:
		_highlight_synergies_for(chosen_cat)
	$UI.set_popularity(total_pop)
	$UI.set_cash(total_cash)
	$UI.set_busted(true)

	var score_dur: float = minf(score_animation_delay, 0.85)
	var aftermath_dur: float = maxf(0.02, minf(0.95, score_animation_delay * 0.78))
	var scatter_start_ms: int = Time.get_ticks_msec()
	# On a Noise Bust, flee the other cats off the tower right as the rescued cat scores!
	if _bust_is_noise:
		_play_noise_scatter_animation(chosen_sprite, aftermath_dur)

	if spop != 0 or scash != 0:
		await _play_score_cat_animations(chosen_sprite, chosen_cat, spop, scash, score_dur)
		if not is_inside_tree():
			return
	else:
		await get_tree().create_timer(minf(0.28, score_animation_delay)).timeout
		if not is_inside_tree():
			return

	if _bust_is_noise:
		var elapsed_s: float = float(Time.get_ticks_msec() - scatter_start_ms) / 1000.0
		var rem_s: float = aftermath_dur - elapsed_s
		if rem_s > 0.01:
			await get_tree().create_timer(rem_s).timeout
	else:
		if is_instance_valid(_crash_sound_player):
			_crash_sound_player.play()
		$Sounds/Kick.play()
		$CatTower.trigger_collapse(aftermath_dur * 1.25)
		await get_tree().create_timer(aftermath_dur * 1.15).timeout

	if not is_inside_tree():
		return
	end_day()

func _finish_final_day_bust(is_noise: bool, overflow_node: Node = null) -> void:
	bust_salvage_active = false
	bust_salvage_resolving = true
	salvaged_cat = null
	if has_node("ViewDeckButton"):
		$ViewDeckButton.disabled = true
	if has_node("ViewShopButton"):
		$ViewShopButton.disabled = true
	$EndDayButton.text = "Day Ended"
	$EndDayButton.disabled = true

	var aftermath_dur: float = maxf(0.02, minf(0.95, score_animation_delay * 0.8))
	if is_noise:
		_play_noise_scatter_animation(null, aftermath_dur)
		await get_tree().create_timer(aftermath_dur).timeout
	else:
		if is_instance_valid(_crash_sound_player):
			_crash_sound_player.play()
		$Sounds/Kick.play()
		$CatTower.collapse(overflow_node)
		await get_tree().create_timer(aftermath_dur * 1.15).timeout

	if not is_inside_tree():
		return
	end_day()

func lose_day(trouble: bool):
	if day_over:
		return
	CatInHouseScript.dismiss_all_pinned_tooltips()
	if has_node("UI") and $UI.has_method("hide_stat_tooltip"):
		$UI.hide_stat_tooltip()
	day_over = true
	_bust_is_noise = trouble
	if _day_manual_draws == 1 and _day_abilities_triggered == 0 and run_stats != null:
		run_stats.record_first_cat_bust(_day_first_cat)
	# If the player busted mid-peek (e.g., via Maracas or CopyCat/Kirby), return next_cat cleanly and hide PeekCard
	if next_cat != null:
		var returned_peek := next_cat
		if not cats_outside.has(returned_peek) and not cats_inside.has(returned_peek):
			cats_outside.append(returned_peek)
		clear_next_cat()
	_update_next_cat_button()
	if targeting_ability:
		cancel_targeting()
	for sp in cat_sprites:
		if is_instance_valid(sp):
			sp.interactive_in_house = false
			sp.refresh_display()
	# Keep HUD visible on Bust so players retain Day/Banked context while inspecting Shop/Cats or picking 1 cat.
	$UI.visible = true
	$UI.set_popularity(total_pop)
	$UI.set_cash(total_cash)
	$UI.set_busted(true)
	$UI.set_tower_capacity(cats_inside.size(), cat_tower_size)
	if has_node("ViewShop") and $ViewShop.visible and $ViewShop.has_method("update_budget_summary"):
		$ViewShop.update_budget_summary(total_pop, 0, total_cash, 0, true, day < GameConstants.MAX_DAYS)
	$EndDayButton.text = "Day Ended"
	UIStyle.style_button($EndDayButton, "coral", _get_end_day_font_size(26), _get_end_day_radius())
	$EndDayButton.disabled = true
	if is_instance_valid(_end_day_keycap):
		_end_day_keycap.visible = false
	_end_day_win_styled = false

	var has_pickable_cat: bool = false
	for sp in cat_sprites:
		if is_instance_valid(sp) and sp.cat != null:
			has_pickable_cat = true
			break
	var is_final_day_bust: bool = (day >= GameConstants.MAX_DAYS) or not has_pickable_cat

	if trouble:
		var t_title = $TroublePanel.get_node_or_null("TroubleCard/BustTitle")
		var t_sub = $TroublePanel.get_node_or_null("TroubleCard/BustSubtitle")
		if bamboozled_bust:
			if t_title is Label:
				t_title.text = "BAMBOOZLED!"
			if t_sub is Label:
				t_sub.text = "BamboozleCat struck on the final day!" if is_final_day_bust else "BamboozleCat struck at 2/3 Noise! Click any 1 cat on the tower to still score."
		else:
			if t_title is Label:
				t_title.text = "You woke me up!!"
			if t_sub is Label:
				t_sub.text = "Too much Noise (3 / 3) on the final day!" if is_final_day_bust else "Too much Noise (3 / 3)! Click any 1 cat on the tower to still score."
		$TroublePanel.show()
		$TroublePanel.get_node("AnimatedSprite2D").play()
		$TroublePanel.get_node("AudioStreamPlayer").play()
		$CatTower.hide_cat()
		if is_final_day_bust:
			_style_bust_badge(_bust_banner_badge, _bust_banner_badge_label, "GAME OVER", "gameover")
			_finish_final_day_bust(true)
		else:
			_enter_bust_salvage_mode()
	else:
		var overflow_node: Node = null
		if has_cats_to_admit():
			var overflow_cat = get_next_cat()
			var inst = cat_in_house.instantiate()
			inst.cat = overflow_cat
			overflow_node = inst
		$OverflowLabel.visible = true
		if is_instance_valid(_overflow_card):
			var o_sub = _overflow_card.get_node_or_null("OverflowSubtitle")
			if o_sub is Label:
				o_sub.text = "Tower capacity exceeded on the final day!" if is_final_day_bust else "Tower capacity exceeded! Click any 1 cat to rescue before it topples."
			_overflow_card.visible = true
		if is_final_day_bust:
			_style_bust_badge(_overflow_banner_badge, _overflow_banner_badge_label, "GAME OVER", "gameover")
			_finish_final_day_bust(false, overflow_node)
		else:
			$CatTower.start_overflow_warning(overflow_node)
			_enter_bust_salvage_mode()
		
func clear_next_cat():
	if door_cat != null:
		door_cat.queue_free()
		
	# Clear Door
	next_cat = null
	door_cat = null
	if _peek_tween != null and _peek_tween.is_valid():
		_peek_tween.kill()
		_peek_tween = null
	if is_instance_valid(_peek_card):
		_peek_card.visible = false
		_peek_card.scale = Vector2.ONE
	var door_btn: Control = $Door/DoorButton
	door_btn.visible = false
	door_btn.scale = Vector2.ONE
	$Door/DoorCat.scale = Vector2.ONE
	refresh_ui()
	
func _ready():
	cats_outside = cat_resources.duplicate()
	for cat in cats_outside:
		cat.ability_used = false
		cat.targeting_ability = false
		cat.silenced = false
	
	$CatTower.create_tower(cat_tower_size)
	_link_chime_player = AudioStreamPlayer.new()
	_link_chime_player.name = "LinkChime"
	_link_chime_player.stream = LinkChimeSound
	_link_chime_player.volume_db = -9.0
	$Sounds.add_child(_link_chime_player)
	_crash_sound_player = AudioStreamPlayer.new()
	_crash_sound_player.name = "TowerCrash"
	_crash_sound_player.stream = TowerCrashSound
	_crash_sound_player.pitch_scale = 0.72
	_crash_sound_player.volume_db = 2.0
	$Sounds.add_child(_crash_sound_player)
	_maracas_sound_player = AudioStreamPlayer.new()
	_maracas_sound_player.name = "MaracasCash"
	_maracas_sound_player.stream = MaracasShakeSound
	_maracas_sound_player.volume_db = -1.0
	$Sounds.add_child(_maracas_sound_player)
	_style_house_controls()
	_setup_scenario_breadcrumb()
	_setup_scoring_banner()
	_setup_bust_banners()
	_setup_salvage_card()
	_setup_peek_card()
	_setup_targeting_overlay()
	_setup_cancel_targeting_button()
	_setup_settings_controls()
	if has_node("ViewDeck"):
		$ViewDeck.z_index = UIStyle.Z_MODAL - 10
	if has_node("ViewShop"):
		$ViewShop.z_index = UIStyle.Z_MODAL - 10
	_apply_speed_mode(_load_speed_mode(), false)
	_setup_house_background()
	refresh_ui()
	print('house_ready with ' + str(len(cats_outside)) + ' cats outside ')

func _exit_tree() -> void:
	if has_node("Settings"):
		UIStyle.set_modal_active($Settings, false)
	_flush_wall_color_to_backend()
	if has_node("/root/SaveManager") and SaveManager.wall_color_changed.is_connected(_on_saved_wall_color_changed):
		SaveManager.wall_color_changed.disconnect(_on_saved_wall_color_changed)

func _get_end_day_font_size(desktop_size: int = 26, has_payout: bool = false, is_win: bool = false) -> int:
	if not UIStyle.is_mobile_web():
		return desktop_size
	if is_win:
		return 40
	return 34 if has_payout else 38

func _get_end_day_radius() -> int:
	return 24 if UIStyle.is_mobile_web() else 18

func _make_keycap_badge(key_text: String, dark_ink: bool = false, badge_size: Vector2 = Vector2(70, 26)) -> Panel:
	var cap := Panel.new()
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.size = badge_size
	var bg := Color(0.20, 0.11, 0.02, 0.14) if dark_ink else Color(0.0, 0.0, 0.0, 0.22)
	var bd := Color(0.20, 0.11, 0.02, 0.28) if dark_ink else Color(1.0, 1.0, 1.0, 0.30)
	cap.add_theme_stylebox_override("panel", UIStyle.make_panel_style(bg, bd, 7, 1, 0, 0, 0))
	var lbl := Label.new()
	lbl.text = key_text
	lbl.position = Vector2(0.0, -1.0)
	lbl.size = Vector2(badge_size.x, badge_size.y + 1.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_color_override("font_color", UIStyle.BTN_AMBER_INK if dark_ink else Color(1.0, 1.0, 1.0, 0.94))
	lbl.add_theme_font_size_override("font_size", 13)
	var f := UIStyle.get_font()
	if f != null:
		lbl.add_theme_font_override("font", f)
	cap.add_child(lbl)
	return cap

static func _difficulty_pill_palette(diff: String) -> Dictionary:
	match diff:
		"Easy":
			return {"bg": Color("#D4F3DF"), "ink": Color("#0E4F28"), "border": Color("#1D7340")}
		"Normal":
			return {"bg": Color("#FDE8AE"), "ink": Color("#5E3A00"), "border": Color("#A86F14")}
		"Hard":
			return {"bg": Color("#FCD9B8"), "ink": Color("#7A3400"), "border": Color("#C25A12")}
		"Expert":
			return {"bg": Color("#FAD2D2"), "ink": Color("#7A1A1A"), "border": Color("#B82929")}
		"Custom":
			return {"bg": Color("#E8DDF7"), "ink": Color("#4E1D99"), "border": Color("#7C4DC9")}
		_:
			return {"bg": UIStyle.CREAM_BG_ALT, "ink": UIStyle.WOOD_DARK, "border": UIStyle.WOOD_BORDER}

func _setup_scenario_breadcrumb() -> void:
	var mobile := UIStyle.is_mobile_web()
	var bold_font := UIStyle.get_font()
	var bar_h: float = 32.0 if mobile else 36.0
	var bar_y: float = 6.0 if mobile else 12.0
	_scenario_breadcrumb = PanelContainer.new()
	_scenario_breadcrumb.name = "ScenarioBreadcrumb"
	_scenario_breadcrumb.z_index = 20
	_scenario_breadcrumb.position = Vector2(1328.0, bar_y)
	_scenario_breadcrumb.custom_minimum_size = Vector2(568.0, bar_h)
	_scenario_breadcrumb.size = Vector2(568.0, bar_h)
	_scenario_breadcrumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scenario_breadcrumb.add_theme_stylebox_override(
		"panel",
		UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 12 if mobile else 14, 2, 4, 14 if mobile else 16, 2 if mobile else 4)
	)
	add_child(_scenario_breadcrumb)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	hbox.add_theme_constant_override("separation", 10)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scenario_breadcrumb.add_child(hbox)

	_scenario_name_label = Label.new()
	_scenario_name_label.name = "ScenarioNameLabel"
	_scenario_name_label.text = "1. Classic Cat House"
	_scenario_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scenario_name_label.clip_text = true
	_scenario_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_scenario_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_scenario_name_label.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_scenario_name_label.add_theme_font_size_override("font_size", 16 if mobile else 17)
	if bold_font != null:
		_scenario_name_label.add_theme_font_override("font", bold_font)
	hbox.add_child(_scenario_name_label)

	_scenario_diff_pill = PanelContainer.new()
	_scenario_diff_pill.name = "DifficultyPill"
	_scenario_diff_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_scenario_diff_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(_scenario_diff_pill)

	_scenario_diff_label = Label.new()
	_scenario_diff_label.name = "DifficultyLabel"
	_scenario_diff_label.text = "Easy"
	_scenario_diff_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scenario_diff_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_scenario_diff_label.add_theme_font_size_override("font_size", 12 if mobile else 13)
	if bold_font != null:
		_scenario_diff_label.add_theme_font_override("font", bold_font)
	_scenario_diff_pill.add_child(_scenario_diff_label)
	$UI.visibility_changed.connect(func():
		if is_instance_valid(_scenario_breadcrumb):
			_scenario_breadcrumb.visible = $UI.visible
	)
	_refresh_scenario_breadcrumb()

func _refresh_scenario_breadcrumb() -> void:
	if not is_instance_valid(_scenario_breadcrumb):
		return
	var scen_id: int = run_stats.scenario if run_stats != null else 0
	var scen_name: String = str(GameConstants.SCENARIO_NAMES.get(scen_id, "1. Classic Cat House"))
	var scen_diff: String = str(GameConstants.SCENARIO_DIFFICULTY.get(scen_id, "Easy"))
	if is_instance_valid(_scenario_name_label):
		_scenario_name_label.text = scen_name
	if is_instance_valid(_scenario_diff_pill) and is_instance_valid(_scenario_diff_label):
		var pal := _difficulty_pill_palette(scen_diff)
		_scenario_diff_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(pal["bg"], pal["border"], 10, 2, 0, 9, 1))
		_scenario_diff_label.text = scen_diff
		_scenario_diff_label.add_theme_color_override("font_color", pal["ink"])
		_scenario_diff_pill.visible = not scen_diff.is_empty()
	_scenario_breadcrumb.visible = $UI.visible

func _setup_scoring_banner() -> void:
	_scoring_banner = PanelContainer.new()
	_scoring_banner.name = "ScoringBanner"
	_scoring_banner.visible = false
	_scoring_banner.z_index = UIStyle.Z_OVERLAY
	_scoring_banner.position = Vector2(300, 18)
	_scoring_banner.size = Vector2(720, 56)
	_scoring_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scoring_banner.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.SURFACE_COCOA, UIStyle.POP_COLOR, 28, 3, 10, 24, 8))
	add_child(_scoring_banner)

	_scoring_banner_label = Label.new()
	_scoring_banner_label.name = "ScoringBannerLabel"
	_scoring_banner_label.text = "Scoring Day..."
	_scoring_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scoring_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_scoring_banner_label.add_theme_color_override("font_color", UIStyle.CREAM_BG)
	_scoring_banner_label.add_theme_font_size_override("font_size", 24)
	var f := UIStyle.get_font()
	if f != null:
		_scoring_banner_label.add_theme_font_override("font", f)
	_scoring_banner.add_child(_scoring_banner_label)

func _style_house_controls() -> void:
	var mobile = UIStyle.is_mobile_web()
	# Position HUD card directly beneath top-right ScenarioBreadcrumb eyebrow bar
	$UI.position = Vector2(1328, 36 if mobile else 48)
	# Unified 568px Right Rail (x=1328..1896) aligned edge-to-edge with UI/CardBg:
	# End Day docks directly beneath the HUD card, separated by the centered PeekCard zone from
	# Next Cat and the single-row Utility Bar at the bottom.
	UIStyle.style_button($NextCatButton, "green", 48 if mobile else 32, 26 if mobile else 20)
	$NextCatButton.scale = Vector2.ONE
	if mobile:
		$NextCatButton.position = Vector2(1328, 802)
		$NextCatButton.size = Vector2(568, 124)
	else:
		$NextCatButton.position = Vector2(1328, 860)
		$NextCatButton.size = Vector2(568, 88)
	_next_cat_win_deemphasized = false

	UIStyle.style_button($EndDayButton, "amber", _get_end_day_font_size(26, false, false), _get_end_day_radius())
	$EndDayButton.scale = Vector2.ONE
	if mobile:
		$EndDayButton.position = Vector2(1328, 340)
		$EndDayButton.size = Vector2(568, 96)
	else:
		$EndDayButton.position = Vector2(1328, 354)
		$EndDayButton.size = Vector2(568, 72)
	_end_day_win_styled = false

	if not mobile:
		if not is_instance_valid(_next_cat_keycap):
			_next_cat_keycap = _make_keycap_badge("Space", false, Vector2(72, 26))
			_next_cat_keycap.name = "KeycapBadge"
			$NextCatButton.add_child(_next_cat_keycap)
		_next_cat_keycap.position = Vector2(478, 29)
		_next_cat_keycap.size = Vector2(72, 26)
		_next_cat_keycap.visible = true

		if not is_instance_valid(_end_day_keycap):
			_end_day_keycap = _make_keycap_badge("Enter", true, Vector2(68, 26))
			_end_day_keycap.name = "KeycapBadge"
			$EndDayButton.add_child(_end_day_keycap)
		_end_day_keycap.position = Vector2(482, 21)
		_end_day_keycap.size = Vector2(68, 26)
		_end_day_keycap.visible = true
	else:
		if is_instance_valid(_next_cat_keycap):
			_next_cat_keycap.visible = false
		if is_instance_valid(_end_day_keycap):
			_end_day_keycap.visible = false

	UIStyle.style_button($ViewDeckButton, "cream", 26 if mobile else 22, 20 if mobile else 16)
	$ViewDeckButton.clip_text = true
	$ViewDeckButton.scale = Vector2.ONE
	if mobile:
		$ViewDeckButton.position = Vector2(1328, 940)
		$ViewDeckButton.size = Vector2(214, 96)
	else:
		$ViewDeckButton.position = Vector2(1328, 964)
		$ViewDeckButton.size = Vector2(194, 72)

	if has_node("ViewShopButton"):
		UIStyle.style_button($ViewShopButton, "cream", 26 if mobile else 22, 20 if mobile else 16)
		$ViewShopButton.clip_text = true
		$ViewShopButton.scale = Vector2.ONE
		if mobile:
			$ViewShopButton.position = Vector2(1550, 940)
			$ViewShopButton.size = Vector2(178, 96)
		else:
			$ViewShopButton.position = Vector2(1534, 964)
			$ViewShopButton.size = Vector2(194, 72)

	if not is_instance_valid(_speed_toggle_btn):
		_speed_toggle_btn = Button.new()
		_speed_toggle_btn.name = "SpeedToggleButton"
		_speed_toggle_btn.text = "1×"
		_speed_toggle_btn.tooltip_text = "Animation Speed (1× / 2× / Fast)"
		_speed_toggle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_speed_toggle_btn.pressed.connect(_on_speed_toggle_pressed)
		add_child(_speed_toggle_btn)
	_style_speed_toggle_button("1x")

	$SettingsButton.modulate = Color.WHITE
	$SettingsButton.scale = Vector2.ONE
	$SettingsButton.expand_icon = true
	UIStyle.style_button($SettingsButton, "icon_cream", 0, 20 if mobile else 18)
	$SettingsButton.add_theme_color_override("icon_normal_color", UIStyle.WOOD_DARK)
	$SettingsButton.add_theme_color_override("icon_hover_color", UIStyle.WOOD_BORDER)
	$SettingsButton.add_theme_color_override("icon_pressed_color", UIStyle.WOOD_DARK)
	if mobile:
		$SettingsButton.position = Vector2(1820, 940)
		$SettingsButton.size = Vector2(76, 96)
	else:
		$SettingsButton.position = Vector2(1824, 964)
		$SettingsButton.size = Vector2(72, 72)

func _style_speed_toggle_button(mode: String) -> void:
	if not is_instance_valid(_speed_toggle_btn):
		return
	var mobile := UIStyle.is_mobile_web()
	var is_fast := (mode == "fast")
	var font_sz: int = (20 if is_fast else 24) if mobile else (18 if is_fast else 20)
	_speed_toggle_btn.text = "Fast" if is_fast else ("2×" if mode == "2x" else "1×")
	_speed_toggle_btn.clip_text = true
	UIStyle.style_button(_speed_toggle_btn, "amber" if mode != "1x" else "cream", font_sz, 20 if mobile else 16)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb = _speed_toggle_btn.get_theme_stylebox(st)
		if sb is StyleBoxFlat:
			var dup: StyleBoxFlat = sb.duplicate()
			dup.content_margin_left = 6.0
			dup.content_margin_right = 6.0
			_speed_toggle_btn.add_theme_stylebox_override(st, dup)
	_speed_toggle_btn.custom_minimum_size = Vector2.ZERO
	_speed_toggle_btn.scale = Vector2.ONE
	if mobile:
		_speed_toggle_btn.position = Vector2(1736, 940)
		_speed_toggle_btn.size = Vector2(76, 96)
	else:
		_speed_toggle_btn.position = Vector2(1740, 964)
		_speed_toggle_btn.size = Vector2(72, 72)

func _on_speed_toggle_pressed() -> void:
	var cur := _load_speed_mode()
	var nxt := "2x" if cur == "1x" else ("fast" if cur == "2x" else "1x")
	_apply_speed_mode(nxt, true)

func _setup_bust_banners() -> void:
	# Compact top bust banner matching TargetingBanner headroom so the entire Cat Tower stays unobscured and clickable!
	var bust_card_pos := Vector2(180, 16)
	var bust_card_size := Vector2(1060, 96)
	var bold_f := UIStyle.get_font()
	var body_f := UIStyle.get_body_font()

	# 1. Compact Noise Bust top banner (no blocking tower scrim!)
	var trouble_panel = get_node_or_null("TroublePanel")
	if trouble_panel != null:
		trouble_panel.position = Vector2.ZERO
		trouble_panel.size = Vector2(1920, 1080)
		trouble_panel.z_index = UIStyle.Z_OVERLAY
		trouble_panel.color = Color(0, 0, 0, 0)
		trouble_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var raw_lbl = trouble_panel.get_node_or_null("TroubleLabel")
		if raw_lbl is Label:
			raw_lbl.visible = false

		var t_scrim = ColorRect.new()
		t_scrim.name = "BustScrim"
		t_scrim.visible = false
		t_scrim.position = Vector2.ZERO
		t_scrim.size = Vector2(1312, 1080)
		t_scrim.color = Color(0, 0, 0, 0)
		t_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		trouble_panel.add_child(t_scrim)
		trouble_panel.move_child(t_scrim, 0)

		var t_card = Panel.new()
		t_card.name = "TroubleCard"
		t_card.position = bust_card_pos
		t_card.size = bust_card_size
		t_card.mouse_filter = Control.MOUSE_FILTER_STOP
		t_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.NOISE_COLOR, 18, 3, 12, 0, 0))
		trouble_panel.add_child(t_card)

		var t_avatar_well = Panel.new()
		t_avatar_well.name = "BustAvatarWell"
		t_avatar_well.position = Vector2(14, 13)
		t_avatar_well.size = Vector2(70, 70)
		t_avatar_well.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.NOISE_NEG_BG, UIStyle.NOISE_COLOR, 14, 2, 0, 0, 0))
		t_card.add_child(t_avatar_well)

		var waking_sp = trouble_panel.get_node_or_null("AnimatedSprite2D")
		if waking_sp is AnimatedSprite2D:
			waking_sp.position = bust_card_pos + Vector2(14 + 35, 13 + 35)
			waking_sp.scale = Vector2(0.56, 0.56)
			trouble_panel.move_child(waking_sp, trouble_panel.get_child_count() - 1)

		var t_title = Label.new()
		t_title.name = "BustTitle"
		t_title.text = "You woke me up!!"
		t_title.position = Vector2(98, 10)
		t_title.size = Vector2(736, 36)
		t_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		t_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		t_title.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
		t_title.add_theme_constant_override("outline_size", 0)
		t_title.add_theme_font_size_override("font_size", 28)
		if bold_f != null:
			t_title.add_theme_font_override("font", bold_f)
		t_card.add_child(t_title)

		var t_sub = Label.new()
		t_sub.name = "BustSubtitle"
		t_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t_sub.position = Vector2(98, 48)
		t_sub.size = Vector2(738, 40)
		t_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		t_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		t_sub.add_theme_color_override("font_color", UIStyle.INK_DARK)
		t_sub.add_theme_font_size_override("font_size", 18)
		if body_f != null:
			t_sub.add_theme_font_override("font", body_f)
		t_sub.text = "Too much Noise (3 / 3)! Click any 1 cat on the tower to still score."
		t_card.add_child(t_sub)

		_bust_banner_badge = PanelContainer.new()
		_bust_banner_badge.name = "BustPickPill"
		_bust_banner_badge.position = Vector2(850, 27)
		_bust_banner_badge.custom_minimum_size = Vector2(194, 42)
		_bust_banner_badge.size = Vector2(194, 42)
		_bust_banner_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t_card.add_child(_bust_banner_badge)

		_bust_badge_dash_overlay = _make_dashed_pill_overlay(Color("#C98200"), 18.0)
		_bust_banner_badge.add_child(_bust_badge_dash_overlay)

		_bust_banner_badge_label = Label.new()
		_bust_banner_badge_label.name = "BustPickPillLabel"
		_bust_banner_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_bust_banner_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_bust_banner_badge_label.add_theme_font_size_override("font_size", 15)
		if bold_f != null:
			_bust_banner_badge_label.add_theme_font_override("font", bold_f)
		_bust_banner_badge.add_child(_bust_banner_badge_label)
		_style_bust_badge(_bust_banner_badge, _bust_banner_badge_label, "SALVAGE · 1 PICK", "pick")

	# 2. Compact Stack Overflow top banner (identical unobscuring geometry)
	_overflow_scrim = ColorRect.new()
	_overflow_scrim.name = "OverflowScrim"
	_overflow_scrim.visible = false
	_overflow_scrim.z_index = UIStyle.Z_OVERLAY
	_overflow_scrim.position = Vector2.ZERO
	_overflow_scrim.size = Vector2(1312, 1080)
	_overflow_scrim.color = Color(0, 0, 0, 0)
	_overflow_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overflow_scrim)

	_overflow_card = Panel.new()
	_overflow_card.name = "OverflowCard"
	_overflow_card.visible = false
	_overflow_card.z_index = UIStyle.Z_OVERLAY + 1
	_overflow_card.position = bust_card_pos
	_overflow_card.size = bust_card_size
	_overflow_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_overflow_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.NOISE_COLOR, 18, 3, 12, 0, 0))
	add_child(_overflow_card)

	var o_avatar_well = Panel.new()
	o_avatar_well.position = Vector2(14, 13)
	o_avatar_well.size = Vector2(70, 70)
	o_avatar_well.clip_contents = true
	o_avatar_well.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.NOISE_NEG_BG, UIStyle.NOISE_COLOR, 14, 2, 0, 0, 0))
	_overflow_card.add_child(o_avatar_well)

	var o_avatar = TextureRect.new()
	o_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	o_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	o_avatar.texture = load("res://sprites/trouble/meow_buting.png")
	o_avatar.position = Vector2(7, 7)
	o_avatar.custom_minimum_size = Vector2(56, 56)
	o_avatar.size = Vector2(56, 56)
	o_avatar_well.add_child(o_avatar)

	var o_title = Label.new()
	o_title.name = "OverflowTitle"
	o_title.text = "Cat Stack Overflow!"
	o_title.position = Vector2(98, 10)
	o_title.size = Vector2(736, 36)
	o_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	o_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	o_title.add_theme_color_override("font_color", UIStyle.NOISE_COLOR)
	o_title.add_theme_constant_override("outline_size", 0)
	o_title.add_theme_font_size_override("font_size", 28)
	if bold_f != null:
		o_title.add_theme_font_override("font", bold_f)
	_overflow_card.add_child(o_title)

	var o_sub = Label.new()
	o_sub.name = "OverflowSubtitle"
	o_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	o_sub.position = Vector2(98, 48)
	o_sub.size = Vector2(738, 40)
	o_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	o_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	o_sub.add_theme_color_override("font_color", UIStyle.INK_DARK)
	o_sub.add_theme_font_size_override("font_size", 18)
	if body_f != null:
		o_sub.add_theme_font_override("font", body_f)
	o_sub.text = "Tower capacity exceeded! Click any 1 cat to rescue before it topples."
	_overflow_card.add_child(o_sub)

	_overflow_banner_badge = PanelContainer.new()
	_overflow_banner_badge.name = "OverflowPickPill"
	_overflow_banner_badge.position = Vector2(850, 27)
	_overflow_banner_badge.custom_minimum_size = Vector2(194, 42)
	_overflow_banner_badge.size = Vector2(194, 42)
	_overflow_banner_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overflow_card.add_child(_overflow_banner_badge)

	_overflow_badge_dash_overlay = _make_dashed_pill_overlay(Color("#C98200"), 18.0)
	_overflow_banner_badge.add_child(_overflow_badge_dash_overlay)

	_overflow_banner_badge_label = Label.new()
	_overflow_banner_badge_label.name = "OverflowPickPillLabel"
	_overflow_banner_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overflow_banner_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_overflow_banner_badge_label.add_theme_font_size_override("font_size", 15)
	if bold_f != null:
		_overflow_banner_badge_label.add_theme_font_override("font", bold_f)
	_overflow_banner_badge.add_child(_overflow_banner_badge_label)
	_style_bust_badge(_overflow_banner_badge, _overflow_banner_badge_label, "SALVAGE · 1 PICK", "pick")

	if has_node("OverflowLabel"):
		$OverflowLabel.modulate = Color(1, 1, 1, 0)

func _setup_salvage_card() -> void:
	var mobile := UIStyle.is_mobile_web()
	var bold_font := UIStyle.get_font()
	var body_font := UIStyle.get_body_font()
	var card_h: float = 368.0 if mobile else 348.0
	var card_y: float = 396.0 if mobile else 426.0
	var well_h: float = 192.0 if mobile else 184.0
	var btn_y: float = 268.0 if mobile else 264.0
	var btn_h: float = 78.0 if mobile else 64.0

	_salvage_card = Panel.new()
	_salvage_card.name = "SalvagePreviewCard"
	_salvage_card.visible = false
	_salvage_card.z_index = 40
	_salvage_card.position = Vector2(1328.0, card_y)
	_salvage_card.size = Vector2(568.0, card_h)
	_salvage_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, Color("#C98200"), 20, 4, 12, 0, 0))
	add_child(_salvage_card)

	_salvage_kicker_pill = PanelContainer.new()
	_salvage_kicker_pill.name = "SalvageKickerPill"
	_salvage_kicker_pill.position = Vector2(20, 16)
	_salvage_kicker_pill.custom_minimum_size = Vector2(0, 32)
	_salvage_kicker_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_salvage_kicker_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(Color("#FEF3C7"), Color("#C98200"), 14, 2, 0, 14, 4))
	_salvage_card.add_child(_salvage_kicker_pill)

	_salvage_kicker_label = Label.new()
	_salvage_kicker_label.name = "SalvageKickerLabel"
	_salvage_kicker_label.text = "SALVAGE PREVIEW · HOVER OR CLICK"
	_salvage_kicker_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_salvage_kicker_label.add_theme_color_override("font_color", Color("#7A4A00"))
	_salvage_kicker_label.add_theme_font_size_override("font_size", 13)
	if bold_font != null:
		_salvage_kicker_label.add_theme_font_override("font", bold_font)
	_salvage_kicker_pill.add_child(_salvage_kicker_label)

	_salvage_count_label = Label.new()
	_salvage_count_label.name = "SalvageCountLabel"
	_salvage_count_label.text = "0 cats on tower"
	_salvage_count_label.position = Vector2(360, 16)
	_salvage_count_label.size = Vector2(188, 32)
	_salvage_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_salvage_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_salvage_count_label.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_salvage_count_label.add_theme_font_size_override("font_size", 14)
	if bold_font != null:
		_salvage_count_label.add_theme_font_override("font", bold_font)
	_salvage_card.add_child(_salvage_count_label)

	var well := Panel.new()
	well.name = "SalvageWell"
	well.position = Vector2(20, 60)
	well.size = Vector2(528, well_h)
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_theme_stylebox_override("panel", UIStyle.make_well_style(14, 0, 0))
	_salvage_card.add_child(well)

	_salvage_portrait = TextureRect.new()
	_salvage_portrait.name = "SalvagePortrait"
	_salvage_portrait.position = Vector2(18, (well_h - 96.0) * 0.5)
	_salvage_portrait.size = Vector2(96, 96)
	_salvage_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_salvage_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_salvage_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(_salvage_portrait)

	_salvage_name_label = Label.new()
	_salvage_name_label.name = "SalvageCatName"
	_salvage_name_label.text = ""
	_salvage_name_label.position = Vector2(130, 14)
	_salvage_name_label.size = Vector2(382, 34)
	_salvage_name_label.clip_text = true
	_salvage_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_salvage_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_salvage_name_label.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_salvage_name_label.add_theme_font_size_override("font_size", 25)
	if bold_font != null:
		_salvage_name_label.add_theme_font_override("font", bold_font)
	well.add_child(_salvage_name_label)

	_salvage_chips_box = HFlowContainer.new()
	_salvage_chips_box.name = "SalvageChips"
	_salvage_chips_box.position = Vector2(130, 52)
	_salvage_chips_box.size = Vector2(382, 34)
	_salvage_chips_box.add_theme_constant_override("h_separation", 8)
	_salvage_chips_box.add_theme_constant_override("v_separation", 6)
	_salvage_chips_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(_salvage_chips_box)

	_salvage_synergy_label = RichTextLabel.new()
	_salvage_synergy_label.name = "SalvageSynergy"
	_salvage_synergy_label.position = Vector2(130, 92)
	_salvage_synergy_label.size = Vector2(382, well_h - 100.0)
	_salvage_synergy_label.bbcode_enabled = true
	_salvage_synergy_label.scroll_active = false
	_salvage_synergy_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_salvage_synergy_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_salvage_synergy_label.add_theme_color_override("default_color", UIStyle.INK_DARK)
	UIStyle.apply_rich_text_fonts(_salvage_synergy_label, 15, 15)
	if body_font != null:
		_salvage_synergy_label.add_theme_font_override("normal_font", body_font)
	well.add_child(_salvage_synergy_label)

	_salvage_confirm_btn = Button.new()
	_salvage_confirm_btn.name = "SalvageConfirmButton"
	_salvage_confirm_btn.text = "✓ Rescue Cat"
	_salvage_confirm_btn.clip_text = true
	_salvage_confirm_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_salvage_confirm_btn, "green", 22, 14)
	_salvage_confirm_btn.custom_minimum_size = Vector2.ZERO
	_salvage_confirm_btn.position = Vector2(20.0, btn_y)
	_salvage_confirm_btn.size = Vector2(528.0, btn_h)
	_salvage_confirm_btn.pressed.connect(_on_salvage_confirm_pressed)
	_salvage_card.add_child(_salvage_confirm_btn)

func _setup_peek_card() -> void:
	var mobile := UIStyle.is_mobile_web()
	# Center PeekCard vertically in the gap between EndDayButton and NextCatButton ($Door is at y=375):
	# Mobile gap y=436..802 (366px) -> card_h=354 at y=442..796 (6px margins);
	# Desktop gap y=426..860 (434px) -> card_h=358 at y=464..822 (38px margins) — +20px well eliminates Mew/Librarian/Kirby/Roomba clipping!
	var card_h: float = 354.0 if mobile else 358.0
	var well_h: float = 194.0 if mobile else 198.0
	var peek_btn_y: float = 274.0 if mobile else 278.0
	var card_pos := Vector2(208, 67 if mobile else 89)
	var card_size := Vector2(568, card_h)
	_peek_well_bottom = 64.0 + well_h
	var bold_font := UIStyle.get_font()
	var body_font := UIStyle.get_body_font()

	_peek_card = Panel.new()
	_peek_card.name = "PeekCard"
	_peek_card.visible = false
	_peek_card.position = card_pos
	_peek_card.size = card_size
	_peek_card.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_BORDER, 20, 4, 12, 0, 0))
	$Door.add_child(_peek_card)
	$Door.move_child(_peek_card, 0)

	var tag_pill := PanelContainer.new()
	tag_pill.name = "PeekTag"
	tag_pill.position = Vector2(20, 16)
	tag_pill.custom_minimum_size = Vector2(0, 36)
	tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.ABILITY_ORB_BG, UIStyle.ABILITY_ORB_BORDER, 18, 2, 0, 12, 4))
	_peek_card.add_child(tag_pill)

	var tag_hbox := HBoxContainer.new()
	tag_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	tag_hbox.add_theme_constant_override("separation", 7)
	tag_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_pill.add_child(tag_hbox)

	var peek_ic := TextureRect.new()
	peek_ic.name = "PeekTagIcon"
	peek_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	peek_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	peek_ic.custom_minimum_size = Vector2(20, 20)
	peek_ic.size = Vector2(20, 20)
	peek_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	peek_ic.texture = load("res://sprites/icons/peek.png")
	peek_ic.modulate = UIStyle.ABILITY_BRIGHT
	peek_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_hbox.add_child(peek_ic)

	var title := Label.new()
	title.name = "PeekTitle"
	title.text = "At the Door!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", UIStyle.ABILITY_BRIGHT)
	title.add_theme_font_size_override("font_size", 16)
	if bold_font != null:
		title.add_theme_font_override("font", bold_font)
	tag_hbox.add_child(title)

	_peek_deck_label = Label.new()
	_peek_deck_label.name = "PeekDeckCount"
	_peek_deck_label.text = "0 more cats outside"
	_peek_deck_label.position = Vector2(208, 16)
	_peek_deck_label.size = Vector2(340, 36)
	_peek_deck_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_peek_deck_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_peek_deck_label.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_peek_deck_label.add_theme_font_size_override("font_size", 16)
	if bold_font != null:
		_peek_deck_label.add_theme_font_override("font", bold_font)
	_peek_card.add_child(_peek_deck_label)

	var body_well := Panel.new()
	body_well.name = "PeekWell"
	body_well.position = Vector2(20, 64)
	body_well.size = Vector2(528, well_h)
	body_well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_well.add_theme_stylebox_override("panel", UIStyle.make_well_style(14, 0, 0))
	_peek_card.add_child(body_well)
	_peek_well = body_well

	# Center clean badge-free DoorCat sprite in the left portrait bay (sprite center is local (104, 71))
	$Door/DoorCat.position = card_pos + Vector2(6, 90 if mobile else 92)

	_peek_name_label = Label.new()
	_peek_name_label.name = "PeekCatName"
	_peek_name_label.text = ""
	_peek_name_label.position = Vector2(198, 76)
	_peek_name_label.size = Vector2(338, 34)
	_peek_name_label.clip_text = true
	_peek_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_peek_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_peek_name_label.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_peek_name_label.add_theme_font_size_override("font_size", 26)
	if bold_font != null:
		_peek_name_label.add_theme_font_override("font", bold_font)
	_peek_card.add_child(_peek_name_label)

	_peek_chips_box = HFlowContainer.new()
	_peek_chips_box.name = "PeekChips"
	_peek_chips_box.position = Vector2(198, 114)
	_peek_chips_box.size = Vector2(338, 66)
	_peek_chips_box.add_theme_constant_override("h_separation", 8)
	_peek_chips_box.add_theme_constant_override("v_separation", 6)
	_peek_chips_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_peek_card.add_child(_peek_chips_box)

	_peek_desc_label = RichTextLabel.new()
	_peek_desc_label.name = "PeekDesc"
	_peek_desc_label.position = Vector2(198, 152)
	_peek_desc_label.size = Vector2(338, 104)
	_peek_desc_label.bbcode_enabled = true
	_peek_desc_label.scroll_active = false
	_peek_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_peek_desc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_peek_desc_label.add_theme_color_override("default_color", UIStyle.INK_DARK)
	UIStyle.apply_rich_text_fonts(_peek_desc_label, 15, 15)
	if body_font != null:
		_peek_desc_label.add_theme_font_override("normal_font", body_font)
	_peek_card.add_child(_peek_desc_label)

	# Unified bottom action bar inside PeekCard: [✓ Admit [Space]] + [× Kick]
	# Flush with PeekWell edges (x=20..548, total 528px): 316px + 14px gap + 198px, both 60px tall
	const PEEK_BTN_H := 60.0
	const PEEK_ADMIT_W := 316.0
	const PEEK_BTN_GAP := 14.0
	const PEEK_KICK_W := 198.0

	_peek_admit_btn = Button.new()
	_peek_admit_btn.name = "AdmitButton"
	_peek_admit_btn.text = "✓ Admit"
	_peek_admit_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_peek_admit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_peek_admit_btn, "green", 24, 14)
	_peek_admit_btn.custom_minimum_size = Vector2.ZERO
	_peek_admit_btn.pressed.connect(_on_next_cat_button_pressed)
	_peek_card.add_child(_peek_admit_btn)
	_peek_admit_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_peek_admit_btn.position = Vector2(20.0, peek_btn_y)
	_peek_admit_btn.size = Vector2(PEEK_ADMIT_W, PEEK_BTN_H)

	if not mobile:
		_peek_admit_keycap = _make_keycap_badge("Space", false, Vector2(68, 26))
		_peek_admit_keycap.name = "KeycapBadge"
		_peek_admit_btn.add_child(_peek_admit_keycap)
		_peek_admit_keycap.position = Vector2(PEEK_ADMIT_W - 68.0 - 14.0, 16.0)
		_peek_admit_keycap.size = Vector2(68.0, 26.0)

	var kick_btn: Button = $Door/DoorButton
	kick_btn.text = "× Kick"
	kick_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	kick_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(kick_btn, "coral", 24, 14)
	kick_btn.custom_minimum_size = Vector2.ZERO
	kick_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	kick_btn.position = card_pos + Vector2(20.0 + PEEK_ADMIT_W + PEEK_BTN_GAP, peek_btn_y)
	kick_btn.size = Vector2(PEEK_KICK_W, PEEK_BTN_H)

func _make_peek_chip(txt: String, bg: Color, border: Color, ink: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_theme_stylebox_override("panel", UIStyle.make_panel_style(bg, border, 13, 2, 0, 10, 2))
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", ink)
	lbl.add_theme_font_size_override("font_size", 15)
	var f := UIStyle.get_font()
	if f != null:
		lbl.add_theme_font_override("font", f)
	pill.add_child(lbl)
	return pill

func _format_peek_outside_text() -> String:
	var rem := cats_outside.size()
	if rem <= 0:
		return "Last cat outside"
	if rem == 1:
		return "1 more cat outside"
	return "%d more cats outside" % rem

func _layout_peek_desc() -> void:
	if not is_instance_valid(_peek_desc_label) or not is_instance_valid(_peek_chips_box):
		return
	var chips_h := 0.0
	var children := _peek_chips_box.get_children()
	if not children.is_empty():
		var max_w := _peek_chips_box.size.x
		var h_sep := 8.0
		var v_sep := 6.0
		var row_x := 0.0
		var row_h := 0.0
		var total_h := 0.0
		for ch in children:
			if not (ch is Control) or not ch.visible:
				continue
			var csz: Vector2 = ch.get_combined_minimum_size()
			if csz.x <= 1.0:
				csz = ch.size
			if row_x > 0.0 and row_x + csz.x > max_w + 0.5:
				total_h += row_h + v_sep
				row_x = 0.0
				row_h = 0.0
			row_x += csz.x + h_sep
			row_h = maxf(row_h, maxf(csz.y, 26.0))
		total_h += row_h
		chips_h = total_h
	_peek_chips_box.size.y = maxf(chips_h, 0.0)
	var desc_y: float = 114.0 if chips_h <= 0.5 else (_peek_chips_box.position.y + chips_h + 6.0)
	var avail_h: float = maxf(48.0, (_peek_well_bottom - 6.0) - desc_y)
	_peek_desc_label.position.y = desc_y
	_peek_desc_label.size.y = avail_h
	# Auto-step font size down cleanly if a very wordy cat + 2-row chips needs tighter fit
	for sz in [15, 14, 13]:
		UIStyle.apply_rich_text_fonts(_peek_desc_label, sz, sz)
		if float(_peek_desc_label.get_content_height()) <= avail_h + 1.0:
			break

func _refresh_peek_card_details(peeked: Cat) -> void:
	if peeked == null:
		return
	if is_instance_valid(_peek_name_label):
		_peek_name_label.text = peeked.name
		_peek_name_label.add_theme_font_size_override("font_size", 22 if peeked.name.length() > 17 else 26)
	if is_instance_valid(_peek_deck_label):
		_peek_deck_label.text = _format_peek_outside_text()
	if is_instance_valid(_peek_chips_box):
		for ch in _peek_chips_box.get_children():
			_peek_chips_box.remove_child(ch)
			ch.queue_free()
		if peeked.star:
			_peek_chips_box.add_child(_make_peek_chip("★ Star", Color("#FFE17D"), Color("#C98200"), Color("#7A4A00")))
		if peeked.popularity != 0 or peeked.ability_type == Cat.AbilityType.SCORE_POP:
			var pt := ("+%d" % peeked.popularity) if peeked.popularity > 0 else str(peeked.popularity)
			if peeked.ability_type == Cat.AbilityType.SCORE_POP:
				pt += "+"
			var neg_p := peeked.popularity < 0
			_peek_chips_box.add_child(_make_peek_chip("%s P" % pt, UIStyle.NOISE_NEG_BG if neg_p else UIStyle.POP_PILL_BG, UIStyle.NOISE_NEG_BORDER if neg_p else UIStyle.POP_PILL_BORDER, UIStyle.NOISE_NEG_INK if neg_p else UIStyle.POP_PILL_INK))
		var cash_plus := peeked.ability_type == Cat.AbilityType.SCORE_CASH or peeked.ability_type == Cat.AbilityType.SHAKE_MARACAS
		if peeked.cash != 0 or cash_plus:
			var ct := ("+$%d Cash" % peeked.cash) if peeked.cash > 0 else ("-$%d Cash" % abs(peeked.cash) if peeked.cash < 0 else "$0+ Cash")
			if cash_plus and not ct.contains("+"):
				ct = ct.replace(" Cash", "+ Cash")
			var neg_c := peeked.cash < 0
			_peek_chips_box.add_child(_make_peek_chip(ct, UIStyle.NOISE_NEG_BG if neg_c else UIStyle.CASH_PILL_BG, UIStyle.NOISE_NEG_BORDER if neg_c else UIStyle.CASH_PILL_BORDER, UIStyle.NOISE_NEG_INK if neg_c else UIStyle.CASH_PILL_INK))
		if peeked.trouble > 0:
			var busts: bool = (int(trouble) + peeked.trouble) >= GameConstants.MAX_NOISE
			var nt := "! +%d Noise (Busts at 3/3!)" % peeked.trouble if busts else "! +%d Noise" % peeked.trouble
			_peek_chips_box.add_child(_make_peek_chip(nt, UIStyle.NOISE_PILL_BG, Color("#781717"), Color.WHITE))
		elif peeked.trouble < 0:
			_peek_chips_box.add_child(_make_peek_chip("Quiet (-1 Noise)", UIStyle.BTN_GREEN, UIStyle.BTN_GREEN_BORDER, Color.WHITE))
		elif peeked.ability_type == Cat.AbilityType.SET_NOISE_TWO:
			_peek_chips_box.add_child(_make_peek_chip("! Sets Noise to 2", UIStyle.NOISE_PILL_BG, Color("#781717"), Color.WHITE))
		elif peeked.ability_type == Cat.AbilityType.BAMBOOZLE_NOISE:
			var b_busts: bool = int(trouble) >= 2
			var bt := "! Busts at 2/3!" if b_busts else "! +1 Noise at 2/3"
			_peek_chips_box.add_child(_make_peek_chip(bt, UIStyle.NOISE_PILL_BG, Color("#781717"), Color.WHITE))
	if is_instance_valid(_peek_desc_label):
		var raw_desc := peeked.ability_description.strip_edges()
		if raw_desc.is_empty():
			_peek_desc_label.text = ""
		else:
			_peek_desc_label.text = UIStyle.remap_bbcode_for_cream(raw_desc)
		_layout_peek_desc()
		call_deferred("_layout_peek_desc")

func _update_end_day_button(stars: int, earned_pop: int = 0, earned_cash: int = 0) -> void:
	if day_over:
		return
	var can_win = stars >= GameConstants.STARS_TO_WIN and trouble < GameConstants.MAX_NOISE and not house_full and not day_over
	if can_win:
		$EndDayButton.text = "★ Win Game! ★"
		var win_font := _get_end_day_font_size(32, false, true)
		if not _end_day_win_styled or $EndDayButton.get_theme_font_size("font_size") != win_font:
			UIStyle.style_button($EndDayButton, "gold_win", win_font, _get_end_day_radius())
			_end_day_win_styled = true
	else:
		var parts: Array[String] = []
		if earned_pop != 0:
			parts.append("%s%d P" % ["+" if earned_pop > 0 else "", earned_pop])
		if earned_cash != 0:
			parts.append("%s$%d" % ["+" if earned_cash > 0 else "-", abs(earned_cash)])
		var has_payout := not parts.is_empty()
		$EndDayButton.text = ("End Day (%s)" % ", ".join(parts)) if has_payout else "End Day"
		var target_font := _get_end_day_font_size(26, has_payout, false)
		if _end_day_win_styled:
			UIStyle.style_button($EndDayButton, "amber", target_font, _get_end_day_radius())
			_end_day_win_styled = false
		elif $EndDayButton.get_theme_font_size("font_size") != target_font:
			$EndDayButton.add_theme_font_size_override("font_size", target_font)
	if is_instance_valid(_end_day_keycap):
		_end_day_keycap.visible = not UIStyle.is_mobile_web() and not $EndDayButton.disabled

func set_audio_muted(muted: bool) -> void:
	SaveManager.set_audio_muted(muted)
	if is_instance_valid(_vol_slider):
		_vol_slider.set_value_no_signal(0.0 if muted else SaveManager.get_master_volume())
	_refresh_audio_readouts()

func set_master_volume(linear: float) -> void:
	SaveManager.set_master_volume(linear)
	if is_instance_valid(_mute_btn):
		var is_muted = SaveManager.is_audio_muted()
		_mute_btn.set_pressed_no_signal(is_muted)
		var tex_on = load("res://sprites/icons/speaker.png")
		var tex_off = load("res://sprites/icons/speaker-off.png")
		_mute_btn.icon = tex_off if is_muted else tex_on
	_refresh_audio_readouts()

func _refresh_audio_readouts() -> void:
	if is_instance_valid(_meow_val_label):
		var freq: int = int(round(SaveManager.get_meow_freq()))
		_meow_val_label.text = "Off" if freq <= 0 else ("%d / 10" % freq)
	if is_instance_valid(_vol_val_label):
		var muted := SaveManager.is_audio_muted()
		var pct: int = int(round(SaveManager.get_master_volume() * 100.0))
		_vol_val_label.text = "Muted" if (muted or pct <= 0) else ("%d%%" % pct)
	if is_instance_valid(_mute_btn):
		var muted := SaveManager.is_audio_muted()
		UIStyle.style_button(_mute_btn, "coral" if muted else "icon_cream", 0, 12)
		_mute_btn.add_theme_color_override("icon_normal_color", Color.WHITE if muted else UIStyle.WOOD_DARK)
		_mute_btn.add_theme_color_override("icon_hover_color", Color.WHITE if muted else UIStyle.WOOD_BORDER)
		_mute_btn.add_theme_color_override("icon_pressed_color", Color.WHITE if muted else UIStyle.NOISE_COLOR)

func _load_speed_mode() -> String:
	if not _saved_speed_mode.is_empty():
		return _saved_speed_mode
	var cfg := ConfigFile.new()
	if cfg.load(SPEED_PREF_PATH) == OK:
		var v := str(cfg.get_value("gameplay", "speed_mode", "1x"))
		if v in ["1x", "2x", "fast"]:
			_saved_speed_mode = v
			return _saved_speed_mode
	_saved_speed_mode = "1x"
	return _saved_speed_mode

func _apply_speed_mode(mode: String, persist: bool = true) -> void:
	var norm: String = mode if (mode in ["1x", "2x", "fast"]) else "1x"
	_saved_speed_mode = norm
	var mult := 1.0
	if norm == "2x":
		mult = 0.5
	elif norm == "fast":
		mult = 0.2
	# Respect external test overrides (e.g. score_animation_delay = 0.05) on initial load
	if persist or is_equal_approx(score_animation_delay, BASE_SCORE_ANIMATION_DELAY):
		score_animation_delay = BASE_SCORE_ANIMATION_DELAY * mult
	teleport_duration = BASE_TELEPORT_DURATION * mult
	_extra_cat_delay = BASE_EXTRA_CAT_DELAY * mult
	_link_travel_duration = BASE_LINK_TRAVEL_DURATION * mult
	for k in _speed_buttons.keys():
		var btn: Button = _speed_buttons[k]
		if not is_instance_valid(btn):
			continue
		var active := (str(k) == norm)
		UIStyle.style_button(btn, "amber" if active else "cream", 20, 12)
	_style_speed_toggle_button(norm)
	if persist:
		var cfg := ConfigFile.new()
		cfg.set_value("gameplay", "speed_mode", norm)
		cfg.save(SPEED_PREF_PATH)

func _reset_run_control_confirmations() -> void:
	_restart_armed = false
	_exit_armed = false
	if is_instance_valid(_restart_btn):
		_restart_btn.text = "Restart Run"
		UIStyle.style_button(_restart_btn, "amber", 24, 14)
	if is_instance_valid(_exit_scenarios_btn):
		_exit_scenarios_btn.text = "Back to Scenarios"
		_exit_scenarios_btn.tooltip_text = (
			"Return to Scenario List (counts as a loss on Day %d+)" % GameConstants.MIN_LOSS_ON_EXIT_DAY
			if day >= GameConstants.MIN_LOSS_ON_EXIT_DAY
			else "Return to Scenario List (no loss on Day 1)"
		)
		UIStyle.style_button(_exit_scenarios_btn, "coral", 24, 14)

func _setup_house_background() -> void:
	var saved_hex: String = SaveManager.get_wall_color()
	apply_wall_color(saved_hex)
	if not SaveManager.wall_color_changed.is_connected(_on_saved_wall_color_changed):
		SaveManager.wall_color_changed.connect(_on_saved_wall_color_changed)

func _on_saved_wall_color_changed(hex: String) -> void:
	apply_wall_color(hex)

func apply_wall_color(raw_hex: String) -> void:
	var hex: String = GameConstants.normalize_wall_color(raw_hex)
	var col: Color = Color.html(hex)
	var bg_node = get_node_or_null("Background")
	if bg_node != null:
		bg_node.self_modulate = col
	_refresh_wall_color_ui(hex, col)

func _make_swatch_style(col: Color, active: bool, hovered: bool = false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(11)
	if active:
		s.border_color = UIStyle.WOOD_DARK
		s.set_border_width_all(4)
		s.shadow_color = Color(0.18, 0.10, 0.04, 0.35)
		s.shadow_size = 5
		s.shadow_offset = Vector2(0, 2)
	elif hovered:
		s.border_color = UIStyle.WOOD_BORDER
		s.set_border_width_all(3)
		s.shadow_color = Color(0.18, 0.10, 0.04, 0.22)
		s.shadow_size = 4
		s.shadow_offset = Vector2(0, 2)
	else:
		s.border_color = Color(0.30, 0.18, 0.10, 0.45)
		s.set_border_width_all(2)
	return s

func _refresh_wall_color_ui(hex: String, col: Color) -> void:
	var preset_name: String = GameConstants.get_wall_color_preset_name(hex)
	if is_instance_valid(_wall_color_label):
		_wall_color_label.text = "%s (%s)" % [preset_name, hex]
	if is_instance_valid(_wall_color_preview):
		_wall_color_preview.add_theme_stylebox_override("panel", _make_swatch_style(col, false, false))
	var is_default := hex == GameConstants.DEFAULT_WALL_COLOR
	if is_instance_valid(_wall_color_reset_btn):
		_wall_color_reset_btn.disabled = is_default
	for preset_hex in _wall_swatch_buttons.keys():
		var btn: Button = _wall_swatch_buttons[preset_hex]
		if not is_instance_valid(btn):
			continue
		var p_col := Color.html(str(preset_hex))
		var is_active := str(preset_hex).to_upper() == hex
		btn.add_theme_stylebox_override("normal", _make_swatch_style(p_col, is_active, false))
		btn.add_theme_stylebox_override("hover", _make_swatch_style(p_col, is_active, true))
		btn.add_theme_stylebox_override("pressed", _make_swatch_style(p_col.darkened(0.08), is_active, true))
		btn.add_theme_stylebox_override("focus", _make_swatch_style(p_col, is_active, true))
		btn.text = "✓" if is_active else ""
		var lum := 0.2126 * p_col.r + 0.7152 * p_col.g + 0.0722 * p_col.b
		btn.add_theme_color_override("font_color", UIStyle.WOOD_DARK if lum > 0.62 else Color.WHITE)
		btn.add_theme_color_override("font_hover_color", UIStyle.WOOD_DARK if lum > 0.62 else Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", UIStyle.WOOD_DARK if lum > 0.62 else Color.WHITE)
		btn.add_theme_color_override("font_outline_color", Color.WHITE if lum > 0.62 else Color(0.15, 0.09, 0.05, 0.85))
		btn.add_theme_constant_override("outline_size", 3)
	if is_instance_valid(_wall_color_picker):
		_updating_wall_color_ui = true
		_wall_color_picker.color = col
		_updating_wall_color_ui = false

func _select_preset_wall_color(hex: String) -> void:
	_wall_color_dirty_for_backend = false
	if is_instance_valid(_wall_color_sync_timer):
		_wall_color_sync_timer.stop()
	var norm: String = SaveManager.set_wall_color(hex, true)
	apply_wall_color(norm)

func _on_wall_color_picker_changed(col: Color) -> void:
	if _updating_wall_color_ui:
		return
	var norm: String = SaveManager.set_wall_color(col, false)
	apply_wall_color(norm)
	_wall_color_dirty_for_backend = true
	if is_instance_valid(_wall_color_sync_timer):
		_wall_color_sync_timer.start()

func _flush_wall_color_to_backend() -> void:
	if not _wall_color_dirty_for_backend:
		return
	_wall_color_dirty_for_backend = false
	if is_instance_valid(_wall_color_sync_timer):
		_wall_color_sync_timer.stop()
	if has_node("/root/SaveManager") and SaveManager.has_method("sync_wall_color_to_backend"):
		SaveManager.sync_wall_color_to_backend()

func _set_settings_wheel_open(open: bool) -> void:
	var settings_panel: Control = get_node_or_null("Settings")
	if settings_panel == null:
		return
	var target_w: float = 1260.0 if open else 920.0
	var target_x: float = (1920.0 - target_w) * 0.5
	settings_panel.position = Vector2(target_x, 148.0)
	settings_panel.size = Vector2(target_w, 784.0)
	if is_instance_valid(_settings_close_x):
		_settings_close_x.position = Vector2(target_w - 74.0, 22.0)
	if is_instance_valid(_settings_header_divider):
		_settings_header_divider.size.x = target_w - 64.0
	if is_instance_valid(_settings_footer_divider):
		_settings_footer_divider.size.x = target_w - 64.0
	var ctrl_hint = settings_panel.get_node_or_null("ControlsHint")
	if ctrl_hint is Label:
		ctrl_hint.size.x = target_w - 64.0
	var footer_w: float = target_w - 64.0
	var gap: float = 18.0
	var btn_w: float = (footer_w - gap * 2.0) / 3.0
	if is_instance_valid(_restart_btn):
		_restart_btn.position = Vector2(32.0, 672.0)
		_restart_btn.size = Vector2(btn_w, 66.0)
	if is_instance_valid(_exit_scenarios_btn):
		_exit_scenarios_btn.position = Vector2(32.0 + btn_w + gap, 672.0)
		_exit_scenarios_btn.size = Vector2(btn_w, 66.0)
	var exit_btn: Button = settings_panel.get_node_or_null("ExitSettings")
	if exit_btn:
		exit_btn.position = Vector2(32.0 + (btn_w + gap) * 2.0, 672.0)
		exit_btn.size = Vector2(btn_w, 66.0)
	if is_instance_valid(_wall_color_wheel_btn):
		_wall_color_wheel_btn.text = "Hide Wheel" if open else "Color Wheel"
	if is_instance_valid(_wall_color_wheel_panel):
		# Embedded cleanly inside the expanded right section of the centered Settings modal (zero HUD collision!)
		_wall_color_wheel_panel.position = Vector2(target_x + 904.0, 148.0 + 110.0)
		_wall_color_wheel_panel.size = Vector2(328.0, 474.0)
		_wall_color_wheel_panel.visible = open
	if open:
		_raise_settings_modal()
	else:
		_flush_wall_color_to_backend()

func _refresh_settings_subtitle() -> void:
	if not is_instance_valid(_settings_subtitle):
		return
	var scen_id: int = run_stats.scenario if run_stats != null else 0
	var scen_name: String = str(GameConstants.SCENARIO_NAMES.get(scen_id, "Cat House"))
	var scen_diff: String = str(GameConstants.SCENARIO_DIFFICULTY.get(scen_id, ""))
	var diff_part := (" (%s)" % scen_diff) if not scen_diff.is_empty() else ""
	_settings_subtitle.text = "%s%s  ·  Day %d / %d" % [scen_name, diff_part, max(1, day), GameConstants.MAX_DAYS]

func _raise_settings_modal() -> void:
	var settings_panel: Control = get_node_or_null("Settings")
	if settings_panel == null:
		return
	var extras: Array = []
	if is_instance_valid(_wall_color_wheel_panel):
		extras.append(_wall_color_wheel_panel)
	UIStyle.raise_modal(self, settings_panel, _settings_scrim, extras)
	if settings_panel.visible:
		UIStyle.trap_modal_focus(settings_panel, _settings_close_x)

func _on_settings_visibility_changed() -> void:
	var settings_panel: Control = get_node_or_null("Settings")
	if settings_panel == null:
		return
	var is_open: bool = settings_panel.visible
	if is_open:
		_raise_settings_modal()
	if is_instance_valid(_settings_scrim):
		_settings_scrim.visible = is_open
	UIStyle.set_modal_active(settings_panel, is_open)
	if is_open:
		CatInHouseScript.dismiss_all_pinned_tooltips()
		if has_node("UI") and $UI.has_method("hide_stat_tooltip"):
			$UI.hide_stat_tooltip()
		_refresh_settings_subtitle()
		_refresh_audio_readouts()
	else:
		_set_settings_wheel_open(false)
		if is_instance_valid(_wall_color_wheel_btn):
			_wall_color_wheel_btn.set_pressed_no_signal(false)

func _setup_settings_controls() -> void:
	var settings_panel: Control = get_node_or_null("Settings")
	if settings_panel == null:
		return

	# Full-viewport modal scrim blocking click-through and background cat hover leaks
	_settings_scrim = UIStyle.make_modal_scrim(_on_exit_settings_pressed, Vector2(1920, 1080))
	_settings_scrim.name = "SettingsScrim"
	_settings_scrim.visible = false
	_settings_scrim.z_index = UIStyle.Z_MODAL - 1
	add_child(_settings_scrim)

	settings_panel.z_index = UIStyle.Z_MODAL
	UIStyle.apply_modal_card_style(settings_panel, 22, 0, 0)
	settings_panel.position = Vector2(500.0, 148.0)
	settings_panel.size = Vector2(920.0, 784.0)
	if not settings_panel.visibility_changed.is_connected(_on_settings_visibility_changed):
		settings_panel.visibility_changed.connect(_on_settings_visibility_changed)

	# Header: Title + Scenario Subtitle + standardized top-right "×" Close button
	var title_lbl = settings_panel.get_node_or_null("Label")
	if title_lbl is Label:
		title_lbl.position = Vector2(34, 12)
		title_lbl.size = Vector2(640, 44)
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title_lbl.add_theme_font_size_override("font_size", 34)
		title_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)

	_settings_subtitle = Label.new()
	_settings_subtitle.name = "SettingsSubtitle"
	_settings_subtitle.position = Vector2(36, 62)
	_settings_subtitle.size = Vector2(760, 26)
	_settings_subtitle.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_settings_subtitle.add_theme_font_size_override("font_size", 17)
	var body_font := UIStyle.get_body_font()
	if body_font != null:
		_settings_subtitle.add_theme_font_override("font", body_font)
	settings_panel.add_child(_settings_subtitle)
	_refresh_settings_subtitle()

	_settings_close_x = UIStyle.make_close_button(_on_exit_settings_pressed, 46, "Close (Esc)")
	_settings_close_x.position = Vector2(920.0 - 74.0, 22.0)
	settings_panel.add_child(_settings_close_x)

	_settings_header_divider = UIStyle.make_divider(856.0, 2.0)
	_settings_header_divider.position = Vector2(32, 94)
	settings_panel.add_child(_settings_header_divider)

	# --- Audio & Animation Speed Well ---
	var audio_well = Panel.new()
	audio_well.name = "AudioSpeedWell"
	audio_well.position = Vector2(32, 110)
	audio_well.size = Vector2(856, 192)
	audio_well.add_theme_stylebox_override("panel", UIStyle.make_well_style(16, 0, 0))
	settings_panel.add_child(audio_well)
	settings_panel.move_child(audio_well, 0)

	# Restore persisted Meow Frequency immediately so it doesn't reset each day
	var saved_freq: float = SaveManager.get_meow_freq()
	var meow_lbl = settings_panel.get_node_or_null("Label2")
	if meow_lbl is Label:
		meow_lbl.position = Vector2(52, 126)
		meow_lbl.size = Vector2(246, 40)
		meow_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		meow_lbl.add_theme_font_size_override("font_size", 23)
	var meow_slider = settings_panel.get_node_or_null("MeowFreq")
	if meow_slider is HSlider:
		meow_slider.position = Vector2(310, 132)
		meow_slider.size = Vector2(376, 30)
		meow_slider.set_value_no_signal(saved_freq)
	if has_node("MeowPlayer"):
		$MeowPlayer.meow_delay = SaveManager.get_meow_delay(saved_freq)

	var meow_badge = Panel.new()
	meow_badge.position = Vector2(702, 127)
	meow_badge.size = Vector2(106, 38)
	meow_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_SUBTLE, 10, 2, 0, 0, 0))
	settings_panel.add_child(meow_badge)
	_meow_val_label = Label.new()
	_meow_val_label.name = "MeowValueLabel"
	_meow_val_label.position = Vector2(0, 0)
	_meow_val_label.size = Vector2(106, 38)
	_meow_val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_meow_val_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_meow_val_label.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_meow_val_label.add_theme_font_size_override("font_size", 18)
	meow_badge.add_child(_meow_val_label)

	var vol_label = Label.new()
	vol_label.text = "Master Volume"
	vol_label.position = Vector2(52, 184)
	vol_label.size = Vector2(246, 40)
	vol_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	vol_label.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	vol_label.add_theme_font_size_override("font_size", 23)
	settings_panel.add_child(vol_label)

	_vol_slider = HSlider.new()
	_vol_slider.name = "MasterVolumeSlider"
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.05
	_vol_slider.value = 0.0 if SaveManager.is_audio_muted() else SaveManager.get_master_volume()
	_vol_slider.position = Vector2(310, 190)
	_vol_slider.size = Vector2(376, 30)
	_vol_slider.value_changed.connect(set_master_volume)
	settings_panel.add_child(_vol_slider)

	var vol_badge = Panel.new()
	vol_badge.position = Vector2(702, 185)
	vol_badge.size = Vector2(98, 38)
	vol_badge.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.WOOD_SUBTLE, 10, 2, 0, 0, 0))
	settings_panel.add_child(vol_badge)
	_vol_val_label = Label.new()
	_vol_val_label.name = "VolumeValueLabel"
	_vol_val_label.position = Vector2(0, 0)
	_vol_val_label.size = Vector2(98, 38)
	_vol_val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vol_val_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_vol_val_label.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	_vol_val_label.add_theme_font_size_override("font_size", 18)
	vol_badge.add_child(_vol_val_label)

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
	_mute_btn.position = Vector2(812, 181)
	_mute_btn.size = Vector2(56, 46)
	_mute_btn.toggled.connect(func(pressed: bool):
		set_audio_muted(pressed)
		_mute_btn.icon = tex_off if pressed else tex_on
	)
	settings_panel.add_child(_mute_btn)

	# Row 3: Animation Speed selector
	var speed_label = Label.new()
	speed_label.name = "SpeedHeading"
	speed_label.text = "Animation Speed"
	speed_label.position = Vector2(52, 244)
	speed_label.size = Vector2(246, 42)
	speed_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	speed_label.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	speed_label.add_theme_font_size_override("font_size", 23)
	settings_panel.add_child(speed_label)

	_speed_buttons.clear()
	var speed_specs := [
		["1x", "1× Normal"],
		["2x", "2× Brisk"],
		["fast", "Fast"],
	]
	for si in range(speed_specs.size()):
		var skey: String = speed_specs[si][0]
		var stext: String = speed_specs[si][1]
		var sbtn := Button.new()
		sbtn.name = "SpeedButton_" + skey
		sbtn.text = stext
		sbtn.position = Vector2(310.0 + float(si) * 190.0, 242.0)
		sbtn.size = Vector2(178.0, 44.0)
		sbtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		sbtn.pressed.connect(_apply_speed_mode.bind(skey, true))
		settings_panel.add_child(sbtn)
		_speed_buttons[skey] = sbtn

	_refresh_audio_readouts()

	# --- Embedded House Wall Color Well (20 curated presets + inline-expanded Color Wheel) ---
	var wall_well = Panel.new()
	wall_well.name = "WallColorWell"
	wall_well.position = Vector2(32, 318)
	wall_well.size = Vector2(856, 266)
	wall_well.add_theme_stylebox_override("panel", UIStyle.make_well_style(16, 0, 0))
	settings_panel.add_child(wall_well)
	settings_panel.move_child(wall_well, 1)

	var wall_title = Label.new()
	wall_title.name = "WallColorHeading"
	wall_title.text = "House Wall Color"
	wall_title.position = Vector2(52, 334)
	wall_title.size = Vector2(280, 38)
	wall_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wall_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	wall_title.add_theme_font_size_override("font_size", 24)
	settings_panel.add_child(wall_title)

	_wall_color_preview = Panel.new()
	_wall_color_preview.name = "WallColorPreview"
	_wall_color_preview.position = Vector2(52, 378)
	_wall_color_preview.size = Vector2(26, 26)
	settings_panel.add_child(_wall_color_preview)

	_wall_color_label = Label.new()
	_wall_color_label.name = "WallColorValueLabel"
	_wall_color_label.position = Vector2(88, 374)
	_wall_color_label.size = Vector2(440, 32)
	_wall_color_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wall_color_label.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	_wall_color_label.add_theme_font_size_override("font_size", 19)
	settings_panel.add_child(_wall_color_label)

	_wall_color_wheel_btn = Button.new()
	_wall_color_wheel_btn.name = "ColorWheelButton"
	_wall_color_wheel_btn.text = "Color Wheel"
	_wall_color_wheel_btn.toggle_mode = true
	_wall_color_wheel_btn.position = Vector2(552, 338)
	_wall_color_wheel_btn.size = Vector2(194, 48)
	_wall_color_wheel_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_wall_color_wheel_btn, "amber", 21, 14)
	_wall_color_wheel_btn.toggled.connect(func(open: bool):
		_set_settings_wheel_open(open)
	)
	settings_panel.add_child(_wall_color_wheel_btn)

	_wall_color_reset_btn = Button.new()
	_wall_color_reset_btn.name = "WallColorResetButton"
	_wall_color_reset_btn.text = "Reset"
	_wall_color_reset_btn.position = Vector2(758, 338)
	_wall_color_reset_btn.size = Vector2(110, 48)
	_wall_color_reset_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_wall_color_reset_btn, "cream", 20, 14)
	_wall_color_reset_btn.pressed.connect(func():
		_select_preset_wall_color(GameConstants.DEFAULT_WALL_COLOR)
	)
	settings_panel.add_child(_wall_color_reset_btn)

	var preset_grid = GridContainer.new()
	preset_grid.name = "WallColorPresets"
	preset_grid.columns = 10
	preset_grid.position = Vector2(52, 422)
	preset_grid.size = Vector2(816, 142)
	preset_grid.add_theme_constant_override("h_separation", 10)
	preset_grid.add_theme_constant_override("v_separation", 12)
	settings_panel.add_child(preset_grid)

	_wall_swatch_buttons.clear()
	for preset in GameConstants.WALL_COLOR_PRESETS:
		var p_name: String = str(preset["name"])
		var p_hex: String = str(preset["hex"]).to_upper()
		var sw := Button.new()
		sw.name = "Swatch_" + p_hex.substr(1)
		sw.custom_minimum_size = Vector2(72, 60)
		sw.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		sw.tooltip_text = "%s (%s)" % [p_name, p_hex]
		sw.add_theme_font_size_override("font_size", 24)
		sw.pressed.connect(_select_preset_wall_color.bind(p_hex))
		preset_grid.add_child(sw)
		_wall_swatch_buttons[p_hex] = sw

	# Embedded Custom Wall Color pane (sits cleanly INSIDE the expanded centered Settings modal — never overlaps HUD!)
	_wall_color_wheel_panel = Panel.new()
	_wall_color_wheel_panel.name = "WallColorWheelPanel"
	_wall_color_wheel_panel.visible = false
	_wall_color_wheel_panel.z_index = UIStyle.Z_MODAL + 2
	_wall_color_wheel_panel.position = Vector2(1234, 258)
	_wall_color_wheel_panel.size = Vector2(328, 474)
	_wall_color_wheel_panel.add_theme_stylebox_override("panel", UIStyle.make_well_style(16, 0, 0))
	add_child(_wall_color_wheel_panel)

	var wheel_title = Label.new()
	wheel_title.text = "Custom Wall Color"
	wheel_title.position = Vector2(12, 14)
	wheel_title.size = Vector2(304, 34)
	wheel_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wheel_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	wheel_title.add_theme_font_size_override("font_size", 23)
	_wall_color_wheel_panel.add_child(wheel_title)

	_wall_color_picker = ColorPicker.new()
	_wall_color_picker.name = "WallColorPicker"
	_wall_color_picker.position = Vector2(14, 54)
	_wall_color_picker.size = Vector2(300, 342)
	_wall_color_picker.picker_shape = ColorPicker.SHAPE_HSV_WHEEL
	_wall_color_picker.edit_alpha = false
	_wall_color_picker.sliders_visible = false
	_wall_color_picker.color_modes_visible = false
	_wall_color_picker.presets_visible = false
	_wall_color_picker.sampler_visible = false
	_wall_color_picker.can_add_swatches = false
	_wall_color_picker.hex_visible = true
	_wall_color_picker.deferred_mode = false
	var picker_theme := Theme.new()
	picker_theme.set_color("font_color", "Label", UIStyle.INK_DARK)
	picker_theme.set_color("font_color", "LineEdit", UIStyle.INK_DARK)
	picker_theme.set_color("caret_color", "LineEdit", UIStyle.WOOD_DARK)
	picker_theme.set_color("selection_color", "LineEdit", Color(UIStyle.BTN_AMBER.r, UIStyle.BTN_AMBER.g, UIStyle.BTN_AMBER.b, 0.35))
	var hex_box := UIStyle.make_panel_style(Color.WHITE, UIStyle.WOOD_BORDER, 8, 2, 0, 10, 4)
	picker_theme.set_stylebox("normal", "LineEdit", hex_box)
	picker_theme.set_stylebox("focus", "LineEdit", UIStyle.make_panel_style(Color.WHITE, UIStyle.FOCUS_RING_LIGHT, 8, 3, 0, 10, 4))
	_wall_color_picker.theme = picker_theme
	_wall_color_picker.color = SaveManager.get_wall_color_obj()
	_wall_color_picker.color_changed.connect(_on_wall_color_picker_changed)
	_wall_color_wheel_panel.add_child(_wall_color_picker)

	var wheel_done = Button.new()
	wheel_done.name = "CloseWheelButton"
	wheel_done.text = "Done"
	wheel_done.position = Vector2(94, 412)
	wheel_done.size = Vector2(140, 46)
	wheel_done.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(wheel_done, "green", 22, 14)
	wheel_done.pressed.connect(func():
		if is_instance_valid(_wall_color_wheel_btn):
			_wall_color_wheel_btn.set_pressed_no_signal(false)
		_set_settings_wheel_open(false)
	)
	_wall_color_wheel_panel.add_child(wheel_done)

	_wall_color_sync_timer = Timer.new()
	_wall_color_sync_timer.one_shot = true
	_wall_color_sync_timer.wait_time = 0.65
	_wall_color_sync_timer.timeout.connect(_flush_wall_color_to_backend)
	add_child(_wall_color_sync_timer)

	# --- Shortcuts Hint + Balanced 3-Button Footer ---
	var controls_label = Label.new()
	controls_label.name = "ControlsHint"
	controls_label.text = "Space: Next Cat  ·  Enter: End Day  ·  Esc / Right-Click: Cancel"
	controls_label.position = Vector2(32, 602)
	controls_label.size = Vector2(856, 32)
	controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_label.add_theme_color_override("font_color", UIStyle.INK_MUTED)
	controls_label.add_theme_font_size_override("font_size", 19)
	settings_panel.add_child(controls_label)

	_settings_footer_divider = UIStyle.make_divider(856.0, 2.0)
	_settings_footer_divider.position = Vector2(32, 646)
	settings_panel.add_child(_settings_footer_divider)

	_restart_btn = Button.new()
	_restart_btn.name = "RestartRunButton"
	_restart_btn.text = "Restart Run"
	_restart_btn.position = Vector2(32, 672)
	_restart_btn.size = Vector2(270, 66)
	_restart_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_restart_btn, "amber", 24, 14)
	_restart_btn.pressed.connect(func():
		if not _restart_armed:
			_restart_armed = true
			_exit_armed = false
			_restart_btn.text = "! Confirm Restart?"
			UIStyle.style_button(_restart_btn, "coral", 23, 14)
			if is_instance_valid(_exit_scenarios_btn):
				_exit_scenarios_btn.text = "Back to Scenarios"
				UIStyle.style_button(_exit_scenarios_btn, "coral", 24, 14)
		else:
			_reset_run_control_confirmations()
			_on_exit_settings_pressed()
			emit_signal("restart_run")
	)
	settings_panel.add_child(_restart_btn)

	_exit_scenarios_btn = Button.new()
	_exit_scenarios_btn.name = "BackToScenariosButton"
	_exit_scenarios_btn.text = "Back to Scenarios"
	_exit_scenarios_btn.position = Vector2(320, 672)
	_exit_scenarios_btn.size = Vector2(298, 66)
	_exit_scenarios_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(_exit_scenarios_btn, "coral", 24, 14)
	_exit_scenarios_btn.pressed.connect(func():
		if not _exit_armed:
			_exit_armed = true
			_restart_armed = false
			_exit_scenarios_btn.text = "! Confirm (Loss)?" if day >= GameConstants.MIN_LOSS_ON_EXIT_DAY else "! Confirm Exit?"
			UIStyle.style_button(_exit_scenarios_btn, "coral", 23, 14)
			if is_instance_valid(_restart_btn):
				_restart_btn.text = "Restart Run"
				UIStyle.style_button(_restart_btn, "amber", 24, 14)
		else:
			_reset_run_control_confirmations()
			_on_exit_settings_pressed()
			emit_signal("return_to_scenarios")
	)
	settings_panel.add_child(_exit_scenarios_btn)
	_reset_run_control_confirmations()

	var exit_btn: Button = settings_panel.get_node_or_null("ExitSettings")
	if exit_btn:
		exit_btn.text = "Resume"
		exit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		UIStyle.style_button(exit_btn, "green", 24, 14)
		exit_btn.position = Vector2(636, 672)
		exit_btn.size = Vector2(252, 66)

	# Guarantee SettingsScrim < Settings < WallColorWheelPanel in reverse-tree GUI hit-test order (P0-1)
	_raise_settings_modal()

func _setup_targeting_overlay() -> void:
	_targeting_overlay = Node2D.new()
	_targeting_overlay.name = "TargetingOverlay"
	_targeting_overlay.z_index = 950
	_targeting_overlay.draw.connect(_draw_targeting_overlay)
	add_child(_targeting_overlay)

func _redraw_targeting_overlay() -> void:
	if is_instance_valid(_targeting_overlay):
		_targeting_overlay.queue_redraw()

func _get_targeting_action_verb(cat: Cat) -> String:
	if cat == null:
		return "Target"
	match cat.ability_type:
		Cat.AbilityType.BOOT, Cat.AbilityType.BOOT_RANDOM_ADJACENT:
			return "Boot"
		Cat.AbilityType.SCORE_CAT:
			return "Score"
		Cat.AbilityType.BUFF_CAT:
			return "Buff (+1 P)"
		Cat.AbilityType.VAMPIRE_BITE:
			return "Bite"
		Cat.AbilityType.STAR_SWAP:
			return "Star Swap"
		Cat.AbilityType.COPY_CAT:
			return "Copy"
		Cat.AbilityType.REMOVE_CAT:
			return "Remove"
		Cat.AbilityType.GAMBLE:
			match _pending_gamble_roll:
				Cat.GAMBLE_POP_1_ROLL:
					return "Give +1 Pop"
				Cat.GAMBLE_CASH_1_ROLL:
					return "Give +$1 Cash"
				Cat.GAMBLE_CASH_2_ROLL:
					return "Give +$2 Cash"
				Cat.GAMBLE_DOUBLE_ROLL:
					return "Double Cash"
				_:
					return "Gamble (d6)"
		Cat.AbilityType.SCORE_AND_RETURN:
			return "Catch & Score"
		_:
			return "Target"

func _update_targeting_banner_prompt() -> void:
	if not is_instance_valid(_targeting_prompt) or targeting_cat == null:
		return
	var verb := _get_targeting_action_verb(targeting_cat)
	if is_instance_valid(_hovered_target_sprite) and _hovered_target_sprite.is_valid_target() and _hovered_target_sprite.cat != null:
		_targeting_prompt.text = "Click to [b][color=%s]%s[/color][/b] [b]%s[/b]" % [
			UIStyle.CASH_HEX_ON_CREAM, verb, _hovered_target_sprite.cat.name
		]
	else:
		var desc := UIStyle.remap_bbcode_for_cream(targeting_cat.ability_description.strip_edges())
		_targeting_prompt.text = "Select a target to [b][color=%s]%s[/color][/b]  ·  %s" % [
			UIStyle.ABILITY_HEX_ON_CREAM, verb, desc
		]

func _show_targeting_banner(cat: Cat, source_sprite: Node) -> void:
	if is_instance_valid(_targeting_kicker):
		_targeting_kicker.text = "ACTIVE ABILITY  ·  %s" % cat.name.to_upper()
	if is_instance_valid(_targeting_avatar):
		var tex: Texture2D = null
		if is_instance_valid(source_sprite) and source_sprite.has_method("get_current_frame_texture"):
			tex = source_sprite.get_current_frame_texture()
		_targeting_avatar.texture = tex
	_update_targeting_banner_prompt()
	if is_instance_valid(_targeting_banner):
		_targeting_banner.visible = true
	if cancel_targeting_button:
		cancel_targeting_button.visible = true
	_refresh_scenario_breadcrumb()

func _setup_cancel_targeting_button() -> void:
	$ToolTip.tooltip_delay = 0.0
	$ToolTip.hide_tooltip()

	# Dedicated compact HBoxContainer TargetingBanner — never overlaps CancelTargetingButton!
	_targeting_banner = PanelContainer.new()
	_targeting_banner.name = "TargetingBanner"
	_targeting_banner.visible = false
	_targeting_banner.z_index = UIStyle.Z_OVERLAY + 10
	_targeting_banner.position = Vector2(180, 18)
	_targeting_banner.custom_minimum_size = Vector2(1060, 82)
	_targeting_banner.size = Vector2(1060, 82)
	_targeting_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	_targeting_banner.add_theme_stylebox_override(
		"panel",
		UIStyle.make_panel_style(UIStyle.CREAM_BG, UIStyle.ABILITY_ORB_BORDER, 18, 3, 10, 16, 10)
	)
	add_child(_targeting_banner)

	var hbox := HBoxContainer.new()
	hbox.name = "BannerRow"
	hbox.add_theme_constant_override("separation", 16)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_targeting_banner.add_child(hbox)

	var avatar_well := PanelContainer.new()
	avatar_well.custom_minimum_size = Vector2(58, 58)
	avatar_well.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avatar_well.add_theme_stylebox_override(
		"panel",
		UIStyle.make_panel_style(UIStyle.ABILITY_ORB_BG, UIStyle.ABILITY_ORB_BORDER, 12, 2, 0, 4, 4)
	)
	hbox.add_child(avatar_well)

	_targeting_avatar = TextureRect.new()
	_targeting_avatar.name = "CasterAvatar"
	_targeting_avatar.custom_minimum_size = Vector2(46, 46)
	_targeting_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_targeting_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	avatar_well.add_child(_targeting_avatar)

	var copy_box := VBoxContainer.new()
	copy_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	copy_box.add_theme_constant_override("separation", 2)
	hbox.add_child(copy_box)

	_targeting_kicker = Label.new()
	_targeting_kicker.name = "TargetingKicker"
	_targeting_kicker.text = "ACTIVE ABILITY"
	_targeting_kicker.add_theme_color_override("font_color", UIStyle.ABILITY_COLOR_ON_CREAM)
	_targeting_kicker.add_theme_font_size_override("font_size", 14)
	copy_box.add_child(_targeting_kicker)

	_targeting_prompt = RichTextLabel.new()
	_targeting_prompt.name = "TargetingPrompt"
	_targeting_prompt.bbcode_enabled = true
	_targeting_prompt.fit_content = true
	_targeting_prompt.scroll_active = false
	_targeting_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_targeting_prompt.add_theme_color_override("default_color", UIStyle.INK_DARK)
	UIStyle.apply_rich_text_fonts(_targeting_prompt, 20, 21)
	copy_box.add_child(_targeting_prompt)

	cancel_targeting_button = Button.new()
	cancel_targeting_button.name = "CancelTargetingButton"
	cancel_targeting_button.text = "Cancel (Esc)"
	cancel_targeting_button.visible = false
	cancel_targeting_button.custom_minimum_size = Vector2(190, 54)
	cancel_targeting_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cancel_targeting_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UIStyle.style_button(cancel_targeting_button, "coral", 22, 14)
	cancel_targeting_button.pressed.connect(cancel_targeting)
	hbox.add_child(cancel_targeting_button)

func _is_valid_ability_target(source_cat: Cat, candidate: Cat) -> bool:
	if source_cat.ability_type == Cat.AbilityType.STAR_SWAP:
		for outside_cat in cats_outside:
			if outside_cat.star != candidate.star:
				return true
		return false
	if source_cat.ability_type == Cat.AbilityType.COPY_CAT:
		if source_cat.has_method("can_copy_target"):
			return source_cat.can_copy_target(candidate)
		return candidate != source_cat and KirbyCat.is_copyable_ability(candidate.ability_type)
	if source_cat.ability_type == Cat.AbilityType.REMOVE_CAT:
		return can_remove_cat_from_deck(source_cat, candidate)
	if source_cat.ability_type == Cat.AbilityType.GAMBLE:
		return can_gamble_target(source_cat, candidate)
	if source_cat.ability_type == Cat.AbilityType.VAMPIRE_BITE:
		return can_vampire_bite(source_cat, candidate)
	if source_cat.ability_type == Cat.AbilityType.SCORE_AND_RETURN:
		return can_score_and_return(source_cat, candidate)
	if source_cat.ability_type == Cat.AbilityType.BOOT_RANDOM_ADJACENT:
		return Cat.is_adjacent_boot_target(source_cat, candidate, cats_inside)
	return true

func _update_target_highlights(source_cat: Cat) -> void:
	for sprite in cat_sprites:
		if not is_instance_valid(sprite):
			continue
		if sprite.cat == source_cat:
			sprite.set_target_state(2) # CASTING
		elif _is_valid_ability_target(source_cat, sprite.cat):
			sprite.set_target_state(1) # VALID
		else:
			sprite.set_target_state(-1) # INVALID

func _clear_target_highlights() -> void:
	for sprite in cat_sprites:
		if is_instance_valid(sprite):
			sprite.set_target_state(0)

func _on_cat_hover_changed(cat_object: Node, is_hovered: bool) -> void:
	if bust_salvage_active and not bust_salvage_resolving:
		if is_hovered and is_instance_valid(cat_object) and cat_object.is_valid_target():
			_hovered_salvage_sprite = cat_object
			_update_bust_banner_prompt()
		elif _hovered_salvage_sprite == cat_object:
			_hovered_salvage_sprite = null
			_update_bust_banner_prompt()
		return
	if is_hovered:
		if targeting_ability and is_instance_valid(cat_object) and cat_object.is_valid_target():
			_hovered_target_sprite = cat_object
			_update_targeting_banner_prompt()
			_redraw_targeting_overlay()
	elif _hovered_target_sprite == cat_object:
		_hovered_target_sprite = null
		_update_targeting_banner_prompt()
		_redraw_targeting_overlay()

func cancel_targeting() -> void:
	if _pending_gamble_roll > 0:
		return
	if targeting_cat != null:
		targeting_cat.targeting_ability = false
	targeting_cat = null
	_targeting_source_sprite = null
	_fetching_source_cat = null
	_fetching_source_sprite = null
	targeting_ability = false
	_hovered_target_sprite = null
	_clear_target_highlights()
	if is_instance_valid(_targeting_banner):
		_targeting_banner.visible = false
	if cancel_targeting_button:
		cancel_targeting_button.visible = false
	$ToolTip.hide_tooltip()
	refresh_ui()
	_refresh_scenario_breadcrumb()
	_redraw_targeting_overlay()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if not _last_input_was_touch:
			_last_input_was_touch = true
			if targeting_ability:
				_redraw_targeting_overlay()
	elif event is InputEventMouseMotion:
		if _last_input_was_touch:
			_last_input_was_touch = false
			if targeting_ability:
				_redraw_targeting_overlay()

func _unhandled_input(event: InputEvent) -> void:
	if targeting_ability and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		cancel_targeting()
	
func has_cats_to_admit() -> bool:
	return next_cat != null or not cats_outside.is_empty()

func can_open_door() -> bool:
	if trouble >= GameConstants.MAX_NOISE or house_full or day_over or ending_day or teleporting or _active_extra_chains > 0 or _active_gamble_rolls > 0 or _pending_gamble_roll > 0:
		return false
	if not has_cats_to_admit():
		return false
	if len(cats_inside) >= cat_tower_size:
		return false
	return true

func _update_next_cat_button() -> void:
	var is_disabled = not can_open_door()
	var mobile := UIStyle.is_mobile_web()
	var peeking_visible := (next_cat != null) and is_instance_valid(_peek_card) and _peek_card.visible
	var salvage_visible := is_instance_valid(_salvage_card) and _salvage_card.visible
	# Hide separate bottom NextCatButton while PeekCard or Bust Salvage Card is active!
	$NextCatButton.visible = (not peeking_visible) and (not salvage_visible)
	$NextCatButton.disabled = is_disabled
	$NextCatButton.mouse_default_cursor_shape = Control.CURSOR_ARROW if is_disabled else Control.CURSOR_POINTING_HAND
	if next_cat != null:
		$NextCatButton.text = "Admit Cat"
	elif teleporting:
		$NextCatButton.text = "Teleporting..."
	elif _active_extra_chains > 0:
		$NextCatButton.text = "Admitting..."
	elif _active_gamble_rolls > 0:
		$NextCatButton.text = "Rolling..."
	elif _pending_gamble_roll > 0:
		$NextCatButton.text = "Pick Cat..."
	elif not day_over and len(cats_inside) >= cat_tower_size:
		$NextCatButton.text = "Tower Full (%d / %d)" % [cats_inside.size(), cat_tower_size]
	elif not cats_outside.is_empty():
		$NextCatButton.text = "Next Cat (%d)" % cats_outside.size()
	else:
		$NextCatButton.text = "No Cats Left"

	if has_node("ViewDeckButton"):
		$ViewDeckButton.text = "View Cats (%d)" % cats_outside.size()

	# De-emphasize Next Cat to calm cream when 4/4 Stars Win is ready so Win Game! is unmistakable hero
	var should_deemphasize := is_ready_to_win() and not is_disabled
	if should_deemphasize != _next_cat_win_deemphasized:
		_next_cat_win_deemphasized = should_deemphasize
		UIStyle.style_button(
			$NextCatButton,
			"cream" if should_deemphasize else "green",
			48 if mobile else (26 if should_deemphasize else 32),
			26 if mobile else 20
		)
	if is_instance_valid(_next_cat_keycap):
		_next_cat_keycap.visible = (not mobile) and (not is_disabled) and (not should_deemphasize)
	if is_instance_valid(_peek_admit_btn):
		_peek_admit_btn.disabled = is_disabled
	if is_instance_valid(_peek_admit_keycap):
		_peek_admit_keycap.visible = (not mobile) and (not is_disabled)
	if is_instance_valid(_peek_deck_label) and next_cat != null:
		_peek_deck_label.text = _format_peek_outside_text()
		_refresh_peek_card_details(next_cat)

func refresh_ui() -> void:
	for cat_sprite in cat_sprites:
		if not is_instance_valid(cat_sprite):
			continue
		var live_pop: int = cat_sprite.cat.get_popularity(cats_inside, cat_tower_size)
		var live_cash: int = cat_sprite.cat.get_cash(cats_inside)
		cat_sprite.get_node("PopularityLabel").text = str(live_pop)
		cat_sprite.get_node("CashLabel").text = str(live_cash)
		if cat_sprite.has_method("set_live_stats"):
			cat_sprite.set_live_stats(live_pop, live_cash, total_cash)
		cat_sprite.refresh_display()
	update_stats()
	_update_next_cat_button()
	if not targeting_ability:
		$ToolTip.hide()

func is_modal_open() -> bool:
	return (has_node("Settings") and $Settings.visible) or (has_node("ViewDeck") and $ViewDeck.visible) or (has_node("ViewShop") and $ViewShop.visible)

func is_ready_to_win() -> bool:
	if trouble >= GameConstants.MAX_NOISE or house_full or day_over or ending_day:
		return false
	var stars = 0
	for c in cats_inside:
		if c != null and c.star:
			stars += 1
	return stars >= GameConstants.STARS_TO_WIN

func handle_open_door_hotkey() -> bool:
	if is_modal_open() or not door_can_be_opened or _active_extra_chains > 0:
		return false
	if is_ready_to_win():
		# Protect against accidentally Space-drawing past a 4-Star win!
		var end_btn: Button = $EndDayButton
		end_btn.pivot_offset = end_btn.size * 0.5
		var tw = create_tween()
		tw.tween_property(end_btn, "scale", Vector2(1.09, 1.09), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(end_btn, "scale", Vector2.ONE, 0.10)
		return false
	open_door()
	door_can_be_opened = false
	var tempTimer = get_tree().create_timer(0.25)
	tempTimer.timeout.connect(func():
		if not timer_cancelled and _active_extra_chains == 0 and _active_gamble_rolls == 0 and _pending_gamble_roll == 0 and not teleporting and not ending_day:
			door_can_be_opened = true
			timer_cancelled = false
	)
	return true

func handle_cancel_hotkey() -> bool:
	if has_node("Settings") and $Settings.visible:
		_on_exit_settings_pressed()
		return true
	if has_node("ViewDeck") and $ViewDeck.visible:
		$ViewDeck._on_exit_pressed()
		return true
	if has_node("ViewShop") and $ViewShop.visible:
		$ViewShop._on_exit_pressed()
		return true
	if targeting_ability or targeting_cat != null:
		cancel_targeting()
		return true
	return false

func handle_end_day_hotkey() -> bool:
	if is_modal_open() or bust_salvage_active or bust_salvage_resolving:
		return false
	end_day()
	return true

func _process(_delta):
	if Input.is_action_just_pressed("open_door"):
		handle_open_door_hotkey()
	
	# Close modals or cancel active ability on Esc
	if Input.is_action_just_pressed("cancel"):
		handle_cancel_hotkey()
		
	if Input.is_action_just_pressed("end_day"):
		handle_end_day_hotkey()
	
	if targeting_ability:
		var new_mouse = get_local_mouse_position()
		if new_mouse != mouse_position:
			mouse_position = new_mouse
			_redraw_targeting_overlay()

func get_targeting_arrow_endpoint() -> Vector2:
	if is_instance_valid(_hovered_target_sprite) and _hovered_target_sprite.is_valid_target():
		return to_local(_hovered_target_sprite.get_sprite_center_global())
	return mouse_position

func should_draw_targeting_arrow() -> bool:
	return targeting_ability and not _last_input_was_touch and not is_modal_open()

func _draw_targeting_overlay() -> void:
	if not should_draw_targeting_arrow() or not is_instance_valid(_targeting_overlay):
		return
	var target_pos = get_targeting_arrow_endpoint()
	var snapped = is_instance_valid(_hovered_target_sprite) and _hovered_target_sprite.is_valid_target()
	var glow_color = Color(0.25, 1.0, 0.45, 0.42) if snapped else Color(0.1, 0.92, 1.0, 0.38)
	var core_color = Color(0.45, 1.0, 0.55, 0.96) if snapped else Color(0.85, 0.98, 1.0, 0.95)
	var origin_color = Color(1.0, 0.9, 0.2, 0.98)

	var dir = target_pos - targeted_from
	var dist = dir.length()
	_targeting_overlay.draw_circle(targeted_from, 13.0, glow_color)
	_targeting_overlay.draw_circle(targeted_from, 7.0, origin_color)
	if dist <= 16.0:
		return

	var n = dir / dist
	var perp = Vector2(-n.y, n.x)
	var tip = target_pos - n * (32.0 if snapped else 4.0)
	var shaft_end = tip - n * 18.0
	if (shaft_end - targeted_from).dot(n) > 0.0:
		_targeting_overlay.draw_line(targeted_from, shaft_end, glow_color, 14.0, true)
		_targeting_overlay.draw_line(targeted_from, shaft_end, core_color, 5.5, true)

	var head_len = 26.0
	var head_half_w = 14.0
	var p1 = tip
	var p2 = tip - n * head_len + perp * head_half_w
	var p3 = tip - n * head_len - perp * head_half_w
	_targeting_overlay.draw_colored_polygon(PackedVector2Array([p1 + n * 3.0, p2 - n * 2.0 + perp * 3.0, p3 - n * 2.0 - perp * 3.0]), glow_color)
	_targeting_overlay.draw_colored_polygon(PackedVector2Array([p1, p2, p3]), core_color)
	if snapped:
		_targeting_overlay.draw_arc(target_pos, 34.0, 0.0, TAU, 32, glow_color, 6.0, true)
		_targeting_overlay.draw_arc(target_pos, 34.0, 0.0, TAU, 32, core_color, 2.5, true)

func _highlight_synergies_for(source_cat: Cat) -> void:
	for sprite in cat_sprites:
		if not is_instance_valid(sprite) or sprite.cat == source_cat:
			continue
		var color: Color = source_cat.get_synergy_highlight_color(sprite.cat)
		if color.a > 0.0:
			sprite.flash_highlight(color, score_animation_delay)

func score_cats():
	var board_totals: Dictionary = get_current_board_score()
	var total_day_pop: int = int(board_totals.get("pop", 0))
	var total_day_cash: int = int(board_totals.get("cash", 0))
	if is_instance_valid(_scoring_banner) and is_instance_valid(_scoring_banner_label):
		var p_sign := "+" if total_day_pop >= 0 else ""
		_scoring_banner_label.text = "Scoring Day %d  ·  Popularity (%s%d P)" % [day, p_sign, total_day_pop]
		_scoring_banner.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.SURFACE_COCOA, UIStyle.POP_COLOR, 28, 3, 10, 24, 8))
		_scoring_banner.visible = true
		_refresh_scenario_breadcrumb()
	for cat_in_house in cat_sprites.duplicate():
		if not is_instance_valid(cat_in_house) or cat_in_house.cat == null:
			continue
		if run_stats != null:
			run_stats.record_cat_base_pop(cat_in_house.cat)
			run_stats.record_cat_base_cash(cat_in_house.cat)
		var pop = cat_in_house.cat.get_popularity(cats_inside, cat_tower_size)
		if pop != 0:
			total_pop = min(GameConstants.MAX_POPULARITY, total_pop + pop)
			scored_pop += pop
			if run_stats != null:
				run_stats.record_cat_score(cat_in_house.cat, pop, 0)
			_highlight_synergies_for(cat_in_house.cat)
			_play_synergy_accent_for(cat_in_house, false)
			cat_in_house.score_popularity_animation(pop, score_animation_delay)
	await get_tree().create_timer(score_animation_delay).timeout
	if not is_inside_tree():
		return
	$UI.set_popularity(total_pop)

	if is_instance_valid(_scoring_banner) and is_instance_valid(_scoring_banner_label):
		var c_str := ("+$%d" % total_day_cash) if total_day_cash >= 0 else ("-$%d" % abs(total_day_cash))
		_scoring_banner_label.text = "Scoring Day %d  ·  Cash (%s)" % [day, c_str]
		_scoring_banner.add_theme_stylebox_override("panel", UIStyle.make_panel_style(UIStyle.SURFACE_COCOA, UIStyle.CASH_COLOR, 28, 3, 10, 24, 8))
	for cat_in_house in cat_sprites.duplicate():
		if not is_instance_valid(cat_in_house) or cat_in_house.cat == null:
			continue
		var cash = cat_in_house.cat.get_cash(cats_inside)
		total_cash = min(GameConstants.MAX_CASH, total_cash + cash)
		scored_cash += cash
		if cash != 0:
			if run_stats != null:
				run_stats.record_cat_score(cat_in_house.cat, 0, cash)
			_highlight_synergies_for(cat_in_house.cat)
			_play_synergy_accent_for(cat_in_house, true)
		cat_in_house.score_cash_animation(cash, score_animation_delay)
	$UI.set_cash(total_cash)
		
func _apply_cat_score_immediately(cat: Cat) -> Dictionary:
	if cat == null:
		return {"pop": 0, "cash": 0}
	var pop: int = cat.get_popularity(cats_inside, cat_tower_size)
	var cash: int = cat.get_cash(cats_inside)
	if pop != 0:
		total_pop = min(GameConstants.MAX_POPULARITY, total_pop + pop)
		scored_pop += pop
		if run_stats != null:
			run_stats.record_cat_score(cat, pop, 0)
	if cash != 0:
		total_cash = min(GameConstants.MAX_CASH, total_cash + cash)
		scored_cash += cash
		if run_stats != null:
			run_stats.record_cat_score(cat, 0, cash)
	if not day_over and not ending_day:
		update_stats()
	return {"pop": pop, "cash": cash}

func _play_score_cat_animations(cat_in_house: Variant, cat: Cat, pop: int, cash: int, animation_duration: float) -> void:
	if pop != 0:
		var pop_sp = cat_in_house if is_instance_valid(cat_in_house) else _find_sprite_for_cat(cat)
		if is_instance_valid(pop_sp):
			_play_synergy_accent_for(pop_sp, false)
			pop_sp.score_popularity_animation(pop, animation_duration)
		await get_tree().create_timer(animation_duration).timeout
		if not is_inside_tree():
			return
	if cash != 0:
		var cash_sp = cat_in_house if is_instance_valid(cat_in_house) else _find_sprite_for_cat(cat)
		if is_instance_valid(cash_sp):
			_play_synergy_accent_for(cash_sp, true)
			cash_sp.score_cash_animation(cash, animation_duration)
		await get_tree().create_timer(animation_duration).timeout
		if not is_inside_tree():
			return
	if not day_over and not ending_day:
		update_stats()

func score_cat(cat_in_house: Variant, animation_duration):
	if not is_instance_valid(cat_in_house) or cat_in_house.cat == null:
		return
	var cat: Cat = cat_in_house.cat
	var scored: Dictionary = _apply_cat_score_immediately(cat)
	await _play_score_cat_animations(cat_in_house, cat, int(scored["pop"]), int(scored["cash"]), float(animation_duration))
	
func _clean_up_all_day_cats() -> void:
	var seen: Dictionary = {}
	var pool: Array[Cat] = []
	for c in cat_resources:
		pool.append(c)
	for c in cats_inside:
		pool.append(c)
	for c in cats_outside:
		pool.append(c)
	if next_cat != null:
		pool.append(next_cat)
	for c in pool:
		if c != null and not seen.has(c.get_instance_id()):
			seen[c.get_instance_id()] = true
			c.silenced = false
			c.clean_up()

func get_current_board_score() -> Dictionary:
	var board_pop: int = 0
	var board_cash: int = 0
	for cat in cats_inside:
		if cat != null:
			board_pop += cat.get_popularity(cats_inside, cat_tower_size)
			board_cash += cat.get_cash(cats_inside)
	return {"pop": board_pop, "cash": board_cash}

func get_winning_day_score() -> Dictionary:
	if _has_winning_day_score:
		return {"pop": winning_day_pop, "cash": winning_day_cash}
	var board = get_current_board_score()
	return {
		"pop": scored_pop + int(board.get("pop", 0)),
		"cash": scored_cash + int(board.get("cash", 0)),
	}

func end_day() -> void:
	if ending_day or teleporting or _active_gamble_rolls > 0 or _pending_gamble_roll > 0:
		return
	CatInHouseScript.dismiss_all_pinned_tooltips()
	if targeting_ability:
		cancel_targeting()
	bust_salvage_active = false
	bust_salvage_resolving = false
	_hovered_salvage_sprite = null
	_touch_salvage_preview_sprite = null
	_selected_salvage_sprite = null
	if is_instance_valid(_salvage_card):
		_salvage_card.visible = false
	ending_day = true
	$EndDayButton.disabled = true
	door_can_be_opened = false
	_update_next_cat_button()
	for sp in cat_sprites:
		if is_instance_valid(sp):
			sp.interactive_in_house = false
			sp.refresh_display()

	# Check Win
	var star_count = 0
	var inside_names: Array[String] = []
	for cat in cats_inside:
		if cat != null:
			inside_names.append(cat.name)
			if cat.star:
				star_count += 1
			
	if trouble < GameConstants.MAX_NOISE and not house_full and not day_over:
		if star_count >= GameConstants.STARS_TO_WIN:
			var board_score = get_current_board_score()
			if run_stats != null:
				run_stats.winning_stars = star_count
				for c in cats_inside:
					if c != null:
						run_stats.record_cat_base_pop(c)
						run_stats.record_cat_base_cash(c)
						if c.name == "Mew Cat":
							run_stats.record_won_with_mew(c)
						run_stats.record_cat_score(c, c.get_popularity(cats_inside, cat_tower_size), c.get_cash(cats_inside))
			winning_day_pop = scored_pop + int(board_score.get("pop", 0))
			winning_day_cash = scored_cash + int(board_score.get("cash", 0))
			_has_winning_day_score = true
			_log_house_action("day_end", {
				"outcome": "won",
				"pop_earned": winning_day_pop,
				"cash_earned": winning_day_cash,
				"stars": star_count,
				"noise": trouble,
				"cats_inside": inside_names,
			})
			_clean_up_all_day_cats()
			emit_signal("win_game")
			return
			
		day_over = true
		score_cats()
		await get_tree().create_timer(score_animation_delay * 2).timeout
		if not is_inside_tree():
			return

	if day >= GameConstants.MAX_DAYS and run_stats != null:
		run_stats.record_final_day_stars(star_count)
	var day_outcome: String = "bust_overflow" if house_full else ("bust_noise" if trouble >= GameConstants.MAX_NOISE else "scored")
	_log_house_action("day_end", {
		"outcome": day_outcome,
		"pop_earned": scored_pop,
		"cash_earned": scored_cash,
		"stars": star_count,
		"noise": trouble,
		"cats_inside": inside_names,
		"salvaged_cat": salvaged_cat.name if salvaged_cat != null else "",
	})
	_clean_up_all_day_cats()
		
	emit_signal("scene_ended", trouble >= GameConstants.MAX_NOISE or house_full)
	
func view_deck(pick_cat : bool):
	CatInHouseScript.dismiss_all_pinned_tooltips()
	if has_node("UI") and $UI.has_method("hide_stat_tooltip"):
		$UI.hide_stat_tooltip()
	$ViewDeck.z_index = UIStyle.Z_MODAL - 10
	$ViewDeck.visible = true
	var title = ("Pick a Cat to Fetch (%d)" % cats_outside.size()) if pick_cat else ("Cats Outside (%d)" % cats_outside.size())
	$ViewDeck.draw_cats(cats_outside, pick_cat, title, trouble)
	$UI.hide()
	_redraw_targeting_overlay()

func _canonical_shop_cat_name(cat: Cat) -> String:
	if cat == null:
		return ""
	if cat is CopyCatScript:
		return CopyCatScript.BASE_NAME
	if cat is KirbyCatScript:
		return KirbyCatScript.BASE_NAME
	return cat.name

func _collect_owned_shop_counts() -> Dictionary:
	var counts: Dictionary = {}
	var seen: Array[Cat] = []
	for arr in [cats_inside, cats_outside]:
		for c in arr:
			if c == null or c in seen:
				continue
			seen.append(c)
			var cname := _canonical_shop_cat_name(c)
			counts[cname] = int(counts.get(cname, 0)) + 1
	if next_cat != null and not (next_cat in seen):
		var cname := _canonical_shop_cat_name(next_cat)
		counts[cname] = int(counts.get(cname, 0)) + 1
	return counts

func view_shop() -> void:
	if not has_node("ViewShop"):
		return
	CatInHouseScript.dismiss_all_pinned_tooltips()
	if has_node("UI") and $UI.has_method("hide_stat_tooltip"):
		$UI.hide_stat_tooltip()
	var is_busted: bool = day_over or trouble >= GameConstants.MAX_NOISE or house_full
	var earned_pop: int = 0
	var earned_cash: int = 0
	if not is_busted:
		for c in cats_inside:
			if c != null:
				earned_pop += c.get_popularity(cats_inside, cat_tower_size)
				earned_cash += c.get_cash(cats_inside)
	_ui_was_visible_before_shop = $UI.visible
	$UI.hide()
	$ViewShop.z_index = UIStyle.Z_MODAL - 10
	$ViewShop.visible = true
	$ViewShop.open_shop_preview(
		available_shop_cats,
		_collect_owned_shop_counts(),
		cat_tower_size,
		total_pop,
		earned_pop,
		total_cash,
		earned_cash,
		is_busted,
		day < GameConstants.MAX_DAYS
	)
	_redraw_targeting_overlay()

func _on_view_shop_button_pressed() -> void:
	view_shop()

func _on_view_shop_closed() -> void:
	$UI.visible = _ui_was_visible_before_shop
	_redraw_targeting_overlay()
		
func _on_door_button_pressed() -> void:
	var kicked_name: String = next_cat.name if next_cat != null else ""
	if next_cat != null and run_stats != null:
		run_stats.record_cat_booted(next_cat)
	if not kicked_name.is_empty():
		_log_house_action("kick_peeked", {"cat": kicked_name})
	if is_instance_valid(door_cat):
		var door_pt = to_local(door_cat.get_sprite_center_global())
		var door_tex: Texture2D = door_cat.get_current_frame_texture() if door_cat.has_method("get_current_frame_texture") else null
		var kick_fx = CatExtraEffects.create_door_kick(door_pt, door_tex, 0.52)
		add_child(kick_fx)
		$Sounds/Kick.play()
	$Door.get_node("DoorButton").visible = false
	clear_next_cat()

func _on_view_deck_button_pressed() -> void:
	print("_on_view_deck_button_pressed")
	view_deck(false)

func _on_view_deck_picked_cat(cat: Cat) -> void:
	$UI.show()
	_redraw_targeting_overlay()
	print("_on_view_deck_picked_cat")
	var fetch_cat = _fetching_source_cat
	var fetch_sprite = _fetching_source_sprite
	_fetching_source_cat = null
	_fetching_source_sprite = null
	if cat == null:
		if targeting_cat:
			targeting_cat.ability_used = false
			targeting_cat = null
			refresh_ui()
	else:
		var fetch_actor: Cat = fetch_cat if fetch_cat != null else targeting_cat
		if run_stats != null and fetch_actor != null:
			run_stats.record_ability_use(fetch_actor)
		_log_house_action("use_ability", {
			"source_cat": fetch_actor.name if fetch_actor != null else "Fetch",
			"ability": "FETCH",
			"target_cat": cat.name,
		})
		if targeting_cat != null:
			targeting_cat.ability_used = true
			targeting_cat = null
		_day_abilities_triggered += 1
		cats_outside.erase(cat)
		var admitted_node = open_door(cat)
		if admitted_node == null and not cats_inside.has(cat) and not cats_outside.has(cat):
			cats_outside.append(cat)
		$Sounds/Fish.play()
		_play_fetch_animation(fetch_cat, fetch_sprite, admitted_node)
		refresh_ui()

func _on_end_day_button_pressed() -> void:
	if bust_salvage_active or bust_salvage_resolving or _active_gamble_rolls > 0 or _pending_gamble_roll > 0:
		return
	print("_on_end_day_button_pressed")
	end_day()
	$EndDayButton.disabled = true

func _on_next_cat_button_pressed() -> void:
	if not can_open_door():
		return
	open_door()


func _on_settings_button_pressed() -> void:
	CatInHouseScript.dismiss_all_pinned_tooltips()
	if has_node("UI") and $UI.has_method("hide_stat_tooltip"):
		$UI.hide_stat_tooltip()
	_reset_run_control_confirmations()
	_refresh_settings_subtitle()
	_refresh_audio_readouts()
	_raise_settings_modal()
	$Settings.show()


func _on_exit_settings_pressed() -> void:
	_reset_run_control_confirmations()
	if is_instance_valid(_wall_color_wheel_btn):
		_wall_color_wheel_btn.set_pressed_no_signal(false)
	_set_settings_wheel_open(false)
	$Settings.hide()


func _on_meow_freq_value_changed(value: float) -> void:
	SaveManager.set_meow_freq(value)
	$MeowPlayer.meow_delay = SaveManager.get_meow_delay(value)
	_refresh_audio_readouts()
