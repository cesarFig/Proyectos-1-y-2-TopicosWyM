import json

from django.db.models import Q
from django.http import JsonResponse
from django.shortcuts import render
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_GET, require_POST

from .asistente import FOLIO, obtener_asistente
from .cuidados import crear_cuidado
from .estimador import estimar_medidas
from .models import (
    FLORES_PRINCIPALES,
    FLORES_SECUNDARIAS,
    TIPOS_ARREGLO,
    Arreglo,
    ConsultaAsistente,
    Envio,
)
from .recomendador import (
    CAMPOS,
    CAMPOS_NUMERICOS,
    MODELOS,
    modelos_disponibles,
    obtener_recomendador,
)
from .repositorio import RepositorioTienda
from .ubicacion import DireccionNoEncontrada, ServicioNoDisponible, calcular_traslado

MAX_CARACTERES_ASISTENTE = 500

OPCIONES_TEXTO = {
    "tipo_arreglo": [clave for clave, _ in TIPOS_ARREGLO],
    "flor_principal": [clave for clave, _ in FLORES_PRINCIPALES],
    "flor_secundaria": [clave for clave, _ in FLORES_SECUNDARIAS],
    "zona_destino": ["centro", "periferia", "rural"],
    "clima": ["soleado", "nublado", "lluvia"],
}
CAMPOS_BINARIOS = ["florero_vidrio", "incluye_agua"]

# Lo que el usuario elige del arreglo; de aquí se calculan las medidas.
CAMPOS_COMPOSICION = [
    "tipo_arreglo", "flor_principal", "flor_secundaria",
    "num_tallos", "florero_vidrio", "incluye_agua",
]
CAMPOS_MEDIDAS = ["altura_cm", "ancho_cm", "peso_kg", "valor_mxn"]
# Lo que sale de la dirección del cliente.
CAMPOS_TRASLADO = ["distancia_km", "temperatura_c", "hora_entrega", "zona_destino", "clima"]


class ErrorDeEntrada(Exception):
    """Error de validación que se responde como 400 con este dict."""

    def __init__(self, datos, status=400):
        super().__init__(datos.get("error"))
        self.datos = datos
        self.status = status


def responder(datos, status=200):
    """JsonResponse con acentos legibles (ensure_ascii=False)."""
    return JsonResponse(
        datos, status=status, safe=False, json_dumps_params={"ensure_ascii": False}
    )


def leer_json(request):
    try:
        cuerpo = json.loads(request.body)
    except json.JSONDecodeError:
        raise ErrorDeEntrada({"error": "el cuerpo debe ser JSON"})
    if not isinstance(cuerpo, dict):
        raise ErrorDeEntrada({"error": "el cuerpo debe ser un objeto JSON"})
    return cuerpo


def validar_composicion(datos):
    """Revisa y normaliza los 6 campos de composición (en sitio)."""
    faltantes = [c for c in CAMPOS_COMPOSICION if c not in datos]
    if faltantes:
        raise ErrorDeEntrada({"error": "faltan campos", "campos": faltantes})
    try:
        tallos = float(datos["num_tallos"])
    except (TypeError, ValueError):
        raise ErrorDeEntrada({"error": "el campo num_tallos debe ser un número"})
    if tallos < 1 or tallos != int(tallos):
        raise ErrorDeEntrada({"error": "el campo num_tallos debe ser un entero mayor a 0"})
    datos["num_tallos"] = int(tallos)
    for campo in CAMPOS_BINARIOS:
        valor = datos[campo]
        if isinstance(valor, bool):
            valor = int(valor)
        if valor not in (0, 1, "0", "1"):
            raise ErrorDeEntrada({"error": f"el campo {campo} debe ser 0 o 1"})
        datos[campo] = int(valor)
    for campo in ["tipo_arreglo", "flor_principal", "flor_secundaria"]:
        if datos[campo] not in OPCIONES_TEXTO[campo]:
            raise ErrorDeEntrada({
                "error": f"valor inválido en {campo}: {datos[campo]}",
                "opciones": OPCIONES_TEXTO[campo],
            })


def leer_origen(cuerpo):
    """Ubicación actual del dispositivo {lat, lon} o None (usa la florería)."""
    origen = cuerpo.get("origen")
    if origen in (None, "", {}):
        return None
    try:
        lat, lon = float(origen["lat"]), float(origen["lon"])
    except (TypeError, ValueError, KeyError):
        raise ErrorDeEntrada({"error": "origen debe ser {\"lat\": número, \"lon\": número}"})
    if not (-90 <= lat <= 90 and -180 <= lon <= 180):
        raise ErrorDeEntrada({"error": "origen fuera de rango"})
    return {"lat": lat, "lon": lon}


