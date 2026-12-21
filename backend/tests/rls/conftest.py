"""Infraestructura para probar las políticas de Row Level Security.

Dos modos:
* `SUPABASE_DB_URL` definido: usa la base de Supabase indicada (las migraciones
  deben estar aplicadas) y limpia los datos de prueba al terminar.
* Sin esa variable: levanta un Postgres embebido (paquete `pgserver`), crea un
  esquema `auth` mínimo compatible con Supabase y aplica las migraciones. Así
  las políticas se prueban en local y en CI sin depender de la nube.
"""

from __future__ import annotations

import json
import logging
import os
import uuid
from collections.abc import Iterator
from contextlib import contextmanager
from typing import Any

import psycopg
import pytest

# pgserver registra cada comando; con WARNING se evita ruido en las pruebas.
logging.getLogger("pgserver").setLevel(logging.WARNING)

from tests.database_support import (
    AUTH_STUB,
    apply_migrations,
    start_embedded_postgres,
)

USER_A = "11111111-1111-1111-1111-111111111111"
USER_B = "22222222-2222-2222-2222-222222222222"
STAFF_A = "33333333-3333-3333-3333-333333333333"
# Empleado de agenda (staff_members) enlazado al perfil STAFF_A.
STAFF_MEMBER_A = "44444444-4444-4444-4444-444444444444"
STAFF_MEMBER_B = "44444444-4444-4444-4444-555555555555"
SCHEDULE_A = "55555555-5555-5555-5555-111111111111"
BLOCK_A = "66666666-6666-6666-6666-111111111111"

BUSINESS_A = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
BUSINESS_B = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"

CLIENT_A = "c1111111-1111-1111-1111-111111111111"
CLIENT_B = "c2222222-2222-2222-2222-222222222222"
SERVICE_A = "51111111-1111-1111-1111-111111111111"
APPOINTMENT_A = "a1111111-1111-1111-1111-111111111111"
SUBSCRIPTION_A = "b1111111-1111-1111-1111-111111111111"
USAGE_A = "d1111111-1111-1111-1111-111111111111"
QUOTATION_A = "e1111111-1111-1111-1111-111111111111"
QUOTATION_B = "e2222222-2222-2222-2222-222222222222"
ORDER_A = "f1111111-1111-1111-1111-111111111111"
ORDER_B = "f2222222-2222-2222-2222-222222222222"
MEMBERSHIP_PLAN_A = "a1111111-2222-1111-1111-111111111111"
MEMBERSHIP_PLAN_B = "a2222222-2222-2222-2222-222222222222"
MEMBERSHIP_A = "b1111111-3333-1111-1111-111111111111"
MEMBERSHIP_B = "b2222222-3333-2222-2222-222222222222"
RENTAL_RESOURCE_A = "c1111111-4444-1111-1111-111111111111"
RENTAL_RESOURCE_B = "c2222222-4444-2222-2222-222222222222"
RENTAL_BOOKING_A = "d1111111-4444-1111-1111-111111111111"
RENTAL_BOOKING_B = "d2222222-4444-2222-2222-222222222222"
CLASS_A = "e1111111-5555-1111-1111-111111111111"
CLASS_B = "e2222222-5555-2222-2222-222222222222"
ENROLLMENT_A = "f1111111-5555-1111-1111-111111111111"
ENROLLMENT_B = "f2222222-5555-2222-2222-222222222222"



@pytest.fixture(scope="session")
def database() -> Iterator[tuple[psycopg.Connection[Any], str]]:
    """Conexión a la base de pruebas y su modo (local o supabase)."""
    remote_url = os.getenv("SUPABASE_DB_URL")
    if remote_url:
        with psycopg.connect(remote_url, autocommit=True) as conn:
            yield conn, "supabase"
        return

    pgserver = pytest.importorskip(
        "pgserver", reason="instala pgserver para pruebas locales"
    )
    server, uri = start_embedded_postgres()
    try:
        with psycopg.connect(uri, autocommit=True) as conn:
            yield conn, "local"
    finally:
        server.cleanup()


