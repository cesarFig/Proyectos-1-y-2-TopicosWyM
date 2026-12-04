"""Pruebas de las medidas automáticas y del traslado desde la dirección.

Nunca se llama a internet: los servicios externos se simulan con mock.
"""
import json
from datetime import datetime
from unittest import mock

from django.test import TestCase
from django.urls import reverse

from .estimador import estimar_medidas
from .models import Arreglo, Envio
from .ubicacion import (
    DireccionNoEncontrada,
    ServicioNoDisponible,
    clima_desde_codigo,
    clima_en,
    distancia_linea_recta_km,
    hora_de_entrega,
    zona_por_distancia,
)

COMPOSICION = {
    "tipo_arreglo": "ramo",
    "flor_principal": "girasol",
    "flor_secundaria": "hortensia",
    "num_tallos": 8,
    "florero_vidrio": 0,
    "incluye_agua": 0,
}

TRASLADO_FALSO = {
    "direccion": "Av. Siempre Viva 742, Ciudad de México",
    "direccion_encontrada": "Avenida Siempre Viva 742, Ciudad de México, México",
    "destino": {"lat": 19.30, "lon": -99.10},
    "origen": {"lat": 19.4326, "lon": -99.1332,
               "descripcion": "Florería", "fuente": "florería (configurada en el servidor)"},
    "distancia_km": 15.0,
    "metodo_distancia": "ruta en auto (OSRM)",
    "zona_destino": "periferia",
    "hora_entrega": 13,
    "fecha_entrega": "2026-11-27",
    "clima": "soleado",
    "temperatura_c": 32.0,
    "codigo_clima": 0,
}


class EstimadorTests(TestCase):
    def test_devuelve_las_cuatro_medidas(self):
        medidas = estimar_medidas(COMPOSICION)
        self.assertEqual(set(medidas), {"altura_cm", "ancho_cm", "peso_kg", "valor_mxn"})
        self.assertTrue(35 <= medidas["altura_cm"] <= 95)

    def test_mas_tallos_pesa_y_cuesta_mas(self):
        pocos = estimar_medidas({**COMPOSICION, "num_tallos": 6})
        muchos = estimar_medidas({**COMPOSICION, "num_tallos": 36})
        self.assertGreater(muchos["peso_kg"], pocos["peso_kg"])
        self.assertGreater(muchos["valor_mxn"], pocos["valor_mxn"])
        self.assertGreater(muchos["ancho_cm"], pocos["ancho_cm"])

    def test_vidrio_y_agua_suman_peso(self):
        sin = estimar_medidas(COMPOSICION)
        con = estimar_medidas({**COMPOSICION, "florero_vidrio": 1, "incluye_agua": 1})
        # 1.3 kg de vidrio + 0.6 kg de agua + 8 cm más de altura (0.08 kg).
        self.assertAlmostEqual(con["peso_kg"] - sin["peso_kg"], 1.98, delta=0.05)
        self.assertGreater(con["valor_mxn"], sin["valor_mxn"])

    def test_la_flor_cambia_la_altura(self):
        lilium = estimar_medidas({**COMPOSICION, "flor_principal": "lilium"})
        tulipan = estimar_medidas({**COMPOSICION, "flor_principal": "tulipan"})
        self.assertGreater(lilium["altura_cm"], tulipan["altura_cm"])


class UbicacionTests(TestCase):
    def test_zona_por_distancia(self):
        self.assertEqual(zona_por_distancia(3), "centro")
        self.assertEqual(zona_por_distancia(15), "periferia")
        self.assertEqual(zona_por_distancia(40), "rural")
        self.assertEqual(zona_por_distancia(12, "village"), "rural")

    def test_clima_desde_codigo(self):
        self.assertEqual(clima_desde_codigo(0), "soleado")
        self.assertEqual(clima_desde_codigo(3), "nublado")
        self.assertEqual(clima_desde_codigo(63), "lluvia")
        self.assertEqual(clima_desde_codigo(95), "lluvia")

    def test_hora_de_entrega_dentro_del_horario(self):
        self.assertEqual(hora_de_entrega(datetime(2026, 11, 27, 5, 10)), 7)
        self.assertEqual(hora_de_entrega(datetime(2026, 11, 27, 13, 40)), 14)
        self.assertEqual(hora_de_entrega(datetime(2026, 11, 27, 23, 0)), 21)

    def test_linea_recta(self):
        # Zócalo → Bellas Artes: poco menos de 1 km en línea recta.
        km = distancia_linea_recta_km({"lat": 19.4326, "lon": -99.1332},
                                      {"lat": 19.4355, "lon": -99.1413})
        self.assertAlmostEqual(km, 0.91, delta=0.05)

    def test_clima_toma_la_hora_de_entrega(self):
        pronostico = {
            "utc_offset_seconds": -21600,
            "hourly": {
                "time": [f"2026-11-27T{h:02d}:00" for h in range(24)],
                "temperature_2m": [10 + h for h in range(24)],
                "weather_code": [61 if h == 13 else 0 for h in range(24)],
            },
        }
        with mock.patch("traslados.ubicacion._get_json", return_value=pronostico):
            clima = clima_en({"lat": 18.9, "lon": -98.9}, datetime(2026, 11, 27, 12, 45))
        self.assertEqual(clima["hora"], 13)
        self.assertEqual(clima["temperatura_c"], 23.0)
        self.assertEqual(clima["clima"], "lluvia")


