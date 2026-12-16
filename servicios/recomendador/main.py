# Ejecutar desde esta carpeta: uvicorn main:app --port 8002
import asyncio
from contextlib import asynccontextmanager
from typing import Literal
from uuid import uuid4

from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field, field_validator

from cliente_catalogo import CatalogoNoDisponible
from motor import CAMPOS_TEXTO, SubcategoriaInvalida, obtener_recomendador


@asynccontextmanager
async def ciclo_de_vida(app: FastAPI):
    # No aceptar tráfico hasta que el modelo esté listo para la primera petición.
    await asyncio.to_thread(obtener_recomendador)
    yield


app = FastAPI(title="Microservicio Recomendador", version="3.0", lifespan=ciclo_de_vida)
INSTANCIA = uuid4().hex[:12]


class Trabajo(BaseModel):
    categoria: str = Field(min_length=1, max_length=40)
    subcategoria: str = Field(min_length=1, max_length=40)
    intensidad: Literal["ligero", "medio", "pesado"]
    area_trabajo: Literal["interior_cerrado", "exterior_abierto", "sin_corriente"]
    experiencia_usuario: Literal["principiante", "intermedio", "profesional"]
    duracion_dias: int = Field(ge=1, le=30, strict=True)

    @field_validator(*CAMPOS_TEXTO, mode="before")
    @classmethod
    def normalizar(cls, valor):
        return valor.strip().lower() if isinstance(valor, str) else valor


@app.exception_handler(RequestValidationError)
async def datos_invalidos(request: Request, exc: RequestValidationError):
    campos = [error["loc"][-1] for error in exc.errors()]
    faltantes = all(e["type"] == "missing" for e in exc.errors())
    mensaje = "faltan campos obligatorios" if faltantes else "Datos de trabajo inválidos."
    return JSONResponse({"error": mensaje, "campos": campos}, status_code=400)


@app.get("/")
@app.get("/salud")
def estado():
    try:
        obtener_recomendador()
    except FileNotFoundError:
        return JSONResponse({"estado": "modelo no disponible", "instancia": INSTANCIA}, status_code=503)
    return {
        "servicio": "Microservicio Recomendador",
        "estado": "activo",
        "instancia": INSTANCIA,
        "version": "3.0",
        "endpoints": ["/api/recomendar/"],
    }


# La consulta HTTP y la inferencia síncronas se ejecutan en el pool de FastAPI.
@app.post("/api/recomendar/")
def recomendar(trabajo: Trabajo):
    try:
        resultado = obtener_recomendador().explicar(trabajo.model_dump())
    except SubcategoriaInvalida as error:
        return JSONResponse({"error": str(error)}, status_code=400)
    except (FileNotFoundError, CatalogoNoDisponible) as error:
        return JSONResponse({"error": str(error)}, status_code=503)

    return resultado.a_dict()
