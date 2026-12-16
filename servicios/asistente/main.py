# Microservicio Asistente (clasificador de intenciones TF-IDF + Regresion Logistica)
# Ejecutar desde esta carpeta:  uvicorn main:app --port 8003

import json

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse

import asistente
from cliente_catalogo import CatalogoNoDisponible

app = FastAPI(title="Microservicio Asistente", version="3.0")


def _error(mensaje: str, status: int):
    return JSONResponse({"error": mensaje}, status_code=status)


@app.get("/")
@app.get("/salud")
def estado():
    return {
        "servicio": "Microservicio Asistente",
        "estado": "activo",
        "version": "3.0",
        "endpoints": ["/api/asistente/"],
    }


@app.post("/api/asistente/")
async def asistente_chat(request: Request):
    try:
        cuerpo = json.loads((await request.body()).decode("utf-8"))
    except (json.JSONDecodeError, UnicodeDecodeError):
        return _error("el cuerpo debe ser un json valido", 400)
    if not isinstance(cuerpo, dict):
        return _error("el cuerpo debe ser un json valido", 400)

    mensaje = str(cuerpo.get("mensaje", "")).strip()
    if not mensaje:
        return _error("el campo mensaje no puede estar vacio", 400)

    try:
        return asistente.responder(mensaje)
    except FileNotFoundError as error:
        return _error(str(error), 503)
    except CatalogoNoDisponible as error:
        return _error(str(error), 503)
