"""API pública de membresías: sin token, limitada por IP."""

from __future__ import annotations

from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, Request, status
from psycopg import Connection

from app.core.db import get_connection
from app.core.ratelimit import READ_LIMITER
from app.schemas.public_memberships import PublicMembership
from app.services import public_memberships as memberships

router = APIRouter(prefix="/public/{slug}/memberships", tags=["public"])

ConnectionDep = Annotated[Connection[Any], Depends(get_connection)]


def _client_key(request: Request, slug: str) -> str:
    forwarded = request.headers.get("x-forwarded-for", "")
    ip = forwarded.split(",")[0].strip() if forwarded else ""
    if not ip and request.client is not None:
        ip = request.client.host
    return f"{ip or 'desconocida'}:{slug}"


@router.get(
    "/{token}",
    response_model=PublicMembership,
    summary="Consultar una membresía pública",
)
def get_public_membership(
    slug: str, token: str, request: Request, conn: ConnectionDep
) -> dict[str, Any]:
    if not READ_LIMITER.allow(_client_key(request, slug)):
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Demasiados intentos. Espera un minuto y vuelve a probar.",
        )
    return memberships.fetch(conn, slug, token)
