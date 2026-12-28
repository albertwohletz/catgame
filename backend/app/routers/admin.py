from __future__ import annotations

import statistics
import uuid
from collections import Counter, defaultdict
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

from fastapi import APIRouter, Depends, HTTPException, Query, status
from fastapi.responses import HTMLResponse
from pydantic import BaseModel
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.auth import require_admin
from app.config import get_settings
from app.db import get_db
from app.models import Player, PlayerToken, Run, RunDay, RunEvent, utcnow
from app.schemas import (
    CUSTOM_SCENARIO_ID,
    PRESET_SCENARIO_IDS,
    SCENARIO_NAMES,
    canonicalize_scenario_code,
    sanitize_wall_color,
    wall_color_label,
)

router = APIRouter(prefix="/admin", tags=["admin"], dependencies=[Depends(require_admin)])

TEMPLATES_DIR = Path(__file__).resolve().parent.parent / "templates"


def _ensure_aware(dt: Optional[datetime]) -> Optional[datetime]:
    if dt is None:
        return None
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt


def _effective_status(run: Run, stale_cutoff: datetime) -> str:
    if run.status == "in_progress":
        last = _ensure_aware(run.last_activity_at) or _ensure_aware(run.started_at)
        if last is not None and last < stale_cutoff:
            return "tab_abandoned"
    return run.status


def _normalize_scenario_code(scenario_code: Optional[str]) -> Optional[str]:
    if not scenario_code or not scenario_code.strip():
        return None
    canonical = canonicalize_scenario_code(scenario_code)
    return canonical or scenario_code.strip().upper()


def _apply_scenario_filter(stmt: Any, scenario_id: Optional[int], scenario_code: Optional[str]) -> Any:
    norm_code = _normalize_scenario_code(scenario_code)
    if norm_code is not None:
        return stmt.where(Run.scenario_id == CUSTOM_SCENARIO_ID, Run.scenario_code == norm_code)
    if scenario_id is not None:
        return stmt.where(Run.scenario_id == scenario_id)
    return stmt


def _norm_cat_key(name: str) -> str:
    return " ".join(str(name).strip().replace("_", " ").lower().split())


def _display_cat_name(raw: str, known_by_norm: Dict[str, str]) -> str:
    cleaned = str(raw).strip()
    if not cleaned:
        return ""
    norm = _norm_cat_key(cleaned)
    if norm in known_by_norm:
        return known_by_norm[norm]
    if "_" in cleaned and cleaned == cleaned.lower():
        return cleaned.replace("_", " ").title()
    return cleaned


class HideRunRequest(BaseModel):
    hidden: Optional[bool] = None


@router.get("", response_class=HTMLResponse)
def admin_dashboard() -> HTMLResponse:
    html_path = TEMPLATES_DIR / "dashboard.html"
    return HTMLResponse(content=html_path.read_text(encoding="utf-8"))


@router.get("/api/overview")
def admin_overview(
    days_window: int = Query(default=30, ge=1, le=365),
    scenario_id: Optional[int] = Query(default=None),
    scenario_code: Optional[str] = Query(default=None),
    db: Session = Depends(get_db),
) -> Dict[str, Any]:
    now = utcnow()
    stale_cutoff = now - timedelta(hours=get_settings().abandoned_after_hours)
    window_start = now - timedelta(days=days_window)
    day_ago = now - timedelta(days=1)
    week_ago = now - timedelta(days=7)

    norm_code = _normalize_scenario_code(scenario_code)
    eff_scenario_id = CUSTOM_SCENARIO_ID if norm_code is not None else scenario_id
    is_filtered = eff_scenario_id is not None or norm_code is not None

    runs_stmt = _apply_scenario_filter(select(Run).where(Run.hidden.is_(False)), scenario_id, scenario_code)
    runs = db.scalars(runs_stmt).all()
    run_ids = [r.id for r in runs]

    if is_filtered:
        player_ids = {r.player_id for r in runs}
        total_players = len(player_ids)
        if player_ids:
            named_players = int(
                db.scalar(
                    select(func.count(Player.id)).where(
                        Player.id.in_(list(player_ids)),
                        Player.display_name != "",
                    )
                )
                or 0
            )
        else:
            named_players = 0
        if run_ids:
            total_events = int(
                db.scalar(select(func.count()).select_from(RunEvent).where(RunEvent.run_id.in_(run_ids))) or 0
            )
        else:
            total_events = 0
    else:
        total_players = int(db.scalar(select(func.count(Player.id))) or 0)
        named_players = int(db.scalar(select(func.count(Player.id)).where(Player.display_name != "")) or 0)
        total_events = int(db.scalar(select(func.count()).select_from(RunEvent)) or 0)

    status_counts: Counter = Counter()
    dau_players = set()
    wau_players = set()
    players_won = set()
    win_days: List[int] = []
    won_towers: List[int] = []
    lost_towers: List[int] = []
    daily_series: Dict[str, Dict[str, int]] = defaultdict(lambda: {"started": 0, "won": 0, "lost": 0, "other": 0})

    for r in runs:
        eff = _effective_status(r, stale_cutoff)
        status_counts[eff] += 1
        if eff == "won":
            players_won.add(r.player_id)
            if r.days_played > 0:
                win_days.append(r.days_played)
            won_towers.append(r.final_tower_size)
        elif eff == "lost":
            lost_towers.append(r.final_tower_size)

        started = _ensure_aware(r.started_at)
        if started is not None:
            if started >= day_ago:
                dau_players.add(r.player_id)
            if started >= week_ago:
                wau_players.add(r.player_id)
            if started >= window_start:
                day_key = started.strftime("%Y-%m-%d")
                daily_series[day_key]["started"] += 1
                if eff == "won":
                    daily_series[day_key]["won"] += 1
                elif eff == "lost":
                    daily_series[day_key]["lost"] += 1
                else:
                    daily_series[day_key]["other"] += 1

    won = status_counts["won"]
    lost = status_counts["lost"]
    completed = won + lost
    total_runs = len(runs)

    series = [{"date": k, **daily_series[k]} for k in sorted(daily_series.keys())]

    if norm_code is not None:
        scenario_label = f"Custom ({norm_code})"
    elif eff_scenario_id is not None:
        scenario_label = SCENARIO_NAMES.get(eff_scenario_id, f"Scenario {eff_scenario_id}")
    else:
        scenario_label = "All Scenarios"

    return {
        "scenario_id": eff_scenario_id,
        "scenario_code": norm_code,
        "scenario_name": scenario_label,
        "total_players": total_players,
        "named_players": named_players,
        "players_won": len(players_won),
        "dau": len(dau_players),
        "wau": len(wau_players),
        "total_runs": total_runs,
        "total_events": total_events,
        "status_counts": dict(status_counts),
        "completed_win_rate": round(won * 100.0 / completed, 1) if completed > 0 else None,
        "overall_win_rate": round(won * 100.0 / total_runs, 1) if total_runs > 0 else None,
        "avg_clear_day": round(statistics.mean(win_days), 2) if win_days else None,
        "median_clear_day": round(statistics.median(win_days), 1) if win_days else None,
        "avg_tower_size_won": round(statistics.mean(won_towers), 1) if won_towers else None,
        "avg_tower_size_lost": round(statistics.mean(lost_towers), 1) if lost_towers else None,
        "daily_series": series,
    }


