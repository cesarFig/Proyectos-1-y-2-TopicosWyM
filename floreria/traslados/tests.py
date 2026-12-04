import json

from django.test import TestCase
from django.urls import reverse

from .cuidados import CuidadoEspecial, CuidadoEstandar, CuidadoFragil, crear_cuidado
from .models import Arreglo, Envio
from .reglas import es_posible, razon_imposible, tiene_flor_delicada

# Girasol + hortensia a 15 km y 32 °C: el árbol prefiere "estandar", pero la
# regla de flor delicada con calor y distancia lo corrige a "fragil".
CASO_CORRECCION = {
    "distancia_km": 15.0,
    "peso_kg": 1.3,
    "altura_cm": 50.0,
    "ancho_cm": 35.0,
    "num_tallos": 8,
    "florero_vidrio": 0,
    "incluye_agua": 0,
    "temperatura_c": 32.0,
    "valor_mxn": 520,
    "hora_entrega": 13,
    "tipo_arreglo": "ramo",
    "flor_principal": "girasol",
    "flor_secundaria": "hortensia",
    "zona_destino": "periferia",
    "clima": "soleado",
}

ARREGLO_SENCILLO = {
    **CASO_CORRECCION,
    "flor_secundaria": "nube",
    "temperatura_c": 22.0,
    "distancia_km": 5.0,
    "zona_destino": "centro",
}


class ReglasTests(TestCase):
    def test_arreglo_sencillo_admite_estandar(self):
        self.assertTrue(es_posible("estandar", ARREGLO_SENCILLO))
        self.assertTrue(es_posible("fragil", ARREGLO_SENCILLO))

    def test_florero_de_vidrio_no_va_estandar(self):
        arreglo = {**ARREGLO_SENCILLO, "florero_vidrio": 1}
        self.assertFalse(es_posible("estandar", arreglo))
        self.assertTrue(es_posible("fragil", arreglo))

    def test_limites_de_estandar(self):
        for campo, valor in [
            ("altura_cm", 81), ("peso_kg", 5.5), ("distancia_km", 26), ("valor_mxn", 2600),
        ]:
            arreglo = {**ARREGLO_SENCILLO, campo: valor}
            self.assertFalse(es_posible("estandar", arreglo), campo)
            self.assertIn(campo, razon_imposible("estandar", arreglo))

    def test_flor_delicada_con_calor_y_distancia(self):
        self.assertTrue(tiene_flor_delicada(CASO_CORRECCION))
        self.assertFalse(es_posible("estandar", CASO_CORRECCION))
        # Con 10 km o menos ya no aplica la regla.
        self.assertTrue(es_posible("estandar", {**CASO_CORRECCION, "distancia_km": 10}))
        # Ni con 30 °C exactos.
        self.assertTrue(es_posible("estandar", {**CASO_CORRECCION, "temperatura_c": 30}))

    def test_agua_a_zona_rural(self):
        arreglo = {**ARREGLO_SENCILLO, "incluye_agua": 1, "zona_destino": "rural"}
        self.assertFalse(es_posible("estandar", arreglo))
        self.assertTrue(es_posible("fragil", arreglo))

    def test_limites_de_fragil_llevan_a_especial(self):
        for campo, valor in [
            ("altura_cm", 115), ("peso_kg", 11), ("distancia_km", 61), ("valor_mxn", 5100),
        ]:
            arreglo = {**ARREGLO_SENCILLO, campo: valor}
            self.assertFalse(es_posible("fragil", arreglo), campo)
            self.assertTrue(es_posible("especial", arreglo), campo)

    def test_jarron_de_vidrio_alto_no_va_fragil(self):
        jarron = {**ARREGLO_SENCILLO, "florero_vidrio": 1, "altura_cm": 90}
        self.assertFalse(es_posible("fragil", jarron))
        self.assertIn("jarrón", razon_imposible("fragil", jarron))
        self.assertTrue(es_posible("especial", jarron))
        # Con 85 cm todavía puede ir frágil.
        self.assertTrue(es_posible("fragil", {**jarron, "altura_cm": 85}))


class CuidadosTests(TestCase):
    def test_fabrica(self):
        self.assertIsInstance(crear_cuidado("fragil"), CuidadoFragil)
        self.assertIsInstance(crear_cuidado("estandar"), CuidadoEstandar)
        self.assertIsInstance(crear_cuidado("especial"), CuidadoEspecial)

    def test_plan_especial(self):
        plan = crear_cuidado("especial").planear({**ARREGLO_SENCILLO, "distancia_km": 30})
        self.assertEqual(plan["minutos"], 60)
        self.assertEqual(plan["costo_extra_mxn"], 180)
        self.assertEqual(plan["vehiculo"], "camioneta dedicada con clima")

    def test_planes(self):
        fragil = crear_cuidado("fragil").planear({**ARREGLO_SENCILLO, "distancia_km": 25})
        self.assertEqual(fragil["minutos"], 60)
        self.assertEqual(fragil["costo_extra_mxn"], 80)
        estandar = crear_cuidado("estandar").planear({**ARREGLO_SENCILLO, "distancia_km": 35})
        self.assertEqual(estandar["minutos"], 60)
        self.assertEqual(estandar["empaque"], "papel kraft")


