from __future__ import annotations

import json
import re
import uuid
from collections import Counter, defaultdict
from pathlib import Path
from typing import Any, Dict, Iterable, List, Optional, Set, Tuple

from sqlalchemy import and_, or_, select
from sqlalchemy.orm import Session

from app.models import Run, RunDay, RunEvent
from app.schemas import (
    CUSTOM_SCENARIO_ID,
    MAX_DAYS,
    PRESET_SCENARIO_IDS,
    SCENARIO_NAMES,
    SHORT_CODE_ALPHABET,
)

APP_DIR = Path(__file__).resolve().parent.parent
STATIC_DIR = APP_DIR / "static"

STARTER_CAT_NAMES: Set[str] = {"Chill Cat", "Roomba Cat", "Fat Cat"}
SUMMON_CAT_NAMES: Set[str] = {
    "Bulbasaur Cat",
    "Charmander Cat",
    "Eevee Cat",
    "Mew Cat",
    "Pikachu Cat",
    "Squirtle Cat",
}
EXCLUDED_CATALOG_NAMES: Set[str] = {"BaseCat"}

# Preset scenario shop pools (matching game_select.gd:119-132), used ONLY as fallback
# when a historical preset run has an empty Run.shop_cats list.
PRESET_SHOP_CAT_KEYS: Dict[int, List[str]] = {
    0: [
        "chef_cat", "fortune_cat", "thief_cat", "clown_cat", "cookie_cat",
        "quiet_cat", "police_cat", "amogus_cat", "fisher_cat", "catjam",
        "popcorn_cat", "love_cat", "party_cat",
    ],
    3: [
        "pirate_cat", "princess_donut", "thief_cat", "stonk_cat", "chef_cat",
        "spy_cat", "police_cat", "laser_pointer_cat", "headphone_cat",
        "stretch_cat", "bug_catcher", "party_cat", "ghostbuster_cat",
    ],
    1: [
        "spy_cat", "maracas_cat", "rave_cat", "dj_cat", "super_saiyan_cat",
        "bug_catcher", "knife_cat", "spock_cat", "bamboozle_cat",
        "stretch_cat", "headphone_cat", "alien_cat", "cat_al_gaib",
    ],
    2: [
        "shrodinger_cat", "quiet_cat", "photographer_cat", "coffee_cat",
        "cookie_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat",
        "dj_cat", "maracas_cat", "nyan_cat", "hero_cat",
    ],
    7: [
        "copy_cat", "fisher_cat", "police_cat", "therapist_cat", "coffee_cat",
        "photographer_cat", "shrodinger_cat", "trampoline_cat", "dj_cat",
        "witch_cat", "pokemaster_cat", "kirby_cat", "cowboy_cat",
    ],
    4: [
        "copy_cat", "tnr_cat", "pokemaster_cat", "trampoline_cat", "bongo_cat",
        "catjam", "super_saiyan_cat", "knife_cat", "amogus_cat", "fortune_cat",
        "king_cat", "astronaut_cat", "kirby_cat",
    ],
    9: [
        "tnr_cat", "trampoline_cat", "popcorn_cat", "stretch_cat", "clown_cat",
        "love_cat", "king_cat", "spock_cat", "pirate_cat", "quiet_cat",
        "pokemaster_cat", "alien_cat", "box_cat",
    ],
    10: [
        "pirate_cat", "princess_donut", "coder_cat", "thief_cat", "chef_cat",
        "clown_cat", "catjam", "tnr_cat", "copy_cat", "laser_pointer_cat",
        "headphone_cat", "meowth", "ghostbuster_cat",
    ],
    8: [
        "amogus_cat", "cookie_cat", "super_saiyan_cat", "bamboozle_cat",
        "bug_catcher", "rave_cat", "fisher_cat", "stretch_cat",
        "trampoline_cat", "spock_cat", "king_cat", "cat_al_gaib", "kirby_cat",
    ],
    11: [
        "tnr_cat", "copy_cat", "princess_donut", "pirate_cat", "coffee_cat",
        "photographer_cat", "witch_cat", "maracas_cat", "super_saiyan_cat",
        "bug_catcher", "fisher_cat", "stretch_cat", "cowboy_cat", "meowth",
    ],
}

# Exact bitmask order from game_select.gd:149 for decoding custom scenario_code fallback
ALL_CUSTOM_CAT_KEYS: List[str] = [
    # _legacy_basic_cats (33)
    "chef_cat", "fortune_cat", "thief_cat", "clown_cat", "bongo_cat",
    "cookie_cat", "quiet_cat", "police_cat", "amogus_cat", "fisher_cat",
    "catjam", "love_cat", "laser_pointer_cat", "stretch_cat", "spock_cat",
    "popcorn_cat", "maracas_cat", "headphone_cat", "coder_cat", "spy_cat",
    "rave_cat", "knife_cat", "super_saiyan_cat", "photographer_cat",
    "coffee_cat", "wizard_cat", "witch_cat", "therapist_cat", "king_cat",
    "dj_cat", "trampoline_cat", "bug_catcher", "shrodinger_cat",
    # _legacy_star_cats (9)
    "cowboy_cat", "box_cat", "meowth", "ghostbuster_cat", "astronaut_cat",
    "nyan_cat", "hero_cat", "alien_cat", "party_cat",
    # appended cats (9)
    "kirby_cat", "stonk_cat", "pokemaster_cat", "copy_cat", "tnr_cat",
    "pirate_cat", "princess_donut", "bamboozle_cat", "cat_al_gaib",
]


def _classify_category(name: str, is_star: bool) -> str:
    if name in STARTER_CAT_NAMES:
        return "starter"
    if name in SUMMON_CAT_NAMES:
        return "summon"
    if is_star:
        return "star"
    return "shop"


def _load_catalog() -> Tuple[Dict[str, Dict[str, Any]], Dict[str, str]]:
    path = STATIC_DIR / "cat_catalog.json"
    if not path.exists():
        return {}, {}
    try:
        raw = json.loads(path.read_text(encoding="utf-8"))
    except Exception:
        return {}, {}

    catalog: Dict[str, Dict[str, Any]] = {}
    alias_to_name: Dict[str, str] = {}
    if isinstance(raw, dict):
        for raw_key, info in raw.items():
            if not isinstance(info, dict):
                continue
            name = str(info.get("name", raw_key)).strip()
            if not name or name in EXCLUDED_CATALOG_NAMES:
                continue
            is_star = bool(info.get("star", False))
            key = str(info.get("key", "")).strip()
            slug = str(info.get("slug", "")).strip()
            icon = str(info.get("icon", "")).strip()
            entry = {
                "name": name,
                "key": key or slug or re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_"),
                "icon": icon,
                "category": _classify_category(name, is_star),
                "cost": int(info.get("cost", 0) or 0),
                "base_pop": int(info.get("popularity", 0) or 0),
                "base_cash": int(info.get("cash", 0) or 0),
                "trouble": int(info.get("trouble", 0) or 0),
                "star": is_star,
            }
            catalog[name] = entry
            for alias in (
                name,
                name.replace("’", "'"),
                key,
                key.replace("_", " "),
                slug,
                slug.replace("_", " "),
            ):
                norm = " ".join(alias.strip().lower().split())
                if norm:
                    alias_to_name[norm] = name
    return catalog, alias_to_name


CATALOG_BY_NAME, _ALIAS_TO_NAME = _load_catalog()

PLAYABLE_CAT_NAMES: List[str] = sorted(
    [name for name, meta in CATALOG_BY_NAME.items() if meta["category"] in ("shop", "star", "starter")],
    key=lambda n: n.lower(),
)
TOTAL_SHOP_CATS: int = sum(
    1 for meta in CATALOG_BY_NAME.values() if meta["category"] in ("shop", "star")
)


_EXCLUDED_ALIASES: Set[str] = {"basecat", "base_cat", "base cat"}