@router.get("/api/scenarios")
def admin_scenarios(db: Session = Depends(get_db)) -> Dict[str, Any]:
    stale_cutoff = utcnow() - timedelta(hours=get_settings().abandoned_after_hours)
    runs = db.scalars(select(Run).where(Run.hidden.is_(False))).all()
    run_ids = [r.id for r in runs]

    day_agg_by_run: Dict[uuid.UUID, Dict[str, int]] = defaultdict(lambda: {"busts": 0, "ious": 0})
    if run_ids:
        all_days = db.scalars(select(RunDay).where(RunDay.run_id.in_(run_ids))).all()
        for d in all_days:
            if d.busted:
                day_agg_by_run[d.run_id]["busts"] += 1
            if d.iou_type:
                day_agg_by_run[d.run_id]["ious"] += 1

    grouped: Dict[int, List[Run]] = defaultdict(list)
    custom_grouped: Dict[str, List[Run]] = defaultdict(list)
    for r in runs:
        grouped[r.scenario_id].append(r)
        if r.scenario_id == CUSTOM_SCENARIO_ID and r.scenario_code:
            custom_grouped[r.scenario_code].append(r)

    def _summarize(bucket: List[Run]) -> Dict[str, Any]:
        counts = Counter(_effective_status(r, stale_cutoff) for r in bucket)
        wins = [r for r in bucket if r.status == "won"]
        losses = [r for r in bucket if r.status == "lost"]
        completed = len(wins) + len(losses)
        win_days = [r.days_played for r in wins if r.days_played > 0]
        busts = [day_agg_by_run[r.id]["busts"] for r in bucket]
        ious = [day_agg_by_run[r.id]["ious"] for r in bucket]
        unique_players = len({r.player_id for r in bucket})
        players_won = len({r.player_id for r in wins})
        return {
            "unique_players": unique_players,
            "players_won": players_won,
            "total_runs": len(bucket),
            "won": len(wins),
            "lost": len(losses),
            "restarted": counts["restarted"],
            "abandoned": counts["abandoned"] + counts["tab_abandoned"],
            "in_progress": counts["in_progress"],
            "completed_win_rate": round(len(wins) * 100.0 / completed, 1) if completed > 0 else None,
            "started_win_rate": round(len(wins) * 100.0 / len(bucket), 1) if bucket else None,
            "avg_clear_day": round(statistics.mean(win_days), 2) if win_days else None,
            "median_clear_day": round(statistics.median(win_days), 1) if win_days else None,
            "fastest_clear_day": min(win_days) if win_days else None,
            "avg_busts_per_run": round(statistics.mean(busts), 2) if busts else 0.0,
            "avg_ious_per_run": round(statistics.mean(ious), 2) if ious else 0.0,
        }

    ordered_ids = PRESET_SCENARIO_IDS + [CUSTOM_SCENARIO_ID]
    preset_rows = []
    for sid in ordered_ids:
        preset_rows.append(
            {
                "scenario_id": sid,
                "scenario_name": SCENARIO_NAMES.get(sid, f"Scenario {sid}"),
                **_summarize(grouped.get(sid, [])),
            }
        )

    top_custom = []
    for code, bucket in sorted(custom_grouped.items(), key=lambda kv: len(kv[1]), reverse=True)[:25]:
        top_custom.append(
            {
                "scenario_code": code,
                "shop_cats": bucket[0].shop_cats if bucket else [],
                **_summarize(bucket),
            }
        )

    return {"scenarios": preset_rows, "top_custom_codes": top_custom}


def _compute_balance_signal(
    offered_in_runs: int,
    all_runs_bought_in: int,
    all_runs_copies: int,
    all_runs_buy_rate: Optional[float],
    completed_bought_in: int,
    completed_buy_rate: Optional[float],
    wr_delta: Optional[float],
    undo_count: int,
) -> str:
    if offered_in_runs >= 2 and all_runs_bought_in == 0:
        return "Unbought"
    if offered_in_runs >= 5 and all_runs_buy_rate is not None and all_runs_buy_rate < 15.0:
        return "Low Pick"
    if completed_bought_in >= 3 and wr_delta is not None:
        if wr_delta >= 12.0 and completed_buy_rate is not None and completed_buy_rate >= 50.0:
            return "Strong / Auto-pick"
        if wr_delta >= 15.0:
            return "Overperforming"
        if wr_delta <= -15.0:
            return "Trap / Weak"
    if undo_count >= 3 and all_runs_copies > 0 and (undo_count / all_runs_copies) >= 0.35:
        return "High Undo"
    return ""


