"""Preferencias de módulos, permisos por plan y aislamiento por negocio."""

from __future__ import annotations

import psycopg
from fastapi.testclient import TestClient

from tests.api.conftest import BUSINESS_ID

_FEATURES = {
    "appointments",
    "orders",
    "quotations",
    "group_classes",
    "rentals",
    "memberships",
}


def test_leer_sugerencias_no_crea_configuracion_ni_contadores(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    postgres_uri: str,
) -> None:
    with psycopg.connect(postgres_uri, autocommit=True) as conn:
        conn.execute(
            "update public.businesses set industry = 'food' where id = %s",
            (BUSINESS_ID,),
        )
        usage_before = conn.execute(
            "select count(*) from public.usage_counters where business_id = %s",
            (BUSINESS_ID,),
        ).fetchone()[0]

    try:
        response = client.get(f"{business_url}/features", headers=owner_headers)
    finally:
        with psycopg.connect(postgres_uri, autocommit=True) as conn:
            conn.execute(
                "update public.businesses set industry = null where id = %s",
                (BUSINESS_ID,),
            )
            feature_count = conn.execute(
                "select count(*) from public.business_features where business_id = %s",
                (BUSINESS_ID,),
            ).fetchone()[0]
            usage_after = conn.execute(
                "select count(*) from public.usage_counters where business_id = %s",
                (BUSINESS_ID,),
            ).fetchone()[0]

    assert response.status_code == 200
    body = response.json()
    features = {feature["code"]: feature for feature in body["features"]}
    assert body["configured"] is False
    assert body["plan_id"] == "pro"
    assert features["appointments"]["enabled"] is True
    assert features["orders"]["enabled"] is False
    assert features["orders"]["recommended"] is True
    assert features["orders"]["included_in_plan"] is True
    assert feature_count == 0
    assert usage_after == usage_before


def test_planes_gratis_y_pro_incluyen_los_modulos(
    client: TestClient,
) -> None:
    response = client.get("/api/v1/billing/plans")

    assert response.status_code == 200
    plans = {plan["id"]: plan for plan in response.json()}
    for plan_id in ("free", "pro"):
        assert all(plans[plan_id]["features"][code] is True for code in _FEATURES - {"appointments"})


def test_dueno_guarda_preferencias_sin_alterar_negocio(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    postgres_uri: str,
) -> None:
    with psycopg.connect(postgres_uri, autocommit=True) as conn:
        business_before = conn.execute(
            "select name, industry from public.businesses where id = %s",
            (BUSINESS_ID,),
        ).fetchone()

    response = client.put(
        f"{business_url}/features",
        headers=owner_headers,
        json={"enabled_features": ["appointments", "orders", "rentals"]},
    )

    assert response.status_code == 200
    body = response.json()
    features = {feature["code"]: feature for feature in body["features"]}
    assert body["configured"] is True
    assert features["orders"]["enabled"] is True
    assert features["rentals"]["enabled"] is True
    assert features["quotations"]["enabled"] is False

    with psycopg.connect(postgres_uri, autocommit=True) as conn:
        business_after = conn.execute(
            "select name, industry from public.businesses where id = %s",
            (BUSINESS_ID,),
        ).fetchone()
    assert business_after == business_before


def test_agenda_base_no_se_puede_desactivar(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
) -> None:
    response = client.put(
        f"{business_url}/features",
        headers=owner_headers,
        json={"enabled_features": ["orders"]},
    )

    assert response.status_code == 422


def test_empleado_no_puede_cambiar_funciones(
    client: TestClient,
    staff_headers: dict[str, str],
    business_url: str,
) -> None:
    response = client.put(
        f"{business_url}/features",
        headers=staff_headers,
        json={"enabled_features": ["appointments", "orders"]},
    )

    assert response.status_code == 403


def test_codigo_de_funcion_desconocido_se_rechaza(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
) -> None:
    response = client.put(
        f"{business_url}/features",
        headers=owner_headers,
        json={"enabled_features": ["appointments", "not_a_feature"]},
    )

    assert response.status_code == 422


def test_no_miembro_no_puede_consultar_funciones(
    client: TestClient,
    outsider_headers: dict[str, str],
    business_url: str,
) -> None:
    response = client.get(f"{business_url}/features", headers=outsider_headers)

    assert response.status_code == 404