class ApiTests(TestCase):
    fixtures = ["arreglos"]

    def post(self, datos):
        return self.client.post(
            reverse("recomendar"),
            data=json.dumps(datos),
            content_type="application/json",
        )

    def test_recomendar_corregido_por_reglas(self):
        respuesta = self.post(CASO_CORRECCION)
        self.assertEqual(respuesta.status_code, 201)
        cuerpo = respuesta.json()
        self.assertEqual(cuerpo["preferido_por_modelo"], "estandar")
        self.assertEqual(cuerpo["nivel"], "fragil")
        self.assertTrue(cuerpo["corregido_por_reglas"])
        self.assertEqual(cuerpo["descartados"][0]["nivel"], "estandar")
        self.assertIn("flor delicada", cuerpo["descartados"][0]["razon"])
        self.assertEqual(cuerpo["plan"]["vehiculo"], "camioneta con clima")
        self.assertEqual([p["paso"] for p in cuerpo["proceso"]], [1, 2, 3, 4, 5, 6])
        self.assertEqual(len(cuerpo["folio"]), 8)
        self.assertTrue(Envio.objects.filter(folio=cuerpo["folio"]).exists())

    def test_recomendar_con_arreglo_id_rellena_campos(self):
        arreglo = Arreglo.objects.get(nombre="Florero de Tulipanes Holandeses")
        respuesta = self.post({
            "arreglo_id": arreglo.id,
            "distancia_km": 4,
            "temperatura_c": 20,
            "hora_entrega": 10,
            "zona_destino": "centro",
            "clima": "nublado",
        })
        self.assertEqual(respuesta.status_code, 201)
        cuerpo = respuesta.json()
        self.assertEqual(cuerpo["arreglo_id"], arreglo.id)
        # Lleva florero de vidrio: nunca puede salir estándar.
        self.assertNotEqual(cuerpo["nivel"], "estandar")
        self.assertEqual(Envio.objects.get(folio=cuerpo["folio"]).arreglo, arreglo)

    def test_jarron_alto_sube_a_especial(self):
        arreglo = Arreglo.objects.get(nombre="Arreglo Alto de Rosas en Jarrón")
        respuesta = self.post({
            "arreglo_id": arreglo.id,
            "distancia_km": 12,
            "temperatura_c": 20,
            "hora_entrega": 13,
            "zona_destino": "periferia",
            "clima": "nublado",
        })
        self.assertEqual(respuesta.status_code, 201)
        cuerpo = respuesta.json()
        # Jarrón de vidrio de 90 cm: ni estándar ni frágil, solo especial.
        self.assertEqual(cuerpo["nivel"], "especial")
        self.assertEqual(cuerpo["plan"]["costo_extra_mxn"], 180)
        self.assertEqual(len(cuerpo["ranking"]), 3)

    def test_consultar_por_folio(self):
        folio = self.post(CASO_CORRECCION).json()["folio"]
        respuesta = self.client.get(reverse("consultar_envio", args=[folio.lower()]))
        self.assertEqual(respuesta.status_code, 200)
        cuerpo = respuesta.json()
        self.assertEqual(cuerpo["folio"], folio)
        self.assertEqual(cuerpo["nivel"], "fragil")
        self.assertTrue(cuerpo["corregido_por_reglas"])

    def test_folio_inexistente(self):
        respuesta = self.client.get(reverse("consultar_envio", args=["ZZZZ0000"]))
        self.assertEqual(respuesta.status_code, 404)
        self.assertIn("error", respuesta.json())

    def test_error_json_invalido(self):
        respuesta = self.client.post(
            reverse("recomendar"), data="no es json", content_type="application/json"
        )
        self.assertEqual(respuesta.status_code, 400)
        self.assertEqual(respuesta.json()["error"], "el cuerpo debe ser JSON")

    def test_error_campos_faltantes(self):
        datos = dict(CASO_CORRECCION)
        del datos["clima"]
        del datos["temperatura_c"]
        respuesta = self.post(datos)
        self.assertEqual(respuesta.status_code, 400)
        self.assertEqual(respuesta.json()["campos"], ["temperatura_c", "clima"])

    def test_error_numerico(self):
        respuesta = self.post({**CASO_CORRECCION, "distancia_km": "lejos"})
        self.assertEqual(respuesta.status_code, 400)
        self.assertIn("distancia_km", respuesta.json()["error"])

    def test_error_modelo_desconocido(self):
        respuesta = self.post({**CASO_CORRECCION, "modelo": "bosque"})
        self.assertEqual(respuesta.status_code, 400)
        self.assertEqual(respuesta.json()["error"], "modelo desconocido")

    def test_error_valores_fuera_de_rango(self):
        self.assertEqual(self.post({**CASO_CORRECCION, "hora_entrega": 23}).status_code, 400)
        self.assertEqual(self.post({**CASO_CORRECCION, "clima": "nieve"}).status_code, 400)
        self.assertEqual(self.post({**CASO_CORRECCION, "florero_vidrio": 2}).status_code, 400)
        self.assertEqual(self.post({**CASO_CORRECCION, "arreglo_id": 999}).status_code, 400)
        self.assertEqual(Envio.objects.count(), 0)

    def test_lista_y_busqueda_de_arreglos(self):
        todos = self.client.get(reverse("lista_arreglos")).json()
        self.assertEqual(todos["total"], 15)
        hortensia = self.client.get(reverse("lista_arreglos"), {"q": "hortensia"}).json()
        self.assertGreaterEqual(hortensia["total"], 2)
        for arreglo in hortensia["arreglos"]:
            self.assertTrue(
                "hortensia" in (arreglo["nombre"].lower() + arreglo["flor_secundaria"])
            )

    def test_detalle_arreglo(self):
        self.assertEqual(self.client.get(reverse("detalle_arreglo", args=[1])).status_code, 200)
        respuesta = self.client.get(reverse("detalle_arreglo", args=[999]))
        self.assertEqual(respuesta.status_code, 404)
        self.assertIn("error", respuesta.json())

    def test_formulario_html(self):
        respuesta = self.client.get(reverse("inicio"))
        self.assertEqual(respuesta.status_code, 200)
        self.assertContains(respuesta, "Nivel de cuidado en traslado")