def obtener_traslado(direccion, origen):
    """Llama a la fachada de ubicacion.py y traduce sus errores a 400/503."""
    if not isinstance(direccion, str) or len(direccion.strip()) < 5:
        raise ErrorDeEntrada({"error": "escribe la dirección del cliente (calle, número, colonia, ciudad)"})
    try:
        return calcular_traslado(direccion, origen)
    except DireccionNoEncontrada as error:
        raise ErrorDeEntrada({"error": str(error)})
    except ServicioNoDisponible:
        raise ErrorDeEntrada(
            {"error": "no se pudo consultar el mapa o el clima; revisa la conexión a internet del servidor"},
            status=503,
        )


def formulario_recomendar(request):
    """Página HTML para probar el modelo desde el navegador."""
    return render(
        request,
        "traslados/recomendar.html",
        {
            "modelos": modelos_disponibles(),
            "arreglos": Arreglo.objects.all(),
            "opciones": OPCIONES_TEXTO,
        },
    )


@require_GET
def lista_arreglos(request):
    arreglos = Arreglo.objects.all()
    q = request.GET.get("q", "").strip()
    if q:
        arreglos = arreglos.filter(
            Q(nombre__icontains=q)
            | Q(flor_principal__icontains=q)
            | Q(flor_secundaria__icontains=q)
            | Q(tipo_arreglo__icontains=q)
        )
    return responder({
        "total": arreglos.count(),
        "arreglos": [a.a_dict() for a in arreglos],
    })


@require_GET
def detalle_arreglo(request, arreglo_id):
    arreglo = Arreglo.objects.filter(pk=arreglo_id).first()
    if arreglo is None:
        return responder({"error": f"no existe el arreglo {arreglo_id}"}, status=404)
    return responder(arreglo.a_dict())


@require_GET
def consultar_envio(request, folio):
    envio = Envio.objects.select_related("arreglo").filter(folio=folio.upper()).first()
    if envio is None:
        return responder({"error": f"no existe el envío con folio {folio}"}, status=404)
    return responder(envio.a_dict())


@require_GET
def estimar(request):
    """Altura, ancho aproximado, peso y valor a partir de la composición."""
    datos = {c: request.GET[c] for c in CAMPOS_COMPOSICION if c in request.GET}
    try:
        validar_composicion(datos)
    except ErrorDeEntrada as error:
        return responder(error.datos, status=error.status)
    return responder({**estimar_medidas(datos), "ancho_aproximado": True})


@csrf_exempt
@require_POST
def traslado(request):
    """Dirección (+ origen opcional) → distancia, zona, clima, temperatura y hora."""
    try:
        cuerpo = leer_json(request)
        return responder(obtener_traslado(cuerpo.get("direccion"), leer_origen(cuerpo)))
    except ErrorDeEntrada as error:
        return responder(error.datos, status=error.status)


@csrf_exempt
@require_POST
def recomendar(request):
    try:
        return _recomendar(leer_json(request))
    except ErrorDeEntrada as error:
        return responder(error.datos, status=error.status)


