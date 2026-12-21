"""Membresías públicas: el cliente consulta su vigencia desde un enlace.

El negocio se identifica por su slug público y la membresía por un token
opaco; nunca se expone el id interno. Solo funciona si el negocio mantiene el
módulo de membresías activo.
"""

from __future__ import annotations

from datetime import datetime
from typing import Any

from fastapi import HTTPException, status
from psycopg import Connection

from app.core.timeutils import get_timezone

MEMBERSHIP_SELECT = """
    select m.id, m.public_token, m.client_name, m.plan_name, m.status,
           m.starts_on, m.ends_on, m.business_id,
           b.name as business_name, b.phone as business_phone, b.timezone
    from public.memberships m
    join public.businesses b on b.id = m.business_id
"""


def _module_enabled(conn: Connection[Any], business_id: str) -> bool:
    row = conn.execute(
        """
        select 1
        from public.business_features
        where business_id = %s and feature_code = 'memberships' and enabled
        """,
        (business_id,),
    ).fetchone()
    return row is not None


def load_business_name(conn: Connection[Any], slug: str) -> str | None:
    """Nombre del negocio si el módulo de membresías está activo."""
    row = conn.execute(
        """
        select b.name
        from public.businesses b
        join public.business_features f
          on f.business_id = b.id
         and f.feature_code = 'memberships'
         and f.enabled
        where b.slug = %s
        """,
        (slug,),
    ).fetchone()
    return row["name"] if row else None


def fetch(conn: Connection[Any], slug: str, token: str) -> dict[str, Any]:
    """Membresía por slug del negocio y token público, o 404."""
    row = conn.execute(
        f"""
        {MEMBERSHIP_SELECT}
        where b.slug = %s and m.public_token = %s
        """,
        (slug, token),
    ).fetchone()
    if row is None or not _module_enabled(conn, str(row["business_id"])):
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Este enlace de membresía no está disponible",
        )

    today = datetime.now(get_timezone(row["timezone"] or "UTC")).date()
    active = row["status"] == "activa" and row["ends_on"] >= today
    return {
        "token": row["public_token"],
        "business_name": row["business_name"],
        "business_phone": row["business_phone"],
        "client_name": row["client_name"],
        "plan_name": row["plan_name"],
        "status": row["status"],
        "starts_on": row["starts_on"],
        "ends_on": row["ends_on"],
        "active": active,
    }
