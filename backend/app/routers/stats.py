from __future__ import annotations

import html as html_lib
import json
import uuid
from collections import Counter, defaultdict
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.responses import HTMLResponse, RedirectResponse
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth import rate_limit
from app.db import get_db
from app.models import Player, Run, utcnow
from app.schemas import (
    CUSTOM_SCENARIO_ID,
    PRESET_SCENARIO_IDS,
    SCENARIO_NAMES,
    sanitize_wall_color,
    wall_color_label,
)
from app.services.cat_stats import compute_player_cat_stats

router = APIRouter(tags=["stats"])

TEMPLATES_DIR = Path(__file__).resolve().parent.parent / "templates"
STAR_MASTERY_MAX_DAYS = 20
ACTIVE_RUN_WINDOW_MINUTES = 20
RECENT_RUNS_LIMIT = 15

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

BADGE_CATALOG: List[Dict[str, str]] = [
    {"id": "mew_miracle", "name": "Mew Miracle", "description": "Won with a PokeMaster-summoned Mew Cat on your winning Star board.", "badge_text": "★", "accent": "purple", "tier": "rare"},
    {"id": "buzzer_beater", "name": "Buzzer Beater", "description": "Clutched a win on Day 25, the very last day.", "badge_text": "25", "accent": "amber", "tier": "rare"},
    {"id": "so_close", "name": "So Close!", "description": "Lost on Day 25 with 3/4 Star Cats in the house or 4+ in your deck.", "badge_text": "3/4", "accent": "amber", "tier": "rare"},
    {"id": "jenga_master", "name": "Jenga Master", "description": "Collapsed the Cat Tower by overflowing its available slots.", "badge_text": "×", "accent": "coral", "tier": "rare"},
    {"id": "shook_too_hard", "name": "Shook Too Hard", "description": "Busted a day by shaking Maracas Cat at 2/3 Noise.", "badge_text": "♫", "accent": "coral", "tier": "rare"},
    {"id": "what_are_the_odds", "name": "What are the odds?", "description": "Drew 3 Roomba Cats as your very first 3 draws on Day 1.", "badge_text": "1/30", "accent": "coral", "tier": "rare"},
    {"id": "that_escalated_quickly", "name": "That escalated quickly", "description": "Busted a day on your very first cat drawn (e.g. a King Cat chain reaction).", "badge_text": "1st", "accent": "red", "tier": "rare"},
    {"id": "bamboozled", "name": "BAMBOOZLED", "description": "Drew 3 Roomba Cats as your very first 3 draws of a day.", "badge_text": "3×♫", "accent": "coral", "tier": "rare"},
    {"id": "star_studded", "name": "Star-Studded", "description": "Ended a winning day with 5 or more Star Cats on the tower.", "badge_text": "5★", "accent": "pop", "tier": "rare"},
    {"id": "debt_collector", "name": "Debt Collector", "description": "Paid an I.O.U. penalty (negative Cash or Pop) and still won.", "badge_text": "IOU", "accent": "amber", "tier": "rare"},
    {"id": "debt_spiral", "name": "Debt Spiral", "description": "Triggered 2 or more I.O.U. penalties during a lost run.", "badge_text": "IOU", "accent": "red", "tier": "rare"},
    {"id": "over_9000", "name": "Over 9000!", "description": "Permanently powered a single cat up to 10+ base Popularity.", "badge_text": "9K+", "accent": "pop", "tier": "rare"},
    {"id": "quantum_cursed", "name": "Quantum Cursed", "description": "Schrödinger's cat rolled its noisy Cash outcome 4+ times in one run.", "badge_text": "?", "accent": "coral", "tier": "rare"},
    {"id": "quantum_blessed", "name": "Quantum Blessed", "description": "Schrödinger's cat rolled Pop 4+ times in a run with zero noisy rolls.", "badge_text": "?", "accent": "green", "tier": "rare"},
    {"id": "identity_crisis", "name": "Identity Crisis", "description": "CopyCat or Kirby Cat copied 3+ different cat types in a single run.", "badge_text": "×3", "accent": "purple", "tier": "rare"},
    {"id": "overcaffeinated", "name": "Overcaffeinated", "description": "Barista Cat refreshed 3+ already-used abilities in a single activation.", "badge_text": "×3", "accent": "amber", "tier": "rare"},
    {"id": "paparazzi", "name": "Paparazzi", "description": "Used Photographer Cat's camera 5+ times in one run.", "badge_text": "PIC", "accent": "purple", "tier": "rare"},
    {"id": "hangriest_cat", "name": "Hangriest Cat", "description": "Booted over 25 cats with Hangry Cat in one run.", "badge_text": ">25", "accent": "coral", "tier": "rare"},
    {"id": "spawn_camper", "name": "Spawn Camper", "description": "Turned all 10 starter cats into Vampire Spawn in one run.", "badge_text": "10/10", "accent": "purple", "tier": "rare"},
    {"id": "know_when_to_hold_em", "name": "Know When to Hold 'Em", "description": "Made a single cat reach $30 or more Cash with Gambler Cat.", "badge_text": "$30+", "accent": "green", "tier": "rare"},
    {"id": "know_when_to_fold_em", "name": "Know When to Fold 'Em", "description": "Permanently deleted 2 or more cats from your deck with Gambler Cat.", "badge_text": "×2", "accent": "red", "tier": "rare"},
    {"id": "nine_lives", "name": "Nine Lives", "description": "Survived 9 or more risky 2/3 Noise draws in a row.", "badge_text": "9×", "accent": "green", "tier": "rare"},
    {"id": "risk_taker", "name": "Risk Taker", "description": "Survived 4 to 8 risky 2/3 Noise draws in a row.", "badge_text": "4×", "accent": "amber", "tier": "rare"},
    {"id": "bustin_feel_good", "name": "Bustin' Makes Me Feel Good", "description": "Won a run despite failing 4 or more days to busts or crashes.", "badge_text": "×4", "accent": "coral", "tier": "rare"},
    {"id": "no_buttons", "name": "No Buttons Needed", "description": "Won an entire run without clicking any active cat ability.", "badge_text": "0", "accent": "green", "tier": "rare"},
    {"id": "scaredy_cat", "name": "Scaredy Cat", "description": "Never admitted a cat at 2/3 Noise while noisy cats remained outside.", "badge_text": "0×", "accent": "amber", "tier": "rare"},
    {"id": "speedrunner", "name": "Speedrunner", "description": "Won a scenario in 20 days or fewer.", "badge_text": "20d", "accent": "pop", "tier": "rare"},
    {"id": "bouncer", "name": "Bouncer", "description": "Booted or door-kicked Roomba Cat 5+ times in one run.", "badge_text": "×5", "accent": "coral", "tier": "rare"},
    {"id": "cat_hoarder", "name": "Cat Hoarder", "description": "Finished a run with 25 or more cats in your deck.", "badge_text": "25", "accent": "purple", "tier": "rare"},
    {"id": "skyscraper", "name": "Skyscraper", "description": "Upgraded your Cat Tower to 20 or more slots.", "badge_text": "20", "accent": "amber", "tier": "rare"},
    {"id": "bust_magnet", "name": "Bust Magnet", "description": "Failed 6 or more days during a lost run.", "badge_text": "×6", "accent": "red", "tier": "rare"},
    {"id": "fastest_in_west", "name": "Fastest Cat in the West", "description": "Won a scenario in 15 days or fewer.", "badge_text": "15d", "accent": "pop", "tier": "challenge"},
    {"id": "untouchable", "name": "Untouchable", "description": "Won an entire run with 0 noise busts and 0 tower crashes.", "badge_text": "✓", "accent": "green", "tier": "challenge"},
    {"id": "ultimate_meowist", "name": "Ultimate Meowist Challenge", "description": "Won with a Cat Tower of 8 slots or fewer and a deck of 14 or fewer cats.", "badge_text": "8/14", "accent": "pop", "tier": "challenge"},
    {"id": "tiny_house", "name": "Tiny House", "description": "Won with a Cat Tower of 8 slots or fewer.", "badge_text": "8", "accent": "amber", "tier": "challenge"},
    {"id": "minimalist", "name": "Minimalist", "description": "Won with a lean deck of 14 or fewer cats.", "badge_text": "14", "accent": "green", "tier": "challenge"},
    {"id": "random_win_1", "name": "Wild Card", "description": "Beat a Random Scenario.", "badge_text": "1×", "accent": "pop", "tier": "challenge"},
    {"id": "random_streak_5", "name": "Chaos Tamer", "description": "Win 5 consecutive Random Scenarios in a row.", "badge_text": "5×", "accent": "pop", "tier": "challenge"},
    {"id": "random_streak_10", "name": "Master of Chaos", "description": "Win 10 consecutive Random Scenarios in a row.", "badge_text": "10×", "accent": "pop", "tier": "challenge"},
]
BADGE_BY_ID: Dict[str, Dict[str, str]] = {b["id"]: b for b in BADGE_CATALOG}
BADGE_ORDER: Dict[str, int] = {b["id"]: idx for idx, b in enumerate(BADGE_CATALOG)}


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


