# Modelo de datos y RLS

## Diagrama de tablas

```mermaid
erDiagram
    AUTH_USERS ||--|| PROFILES : "trigger handle_new_user"
    PROFILES ||--o{ BUSINESS_MEMBERS : "pertenece a"    BUSINESSES ||--o{ BUSINESS_MEMBERS : "tiene miembros"
    PROFILES ||--o{ BUSINESSES : "es dueño (owner_id)"

    BUSINESSES ||--o{ LOCATIONS : "sedes"
    BUSINESSES ||--o{ SERVICES : "servicios"
    BUSINESSES ||--o{ CLIENTS : "clientes"
    BUSINESSES ||--o{ APPOINTMENTS : "citas"
    BUSINESSES ||--o{ SUBSCRIPTIONS : "suscripción"
    BUSINESSES ||--o{ USAGE_COUNTERS : "consumo mensual"
    BUSINESSES ||--o{ BUSINESS_FEATURES : "módulos configurados"
    BUSINESSES ||--o{ QUOTATIONS : "cotizaciones"
    QUOTATIONS ||--o{ QUOTATION_ITEMS : "conceptos"
    CLIENTS ||--o{ QUOTATIONS : "cliente (instantánea)"
    BUSINESSES ||--o{ ORDERS : "pedidos"
    ORDERS ||--o{ ORDER_ITEMS : "conceptos"
    CLIENTS ||--o{ ORDERS : "cliente (instantánea)"
    BUSINESSES ||--o{ MEMBERSHIP_PLANS : "planes de membresía"
    BUSINESSES ||--o{ MEMBERSHIPS : "membresías vendidas"
    MEMBERSHIP_PLANS ||--o{ MEMBERSHIPS : "plan (instantánea)"
    CLIENTS ||--o{ MEMBERSHIPS : "cliente (instantánea)"
    BUSINESSES ||--o{ RENTAL_RESOURCES : "recursos alquilables"
    BUSINESSES ||--o{ RENTAL_BOOKINGS : "alquileres"
    RENTAL_RESOURCES ||--o{ RENTAL_BOOKINGS : "recurso (instantánea)"
    CLIENTS ||--o{ RENTAL_BOOKINGS : "cliente (instantánea)"
    BUSINESSES ||--o{ GROUP_CLASSES : "clases grupales"
    GROUP_CLASSES ||--o{ CLASS_ENROLLMENTS : "inscripciones"
    CLIENTS ||--o{ CLASS_ENROLLMENTS : "cliente (instantánea)"

    BUSINESSES ||--o{ STAFF_MEMBERS : "empleados"
    STAFF_MEMBERS ||--o{ STAFF_SCHEDULES : "horario semanal"
    STAFF_MEMBERS ||--o{ STAFF_BLOCKS : "vacaciones y descansos"

    CLIENTS ||--o{ APPOINTMENTS : "agenda"
    SERVICES ||--o{ APPOINTMENTS : "se reserva"
    LOCATIONS ||--o{ APPOINTMENTS : "se atiende en"
    STAFF_MEMBERS ||--o{ APPOINTMENTS : "atiende (staff_id)"

    AUTH_USERS {
        uuid id PK
        text email
        jsonb raw_user_meta_data
    }

    PROFILES {
        uuid id PK "= auth.users.id"
        text full_name
        text phone
        text locale
        timestamptz created_at
        timestamptz updated_at
    }

    BUSINESSES {
        uuid id PK
        uuid owner_id FK
        text name
        text slug UK
        text industry
        text country_code
        text currency
        text timezone
        boolean public_booking_enabled
    }

    BUSINESS_MEMBERS {
        uuid id PK
        uuid business_id FK
        uuid profile_id FK
        text role "owner | staff"
        boolean is_active
    }

    LOCATIONS {
        uuid id PK
        uuid business_id FK
        text name
        text address
        text phone
        text timezone
        boolean is_active
    }

    SERVICES {
        uuid id PK
        uuid business_id FK
        text name
        integer duration_minutes
        numeric price
        boolean is_active
    }

    CLIENTS {
        uuid id PK
        uuid business_id FK
        text full_name
        text phone
        text notes
    }

    STAFF_MEMBERS {
        uuid id PK
        uuid business_id FK
        uuid profile_id FK "opcional: si tiene cuenta"
        text display_name
        text phone
        text color
        boolean is_active
    }

    STAFF_SCHEDULES {
        uuid id PK
        uuid business_id FK
        uuid staff_id FK
        uuid location_id FK
        smallint weekday "0 = domingo"
        time start_time
        time end_time
        boolean is_active
    }

    STAFF_BLOCKS {
        uuid id PK
        uuid business_id FK
        uuid staff_id FK
        timestamptz starts_at
        timestamptz ends_at
        text kind "vacacion | descanso | bloqueo"
        text reason
    }

    APPOINTMENTS {
        uuid id PK
        uuid business_id FK
        uuid location_id FK
        uuid client_id FK
        uuid service_id FK
        uuid staff_id FK
        timestamptz starts_at
        timestamptz ends_at
        text status "pendiente | confirmada | completada | cancelada | no_asistio"
        numeric price
        text notes
        uuid created_by FK
        timestamptz paid_at "null si aún no se cobró"
        numeric amount_paid "lo cobrado; puede diferir del precio"
        text payment_method "efectivo | transferencia | tarjeta | otro"
    }

    SUBSCRIPTIONS {
        uuid id PK
        uuid business_id FK
        text plan "free | pro"
        text status "active | grace | pending | canceled | expired | paused"
        text source "play | stripe | manual"
        text product_id
        text purchase_token
        timestamptz current_period_start
        timestamptz current_period_end
        boolean auto_renewing
        timestamptz last_event_at
    }

    USAGE_COUNTERS {
        uuid id PK
        uuid business_id FK
        date period_start
        date period_end
        integer appointments_count
        integer messages_count
    }

    BUSINESS_FEATURES {
        uuid business_id PK, FK
        text feature_code PK
        boolean enabled
    }

    QUOTATIONS {
        uuid id PK
        uuid business_id FK
        uuid client_id FK "nullable, set null al borrar cliente"
        text client_name
        text client_phone
        text title
        text status
        date valid_until
        text currency
        text public_token UK
    }

    QUOTATION_ITEMS {
        uuid id PK
        uuid quotation_id FK
        smallint position
        text description
        numeric quantity
        numeric unit_price
    }

    ORDERS {
        uuid id PK
        uuid business_id FK
        uuid client_id FK "nullable, set null al borrar cliente"
        text client_name
        text client_phone
        text title
        text status
        text currency
        text public_token UK
    }

    ORDER_ITEMS {
        uuid id PK
        uuid order_id FK
        smallint position
        text description
        numeric quantity
        numeric unit_price
    }

    MEMBERSHIP_PLANS {
        uuid id PK
        uuid business_id FK
        text name
        text description
        numeric price
        integer duration_days
        boolean is_active
    }

    MEMBERSHIPS {
        uuid id PK
        uuid business_id FK
        uuid client_id FK "nullable, set null al borrar cliente"
        uuid plan_id FK "nullable, set null al borrar plan"
        text client_name
        text client_phone
        text plan_name
        numeric price
        text currency
        date starts_on
        date ends_on
        text status "activa | cancelada"
        text public_token UK
    }

    RENTAL_RESOURCES {
        uuid id PK
        uuid business_id FK
        text name
        text description
        numeric price
        boolean is_active
    }

    RENTAL_BOOKINGS {
        uuid id PK
        uuid business_id FK
        uuid resource_id FK "nullable, set null al borrar recurso"
        uuid client_id FK "nullable, set null al borrar cliente"
        text resource_name
        text client_name
        text client_phone
        timestamptz starts_at
        timestamptz ends_at
        text status "pendiente | confirmada | entregada | devuelta | cancelada"
        numeric total
        text currency
        text public_token UK
    }

    GROUP_CLASSES {
        uuid id PK
        uuid business_id FK
        text name
        text description
        text instructor
        timestamptz starts_at
        timestamptz ends_at
        integer capacity
        numeric price
        text currency
        boolean is_active
    }

    CLASS_ENROLLMENTS {
        uuid id PK
        uuid business_id FK
        uuid class_id FK
        uuid client_id FK "nullable, set null al borrar cliente"
        text client_name
        text client_phone
        text status "inscrita | asistio | cancelada"
        text public_token UK
    }
```

