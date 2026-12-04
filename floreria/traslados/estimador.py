"""Calcula altura, ancho (aproximado), peso y valor de un arreglo a partir de
su composición: tipo, flores, número de tallos, florero y agua.

Las fórmulas siguen la misma lógica con la que se generó el dataset
(dataset-floristeria/generar_dataset.py), pero sin azar: así lo que llega al
modelo cae dentro de lo que aprendió.
"""

# Largo típico del tallo ya cortado (cm) y peso de cada tallo (kg).
FLORES = {
    "rosa": {"tallo_cm": 55, "peso_tallo_kg": 0.045, "precio_tallo": 45},
    "orquidea": {"tallo_cm": 50, "peso_tallo_kg": 0.060, "precio_tallo": 160},
    "tulipan": {"tallo_cm": 40, "peso_tallo_kg": 0.035, "precio_tallo": 70},
    "girasol": {"tallo_cm": 60, "peso_tallo_kg": 0.080, "precio_tallo": 35},
    "lilium": {"tallo_cm": 65, "peso_tallo_kg": 0.060, "precio_tallo": 60},
    "suculenta": {"tallo_cm": 15, "peso_tallo_kg": 0.250, "precio_tallo": 50},
}

# Costo de la flor secundaria (relleno) por arreglo.
PRECIO_SECUNDARIA = {
    "ninguna": 0, "nube": 40, "eucalipto": 50, "helecho": 35, "clavel": 60,
    "alstroemeria": 70, "lisianthus": 90, "hortensia": 120, "orquidea": 200,
}

# Cómo cambia la forma según el tipo de arreglo.
#   altura: proporción del tallo que queda a la vista (+ base fija en cm)
#   ancho: ancho / altura
#   peso_base: base, espuma, maceta o estructura (kg)
TIPOS = {
    "ramo": {"altura": 1.00, "base_cm": 0, "ancho": 0.55, "peso_base": 0.30},
    "caja": {"altura": 0.55, "base_cm": 8, "ancho": 1.00, "peso_base": 0.60},
    "centro_mesa": {"altura": 0.70, "base_cm": 5, "ancho": 1.20, "peso_base": 0.50},
    "maceta": {"altura": 0.90, "base_cm": 15, "ancho": 0.70, "peso_base": 2.00},
    "corona": {"altura": 1.00, "base_cm": 45, "ancho": 0.85, "peso_base": 2.70},
}

# Rangos razonables por tipo (los mismos del dataset).
ALTURA_MIN_MAX = {
    "ramo": (35, 95),
    "caja": (18, 45),
    "centro_mesa": (20, 65),
    "maceta": (15, 80),
    "corona": (60, 130),
}


def _limitar(valor, minimo, maximo):
    return max(minimo, min(maximo, valor))


def estimar_medidas(composicion):
    """composicion: tipo_arreglo, flor_principal, flor_secundaria, num_tallos,
    florero_vidrio (0/1), incluye_agua (0/1).

    Devuelve altura_cm, ancho_cm (aproximado), peso_kg y valor_mxn.
    """
    tipo = TIPOS[composicion["tipo_arreglo"]]
    flor = FLORES[composicion["flor_principal"]]
    tallos = max(1, int(composicion["num_tallos"]))
    vidrio = int(composicion["florero_vidrio"])
    agua = int(composicion["incluye_agua"])

    # Altura: tallo visible + base; un ramo más lleno sube un poco.
    altura = flor["tallo_cm"] * tipo["altura"] + tipo["base_cm"]
    altura += min(tallos, 60) * 0.15
    if vidrio:
        altura += 8  # el florero levanta el arreglo
    altura = _limitar(altura, *ALTURA_MIN_MAX[composicion["tipo_arreglo"]])

    # Ancho aproximado: proporción por tipo; más tallos, más volumen.
    ancho = altura * tipo["ancho"] * (1 + min(tallos, 60) / 120)

    # Peso: tallos + base + vidrio + agua + un poco por tamaño.
    peso = (
        tipo["peso_base"]
        + tallos * flor["peso_tallo_kg"]
        + vidrio * 1.3
        + agua * 0.6
        + altura * 0.01
    )

    # Valor: tallos de la flor principal + secundaria + mano de obra + florero.
    valor = (
        flor["precio_tallo"] * tallos * 0.6
        + PRECIO_SECUNDARIA.get(composicion["flor_secundaria"], 0)
        + 150
        + vidrio * 250
    )
    valor = _limitar(round(valor / 10) * 10, 150, 6000)

    return {
        "altura_cm": round(altura, 1),
        "ancho_cm": round(ancho, 1),
        "peso_kg": round(peso, 2),
        "valor_mxn": float(valor),
    }
