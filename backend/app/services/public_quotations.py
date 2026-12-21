"""Cotizaciones públicas: el cliente consulta y responde desde un enlace.

El negocio se identifica por su slug público y la cotización por un token
opaco; nunca se expone el id interno. Solo funciona si el negocio mantiene
el módulo de cotizaciones activo.
"""

from __future__ import annotations

from datetime import datetime
from typing import Any

from fastapi import HTTPException, status
from psycopg import Connection

from app.core.timeutils import get_timezone

QUOTATION_SELECT = """
    select q.id, q.public_token, q.title, q.client_name, q.status,
           q.valid_until, q.currency, q.notes, q.business_id,
           b.name as business_name, b.phone as business_phone, b.timezone,
           coalesce((
               select sum(round(i.quantity * i.unit_price, 2))
               from public.quotation_items i
               where i.quotation_id = q.id
           ), 0)::float8 as total
    from public.quotations q
    join public.businesses b on b.id = q.business_id
"""


def _module_enabled(conn: Connection[Any], business_id: str) -> bool:
    row = conn.execute(
        """
        select 1
        from public.business_features
        where business_id = %s and feature_code = 'quotations' and enabled
        """,
        (business_id,),
    ).fetchone()
    return row is not None


def load_business_name(conn: Connection[Any], slug: str) -> str | None:
    """Nombre del negocio si el módulo de cotizaciones está activo."""
    row = conn.execute(
        """
        select b.name
        from public.businesses b
        join public.business_features f
          on f.business_id = b.id and f.feature_code = 'quotations' and f.enabled
        where b.slug = %s
        """,
        (slug,),
    ).fetchone()
    return row["name"] if row else None


def _unavailable() -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="Este enlace de cotización no está disponible",
    )


def fetch(conn: Connection[Any], slug: str, token: str) -> dict[str, Any]:
    """Cotización por slug del negocio y token público, o 404."""
    row = conn.execute(
        f"{QUOTATION_SELECT} where b.slug = %s and q.public_token = %s",
        (slug, token),
    ).fetchone()
    if row is None or not _module_enabled(conn, str(row["business_id"])):
        raise _unavailable()

    items = conn.execute(
        """
        select description, quantity::float8 as quantity,
               unit_price::float8 as unit_price,
               round(quantity * unit_price, 2)::float8 as total
        from public.quotation_items
        where quotation_id = %s
        order by position
        """,
        (str(row["id"]),),
    ).fetchall()

    today = datetime.now(get_timezone(row["timezone"] or "UTC")).date()
    expired = row["valid_until"] is not None and row["valid_until"] < today
    return {
        "token": row["public_token"],
        "business_name": row["business_name"],
        "business_phone": row["business_phone"],
        "title": row["title"],
        "client_name": row["client_name"],
        "status": row["status"],
        "valid_until": row["valid_until"],
        "currency": row["currency"],
        "notes": row["notes"],
        "items": list(items),
        "total": row["total"],
        "expired": expired,
        "can_respond": row["status"] == "enviada" and not expired,
    }


def respond(
    conn: Connection[Any], slug: str, token: str, *, accept: bool
) -> dict[str, Any]:
    """El cliente acepta o rechaza una cotización enviada y vigente."""
    quotation = fetch(conn, slug, token)
    if not quotation["can_respond"]:
        if quotation["expired"]:
            detail = "Esta cotización está vencida"
        else:
            detail = "Esta cotización ya no se puede responder"
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail=detail)

    new_status = "aceptada" if accept else "rechazada"
    updated = conn.execute(
        """
        update public.quotations q
        set status = %s
        from public.businesses b
        where b.id = q.business_id
          and b.slug = %s
          and q.public_token = %s
          and q.status = 'enviada'
        returning q.id
        """,
        (new_status, slug, token),
    ).fetchone()
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El estado de la cotización cambió; recarga la página",
        )
    return fetch(conn, slug, token)
