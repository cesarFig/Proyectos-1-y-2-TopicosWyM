"""Asistente del comprador (Proyecto 2).

Flujo:  mensaje → intérprete (clasificador .joblib) → intención
        → manejador de esa intención → datos del sistema (repositorio, corpus
          o el flujo del recomendador) → RespuestaAsistente (JSON).

Piezas:
- InterpreteSklearn (Adapter): traduce `predict_proba` del Pipeline de
  scikit-learn a una `Interpretacion` (intención, confianza, alternativas).
- BuscadorCorpus (Adapter): traduce la matriz TF-IDF del corpus a una lista
  de `Fragmento` con documento, título, texto y similitud.
- Asistente: elige el manejador según la intención (Strategy: dict
  MANEJADORES) y arma la respuesta. No toca el ORM: usa el repositorio que le
  pasa la vista.
- obtener_asistente(): carga los .joblib una sola vez (lru_cache).

Lo que el asistente NO hace: decidir el nivel (estándar, frágil o especial). Eso es del
recomendador (recomendador.py + reglas.py). El asistente explica decisiones
ya guardadas en un Envio o manda al comprador al flujo de recomendación.
"""
import re
import unicodedata
from abc import ABC, abstractmethod
from dataclasses import asdict, dataclass, field
from datetime import datetime
from functools import lru_cache
from pathlib import Path

import joblib
from sklearn.metrics.pairwise import linear_kernel

CARPETA_MODELOS = Path(__file__).resolve().parent / "modelo"
ARCHIVO_MODELO = CARPETA_MODELOS / "modelo_asistente.joblib"
ARCHIVO_CORPUS = CARPETA_MODELOS / "corpus_asistente.joblib"

# Por debajo de esta probabilidad el asistente no adivina: pide aclaración.
UMBRAL_INTENCION = 0.30
# Similitud mínima (suma de coseno palabras + caracteres, de 0 a 2) para usar
# un fragmento del corpus; si no se alcanza, se dice que no hay ese dato.
UMBRAL_CORPUS = 0.25
# Si el clasificador duda pero el corpus tiene una respuesta muy parecida.
UMBRAL_CORPUS_ALTO = 0.75

# Folio = 8 caracteres hexadecimales con al menos un número (como los que
# genera Envio con uuid4), para no confundirlo con palabras.
FOLIO = re.compile(r"\b(?=[0-9A-Fa-f]*\d)([0-9A-Fa-f]{8})\b")

FLORES = {
    "rosa": ("rosa", "rosas"),
    "orquidea": ("orquidea", "orquideas"),
    "tulipan": ("tulipan", "tulipanes"),
    "girasol": ("girasol", "girasoles"),
    "lilium": ("lilium", "lilis", "lirio", "lirios"),
    "suculenta": ("suculenta", "suculentas"),
    "hortensia": ("hortensia", "hortensias"),
    "lisianthus": ("lisianthus",),
    "eucalipto": ("eucalipto",),
    "clavel": ("clavel", "claveles"),
    "alstroemeria": ("alstroemeria", "alstroemerias", "astromelia", "astromelias"),
    "nube": ("nube",),
    "helecho": ("helecho", "helechos"),
}
TIPOS = {
    "ramo": ("ramo", "ramos", "bouquet"),
    "caja": ("caja", "cajas"),
    "centro_mesa": ("centro de mesa", "centros de mesa", "centro mesa"),
    "maceta": ("maceta", "macetas", "planta"),
    "corona": ("corona", "coronas"),
}
NOMBRE_FLOR = {
    "rosa": "rosas", "orquidea": "orquídeas", "tulipan": "tulipanes", "girasol": "girasoles",
    "lilium": "lilium", "suculenta": "suculentas", "hortensia": "hortensia",
    "lisianthus": "lisianthus", "eucalipto": "eucalipto", "clavel": "claveles",
    "alstroemeria": "alstroemeria", "nube": "nube", "helecho": "helecho",
}
NOMBRE_TIPO = {
    "ramo": "ramos", "caja": "cajas", "centro_mesa": "centros de mesa",
    "maceta": "macetas", "corona": "coronas",
}
SUGERENCIAS_INICIO = [
    "¿Qué arreglos tienen con rosas?",
    "¿Dónde está mi pedido?",
    "¿A qué hora entregan?",
    "¿Cuánto cuesta el envío frágil?",
]


# ---------------------------------------------------------------------------
# DTOs
# ---------------------------------------------------------------------------

@dataclass(frozen=True)
class Interpretacion:
    intencion: str
    confianza: float
    alternativas: tuple = ()


