-- Preferencias de módulos por negocio. No se crean filas para negocios
-- existentes: la API interpreta la agenda como habilitada por compatibilidad.
create table if not exists public.business_features (
    business_id uuid not null references public.businesses (id) on delete cascade,
    feature_code text not null check (
        feature_code in (
            'appointments',
            'orders',
            'quotations',
            'group_classes',
            'rentals',
            'memberships'
        )
    ),
    enabled boolean not null default false,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    primary key (business_id, feature_code)
);

comment on table public.business_features is
    'Preferencias de módulos por negocio; no se hace backfill de negocios existentes.';

alter table public.business_features enable row level security;

drop policy if exists business_features_select_member
    on public.business_features;
create policy business_features_select_member
    on public.business_features for select
    to authenticated
    using (public.is_business_member(business_id));

revoke all on public.business_features from anon, authenticated;
grant select on public.business_features to authenticated;

drop trigger if exists set_updated_at on public.business_features;
create trigger set_updated_at before update on public.business_features
    for each row execute function public.set_updated_at();

-- Los módulos adicionales están incluidos tanto en Gratis como en Pro.
-- No se modifican precios, suscripciones ni datos de negocios/usuarios.
update public.plans
set features = features || jsonb_build_object(
        'orders', true,
        'quotations', true,
        'group_classes', true,
        'rentals', true,
        'memberships', true
    )
where id in ('free', 'pro');
