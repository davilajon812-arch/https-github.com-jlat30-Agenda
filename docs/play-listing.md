# Textos para la ficha de Google Play

Listos para copiar y pegar en **Play Console → Presencia en la tienda → Ficha
principal**. Entre paréntesis, la longitud real de cada texto y el límite de
Google.

Todo lo que dicen estos textos existe hoy en la app: no se prometen
recordatorios automáticos ni notificaciones push, porque la app abre WhatsApp con
el mensaje ya escrito y es el negocio quien decide cuándo enviarlo.

## Nombre de la app (límite 30)

```
Citurno: citas y clientes
```

*(25 caracteres)*

Alternativas:

| Texto | Caracteres |
| ----- | ---------- |
| `Citurno: agenda y citas` | 23 |
| `Citurno · Agenda de citas` | 25 |

El descriptor ("citas y clientes") ayuda a que la ficha aparezca en búsquedas
por función y no solo por marca.

## Descripción corta (límite 80)

```
Agenda citas, clientes e ingresos para tu barbería, salón o taller.
```

*(67 caracteres)*

Alternativas:

| Texto | Caracteres |
| ----- | ---------- |
| `Tus clientes reservan solos y tú controlas agenda, clientes e ingresos.` | 71 |
| `Reservas en línea, agenda y control de ingresos para tu negocio.` | 64 |

## Descripción completa (límite 4000)

```
Citurno es la agenda de citas para negocios de servicios: barberías, salones de belleza, uñas, talleres, veterinarias, gimnasios y más.

Olvídate del cuaderno y de los mensajes cruzados. Tus clientes reservan solos desde un enlace, tu agenda se actualiza al instante y sabes cuánto cobraste sin abrir una hoja de cálculo.

RESERVAS EN LÍNEA, SIN QUE INSTALEN NADA
• Comparte el enlace o el código QR de tu negocio por WhatsApp, redes sociales o en tu local.
• El cliente elige servicio, día y hora libres, y deja su nombre y teléfono.
• Antes de confirmar ve el precio, la dirección y el horario del local.
• La cita entra confirmada a tu agenda y el cliente recibe su enlace personal para consultarla o cancelarla.

AGENDA Y CITAS
• Vista de día y de semana.
• Estados claros: pendiente, confirmada, completada, cancelada y no asistió.
• Recordatorio por WhatsApp con el mensaje ya escrito: un toque y se envía.
• Avisa si dos citas se solapan en el mismo horario antes de guardar.

CLIENTES
• Ficha con nombre, teléfono y notas.
• Historial de visitas: qué servicio se hizo, con qué empleado y a qué precio.

SERVICIOS Y EMPLEADOS
• Catálogo con duración y precio de cada servicio.
• Horarios por empleado y por día.
• Bloqueos para vacaciones, descansos o imprevistos.

INGRESOS
• Registra cada cobro con su medio de pago: efectivo, tarjeta, transferencia u otro.
• Total del día, de la semana o del mes, y ticket promedio.
• Desglose por día, por medio de pago, por servicio y por empleado.

TU NEGOCIO, DESDE EL TELÉFONO
• Edita el nombre, el teléfono y la dirección cuando quieras.
• Administra más de un negocio con la misma cuenta (plan Pro).

PLANES
• Gratis: con anuncios, 1 empleado, hasta 100 citas al mes y 50 reservas por el enlace público.
• Pro: 4,99 USD al mes (en tu moneda lo muestra Google Play antes de pagar). Sin anuncios, sin límites y con varios negocios. El precio final lo muestra Google Play en tu moneda e impuestos. Se cancela cuando quieras desde Google Play.

PENSADA PARA LATINOAMÉRICA
Precios en tu moneda, horarios en tu zona horaria y soporte en español.

Tus datos son tuyos: puedes eliminar tu cuenta y toda su información desde Ajustes, cuando quieras.

Política de privacidad: https://citurno.app/privacidad
Términos del servicio: https://citurno.app/terminos
Soporte: davilajon812@gmail.com
```

*(2359 caracteres de 4000)*

## Novedades de la versión 0.3.0 (límite 500 por envío)

```
Primera versión de Citurno.

• Agenda de citas por día y por semana, con estados y recordatorio por WhatsApp.
• Clientes con historial de visitas.
• Servicios, empleados, horarios y bloqueos.
• Registro de cobros e ingresos por día, semana y mes.
• Enlace público con QR: tus clientes reservan sin instalar nada.
• Plan Gratis: 100 citas al mes en la agenda y 50 reservas en línea, con anuncios.
• Plan Pro sin anuncios ni límites.
```

*(439 caracteres de 500)*

Versión `0.3.0` (`versionCode` 5). Si el envío anterior se hubiera publicado,
estas notas cambiarían a un resumen de los cambios; al ser el primer envío, se
mantiene el texto de presentación.

## Acceso a la app (revisión)

En **Configuración de la app → Acceso a la app**, marcar que todas las funciones
requieren iniciar sesión y pegar las credenciales de
[`demo-account.md`](./demo-account.md):

```
Usuario:    demo@agendapro.app
Contraseña: AgendaDemo2026!
Instrucciones: Inicia sesión con estas credenciales. La app abre en la agenda
del negocio "Barbería El Buen Corte", con citas de hoy y de los próximos días.
Recorre las pestañas Agenda, Clientes, Ingresos, Plan y Ajustes. La suscripción
Pro ya está activa, así que no hace falta comprar nada. En Ajustes → Mi negocio
→ Reservas en línea está el enlace público del negocio.
```

## Qué evitar al editar estos textos

- **No prometer recordatorios automáticos ni notificaciones push**: la app abre
  WhatsApp con el mensaje redactado y el envío lo hace el negocio.
- **No usar superlativos** ("la mejor", "la nº1") ni repetir palabras clave.
- **Anuncios**: la ficha debe declarar que la app contiene anuncios. Si se
  omite, Play rechaza la versión.
- **Precio**: el plan Pro se describe como 4,99 USD al mes porque es el precio
  base configurado en Play Console (región US/NI). Ese mismo texto ya aclara que
  la moneda e impuestos los muestra Google Play antes de pagar. Si cambia,
  actualiza el texto.
- **Nombre**: se descartaron dos nombres antes de llegar a este. "Citaly"
  porque ya existe *Citaly - Reserva y gestión* (`com.citaly.app`, de
  Digital-Nest, mismo rubro) y "Turnia" porque hay *Turnia: Cuadrante de
  Turnos* y un MMORPG con ese nombre. "Citurno" no apareció en Play al
  comprobarlo, pero antes de publicar conviene buscarlo otra vez y revisar el
  registro de marcas del país donde se distribuya.
- **Paquete**: es `com.jlaburto.citurno`, con el prefijo del desarrollador.
  Play bloquea un `applicationId` en cuanto lo usa cualquier app, incluso en
  borrador; el prefijo personal evita esa colisión.