@dataclass(frozen=True)
class Fragmento:
    documento: str
    titulo: str
    texto: str
    similitud: float


@dataclass
class RespuestaAsistente:
    intencion: str
    respuesta: str
    confianza: float = 0.0
    intencion_modelo: str = ""
    folio: str | None = None
    envio: dict | None = None
    arreglos: list = field(default_factory=list)
    fuentes: list = field(default_factory=list)
    acciones: list = field(default_factory=list)
    sugerencias: list = field(default_factory=list)

    def a_dict(self):
        return asdict(self)


# ---------------------------------------------------------------------------
# Utilidades de texto
# ---------------------------------------------------------------------------

def normalizar(texto):
    """minúsculas y sin acentos: «Orquídeas» → «orquideas»."""
    sin_acentos = unicodedata.normalize("NFKD", texto or "")
    return "".join(c for c in sin_acentos if not unicodedata.combining(c)).lower()


def sacar_folio(texto):
    m = FOLIO.search(texto or "")
    return m.group(1).upper() if m else None


def _contiene(texto_norm, palabras):
    return any(re.search(rf"\b{re.escape(p)}\b", texto_norm) for p in palabras)


def extraer_filtros(texto):
    """Flores, tipos y precio que el comprador mencionó."""
    t = normalizar(texto)
    flores = [clave for clave, palabras in FLORES.items() if _contiene(t, palabras)]
    tipos = [clave for clave, palabras in TIPOS.items() if _contiene(t, palabras)]
    precio_max = None
    m = re.search(r"(?:menos de|menor a|menores a|hasta|maximo|no mas de|debajo de)\s*\$?\s*(\d{2,5})", t)
    if m:
        precio_max = int(m.group(1))
    orden = None
    if re.search(r"\b(barat\w*|economic\w*|accesible\w*)\b", t):
        orden = "barato"
    elif re.search(r"\b(caro|cara|lujo\w*|elegante\w*|premium)\b", t):
        orden = "caro"
    return {"flores": flores, "tipos": tipos, "precio_max": precio_max, "orden": orden}


NOMBRE_NIVEL = {"estandar": "estándar", "fragil": "frágil", "especial": "especial"}


def nombre_nivel(clave):
    return NOMBRE_NIVEL.get(clave, clave)


def _pesos(valor):
    return f"${float(valor):,.0f}"


def _fecha(iso):
    try:
        f = datetime.fromisoformat(iso)
    except (TypeError, ValueError):
        return None
    meses = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"]
    return f"{f.day} {meses[f.month - 1]} a las {f:%H:%M}"


def _resumen_envio(envio):
    """Versión compacta del Envio para la tarjeta del chat."""
    plan = envio.get("plan") or {}
    traslado = envio.get("traslado") or {}
    entradas = envio.get("entradas") or {}
    arreglo = envio.get("arreglo") or {}
    return {
        "folio": envio["folio"],
        "nivel": envio["nivel"],
        "arreglo": arreglo.get("nombre"),
        "vehiculo": plan.get("vehiculo"),
        "minutos": plan.get("minutos"),
        "distancia_km": traslado.get("distancia_km", entradas.get("distancia_km")),
        "destino": traslado.get("direccion_encontrada") or envio.get("direccion") or None,
        "corregido_por_reglas": envio.get("corregido_por_reglas", False),
    }


# ---------------------------------------------------------------------------
# Adapters de los artefactos entrenados
# ---------------------------------------------------------------------------

class InterpreteIntenciones(ABC):
    @abstractmethod
    def interpretar(self, texto: str) -> Interpretacion:
        pass


class InterpreteSklearn(InterpreteIntenciones):
    """Adapter: Pipeline de scikit-learn (predict_proba, classes_) → Interpretacion."""

    def __init__(self, ruta=ARCHIVO_MODELO):
        if not Path(ruta).exists():
            raise FileNotFoundError(
                f"No encuentro {ruta}. Ejecute dataset-floristeria/asistente/entrenar_asistente.py."
            )
        self._modelo = joblib.load(ruta)

    def interpretar(self, texto):
        probabilidades = self._modelo.predict_proba([texto])[0]
        ranking = sorted(
            zip(self._modelo.classes_, probabilidades), key=lambda par: -par[1]
        )
        return Interpretacion(
            intencion=str(ranking[0][0]),
            confianza=round(float(ranking[0][1]), 3),
            alternativas=tuple(
                {"intencion": str(i), "confianza": round(float(p), 3)} for i, p in ranking[1:3]
            ),
        )


