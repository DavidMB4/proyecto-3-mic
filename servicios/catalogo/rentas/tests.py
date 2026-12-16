import json
from concurrent.futures import ThreadPoolExecutor
from datetime import timedelta
from threading import Barrier
from unittest.mock import patch

from django.db import OperationalError, connections
from django.test import Client, TestCase, TransactionTestCase
from django.utils import timezone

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

    def test_recarga_no_repone_stock_de_rentas_activas(self):
        herramienta = Herramienta.objects.first()
        herramienta.stock = 1
        herramienta.save(update_fields=["stock"])
        res = self.client.post("/api/rentas/", {"cliente_nombre": "Ana", "herramienta_id": herramienta.id},
                               content_type="application/json")
        self.assertEqual(res.status_code, 201)
        poblar()
        poblar()
        herramienta.refresh_from_db()
        self.assertEqual(herramienta.stock, 0)
        self.assertEqual(Herramienta.objects.count(), 32)
        ruta = f"/api/rentas/{res.json()['codigo_folio']}/devolver/"
        self.assertEqual(self.client.post(ruta).status_code, 200)
        herramienta.refresh_from_db()
        self.assertEqual(herramienta.stock, 1)

    def test_clave_persistente_conflictos_y_nuevo_apartado(self):
        h = Herramienta.objects.first()
        datos = {"cliente_nombre": "Ana", "herramienta_id": h.id, "duracion_dias": 2}

        def apartar(clave, **cambios):
            return self.client.post("/api/rentas/", {**datos, **cambios}, content_type="application/json",
                                    headers={"Idempotency-Key": clave})

        original = apartar("op-1")
        self.assertEqual(original.status_code, 201)
        Renta.objects.update(fecha_creacion=timezone.now() - timedelta(minutes=1))
        repetida = apartar("op-1")
        self.assertEqual(repetida.status_code, 200)
        self.assertEqual(repetida.json()["folio"], original.json()["folio"])
        self.assertEqual(apartar("op-1", duracion_dias=4).status_code, 409)
        self.assertEqual(apartar("op-1", cliente_nombre="Luis").status_code, 409)
        self.assertEqual(apartar("op-1", herramienta_id=Herramienta.objects.last().pk).status_code, 409)
        self.assertEqual(Renta.objects.count(), 1)
        self.assertEqual(Herramienta.objects.get(pk=h.pk).stock, h.stock - 1)
        self.client.post(f"/api/rentas/{repetida.json()['codigo_folio']}/devolver/")
        self.assertEqual(apartar("op-1").status_code, 409)
        self.assertEqual(apartar("op-2").status_code, 201)
        self.assertEqual(Herramienta.objects.get(pk=h.pk).stock, h.stock - 1)

    def test_renta_sin_clave_permite_volver_a_apartar_tras_devolver(self):
        datos = {"cliente_nombre": "Ana", "herramienta_id": Herramienta.objects.first().id}
        primera = self.client.post("/api/rentas/", datos, content_type="application/json").json()
        self.client.post(f"/api/rentas/{primera['codigo_folio']}/devolver/")
        segunda = self.client.post("/api/rentas/", datos, content_type="application/json")
        self.assertEqual(segunda.status_code, 201)
        self.assertNotEqual(segunda.json()["folio"], primera["folio"])
        self.assertEqual(segunda.json()["estado"], "Registrado")

    def test_datos_invalidos_no_modifican_inventario(self):
        h = Herramienta.objects.first()
        datos = {"cliente_nombre": "Ana", "herramienta_id": h.id}
        for invalido in ([], {**datos, "cliente_nombre": None}, {**datos, "herramienta_id": "x"},
                         {**datos, "duracion_dias": 1.5}, {**datos, "confianza_modelo": "NaN"}):
            res = self.client.post("/api/rentas/", invalido, content_type="application/json")
            self.assertEqual(res.status_code, 400)
        for clave in ("  ", "x" * 129):
            res = self.client.post("/api/rentas/", datos, content_type="application/json",
                                   headers={"Idempotency-Key": clave})
            self.assertEqual(res.status_code, 400)
        self.assertFalse(Renta.objects.exists())
        self.assertEqual(Herramienta.objects.get(pk=h.pk).stock, h.stock)

    def test_endpoints_de_otros_servicios_ya_no_viven_aqui(self):
        self.assertEqual(self.client.post("/api/recomendar/").status_code, 404)
        self.assertEqual(self.client.post("/api/asistente/").status_code, 404)

    def test_estado_api(self):
        res = self.client.get("/")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.json()["estado"], "activo")

    def test_salud_revisa_la_base_de_datos(self):
        self.assertEqual(self.client.get("/salud/").status_code, 200)
        with patch.object(Herramienta.objects, "exists", side_effect=OperationalError):
            self.assertEqual(self.client.get("/salud/").status_code, 503)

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
        self.assertIn("Idempotency-Key", res_opt.headers["Access-Control-Allow-Headers"])


class ConcurrenciaInventarioTests(TransactionTestCase):
    def setUp(self):
        poblar()
        self.h = Herramienta.objects.first()
        self.h.stock = 1
        self.h.save(update_fields=["stock"])
        self.datos = {"herramienta_id": self.h.pk, "cliente_nombre": "Ana"}

    def simultaneas(self, ruta="/api/rentas/", claves=(None, None)):
        inicio = Barrier(2, timeout=5)

        def enviar(clave):
            try:
                cliente = Client()
                headers = {"Idempotency-Key": clave} if clave else {}
                inicio.wait()
                return cliente.post(ruta, self.datos, content_type="application/json", headers=headers)
            finally:
                connections.close_all()

        with ThreadPoolExecutor(max_workers=2) as pool:
            return list(pool.map(enviar, claves))

    def test_misma_clave_y_doble_devolucion(self):
        respuestas = self.simultaneas(claves=("op-1", "op-1"))
        self.assertCountEqual([r.status_code for r in respuestas], [201, 200])
        self.assertEqual(Renta.objects.count(), 1)
        self.h.refresh_from_db()
        self.assertEqual(self.h.stock, 0)
        folio = respuestas[0].json()["codigo_folio"]
        self.assertEqual(respuestas[1].json()["codigo_folio"], folio)
        devoluciones = self.simultaneas(f"/api/rentas/{folio}/devolver/")
        self.assertEqual([r.status_code for r in devoluciones], [200, 200])
        self.h.refresh_from_db()
        self.assertEqual(self.h.stock, 1)

    def test_sin_clave_no_duplica_folio_ni_descuento(self):
        self.h.stock = 5
        self.h.save(update_fields=["stock"])
        respuestas = self.simultaneas()
        self.assertCountEqual([r.status_code for r in respuestas], [201, 200])
        self.assertEqual(Renta.objects.count(), 1)
        self.h.refresh_from_db()
        self.assertEqual(self.h.stock, 4)

    def test_solo_un_cliente_obtiene_la_ultima_unidad(self):
        respuestas = self.simultaneas(claves=("op-1", "op-2"))
        self.assertCountEqual([r.status_code for r in respuestas], [201, 409])
        self.assertEqual(Renta.objects.count(), 1)
        self.h.refresh_from_db()
        self.assertEqual(self.h.stock, 0)
