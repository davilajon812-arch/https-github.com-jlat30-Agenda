"""Clases grupales, cupos, inscripciones y estados."""

from __future__ import annotations

from datetime import datetime, timedelta

import psycopg
from fastapi.testclient import TestClient

from tests.api.conftest import BUSINESS_ID, CLIENT_ID, OTHER_CLIENT_ID

BASE = f"/api/v1/businesses/{BUSINESS_ID}"
CLASSES_URL = f"{BASE}/group-classes"


def _enable_module(seeded: str, enabled: bool = True) -> None:
    with psycopg.connect(seeded, autocommit=True) as conn:
        conn.execute(
            """
            insert into public.business_features (business_id, feature_code, enabled)
            values (%s, 'group_classes', %s)
            on conflict (business_id, feature_code) do update
                set enabled = excluded.enabled
            """,
            (BUSINESS_ID, enabled),
        )


def _range(hour_from: int, hour_to: int, days: int = 3) -> tuple[str, str]:
    day = (datetime.now() + timedelta(days=days)).date().isoformat()
    return (
        f"{day}T{hour_from:02d}:00:00-06:00",
        f"{day}T{hour_to:02d}:00:00-06:00",
    )


def _create_class(
    client: TestClient,
    headers: dict[str, str],
    *,
    capacity: int = 10,
    days: int = 3,
    name: str = "Yoga",
) -> dict:
    starts_at, ends_at = _range(9, 10, days)
    response = client.post(
        CLASSES_URL,
        headers=headers,
        json={
            "name": name,
            "description": "Clase para principiantes",
            "instructor": "Ana",
            "starts_at": starts_at,
            "ends_at": ends_at,
            "capacity": capacity,
            "price": 200,
        },
    )
    assert response.status_code == 201
    return response.json()


def _enroll(
    client: TestClient,
    headers: dict[str, str],
    class_id: str,
    client_id: str = CLIENT_ID,
):
    return client.post(
        f"{CLASSES_URL}/{class_id}/enrollments",
        headers=headers,
        json={"client_id": client_id},
    )


def test_el_modulo_requiere_activacion_del_negocio(
    client: TestClient,
    owner_headers: dict[str, str],
) -> None:
    response = client.get(CLASSES_URL, headers=owner_headers)

    assert response.status_code == 403
    assert response.json()["detail"] == (
        "Activa este módulo en la configuración del negocio"
    )


def test_crear_clase_e_inscribir_cliente(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    created = _create_class(client, owner_headers)

    enrolled = _enroll(client, owner_headers, created["id"])
    detail = client.get(
        f"{CLASSES_URL}/{created['id']}", headers=owner_headers
    )

    assert created["currency"] == "NIO"
    assert created["enrolled_count"] == 0
    assert enrolled.status_code == 201
    body = enrolled.json()
    assert body["client_name"] == "Cliente Uno"
    assert body["client_phone"] == "50588880000"
    assert body["status"] == "inscrita"
    assert body["public_token"]
    assert detail.json()["enrolled_count"] == 1


def test_controla_cupo_y_duplicados(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    created = _create_class(client, owner_headers, capacity=1)

    first = _enroll(client, owner_headers, created["id"])
    duplicate = _enroll(client, owner_headers, created["id"])
    full = _enroll(client, owner_headers, created["id"], OTHER_CLIENT_ID)

    assert first.status_code == 201
    assert duplicate.status_code == 409
    assert duplicate.json()["detail"] == (
        "El cliente ya está inscrito en esta clase"
    )
    assert full.status_code == 409
    assert full.json()["detail"] == "La clase ya alcanzó su cupo"


def test_asistencia_cancelacion_y_reinscripcion(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    created = _create_class(client, owner_headers)
    enrollment = _enroll(client, owner_headers, created["id"]).json()
    status_url = (
        f"{CLASSES_URL}/{created['id']}/enrollments/{enrollment['id']}/status"
    )

    attended = client.patch(
        status_url, headers=owner_headers, json={"status": "asistio"}
    )
    cancel_after = client.patch(
        status_url, headers=owner_headers, json={"status": "cancelada"}
    )

    assert attended.status_code == 200
    assert attended.json()["status"] == "asistio"
    assert cancel_after.status_code == 409
    assert cancel_after.json()["detail"] == (
        "El estado de esta inscripción ya no se puede cambiar"
    )

    other = _create_class(client, owner_headers, name="Pilates")
    second = _enroll(client, owner_headers, other["id"]).json()
    cancelled = client.patch(
        f"{CLASSES_URL}/{other['id']}/enrollments/{second['id']}/status",
        headers=owner_headers,
        json={"status": "cancelada"},
    )
    again = _enroll(client, owner_headers, other["id"])

    assert cancelled.status_code == 200
    assert cancelled.json()["status"] == "cancelada"
    assert again.status_code == 201


def test_no_se_inscribe_en_clase_terminada_ni_desactivada(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    past = _create_class(client, owner_headers, days=-2, name="Pasada")
    current = _create_class(client, owner_headers, name="Futura")
    client.delete(f"{CLASSES_URL}/{current['id']}", headers=owner_headers)

    past_enroll = _enroll(client, owner_headers, past["id"])
    inactive_enroll = _enroll(client, owner_headers, current["id"])

    assert past_enroll.status_code == 409
    assert past_enroll.json()["detail"] == "La clase ya terminó"
    assert inactive_enroll.status_code == 409
    assert inactive_enroll.json()["detail"] == "La clase está desactivada"


def test_cupo_no_baja_de_inscripciones_actuales(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    created = _create_class(client, owner_headers, capacity=3)
    _enroll(client, owner_headers, created["id"])
    _enroll(client, owner_headers, created["id"], OTHER_CLIENT_ID)

    lowered = client.patch(
        f"{CLASSES_URL}/{created['id']}",
        headers=owner_headers,
        json={"capacity": 1},
    )
    raised = client.patch(
        f"{CLASSES_URL}/{created['id']}",
        headers=owner_headers,
        json={"capacity": 5},
    )

    assert lowered.status_code == 409
    assert lowered.json()["detail"] == (
        "El cupo no puede ser menor que las inscripciones actuales"
    )
    assert raised.status_code == 200
    assert raised.json()["capacity"] == 5


def test_listado_filtra_inactivas_y_aisla_negocio(
    client: TestClient,
    owner_headers: dict[str, str],
    outsider_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    created = _create_class(client, owner_headers)
    other = _create_class(client, owner_headers, name="Pilates", days=4)
    client.delete(f"{CLASSES_URL}/{other['id']}", headers=owner_headers)

    active = client.get(CLASSES_URL, headers=owner_headers)
    all_classes = client.get(
        f"{CLASSES_URL}?include_inactive=true", headers=owner_headers
    )
    outsider = client.get(
        f"{CLASSES_URL}/{created['id']}", headers=outsider_headers
    )

    assert [item["id"] for item in active.json()] == [created["id"]]
    assert len(all_classes.json()) == 2
    assert outsider.status_code == 404


def test_rango_invalido_se_rechaza(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    _enable_module(postgres_uri)
    starts_at, ends_at = _range(11, 9)
    response = client.post(
        CLASSES_URL,
        headers=owner_headers,
        json={
            "name": "Mala",
            "starts_at": starts_at,
            "ends_at": ends_at,
            "capacity": 5,
            "price": 0,
        },
    )

    assert response.status_code == 422
    assert response.json()["detail"] == "ends_at debe ser posterior a starts_at"
