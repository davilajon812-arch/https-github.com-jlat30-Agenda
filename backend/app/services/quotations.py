"""Reglas de negocio para cotizaciones."""

from __future__ import annotations

from typing import Any
from uuid import UUID

from fastapi import HTTPException, status
from psycopg import Connection

from app.schemas.quotations import QuotationCreate, QuotationStatus

QUOTATION_SELECT = """
    select q.id, q.business_id, q.client_id, q.client_name, q.client_phone,
           q.title, q.notes, q.status, q.valid_until, q.currency,
           q.public_token,
           coalesce((
               select sum(round(i.quantity * i.unit_price, 2))
               from public.quotation_items i
               where i.quotation_id = q.id
           ), 0)::float8 as total,
           q.created_at, q.updated_at
    from public.quotations q
"""

_ALLOWED_TRANSITIONS: dict[QuotationStatus, set[QuotationStatus]] = {
    "borrador": {"enviada", "cancelada"},
    "enviada": {"aceptada", "rechazada", "cancelada"},
    "aceptada": set(),
    "rechazada": set(),
    "cancelada": set(),
}


def fetch_quotation(
    conn: Connection[Any], business_id: UUID, quotation_id: UUID
) -> dict[str, Any]:
    row = conn.execute(
        f"{QUOTATION_SELECT} where q.business_id = %s and q.id = %s",
        (str(business_id), str(quotation_id)),
    ).fetchone()
    if row is None:
        raise quotation_not_found()

    items = conn.execute(
        """
        select id, position, description, quantity::float8 as quantity,
               unit_price::float8 as unit_price,
               round(quantity * unit_price, 2)::float8 as total
        from public.quotation_items
        where quotation_id = %s
        order by position
        """,
        (str(quotation_id),),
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


def write_items(
    conn: Connection[Any], quotation_id: str, items: list[Any]
) -> None:
    with conn.cursor() as cursor:
        cursor.executemany(
            """
            insert into public.quotation_items
                (quotation_id, position, description, quantity, unit_price)
            values (%s, %s, %s, %s, %s)
            """,
            [
                (
                    quotation_id,
                    position,
                    item.description,
                    item.quantity,
                    item.unit_price,
                )
                for position, item in enumerate(items)
            ],
        )


def quotation_not_found() -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="Cotización no encontrada",
    )


def ensure_transition(current: QuotationStatus, target: QuotationStatus) -> None:
    if target == current:
        return
    if target not in _ALLOWED_TRANSITIONS[current]:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El estado de esta cotización ya no se puede cambiar",
        )
