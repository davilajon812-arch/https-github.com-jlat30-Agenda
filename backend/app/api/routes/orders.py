"""Gestión de pedidos del negocio."""

from __future__ import annotations

from typing import Annotated, Any
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, status
from psycopg import Connection

from app.api.deps import get_current_user
from app.core.db import get_connection
from app.core.security import AuthenticatedUser
from app.schemas.orders import (
    OrderCreate,
    OrderRead,
    OrderStatus,
    OrderStatusUpdate,
    OrderSummary,
)
from app.services.access import BUSINESS_STAFF_ROLES, require_member, require_roles
from app.services.business_features import require_business_feature
from app.services.orders import (
    EDITABLE_STATUSES,
    ORDER_SELECT,
    ensure_client_belongs,
    ensure_transition,
    fetch_order,
    write_items,
)

router = APIRouter(prefix="/businesses/{business_id}/orders", tags=["orders"])

ConnectionDep = Annotated[Connection[Any], Depends(get_connection)]
CurrentUser = Annotated[AuthenticatedUser, Depends(get_current_user)]


def _require_feature(
    conn: Connection[Any], user: AuthenticatedUser, business_id: UUID
) -> None:
    require_member(conn, user.id, str(business_id))
    require_business_feature(conn, str(business_id), "orders")


@router.get("", response_model=list[OrderSummary], summary="Listar pedidos")
def list_orders(
    business_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
    order_status: Annotated[OrderStatus | None, Query(alias="status")] = None,
    limit: Annotated[int, Query(ge=1, le=200)] = 100,
) -> list[dict[str, Any]]:
    _require_feature(conn, user, business_id)
    query = f"{ORDER_SELECT} where o.business_id = %s"
    params: list[Any] = [str(business_id)]
    if order_status is not None:
        query += " and o.status = %s"
        params.append(order_status)
    query += " order by o.created_at desc limit %s"
    params.append(limit)
    return list(conn.execute(query, params).fetchall())


@router.post(
    "",
    response_model=OrderRead,
    status_code=status.HTTP_201_CREATED,
    summary="Crear pedido",
)
def create_order(
    business_id: UUID,
    payload: OrderCreate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "orders")
    client = ensure_client_belongs(conn, business_id, payload.client_id)
    business = conn.execute(
        "select currency from public.businesses where id = %s",
        (str(business_id),),
    ).fetchone()
    assert business is not None

    row = conn.execute(
        """
        insert into public.orders (
            business_id, client_id, client_name, client_phone, title, notes,
            currency, created_by
        )
        values (%s, %s, %s, %s, %s, %s, %s, %s)
        returning id
        """,
        (
            str(business_id),
            str(payload.client_id),
            client["full_name"],
            client["phone"],
            payload.title,
            payload.notes.strip() if payload.notes and payload.notes.strip() else None,
            business["currency"],
            user.id,
        ),
    ).fetchone()
    assert row is not None
    write_items(conn, str(row["id"]), payload.items)
    return fetch_order(conn, business_id, row["id"])


@router.get(
    "/{order_id}",
    response_model=OrderRead,
    summary="Detalle de pedido",
)
def get_order(
    business_id: UUID,
    order_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    _require_feature(conn, user, business_id)
    return fetch_order(conn, business_id, order_id)


@router.put(
    "/{order_id}",
    response_model=OrderRead,
    summary="Editar pedido en preparación inicial",
)
def update_order(
    business_id: UUID,
    order_id: UUID,
    payload: OrderCreate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "orders")
    current = fetch_order(conn, business_id, order_id)
    if current["status"] not in EDITABLE_STATUSES:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Solo se pueden editar pedidos pendientes o confirmados",
        )
    client = ensure_client_belongs(conn, business_id, payload.client_id)

    updated = conn.execute(
        """
        update public.orders
        set client_id = %s, client_name = %s, client_phone = %s,
            title = %s, notes = %s
        where id = %s and business_id = %s and status = any(%s)
        returning id
        """,
        (
            str(payload.client_id),
            client["full_name"],
            client["phone"],
            payload.title,
            payload.notes.strip() if payload.notes and payload.notes.strip() else None,
            str(order_id),
            str(business_id),
            list(EDITABLE_STATUSES),
        ),
    ).fetchone()
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Solo se pueden editar pedidos pendientes o confirmados",
        )
    conn.execute(
        "delete from public.order_items where order_id = %s",
        (str(order_id),),
    )
    write_items(conn, str(order_id), payload.items)
    return fetch_order(conn, business_id, order_id)


@router.patch(
    "/{order_id}/status",
    response_model=OrderRead,
    summary="Cambiar estado de pedido",
)
def update_order_status(
    business_id: UUID,
    order_id: UUID,
    payload: OrderStatusUpdate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "orders")
    current = fetch_order(conn, business_id, order_id)
    if current["status"] == payload.status:
        return current
    ensure_transition(current["status"], payload.status)

    updated = conn.execute(
        """
        update public.orders set status = %s
        where id = %s and business_id = %s and status = %s
        returning id
        """,
        (
            payload.status,
            str(order_id),
            str(business_id),
            current["status"],
        ),
    ).fetchone()
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El estado cambió; vuelve a cargar el pedido",
        )
    return fetch_order(conn, business_id, order_id)
