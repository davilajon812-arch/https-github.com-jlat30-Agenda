"""Páginas públicas: portada, privacidad, términos y eliminación de cuenta.

Google Play exige una URL pública de política de privacidad y otra de
eliminación de cuenta, y Google Cloud exige una página principal para la
pantalla de consentimiento OAuth; todas viven aquí para no depender de un
servicio extra. Se sirven sin autenticación y con HTML mínimo autocontenido.
"""

from __future__ import annotations

import re
from string import Template

from fastapi import APIRouter, HTTPException, Request
from fastapi.responses import HTMLResponse

router = APIRouter(tags=["legal"])

# Archivo de verificación de Search Console: `google` + token alfanumérico.
_SITE_VERIFICATION = re.compile(r"^google[0-9a-zA-Z]+$")

# Token del método "Etiqueta HTML" de Search Console. Es público por diseño:
# Google lo compara con el que genera para la propiedad. Vacío = sin etiqueta.
_SITE_VERIFICATION_TOKEN = ""

_PAGE = Template(
    """<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>$title · $entity</title>
$verification
<style>
  :root { color-scheme: light dark; }
  * { box-sizing: border-box; }
  body {
    margin: 0; padding: 2rem 1.25rem 4rem;
    font-family: "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif;
    line-height: 1.65; color: #1f2937; background: #f8fafc;
  }
  main { max-width: 46rem; margin: 0 auto; }
  header { border-bottom: 3px solid #0F766E; padding-bottom: 1rem; margin-bottom: 2rem; }
  .brand { color: #0F766E; font-weight: 700; letter-spacing: .02em; font-size: .8rem;
           text-transform: uppercase; }
  h1 { font-size: 1.75rem; margin: .25rem 0 0; line-height: 1.25; }
  h2 { font-size: 1.1rem; margin: 2rem 0 .5rem; color: #0F766E; }
  p, li { font-size: .95rem; }
  ul { padding-left: 1.25rem; }
  a { color: #0F766E; }
  .meta { font-size: .8rem; color: #6b7280; margin-top: .5rem; }
  .hero p { font-size: 1.02rem; }
  .cta { display: inline-block; margin: 1.25rem .5rem 0 0; padding: .7rem 1.2rem;
         background: #0F766E; color: #fff; text-decoration: none; border-radius: 10px;
         font-weight: 600; font-size: .95rem; }
  .cta.secondary { background: transparent; color: #0F766E; border: 1px solid #0F766E; }
  .grid { display: grid; gap: .75rem; margin: 1.5rem 0 0; padding: 0; list-style: none; }
  @media (min-width: 40rem) { .grid { grid-template-columns: 1fr 1fr; } }
  .grid li { background: #fff; border: 1px solid #e2e8f0; border-radius: 10px;
             padding: .8rem .9rem; font-size: .92rem; }
  .grid strong { display: block; color: #0F766E; }
  footer { margin-top: 3rem; padding-top: 1rem; border-top: 1px solid #e2e8f0;
           font-size: .8rem; color: #6b7280; }
  nav a { margin-right: 1rem; font-size: .85rem; }
  @media (prefers-color-scheme: dark) {
    body { background: #0f172a; color: #e2e8f0; }
    footer { border-color: #1e293b; color: #94a3b8; }
    .meta { color: #94a3b8; }
  }
</style>
</head>
<body>
<main>
<header>
  <div class="brand">$entity</div>
  <h1>$title</h1>
  <div class="meta">$meta</div>
</header>
$body
<footer>
  <nav>
    <a href="/privacidad">Privacidad</a>
    <a href="/terminos">Términos</a>
    <a href="/eliminar-cuenta">Eliminar cuenta</a>
  </nav>
  <p>$entity · Contacto: <a href="mailto:$email">$email</a></p>
</footer>
</main>
</body>
</html>
"""
)

_UPDATED = "18 de noviembre de 2026"

