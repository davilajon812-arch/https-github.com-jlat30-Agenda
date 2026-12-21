"""Página pública con la que el cliente consulta su membresía sin cuenta.

Se sirve en `/m/{slug}/{token}`. Consume la API pública
`/api/v1/public/{slug}/memberships/{token}` y muestra si la membresía está
vigente, vencida o cancelada.
"""

from __future__ import annotations

import json
from string import Template
from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import HTMLResponse
from psycopg import Connection

from app.core.db import get_connection
from app.services import public_memberships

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
<title>Membresía · $business_name</title>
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
    --ok: #047857;
    --warn: #b45309;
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
    display: inline-block; margin-top: .4rem; padding: .2rem .7rem;
    border-radius: 999px; font-size: .8rem; font-weight: 700;
    background: var(--brand-soft); color: var(--ok);
  }
  .pill.off { background: #fee2e2; color: var(--danger); }
  .pill.warn { background: #fef3c7; color: var(--warn); }
  dl { margin: 0; display: grid; grid-template-columns: auto 1fr; gap: .35rem .9rem; font-size: .9rem; }
  dt { color: var(--muted); }
  dd { margin: 0; font-weight: 600; }
  footer { text-align: center; color: var(--muted); font-size: .78rem; padding: 1rem; }
</style>
</head>
<body>
<header>
  <div class="kicker">Membresía</div>
  <h1 id="biz-name">$business_name</h1>
  <div class="header-actions" id="biz-actions" hidden>
    <a class="hbtn" id="wa-business" target="_blank" rel="noopener">Escribir por WhatsApp</a>
  </div>
</header>
<main>
  <div id="loading" class="card center muted">Cargando membresía…</div>

  <div id="error" class="card center" hidden>
    <h2>Enlace no disponible</h2>
    <p class="muted" id="error-msg"></p>
  </div>

  <section id="content" hidden>
    <div class="card center">
      <h2 id="plan-name"></h2>
      <div class="pill" id="status-pill"></div>
      <p class="muted" id="status-lead"></p>
    </div>
    <div class="card">
      <dl>
        <dt>Cliente</dt><dd id="client-name"></dd>
        <dt>Desde</dt><dd id="starts-on"></dd>
        <dt>Hasta</dt><dd id="ends-on"></dd>
      </dl>
    </div>
  </section>

  <footer>Membresías gestionadas con $business_name</footer>
</main>
<script>
const SLUG = $slug_json;
const TOKEN = $token_json;
const API = "/api/v1/public/" + encodeURIComponent(SLUG)
  + "/memberships/" + encodeURIComponent(TOKEN);
const el = (id) => document.getElementById(id);

function dateLabel(value) {
  if (!value) return "";
  const parsed = new Date(value + "T00:00:00");
  return isNaN(parsed) ? value : parsed.toLocaleDateString("es", {
    day: "numeric", month: "long", year: "numeric",
  });
}

async function api() {
  const response = await fetch(API);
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

function render(membership) {
  el("biz-name").textContent = membership.business_name;
  document.title = "Membresía · " + membership.business_name;
  el("plan-name").textContent = membership.plan_name;
  el("client-name").textContent = membership.client_name;
  el("starts-on").textContent = dateLabel(membership.starts_on);
  el("ends-on").textContent = dateLabel(membership.ends_on);

  const pill = el("status-pill");
  const lead = el("status-lead");
  if (membership.status === "cancelada") {
    pill.textContent = "Cancelada";
    pill.className = "pill off";
    lead.textContent = "Esta membresía fue cancelada. Comunícate con el negocio si tienes dudas.";
  } else if (membership.active) {
    pill.textContent = "Vigente";
    pill.className = "pill";
    lead.textContent = "Muestra esta pantalla cuando te la soliciten en el negocio.";
  } else {
    pill.textContent = "Vencida";
    pill.className = "pill warn";
    lead.textContent = "La vigencia terminó el " + dateLabel(membership.ends_on) + ".";
  }

  const phone = (membership.business_phone || "").replace(/[^0-9]/g, "");
  if (phone) {
    el("wa-business").href = "https://wa.me/" + phone + "?text="
      + encodeURIComponent("Hola, sobre mi membresía: " + membership.plan_name);
    el("biz-actions").hidden = false;
  }

  el("loading").hidden = true;
  el("content").hidden = false;
}

(async function boot() {
  try {
    const membership = await api();
    render(membership);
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
    "/m/{slug}/{token}",
    response_class=HTMLResponse,
    summary="Página pública de una membresía",
)
def public_membership_page(
    slug: str, token: str, request: Request, conn: ConnectionDep
) -> HTMLResponse:
    """Sirve la página; el navegador pide la membresía a la API."""
    try:
        name = public_memberships.load_business_name(conn, slug) or "Membresía"
    except HTTPException:
        name = "Membresía"

    base = str(request.base_url).rstrip("/")
    public_url = f"{base}/m/{slug}/{token}"
    description = "Consulta la vigencia de tu membresía en línea."

    return HTMLResponse(
        _PAGE.safe_substitute(
            business_name=_escape(name),
            slug_json=json.dumps(slug),
            token_json=json.dumps(token),
            og_title=_escape(f"{name} · Membresía"),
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
