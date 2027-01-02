extends RefCounted
class_name SimStrategy

# Friendly aliases -> canonical res://cats/<key>.tres basenames
const CAT_ALIASES: Dictionary = {
	"chill": "chill_cat",
	"roomba": "troublemaker_cat",
	"troublemaker": "troublemaker_cat",
	"fat": "fat_cat",
	"fortune": "fortune_cat",
	"sshhh": "quiet_cat",
	"shhh": "quiet_cat",
	"shh": "quiet_cat",
	"quiet": "quiet_cat",
	"rave": "rave_cat",
	"party": "party_cat",
	"bongo": "bongo_cat",
	"chef": "chef_cat",
	"clown": "clown_cat",
	"cookie": "cookie_cat",
	"thief": "thief_cat",
	"police": "police_cat",
	"sus": "amogus_cat",
	"amogus": "amogus_cat",
	"fisher": "fisher_cat",
	"love": "love_cat",
	"catjam": "catjam",
	"laser": "laser_pointer_cat",
	"laser_pointer": "laser_pointer_cat",
	"stretch": "stretch_cat",
	"spock": "spock_cat",
	"vulcan": "spock_cat",
	"popcorn": "popcorn_cat",
	"maracas": "maracas_cat",
	"headphone": "headphone_cat",
	"coder": "coder_cat",
	"spy": "spy_cat",
	"knife": "knife_cat",
	"dbz": "super_saiyan_cat",
	"super_saiyan": "super_saiyan_cat",
	"goku": "super_saiyan_cat",
	"alien": "alien_cat",
	"box": "box_cat",
	"schrodinger": "shrodinger_cat",
	"shrodinger": "shrodinger_cat",
	"photographer": "photographer_cat",
	"photo": "photographer_cat",
	"barista": "coffee_cat",
	"coffee": "coffee_cat",
	"wizard": "wizard_cat",
	"witch": "witch_cat",
	"therapist": "therapist_cat",
	"king": "king_cat",
	"dj": "dj_cat",
	"stonk": "stonk_cat",
	"nyan": "nyan_cat",
	"hero": "hero_cat",
	"meowth": "meowth",
	"ghostbuster": "ghostbuster_cat",
	"trampoline": "trampoline_cat",
	"bug_catcher": "bug_catcher",
	"bug": "bug_catcher",
	"astronaut": "astronaut_cat",
	"kirby": "kirby_cat",
	"copycat": "copy_cat",
	"copy": "copy_cat",
	"ditto": "copy_cat",
	"tnr": "tnr_cat",
	"tnrcat": "tnr_cat",
	"trap": "tnr_cat",
	"pirate": "pirate_cat",
	"piratecat": "pirate_cat",
	"princess_donut": "princess_donut",
	"princessdonut": "princess_donut",
	"donut": "princess_donut",
	"princess": "princess_donut",
	"cat_al_gaib": "cat_al_gaib",
	"catalgaib": "cat_al_gaib",
	"gaib": "cat_al_gaib",
	"fremen": "cat_al_gaib",
	"dune": "cat_al_gaib",
	"bamboozle": "bamboozle_cat",
	"bamboozlecat": "bamboozle_cat",
	"bamboo": "bamboozle_cat",
	"hangry": "hangry_cat",
	"hangrycat": "hangry_cat",
	"gambler": "gambler_cat",
	"gamblercat": "gambler_cat",
	"gambler2d6": "gambler_2d6_cat",
	"gambler_2d6": "gambler_2d6_cat",
	"2d6": "gambler_2d6_cat",
	"2d6gambler": "gambler_2d6_cat",
	"2d6gamblercat": "gambler_2d6_cat",
	"2d6_gamblercat": "gambler_2d6_cat",
	"2d6_gambler": "gambler_2d6_cat",
	"vampire": "vampire_cat",
	"vampirecat": "vampire_cat",
	"vamp": "vampire_cat",
	"pokemaster": "pokemaster_cat",
	"cowboy": "cowboy_cat",
	"mew": "mew_cat",
	"pikachu": "pikachu_cat",
	"bulbasaur": "bulbasaur_cat",
	"squirtle": "squirtle_cat",
	"eevee": "eevee_cat",
	"charmander": "charmander_cat",
}

const DEFAULT_MAX_NORMAL_COPIES := 4