def _cleanup(conn: psycopg.Connection[Any]) -> None:
    # Orden explícito para respetar las claves foráneas con ON DELETE RESTRICT.
    conn.execute(
        "delete from public.appointments where business_id in (%s, %s)",
        (BUSINESS_A, BUSINESS_B),
    )
    conn.execute(
        "delete from public.quotations where business_id in (%s, %s)",
        (BUSINESS_A, BUSINESS_B),
    )
    conn.execute(
        "delete from public.orders where business_id in (%s, %s)",
        (BUSINESS_A, BUSINESS_B),
    )
    conn.execute(
        "delete from public.memberships where business_id in (%s, %s)",
        (BUSINESS_A, BUSINESS_B),
    )
    conn.execute(
        "delete from public.membership_plans where business_id in (%s, %s)",
        (BUSINESS_A, BUSINESS_B),
    )
    conn.execute(
        "delete from public.rental_bookings where business_id in (%s, %s)",
        (BUSINESS_A, BUSINESS_B),
    )
    conn.execute(
        "delete from public.rental_resources where business_id in (%s, %s)",
        (BUSINESS_A, BUSINESS_B),
    )
    conn.execute(
        "delete from public.class_enrollments where business_id in (%s, %s)",
        (BUSINESS_A, BUSINESS_B),
    )
    conn.execute(
        "delete from public.group_classes where business_id in (%s, %s)",
        (BUSINESS_A, BUSINESS_B),
    )
    conn.execute(
        "delete from public.clients where business_id in (%s, %s)",
        (BUSINESS_A, BUSINESS_B),
    )
    conn.execute(
        "delete from public.staff_members where business_id in (%s, %s)",
        (BUSINESS_A, BUSINESS_B),
    )
    conn.execute(
        "delete from public.businesses where id in (%s, %s)",
        (BUSINESS_A, BUSINESS_B),
    )
    conn.execute(
        "delete from auth.users where id in (%s, %s, %s)",
        (USER_A, USER_B, STAFF_A),
    )
    conn.execute(
        "delete from public.profiles where id in (%s, %s, %s)",
        (USER_A, USER_B, STAFF_A),
    )


