"""Gestión de cotizaciones del negocio."""

from __future__ import annotations

from typing import Annotated, Any
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, status
from psycopg import Connection

from app.api.deps import get_current_user
from app.core.db import get_connection
from app.core.security import AuthenticatedUser
from app.schemas.quotations import (
    QuotationCreate,
    QuotationRead,
    QuotationStatus,
    QuotationStatusUpdate,
    QuotationSummary,
)
from app.services.access import BUSINESS_STAFF_ROLES, require_member, require_roles
from app.services.business_features import require_business_feature
from app.services.quotations import (
    QUOTATION_SELECT,
    ensure_client_belongs,
    ensure_transition,
    fetch_quotation,
    write_items,
)

router = APIRouter(
    prefix="/businesses/{business_id}/quotations", tags=["quotations"]
)

ConnectionDep = Annotated[Connection[Any], Depends(get_connection)]
CurrentUser = Annotated[AuthenticatedUser, Depends(get_current_user)]


def _require_feature(
    conn: Connection[Any], user: AuthenticatedUser, business_id: UUID
) -> None:
    require_member(conn, user.id, str(business_id))
    require_business_feature(conn, str(business_id), "quotations")


@router.get("", response_model=list[QuotationSummary], summary="Listar cotizaciones")
def list_quotations(
    business_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
    quotation_status: Annotated[
        QuotationStatus | None, Query(alias="status")
    ] = None,
    limit: Annotated[int, Query(ge=1, le=200)] = 100,
) -> list[dict[str, Any]]:
    _require_feature(conn, user, business_id)
    query = f"{QUOTATION_SELECT} where q.business_id = %s"
    params: list[Any] = [str(business_id)]
    if quotation_status is not None:
        query += " and q.status = %s"
        params.append(quotation_status)
    query += " order by q.created_at desc limit %s"
    params.append(limit)
    return list(conn.execute(query, params).fetchall())


@router.post(
    "",
    response_model=QuotationRead,
    status_code=status.HTTP_201_CREATED,
    summary="Crear cotización",
)
def create_quotation(
    business_id: UUID,
    payload: QuotationCreate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "quotations")
    client = ensure_client_belongs(conn, business_id, payload.client_id)
    business = conn.execute(
        "select currency from public.businesses where id = %s",
        (str(business_id),),
    ).fetchone()
    assert business is not None

    row = conn.execute(
        """
        insert into public.quotations (
            business_id, client_id, client_name, client_phone, title, notes,
            valid_until, currency, created_by
        )
        values (%s, %s, %s, %s, %s, %s, %s, %s, %s)
        returning id
        """,
        (
            str(business_id),
            str(payload.client_id),
            client["full_name"],
            client["phone"],
            payload.title,
            payload.notes.strip() if payload.notes and payload.notes.strip() else None,
            payload.valid_until,
            business["currency"],
            user.id,
        ),
    ).fetchone()
    assert row is not None
    write_items(conn, str(row["id"]), payload.items)
    return fetch_quotation(conn, business_id, row["id"])


@router.get(
    "/{quotation_id}",
    response_model=QuotationRead,
    summary="Detalle de cotización",
)
def get_quotation(
    business_id: UUID,
    quotation_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    _require_feature(conn, user, business_id)
    return fetch_quotation(conn, business_id, quotation_id)


@router.put(
    "/{quotation_id}",
    response_model=QuotationRead,
    summary="Editar cotización en borrador",
)
def update_quotation(
    business_id: UUID,
    quotation_id: UUID,
    payload: QuotationCreate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "quotations")
    current = fetch_quotation(conn, business_id, quotation_id)
    if current["status"] != "borrador":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Solo se pueden editar cotizaciones en borrador",
        )
    client = ensure_client_belongs(conn, business_id, payload.client_id)

    updated = conn.execute(
        """
        update public.quotations
        set client_id = %s, client_name = %s, client_phone = %s,
            title = %s, notes = %s, valid_until = %s
        where id = %s and business_id = %s and status = 'borrador'
        returning id
        """,
        (
            str(payload.client_id),
            client["full_name"],
            client["phone"],
            payload.title,
            payload.notes.strip() if payload.notes and payload.notes.strip() else None,
            payload.valid_until,
            str(quotation_id),
            str(business_id),
        ),
    ).fetchone()
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Solo se pueden editar cotizaciones en borrador",
        )
    conn.execute(
        "delete from public.quotation_items where quotation_id = %s",
        (str(quotation_id),),
    )
    write_items(conn, str(quotation_id), payload.items)
    return fetch_quotation(conn, business_id, quotation_id)


@router.patch(
    "/{quotation_id}/status",
    response_model=QuotationRead,
    summary="Cambiar estado de cotización",
)
def update_quotation_status(
    business_id: UUID,
    quotation_id: UUID,
    payload: QuotationStatusUpdate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "quotations")
    current = fetch_quotation(conn, business_id, quotation_id)
    if current["status"] == payload.status:
        return current
    ensure_transition(current["status"], payload.status)
    updated = conn.execute(
        """
        update public.quotations set status = %s
        where id = %s and business_id = %s and status = %s
        returning id
        """,
        (
            payload.status,
            str(quotation_id),
            str(business_id),
            current["status"],
        ),
    ).fetchone()
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El estado cambió; vuelve a cargar la cotización",
        )
    return fetch_quotation(conn, business_id, quotation_id)
