import json
from django.test import Client, TestCase

from rentas.poblar_catalogo import poblar
from rentas.models import Herramienta, Renta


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

    def test_filtro_catalogo_por_subcategoria(self):
        res = self.client.get("/api/catalogo/?subcategoria=perforacion")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.json()["total"], 4)
        self.assertTrue(all(h["subcategoria"] == "perforacion" for h in res.json()["catalogo"]))

    def test_endpoints_de_otros_servicios_ya_no_viven_aqui(self):
        self.assertEqual(self.client.post("/api/recomendar/").status_code, 404)
        self.assertEqual(self.client.post("/api/asistente/").status_code, 404)

    def test_estado_api(self):
        res = self.client.get("/")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.json()["estado"], "activo")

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

        res_opt = self.client.options("/api/rentas/")
        self.assertEqual(res_opt.status_code, 200)
        self.assertEqual(res_opt.headers.get("Access-Control-Allow-Origin"), "*")
        self.assertIn("POST", res_opt.headers.get("Access-Control-Allow-Methods", ""))
