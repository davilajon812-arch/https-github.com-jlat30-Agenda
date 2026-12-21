"""Esquemas del enlace público de alquileres (sin cuenta)."""

from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel


class PublicRentalBooking(BaseModel):
    """Alquiler tal como lo ve el cliente final."""

    token: str
    business_name: str
    business_phone: str | None = None
    resource_name: str
    client_name: str
    starts_at: datetime
    ends_at: datetime
    status: str
    total: float
    currency: str
    timezone: str = "UTC"
    notes: str | None = None
    can_cancel: bool
