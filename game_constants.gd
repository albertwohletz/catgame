extends Object

const MAX_POPULARITY: int = 65
const MAX_CASH: int = 30
const MAX_DAYS: int = 25
const MAX_NOISE: int = 3
const STARS_TO_WIN: int = 4
const IOU_PENALTY: int = 10
const MAX_TOWER_UPGRADE_COST: int = 12
const RANDOM_SCENARIO_ID: int = 5
const CUSTOM_SCENARIO_ID: int = 6
const COPY_CAT_SCENARIO_ID: int = 7
const NOISE_COMPLAINT_SCENARIO_ID: int = 8
const CROWDED_HOUSE_SCENARIO_ID: int = 9
const PURR_ERTY_TAXES_SCENARIO_ID: int = 10
const CAT_AGEDDON_SCENARIO_ID: int = 11
const MAX_SCENARIO_ID: int = 11
const SCENARIO_LIST_IDS: Array[int] = [0, 1, 2, 3, 4, 7, 8, 9, 10, 11, 5, 6]
const CUSTOM_NORMAL_COUNT: int = 12
const CUSTOM_MIN_STAR_COUNT: int = 1
const CUSTOM_MAX_STAR_COUNT: int = 2

const SCENARIO_NAMES: Dictionary = {
	0: "1. Classic Cat House",
	1: "2. Cat-Aclysm",
	2: "3. Magic & Quantum",
	3: "4. Cat Heist",
	4: "5. Cat-astrophe",
	5: "Random Cats",
	6: "Custom Scenario",
	7: "6. Copy Cat",
	8: "7. Noise Complaint",
	9: "8. Crowded House",
	10: "9. Purr-erty Taxes",
	11: "10. Cat-ageddon",
}

const SCENARIO_DIFFICULTY: Dictionary = {
	0: "Easy",
	1: "Normal",
	2: "Normal",
	3: "Normal",
	4: "Hard",
	7: "Hard",
	8: "Hard",
	9: "Hard",
	10: "Expert",
	11: "Expert",
	5: "Wild",
	6: "Custom",
}

const PRESET_SCENARIO_IDS: Array[int] = [0, 1, 2, 3, 4, 7, 8, 9, 10, 11]
