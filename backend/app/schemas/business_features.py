"""Esquemas de preferencias de módulos por negocio."""

from __future__ import annotations

from typing import Literal
from uuid import UUID

from pydantic import BaseModel, ConfigDict

FeatureCode = Literal[
    "appointments",
    "orders",
    "quotations",
    "group_classes",
    "rentals",
    "memberships",
]


class BusinessFeatureRead(BaseModel):
    code: FeatureCode
    enabled: bool
    included_in_plan: bool
    recommended: bool
    core: bool
    implemented: bool


class BusinessFeaturesRead(BaseModel):
    business_id: UUID
    plan_id: str
    configured: bool
    features: list[BusinessFeatureRead]


class BusinessFeaturesUpdate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    enabled_features: list[FeatureCode]