def canonicalize_cat_name(raw_name: Any) -> str:
    """Resolve raw DB cat name/key/transform label to its canonical catalog display name."""
    clean = str(raw_name or "").strip()
    if not clean:
        return ""
    if clean.startswith("CopyCat ("):
        return "CopyCat"
    if clean.startswith("Kirby ("):
        return "Kirby Cat"
    if clean in CATALOG_BY_NAME:
        return clean
    norm = " ".join(clean.replace("’", "'").lower().split())
    if norm in _EXCLUDED_ALIASES:
        return "BaseCat"
    if norm in _ALIAS_TO_NAME:
        return _ALIAS_TO_NAME[norm]
    norm_spaces = " ".join(norm.replace("_", " ").split())
    if norm_spaces in _EXCLUDED_ALIASES:
        return "BaseCat"
    if norm_spaces in _ALIAS_TO_NAME:
        return _ALIAS_TO_NAME[norm_spaces]
    if "_" in clean and clean == clean.lower():
        return clean.replace("_", " ").title()
    return clean


PRESET_SHOP_CATS: Dict[int, List[str]] = {
    sid: [canonicalize_cat_name(k) for k in keys]
    for sid, keys in PRESET_SHOP_CAT_KEYS.items()
}


def _decode_custom_shop_cats(scenario_code: str) -> List[str]:
    clean = re.sub(r"[^0-9A-Za-z]", "", (scenario_code or "").strip()).upper()
    if not clean or len(clean) > 12:
        return []
    bitmask = 0
    for ch in clean:
        idx = SHORT_CODE_ALPHABET.find(ch)
        if idx < 0:
            return []
        bitmask = bitmask * 36 + idx
    if bitmask <= 0:
        return []
    out: List[str] = []
    for idx, key in enumerate(ALL_CUSTOM_CAT_KEYS):
        if (bitmask >> idx) & 1:
            out.append(canonicalize_cat_name(key))
    return out


def _cat_meta(name: str) -> Dict[str, Any]:
    existing = CATALOG_BY_NAME.get(name)
    if existing is not None:
        return existing
    return {
        "name": name,
        "key": re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_"),
        "icon": "",
        "category": _classify_category(name, False),
        "cost": 0,
        "base_pop": 0,
        "base_cash": 0,
        "trouble": 0,
        "star": False,
    }


def _scenario_bucket(run: Run) -> Tuple[str, str, Optional[int]]:
    sid = int(run.scenario_id)
    if sid == CUSTOM_SCENARIO_ID:
        if run.is_random:
            return "random", "Blind Random", CUSTOM_SCENARIO_ID
        return "custom", "Custom Scenarios", CUSTOM_SCENARIO_ID
    return f"preset:{sid}", SCENARIO_NAMES.get(sid, f"Scenario {sid}"), sid


def _parse_copy_transform(raw_name: str) -> Tuple[str, str, bool]:
    """Return (credit_name, effective_name, is_copycat_keep_base) for board scoring."""
    clean = str(raw_name or "").strip()
    if clean.startswith("CopyCat (") and clean.endswith(")"):
        inner = clean[len("CopyCat (") : -1].strip()
        return "CopyCat", canonicalize_cat_name(inner) or "CopyCat", True
    if clean.startswith("Kirby (") and clean.endswith(")"):
        inner = clean[len("Kirby (") : -1].strip()
        return "Kirby Cat", canonicalize_cat_name(inner) or "Kirby Cat", False
    canon = canonicalize_cat_name(clean)
    return canon, canon, False


