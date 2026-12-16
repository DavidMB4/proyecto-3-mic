# API Gateway: punto unico de entrada para el cliente Flutter (puerto 8000).
# Enruta cada peticion al microservicio dueño de esa funcionalidad y maneja CORS.
# Ejecutar desde esta carpeta:  uvicorn main:app --port 8000

import asyncio
import os

import httpx
from fastapi import FastAPI, Request, Response
from fastapi.responses import JSONResponse

SERVICIOS = {
    "catalogo": os.environ.get("CATALOGO_URL", "http://127.0.0.1:8001").rstrip("/"),
    "recomendador": os.environ.get("RECOMENDADOR_URL", "http://127.0.0.1:8002").rstrip("/"),
    "asistente": os.environ.get("ASISTENTE_URL", "http://127.0.0.1:8003").rstrip("/"),
}

# prefijo de ruta -> microservicio
RUTAS = [
    ("/api/categorias", "catalogo"),
    ("/api/catalogo", "catalogo"),
    ("/api/rentas", "catalogo"),
    ("/api/recomendar", "recomendador"),
    ("/api/asistente", "asistente"),
]

# Django usa barra final; FastAPI no
RUTA_SALUD = {"catalogo": "/salud/", "recomendador": "/salud", "asistente": "/salud"}

TIMEOUT = float(os.environ.get("GATEWAY_TIMEOUT", "12"))
INTENTOS = max(1, int(os.environ.get("GATEWAY_REINTENTOS", "2")))

app = FastAPI(title="API Gateway - Renta de Herramientas", version="3.0")
app.state.transport = None  # las pruebas inyectan un transporte falso aqui


def _cliente():
    return httpx.AsyncClient(timeout=httpx.Timeout(TIMEOUT, connect=2.0), transport=app.state.transport)


def _resolver_servicio(ruta: str):
    for prefijo, servicio in RUTAS:
        if ruta == prefijo or ruta.startswith(prefijo + "/"):
            return servicio
    return None


@app.middleware("http")
async def cors(request: Request, call_next):
    # mismo comportamiento que el CorsMiddleware del monolito
    if request.method == "OPTIONS":
        response = Response(status_code=200)
        response.headers["Content-Length"] = "0"
    else:
        response = await call_next(request)
    response.headers["Access-Control-Allow-Origin"] = "*"
    response.headers["Access-Control-Allow-Methods"] = "GET, POST, PUT, PATCH, DELETE, OPTIONS"
    response.headers["Access-Control-Allow-Headers"] = "Content-Type, Authorization, X-Requested-With, Idempotency-Key"
    response.headers["Access-Control-Max-Age"] = "86400"
    return response


async def _comprobar(cliente, nombre, url):
    try:
        r = await cliente.get(url + RUTA_SALUD[nombre], timeout=3)
        datos = r.json()
        resultado = {"url": url, "estado": "activo" if r.status_code == 200 else f"error {r.status_code}"}
        if isinstance(datos, dict) and "instancia" in datos:
            resultado["instancia"] = datos["instancia"]
        return resultado
    except (httpx.HTTPError, ValueError):
        return {"url": url, "estado": "no disponible"}


@app.get("/")
@app.get("/salud")
async def estado():
    async with _cliente() as cliente:
        resultados = await asyncio.gather(*(_comprobar(cliente, k, v) for k, v in SERVICIOS.items()))
    salud = dict(zip(SERVICIOS, resultados))
    activos = sum(r["estado"] == "activo" for r in resultados)
    estado_general = "activo" if activos == len(SERVICIOS) else "degradado" if activos else "no disponible"
    return JSONResponse(
        {
            "servicio": "API Gateway - Renta de Herramientas",
            "estado": estado_general,
            "version": "3.0",
            "arquitectura": "microservicios",
            "cliente_frontend": "Flutter",
            "microservicios": salud,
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
        status_code=200 if activos else 503,
    )


@app.api_route("/api/{resto:path}", methods=["GET", "POST", "PUT", "PATCH", "DELETE"])
async def proxy(request: Request, resto: str):
    ruta = request.url.path
    servicio = _resolver_servicio(ruta)
    if servicio is None:
        return JSONResponse({"error": f"Ruta no encontrada: {ruta}"}, status_code=404)

    destino = SERVICIOS[servicio] + ruta.rstrip("/") + "/"
    permitidas = {"content-type", "accept", "authorization", "idempotency-key"}
    cabeceras = {k: v for k, v in request.headers.items() if k.lower() in permitidas}
    cuerpo = await request.body()
    params = request.query_params

    # Todos los intentos comparten un plazo menor que los 15 s de Flutter.
    try:
        async with asyncio.timeout(TIMEOUT), _cliente() as cliente:
            for intento in range(INTENTOS):
                try:
                    r = await cliente.request(
                        request.method, destino, params=params, content=cuerpo, headers=cabeceras,
                    )
                    break
                except (httpx.ConnectError, httpx.ConnectTimeout):
                    if intento + 1 == INTENTOS:
                        raise
    except (TimeoutError, httpx.TimeoutException):
        return JSONResponse({"error": "Se agotó el tiempo de espera del servicio."}, status_code=504)
    except httpx.HTTPError:
        return JSONResponse(
            {"error": f"El microservicio '{servicio}' no está disponible en este momento."},
            status_code=503,
        )

    if r.is_error and "application/json" not in r.headers.get("content-type", ""):
        return JSONResponse({"error": "El servicio no pudo procesar la solicitud."}, status_code=r.status_code)

    return Response(
        content=r.content,
        status_code=r.status_code,
        media_type=r.headers.get("content-type", "application/json"),
    )
