extends Cat

# 6-stage golden Super Saiyan visual progression:
#   Stage 0 (Dormant):    0–3 Pop
#   Stage 1 (Warming Up): 4–6 Pop
#   Stage 2 (Super Saiyan): 7–9 Pop
#   Stage 3 (Ascended):   10–12 Pop
#   Stage 4 (Over 9000!): 13–17 Pop
#   Stage 5 (Supernova):  18+ Pop
static func get_stage_for_popularity(pop: int) -> int:
	if pop >= 18:
		return 5
	if pop >= 13:
		return 4
	if pop >= 10:
		return 3
	if pop >= 7:
		return 2
	if pop >= 4:
		return 1
	return 0

static func is_breakthrough_popularity(prev_pop: int, new_pop: int) -> bool:
	return get_stage_for_popularity(new_pop) > get_stage_for_popularity(prev_pop)

func on_enter():
	popularity = popularity + 1

func has_power_bounce() -> bool:
	return popularity > 0

func is_dbz_cat() -> bool:
	return true

func get_dbz_power_stage() -> int:
	return get_stage_for_popularity(popularity)

func get_animation_state() -> String:
	return "dormant" if get_dbz_power_stage() == 0 else "default"
