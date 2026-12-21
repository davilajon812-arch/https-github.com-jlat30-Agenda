"""Reglas de negocio para recursos alquilables y sus reservas."""

from __future__ import annotations

from datetime import datetime
from typing import Any

from fastapi import HTTPException, status
from psycopg import Connection

from app.core.timeutils import parse_datetime
from app.schemas.rentals import RentalStatus

RESOURCE_COLUMNS = """
    id, business_id, name, description, price::float8 as price,
    is_active, created_at, updated_at
"""
RESOURCE_SELECT = (
    f"select {RESOURCE_COLUMNS} from public.rental_resources"
)

BOOKING_SELECT = """
    select r.id, r.business_id, r.resource_id, r.resource_name,
           r.client_id, r.client_name, r.client_phone,
           r.starts_at, r.ends_at, r.status, r.total::float8 as total,
           r.currency, r.notes, r.public_token, r.created_at, r.updated_at
    from public.rental_bookings r
"""

_ALLOWED_TRANSITIONS: dict[RentalStatus, set[RentalStatus]] = {
    "pendiente": {"confirmada", "cancelada"},
    "confirmada": {"entregada", "cancelada"},
    "entregada": {"devuelta"},
    "devuelta": set(),
    "cancelada": set(),
}

EDITABLE_STATUSES = ("pendiente", "confirmada")


def list_resources(
    conn: Connection[Any], business_id: str, include_inactive: bool = False
) -> list[dict[str, Any]]:
    query = f"{RESOURCE_SELECT} where business_id = %s"
    if not include_inactive:
        query += " and is_active"
    query += " order by name"
    return list(conn.execute(query, (business_id,)).fetchall())


def fetch_resource(
    conn: Connection[Any], business_id: str, resource_id: str
) -> dict[str, Any]:
    row = conn.execute(
        f"{RESOURCE_SELECT} where id = %s and business_id = %s",
        (resource_id, business_id),
    ).fetchone()
    if row is None:
        raise resource_not_found()
    return row


def resource_not_found() -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="Recurso no encontrado",
    )


def ensure_client_belongs(
    conn: Connection[Any], business_id: str, client_id: str
) -> dict[str, str]:
    client = conn.execute(
        """
        select full_name, phone
        from public.clients
        where id = %s and business_id = %s
        """,
        (client_id, business_id),
    ).fetchone()
    if client is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Cliente no encontrado",
        )
    return client


def fetch_booking(
    conn: Connection[Any], business_id: str, booking_id: str
) -> dict[str, Any]:
    row = conn.execute(
        f"{BOOKING_SELECT} where r.business_id = %s and r.id = %s",
        (business_id, booking_id),
    ).fetchone()
    if row is None:
        raise booking_not_found()
    return row


def booking_not_found() -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="Alquiler no encontrado",
    )


def _parse_range(starts_at_raw: str, ends_at_raw: str) -> tuple[datetime, datetime]:
    starts_at = parse_datetime(starts_at_raw, "starts_at")
    ends_at = parse_datetime(ends_at_raw, "ends_at")
    if ends_at <= starts_at:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="ends_at debe ser posterior a starts_at",
        )
    return starts_at, ends_at


def ensure_no_conflict(
    conn: Connection[Any],
    business_id: str,
    resource_id: str,
    starts_at: datetime,
    ends_at: datetime,
    exclude_id: str | None = None,
) -> None:
    row = conn.execute(
        """
        select 1
        from public.rental_bookings
        where business_id = %s
          and resource_id = %s
          and status <> 'cancelada'
          and id <> %s
          and starts_at < %s
          and ends_at > %s
        limit 1
        """,
        (
            business_id,
            resource_id,
            exclude_id or "00000000-0000-0000-0000-000000000000",
            ends_at,
            starts_at,
        ),
    ).fetchone()
    if row is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El recurso ya está alquilado en ese horario",
        )


