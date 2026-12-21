"""Enlace público de alquileres: consultar y cancelar sin cuenta."""

from __future__ import annotations

from datetime import datetime, timedelta

import psycopg
import pytest
from fastapi.testclient import TestClient

from app.core.ratelimit import BOOKING_LIMITER, READ_LIMITER
from tests.api.conftest import BUSINESS_ID, CLIENT_ID

SLUG = "barberia-test"
PUBLIC_BASE = f"/api/v1/public/{SLUG}/rentals"
BASE = f"/api/v1/businesses/{BUSINESS_ID}"


@pytest.fixture(autouse=True)
def reset_limiters() -> None:
    BOOKING_LIMITER.reset()
    READ_LIMITER.reset()


def _enable_module(seeded: str, enabled: bool = True) -> None:
    with psycopg.connect(seeded, autocommit=True) as conn:
        conn.execute(
            """
            insert into public.business_features (business_id, feature_code, enabled)
            values (%s, 'rentals', %s)
            on conflict (business_id, feature_code) do update
                set enabled = excluded.enabled
            """,
            (BUSINESS_ID, enabled),
        )


def _create_booking(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> dict:
    _enable_module(postgres_uri)
    resource = client.post(
        f"{BASE}/rental-resources",
        headers=owner_headers,
        json={"name": "Cancha 1", "price": 300},
    ).json()
    day = (datetime.now() + timedelta(days=2)).date().isoformat()
    response = client.post(
        f"{BASE}/rental-bookings",
        headers=owner_headers,
        json={
            "client_id": CLIENT_ID,
            "resource_id": resource["id"],
            "starts_at": f"{day}T09:00:00-06:00",
            "ends_at": f"{day}T11:00:00-06:00",
            "total": 300,
        },
    )
    assert response.status_code == 201
    return response.json()


def test_consulta_publica_devuelve_alquiler(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    booking = _create_booking(client, owner_headers, postgres_uri)

    response = client.get(f"{PUBLIC_BASE}/{booking['public_token']}")

    assert response.status_code == 200
    body = response.json()
    assert body["business_name"] == "Barbería Test"
    assert body["resource_name"] == "Cancha 1"
    assert body["client_name"] == "Cliente Uno"
    assert body["status"] == "pendiente"
    assert body["total"] == 300
    assert body["can_cancel"] is True


def test_cliente_cancela_alquiler_y_se_ve_en_la_app(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    booking = _create_booking(client, owner_headers, postgres_uri)

    response = client.post(f"{PUBLIC_BASE}/{booking['public_token']}/cancel")
    detail = client.get(
        f"{BASE}/rental-bookings/{booking['id']}", headers=owner_headers
    )

    assert response.status_code == 200
    assert response.json()["status"] == "cancelada"
    assert response.json()["can_cancel"] is False
    assert detail.status_code == 200
    assert detail.json()["status"] == "cancelada"


def test_no_se_cancela_cuando_ya_se_entrego(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    booking = _create_booking(client, owner_headers, postgres_uri)
    for value in ("confirmada", "entregada"):
        client.patch(
            f"{BASE}/rental-bookings/{booking['id']}/status",
            headers=owner_headers,
            json={"status": value},
        )

    read = client.get(f"{PUBLIC_BASE}/{booking['public_token']}")
    cancel = client.post(f"{PUBLIC_BASE}/{booking['public_token']}/cancel")

    assert read.status_code == 200
    assert read.json()["status"] == "entregada"
    assert read.json()["can_cancel"] is False
    assert cancel.status_code == 409
    assert cancel.json()["detail"] == "Este alquiler ya no se puede cancelar"


def test_token_desconocido_y_negocio_equivocado_devuelven_404(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    booking = _create_booking(client, owner_headers, postgres_uri)

    unknown = client.get(f"{PUBLIC_BASE}/token-que-no-existe")
    other_business = client.get(
        f"/api/v1/public/otro-negocio/rentals/{booking['public_token']}"
    )

    assert unknown.status_code == 404
    assert other_business.status_code == 404


def test_sin_modulo_habilitado_no_se_expone_el_enlace(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    booking = _create_booking(client, owner_headers, postgres_uri)
    _enable_module(postgres_uri, False)

    response = client.get(f"{PUBLIC_BASE}/{booking['public_token']}")

    assert response.status_code == 404


def test_pagina_publica_se_sirve_sin_sesion(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    booking = _create_booking(client, owner_headers, postgres_uri)

    response = client.get(f"/a/{SLUG}/{booking['public_token']}")

    assert response.status_code == 200
    assert response.headers["content-type"].startswith("text/html")
    assert "Barbería Test" in response.text
    assert booking["public_token"] in response.text
