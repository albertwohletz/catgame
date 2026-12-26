from __future__ import annotations

import hashlib
import secrets
import threading
import time
from collections import defaultdict, deque
from typing import Deque, Dict, Optional, Tuple

from fastapi import Depends, Header, HTTPException, Request, status
from fastapi.security import HTTPBasic, HTTPBasicCredentials
from sqlalchemy.orm import Session

from app.config import get_settings
from app.db import get_db
from app.models import Player, PlayerToken, utcnow

# Crockford-style Base32 alphabet (no confusing 0/O/1/I/L characters)
RECOVERY_ALPHABET = "23456789ABCDEFGHJKMNPQRSTUVWXYZ"
basic_auth = HTTPBasic(auto_error=False)


def hash_secret(raw: str) -> str:
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()


def generate_device_token() -> str:
    return secrets.token_urlsafe(32)


def generate_recovery_code() -> str:
    groups = [
        "".join(secrets.choice(RECOVERY_ALPHABET) for _ in range(4))
        for _ in range(3)
    ]
    return "CAT-" + "-".join(groups)


def normalize_recovery_code(raw: str) -> str:
    cleaned = "".join(ch for ch in raw.strip().upper() if ch.isalnum())
    if cleaned.startswith("CAT") and len(cleaned) == 15:
        body = cleaned[3:]
    elif len(cleaned) == 12:
        body = cleaned
    else:
        return ""
    if any(ch not in RECOVERY_ALPHABET for ch in body):
        return ""
    return f"CAT-{body[0:4]}-{body[4:8]}-{body[8:12]}"


class SlidingWindowRateLimiter:
    """In-memory per-key sliding-window rate limiter (IPs are never persisted)."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._buckets: Dict[str, Deque[float]] = defaultdict(deque)

    def check(self, key: str, max_requests: int, window_seconds: int) -> None:
        if not get_settings().rate_limit_enabled:
            return
        now = time.monotonic()
        cutoff = now - window_seconds
        with self._lock:
            bucket = self._buckets[key]
            while bucket and bucket[0] <= cutoff:
                bucket.popleft()
            if len(bucket) >= max_requests:
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail="Rate limit exceeded. Please try again shortly.",
                )
            bucket.append(now)

    def reset(self) -> None:
        with self._lock:
            self._buckets.clear()


rate_limiter = SlidingWindowRateLimiter()


def get_client_ip(request: Request) -> str:
    forwarded = request.headers.get("x-forwarded-for", "")
    if forwarded:
        return forwarded.split(",")[0].strip()
    if request.client and request.client.host:
        return request.client.host
    return "unknown"


def rate_limit(bucket: str, max_requests: int, window_seconds: int):
    def _dep(request: Request) -> None:
        ip = get_client_ip(request)
        rate_limiter.check(f"{bucket}:{ip}", max_requests, window_seconds)

    return _dep


def resolve_player_by_token(
    db: Session,
    raw_token: str,
    touch: bool = True,
) -> Optional[Tuple[Player, PlayerToken]]:
    if not raw_token or len(raw_token) < 16:
        return None
    token_row = db.get(PlayerToken, hash_secret(raw_token))
    if token_row is None:
        return None
    player = db.get(Player, token_row.player_id)
    if player is None:
        return None
    if touch:
        token_row.last_seen_at = utcnow()
    return player, token_row


def get_current_player(
    x_player_token: Optional[str] = Header(default=None, alias="X-Player-Token"),
    db: Session = Depends(get_db),
) -> Player:
    if not x_player_token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing X-Player-Token header.",
        )
    resolved = resolve_player_by_token(db, x_player_token, touch=True)
    if resolved is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid player token.",
        )
    player, _ = resolved
    return player


def require_admin(
    credentials: Optional[HTTPBasicCredentials] = Depends(basic_auth),
) -> str:
    settings = get_settings()
    if credentials is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Admin authentication required.",
            headers={"WWW-Authenticate": 'Basic realm="CatGame Admin"'},
        )
    user_ok = secrets.compare_digest(credentials.username.encode("utf-8"), settings.admin_username.encode("utf-8"))
    pass_ok = secrets.compare_digest(credentials.password.encode("utf-8"), settings.admin_password.encode("utf-8"))
    if not (user_ok and pass_ok):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid admin credentials.",
            headers={"WWW-Authenticate": 'Basic realm="CatGame Admin"'},
        )
    return credentials.username
