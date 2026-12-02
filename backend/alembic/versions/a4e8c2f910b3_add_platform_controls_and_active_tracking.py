"""add platform_controls and user active tracking

Revision ID: a4e8c2f910b3
Revises: 9b2d4f1e8c01
Create Date: 2026-12-02 11:15:00.000000
"""
from typing import Sequence, Union
from alembic import op
import sqlalchemy as sa

revision: str = "a4e8c2f910b3"
down_revision: Union[str, None] = "9b2d4f1e8c01"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)
    user_cols = {c["name"] for c in inspector.get_columns("users")}

    if "last_active_at" not in user_cols:
        op.add_column("users", sa.Column("last_active_at", sa.DateTime(timezone=True), nullable=True))
    if "last_active_endpoint" not in user_cols:
        op.add_column("users", sa.Column("last_active_endpoint", sa.String(length=160), nullable=True))

    if not inspector.has_table("platform_controls"):
        op.create_table(
            "platform_controls",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column("service_enabled", sa.Boolean(), nullable=False, server_default=sa.true()),
            sa.Column("maintenance_message", sa.String(length=300), nullable=False),
            sa.Column("updated_by_email", sa.String(length=255), nullable=True),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        )


def downgrade() -> None:
    op.drop_table("platform_controls")
    op.drop_column("users", "last_active_endpoint")
    op.drop_column("users", "last_active_at")
