"""Gestión de recursos alquilables y reservas de alquiler."""

from __future__ import annotations

from typing import Annotated, Any
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, status
from psycopg import Connection

from app.api.deps import get_current_user
from app.core.db import get_connection
from app.core.security import AuthenticatedUser
from app.schemas.rentals import (
    RentalBookingCreate,
    RentalBookingRead,
    RentalBookingStatusUpdate,
    RentalResourceCreate,
    RentalResourceRead,
    RentalResourceUpdate,
    RentalStatus,
)
from app.services.access import BUSINESS_STAFF_ROLES, require_member, require_roles
from app.services.business_features import require_business_feature
from app.services.rentals import (
    RESOURCE_COLUMNS,
    create_booking,
    fetch_booking,
    fetch_resource,
    list_bookings,
    list_resources,
    resource_not_found,
    update_booking,
    update_booking_status,
)

resources_router = APIRouter(
    prefix="/businesses/{business_id}/rental-resources", tags=["rentals"]
)
router = APIRouter(
    prefix="/businesses/{business_id}/rental-bookings", tags=["rentals"]
)

ConnectionDep = Annotated[Connection[Any], Depends(get_connection)]
CurrentUser = Annotated[AuthenticatedUser, Depends(get_current_user)]


@resources_router.get(
    "", response_model=list[RentalResourceRead], summary="Listar recursos"
)
def list_rental_resources(
    business_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
    include_inactive: Annotated[bool, Query()] = False,
) -> list[dict[str, Any]]:
    require_member(conn, user.id, str(business_id))
    require_business_feature(conn, str(business_id), "rentals")
    return list_resources(conn, str(business_id), include_inactive)


@resources_router.post(
    "",
    response_model=RentalResourceRead,
    status_code=status.HTTP_201_CREATED,
    summary="Crear recurso",
)
def create_rental_resource(
    business_id: UUID,
    payload: RentalResourceCreate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "rentals")
    row = conn.execute(
        f"""
        insert into public.rental_resources
            (business_id, name, description, price, is_active)
        values (%s, %s, %s, %s, %s)
        returning {RESOURCE_COLUMNS}
        """,
        (
            str(business_id),
            payload.name,
            payload.description,
            payload.price,
            payload.is_active,
        ),
    ).fetchone()
    assert row is not None
    return row


@resources_router.patch(
    "/{resource_id}",
    response_model=RentalResourceRead,
    summary="Actualizar recurso",
)
def update_rental_resource(
    business_id: UUID,
    resource_id: UUID,
    payload: RentalResourceUpdate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "rentals")
    changes = payload.model_dump(exclude_unset=True)
    if not changes:
        return fetch_resource(conn, str(business_id), str(resource_id))

    assignments = ", ".join(f"{column} = %s" for column in changes)
    values = [*changes.values(), str(resource_id), str(business_id)]
    row = conn.execute(
        f"""
        update public.rental_resources
        set {assignments}
        where id = %s and business_id = %s
        returning {RESOURCE_COLUMNS}
        """,
        values,
    ).fetchone()
    if row is None:
        raise resource_not_found()
    return row


@resources_router.delete(
    "/{resource_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Desactivar recurso",
)
def deactivate_rental_resource(
    business_id: UUID,
    resource_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
) -> None:
    """Desactiva el recurso: los alquileres guardan su propia instantánea."""
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "rentals")
    row = conn.execute(
        """
        update public.rental_resources set is_active = false
        where id = %s and business_id = %s
        returning id
        """,
        (str(resource_id), str(business_id)),
    ).fetchone()
    if row is None:
        raise resource_not_found()


@router.get(
    "", response_model=list[RentalBookingRead], summary="Listar alquileres"
)
def list_rental_bookings(
    business_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
    booking_status: Annotated[
        RentalStatus | None, Query(alias="status")
    ] = None,
) -> list[dict[str, Any]]:
    require_member(conn, user.id, str(business_id))
    require_business_feature(conn, str(business_id), "rentals")
    return list_bookings(conn, str(business_id), booking_status)


@router.post(
    "",
    response_model=RentalBookingRead,
    status_code=status.HTTP_201_CREATED,
    summary="Crear alquiler",
)
def create_rental_booking(
    business_id: UUID,
    payload: RentalBookingCreate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "rentals")
    return create_booking(conn, str(business_id), user.id, payload)


@router.get(
    "/{booking_id}", response_model=RentalBookingRead, summary="Detalle de alquiler"
)
def read_rental_booking(
    business_id: UUID,
    booking_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_member(conn, user.id, str(business_id))
    require_business_feature(conn, str(business_id), "rentals")
    return fetch_booking(conn, str(business_id), str(booking_id))


@router.put(
    "/{booking_id}",
    response_model=RentalBookingRead,
    summary="Editar alquiler pendiente o confirmado",
)
def edit_rental_booking(
    business_id: UUID,
    booking_id: UUID,
    payload: RentalBookingCreate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "rentals")
    return update_booking(conn, str(business_id), str(booking_id), payload)


@router.patch(
    "/{booking_id}/status",
    response_model=RentalBookingRead,
    summary="Cambiar estado del alquiler",
)
def change_rental_booking_status(
    business_id: UUID,
    booking_id: UUID,
    payload: RentalBookingStatusUpdate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "rentals")
    return update_booking_status(
        conn, str(business_id), str(booking_id), payload.status
    )
