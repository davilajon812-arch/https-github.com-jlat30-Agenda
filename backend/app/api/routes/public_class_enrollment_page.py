"""Página pública de una inscripción a clase, sin cuenta.

Se sirve en `/c/{slug}/{token}`. Consume la API pública
`/api/v1/public/{slug}/class-enrollments/{token}` y permite cancelar la
inscripción mientras siga vigente.
"""

from __future__ import annotations

import json
from string import Template
from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import HTMLResponse
from psycopg import Connection

from app.core.db import get_connection
from app.services import public_class_enrollments

router = APIRouter(tags=["public"])

ConnectionDep = Annotated[Connection[Any], Depends(get_connection)]

_PAGE = Template(
    """<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="theme-color" content="#0F766E">
<meta name="robots" content="noindex">
<title>Clase · $business_name</title>
<meta property="og:type" content="website">
<meta property="og:site_name" content="$business_name">
<meta property="og:title" content="$og_title">
<meta property="og:description" content="$og_description">
<meta property="og:url" content="$public_url">
<link rel="canonical" href="$public_url">
<style>
  :root {
    --brand: #0F766E;
    --brand-soft: #ECFDF5;
    --ink: #0f172a;
    --muted: #64748b;
    --line: #e2e8f0;
    --bg: #f6f9f8;
    --card: #ffffff;
    --danger: #b91c1c;
    color-scheme: light;
  }
  * { box-sizing: border-box; -webkit-tap-highlight-color: transparent; }
  body {
    margin: 0;
    font-family: "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif;
    background: var(--bg);
    color: var(--ink);
    line-height: 1.5;
    padding-bottom: 2rem;
  }
  header {
    background: var(--brand);
    color: #fff;
    padding: 1.4rem 1.25rem 1.6rem;
    border-radius: 0 0 1.5rem 1.5rem;
  }
  header .kicker { font-size: .72rem; letter-spacing: .12em; text-transform: uppercase; opacity: .85; }
  header h1 { margin: .35rem 0 0; font-size: 1.35rem; line-height: 1.2; }
  .header-actions { display: flex; gap: .5rem; margin-top: .85rem; }
  .hbtn {
    flex: 1; text-align: center; text-decoration: none; font-size: .85rem; font-weight: 600;
    color: #fff; border: 1px solid rgba(255,255,255,.55); border-radius: .65rem;
    padding: .5rem .4rem;
  }
  main { max-width: 32rem; margin: 0 auto; padding: 1.25rem 1rem 0; }
  .card {
    background: var(--card);
    border: 1px solid var(--line);
    border-radius: 1rem;
    padding: 1rem;
    margin-bottom: .9rem;
  }
  .center { text-align: center; }
  h2 { font-size: 1.05rem; margin: 0 0 .4rem; }
  .muted { color: var(--muted); font-size: .85rem; }
  .pill {
    display: inline-block; margin-top: .4rem; padding: .15rem .6rem;
    border-radius: 999px; background: var(--brand-soft); color: var(--brand);
    font-size: .78rem; font-weight: 600;
  }
  dl { margin: 0; display: grid; grid-template-columns: auto 1fr; gap: .35rem .9rem; font-size: .9rem; }
  dt { color: var(--muted); }
  dd { margin: 0; font-weight: 600; }
  button { font: inherit; cursor: pointer; }
  .ghost {
    display: block; width: 100%; border: 1px solid var(--line); border-radius: .75rem;
    background: #fff; color: var(--danger); font-weight: 600;
    padding: .75rem 1rem; margin-top: .6rem;
  }
  .ghost:disabled { opacity: .6; cursor: default; }
  .error { color: var(--danger); font-size: .85rem; margin-top: .6rem; display: none; }
  footer { text-align: center; color: var(--muted); font-size: .78rem; padding: 1rem; }
</style>
</head>
<body>
<header>
  <div class="kicker">Clase grupal</div>
  <h1 id="biz-name">$business_name</h1>
  <div class="header-actions" id="biz-actions" hidden>
    <a class="hbtn" id="wa-business" target="_blank" rel="noopener">Escribir por WhatsApp</a>
  </div>
</header>
<main>
  <div id="loading" class="card center muted">Cargando inscripción…</div>

  <div id="error" class="card center" hidden>
    <h2>Enlace no disponible</h2>
    <p class="muted" id="error-msg"></p>
  </div>

  <section id="content" hidden>
    <div class="card">
      <h2 id="class-name"></h2>
      <div class="pill" id="status-pill"></div>
    </div>
    <div class="card">
      <dl>
        <dt>Cliente</dt><dd id="client-name"></dd>
        <dt>Inicio</dt><dd id="starts-at"></dd>
        <dt>Fin</dt><dd id="ends-at"></dd>
        <dt>Instructor</dt><dd id="instructor"></dd>
      </dl>
    </div>
    <div class="card" id="cancel-box" hidden>
      <p class="muted" style="margin-top:0">Todavía puedes cancelar tu inscripción.</p>
      <button class="ghost" id="cancel-enrollment">Cancelar inscripción</button>
      <div class="error" id="cancel-error"></div>
    </div>
  </section>

  <footer>Clases gestionadas con $business_name</footer>
</main>
<script>
const SLUG = $slug_json;
const TOKEN = $token_json;
const API = "/api/v1/public/" + encodeURIComponent(SLUG)
  + "/class-enrollments/" + encodeURIComponent(TOKEN);
const el = (id) => document.getElementById(id);

const STATUS = {
  inscrita: "Inscripción confirmada",
  asistio: "Asististe a la clase",
  cancelada: "Inscripción cancelada",
};

function dateTimeLabel(value, timezone) {
  if (!value) return "";
  const parsed = new Date(value);
  if (isNaN(parsed)) return String(value);
  try {
    return parsed.toLocaleString("es", {
      day: "numeric", month: "long", year: "numeric",
      hour: "2-digit", minute: "2-digit",
      timeZone: timezone || undefined,
    });
  } catch (e) {
    return parsed.toLocaleString("es");
  }
}

async function api(path, options) {
  const response = await fetch(API + path, options || {});
  let body = null;
  try { body = await response.json(); } catch (e) { body = null; }
  if (!response.ok) {
    const detail = body && body.detail;
    throw new Error(typeof detail === "string"
      ? detail
      : "No se pudo completar la operación");
  }
  return body;
}

function render(enrollment) {
  el("biz-name").textContent = enrollment.business_name;
  document.title = "Clase · " + enrollment.business_name;
  el("class-name").textContent = enrollment.class_name;
  el("status-pill").textContent = STATUS[enrollment.status] || enrollment.status;
  el("client-name").textContent = enrollment.client_name;
  el("starts-at").textContent = dateTimeLabel(enrollment.starts_at, enrollment.timezone);
  el("ends-at").textContent = dateTimeLabel(enrollment.ends_at, enrollment.timezone);
  el("instructor").textContent = enrollment.instructor || "—";
  el("cancel-box").hidden = !enrollment.can_cancel;

  const phone = (enrollment.business_phone || "").replace(/[^0-9]/g, "");
  if (phone) {
    el("wa-business").href = "https://wa.me/" + phone + "?text="
      + encodeURIComponent("Hola, sobre la clase: " + enrollment.class_name);
    el("biz-actions").hidden = false;
  }

  el("loading").hidden = true;
  el("content").hidden = false;
}

async function cancelEnrollment() {
  if (!confirm("¿Cancelar tu inscripción?")) return;
  const error = el("cancel-error");
  error.style.display = "none";
  el("cancel-enrollment").disabled = true;
  try {
    const enrollment = await api("/cancel", { method: "POST" });
    render(enrollment);
  } catch (e) {
    error.textContent = e.message;
    error.style.display = "block";
  } finally {
    el("cancel-enrollment").disabled = false;
  }
}

el("cancel-enrollment").addEventListener("click", cancelEnrollment);

(async function boot() {
  try {
    const enrollment = await api("");
    render(enrollment);
  } catch (e) {
    el("loading").hidden = true;
    el("error").hidden = false;
    el("error-msg").textContent = e.message;
  }
})();
</script>
</body>
</html>
"""
)


@router.get(
    "/c/{slug}/{token}",
    response_class=HTMLResponse,
    summary="Página pública de una inscripción a clase",
)
def public_class_enrollment_page(
    slug: str, token: str, request: Request, conn: ConnectionDep
) -> HTMLResponse:
    """Sirve la página; el navegador pide la inscripción a la API."""
    try:
        name = public_class_enrollments.load_business_name(conn, slug) or "Clase"
    except HTTPException:
        name = "Clase"

    base = str(request.base_url).rstrip("/")
    public_url = f"{base}/c/{slug}/{token}"
    description = "Consulta los detalles de tu clase en línea."

    return HTMLResponse(
        _PAGE.safe_substitute(
            business_name=_escape(name),
            slug_json=json.dumps(slug),
            token_json=json.dumps(token),
            og_title=_escape(f"{name} · Clase"),
            og_description=_escape(description),
            public_url=_escape(public_url),
        )
    )


def _escape(value: str) -> str:
    return (
        value.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace('"', "&quot;")
    )
