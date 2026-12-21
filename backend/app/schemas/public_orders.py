"""Esquemas del enlace público de pedidos (sin cuenta)."""

from __future__ import annotations

from pydantic import BaseModel


class PublicOrderItem(BaseModel):
    description: str
    quantity: float
    unit_price: float
    total: float


class PublicOrder(BaseModel):
    """Pedido tal como lo ve el cliente final."""

    token: str
    business_name: str
    business_phone: str | None = None
    title: str
    client_name: str
    status: str
    currency: str
    notes: str | None = None
    items: list[PublicOrderItem]
    total: float
    can_cancel: bool
