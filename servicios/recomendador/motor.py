# motor del microservicio recomendador: carga el modelo .joblib, saca el ranking
# y aplica reglas usando el stock vivo que entrega el microservicio de catalogo

from abc import ABC, abstractmethod
from dataclasses import asdict, dataclass, field
from functools import lru_cache
from pathlib import Path

import joblib
import pandas as pd

from cliente_catalogo import ClienteCatalogo
from reglas import aplicar_reglas

RUTA_MODELO = Path(__file__).resolve().parent / "modelo_herramientas.joblib"

CAMPOS_NUMERICOS = ["duracion_dias"]
CAMPOS_TEXTO = [
    "categoria",
    "subcategoria",
    "intensidad",
    "area_trabajo",
    "experiencia_usuario",
]
CAMPOS = CAMPOS_NUMERICOS + CAMPOS_TEXTO


class SubcategoriaInvalida(ValueError):
    pass


@dataclass(frozen=True)
class Sugerencia:
    opcion: str
    motivo: str


@dataclass
class ResultadoRecomendacion:
    eleccion: str
    herramienta_id: int | None
    marca: str
    gama: str
    potencia: str
    alimentacion: str
    nivel_riesgo: str
    precio_dia: float
    deposito_garantia: float
    stock: int
    epp_requerido: str
    motivo: str
    preferido_por_modelo: str
    corregido_por_reglas: bool
    confianza: float
    ranking: list
    descartados: list
    proceso: list = field(default_factory=list)

    def a_dict(self):
        return asdict(self)


class RecomendadorIA(ABC):
    @abstractmethod
    def sugerir(self, solicitud: dict) -> Sugerencia:
        pass

    @abstractmethod
    def explicar(self, solicitud: dict) -> ResultadoRecomendacion:
        pass


class RecomendadorHerramientas(RecomendadorIA):

    def __init__(self, ruta: Path = RUTA_MODELO, catalogo: ClienteCatalogo | None = None):
        if not ruta.exists():
            raise FileNotFoundError(
                f"No encuentro {ruta}. Primero ejecute python servicios/recomendador/entrenamiento/entrenar_arbol.py"
            )
        self._modelo = joblib.load(ruta)
        self._catalogo = catalogo or ClienteCatalogo()

    def sugerir(self, solicitud: dict) -> Sugerencia:
        resultado = self.explicar(solicitud)
        return Sugerencia(resultado.eleccion, resultado.motivo)

    def explicar(self, solicitud: dict) -> ResultadoRecomendacion:
        subcategoria = solicitud.get("subcategoria", "").lower()
        herramientas_sub = self._catalogo.herramientas_de_subcategoria(subcategoria)
        if not herramientas_sub or any(
            h["categoria"] != solicitud["categoria"] or h["subcategoria"] != subcategoria
            for h in herramientas_sub
        ):
            raise SubcategoriaInvalida("Elige una subcategoría con herramientas de la categoría seleccionada.")
        herramientas_por_nombre = {h["nombre"]: h for h in herramientas_sub}

        datos = pd.DataFrame([solicitud], columns=CAMPOS)
        probabilidades = self._modelo.predict_proba(datos)[0]
        ranking_crudo = sorted(
            [
                {"opcion": str(opcion), "confianza": round(float(p), 3)}
                for opcion, p in zip(self._modelo.classes_, probabilidades)
            ],
            key=lambda item: -item["confianza"],
        )

        # dejamos solo las de la subcategoria que pidio
        ranking_sub = [
            item for item in ranking_crudo if item["opcion"] in herramientas_por_nombre
        ]

        opciones_en_ranking = {item["opcion"] for item in ranking_sub}
        for nombre in herramientas_por_nombre:
            if nombre not in opciones_en_ranking:
                ranking_sub.append({"opcion": nombre, "confianza": 0.0})

        suma_prob = sum(item["confianza"] for item in ranking_sub)
        if suma_prob > 0:
            ranking_final = [
                {
                    "opcion": item["opcion"],
                    "confianza": round(item["confianza"] / suma_prob, 2),
                }
                for item in ranking_sub
            ]
        else:
            ranking_final = ranking_sub

        ranking_final = sorted(ranking_final, key=lambda x: -x["confianza"])
        # agregamos stock, precio y riesgo de la BD al ranking
        for item in ranking_final:
            h = herramientas_por_nombre.get(item["opcion"])
            if h:
                item["herramienta_id"] = h["id"]
                item["stock"] = h["stock"]
                item["precio_dia"] = float(h["precio_dia"])
                item["nivel_riesgo"] = h["nivel_riesgo"]
                item["alimentacion"] = h["alimentacion"]

        preferido = ranking_final[0]["opcion"] if ranking_final else ranking_crudo[0]["opcion"]
        confianza_preferido = (
            ranking_final[0]["confianza"] if ranking_final else ranking_crudo[0]["confianza"]
        )

        elegida, corregido, motivo, confianza_final, descartados = aplicar_reglas(
            ranking_final, herramientas_por_nombre, solicitud
        )

        proceso = [
            {
                "paso": 1,
                "titulo": "Solicitud de trabajo recibida",
                "detalle": (
                    f"Categoría: {solicitud.get('categoria')}, subcategoría: {subcategoria}, "
                    f"intensidad: {solicitud.get('intensidad')}, lugar: {solicitud.get('area_trabajo')}."
                ),
            },
            {
                "paso": 2,
                "titulo": "Ranking del modelo (.joblib)",
                "detalle": f"El árbol sugiere '{preferido}' con {confianza_preferido:.0%} de confianza.",
                "ranking": ranking_final,
            },
            {
                "paso": 3,
                "titulo": "Validación con reglas de seguridad y stock vivo",
                "detalle": motivo,
                "descartados": descartados,
            },
        ]

        if elegida is None:
            return ResultadoRecomendacion(
                eleccion="Sin disponibilidad",
                herramienta_id=None,
                marca="",
                gama="",
                potencia="",
                alimentacion="",
                nivel_riesgo="",
                precio_dia=0.0,
                deposito_garantia=0.0,
                stock=0,
                epp_requerido="",
                motivo=motivo,
                preferido_por_modelo=preferido,
                corregido_por_reglas=corregido,
                confianza=0.0,
                ranking=ranking_final,
                descartados=descartados,
                proceso=proceso,
            )

        return ResultadoRecomendacion(
            eleccion=elegida["nombre"],
            herramienta_id=elegida["id"],
            marca=elegida["marca"],
            gama=elegida["gama_label"],
            potencia=elegida["potencia"],
            alimentacion=elegida["alimentacion_label"],
            nivel_riesgo=elegida["nivel_riesgo_label"],
            precio_dia=float(elegida["precio_dia"]),
            deposito_garantia=float(elegida["deposito_garantia"]),
            stock=elegida["stock"],
            epp_requerido=elegida["epp_requerido"],
            motivo=motivo,
            preferido_por_modelo=preferido,
            corregido_por_reglas=corregido,
            confianza=confianza_final,
            ranking=ranking_final,
            descartados=descartados,
            proceso=proceso,
        )


@lru_cache(maxsize=1)
def obtener_recomendador() -> RecomendadorIA:
    return RecomendadorHerramientas()
