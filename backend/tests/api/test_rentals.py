"""Recursos alquilables, reservas, choques de horario y estados."""

from __future__ import annotations

from datetime import datetime, timedelta

import psycopg
from fastapi.testclient import TestClient

from tests.api.conftest import BUSINESS_ID, CLIENT_ID

BASE = f"/api/v1/businesses/{BUSINESS_ID}"
RESOURCES_URL = f"{BASE}/rental-resources"
BOOKINGS_URL = f"{BASE}/rental-bookings"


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


def _future_day(days: int = 3) -> str:
    return (datetime.now() + timedelta(days=days)).date().isoformat()


def _range(hour_from: int, hour_to: int, days: int = 3) -> tuple[str, str]:
    day = _future_day(days)
    return (
        f"{day}T{hour_from:02d}:00:00-06:00",
        f"{day}T{hour_to:02d}:00:00-06:00",
    )


def _create_resource(
    client: TestClient, headers: dict[str, str], name: str = "Cancha 1"
) -> dict:
    response = client.post(
        RESOURCES_URL,
        headers=headers,
        json={"name": name, "description": "Techada", "price": 300},
    )
    assert response.status_code == 201
    return response.json()


def _book(
    client: TestClient,
    headers: dict[str, str],
    resource_id: str,
    hour_from: int,
    hour_to: int,
    days: int = 3,
    total: float = 300,
):
    starts_at, ends_at = _range(hour_from, hour_to, days)
    return client.post(
        BOOKINGS_URL,
        headers=headers,
        json={
            "client_id": CLIENT_ID,
            "resource_id": resource_id,
            "starts_at": starts_at,
            "ends_at": ends_at,
            "total": total,
        },
    )


def test_el_modulo_requiere_activacion_del_negocio(
    client: TestClient,
    owner_headers: dict[str, str],
) -> None:
    response = client.get(RESOURCES_URL, headers=owner_headers)

    assert response.status_code == 403
    assert response.json()["detail"] == (
        "Activa este módulo en la configuración del negocio"
    )


def test_crear_recurso_y_alquiler_guarda_instantanea(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    resource = _create_resource(client, owner_headers)

    response = _book(client, owner_headers, resource["id"], 9, 11)

    assert response.status_code == 201
    body = response.json()
    assert body["resource_name"] == "Cancha 1"
    assert body["client_name"] == "Cliente Uno"
    assert body["client_phone"] == "50588880000"
    assert body["status"] == "pendiente"
    assert body["currency"] == "NIO"
    assert body["total"] == 300
    assert body["public_token"]


def test_rechaza_choque_de_horario_en_el_mismo_recurso(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    resource = _create_resource(client, owner_headers)
    first = _book(client, owner_headers, resource["id"], 9, 11)
    overlapping = _book(client, owner_headers, resource["id"], 10, 12)
    adjacent = _book(client, owner_headers, resource["id"], 11, 12)

    assert first.status_code == 201
    assert overlapping.status_code == 409
    assert overlapping.json()["detail"] == (
        "El recurso ya está alquilado en ese horario"
    )
    assert adjacent.status_code == 201


def test_recurso_de_otro_negocio_no_se_encuentra(
    client: TestClient,
    owner_headers: dict[str, str],
    outsider_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    resource = _create_resource(client, owner_headers)
    booking = _book(client, owner_headers, resource["id"], 9, 11).json()

    outsider_booking = client.get(
        f"{BOOKINGS_URL}/{booking['id']}", headers=outsider_headers
    )
    patch_resource = client.patch(
        f"{RESOURCES_URL}/{resource['id']}",
        headers=owner_headers,
        json={"price": 350},
    )

    assert outsider_booking.status_code == 404
    assert patch_resource.status_code == 200
    assert patch_resource.json()["price"] == 350


def test_transiciones_de_estado_y_bloqueo_de_edicion(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    resource = _create_resource(client, owner_headers)
    booking = _book(client, owner_headers, resource["id"], 9, 11).json()
    booking_url = f"{BOOKINGS_URL}/{booking['id']}"

    def status(value: str):
        return client.patch(
            f"{booking_url}/status",
            headers=owner_headers,
            json={"status": value},
        )

    skipped = status("entregada")
    confirmed = status("confirmada")
    delivered = status("entregada")
    edit = client.put(
        booking_url,
        headers=owner_headers,
        json={
            "client_id": CLIENT_ID,
            "resource_id": resource["id"],
            "starts_at": _range(15, 16)[0],
            "ends_at": _range(15, 16)[1],
            "total": 100,
        },
    )
    returned = status("devuelta")
    cancelled = status("cancelada")

    assert skipped.status_code == 409
    assert confirmed.status_code == 200
    assert delivered.status_code == 200
    assert edit.status_code == 409
    assert returned.status_code == 200
    assert returned.json()["status"] == "devuelta"
    assert cancelled.status_code == 409


def test_listado_filtra_por_estado_y_edita_pendiente(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    resource = _create_resource(client, owner_headers)
    booking = _book(client, owner_headers, resource["id"], 9, 11).json()
    booking_url = f"{BOOKINGS_URL}/{booking['id']}"

    updated = client.put(
        booking_url,
        headers=owner_headers,
        json={
            "client_id": CLIENT_ID,
            "resource_id": resource["id"],
            "starts_at": _range(14, 16)[0],
            "ends_at": _range(14, 16)[1],
            "total": 450,
        },
    )
    listed = client.get(f"{BOOKINGS_URL}?status=pendiente", headers=owner_headers)

    assert updated.status_code == 200
    assert updated.json()["total"] == 450
    assert [item["id"] for item in listed.json()] == [booking["id"]]


def test_recurso_desactivado_no_se_alquila(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    resource = _create_resource(client, owner_headers)
    removed = client.delete(
        f"{RESOURCES_URL}/{resource['id']}", headers=owner_headers
    )
    response = _book(client, owner_headers, resource["id"], 9, 11)

    assert removed.status_code == 204
    assert response.status_code == 409
    assert response.json()["detail"] == "El recurso está desactivado"


def test_rango_invalido_se_rechaza(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    resource = _create_resource(client, owner_headers)
    response = _book(client, owner_headers, resource["id"], 11, 9)

    assert response.status_code == 422
    assert response.json()["detail"] == "ends_at debe ser posterior a starts_at"
