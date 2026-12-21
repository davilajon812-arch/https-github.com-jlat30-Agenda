-- Pedidos: nueva información transaccional, sin modificar datos actuales.
create table if not exists public.orders (
    id uuid primary key default gen_random_uuid(),
    business_id uuid not null references public.businesses (id) on delete cascade,
    client_id uuid references public.clients (id) on delete set null,
    client_name text not null check (length(btrim(client_name)) between 1 and 120),
    client_phone text not null check (length(btrim(client_phone)) between 6 and 20),
    title text not null check (length(btrim(title)) between 1 and 120),
    notes text check (notes is null or length(notes) <= 2000),
    status text not null default 'pendiente' check (
        status in (
            'pendiente',
            'confirmado',
            'en_preparacion',
            'listo',
            'entregado',
            'cancelado'
        )
    ),
    currency text not null check (currency ~ '^[A-Z]{3}$'),
    public_token text not null
        default replace(gen_random_uuid()::text, '-', ''),
    created_by uuid references public.profiles (id) on delete set null,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint orders_public_token_key unique (public_token)
);

comment on table public.orders is
    'Pedidos del negocio; cliente y teléfono se conservan como instantánea.';

create table if not exists public.order_items (
    id uuid primary key default gen_random_uuid(),
    order_id uuid not null references public.orders (id) on delete cascade,
    position smallint not null check (position >= 0),
    description text not null check (length(btrim(description)) between 1 and 180),
    quantity numeric(10, 3) not null check (quantity > 0),
    unit_price numeric(12, 2) not null check (unit_price >= 0),
    created_at timestamptz not null default now(),
    constraint order_items_unique_position unique (order_id, position)
);

comment on table public.order_items is
    'Conceptos de un pedido; los importes se calculan al consultar.';

create index if not exists orders_business_created_idx
    on public.orders (business_id, created_at desc);
create index if not exists orders_business_status_idx
    on public.orders (business_id, status, created_at desc);
create index if not exists order_items_order_idx
    on public.order_items (order_id, position);

create or replace function public.validate_order_client_business()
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
        raise exception 'El cliente no pertenece al negocio del pedido'
            using errcode = '23503',
                  constraint = 'orders_client_business_fkey';
    end if;
    return new;
end;
$$;

drop trigger if exists validate_order_client_business on public.orders;
create trigger validate_order_client_business
    before insert or update of business_id, client_id on public.orders
    for each row execute function public.validate_order_client_business();

drop trigger if exists set_updated_at on public.orders;
create trigger set_updated_at before update on public.orders
    for each row execute function public.set_updated_at();

alter table public.orders enable row level security;
alter table public.order_items enable row level security;

drop policy if exists orders_select_member on public.orders;
create policy orders_select_member
    on public.orders for select
    to authenticated
    using (public.is_business_member(business_id));

drop policy if exists order_items_select_member on public.order_items;
create policy order_items_select_member
    on public.order_items for select
    to authenticated
    using (
        exists (
            select 1
            from public.orders o
            where o.id = order_id
              and public.is_business_member(o.business_id)
        )
    );

revoke all on public.orders, public.order_items from anon, authenticated;
grant select on public.orders, public.order_items to authenticated;