`businesses.industry` guarda el código de categoría del negocio. Los códigos
actuales son `beauty`, `automotive`, `food`, `events`, `sports`,
`home_services`, `professional`, `pets`, `rentals` y `other`. Los registros
anteriores pueden conservar códigos como `barberia`, `salon_belleza`,
`taller_mecanico`, `veterinaria`, `gimnasio`, `academia` o `fotografia`; la app
los interpreta como categorías equivalentes sin reescribirlos al editar otros
datos del negocio. La columna sigue siendo texto. Las recomendaciones iniciales
se calculan a partir de esa categoría y no se guardan automáticamente.

`business_features` conserva las preferencias de `appointments`, `orders`,
`quotations`, `group_classes`, `rentals` y `memberships`. La migración no inserta
ni modifica filas de negocios existentes. Si aún no hay configuración, la API
mantiene la agenda como habilitada por compatibilidad y sugiere módulos según el
rubro. Solo el dueño puede guardar cambios; los módulos nuevos están incluidos
en los planes Gratis y Pro sin alterar sus precios.

`quotations` y `quotation_items` almacenan cotizaciones y sus conceptos. Los
estados permitidos son `borrador`, `enviada`, `aceptada`, `rechazada` y
`cancelada`; solo los borradores se pueden editar. El teléfono y el nombre del
cliente se guardan como instantánea y sobreviven a la eliminación de la ficha
del cliente. La migración no modifica registros existentes. Solo se puede usar
el módulo si el dueño lo habilita en las funciones del negocio.

