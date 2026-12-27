from __future__ import annotations

from collections import defaultdict
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends
from fastapi.responses import HTMLResponse
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth import rate_limit
from app.db import get_db
from app.models import Player, Run, utcnow
from app.schemas import (
    CUSTOM_SCENARIO_ID,
    PRESET_SCENARIO_IDS,
    SCENARIO_NAMES,
)

router = APIRouter(tags=["stats"])

TEMPLATES_DIR = Path(__file__).resolve().parent.parent / "templates"
STAR_MASTERY_MAX_DAYS = 20
ACTIVE_RUN_WINDOW_MINUTES = 20

SCENARIO_DIFFICULTY: Dict[int, str] = {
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


def _ensure_aware(dt: Optional[datetime]) -> Optional[datetime]:
    if dt is None:
        return None
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt


def _short_scenario_name(scenario_id: int) -> str:
    full = SCENARIO_NAMES.get(scenario_id, f"Scenario {scenario_id}")
    if ". " in full:
        return full.split(". ", 1)[1]
    return full


def _scenario_catalog() -> List[Dict[str, Any]]:
    out: List[Dict[str, Any]] = []
    for idx, sid in enumerate(PRESET_SCENARIO_IDS, start=1):
        out.append(
            {
                "id": sid,
                "num": idx,
                "name": _short_scenario_name(sid),
                "full_name": SCENARIO_NAMES.get(sid, f"{idx}. Scenario {sid}"),
                "difficulty": SCENARIO_DIFFICULTY.get(sid, ""),
            }
        )
    return out


@router.get("/stats", response_class=HTMLResponse)
def public_stats_page() -> HTMLResponse:
    html = (TEMPLATES_DIR / "stats.html").read_text(encoding="utf-8")
    return HTMLResponse(
        content=html,
        headers={"Cache-Control": "no-cache"},
    )


@router.get(
    "/v1/stats/players",
    dependencies=[Depends(rate_limit("public_player_stats", max_requests=120, window_seconds=60))],
)
def public_player_progress(db: Session = Depends(get_db)) -> Dict[str, Any]:
    now = utcnow()
    active_cutoff = now - timedelta(minutes=ACTIVE_RUN_WINDOW_MINUTES)

    players = db.scalars(select(Player)).all()
    runs = db.scalars(
        select(Run)
        .where(Run.hidden.is_(False))
        .order_by(Run.completed_at.asc(), Run.started_at.asc(), Run.id.asc())
    ).all()

    runs_by_player: Dict[Any, List[Run]] = defaultdict(list)
    for run in runs:
        runs_by_player[run.player_id].append(run)

    catalog = _scenario_catalog()
    preset_id_set = set(PRESET_SCENARIO_IDS)

    player_rows: List[Dict[str, Any]] = []
    total_runs_all = 0
    total_wins_all = 0
    total_mastered_all = 0
    fully_cleared_players = 0
    fully_mastered_players = 0

    for player in players:
        p_runs = runs_by_player.get(player.id)
        if not p_runs:
            continue

        scenario_stats: Dict[int, Dict[str, Any]] = {
            sid: {
                "wins": 0,
                "losses": 0,
                "attempts": 0,
                "current_streak": 0,
                "best_streak": 0,
                "fast_streak": 0,
                "best_fast_streak": 0,
                "fastest_clear": None,
            }
            for sid in list(PRESET_SCENARIO_IDS) + [CUSTOM_SCENARIO_ID]
        }

        won_cats: set[str] = set()
        total_wins = 0
        total_losses = 0
        last_played_at: Optional[datetime] = None
        active_run: Optional[Run] = None
        active_run_ts: Optional[datetime] = None

        for r in p_runs:
            sid = int(r.scenario_id)
            st = scenario_stats.get(sid)
            if st is None:
                st = {
                    "wins": 0,
                    "losses": 0,
                    "attempts": 0,
                    "current_streak": 0,
                    "best_streak": 0,
                    "fast_streak": 0,
                    "best_fast_streak": 0,
                    "fastest_clear": None,
                }
                scenario_stats[sid] = st

            st["attempts"] += 1

            ts = _ensure_aware(r.completed_at) or _ensure_aware(r.last_activity_at) or _ensure_aware(r.started_at)
            if ts is not None and (last_played_at is None or ts > last_played_at):
                last_played_at = ts

            if r.status == "in_progress":
                act_ts = _ensure_aware(r.last_activity_at) or _ensure_aware(r.started_at)
                if act_ts is not None and act_ts >= active_cutoff:
                    if active_run_ts is None or act_ts > active_run_ts:
                        active_run = r
                        active_run_ts = act_ts
            elif r.status == "won":
                total_wins += 1
                st["wins"] += 1
                st["current_streak"] += 1
                if st["current_streak"] > st["best_streak"]:
                    st["best_streak"] = st["current_streak"]
                if r.days_played and r.days_played > 0:
                    if st["fastest_clear"] is None or int(r.days_played) < st["fastest_clear"]:
                        st["fastest_clear"] = int(r.days_played)
                    if int(r.days_played) <= STAR_MASTERY_MAX_DAYS:
                        st["fast_streak"] += 1
                        if st["fast_streak"] > st["best_fast_streak"]:
                            st["best_fast_streak"] = st["fast_streak"]
                    else:
                        st["fast_streak"] = 0
                else:
                    st["fast_streak"] = 0
                for cname in (r.final_deck or []):
                    cleaned = str(cname).strip()
                    if cleaned:
                        won_cats.add(cleaned)
            elif r.status == "lost":
                total_losses += 1
                st["losses"] += 1
                st["current_streak"] = 0
                st["fast_streak"] = 0

        preset_progress: List[Dict[str, Any]] = []
        scenarios_cleared = 0
        scenarios_mastered = 0
        best_streak_overall = 0
        current_streak_overall = 0
        next_uncleared: Optional[Dict[str, Any]] = None
        next_unmastered: Optional[Dict[str, Any]] = None

        for meta in catalog:
            sid = meta["id"]
            st = scenario_stats[sid]
            fastest = st["fastest_clear"]
            is_mastered = st["wins"] > 0 and fastest is not None and fastest <= STAR_MASTERY_MAX_DAYS
            is_cleared = st["wins"] > 0

            if is_mastered:
                status_label = "mastered"
                scenarios_cleared += 1
                scenarios_mastered += 1
            elif is_cleared:
                status_label = "cleared"
                scenarios_cleared += 1
            elif st["attempts"] > 0:
                status_label = "attempted"
            else:
                status_label = "unplayed"

            if st["best_streak"] > best_streak_overall:
                best_streak_overall = st["best_streak"]
            if st["current_streak"] > current_streak_overall:
                current_streak_overall = st["current_streak"]

            entry = {
                "scenario_id": sid,
                "num": meta["num"],
                "name": meta["name"],
                "full_name": meta["full_name"],
                "difficulty": meta["difficulty"],
                "status": status_label,
                "wins": st["wins"],
                "losses": st["losses"],
                "attempts": st["attempts"],
                "fastest_clear": fastest,
                "best_streak": st["best_streak"],
                "current_streak": st["current_streak"],
                "best_fast_streak": st["best_fast_streak"],
            }
            preset_progress.append(entry)

            if not is_cleared and next_uncleared is None:
                next_uncleared = entry
            if not is_mastered and next_unmastered is None:
                next_unmastered = entry

        custom_st = scenario_stats[CUSTOM_SCENARIO_ID]
        if custom_st["best_streak"] > best_streak_overall:
            best_streak_overall = custom_st["best_streak"]
        if custom_st["current_streak"] > current_streak_overall:
            current_streak_overall = custom_st["current_streak"]

        # Human-readable current progress summary
        active_now = False
        if active_run is not None:
            active_now = True
            act_name = SCENARIO_NAMES.get(active_run.scenario_id, f"Scenario {active_run.scenario_id}")
            if active_run.scenario_id == CUSTOM_SCENARIO_ID and active_run.scenario_code:
                act_name = f"Custom ({active_run.scenario_code})"
            day_str = f" · Day {active_run.days_played}" if active_run.days_played and active_run.days_played > 0 else ""
            current_target = f"Playing now: {act_name}{day_str}"
        elif next_uncleared is not None:
            if next_uncleared["attempts"] > 0:
                try_word = "try" if next_uncleared["attempts"] == 1 else "tries"
                current_target = f"Working on: {next_uncleared['full_name']} ({next_uncleared['attempts']} {try_word})"
            else:
                current_target = f"Next up: {next_uncleared['full_name']}"
        elif next_unmastered is not None:
            best_txt = f" (best: {next_unmastered['fastest_clear']}d)" if next_unmastered["fastest_clear"] else ""
            current_target = f"Chasing ★: {next_unmastered['full_name']}{best_txt}"
        else:
            current_target = "All 10 Scenarios Mastered! ★"

        raw_name = (player.display_name or "").strip()
        is_named = bool(raw_name)
        display_name = raw_name if is_named else "Anonymous Cat"
        cat_name = (player.cat_name or "").strip()

        completed_runs = total_wins + total_losses
        win_rate = round(100.0 * total_wins / completed_runs, 1) if completed_runs > 0 else None

        total_runs_all += len(p_runs)
        total_wins_all += total_wins
        total_mastered_all += scenarios_mastered
        if scenarios_cleared == len(PRESET_SCENARIO_IDS):
            fully_cleared_players += 1
        if scenarios_mastered == len(PRESET_SCENARIO_IDS):
            fully_mastered_players += 1

        player_rows.append(
            {
                "display_name": display_name,
                "is_named": is_named,
                "cat_name": cat_name,
                "active_now": active_now,
                "current_target": current_target,
                "scenarios_cleared": scenarios_cleared,
                "scenarios_mastered": scenarios_mastered,
                "total_presets": len(PRESET_SCENARIO_IDS),
                "total_runs": len(p_runs),
                "completed_runs": completed_runs,
                "wins": total_wins,
                "losses": total_losses,
                "win_rate": win_rate,
                "best_streak": best_streak_overall,
                "current_streak": current_streak_overall,
                "cats_won_count": len(won_cats),
                "custom_runs": custom_st["attempts"],
                "custom_wins": custom_st["wins"],
                "custom_fastest_clear": custom_st["fastest_clear"],
                "last_played_at": last_played_at.isoformat() if last_played_at else None,
                "preset_progress": preset_progress,
                "_sort_ts": last_played_at.timestamp() if last_played_at else 0.0,
            }
        )

    player_rows.sort(
        key=lambda row: (
            row["scenarios_mastered"],
            row["scenarios_cleared"],
            row["wins"],
            row["total_runs"],
            row["_sort_ts"],
        ),
        reverse=True,
    )

    for rank_idx, row in enumerate(player_rows, start=1):
        row["rank"] = rank_idx
        row.pop("_sort_ts", None)

    return {
        "generated_at": now.isoformat(),
        "star_mastery_max_days": STAR_MASTERY_MAX_DAYS,
        "scenarios": catalog,
        "summary": {
            "total_players": len(player_rows),
            "named_players": sum(1 for p in player_rows if p["is_named"]),
            "total_runs": total_runs_all,
            "total_wins": total_wins_all,
            "total_mastered_clears": total_mastered_all,
            "fully_cleared_players": fully_cleared_players,
            "fully_mastered_players": fully_mastered_players,
        },
        "players": player_rows,
    }
