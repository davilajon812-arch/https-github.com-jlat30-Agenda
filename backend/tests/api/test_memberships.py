"""Planes de membresía, venta de membresías, cancelación y permisos."""

from __future__ import annotations

from datetime import date, timedelta

import psycopg
from fastapi.testclient import TestClient

from tests.api.conftest import BUSINESS_ID, CLIENT_ID

PLANS_URL = "/api/v1/businesses/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/membership-plans"
MEMBERSHIPS_URL = "/api/v1/businesses/aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa/memberships"


def _enable_module(seeded: str, enabled: bool = True) -> None:
    with psycopg.connect(seeded, autocommit=True) as conn:
        conn.execute(
            """
            insert into public.business_features (business_id, feature_code, enabled)
            values (%s, 'memberships', %s)
            on conflict (business_id, feature_code) do update
                set enabled = excluded.enabled
            """,
            (BUSINESS_ID, enabled),
        )


def _create_plan(
    client: TestClient,
    headers: dict[str, str],
    *,
    duration_days: int = 30,
    name: str = "Mensual",
    price: float = 500,
) -> dict:
    response = client.post(
        PLANS_URL,
        headers=headers,
        json={
            "name": name,
            "description": "Acceso por 30 días",
            "price": price,
            "duration_days": duration_days,
        },
    )
    assert response.status_code == 201
    return response.json()


def _sell(
    client: TestClient,
    headers: dict[str, str],
    plan_id: str,
    starts_on: str | None = None,
) -> dict:
    payload: dict[str, object] = {
        "client_id": CLIENT_ID,
        "plan_id": plan_id,
    }
    if starts_on is not None:
        payload["starts_on"] = starts_on
    response = client.post(MEMBERSHIPS_URL, headers=headers, json=payload)
    assert response.status_code == 201
    return response.json()


def test_el_modulo_requiere_activacion_del_negocio(
    client: TestClient,
    owner_headers: dict[str, str],
) -> None:
    response = client.get(PLANS_URL, headers=owner_headers)

    assert response.status_code == 403
    assert response.json()["detail"] == (
        "Activa este módulo en la configuración del negocio"
    )


def test_crear_plan_y_vender_membresia_calcula_vigencia(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    plan = _create_plan(client, owner_headers)
    starts_on = date.today()
    membership = _sell(
        client, owner_headers, plan["id"], starts_on=starts_on.isoformat()
    )

    expected_end = starts_on + timedelta(days=29)
    assert membership["plan_name"] == "Mensual"
    assert membership["client_name"] == "Cliente Uno"
    assert membership["client_phone"] == "50588880000"
    assert membership["price"] == 500
    assert membership["currency"] == "NIO"
    assert membership["ends_on"] == expected_end.isoformat()
    assert membership["status"] == "activa"
    assert membership["active"] is True
    assert membership["public_token"]


def test_membresia_vencida_no_esta_activa(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    plan = _create_plan(client, owner_headers)
    expired_start = date.today() - timedelta(days=60)
    membership = _sell(
        client, owner_headers, plan["id"], starts_on=expired_start.isoformat()
    )

    assert membership["status"] == "activa"
    assert membership["active"] is False


def test_no_se_vende_un_plan_desactivado(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    plan = _create_plan(client, owner_headers)
    removed = client.delete(f"{PLANS_URL}/{plan['id']}", headers=owner_headers)
    response = client.post(
        MEMBERSHIPS_URL,
        headers=owner_headers,
        json={"client_id": CLIENT_ID, "plan_id": plan["id"]},
    )

    assert removed.status_code == 204
    assert response.status_code == 409
    assert response.json()["detail"] == "El plan está desactivado"


def test_cancelar_membresia_y_no_repetir(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    plan = _create_plan(client, owner_headers)
    membership = _sell(client, owner_headers, plan["id"])

    first = client.post(
        f"{MEMBERSHIPS_URL}/{membership['id']}/cancel", headers=owner_headers
    )
    second = client.post(
        f"{MEMBERSHIPS_URL}/{membership['id']}/cancel", headers=owner_headers
    )

    assert first.status_code == 200
    assert first.json()["status"] == "cancelada"
    assert first.json()["active"] is False
    assert second.status_code == 409
    assert second.json()["detail"] == "Esta membresía ya está cancelada"


def test_listado_filtra_por_estado_y_aisla_negocio(
    client: TestClient,
    owner_headers: dict[str, str],
    outsider_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    plan = _create_plan(client, owner_headers)
    membership = _sell(client, owner_headers, plan["id"])
    client.post(
        f"{MEMBERSHIPS_URL}/{membership['id']}/cancel", headers=owner_headers
    )

    active_list = client.get(
        f"{MEMBERSHIPS_URL}?status=activa", headers=owner_headers
    )
    cancelled_list = client.get(
        f"{MEMBERSHIPS_URL}?status=cancelada", headers=owner_headers
    )
    outsider = client.get(
        f"{MEMBERSHIPS_URL}/{membership['id']}", headers=outsider_headers
    )

    assert active_list.status_code == 200
    assert active_list.json() == []
    assert [item["id"] for item in cancelled_list.json()] == [membership["id"]]
    assert outsider.status_code == 404


def test_planes_activos_y_edicion(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    plan = _create_plan(client, owner_headers)
    updated = client.patch(
        f"{PLANS_URL}/{plan['id']}",
        headers=owner_headers,
        json={"price": 750, "duration_days": 45},
    )
    client.delete(f"{PLANS_URL}/{plan['id']}", headers=owner_headers)
    active_list = client.get(PLANS_URL, headers=owner_headers)
    all_list = client.get(f"{PLANS_URL}?include_inactive=true", headers=owner_headers)

    assert updated.status_code == 200
    assert updated.json()["price"] == 750
    assert updated.json()["duration_days"] == 45
    assert active_list.json() == []
    assert [item["id"] for item in all_list.json()] == [plan["id"]]
