"""Datos del traslado que ya no captura el usuario: con la dirección del
cliente se obtienen distancia, zona, clima, temperatura y hora de entrega.

Servicios gratuitos y sin clave:
  - Nominatim (OpenStreetMap): dirección → coordenadas
  - OSRM: distancia por carretera (si falla, línea recta × 1.3)
  - Open-Meteo: pronóstico por hora del mismo día de entrega
  - ip-api.com / ipwho.is: ubicación actual aproximada si no llega GPS

`calcular_traslado()` es la fachada que usa la vista; las demás funciones son
adaptadores de cada servicio. Solo se usa urllib (biblioteca estándar).
"""
import json
import math
import time
from datetime import datetime, timedelta, timezone
from functools import lru_cache
from urllib.error import URLError
from urllib.parse import urlencode
from urllib.request import Request, urlopen

from django.conf import settings

AGENTE = "floreria-traslados/1.0 (proyecto escolar Django)"
TIEMPO_LIMITE_S = 4
HORA_MIN, HORA_MAX = 7, 21

# Lugares que OpenStreetMap marca como poblado pequeño → zona rural.
TIPOS_RURALES = {"village", "hamlet", "isolated_dwelling", "farm", "allotments"}


class DireccionNoEncontrada(Exception):
    """La dirección no existe o es demasiado vaga."""


class ServicioNoDisponible(Exception):
    """Un servicio externo no respondió (sin red, caído o lento)."""


def _get_json(url, parametros):
    peticion = Request(f"{url}?{urlencode(parametros)}", headers={"User-Agent": AGENTE})
    try:
        with urlopen(peticion, timeout=TIEMPO_LIMITE_S) as respuesta:
            return json.loads(respuesta.read().decode("utf-8"))
    except (URLError, TimeoutError, OSError, ValueError) as error:
        raise ServicioNoDisponible(f"{url}: {error}") from error


def origen_floreria():
    """Último respaldo: ubicación fija de settings.FLORERIA_UBICACION."""
    ubicacion = settings.FLORERIA_UBICACION
    return {
        "lat": float(ubicacion["lat"]),
        "lon": float(ubicacion["lon"]),
        "descripcion": ubicacion["nombre"],
        "fuente": "ubicación fija de respaldo (settings)",
    }


@lru_cache(maxsize=4)
def _ubicacion_por_ip(bloque):
    """Ubicación aproximada de esta conexión a internet (ciudad).

    `bloque` cambia cada 10 minutos: así se reconsulta seguido (tiempo real)
    sin pedir el servicio en cada envío. Las excepciones no se cachean.
    """
    try:
        datos = _get_json("http://ip-api.com/json/", {"fields": "status,lat,lon,city,regionName"})
        if datos.get("status") == "success":
            return float(datos["lat"]), float(datos["lon"]), datos.get("city") or datos.get("regionName", "")
    except ServicioNoDisponible:
        pass
    datos = _get_json("https://ipwho.is/", {"fields": "success,latitude,longitude,city,region"})
    if not datos.get("success"):
        raise ServicioNoDisponible("no se pudo ubicar la conexión por IP")
    return float(datos["latitude"]), float(datos["longitude"]), datos.get("city") or datos.get("region", "")


