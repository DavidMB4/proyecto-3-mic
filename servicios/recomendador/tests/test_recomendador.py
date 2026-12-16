# Pruebas del microservicio recomendador.
# El catalogo se simula con un transporte HTTP falso que sirve catalogo_fixture.json,
# asi el servicio se prueba aislado (sin levantar el microservicio de catalogo).
# Ejecutar desde servicios/recomendador:  python -m unittest discover tests

import copy
import json
import unittest
from pathlib import Path
from unittest.mock import patch

import httpx
from fastapi.testclient import TestClient

import main
import motor
from cliente_catalogo import ClienteCatalogo

FIXTURE = json.loads((Path(__file__).parent / "catalogo_fixture.json").read_text(encoding="utf-8"))


class CatalogoFalso:
    def __init__(self):
        self.herramientas = copy.deepcopy(FIXTURE["catalogo"])
        self.caido = False

    def handler(self, request: httpx.Request):
        if self.caido:
            raise httpx.ConnectError("servicio caido", request=request)
        sub = request.url.params.get("subcategoria")
        items = [h for h in self.herramientas if not sub or h["subcategoria"] == sub]
        return httpx.Response(200, json={"total": len(items), "catalogo": items})

    def poner_stock(self, nombre=None, subcategoria=None, stock=0):
        for h in self.herramientas:
            if h["nombre"] == nombre or h["subcategoria"] == subcategoria:
                h["stock"] = stock


class RecomendadorApiTests(unittest.TestCase):
    def setUp(self):
        self.catalogo = CatalogoFalso()
        cliente = ClienteCatalogo(base_url="http://catalogo", transport=httpx.MockTransport(self.catalogo.handler))
        motor.obtener_recomendador.cache_clear()
        self._original = main.obtener_recomendador
        recomendador = motor.RecomendadorHerramientas(catalogo=cliente)
        main.obtener_recomendador = lambda: recomendador
        self.client = TestClient(main.app)

    def tearDown(self):
        main.obtener_recomendador = self._original

    def recomendar(self, **datos):
        return self.client.post("/api/recomendar/", json=datos)

    def test_distingue_portatil_vs_potente(self):
        res = self.recomendar(categoria="construccion", subcategoria="perforacion", intensidad="medio",
                              area_trabajo="sin_corriente", duracion_dias=2, experiencia_usuario="intermedio")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.json()["eleccion"], "Taladro Percutor Inalámbrico 20V")
        self.assertFalse(res.json()["corregido_por_reglas"])

        res = self.recomendar(categoria="construccion", subcategoria="perforacion", intensidad="medio",
                              area_trabajo="interior_cerrado", duracion_dias=4, experiencia_usuario="intermedio")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.json()["eleccion"], "Rotomartillo Eléctrico SDS Plus 1100W")
        self.assertFalse(res.json()["corregido_por_reglas"])

    def test_regla_riesgo_alto_principiante(self):
        data = self.recomendar(categoria="construccion", subcategoria="demolicion", intensidad="pesado",
                               area_trabajo="exterior_abierto", duracion_dias=3,
                               experiencia_usuario="principiante").json()
        self.assertTrue(data["corregido_por_reglas"])
        self.assertEqual(data["preferido_por_modelo"], "Demoledor Hexagonal Industrial 30kg")
        self.assertNotEqual(data["nivel_riesgo"], "Alto")

    def test_regla_gasolina_en_interior_cerrado(self):
        data = self.recomendar(categoria="jardineria", subcategoria="cesped", intensidad="pesado",
                               area_trabajo="interior_cerrado", duracion_dias=4,
                               experiencia_usuario="profesional").json()
        self.assertTrue(data["corregido_por_reglas"])
        self.assertEqual(data["preferido_por_modelo"], "Desbrozadora a Gasolina 43cc")
        self.assertNotEqual(data["alimentacion"], "A Gasolina")

    def test_regla_electrica_sin_corriente(self):
        data = self.recomendar(categoria="construccion", subcategoria="perforacion", intensidad="pesado",
                               area_trabajo="sin_corriente", duracion_dias=5,
                               experiencia_usuario="profesional").json()
        self.assertTrue(data["corregido_por_reglas"])
        self.assertNotEqual(data["alimentacion"], "Eléctrica (con cable)")

    def test_stock_agotado_baja_al_siguiente(self):
        self.catalogo.poner_stock(nombre="Rotomartillo Eléctrico SDS Plus 1100W", stock=0)
        data = self.recomendar(categoria="construccion", subcategoria="perforacion", intensidad="medio",
                               area_trabajo="interior_cerrado", duracion_dias=4,
                               experiencia_usuario="intermedio").json()
        self.assertTrue(data["corregido_por_reglas"])
        self.assertEqual(data["preferido_por_modelo"], "Rotomartillo Eléctrico SDS Plus 1100W")
        self.assertGreater(data["stock"], 0)

    def test_sin_disponibilidad(self):
        self.catalogo.poner_stock(subcategoria="perforacion", stock=0)
        data = self.recomendar(categoria="construccion", subcategoria="perforacion", intensidad="medio",
                               area_trabajo="interior_cerrado", duracion_dias=4,
                               experiencia_usuario="intermedio").json()
        self.assertIsNone(data["herramienta_id"])
        self.assertEqual(data["eleccion"], "Sin disponibilidad")
        self.assertEqual(len(data["descartados"]), 4)

    def test_error_400_campos_faltantes(self):
        res = self.recomendar(categoria="construccion")
        self.assertEqual(res.status_code, 400)
        self.assertIn("error", res.json())

    def test_normaliza_experiencia_antes_de_aplicar_reglas(self):
        solicitud = dict(categoria="construccion", subcategoria="demolicion", intensidad="pesado",
                         area_trabajo="exterior_abierto", duracion_dias=3)
        esperado = self.recomendar(**solicitud, experiencia_usuario="principiante").json()
        res = self.recomendar(**solicitud, experiencia_usuario="  Principiante ")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.json(), esperado)
        self.assertNotEqual(res.json()["nivel_riesgo"], "Alto")

    def test_rechaza_datos_invalidos_y_categorias_incompatibles(self):
        solicitud = dict(categoria="construccion", subcategoria="perforacion", intensidad="medio",
                         area_trabajo="interior_cerrado", duracion_dias=4, experiencia_usuario="intermedio")
        for cambio in [
            {"subcategoria": None}, {"subcategoria": " "}, {"subcategoria": "inexistente"},
            {"categoria": "pintura"}, {"experiencia_usuario": None}, {"experiencia_usuario": "nuevo"},
            {"area_trabajo": "otro"}, {"intensidad": []}, {"duracion_dias": True},
            {"duracion_dias": 0}, {"duracion_dias": 31}, {"duracion_dias": 1.5},
        ]:
            with self.subTest(cambio=cambio):
                res = self.recomendar(**{**solicitud, **cambio})
                self.assertEqual(res.status_code, 400)
                self.assertIn("error", res.json())

    def test_salud_revisa_modelo(self):
        with patch.object(main, "obtener_recomendador", side_effect=FileNotFoundError):
            self.assertEqual(self.client.get("/salud").status_code, 503)

    def test_503_si_catalogo_caido(self):
        self.catalogo.caido = True
        res = self.recomendar(categoria="construccion", subcategoria="perforacion", intensidad="medio",
                              area_trabajo="interior_cerrado", duracion_dias=4, experiencia_usuario="intermedio")
        self.assertEqual(res.status_code, 503)


if __name__ == "__main__":
    unittest.main()