def _compute_player_progress_snapshot(
    db: Session,
) -> Tuple[
    datetime,
    List[Dict[str, Any]],
    List[Dict[str, Any]],
    Dict[str, Any],
    Dict[int, Dict[str, Any]],
    Dict[int, uuid.UUID],
]:
    """Compute ranked public progress rows + per-rank rich profile details."""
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

    entries: List[Tuple[Dict[str, Any], Dict[str, Any], uuid.UUID]] = []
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

        won_cats_counter: Counter[str] = Counter()
        badges_counter: Counter[str] = Counter()
        random_wins = 0
        random_losses = 0
        random_current_streak = 0
        random_best_streak = 0
        total_wins = 0
        total_losses = 0
        total_pop_earned = 0
        total_cash_earned = 0
        best_pop_day = 0
        best_cash_day = 0
        total_play_time_seconds = 0
        fastest_overall_win: Optional[Dict[str, Any]] = None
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

            total_pop_earned += max(0, int(r.total_popularity or 0))
            total_cash_earned += max(0, int(r.total_cash or 0))
            if int(r.best_pop_day or 0) > best_pop_day:
                best_pop_day = int(r.best_pop_day or 0)
            if int(r.best_cash_day or 0) > best_cash_day:
                best_cash_day = int(r.best_cash_day or 0)
            total_play_time_seconds += max(0, int(r.time_seconds or 0))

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
                    days_val = int(r.days_played)
                    if st["fastest_clear"] is None or days_val < st["fastest_clear"]:
                        st["fastest_clear"] = days_val
                    if fastest_overall_win is None or days_val < fastest_overall_win["days"]:
                        sc_label = SCENARIO_NAMES.get(sid, f"Scenario {sid}")
                        if sid == CUSTOM_SCENARIO_ID and r.scenario_code:
                            sc_label = f"Custom ({r.scenario_code})"
                        fastest_overall_win = {
                            "days": days_val,
                            "scenario_id": sid,
                            "scenario_name": sc_label,
                        }
                    if days_val <= STAR_MASTERY_MAX_DAYS:
                        st["fast_streak"] += 1
                        if st["fast_streak"] > st["best_fast_streak"]:
                            st["best_fast_streak"] = st["fast_streak"]
                    else:
                        st["fast_streak"] = 0
                else:
                    st["fast_streak"] = 0
                for cname in {str(c).strip() for c in (r.final_deck or []) if str(c).strip()}:
                    won_cats_counter[cname] += 1
            elif r.status == "lost":
                total_losses += 1
                st["losses"] += 1
                st["current_streak"] = 0
                st["fast_streak"] = 0

            if r.status in ("won", "lost"):
                for bid in {str(b).strip().lower() for b in (r.badges_earned or []) if str(b).strip()}:
                    badges_counter[bid] += 1

            if r.is_random:
                if r.status == "won":
                    random_wins += 1
                    random_current_streak += 1
                    if random_current_streak > random_best_streak:
                        random_best_streak = random_current_streak
                elif r.status == "lost":
                    random_losses += 1
                    random_current_streak = 0
                elif r.status in ("restarted", "abandoned"):
                    random_current_streak = 0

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
        wall_color = sanitize_wall_color(player.wall_color or "")
        wall_color_name = wall_color_label(wall_color)

        completed_runs = total_wins + total_losses
        win_rate = round(100.0 * total_wins / completed_runs, 1) if completed_runs > 0 else None

        total_runs_all += len(p_runs)
        total_wins_all += total_wins
        total_mastered_all += scenarios_mastered
        if scenarios_cleared == len(PRESET_SCENARIO_IDS):
            fully_cleared_players += 1
        if scenarios_mastered == len(PRESET_SCENARIO_IDS):
            fully_mastered_players += 1

        row = {
            "display_name": display_name,
            "is_named": is_named,
            "cat_name": cat_name,
            "wall_color": wall_color,
            "wall_color_name": wall_color_name,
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
            "cats_won_count": len(won_cats_counter),
            "badges_seen_count": len(badges_counter),
            "custom_runs": custom_st["attempts"],
            "custom_wins": custom_st["wins"],
            "custom_fastest_clear": custom_st["fastest_clear"],
            "last_played_at": last_played_at.isoformat() if last_played_at else None,
            "preset_progress": preset_progress,
            "_sort_ts": last_played_at.timestamp() if last_played_at else 0.0,
        }

        won_cats_list = [
            {"name": cname, "wins": int(cnt)}
            for cname, cnt in sorted(won_cats_counter.items(), key=lambda kv: (-kv[1], kv[0].lower()))
        ]

        badges_list: List[Dict[str, Any]] = []
        for bid, cnt in sorted(
            badges_counter.items(),
            key=lambda kv: (-kv[1], BADGE_ORDER.get(kv[0], 999), kv[0]),
        ):
            meta = BADGE_BY_ID.get(bid)
            if meta is not None:
                badges_list.append({**meta, "count": int(cnt)})
            else:
                badges_list.append(
                    {
                        "id": bid,
                        "name": bid.replace("_", " ").title(),
                        "description": "",
                        "badge_text": "★",
                        "accent": "amber",
                        "tier": "rare",
                        "count": int(cnt),
                    }
                )

        sorted_recent = sorted(
            p_runs,
            key=lambda r: (
                (_ensure_aware(r.completed_at) or _ensure_aware(r.last_activity_at) or _ensure_aware(r.started_at) or datetime.min.replace(tzinfo=timezone.utc)).timestamp(),
            ),
            reverse=True,
        )[:RECENT_RUNS_LIMIT]

        recent_runs_list: List[Dict[str, Any]] = []
        for r in sorted_recent:
            sid = int(r.scenario_id)
            sc_label = SCENARIO_NAMES.get(sid, f"Scenario {sid}")
            if sid == CUSTOM_SCENARIO_ID and r.scenario_code:
                sc_label = f"Custom ({r.scenario_code})"
            ts_rec = _ensure_aware(r.completed_at) or _ensure_aware(r.last_activity_at) or _ensure_aware(r.started_at)
            share_key = r.share_id or str(r.id)
            recent_runs_list.append(
                {
                    "run_id": str(r.id),
                    "share_id": r.share_id or "",
                    "run_url": f"/runs/{share_key}",
                    "scenario_id": sid,
                    "scenario_name": sc_label,
                    "scenario_code": r.scenario_code or "",
                    "status": r.status,
                    "days_played": int(r.days_played or 0),
                    "days_failed": int(r.days_failed or 0),
                    "final_tower_size": int(r.final_tower_size or 0),
                    "deck_size": len(r.final_deck or []),
                    "total_popularity": int(r.total_popularity or 0),
                    "total_cash": int(r.total_cash or 0),
                    "time_seconds": int(r.time_seconds or 0),
                    "badges_earned": [str(b).strip().lower() for b in (r.badges_earned or []) if str(b).strip()],
                    "played_at": ts_rec.isoformat() if ts_rec else None,
                }
            )

        extra_details = {
            "won_cats": won_cats_list,
            "badges_earned": badges_list,
            "badges_total_count": int(sum(badges_counter.values())),
            "challenges_seen_count": sum(1 for b in badges_list if b.get("tier") == "challenge"),
            "challenges_total_count": sum(int(b.get("count", 0)) for b in badges_list if b.get("tier") == "challenge"),
            "badges_only_seen_count": sum(1 for b in badges_list if b.get("tier") != "challenge"),
            "badges_only_total_count": sum(int(b.get("count", 0)) for b in badges_list if b.get("tier") != "challenge"),
            "random_wins": random_wins,
            "random_losses": random_losses,
            "random_current_streak": random_current_streak,
            "random_best_streak": random_best_streak,
            "total_popularity_earned": total_pop_earned,
            "total_cash_earned": total_cash_earned,
            "best_pop_day": best_pop_day,
            "best_cash_day": best_cash_day,
            "total_play_time_seconds": total_play_time_seconds,
            "fastest_overall_win": fastest_overall_win,
            "recent_runs": recent_runs_list,
        }
        entries.append((row, extra_details, player.id))

    entries.sort(
        key=lambda trio: (
            trio[0]["scenarios_mastered"],
            trio[0]["scenarios_cleared"],
            trio[0]["wins"],
            trio[0]["total_runs"],
            trio[0]["_sort_ts"],
        ),
        reverse=True,
    )

    player_rows: List[Dict[str, Any]] = []
    details_by_rank: Dict[int, Dict[str, Any]] = {}
    player_ids_by_rank: Dict[int, uuid.UUID] = {}
    for rank_idx, (row, extra, pid) in enumerate(entries, start=1):
        row["rank"] = rank_idx
        row.pop("_sort_ts", None)
        player_rows.append(row)
        details_by_rank[rank_idx] = extra
        player_ids_by_rank[rank_idx] = pid

    summary = {
        "total_players": len(player_rows),
        "named_players": sum(1 for p in player_rows if p["is_named"]),
        "total_runs": total_runs_all,
        "total_wins": total_wins_all,
        "total_mastered_clears": total_mastered_all,
        "fully_cleared_players": fully_cleared_players,
        "fully_mastered_players": fully_mastered_players,
    }
    return now, catalog, player_rows, summary, details_by_rank, player_ids_by_rank


