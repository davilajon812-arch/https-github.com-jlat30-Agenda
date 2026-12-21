-- Token público de cotización para que el cliente responda sin cuenta.
alter table public.quotations
    add column if not exists public_token text not null
    default replace(gen_random_uuid()::text, '-', '');

create unique index if not exists quotations_public_token_key
    on public.quotations (public_token);

comment on column public.quotations.public_token is
    'Token opaco con el que el cliente consulta, acepta o rechaza su '
    'cotización desde el enlace público, sin cuenta y sin exponer su id.';