Cada cotización tiene un `public_token` opaco con el que el cliente abre
`/q/{slug}/{token}` sin cuenta y acepta o rechaza la cotización cuando está
`enviada` y vigente. La API pública vive en
`/api/v1/public/{slug}/quotations/{token}` y se limita por IP.

`orders` y `order_items` almacenan pedidos y sus conceptos, con la misma
instantánea de cliente. Estados: `pendiente`, `confirmado`, `en_preparacion`,
`listo`, `entregado` y `cancelado`; solo se editan `pendiente` y `confirmado`.
El cliente sigue el pedido en `/p/{slug}/{token}` y puede cancelarlo mientras
siga `pendiente` o `confirmado`. También requiere el módulo habilitado.

`membership_plans` define los planes (precio y duración en días) y
`memberships` guarda cada venta con instantánea de cliente y plan. La vigencia
se calcula al venderla: `ends_on = starts_on + duration_days - 1`. Los estados
son `activa` y `cancelada`; `active` indica si sigue vigente hoy en la zona
horaria del negocio. El cliente consulta su vigencia en `/m/{slug}/{token}`.

`rental_resources` guarda los recursos alquilables y `rental_bookings` cada
reserva con instantánea de recurso y cliente. Estados: `pendiente`,
`confirmada`, `entregada`, `devuelta` y `cancelada`; solo se editan `pendiente`
y `confirmada`. El trigger de solapamiento impide alquilar el mismo recurso en
horarios que se crucen. El cliente consulta y cancela su alquiler en
`/a/{slug}/{token}` mientras siga `pendiente` o `confirmada`.

`group_classes` guarda las clases programadas (fecha, cupo, precio e
instructor) y `class_enrollments` las inscripciones con instantánea del cliente.
Un trigger controla que no se supere el cupo y las canceladas liberan lugar.
Estados de inscripción: `inscrita`, `asistio` y `cancelada`; el cliente consulta
y cancela su inscripción en `/c/{slug}/{token}` mientras siga `inscrita`.

## Funciones auxiliares (SECURITY DEFINER)

| Función | Uso |
| ------- | --- |
| `is_business_member(business_id)` | El usuario es miembro activo del negocio. |
| `is_business_owner(business_id)` | El usuario es el dueño (`businesses.owner_id`). |
| `has_business_role(business_id, roles[])` | Comprueba el rol `owner`/`staff`. |
| `shares_business_with(profile_id)` | Dos perfiles comparten algún negocio. |

Son `SECURITY DEFINER` para que las políticas puedan consultar
`business_members` sin recursión infinita.

## Políticas por tabla

| Tabla | SELECT | INSERT | UPDATE | DELETE |
| ----- | ------ | ------ | ------ | ------ |
| `profiles` | propio perfil o compañeros de negocio | solo el propio id | solo el propio perfil | — |
| `businesses` | miembros | `owner_id = auth.uid()` | dueño | dueño |
| `business_members` | miembros | dueño (el owner inicial lo crea un trigger) | dueño | dueño (no puede borrar al owner) |
| `locations` | miembros | dueño | dueño | dueño |
| `staff_members` | miembros | dueño | dueño | dueño |
| `staff_schedules` | miembros | dueño | dueño | dueño |
| `staff_blocks` | miembros | dueño y empleados | dueño y empleados | dueño y empleados |
| `services` | miembros | dueño y empleados | dueño y empleados | dueño y empleados |
| `clients` | miembros | dueño y empleados | dueño y empleados | dueño y empleados |
| `appointments` | miembros | dueño y empleados | dueño y empleados | dueño y empleados |
| `subscriptions` | miembros | ❌ (solo service role) | ❌ (solo service role) | ❌ |
| `usage_counters` | miembros | ❌ (solo service role) | ❌ (solo service role) | ❌ |
| `business_features` | miembros | ❌ (solo backend) | ❌ (solo backend) | ❌ |
| `quotations` | miembros | ❌ (solo backend) | ❌ (solo backend) | ❌ |
| `quotation_items` | miembros del negocio padre | ❌ (solo backend) | ❌ (solo backend) | ❌ |
| `orders` | miembros | ❌ (solo backend) | ❌ (solo backend) | ❌ |
| `order_items` | miembros del negocio padre | ❌ (solo backend) | ❌ (solo backend) | ❌ |
| `membership_plans` | miembros | ❌ (solo backend) | ❌ (solo backend) | ❌ |
| `memberships` | miembros | ❌ (solo backend) | ❌ (solo backend) | ❌ |
| `rental_resources` | miembros | ❌ (solo backend) | ❌ (solo backend) | ❌ |
| `rental_bookings` | miembros | ❌ (solo backend) | ❌ (solo backend) | ❌ |
| `group_classes` | miembros | ❌ (solo backend) | ❌ (solo backend) | ❌ |
| `class_enrollments` | miembros | ❌ (solo backend) | ❌ (solo backend) | ❌ |

