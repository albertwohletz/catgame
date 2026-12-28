"""Store player's chosen house wall color on players table.

Revision ID: 0005_add_player_wall_color
Revises: 0004_add_run_is_random
Create Date: 2026-12-28
"""
from __future__ import annotations

from alembic import op
import sqlalchemy as sa

revision = "0005_add_player_wall_color"
down_revision = "0004_add_run_is_random"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "players",
        sa.Column(
            "wall_color",
            sa.String(length=16),
            nullable=False,
            server_default=sa.text("''"),
        ),
    )


def downgrade() -> None:
    op.drop_column("players", "wall_color")
