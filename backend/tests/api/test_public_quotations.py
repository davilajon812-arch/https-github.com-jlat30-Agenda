"""Enlace público de cotizaciones: consultar, aceptar y rechazar sin cuenta."""

from __future__ import annotations

import psycopg
import pytest
from fastapi.testclient import TestClient

from app.core.ratelimit import BOOKING_LIMITER, READ_LIMITER
from tests.api.conftest import BUSINESS_ID, CLIENT_ID

SLUG = "barberia-test"
PUBLIC_BASE = f"/api/v1/public/{SLUG}/quotations"
OWNER_AUTH_URL_ID = BUSINESS_ID


@pytest.fixture(autouse=True)
def reset_limiters() -> None:
    BOOKING_LIMITER.reset()
    READ_LIMITER.reset()


def _enable_module(seeded: str, enabled: bool = True) -> None:
    with psycopg.connect(seeded, autocommit=True) as conn:
        conn.execute(
            """
            insert into public.business_features (business_id, feature_code, enabled)
            values (%s, 'quotations', %s)
            on conflict (business_id, feature_code) do update
                set enabled = excluded.enabled
            """,
            (OWNER_AUTH_URL_ID, enabled),
        )


def _create_quotation(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    *,
    send: bool = True,
    valid_until: str | None = None,
) -> dict:
    payload: dict[str, object] = {
        "client_id": CLIENT_ID,
        "title": "Reparación de motor",
        "items": [
            {"description": "Diagnóstico", "quantity": 1, "unit_price": 25},
            {"description": "Mano de obra", "quantity": 2.5, "unit_price": 100},
        ],
    }
    if valid_until is not None:
        payload["valid_until"] = valid_until
    created = client.post(
        f"{business_url}/quotations", headers=owner_headers, json=payload
    )
    assert created.status_code == 201
    quotation = created.json()
    if send:
        sent = client.patch(
            f"{business_url}/quotations/{quotation['id']}/status",
            headers=owner_headers,
            json={"status": "enviada"},
        )
        assert sent.status_code == 200
        quotation = sent.json()
    return quotation


def test_consulta_publica_devuelve_cotizacion_y_conceptos(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    seeded: str,
) -> None:
    _enable_module(seeded)
    quotation = _create_quotation(client, owner_headers, business_url)

    response = client.get(f"{PUBLIC_BASE}/{quotation['public_token']}")

    assert response.status_code == 200
    body = response.json()
    assert body["business_name"] == "Barbería Test"
    assert body["title"] == "Reparación de motor"
    assert body["client_name"] == "Cliente Uno"
    assert body["status"] == "enviada"
    assert body["total"] == 275
    assert [item["total"] for item in body["items"]] == [25, 250]
    assert body["can_respond"] is True
    assert body["expired"] is False


def test_aceptar_cambia_el_estado_y_se_ve_en_la_app(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    seeded: str,
) -> None:
    _enable_module(seeded)
    quotation = _create_quotation(client, owner_headers, business_url)

    response = client.post(
        f"{PUBLIC_BASE}/{quotation['public_token']}/accept"
    )
    detail = client.get(
        f"{business_url}/quotations/{quotation['id']}", headers=owner_headers
    )

    assert response.status_code == 200
    assert response.json()["status"] == "aceptada"
    assert response.json()["can_respond"] is False
    assert detail.status_code == 200
    assert detail.json()["status"] == "aceptada"


def test_rechazar_cambia_el_estado(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    seeded: str,
) -> None:
    _enable_module(seeded)
    quotation = _create_quotation(client, owner_headers, business_url)

    response = client.post(
        f"{PUBLIC_BASE}/{quotation['public_token']}/reject"
    )

    assert response.status_code == 200
    assert response.json()["status"] == "rechazada"


def test_no_se_puede_responder_dos_veces(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    seeded: str,
) -> None:
    _enable_module(seeded)
    quotation = _create_quotation(client, owner_headers, business_url)
    token = quotation["public_token"]

    accepted = client.post(f"{PUBLIC_BASE}/{token}/accept")
    rejected = client.post(f"{PUBLIC_BASE}/{token}/reject")
    detail = client.get(
        f"{business_url}/quotations/{quotation['id']}", headers=owner_headers
    )

    assert accepted.status_code == 200
    assert rejected.status_code == 409
    assert rejected.json()["detail"] == (
        "Esta cotización ya no se puede responder"
    )
    assert detail.json()["status"] == "aceptada"


def test_cotizacion_vencida_no_se_puede_responder(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    seeded: str,
) -> None:
    _enable_module(seeded)
    quotation = _create_quotation(
        client,
        owner_headers,
        business_url,
        valid_until="2020-01-01",
    )
    token = quotation["public_token"]

    read = client.get(f"{PUBLIC_BASE}/{token}")
    accepted = client.post(f"{PUBLIC_BASE}/{token}/accept")

    assert read.status_code == 200
    assert read.json()["expired"] is True
    assert read.json()["can_respond"] is False
    assert accepted.status_code == 409
    assert accepted.json()["detail"] == "Esta cotización está vencida"


def test_borrador_no_se_responde_publicamente(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    seeded: str,
) -> None:
    _enable_module(seeded)
    quotation = _create_quotation(
        client, owner_headers, business_url, send=False
    )
    token = quotation["public_token"]

    read = client.get(f"{PUBLIC_BASE}/{token}")
    accepted = client.post(f"{PUBLIC_BASE}/{token}/accept")

    assert read.status_code == 200
    assert read.json()["status"] == "borrador"
    assert read.json()["can_respond"] is False
    assert accepted.status_code == 409


def test_token_desconocido_y_negocio_equivocado_devuelven_404(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    seeded: str,
) -> None:
    _enable_module(seeded)
    quotation = _create_quotation(client, owner_headers, business_url)

    unknown = client.get(f"{PUBLIC_BASE}/token-que-no-existe")
    other_business = client.get(
        f"/api/v1/public/otro-negocio/quotations/{quotation['public_token']}"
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
    quotation = _create_quotation(client, owner_headers, business_url)
    _enable_module(seeded, False)

    response = client.get(f"{PUBLIC_BASE}/{quotation['public_token']}")

    assert response.status_code == 404


def test_pagina_publica_se_sirve_sin_sesion(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    seeded: str,
) -> None:
    _enable_module(seeded)
    quotation = _create_quotation(client, owner_headers, business_url)

    response = client.get(f"/q/{SLUG}/{quotation['public_token']}")

    assert response.status_code == 200
    assert response.headers["content-type"].startswith("text/html")
    assert "Barbería Test" in response.text
    assert quotation["public_token"] in response.text
    assert 'id="print-quote"' in response.text
    assert "window.print()" in response.text
