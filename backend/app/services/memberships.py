"""Reglas de negocio para planes de membresía y membresías de clientes."""

from __future__ import annotations

from datetime import date, datetime, timedelta
from typing import Any
from uuid import UUID

from fastapi import HTTPException, status
from psycopg import Connection

from app.core.timeutils import get_timezone

PLAN_COLUMNS = """
    id, business_id, name, description, price::float8 as price,
    duration_days, is_active, created_at, updated_at
"""

PLAN_SELECT = f"select {PLAN_COLUMNS} from public.membership_plans"

MEMBERSHIP_SELECT = """
    select m.id, m.business_id, m.client_id, m.client_name, m.client_phone,
           m.plan_id, m.plan_name, m.price::float8 as price, m.currency,
           m.starts_on, m.ends_on, m.status, m.public_token,
           m.created_at, m.updated_at, b.timezone
    from public.memberships m
    join public.businesses b on b.id = m.business_id
"""


def list_plans(
    conn: Connection[Any], business_id: str, include_inactive: bool = False
) -> list[dict[str, Any]]:
    query = f"{PLAN_SELECT} where business_id = %s"
    if not include_inactive:
        query += " and is_active"
    query += " order by name"
    return list(conn.execute(query, (business_id,)).fetchall())


def fetch_plan(
    conn: Connection[Any], business_id: str, plan_id: str
) -> dict[str, Any]:
    row = conn.execute(
        f"{PLAN_SELECT} where id = %s and business_id = %s",
        (plan_id, business_id),
    ).fetchone()
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Plan no encontrado",
        )
    return row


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


def _today_in(timezone_name: str) -> date:
    return datetime.now(get_timezone(timezone_name or "UTC")).date()


def membership_payload(row: dict[str, Any]) -> dict[str, Any]:
    today = _today_in(row.get("timezone") or "UTC")
    payload = {key: value for key, value in row.items() if key != "timezone"}
    payload["active"] = row["status"] == "activa" and row["ends_on"] >= today
    return payload


def fetch_membership(
    conn: Connection[Any], business_id: str, membership_id: str
) -> dict[str, Any]:
    row = conn.execute(
        f"{MEMBERSHIP_SELECT} where m.business_id = %s and m.id = %s",
        (business_id, membership_id),
    ).fetchone()
    if row is None:
        raise membership_not_found()
    return membership_payload(row)


def membership_not_found() -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="Membresía no encontrada",
    )


def list_memberships(
    conn: Connection[Any],
    business_id: str,
    membership_status: str | None = None,
) -> list[dict[str, Any]]:
    query = f"{MEMBERSHIP_SELECT} where m.business_id = %s"
    params: list[Any] = [business_id]
    if membership_status is not None:
        query += " and m.status = %s"
        params.append(membership_status)
    query += " order by m.created_at desc"
    return [
        membership_payload(row)
        for row in conn.execute(query, params).fetchall()
    ]


def create_membership(
    conn: Connection[Any],
    business_id: str,
    created_by: str,
    payload: Any,
) -> dict[str, Any]:
    client = ensure_client_belongs(conn, business_id, str(payload.client_id))
    plan = fetch_plan(conn, business_id, str(payload.plan_id))
    if not plan["is_active"]:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El plan está desactivado",
        )
    business = conn.execute(
        "select currency, timezone from public.businesses where id = %s",
        (business_id,),
    ).fetchone()
    assert business is not None

    starts_on = payload.starts_on or _today_in(business["timezone"])
    ends_on = starts_on + timedelta(days=plan["duration_days"] - 1)

    row = conn.execute(
        """
        insert into public.memberships (
            business_id, client_id, client_name, client_phone,
            plan_id, plan_name, price, currency, starts_on, ends_on, created_by
        )
        values (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
        returning id
        """,
        (
            business_id,
            str(payload.client_id),
            client["full_name"],
            client["phone"],
            str(plan["id"]),
            plan["name"],
            plan["price"],
            business["currency"],
            starts_on,
            ends_on,
            created_by,
        ),
    ).fetchone()
    assert row is not None
    return fetch_membership(conn, business_id, str(row["id"]))


def cancel_membership(
    conn: Connection[Any], business_id: str, membership_id: str
) -> dict[str, Any]:
    current = fetch_membership(conn, business_id, membership_id)
    if current["status"] == "cancelada":
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Esta membresía ya está cancelada",
        )
    updated = conn.execute(
        """
        update public.memberships
        set status = 'cancelada'
        where id = %s and business_id = %s and status = 'activa'
        returning id
        """,
        (membership_id, business_id),
    ).fetchone()
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El estado cambió; vuelve a cargar la membresía",
        )
    return fetch_membership(conn, business_id, membership_id)
