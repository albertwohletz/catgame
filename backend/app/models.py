from __future__ import annotations

import uuid
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

from sqlalchemy import (
    JSON,
    Boolean,
    DateTime,
    ForeignKey,
    Index,
    Integer,
    SmallInteger,
    String,
    Text,
    Uuid,
    text,
)
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db import Base

JSONType = JSON().with_variant(JSONB(), "postgresql")


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


class Player(Base):
    __tablename__ = "players"

    id: Mapped[uuid.UUID] = mapped_column(Uuid(as_uuid=True), primary_key=True, default=uuid.uuid4)
    display_name: Mapped[str] = mapped_column(String(64), nullable=False, default="")
    cat_name: Mapped[str] = mapped_column(String(64), nullable=False, default="")
    wall_color: Mapped[str] = mapped_column(String(16), nullable=False, default="")
    recovery_code: Mapped[str] = mapped_column(String(32), nullable=False, default="")
    recovery_code_hash: Mapped[str] = mapped_column(String(64), nullable=False, unique=True, index=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow, onupdate=utcnow)

    tokens: Mapped[List["PlayerToken"]] = relationship(
        back_populates="player", cascade="all, delete-orphan"
    )
    runs: Mapped[List["Run"]] = relationship(back_populates="player")


class PlayerToken(Base):
    __tablename__ = "player_tokens"

    token_hash: Mapped[str] = mapped_column(String(64), primary_key=True)
    player_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True), ForeignKey("players.id", ondelete="CASCADE"), nullable=False, index=True
    )
    platform: Mapped[str] = mapped_column(String(32), nullable=False, default="unknown")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    last_seen_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)

    player: Mapped["Player"] = relationship(back_populates="tokens")


class Run(Base):
    __tablename__ = "runs"

    id: Mapped[uuid.UUID] = mapped_column(Uuid(as_uuid=True), primary_key=True, default=uuid.uuid4)
    share_id: Mapped[Optional[str]] = mapped_column(String(16), nullable=True, unique=True, index=True)
    player_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True), ForeignKey("players.id"), nullable=False, index=True
    )
    scenario_id: Mapped[int] = mapped_column(SmallInteger, nullable=False)
    scenario_code: Mapped[str] = mapped_column(String(32), nullable=False, default="")
    is_random: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    leaderboard_key: Mapped[str] = mapped_column(String(64), nullable=False, index=True)
    shop_cats: Mapped[List[str]] = mapped_column(JSONType, nullable=False, default=list)
    status: Mapped[str] = mapped_column(String(24), nullable=False, default="in_progress")
    days_played: Mapped[int] = mapped_column(SmallInteger, nullable=False, default=0)
    days_left: Mapped[Optional[int]] = mapped_column(SmallInteger, nullable=True)
    days_failed: Mapped[int] = mapped_column(SmallInteger, nullable=False, default=0)
    final_tower_size: Mapped[int] = mapped_column(SmallInteger, nullable=False, default=5)
    final_deck: Mapped[List[str]] = mapped_column(JSONType, nullable=False, default=list)
    badges_earned: Mapped[List[str]] = mapped_column(JSONType, nullable=False, default=list)
    summary_data: Mapped[Dict[str, Any]] = mapped_column(JSONType, nullable=False, default=dict)
    total_popularity: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    total_cash: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    best_pop_day: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    best_cash_day: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    time_seconds: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    platform: Mapped[str] = mapped_column(String(32), nullable=False, default="unknown")
    hidden: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    started_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)
    completed_at: Mapped[Optional[datetime]] = mapped_column(DateTime(timezone=True), nullable=True)
    last_activity_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False, default=utcnow)

    player: Mapped["Player"] = relationship(back_populates="runs")
    days: Mapped[List["RunDay"]] = relationship(
        back_populates="run", cascade="all, delete-orphan", order_by="RunDay.day_num"
    )
    events: Mapped[List["RunEvent"]] = relationship(
        back_populates="run", cascade="all, delete-orphan", order_by="RunEvent.seq"
    )

    __table_args__ = (
        Index(
            "ix_runs_leaderboard_won",
            "leaderboard_key",
            "days_left",
            "time_seconds",
            "completed_at",
            postgresql_where=text("status = 'won' AND hidden = false"),
        ),
        Index("ix_runs_scenario_status_started", "scenario_id", "status", "started_at"),
        Index("ix_runs_player_started", "player_id", "started_at"),
    )


class RunDay(Base):
    __tablename__ = "run_days"

    run_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True), ForeignKey("runs.id", ondelete="CASCADE"), primary_key=True
    )
    day_num: Mapped[int] = mapped_column(SmallInteger, primary_key=True)
    starting_pop: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    starting_cash: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    starting_tower_size: Mapped[int] = mapped_column(SmallInteger, nullable=False, default=5)
    starting_deck_size: Mapped[int] = mapped_column(SmallInteger, nullable=False, default=0)
    pop_earned: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    cash_earned: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    busted: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    bust_reason: Mapped[str] = mapped_column(String(24), nullable=False, default="")
    won: Mapped[bool] = mapped_column(Boolean, nullable=False, default=False)
    stars_in_house: Mapped[int] = mapped_column(SmallInteger, nullable=False, default=0)
    cats_admitted: Mapped[int] = mapped_column(SmallInteger, nullable=False, default=0)
    final_noise: Mapped[int] = mapped_column(SmallInteger, nullable=False, default=0)
    iou_type: Mapped[str] = mapped_column(String(16), nullable=False, default="")
    iou_penalty: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    cats_bought: Mapped[List[str]] = mapped_column(JSONType, nullable=False, default=list)
    tower_upgrades: Mapped[int] = mapped_column(SmallInteger, nullable=False, default=0)
    duration_ms: Mapped[int] = mapped_column(Integer, nullable=False, default=0)

    run: Mapped["Run"] = relationship(back_populates="days")


class RunEvent(Base):
    __tablename__ = "run_events"

    run_id: Mapped[uuid.UUID] = mapped_column(
        Uuid(as_uuid=True), ForeignKey("runs.id", ondelete="CASCADE"), primary_key=True
    )
    seq: Mapped[int] = mapped_column(Integer, primary_key=True)
    day_num: Mapped[int] = mapped_column(SmallInteger, nullable=False)
    phase: Mapped[str] = mapped_column(String(16), nullable=False)
    action_type: Mapped[str] = mapped_column(String(32), nullable=False)
    elapsed_ms: Mapped[int] = mapped_column(Integer, nullable=False, default=0)
    payload: Mapped[Dict[str, Any]] = mapped_column(JSONType, nullable=False, default=dict)

    run: Mapped["Run"] = relationship(back_populates="events")

    __table_args__ = (
        Index("ix_run_events_action_type", "action_type"),
    )