class ApiAutomaticaTests(TestCase):
    fixtures = ["arreglos"]

    def post(self, nombre, datos):
        return self.client.post(
            reverse(nombre), data=json.dumps(datos), content_type="application/json"
        )

    def test_estimar(self):
        respuesta = self.client.get(reverse("estimar"), COMPOSICION)
        self.assertEqual(respuesta.status_code, 200)
        cuerpo = respuesta.json()
        self.assertEqual(cuerpo["peso_kg"], estimar_medidas(COMPOSICION)["peso_kg"])
        self.assertTrue(cuerpo["ancho_aproximado"])

    def test_estimar_errores(self):
        self.assertEqual(
            self.client.get(reverse("estimar"), {"tipo_arreglo": "ramo"}).status_code, 400
        )
        malo = {**COMPOSICION, "flor_principal": "cactus"}
        self.assertEqual(self.client.get(reverse("estimar"), malo).status_code, 400)
        cero = {**COMPOSICION, "num_tallos": 0}
        self.assertEqual(self.client.get(reverse("estimar"), cero).status_code, 400)

    @mock.patch("traslados.views.calcular_traslado", return_value=TRASLADO_FALSO)
    def test_traslado_con_origen_del_dispositivo(self, calcular):
        respuesta = self.post("traslado", {
            "direccion": TRASLADO_FALSO["direccion"],
            "origen": {"lat": 19.5, "lon": -99.2},
        })
        self.assertEqual(respuesta.status_code, 200)
        self.assertEqual(respuesta.json()["distancia_km"], 15.0)
        calcular.assert_called_once_with(TRASLADO_FALSO["direccion"], {"lat": 19.5, "lon": -99.2})

    def test_traslado_errores(self):
        self.assertEqual(self.post("traslado", {"direccion": "x"}).status_code, 400)
        with mock.patch("traslados.views.calcular_traslado",
                        side_effect=DireccionNoEncontrada("no encontré la dirección: zzz")):
            respuesta = self.post("traslado", {"direccion": "zzzzzz"})
            self.assertEqual(respuesta.status_code, 400)
            self.assertIn("no encontré", respuesta.json()["error"])
        with mock.patch("traslados.views.calcular_traslado",
                        side_effect=ServicioNoDisponible("caído")):
            self.assertEqual(self.post("traslado", {"direccion": "Calle 1, Centro"}).status_code, 503)
        respuesta = self.post("traslado", {"direccion": "Calle 1, Centro", "origen": {"lat": "x"}})
        self.assertEqual(respuesta.status_code, 400)

    @mock.patch("traslados.views.calcular_traslado", return_value=TRASLADO_FALSO)
    def test_recomendar_solo_con_composicion_y_direccion(self, _):
        respuesta = self.post(
            "recomendar", {**COMPOSICION, "direccion": TRASLADO_FALSO["direccion"]}
        )
        self.assertEqual(respuesta.status_code, 201)
        cuerpo = respuesta.json()
        self.assertEqual(
            cuerpo["medidas_estimadas"], ["altura_cm", "ancho_cm", "peso_kg", "valor_mxn"]
        )
        self.assertEqual(cuerpo["entradas"]["distancia_km"], 15.0)
        self.assertEqual(cuerpo["entradas"]["hora_entrega"], 13.0)
        self.assertEqual(cuerpo["traslado"]["clima"], "soleado")
        # Hortensia + 32 °C + 15 km: las reglas exigen frágil.
        self.assertEqual(cuerpo["nivel"], "fragil")
        envio = Envio.objects.get(folio=cuerpo["folio"])
        self.assertEqual(envio.direccion, TRASLADO_FALSO["direccion"])
        self.assertEqual(envio.traslado["distancia_km"], 15.0)
        consulta = self.client.get(reverse("consultar_envio", args=[cuerpo["folio"]])).json()
        self.assertEqual(
            consulta["traslado"]["direccion_encontrada"], TRASLADO_FALSO["direccion_encontrada"]
        )

    @mock.patch("traslados.views.calcular_traslado", return_value=TRASLADO_FALSO)
    def test_recomendar_catalogo_conserva_sus_medidas(self, _):
        arreglo = Arreglo.objects.get(nombre="Ramo Girasol y Hortensia")
        respuesta = self.post(
            "recomendar", {"arreglo_id": arreglo.id, "direccion": "Calle 1, Centro"}
        )
        self.assertEqual(respuesta.status_code, 201)
        cuerpo = respuesta.json()
        self.assertEqual(cuerpo["medidas_estimadas"], [])
        self.assertEqual(cuerpo["entradas"]["peso_kg"], arreglo.peso_kg)

    def test_recomendar_sin_direccion_ni_traslado(self):
        respuesta = self.post("recomendar", COMPOSICION)
        self.assertEqual(respuesta.status_code, 400)
        self.assertEqual(
            respuesta.json()["campos"],
            ["distancia_km", "temperatura_c", "hora_entrega", "zona_destino", "clima"],
        )
