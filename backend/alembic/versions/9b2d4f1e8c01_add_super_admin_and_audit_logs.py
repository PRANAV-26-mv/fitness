"""add super admin role and user audit logs

Revision ID: 9b2d4f1e8c01
Revises: 340032a42662
Create Date: 2026-12-02 11:00:00.000000
"""
from typing import Sequence, Union
from alembic import op
import sqlalchemy as sa

revision: str = "9b2d4f1e8c01"
down_revision: Union[str, None] = "340032a42662"
branch_labels: Union[str, Sequence[str], None] = None
depends_on: Union[str, Sequence[str], None] = None


def upgrade() -> None:
    bind = op.get_bind()
    inspector = sa.inspect(bind)
    user_cols = {c["name"] for c in inspector.get_columns("users")}

    if "role" not in user_cols:
        op.add_column(
            "users",
            sa.Column("role", sa.String(length=32), nullable=False, server_default="user"),
        )
        op.create_index("ix_users_role", "users", ["role"], unique=False)
    if "last_login_at" not in user_cols:
        op.add_column(
            "users",
            sa.Column("last_login_at", sa.DateTime(timezone=True), nullable=True),
        )

    if not inspector.has_table("user_audit_logs"):
        op.create_table(
            "user_audit_logs",
            sa.Column("id", sa.Integer(), primary_key=True),
            sa.Column(
                "user_id",
                sa.Integer(),
                sa.ForeignKey("users.id", ondelete="SET NULL"),
                nullable=True,
            ),
            sa.Column("email_attempted", sa.String(length=255), nullable=True),
            sa.Column("event_type", sa.String(length=64), nullable=False),
            sa.Column("ip_address", sa.String(length=64), nullable=True),
            sa.Column("user_agent", sa.String(length=300), nullable=True),
            sa.Column("details", sa.JSON(), nullable=False),
            sa.Column("created_at", sa.DateTime(timezone=True), nullable=False),
            sa.Column("updated_at", sa.DateTime(timezone=True), nullable=False),
        )
        op.create_index("ix_user_audit_logs_user_id", "user_audit_logs", ["user_id"])
        op.create_index("ix_user_audit_logs_email_attempted", "user_audit_logs", ["email_attempted"])
        op.create_index("ix_user_audit_logs_event_type", "user_audit_logs", ["event_type"])


def downgrade() -> None:
    op.drop_table("user_audit_logs")
    op.drop_index("ix_users_role", table_name="users")
    op.drop_column("users", "last_login_at")
    op.drop_column("users", "role")
