from __future__ import annotations

from collections import Counter
from typing import Any, Dict

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select, update
from sqlalchemy.orm import Session

from app.auth import (
    generate_device_token,
    generate_recovery_code,
    get_current_player,
    hash_secret,
    normalize_recovery_code,
    rate_limit,
    resolve_player_by_token,
)
from app.db import get_db
from app.models import Player, PlayerToken, Run, utcnow
from app.schemas import (
    MAX_SCENARIO_ID,
    PlayerProfileResponse,
    PlayerStatsResponse,
    PlayerUpdateRequest,
    RecoverRequest,
    RecoverResponse,
    RegisterRequest,
    RegisterResponse,
    ScenarioStatsOut,
)
from app.services.cat_stats import compute_player_cat_stats

router = APIRouter(prefix="/v1/players", tags=["players"])
STAR_MASTERY_MAX_DAYS = 20


def _allocate_unique_recovery_code(db: Session) -> tuple[str, str]:
    for _ in range(16):
        code = generate_recovery_code()
        code_hash = hash_secret(code)
        exists = db.scalar(select(Player.id).where(Player.recovery_code_hash == code_hash))
        if exists is None:
            return code, code_hash
    raise RuntimeError("Failed to allocate unique recovery code")


@router.post(
    "/register",
    response_model=RegisterResponse,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(rate_limit("register", max_requests=30, window_seconds=60))],
)
def register_player(req: RegisterRequest, db: Session = Depends(get_db)) -> RegisterResponse:
    recovery_code, recovery_hash = _allocate_unique_recovery_code(db)
    raw_token = generate_device_token()

    player = Player(
        display_name=req.display_name,
        cat_name=req.cat_name,
        wall_color=req.wall_color,
        recovery_code=recovery_code,
        recovery_code_hash=recovery_hash,
    )
    db.add(player)
    db.flush()

    token_row = PlayerToken(
        token_hash=hash_secret(raw_token),
        player_id=player.id,
        platform=req.platform,
    )
    db.add(token_row)
    db.commit()

    return RegisterResponse(
        player_id=player.id,
        token=raw_token,
        recovery_code=recovery_code,
        display_name=player.display_name,
        cat_name=player.cat_name,
        wall_color=player.wall_color or "",
    )


@router.get("/me", response_model=PlayerProfileResponse)
def get_me(player: Player = Depends(get_current_player), db: Session = Depends(get_db)) -> PlayerProfileResponse:
    db.commit()
    return PlayerProfileResponse(
        player_id=player.id,
        display_name=player.display_name,
        cat_name=player.cat_name,
        wall_color=player.wall_color or "",
    )


@router.get(
    "/me/stats",
    response_model=PlayerStatsResponse,
    dependencies=[Depends(rate_limit("player_stats", max_requests=120, window_seconds=60))],
)
def get_my_stats(player: Player = Depends(get_current_player), db: Session = Depends(get_db)) -> PlayerStatsResponse:
    runs = db.scalars(
        select(Run)
        .where(
            Run.player_id == player.id,
            Run.hidden.is_(False),
            Run.status.in_(["won", "lost", "restarted", "abandoned"]),
        )
        .order_by(Run.completed_at.asc(), Run.started_at.asc(), Run.id.asc())
    ).all()

    scenarios: dict[str, dict[str, int]] = {
        str(sid): {
            "wins": 0,
            "losses": 0,
            "current_streak": 0,
            "best_streak": 0,
            "fast_streak": 0,
            "best_fast_streak": 0,
            "fastest_clear": -1,
        }
        for sid in range(MAX_SCENARIO_ID + 1)
    }
    random_st: dict[str, int] = {
        "wins": 0,
        "losses": 0,
        "current_streak": 0,
        "best_streak": 0,
        "fast_streak": 0,
        "best_fast_streak": 0,
        "fastest_clear": -1,
    }
    won_cats: Counter[str] = Counter()
    earned_badges: Counter[str] = Counter()

    for r in runs:
        if r.is_random:
            if r.status == "won":
                random_st["wins"] += 1
                random_st["current_streak"] += 1
                if random_st["current_streak"] > random_st["best_streak"]:
                    random_st["best_streak"] = random_st["current_streak"]
                if r.days_played > 0 and r.days_played <= STAR_MASTERY_MAX_DAYS:
                    random_st["fast_streak"] += 1
                    if random_st["fast_streak"] > random_st["best_fast_streak"]:
                        random_st["best_fast_streak"] = random_st["fast_streak"]
                else:
                    random_st["fast_streak"] = 0
                if r.days_played > 0 and (random_st["fastest_clear"] == -1 or r.days_played < random_st["fastest_clear"]):
                    random_st["fastest_clear"] = int(r.days_played)
            elif r.status == "lost":
                random_st["losses"] += 1
                random_st["current_streak"] = 0
                random_st["fast_streak"] = 0
            elif r.status in ("restarted", "abandoned"):
                random_st["current_streak"] = 0
                random_st["fast_streak"] = 0

        if r.status not in ("won", "lost"):
            continue

        key = str(r.scenario_id)
        if key not in scenarios:
            scenarios[key] = {
                "wins": 0,
                "losses": 0,
                "current_streak": 0,
                "best_streak": 0,
                "fast_streak": 0,
                "best_fast_streak": 0,
                "fastest_clear": -1,
            }
        st = scenarios[key]
        if r.status == "won":
            st["wins"] += 1
            st["current_streak"] += 1
            if st["current_streak"] > st["best_streak"]:
                st["best_streak"] = st["current_streak"]
            if r.days_played > 0 and r.days_played <= STAR_MASTERY_MAX_DAYS:
                st["fast_streak"] += 1
                if st["fast_streak"] > st["best_fast_streak"]:
                    st["best_fast_streak"] = st["fast_streak"]
            else:
                st["fast_streak"] = 0
            if r.days_played > 0 and (st["fastest_clear"] == -1 or r.days_played < st["fastest_clear"]):
                st["fastest_clear"] = int(r.days_played)
            for cname in {str(c).strip() for c in (r.final_deck or []) if str(c).strip()}:
                won_cats[cname] += 1
        elif r.status == "lost":
            st["losses"] += 1
            st["current_streak"] = 0
            st["fast_streak"] = 0
        for bid in {str(b).strip().lower() for b in (r.badges_earned or []) if str(b).strip()}:
            earned_badges[bid] += 1

    db.commit()
    return PlayerStatsResponse(
        player_id=player.id,
        display_name=player.display_name,
        cat_name=player.cat_name,
        wall_color=player.wall_color or "",
        scenarios={k: ScenarioStatsOut(**v) for k, v in scenarios.items()},
        random_stats=ScenarioStatsOut(**random_st),
        won_cats={k: int(v) for k, v in sorted(won_cats.items())},
        earned_badges={k: int(v) for k, v in sorted(earned_badges.items())},
    )


