"""Esquemas del enlace público de cotizaciones (sin cuenta)."""

from __future__ import annotations

from datetime import date

from pydantic import BaseModel


class PublicQuotationItem(BaseModel):
    description: str
    quantity: float
    unit_price: float
    total: float


class PublicQuotation(BaseModel):
    """Cotización tal como la ve el cliente final."""

    token: str
    business_name: str
    business_phone: str | None = None
    title: str
    client_name: str
    status: str
    valid_until: date | None = None
    currency: str
    notes: str | None = None
    items: list[PublicQuotationItem]
    total: float
    expired: bool
    can_respond: bool
