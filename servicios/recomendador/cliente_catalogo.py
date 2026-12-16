# cliente HTTP hacia el microservicio de catalogo (unica fuente de verdad del stock)

import os

import httpx

CATALOGO_URL = os.environ.get("CATALOGO_URL", "http://127.0.0.1:8001").rstrip("/")
TIMEOUT = float(os.environ.get("CATALOGO_TIMEOUT", "10"))


class CatalogoNoDisponible(Exception):
    pass


class ClienteCatalogo:
    def __init__(self, base_url: str = CATALOGO_URL, transport=None):
        self._http = httpx.Client(base_url=base_url, timeout=TIMEOUT, transport=transport)

    def herramientas_de_subcategoria(self, subcategoria: str) -> list[dict]:
        try:
            respuesta = self._http.get("/api/catalogo/", params={"subcategoria": subcategoria})
            respuesta.raise_for_status()
        except httpx.HTTPError as error:
            raise CatalogoNoDisponible(f"No se pudo consultar el servicio de catálogo: {error}") from error
        # mismo orden que el monolito (por id) para desempates estables del ranking
        return sorted(respuesta.json()["catalogo"], key=lambda h: h["id"])
