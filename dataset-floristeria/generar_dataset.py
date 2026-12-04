"""Genera traslados.csv: 3000 traslados sintéticos de arreglos florales.

La etiqueta `nivel_cuidado` (estandar / fragil / especial) sale de dos
puntajes con ruido gaussiano: uno de riesgo para el producto (frágil) y otro de
tamaño y valor (especial). A propósito NO es la misma lógica que traslados/reglas.py: así el
modelo aprende algo parecido pero no idéntico, a veces se equivoca, y las
reglas del negocio lo corrigen.

Uso:
    python generar_dataset.py               # escribe traslados.csv aquí
    python generar_dataset.py --filas 5000 --salida otro.csv
"""
import argparse
from pathlib import Path

import numpy as np
import pandas as pd

TIPOS = ["ramo", "caja", "centro_mesa", "maceta", "corona"]
FLORES_PRINCIPALES = ["rosa", "orquidea", "tulipan", "girasol", "lilium", "suculenta"]
FLORES_SECUNDARIAS = [
    "ninguna", "nube", "eucalipto", "helecho", "clavel", "alstroemeria",
    "lisianthus", "hortensia", "orquidea",
]
ZONAS = ["centro", "periferia", "rural"]
CLIMAS = ["soleado", "nublado", "lluvia"]

PRINCIPALES_DELICADAS = {"orquidea", "tulipan", "lilium"}
SECUNDARIAS_DELICADAS = {"lisianthus", "hortensia", "orquidea"}

# Rangos de altura (cm) y probabilidad de florero de vidrio por tipo de arreglo.
ALTURA_POR_TIPO = {
    "ramo": (35, 95),
    "caja": (18, 45),
    "centro_mesa": (20, 65),
    "maceta": (15, 80),
    "corona": (60, 130),
}
PROB_VIDRIO = {"ramo": 0.30, "caja": 0.05, "centro_mesa": 0.55, "maceta": 0.10, "corona": 0.0}
PRECIO_FLOR = {
    "rosa": 45, "orquidea": 160, "tulipan": 70, "girasol": 35, "lilium": 60, "suculenta": 50,
}


def generar(filas: int, semilla: int = 42) -> pd.DataFrame:
    rng = np.random.default_rng(semilla)
    registros = []
    for _ in range(filas):
        tipo = rng.choice(TIPOS, p=[0.34, 0.18, 0.2, 0.16, 0.12])

        if tipo == "maceta":
            principal = rng.choice(FLORES_PRINCIPALES, p=[0.05, 0.4, 0.05, 0.05, 0.05, 0.4])
            secundaria = rng.choice(FLORES_SECUNDARIAS, p=[0.6, 0, 0.05, 0.25, 0, 0, 0, 0.1, 0])
        else:
            principal = rng.choice(FLORES_PRINCIPALES, p=[0.34, 0.12, 0.14, 0.17, 0.15, 0.08])
            secundaria = rng.choice(FLORES_SECUNDARIAS)

        alto_min, alto_max = ALTURA_POR_TIPO[tipo]
        altura = rng.uniform(alto_min, alto_max)
        ancho = altura * rng.uniform(0.5, 1.1)

        if tipo == "maceta":
            tallos = int(rng.integers(1, 4))
        elif tipo == "corona":
            tallos = int(rng.integers(30, 120))
        else:
            tallos = int(rng.integers(3, 60))

        vidrio = int(rng.random() < PROB_VIDRIO[tipo])
        agua = int(rng.random() < (0.75 if vidrio else 0.12))

        peso = 0.3 + tallos * 0.045 + vidrio * 1.3 + agua * 0.6 + altura * 0.01
        if tipo == "maceta":
            peso += rng.uniform(0.8, 3.5)
        if tipo == "corona":
            peso += rng.uniform(1.5, 4.0)
        peso *= rng.uniform(0.85, 1.2)

        zona = rng.choice(ZONAS, p=[0.45, 0.38, 0.17])
        if zona == "centro":
            distancia = rng.uniform(0.5, 10)
        elif zona == "periferia":
            distancia = rng.uniform(6, 28)
        else:
            distancia = rng.uniform(15, 60)

        clima = rng.choice(CLIMAS, p=[0.5, 0.32, 0.18])
        temperatura = rng.normal(26 if clima == "soleado" else 20, 5)
        temperatura = float(np.clip(temperatura, 5, 40))

        valor = PRECIO_FLOR[principal] * tallos * 0.6 + 150 + vidrio * 250
        valor *= rng.uniform(0.7, 1.5)
        valor = float(np.clip(valor, 150, 6000))

        hora = int(rng.integers(7, 22))  # 7 a 21

        # Puntaje de riesgo (no es igual a reglas.py a propósito).
        puntaje = (
            vidrio * 1.5
            + agua
            + (altura > 75)
            + (principal in PRINCIPALES_DELICADAS)
            + (secundaria in SECUNDARIAS_DELICADAS) * 0.7
            + (temperatura > 29)
            + (zona == "rural")
            + (clima == "lluvia") * 0.5
            - (tipo == "maceta") * 0.5
            + rng.normal(0, 0.9)
        )
        nivel = "fragil" if puntaje >= 2.5 else "estandar"

        # Puntaje de tamaño y valor para el nivel "especial" (camioneta
        # dedicada): arreglos muy altos, pesados, caros o con trayecto largo.
        # Tampoco es idéntico a los límites de reglas.py.
        puntaje_especial = (
            (valor > 2800) * 1.4
            + (altura > 100) * 1.2
            + (peso > 8) * 1.2
            + (distancia > 45) * 0.8
            + (tipo == "corona") * 0.5
            + vidrio * (altura > 70) * 0.5
            + rng.normal(0, 0.6)
        )
        if puntaje_especial >= 1.8:
            nivel = "especial"

        registros.append({
            "distancia_km": round(distancia, 2),
            "peso_kg": round(peso, 2),
            "altura_cm": round(altura, 1),
            "ancho_cm": round(ancho, 1),
            "num_tallos": tallos,
            "florero_vidrio": vidrio,
            "incluye_agua": agua,
            "temperatura_c": round(temperatura, 1),
            "valor_mxn": round(valor),
            "hora_entrega": hora,
            "tipo_arreglo": tipo,
            "flor_principal": principal,
            "flor_secundaria": secundaria,
            "zona_destino": zona,
            "clima": clima,
            "nivel_cuidado": nivel,
        })
    return pd.DataFrame(registros)


def main():
    parser = argparse.ArgumentParser(description="Genera el dataset de traslados.")
    parser.add_argument("--filas", type=int, default=3000)
    parser.add_argument(
        "--salida",
        default=str(Path(__file__).resolve().parent / "traslados.csv"),
    )
    args = parser.parse_args()

    datos = generar(args.filas)
    datos.to_csv(args.salida, index=False)
    print(f"Escribí {len(datos)} filas en {args.salida}")
    print(datos["nivel_cuidado"].value_counts().to_string())


if __name__ == "__main__":
    main()