@router.get("/api/cats")
def admin_cats(
    scenario_id: Optional[int] = Query(default=None),
    scenario_code: Optional[str] = Query(default=None),
    db: Session = Depends(get_db),
) -> Dict[str, Any]:
    norm_code = _normalize_scenario_code(scenario_code)
    eff_scenario_id = CUSTOM_SCENARIO_ID if norm_code is not None else scenario_id

    stmt = _apply_scenario_filter(select(Run).where(Run.hidden.is_(False)), scenario_id, scenario_code)
    all_runs = db.scalars(stmt).all()
    if not all_runs:
        return {
            "scenario_id": eff_scenario_id,
            "scenario_code": norm_code,
            "baseline_win_rate": None,
            "total_runs": 0,
            "completed_runs": 0,
            "approach": {
                "total_runs": 0,
                "completed_runs": 0,
                "wins": 0,
                "avg_tower_upgrades_d1_5_won": None,
                "avg_tower_upgrades_d1_5_lost": None,
                "avg_final_tower_won": None,
                "avg_final_tower_lost": None,
                "avg_cats_bought_d1_3_won": None,
                "avg_cats_bought_d1_3_lost": None,
                "top_openers": [],
            },
            "cats": [],
        }

    run_by_id = {r.id: r for r in all_runs}
    all_run_ids = list(run_by_id.keys())
    completed_runs = [r for r in all_runs if r.status in ("won", "lost")]
    completed_ids = {r.id for r in completed_runs}
    total_runs = len(all_runs)
    total_completed = len(completed_runs)
    total_wins = sum(1 for r in completed_runs if r.status == "won")
    baseline_wr = round(total_wins * 100.0 / total_completed, 1) if total_completed > 0 else None

    days = db.scalars(select(RunDay).where(RunDay.run_id.in_(all_run_ids))).all()
    undo_events = db.scalars(
        select(RunEvent).where(
            RunEvent.run_id.in_(all_run_ids),
            RunEvent.action_type == "undo_purchase",
        )
    ).all()

    # Build canonical display names from observed purchases, decks, and undos
    known_by_norm: Dict[str, str] = {}
    for d in days:
        for cname in d.cats_bought or []:
            cleaned = str(cname).strip()
            if cleaned:
                known_by_norm.setdefault(_norm_cat_key(cleaned), cleaned)
    for r in all_runs:
        for cname in r.final_deck or []:
            cleaned = str(cname).strip()
            if cleaned:
                known_by_norm.setdefault(_norm_cat_key(cleaned), cleaned)
    for ev in undo_events:
        if ev.payload.get("undone_type") == "cat":
            lbl = str(ev.payload.get("label", "")).strip()
            if lbl:
                known_by_norm.setdefault(_norm_cat_key(lbl), lbl)

    cat_offered_runs: Dict[str, set] = defaultdict(set)
    for r in all_runs:
        for raw_cat in r.shop_cats or []:
            cname = _display_cat_name(raw_cat, known_by_norm)
            if cname:
                cat_offered_runs[cname].add(r.id)

    # Completed-run metrics (for WR impact) + all-run metrics (for shop pick rate & opening strategy)
    cat_completed_runs_bought: Dict[str, set] = defaultdict(set)
    cat_runs_won: Dict[str, set] = defaultdict(set)
    cat_completed_copies: Counter = Counter()

    cat_all_runs_bought: Dict[str, set] = defaultdict(set)
    cat_all_copies: Counter = Counter()
    cat_first_buy_days: Dict[str, Dict[uuid.UUID, int]] = defaultdict(dict)
    cat_early_runs_all: Dict[str, set] = defaultdict(set)
    cat_early_runs_completed: Dict[str, set] = defaultdict(set)
    cat_early_runs_won: Dict[str, set] = defaultdict(set)
    cat_undos: Counter = Counter()
    cat_in_winning_deck: Counter = Counter()

    run_d1_5_tower: Counter = Counter()
    run_d1_3_cats: Counter = Counter()

    for d in days:
        run = run_by_id[d.run_id]
        is_completed = d.run_id in completed_ids
        if d.day_num <= 5:
            run_d1_5_tower[d.run_id] += int(d.tower_upgrades or 0)
        if d.day_num <= 3:
            run_d1_3_cats[d.run_id] += len(d.cats_bought or [])

        for raw_cname in d.cats_bought or []:
            cname = _display_cat_name(raw_cname, known_by_norm)
            if not cname:
                continue
            cat_all_copies[cname] += 1
            cat_all_runs_bought[cname].add(d.run_id)
            if is_completed:
                cat_completed_copies[cname] += 1
                cat_completed_runs_bought[cname].add(d.run_id)
                if run.status == "won":
                    cat_runs_won[cname].add(d.run_id)

            prev_day = cat_first_buy_days[cname].get(d.run_id)
            if prev_day is None or d.day_num < prev_day:
                cat_first_buy_days[cname][d.run_id] = d.day_num

            if d.day_num <= 3:
                cat_early_runs_all[cname].add(d.run_id)
                if is_completed:
                    cat_early_runs_completed[cname].add(d.run_id)
                    if run.status == "won":
                        cat_early_runs_won[cname].add(d.run_id)

    for ev in undo_events:
        if ev.payload.get("undone_type") == "cat":
            lbl = _display_cat_name(str(ev.payload.get("label", "")), known_by_norm)
            if lbl:
                cat_undos[lbl] += 1

    for r in completed_runs:
        if r.status == "won":
            for raw_cname in set(r.final_deck or []):
                cname = _display_cat_name(raw_cname, known_by_norm)
                if cname:
                    cat_in_winning_deck[cname] += 1

    all_cat_names = sorted(
        set(cat_offered_runs.keys())
        | set(cat_all_runs_bought.keys())
        | set(cat_undos.keys())
    )

    rows = []
    for cname in all_cat_names:
        offered_count = len(cat_offered_runs[cname])
        all_bought_count = len(cat_all_runs_bought[cname])
        completed_bought_count = len(cat_completed_runs_bought[cname])
        won_run_count = len(cat_runs_won[cname])
        wr = round(won_run_count * 100.0 / completed_bought_count, 1) if completed_bought_count > 0 else None
        delta = round(wr - baseline_wr, 1) if (wr is not None and baseline_wr is not None) else None
        first_days = list(cat_first_buy_days[cname].values())

        completed_buy_rate = round(completed_bought_count * 100.0 / total_completed, 1) if total_completed > 0 else 0.0
        offer_denom = offered_count if offered_count > 0 else total_runs
        all_buy_rate = round(all_bought_count * 100.0 / offer_denom, 1) if offer_denom > 0 else 0.0

        early_all_count = len(cat_early_runs_all[cname])
        early_comp_count = len(cat_early_runs_completed[cname])
        early_win_count = len(cat_early_runs_won[cname])
        early_wr = round(early_win_count * 100.0 / early_comp_count, 1) if early_comp_count > 0 else None

        winning_deck_count = int(cat_in_winning_deck[cname])
        winning_deck_rate = round(winning_deck_count * 100.0 / total_wins, 1) if total_wins > 0 else None

        avg_copies_denom = completed_bought_count if completed_bought_count > 0 else all_bought_count
        copies_num = int(cat_completed_copies[cname]) if completed_bought_count > 0 else int(cat_all_copies[cname])

        signal = _compute_balance_signal(
            offered_in_runs=offered_count,
            all_runs_bought_in=all_bought_count,
            all_runs_copies=int(cat_all_copies[cname]),
            all_runs_buy_rate=all_buy_rate,
            completed_bought_in=completed_bought_count,
            completed_buy_rate=completed_buy_rate,
            wr_delta=delta,
            undo_count=int(cat_undos[cname]),
        )

        rows.append(
            {
                "cat": cname,
                "offered_in_runs": offered_count,
                "all_runs_bought_in": all_bought_count,
                "all_runs_buy_rate": all_buy_rate,
                "all_runs_copies": int(cat_all_copies[cname]),
                "runs_bought_in": completed_bought_count,
                "buy_rate": completed_buy_rate,
                "total_copies_bought": int(cat_completed_copies[cname]),
                "avg_copies_when_bought": round(copies_num / avg_copies_denom, 2) if avg_copies_denom > 0 else 0.0,
                "avg_first_buy_day": round(statistics.mean(first_days), 1) if first_days else None,
                "early_buy_runs": early_all_count,
                "early_buy_rate": round(early_all_count * 100.0 / offer_denom, 1) if offer_denom > 0 else 0.0,
                "early_win_rate": early_wr,
                "win_rate_when_bought": wr,
                "win_rate_delta": delta,
                "undo_count": int(cat_undos[cname]),
                "in_winning_decks": winning_deck_count,
                "winning_deck_rate": winning_deck_rate,
                "balance_signal": signal,
            }
        )

    rows.sort(
        key=lambda x: (x["all_runs_bought_in"], x["runs_bought_in"], x["all_runs_copies"], x["offered_in_runs"]),
        reverse=True,
    )

    won_runs = [r for r in completed_runs if r.status == "won"]
    lost_runs = [r for r in completed_runs if r.status == "lost"]

    top_openers = sorted(
        [
            {
                "cat": row["cat"],
                "early_buy_runs": row["early_buy_runs"],
                "early_buy_rate": row["early_buy_rate"],
                "early_win_rate": row["early_win_rate"],
                "win_rate_delta": (
                    round(row["early_win_rate"] - baseline_wr, 1)
                    if (row["early_win_rate"] is not None and baseline_wr is not None)
                    else None
                ),
            }
            for row in rows
            if row["early_buy_runs"] > 0
        ],
        key=lambda x: (x["early_buy_runs"], x["early_buy_rate"]),
        reverse=True,
    )[:6]

    approach = {
        "total_runs": total_runs,
        "completed_runs": total_completed,
        "wins": total_wins,
        "avg_tower_upgrades_d1_5_won": round(statistics.mean([run_d1_5_tower[r.id] for r in won_runs]), 2) if won_runs else None,
        "avg_tower_upgrades_d1_5_lost": round(statistics.mean([run_d1_5_tower[r.id] for r in lost_runs]), 2) if lost_runs else None,
        "avg_final_tower_won": round(statistics.mean([r.final_tower_size for r in won_runs]), 1) if won_runs else None,
        "avg_final_tower_lost": round(statistics.mean([r.final_tower_size for r in lost_runs]), 1) if lost_runs else None,
        "avg_cats_bought_d1_3_won": round(statistics.mean([run_d1_3_cats[r.id] for r in won_runs]), 2) if won_runs else None,
        "avg_cats_bought_d1_3_lost": round(statistics.mean([run_d1_3_cats[r.id] for r in lost_runs]), 2) if lost_runs else None,
        "top_openers": top_openers,
    }

    return {
        "scenario_id": eff_scenario_id,
        "scenario_code": norm_code,
        "baseline_win_rate": baseline_wr,
        "total_runs": total_runs,
        "completed_runs": total_completed,
        "approach": approach,
        "cats": rows,
    }