def _estimate_run_impact_from_events(
    run: Run,
    run_days: List[RunDay],
    run_events: List[RunEvent],
    summary_data: Dict[str, Any],
) -> Optional[Tuple[Dict[str, float], Dict[str, float]]]:
    """Deterministically estimate per-cat run pop & cash totals from historical RunEvent rows."""
    day_end_events_by_day: Dict[int, List[RunEvent]] = defaultdict(list)
    events_by_day: Dict[int, List[RunEvent]] = defaultdict(list)
    for ev in run_events:
        events_by_day[int(ev.day_num)].append(ev)
        if ev.action_type == "day_end":
            day_end_events_by_day[int(ev.day_num)].append(ev)

    if not day_end_events_by_day:
        return None

    day_row_by_num: Dict[int, RunDay] = {int(d.day_num): d for d in run_days}
    all_day_nums = sorted(set(events_by_day.keys()) | set(day_row_by_num.keys()))

    est_pop: Dict[str, float] = defaultdict(float)
    est_cash: Dict[str, float] = defaultdict(float)

    copies_owned: Counter[str] = Counter({"Chill Cat": 4, "Roomba Cat": 4, "Fat Cat": 2})
    dbz_entrances = 0
    copycat_dbz_buffs = 0
    witch_buffs: Counter[str] = Counter()
    running_tower_size = 5
    had_scorable_activity = False

    def _score_cat_instance(
        raw_name: str,
        board_parsed: List[Tuple[str, str, bool]],
        tower_size: int,
        pos_noise: int,
        schrodinger_roll: Optional[bool],
        maracas_bonus: int,
    ) -> Tuple[str, float, float]:
        credit_name, effective_name, keep_copycat_base = _parse_copy_transform(raw_name)
        if not credit_name:
            return "", 0.0, 0.0

        credit_meta = _cat_meta(credit_name)
        eff_meta = _cat_meta(effective_name)

        if keep_copycat_base:
            pop = float(credit_meta["base_pop"])
            cash = float(credit_meta["base_cash"])
        else:
            pop = float(eff_meta["base_pop"])
            cash = float(eff_meta["base_cash"])

        # Conditional / dynamic scoring rules matching cats/*.gd
        if effective_name == "CatJam":
            pop += sum(1 for _, eff, _ in board_parsed if eff == "CatJam")
        elif effective_name == "Popcorn Cat":
            pop += sum(1 for _, eff, _ in board_parsed if eff == "Chill Cat")
        elif effective_name == "Stretch Cat":
            pop += max(0, tower_size - len(board_parsed))
        elif effective_name == "Clown Cat":
            if len(board_parsed) > 0 and len(board_parsed) == tower_size:
                pop += 5.0
        elif effective_name == "Rave Cat":
            pop += 2.0 * pos_noise
        elif effective_name == "DJ Cat":
            cash += 2.0 * pos_noise
        elif effective_name == "DBZ Cat" and not keep_copycat_base:
            dbz_copies = max(1, copies_owned.get("DBZ Cat", 1))
            pop += dbz_entrances / dbz_copies
        elif effective_name == "Schrödinger's cat":
            if schrodinger_roll is True:
                cash += 4.0
            elif schrodinger_roll is False:
                pop += 4.0
            else:
                pop += 2.0
                cash += 2.0
        elif effective_name == "Maracas Cat":
            cash += float(maracas_bonus)

        if credit_name == "CopyCat" and copycat_dbz_buffs > 0:
            pop += copycat_dbz_buffs / max(1, copies_owned.get("CopyCat", 1))

        if witch_buffs.get(credit_name, 0) > 0:
            pop += witch_buffs[credit_name] / max(1, copies_owned.get(credit_name, 1))

        return credit_name, pop, cash

    for day_num in all_day_nums:
        evs = events_by_day.get(day_num, [])
        d_row = day_row_by_num.get(day_num)
        if d_row is not None and d_row.starting_tower_size and int(d_row.starting_tower_size) > 0:
            tower_size = int(d_row.starting_tower_size)
        else:
            tower_size = running_tower_size

        schrodinger_rolls: List[bool] = []
        maracas_shakes = 0
        silenced_today = False
        librarian_penalty_by_actor: Counter[str] = Counter()
        librarian_fallback_casts: Counter[str] = Counter()
        saw_copycat_dbz_use_today = False
        extra_score_targets: List[str] = []
        removed_today: List[str] = []

        for ev in evs:
            p = ev.payload or {}
            if ev.action_type == "open_door":
                if p.get("tower_size"):
                    tower_size = int(p.get("tower_size") or tower_size)
                entered = canonicalize_cat_name(p.get("cat", ""))
                if entered == "DBZ Cat":
                    dbz_entrances += 1
                elif entered == "Schrödinger's cat":
                    raw_nb = p.get("noise_before")
                    nb = int(raw_nb) if raw_nb is not None else 0
                    raw_na = p.get("noise_after")
                    na = int(raw_na) if raw_na is not None else nb
                    schrodinger_rolls.append(na > nb)
            elif ev.action_type == "use_ability":
                ab = str(p.get("ability", "")).strip().upper()
                raw_tgt = str(p.get("target_cat", "")).strip()
                tgt = canonicalize_cat_name(raw_tgt)
                src = canonicalize_cat_name(p.get("source_cat", ""))
                if ab == "SHAKE_MARACAS":
                    maracas_shakes += 1
                elif ab == "SILENCE_CATS":
                    silenced_today = True
                    actor = src or "Librarian Cat"
                    if p.get("pop_penalty") is not None:
                        librarian_penalty_by_actor[actor] += max(0, int(p["pop_penalty"]))
                    elif p.get("silenced_count") is not None:
                        librarian_penalty_by_actor[actor] += max(0, int(p["silenced_count"]))
                    else:
                        librarian_fallback_casts[actor] += 1
                elif ab == "COPY_CAT" and src == "CopyCat" and tgt == "DBZ Cat":
                    copycat_dbz_buffs += 1
                    saw_copycat_dbz_use_today = True
                elif ab == "BUFF_CAT" and tgt:
                    witch_buffs[tgt] += 1
                elif ab in ("SCORE_CAT", "SCORE_AND_RETURN") and raw_tgt:
                    extra_score_targets.append(raw_tgt)
                elif ab == "REMOVE_CAT" and tgt:
                    removed_today.append(tgt)

        day_ends = day_end_events_by_day.get(day_num, [])
        if day_ends:
            # Take the final day_end event recorded for the day
            de_payload = day_ends[-1].payload or {}
            outcome = str(de_payload.get("outcome", "")).strip().lower()
            inside_raw = de_payload.get("cats_inside") or []
            if not isinstance(inside_raw, list):
                inside_raw = []
            board_parsed = [_parse_copy_transform(raw) for raw in inside_raw]

            # If a historical day_end shows CopyCat (DBZ Cat) without a COPY_CAT event, credit +1 permanent buff
            if not saw_copycat_dbz_use_today:
                copycat_dbz_on_board = sum(
                    1 for cred, eff, keep_base in board_parsed if keep_base and cred == "CopyCat" and eff == "DBZ Cat"
                )
                if copycat_dbz_on_board > 0:
                    copycat_dbz_buffs += copycat_dbz_on_board

            noisy_schrodinger_count = sum(1 for r_noisy in schrodinger_rolls if r_noisy)
            base_noisy_count = 0
            noisy_cat_instances = 0
            canceler_count = 0
            bongo_count = 0
            for _, eff, _ in board_parsed:
                meta = _cat_meta(eff)
                if meta["trouble"] > 0:
                    base_noisy_count += int(meta["trouble"])
                    noisy_cat_instances += 1
                elif meta["trouble"] < 0:
                    canceler_count += int(-meta["trouble"])
                elif eff == "Bongo Cat":
                    bongo_count += 1
                    noisy_cat_instances += 1

            fallback_pos_noise = (
                base_noisy_count + noisy_schrodinger_count + maracas_shakes + (2 if bongo_count > 0 else 0)
            )
            # Cancelers (trouble < 0) are never silenced, so de_payload["noise"] + canceler_count is exact
            # unsilenced positive noise even when SILENCE_CATS was used earlier in the day.
            if "noise" in de_payload and de_payload.get("noise") is not None:
                pos_noise = max(0, int(de_payload["noise"]) + canceler_count)
            elif silenced_today:
                pos_noise = 0
            else:
                pos_noise = fallback_pos_noise

            fallback_silenced_cats = noisy_cat_instances + noisy_schrodinger_count

            maracas_count_on_board = sum(1 for _, eff, _ in board_parsed if eff == "Maracas Cat")
            per_maracas_bonus = int(round((maracas_shakes * 3) / maracas_count_on_board)) if maracas_count_on_board > 0 else 0

            # Immediate mid-day scores (Photographer / Bug Catcher) count even if day later busts
            for raw_tgt in extra_score_targets:
                cname, p_val, c_val = _score_cat_instance(
                    raw_tgt, board_parsed, tower_size, pos_noise, None, per_maracas_bonus
                )
                if cname:
                    est_pop[cname] += p_val
                    est_cash[cname] += c_val
                    had_scorable_activity = True

            if outcome in ("scored", "won"):
                sch_idx = 0
                scored_actors: Set[str] = set()
                for raw_name in inside_raw:
                    _, eff, _ = _parse_copy_transform(raw_name)
                    roll: Optional[bool] = None
                    if eff == "Schrödinger's cat" and sch_idx < len(schrodinger_rolls):
                        roll = schrodinger_rolls[sch_idx]
                        sch_idx += 1
                    cname, p_val, c_val = _score_cat_instance(
                        raw_name, board_parsed, tower_size, pos_noise, roll, per_maracas_bonus
                    )
                    if cname:
                        est_pop[cname] += p_val
                        est_cash[cname] += c_val
                        scored_actors.add(cname)
                        had_scorable_activity = True
                # Apply Librarian SILENCE_CATS penalties once per cast for actors that scored
                for actor in set(librarian_penalty_by_actor.keys()) | set(librarian_fallback_casts.keys()):
                    if actor in scored_actors:
                        pen = librarian_penalty_by_actor[actor] + librarian_fallback_casts[actor] * fallback_silenced_cats
                        est_pop[actor] -= float(pen)
            else:
                salvaged_raw = str(de_payload.get("salvaged_cat", "")).strip()
                if salvaged_raw:
                    cname, p_val, c_val = _score_cat_instance(
                        salvaged_raw, board_parsed, tower_size, pos_noise, None, per_maracas_bonus
                    )
                    if cname:
                        est_pop[cname] += p_val
                        est_cash[cname] += c_val
                        had_scorable_activity = True
                        if cname in librarian_penalty_by_actor or cname in librarian_fallback_casts:
                            pen = librarian_penalty_by_actor[cname] + librarian_fallback_casts[cname] * fallback_silenced_cats
                            est_pop[cname] -= float(pen)

        # Carry forward tower size and apply deck changes at end of day
        running_tower_size = tower_size + (int(d_row.tower_upgrades or 0) if d_row is not None else 0)
        for rem in removed_today:
            if copies_owned[rem] > 0:
                copies_owned[rem] -= 1
        if d_row is not None:
            for bought_raw in d_row.cats_bought or []:
                bc = canonicalize_cat_name(bought_raw)
                if bc:
                    copies_owned[bc] += 1

    if not had_scorable_activity:
        return None

    # Override with exact MVP totals from summary_data when present
    pop_mvp = summary_data.get("pop_mvp")
    if isinstance(pop_mvp, dict):
        mvp_name = canonicalize_cat_name(pop_mvp.get("name", ""))
        mvp_val = pop_mvp.get("value")
        if mvp_name and isinstance(mvp_val, (int, float)) and mvp_val > 0:
            est_pop[mvp_name] = float(mvp_val)

    cash_mvp = summary_data.get("cash_mvp")
    if isinstance(cash_mvp, dict):
        mvp_name = canonicalize_cat_name(cash_mvp.get("name", ""))
        mvp_val = cash_mvp.get("value")
        if mvp_name and isinstance(mvp_val, (int, float)) and mvp_val > 0:
            est_cash[mvp_name] = float(mvp_val)

    return dict(est_pop), dict(est_cash)


