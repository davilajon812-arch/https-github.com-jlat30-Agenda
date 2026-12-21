"""Creación, edición, estados y permisos de cotizaciones."""

from __future__ import annotations

import uuid

import psycopg
from fastapi.testclient import TestClient

from tests.api.conftest import BUSINESS_ID, CLIENT_ID


def _create(client: TestClient, headers: dict[str, str], business_url: str):
    return client.post(
        f"{business_url}/quotations",
        headers=headers,
        json={
            "client_id": CLIENT_ID,
            "title": "Reparación de motor",
            "notes": "Válida por 30 días",
            "valid_until": "2027-01-20",
            "items": [
                {
                    "description": "Diagnóstico",
                    "quantity": 1,
                    "unit_price": 25,
                },
                {
                    "description": "Mano de obra",
                    "quantity": 2.5,
                    "unit_price": 100,
                },
            ],
        },
    )


def test_el_modulo_requiere_activacion_del_negocio(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
) -> None:
    response = client.get(f"{business_url}/quotations", headers=owner_headers)

    assert response.status_code == 403
    assert response.json()["detail"] == (
        "Activa este módulo en la configuración del negocio"
    )


def test_crear_cotizacion_guarda_cliente_y_calcula_total(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    postgres_uri: str,
) -> None:
    _enable_quotations(postgres_uri)

    response = _create(client, owner_headers, business_url)

    assert response.status_code == 201
    body = response.json()
    assert body["client_name"] == "Cliente Uno"
    assert body["client_phone"] == "50588880000"
    assert body["status"] == "borrador"
    assert body["currency"] == "NIO"
    assert body["total"] == 275
    assert [item["total"] for item in body["items"]] == [25, 250]
    assert body["valid_until"] == "2027-01-20"


def test_editar_borrador_reemplaza_conceptos(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    postgres_uri: str,
) -> None:
    _enable_quotations(postgres_uri)
    created = _create(client, owner_headers, business_url).json()

    response = client.put(
        f"{business_url}/quotations/{created['id']}",
        headers=owner_headers,
        json={
            "client_id": CLIENT_ID,
            "title": "Reparación actualizada",
            "items": [
                {
                    "description": "Refacción",
                    "quantity": 3,
                    "unit_price": 40,
                }
            ],
        },
    )

    assert response.status_code == 200
    assert response.json()["title"] == "Reparación actualizada"
    assert response.json()["total"] == 120
    assert len(response.json()["items"]) == 1


def test_instantanea_del_cliente_se_conserva_si_borran_su_ficha(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    postgres_uri: str,
) -> None:
    _enable_quotations(postgres_uri)
    client_id = str(uuid.uuid4())
    with psycopg.connect(postgres_uri, autocommit=True) as conn:
        conn.execute(
            """
            insert into public.clients (id, business_id, full_name, phone)
            values (%s, %s, 'Cliente Temporal', '50599990000')
            """,
            (client_id, BUSINESS_ID),
        )

    response = client.post(
        f"{business_url}/quotations",
        headers=owner_headers,
        json={
            "client_id": client_id,
            "title": "Trabajo temporal",
            "items": [{"description": "Revisión", "quantity": 1, "unit_price": 30}],
        },
    )
    quotation_id = response.json()["id"]
    with psycopg.connect(postgres_uri, autocommit=True) as conn:
        conn.execute("delete from public.clients where id = %s", (client_id,))

    detail = client.get(
        f"{business_url}/quotations/{quotation_id}",
        headers=owner_headers,
    )

    assert response.status_code == 201
    assert detail.status_code == 200
    assert detail.json()["client_id"] is None
    assert detail.json()["client_name"] == "Cliente Temporal"
    assert detail.json()["client_phone"] == "50599990000"


def test_transiciones_de_estado_y_bloqueo_de_edicion_tras_enviar(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    postgres_uri: str,
) -> None:
    _enable_quotations(postgres_uri)
    created = _create(client, owner_headers, business_url).json()
    quotation_url = f"{business_url}/quotations/{created['id']}"

    sent = client.patch(
        f"{quotation_url}/status",
        headers=owner_headers,
        json={"status": "enviada"},
    )
    accepted = client.patch(
        f"{quotation_url}/status",
        headers=owner_headers,
        json={"status": "aceptada"},
    )
    rejected = client.patch(
        f"{quotation_url}/status",
        headers=owner_headers,
        json={"status": "rechazada"},
    )
    update = client.put(
        quotation_url,
        headers=owner_headers,
        json={
            "client_id": CLIENT_ID,
            "title": "Ya no editable",
            "items": [{"description": "Servicio", "quantity": 1, "unit_price": 1}],
        },
    )

    assert sent.status_code == 200
    assert sent.json()["status"] == "enviada"
    assert accepted.status_code == 200
    assert accepted.json()["status"] == "aceptada"
    assert rejected.status_code == 409
    assert update.status_code == 409


def test_listado_filtra_por_estado_y_detalle_aisla_negocio(
    client: TestClient,
    owner_headers: dict[str, str],
    outsider_headers: dict[str, str],
    business_url: str,
    postgres_uri: str,
) -> None:
    _enable_quotations(postgres_uri)
    created = _create(client, owner_headers, business_url).json()
    listed = client.get(
        f"{business_url}/quotations?status=borrador",
        headers=owner_headers,
    )
    missing = client.get(
        f"{business_url}/quotations/{created['id']}",
        headers=outsider_headers,
    )

    assert listed.status_code == 200
    assert [item["id"] for item in listed.json()] == [created["id"]]
    assert missing.status_code == 404


def test_rechaza_cliente_inexistente_o_sin_conceptos(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    postgres_uri: str,
) -> None:
    _enable_quotations(postgres_uri)
    no_items = client.post(
        f"{business_url}/quotations",
        headers=owner_headers,
        json={
            "client_id": CLIENT_ID,
            "title": "Vacía",
            "items": [],
        },
    )
    missing_client = client.post(
        f"{business_url}/quotations",
        headers=owner_headers,
        json={
            "client_id": str(uuid.uuid4()),
            "title": "Cliente inexistente",
            "items": [{"description": "Servicio", "quantity": 1, "unit_price": 1}],
        },
    )

    assert no_items.status_code == 422
    assert missing_client.status_code == 404


def _enable_quotations(postgres_uri: str) -> None:
    with psycopg.connect(postgres_uri, autocommit=True) as conn:
        conn.execute(
            """
            insert into public.business_features (business_id, feature_code, enabled)
            values (%s, 'quotations', true)
            on conflict (business_id, feature_code) do update set enabled = true
            """,
            (BUSINESS_ID,),
        )