def _seed(conn: psycopg.Connection[Any]) -> None:
    users = [
        (USER_A, "dueno-a@example.com", "Dueño A"),
        (USER_B, "dueno-b@example.com", "Dueño B"),
        (STAFF_A, "empleado-a@example.com", "Empleado A"),
    ]
    for user_id, email, name in users:
        conn.execute(
            """
            insert into auth.users (id, email, raw_user_meta_data)
            values (%s, %s, %s)
            """,
            (user_id, email, json.dumps({"full_name": name})),
        )

    conn.execute(
        """
        insert into public.businesses (id, owner_id, name, slug, industry)
        values (%s, %s, 'Barbería A', 'barberia-a', 'barberia'),
               (%s, %s, 'Salón B', 'salon-b', 'salon_belleza')
        """,
        (BUSINESS_A, USER_A, BUSINESS_B, USER_B),
    )

    # Empleado del negocio A (el dueño lo agrega el trigger).
    conn.execute(
        """
        insert into public.business_members (business_id, profile_id, role)
        values (%s, %s, 'staff')
        """,
        (BUSINESS_A, STAFF_A),
    )

    # Empleados de agenda: uno con cuenta (STAFF_A) y uno del negocio B.
    conn.execute(
        """
        insert into public.staff_members (id, business_id, profile_id, display_name)
        values (%s, %s, %s, 'Empleado A'),
               (%s, %s, null, 'Empleado B')
        """,
        (STAFF_MEMBER_A, BUSINESS_A, STAFF_A, STAFF_MEMBER_B, BUSINESS_B),
    )

    conn.execute(
        """
        insert into public.staff_schedules (id, business_id, staff_id, weekday, start_time, end_time)
        values (%s, %s, %s, 1, '09:00', '18:00')
        """,
        (SCHEDULE_A, BUSINESS_A, STAFF_MEMBER_A),
    )

    conn.execute(
        """
        insert into public.staff_blocks (id, business_id, staff_id, starts_at, ends_at, kind)
        values (%s, %s, %s, now() + interval '10 days', now() + interval '12 days', 'vacacion')
        """,
        (BLOCK_A, BUSINESS_A, STAFF_MEMBER_A),
    )

    conn.execute(
        """
        insert into public.clients (id, business_id, full_name, phone)
        values (%s, %s, 'Cliente A', '50588880000'),
               (%s, %s, 'Cliente B', '50588880001')
        """,
        (CLIENT_A, BUSINESS_A, CLIENT_B, BUSINESS_B),
    )

    conn.execute(
        """
        insert into public.quotations (
            id, business_id, client_id, client_name, client_phone,
            title, currency
        )
        values
            (%s, %s, %s, 'Cliente A', '50588880000', 'Cotización A', 'NIO'),
            (%s, %s, %s, 'Cliente B', '50588880001', 'Cotización B', 'NIO')
        """,
        (
            QUOTATION_A,
            BUSINESS_A,
            CLIENT_A,
            QUOTATION_B,
            BUSINESS_B,
            CLIENT_B,
        ),
    )
    conn.execute(
        """
        insert into public.quotation_items
            (quotation_id, position, description, quantity, unit_price)
        values
            (%s, 0, 'Concepto A', 1, 100),
            (%s, 0, 'Concepto B', 1, 200)
        """,
        (QUOTATION_A, QUOTATION_B),
    )

    conn.execute(
        """
        insert into public.orders (
            id, business_id, client_id, client_name, client_phone,
            title, currency
        )
        values
            (%s, %s, %s, 'Cliente A', '50588880000', 'Pedido A', 'NIO'),
            (%s, %s, %s, 'Cliente B', '50588880001', 'Pedido B', 'NIO')
        """,
        (ORDER_A, BUSINESS_A, CLIENT_A, ORDER_B, BUSINESS_B, CLIENT_B),
    )
    conn.execute(
        """
        insert into public.order_items
            (order_id, position, description, quantity, unit_price)
        values
            (%s, 0, 'Plato A', 1, 100),
            (%s, 0, 'Plato B', 1, 200)
        """,
        (ORDER_A, ORDER_B),
    )

    conn.execute(
        """
        insert into public.membership_plans (
            id, business_id, name, price, duration_days
        )
        values
            (%s, %s, 'Plan mensual A', 500, 30),
            (%s, %s, 'Plan mensual B', 600, 30)
        """,
        (
            MEMBERSHIP_PLAN_A,
            BUSINESS_A,
            MEMBERSHIP_PLAN_B,
            BUSINESS_B,
        ),
    )
    conn.execute(
        """
        insert into public.memberships (
            id, business_id, client_id, client_name, client_phone,
            plan_id, plan_name, price, currency, starts_on, ends_on
        )
        values
            (%s, %s, %s, 'Cliente A', '50588880000', %s, 'Plan mensual A',
             500, 'NIO', current_date, current_date + 29),
            (%s, %s, %s, 'Cliente B', '50588880001', %s, 'Plan mensual B',
             600, 'NIO', current_date, current_date + 29)
        """,
        (
            MEMBERSHIP_A,
            BUSINESS_A,
            CLIENT_A,
            MEMBERSHIP_PLAN_A,
            MEMBERSHIP_B,
            BUSINESS_B,
            CLIENT_B,
            MEMBERSHIP_PLAN_B,
        ),
    )

    conn.execute(
        """
        insert into public.rental_resources (
            id, business_id, name, price
        )
        values
            (%s, %s, 'Cancha A', 300),
            (%s, %s, 'Cancha B', 400)
        """,
        (
            RENTAL_RESOURCE_A,
            BUSINESS_A,
            RENTAL_RESOURCE_B,
            BUSINESS_B,
        ),
    )
    conn.execute(
        """
        insert into public.rental_bookings (
            id, business_id, resource_id, resource_name, client_id,
            client_name, client_phone, starts_at, ends_at, total, currency
        )
        values
            (%s, %s, %s, 'Cancha A', %s, 'Cliente A', '50588880000',
             now() + interval '2 days', now() + interval '2 days 1 hour',
             300, 'NIO'),
            (%s, %s, %s, 'Cancha B', %s, 'Cliente B', '50588880001',
             now() + interval '2 days', now() + interval '2 days 1 hour',
             400, 'NIO')
        """,
        (
            RENTAL_BOOKING_A,
            BUSINESS_A,
            RENTAL_RESOURCE_A,
            CLIENT_A,
            RENTAL_BOOKING_B,
            BUSINESS_B,
            RENTAL_RESOURCE_B,
            CLIENT_B,
        ),
    )

    conn.execute(
        """
        insert into public.group_classes (
            id, business_id, name, instructor, starts_at, ends_at,
            capacity, price, currency
        )
        values
            (%s, %s, 'Yoga A', 'Ana', now() + interval '3 days',
             now() + interval '3 days 1 hour', 10, 200, 'NIO'),
            (%s, %s, 'Yoga B', 'Beto', now() + interval '3 days',
             now() + interval '3 days 1 hour', 10, 200, 'NIO')
        """,
        (CLASS_A, BUSINESS_A, CLASS_B, BUSINESS_B),
    )
    conn.execute(
        """
        insert into public.class_enrollments (
            id, business_id, class_id, client_id, client_name, client_phone
        )
        values
            (%s, %s, %s, %s, 'Cliente A', '50588880000'),
            (%s, %s, %s, %s, 'Cliente B', '50588880001')
        """,
        (
            ENROLLMENT_A,
            BUSINESS_A,
            CLASS_A,
            CLIENT_A,
            ENROLLMENT_B,
            BUSINESS_B,
            CLASS_B,
            CLIENT_B,
        ),
    )

    conn.execute(
        """
        insert into public.services (id, business_id, name, duration_minutes, price)
        values (%s, %s, 'Corte', 30, 150)
        """,
        (SERVICE_A, BUSINESS_A),
    )

    conn.execute(
        """
        insert into public.appointments (
            id, business_id, client_id, service_id, staff_id,
            starts_at, ends_at, status, price
        )
        values (%s, %s, %s, %s, %s, now(), now() + interval '30 minutes',
                'pendiente', 150)
        """,
        (APPOINTMENT_A, BUSINESS_A, CLIENT_A, SERVICE_A, STAFF_MEMBER_A),
    )

    conn.execute(
        """
        insert into public.subscriptions (
            id, business_id, plan, status, source, current_period_end
        )
        values (%s, %s, 'free', 'active', 'manual', now() + interval '30 days')
        """,
        (SUBSCRIPTION_A, BUSINESS_A),
    )

    conn.execute(
        """
        insert into public.usage_counters (
            id, business_id, period_start, period_end
        )
        values (%s, %s, date_trunc('month', now())::date,
                (date_trunc('month', now()) + interval '1 month')::date)
        """,
        (USAGE_A, BUSINESS_A),
    )


