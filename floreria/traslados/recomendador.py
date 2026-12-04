from abc import ABC, abstractmethod
from dataclasses import asdict, dataclass, field
from functools import lru_cache
from pathlib import Path

import joblib
import pandas as pd

from .reglas import LIMITES, NIVEL_MAS_SEGURO, razon_imposible

# estandar → 0, fragil → 1, especial → 2 (mismo orden que LIMITES).
ORDEN_CUIDADO = {nivel: i for i, nivel in enumerate(LIMITES)}

CARPETA_MODELOS = Path(__file__).resolve().parent / "modelo"

MODELOS = {
    "arbol": {
        "archivo": "modelo_cuidado.joblib",
        "nombre": "Árbol de decisión",
        "etiqueta_motivo": "árbol de decisión",
    },
}

CAMPOS_NUMERICOS = [
    "distancia_km", "peso_kg", "altura_cm", "ancho_cm", "num_tallos",
    "florero_vidrio", "incluye_agua", "temperatura_c", "valor_mxn", "hora_entrega",
]
CAMPOS_TEXTO = [
    "tipo_arreglo", "flor_principal", "flor_secundaria", "zona_destino", "clima",
]
CAMPOS = CAMPOS_NUMERICOS + CAMPOS_TEXTO

# Si ningún nivel pasa las reglas, se cuida de más: es lo seguro para flores.
NIVEL_RESPALDO = NIVEL_MAS_SEGURO  # "especial"


@dataclass(frozen=True)
class Sugerencia:
    nivel: str
    motivo: str


@dataclass
class ResultadoRecomendacion:
    nivel: str
    motivo: str
    modelo: str
    modelo_nombre: str
    preferido_por_modelo: str
    confianza: float
    corregido_por_reglas: bool
    ranking: list
    descartados: list
    proceso: list = field(default_factory=list)

    def a_dict(self):
        return asdict(self)


class RecomendadorIA(ABC):
    @abstractmethod
    def sugerir(self, arreglo: dict) -> Sugerencia:
        pass

    @abstractmethod
    def explicar(self, arreglo: dict) -> ResultadoRecomendacion:
        pass


class RecomendadorSklearn(RecomendadorIA):
    """Cualquier Pipeline de scikit-learn con predict_proba → Sugerencia + proceso."""

    def __init__(self, clave: str):
        if clave not in MODELOS:
            raise ValueError(f"modelo desconocido: {clave}")
        info = MODELOS[clave]
        ruta = CARPETA_MODELOS / info["archivo"]
        if not ruta.exists():
            raise FileNotFoundError(
                f"No encuentro {ruta}. Entrene el modelo y cópielo a traslados/modelo/."
            )
        self.clave = clave
        self.nombre = info["nombre"]
        self.etiqueta_motivo = info["etiqueta_motivo"]
        self._modelo = joblib.load(ruta)

    def sugerir(self, arreglo):
        resultado = self.explicar(arreglo)
        return Sugerencia(resultado.nivel, resultado.motivo)

    def explicar(self, arreglo):
        proceso = [
            {
                "paso": 1,
                "titulo": "Arreglo recibido",
                "detalle": (
                    "La vista valida los 15 campos del arreglo y del traslado "
                    "y se los pasa al adaptador."
                ),
            },
            {
                "paso": 2,
                "titulo": f"El modelo ({self.nombre}) calcula probabilidades",
                "detalle": (
                    "predict_proba responde un porcentaje para cada nivel "
                    "(estándar, frágil y especial). Todavía no se elige nada "
                    "definitivo."
                ),
            },
        ]

        datos = pd.DataFrame([arreglo], columns=CAMPOS)
        probabilidades = self._modelo.predict_proba(datos)[0]
        ranking = sorted(
            [
                {"nivel": nivel, "confianza": round(float(p), 3)}
                for nivel, p in zip(self._modelo.classes_, probabilidades)
            ],
            # Mayor probabilidad primero; en empate, el nivel de menos cuidado
            # (así un 0 % vs 0 % no manda un ramo sencillo a "especial").
            key=lambda item: (-item["confianza"], ORDEN_CUIDADO.get(item["nivel"], 99)),
        )
        preferido = ranking[0]["nivel"]

        proceso.append({
            "paso": 3,
            "titulo": "Ranking del modelo",
            "detalle": (
                f"Prefiere {preferido} "
                f"({ranking[0]['confianza']:.0%}). "
                "Los otros niveles quedan como alternativas."
            ),
            "ranking": ranking,
        })

        descartados = []
        elegido = None
        confianza_elegida = 0.0
        for item in ranking:
            nivel = item["nivel"]
            razon = razon_imposible(nivel, arreglo)
            if razon is None:
                elegido = nivel
                confianza_elegida = item["confianza"]
                break
            descartados.append({
                "nivel": nivel,
                "confianza": item["confianza"],
                "razon": razon,
            })

        proceso.append({
            "paso": 4,
            "titulo": "Las reglas filtran lo riesgoso",
            "detalle": (
                "Se recorre el ranking de más a menos probable y se descarta "
                "cualquier nivel que rompa límites de altura, peso, distancia o "
                "valor, o que ponga en riesgo el vidrio, el agua o las flores "
                "delicadas."
            ),
            "descartados": descartados,
        })

        if elegido is None:
            elegido = NIVEL_RESPALDO
            motivo = "ningún nivel sugerido pasó las reglas; se usa especial por seguridad"
            corregido = True
        else:
            motivo = f"{self.etiqueta_motivo}, confianza {confianza_elegida:.0%}"
            corregido = elegido != preferido
            if corregido:
                motivo += f"; se descartó {preferido} por las reglas del negocio"

        proceso.append({
            "paso": 5,
            "titulo": "Nivel de cuidado sugerido",
            "detalle": motivo,
            "nivel": elegido,
            "corregido_por_reglas": corregido,
        })

        proceso.append({
            "paso": 6,
            "titulo": "La estrategia del nivel arma el plan",
            "detalle": (
                f'crear_cuidado("{elegido}").planear(arreglo) calcula minutos, '
                "vehículo, empaque y costo extra. La vista solo ensambla la "
                "respuesta JSON."
            ),
        })

        return ResultadoRecomendacion(
            nivel=elegido,
            motivo=motivo,
            modelo=self.clave,
            modelo_nombre=self.nombre,
            preferido_por_modelo=preferido,
            confianza=confianza_elegida,
            corregido_por_reglas=corregido,
            ranking=ranking,
            descartados=descartados,
            proceso=proceso,
        )


def modelos_disponibles():
    disponibles = []
    for clave, info in MODELOS.items():
        ruta = CARPETA_MODELOS / info["archivo"]
        disponibles.append({
            "id": clave,
            "nombre": info["nombre"],
            "archivo": info["archivo"],
            "listo": ruta.exists(),
        })
    return disponibles


@lru_cache(maxsize=8)
def obtener_recomendador(clave: str = "arbol") -> RecomendadorIA:
    return RecomendadorSklearn(clave or "arbol")