@router.get("/api/push-luck")
def admin_push_luck(
    scenario_id: Optional[int] = Query(default=None),
    scenario_code: Optional[str] = Query(default=None),
    db: Session = Depends(get_db),
) -> Dict[str, Any]:
    norm_code = _normalize_scenario_code(scenario_code)
    eff_scenario_id = CUSTOM_SCENARIO_ID if norm_code is not None else scenario_id

    stale_cutoff = utcnow() - timedelta(hours=get_settings().abandoned_after_hours)
    stmt = _apply_scenario_filter(select(Run).where(Run.hidden.is_(False)), scenario_id, scenario_code)
    runs = db.scalars(stmt).all()
    if not runs:
        return {
            "scenario_id": eff_scenario_id,
            "scenario_code": norm_code,
            "by_day": [],
            "risk_matrix": [],
            "abandon_by_day": [],
        }

    run_ids = [r.id for r in runs]
    days = db.scalars(select(RunDay).where(RunDay.run_id.in_(run_ids))).all()
    open_events = db.scalars(
        select(RunEvent).where(
            RunEvent.run_id.in_(run_ids),
            RunEvent.action_type == "open_door",
        )
    ).all()

    by_day_map: Dict[int, Dict[str, int]] = defaultdict(
        lambda: {"total": 0, "clean": 0, "bust_noise": 0, "bust_overflow": 0, "won": 0, "iou_cash": 0, "iou_pop": 0}
    )
    for d in days:
        slot = by_day_map[d.day_num]
        slot["total"] += 1
        if d.won:
            slot["won"] += 1
        elif d.busted:
            if d.bust_reason == "overflow":
                slot["bust_overflow"] += 1
            else:
                slot["bust_noise"] += 1
        else:
            slot["clean"] += 1
        if d.iou_type == "cash":
            slot["iou_cash"] += 1
        elif d.iou_type == "pop":
            slot["iou_pop"] += 1

    risk_cells: Dict[Tuple[int, int], Dict[str, int]] = defaultdict(lambda: {"draws": 0, "busts": 0})
    for ev in open_events:
        p = ev.payload or {}
        noise_before = int(p.get("noise_before", 0))
        noise_after = int(p.get("noise_after", noise_before))
        tower_size = int(p.get("tower_size", 5))
        cats_inside = int(p.get("cats_inside", 1))
        slots_before = max(0, tower_size - max(0, cats_inside - 1))
        cell = risk_cells[(noise_before, min(slots_before, 6))]
        cell["draws"] += 1
        if noise_after >= 3 or cats_inside > tower_size:
            cell["busts"] += 1

    abandon_hist: Counter = Counter()
    for r in runs:
        eff = _effective_status(r, stale_cutoff)
        if eff in ("restarted", "abandoned", "tab_abandoned"):
            abandon_hist[max(1, r.days_played)] += 1

    return {
        "scenario_id": eff_scenario_id,
        "scenario_code": norm_code,
        "by_day": [{"day": day_num, **by_day_map[day_num]} for day_num in sorted(by_day_map.keys())],
        "risk_matrix": [
            {
                "noise_before": k[0],
                "slots_before": k[1],
                "draws": v["draws"],
                "busts": v["busts"],
                "bust_rate": round(v["busts"] * 100.0 / v["draws"], 1) if v["draws"] > 0 else 0.0,
            }
            for k, v in sorted(risk_cells.items())
        ],
        "abandon_by_day": [{"day": d, "count": abandon_hist[d]} for d in sorted(abandon_hist.keys())],
    }


