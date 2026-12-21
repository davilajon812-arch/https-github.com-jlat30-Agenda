"""Esquemas del enlace público de membresías (sin cuenta)."""

from __future__ import annotations

from datetime import date

from pydantic import BaseModel


class PublicMembership(BaseModel):
    """Membresía tal como la ve el cliente final."""

    token: str
    business_name: str
    business_phone: str | None = None
    client_name: str
    plan_name: str
    status: str
    starts_on: date
    ends_on: date
    active: bool
