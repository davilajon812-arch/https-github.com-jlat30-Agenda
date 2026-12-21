"""Configuración de funciones disponibles para cada negocio."""

from __future__ import annotations

from typing import Annotated, Any
from uuid import UUID

from fastapi import APIRouter, Depends
from psycopg import Connection

from app.api.deps import get_current_user
from app.core.db import get_connection
from app.core.security import AuthenticatedUser
from app.schemas.business_features import (
    BusinessFeaturesRead,
    BusinessFeaturesUpdate,
)
from app.services.access import require_member, require_owner
from app.services.business_features import (
    get_business_features,
    save_business_features,
)

router = APIRouter(tags=["business features"])

ConnectionDep = Annotated[Connection[Any], Depends(get_connection)]
CurrentUser = Annotated[AuthenticatedUser, Depends(get_current_user)]


@router.get(
    "/businesses/{business_id}/features",
    response_model=BusinessFeaturesRead,
    summary="Configuración de funciones del negocio",
)
def read_business_features(
    business_id: UUID, conn: ConnectionDep, user: CurrentUser
) -> BusinessFeaturesRead:
    require_member(conn, user.id, str(business_id))
    return get_business_features(conn, str(business_id))


@router.put(
    "/businesses/{business_id}/features",
    response_model=BusinessFeaturesRead,
    summary="Guardar funciones del negocio",
)
def update_business_features(
    business_id: UUID,
    payload: BusinessFeaturesUpdate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> BusinessFeaturesRead:
    require_owner(conn, user.id, str(business_id))
    return save_business_features(
        conn, str(business_id), payload.enabled_features
    )
