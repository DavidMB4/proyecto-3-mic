# Pruebas del microservicio asistente con el catalogo simulado (catalogo_fixture.json).
# Ejecutar desde servicios/asistente:  python -m unittest discover tests

import json
import unittest
from pathlib import Path
from unittest.mock import patch

import httpx
from fastapi.testclient import TestClient

import asistente
import main
from cliente_catalogo import ClienteCatalogo

FIXTURE = json.loads((Path(__file__).parent / "catalogo_fixture.json").read_text(encoding="utf-8"))

RENTA = {
    "codigo_folio": "PER-202612-0001", "estado": "Registrado", "cliente": "Ana Lopez",
    "herramienta": "Taladro Percutor Inalámbrico 20V", "marca": "DeWalt",
    "duracion_dias": 2, "costo_total": 300.0, "deposito_garantia": 800.0,
}


def handler(request: httpx.Request):
    ruta = request.url.path
    if ruta == "/api/categorias/":
        return httpx.Response(200, json={"categorias": FIXTURE["categorias"]})
    if ruta == "/api/catalogo/":
        cat = request.url.params.get("categoria")
        items = [h for h in FIXTURE["catalogo"] if not cat or h["categoria"] == cat]
        return httpx.Response(200, json={"total": len(items), "catalogo": items})
    if ruta == "/api/rentas/PER-202612-0001/":
        return httpx.Response(200, json=RENTA)
    return httpx.Response(404, json={"error": "no encontrado"})


class AsistenteApiTests(unittest.TestCase):
    def setUp(self):
        cliente = ClienteCatalogo(base_url="http://catalogo", transport=httpx.MockTransport(handler))
        self._original = asistente.responder
        asistente.responder = lambda mensaje: self._original(mensaje, catalogo=cliente)
        self.client = TestClient(main.app)

    def tearDown(self):
        asistente.responder = self._original

    def chat(self, mensaje):
        return self.client.post("/api/asistente/", json={"mensaje": mensaje})

    def test_saludo_y_fuera_de_dominio(self):
        res = self.chat("hola")
        self.assertEqual(res.status_code, 200)
        self.assertIn("respuesta", res.json())

        res = self.chat("prestame una feria")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.json()["intencion"], "fuera_dominio")

    def test_catalogo_por_categoria_usa_datos_del_servicio_catalogo(self):
        data = self.chat("que tienen de carpinteria").json()
        self.assertIn("Carpintería", data["respuesta"])
        self.assertIn("Stock:", data["respuesta"])

    def test_rastreo_de_folio(self):
        data = self.chat("estado de PER-202612-0001").json()
        self.assertIn("Ana Lopez", data["respuesta"])

        data = self.chat("estado de PER-202612-0999").json()
        self.assertIn("No encontré", data["respuesta"])

    def test_mensaje_vacio_400(self):
        for mensaje in ("  ", None, [], 3):
            self.assertEqual(self.chat(mensaje).status_code, 400)

    def test_salud_revisa_modelo(self):
        with patch.object(asistente, "cargar_modelo", side_effect=FileNotFoundError):
            self.assertEqual(self.client.get("/salud").status_code, 503)


if __name__ == "__main__":
    unittest.main()
