"""Gestión de clases grupales e inscripciones."""

from __future__ import annotations

from typing import Annotated, Any
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, status
from psycopg import Connection

from app.api.deps import get_current_user
from app.core.db import get_connection
from app.core.security import AuthenticatedUser
from app.schemas.group_classes import (
    EnrollmentCreate,
    EnrollmentRead,
    EnrollmentStatusUpdate,
    GroupClassCreate,
    GroupClassRead,
    GroupClassUpdate,
)
from app.services.access import BUSINESS_STAFF_ROLES, require_member, require_roles
from app.services.business_features import require_business_feature
from app.services.group_classes import (
    class_not_found,
    enroll,
    fetch_class,
    list_classes,
    list_enrollments,
    parse_range,
    update_enrollment_status,
)

router = APIRouter(
    prefix="/businesses/{business_id}/group-classes", tags=["group classes"]
)

ConnectionDep = Annotated[Connection[Any], Depends(get_connection)]
CurrentUser = Annotated[AuthenticatedUser, Depends(get_current_user)]


@router.get("", response_model=list[GroupClassRead], summary="Listar clases")
def read_group_classes(
    business_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
    include_inactive: Annotated[bool, Query()] = False,
) -> list[dict[str, Any]]:
    require_member(conn, user.id, str(business_id))
    require_business_feature(conn, str(business_id), "group_classes")
    return list_classes(conn, str(business_id), include_inactive)


@router.post(
    "",
    response_model=GroupClassRead,
    status_code=status.HTTP_201_CREATED,
    summary="Crear clase",
)
def create_group_class(
    business_id: UUID,
    payload: GroupClassCreate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "group_classes")
    starts_at, ends_at = parse_range(payload.starts_at, payload.ends_at)
    business = conn.execute(
        "select currency from public.businesses where id = %s",
        (str(business_id),),
    ).fetchone()
    assert business is not None

    row = conn.execute(
        """
        insert into public.group_classes (
            business_id, name, description, instructor, starts_at, ends_at,
            capacity, price, currency, is_active
        )
        values (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
        returning id
        """,
        (
            str(business_id),
            payload.name,
            payload.description,
            payload.instructor,
            starts_at,
            ends_at,
            payload.capacity,
            payload.price,
            business["currency"],
            payload.is_active,
        ),
    ).fetchone()
    assert row is not None
    return fetch_class(conn, str(business_id), str(row["id"]))


@router.get(
    "/{class_id}", response_model=GroupClassRead, summary="Detalle de clase"
)
def read_group_class(
    business_id: UUID,
    class_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_member(conn, user.id, str(business_id))
    require_business_feature(conn, str(business_id), "group_classes")
    return fetch_class(conn, str(business_id), str(class_id))


@router.patch(
    "/{class_id}", response_model=GroupClassRead, summary="Actualizar clase"
)
def update_group_class(
    business_id: UUID,
    class_id: UUID,
    payload: GroupClassUpdate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "group_classes")
    current = fetch_class(conn, str(business_id), str(class_id))
    changes = payload.model_dump(exclude_unset=True)
    if not changes:
        return current

    if "starts_at" in changes or "ends_at" in changes:
        starts_at, ends_at = parse_range(
            changes.pop("starts_at", None) or current["starts_at"].isoformat(),
            changes.pop("ends_at", None) or current["ends_at"].isoformat(),
        )
        changes["starts_at"] = starts_at
        changes["ends_at"] = ends_at

    if "capacity" in changes and changes["capacity"] < current["enrolled_count"]:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="El cupo no puede ser menor que las inscripciones actuales",
        )

    assignments = ", ".join(f"{column} = %s" for column in changes)
    values = [*changes.values(), str(class_id), str(business_id)]
    row = conn.execute(
        f"""
        update public.group_classes
        set {assignments}
        where id = %s and business_id = %s
        returning id
        """,
        values,
    ).fetchone()
    if row is None:
        raise class_not_found()
    return fetch_class(conn, str(business_id), str(class_id))


@router.delete(
    "/{class_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Desactivar clase",
)
def deactivate_group_class(
    business_id: UUID,
    class_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
) -> None:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "group_classes")
    row = conn.execute(
        """
        update public.group_classes set is_active = false
        where id = %s and business_id = %s
        returning id
        """,
        (str(class_id), str(business_id)),
    ).fetchone()
    if row is None:
        raise class_not_found()


@router.get(
    "/{class_id}/enrollments",
    response_model=list[EnrollmentRead],
    summary="Inscripciones de la clase",
)
def read_enrollments(
    business_id: UUID,
    class_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
) -> list[dict[str, Any]]:
    require_member(conn, user.id, str(business_id))
    require_business_feature(conn, str(business_id), "group_classes")
    return list_enrollments(conn, str(business_id), str(class_id))


@router.post(
    "/{class_id}/enrollments",
    response_model=EnrollmentRead,
    status_code=status.HTTP_201_CREATED,
    summary="Inscribir cliente en la clase",
)
def create_enrollment(
    business_id: UUID,
    class_id: UUID,
    payload: EnrollmentCreate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "group_classes")
    return enroll(conn, str(business_id), str(class_id), str(payload.client_id))


@router.patch(
    "/{class_id}/enrollments/{enrollment_id}/status",
    response_model=EnrollmentRead,
    summary="Cambiar estado de la inscripción",
)
def change_enrollment_status(
    business_id: UUID,
    class_id: UUID,
    enrollment_id: UUID,
    payload: EnrollmentStatusUpdate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "group_classes")
    return update_enrollment_status(
        conn,
        str(business_id),
        str(class_id),
        str(enrollment_id),
        payload.status,
    )
