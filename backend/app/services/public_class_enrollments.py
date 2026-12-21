"""Inscripciones públicas a clases: consulta y cancelación sin cuenta.

El negocio se identifica por su slug público y la inscripción por un token
opaco. Solo funciona si el negocio mantiene el módulo de clases grupales
activo.
"""

from __future__ import annotations

from typing import Any

from fastapi import HTTPException, status
from psycopg import Connection

ENROLLMENT_SELECT = """
    select e.id, e.public_token, e.status, e.client_name, e.business_id,
           g.name as class_name, g.instructor, g.starts_at, g.ends_at,
           b.name as business_name, b.phone as business_phone, b.timezone
    from public.class_enrollments e
    join public.group_classes g on g.id = e.class_id
    join public.businesses b on b.id = e.business_id
"""


def _module_enabled(conn: Connection[Any], business_id: str) -> bool:
    row = conn.execute(
        """
        select 1
        from public.business_features
        where business_id = %s and feature_code = 'group_classes' and enabled
        """,
        (business_id,),
    ).fetchone()
    return row is not None


def load_business_name(conn: Connection[Any], slug: str) -> str | None:
    """Nombre del negocio si el módulo de clases grupales está activo."""
    row = conn.execute(
        """
        select b.name
        from public.businesses b
        join public.business_features f
          on f.business_id = b.id
         and f.feature_code = 'group_classes'
         and f.enabled
        where b.slug = %s
        """,
        (slug,),
    ).fetchone()
    return row["name"] if row else None


def fetch(conn: Connection[Any], slug: str, token: str) -> dict[str, Any]:
    """Inscripción por slug del negocio y token público, o 404."""
    row = conn.execute(
        f"{ENROLLMENT_SELECT} where b.slug = %s and e.public_token = %s",
        (slug, token),
    ).fetchone()
    if row is None or not _module_enabled(conn, str(row["business_id"])):
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Este enlace de clase no está disponible",
        )

    return {
        "token": row["public_token"],
        "business_name": row["business_name"],
        "business_phone": row["business_phone"],
        "class_name": row["class_name"],
        "instructor": row["instructor"],
        "client_name": row["client_name"],
        "starts_at": row["starts_at"],
        "ends_at": row["ends_at"],
        "status": row["status"],
        "timezone": row["timezone"] or "UTC",
        "can_cancel": row["status"] == "inscrita",
    }


def cancel(conn: Connection[Any], slug: str, token: str) -> dict[str, Any]:
    """El cliente cancela su inscripción mientras siga 'inscrita'."""
    enrollment = fetch(conn, slug, token)
    if not enrollment["can_cancel"]:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Esta inscripción ya no se puede cancelar",
        )

    updated = conn.execute(
        """
        update public.class_enrollments e
        set status = 'cancelada'
        from public.businesses b
        where b.id = e.business_id
          and b.slug = %s
          and e.public_token = %s
          and e.status = 'inscrita'
        returning e.id
        """,
        (slug, token),
    ).fetchone()
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El estado de la inscripción cambió; recarga la página",
        )
    return fetch(conn, slug, token)
