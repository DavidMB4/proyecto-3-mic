import json
import sqlite3
import time
from datetime import timedelta
from functools import wraps

from django.db import DatabaseError, OperationalError, transaction
from django.http import JsonResponse
from django.shortcuts import get_object_or_404
from django.utils import timezone
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_GET, require_POST

from .models import Categoria, Herramienta, Renta


def _buscar_renta_por_codigo_exacto(folio, bloquear=False):
    folio_str = str(folio).strip().upper()
    partes = folio_str.split("-")
    if len(partes) != 3:
        return None
    try:
        id_busqueda = int(partes[-1])
    except ValueError:
        return None

    qs = Renta.objects.select_related("herramienta__subcategoria__categoria")
    if bloquear:
        qs = qs.select_for_update()

    renta = qs.filter(id=id_busqueda).first()
    if renta is None or renta.codigo_folio.upper() != folio_str:
        return None
    return renta


def estado_api(request):
    return JsonResponse(
        {
            "servicio": "Microservicio de Catálogo y Rentas",
            "estado": "activo",
            "version": "3.0",
            "endpoints": [
                "/api/categorias/",
                "/api/catalogo/",
                "/api/catalogo/<id>/",
                "/api/rentas/",
                "/api/rentas/<folio>/",
                "/api/rentas/<folio>/devolver/",
            ],
        },
        json_dumps_params={"ensure_ascii": False},
    )


@require_GET
def salud(request):
    try:
        Herramienta.objects.exists()
        Renta.objects.values_list("clave_idempotencia", flat=True).first()
    except DatabaseError:
        return JsonResponse({"estado": "base de datos no disponible"}, status=503)
    return estado_api(request)


@require_GET
def listar_categorias(request):
    categorias = Categoria.objects.prefetch_related("subcategorias").all().order_by("id")
    datos = [
        {
            "slug": c.slug,
            "nombre": c.nombre,
            "subcategorias": [
                {"slug": s.slug, "nombre": s.nombre}
                for s in c.subcategorias.all().order_by("id")
            ],
        }
        for c in categorias
    ]
    return JsonResponse({"categorias": datos}, json_dumps_params={"ensure_ascii": False})


@require_GET
def listar_catalogo(request):
    categoria = request.GET.get("categoria")
    subcategoria = request.GET.get("subcategoria")
    gama = request.GET.get("gama")

    items = Herramienta.objects.select_related("subcategoria__categoria").all().order_by(
        "subcategoria__categoria__id", "subcategoria__id", "precio_dia"
    )
    if categoria:
        items = items.filter(subcategoria__categoria__slug=categoria)
    if subcategoria:
        items = items.filter(subcategoria__slug=subcategoria)
    if gama:
        items = items.filter(gama=gama)

    datos = [h.a_dict() for h in items]
    return JsonResponse({"total": len(datos), "catalogo": datos}, json_dumps_params={"ensure_ascii": False})


@require_GET
def detalle_herramienta(request, id):
    h = get_object_or_404(Herramienta.objects.select_related("subcategoria__categoria"), id=id)
    return JsonResponse(h.a_dict(), json_dumps_params={"ensure_ascii": False})


def _escritura_inventario(operacion):
    @wraps(operacion)
    def ejecutar(*args, **kwargs):
        # En disco BEGIN IMMEDIATE espera hasta el timeout. En SQLite con caché
        # compartida SQLITE_LOCKED vuelve de inmediato, incluso con timeout.
        for intento in range(6):
            try:
                with transaction.atomic():
                    return operacion(*args, **kwargs)
            except OperationalError as exc:
                codigo = getattr(exc.__cause__, "sqlite_errorcode", 0) & 0xFF
                if codigo not in (sqlite3.SQLITE_BUSY, sqlite3.SQLITE_LOCKED):
                    raise
                if codigo == sqlite3.SQLITE_BUSY or intento == 5:
                    return JsonResponse({"error": "Inventario ocupado. Vuelve a intentarlo."}, status=503)
                time.sleep(0.01 * 2**intento)

    return ejecutar


@csrf_exempt
@require_POST
def registrar_renta(request):
    try:
        cuerpo = json.loads(request.body.decode("utf-8"))
    except (json.JSONDecodeError, UnicodeDecodeError):
        cuerpo = None
    if not isinstance(cuerpo, dict):
        return JsonResponse({"error": "El cuerpo debe ser un objeto JSON válido."}, status=400)

    clave = request.headers.get("Idempotency-Key")
    if clave is not None:
        clave = clave.strip()
        if not clave or len(clave) > 128:
            return JsonResponse({"error": "Idempotency-Key debe tener de 1 a 128 caracteres."}, status=400)

    cliente = cuerpo.get("cliente_nombre", "")
    nombre = cuerpo.get("herramienta_sugerida", "")
    herramienta_id = cuerpo.get("herramienta_id")
    if not isinstance(cliente, str) or not cliente.strip() or len(cliente.strip()) > 150:
        return JsonResponse({"error": "Nombre de cliente inválido."}, status=400)
    if not isinstance(nombre, str) or (herramienta_id is None and not nombre.strip()):
        return JsonResponse({"error": "Falta la herramienta para registrar la renta."}, status=400)

    try:
        dias = int(str(cuerpo.get("duracion_dias", 1)))
        if not 1 <= dias <= 30:
            raise ValueError
    except (TypeError, ValueError):
        return JsonResponse({"error": "La duración debe ser de 1 a 30 días enteros."}, status=400)

    if herramienta_id is not None:
        try:
            herramienta_id = int(str(herramienta_id))
            if not 1 <= herramienta_id <= 2**63 - 1:
                raise ValueError
        except (TypeError, ValueError):
            return JsonResponse({"error": "Identificador de herramienta inválido."}, status=400)

    try:
        confianza = float(str(cuerpo.get("confianza_modelo", 1.0)))
        if not 0 <= confianza <= 1:
            raise ValueError
    except (TypeError, ValueError):
        return JsonResponse({"error": "La confianza debe estar entre 0 y 1."}, status=400)
    corregido = cuerpo.get("corregido_por_reglas", False)
    motivo = cuerpo.get("motivo_regla", "")
    if not isinstance(corregido, bool) or not isinstance(motivo, str):
        return JsonResponse({"error": "Datos de recomendación inválidos."}, status=400)

    criterios = {"id": herramienta_id} if herramienta_id is not None else {"nombre__iexact": nombre.strip()}
    return _apartar(criterios, clave, {
        "cliente_nombre": cliente.strip(),
        "duracion_dias": dias,
        "confianza_modelo": confianza,
        "corregido_por_reglas": corregido,
        "motivo_regla": motivo,
    })


