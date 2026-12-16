import json
from datetime import timedelta
from decimal import Decimal
from django.db import transaction
from django.http import JsonResponse
from django.shortcuts import get_object_or_404
from django.utils import timezone
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_GET, require_POST

from .models import Categoria, Herramienta, Renta
from .recomendador import CAMPOS, CAMPOS_NUMERICOS, obtener_recomendador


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
            "servicio": "API Renta de Herramientas",
            "estado": "activo",
            "version": "2.0",
            "cliente_frontend": "Flutter",
            "endpoints": [
                "/api/categorias/",
                "/api/catalogo/",
                "/api/recomendar/",
                "/api/rentas/",
                "/api/rentas/<folio>/",
                "/api/rentas/<folio>/devolver/",
                "/api/asistente/",
            ],
        },
        json_dumps_params={"ensure_ascii": False},
    )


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


@csrf_exempt
@require_POST
def recomendar_herramienta(request):
    try:
        cuerpo = json.loads(request.body.decode("utf-8"))
    except (json.JSONDecodeError, UnicodeDecodeError):
        return JsonResponse({"error": "el cuerpo debe ser un json valido"}, status=400)

    faltantes = [campo for campo in CAMPOS if campo not in cuerpo]
    if faltantes:
        return JsonResponse({"error": "faltan campos obligatorios", "campos": faltantes}, status=400)

    try:
        for campo in CAMPOS_NUMERICOS:
            cuerpo[campo] = float(cuerpo[campo])
            if cuerpo[campo] <= 0:
                return JsonResponse({"error": f"{campo} debe ser mayor a cero"}, status=400)
            if campo == "duracion_dias" and cuerpo[campo] > 30:
                return JsonResponse({"error": "La duración máxima permitida de renta es de 30 días"}, status=400)
    except (TypeError, ValueError):
        return JsonResponse({"error": "duracion_dias debe ser un numero valido"}, status=400)

    try:
        motor = obtener_recomendador()
        resultado = motor.explicar(cuerpo)
    except FileNotFoundError as error:
        return JsonResponse({"error": str(error)}, status=503)

    return JsonResponse(resultado.a_dict(), json_dumps_params={"ensure_ascii": False})


@csrf_exempt
@require_POST
def registrar_renta(request):
    try:
        cuerpo = json.loads(request.body.decode("utf-8"))
    except (json.JSONDecodeError, UnicodeDecodeError):
        return JsonResponse({"error": "el cuerpo debe ser un json valido"}, status=400)

    cliente_nombre = cuerpo.get("cliente_nombre", "").strip()
    herramienta_id = cuerpo.get("herramienta_id")
    herramienta_nombre = cuerpo.get("herramienta_sugerida", "").strip()

    try:
        duracion_dias = int(cuerpo.get("duracion_dias", 1))
    except (TypeError, ValueError):
        return JsonResponse({"error": "duracion_dias debe ser un número entero"}, status=400)

    if duracion_dias <= 0 or duracion_dias > 30:
        return JsonResponse({"error": "La duración debe estar entre 1 y 30 días"}, status=400)

    if not cliente_nombre or (herramienta_id is None and not herramienta_nombre):
        return JsonResponse({"error": "faltan datos para registrar la renta"}, status=400)

    if herramienta_id is not None:
        herramienta_ref = Herramienta.objects.select_related("subcategoria__categoria").filter(id=herramienta_id).first()
    else:
        herramienta_ref = Herramienta.objects.select_related("subcategoria__categoria").filter(nombre__iexact=herramienta_nombre).first()

    if herramienta_ref is None:
        return JsonResponse({"error": "La herramienta seleccionada no existe en el catálogo"}, status=404)

    confianza_modelo = float(cuerpo.get("confianza_modelo", 1.0))
    corregido_por_reglas = bool(cuerpo.get("corregido_por_reglas", False))
    motivo_regla = cuerpo.get("motivo_regla", "")

    # checar si ya mando lo mismo hace menos de 20s (idempotencia)
    hace_poco = timezone.now() - timedelta(seconds=20)
    renta_duplicada = Renta.objects.select_related("herramienta__subcategoria__categoria").filter(
        cliente_nombre__iexact=cliente_nombre,
        herramienta=herramienta_ref,
        duracion_dias=duracion_dias,
        fecha_creacion__gte=hace_poco,
    ).order_by("-id").first()

    if renta_duplicada:
        datos = renta_duplicada.a_dict()
        datos["mensaje"] = f"Renta {renta_duplicada.codigo_folio} ya registrada previamente"
        return JsonResponse(datos, status=200, json_dumps_params={"ensure_ascii": False})

    with transaction.atomic():
        herramienta_bloqueada = Herramienta.objects.select_for_update().get(id=herramienta_ref.id)
        if herramienta_bloqueada.stock <= 0:
            return JsonResponse(
                {"error": f"Sin stock disponible para '{herramienta_bloqueada.nombre}' en este momento."},
                status=409,
                json_dumps_params={"ensure_ascii": False},
            )

        herramienta_bloqueada.stock -= 1
        herramienta_bloqueada.save(update_fields=["stock"])

        costo_total = herramienta_bloqueada.precio_dia * Decimal(str(duracion_dias))
        renta = Renta.objects.create(
            cliente_nombre=cliente_nombre,
            herramienta=herramienta_bloqueada,
            duracion_dias=duracion_dias,
            costo_total=costo_total,
            deposito_garantia=herramienta_bloqueada.deposito_garantia,
            estado="Registrado",
            confianza_modelo=confianza_modelo,
            corregido_por_reglas=corregido_por_reglas,
            motivo_regla=motivo_regla,
        )

    datos = renta.a_dict()
    datos["mensaje"] = f"Renta {renta.codigo_folio} apartada correctamente"
    datos["stock_restante"] = herramienta_bloqueada.stock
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

    with transaction.atomic():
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


@csrf_exempt
@require_POST
def asistente_chat(request):
    try:
        cuerpo = json.loads(request.body.decode("utf-8"))
    except (json.JSONDecodeError, UnicodeDecodeError):
        return JsonResponse({"error": "el cuerpo debe ser un json valido"}, status=400)

    mensaje = cuerpo.get("mensaje", "").strip()
    if not mensaje:
        return JsonResponse({"error": "el campo mensaje no puede estar vacio"}, status=400)

    try:
        from .asistente import responder
        resultado = responder(mensaje)
    except FileNotFoundError as e:
        return JsonResponse({"error": str(e)}, status=503)

    return JsonResponse(resultado, json_dumps_params={"ensure_ascii": False})