_PRIVACY = """
<h2>1. Responsable del tratamiento</h2>
<p>$entity es el responsable de los datos descritos en esta política. Puedes
escribirnos a <a href="mailto:$email">$email</a>.</p>

<h2>2. Qué datos tratamos</h2>
<p><strong>Datos de tu cuenta (usuario del negocio).</strong> Correo electrónico,
contraseña cifrada, nombre, teléfono opcional, país, zona horaria, moneda e
información del negocio (nombre, rubro).</p>
<p><strong>Datos de tus clientes.</strong> La aplicación es una agenda: tú, como
negocio, registras nombre, teléfono, notas e historial de citas de tus propios
clientes. En ese caso <strong>tú eres el responsable</strong> de esos datos y
$entity actúa únicamente como encargado que los almacena por tu cuenta.</p>
<p><strong>Datos de facturación.</strong> Cuando contratas el plan Pro, Google Play
procesa el pago. Nosotros recibimos el identificador de la compra y su estado,
nunca los datos de tu tarjeta.</p>
<p><strong>Datos de publicidad (solo plan Gratis).</strong> El plan Gratis muestra
anuncios servidos por Google AdMob, que puede acceder al identificador de
publicidad del dispositivo y a datos técnicos (modelo, idioma, versión del
sistema) para mostrar y medir los anuncios. Con el plan Pro no se muestra
ningún anuncio.</p>

<h2>3. Para qué los usamos</h2>
<ul>
  <li>Prestar el servicio: autenticación, agenda, disponibilidad y recordatorios.</li>
  <li>Gestionar tu suscripción y los límites del plan.</li>
  <li>Mostrar anuncios a las cuentas del plan Gratis, que es lo que financia el
      servicio sin costo.</li>
  <li>Atender solicitudes de soporte y cumplir obligaciones legales.</li>
</ul>
<p>La base legal es la ejecución del contrato que aceptas al crear la cuenta.</p>

<h2>4. Con quién los compartimos</h2>
<p>No vendemos datos personales ni los cedemos con fines publicitarios. Usamos
proveedores que actúan como encargados:</p>
<ul>
  <li><strong>Supabase</strong> — base de datos y autenticación.</li>
  <li><strong>Render</strong> — alojamiento del servidor de la aplicación.</li>
  <li><strong>Google Play</strong> — procesamiento de las suscripciones.</li>
  <li><strong>Google AdMob</strong> — entrega de los anuncios del plan Gratis.</li>
</ul>
<p>La aplicación <strong>no incluye herramientas de analítica de terceros</strong>
ajenas a la publicidad y no rastrea tu actividad entre otras aplicaciones.</p>

<h2>4.1. Anuncios y tu elección</h2>
<p>Los anuncios se muestran únicamente en el plan Gratis. La forma más simple de
dejarlos de ver es contratar el plan Pro.</p>
<p>Además, puedes limitar la personalización de anuncios desde los ajustes de
Android (<em>Configuración → Google → Anuncios</em>), donde también puedes
restablecer o eliminar tu identificador de publicidad. Ten en cuenta que los
datos de tus clientes nunca se envían a la red publicitaria.</p>

<h2>5. Cuánto tiempo los conservamos</h2>
<p>Mientras tu cuenta esté activa. Si solicitas la eliminación, borramos tu
cuenta y los datos de tus negocios; los registros de facturación se conservan
solo el plazo exigido por la normativa fiscal aplicable.</p>

<h2>6. Seguridad</h2>
<p>El acceso a los datos está aislado por negocio mediante reglas de seguridad a
nivel de fila. Las credenciales viajan siempre sobre HTTPS y las contraseñas se
almacenan cifradas; nunca en texto plano.</p>

<h2>7. Tus derechos</h2>
<p>Puedes acceder, corregir o suprimir tus datos desde la propia aplicación
(Ajustes) o escribiéndonos. También puedes
<a href="/eliminar-cuenta">eliminar tu cuenta</a> en cualquier momento.</p>

<h2>8. Menores</h2>
<p>El servicio está dirigido a personas mayores de edad que actúan en nombre de
un negocio. No recopilamos conscientemente datos de menores.</p>

<h2>9. Cambios</h2>
<p>Si modificamos esta política, actualizaremos la fecha del encabezado y, si el
cambio es relevante, lo avisaremos dentro de la aplicación.</p>
"""