@router.get("/api/abilities")
def admin_abilities(
    scenario_id: Optional[int] = Query(default=None),
    scenario_code: Optional[str] = Query(default=None),
    db: Session = Depends(get_db),
) -> Dict[str, Any]:
    norm_code = _normalize_scenario_code(scenario_code)
    eff_scenario_id = CUSTOM_SCENARIO_ID if norm_code is not None else scenario_id

    stmt = _apply_scenario_filter(select(Run).where(Run.hidden.is_(False)), scenario_id, scenario_code)
    runs = db.scalars(stmt).all()
    if not runs:
        return {"scenario_id": eff_scenario_id, "scenario_code": norm_code, "abilities": []}

    run_by_id = {r.id: r for r in runs}
    events = db.scalars(
        select(RunEvent).where(
            RunEvent.run_id.in_(list(run_by_id.keys())),
            RunEvent.action_type == "use_ability",
        )
    ).all()

    uses: Counter = Counter()
    targets: Dict[Tuple[str, str], Counter] = defaultdict(Counter)
    run_sets: Dict[Tuple[str, str], set] = defaultdict(set)
    win_sets: Dict[Tuple[str, str], set] = defaultdict(set)

    for ev in events:
        p = ev.payload or {}
        src = str(p.get("source_cat", "Unknown"))
        ab = str(p.get("ability", "UNKNOWN"))
        key = (src, ab)
        uses[key] += 1
        run_sets[key].add(ev.run_id)
        if run_by_id[ev.run_id].status == "won":
            win_sets[key].add(ev.run_id)
        tgt = str(p.get("target_cat", "")).strip()
        if tgt:
            targets[key][tgt] += 1

    rows = []
    for (src, ab), count in uses.most_common(100):
        completed_runs = [rid for rid in run_sets[(src, ab)] if run_by_id[rid].status in ("won", "lost")]
        wins = len(win_sets[(src, ab)])
        rows.append(
            {
                "source_cat": src,
                "ability": ab,
                "uses": count,
                "runs_used_in": len(run_sets[(src, ab)]),
                "win_rate": round(wins * 100.0 / len(completed_runs), 1) if completed_runs else None,
                "top_targets": [{"cat": t, "count": c} for t, c in targets[(src, ab)].most_common(5)],
            }
        )
    return {"scenario_id": eff_scenario_id, "scenario_code": norm_code, "abilities": rows}


