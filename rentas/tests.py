import json
from django.test import Client, TestCase

from entrenamiento.poblar_catalogo import poblar
from rentas.models import Categoria, Herramienta, Renta, Subcategoria


class RentasApiTests(TestCase):
    def setUp(self):
        poblar()
        self.client = Client()

    def test_categorias_y_catalogo_completo(self):
        res_cat = self.client.get("/api/categorias/")
        self.assertEqual(res_cat.status_code, 200)
        cats = res_cat.json()["categorias"]
        self.assertEqual(len(cats), 4)

        res_inv = self.client.get("/api/catalogo/")
        self.assertEqual(res_inv.status_code, 200)
        self.assertEqual(res_inv.json()["total"], 32)

    def test_recomendador_distingue_portatil_vs_potente(self):
        res_portatil = self.client.post(
            "/api/recomendar/",
            data=json.dumps({
                "categoria": "construccion",
                "subcategoria": "perforacion",
                "intensidad": "medio",
                "area_trabajo": "sin_corriente",
                "duracion_dias": 2,
                "experiencia_usuario": "intermedio",
            }),
            content_type="application/json",
        )
        self.assertEqual(res_portatil.status_code, 200)
        self.assertEqual(res_portatil.json()["eleccion"], "Taladro Percutor Inalámbrico 20V")
        self.assertFalse(res_portatil.json()["corregido_por_reglas"])

        res_potente = self.client.post(
            "/api/recomendar/",
            data=json.dumps({
                "categoria": "construccion",
                "subcategoria": "perforacion",
                "intensidad": "medio",
                "area_trabajo": "interior_cerrado",
                "duracion_dias": 4,
                "experiencia_usuario": "intermedio",
            }),
            content_type="application/json",
        )
        self.assertEqual(res_potente.status_code, 200)
        self.assertEqual(res_potente.json()["eleccion"], "Rotomartillo Eléctrico SDS Plus 1100W")
        self.assertFalse(res_potente.json()["corregido_por_reglas"])

    def test_regla_seguridad_riesgo_alto_principiante(self):
        res = self.client.post(
            "/api/recomendar/",
            data=json.dumps({
                "categoria": "construccion",
                "subcategoria": "demolicion",
                "intensidad": "pesado",
                "area_trabajo": "exterior_abierto",
                "duracion_dias": 3,
                "experiencia_usuario": "principiante",
            }),
            content_type="application/json",
        )
        self.assertEqual(res.status_code, 200)
        data = res.json()
        self.assertTrue(data["corregido_por_reglas"])
        self.assertEqual(data["preferido_por_modelo"], "Demoledor Hexagonal Industrial 30kg")
        self.assertNotEqual(data["nivel_riesgo"], "Alto")

    def test_regla_gasolina_bloqueada_en_interior_cerrado(self):
        res = self.client.post(
            "/api/recomendar/",
            data=json.dumps({
                "categoria": "jardineria",
                "subcategoria": "cesped",
                "intensidad": "pesado",
                "area_trabajo": "interior_cerrado",
                "duracion_dias": 4,
                "experiencia_usuario": "profesional",
            }),
            content_type="application/json",
        )
        self.assertEqual(res.status_code, 200)
        data = res.json()
        self.assertTrue(data["corregido_por_reglas"])
        self.assertEqual(data["preferido_por_modelo"], "Desbrozadora a Gasolina 43cc")
        self.assertNotEqual(data["alimentacion"], "A Gasolina")

    def test_regla_electrica_bloqueada_sin_corriente(self):
        res = self.client.post(
            "/api/recomendar/",
            data=json.dumps({
                "categoria": "construccion",
                "subcategoria": "perforacion",
                "intensidad": "pesado",
                "area_trabajo": "sin_corriente",
                "duracion_dias": 5,
                "experiencia_usuario": "profesional",
            }),
            content_type="application/json",
        )
        self.assertEqual(res.status_code, 200)
        data = res.json()
        self.assertTrue(data["corregido_por_reglas"])
        self.assertNotEqual(data["alimentacion"], "Eléctrica (con cable)")

    def test_regla_stock_agotado_baja_al_siguiente(self):
        herramienta = Herramienta.objects.get(nombre="Rotomartillo Eléctrico SDS Plus 1100W")
        herramienta.stock = 0
        herramienta.save()

        res = self.client.post(
            "/api/recomendar/",
            data=json.dumps({
                "categoria": "construccion",
                "subcategoria": "perforacion",
                "intensidad": "medio",
                "area_trabajo": "interior_cerrado",
                "duracion_dias": 4,
                "experiencia_usuario": "intermedio",
            }),
            content_type="application/json",
        )
        self.assertEqual(res.status_code, 200)
        data = res.json()
        self.assertTrue(data["corregido_por_reglas"])
        self.assertEqual(data["preferido_por_modelo"], "Rotomartillo Eléctrico SDS Plus 1100W")
        self.assertGreater(data["stock"], 0)

    def test_sin_disponibilidad_cuando_todo_stock_es_cero(self):
        Herramienta.objects.filter(subcategoria__slug="perforacion").update(stock=0)
        res = self.client.post(
            "/api/recomendar/",
            data=json.dumps({
                "categoria": "construccion",
                "subcategoria": "perforacion",
                "intensidad": "medio",
                "area_trabajo": "interior_cerrado",
                "duracion_dias": 4,
                "experiencia_usuario": "intermedio",
            }),
            content_type="application/json",
        )
        self.assertEqual(res.status_code, 200)
        data = res.json()
        self.assertIsNone(data["herramienta_id"])
        self.assertEqual(data["eleccion"], "Sin disponibilidad")
        self.assertEqual(data["stock"], 0)
        self.assertEqual(len(data["descartados"]), 4)

    def test_renta_descuenta_stock_idempotencia_y_devolucion(self):
        herramienta = Herramienta.objects.get(nombre="Taladro Percutor Inalámbrico 20V")
        stock_inicial = herramienta.stock

        payload = {
            "cliente_nombre": "David Maldonado",
            "herramienta_id": herramienta.id,
            "duracion_dias": 2,
            "confianza_modelo": 0.85,
            "corregido_por_reglas": False,
            "motivo_regla": "Prueba",
        }

        res1 = self.client.post("/api/rentas/", data=json.dumps(payload), content_type="application/json")
        self.assertEqual(res1.status_code, 201)
        folio = res1.json()["folio"]
        codigo_folio = res1.json()["codigo_folio"]

        herramienta.refresh_from_db()
        self.assertEqual(herramienta.stock, stock_inicial - 1)

        # Idempotencia: segunda petición idéntica en <20s devuelve 200 y NO vuelve a restar stock
        res2 = self.client.post("/api/rentas/", data=json.dumps(payload), content_type="application/json")
        self.assertEqual(res2.status_code, 200)
        self.assertEqual(res2.json()["folio"], folio)
        herramienta.refresh_from_db()
        self.assertEqual(herramienta.stock, stock_inicial - 1)

        # Devolución: requiere el código completo, pasa a Devuelto y suma +1 al stock
        res_dev = self.client.post(f"/api/rentas/{codigo_folio}/devolver/")
        self.assertEqual(res_dev.status_code, 200)
        self.assertEqual(res_dev.json()["estado"], "Devuelto")
        herramienta.refresh_from_db()
        self.assertEqual(herramienta.stock, stock_inicial)

    def test_asistente_saludo_y_folio(self):
        res = self.client.post(
            "/api/asistente/",
            data=json.dumps({"mensaje": "hola"}),
            content_type="application/json",
        )
        self.assertEqual(res.status_code, 200)
        self.assertIn("respuesta", res.json())

        res_fuera = self.client.post(
            "/api/asistente/",
            data=json.dumps({"mensaje": "prestame una feria"}),
            content_type="application/json",
        )
        self.assertEqual(res_fuera.status_code, 200)
        self.assertEqual(res_fuera.json()["intencion"], "fuera_dominio")

    def test_estado_api(self):
        res = self.client.get("/")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.json()["estado"], "activo")

    def test_recomendar_error_400_campos_faltantes(self):
        res = self.client.post(
            "/api/recomendar/",
            data=json.dumps({"categoria": "construccion"}),
            content_type="application/json",
        )
        self.assertEqual(res.status_code, 400)
        self.assertIn("error", res.json())

    def test_consultar_renta_por_folio(self):
        herramienta = Herramienta.objects.first()
        renta = Renta.objects.create(
            cliente_nombre="Ana Lopez",
            herramienta=herramienta,
            duracion_dias=3,
            costo_total=herramienta.precio_dia * 3,
            deposito_garantia=herramienta.deposito_garantia,
            estado="Registrado",
        )
        res = self.client.get(f"/api/rentas/{renta.codigo_folio}/")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.json()["folio"], renta.id)
        self.assertEqual(res.json()["cliente"], "Ana Lopez")

        # Solo el número o un prefijo incorrecto no debe entregar datos
        res_solo_num = self.client.get(f"/api/rentas/{renta.id}/")
        self.assertEqual(res_solo_num.status_code, 400)
        res_mal_prefijo = self.client.get(f"/api/rentas/XXX-202612-{renta.id:04d}/")
        self.assertEqual(res_mal_prefijo.status_code, 404)

    def test_cors_headers(self):
        res = self.client.get("/api/catalogo/")
        self.assertEqual(res.headers.get("Access-Control-Allow-Origin"), "*")

        res_opt = self.client.options("/api/recomendar/")
        self.assertEqual(res_opt.status_code, 200)
        self.assertEqual(res_opt.headers.get("Access-Control-Allow-Origin"), "*")
        self.assertIn("POST", res_opt.headers.get("Access-Control-Allow-Methods", ""))