class _CatBucket:
    __slots__ = (
        "runs_offered",
        "runs_picked",
        "runs_bought",
        "total_final_copies",
        "wins_with",
        "runs_without",
        "wins_without",
        "win_days",
        "first_buy_days",
        "opener_picks",
        "impact_runs",
        "exact_impact_runs",
        "estimated_impact_runs",
        "impact_pop_sum",
        "impact_cash_sum",
        "impact_copies_sum",
        "impact_copy_days_sum",
    )

    def __init__(self) -> None:
        self.runs_offered: int = 0
        self.runs_picked: int = 0
        self.runs_bought: int = 0
        self.total_final_copies: int = 0
        self.wins_with: int = 0
        self.runs_without: int = 0
        self.wins_without: int = 0
        self.win_days: List[int] = []
        self.first_buy_days: List[int] = []
        self.opener_picks: int = 0
        self.impact_runs: int = 0
        self.exact_impact_runs: int = 0
        self.estimated_impact_runs: int = 0
        self.impact_pop_sum: float = 0.0
        self.impact_cash_sum: float = 0.0
        self.impact_copies_sum: int = 0
        self.impact_copy_days_sum: int = 0

    def impact_source(self) -> str:
        if self.exact_impact_runs > 0 and self.estimated_impact_runs > 0:
            return "mixed"
        if self.exact_impact_runs > 0:
            return "exact"
        if self.estimated_impact_runs > 0:
            return "estimated"
        return "none"

    def finalize_metrics(self) -> Dict[str, Any]:
        pick_rate = round(self.runs_picked / self.runs_offered, 4) if self.runs_offered > 0 else None
        avg_final_deck_copies = round(self.total_final_copies / self.runs_offered, 2) if self.runs_offered > 0 else 0.0
        avg_copies_when_picked = round(self.total_final_copies / self.runs_picked, 2) if self.runs_picked > 0 else 0.0
        win_rate_with = round(self.wins_with / self.runs_picked, 4) if self.runs_picked > 0 else None
        win_rate_without = round(self.wins_without / self.runs_without, 4) if self.runs_without > 0 else None
        win_rate_delta = (
            round(win_rate_with - win_rate_without, 4)
            if (win_rate_with is not None and win_rate_without is not None)
            else None
        )
        avg_win_days = round(sum(self.win_days) / len(self.win_days), 1) if self.win_days else None
        avg_first_buy_day = round(sum(self.first_buy_days) / len(self.first_buy_days), 1) if self.first_buy_days else None

        if self.impact_copies_sum > 0:
            avg_pop_per_copy: Optional[float] = round(self.impact_pop_sum / self.impact_copies_sum, 2)
            avg_cash_per_copy: Optional[float] = round(self.impact_cash_sum / self.impact_copies_sum, 2)
        else:
            avg_pop_per_copy = None
            avg_cash_per_copy = None

        if self.impact_copy_days_sum > 0:
            avg_pop_per_copy_per_day: Optional[float] = round(self.impact_pop_sum / self.impact_copy_days_sum, 2)
            avg_cash_per_copy_per_day: Optional[float] = round(self.impact_cash_sum / self.impact_copy_days_sum, 2)
        else:
            avg_pop_per_copy_per_day = None
            avg_cash_per_copy_per_day = None

        return {
            "runs_offered": self.runs_offered,
            "runs_picked": self.runs_picked,
            "runs_bought": self.runs_bought,
            "total_final_copies": self.total_final_copies,
            "avg_final_deck_copies": avg_final_deck_copies,
            "avg_copies_when_picked": avg_copies_when_picked,
            "pick_rate": pick_rate,
            "wins_with": self.wins_with,
            "win_rate_with": win_rate_with,
            "runs_without": self.runs_without,
            "wins_without": self.wins_without,
            "win_rate_without": win_rate_without,
            "win_rate_delta": win_rate_delta,
            "avg_win_days": avg_win_days,
            "avg_first_buy_day": avg_first_buy_day,
            "avg_pop_per_copy": avg_pop_per_copy,
            "avg_cash_per_copy": avg_cash_per_copy,
            "avg_pop_per_copy_per_day": avg_pop_per_copy_per_day,
            "avg_cash_per_copy_per_day": avg_cash_per_copy_per_day,
            "impact_runs": self.impact_runs,
            "exact_impact_runs": self.exact_impact_runs,
            "estimated_impact_runs": self.estimated_impact_runs,
            "impact_source": self.impact_source(),
        }


def _canonicalize_int_map(raw: Any) -> Dict[str, int]:
    if not isinstance(raw, dict):
        return {}
    out: Dict[str, int] = defaultdict(int)
    for k, v in raw.items():
        cname = canonicalize_cat_name(k)
        if not cname:
            continue
        try:
            out[cname] += int(v)
        except (TypeError, ValueError):
            continue
    return dict(out)


def _compute_min_threshold(counts: Iterable[int], preferred: int = 3, min_qualifying: int = 3) -> int:
    vals = list(counts)
    for threshold in range(preferred, 0, -1):
        if sum(1 for c in vals if c >= threshold) >= min_qualifying:
            return threshold
    for threshold in range(preferred, 0, -1):
        if any(c >= threshold for c in vals):
            return threshold
    return 1


