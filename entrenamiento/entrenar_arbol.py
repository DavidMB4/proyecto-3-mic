# entrenamiento del modelo de bosque aleatorio (Random Forest) para renta de herramientas

import argparse
from pathlib import Path
import joblib
import pandas as pd
from sklearn.compose import ColumnTransformer
from sklearn.ensemble import RandomForestClassifier
from sklearn.model_selection import train_test_split
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder
from sklearn.tree import export_text

NUMERICAS = ["duracion_dias"]
CATEGORICAS = [
    "categoria",
    "subcategoria",
    "intensidad",
    "area_trabajo",
    "experiencia_usuario",
]
OBJETIVO = "herramienta_recomendada"

CARPETA_ACTUAL = Path(__file__).resolve().parent
RUTA_CSV_DEFAULT = CARPETA_ACTUAL / "herramientas_trabajos.csv"
RUTA_MODELO_DEFAULT = CARPETA_ACTUAL.parent / "rentas" / "modelo_herramientas.joblib"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--datos", default=str(RUTA_CSV_DEFAULT))
    parser.add_argument("--arboles", type=int, default=120)
    parser.add_argument("--profundidad", type=int, default=12)
    parser.add_argument("--min-hoja", type=int, default=2)
    parser.add_argument("--salida", default=str(RUTA_MODELO_DEFAULT))
    args = parser.parse_args()

    datos = pd.read_csv(args.datos)
    x = datos[NUMERICAS + CATEGORICAS]
    y = datos[OBJETIVO]
    print(f"Total de registros para entrenar: {len(datos)}")

    x_entreno, x_prueba, y_entreno, y_prueba = train_test_split(
        x, y, test_size=0.25, random_state=42, stratify=y
    )

    preparacion = ColumnTransformer(
        [
            ("numericas", "passthrough", NUMERICAS),
            ("categoricas", OneHotEncoder(handle_unknown="ignore"), CATEGORICAS),
        ]
    )

    modelo = Pipeline(
        [
            ("preparacion", preparacion),
            (
                "bosque",
                RandomForestClassifier(
                    n_estimators=args.arboles,
                    max_depth=args.profundidad,
                    min_samples_leaf=args.min_hoja,
                    random_state=42,
                ),
            ),
        ]
    )

    modelo.fit(x_entreno, y_entreno)

    prediccion = modelo.predict(x_prueba)
    exactitud = (prediccion == y_prueba).mean()
    print(f"Exactitud con datos de prueba: {exactitud:.1%}\n")

    nombres = list(modelo.named_steps["preparacion"].get_feature_names_out())
    nombres = [n.split("__", 1)[1] for n in nombres]
    primer_arbol = modelo.named_steps["bosque"].estimators_[0]
    print("Ejemplo de niveles del primer árbol del bosque:")
    print(export_text(primer_arbol, feature_names=nombres, max_depth=3))

    joblib.dump(modelo, args.salida)
    print(f"[OK] Modelo guardado exitosamente en: {args.salida}")


if __name__ == "__main__":
    main()