@router.get(
    "/me/cat-stats",
    dependencies=[Depends(rate_limit("player_cat_stats", max_requests=120, window_seconds=60))],
)
def get_my_cat_stats(
    player: Player = Depends(get_current_player),
    db: Session = Depends(get_db),
) -> Dict[str, Any]:
    cat_stats = compute_player_cat_stats(db, player.id)
    db.commit()
    return cat_stats


@router.patch(
    "/me",
    response_model=PlayerProfileResponse,
    dependencies=[Depends(rate_limit("update_profile", max_requests=60, window_seconds=60))],
)
def update_me(
    req: PlayerUpdateRequest,
    player: Player = Depends(get_current_player),
    db: Session = Depends(get_db),
) -> PlayerProfileResponse:
    if req.display_name is not None:
        player.display_name = req.display_name
    if req.cat_name is not None:
        player.cat_name = req.cat_name
    if req.wall_color is not None:
        player.wall_color = req.wall_color
    player.updated_at = utcnow()
    db.commit()
    return PlayerProfileResponse(
        player_id=player.id,
        display_name=player.display_name,
        cat_name=player.cat_name,
        wall_color=player.wall_color or "",
    )


@router.post(
    "/recover",
    response_model=RecoverResponse,
    dependencies=[Depends(rate_limit("recover", max_requests=10, window_seconds=900))],
)
def recover_player(req: RecoverRequest, db: Session = Depends(get_db)) -> RecoverResponse:
    canonical = normalize_recovery_code(req.recovery_code)
    if not canonical:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid recovery code format. Expected CAT-XXXX-XXXX-XXXX.",
        )

    target_player = db.scalar(
        select(Player).where(Player.recovery_code_hash == hash_secret(canonical))
    )
    if target_player is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Recovery code not found.",
        )

    merged_runs = 0
    if req.merge_current_token:
        resolved = resolve_player_by_token(db, req.merge_current_token, touch=False)
        if resolved is not None:
            old_player, old_token = resolved
            # Safely fold anonymous runs from this browser into the recovered player
            if old_player.id != target_player.id and old_player.display_name == "":
                res = db.execute(
                    update(Run)
                    .where(Run.player_id == old_player.id)
                    .values(player_id=target_player.id)
                )
                merged_runs = int(res.rowcount or 0)
                db.delete(old_token)

    if not target_player.recovery_code:
        target_player.recovery_code = canonical

    new_token = generate_device_token()
    db.add(
        PlayerToken(
            token_hash=hash_secret(new_token),
            player_id=target_player.id,
            platform=req.platform,
        )
    )
    target_player.updated_at = utcnow()
    db.commit()

    return RecoverResponse(
        player_id=target_player.id,
        token=new_token,
        recovery_code=canonical,
        display_name=target_player.display_name,
        cat_name=target_player.cat_name,
        wall_color=target_player.wall_color or "",
        merged_runs=merged_runs,
    )