def compute_player_cat_stats(db: Session, player_id: uuid.UUID) -> Dict[str, Any]:
    """Compute comprehensive per-cat analytics for a single player's completed runs."""
    runs = db.scalars(
        select(Run)
        .where(
            Run.player_id == player_id,
            Run.hidden.is_(False),
            Run.status.in_(["won", "lost"]),
        )
        .order_by(Run.completed_at.asc(), Run.started_at.asc(), Run.id.asc())
    ).all()

    run_ids = [r.id for r in runs]
    days_by_run: Dict[uuid.UUID, List[RunDay]] = defaultdict(list)
    events_by_run: Dict[uuid.UUID, List[RunEvent]] = defaultdict(list)

    if run_ids:
        all_days = db.scalars(
            select(RunDay)
            .where(RunDay.run_id.in_(run_ids))
            .order_by(RunDay.run_id, RunDay.day_num)
        ).all()
        for d in all_days:
            days_by_run[d.run_id].append(d)

        full_event_run_ids: List[uuid.UUID] = []
        shop_only_event_run_ids: List[uuid.UUID] = []
        for r in runs:
            summary = r.summary_data if isinstance(r.summary_data, dict) else {}
            has_exact_impact = isinstance(summary.get("cat_pop_totals"), dict) or isinstance(
                summary.get("cat_cash_totals"), dict
            )
            has_exact_honors = (
                isinstance(summary.get("cat_ability_uses"), dict)
                and isinstance(summary.get("cat_boot_counts"), dict)
                and isinstance(summary.get("cat_bust_counts"), dict)
            )
            if has_exact_impact and has_exact_honors:
                shop_only_event_run_ids.append(r.id)
            else:
                full_event_run_ids.append(r.id)

        event_clauses = []
        if full_event_run_ids:
            event_clauses.append(
                and_(
                    RunEvent.run_id.in_(full_event_run_ids),
                    RunEvent.action_type.in_(
                        ["day_end", "open_door", "use_ability", "kick_peeked", "buy_cat", "undo_purchase"]
                    ),
                )
            )
        if shop_only_event_run_ids:
            event_clauses.append(
                and_(
                    RunEvent.run_id.in_(shop_only_event_run_ids),
                    RunEvent.action_type.in_(["buy_cat", "undo_purchase"]),
                )
            )
        if event_clauses:
            all_events = db.scalars(
                select(RunEvent)
                .where(or_(*event_clauses) if len(event_clauses) > 1 else event_clauses[0])
                .order_by(RunEvent.run_id, RunEvent.day_num, RunEvent.seq)
            ).all()
            for ev in all_events:
                events_by_run[ev.run_id].append(ev)

    completed_runs = len(runs)
    total_wins = sum(1 for r in runs if r.status == "won")
    runs_with_exact_impact = 0
    runs_with_estimated_impact = 0

    scenario_totals: Dict[str, Dict[str, Any]] = {}
    overall_buckets: Dict[str, _CatBucket] = defaultdict(_CatBucket)
    scenario_buckets: Dict[str, Dict[str, _CatBucket]] = defaultdict(lambda: defaultdict(_CatBucket))

    pop_mvp_counts: Counter[str] = Counter()
    cash_mvp_counts: Counter[str] = Counter()
    ability_uses: Counter[str] = Counter()
    bust_triggers: Counter[str] = Counter()
    kicks_or_boots: Counter[str] = Counter()
    buy_counts: Counter[str] = Counter()
    undo_counts: Counter[str] = Counter()

    pair_runs: Counter[Tuple[str, str]] = Counter()
    pair_wins: Counter[Tuple[str, str]] = Counter()

    deck_sizes: List[int] = []
    cats_bought_per_run: List[int] = []
    tower_sizes: List[int] = []
    seen_cats: Set[str] = set()

    for r in runs:
        won = r.status == "won"
        skey, slabel, sid = _scenario_bucket(r)
        if skey not in scenario_totals:
            scenario_totals[skey] = {"key": skey, "label": slabel, "scenario_id": sid, "runs": 0, "wins": 0}
        scenario_totals[skey]["runs"] += 1
        if won:
            scenario_totals[skey]["wins"] += 1

        r_days = days_by_run.get(r.id, [])
        r_events = events_by_run.get(r.id, [])
        summary = r.summary_data if isinstance(r.summary_data, dict) else {}

        # Deck counts
        final_deck_counts: Counter[str] = Counter()
        for raw_c in r.final_deck or []:
            cname = canonicalize_cat_name(raw_c)
            if cname and cname not in EXCLUDED_CATALOG_NAMES:
                final_deck_counts[cname] += 1
        if sum(final_deck_counts.values()) > 0:
            deck_sizes.append(sum(final_deck_counts.values()))
        if int(r.final_tower_size or 0) > 0:
            tower_sizes.append(int(r.final_tower_size))

        # Purchases & first buy day from RunDay
        bought_counts: Counter[str] = Counter()
        first_buy_day: Dict[str, int] = {}
        for d in r_days:
            for raw_c in d.cats_bought or []:
                cname = canonicalize_cat_name(raw_c)
                if not cname or cname in EXCLUDED_CATALOG_NAMES:
                    continue
                bought_counts[cname] += 1
                prev_day = first_buy_day.get(cname)
                if prev_day is None or int(d.day_num) < prev_day:
                    first_buy_day[cname] = int(d.day_num)

        if r_days:
            cats_bought_per_run.append(sum(bought_counts.values()))
        elif sum(final_deck_counts.values()) > 0:
            non_starter_final = sum(
                cnt for cname, cnt in final_deck_counts.items() if _cat_meta(cname)["category"] in ("shop", "star")
            )
            cats_bought_per_run.append(non_starter_final)

        # Shop pool determination (Run.shop_cats -> PRESET_SHOP_CATS -> custom code decode)
        shop_pool: Set[str] = set()
        if r.shop_cats:
            for raw_c in r.shop_cats:
                cname = canonicalize_cat_name(raw_c)
                if cname and cname not in EXCLUDED_CATALOG_NAMES and _cat_meta(cname)["category"] in ("shop", "star"):
                    shop_pool.add(cname)
        elif int(r.scenario_id) in PRESET_SHOP_CATS:
            shop_pool.update(PRESET_SHOP_CATS[int(r.scenario_id)])
        elif int(r.scenario_id) == CUSTOM_SCENARIO_ID and r.scenario_code:
            shop_pool.update(_decode_custom_shop_cats(r.scenario_code))

        # Ensure any shop/star cat actually picked in this run counts as offered too
        for cname in set(final_deck_counts.keys()) | set(bought_counts.keys()):
            if _cat_meta(cname)["category"] in ("shop", "star"):
                shop_pool.add(cname)

        # MVP crowns
        pop_mvp = summary.get("pop_mvp")
        if isinstance(pop_mvp, dict):
            mvp_name = canonicalize_cat_name(pop_mvp.get("name", ""))
            if mvp_name and int(pop_mvp.get("value", 0) or 0) > 0:
                pop_mvp_counts[mvp_name] += 1
        cash_mvp = summary.get("cash_mvp")
        if isinstance(cash_mvp, dict):
            mvp_name = canonicalize_cat_name(cash_mvp.get("name", ""))
            if mvp_name and int(cash_mvp.get("value", 0) or 0) > 0:
                cash_mvp_counts[mvp_name] += 1

        # House & shop action counters (prefer summary_data maps when present, else RunEvent)
        run_buy_ev_counts: Counter[str] = Counter()
        run_undo_ev_counts: Counter[str] = Counter()
        run_ab_ev_counts: Counter[str] = Counter()
        run_bust_ev_counts: Counter[str] = Counter()
        run_kick_ev_counts: Counter[str] = Counter()

        for ev in r_events:
            p = ev.payload or {}
            if ev.action_type == "buy_cat":
                cname = canonicalize_cat_name(p.get("cat", ""))
                if cname:
                    run_buy_ev_counts[cname] += 1
            elif ev.action_type == "undo_purchase":
                if str(p.get("undone_type", "")).strip().lower() == "cat":
                    cname = canonicalize_cat_name(p.get("label", ""))
                    if cname:
                        run_undo_ev_counts[cname] += 1
            elif ev.action_type == "use_ability":
                src = canonicalize_cat_name(p.get("source_cat", ""))
                if src:
                    run_ab_ev_counts[src] += 1
                if str(p.get("ability", "")).strip().upper() == "BOOT":
                    tgt = canonicalize_cat_name(p.get("target_cat", ""))
                    if tgt:
                        run_kick_ev_counts[tgt] += 1
            elif ev.action_type == "kick_peeked":
                cname = canonicalize_cat_name(p.get("cat", ""))
                if cname:
                    run_kick_ev_counts[cname] += 1
            elif ev.action_type == "open_door":
                noise_after = int(p.get("noise_after", 0) or 0)
                cats_inside = int(p.get("cats_inside", 0) or 0)
                tower_sz = int(p.get("tower_size", 5) or 5)
                if noise_after >= 3 or cats_inside > tower_sz:
                    cname = canonicalize_cat_name(p.get("cat", ""))
                    if cname:
                        run_bust_ev_counts[cname] += 1

        # Merge buy/undo counts
        for cname in set(bought_counts.keys()) | set(run_buy_ev_counts.keys()):
            buy_counts[cname] += max(bought_counts.get(cname, 0), run_buy_ev_counts.get(cname, 0))
        for cname, cnt in run_undo_ev_counts.items():
            undo_counts[cname] += cnt

        if isinstance(summary.get("cat_ability_uses"), dict):
            for cname, cnt in _canonicalize_int_map(summary.get("cat_ability_uses")).items():
                if cnt > 0 and cname in CATALOG_BY_NAME:
                    ability_uses[cname] += cnt
                    seen_cats.add(cname)
        else:
            for cname, cnt in run_ab_ev_counts.items():
                if cname not in EXCLUDED_CATALOG_NAMES:
                    ability_uses[cname] += cnt
                    seen_cats.add(cname)

        if isinstance(summary.get("cat_bust_counts"), dict):
            for cname, cnt in _canonicalize_int_map(summary.get("cat_bust_counts")).items():
                if cnt > 0 and cname in CATALOG_BY_NAME:
                    bust_triggers[cname] += cnt
                    seen_cats.add(cname)
        else:
            for cname, cnt in run_bust_ev_counts.items():
                if cname not in EXCLUDED_CATALOG_NAMES:
                    bust_triggers[cname] += cnt
                    seen_cats.add(cname)

        if isinstance(summary.get("cat_boot_counts"), dict):
            for cname, cnt in _canonicalize_int_map(summary.get("cat_boot_counts")).items():
                if cnt > 0 and cname in CATALOG_BY_NAME:
                    kicks_or_boots[cname] += cnt
                    seen_cats.add(cname)
        else:
            for cname, cnt in run_kick_ev_counts.items():
                if cname not in EXCLUDED_CATALOG_NAMES:
                    kicks_or_boots[cname] += cnt
                    seen_cats.add(cname)

        # Per-run impact map (exact from summary_data or estimated from day_end events)
        has_exact_impact = isinstance(summary.get("cat_pop_totals"), dict) or isinstance(
            summary.get("cat_cash_totals"), dict
        )
        run_pop_map: Optional[Dict[str, float]] = None
        run_cash_map: Optional[Dict[str, float]] = None
        run_impact_kind: Optional[str] = None

        if has_exact_impact:
            run_pop_map = {k: float(v) for k, v in _canonicalize_int_map(summary.get("cat_pop_totals")).items()}
            run_cash_map = {k: float(v) for k, v in _canonicalize_int_map(summary.get("cat_cash_totals")).items()}
            run_impact_kind = "exact"
            runs_with_exact_impact += 1
        else:
            estimated = _estimate_run_impact_from_events(r, r_days, r_events, summary)
            if estimated is not None:
                run_pop_map, run_cash_map = estimated
                run_impact_kind = "estimated"
                runs_with_estimated_impact += 1

        run_days_played = max(1, int(r.days_played or len(r_days) or 1))

        def _record_impact(cat_name: str, copies: int, is_starter_or_summon: bool) -> None:
            if run_impact_kind is None or run_pop_map is None or run_cash_map is None or copies <= 0:
                return
            pop_val = float(run_pop_map.get(cat_name, 0.0))
            cash_val = float(run_cash_map.get(cat_name, 0.0))
            if is_starter_or_summon or cat_name not in first_buy_day:
                days_owned = run_days_played
            else:
                days_owned = min(run_days_played, max(1, run_days_played - max(1, first_buy_day[cat_name]) + 1))
            copy_days = copies * days_owned

            for bucket in (overall_buckets[cat_name], scenario_buckets[cat_name][skey]):
                bucket.impact_runs += 1
                if run_impact_kind == "exact":
                    bucket.exact_impact_runs += 1
                else:
                    bucket.estimated_impact_runs += 1
                bucket.impact_pop_sum += pop_val
                bucket.impact_cash_sum += cash_val
                bucket.impact_copies_sum += copies
                bucket.impact_copy_days_sum += copy_days

        # 1) Update shop & star cats offered in this run
        for cname in shop_pool:
            seen_cats.add(cname)
            final_copies = int(final_deck_counts.get(cname, 0))
            bought_cnt = int(bought_counts.get(cname, 0))
            was_bought = bought_cnt > 0
            was_picked = final_copies > 0 or was_bought

            for bucket in (overall_buckets[cname], scenario_buckets[cname][skey]):
                bucket.runs_offered += 1
                bucket.total_final_copies += final_copies
                if was_bought:
                    bucket.runs_bought += 1
                    fday = first_buy_day[cname]
                    bucket.first_buy_days.append(fday)
                    if fday <= 3:
                        bucket.opener_picks += 1
                if was_picked:
                    bucket.runs_picked += 1
                    if won:
                        bucket.wins_with += 1
                        if int(r.days_played or 0) > 0:
                            bucket.win_days.append(int(r.days_played))
                else:
                    bucket.runs_without += 1
                    if won:
                        bucket.wins_without += 1

            impact_copies = final_copies if final_copies > 0 else bought_cnt
            if impact_copies > 0:
                _record_impact(cname, impact_copies, is_starter_or_summon=False)

        # 2) Update starter cats (present in every completed run)
        for sname in STARTER_CAT_NAMES:
            seen_cats.add(sname)
            final_copies = int(final_deck_counts.get(sname, 0))
            was_picked = final_copies > 0
            for bucket in (overall_buckets[sname], scenario_buckets[sname][skey]):
                bucket.runs_offered += 1
                bucket.total_final_copies += final_copies
                if was_picked:
                    bucket.runs_picked += 1
                    if won:
                        bucket.wins_with += 1
                        if int(r.days_played or 0) > 0:
                            bucket.win_days.append(int(r.days_played))
                else:
                    bucket.runs_without += 1
                    if won:
                        bucket.wins_without += 1

            was_scored = bool(
                run_pop_map is not None
                and run_cash_map is not None
                and (run_pop_map.get(sname, 0.0) != 0.0 or run_cash_map.get(sname, 0.0) != 0.0)
            )
            if final_copies > 0 or was_scored:
                _record_impact(sname, max(final_copies, 1), is_starter_or_summon=True)

        # 3) Update summon cats if scored in this run
        if run_impact_kind is not None and run_pop_map is not None and run_cash_map is not None:
            for sm_name in SUMMON_CAT_NAMES:
                if run_pop_map.get(sm_name, 0.0) != 0.0 or run_cash_map.get(sm_name, 0.0) != 0.0:
                    seen_cats.add(sm_name)
                    _record_impact(sm_name, 1, is_starter_or_summon=True)

        # 4) Synergy pairs (unique non-starter shop/star cats in final_deck)
        deck_shop_cats = sorted(
            c for c in final_deck_counts.keys() if _cat_meta(c)["category"] in ("shop", "star")
        )
        for i in range(len(deck_shop_cats)):
            for j in range(i + 1, len(deck_shop_cats)):
                pair_key = (deck_shop_cats[i], deck_shop_cats[j])
                pair_runs[pair_key] += 1
                if won:
                    pair_wins[pair_key] += 1

    # Build ordered scenarios list
    scenarios_out: List[Dict[str, Any]] = [
        {
            "key": "all",
            "label": "All Scenarios",
            "scenario_id": None,
            "runs": completed_runs,
            "wins": total_wins,
        }
    ]
    used_skeys: Set[str] = set()
    for sid in PRESET_SCENARIO_IDS:
        sk = f"preset:{sid}"
        if sk in scenario_totals:
            scenarios_out.append(scenario_totals[sk])
            used_skeys.add(sk)
    for sk in sorted(scenario_totals.keys()):
        if sk not in used_skeys and sk not in ("random", "custom"):
            scenarios_out.append(scenario_totals[sk])
            used_skeys.add(sk)
    for special_key in ("random", "custom"):
        if special_key in scenario_totals:
            scenarios_out.append(scenario_totals[special_key])

    scenario_name_map = {s["key"]: s["label"] for s in scenarios_out}

    # Build full cats list: all 54 playable cats + any seen summons or unknown cats
    cat_names_to_emit: Set[str] = set(PLAYABLE_CAT_NAMES)
    for cname in seen_cats:
        if cname in EXCLUDED_CATALOG_NAMES:
            continue
        meta = _cat_meta(cname)
        if meta["category"] == "summon":
            b = overall_buckets.get(cname)
            if (
                (b is not None and (b.runs_picked > 0 or b.impact_runs > 0))
                or ability_uses[cname] > 0
                or bust_triggers[cname] > 0
                or kicks_or_boots[cname] > 0
            ):
                cat_names_to_emit.add(cname)
        else:
            cat_names_to_emit.add(cname)

    cats_out: List[Dict[str, Any]] = []
    for cname in cat_names_to_emit:
        meta = _cat_meta(cname)
        overall_b = overall_buckets.get(cname, _CatBucket())
        metrics = overall_b.finalize_metrics()

        by_scenario_out: Dict[str, Dict[str, Any]] = {}
        sc_map = scenario_buckets.get(cname, {})
        for s_entry in scenarios_out:
            skey = s_entry["key"]
            if skey == "all" or skey not in sc_map:
                continue
            sb = sc_map[skey]
            if sb.runs_offered == 0 and sb.runs_picked == 0 and sb.impact_runs == 0:
                continue
            sm = sb.finalize_metrics()
            by_scenario_out[skey] = {
                "scenario_key": skey,
                "scenario_name": scenario_name_map.get(skey, skey),
                "runs_offered": sm["runs_offered"],
                "runs_picked": sm["runs_picked"],
                "runs_bought": sm["runs_bought"],
                "total_final_copies": sm["total_final_copies"],
                "avg_final_deck_copies": sm["avg_final_deck_copies"],
                "avg_copies_when_picked": sm["avg_copies_when_picked"],
                "pick_rate": sm["pick_rate"],
                "wins_with": sm["wins_with"],
                "win_rate_with": sm["win_rate_with"],
                "runs_without": sm["runs_without"],
                "wins_without": sm["wins_without"],
                "win_rate_without": sm["win_rate_without"],
                "win_rate_delta": sm["win_rate_delta"],
                "avg_win_days": sm["avg_win_days"],
                "avg_first_buy_day": sm["avg_first_buy_day"],
                "avg_pop_per_copy": sm["avg_pop_per_copy"],
                "avg_cash_per_copy": sm["avg_cash_per_copy"],
                "avg_pop_per_copy_per_day": sm["avg_pop_per_copy_per_day"],
                "avg_cash_per_copy_per_day": sm["avg_cash_per_copy_per_day"],
                "impact_runs": sm["impact_runs"],
                "impact_source": sm["impact_source"],
            }

        cats_out.append(
            {
                "name": meta["name"],
                "key": meta["key"],
                "icon": meta["icon"],
                "category": meta["category"],
                "cost": meta["cost"],
                "base_pop": meta["base_pop"],
                "base_cash": meta["base_cash"],
                "trouble": meta["trouble"],
                "star": meta["star"],
                "runs_offered": metrics["runs_offered"],
                "runs_picked": metrics["runs_picked"],
                "runs_bought": metrics["runs_bought"],
                "total_final_copies": metrics["total_final_copies"],
                "avg_final_deck_copies": metrics["avg_final_deck_copies"],
                "avg_copies_when_picked": metrics["avg_copies_when_picked"],
                "pick_rate": metrics["pick_rate"],
                "wins_with": metrics["wins_with"],
                "win_rate_with": metrics["win_rate_with"],
                "runs_without": metrics["runs_without"],
                "wins_without": metrics["wins_without"],
                "win_rate_without": metrics["win_rate_without"],
                "win_rate_delta": metrics["win_rate_delta"],
                "avg_win_days": metrics["avg_win_days"],
                "avg_pop_per_copy": metrics["avg_pop_per_copy"],
                "avg_cash_per_copy": metrics["avg_cash_per_copy"],
                "avg_pop_per_copy_per_day": metrics["avg_pop_per_copy_per_day"],
                "avg_cash_per_copy_per_day": metrics["avg_cash_per_copy_per_day"],
                "impact_runs": metrics["impact_runs"],
                "exact_impact_runs": metrics["exact_impact_runs"],
                "estimated_impact_runs": metrics["estimated_impact_runs"],
                "impact_source": metrics["impact_source"],
                "avg_first_buy_day": metrics["avg_first_buy_day"],
                "opener_picks": overall_b.opener_picks,
                "pop_mvp_count": int(pop_mvp_counts[cname]),
                "cash_mvp_count": int(cash_mvp_counts[cname]),
                "ability_uses": int(ability_uses[cname]),
                "bust_triggers": int(bust_triggers[cname]),
                "kicks_or_boots": int(kicks_or_boots[cname]),
                "buy_count": int(buy_counts[cname]),
                "undo_count": int(undo_counts[cname]),
                "by_scenario": by_scenario_out,
            }
        )

    cats_out.sort(
        key=lambda c: (
            0 if c["runs_picked"] > 0 else 1,
            0 if c["runs_offered"] > 0 else 1,
            -(c["pick_rate"] if c["pick_rate"] is not None else -1.0),
            -c["avg_final_deck_copies"],
            -c["runs_picked"],
            -c["runs_offered"],
            c["name"].lower(),
        )
    )

    # Thresholds & Spotlights (shop/star cats only for draft/impact/win spotlights)
    shop_star_cats = [c for c in cats_out if c["category"] in ("shop", "star")]
    min_offered_threshold = _compute_min_threshold(
        (c["runs_offered"] for c in shop_star_cats if c["runs_offered"] > 0),
        preferred=3,
        min_qualifying=3,
    )

    def _draft_spotlight_item(c: Dict[str, Any]) -> Dict[str, Any]:
        return {
            "name": c["name"],
            "icon": c["icon"],
            "category": c["category"],
            "pick_rate": c["pick_rate"],
            "avg_final_deck_copies": c["avg_final_deck_copies"],
            "runs_offered": c["runs_offered"],
            "runs_picked": c["runs_picked"],
            "win_rate_with": c["win_rate_with"],
        }

    def _impact_spotlight_item(c: Dict[str, Any]) -> Dict[str, Any]:
        return {
            "name": c["name"],
            "icon": c["icon"],
            "category": c["category"],
            "avg_pop_per_copy": c["avg_pop_per_copy"],
            "avg_cash_per_copy": c["avg_cash_per_copy"],
            "impact_source": c["impact_source"],
            "impact_runs": c["impact_runs"],
        }

    fav_candidates = [
        c for c in shop_star_cats
        if c["runs_offered"] >= min_offered_threshold and c["runs_picked"] > 0 and c["pick_rate"] is not None
    ]
    fav_candidates.sort(
        key=lambda c: (-c["pick_rate"], -c["avg_final_deck_copies"], -c["runs_picked"], c["name"].lower())
    )
    favorites = [_draft_spotlight_item(c) for c in fav_candidates[:3]]

    avoid_candidates = [
        c for c in shop_star_cats
        if c["runs_offered"] >= min_offered_threshold and c["pick_rate"] is not None and c["pick_rate"] < 1.0
    ]
    avoid_candidates.sort(
        key=lambda c: (c["pick_rate"], c["avg_final_deck_copies"], -c["runs_offered"], c["name"].lower())
    )
    most_avoided = [_draft_spotlight_item(c) for c in avoid_candidates[:3]]

    pop_pos_cats = [
        c for c in shop_star_cats
        if c["impact_runs"] > 0
        and c["avg_pop_per_copy"] is not None
        and c["avg_pop_per_copy"] > 0
    ]
    min_pop_impact_threshold = _compute_min_threshold(
        (c["impact_runs"] for c in pop_pos_cats),
        preferred=2,
        min_qualifying=3,
    )
    pop_candidates = [c for c in pop_pos_cats if c["impact_runs"] >= min_pop_impact_threshold]
    pop_candidates.sort(key=lambda c: (-c["avg_pop_per_copy"], -c["impact_runs"], c["name"].lower()))
    top_pop_impact = [_impact_spotlight_item(c) for c in pop_candidates[:3]]

    cash_pos_cats = [
        c for c in shop_star_cats
        if c["impact_runs"] > 0
        and c["avg_cash_per_copy"] is not None
        and c["avg_cash_per_copy"] > 0
    ]
    min_cash_impact_threshold = _compute_min_threshold(
        (c["impact_runs"] for c in cash_pos_cats),
        preferred=2,
        min_qualifying=3,
    )
    cash_candidates = [c for c in cash_pos_cats if c["impact_runs"] >= min_cash_impact_threshold]
    cash_candidates.sort(key=lambda c: (-c["avg_cash_per_copy"], -c["impact_runs"], c["name"].lower()))
    top_cash_impact = [_impact_spotlight_item(c) for c in cash_candidates[:3]]

    # Biggest carry (strict >=2 with & >=2 without; relax to >=1 & >=1 if none qualify)
    carry_strict = [
        c for c in shop_star_cats
        if c["win_rate_delta"] is not None
        and c["win_rate_delta"] > 0
        and c["runs_picked"] >= 2
        and c["runs_without"] >= 2
    ]
    carry_pool = carry_strict
    if not carry_pool and completed_runs >= 2:
        carry_pool = [
            c for c in shop_star_cats
            if c["win_rate_delta"] is not None
            and c["win_rate_delta"] > 0
            and c["runs_picked"] >= 1
            and c["runs_without"] >= 1
        ]
    carry_pool.sort(key=lambda c: (-c["win_rate_delta"], -c["runs_picked"], c["name"].lower()))
    biggest_carry = (
        {
            "name": carry_pool[0]["name"],
            "icon": carry_pool[0]["icon"],
            "win_rate_with": carry_pool[0]["win_rate_with"],
            "win_rate_without": carry_pool[0]["win_rate_without"],
            "win_rate_delta": carry_pool[0]["win_rate_delta"],
            "runs_picked": carry_pool[0]["runs_picked"],
            "runs_offered": carry_pool[0]["runs_offered"],
        }
        if carry_pool
        else None
    )

    # Trap cat / guilty pleasure (negative WR delta among frequently drafted cats)
    trap_pool = [
        c for c in shop_star_cats
        if c["win_rate_delta"] is not None
        and c["win_rate_delta"] < 0
        and c["pick_rate"] is not None
        and c["pick_rate"] >= 0.35
        and c["runs_picked"] >= 2
        and c["runs_without"] >= 2
    ]
    trap_pool.sort(key=lambda c: (c["win_rate_delta"], -c["runs_picked"], c["name"].lower()))
    trap_cat = (
        {
            "name": trap_pool[0]["name"],
            "icon": trap_pool[0]["icon"],
            "win_rate_with": trap_pool[0]["win_rate_with"],
            "win_rate_without": trap_pool[0]["win_rate_without"],
            "win_rate_delta": trap_pool[0]["win_rate_delta"],
            "pick_rate": trap_pool[0]["pick_rate"],
            "runs_picked": trap_pool[0]["runs_picked"],
            "runs_offered": trap_pool[0]["runs_offered"],
        }
        if trap_pool
        else None
    )

    # Signature opener (bought days 1-3, >= 2 picks)
    opener_pool = [c for c in shop_star_cats if c["opener_picks"] >= 2]
    opener_pool.sort(
        key=lambda c: (
            -c["opener_picks"],
            c["avg_first_buy_day"] if c["avg_first_buy_day"] is not None else 99.0,
            -c["runs_picked"],
            c["name"].lower(),
        )
    )
    signature_opener = (
        {
            "name": opener_pool[0]["name"],
            "icon": opener_pool[0]["icon"],
            "opener_picks": opener_pool[0]["opener_picks"],
            "avg_first_buy_day": opener_pool[0]["avg_first_buy_day"],
            "runs_picked": opener_pool[0]["runs_picked"],
        }
        if opener_pool
        else None
    )

    # Favorite star cat
    star_pool = [c for c in cats_out if c["category"] == "star" and c["runs_picked"] > 0 and c["pick_rate"] is not None]
    star_qualified = [c for c in star_pool if c["runs_offered"] >= min_offered_threshold]
    star_rank_pool = star_qualified if star_qualified else star_pool
    star_rank_pool.sort(
        key=lambda c: (-c["pick_rate"], -c["avg_final_deck_copies"], -c["runs_picked"], c["name"].lower())
    )
    favorite_star = (
        {
            "name": star_rank_pool[0]["name"],
            "icon": star_rank_pool[0]["icon"],
            "pick_rate": star_rank_pool[0]["pick_rate"],
            "avg_final_deck_copies": star_rank_pool[0]["avg_final_deck_copies"],
            "runs_offered": star_rank_pool[0]["runs_offered"],
            "runs_picked": star_rank_pool[0]["runs_picked"],
            "win_rate_with": star_rank_pool[0]["win_rate_with"],
        }
        if star_rank_pool
        else None
    )

    # House action honors (any category)
    activated_pool = [c for c in cats_out if c["ability_uses"] > 0]
    activated_pool.sort(key=lambda c: (-c["ability_uses"], -c["runs_picked"], c["name"].lower()))
    most_activated = (
        {
            "name": activated_pool[0]["name"],
            "icon": activated_pool[0]["icon"],
            "ability_uses": activated_pool[0]["ability_uses"],
            "runs_picked": activated_pool[0]["runs_picked"],
        }
        if activated_pool
        else None
    )

    bust_pool = [c for c in cats_out if c["bust_triggers"] > 0]
    bust_pool.sort(key=lambda c: (-c["bust_triggers"], c["name"].lower()))
    biggest_bust_culprit = (
        {
            "name": bust_pool[0]["name"],
            "icon": bust_pool[0]["icon"],
            "bust_triggers": bust_pool[0]["bust_triggers"],
        }
        if bust_pool
        else None
    )

    kick_pool = [c for c in cats_out if c["kicks_or_boots"] > 0]
    kick_pool.sort(key=lambda c: (-c["kicks_or_boots"], c["name"].lower()))
    most_kicked = (
        {
            "name": kick_pool[0]["name"],
            "icon": kick_pool[0]["icon"],
            "kicks_or_boots": kick_pool[0]["kicks_or_boots"],
        }
        if kick_pool
        else None
    )

    remorse_pool: List[Tuple[float, int, Dict[str, Any]]] = []
    for c in shop_star_cats:
        if c["undo_count"] >= 2 and c["buy_count"] >= 2:
            rate = round(c["undo_count"] / max(c["buy_count"], c["undo_count"]), 4)
            remorse_pool.append((rate, c["undo_count"], c))
    remorse_pool.sort(key=lambda item: (-item[0], -item[1], item[2]["name"].lower()))
    buyers_remorse = (
        {
            "name": remorse_pool[0][2]["name"],
            "icon": remorse_pool[0][2]["icon"],
            "undo_count": remorse_pool[0][2]["undo_count"],
            "buy_count": remorse_pool[0][2]["buy_count"],
            "undo_rate": remorse_pool[0][0],
        }
        if remorse_pool
        else None
    )

    # Top 5 synergy pairs (co-occurring in >= 2 final decks)
    synergy_pairs: List[Dict[str, Any]] = []
    for (cat_a, cat_b), p_runs in pair_runs.items():
        if p_runs < 2:
            continue
        p_wins = int(pair_wins[(cat_a, cat_b)])
        synergy_pairs.append(
            {
                "cat_a": cat_a,
                "cat_b": cat_b,
                "icon_a": _cat_meta(cat_a)["icon"],
                "icon_b": _cat_meta(cat_b)["icon"],
                "runs": int(p_runs),
                "wins": p_wins,
                "win_rate": round(p_wins / p_runs, 4),
            }
        )
    synergy_pairs.sort(key=lambda x: (-x["runs"], -x["win_rate"], x["cat_a"].lower(), x["cat_b"].lower()))
    synergy_pairs = synergy_pairs[:5]

    playstyle = {
        "completed_runs": completed_runs,
        "avg_final_deck_size": round(sum(deck_sizes) / len(deck_sizes), 1) if deck_sizes else None,
        "avg_cats_bought": round(sum(cats_bought_per_run) / len(cats_bought_per_run), 1) if cats_bought_per_run else None,
        "avg_tower_size": round(sum(tower_sizes) / len(tower_sizes), 1) if tower_sizes else None,
        "unique_shop_cats_drafted": sum(1 for c in shop_star_cats if c["runs_picked"] > 0),
        "total_shop_cats": TOTAL_SHOP_CATS,
    }

    return {
        "max_days": MAX_DAYS,
        "completed_runs": completed_runs,
        "runs_with_exact_impact": runs_with_exact_impact,
        "runs_with_estimated_impact": runs_with_estimated_impact,
        "min_offered_threshold": min_offered_threshold,
        "scenarios": scenarios_out,
        "playstyle": playstyle,
        "spotlights": {
            "favorites": favorites,
            "most_avoided": most_avoided,
            "top_pop_impact": top_pop_impact,
            "top_cash_impact": top_cash_impact,
            "biggest_carry": biggest_carry,
            "trap_cat": trap_cat,
            "signature_opener": signature_opener,
            "favorite_star": favorite_star,
            "most_activated": most_activated,
            "biggest_bust_culprit": biggest_bust_culprit,
            "most_kicked": most_kicked,
            "buyers_remorse": buyers_remorse,
        },
        "synergy_pairs": synergy_pairs,
        "cats": cats_out,
    }
