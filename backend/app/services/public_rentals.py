"""Alquileres públicos: el cliente consulta su reserva y puede cancelarla.

El negocio se identifica por su slug público y la reserva por un token opaco;
nunca se expone el id interno. Solo funciona si el negocio mantiene el módulo
de alquileres activo.
"""

from __future__ import annotations

from typing import Any

from fastapi import HTTPException, status
from psycopg import Connection

BOOKING_SELECT = """
    select r.id, r.public_token, r.resource_name, r.client_name,
           r.starts_at, r.ends_at, r.status, r.total::float8 as total,
           r.currency, r.notes, r.business_id,
           b.name as business_name, b.phone as business_phone,
           b.timezone
    from public.rental_bookings r
    join public.businesses b on b.id = r.business_id
"""

CANCELLABLE_STATUSES = ("pendiente", "confirmada")


def _module_enabled(conn: Connection[Any], business_id: str) -> bool:
    row = conn.execute(
        """
        select 1
        from public.business_features
        where business_id = %s and feature_code = 'rentals' and enabled
        """,
        (business_id,),
    ).fetchone()
    return row is not None


def load_business_name(conn: Connection[Any], slug: str) -> str | None:
    """Nombre del negocio si el módulo de alquileres está activo."""
    row = conn.execute(
        """
        select b.name
        from public.businesses b
        join public.business_features f
          on f.business_id = b.id and f.feature_code = 'rentals' and f.enabled
        where b.slug = %s
        """,
        (slug,),
    ).fetchone()
    return row["name"] if row else None


def _unavailable() -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="Este enlace de alquiler no está disponible",
    )


def fetch(conn: Connection[Any], slug: str, token: str) -> dict[str, Any]:
    """Alquiler por slug del negocio y token público, o 404."""
    row = conn.execute(
        f"{BOOKING_SELECT} where b.slug = %s and r.public_token = %s",
        (slug, token),
    ).fetchone()
    if row is None or not _module_enabled(conn, str(row["business_id"])):
        raise _unavailable()

    return {
        "token": row["public_token"],
        "business_name": row["business_name"],
        "business_phone": row["business_phone"],
        "resource_name": row["resource_name"],
        "client_name": row["client_name"],
        "starts_at": row["starts_at"],
        "ends_at": row["ends_at"],
        "status": row["status"],
        "total": row["total"],
        "currency": row["currency"],
        "timezone": row["timezone"] or "UTC",
        "notes": row["notes"],
        "can_cancel": row["status"] in CANCELLABLE_STATUSES,
    }


def cancel(conn: Connection[Any], slug: str, token: str) -> dict[str, Any]:
    """El cliente cancela su reserva mientras no se haya entregado."""
    booking = fetch(conn, slug, token)
    if not booking["can_cancel"]:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Este alquiler ya no se puede cancelar",
        )

    updated = conn.execute(
        """
        update public.rental_bookings r
        set status = 'cancelada'
        from public.businesses b
        where b.id = r.business_id
          and b.slug = %s
          and r.public_token = %s
          and r.status = any(%s)
        returning r.id
        """,
        (slug, token, list(CANCELLABLE_STATUSES)),
    ).fetchone()
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El estado del alquiler cambió; recarga la página",
        )
    return fetch(conn, slug, token)