@pytest.fixture(scope="session")
def seeded_db(
    database: tuple[psycopg.Connection[Any], str],
) -> Iterator[tuple[psycopg.Connection[Any], str]]:
    """Base con dos negocios de prueba, un empleado y datos iniciales."""
    conn, mode = database
    _cleanup(conn)
    _seed(conn)
    try:
        yield conn, mode
    finally:
        _cleanup(conn)


@contextmanager
def act_as(conn: psycopg.Connection[Any], user_id: str) -> Iterator[None]:
    """Ejecuta el bloque como el usuario autenticado `user_id`.

    Cambia el rol de la sesión (no abre transacción) para que un error de RLS
    esperado no invalide la conexión. Cualquier escritura que deba deshacerse
    se envuelve en `conn.transaction(force_rollback=True)`.
    """
    claims = {
        "sub": user_id,
        "role": "authenticated",
        "aud": "authenticated",
        "email": f"{user_id}@example.com",
    }
    conn.execute("set role authenticated")
    try:
        conn.execute(
            "select set_config('request.jwt.claims', %s, false)",
            (json.dumps(claims),),
        )
        conn.execute(
            "select set_config('request.jwt.claim.sub', %s, false)", (user_id,)
        )
        yield
    finally:
        conn.execute("reset role")
        conn.execute("select set_config('request.jwt.claims', '', false)")
        conn.execute("select set_config('request.jwt.claim.sub', '', false)")


def ids(rows: list[tuple[Any, ...]]) -> list[uuid.UUID]:
    """Extrae la primera columna de cada fila como UUID."""
    return [row[0] for row in rows]
