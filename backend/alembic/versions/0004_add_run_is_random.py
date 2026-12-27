"""Track whether a run was started as a Random Scenario for consecutive win streak challenges.

Revision ID: 0004_add_run_is_random
Revises: 0003_add_run_badges_earned
Create Date: 2026-12-27
"""
from __future__ import annotations

from alembic import op
import sqlalchemy as sa

revision = "0004_add_run_is_random"
down_revision = "0003_add_run_badges_earned"
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.add_column(
        "runs",
        sa.Column(
            "is_random",
            sa.Boolean(),
            nullable=False,
            server_default=sa.text("false"),
        ),
    )


def downgrade() -> None:
    op.drop_column("runs", "is_random")
