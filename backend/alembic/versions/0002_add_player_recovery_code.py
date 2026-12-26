"""Store plaintext recovery_code on players for admin support lookup.

Revision ID: 0002_add_player_recovery_code
Revises: 0001_initial
Create Date: 2026-12-26
"""
from __future__ import annotations

from alembic import op
import sqlalchemy as sa

revision = "0002_add_player_recovery_code"
down_revision = "0001_initial"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "players",
        sa.Column("recovery_code", sa.String(length=32), nullable=False, server_default=""),
    )


def downgrade() -> None:
    op.drop_column("players", "recovery_code")
