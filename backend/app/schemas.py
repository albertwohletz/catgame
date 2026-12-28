from __future__ import annotations

import re
import uuid
from datetime import datetime
from typing import Any, Dict, List, Literal, Optional

from pydantic import BaseModel, Field, field_validator

MAX_DAYS = 25
STARS_TO_WIN = 4
CUSTOM_SCENARIO_ID = 6
MAX_SCENARIO_ID = 11
PRESET_SCENARIO_IDS = [0, 3, 1, 2, 7, 4, 9, 10, 8, 11]

SCENARIO_NAMES: Dict[int, str] = {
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

VALID_SCENARIO_IDS = set(SCENARIO_NAMES.keys())
SHORT_CODE_ALPHABET = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
VALID_PHASES = {"house", "shop", "run"}
VALID_ACTION_TYPES = {
    "open_door",
    "use_ability",
    "kick_peeked",
    "day_end",
    "buy_cat",
    "upgrade_tower",
    "undo_purchase",
    "shop_end",
    "run_control",
}


def canonicalize_scenario_code(raw: str) -> str:
    clean = re.sub(r"[^0-9A-Za-z]", "", raw.strip()).upper()
    if not clean or len(clean) > 12:
        return ""
    if any(ch not in SHORT_CODE_ALPHABET for ch in clean):
        return ""
    if len(clean) > 4:
        split_idx = len(clean) // 2
        return f"{clean[:split_idx]}-{clean[split_idx:]}"
    return clean


def make_leaderboard_key(scenario_id: int, scenario_code: str = "") -> str:
    if scenario_id == CUSTOM_SCENARIO_ID:
        canonical = canonicalize_scenario_code(scenario_code)
        return f"custom:{canonical}" if canonical else "custom:unknown"
    return f"preset:{scenario_id}"


def sanitize_name(value: str) -> str:
    # Strip control characters and trim to ProfileModal max_length (28)
    cleaned = "".join(ch for ch in value if ch.isprintable()).strip()
    return cleaned[:28]


DEFAULT_WALL_COLOR = "#8CA98C"
WALL_COLOR_PRESET_NAMES: Dict[str, str] = {
    "#8CA98C": "Soft Sage Green",
    "#7FA8AA": "Dusty Teal",
    "#88B5A2": "Eucalyptus Mint",
    "#88976B": "Warm Olive Moss",
    "#5C7C6B": "Forest Pine",
    "#9EC2BD": "Seafoam Mist",
    "#8CB3CE": "Sky Breeze",
    "#7E98BE": "Powder Periwinkle",
    "#667F9E": "Denim Slate",
    "#526980": "Deep Slate Navy",
    "#9B8FB5": "Dusty Lavender",
    "#B09EC4": "Soft Wisteria",
    "#7B6888": "Plum Dusk",
    "#BF9097": "Dusty Rose Mauve",
    "#D4A5A5": "Blush Petal",
    "#C4846F": "Warm Terracotta",
    "#B3785E": "Spiced Cinnamon",
    "#D5A978": "Soft Honey Apricot",
    "#D6C9B4": "Warm Oat Linen",
    "#5A5E66": "Cozy Charcoal",
}


def sanitize_wall_color(value: str) -> str:
    s = value.strip()
    if s.startswith("#"):
        s = s[1:]
    if len(s) != 6 or not re.fullmatch(r"[0-9A-Fa-f]{6}", s):
        return ""
    return f"#{s.upper()}"


def wall_color_label(hex_color: str) -> str:
    clean = sanitize_wall_color(hex_color)
    if not clean:
        return ""
    return WALL_COLOR_PRESET_NAMES.get(clean, "Custom")


class RegisterRequest(BaseModel):
    display_name: str = ""
    cat_name: str = ""
    wall_color: str = ""
    platform: str = "unknown"

    @field_validator("display_name", "cat_name")
    @classmethod
    def _clean_names(cls, v: str) -> str:
        return sanitize_name(v)

    @field_validator("wall_color")
    @classmethod
    def _clean_wall_color(cls, v: str) -> str:
        return sanitize_wall_color(v)

    @field_validator("platform")
    @classmethod
    def _clean_platform(cls, v: str) -> str:
        return v.strip()[:32] or "unknown"


class RegisterResponse(BaseModel):
    player_id: uuid.UUID
    token: str
    recovery_code: str
    display_name: str
    cat_name: str
    wall_color: str = ""


class PlayerUpdateRequest(BaseModel):
    display_name: Optional[str] = None
    cat_name: Optional[str] = None
    wall_color: Optional[str] = None

    @field_validator("display_name", "cat_name")
    @classmethod
    def _clean_optional_names(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        return sanitize_name(v)

    @field_validator("wall_color")
    @classmethod
    def _clean_optional_wall_color(cls, v: Optional[str]) -> Optional[str]:
        if v is None:
            return None
        cleaned = sanitize_wall_color(v)
        if not cleaned:
            raise ValueError("Invalid wall_color; expected #RRGGBB hex string.")
        return cleaned


class PlayerProfileResponse(BaseModel):
    player_id: uuid.UUID
    display_name: str
    cat_name: str
    wall_color: str = ""


class ScenarioStatsOut(BaseModel):
    wins: int = 0
    losses: int = 0
    current_streak: int = 0
    best_streak: int = 0
    fast_streak: int = 0
    best_fast_streak: int = 0
    fastest_clear: int = -1


class PlayerStatsResponse(BaseModel):
    player_id: uuid.UUID
    display_name: str
    cat_name: str
    wall_color: str = ""
    scenarios: Dict[str, ScenarioStatsOut]
    random_stats: ScenarioStatsOut = Field(default_factory=ScenarioStatsOut)
    won_cats: Dict[str, int]
    earned_badges: Dict[str, int] = Field(default_factory=dict)


class RecoverRequest(BaseModel):
    recovery_code: str = Field(..., min_length=1, max_length=64)
    platform: str = "unknown"
    merge_current_token: Optional[str] = None

    @field_validator("platform")
    @classmethod
    def _clean_platform(cls, v: str) -> str:
        return v.strip()[:32] or "unknown"


class RecoverResponse(BaseModel):
    player_id: uuid.UUID
    token: str
    recovery_code: str
    display_name: str
    cat_name: str
    wall_color: str = ""
    merged_runs: int = 0


class RunStartRequest(BaseModel):
    scenario_id: int = Field(..., ge=0, le=MAX_SCENARIO_ID)
    scenario_code: str = ""
    is_random: bool = False
    shop_cats: List[str] = Field(default_factory=list, max_length=32)
    platform: str = "unknown"

    @field_validator("scenario_id")
    @classmethod
    def _valid_scenario(cls, v: int) -> int:
        if v not in VALID_SCENARIO_IDS:
            raise ValueError(f"Unsupported scenario_id: {v}")
        return v

    @field_validator("shop_cats")
    @classmethod
    def _clean_shop_cats(cls, v: List[str]) -> List[str]:
        return [str(c).strip()[:64] for c in v if str(c).strip()]

    @field_validator("platform")
    @classmethod
    def _clean_platform(cls, v: str) -> str:
        return v.strip()[:32] or "unknown"


class RunStartResponse(BaseModel):
    run_id: uuid.UUID
    share_id: str = ""
    leaderboard_key: str
    scenario_code: str


class RunEventIn(BaseModel):
    seq: int = Field(..., ge=1, le=100000)
    day_num: int = Field(..., ge=0, le=MAX_DAYS)
    phase: str
    action_type: str
    elapsed_ms: int = Field(default=0, ge=0, le=86400000)
    payload: Dict[str, Any] = Field(default_factory=dict)

    @field_validator("phase")
    @classmethod
    def _valid_phase(cls, v: str) -> str:
        val = v.strip().lower()
        if val not in VALID_PHASES:
            raise ValueError(f"Invalid phase: {v}")
        return val

    @field_validator("action_type")
    @classmethod
    def _valid_action_type(cls, v: str) -> str:
        val = v.strip().lower()
        if val not in VALID_ACTION_TYPES:
            raise ValueError(f"Invalid action_type: {v}")
        return val


class RunDayIn(BaseModel):
    day_num: int = Field(..., ge=1, le=MAX_DAYS)
    starting_pop: int = Field(default=0, ge=-500, le=500)
    starting_cash: int = Field(default=0, ge=-500, le=500)
    starting_tower_size: int = Field(default=5, ge=1, le=100)
    starting_deck_size: int = Field(default=0, ge=0, le=500)
    pop_earned: int = Field(default=0, ge=-500, le=5000)
    cash_earned: int = Field(default=0, ge=-500, le=5000)
    busted: bool = False
    bust_reason: Literal["", "noise", "overflow", "bamboozled"] = ""
    won: bool = False
    stars_in_house: int = Field(default=0, ge=0, le=50)
    cats_admitted: int = Field(default=0, ge=0, le=100)
    final_noise: int = Field(default=0, ge=-50, le=50)
    iou_type: Literal["", "cash", "pop"] = ""
    iou_penalty: int = Field(default=0, ge=0, le=5000)
    cats_bought: List[str] = Field(default_factory=list, max_length=64)
    tower_upgrades: int = Field(default=0, ge=0, le=50)
    duration_ms: int = Field(default=0, ge=0, le=86400000)

    @field_validator("cats_bought")
    @classmethod
    def _clean_cats_bought(cls, v: List[str]) -> List[str]:
        return [str(c).strip()[:64] for c in v if str(c).strip()]


class RunFlushRequest(BaseModel):
    events: List[RunEventIn] = Field(default_factory=list, max_length=500)
    days: List[RunDayIn] = Field(default_factory=list, max_length=25)


class RunFlushResponse(BaseModel):
    run_id: uuid.UUID
    events_inserted: int
    days_upserted: int


class RunFinishRequest(BaseModel):
    status: Literal["won", "lost", "restarted", "abandoned"]
    days_played: int = Field(..., ge=0, le=MAX_DAYS)
    days_failed: int = Field(default=0, ge=0, le=MAX_DAYS)
    final_tower_size: int = Field(default=5, ge=1, le=100)
    final_deck: List[str] = Field(default_factory=list, max_length=300)
    badges_earned: List[str] = Field(default_factory=list, max_length=64)
    summary_data: Dict[str, Any] = Field(default_factory=dict)
    total_popularity: int = Field(default=0, ge=-1000, le=100000)
    total_cash: int = Field(default=0, ge=-1000, le=100000)
    best_pop_day: int = Field(default=0, ge=-500, le=10000)
    best_cash_day: int = Field(default=0, ge=-500, le=10000)
    time_seconds: int = Field(default=0, ge=0, le=86400)
    winning_stars: int = Field(default=0, ge=0, le=50)
    events: List[RunEventIn] = Field(default_factory=list, max_length=500)
    days: List[RunDayIn] = Field(default_factory=list, max_length=25)

    @field_validator("final_deck")
    @classmethod
    def _clean_deck(cls, v: List[str]) -> List[str]:
        return [str(c).strip()[:64] for c in v if str(c).strip()]

    @field_validator("badges_earned")
    @classmethod
    def _clean_badges(cls, v: List[str]) -> List[str]:
        seen: set[str] = set()
        out: List[str] = []
        for raw in v:
            cleaned = str(raw).strip().lower()[:64]
            if cleaned and cleaned not in seen:
                seen.add(cleaned)
                out.append(cleaned)
        return out


class RunFinishResponse(BaseModel):
    run_id: uuid.UUID
    share_id: str = ""
    status: str
    days_left: Optional[int]
    leaderboard_key: str
    events_inserted: int
    days_upserted: int


class RunBeaconRequest(BaseModel):
    token: str = Field(..., min_length=16, max_length=256)
    events: List[RunEventIn] = Field(default_factory=list, max_length=500)
    days: List[RunDayIn] = Field(default_factory=list, max_length=25)


class LeaderboardEntry(BaseModel):
    rank: int
    run_id: uuid.UUID
    player_id: uuid.UUID
    player_name: str
    days_left: int
    days_played: int
    time_seconds: int
    timestamp: int  # Unix epoch milliseconds (matches Godot UI formatting)
    completed_at: datetime


class StreakLeaderboardEntry(BaseModel):
    rank: int
    player_id: uuid.UUID
    player_name: str
    best_streak: int
    current_streak: int
    wins: int
    timestamp: int  # Unix epoch milliseconds when best_streak was reached
    achieved_at: datetime


class LeaderboardResponse(BaseModel):
    leaderboard_key: str
    scenario_id: int
    scenario_code: str = ""
    scores: List[LeaderboardEntry]
    streaks: List[StreakLeaderboardEntry] = Field(default_factory=list)
