"""Esquemas de planes de membresía y membresías de clientes."""

from __future__ import annotations

from datetime import date, datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator

MembershipStatus = Literal["activa", "cancelada"]


class MembershipPlanCreate(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    description: str | None = Field(default=None, max_length=500)
    price: float = Field(ge=0)
    duration_days: int = Field(ge=1, le=3650)
    is_active: bool = True

    @field_validator("name")
    @classmethod
    def clean_name(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("El nombre es obligatorio")
        return value


class MembershipPlanUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=120)
    description: str | None = Field(default=None, max_length=500)
    price: float | None = Field(default=None, ge=0)
    duration_days: int | None = Field(default=None, ge=1, le=3650)
    is_active: bool | None = None


class MembershipPlanRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    business_id: UUID
    name: str
    description: str | None = None
    price: float
    duration_days: int
    is_active: bool
    created_at: datetime
    updated_at: datetime


class MembershipCreate(BaseModel):
    client_id: UUID
    plan_id: UUID
    starts_on: date | None = None


class MembershipRead(BaseModel):
    id: UUID
    business_id: UUID
    client_id: UUID | None = None
    client_name: str
    client_phone: str
    plan_id: UUID | None = None
    plan_name: str
    price: float
    currency: str
    starts_on: date
    ends_on: date
    status: MembershipStatus
    active: bool
    public_token: str | None = None
    created_at: datetime
    updated_at: datetime
