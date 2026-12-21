"""Creación, edición, estados y permisos de pedidos."""

from __future__ import annotations

import uuid

import psycopg
from fastapi.testclient import TestClient

from tests.api.conftest import BUSINESS_ID, CLIENT_ID


def _create(client: TestClient, headers: dict[str, str], business_url: str):
    return client.post(
        f"{business_url}/orders",
        headers=headers,
        json={
            "client_id": CLIENT_ID,
            "title": "Pedido para llevar",
            "notes": "Sin cebolla",
            "items": [
                {"description": "Hamburguesa", "quantity": 2, "unit_price": 120},
                {"description": "Refresco", "quantity": 1.5, "unit_price": 40},
            ],
        },
    )


def _status(client, headers, business_url, order_id, value):
    return client.patch(
        f"{business_url}/orders/{order_id}/status",
        headers=headers,
        json={"status": value},
    )


def test_el_modulo_requiere_activacion_del_negocio(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
) -> None:
    response = client.get(f"{business_url}/orders", headers=owner_headers)

    assert response.status_code == 403
    assert response.json()["detail"] == (
        "Activa este módulo en la configuración del negocio"
    )


def test_crear_pedido_guarda_cliente_y_calcula_total(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    postgres_uri: str,
) -> None:
    _enable_orders(postgres_uri)

    response = _create(client, owner_headers, business_url)

    assert response.status_code == 201
    body = response.json()
    assert body["client_name"] == "Cliente Uno"
    assert body["client_phone"] == "50588880000"
    assert body["status"] == "pendiente"
    assert body["currency"] == "NIO"
    assert body["public_token"]
    assert body["total"] == 300
    assert [item["total"] for item in body["items"]] == [240, 60]


def test_editar_pedido_pendiente_reemplaza_conceptos(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    postgres_uri: str,
) -> None:
    _enable_orders(postgres_uri)
    created = _create(client, owner_headers, business_url).json()

    response = client.put(
        f"{business_url}/orders/{created['id']}",
        headers=owner_headers,
        json={
            "client_id": CLIENT_ID,
            "title": "Pedido actualizado",
            "items": [{"description": "Pizza", "quantity": 1, "unit_price": 180}],
        },
    )

    assert response.status_code == 200
    assert response.json()["title"] == "Pedido actualizado"
    assert response.json()["total"] == 180
    assert len(response.json()["items"]) == 1


def test_transiciones_de_estado_y_bloqueo_de_edicion(
    client: TestClient,
    owner_headers: dict[str, str],
    business_url: str,
    postgres_uri: str,
) -> None:
    _enable_orders(postgres_uri)
    created = _create(client, owner_headers, business_url).json()
    order_id = created["id"]

    skipped = _status(client, owner_headers, business_url, order_id, "listo")
    confirmed = _status(client, owner_headers, business_url, order_id, "confirmado")
    preparing = _status(
        client, owner_headers, business_url, order_id, "en_preparacion"
    )
    update = client.put(
        f"{business_url}/orders/{order_id}",
        headers=owner_headers,
        json={
            "client_id": CLIENT_ID,
            "title": "Ya no editable",
            "items": [{"description": "Plato", "quantity": 1, "unit_price": 1}],
        },
    )
    ready = _status(client, owner_headers, business_url, order_id, "listo")
    delivered = _status(client, owner_headers, business_url, order_id, "entregado")
    cancelled = _status(client, owner_headers, business_url, order_id, "cancelado")

    assert skipped.status_code == 409
    assert confirmed.status_code == 200
    assert preparing.status_code == 200
    assert update.status_code == 409
    assert ready.status_code == 200
    assert delivered.status_code == 200
    assert cancelled.status_code == 409


def test_listado_filtra_por_estado_y_detalle_aisla_negocio(
    client: TestClient,
    owner_headers: dict[str, str],
    outsider_headers: dict[str, str],
    business_url: str,
    postgres_uri: str,
) -> None:
    _enable_orders(postgres_uri)
    created = _create(client, owner_headers, business_url).json()
    listed = client.get(
        f"{business_url}/orders?status=pendiente",
        headers=owner_headers,
    )
    missing = client.get(
        f"{business_url}/orders/{created['id']}",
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
    _enable_orders(postgres_uri)
    no_items = client.post(
        f"{business_url}/orders",
        headers=owner_headers,
        json={
            "client_id": CLIENT_ID,
            "title": "Vacío",
            "items": [],
        },
    )
    missing_client = client.post(
        f"{business_url}/orders",
        headers=owner_headers,
        json={
            "client_id": str(uuid.uuid4()),
            "title": "Cliente inexistente",
            "items": [{"description": "Plato", "quantity": 1, "unit_price": 1}],
        },
    )

    assert no_items.status_code == 422
    assert missing_client.status_code == 404


def _enable_orders(postgres_uri: str) -> None:
    with psycopg.connect(postgres_uri, autocommit=True) as conn:
        conn.execute(
            """
            insert into public.business_features (business_id, feature_code, enabled)
            values (%s, 'orders', true)
            on conflict (business_id, feature_code) do update set enabled = true
            """,
            (BUSINESS_ID,),
        )