_TERMS = """
<h2>1. Objeto</h2>
<p>$entity es una aplicación de gestión de citas para negocios de servicios
(barberías, salones, talleres, veterinarias, gimnasios y similares). Permite
administrar servicios, empleados, horarios, clientes y citas.</p>

<h2>2. Tu cuenta</h2>
<p>Debes proporcionar información veraz y mantener la confidencialidad de tu
contraseña. Eres responsable de la actividad realizada desde tu cuenta y de
quienes tengan acceso al negocio.</p>

<h2>3. Datos de tus clientes</h2>
<p>Al registrar datos de tus clientes confirmas que cuentas con la base legal
para hacerlo y que cumples la normativa de protección de datos aplicable. $entity
solo almacena esa información por tu cuenta y según tus instrucciones.</p>

<h2>4. Uso aceptable</h2>
<p>No está permitido usar el servicio para fines ilícitos, enviar comunicaciones
no solicitadas, intentar acceder a datos de otros negocios ni interferir con el
funcionamiento de la plataforma.</p>

<h2>5. Planes y pagos</h2>
<p>El plan Gratis es sin costo y se financia con anuncios; tiene límites de uso
(por ejemplo, cantidad de empleados y de citas por mes).</p>
<p>El plan Pro cuesta <strong>5 USD al mes</strong> como precio base. El importe
final lo muestra Google Play en tu moneda y con los impuestos de tu país, y es
el que se cobra al confirmar la compra.</p>
<p>El plan Pro se contrata como suscripción mensual a través de Google Play y no
muestra anuncios. La renovación es automática salvo que la canceles al menos 24
horas antes del final del periodo. Puedes gestionarla o cancelarla desde Google
Play. Los reembolsos se rigen por la política de Google Play.</p>

<h2>6. Disponibilidad</h2>
<p>Procuramos mantener el servicio disponible de forma continua, pero no
garantizamos ausencia total de interrupciones por mantenimiento, fallos de red o
causas ajenas. La agenda es una herramienta de apoyo: el negocio sigue siendo
responsable de confirmar sus citas.</p>

<h2>7. Propiedad intelectual</h2>
<p>El software, la marca y el diseño pertenecen a $entity. Tus datos y los de tu
negocio siguen siendo tuyos.</p>

<h2>8. Limitación de responsabilidad</h2>
<p>En la medida permitida por la ley, $entity no responde por daños indirectos,
lucro cesante ni pérdida de datos derivados del uso del servicio.</p>

<h2>9. Terminación</h2>
<p>Puedes dejar de usar el servicio y
<a href="/eliminar-cuenta">eliminar tu cuenta</a> cuando quieras. Podemos
suspender cuentas que incumplan estos términos.</p>

<h2>10. Ley aplicable</h2>
<p>Estos términos se rigen por las leyes de la República de Nicaragua.</p>
"""

_DELETION = """
<h2>Cómo eliminar tu cuenta desde la aplicación</h2>
<ol>
  <li>Abre <strong>$entity</strong> e inicia sesión.</li>
  <li>Ve a la pestaña <strong>Ajustes</strong>.</li>
  <li>Toca <strong>Eliminar cuenta</strong> y confirma la acción.</li>
</ol>
<p>La eliminación es inmediata y definitiva.</p>

<h2>Qué datos se eliminan</h2>
<ul>
  <li>Tu cuenta de usuario: correo, nombre, teléfono y contraseña.</li>
  <li>Los negocios de los que eres dueño.</li>
  <li>Servicios, empleados, horarios y bloqueos de agenda.</li>
  <li>Clientes registrados e historial completo de citas.</li>
</ul>

<h2>Qué datos se conservan</h2>
<p>Únicamente los registros de facturación asociados a compras realizadas en
Google Play, que debemos mantener por obligaciones fiscales y de auditoría. No
contienen datos de tarjetas ni información de contacto de tus clientes.</p>
<p>Esos registros se conservan durante un máximo de <strong>5 años</strong>
desde la fecha de la compra y después se eliminan de forma definitiva. No se
usan para ninguna otra finalidad y no se comparten con terceros.</p>

<h2>Si no puedes acceder a la aplicación</h2>
<p>Escríbenos a <a href="mailto:$email">$email</a> desde el correo con el que
registraste la cuenta e indicando el nombre de tu negocio. Procesaremos la
solicitud en un plazo máximo de 30 días.</p>
"""


