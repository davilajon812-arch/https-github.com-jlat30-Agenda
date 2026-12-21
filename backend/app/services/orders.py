"""Reglas de negocio para pedidos."""

from __future__ import annotations

from typing import Any
from uuid import UUID

from fastapi import HTTPException, status
from psycopg import Connection

from app.schemas.orders import OrderStatus

ORDER_SELECT = """
    select o.id, o.business_id, o.client_id, o.client_name, o.client_phone,
           o.title, o.notes, o.status, o.currency, o.public_token,
           coalesce((
               select sum(round(i.quantity * i.unit_price, 2))
               from public.order_items i
               where i.order_id = o.id
           ), 0)::float8 as total,
           o.created_at, o.updated_at
    from public.orders o
"""

_ALLOWED_TRANSITIONS: dict[OrderStatus, set[OrderStatus]] = {
    "pendiente": {"confirmado", "cancelado"},
    "confirmado": {"en_preparacion", "cancelado"},
    "en_preparacion": {"listo", "cancelado"},
    "listo": {"entregado", "cancelado"},
    "entregado": set(),
    "cancelado": set(),
}

# Estados en los que el pedido todavía se puede editar.
EDITABLE_STATUSES = ("pendiente", "confirmado")


def fetch_order(
    conn: Connection[Any], business_id: UUID, order_id: UUID
) -> dict[str, Any]:
    row = conn.execute(
        f"{ORDER_SELECT} where o.business_id = %s and o.id = %s",
        (str(business_id), str(order_id)),
    ).fetchone()
    if row is None:
        raise order_not_found()

    items = conn.execute(
        """
        select id, position, description, quantity::float8 as quantity,
               unit_price::float8 as unit_price,
               round(quantity * unit_price, 2)::float8 as total
        from public.order_items
        where order_id = %s
        order by position
        """,
        (str(order_id),),
    ).fetchall()
    return {**row, "items": list(items)}


def ensure_client_belongs(
    conn: Connection[Any], business_id: UUID, client_id: UUID
) -> dict[str, str]:
    client = conn.execute(
        """
        select full_name, phone
        from public.clients
        where id = %s and business_id = %s
        """,
        (str(client_id), str(business_id)),
    ).fetchone()
    if client is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Cliente no encontrado",
        )
    return client


def write_items(conn: Connection[Any], order_id: str, items: list[Any]) -> None:
    with conn.cursor() as cursor:
        cursor.executemany(
            """
            insert into public.order_items
                (order_id, position, description, quantity, unit_price)
            values (%s, %s, %s, %s, %s)
            """,
            [
                (order_id, position, item.description, item.quantity, item.unit_price)
                for position, item in enumerate(items)
            ],
        )


def order_not_found() -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="Pedido no encontrado",
    )


def ensure_transition(current: OrderStatus, target: OrderStatus) -> None:
    if target == current:
        return
    if target not in _ALLOWED_TRANSITIONS[current]:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El estado de este pedido ya no se puede cambiar",
        )
