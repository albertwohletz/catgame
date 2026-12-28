from __future__ import annotations

import json
import secrets
import uuid
from typing import List, Tuple

from fastapi import APIRouter, Depends, HTTPException, Request, status
from pydantic import ValidationError
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.auth import get_current_player, rate_limit, resolve_player_by_token
from app.db import get_db
from app.models import Player, Run, RunDay, RunEvent, utcnow
from app.schemas import (
    CUSTOM_SCENARIO_ID,
    MAX_DAYS,
    STARS_TO_WIN,
    RunBeaconRequest,
    RunDayIn,
    RunEventIn,
    RunFinishRequest,
    RunFinishResponse,
    RunFlushRequest,
    RunFlushResponse,
    RunStartRequest,
    RunStartResponse,
    canonicalize_scenario_code,
    make_leaderboard_key,
)

router = APIRouter(prefix="/v1/runs", tags=["runs"])

FINAL_STATUSES = {"won", "lost", "restarted", "abandoned"}
SHARE_ID_ALPHABET = "abcdefghjkmnpqrstuvwxyz23456789"
SHARE_ID_LENGTH = 8


def generate_unique_share_id(db: Session) -> str:
    for _ in range(12):
        cand = "".join(secrets.choice(SHARE_ID_ALPHABET) for _ in range(SHARE_ID_LENGTH))
        exists = db.scalar(select(Run.id).where(Run.share_id == cand).limit(1))
        if exists is None:
            return cand
    return secrets.token_hex(6)


def _sanitize_summary_data(raw: dict) -> dict:
    if not isinstance(raw, dict):
        return {}
    # Guard against oversized payloads (keep under ~32 KB)
    encoded = json.dumps(raw, ensure_ascii=False)
    if len(encoded.encode("utf-8")) > 32768:
        return {}
    return raw


def _upsert_days_and_events(
    db: Session,
    run: Run,
    days: List[RunDayIn],
    events: List[RunEventIn],
) -> Tuple[int, int]:
    days_upserted = 0
    max_day_seen = run.days_played

    for d in days:
        existing_day = db.get(RunDay, (run.id, d.day_num))
        if existing_day is None:
            existing_day = RunDay(run_id=run.id, day_num=d.day_num)
            db.add(existing_day)
        existing_day.starting_pop = d.starting_pop
        existing_day.starting_cash = d.starting_cash
        existing_day.starting_tower_size = d.starting_tower_size
        existing_day.starting_deck_size = d.starting_deck_size
        existing_day.pop_earned = d.pop_earned
        existing_day.cash_earned = d.cash_earned
        existing_day.busted = d.busted
        existing_day.bust_reason = d.bust_reason
        existing_day.won = d.won
        existing_day.stars_in_house = d.stars_in_house
        existing_day.cats_admitted = d.cats_admitted
        existing_day.final_noise = d.final_noise
        existing_day.iou_type = d.iou_type
        existing_day.iou_penalty = d.iou_penalty
        existing_day.cats_bought = d.cats_bought
        existing_day.tower_upgrades = d.tower_upgrades
        existing_day.duration_ms = d.duration_ms
        days_upserted += 1
        if d.day_num > max_day_seen:
            max_day_seen = d.day_num

    events_inserted = 0
    if events:
        incoming_seqs = [ev.seq for ev in events]
        existing_seqs = set(
            db.scalars(
                select(RunEvent.seq).where(
                    RunEvent.run_id == run.id,
                    RunEvent.seq.in_(incoming_seqs),
                )
            ).all()
        )
        seen_in_batch = set(existing_seqs)
        for ev in events:
            if ev.seq in seen_in_batch:
                continue
            seen_in_batch.add(ev.seq)
            db.add(
                RunEvent(
                    run_id=run.id,
                    seq=ev.seq,
                    day_num=ev.day_num,
                    phase=ev.phase,
                    action_type=ev.action_type,
                    elapsed_ms=ev.elapsed_ms,
                    payload=ev.payload,
                )
            )
            events_inserted += 1
            if ev.day_num > max_day_seen:
                max_day_seen = ev.day_num

    run.days_played = max(run.days_played, max_day_seen)
    run.last_activity_at = utcnow()
    return events_inserted, days_upserted


def _get_owned_run(db: Session, run_id: uuid.UUID, player: Player) -> Run:
    run = db.get(Run, run_id)
    if run is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Run not found.")
    if run.player_id != player.id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Run belongs to another player.")
    return run


@router.post(
    "",
    response_model=RunStartResponse,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(rate_limit("start_run", max_requests=60, window_seconds=60))],
)
def start_run(
    req: RunStartRequest,
    player: Player = Depends(get_current_player),
    db: Session = Depends(get_db),
) -> RunStartResponse:
    canonical_code = canonicalize_scenario_code(req.scenario_code) if req.scenario_code else ""
    if req.scenario_id == CUSTOM_SCENARIO_ID and not canonical_code:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Custom scenarios require a valid scenario_code.",
        )

    leaderboard_key = make_leaderboard_key(req.scenario_id, canonical_code)
    share_id = generate_unique_share_id(db)
    run = Run(
        share_id=share_id,
        player_id=player.id,
        scenario_id=req.scenario_id,
        scenario_code=canonical_code,
        is_random=bool(req.is_random) and req.scenario_id == CUSTOM_SCENARIO_ID,
        leaderboard_key=leaderboard_key,
        shop_cats=req.shop_cats,
        status="in_progress",
        platform=req.platform,
    )
    db.add(run)
    db.commit()

    return RunStartResponse(
        run_id=run.id,
        share_id=run.share_id or "",
        leaderboard_key=run.leaderboard_key,
        scenario_code=run.scenario_code,
    )