_CONFIRM = """
<p>Tu correo quedó confirmado. Ya puedes volver a Citurno e iniciar sesión con
el correo y la contraseña que registraste.</p>
<p>
<a class="cta" href="https://play.google.com/store/apps/details?id=com.jlaburto.citurno">Abrir Citurno en Google Play</a>
</p>
<h2>¿Y ahora qué?</h2>
<ul>
  <li>Abre la app y entra con tu correo y tu contraseña.</li>
  <li>Si dejaste la app abierta en la pantalla de registro, ciérrala y vuelve
      a abrirla para que tome el correo ya confirmado.</li>
  <li>Si no recuerdas la contraseña, usa <strong>¿Olvidaste tu contraseña?</strong>
      en la pantalla de acceso.</li>
</ul>
<h2>¿No fuiste tú?</h2>
<p>Si alguien creó una cuenta con tu correo sin tu permiso, escríbenos a
<a href="mailto:$email">$email</a> y la eliminamos.</p>
"""


_RESET_PAGE = """<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>Nueva contraseña · Citurno</title>
<style>
  :root { color-scheme: light dark; }
  * { box-sizing: border-box; }
  body {
    margin: 0; padding: 2rem 1.25rem 4rem;
    font-family: "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif;
    line-height: 1.6; color: #1f2937; background: #f8fafc;
  }
  main { max-width: 26rem; margin: 0 auto; }
  .brand { color: #0F766E; font-weight: 700; letter-spacing: .02em;
           font-size: .8rem; text-transform: uppercase; }
  h1 { font-size: 1.5rem; margin: .25rem 0 1.25rem; }
  label { display: block; font-size: .9rem; margin: 1rem 0 .3rem; }
  input {
    width: 100%; padding: .75rem .9rem; font-size: 1rem;
    border: 1px solid #cbd5e1; border-radius: 10px; background: #fff; color: #111;
  }
  input:focus { outline: 2px solid #0F766E; outline-offset: 1px; }
  button {
    width: 100%; margin-top: 1.5rem; padding: .8rem 1rem;
    font-size: 1rem; font-weight: 600; color: #fff; background: #0F766E;
    border: 0; border-radius: 10px; cursor: pointer;
  }
  button:disabled { opacity: .6; cursor: default; }
  .msg { margin-top: 1.25rem; padding: .85rem 1rem; border-radius: 10px;
         font-size: .92rem; }
  .msg.error { background: #fef2f2; color: #991b1b; border: 1px solid #fecaca; }
  .msg.ok { background: #ecfdf5; color: #065f46; border: 1px solid #a7f3d0; }
  .hint { font-size: .82rem; color: #6b7280; margin-top: .4rem; }
  a.cta { display: inline-block; margin-top: 1.25rem; padding: .7rem 1.1rem;
          background: #0F766E; color: #fff; text-decoration: none;
          border-radius: 10px; font-weight: 600; font-size: .92rem; }
  .hidden { display: none; }
  @media (prefers-color-scheme: dark) {
    body { background: #0f172a; color: #e2e8f0; }
    input { background: #1e293b; border-color: #334155; color: #e2e8f0; }
    .hint { color: #94a3b8; }
  }
</style>
</head>
<body>
<main>
  <div class="brand">Citurno</div>
  <h1>Elige una contraseña nueva</h1>

  <form id="form" class="hidden">
    <label for="p1">Contraseña nueva</label>
    <input id="p1" type="password" autocomplete="new-password" minlength="8" required>
    <div class="hint">Mínimo 8 caracteres.</div>

    <label for="p2">Repite la contraseña</label>
    <input id="p2" type="password" autocomplete="new-password" minlength="8" required>

    <button id="send" type="submit">Guardar contraseña</button>
  </form>

  <div id="msg" class="msg error hidden"></div>
  <div id="done" class="hidden">
    <div class="msg ok">Listo. Tu contraseña quedó actualizada.</div>
    <p class="hint">Vuelve a la aplicación Citurno y entra con tu correo y la
    contraseña nueva.</p>
    <a class="cta" href="https://play.google.com/store/apps/details?id=com.jlaburto.citurno">Abrir Citurno</a>
  </div>
</main>
<script>
  var SUPABASE_URL = "__SUPABASE_URL__";
  var ANON_KEY = "__ANON_KEY__";

  var msg = document.getElementById("msg");
  var form = document.getElementById("form");
  var done = document.getElementById("done");
  var send = document.getElementById("send");

  function showError(text) {
    msg.textContent = text;
    msg.classList.remove("hidden");
  }

  function param(name) {
    var hash = new URLSearchParams(location.hash.slice(1));
    var query = new URLSearchParams(location.search);
    return hash.get(name) || query.get(name);
  }

  var token = param("access_token");
  var linkError = param("error_description") || param("error");

  if (linkError) {
    showError("Este enlace ya no es válido. Pide uno nuevo desde la app en "
      + "\u00ab\u00bfOlvidaste tu contrase\u00f1a?\u00bb.");
  } else if (!token) {
    showError("Abre esta p\u00e1gina desde el enlace que te enviamos por correo.");
  } else {
    form.classList.remove("hidden");
  }

  form.addEventListener("submit", async function (event) {
    event.preventDefault();
    var p1 = document.getElementById("p1").value;
    var p2 = document.getElementById("p2").value;

    if (p1.length < 8) { showError("La contrase\u00f1a debe tener al menos 8 caracteres."); return; }
    if (p1 !== p2) { showError("Las dos contrase\u00f1as no coinciden."); return; }

    msg.classList.add("hidden");
    send.disabled = true;

    try {
      var response = await fetch(SUPABASE_URL + "/auth/v1/user", {
        method: "PUT",
        headers: {
          "apikey": ANON_KEY,
          "Authorization": "Bearer " + token,
          "Content-Type": "application/json"
        },
        body: JSON.stringify({ password: p1 })
      });

      if (!response.ok) {
        var detail = "";
        try { detail = (await response.json()).msg || ""; } catch (_) {}
        showError(detail || "No se pudo cambiar la contrase\u00f1a. El enlace pudo caducar; "
          + "pide uno nuevo desde la app.");
        send.disabled = false;
        return;
      }

      form.classList.add("hidden");
      done.classList.remove("hidden");
      history.replaceState(null, "", location.pathname);
    } catch (_) {
      showError("Sin conexi\u00f3n. Revisa tu red e int\u00e9ntalo otra vez.");
      send.disabled = false;
    }
  });
</script>
</body>
</html>
"""


