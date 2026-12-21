"""Pedidos públicos: el cliente consulta el avance y puede cancelar.

El negocio se identifica por su slug público y el pedido por un token opaco;
nunca se expone el id interno. Solo funciona si el negocio mantiene el módulo
de pedidos activo.
"""

from __future__ import annotations

from typing import Any

from fastapi import HTTPException, status
from psycopg import Connection

ORDER_SELECT = """
    select o.id, o.public_token, o.title, o.client_name, o.status,
           o.currency, o.notes, o.business_id,
           b.name as business_name, b.phone as business_phone,
           coalesce((
               select sum(round(i.quantity * i.unit_price, 2))
               from public.order_items i
               where i.order_id = o.id
           ), 0)::float8 as total
    from public.orders o
    join public.businesses b on b.id = o.business_id
"""

CANCELLABLE_STATUSES = ("pendiente", "confirmado")


def _module_enabled(conn: Connection[Any], business_id: str) -> bool:
    row = conn.execute(
        """
        select 1
        from public.business_features
        where business_id = %s and feature_code = 'orders' and enabled
        """,
        (business_id,),
    ).fetchone()
    return row is not None


def load_business_name(conn: Connection[Any], slug: str) -> str | None:
    """Nombre del negocio si el módulo de pedidos está activo."""
    row = conn.execute(
        """
        select b.name
        from public.businesses b
        join public.business_features f
          on f.business_id = b.id and f.feature_code = 'orders' and f.enabled
        where b.slug = %s
        """,
        (slug,),
    ).fetchone()
    return row["name"] if row else None


def _unavailable() -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="Este enlace de pedido no está disponible",
    )


def fetch(conn: Connection[Any], slug: str, token: str) -> dict[str, Any]:
    """Pedido por slug del negocio y token público, o 404."""
    row = conn.execute(
        f"{ORDER_SELECT} where b.slug = %s and o.public_token = %s",
        (slug, token),
    ).fetchone()
    if row is None or not _module_enabled(conn, str(row["business_id"])):
        raise _unavailable()

    items = conn.execute(
        """
        select description, quantity::float8 as quantity,
               unit_price::float8 as unit_price,
               round(quantity * unit_price, 2)::float8 as total
        from public.order_items
        where order_id = %s
        order by position
        """,
        (str(row["id"]),),
    ).fetchall()

    return {
        "token": row["public_token"],
        "business_name": row["business_name"],
        "business_phone": row["business_phone"],
        "title": row["title"],
        "client_name": row["client_name"],
        "status": row["status"],
        "currency": row["currency"],
        "notes": row["notes"],
        "items": list(items),
        "total": row["total"],
        "can_cancel": row["status"] in CANCELLABLE_STATUSES,
    }


def cancel(conn: Connection[Any], slug: str, token: str) -> dict[str, Any]:
    """El cliente cancela su pedido mientras aún no está en preparación."""
    order = fetch(conn, slug, token)
    if not order["can_cancel"]:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Este pedido ya no se puede cancelar",
        )

    updated = conn.execute(
        """
        update public.orders o
        set status = 'cancelado'
        from public.businesses b
        where b.id = o.business_id
          and b.slug = %s
          and o.public_token = %s
          and o.status = any(%s)
        returning o.id
        """,
        (slug, token, list(CANCELLABLE_STATUSES)),
    ).fetchone()
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El estado del pedido cambió; recarga la página",
        )
    return fetch(conn, slug, token)
