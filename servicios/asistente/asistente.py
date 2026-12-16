# asistente y respuestas del bot (microservicio asistente)
# Los datos de catalogo y rentas se piden al microservicio de catalogo por HTTP.

import re
from functools import lru_cache
from pathlib import Path
import joblib

from cliente_catalogo import ClienteCatalogo

RUTA_MODELO = Path(__file__).resolve().parent / "modelo_asistente.joblib"

_modelo_asistente = None

CATEGORIAS_MAP = {
    "construccion": {
        "nombre": "Construcción y Demolición",
        "claves": [
            "construc", "demolic", "concreto", "muro", "rotomartillo",
            "demoledor", "cincel", "taladro", "perfor", "romper", "ladrillo",
        ],
    },
    "carpinteria": {
        "nombre": "Carpintería",
        "claves": [
            "carpinter", "madera", "lija", "lijadora", "sierra",
            "caladora", "circular", "ingleteadora", "cepilladora", "corte",
        ],
    },
    "jardineria": {
        "nombre": "Jardinería",
        "claves": [
            "jardin", "jardín", "poda", "podadora", "cesped", "césped",
            "pasto", "desbrozadora", "cortasetos", "orilladora", "podar",
        ],
    },
    "pintura": {
        "nombre": "Pintura y Acabados",
        "claves": [
            "pintur", "pintar", "pistola", "compresor", "airless",
            "hvlp", "hidrolavadora", "acabado", "tablaroca", "resane",
        ],
    },
}


def cargar_modelo():
    global _modelo_asistente
    if _modelo_asistente is None:
        if not RUTA_MODELO.exists():
            raise FileNotFoundError(
                "No se encontró modelo_asistente.joblib. "
                "Ejecuta: python servicios/asistente/entrenamiento/entrenar_asistente.py"
            )
        _modelo_asistente = joblib.load(RUTA_MODELO)
    return _modelo_asistente


def sacar_folio(texto):
    patron_codigo = r"\b[A-Za-z]{2,5}-\d{6}-\d{1,6}\b"
    match = re.search(patron_codigo, texto)
    if match:
        return match.group().upper()
    return None


def detectar_categoria(texto):
    t = texto.lower()
    for cat_slug, info in CATEGORIAS_MAP.items():
        if any(clave in t for clave in info["claves"]):
            return cat_slug, info["nombre"]
    return None, None


def es_pregunta_como_rentar(texto):
    t = texto.lower()
    frases = [
        "como rent", "cómo rent", "como pido", "cómo pido",
        "como se renta", "cómo se renta", "pasos para rent",
        "proceso de renta", "quiero rentar", "como solicito", "cómo solicito",
        "como funciona la renta", "cómo funciona la renta", "donde rent", "dónde rent",
    ]
    return any(f in t for f in frases)


UMBRAL_CONFIANZA = 0.40


@lru_cache(maxsize=1)
def _cliente_catalogo():
    return ClienteCatalogo()