_HOME = """
<div class="hero">
<p>Citurno es la agenda para negocios de servicios: barberías, peluquerías,
salones de belleza, consultorios y estudios que trabajan con cita previa.
Organiza tu día, cobra sin enredos y deja que tus clientes reserven solos.</p>
</div>
<ul class="grid">
  <li><strong>Agenda diaria y semanal</strong>Ve todas las citas por día, con
      estado confirmado, pendiente o completado de un vistazo.</li>
  <li><strong>Clientes e historial</strong>Ficha de cada cliente con teléfono,
      preferencias y las visitas anteriores.</li>
  <li><strong>Ingresos claros</strong>Total cobrado por día, semana o mes, con
      ticket promedio y desglose diario.</li>
  <li><strong>Reservas en línea</strong>Comparte un enlace público y tus clientes
      reservan sin instalar nada.</li>
  <li><strong>Equipo y horarios</strong>Empleados con sus propios horarios y
      bloqueos de disponibilidad.</li>
  <li><strong>Recordatorios por WhatsApp</strong>Confirma la cita con un toque y
      reduce las ausencias.</li>
</ul>
<p>
<a class="cta" href="https://play.google.com/store/apps/details?id=com.jlaburto.citurno">Descargar en Google Play</a>
<a class="cta secondary" href="/privacidad">Política de privacidad</a>
</p>
<h2>Contacto</h2>
<p>¿Dudas, sugerencias o problemas con tu cuenta? Escríbenos a
<a href="mailto:$email">$email</a> y te respondemos en un máximo de dos días
hábiles.</p>
"""


