"""Esquemas del enlace público de inscripciones a clases (sin cuenta)."""

from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel


class PublicClassEnrollment(BaseModel):
    """Inscripción a clase tal como la ve el cliente final."""

    token: str
    business_name: str
    business_phone: str | None = None
    class_name: str
    instructor: str | None = None
    client_name: str
    starts_at: datetime
    ends_at: datetime
    status: str
    timezone: str = "UTC"
    can_cancel: bool