def origen_tiempo_real():
    """Origen cuando el dispositivo no manda GPS: la ubicación actual de la
    conexión (por IP, aproximada a la ciudad). Si tampoco hay internet para
    eso, se usa la ubicación fija de respaldo."""
    try:
        lat, lon, ciudad = _ubicacion_por_ip(int(time.time() // 600))
    except ServicioNoDisponible:
        return origen_floreria()
    return {
        "lat": lat,
        "lon": lon,
        "descripcion": f"ubicación actual aproximada ({ciudad})" if ciudad else "ubicación actual aproximada",
        "fuente": "ubicación en tiempo real por IP (sin GPS)",
    }


@lru_cache(maxsize=256)
def geocodificar(direccion):
    """Dirección → {lat, lon, direccion, tipo_lugar}. Se cachea por texto."""
    datos = _get_json(
        "https://nominatim.openstreetmap.org/search",
        {
            "q": direccion,
            "format": "jsonv2",
            "limit": 1,
            "addressdetails": 1,
            "countrycodes": settings.FLORERIA_PAIS,
        },
    )
    if not datos:
        raise DireccionNoEncontrada(f"no encontré la dirección: {direccion}")
    lugar = datos[0]
    return {
        "lat": float(lugar["lat"]),
        "lon": float(lugar["lon"]),
        "direccion": lugar.get("display_name", direccion),
        "tipo_lugar": lugar.get("addresstype") or lugar.get("type", ""),
    }


def distancia_linea_recta_km(origen, destino):
    """Haversine: distancia sobre la superficie de la Tierra."""
    radio = 6371.0
    lat1, lat2 = math.radians(origen["lat"]), math.radians(destino["lat"])
    dlat = lat2 - lat1
    dlon = math.radians(destino["lon"] - origen["lon"])
    a = math.sin(dlat / 2) ** 2 + math.cos(lat1) * math.cos(lat2) * math.sin(dlon / 2) ** 2
    return 2 * radio * math.asin(math.sqrt(a))


@lru_cache(maxsize=256)
def _ruta_km(olat, olon, dlat, dlon):
    datos = _get_json(
        f"https://router.project-osrm.org/route/v1/driving/{olon},{olat};{dlon},{dlat}",
        {"overview": "false"},
    )
    if datos.get("code") != "Ok" or not datos.get("routes"):
        raise ServicioNoDisponible("OSRM no encontró una ruta")
    return round(datos["routes"][0]["distance"] / 1000, 2)


def distancia_km(origen, destino):
    """Distancia por carretera con OSRM; si falla, línea recta × 1.3."""
    try:
        # Coordenadas redondeadas a ~100 m para aprovechar la caché.
        return _ruta_km(
            round(origen["lat"], 3), round(origen["lon"], 3),
            round(destino["lat"], 3), round(destino["lon"], 3),
        ), "ruta en auto (OSRM)"
    except ServicioNoDisponible:
        aproximada = distancia_linea_recta_km(origen, destino) * 1.3
        return round(aproximada, 2), "línea recta × 1.3 (sin servicio de rutas)"


def hora_de_entrega(ahora):
    """El envío sale el mismo día: la hora local actual dentro del horario 7–21."""
    hora = ahora.hour + (1 if ahora.minute >= 30 else 0)
    return max(HORA_MIN, min(HORA_MAX, hora))


def clima_desde_codigo(codigo):
    """Código WMO de Open-Meteo → soleado / nublado / lluvia."""
    if codigo in (0, 1):
        return "soleado"
    if codigo in (2, 3, 45, 48):
        return "nublado"
    if 71 <= codigo <= 77 or codigo in (85, 86):
        return "nublado"  # nieve: no existe en el modelo; se trata como nublado
    return "lluvia"  # llovizna, lluvia, chubascos y tormentas


@lru_cache(maxsize=256)
def _pronostico_del_dia(lat, lon, fecha_utc):
    """Pronóstico por hora (en hora local del destino).

    `fecha_utc` solo sirve como llave de caché: un pronóstico por lugar y día.
    """
    return _get_json(
        "https://api.open-meteo.com/v1/forecast",
        {
            "latitude": lat,
            "longitude": lon,
            "hourly": "temperature_2m,weather_code",
            "timezone": "auto",
            "forecast_days": 2,
        },
    )


def clima_en(destino, ahora=None):
    """Hora de entrega de hoy y el clima/temperatura del destino a esa hora.

    ahora: hora local del destino (solo para pruebas). Si no viene, se calcula
    con la diferencia horaria que reporta Open-Meteo para ese lugar.
    """
    utc = datetime.now(timezone.utc)
    datos = _pronostico_del_dia(
        round(destino["lat"], 2), round(destino["lon"], 2), utc.date().isoformat()
    )
    if ahora is None:
        desfase = timedelta(seconds=int(datos.get("utc_offset_seconds", 0)))
        ahora = (utc + desfase).replace(tzinfo=None)
    hora = hora_de_entrega(ahora)

    horas = datos.get("hourly", {})
    tiempos = horas.get("time", [])
    buscada = f"{ahora.date().isoformat()}T{hora:02d}:00"
    if buscada not in tiempos:
        raise ServicioNoDisponible("el pronóstico no trae la hora de entrega")
    indice = tiempos.index(buscada)
    codigo = int(horas["weather_code"][indice])
    return {
        "hora": hora,
        "fecha": ahora.date().isoformat(),
        "clima": clima_desde_codigo(codigo),
        "temperatura_c": round(float(horas["temperature_2m"][indice]), 1),
        "codigo_clima": codigo,
    }


def zona_por_distancia(distancia, tipo_lugar=""):
    """centro ≤ 8 km, periferia ≤ 25 km; rural si está más lejos o es un poblado."""
    if distancia > 25 or tipo_lugar in TIPOS_RURALES:
        return "rural"
    if distancia <= 8:
        return "centro"
    return "periferia"


def calcular_traslado(direccion, origen=None, ahora=None):
    """Fachada: dirección (+ origen opcional) → los 5 campos del traslado.

    origen: {"lat", "lon"} del GPS del dispositivo en este momento. Si no
    viene, se usa la ubicación actual aproximada por IP (origen_tiempo_real).
    """
    if origen is None:
        origen = origen_tiempo_real()
    else:
        origen = {
            "lat": float(origen["lat"]),
            "lon": float(origen["lon"]),
            "descripcion": "tu ubicación en tiempo real",
            "fuente": "GPS del dispositivo",
        }

    destino = geocodificar(direccion.strip())
    distancia, metodo = distancia_km(origen, destino)
    clima = clima_en(destino, ahora)
    hora = clima["hora"]
    zona = zona_por_distancia(distancia, destino["tipo_lugar"])

    return {
        "direccion": direccion.strip(),
        "direccion_encontrada": destino["direccion"],
        "destino": {"lat": destino["lat"], "lon": destino["lon"]},
        "origen": origen,
        "distancia_km": distancia,
        "metodo_distancia": metodo,
        "zona_destino": zona,
        "hora_entrega": hora,
        "fecha_entrega": clima["fecha"],
        "clima": clima["clima"],
        "temperatura_c": clima["temperatura_c"],
        "codigo_clima": clima["codigo_clima"],
    }
