# Pruebas del API Gateway: enrutamiento a cada microservicio, CORS y 503 si uno esta caido.
# Ejecutar desde servicios/gateway:  python -m unittest discover tests

import unittest

import httpx
from fastapi.testclient import TestClient

import main

CAIDOS = set()


def handler(request: httpx.Request):
    puerto = request.url.port
    servicio = {8001: "catalogo", 8002: "recomendador", 8003: "asistente"}[puerto]
    if servicio in CAIDOS:
        raise httpx.ConnectError("caido", request=request)
    return httpx.Response(200, json={"atendido_por": servicio, "ruta": request.url.path,
                                     "query": request.url.query.decode("utf-8"),
                                     "cuerpo": request.content.decode("utf-8")})


class GatewayTests(unittest.TestCase):
    def setUp(self):
        CAIDOS.clear()
        main.app.state.transport = httpx.MockTransport(handler)
        self.client = TestClient(main.app)

    def tearDown(self):
        main.app.state.transport = None

    def test_enrutamiento(self):
        casos = {
            ("GET", "/api/categorias/"): "catalogo",
            ("GET", "/api/catalogo/"): "catalogo",
            ("GET", "/api/catalogo/3/"): "catalogo",
            ("POST", "/api/rentas/"): "catalogo",
            ("GET", "/api/rentas/PER-202612-0001/"): "catalogo",
            ("POST", "/api/rentas/PER-202612-0001/devolver/"): "catalogo",
            ("POST", "/api/recomendar/"): "recomendador",
            ("POST", "/api/asistente/"): "asistente",
        }
        for (metodo, ruta), esperado in casos.items():
            res = self.client.request(metodo, ruta)
            self.assertEqual(res.status_code, 200, ruta)
            self.assertEqual(res.json()["atendido_por"], esperado, ruta)
            self.assertEqual(res.json()["ruta"], ruta)

    def test_reenvia_query_y_cuerpo(self):
        res = self.client.get("/api/catalogo/?categoria=pintura")
        self.assertIn("categoria=pintura", res.json()["query"])
        res = self.client.post("/api/asistente/", json={"mensaje": "hola"})
        self.assertIn("hola", res.json()["cuerpo"])

    def test_ruta_desconocida_404(self):
        self.assertEqual(self.client.get("/api/otra/").status_code, 404)

    def test_503_si_microservicio_caido(self):
        CAIDOS.add("recomendador")
        res = self.client.post("/api/recomendar/", json={})
        self.assertEqual(res.status_code, 503)
        # el resto sigue funcionando (aislamiento de fallas)
        self.assertEqual(self.client.get("/api/catalogo/").status_code, 200)

    def test_cors(self):
        res = self.client.get("/api/catalogo/")
        self.assertEqual(res.headers.get("Access-Control-Allow-Origin"), "*")
        res = self.client.options("/api/recomendar/")
        self.assertEqual(res.status_code, 200)
        self.assertIn("POST", res.headers.get("Access-Control-Allow-Methods", ""))

    def test_estado_reporta_salud_de_servicios(self):
        CAIDOS.add("asistente")
        data = self.client.get("/").json()
        self.assertEqual(data["microservicios"]["catalogo"]["estado"], "activo")
        self.assertEqual(data["microservicios"]["asistente"]["estado"], "no disponible")


if __name__ == "__main__":
    unittest.main()
