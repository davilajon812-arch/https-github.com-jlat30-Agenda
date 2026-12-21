"""Esquemas de clases grupales e inscripciones."""

from __future__ import annotations

from datetime import datetime
from typing import Literal
from uuid import UUID

from pydantic import BaseModel, Field, field_validator

EnrollmentStatus = Literal["inscrita", "asistio", "cancelada"]


class GroupClassCreate(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    description: str | None = Field(default=None, max_length=500)
    instructor: str | None = Field(default=None, max_length=120)
    starts_at: str = Field(description="ISO 8601 con zona horaria")
    ends_at: str = Field(description="ISO 8601 con zona horaria")
    capacity: int = Field(ge=1, le=1000)
    price: float = Field(default=0, ge=0)
    is_active: bool = True

    @field_validator("name")
    @classmethod
    def clean_name(cls, value: str) -> str:
        value = value.strip()
        if not value:
            raise ValueError("El nombre es obligatorio")
        return value


class GroupClassUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=120)
    description: str | None = Field(default=None, max_length=500)
    instructor: str | None = Field(default=None, max_length=120)
    starts_at: str | None = None
    ends_at: str | None = None
    capacity: int | None = Field(default=None, ge=1, le=1000)
    price: float | None = Field(default=None, ge=0)
    is_active: bool | None = None


class GroupClassRead(BaseModel):
    id: UUID
    business_id: UUID
    name: str
    description: str | None = None
    instructor: str | None = None
    starts_at: datetime
    ends_at: datetime
    capacity: int
    price: float
    currency: str
    is_active: bool
    enrolled_count: int
    created_at: datetime
    updated_at: datetime


class EnrollmentCreate(BaseModel):
    client_id: UUID


class EnrollmentStatusUpdate(BaseModel):
    status: EnrollmentStatus


class EnrollmentRead(BaseModel):
    id: UUID
    business_id: UUID
    class_id: UUID
    client_id: UUID | None = None
    client_name: str
    client_phone: str
    status: EnrollmentStatus
    public_token: str | None = None
    created_at: datetime
    updated_at: datetime