class BuscadorCorpus:
    """Adapter: índice TF-IDF del corpus (.joblib) → lista de Fragmento."""

    def __init__(self, ruta=ARCHIVO_CORPUS):
        if not Path(ruta).exists():
            raise FileNotFoundError(
                f"No encuentro {ruta}. Ejecute dataset-floristeria/asistente/entrenar_asistente.py."
            )
        indice = joblib.load(ruta)
        self._vectorizador = indice["vectorizador"]
        self._matriz = indice["matriz"]
        self._fragmentos = indice["fragmentos"]

    def buscar(self, texto, k=2, documentos=None):
        similitudes = linear_kernel(self._vectorizador.transform([texto]), self._matriz).ravel()
        orden = similitudes.argsort()[::-1]
        resultado = []
        for i in orden:
            f = self._fragmentos[i]
            if documentos and f["documento"] not in documentos:
                continue
            resultado.append(Fragmento(f["documento"], f["titulo"], f["texto"], round(float(similitudes[i]), 3)))
            if len(resultado) == k:
                break
        return resultado


# ---------------------------------------------------------------------------
# Asistente
# ---------------------------------------------------------------------------

class Asistente:
    def __init__(self, interprete: InterpreteIntenciones, buscador: BuscadorCorpus):
        self.interprete = interprete
        self.buscador = buscador

    def responder(self, texto, repositorio, folio_contexto=None):
        texto = (texto or "").strip()
        interpretacion = self.interprete.interpretar(texto)
        intencion = interpretacion.intencion
        folio = sacar_folio(texto)

        # Ajustes deterministas sobre la salida del modelo (documentados):
        # 1) un folio escrito es un dato fuerte: el comprador quiere su envío;
        if folio and intencion in ("saludo", "agradecimiento", "fuera_dominio", "buscar_producto"):
            intencion = "rastreo_folio"
        # 2) si el modelo duda y el corpus tiene una respuesta muy parecida,
        #    se responde con el corpus;
        elif intencion in ("fuera_dominio",) or interpretacion.confianza < UMBRAL_INTENCION:
            mejores = self.buscador.buscar(texto, k=1)
            if mejores and mejores[0].similitud >= UMBRAL_CORPUS_ALTO:
                intencion = "informacion"
            elif interpretacion.confianza < UMBRAL_INTENCION:
                # 3) si no, no adivina.
                intencion = "no_entendido"

        # El folio de la conversación sirve para «¿y por qué salió frágil?».
        if folio is None and intencion in ("rastreo_folio", "pregunta_nivel"):
            folio = folio_contexto

        manejador = self.MANEJADORES.get(intencion, Asistente._fuera_dominio)
        respuesta = manejador(self, texto, folio, repositorio)
        respuesta.intencion = intencion
        respuesta.intencion_modelo = interpretacion.intencion
        respuesta.confianza = interpretacion.confianza
        return respuesta

    # ---- manejadores (uno por intención) ---------------------------------

    def _saludo(self, texto, folio, repositorio):
        return RespuestaAsistente(
            intencion="saludo",
            respuesta=(
                "Hola, soy el asistente de la florería. Puedo rastrear tu folio, "
                "explicarte por qué tu envío salió estándar, frágil o especial, mostrarte "
                "arreglos del catálogo y resolver dudas de horarios, costos y cuidados."
            ),
            sugerencias=SUGERENCIAS_INICIO,
        )

    def _agradecimiento(self, texto, folio, repositorio):
        return RespuestaAsistente(
            intencion="agradecimiento",
            respuesta="Con gusto. Si necesitas algo más sobre tus flores o tu envío, aquí estoy.",
            sugerencias=["Ver arreglos", "Rastrear otro folio"],
        )

    def _rastreo_folio(self, texto, folio, repositorio):
        if not folio:
            return RespuestaAsistente(
                intencion="rastreo_folio",
                respuesta=(
                    "Escríbeme tu folio y te digo cómo va. Son 8 caracteres con "
                    "números y letras de la A a la F, por ejemplo B326E069."
                ),
                acciones=[{"tipo": "abrir_rastreo", "etiqueta": "Abrir Rastrear"}],
            )
        envio = repositorio.envio_por_folio(folio)
        if envio is None:
            return RespuestaAsistente(
                intencion="rastreo_folio",
                folio=folio,
                respuesta=(
                    f"No encontré el folio {folio} en el sistema. Revisa que esté "
                    "bien escrito; aparece en la tarjeta negra del resultado."
                ),
            )
        r = _resumen_envio(envio)
        partes = [f"El envío {folio}"]
        if r["arreglo"]:
            partes.append(f" ({r['arreglo']})")
        fecha = _fecha(envio.get("creado"))
        partes.append(f" está registrado{f' desde el {fecha}' if fecha else ''}.")
        nivel = nombre_nivel(r["nivel"])
        vehiculo = f" en {r['vehiculo']}" if r["vehiculo"] else ""
        partes.append(f" Viaja como {nivel}{vehiculo}")
        if r["minutos"] is not None:
            partes.append(f", con un tiempo estimado de {r['minutos']} min")
        if r["distancia_km"] is not None:
            partes.append(f" para {float(r['distancia_km']):.1f} km")
        partes.append(".")
        if r["destino"]:
            partes.append(f" Destino: {r['destino']}.")
        return RespuestaAsistente(
            intencion="rastreo_folio",
            folio=folio,
            envio=r,
            respuesta="".join(partes),
            fuentes=[{"documento": "envio", "titulo": f"Registro del folio {folio}"}],
            acciones=[{"tipo": "ver_folio", "etiqueta": "Ver seguimiento", "folio": folio}],
            sugerencias=["¿Por qué salió ese nivel?"],
        )

    def _pregunta_nivel(self, texto, folio, repositorio):
        envio = repositorio.envio_por_folio(folio) if folio else None
        if envio is None:
            fragmento = self._mejor_fragmento(
                texto, documentos=("niveles_de_cuidado", "reglas_de_traslado", "como_funciona_recomendador")
            )
            explicacion = fragmento.texto if fragmento else (
                "El nivel de cuidado puede ser estándar, frágil o especial y lo decide el recomendador."
            )
            pedido = (
                f" No encontré el folio {folio}." if folio else
                " Si me das tu folio, te explico qué pasó con tu envío en particular."
            )
            return RespuestaAsistente(
                intencion="pregunta_nivel",
                folio=folio,
                respuesta=explicacion + pedido,
                fuentes=[_fuente(fragmento)] if fragmento else [],
            )

        nivel = nombre_nivel(envio["nivel"])
        preferido = nombre_nivel(envio["preferido_por_modelo"])
        if envio.get("corregido_por_reglas"):
            razon = (envio.get("descartados") or [{}])[0].get("razon", "una regla del negocio")
            explicacion = (
                f"Tu envío {folio} quedó como {nivel}. El modelo sugería {preferido}, "
                f"pero una regla de traslado lo impidió: {razon}. Por eso el "
                f"recomendador lo corrigió a {nivel}."
            )
        else:
            explicacion = (
                f"Tu envío {folio} quedó como {nivel}: el modelo lo eligió con "
                f"{envio.get('confianza', 0):.0%} de confianza y ninguna regla de "
                "traslado lo cambió."
            )
        plan = envio.get("plan") or {}
        if plan.get("vehiculo"):
            extra = plan.get("costo_extra_mxn", 0)
            explicacion += (
                f" Por eso viaja en {plan['vehiculo']} con {plan.get('empaque', 'su empaque')}"
                f"{f' y un costo extra de {_pesos(extra)}' if extra else ''}."
            )
        return RespuestaAsistente(
            intencion="pregunta_nivel",
            folio=folio,
            envio=_resumen_envio(envio),
            respuesta=explicacion,
            fuentes=[{"documento": "envio", "titulo": f"Decisión guardada del folio {folio}"}],
            acciones=[{"tipo": "ver_folio", "etiqueta": "Ver seguimiento", "folio": folio}],
        )

    def _recomendar_cuidado(self, texto, folio, repositorio):
        filtros = extraer_filtros(texto)
        arreglos = []
        if filtros["flores"] or filtros["tipos"]:
            arreglos = repositorio.buscar_arreglos(
                flores=filtros["flores"], tipos=filtros["tipos"], limite=3
            )
        respuesta = (
            "El nivel de cuidado no lo decido yo: lo calcula el recomendador de la "
            "florería (modelo + reglas) con los datos de tu arreglo y la dirección "
            "de entrega. Ábrelo con Programar envío o Diseña tu arreglo y lo "
            "sabrás al momento, con tu folio."
        )
        fuentes = []
        regla = self._mejor_fragmento(texto, documentos=("reglas_de_traslado",), minimo=0.45)
        if regla:
            respuesta += f" Como referencia, una de nuestras reglas dice: «{regla.texto}»"
            fuentes.append(_fuente(regla))
        acciones = [
            {"tipo": "programar_envio", "etiqueta": f"Programar {a['nombre']}", "arreglo_id": a["id"]}
            for a in arreglos
        ]
        acciones.append({"tipo": "disenar_arreglo", "etiqueta": "Diseñar mi arreglo"})
        return RespuestaAsistente(
            intencion="recomendar_cuidado",
            respuesta=respuesta,
            arreglos=arreglos,
            fuentes=fuentes,
            acciones=acciones,
        )

    def _buscar_producto(self, texto, folio, repositorio):
        filtros = extraer_filtros(texto)
        arreglos = repositorio.buscar_arreglos(
            flores=filtros["flores"],
            tipos=filtros["tipos"],
            precio_max=filtros["precio_max"],
            orden=filtros["orden"],
            limite=4,
        )
        descripcion = _describir_filtros(filtros)
        if arreglos:
            lista = ", ".join(f"{a['nombre']} ({_pesos(a['precio_mxn'])})" for a in arreglos)
            respuesta = f"Encontré {len(arreglos)} {'arreglo' if len(arreglos) == 1 else 'arreglos'}{descripcion}: {lista}."
        else:
            arreglos = repositorio.arreglos_destacados(limite=4)
            respuesta = (
                f"No tengo arreglos{descripcion} en el catálogo. Te muestro algunos "
                "de nuestra colección:"
            )
        return RespuestaAsistente(
            intencion="buscar_producto",
            respuesta=respuesta,
            arreglos=arreglos,
            fuentes=[{"documento": "catalogo", "titulo": "Catálogo de arreglos"}],
        )

    def _informacion(self, texto, folio, repositorio):
        fragmentos = self.buscador.buscar(texto, k=2)
        utiles = [f for f in fragmentos if f.similitud >= UMBRAL_CORPUS]
        if not utiles:
            return RespuestaAsistente(
                intencion="informacion",
                respuesta=(
                    "No tengo ese dato en la información de la florería, y prefiero "
                    "no inventarlo. Puedo ayudarte con horarios, zonas, costos, "
                    "cuidados de las flores, garantía o con el rastreo de tu folio."
                ),
                sugerencias=SUGERENCIAS_INICIO[1:],
            )
        usados = [utiles[0]]
        # Un segundo fragmento solo si es casi tan relevante como el primero.
        if len(utiles) > 1 and utiles[1].similitud >= utiles[0].similitud * 0.85:
            usados.append(utiles[1])
        return RespuestaAsistente(
            intencion="informacion",
            respuesta=" ".join(f.texto for f in usados),
            fuentes=[_fuente(f) for f in usados],
        )

    def _fuera_dominio(self, texto, folio, repositorio):
        return RespuestaAsistente(
            intencion="fuera_dominio",
            respuesta=(
                "Eso se sale de lo que sé. Soy el asistente de la florería: te ayudo "
                "con tus envíos, el catálogo de arreglos y las dudas de entrega."
            ),
            sugerencias=SUGERENCIAS_INICIO,
        )

    def _no_entendido(self, texto, folio, repositorio):
        return RespuestaAsistente(
            intencion="no_entendido",
            respuesta=(
                "No estoy seguro de haberte entendido. ¿Quieres rastrear un folio, "
                "ver arreglos o preguntar por horarios, costos o cuidados?"
            ),
            sugerencias=SUGERENCIAS_INICIO,
        )

    def _mejor_fragmento(self, texto, documentos=None, minimo=UMBRAL_CORPUS):
        fragmentos = self.buscador.buscar(texto, k=1, documentos=documentos)
        if fragmentos and fragmentos[0].similitud >= minimo:
            return fragmentos[0]
        return None

    MANEJADORES = {
        "saludo": _saludo,
        "agradecimiento": _agradecimiento,
        "rastreo_folio": _rastreo_folio,
        "pregunta_nivel": _pregunta_nivel,
        "recomendar_cuidado": _recomendar_cuidado,
        "buscar_producto": _buscar_producto,
        "informacion": _informacion,
        "fuera_dominio": _fuera_dominio,
        "no_entendido": _no_entendido,
    }


def _fuente(fragmento):
    return {"documento": fragmento.documento, "titulo": fragmento.titulo}


def _describir_filtros(filtros):
    partes = []
    if filtros["tipos"]:
        partes.append(" de tipo " + " o ".join(NOMBRE_TIPO[t] for t in filtros["tipos"]))
    if filtros["flores"]:
        partes.append(" con " + " o ".join(NOMBRE_FLOR[f] for f in filtros["flores"]))
    if filtros["precio_max"]:
        partes.append(f" de hasta {_pesos(filtros['precio_max'])}")
    if filtros["orden"] == "barato":
        partes.append(", del más económico al más caro")
    elif filtros["orden"] == "caro":
        partes.append(", de los más especiales")
    return "".join(partes)


@lru_cache(maxsize=1)
def obtener_asistente() -> Asistente:
    """Carga los dos .joblib una sola vez por proceso."""
    return Asistente(InterpreteSklearn(), BuscadorCorpus())