@_escritura_inventario
def _apartar(criterios, clave, solicitud):
    herramienta = Herramienta.objects.select_for_update().filter(**criterios).first()
    if herramienta is None:
        return JsonResponse({"error": "La herramienta seleccionada no existe en el catálogo"}, status=404)

    rentas = Renta.objects.select_related("herramienta__subcategoria__categoria")
    if clave is not None:
        anterior = rentas.filter(clave_idempotencia=clave).first()
        if anterior and (
            anterior.herramienta_id != herramienta.pk
            or any(getattr(anterior, campo) != valor for campo, valor in solicitud.items())
        ):
            return JsonResponse({"error": "La clave ya se usó para otra solicitud."}, status=409)
        if anterior and anterior.estado == "Devuelto":
            return JsonResponse({"error": "Esa renta ya fue devuelta. Inicia una nueva solicitud."}, status=409)
    else:
        # Compatibilidad con clientes que aún no envían una clave de operación.
        anterior = rentas.filter(
            cliente_nombre__iexact=solicitud["cliente_nombre"],
            herramienta=herramienta,
            duracion_dias=solicitud["duracion_dias"],
            fecha_creacion__gte=timezone.now() - timedelta(seconds=20),
        ).exclude(estado="Devuelto").order_by("-id").first()

    # Resolver el reintento antes de comprobar el stock de la última unidad.
    if anterior:
        datos = anterior.a_dict()
        datos["mensaje"] = f"Renta {anterior.codigo_folio} ya registrada previamente"
        return JsonResponse(datos, status=200, json_dumps_params={"ensure_ascii": False})

    if herramienta.stock <= 0:
        return JsonResponse(
            {"error": f"Sin stock disponible para '{herramienta.nombre}' en este momento."},
            status=409,
            json_dumps_params={"ensure_ascii": False},
        )

    herramienta.stock -= 1
    herramienta.save(update_fields=["stock"])
    renta = Renta.objects.create(
        clave_idempotencia=clave,
        herramienta=herramienta,
        costo_total=herramienta.precio_dia * solicitud["duracion_dias"],
        deposito_garantia=herramienta.deposito_garantia,
        **solicitud,
    )

    datos = renta.a_dict()
    datos["mensaje"] = f"Renta {renta.codigo_folio} apartada correctamente"
    datos["stock_restante"] = herramienta.stock
    return JsonResponse(datos, status=201, json_dumps_params={"ensure_ascii": False})


@require_GET
def consultar_renta_por_folio(request, folio):
    folio_str = str(folio).strip()
    if "-" not in folio_str:
        return JsonResponse(
            {"error": "Ingresa el código completo del folio (ej. DEM-202612-0001)."},
            status=400,
        )

    renta = _buscar_renta_por_codigo_exacto(folio_str)
    if renta is None:
        return JsonResponse({"error": "No se encontró ninguna renta con ese código de folio."}, status=404)
    return JsonResponse(renta.a_dict(), json_dumps_params={"ensure_ascii": False})


@csrf_exempt
@require_POST
def devolver_renta(request, folio):
    folio_str = str(folio).strip()
    if "-" not in folio_str:
        return JsonResponse(
            {"error": "Ingresa el código completo del folio (ej. DEM-202612-0001)."},
            status=400,
        )

    return _devolver(folio_str)


@_escritura_inventario
def _devolver(folio_str):
    renta = _buscar_renta_por_codigo_exacto(folio_str, bloquear=True)
    if renta is None:
        return JsonResponse({"error": "No se encontró ninguna renta con ese código de folio."}, status=404)

    if renta.estado == "Devuelto":
        datos = renta.a_dict()
        datos["mensaje"] = f"La renta {renta.codigo_folio} ya había sido devuelta previamente"
        return JsonResponse(datos, status=200, json_dumps_params={"ensure_ascii": False})

    herramienta = Herramienta.objects.select_for_update().get(id=renta.herramienta.id)
    herramienta.stock += 1
    herramienta.save(update_fields=["stock"])

    renta.estado = "Devuelto"
    renta.save(update_fields=["estado"])

    datos = renta.a_dict()
    datos["mensaje"] = f"Devolución registrada para {renta.codigo_folio}. Stock actualizado."
    datos["stock_actual"] = herramienta.stock
    return JsonResponse(datos, status=200, json_dumps_params={"ensure_ascii": False})
