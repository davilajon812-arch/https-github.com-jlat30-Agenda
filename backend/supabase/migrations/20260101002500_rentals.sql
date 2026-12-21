-- Alquileres: recursos alquilables y sus reservas. Datos nuevos, sin tocar
-- tablas existentes.
create table if not exists public.rental_resources (
    id uuid primary key default gen_random_uuid(),
    business_id uuid not null references public.businesses (id) on delete cascade,
    name text not null check (length(btrim(name)) between 1 and 120),
    description text check (description is null or length(description) <= 500),
    price numeric(12, 2) not null default 0 check (price >= 0),
    is_active boolean not null default true,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

comment on table public.rental_resources is
    'Recursos alquilables del negocio (cancha, salón, equipo).';

create table if not exists public.rental_bookings (
    id uuid primary key default gen_random_uuid(),
    business_id uuid not null references public.businesses (id) on delete cascade,
    resource_id uuid references public.rental_resources (id) on delete set null,
    resource_name text not null check (length(btrim(resource_name)) between 1 and 120),
    client_id uuid references public.clients (id) on delete set null,
    client_name text not null check (length(btrim(client_name)) between 1 and 120),
    client_phone text not null check (length(btrim(client_phone)) between 6 and 20),
    starts_at timestamptz not null,
    ends_at timestamptz not null,
    status text not null default 'pendiente' check (
        status in ('pendiente', 'confirmada', 'entregada', 'devuelta', 'cancelada')
    ),
    total numeric(12, 2) not null default 0 check (total >= 0),
    currency text not null check (currency ~ '^[A-Z]{3}$'),
    notes text check (notes is null or length(notes) <= 2000),
    public_token text not null
        default replace(gen_random_uuid()::text, '-', ''),
    created_by uuid references public.profiles (id) on delete set null,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint rental_bookings_time_valid check (ends_at > starts_at),
    constraint rental_bookings_public_token_key unique (public_token)
);

comment on table public.rental_bookings is
    'Reservas de alquiler; guardan instantánea de recurso y cliente.';

create index if not exists rental_resources_business_idx
    on public.rental_resources (business_id, is_active, name);
create index if not exists rental_bookings_business_start_idx
    on public.rental_bookings (business_id, starts_at desc);
create index if not exists rental_bookings_business_status_idx
    on public.rental_bookings (business_id, status, starts_at desc);

create or replace function public.validate_rental_booking_consistency()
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
        raise exception 'El cliente no pertenece al negocio del alquiler'
            using errcode = '23503',
                  constraint = 'rental_bookings_client_business_fkey';
    end if;

    if new.resource_id is not null and not exists (
        select 1
        from public.rental_resources r
        where r.id = new.resource_id
          and r.business_id = new.business_id
    ) then
        raise exception 'El recurso no pertenece al negocio del alquiler'
            using errcode = '23503',
                  constraint = 'rental_bookings_resource_business_fkey';
    end if;

    return new;
end;
$$;

drop trigger if exists validate_rental_booking_consistency
    on public.rental_bookings;
create trigger validate_rental_booking_consistency
    before insert or update of business_id, client_id, resource_id
    on public.rental_bookings
    for each row execute function public.validate_rental_booking_consistency();

create or replace function public.validate_rental_booking_no_overlap()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
    if new.resource_id is null then
        return new;
    end if;

    if new.status = 'cancelada' then
        return new;
    end if;

    if exists (
        select 1
        from public.rental_bookings b
        where b.business_id = new.business_id
          and b.resource_id = new.resource_id
          and b.id <> new.id
          and b.status <> 'cancelada'
          and b.starts_at < new.ends_at
          and b.ends_at > new.starts_at
    ) then
        raise exception 'El recurso ya está alquilado en ese horario'
            using errcode = '23514';
    end if;

    return new;
end;
$$;

drop trigger if exists validate_rental_booking_no_overlap
    on public.rental_bookings;
create trigger validate_rental_booking_no_overlap
    before insert or update of starts_at, ends_at, resource_id, status
    on public.rental_bookings
    for each row execute function public.validate_rental_booking_no_overlap();

drop trigger if exists set_updated_at on public.rental_resources;
create trigger set_updated_at before update on public.rental_resources
    for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.rental_bookings;
create trigger set_updated_at before update on public.rental_bookings
    for each row execute function public.set_updated_at();

alter table public.rental_resources enable row level security;
alter table public.rental_bookings enable row level security;

drop policy if exists rental_resources_select_member on public.rental_resources;
create policy rental_resources_select_member
    on public.rental_resources for select
    to authenticated
    using (public.is_business_member(business_id));

drop policy if exists rental_bookings_select_member on public.rental_bookings;
create policy rental_bookings_select_member
    on public.rental_bookings for select
    to authenticated
    using (public.is_business_member(business_id));

revoke all on public.rental_resources, public.rental_bookings
    from anon, authenticated;
grant select on public.rental_resources, public.rental_bookings
    to authenticated;
