from __future__ import annotations

import statistics
import uuid
from collections import Counter, defaultdict
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from fastapi.responses import HTMLResponse
from pydantic import BaseModel
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.auth import require_admin
from app.config import get_settings
from app.db import get_db
from app.models import Player, Run, RunDay, RunEvent, utcnow
from app.schemas import CUSTOM_SCENARIO_ID, PRESET_SCENARIO_IDS, SCENARIO_NAMES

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


class HideRunRequest(BaseModel):
    hidden: Optional[bool] = None


@router.get("", response_class=HTMLResponse)
def admin_dashboard() -> HTMLResponse:
    html_path = TEMPLATES_DIR / "dashboard.html"
    return HTMLResponse(content=html_path.read_text(encoding="utf-8"))


@router.get("/api/overview")
def admin_overview(
    days_window: int = Query(default=30, ge=1, le=365),
    db: Session = Depends(get_db),
) -> Dict[str, Any]:
    now = utcnow()
    stale_cutoff = now - timedelta(hours=get_settings().abandoned_after_hours)
    window_start = now - timedelta(days=days_window)
    day_ago = now - timedelta(days=1)
    week_ago = now - timedelta(days=7)

    total_players = int(db.scalar(select(func.count(Player.id))) or 0)
    named_players = int(db.scalar(select(func.count(Player.id)).where(Player.display_name != "")) or 0)
    total_events = int(db.scalar(select(func.count()).select_from(RunEvent)) or 0)

    runs = db.scalars(select(Run).where(Run.hidden.is_(False))).all()
    status_counts: Counter = Counter()
    dau_players = set()
    wau_players = set()
    daily_series: Dict[str, Dict[str, int]] = defaultdict(lambda: {"started": 0, "won": 0, "lost": 0, "other": 0})

    for r in runs:
        eff = _effective_status(r, stale_cutoff)
        status_counts[eff] += 1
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

    series = [
        {"date": k, **daily_series[k]}
        for k in sorted(daily_series.keys())
    ]

    return {
        "total_players": total_players,
        "named_players": named_players,
        "dau": len(dau_players),
        "wau": len(wau_players),
        "total_runs": total_runs,
        "total_events": total_events,
        "status_counts": dict(status_counts),
        "completed_win_rate": round(won * 100.0 / completed, 1) if completed > 0 else None,
        "overall_win_rate": round(won * 100.0 / total_runs, 1) if total_runs > 0 else None,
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
        return {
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


@router.get("/api/cats")
def admin_cats(
    scenario_id: Optional[int] = Query(default=None),
    db: Session = Depends(get_db),
) -> Dict[str, Any]:
    stmt = select(Run).where(Run.hidden.is_(False), Run.status.in_(["won", "lost"]))
    if scenario_id is not None:
        stmt = stmt.where(Run.scenario_id == scenario_id)
    runs = db.scalars(stmt).all()
    if not runs:
        return {"scenario_id": scenario_id, "baseline_win_rate": None, "completed_runs": 0, "cats": []}

    run_by_id = {r.id: r for r in runs}
    run_ids = list(run_by_id.keys())
    total_completed = len(runs)
    total_wins = sum(1 for r in runs if r.status == "won")
    baseline_wr = round(total_wins * 100.0 / total_completed, 1)

    days = db.scalars(select(RunDay).where(RunDay.run_id.in_(run_ids))).all()
    undo_events = db.scalars(
        select(RunEvent).where(
            RunEvent.run_id.in_(run_ids),
            RunEvent.action_type == "undo_purchase",
        )
    ).all()

    cat_runs_bought: Dict[str, set] = defaultdict(set)
    cat_runs_won: Dict[str, set] = defaultdict(set)
    cat_total_copies: Counter = Counter()
    cat_first_buy_days: Dict[str, Dict[uuid.UUID, int]] = defaultdict(dict)
    cat_undos: Counter = Counter()
    cat_in_winning_deck: Counter = Counter()

    for d in days:
        run = run_by_id[d.run_id]
        for cname in d.cats_bought or []:
            cat_total_copies[cname] += 1
            cat_runs_bought[cname].add(d.run_id)
            if run.status == "won":
                cat_runs_won[cname].add(d.run_id)
            prev_day = cat_first_buy_days[cname].get(d.run_id)
            if prev_day is None or d.day_num < prev_day:
                cat_first_buy_days[cname][d.run_id] = d.day_num

    for ev in undo_events:
        if ev.payload.get("undone_type") == "cat":
            lbl = str(ev.payload.get("label", "")).strip()
            if lbl:
                cat_undos[lbl] += 1

    for r in runs:
        if r.status == "won":
            for cname in set(r.final_deck or []):
                cat_in_winning_deck[cname] += 1

    all_cat_names = sorted(set(cat_runs_bought.keys()) | set(cat_undos.keys()))
    rows = []
    for cname in all_cat_names:
        bought_run_count = len(cat_runs_bought[cname])
        won_run_count = len(cat_runs_won[cname])
        wr = round(won_run_count * 100.0 / bought_run_count, 1) if bought_run_count > 0 else None
        delta = round(wr - baseline_wr, 1) if wr is not None else None
        first_days = list(cat_first_buy_days[cname].values())
        rows.append(
            {
                "cat": cname,
                "runs_bought_in": bought_run_count,
                "buy_rate": round(bought_run_count * 100.0 / total_completed, 1),
                "total_copies_bought": int(cat_total_copies[cname]),
                "avg_copies_when_bought": round(cat_total_copies[cname] / bought_run_count, 2) if bought_run_count > 0 else 0.0,
                "avg_first_buy_day": round(statistics.mean(first_days), 1) if first_days else None,
                "win_rate_when_bought": wr,
                "win_rate_delta": delta,
                "undo_count": int(cat_undos[cname]),
                "in_winning_decks": int(cat_in_winning_deck[cname]),
            }
        )

    rows.sort(key=lambda x: (x["runs_bought_in"], x["total_copies_bought"]), reverse=True)
    return {
        "scenario_id": scenario_id,
        "baseline_win_rate": baseline_wr,
        "completed_runs": total_completed,
        "cats": rows,
    }


@router.get("/api/push-luck")
def admin_push_luck(
    scenario_id: Optional[int] = Query(default=None),
    db: Session = Depends(get_db),
) -> Dict[str, Any]:
    stale_cutoff = utcnow() - timedelta(hours=get_settings().abandoned_after_hours)
    stmt = select(Run).where(Run.hidden.is_(False))
    if scenario_id is not None:
        stmt = stmt.where(Run.scenario_id == scenario_id)
    runs = db.scalars(stmt).all()
    if not runs:
        return {"scenario_id": scenario_id, "by_day": [], "risk_matrix": [], "abandon_by_day": []}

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

    risk_cells: Dict[tuple[int, int], Dict[str, int]] = defaultdict(lambda: {"draws": 0, "busts": 0})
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
        "scenario_id": scenario_id,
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
    db: Session = Depends(get_db),
) -> Dict[str, Any]:
    stmt = select(Run).where(Run.hidden.is_(False))
    if scenario_id is not None:
        stmt = stmt.where(Run.scenario_id == scenario_id)
    runs = db.scalars(stmt).all()
    if not runs:
        return {"scenario_id": scenario_id, "abilities": []}

    run_by_id = {r.id: r for r in runs}
    events = db.scalars(
        select(RunEvent).where(
            RunEvent.run_id.in_(list(run_by_id.keys())),
            RunEvent.action_type == "use_ability",
        )
    ).all()

    uses: Counter = Counter()
    targets: Dict[tuple[str, str], Counter] = defaultdict(Counter)
    run_sets: Dict[tuple[str, str], set] = defaultdict(set)
    win_sets: Dict[tuple[str, str], set] = defaultdict(set)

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
    return {"scenario_id": scenario_id, "abilities": rows}


@router.get("/api/runs")
def admin_list_runs(
    scenario_id: Optional[int] = Query(default=None),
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
    if scenario_id is not None:
        stmt = stmt.where(Run.scenario_id == scenario_id)
    if status_filter:
        stmt = stmt.where(Run.status == status_filter)
    stmt = stmt.order_by(Run.started_at.desc()).offset(offset).limit(limit)

    rows = db.execute(stmt).all()
    items = []
    for r, player_name in rows:
        items.append(
            {
                "run_id": str(r.id),
                "player_id": str(r.player_id),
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
