"""API pública de cotizaciones: sin token, limitada por IP."""

from __future__ import annotations

from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, Request, status
from psycopg import Connection

from app.core.db import get_connection
from app.core.ratelimit import BOOKING_LIMITER, READ_LIMITER
from app.schemas.public_quotations import PublicQuotation
from app.services import public_quotations as quotations

router = APIRouter(prefix="/public/{slug}/quotations", tags=["public"])

ConnectionDep = Annotated[Connection[Any], Depends(get_connection)]


def _client_key(request: Request, slug: str) -> str:
    forwarded = request.headers.get("x-forwarded-for", "")
    ip = forwarded.split(",")[0].strip() if forwarded else ""
    if not ip and request.client is not None:
        ip = request.client.host
    return f"{ip or 'desconocida'}:{slug}"


def _throttle(limiter: Any, request: Request, slug: str) -> None:
    if not limiter.allow(_client_key(request, slug)):
        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail="Demasiados intentos. Espera un minuto y vuelve a probar.",
        )


@router.get(
    "/{token}",
    response_model=PublicQuotation,
    summary="Consultar una cotización pública",
)
def get_public_quotation(
    slug: str, token: str, request: Request, conn: ConnectionDep
) -> dict[str, Any]:
    _throttle(READ_LIMITER, request, slug)
    return quotations.fetch(conn, slug, token)


@router.post(
    "/{token}/accept",
    response_model=PublicQuotation,
    summary="Aceptar una cotización pública",
)
def accept_public_quotation(
    slug: str, token: str, request: Request, conn: ConnectionDep
) -> dict[str, Any]:
    _throttle(BOOKING_LIMITER, request, slug)
    return quotations.respond(conn, slug, token, accept=True)


@router.post(
    "/{token}/reject",
    response_model=PublicQuotation,
    summary="Rechazar una cotización pública",
)
def reject_public_quotation(
    slug: str, token: str, request: Request, conn: ConnectionDep
) -> dict[str, Any]:
    _throttle(BOOKING_LIMITER, request, slug)
    return quotations.respond(conn, slug, token, accept=False)
