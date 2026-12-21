-- Cotizaciones: nueva información transaccional, sin modificar datos actuales.
create table if not exists public.quotations (
    id uuid primary key default gen_random_uuid(),
    business_id uuid not null references public.businesses (id) on delete cascade,
    client_id uuid references public.clients (id) on delete set null,
    client_name text not null check (length(btrim(client_name)) between 1 and 120),
    client_phone text not null check (length(btrim(client_phone)) between 6 and 20),
    title text not null check (length(btrim(title)) between 1 and 120),
    notes text check (notes is null or length(notes) <= 2000),
    status text not null default 'borrador'
        check (status in ('borrador', 'enviada', 'aceptada', 'rechazada', 'cancelada')),
    valid_until date,
    currency text not null check (currency ~ '^[A-Z]{3}$'),
    created_by uuid references public.profiles (id) on delete set null,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

comment on table public.quotations is
    'Cotizaciones comerciales; cliente y teléfono se conservan como instantánea.';

create table if not exists public.quotation_items (
    id uuid primary key default gen_random_uuid(),
    quotation_id uuid not null references public.quotations (id) on delete cascade,
    position smallint not null check (position >= 0),
    description text not null check (length(btrim(description)) between 1 and 180),
    quantity numeric(10, 3) not null check (quantity > 0),
    unit_price numeric(12, 2) not null check (unit_price >= 0),
    created_at timestamptz not null default now(),
    constraint quotation_items_unique_position unique (quotation_id, position)
);

comment on table public.quotation_items is
    'Conceptos y precios de una cotización; los importes se calculan al consultar.';

create index if not exists quotations_business_created_idx
    on public.quotations (business_id, created_at desc);
create index if not exists quotations_business_status_idx
    on public.quotations (business_id, status, created_at desc);
create index if not exists quotation_items_quotation_idx
    on public.quotation_items (quotation_id, position);

create or replace function public.validate_quotation_client_business()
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
        raise exception 'El cliente no pertenece al negocio de la cotización'
            using errcode = '23503',
                  constraint = 'quotations_client_business_fkey';
    end if;
    return new;
end;
$$;

drop trigger if exists validate_quotation_client_business
    on public.quotations;
create trigger validate_quotation_client_business
    before insert or update of business_id, client_id on public.quotations
    for each row execute function public.validate_quotation_client_business();

drop trigger if exists set_updated_at on public.quotations;
create trigger set_updated_at before update on public.quotations
    for each row execute function public.set_updated_at();

alter table public.quotations enable row level security;
alter table public.quotation_items enable row level security;

drop policy if exists quotations_select_member on public.quotations;
create policy quotations_select_member
    on public.quotations for select
    to authenticated
    using (public.is_business_member(business_id));

drop policy if exists quotation_items_select_member on public.quotation_items;
create policy quotation_items_select_member
    on public.quotation_items for select
    to authenticated
    using (
        exists (
            select 1
            from public.quotations q
            where q.id = quotation_id
              and public.is_business_member(q.business_id)
        )
    );

revoke all on public.quotations, public.quotation_items from anon, authenticated;
grant select on public.quotations, public.quotation_items to authenticated;
