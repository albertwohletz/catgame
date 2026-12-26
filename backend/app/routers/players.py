from __future__ import annotations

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
    PlayerProfileResponse,
    PlayerUpdateRequest,
    RecoverRequest,
    RecoverResponse,
    RegisterRequest,
    RegisterResponse,
)

router = APIRouter(prefix="/v1/players", tags=["players"])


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
    )


@router.get("/me", response_model=PlayerProfileResponse)
def get_me(player: Player = Depends(get_current_player), db: Session = Depends(get_db)) -> PlayerProfileResponse:
    db.commit()
    return PlayerProfileResponse(
        player_id=player.id,
        display_name=player.display_name,
        cat_name=player.cat_name,
    )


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
    player.updated_at = utcnow()
    db.commit()
    return PlayerProfileResponse(
        player_id=player.id,
        display_name=player.display_name,
        cat_name=player.cat_name,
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
        merged_runs=merged_runs,
    )