@router.get("/api/player-journeys")
def admin_player_journeys(
    scenario_id: Optional[int] = Query(default=None),
    scenario_code: Optional[str] = Query(default=None),
    outcome: Optional[str] = Query(default=None),
    include_post_win: bool = Query(default=False),
    limit: int = Query(default=50, ge=1, le=200),
    db: Session = Depends(get_db),
) -> Dict[str, Any]:
    norm_code = _normalize_scenario_code(scenario_code)
    eff_scenario_id = CUSTOM_SCENARIO_ID if norm_code is not None else scenario_id
    stale_cutoff = utcnow() - timedelta(hours=get_settings().abandoned_after_hours)

    stmt = (
        select(Run, Player.display_name, Player.cat_name)
        .join(Player, Player.id == Run.player_id)
        .where(Run.hidden.is_(False))
    )
    stmt = _apply_scenario_filter(stmt, scenario_id, scenario_code)
    stmt = stmt.order_by(Run.started_at.asc(), Run.id.asc())

    rows = db.execute(stmt).all()
    if not rows:
        return {
            "scenario_id": eff_scenario_id,
            "scenario_code": norm_code,
            "summary": {
                "total_journeys": 0,
                "won_journeys": 0,
                "player_win_conversion": None,
                "first_try_wins": 0,
                "multi_try_wins": 0,
                "not_won_journeys": 0,
                "avg_attempts_to_win": None,
                "median_attempts_to_win": None,
                "attempts_histogram": [],
                "breakthrough_cats": [],
                "dropped_cats": [],
            },
            "journeys": [],
        }

    run_ids = [r.id for r, _, _ in rows]
    days_by_run: Dict[uuid.UUID, List[RunDay]] = defaultdict(list)
    all_days = db.scalars(
        select(RunDay).where(RunDay.run_id.in_(run_ids)).order_by(RunDay.run_id, RunDay.day_num)
    ).all()
    for d in all_days:
        days_by_run[d.run_id].append(d)

    grouped: Dict[Tuple[uuid.UUID, int, str], Dict[str, Any]] = {}
    for r, display_name, cat_name in rows:
        key = (r.player_id, r.scenario_id, r.scenario_code or "")
        if key not in grouped:
            grouped[key] = {
                "player_id": r.player_id,
                "player_name": display_name or "",
                "cat_name": cat_name or "",
                "scenario_id": r.scenario_id,
                "scenario_code": r.scenario_code or "",
                "runs": [],
            }
        grouped[key]["runs"].append(r)

    def _summarize_attempt(run: Run, attempt_num: int, is_first_win: bool, is_post_win: bool) -> Dict[str, Any]:
        r_days = days_by_run.get(run.id, [])
        eff_status = _effective_status(run, stale_cutoff)
        opening_buys: List[str] = []
        cat_counts: Counter = Counter()
        cat_first_day: Dict[str, int] = {}
        day_steps: List[Dict[str, Any]] = []
        busts = 0
        noise_busts = 0
        overflow_busts = 0
        ious = 0
        tower_upgrades = 0
        early_tower_upgrades = 0
        max_stars = 0

        for d in r_days:
            bought = [str(c).strip() for c in (d.cats_bought or []) if str(c).strip()]
            up = int(d.tower_upgrades or 0)
            tower_upgrades += up
            if d.day_num <= 5:
                early_tower_upgrades += up
            if d.day_num <= 3:
                opening_buys.extend(bought)
            for cname in bought:
                cat_counts[cname] += 1
                if cname not in cat_first_day:
                    cat_first_day[cname] = d.day_num
            if d.busted:
                busts += 1
                if d.bust_reason == "overflow":
                    overflow_busts += 1
                else:
                    noise_busts += 1
            if d.iou_type:
                ious += 1
            if d.stars_in_house > max_stars:
                max_stars = d.stars_in_house
            if bought or up > 0 or d.busted or d.iou_type or d.won or d.stars_in_house >= 2:
                day_steps.append(
                    {
                        "day": d.day_num,
                        "cats": bought,
                        "tower_upgrades": up,
                        "busted": bool(d.busted),
                        "bust_reason": d.bust_reason or "",
                        "iou_type": d.iou_type or "",
                        "stars": int(d.stars_in_house or 0),
                        "won": bool(d.won),
                    }
                )

        if eff_status == "won" and max_stars < 4:
            max_stars = 4

        cats_bought_summary = [
            {"cat": cname, "count": int(cnt), "first_day": cat_first_day[cname]}
            for cname, cnt in sorted(cat_counts.items(), key=lambda kv: (cat_first_day[kv[0]], -kv[1], kv[0]))
        ]

        return {
            "attempt_num": attempt_num,
            "run_id": str(run.id),
            "status": eff_status,
            "is_first_win": is_first_win,
            "is_post_win": is_post_win,
            "days_played": run.days_played,
            "days_left": run.days_left,
            "final_tower_size": run.final_tower_size,
            "tower_upgrades": tower_upgrades,
            "early_tower_upgrades": early_tower_upgrades,
            "busts": busts,
            "noise_busts": noise_busts,
            "overflow_busts": overflow_busts,
            "ious": ious,
            "max_stars": max_stars,
            "time_seconds": run.time_seconds,
            "started_at": run.started_at.isoformat() if run.started_at else None,
            "completed_at": run.completed_at.isoformat() if run.completed_at else None,
            "opening_buys": opening_buys,
            "cats_bought": cats_bought_summary,
            "day_steps": day_steps,
            "_bought_set": set(cat_counts.keys()),
            "_opener_set": set(opening_buys),
        }

    all_journeys: List[Dict[str, Any]] = []
    attempts_to_win_list: List[int] = []
    first_try_wins = 0
    multi_try_wins = 0
    not_won_count = 0
    hist_counts = {"1": 0, "2": 0, "3": 0, "4+": 0, "not_won": 0}
    pivoted_into: Counter = Counter()
    pivoted_away: Counter = Counter()

    for _, grp in grouped.items():
        grp_runs: List[Run] = grp["runs"]
        first_win_idx = next((idx for idx, r in enumerate(grp_runs) if r.status == "won"), None)
        eventually_won = first_win_idx is not None
        attempts_to_first_win = (first_win_idx + 1) if first_win_idx is not None else None
        post_win_attempts = (len(grp_runs) - attempts_to_first_win) if attempts_to_first_win is not None else 0

        if eventually_won and attempts_to_first_win is not None:
            attempts_to_win_list.append(attempts_to_first_win)
            if attempts_to_first_win == 1:
                first_try_wins += 1
                hist_counts["1"] += 1
            else:
                multi_try_wins += 1
                if attempts_to_first_win == 2:
                    hist_counts["2"] += 1
                elif attempts_to_first_win == 3:
                    hist_counts["3"] += 1
                else:
                    hist_counts["4+"] += 1
        else:
            not_won_count += 1
            hist_counts["not_won"] += 1

        summarized_all = [
            _summarize_attempt(
                r,
                attempt_num=i + 1,
                is_first_win=(first_win_idx is not None and i == first_win_idx),
                is_post_win=(first_win_idx is not None and i > first_win_idx),
            )
            for i, r in enumerate(grp_runs)
        ]

        pivot: Optional[Dict[str, Any]] = None
        if eventually_won and first_win_idx is not None and first_win_idx > 0:
            prior = summarized_all[:first_win_idx]
            win_att = summarized_all[first_win_idx]
            prior_cats = set().union(*(a["_bought_set"] for a in prior))
            win_cats = win_att["_bought_set"]
            added = sorted(win_cats - prior_cats)
            dropped = sorted(prior_cats - win_cats)
            prior_openers = set().union(*(a["_opener_set"] for a in prior))
            new_openers = sorted(win_att["_opener_set"] - prior_openers)

            for c in added:
                pivoted_into[c] += 1
            for c in dropped:
                pivoted_away[c] += 1

            avg_prior_busts = round(statistics.mean([a["busts"] for a in prior]), 1)
            avg_prior_tower = round(statistics.mean([a["final_tower_size"] for a in prior]), 1)
            pivot = {
                "added_cats": added,
                "dropped_cats": dropped,
                "new_openers": new_openers,
                "avg_prior_busts": avg_prior_busts,
                "win_busts": win_att["busts"],
                "avg_prior_tower": avg_prior_tower,
                "win_tower": win_att["final_tower_size"],
            }

        visible_attempts = (
            summarized_all
            if (include_post_win or first_win_idx is None)
            else summarized_all[: first_win_idx + 1]
        )
        # Strip internal helper sets before serializing
        clean_attempts = [
            {k: v for k, v in att.items() if not k.startswith("_")}
            for att in visible_attempts
        ]

        win_summary = summarized_all[first_win_idx] if first_win_idx is not None else None
        best_stars = max((a["max_stars"] for a in summarized_all), default=0)
        max_days = max((a["days_played"] for a in summarized_all), default=0)
        last_run = grp_runs[-1]
        last_ts = _ensure_aware(last_run.completed_at) or _ensure_aware(last_run.started_at)

        player_id_str = str(grp["player_id"])
        all_journeys.append(
            {
                "player_id": player_id_str,
                "player_short_id": player_id_str[:6],
                "player_name": grp["player_name"] or "(Anonymous)",
                "cat_name": grp["cat_name"],
                "scenario_id": grp["scenario_id"],
                "scenario_name": SCENARIO_NAMES.get(grp["scenario_id"], f"Scenario {grp['scenario_id']}"),
                "scenario_code": grp["scenario_code"],
                "eventually_won": eventually_won,
                "attempts_to_first_win": attempts_to_first_win,
                "total_attempts": len(grp_runs),
                "post_win_attempts": post_win_attempts,
                "first_win_day": win_summary["days_played"] if win_summary else None,
                "first_win_days_left": win_summary["days_left"] if win_summary else None,
                "best_stars": best_stars,
                "max_days_reached": max_days,
                "first_started_at": grp_runs[0].started_at.isoformat() if grp_runs[0].started_at else None,
                "last_activity_at": last_ts.isoformat() if last_ts else None,
                "pivot": pivot,
                "attempts": clean_attempts,
            }
        )

    total_journeys = len(all_journeys)
    won_journeys = len(attempts_to_win_list)

    if outcome == "won":
        filtered_journeys = [j for j in all_journeys if j["eventually_won"]]
    elif outcome == "multi_try_win":
        filtered_journeys = [
            j for j in all_journeys if j["eventually_won"] and (j["attempts_to_first_win"] or 0) >= 2
        ]
    elif outcome == "not_won":
        filtered_journeys = [j for j in all_journeys if not j["eventually_won"]]
    else:
        filtered_journeys = all_journeys

    filtered_journeys.sort(key=lambda j: j["last_activity_at"] or "", reverse=True)

    return {
        "scenario_id": eff_scenario_id,
        "scenario_code": norm_code,
        "summary": {
            "total_journeys": total_journeys,
            "won_journeys": won_journeys,
            "player_win_conversion": round(won_journeys * 100.0 / total_journeys, 1) if total_journeys > 0 else None,
            "first_try_wins": first_try_wins,
            "multi_try_wins": multi_try_wins,
            "not_won_journeys": not_won_count,
            "avg_attempts_to_win": round(statistics.mean(attempts_to_win_list), 2) if attempts_to_win_list else None,
            "median_attempts_to_win": round(statistics.median(attempts_to_win_list), 1) if attempts_to_win_list else None,
            "attempts_histogram": [
                {"label": "1st try", "count": hist_counts["1"]},
                {"label": "2 tries", "count": hist_counts["2"]},
                {"label": "3 tries", "count": hist_counts["3"]},
                {"label": "4+ tries", "count": hist_counts["4+"]},
                {"label": "Not yet won", "count": hist_counts["not_won"]},
            ],
            "breakthrough_cats": [{"cat": c, "count": int(n)} for c, n in pivoted_into.most_common(8)],
            "dropped_cats": [{"cat": c, "count": int(n)} for c, n in pivoted_away.most_common(8)],
        },
        "journeys": filtered_journeys[:limit],
    }


