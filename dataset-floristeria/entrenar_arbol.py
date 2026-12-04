"""Entrena el árbol de decisión que sugiere el nivel de cuidado en traslado.

Mismo Pipeline que el ejemplo de clase:
    preparacion (ColumnTransformer: numéricas passthrough + OneHotEncoder)
    + arbol (DecisionTreeClassifier max_depth=8, min_samples_leaf=5)

Uso:
    python entrenar_arbol.py
    python entrenar_arbol.py --salida ../floreria/traslados/modelo/modelo_cuidado.joblib
"""
import argparse
from pathlib import Path

import joblib
import pandas as pd
from sklearn.compose import ColumnTransformer
from sklearn.metrics import classification_report
from sklearn.model_selection import train_test_split
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder
from sklearn.tree import DecisionTreeClassifier

AQUI = Path(__file__).resolve().parent

CAMPOS_NUMERICOS = [
    "distancia_km", "peso_kg", "altura_cm", "ancho_cm", "num_tallos",
    "florero_vidrio", "incluye_agua", "temperatura_c", "valor_mxn", "hora_entrega",
]
CAMPOS_TEXTO = [
    "tipo_arreglo", "flor_principal", "flor_secundaria", "zona_destino", "clima",
]
OBJETIVO = "nivel_cuidado"


def main():
    parser = argparse.ArgumentParser(description="Entrena el árbol de nivel de cuidado.")
    parser.add_argument("--datos", default=str(AQUI / "traslados.csv"))
    parser.add_argument(
        "--salida",
        default=str(AQUI.parent / "floreria" / "traslados" / "modelo" / "modelo_cuidado.joblib"),
    )
    args = parser.parse_args()

    datos = pd.read_csv(args.datos)
    X = datos[CAMPOS_NUMERICOS + CAMPOS_TEXTO]
    y = datos[OBJETIVO]

    X_entrena, X_prueba, y_entrena, y_prueba = train_test_split(
        X, y, test_size=0.2, stratify=y, random_state=42
    )

    modelo = Pipeline([
        ("preparacion", ColumnTransformer([
            ("numericas", "passthrough", CAMPOS_NUMERICOS),
            ("categoricas", OneHotEncoder(handle_unknown="ignore"), CAMPOS_TEXTO),
        ])),
        ("arbol", DecisionTreeClassifier(max_depth=8, min_samples_leaf=5, random_state=42)),
    ])
    modelo.fit(X_entrena, y_entrena)

    print(classification_report(y_prueba, modelo.predict(X_prueba)))

    salida = Path(args.salida)
    salida.parent.mkdir(parents=True, exist_ok=True)
    joblib.dump(modelo, salida)
    print(f"Modelo guardado en {salida} ({salida.stat().st_size / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
