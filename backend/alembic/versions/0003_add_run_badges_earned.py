"""Store earned end-game badge IDs on runs for career badge counts.

Revision ID: 0003_add_run_badges_earned
Revises: 0002_add_player_recovery_code
Create Date: 2026-12-27
"""
from __future__ import annotations

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision = "0003_add_run_badges_earned"
down_revision = "0002_add_player_recovery_code"
branch_labels = None
depends_on = None


def _json_type():
    return sa.JSON().with_variant(postgresql.JSONB(astext_type=sa.Text()), "postgresql")


def upgrade() -> None:
    op.add_column(
        "runs",
        sa.Column(
            "badges_earned",
            _json_type(),
            nullable=False,
            server_default=sa.text("'[]'"),
        ),
    )


def downgrade() -> None:
    op.drop_column("runs", "badges_earned")
