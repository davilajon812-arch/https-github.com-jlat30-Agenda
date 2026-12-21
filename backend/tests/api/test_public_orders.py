"""Enlace público de pedidos: consultar avance y cancelar sin cuenta."""

from __future__ import annotations

import psycopg
import pytest
from fastapi.testclient import TestClient

from app.core.ratelimit import BOOKING_LIMITER, READ_LIMITER
from tests.api.conftest import BUSINESS_ID, CLIENT_ID

SLUG = "barberia-test"
PUBLIC_BASE = f"/api/v1/public/{SLUG}/orders"


@pytest.fixture(autouse=True)
def reset_limiters() -> None:
    BOOKING_LIMITER.reset()
    READ_LIMITER.reset()


def _enable_module(seeded: str, enabled: bool = True) -> None:
    with psycopg.connect(seeded, autocommit=True) as conn:
        conn.execute(
            """
            insert into public.business_features (business_id, feature_code, enabled)
            values (%s, 'orders', %s)
            on conflict (business_id, feature_code) do update
                set enabled = excluded.enabled
            """,
            (BUSINESS_ID, enabled),
        )


def _create_order(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
) -> dict:
    created = client.post(
        f"{business_url}/orders",
        headers=owner_headers,
        json={
            "client_id": CLIENT_ID,
            "title": "Pedido para llevar",
            "notes": "Sin cebolla",
            "items": [
                {"description": "Hamburguesa", "quantity": 2, "unit_price": 120},
                {"description": "Refresco", "quantity": 1, "unit_price": 40},
            ],
        },
    )
    assert created.status_code == 201
    return created.json()


def _advance(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    order_id: str,
    *statuses: str,
) -> None:
    for value in statuses:
        response = client.patch(
            f"{business_url}/orders/{order_id}/status",
            headers=owner_headers,
            json={"status": value},
        )
        assert response.status_code == 200


def test_consulta_publica_devuelve_pedido_y_conceptos(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    seeded: str,
) -> None:
    _enable_module(seeded)
    order = _create_order(client, owner_headers, business_url)

    response = client.get(f"{PUBLIC_BASE}/{order['public_token']}")

    assert response.status_code == 200
    body = response.json()
    assert body["business_name"] == "Barbería Test"
    assert body["title"] == "Pedido para llevar"
    assert body["client_name"] == "Cliente Uno"
    assert body["status"] == "pendiente"
    assert body["total"] == 280
    assert [item["total"] for item in body["items"]] == [240, 40]
    assert body["can_cancel"] is True


def test_cliente_cancela_pedido_pendiente_y_se_ve_en_la_app(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    seeded: str,
) -> None:
    _enable_module(seeded)
    order = _create_order(client, owner_headers, business_url)

    response = client.post(f"{PUBLIC_BASE}/{order['public_token']}/cancel")
    detail = client.get(
        f"{business_url}/orders/{order['id']}", headers=owner_headers
    )

    assert response.status_code == 200
    assert response.json()["status"] == "cancelado"
    assert response.json()["can_cancel"] is False
    assert detail.status_code == 200
    assert detail.json()["status"] == "cancelado"


def test_no_se_cancela_cuando_ya_esta_en_preparacion(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    seeded: str,
) -> None:
    _enable_module(seeded)
    order = _create_order(client, owner_headers, business_url)
    _advance(
        client, owner_headers, business_url, order["id"], "confirmado", "en_preparacion"
    )

    read = client.get(f"{PUBLIC_BASE}/{order['public_token']}")
    cancel = client.post(f"{PUBLIC_BASE}/{order['public_token']}/cancel")

    assert read.status_code == 200
    assert read.json()["status"] == "en_preparacion"
    assert read.json()["can_cancel"] is False
    assert cancel.status_code == 409
    assert cancel.json()["detail"] == "Este pedido ya no se puede cancelar"


def test_token_desconocido_y_negocio_equivocado_devuelven_404(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    seeded: str,
) -> None:
    _enable_module(seeded)
    order = _create_order(client, owner_headers, business_url)

    unknown = client.get(f"{PUBLIC_BASE}/token-que-no-existe")
    other_business = client.get(
        f"/api/v1/public/otro-negocio/orders/{order['public_token']}"
    )

    assert unknown.status_code == 404
    assert other_business.status_code == 404


def test_sin_modulo_habilitado_no_se_expone_el_enlace(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    seeded: str,
) -> None:
    _enable_module(seeded)
    order = _create_order(client, owner_headers, business_url)
    _enable_module(seeded, False)

    response = client.get(f"{PUBLIC_BASE}/{order['public_token']}")

    assert response.status_code == 404


def test_pagina_publica_se_sirve_sin_sesion(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    seeded: str,
) -> None:
    _enable_module(seeded)
    order = _create_order(client, owner_headers, business_url)

    response = client.get(f"/p/{SLUG}/{order['public_token']}")

    assert response.status_code == 200
    assert response.headers["content-type"].startswith("text/html")
    assert "Barbería Test" in response.text
    assert order["public_token"] in response.text
