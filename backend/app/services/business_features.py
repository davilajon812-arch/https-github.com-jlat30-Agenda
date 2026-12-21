"""Preferencias y permisos de módulos para cada negocio."""

from __future__ import annotations

from typing import Any

from fastapi import HTTPException, status
from psycopg import Connection

from app.schemas.business_features import (
    BusinessFeatureRead,
    BusinessFeaturesRead,
    FeatureCode,
)
from app.services.entitlements import effective_plan, load_subscription

FEATURE_CODES: tuple[FeatureCode, ...] = (
    "appointments",
    "orders",
    "quotations",
    "group_classes",
    "rentals",
    "memberships",
)

_CATEGORY_RECOMMENDATIONS: dict[str, set[FeatureCode]] = {
    "beauty": {"appointments"},
    "automotive": {"appointments", "quotations"},
    "food": {"appointments", "orders"},
    "events": {"appointments", "quotations"},
    "sports": {"appointments", "group_classes", "memberships"},
    "home_services": {"appointments", "quotations"},
    "professional": {"appointments", "quotations"},
    "pets": {"appointments"},
    "rentals": {"appointments", "rentals"},
    "other": {"appointments"},
    "barberia": {"appointments"},
    "salon_belleza": {"appointments"},
    "taller_mecanico": {"appointments", "quotations"},
    "veterinaria": {"appointments"},
    "gimnasio": {"appointments", "group_classes", "memberships"},
    "academia": {"appointments", "group_classes", "memberships"},
    "fotografia": {"appointments", "quotations"},
    "otro": {"appointments"},
}

_IMPLEMENTED_FEATURES: set[FeatureCode] = {
    "appointments",
    "quotations",
    "orders",
    "memberships",
    "rentals",
    "group_classes",
}


def get_business_features(
    conn: Connection[Any], business_id: str
) -> BusinessFeaturesRead:
    """Devuelve preferencias sin crear filas ni sincronizar contadores."""
    business = conn.execute(
        "select industry from public.businesses where id = %s",
        (business_id,),
    ).fetchone()
    if business is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="Negocio no encontrado"
        )

    subscription = load_subscription(conn, business_id)
    plan = effective_plan(conn, subscription)
    rows = conn.execute(
        """
        select feature_code, enabled
        from public.business_features
        where business_id = %s
        """,
        (business_id,),
    ).fetchall()
    saved = {row["feature_code"]: row["enabled"] for row in rows}
    recommendations = _CATEGORY_RECOMMENDATIONS.get(
        business["industry"] or "", _CATEGORY_RECOMMENDATIONS["other"]
    )

    features = [
        BusinessFeatureRead(
            code=code,
            enabled=(
                True
                if code == "appointments"
                else saved.get(code, False)
            ),
            included_in_plan=(
                True if code == "appointments" else plan.features.get(code) is True
            ),
            recommended=code in recommendations,
            core=code == "appointments",
            implemented=code in _IMPLEMENTED_FEATURES,
        )
        for code in FEATURE_CODES
    ]

    return BusinessFeaturesRead(
        business_id=business_id,
        plan_id=plan.id,
        configured=bool(rows),
        features=features,
    )


def save_business_features(
    conn: Connection[Any],
    business_id: str,
    enabled_features: list[FeatureCode],
) -> BusinessFeaturesRead:
    """Reemplaza preferencias del negocio; nunca modifica datos de negocio."""
    enabled = set(enabled_features)
    if "appointments" not in enabled:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_CONTENT,
            detail="La agenda de citas es una función base y no se puede desactivar",
        )

    subscription = load_subscription(conn, business_id)
    plan = effective_plan(conn, subscription)
    unavailable = sorted(
        code
        for code in enabled - {"appointments"}
        if plan.features.get(code) is not True
    )
    if unavailable:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Una o más funciones no están incluidas en tu plan",
        )

    with conn.cursor() as cursor:
        cursor.executemany(
            """
            insert into public.business_features (business_id, feature_code, enabled)
            values (%s, %s, %s)
            on conflict (business_id, feature_code) do update
                set enabled = excluded.enabled
            """,
            [
                (business_id, code, code in enabled)
                for code in FEATURE_CODES
            ],
        )
    return get_business_features(conn, business_id)


def require_business_feature(
    conn: Connection[Any], business_id: str, feature_code: FeatureCode
) -> None:
    """Rechaza operaciones en módulos no incluidos o no activados."""
    plan = effective_plan(conn, load_subscription(conn, business_id))
    if plan.features.get(feature_code) is not True:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Esta función no está incluida en tu plan",
        )

    row = conn.execute(
        """
        select enabled
        from public.business_features
        where business_id = %s and feature_code = %s
        """,
        (business_id, feature_code),
    ).fetchone()
    if row is None or not row["enabled"]:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Activa este módulo en la configuración del negocio",
        )
