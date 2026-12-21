"""Enlace público de membresías: consultar vigencia sin cuenta."""

from __future__ import annotations

from datetime import date, timedelta

import psycopg
import pytest
from fastapi.testclient import TestClient

from app.core.ratelimit import READ_LIMITER
from tests.api.conftest import BUSINESS_ID, CLIENT_ID

SLUG = "barberia-test"
PUBLIC_BASE = f"/api/v1/public/{SLUG}/memberships"
PLANS_URL = f"/api/v1/businesses/{BUSINESS_ID}/membership-plans"
MEMBERSHIPS_URL = f"/api/v1/businesses/{BUSINESS_ID}/memberships"


@pytest.fixture(autouse=True)
def reset_limiters() -> None:
    READ_LIMITER.reset()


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


def _sell(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
    *,
    starts_on: date | None = None,
) -> dict:
    _enable_module(postgres_uri)
    plan = client.post(
        PLANS_URL,
        headers=owner_headers,
        json={"name": "Mensual", "price": 500, "duration_days": 30},
    )
    assert plan.status_code == 201
    payload: dict[str, object] = {
        "client_id": CLIENT_ID,
        "plan_id": plan.json()["id"],
    }
    if starts_on is not None:
        payload["starts_on"] = starts_on.isoformat()
    response = client.post(MEMBERSHIPS_URL, headers=owner_headers, json=payload)
    assert response.status_code == 201
    return response.json()


def test_consulta_publica_devuelve_membresia_vigente(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    membership = _sell(client, owner_headers, postgres_uri)

    response = client.get(f"{PUBLIC_BASE}/{membership['public_token']}")

    assert response.status_code == 200
    body = response.json()
    assert body["business_name"] == "Barbería Test"
    assert body["plan_name"] == "Mensual"
    assert body["client_name"] == "Cliente Uno"
    assert body["status"] == "activa"
    assert body["active"] is True


def test_membresia_vencida_se_muestra_inactiva(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    membership = _sell(
        client,
        owner_headers,
        postgres_uri,
        starts_on=date.today() - timedelta(days=60),
    )

    response = client.get(f"{PUBLIC_BASE}/{membership['public_token']}")

    assert response.status_code == 200
    assert response.json()["status"] == "activa"
    assert response.json()["active"] is False


def test_membresia_cancelada_se_muestra_cancelada(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    membership = _sell(client, owner_headers, postgres_uri)
    client.post(
        f"{MEMBERSHIPS_URL}/{membership['id']}/cancel", headers=owner_headers
    )

    response = client.get(f"{PUBLIC_BASE}/{membership['public_token']}")

    assert response.status_code == 200
    assert response.json()["status"] == "cancelada"
    assert response.json()["active"] is False


def test_token_desconocido_y_negocio_equivocado_devuelven_404(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    membership = _sell(client, owner_headers, postgres_uri)

    unknown = client.get(f"{PUBLIC_BASE}/token-que-no-existe")
    other_business = client.get(
        f"/api/v1/public/otro-negocio/memberships/{membership['public_token']}"
    )

    assert unknown.status_code == 404
    assert other_business.status_code == 404


def test_sin_modulo_habilitado_no_se_expone_el_enlace(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    membership = _sell(client, owner_headers, postgres_uri)
    _enable_module(postgres_uri, False)

    response = client.get(f"{PUBLIC_BASE}/{membership['public_token']}")

    assert response.status_code == 404


def test_pagina_publica_se_sirve_sin_sesion(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    membership = _sell(client, owner_headers, postgres_uri)

    response = client.get(f"/m/{SLUG}/{membership['public_token']}")

    assert response.status_code == 200
    assert response.headers["content-type"].startswith("text/html")
    assert "Barbería Test" in response.text
    assert membership["public_token"] in response.text