def _find_player_by_name(
    player_rows: List[Dict[str, Any]], player_name: str
) -> Optional[Dict[str, Any]]:
    target = player_name.strip().lower()
    if not target:
        return None
    for row in player_rows:
        if row["is_named"] and row["display_name"].strip().lower() == target:
            return row
    return None


@router.get("/stats", response_class=HTMLResponse)
def public_stats_page() -> HTMLResponse:
    html = (TEMPLATES_DIR / "stats.html").read_text(encoding="utf-8")
    return HTMLResponse(
        content=html,
        headers={"Cache-Control": "no-cache"},
    )


@router.get("/stats/", include_in_schema=False)
def public_stats_page_trailing_slash() -> RedirectResponse:
    return RedirectResponse(url="/stats", status_code=status.HTTP_307_TEMPORARY_REDIRECT)


@router.get("/stats/{player_name}", response_class=HTMLResponse)
def public_player_detail_page(player_name: str, db: Session = Depends(get_db)) -> HTMLResponse:
    clean_name = player_name.strip()
    _, _, player_rows, _, _, _ = _compute_player_progress_snapshot(db)
    matched = _find_player_by_name(player_rows, clean_name)

    display_title = matched["display_name"] if matched else (clean_name or "Player")
    safe_title = html_lib.escape(display_title)
    safe_json_name = json.dumps(matched["display_name"] if matched else clean_name).replace("</", "<\\/")

    template = (TEMPLATES_DIR / "player_stats.html").read_text(encoding="utf-8")
    rendered = template.replace("__PLAYER_TITLE__", safe_title).replace("__PLAYER_NAME_JSON__", safe_json_name)
    return HTMLResponse(
        content=rendered,
        status_code=status.HTTP_200_OK if matched else status.HTTP_404_NOT_FOUND,
        headers={"Cache-Control": "no-cache"},
    )


