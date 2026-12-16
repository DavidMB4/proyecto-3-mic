# Microservicio Recomendador (Random Forest + reglas de seguridad y stock vivo)
# Ejecutar desde esta carpeta:  uvicorn main:app --port 8002

import json

from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse

from cliente_catalogo import CatalogoNoDisponible
from motor import CAMPOS, CAMPOS_NUMERICOS, obtener_recomendador

app = FastAPI(title="Microservicio Recomendador", version="3.0")


def _error(mensaje: str, status: int, **extra):
    return JSONResponse({"error": mensaje, **extra}, status_code=status)


@app.get("/")
@app.get("/salud")
def estado():
    return {
        "servicio": "Microservicio Recomendador",
        "estado": "activo",
        "version": "3.0",
        "endpoints": ["/api/recomendar/"],
    }


@app.post("/api/recomendar/")
async def recomendar(request: Request):
    try:
        cuerpo = json.loads((await request.body()).decode("utf-8"))
    except (json.JSONDecodeError, UnicodeDecodeError):
        return _error("el cuerpo debe ser un json valido", 400)
    if not isinstance(cuerpo, dict):
        return _error("el cuerpo debe ser un json valido", 400)

    faltantes = [campo for campo in CAMPOS if campo not in cuerpo]
    if faltantes:
        return _error("faltan campos obligatorios", 400, campos=faltantes)

    try:
        for campo in CAMPOS_NUMERICOS:
            cuerpo[campo] = float(cuerpo[campo])
            if cuerpo[campo] <= 0:
                return _error(f"{campo} debe ser mayor a cero", 400)
            if campo == "duracion_dias" and cuerpo[campo] > 30:
                return _error("La duración máxima permitida de renta es de 30 días", 400)
    except (TypeError, ValueError):
        return _error("duracion_dias debe ser un numero valido", 400)

    try:
        resultado = obtener_recomendador().explicar(cuerpo)
    except FileNotFoundError as error:
        return _error(str(error), 503)
    except CatalogoNoDisponible as error:
        return _error(str(error), 503)

    return resultado.a_dict()
