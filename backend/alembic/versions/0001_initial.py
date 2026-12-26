"""Initial CatGame analytics and leaderboard schema.

Revision ID: 0001_initial
Revises:
Create Date: 2026-12-25
"""
from __future__ import annotations

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision = "0001_initial"
down_revision = None
branch_labels = None
depends_on = None


def _json_type():
    return sa.JSON().with_variant(postgresql.JSONB(astext_type=sa.Text()), "postgresql")


def upgrade() -> None:
    op.create_table(
        "players",
        sa.Column("id", sa.Uuid(), primary_key=True, nullable=False),
        sa.Column("display_name", sa.String(length=64), nullable=False, server_default=""),
        sa.Column("cat_name", sa.String(length=64), nullable=False, server_default=""),
        sa.Column("recovery_code_hash", sa.String(length=64), nullable=False),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
    )
    op.create_index("ix_players_recovery_code_hash", "players", ["recovery_code_hash"], unique=True)

    op.create_table(
        "player_tokens",
        sa.Column("token_hash", sa.String(length=64), primary_key=True, nullable=False),
        sa.Column("player_id", sa.Uuid(), sa.ForeignKey("players.id", ondelete="CASCADE"), nullable=False),
        sa.Column("platform", sa.String(length=32), nullable=False, server_default="unknown"),
        sa.Column("created_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.Column("last_seen_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
    )
    op.create_index("ix_player_tokens_player_id", "player_tokens", ["player_id"])

    op.create_table(
        "runs",
        sa.Column("id", sa.Uuid(), primary_key=True, nullable=False),
        sa.Column("player_id", sa.Uuid(), sa.ForeignKey("players.id"), nullable=False),
        sa.Column("scenario_id", sa.SmallInteger(), nullable=False),
        sa.Column("scenario_code", sa.String(length=32), nullable=False, server_default=""),
        sa.Column("leaderboard_key", sa.String(length=64), nullable=False),
        sa.Column("shop_cats", _json_type(), nullable=False),
        sa.Column("status", sa.String(length=24), nullable=False, server_default="in_progress"),
        sa.Column("days_played", sa.SmallInteger(), nullable=False, server_default="0"),
        sa.Column("days_left", sa.SmallInteger(), nullable=True),
        sa.Column("days_failed", sa.SmallInteger(), nullable=False, server_default="0"),
        sa.Column("final_tower_size", sa.SmallInteger(), nullable=False, server_default="5"),
        sa.Column("final_deck", _json_type(), nullable=False),
        sa.Column("total_popularity", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("total_cash", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("best_pop_day", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("best_cash_day", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("time_seconds", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("platform", sa.String(length=32), nullable=False, server_default="unknown"),
        sa.Column("hidden", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("started_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
        sa.Column("completed_at", sa.DateTime(timezone=True), nullable=True),
        sa.Column("last_activity_at", sa.DateTime(timezone=True), nullable=False, server_default=sa.func.now()),
    )
    op.create_index("ix_runs_player_id", "runs", ["player_id"])
    op.create_index("ix_runs_leaderboard_key", "runs", ["leaderboard_key"])
    op.create_index("ix_runs_scenario_status_started", "runs", ["scenario_id", "status", "started_at"])
    op.create_index("ix_runs_player_started", "runs", ["player_id", "started_at"])
    op.create_index(
        "ix_runs_leaderboard_won",
        "runs",
        ["leaderboard_key", "days_left", "time_seconds", "completed_at"],
        postgresql_where=sa.text("status = 'won' AND hidden = false"),
    )

    op.create_table(
        "run_days",
        sa.Column("run_id", sa.Uuid(), sa.ForeignKey("runs.id", ondelete="CASCADE"), primary_key=True, nullable=False),
        sa.Column("day_num", sa.SmallInteger(), primary_key=True, nullable=False),
        sa.Column("starting_pop", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("starting_cash", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("starting_tower_size", sa.SmallInteger(), nullable=False, server_default="5"),
        sa.Column("starting_deck_size", sa.SmallInteger(), nullable=False, server_default="0"),
        sa.Column("pop_earned", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("cash_earned", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("busted", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("bust_reason", sa.String(length=24), nullable=False, server_default=""),
        sa.Column("won", sa.Boolean(), nullable=False, server_default=sa.text("false")),
        sa.Column("stars_in_house", sa.SmallInteger(), nullable=False, server_default="0"),
        sa.Column("cats_admitted", sa.SmallInteger(), nullable=False, server_default="0"),
        sa.Column("final_noise", sa.SmallInteger(), nullable=False, server_default="0"),
        sa.Column("iou_type", sa.String(length=16), nullable=False, server_default=""),
        sa.Column("iou_penalty", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("cats_bought", _json_type(), nullable=False),
        sa.Column("tower_upgrades", sa.SmallInteger(), nullable=False, server_default="0"),
        sa.Column("duration_ms", sa.Integer(), nullable=False, server_default="0"),
    )

    op.create_table(
        "run_events",
        sa.Column("run_id", sa.Uuid(), sa.ForeignKey("runs.id", ondelete="CASCADE"), primary_key=True, nullable=False),
        sa.Column("seq", sa.Integer(), primary_key=True, nullable=False),
        sa.Column("day_num", sa.SmallInteger(), nullable=False),
        sa.Column("phase", sa.String(length=16), nullable=False),
        sa.Column("action_type", sa.String(length=32), nullable=False),
        sa.Column("elapsed_ms", sa.Integer(), nullable=False, server_default="0"),
        sa.Column("payload", _json_type(), nullable=False),
    )
    op.create_index("ix_run_events_action_type", "run_events", ["action_type"])


def downgrade() -> None:
    op.drop_index("ix_run_events_action_type", table_name="run_events")
    op.drop_table("run_events")
    op.drop_table("run_days")
    op.drop_index("ix_runs_leaderboard_won", table_name="runs")
    op.drop_index("ix_runs_player_started", table_name="runs")
    op.drop_index("ix_runs_scenario_status_started", table_name="runs")
    op.drop_index("ix_runs_leaderboard_key", table_name="runs")
    op.drop_index("ix_runs_player_id", table_name="runs")
    op.drop_table("runs")
    op.drop_index("ix_player_tokens_player_id", table_name="player_tokens")
    op.drop_table("player_tokens")
    op.drop_index("ix_players_recovery_code_hash", table_name="players")
    op.drop_table("players")
