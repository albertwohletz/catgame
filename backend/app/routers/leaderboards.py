from __future__ import annotations

import uuid
from datetime import datetime, timezone
from typing import Dict, List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.auth import rate_limit
from app.db import get_db
from app.models import Player, Run
from app.schemas import (
    CUSTOM_SCENARIO_ID,
    PRESET_SCENARIO_IDS,
    LeaderboardEntry,
    LeaderboardResponse,
    StreakLeaderboardEntry,
    canonicalize_scenario_code,
    make_leaderboard_key,
)

router = APIRouter(prefix="/v1/leaderboards", tags=["leaderboards"])


def _to_epoch_ms(dt) -> int:
    if dt is None:
        return 0
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return int(dt.timestamp() * 1000)


def _query_leaderboard(db: Session, leaderboard_key: str, limit: int) -> List[LeaderboardEntry]:
    ranked_subq = (
        select(
            Run.id.label("run_id"),
            Run.player_id.label("player_id"),
            Player.display_name.label("player_name"),
            Run.days_left.label("days_left"),
            Run.days_played.label("days_played"),
            Run.time_seconds.label("time_seconds"),
            Run.completed_at.label("completed_at"),
            func.row_number()
            .over(
                partition_by=Run.player_id,
                order_by=(
                    Run.days_left.desc(),
                    Run.time_seconds.asc(),
                    Run.completed_at.asc(),
                    Run.id.asc(),
                ),
            )
            .label("rn"),
        )
        .join(Player, Player.id == Run.player_id)
        .where(
            Run.leaderboard_key == leaderboard_key,
            Run.status == "won",
            Run.hidden.is_(False),
            Run.days_left.is_not(None),
            Player.display_name != "",
        )
        .subquery()
    )

    stmt = (
        select(ranked_subq)
        .where(ranked_subq.c.rn == 1)
        .order_by(
            ranked_subq.c.days_left.desc(),
            ranked_subq.c.time_seconds.asc(),
            ranked_subq.c.completed_at.asc(),
        )
        .limit(limit)
    )

    rows = db.execute(stmt).all()
    entries: List[LeaderboardEntry] = []
    for idx, row in enumerate(rows, start=1):
        entries.append(
            LeaderboardEntry(
                rank=idx,
                run_id=row.run_id,
                player_id=row.player_id,
                player_name=row.player_name,
                days_left=int(row.days_left),
                days_played=int(row.days_played),
                time_seconds=int(row.time_seconds),
                timestamp=_to_epoch_ms(row.completed_at),
                completed_at=row.completed_at,
            )
        )
    return entries


def _query_streak_leaderboard(
    db: Session, leaderboard_key: str, limit: int
) -> List[StreakLeaderboardEntry]:
    stmt = (
        select(
            Run.player_id.label("player_id"),
            Player.display_name.label("player_name"),
            Run.status.label("status"),
            Run.completed_at.label("completed_at"),
            Run.started_at.label("started_at"),
            Run.id.label("run_id"),
        )
        .join(Player, Player.id == Run.player_id)
        .where(
            Run.leaderboard_key == leaderboard_key,
            Run.hidden.is_(False),
            Run.status.in_(["won", "lost"]),
            Player.display_name != "",
        )
        .order_by(
            Run.player_id.asc(),
            Run.completed_at.asc(),
            Run.started_at.asc(),
            Run.id.asc(),
        )
    )

    rows = db.execute(stmt).all()
    per_player: Dict[uuid.UUID, dict] = {}
    for row in rows:
        pid = row.player_id
        st = per_player.get(pid)
        if st is None:
            st = {
                "player_id": pid,
                "player_name": row.player_name,
                "wins": 0,
                "current_streak": 0,
                "best_streak": 0,
                "achieved_at": None,
            }
            per_player[pid] = st

        ts_dt: Optional[datetime] = row.completed_at or row.started_at
        if row.status == "won":
            st["wins"] += 1
            st["current_streak"] += 1
            if st["current_streak"] > st["best_streak"]:
                st["best_streak"] = st["current_streak"]
                st["achieved_at"] = ts_dt
        elif row.status == "lost":
            st["current_streak"] = 0

    ranked = [st for st in per_player.values() if st["best_streak"] > 0 and st["achieved_at"] is not None]
    ranked.sort(
        key=lambda st: (
            -st["best_streak"],
            _to_epoch_ms(st["achieved_at"]),
            str(st["player_id"]),
        )
    )

    entries: List[StreakLeaderboardEntry] = []
    for idx, st in enumerate(ranked[:limit], start=1):
        entries.append(
            StreakLeaderboardEntry(
                rank=idx,
                player_id=st["player_id"],
                player_name=st["player_name"],
                best_streak=int(st["best_streak"]),
                current_streak=int(st["current_streak"]),
                wins=int(st["wins"]),
                timestamp=_to_epoch_ms(st["achieved_at"]),
                achieved_at=st["achieved_at"],
            )
        )
    return entries


@router.get(
    "/preset/{scenario_id}",
    response_model=LeaderboardResponse,
    dependencies=[Depends(rate_limit("leaderboard", max_requests=120, window_seconds=60))],
)
def get_preset_leaderboard(
    scenario_id: int,
    limit: int = Query(default=50, ge=1, le=100),
    db: Session = Depends(get_db),
) -> LeaderboardResponse:
    if scenario_id not in PRESET_SCENARIO_IDS:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Unknown preset scenario_id: {scenario_id}",
        )
    key = make_leaderboard_key(scenario_id)
    scores = _query_leaderboard(db, key, limit)
    streaks = _query_streak_leaderboard(db, key, limit)
    return LeaderboardResponse(
        leaderboard_key=key,
        scenario_id=scenario_id,
        scenario_code="",
        scores=scores,
        streaks=streaks,
    )


@router.get(
    "/custom/{scenario_code}",
    response_model=LeaderboardResponse,
    dependencies=[Depends(rate_limit("leaderboard", max_requests=120, window_seconds=60))],
)
def get_custom_leaderboard(
    scenario_code: str,
    limit: int = Query(default=50, ge=1, le=100),
    db: Session = Depends(get_db),
) -> LeaderboardResponse:
    canonical = canonicalize_scenario_code(scenario_code)
    if not canonical:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid custom scenario code.",
        )
    key = make_leaderboard_key(CUSTOM_SCENARIO_ID, canonical)
    scores = _query_leaderboard(db, key, limit)
    streaks = _query_streak_leaderboard(db, key, limit)
    return LeaderboardResponse(
        leaderboard_key=key,
        scenario_id=CUSTOM_SCENARIO_ID,
        scenario_code=canonical,
        scores=scores,
        streaks=streaks,
    )
