# Ejecutar desde esta carpeta: uvicorn main:app --port 8003
import asyncio
from contextlib import asynccontextmanager
from uuid import uuid4

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from pydantic import BaseModel, ConfigDict, Field

import asistente
from cliente_catalogo import CatalogoNoDisponible


@asynccontextmanager
async def ciclo_de_vida(app: FastAPI):
    await asyncio.to_thread(asistente.cargar_modelo)
    yield


app = FastAPI(title="Microservicio Asistente", version="3.0", lifespan=ciclo_de_vida)
INSTANCIA = uuid4().hex[:12]


class Consulta(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)
    mensaje: str = Field(min_length=1)


@app.exception_handler(RequestValidationError)
async def datos_invalidos(request: Request, exc: RequestValidationError):
    return JSONResponse({"error": "El mensaje debe ser texto no vacío."}, status_code=400)


@app.get("/")
@app.get("/salud")
def estado():
    try:
        asistente.cargar_modelo()
    except FileNotFoundError:
        return JSONResponse({"estado": "modelo no disponible", "instancia": INSTANCIA}, status_code=503)
    return {
        "servicio": "Microservicio Asistente",
        "estado": "activo",
        "instancia": INSTANCIA,
        "version": "3.0",
        "endpoints": ["/api/asistente/"],
    }


@app.post("/api/asistente/")
def asistente_chat(consulta: Consulta):
    try:
        return asistente.responder(consulta.mensaje)
    except (FileNotFoundError, CatalogoNoDisponible) as error:
        return JSONResponse({"error": str(error)}, status_code=503)