var name: String = "Custom Strategy"
# Ordered array of { "cat": "<key>", "count": int }
var buy_plan: Array[Dictionary] = []
# When true, saves Popularity for the current unfinished step in buy_plan before buying later steps.
# When false, buys the highest-priority unfinished step that is currently affordable.
var strict_order: bool = true
# If buy_plan does not include a Star Cat, auto-append a Star Cat target at the end so runs can win.
var auto_star_fallback: bool = true
# Optional preferred Star Cat key when auto-appending (empty = cheapest Star Cat in scenario shop)
var fallback_star_cat: String = ""
# How many Star Cats to buy once reaching the auto-appended star phase (99 = keep buying)
var fallback_star_count: int = 99
# If true, buys an affordable Star Cat even before finishing earlier buy_plan items.
var buy_star_immediately_when_affordable: bool = false

# Tower upgrade policy
var upgrade_tower: bool = true
var max_tower_size: int = 99
var min_cash_reserve: int = 0

# Day play policy:
# - "always_fill": always admit cats until tower is full, 4 stars reached, no cats left, or bust.
# - "stop_at_2_noise": stop drawing at 2 Noise if any unsilenced noisy cat remains outside (except Day 25 / win-outs).
# - "risk_threshold": stop drawing at 2 Noise if noisy_outside / total_outside > max_bust_risk.
var day_policy: String = "always_fill"
var max_bust_risk: float = 0.25
var use_abilities: bool = true

# Optional GDScript hook overrides for bespoke algorithmic strategies:
# custom_shop_fn(state: Dictionary, sim) -> void
# custom_should_draw_fn(day_state: Dictionary, sim) -> bool
var custom_shop_fn: Callable = Callable()
var custom_should_draw_fn: Callable = Callable()

static func resolve_cat_key(raw: String) -> String:
	var s = raw.strip_edges().to_lower()
	s = s.replace("ö", "o").replace("'", "").replace("-", "_").replace(" ", "_")
	while s.contains("__"):
		s = s.replace("__", "_")
	if s.ends_with(".tres"):
		s = s.substr(0, s.length() - 5)
	if CAT_ALIASES.has(s):
		return CAT_ALIASES[s]
	if ResourceLoader.exists("res://cats/" + s + ".tres"):
		return s
	if s.ends_with("_cat"):
		var trimmed = s.substr(0, s.length() - 4)
		if CAT_ALIASES.has(trimmed):
			return CAT_ALIASES[trimmed]
		if ResourceLoader.exists("res://cats/" + trimmed + ".tres"):
			return trimmed
	else:
		var with_cat = s + "_cat"
		if ResourceLoader.exists("res://cats/" + with_cat + ".tres"):
			return with_cat
	return s

static func parse_buy_plan(spec: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var trimmed = spec.strip_edges()
	if trimmed.is_empty():
		return result
	for token in trimmed.split(","):
		var t = token.strip_edges()
		if t.is_empty():
			continue
		var parts = t.split(":")
		var cat_key = resolve_cat_key(parts[0])
		var count: int = DEFAULT_MAX_NORMAL_COPIES
		if parts.size() >= 2:
			var count_str = parts[1].strip_edges().to_lower()
			if count_str == "*" or count_str == "inf" or count_str == "all" or count_str == "max":
				count = 99
			else:
				count = maxi(1, int(count_str))
		result.append({"cat": cat_key, "count": count})
	return result

static func from_buy_spec(
	p_name: String,
	buy_spec: String,
	p_day_policy: String = "always_fill",
	p_strict_order: bool = true,
	p_use_abilities: bool = true
) -> RefCounted:
	var st = new()
	st.name = p_name
	st.buy_plan = parse_buy_plan(buy_spec)
	st.day_policy = p_day_policy
	st.strict_order = p_strict_order
	st.use_abilities = p_use_abilities
	return st

func clone() -> RefCounted:
	var copy = get_script().new()
	copy.name = name
	for step in buy_plan:
		copy.buy_plan.append(step.duplicate())
	copy.strict_order = strict_order
	copy.auto_star_fallback = auto_star_fallback
	copy.fallback_star_cat = fallback_star_cat
	copy.fallback_star_count = fallback_star_count
	copy.buy_star_immediately_when_affordable = buy_star_immediately_when_affordable
	copy.upgrade_tower = upgrade_tower
	copy.max_tower_size = max_tower_size
	copy.min_cash_reserve = min_cash_reserve
	copy.day_policy = day_policy
	copy.max_bust_risk = max_bust_risk
	copy.use_abilities = use_abilities
	copy.custom_shop_fn = custom_shop_fn
	copy.custom_should_draw_fn = custom_should_draw_fn
	return copy

func describe_plan(resolved_plan: Array[Dictionary] = []) -> String:
	var plan = resolved_plan if not resolved_plan.is_empty() else buy_plan
	var parts: Array[String] = []
	for step in plan:
		var k = str(step.get("cat", ""))
		var c = int(step.get("count", 4))
		parts.append("%s×%s" % [k, "∞" if c >= 99 else str(c)])
	return " → ".join(parts)
