# cliente HTTP hacia el microservicio de catalogo y rentas

import os
from urllib.parse import quote

import httpx

CATALOGO_URL = os.environ.get("CATALOGO_URL", "http://127.0.0.1:8001").rstrip("/")
TIMEOUT = float(os.environ.get("CATALOGO_TIMEOUT", "10"))


class CatalogoNoDisponible(Exception):
    pass


class ClienteCatalogo:
    def __init__(self, base_url: str = CATALOGO_URL, transport=None):
        self._http = httpx.Client(base_url=base_url, timeout=TIMEOUT, transport=transport)

    def _get(self, ruta: str, params: dict | None = None, permitir_404=False):
        try:
            respuesta = self._http.get(ruta, params=params)
            if permitir_404 and respuesta.status_code in (400, 404):
                return None
            respuesta.raise_for_status()
        except httpx.HTTPError as error:
            raise CatalogoNoDisponible(f"No se pudo consultar el servicio de catálogo: {error}") from error
        return respuesta.json()

    def herramientas(self, categoria: str | None = None) -> list[dict]:
        params = {"categoria": categoria} if categoria else None
        return self._get("/api/catalogo/", params)["catalogo"]

    def categorias(self) -> list[dict]:
        return self._get("/api/categorias/")["categorias"]

    def renta_por_folio(self, codigo_folio: str) -> dict | None:
        return self._get(f"/api/rentas/{quote(codigo_folio)}/", permitir_404=True)
