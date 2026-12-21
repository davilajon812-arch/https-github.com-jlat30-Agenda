# Entrega Fase 5: configuración de funciones y módulos de negocio

CITURNO pasa de ser solo una agenda de citas a una plataforma con módulos por
rubro. Todo es **aditivo**: no se modifican registros de usuarios ni de negocios
existentes, y los módulos nuevos están incluidos en los planes **Gratis y Pro**
sin cambiar precios.

## 1. Migraciones (aplicar en orden)

| Archivo | Contenido |
| ------- | --------- |
| `20260101002000_business_features.sql` | Tabla `business_features` (preferencias por negocio, RLS de lectura); agrega `orders`, `quotations`, `group_classes`, `rentals` y `memberships` a `plans.features` de Gratis y Pro. |
| `20260101002100_quotations.sql` | Tablas `quotations` y `quotation_items` con instantánea de cliente, estados, RLS y triggers. |
| `20260101002200_quotation_public_token.sql` | Token público para responder cotizaciones desde `/q/{slug}/{token}`. |
| `20260101002300_orders.sql` | Tablas `orders` y `order_items`, estados, RLS y triggers. |
| `20260101002400_memberships.sql` | Tablas `membership_plans` y `memberships`, RLS y triggers. |
| `20260101002500_rentals.sql` | Tablas `rental_resources` y `rental_bookings`, trigger de solapamiento por recurso, RLS y triggers. |
| `20260101002600_group_classes.sql` | Tablas `group_classes` y `class_enrollments`, trigger de cupo, RLS y triggers. |

Ninguna migración hace backfill ni actualiza `businesses`, `clients`,
`appointments` u otras tablas con datos de clientes. La única actualización de
configuración es `plans.features` para los planes Gratis y Pro.

## 2. Backend

| Módulo | Endpoints (autenticados) | Enlace público | Página |
| ------ | ------------------------ | -------------- | ------ |
| Funciones | `GET/PUT /businesses/{id}/features` | — | — |
| Cotizaciones | `GET/POST /businesses/{id}/quotations`, `GET/PUT /{qid}`, `PATCH /{qid}/status` | `/api/v1/public/{slug}/quotations/{token}` (GET, POST `accept`/`reject`) | `/q/{slug}/{token}` |
| Pedidos | `GET/POST /businesses/{id}/orders`, `GET/PUT /{oid}`, `PATCH /{oid}/status` | `/api/v1/public/{slug}/orders/{token}` (GET, POST `cancel`) | `/p/{slug}/{token}` |
| Membresías | `GET/POST /businesses/{id}/membership-plans`, `PATCH/DELETE /{pid}`, `GET/POST /businesses/{id}/memberships`, `GET /{mid}`, `POST /{mid}/cancel` | `/api/v1/public/{slug}/memberships/{token}` | `/m/{slug}/{token}` |
| Alquileres | `GET/POST /businesses/{id}/rental-resources`, `PATCH/DELETE /{rid}`, `GET/POST /businesses/{id}/rental-bookings`, `GET/PUT /{bid}`, `PATCH /{bid}/status` | `/api/v1/public/{slug}/rentals/{token}` (GET, POST `cancel`) | `/a/{slug}/{token}` |
| Clases grupales | `GET/POST /businesses/{id}/group-classes`, `GET/PATCH/DELETE /{cid}`, `GET/POST /{cid}/enrollments`, `PATCH /{cid}/enrollments/{eid}/status` | `/api/v1/public/{slug}/class-enrollments/{token}` (GET, POST `cancel`) | `/c/{slug}/{token}` |

Reglas comunes:

- Todas las operaciones de cada módulo exigen que el negocio lo tenga activo en
  `business_features` (403 si no).
- La lectura exige ser miembro; la escritura exige rol `owner` o `staff`.
- Las páginas públicas se limitan por IP y dejan de funcionar si el módulo se
  desactiva.
- Las cotizaciones se pueden imprimir o guardar en PDF desde su enlace público
  (botón **Descargar PDF**, sin dependencias del servidor).

## 3. App Flutter

- Rutas nuevas: `/business/features`, `/quotations`, `/quotations/:id`,
  `/orders`, `/orders/:id`, `/memberships`, `/memberships/plans`,
  `/memberships/:id`, `/rentals`, `/rentals/resources`, `/rentals/:id`,
  `/classes`, `/classes/:id`.
- Accesos en **Ajustes** para cada módulo y en **Mi negocio** para las funciones.
- Al compartir una cotización, pedido, membresía, alquiler o inscripción se
  incluye el enlace público del cliente. Si la cotización está en borrador, se
  marca como enviada antes de compartir para que el cliente pueda responder.
- Traducciones en español e inglés (`app_es.arb` y `app_en.arb`).

## 4. Cómo aplicar las migraciones en Supabase

Sigue [supabase-setup.md](supabase-setup.md). Resumen:

1. Abre el SQL Editor de Supabase (o `psql`/`supabase db push`) y ejecuta en
   orden los archivos de `backend/supabase/migrations` pendientes: desde
   `20260101002000_business_features.sql` hasta
   `20260101002600_group_classes.sql`.
2. Verifica las políticas con las pruebas de RLS contra tu proyecto (opcional):

   ```powershell
   cd backend
   $env:SUPABASE_DB_URL="postgresql://postgres:<password>@db.<ref>.supabase.co:5432/postgres"
   .venv\Scripts\python.exe -m pytest tests/rls
   ```

3. Despliega el backend actualizado y luego la app.

## 5. Pruebas ejecutadas

- Backend: `pytest` completo aprobado (244 pruebas), incluyendo RLS en Postgres
  embebido.
- Flutter: `flutter test` (124 pruebas) y `flutter analyze` sin problemas.
- `git diff --check` correcto.

No se aplicaron migraciones a Supabase durante esta entrega y no se publicó
ninguna versión en Play Console.