def responder(mensaje, catalogo: ClienteCatalogo | None = None):
    catalogo = catalogo or _cliente_catalogo()
    modelo = cargar_modelo()
    probabilidades = modelo.predict_proba([mensaje])[0]
    idx_max = int(probabilidades.argmax())
    intencion = str(modelo.classes_[idx_max])
    confianza = float(probabilidades[idx_max])

    cat_slug, cat_nombre = detectar_categoria(mensaje)
    codigo_folio = sacar_folio(mensaje)

    if (
        confianza < UMBRAL_CONFIANZA
        and cat_slug is None
        and codigo_folio is None
        and not es_pregunta_como_rentar(mensaje)
    ):
        intencion = "fuera_dominio"

    if intencion == "como_rentar" or es_pregunta_como_rentar(mensaje):
        respuesta = (
            "Para apartar una herramienta sigue estos 4 pasos:\n\n"
            "1. Ve a la pestaña 'Recomendador' en la barra superior.\n"
            "2. Elige la categoría y subcategoría (ej. Construcción -> Taladros), "
            "la intensidad del trabajo, el lugar, los días y tu experiencia.\n"
            "3. Pulsa 'Consultar recomendación' para ver el ranking de opciones y su disponibilidad real.\n"
            "4. Ingresa tu nombre y presiona 'Confirmar apartado' para recibir tu Folio y pasar a sucursal.\n\n"
            "El pago y el depósito reembolsable se realizan al recoger en mostrador."
        )
        return {"intencion": "como_rentar", "respuesta": respuesta}

    if intencion == "saludo":
        respuesta = (
            "¡Hola! Bienvenido a Renta de Herramientas. "
            "Puedo ayudarte a consultar el catálogo y stock por categoría (construcción, carpintería, jardinería o pintura), "
            "revisar el estado de tu apartado con tu folio o explicarte cómo rentar."
        )

    elif intencion == "catalogo" or (cat_slug is not None and intencion not in ["rastreo_folio", "pregunta_recomendador"]):
        if cat_slug:
            herramientas = catalogo.herramientas(categoria=cat_slug)
            if herramientas:
                lineas = [
                    f"• {h['nombre']} ({h['marca']}) — ${float(h['precio_dia']):.0f}/día | Stock: {h['stock']}"
                    for h in herramientas
                ]
                respuesta = (
                    f"Para {cat_nombre}, contamos con estas opciones en inventario:\n\n"
                    + "\n".join(lineas)
                    + "\n\nPuedes tocar cualquiera en 'Catálogo' para ver potencia, depósito y EPP requerido."
                )
            else:
                respuesta = f"Por el momento no tenemos herramientas registradas en {cat_nombre}."
        else:
            total = len(catalogo.herramientas())
            categorias = catalogo.categorias()
            resumen = [
                f"• {c['nombre']}: {', '.join(s['nombre'] for s in c['subcategorias'])}"
                for c in categorias
            ]
            respuesta = (
                f"Contamos con {total} herramientas reales divididas en {len(categorias)} categorías:\n\n"
                + "\n".join(resumen)
                + "\n\nPregúntame por una categoría específica (ej. 'qué tienen de carpintería') o revisa la pestaña 'Catálogo'."
            )

    elif intencion == "rastreo_folio":
        codigo = sacar_folio(mensaje)
        if codigo is None:
            respuesta = (
                "Para consultar tu apartado necesito el código completo de tu folio. "
                "Por ejemplo: 'estado de PER-202612-0001'."
            )
        else:
            renta = catalogo.renta_por_folio(codigo)
            if renta is not None:
                respuesta = (
                    f"Encontré tu renta {renta['codigo_folio']}:\n\n"
                    f"• Estado: {renta['estado']}\n"
                    f"• Cliente: {renta['cliente']}\n"
                    f"• Herramienta: {renta['herramienta']} ({renta['marca']})\n"
                    f"• Duración: {renta['duracion_dias']} día(s)\n"
                    f"• Costo renta: ${float(renta['costo_total']):.2f} | Depósito: ${float(renta['deposito_garantia']):.2f}\n\n"
                    f"También puedes gestionarla o registrar su devolución en la pestaña 'Buscar Folio'."
                )
            else:
                respuesta = f"No encontré ninguna renta con el folio {codigo}. Verifica el código completo y vuelve a intentar."

    elif intencion == "pregunta_recomendador":
        respuesta = (
            "El recomendador analiza qué herramienta necesitas con las opciones de categoría y subcategoría, "
            "qué tan pesado es el trabajo, si tienes toma de corriente o estás en interior cerrado, "
            "los días y tu experiencia. Luego valida el stock real en tienda y reglas de seguridad para no sugerirte equipo agotado o riesgoso. "
            "Pruébalo en la pestaña 'Recomendador'."
        )

    else:
        respuesta = (
            "Disculpa, solo puedo orientarte sobre temas de renta de herramientas: "
            "consultar el catálogo por categoría (construcción, carpintería, jardinería o pintura), "
            "revisar el estado de una renta con su folio o explicarte cómo apartar."
        )

    return {"intencion": intencion, "respuesta": respuesta}