@router.post(
    "/{run_id}/flush",
    response_model=RunFlushResponse,
    dependencies=[Depends(rate_limit("flush_run", max_requests=180, window_seconds=60))],
)
def flush_run(
    run_id: uuid.UUID,
    req: RunFlushRequest,
    player: Player = Depends(get_current_player),
    db: Session = Depends(get_db),
) -> RunFlushResponse:
    run = _get_owned_run(db, run_id, player)
    events_inserted, days_upserted = _upsert_days_and_events(db, run, req.days, req.events)
    db.commit()
    return RunFlushResponse(
        run_id=run.id,
        events_inserted=events_inserted,
        days_upserted=days_upserted,
    )


@router.post(
    "/{run_id}/finish",
    response_model=RunFinishResponse,
    dependencies=[Depends(rate_limit("finish_run", max_requests=60, window_seconds=60))],
)
def finish_run(
    run_id: uuid.UUID,
    req: RunFinishRequest,
    player: Player = Depends(get_current_player),
    db: Session = Depends(get_db),
) -> RunFinishResponse:
    run = _get_owned_run(db, run_id, player)
    events_inserted, days_upserted = _upsert_days_and_events(db, run, req.days, req.events)

    if not run.share_id:
        run.share_id = generate_unique_share_id(db)

    # Prevent overwriting an already-finalized win/loss with a stray retry or abandon
    if run.status in ("won", "lost"):
        if not run.summary_data and req.summary_data:
            run.summary_data = _sanitize_summary_data(req.summary_data)
        db.commit()
        return RunFinishResponse(
            run_id=run.id,
            share_id=run.share_id or "",
            status=run.status,
            days_left=run.days_left,
            leaderboard_key=run.leaderboard_key,
            events_inserted=events_inserted,
            days_upserted=days_upserted,
        )

    if req.status == "won":
        if req.days_played < 1 or req.days_played > MAX_DAYS:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Winning run days_played must be between 1 and {MAX_DAYS}.",
            )
        winning_day = db.get(RunDay, (run.id, req.days_played))
        has_enough_stars = req.winning_stars >= STARS_TO_WIN or (
            winning_day is not None and winning_day.won and winning_day.stars_in_house >= STARS_TO_WIN
        )
        if not has_enough_stars:
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=f"Winning run requires at least {STARS_TO_WIN} stars in house.",
            )
        run.days_left = MAX_DAYS - req.days_played
    else:
        run.days_left = None

    run.status = req.status
    run.days_played = req.days_played
    run.days_failed = req.days_failed
    run.final_tower_size = req.final_tower_size
    run.final_deck = req.final_deck
    run.badges_earned = req.badges_earned
    if req.summary_data:
        run.summary_data = _sanitize_summary_data(req.summary_data)
    run.total_popularity = req.total_popularity
    run.total_cash = req.total_cash
    run.best_pop_day = req.best_pop_day
    run.best_cash_day = req.best_cash_day
    run.time_seconds = req.time_seconds
    run.completed_at = utcnow()
    run.last_activity_at = run.completed_at

    db.commit()
    return RunFinishResponse(
        run_id=run.id,
        share_id=run.share_id or "",
        status=run.status,
        days_left=run.days_left,
        leaderboard_key=run.leaderboard_key,
        events_inserted=events_inserted,
        days_upserted=days_upserted,
    )


@router.post(
    "/{run_id}/beacon",
    response_model=RunFlushResponse,
    dependencies=[Depends(rate_limit("beacon_run", max_requests=120, window_seconds=60))],
)
async def beacon_run(
    run_id: uuid.UUID,
    request: Request,
    db: Session = Depends(get_db),
) -> RunFlushResponse:
    """Accepts navigator.sendBeacon POST payloads (text/plain or application/json)."""
    raw_body = await request.body()
    if len(raw_body) > 512 * 1024:
        raise HTTPException(status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE, detail="Beacon payload too large.")
    try:
        parsed_json = json.loads(raw_body.decode("utf-8"))
        req = RunBeaconRequest.model_validate(parsed_json)
    except (UnicodeDecodeError, json.JSONDecodeError, ValidationError) as exc:
        raise HTTPException(status_code=status.HTTP_422_UNPROCESSABLE_ENTITY, detail=f"Invalid beacon payload: {exc}")

    resolved = resolve_player_by_token(db, req.token, touch=True)
    if resolved is None:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid player token.")
    player, _ = resolved

    run = _get_owned_run(db, run_id, player)
    events_inserted, days_upserted = _upsert_days_and_events(db, run, req.days, req.events)
    db.commit()
    return RunFlushResponse(
        run_id=run.id,
        events_inserted=events_inserted,
        days_upserted=days_upserted,
    )
