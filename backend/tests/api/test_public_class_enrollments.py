"""Enlace público de inscripciones a clases: consultar y cancelar."""

from __future__ import annotations

from datetime import datetime, timedelta

import psycopg
import pytest
from fastapi.testclient import TestClient

from app.core.ratelimit import BOOKING_LIMITER, READ_LIMITER
from tests.api.conftest import BUSINESS_ID, CLIENT_ID

SLUG = "barberia-test"
PUBLIC_BASE = f"/api/v1/public/{SLUG}/class-enrollments"
BASE = f"/api/v1/businesses/{BUSINESS_ID}/group-classes"


@pytest.fixture(autouse=True)
def reset_limiters() -> None:
    BOOKING_LIMITER.reset()
    READ_LIMITER.reset()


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


def _create_enrollment(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> dict:
    _enable_module(postgres_uri)
    day = (datetime.now() + timedelta(days=3)).date().isoformat()
    created_class = client.post(
        BASE,
        headers=owner_headers,
        json={
            "name": "Yoga",
            "instructor": "Ana",
            "starts_at": f"{day}T09:00:00-06:00",
            "ends_at": f"{day}T10:00:00-06:00",
            "capacity": 10,
            "price": 200,
        },
    )
    assert created_class.status_code == 201
    enrollment = client.post(
        f"{BASE}/{created_class.json()['id']}/enrollments",
        headers=owner_headers,
        json={"client_id": CLIENT_ID},
    )
    assert enrollment.status_code == 201
    return enrollment.json()


def test_consulta_publica_devuelve_inscripcion(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    enrollment = _create_enrollment(client, owner_headers, postgres_uri)

    response = client.get(f"{PUBLIC_BASE}/{enrollment['public_token']}")

    assert response.status_code == 200
    body = response.json()
    assert body["business_name"] == "Barbería Test"
    assert body["class_name"] == "Yoga"
    assert body["instructor"] == "Ana"
    assert body["client_name"] == "Cliente Uno"
    assert body["status"] == "inscrita"
    assert body["can_cancel"] is True


def test_cliente_cancela_inscripcion_y_se_ve_en_la_app(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    enrollment = _create_enrollment(client, owner_headers, postgres_uri)
    class_id = enrollment["class_id"]

    response = client.post(
        f"{PUBLIC_BASE}/{enrollment['public_token']}/cancel"
    )
    list_url = f"{BASE}/{class_id}/enrollments"
    listed = client.get(list_url, headers=owner_headers)

    assert response.status_code == 200
    assert response.json()["status"] == "cancelada"
    assert response.json()["can_cancel"] is False
    assert listed.json()[0]["status"] == "cancelada"


def test_no_se_cancela_asistencia_registrada(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    enrollment = _create_enrollment(client, owner_headers, postgres_uri)
    client.patch(
        f"{BASE}/{enrollment['class_id']}/enrollments/"
        f"{enrollment['id']}/status",
        headers=owner_headers,
        json={"status": "asistio"},
    )

    read = client.get(f"{PUBLIC_BASE}/{enrollment['public_token']}")
    cancel = client.post(
        f"{PUBLIC_BASE}/{enrollment['public_token']}/cancel"
    )

    assert read.status_code == 200
    assert read.json()["status"] == "asistio"
    assert read.json()["can_cancel"] is False
    assert cancel.status_code == 409
    assert cancel.json()["detail"] == "Esta inscripción ya no se puede cancelar"


def test_token_desconocido_y_negocio_equivocado_devuelven_404(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    enrollment = _create_enrollment(client, owner_headers, postgres_uri)

    unknown = client.get(f"{PUBLIC_BASE}/token-que-no-existe")
    other_business = client.get(
        f"/api/v1/public/otro-negocio/class-enrollments/"
        f"{enrollment['public_token']}"
    )

    assert unknown.status_code == 404
    assert other_business.status_code == 404


def test_sin_modulo_habilitado_no_se_expone_el_enlace(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    enrollment = _create_enrollment(client, owner_headers, postgres_uri)
    _enable_module(postgres_uri, False)

    response = client.get(f"{PUBLIC_BASE}/{enrollment['public_token']}")

    assert response.status_code == 404


def test_pagina_publica_se_sirve_sin_sesion(
    client: TestClient,
    owner_headers: dict[str, str],
    postgres_uri: str,
) -> None:
    enrollment = _create_enrollment(client, owner_headers, postgres_uri)

    response = client.get(f"/c/{SLUG}/{enrollment['public_token']}")

    assert response.status_code == 200
    assert response.headers["content-type"].startswith("text/html")
    assert "Barbería Test" in response.text
    assert enrollment["public_token"] in response.text
