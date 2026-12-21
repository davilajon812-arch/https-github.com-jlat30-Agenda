"""Gestión de planes de membresía y membresías del negocio."""

from __future__ import annotations

from typing import Annotated, Any
from uuid import UUID

from fastapi import APIRouter, Depends, HTTPException, Query, status
from psycopg import Connection

from app.api.deps import get_current_user
from app.core.db import get_connection
from app.core.security import AuthenticatedUser
from app.schemas.memberships import (
    MembershipCreate,
    MembershipPlanCreate,
    MembershipPlanRead,
    MembershipPlanUpdate,
    MembershipRead,
    MembershipStatus,
)
from app.services.access import BUSINESS_STAFF_ROLES, require_member, require_roles
from app.services.business_features import require_business_feature
from app.services.memberships import (
    PLAN_COLUMNS,
    cancel_membership,
    create_membership,
    fetch_membership,
    fetch_plan,
    list_memberships,
    list_plans,
)

plans_router = APIRouter(
    prefix="/businesses/{business_id}/membership-plans", tags=["memberships"]
)
router = APIRouter(
    prefix="/businesses/{business_id}/memberships", tags=["memberships"]
)

ConnectionDep = Annotated[Connection[Any], Depends(get_connection)]
CurrentUser = Annotated[AuthenticatedUser, Depends(get_current_user)]


@plans_router.get(
    "", response_model=list[MembershipPlanRead], summary="Listar planes"
)
def list_membership_plans(
    business_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
    include_inactive: Annotated[bool, Query()] = False,
) -> list[dict[str, Any]]:
    require_member(conn, user.id, str(business_id))
    require_business_feature(conn, str(business_id), "memberships")
    return list_plans(conn, str(business_id), include_inactive)


@plans_router.post(
    "",
    response_model=MembershipPlanRead,
    status_code=status.HTTP_201_CREATED,
    summary="Crear plan",
)
def create_membership_plan(
    business_id: UUID,
    payload: MembershipPlanCreate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "memberships")
    row = conn.execute(
        f"""
        insert into public.membership_plans
            (business_id, name, description, price, duration_days, is_active)
        values (%s, %s, %s, %s, %s, %s)
        returning {PLAN_COLUMNS}
        """,
        (
            str(business_id),
            payload.name,
            payload.description,
            payload.price,
            payload.duration_days,
            payload.is_active,
        ),
    ).fetchone()
    assert row is not None
    return row


@plans_router.patch(
    "/{plan_id}", response_model=MembershipPlanRead, summary="Actualizar plan"
)
def update_membership_plan(
    business_id: UUID,
    plan_id: UUID,
    payload: MembershipPlanUpdate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "memberships")
    changes = payload.model_dump(exclude_unset=True)
    if not changes:
        return fetch_plan(conn, str(business_id), str(plan_id))

    assignments = ", ".join(f"{column} = %s" for column in changes)
    values = [*changes.values(), str(plan_id), str(business_id)]
    row = conn.execute(
        f"""
        update public.membership_plans
        set {assignments}
        where id = %s and business_id = %s
        returning {PLAN_COLUMNS}
        """,
        values,
    ).fetchone()
    if row is None:
        raise _plan_not_found()
    return row


@plans_router.delete(
    "/{plan_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Desactivar plan",
)
def deactivate_membership_plan(
    business_id: UUID,
    plan_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
) -> None:
    """Desactiva el plan: las membresías vendidas conservan su instantánea."""
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "memberships")
    row = conn.execute(
        """
        update public.membership_plans set is_active = false
        where id = %s and business_id = %s
        returning id
        """,
        (str(plan_id), str(business_id)),
    ).fetchone()
    if row is None:
        raise _plan_not_found()


@router.get("", response_model=list[MembershipRead], summary="Listar membresías")
def read_memberships(
    business_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
    membership_status: Annotated[
        MembershipStatus | None, Query(alias="status")
    ] = None,
) -> list[dict[str, Any]]:
    require_member(conn, user.id, str(business_id))
    require_business_feature(conn, str(business_id), "memberships")
    return list_memberships(conn, str(business_id), membership_status)


@router.post(
    "",
    response_model=MembershipRead,
    status_code=status.HTTP_201_CREATED,
    summary="Vender membresía a un cliente",
)
def sell_membership(
    business_id: UUID,
    payload: MembershipCreate,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "memberships")
    return create_membership(conn, str(business_id), user.id, payload)


@router.get(
    "/{membership_id}", response_model=MembershipRead, summary="Detalle de membresía"
)
def read_membership(
    business_id: UUID,
    membership_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_member(conn, user.id, str(business_id))
    require_business_feature(conn, str(business_id), "memberships")
    return fetch_membership(conn, str(business_id), str(membership_id))


@router.post(
    "/{membership_id}/cancel",
    response_model=MembershipRead,
    summary="Cancelar membresía",
)
def cancel_membership_route(
    business_id: UUID,
    membership_id: UUID,
    conn: ConnectionDep,
    user: CurrentUser,
) -> dict[str, Any]:
    require_roles(conn, user.id, str(business_id), BUSINESS_STAFF_ROLES)
    require_business_feature(conn, str(business_id), "memberships")
    return cancel_membership(conn, str(business_id), str(membership_id))


def _plan_not_found() -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_404_NOT_FOUND, detail="Plan no encontrado"
    )