def create_booking(
    conn: Connection[Any],
    business_id: str,
    created_by: str,
    payload: Any,
) -> dict[str, Any]:
    client = ensure_client_belongs(conn, business_id, str(payload.client_id))
    resource = fetch_resource(conn, business_id, str(payload.resource_id))
    if not resource["is_active"]:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El recurso está desactivado",
        )
    starts_at, ends_at = _parse_range(payload.starts_at, payload.ends_at)
    ensure_no_conflict(conn, business_id, str(resource["id"]), starts_at, ends_at)
    business = conn.execute(
        "select currency from public.businesses where id = %s",
        (business_id,),
    ).fetchone()
    assert business is not None

    row = conn.execute(
        """
        insert into public.rental_bookings (
            business_id, resource_id, resource_name, client_id, client_name,
            client_phone, starts_at, ends_at, total, currency, notes, created_by
        )
        values (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
        returning id
        """,
        (
            business_id,
            str(resource["id"]),
            resource["name"],
            str(payload.client_id),
            client["full_name"],
            client["phone"],
            starts_at,
            ends_at,
            payload.total,
            business["currency"],
            payload.notes.strip()
            if payload.notes and payload.notes.strip()
            else None,
            created_by,
        ),
    ).fetchone()
    assert row is not None
    return fetch_booking(conn, business_id, str(row["id"]))


def update_booking(
    conn: Connection[Any],
    business_id: str,
    booking_id: str,
    payload: Any,
) -> dict[str, Any]:
    current = fetch_booking(conn, business_id, booking_id)
    if current["status"] not in EDITABLE_STATUSES:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Solo se pueden editar alquileres pendientes o confirmados",
        )
    client = ensure_client_belongs(conn, business_id, str(payload.client_id))
    resource = fetch_resource(conn, business_id, str(payload.resource_id))
    starts_at, ends_at = _parse_range(payload.starts_at, payload.ends_at)
    ensure_no_conflict(
        conn,
        business_id,
        str(resource["id"]),
        starts_at,
        ends_at,
        exclude_id=booking_id,
    )

    updated = conn.execute(
        """
        update public.rental_bookings
        set resource_id = %s, resource_name = %s, client_id = %s,
            client_name = %s, client_phone = %s, starts_at = %s, ends_at = %s,
            total = %s, notes = %s
        where id = %s and business_id = %s and status = any(%s)
        returning id
        """,
        (
            str(resource["id"]),
            resource["name"],
            str(payload.client_id),
            client["full_name"],
            client["phone"],
            starts_at,
            ends_at,
            payload.total,
            payload.notes.strip()
            if payload.notes and payload.notes.strip()
            else None,
            booking_id,
            business_id,
            list(EDITABLE_STATUSES),
        ),
    ).fetchone()
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Solo se pueden editar alquileres pendientes o confirmados",
        )
    return fetch_booking(conn, business_id, booking_id)


def ensure_transition(current: RentalStatus, target: RentalStatus) -> None:
    if target == current:
        return
    if target not in _ALLOWED_TRANSITIONS[current]:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El estado de este alquiler ya no se puede cambiar",
        )


def update_booking_status(
    conn: Connection[Any],
    business_id: str,
    booking_id: str,
    new_status: RentalStatus,
) -> dict[str, Any]:
    current = fetch_booking(conn, business_id, booking_id)
    if current["status"] == new_status:
        return current
    ensure_transition(current["status"], new_status)
    updated = conn.execute(
        """
        update public.rental_bookings set status = %s
        where id = %s and business_id = %s and status = %s
        returning id
        """,
        (new_status, booking_id, business_id, current["status"]),
    ).fetchone()
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El estado cambió; vuelve a cargar el alquiler",
        )
    return fetch_booking(conn, business_id, booking_id)


def list_bookings(
    conn: Connection[Any], business_id: str, booking_status: str | None = None
) -> list[dict[str, Any]]:
    query = f"{BOOKING_SELECT} where r.business_id = %s"
    params: list[Any] = [business_id]
    if booking_status is not None:
        query += " and r.status = %s"
        params.append(booking_status)
    query += " order by r.starts_at desc"
    return list(conn.execute(query, params).fetchall())
