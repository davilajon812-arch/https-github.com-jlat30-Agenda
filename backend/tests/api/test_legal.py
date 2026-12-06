"""Páginas legales públicas requeridas por las tiendas."""

from __future__ import annotations

from fastapi.testclient import TestClient

import pytest

PAGINAS = ("/", "/privacidad", "/terminos", "/eliminar-cuenta")


@pytest.mark.parametrize("ruta", PAGINAS)
def test_las_paginas_legales_son_publicas(client: TestClient, ruta: str) -> None:
    response = client.get(ruta)

    assert response.status_code == 200
    assert response.headers["content-type"].startswith("text/html")
    assert "Citurno" in response.text


def test_la_portada_sirve_para_la_pantalla_de_consentimiento(
    client: TestClient,
) -> None:
    """Google Cloud exige una página principal pública para el OAuth."""
    body = client.get("/").text

    assert "agenda" in body.lower()
    assert "/privacidad" in body
    assert "play.google.com/store/apps/details?id=com.jlaburto.citurno" in body
    assert "Última actualización" not in body


def test_la_politica_menciona_eliminacion_de_cuenta(client: TestClient) -> None:
    body = client.get("/privacidad").text

    assert "/eliminar-cuenta" in body
    assert "Supabase" in body
    assert "no vendemos datos personales" in body.lower()


def test_la_politica_declara_la_publicidad(client: TestClient) -> None:
    body = client.get("/privacidad").text

    assert "AdMob" in body
    assert "identificador de publicidad" in body
    assert "plan Pro no se muestra ningún anuncio" in body.replace("\n", " ")


def test_la_politica_muestra_el_correo_de_contacto(client: TestClient) -> None:
    body = client.get("/privacidad").text

    assert "davilajon812@gmail.com" in body


def test_la_pagina_de_eliminacion_explica_el_proceso(client: TestClient) -> None:
    body = client.get("/eliminar-cuenta").text

    assert "Ajustes" in body
    assert "Eliminar cuenta" in body


def test_la_pagina_de_eliminacion_declara_la_conservacion(
    client: TestClient,
) -> None:
    """Play exige indicar qué se conserva y por cuánto tiempo."""
    body = client.get("/eliminar-cuenta").text

    assert "Qué datos se eliminan" in body
    assert "Qué datos se conservan" in body
    assert "5 años" in body


def test_la_pagina_de_confirmacion_explica_el_siguiente_paso(
    client: TestClient,
) -> None:
    """El enlace del correo de Supabase (Site URL) apunta aquí."""
    response = client.get("/confirmar")

    assert response.status_code == 200
    assert "Correo confirmado" in response.text
    assert "Abrir Citurno en Google Play" in response.text
    assert "citurno.app" not in response.text  # no filtra el host interno


def test_sirve_el_archivo_de_verificacion_de_search_console(
    client: TestClient,
) -> None:
    response = client.get("/google1a2b3c4d5e6f7890.html")

    assert response.status_code == 200
    assert response.text == "google-site-verification: google1a2b3c4d5e6f7890.html"


def test_no_sirve_archivos_html_arbitrarios(client: TestClient) -> None:
    assert client.get("/privado.html").status_code == 404


def test_la_portada_incluye_la_etiqueta_de_search_console(
    client: TestClient, monkeypatch: pytest.MonkeyPatch
) -> None:
    """Método alternativo cuando el archivo HTML no basta."""
    from app.api.routes import legal

    monkeypatch.setattr(legal, "_SITE_VERIFICATION_TOKEN", "tok-de-prueba")

    body = client.get("/").text

    assert '<meta name="google-site-verification" content="tok-de-prueba">' in body
