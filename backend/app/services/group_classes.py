"""Reglas de negocio para clases grupales e inscripciones."""

from __future__ import annotations

from datetime import datetime, timezone
from typing import Any

from fastapi import HTTPException, status
from psycopg import Connection

from app.core.timeutils import parse_datetime
from app.schemas.group_classes import EnrollmentStatus

CLASS_SELECT = """
    select c.id, c.business_id, c.name, c.description, c.instructor,
           c.starts_at, c.ends_at, c.capacity, c.price::float8 as price,
           c.currency, c.is_active,
           (select count(*)
            from public.class_enrollments e
            where e.class_id = c.id and e.status <> 'cancelada')::int
               as enrolled_count,
           c.created_at, c.updated_at
    from public.group_classes c
"""

ENROLLMENT_SELECT = """
    select e.id, e.business_id, e.class_id, e.client_id, e.client_name,
           e.client_phone, e.status, e.public_token, e.created_at, e.updated_at
    from public.class_enrollments e
"""

_ALLOWED_TRANSITIONS: dict[EnrollmentStatus, set[EnrollmentStatus]] = {
    "inscrita": {"asistio", "cancelada"},
    "asistio": set(),
    "cancelada": set(),
}


def list_classes(
    conn: Connection[Any], business_id: str, include_inactive: bool = False
) -> list[dict[str, Any]]:
    query = f"{CLASS_SELECT} where c.business_id = %s"
    if not include_inactive:
        query += " and c.is_active"
    query += " order by c.starts_at"
    return list(conn.execute(query, (business_id,)).fetchall())


def class_not_found() -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="Clase no encontrada",
    )


def fetch_class(
    conn: Connection[Any], business_id: str, class_id: str
) -> dict[str, Any]:
    row = conn.execute(
        f"{CLASS_SELECT} where c.business_id = %s and c.id = %s",
        (business_id, class_id),
    ).fetchone()
    if row is None:
        raise class_not_found()
    return row


def parse_range(starts_at_raw: str, ends_at_raw: str) -> tuple[datetime, datetime]:
    starts_at = parse_datetime(starts_at_raw, "starts_at")
    ends_at = parse_datetime(ends_at_raw, "ends_at")
    if ends_at <= starts_at:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="ends_at debe ser posterior a starts_at",
        )
    return starts_at, ends_at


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


def list_enrollments(
    conn: Connection[Any], business_id: str, class_id: str
) -> list[dict[str, Any]]:
    fetch_class(conn, business_id, class_id)
    return list(
        conn.execute(
            f"{ENROLLMENT_SELECT} "
            "where e.business_id = %s and e.class_id = %s "
            "order by e.created_at",
            (business_id, class_id),
        ).fetchall()
    )


def fetch_enrollment(
    conn: Connection[Any], business_id: str, class_id: str, enrollment_id: str
) -> dict[str, Any]:
    row = conn.execute(
        f"{ENROLLMENT_SELECT} "
        "where e.business_id = %s and e.class_id = %s and e.id = %s",
        (business_id, class_id, enrollment_id),
    ).fetchone()
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Inscripción no encontrada",
        )
    return row


def enroll(
    conn: Connection[Any],
    business_id: str,
    class_id: str,
    client_id: str,
) -> dict[str, Any]:
    cls = fetch_class(conn, business_id, class_id)
    if not cls["is_active"]:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="La clase está desactivada",
        )
    if cls["ends_at"] <= datetime.now(timezone.utc):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="La clase ya terminó",
        )
    client = ensure_client_belongs(conn, business_id, client_id)

    duplicate = conn.execute(
        """
        select 1
        from public.class_enrollments
        where business_id = %s and class_id = %s and client_id = %s
          and status <> 'cancelada'
        limit 1
        """,
        (business_id, class_id, client_id),
    ).fetchone()
    if duplicate is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El cliente ya está inscrito en esta clase",
        )

    taken = conn.execute(
        """
        select count(*) as total
        from public.class_enrollments
        where class_id = %s and status <> 'cancelada'
        """,
        (class_id,),
    ).fetchone()
    if taken is not None and taken["total"] >= cls["capacity"]:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="La clase ya alcanzó su cupo",
        )

    row = conn.execute(
        """
        insert into public.class_enrollments (
            business_id, class_id, client_id, client_name, client_phone
        )
        values (%s, %s, %s, %s, %s)
        returning id
        """,
        (
            business_id,
            class_id,
            client_id,
            client["full_name"],
            client["phone"],
        ),
    ).fetchone()
    assert row is not None
    return fetch_enrollment(conn, business_id, class_id, str(row["id"]))


def update_enrollment_status(
    conn: Connection[Any],
    business_id: str,
    class_id: str,
    enrollment_id: str,
    new_status: EnrollmentStatus,
) -> dict[str, Any]:
    current = fetch_enrollment(conn, business_id, class_id, enrollment_id)
    if current["status"] == new_status:
        return current
    if new_status not in _ALLOWED_TRANSITIONS[current["status"]]:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El estado de esta inscripción ya no se puede cambiar",
        )
    updated = conn.execute(
        """
        update public.class_enrollments set status = %s
        where id = %s and business_id = %s and status = %s
        returning id
        """,
        (new_status, enrollment_id, business_id, current["status"]),
    ).fetchone()
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El estado cambió; vuelve a cargar la clase",
        )
    return fetch_enrollment(conn, business_id, class_id, enrollment_id)
