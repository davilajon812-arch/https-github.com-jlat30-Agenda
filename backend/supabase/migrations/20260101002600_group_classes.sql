-- Clases grupales e inscripciones. Datos nuevos, sin tocar tablas existentes.
create table if not exists public.group_classes (
    id uuid primary key default gen_random_uuid(),
    business_id uuid not null references public.businesses (id) on delete cascade,
    name text not null check (length(btrim(name)) between 1 and 120),
    description text check (description is null or length(description) <= 500),
    instructor text check (instructor is null or length(instructor) <= 120),
    starts_at timestamptz not null,
    ends_at timestamptz not null,
    capacity integer not null check (capacity between 1 and 1000),
    price numeric(12, 2) not null default 0 check (price >= 0),
    currency text not null check (currency ~ '^[A-Z]{3}$'),
    is_active boolean not null default true,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint group_classes_time_valid check (ends_at > starts_at)
);

comment on table public.group_classes is
    'Clases grupales programadas con cupo, precio e instructor.';

create table if not exists public.class_enrollments (
    id uuid primary key default gen_random_uuid(),
    business_id uuid not null references public.businesses (id) on delete cascade,
    class_id uuid not null references public.group_classes (id) on delete cascade,
    client_id uuid references public.clients (id) on delete set null,
    client_name text not null check (length(btrim(client_name)) between 1 and 120),
    client_phone text not null check (length(btrim(client_phone)) between 6 and 20),
    status text not null default 'inscrita'
        check (status in ('inscrita', 'asistio', 'cancelada')),
    public_token text not null
        default replace(gen_random_uuid()::text, '-', ''),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint class_enrollments_public_token_key unique (public_token)
);

comment on table public.class_enrollments is
    'Inscripciones a clases grupales; guardan instantánea del cliente.';

create index if not exists group_classes_business_start_idx
    on public.group_classes (business_id, starts_at);
create index if not exists class_enrollments_class_idx
    on public.class_enrollments (class_id, status);

create or replace function public.validate_enrollment_consistency()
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
        raise exception 'El cliente no pertenece al negocio de la clase'
            using errcode = '23503',
                  constraint = 'class_enrollments_client_business_fkey';
    end if;

    if not exists (
        select 1
        from public.group_classes g
        where g.id = new.class_id
          and g.business_id = new.business_id
    ) then
        raise exception 'La clase no pertenece al negocio'
            using errcode = '23503',
                  constraint = 'class_enrollments_class_business_fkey';
    end if;

    return new;
end;
$$;

drop trigger if exists validate_enrollment_consistency
    on public.class_enrollments;
create trigger validate_enrollment_consistency
    before insert or update of business_id, class_id, client_id
    on public.class_enrollments
    for each row execute function public.validate_enrollment_consistency();

create or replace function public.validate_enrollment_capacity()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
    class_capacity integer;
    taken integer;
begin
    -- Una inscripción cancelada no ocupa cupo.
    if new.status = 'cancelada' then
        return new;
    end if;

    select capacity into class_capacity
    from public.group_classes
    where id = new.class_id;

    if class_capacity is null then
        return new;
    end if;

    select count(*) into taken
    from public.class_enrollments e
    where e.class_id = new.class_id
      and e.id <> new.id
      and e.status <> 'cancelada';

    if taken >= class_capacity then
        raise exception 'La clase ya alcanzó su cupo'
            using errcode = '23514';
    end if;

    return new;
end;
$$;

drop trigger if exists validate_enrollment_capacity on public.class_enrollments;
create trigger validate_enrollment_capacity
    before insert or update of status on public.class_enrollments
    for each row execute function public.validate_enrollment_capacity();

drop trigger if exists set_updated_at on public.group_classes;
create trigger set_updated_at before update on public.group_classes
    for each row execute function public.set_updated_at();

drop trigger if exists set_updated_at on public.class_enrollments;
create trigger set_updated_at before update on public.class_enrollments
    for each row execute function public.set_updated_at();

alter table public.group_classes enable row level security;
alter table public.class_enrollments enable row level security;

drop policy if exists group_classes_select_member on public.group_classes;
create policy group_classes_select_member
    on public.group_classes for select
    to authenticated
    using (public.is_business_member(business_id));

drop policy if exists class_enrollments_select_member
    on public.class_enrollments;
create policy class_enrollments_select_member
    on public.class_enrollments for select
    to authenticated
    using (public.is_business_member(business_id));

revoke all on public.group_classes, public.class_enrollments
    from anon, authenticated;
grant select on public.group_classes, public.class_enrollments
    to authenticated;