@router.get("/api/players")
def admin_list_players(
    q: str = Query(default="", max_length=64),
    limit: int = Query(default=100, ge=1, le=500),
    db: Session = Depends(get_db),
) -> Dict[str, Any]:
    players = db.scalars(select(Player).order_by(Player.created_at.desc())).all()
    runs = db.scalars(select(Run).where(Run.hidden.is_(False))).all()
    tokens = db.scalars(select(PlayerToken)).all()

    run_stats: Dict[uuid.UUID, Dict[str, int]] = defaultdict(lambda: {"total": 0, "won": 0, "lost": 0})
    for r in runs:
        run_stats[r.player_id]["total"] += 1
        if r.status == "won":
            run_stats[r.player_id]["won"] += 1
        elif r.status == "lost":
            run_stats[r.player_id]["lost"] += 1

    device_counts: Counter = Counter()
    last_seen: Dict[uuid.UUID, datetime] = {}
    for tok in tokens:
        device_counts[tok.player_id] += 1
        seen = _ensure_aware(tok.last_seen_at)
        if seen is not None:
            prev = last_seen.get(tok.player_id)
            if prev is None or seen > prev:
                last_seen[tok.player_id] = seen

    needle = q.strip().lower()
    items = []
    wall_color_counts: Counter = Counter()
    for p in players:
        wc = sanitize_wall_color(p.wall_color or "")
        if wc:
            wall_color_counts[wc] += 1
        if needle:
            haystack = " ".join(
                [p.display_name or "", p.cat_name or "", p.recovery_code or "", wc, wall_color_label(wc), str(p.id)]
            ).lower()
            if needle not in haystack:
                continue
        st = run_stats[p.id]
        seen_dt = last_seen.get(p.id) or _ensure_aware(p.updated_at) or _ensure_aware(p.created_at)
        items.append(
            {
                "player_id": str(p.id),
                "display_name": p.display_name or "(Anonymous)",
                "cat_name": p.cat_name or "",
                "wall_color": wc,
                "wall_color_name": wall_color_label(wc),
                "recovery_code": p.recovery_code or "(not stored)",
                "total_runs": st["total"],
                "wins": st["won"],
                "losses": st["lost"],
                "linked_devices": int(device_counts[p.id]),
                "created_at": p.created_at.isoformat() if p.created_at else None,
                "last_seen_at": seen_dt.isoformat() if seen_dt else None,
            }
        )
        if len(items) >= limit:
            break

    wall_color_summary = [
        {"hex": hex_val, "name": wall_color_label(hex_val), "players": int(cnt)}
        for hex_val, cnt in sorted(wall_color_counts.items(), key=lambda kv: (-kv[1], kv[0]))
    ]
    return {
        "players": items,
        "total_matched": len(items),
        "wall_color_summary": wall_color_summary,
    }


