"""Página pública con la que el cliente responde una cotización sin cuenta.

Se sirve en `/q/{slug}/{token}`. Es una página autocontenida que consume la
API pública `/api/v1/public/{slug}/quotations/{token}` y permite aceptar o
rechazar la cotización enviada, igual que la página de reservas.
"""

from __future__ import annotations

import json
from string import Template
from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import HTMLResponse
from psycopg import Connection

from app.core.db import get_connection
from app.services import public_quotations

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
<title>Cotización · $business_name</title>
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
  table { width: 100%; border-collapse: collapse; }
  td { padding: .55rem 0; border-bottom: 1px solid var(--line); vertical-align: top; }
  tr:last-child td { border-bottom: none; }
  td.right { text-align: right; font-weight: 600; white-space: nowrap; padding-left: .75rem; }
  .total-row {
    display: flex; justify-content: space-between; align-items: center;
    margin-top: .75rem; padding-top: .75rem; border-top: 1px solid var(--line);
    font-size: 1.05rem;
  }
  .notes { white-space: pre-wrap; margin: .15rem 0 0; }
  button { font: inherit; cursor: pointer; }
  .cta {
    display: block; width: 100%; border: none; border-radius: .75rem;
    background: var(--brand); color: #fff; font-weight: 700;
    padding: .85rem 1rem; margin-top: .5rem;
  }
  .cta:disabled { opacity: .6; cursor: default; }
  .ghost {
    display: block; width: 100%; border: 1px solid var(--line); border-radius: .75rem;
    background: #fff; color: var(--ink); font-weight: 600;
    padding: .75rem 1rem; margin-top: .6rem;
  }
  .ghost:disabled { opacity: .6; cursor: default; }
  .error { color: var(--danger); font-size: .85rem; margin-top: .6rem; display: none; }
  .tick { font-size: 2rem; line-height: 1; }
  footer { text-align: center; color: var(--muted); font-size: .78rem; padding: 1rem; }
  @media print {
    body { background: #fff; padding: 0; }
    header {
      background: #fff; color: #000; border-radius: 0;
      border-bottom: 2px solid #0F766E; padding: .25rem 0 1rem;
    }
    header .kicker { color: #0F766E; opacity: 1; }
    .header-actions, .no-print, #response-box, footer { display: none !important; }
    main { max-width: none; padding: 0; }
    .card { border: none; padding: 0; margin-bottom: .8rem; }
    .pill { border: 1px solid #0F766E; }
  }
</style>
</head>
<body>
<header>
  <div class="kicker">Cotización</div>
  <h1 id="biz-name">$business_name</h1>
  <div class="header-actions" id="biz-actions" hidden>
    <a class="hbtn" id="wa-business" target="_blank" rel="noopener">Escribir por WhatsApp</a>
  </div>
</header>
<main>
  <div id="loading" class="card center muted">Cargando cotización…</div>

  <div id="error" class="card center" hidden>
    <h2>Enlace no disponible</h2>
    <p class="muted" id="error-msg"></p>
  </div>

  <section id="content" hidden>
    <div class="card">
      <h2 id="title"></h2>
      <div class="muted" id="client"></div>
      <div class="pill" id="status"></div>
    </div>
    <div class="card">
      <table>
        <tbody id="items"></tbody>
      </table>
      <div class="total-row">
        <span>Total</span>
        <strong id="total"></strong>
      </div>
      <p class="muted" id="valid" hidden></p>
      <div id="notes-box" hidden>
        <div class="muted">Notas y condiciones</div>
        <p class="notes" id="notes"></p>
      </div>
    </div>

    <div class="card" id="response-box" hidden>
      <h2>¿Qué quieres hacer?</h2>
      <p class="muted" style="margin-top:0">Al responder, el negocio verá tu decisión en su agenda.</p>
      <button class="cta" id="accept">Aceptar cotización</button>
      <button class="ghost" id="reject">Rechazarla</button>
      <div class="error" id="response-error"></div>
    </div>

    <div class="card no-print" id="print-box" hidden>
      <button class="ghost" id="print-quote">Descargar PDF</button>
    </div>

    <div class="card center" id="answered" hidden>
      <div class="tick" id="answered-icon"></div>
      <h2 id="answered-title" style="margin-top:.5rem"></h2>
      <p class="muted" id="answered-lead"></p>
    </div>
  </section>

  <footer>Cotizaciones gestionadas con $business_name</footer>
</main>
<script>
const SLUG = $slug_json;
const TOKEN = $token_json;
const API = "/api/v1/public/" + encodeURIComponent(SLUG)
  + "/quotations/" + encodeURIComponent(TOKEN);
const el = (id) => document.getElementById(id);
const esc = (text) => String(text == null ? "" : text)
  .replace(/&/g, "&amp;").replace(/</g, "&lt;")
  .replace(/>/g, "&gt;").replace(/"/g, "&quot;");

const STATUS = {
  borrador: "En preparación",
  enviada: "Pendiente de respuesta",
  aceptada: "Aceptada",
  rechazada: "Rechazada",
  cancelada: "Cancelada",
};

function money(value, currency) {
  try {
    return new Intl.NumberFormat("es", {
      style: "currency",
      currency: currency,
      maximumFractionDigits: 2,
    }).format(value || 0);
  } catch (e) {
    return (currency || "") + " " + Number(value || 0).toFixed(2);
  }
}

function dateLabel(value) {
  if (!value) return "";
  const parsed = new Date(value + "T00:00:00");
  return isNaN(parsed) ? value : parsed.toLocaleDateString("es", {
    day: "numeric", month: "long", year: "numeric",
  });
}

function quantityLabel(value) {
  const number = Number(value || 0);
  return Number.isInteger(number) ? String(number) : String(number);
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

function render(quotation) {
  el("biz-name").textContent = quotation.business_name;
  document.title = "Cotización · " + quotation.business_name;
  el("title").textContent = quotation.title;
  el("client").textContent = "Para " + quotation.client_name;
  el("status").textContent = STATUS[quotation.status] || quotation.status;
  el("items").innerHTML = (quotation.items || []).map(function (item) {
    return "<tr><td>" + esc(item.description)
      + "<br><span class='muted'>" + esc(quantityLabel(item.quantity)) + " × "
      + esc(money(item.unit_price, quotation.currency)) + "</span></td>"
      + "<td class='right'>" + esc(money(item.total, quotation.currency)) + "</td></tr>";
  }).join("");
  el("total").textContent = money(quotation.total, quotation.currency);

  if (quotation.valid_until) {
    el("valid").hidden = false;
    el("valid").textContent = (quotation.expired ? "Venció el " : "Válida hasta el ")
      + dateLabel(quotation.valid_until);
  }
  if (quotation.notes) {
    el("notes-box").hidden = false;
    el("notes").textContent = quotation.notes;
  }

  if (quotation.can_respond) {
    el("response-box").hidden = false;
    el("answered").hidden = true;
  } else {
    el("response-box").hidden = true;
    el("answered").hidden = false;
    let icon = "⏳";
    let title = "Cotización en preparación";
    let lead = "El negocio todavía no la ha enviado.";
    if (quotation.status === "aceptada") {
      icon = "✅"; title = "Cotización aceptada";
      lead = "El negocio verá que aceptaste la propuesta.";
    } else if (quotation.status === "rechazada") {
      icon = "❌"; title = "Cotización rechazada";
      lead = "El negocio verá que no aceptaste la propuesta.";
    } else if (quotation.status === "cancelada") {
      icon = "🚫"; title = "Cotización cancelada";
      lead = "Comunícate con el negocio si necesitas otra.";
    } else if (quotation.expired) {
      icon = "⌛"; title = "Cotización vencida";
      lead = "Pide al negocio una cotización actualizada.";
    }
    el("answered-icon").textContent = icon;
    el("answered-title").textContent = title;
    el("answered-lead").textContent = lead;
  }

  const phone = (quotation.business_phone || "").replace(/[^0-9]/g, "");
  if (phone) {
    el("wa-business").href = "https://wa.me/" + phone + "?text="
      + encodeURIComponent("Hola, sobre la cotización: " + quotation.title);
    el("biz-actions").hidden = false;
  }

  el("loading").hidden = true;
  el("content").hidden = false;
  el("print-box").hidden = false;
}

async function respond(kind) {
  const question = kind === "accept"
    ? "¿Aceptar esta cotización?"
    : "¿Rechazar esta cotización?";
  if (!confirm(question)) return;
  const error = el("response-error");
  error.style.display = "none";
  el("accept").disabled = true;
  el("reject").disabled = true;
  try {
    const quotation = await api("/" + (kind === "accept" ? "accept" : "reject"), {
      method: "POST",
    });
    render(quotation);
  } catch (e) {
    error.textContent = e.message;
    error.style.display = "block";
  } finally {
    el("accept").disabled = false;
    el("reject").disabled = false;
  }
}

el("accept").addEventListener("click", function () { respond("accept"); });
el("reject").addEventListener("click", function () { respond("reject"); });
el("print-quote").addEventListener("click", function () { window.print(); });

(async function boot() {
  try {
    const quotation = await api("");
    render(quotation);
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
    "/q/{slug}/{token}",
    response_class=HTMLResponse,
    summary="Página pública de una cotización",
)
def public_quotation_page(
    slug: str, token: str, request: Request, conn: ConnectionDep
) -> HTMLResponse:
    """Sirve la página; el navegador pide la cotización a la API.

    Si el enlace no sirve se entrega igual la página: su JavaScript muestra el
    aviso de "enlace no disponible".
    """
    try:
        name = public_quotations.load_business_name(conn, slug) or "Cotización"
    except HTTPException:
        name = "Cotización"

    base = str(request.base_url).rstrip("/")
    public_url = f"{base}/q/{slug}/{token}"
    description = "Revisa y responde esta cotización en línea."

    return HTMLResponse(
        _PAGE.safe_substitute(
            business_name=_escape(name),
            slug_json=json.dumps(slug),
            token_json=json.dumps(token),
            og_title=_escape(f"{name} · Cotización"),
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
