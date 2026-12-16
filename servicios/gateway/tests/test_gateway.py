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

    def test_conserva_clave_y_cuerpo_al_reintentar_una_renta(self):
        intentos = []

        def primer_intento_falla(request):
            intentos.append((request.headers["Idempotency-Key"], request.content))
            if len(intentos) == 1:
                raise httpx.ConnectError("conexión fallida", request=request)
            return httpx.Response(201, json={"folio": 1})

        main.app.state.transport = httpx.MockTransport(primer_intento_falla)
        res = self.client.post("/api/rentas/", headers={"Idempotency-Key": "op-123"}, json={"duracion_dias": 2})
        self.assertEqual(res.status_code, 201)
        self.assertEqual(len(intentos), 2)
        self.assertEqual(intentos[0][0], "op-123")
        self.assertEqual(intentos[0], intentos[1])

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
        self.assertIn("Idempotency-Key", res.headers["Access-Control-Allow-Headers"])

    def test_estado_reporta_salud_de_servicios(self):
        CAIDOS.add("asistente")
        data = self.client.get("/").json()
        self.assertEqual(data["microservicios"]["catalogo"]["estado"], "activo")
        self.assertEqual(data["microservicios"]["asistente"]["estado"], "no disponible")
        self.assertEqual(data["estado"], "degradado")

    def test_sin_servicios_disponibles(self):
        CAIDOS.update(main.SERVICIOS)
        res = self.client.get("/salud")
        self.assertEqual(res.status_code, 503)
        self.assertEqual(res.json()["estado"], "no disponible")

    def test_timeout_de_lectura_no_reenvia_la_renta(self):
        intentos = []

        def timeout(request):
            intentos.append(request)
            raise httpx.ReadTimeout("Sin respuesta", request=request)

        main.app.state.transport = httpx.MockTransport(timeout)
        res = self.client.post("/api/rentas/", json={})
        self.assertEqual(res.status_code, 504)
        self.assertEqual(len(intentos), 1)

    def test_normaliza_ruta_sin_barra_final(self):
        res = self.client.get("/api/catalogo")
        self.assertEqual(res.json()["ruta"], "/api/catalogo/")


if __name__ == "__main__":
    unittest.main()
