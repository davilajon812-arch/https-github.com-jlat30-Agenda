"""Esquemas de recursos alquilables y reservas de alquiler."""

from __future__ import annotations

from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

RentalStatus = Literal[
    "pendiente", "confirmada", "entregada", "devuelta", "cancelada"
]


class RentalResourceCreate(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    description: str | None = Field(default=None, max_length=500)
    price: float = Field(default=0, ge=0)
    is_active: bool = True

    @field_validator("name")
    @classmethod
    def clean_name(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("El nombre es obligatorio")
        return value


class RentalResourceUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=120)
    description: str | None = Field(default=None, max_length=500)
    price: float | None = Field(default=None, ge=0)
    is_active: bool | None = None


class RentalResourceRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    business_id: UUID
    name: str
    description: str | None = None
    price: float
    is_active: bool
    created_at: datetime
    updated_at: datetime


class RentalBookingCreate(BaseModel):
    client_id: UUID
    resource_id: UUID
    starts_at: str = Field(description="ISO 8601 con zona horaria")
    ends_at: str = Field(description="ISO 8601 con zona horaria")
    total: float = Field(default=0, ge=0)
    notes: str | None = Field(default=None, max_length=2000)


class RentalBookingStatusUpdate(BaseModel):
    status: RentalStatus


class RentalBookingRead(BaseModel):
    id: UUID
    business_id: UUID
    resource_id: UUID | None = None
    resource_name: str
    client_id: UUID | None = None
    client_name: str
    client_phone: str
    starts_at: datetime
    ends_at: datetime
    status: RentalStatus
    total: float
    currency: str
    notes: str | None = None
    public_token: str | None = None
    created_at: datetime
    updated_at: datetime