`subscriptions`, `usage_counters` y `business_features` son de solo lectura
para la app. El backend valida rol y plan antes de guardar las preferencias.

## Triggers

| Trigger | Tabla | Efecto |
| ------- | ----- | ------ |
| `on_auth_user_created` | `auth.users` | Crea el registro en `profiles` al registrarse. |
| `on_business_created` | `businesses` | Agrega al dueño como miembro `owner` y crea la suscripción Gratis. |
| `enforce_owned_business_limit` | `businesses` | Un segundo negocio del mismo dueño exige plan Pro activo. |
| `validate_appointment_consistency` | `appointments` | Cliente, servicio, sede y empleado deben ser del mismo negocio. |
| `validate_appointment_no_overlap` | `appointments` | Impide dos citas activas del mismo empleado en horarios que se solapan. |
| `validate_staff_child_consistency` | `staff_schedules`, `staff_blocks` | El empleado debe pertenecer al negocio. |
| `set_updated_at` | todas | Mantiene `updated_at`. |

Estados `cancelada` y `no_asistio` liberan el horario: la verificación de choques
solo considera `pendiente`, `confirmada` y `completada`.

## Índices relevantes

- `appointments (business_id, starts_at)`: agenda del día y de la semana.
- `appointments (business_id, paid_at)` parcial `where paid_at is not null`:
  reporte de ingresos.
- `appointments_public_token_key`: token único del enlace público de reservas.
- `appointments (staff_id, starts_at)`: validación de choques de horario.
- `clients (business_id, phone)` y `clients (business_id, lower(full_name))`: búsqueda.
- `subscriptions (business_id, current_period_end)`: plan vigente.
- `subscriptions_purchase_token_key`: un `purchase_token` pertenece a un solo negocio.

## Límites por plan

`plans` guarda los cupos y se puede ajustar sin redesplegar.

| Plan | Empleados | Citas al mes | Reservas en línea | Anuncios |
| ---- | --------- | ------------ | ----------------- | -------- |
| `free` | 1 | **100** | **50** | sí |
| `pro` | ilimitados | ilimitadas | ilimitadas | no |

Son **dos bolsas separadas**: `max_appointments_per_month` cuenta las citas que
agenda el negocio desde la app y `max_online_bookings_per_month` las que entran
por el enlace público (`booked_online = true`). Así una reserva del link no le
come el cupo a la agenda ni al revés; el plan Gratis permite 150 citas al mes en
total.

Las dos usan la misma regla de conteo: **citas atendibles del mes en curso**. Se
mira `starts_at` (convertido a la zona horaria del negocio) y se descartan
`cancelada` y `no_asistio`. Una cita cancelada devuelve el cupo y agendar para el
mes siguiente no descuenta del actual. El cálculo vive en
`backend/app/services/entitlements.py`.

Los límites de `max_locations` y `max_messages_per_month` están en `null`: no
hay pantalla de sedes y todavía no se envían mensajes, así que no se anuncian.

## Pruebas de aislamiento

`backend/tests/rls/test_isolation.py` crea dos negocios con un dueño cada uno más
un empleado y verifica que:

- un dueño solo ve su negocio, clientes, citas, suscripciones y contadores;
- un empleado ve la agenda de su negocio y no puede editar el negocio;
- no se puede insertar una cita en un negocio ajeno (RLS) ni mezclar datos de dos
  negocios (trigger de consistencia);
- la app no puede escribir en `subscriptions`.
