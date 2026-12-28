"""Add unique share_id and rich summary_data JSON to runs for shareable run pages.

Revision ID: 0006_add_run_share_id_and_summary
Revises: 0005_add_player_wall_color
Create Date: 2026-12-28
"""
from __future__ import annotations

from alembic import op
import sqlalchemy as sa
from sqlalchemy.dialects import postgresql

revision = "0006_add_run_share_id_and_summary"
down_revision = "0005_add_player_wall_color"
branch_labels = None
depends_on = None


def _json_type():
    return sa.JSON().with_variant(postgresql.JSONB(astext_type=sa.Text()), "postgresql")


def upgrade() -> None:
    op.add_column(
        "runs",
        sa.Column(
            "share_id",
            sa.String(length=16),
            nullable=True,
        ),
    )
    op.create_index("ix_runs_share_id", "runs", ["share_id"], unique=True)
    op.add_column(
        "runs",
        sa.Column(
            "summary_data",
            _json_type(),
            nullable=False,
            server_default=sa.text("'{}'"),
        ),
    )


def downgrade() -> None:
    op.drop_column("runs", "summary_data")
    op.drop_index("ix_runs_share_id", table_name="runs")
    op.drop_column("runs", "share_id")
