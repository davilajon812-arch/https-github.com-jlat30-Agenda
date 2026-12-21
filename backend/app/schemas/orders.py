"""Esquemas de pedidos y sus conceptos."""

from __future__ import annotations

from datetime import datetime
from decimal import Decimal
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

OrderStatus = Literal[
    "pendiente",
    "confirmado",
    "en_preparacion",
    "listo",
    "entregado",
    "cancelado",
]


class OrderItemWrite(BaseModel):
    description: str = Field(min_length=1, max_length=180)
    quantity: Decimal = Field(gt=0, max_digits=10, decimal_places=3)
    unit_price: Decimal = Field(ge=0, max_digits=12, decimal_places=2)

    @field_validator("description")
    @classmethod
    def clean_description(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("La descripción es obligatoria")
        return value


class OrderCreate(BaseModel):
    client_id: UUID
    title: str = Field(min_length=1, max_length=120)
    notes: str | None = Field(default=None, max_length=2000)
    items: list[OrderItemWrite] = Field(min_length=1, max_length=50)

    @field_validator("title")
    @classmethod
    def clean_title(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("El título es obligatorio")
        return value


class OrderStatusUpdate(BaseModel):
    status: OrderStatus


class OrderItemRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    position: int
    description: str
    quantity: float
    unit_price: float
    total: float


class OrderSummary(BaseModel):
    id: UUID
    business_id: UUID
    client_id: UUID | None = None
    client_name: str
    client_phone: str
    title: str
    notes: str | None = None
    status: OrderStatus
    currency: str
    public_token: str | None = None
    total: float
    created_at: datetime
    updated_at: datetime


class OrderRead(OrderSummary):
    items: list[OrderItemRead]
