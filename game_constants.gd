extends Object

const MAX_POPULARITY: int = 65
const MAX_CASH: int = 30
const MAX_DAYS: int = 25
const STAR_MASTERY_MAX_DAYS: int = 20
const GOLD_STAR_STREAK: int = 2
const MAX_NOISE: int = 3
const STARS_TO_WIN: int = 4
const IOU_PENALTY: int = 10
const IOU_CASH_SHORTFALL_POP_PENALTY: int = 7

static func get_cash_iou_penalty(cash_balance: int) -> int:
	if cash_balance >= 0:
		return 0
	return abs(cash_balance) * IOU_CASH_SHORTFALL_POP_PENALTY
const MAX_TOWER_UPGRADE_COST: int = 12
const CUSTOM_SCENARIO_ID: int = 6
const COPY_CAT_SCENARIO_ID: int = 7
const NOISE_COMPLAINT_SCENARIO_ID: int = 8
const CROWDED_HOUSE_SCENARIO_ID: int = 9
const PURR_ERTY_TAXES_SCENARIO_ID: int = 10
const CAT_AGEDDON_SCENARIO_ID: int = 11
const MAX_SCENARIO_ID: int = 11
const SCENARIO_LIST_IDS: Array[int] = [0, 3, 1, 2, 7, 4, 9, 10, 8, 11, 6]
const CUSTOM_NORMAL_COUNT: int = 12
const CUSTOM_MIN_STAR_COUNT: int = 1
const CUSTOM_MAX_STAR_COUNT: int = 2

const SCENARIO_NAMES: Dictionary = {
	0: "1. Classic Cat House",
	3: "2. Cat Heist",
	1: "3. Cat-Aclysm",
	2: "4. Magic & Quantum",
	7: "5. Copy Cat",
	4: "6. Cat-astrophe",
	6: "Custom Scenario",
	9: "7. Crowded House",
	10: "8. Purr-erty Taxes",
	8: "9. Noise Complaint",
	11: "10. Cat-ageddon",
}

const SCENARIO_DIFFICULTY: Dictionary = {
	0: "Easy",
	3: "Normal",
	1: "Normal",
	2: "Normal",
	7: "Hard",
	4: "Hard",
	9: "Hard",
	10: "Hard",
	8: "Expert",
	11: "Expert",
	6: "Custom",
}

const PRESET_SCENARIO_IDS: Array[int] = [0, 3, 1, 2, 7, 4, 9, 10, 8, 11]

static func is_scenario_mastered(st: Variant) -> bool:
	if st == null:
		return false
	var wins: int = int(st.get("wins", 0))
	var fastest: int = int(st.get("fastest_clear", -1))
	return wins > 0 and fastest > 0 and fastest <= STAR_MASTERY_MAX_DAYS

static func is_scenario_gold_mastered(st: Variant) -> bool:
	if st == null:
		return false
	var wins: int = int(st.get("wins", 0))
	var best_fast: int = int(st.get("best_fast_streak", 0))
	return wins > 0 and best_fast >= GOLD_STAR_STREAK