def _render(
    request: Request, title: str, body: str, meta: str | None = None
) -> HTMLResponse:
    settings = request.app.state.settings
    verification = (
        f'<meta name="google-site-verification" content="{_SITE_VERIFICATION_TOKEN}">'
        if _SITE_VERIFICATION_TOKEN
        else ""
    )
    return HTMLResponse(
        _PAGE.substitute(
            title=title,
            entity=settings.legal_entity_name,
            email=settings.support_email,
            meta=meta if meta is not None else f"Última actualización: {_UPDATED}",
            verification=verification,
            body=Template(body).substitute(
                entity=settings.legal_entity_name,
                email=settings.support_email,
            ),
        )
    )


@router.get("/", response_class=HTMLResponse, summary="Portada de Citurno")
def home(request: Request) -> HTMLResponse:
    """Página principal: la usan Google Play y la pantalla de consentimiento."""
    return _render(
        request,
        "Agenda y citas para tu negocio",
        _HOME,
        meta="Gestión de citas y clientes para negocios de servicios",
    )


@router.get(
    "/confirmar",
    response_class=HTMLResponse,
    summary="Correo confirmado",
)
def email_confirmed(request: Request) -> HTMLResponse:
    """Destino del enlace de confirmación que Supabase envía por correo.

    Esta URL va en **Authentication → URL Configuration → Site URL**. Sin ella
    el enlace apunta al `localhost:3000` por defecto y el usuario ve
    `ERR_CONNECTION_REFUSED` justo después de confirmar.
    """
    return _render(
        request,
        "Correo confirmado",
        _CONFIRM,
        meta="Gracias por confirmar tu correo",
    )


@router.get(
    "/restablecer",
    response_class=HTMLResponse,
    summary="Nueva contraseña",
)
def reset_password(request: Request) -> HTMLResponse:
    """Formulario para elegir contraseña nueva desde el correo de Supabase.

    El enlace de recuperación llega con el token en el *fragment* de la URL, así
    que la contraseña se cambia desde el navegador del usuario y nunca pasa por
    este servidor. El `redirectTo` de la app apunta aquí.
    """
    settings = request.app.state.settings
    page = (
        _RESET_PAGE.replace("__SUPABASE_URL__", settings.supabase_url.rstrip("/"))
        .replace("__ANON_KEY__", settings.supabase_anon_key)
        .replace("__ENTITY__", settings.legal_entity_name)
    )
    return HTMLResponse(
        page,
        headers={
            # El token viaja en la URL: no se comparte con terceros ni se cachea.
            "Cache-Control": "no-store",
            "Referrer-Policy": "no-referrer",
        },
    )


@router.get(
    "/{name}.html",
    response_class=HTMLResponse,
    include_in_schema=False,
)
def site_verification(name: str) -> HTMLResponse:
    """Comprobante de propiedad para Google Search Console.

    Google Cloud exige demostrar que controlas el dominio de la página
    principal antes de verificar la marca OAuth. El backend no tiene carpeta
    de estáticos, así que devuelve el contenido exacto que espera Google para
    cualquier nombre `googleXXXX.html`, sin necesidad de desplegar un archivo.
    Se sirve como `text/html` porque Google lo trata como un archivo HTML.
    """
    if not _SITE_VERIFICATION.match(name):
        raise HTTPException(status_code=404, detail="Not Found")
    return HTMLResponse(f"google-site-verification: {name}.html")


@router.get("/privacidad", response_class=HTMLResponse, summary="Política de privacidad")
def privacy_policy(request: Request) -> HTMLResponse:
    return _render(request, "Política de privacidad", _PRIVACY)


@router.get("/terminos", response_class=HTMLResponse, summary="Términos del servicio")
def terms_of_service(request: Request) -> HTMLResponse:
    return _render(request, "Términos del servicio", _TERMS)


@router.get("/eliminar-cuenta", response_class=HTMLResponse, summary="Eliminar cuenta")
def account_deletion(request: Request) -> HTMLResponse:
    return _render(request, "Eliminar cuenta", _DELETION)
