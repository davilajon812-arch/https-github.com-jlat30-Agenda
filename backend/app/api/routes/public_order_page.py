"""Página pública con la que el cliente consulta el avance de su pedido.

Se sirve en `/p/{slug}/{token}`. Es una página autocontenida que consume la
API pública `/api/v1/public/{slug}/orders/{token}` y permite cancelar el
pedido mientras el negocio todavía no empieza a prepararlo.
"""

from __future__ import annotations

import json
from string import Template
from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import HTMLResponse
from psycopg import Connection

from app.core.db import get_connection
from app.services import public_orders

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
<title>Pedido · $business_name</title>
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
  .steps { list-style: none; margin: 0; padding: 0; }
  .steps li {
    display: flex; align-items: center; gap: .6rem;
    padding: .3rem 0; color: var(--muted); font-size: .9rem;
  }
  .steps li .dot { width: .65rem; height: .65rem; border-radius: 50%; background: var(--line); }
  .steps li.done { color: var(--ink); }
  .steps li.done .dot { background: var(--brand); }
  .steps li.current { font-weight: 700; color: var(--brand); }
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
  <div class="kicker">Pedido</div>
  <h1 id="biz-name">$business_name</h1>
  <div class="header-actions" id="biz-actions" hidden>
    <a class="hbtn" id="wa-business" target="_blank" rel="noopener">Escribir por WhatsApp</a>
  </div>
</header>
<main>
  <div id="loading" class="card center muted">Cargando pedido…</div>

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
      <h2>Avance de tu pedido</h2>
      <ol class="steps" id="steps"></ol>
      <p class="muted" id="cancelled-note" hidden>
        Este pedido fue cancelado. Escríbele al negocio si tienes dudas.
      </p>
    </div>
    <div class="card">
      <table>
        <tbody id="items"></tbody>
      </table>
      <div class="total-row">
        <span>Total</span>
        <strong id="total"></strong>
      </div>
      <div id="notes-box" hidden>
        <div class="muted">Notas</div>
        <p class="notes" id="notes"></p>
      </div>
    </div>
    <div class="card" id="cancel-box" hidden>
      <p class="muted" style="margin-top:0">Todavía puedes cancelar este pedido.</p>
      <button class="ghost" id="cancel-order">Cancelar pedido</button>
      <div class="error" id="cancel-error"></div>
    </div>
  </section>

  <footer>Pedidos gestionados con $business_name</footer>
</main>
<script>
const SLUG = $slug_json;
const TOKEN = $token_json;
const API = "/api/v1/public/" + encodeURIComponent(SLUG)
  + "/orders/" + encodeURIComponent(TOKEN);
const el = (id) => document.getElementById(id);
const esc = (text) => String(text == null ? "" : text)
  .replace(/&/g, "&amp;").replace(/</g, "&lt;")
  .replace(/>/g, "&gt;").replace(/"/g, "&quot;");

const STATUS = {
  pendiente: "Pendiente",
  confirmado: "Confirmado",
  en_preparacion: "En preparación",
  listo: "Listo",
  entregado: "Entregado",
  cancelado: "Cancelado",
};

const STEPS = [
  { key: "pendiente", label: "Recibido" },
  { key: "confirmado", label: "Confirmado" },
  { key: "en_preparacion", label: "En preparación" },
  { key: "listo", label: "Listo" },
  { key: "entregado", label: "Entregado" },
];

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

function renderSteps(status) {
  const current = STEPS.findIndex(function (step) { return step.key === status; });
  el("steps").innerHTML = STEPS.map(function (step, index) {
    const classes = ["step"];
    if (current >= 0 && index <= current) classes.push("done");
    if (index === current) classes.push("current");
    return "<li class='" + classes.join(" ") + "'><span class='dot'></span>"
      + esc(step.label) + "</li>";
  }).join("");
}

function render(order) {
  el("biz-name").textContent = order.business_name;
  document.title = "Pedido · " + order.business_name;
  el("title").textContent = order.title;
  el("client").textContent = "Para " + order.client_name;
  el("status").textContent = STATUS[order.status] || order.status;
  el("items").innerHTML = (order.items || []).map(function (item) {
    return "<tr><td>" + esc(item.description)
      + "<br><span class='muted'>" + esc(quantityLabel(item.quantity)) + " × "
      + esc(money(item.unit_price, order.currency)) + "</span></td>"
      + "<td class='right'>" + esc(money(item.total, order.currency)) + "</td></tr>";
  }).join("");
  el("total").textContent = money(order.total, order.currency);

  if (order.notes) {
    el("notes-box").hidden = false;
    el("notes").textContent = order.notes;
  }

  if (order.status === "cancelado") {
    el("steps").innerHTML = "";
    el("cancelled-note").hidden = false;
  } else {
    el("cancelled-note").hidden = true;
    renderSteps(order.status);
  }
  el("cancel-box").hidden = !order.can_cancel;

  const phone = (order.business_phone || "").replace(/[^0-9]/g, "");
  if (phone) {
    el("wa-business").href = "https://wa.me/" + phone + "?text="
      + encodeURIComponent("Hola, sobre el pedido: " + order.title);
    el("biz-actions").hidden = false;
  }

  el("loading").hidden = true;
  el("content").hidden = false;
}

async function cancelOrder() {
  if (!confirm("¿Cancelar este pedido?")) return;
  const error = el("cancel-error");
  error.style.display = "none";
  el("cancel-order").disabled = true;
  try {
    const order = await api("/cancel", { method: "POST" });
    render(order);
  } catch (e) {
    error.textContent = e.message;
    error.style.display = "block";
  } finally {
    el("cancel-order").disabled = false;
  }
}

el("cancel-order").addEventListener("click", cancelOrder);

(async function boot() {
  try {
    const order = await api("");
    render(order);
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
    "/p/{slug}/{token}",
    response_class=HTMLResponse,
    summary="Página pública de un pedido",
)
def public_order_page(
    slug: str, token: str, request: Request, conn: ConnectionDep
) -> HTMLResponse:
    """Sirve la página; el navegador pide el pedido a la API."""
    try:
        name = public_orders.load_business_name(conn, slug) or "Pedido"
    except HTTPException:
        name = "Pedido"

    base = str(request.base_url).rstrip("/")
    public_url = f"{base}/p/{slug}/{token}"
    description = "Consulta el avance de tu pedido en línea."

    return HTMLResponse(
        _PAGE.safe_substitute(
            business_name=_escape(name),
            slug_json=json.dumps(slug),
            token_json=json.dumps(token),
            og_title=_escape(f"{name} · Pedido"),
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