def _recomendar(cuerpo):
    modelo_id = cuerpo.pop("modelo", "arbol") or "arbol"
    if modelo_id not in MODELOS:
        raise ErrorDeEntrada({"error": "modelo desconocido", "modelos": list(MODELOS.keys())})

    # Si viene arreglo_id, los datos del catálogo rellenan lo que falte.
    arreglo = None
    arreglo_id = cuerpo.pop("arreglo_id", None)
    if arreglo_id not in (None, ""):
        if str(arreglo_id).isdigit():
            arreglo = Arreglo.objects.filter(pk=arreglo_id).first()
        if arreglo is None:
            raise ErrorDeEntrada({"error": f"no existe el arreglo {arreglo_id}"})
        cuerpo = {**arreglo.campos_modelo(), **cuerpo}

    # Medidas que no vengan se calculan con la composición.
    estimadas = [c for c in CAMPOS_MEDIDAS if c not in cuerpo]
    if estimadas:
        validar_composicion(cuerpo)
        medidas = estimar_medidas(cuerpo)
        for campo in estimadas:
            cuerpo[campo] = medidas[campo]

    # Datos del traslado que no vengan se calculan con la dirección.
    direccion = cuerpo.pop("direccion", None)
    origen = leer_origen(cuerpo)
    cuerpo.pop("origen", None)
    info_traslado = None
    if direccion is not None and any(c not in cuerpo for c in CAMPOS_TRASLADO):
        info_traslado = obtener_traslado(direccion, origen)
        for campo in CAMPOS_TRASLADO:
            cuerpo.setdefault(campo, info_traslado[campo])

    faltantes = [campo for campo in CAMPOS if campo not in cuerpo]
    if faltantes:
        raise ErrorDeEntrada({"error": "faltan campos", "campos": faltantes})

    try:
        for campo in CAMPOS_NUMERICOS:
            if isinstance(cuerpo[campo], bool):
                cuerpo[campo] = int(cuerpo[campo])
            cuerpo[campo] = float(cuerpo[campo])
    except (TypeError, ValueError):
        raise ErrorDeEntrada({"error": f"el campo {campo} debe ser un número"})

    for campo in CAMPOS_BINARIOS:
        if cuerpo[campo] not in (0, 1):
            raise ErrorDeEntrada({"error": f"el campo {campo} debe ser 0 o 1"})
    if not 7 <= cuerpo["hora_entrega"] <= 21:
        raise ErrorDeEntrada({"error": "el campo hora_entrega debe estar entre 7 y 21"})
    negativos = [c for c in CAMPOS_NUMERICOS if c != "temperatura_c" and cuerpo[c] < 0]
    if negativos:
        raise ErrorDeEntrada({"error": f"el campo {negativos[0]} no puede ser negativo"})
    for campo, validas in OPCIONES_TEXTO.items():
        if cuerpo[campo] not in validas:
            raise ErrorDeEntrada({
                "error": f"valor inválido en {campo}: {cuerpo[campo]}",
                "opciones": validas,
            })

    entradas = {campo: cuerpo[campo] for campo in CAMPOS}

    try:
        recomendador = obtener_recomendador(modelo_id)
        resultado = recomendador.explicar(entradas)
    except FileNotFoundError as error:
        raise ErrorDeEntrada({"error": str(error)}, status=503)

    plan = crear_cuidado(resultado.nivel).planear(entradas)

    envio = Envio.objects.create(
        arreglo=arreglo,
        entradas=entradas,
        direccion=(direccion or "").strip(),
        traslado=info_traslado or {},
        nivel=resultado.nivel,
        preferido_por_modelo=resultado.preferido_por_modelo,
        confianza=resultado.confianza,
        corregido_por_reglas=resultado.corregido_por_reglas,
        motivo=resultado.motivo,
        ranking=resultado.ranking,
        descartados=resultado.descartados,
        plan=plan,
    )

    respuesta = resultado.a_dict()
    respuesta["plan"] = plan
    respuesta["folio"] = envio.folio
    respuesta["arreglo_id"] = arreglo.id if arreglo else None
    respuesta["entradas"] = entradas
    respuesta["medidas_estimadas"] = estimadas
    respuesta["traslado"] = info_traslado
    return responder(respuesta, status=201)


@csrf_exempt
@require_POST
def asistente(request):
    """Chat del comprador: {"mensaje": "...", "folio_contexto": "B326E069"?}.

    La vista es delgada: valida, pide al asistente (que carga su .joblib una
    vez), guarda la consulta en la bitácora y responde JSON. No entrena nada
    ni decide niveles de cuidado.
    """
    try:
        cuerpo = leer_json(request)
    except ErrorDeEntrada as error:
        return responder(error.datos, status=error.status)

    mensaje = cuerpo.get("mensaje", cuerpo.get("texto", ""))
    if not isinstance(mensaje, str) or not mensaje.strip():
        return responder({"error": "escribe un mensaje para el asistente"}, status=400)
    if len(mensaje) > MAX_CARACTERES_ASISTENTE:
        return responder(
            {"error": f"el mensaje no puede pasar de {MAX_CARACTERES_ASISTENTE} caracteres"},
            status=400,
        )

    # Folio de la conversación (para preguntas de seguimiento sin folio).
    folio_contexto = cuerpo.get("folio_contexto")
    if not (isinstance(folio_contexto, str) and FOLIO.fullmatch(folio_contexto.strip())):
        folio_contexto = None
    else:
        folio_contexto = folio_contexto.strip().upper()

    try:
        bot = obtener_asistente()
    except FileNotFoundError as error:
        return responder({"error": str(error)}, status=503)

    resultado = bot.responder(mensaje, RepositorioTienda(), folio_contexto=folio_contexto)

    ConsultaAsistente.objects.create(
        mensaje=mensaje.strip(),
        intencion=resultado.intencion,
        intencion_modelo=resultado.intencion_modelo,
        confianza=resultado.confianza,
        respuesta=resultado.respuesta,
        folio=resultado.folio or "",
    )
    return responder(resultado.a_dict())