@router.get("/api/runs")
def admin_list_runs(
    scenario_id: Optional[int] = Query(default=None),
    scenario_code: Optional[str] = Query(default=None),
    player_id: Optional[uuid.UUID] = Query(default=None),
    status_filter: Optional[str] = Query(default=None, alias="status"),
    include_hidden: bool = Query(default=False),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    db: Session = Depends(get_db),
) -> Dict[str, Any]:
    stale_cutoff = utcnow() - timedelta(hours=get_settings().abandoned_after_hours)
    stmt = select(Run, Player.display_name).join(Player, Player.id == Run.player_id)
    if not include_hidden:
        stmt = stmt.where(Run.hidden.is_(False))
    stmt = _apply_scenario_filter(stmt, scenario_id, scenario_code)
    if player_id is not None:
        stmt = stmt.where(Run.player_id == player_id)
    if status_filter:
        stmt = stmt.where(Run.status == status_filter)
    stmt = stmt.order_by(Run.started_at.desc()).offset(offset).limit(limit)

    rows = db.execute(stmt).all()
    items = []
    for r, player_name in rows:
        pid_str = str(r.player_id)
        items.append(
            {
                "run_id": str(r.id),
                "player_id": pid_str,
                "player_short_id": pid_str[:6],
                "player_name": player_name or "(Anonymous)",
                "scenario_id": r.scenario_id,
                "scenario_name": SCENARIO_NAMES.get(r.scenario_id, f"Scenario {r.scenario_id}"),
                "scenario_code": r.scenario_code,
                "leaderboard_key": r.leaderboard_key,
                "status": _effective_status(r, stale_cutoff),
                "days_played": r.days_played,
                "days_left": r.days_left,
                "days_failed": r.days_failed,
                "final_tower_size": r.final_tower_size,
                "time_seconds": r.time_seconds,
                "platform": r.platform,
                "hidden": r.hidden,
                "started_at": r.started_at.isoformat() if r.started_at else None,
                "completed_at": r.completed_at.isoformat() if r.completed_at else None,
            }
        )
    return {"runs": items, "limit": limit, "offset": offset}


@router.get("/api/runs/{run_id}")
def admin_run_detail(run_id: uuid.UUID, db: Session = Depends(get_db)) -> Dict[str, Any]:
    run = db.get(Run, run_id)
    if run is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Run not found.")
    player = db.get(Player, run.player_id)
    days = db.scalars(select(RunDay).where(RunDay.run_id == run_id).order_by(RunDay.day_num)).all()
    events = db.scalars(select(RunEvent).where(RunEvent.run_id == run_id).order_by(RunEvent.seq)).all()

    return {
        "run": {
            "run_id": str(run.id),
            "player_id": str(run.player_id),
            "player_name": player.display_name if player and player.display_name else "(Anonymous)",
            "cat_name": player.cat_name if player else "",
            "recovery_code": player.recovery_code if player and player.recovery_code else "",
            "scenario_id": run.scenario_id,
            "scenario_name": SCENARIO_NAMES.get(run.scenario_id, f"Scenario {run.scenario_id}"),
            "scenario_code": run.scenario_code,
            "leaderboard_key": run.leaderboard_key,
            "shop_cats": run.shop_cats,
            "status": run.status,
            "days_played": run.days_played,
            "days_left": run.days_left,
            "days_failed": run.days_failed,
            "final_tower_size": run.final_tower_size,
            "final_deck": run.final_deck,
            "total_popularity": run.total_popularity,
            "total_cash": run.total_cash,
            "best_pop_day": run.best_pop_day,
            "best_cash_day": run.best_cash_day,
            "time_seconds": run.time_seconds,
            "platform": run.platform,
            "hidden": run.hidden,
            "started_at": run.started_at.isoformat() if run.started_at else None,
            "completed_at": run.completed_at.isoformat() if run.completed_at else None,
        },
        "days": [
            {
                "day_num": d.day_num,
                "starting_pop": d.starting_pop,
                "starting_cash": d.starting_cash,
                "starting_tower_size": d.starting_tower_size,
                "starting_deck_size": d.starting_deck_size,
                "pop_earned": d.pop_earned,
                "cash_earned": d.cash_earned,
                "busted": d.busted,
                "bust_reason": d.bust_reason,
                "won": d.won,
                "stars_in_house": d.stars_in_house,
                "cats_admitted": d.cats_admitted,
                "final_noise": d.final_noise,
                "iou_type": d.iou_type,
                "iou_penalty": d.iou_penalty,
                "cats_bought": d.cats_bought,
                "tower_upgrades": d.tower_upgrades,
                "duration_ms": d.duration_ms,
            }
            for d in days
        ],
        "events": [
            {
                "seq": e.seq,
                "day_num": e.day_num,
                "phase": e.phase,
                "action_type": e.action_type,
                "elapsed_ms": e.elapsed_ms,
                "payload": e.payload,
            }
            for e in events
        ],
    }


@router.post("/api/runs/{run_id}/hide")
def admin_hide_run(
    run_id: uuid.UUID,
    req: HideRunRequest,
    db: Session = Depends(get_db),
) -> Dict[str, Any]:
    run = db.get(Run, run_id)
    if run is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Run not found.")
    run.hidden = (not run.hidden) if req.hidden is None else bool(req.hidden)
    db.commit()
    return {"run_id": str(run.id), "hidden": run.hidden}