@router.get(
    "/v1/stats/players",
    dependencies=[Depends(rate_limit("public_player_stats", max_requests=120, window_seconds=60))],
)
def public_player_progress(db: Session = Depends(get_db)) -> Dict[str, Any]:
    now, catalog, player_rows, summary, _, _ = _compute_player_progress_snapshot(db)
    return {
        "generated_at": now.isoformat(),
        "star_mastery_max_days": STAR_MASTERY_MAX_DAYS,
        "scenarios": catalog,
        "summary": summary,
        "players": player_rows,
    }


@router.get(
    "/v1/stats/players/{player_name}",
    dependencies=[Depends(rate_limit("public_player_detail", max_requests=120, window_seconds=60))],
)
def public_single_player_stats(player_name: str, db: Session = Depends(get_db)) -> Dict[str, Any]:
    now, catalog, player_rows, summary, details_by_rank, player_ids_by_rank = _compute_player_progress_snapshot(db)
    matched = _find_player_by_name(player_rows, player_name)
    if matched is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Player not found.",
        )

    extra = details_by_rank.get(matched["rank"], {})
    pid = player_ids_by_rank.get(matched["rank"])
    cat_stats = compute_player_cat_stats(db, pid) if pid is not None else None
    total_challenges_catalog = sum(1 for b in BADGE_CATALOG if b.get("tier") == "challenge")
    total_badges_only_catalog = len(BADGE_CATALOG) - total_challenges_catalog
    return {
        "generated_at": now.isoformat(),
        "star_mastery_max_days": STAR_MASTERY_MAX_DAYS,
        "total_players": summary["total_players"],
        "total_badges_catalog": len(BADGE_CATALOG),
        "total_challenges_catalog": total_challenges_catalog,
        "total_badges_only_catalog": total_badges_only_catalog,
        "badge_catalog": BADGE_CATALOG,
        "scenarios": catalog,
        "cat_stats": cat_stats,
        "player": {
            **matched,
            **extra,
        },
    }
