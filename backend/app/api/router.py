"""Router raíz de la versión 1 de la API."""

from fastapi import APIRouter

from app.api.routes import (
    account,
    appointments,
    availability,
    billing,
    business_features,
    clients,
    group_classes,
    internal,
    me,
    memberships,
    orders,
    public,
    public_class_enrollments,
    public_memberships,
    public_orders,
    public_quotations,
    public_rentals,
    quotations,
    rentals,
    services,
    staff,
)

api_router = APIRouter()
api_router.include_router(me.router)
api_router.include_router(account.router)
api_router.include_router(services.router)
api_router.include_router(clients.router)
api_router.include_router(staff.router)
api_router.include_router(appointments.router)
api_router.include_router(availability.router)
api_router.include_router(public.router)
api_router.include_router(billing.router)
api_router.include_router(business_features.router)
api_router.include_router(quotations.router)
api_router.include_router(public_quotations.router)
api_router.include_router(orders.router)
api_router.include_router(public_orders.router)
api_router.include_router(memberships.plans_router)
api_router.include_router(memberships.router)
api_router.include_router(public_memberships.router)
api_router.include_router(rentals.resources_router)
api_router.include_router(rentals.router)
api_router.include_router(public_rentals.router)
api_router.include_router(group_classes.router)
api_router.include_router(public_class_enrollments.router)
api_router.include_router(internal.router)
