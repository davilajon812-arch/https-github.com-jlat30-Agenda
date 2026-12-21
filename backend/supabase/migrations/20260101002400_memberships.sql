-- Membresías: planes del negocio y membresías vendidas a clientes.
-- Datos nuevos; no se modifica ninguna tabla existente.
create table if not exists public.membership_plans (
    id uuid primary key default gen_random_uuid(),
    business_id uuid not null references public.businesses (id) on delete cascade,
    name text not null check (length(btrim(name)) between 1 and 120),
    description text check (description is null or length(description) <= 500),
    price numeric(12, 2) not null default 0 check (price >= 0),
    duration_days integer not null check (duration_days between 1 and 3650),
    is_active boolean not null default true,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

comment on table public.membership_plans is
    'Planes de membresía que vende el negocio (mensual, trimestral, etc.).';

create table if not exists public.memberships (
    id uuid primary key default gen_random_uuid(),
    business_id uuid not null references public.businesses (id) on delete cascade,
    client_id uuid references public.clients (id) on delete set null,
    client_name text not null check (length(btrim(client_name)) between 1 and 120),
    client_phone text not null check (length(btrim(client_phone)) between 6 and 20),
    plan_id uuid references public.membership_plans (id) on delete set null,
    plan_name text not null check (length(btrim(plan_name)) between 1 and 120),
    price numeric(12, 2) not null default 0 check (price >= 0),
    currency text not null check (currency ~ '^[A-Z]{3}$'),
    starts_on date not null,
    ends_on date not null,
    status text not null default 'activa'
        check (status in ('activa', 'cancelada')),
    public_token text not null
        default replace(gen_random_uuid()::text, '-', ''),
    created_by uuid references public.profiles (id) on delete set null,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint memberships_period_valid check (ends_on >= starts_on),
    constraint memberships_public_token_key unique (public_token)
);

comment on table public.memberships is
    'Membresías vendidas; guardan instantánea del cliente y del plan.';

create index if not exists membership_plans_business_idx
    on public.membership_plans (business_id, is_active, name);
create index if not exists memberships_business_created_idx
    on public.memberships (business_id, created_at desc);
create index if not exists memberships_business_status_idx
    on public.memberships (business_id, status, ends_on desc);

create or replace function public.validate_membership_client_business()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
    if new.client_id is not null and not exists (
        select 1
        from public.clients c
        where c.id = new.client_id
          and c.business_id = new.business_id
    ) then
        raise exception 'El cliente no pertenece al negocio de la membresía'
            using errcode = '23503',
                  constraint = 'memberships_client_business_fkey';
    end if;
    return new;
end;
$$;

drop trigger if exists validate_membership_client_business on public.memberships;
create trigger validate_membership_client_business
    before insert or update of business_id, client_id on public.memberships
    for each row execute function public.validate_membership_client_business();

drop trigger if exists set_updated_at on public.membership_plans;
create trigger set_updated_at before update on public.membership_plans
    for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.memberships;
create trigger set_updated_at before update on public.memberships
    for each row execute function public.set_updated_at();

alter table public.membership_plans enable row level security;
alter table public.memberships enable row level security;

drop policy if exists membership_plans_select_member on public.membership_plans;
create policy membership_plans_select_member
    on public.membership_plans for select
    to authenticated
    using (public.is_business_member(business_id));

drop policy if exists memberships_select_member on public.memberships;
create policy memberships_select_member
    on public.memberships for select
    to authenticated
    using (public.is_business_member(business_id));

revoke all on public.membership_plans, public.memberships from anon, authenticated;
grant select on public.membership_plans, public.memberships to authenticated;
