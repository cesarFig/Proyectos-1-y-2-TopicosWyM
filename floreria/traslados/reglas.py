# Límites que ningún modelo puede saltarse. El modelo aprende de ejemplos y
# a veces se equivoca; estas reglas vienen del negocio (lo que la florería ya
# sabe que maltrata un arreglo) y no se negocian.
#
# Tres niveles, de menos a más cuidado:
#   estandar  → moto con caja
#   fragil    → camioneta con clima compartida
#   especial  → camioneta dedicada con anclajes y entrega en mano
LIMITES = {
    "estandar": {"altura_cm": 80, "peso_kg": 5, "distancia_km": 25, "valor_mxn": 2500},
    "fragil": {"altura_cm": 110, "peso_kg": 10, "distancia_km": 60, "valor_mxn": 5000},
    "especial": {"altura_cm": 250, "peso_kg": 60, "distancia_km": 300, "valor_mxn": 100000},
}

# El nivel más seguro: se usa si ningún nivel pasa las reglas.
NIVEL_MAS_SEGURO = "especial"

FLORES_DELICADAS = {"orquidea", "tulipan", "lilium", "lisianthus", "hortensia"}

# Un jarrón de vidrio más alto que esto se vuelca en una camioneta compartida.
ALTURA_MAX_VIDRIO_FRAGIL = 85


def tiene_flor_delicada(arreglo):
    """True si la flor principal o la secundaria se marchita o maltrata fácil."""
    return (
        arreglo["flor_principal"] in FLORES_DELICADAS
        or arreglo["flor_secundaria"] in FLORES_DELICADAS
    )


def razon_imposible(nivel, arreglo):
    """Devuelve por qué el nivel NO sirve para este arreglo, o None si sí sirve."""
    limite = LIMITES[nivel]
    for campo, maximo in limite.items():
        if arreglo[campo] > maximo:
            return f"{campo} = {arreglo[campo]:g} supera el máximo de {maximo} para {nivel}"
    if nivel == "estandar":
        if arreglo["florero_vidrio"]:
            return "lleva florero de vidrio; en moto se puede romper"
        if (
            tiene_flor_delicada(arreglo)
            and arreglo["temperatura_c"] > 30
            and arreglo["distancia_km"] > 10
        ):
            return (
                "flor delicada con más de 30 °C y más de 10 km; "
                "se deshidrata sin clima"
            )
        if arreglo["incluye_agua"] and arreglo["zona_destino"] == "rural":
            return "lleva agua y va a zona rural; el camino la derrama"
    if nivel == "fragil":
        if arreglo["florero_vidrio"] and arreglo["altura_cm"] > ALTURA_MAX_VIDRIO_FRAGIL:
            return (
                f"jarrón de vidrio de más de {ALTURA_MAX_VIDRIO_FRAGIL} cm; "
                "se vuelca en una camioneta compartida y necesita anclajes"
            )
    return None


def es_posible(nivel, arreglo):
    return razon_imposible(nivel, arreglo) is None
