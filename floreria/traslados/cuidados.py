from abc import ABC, abstractmethod


class NivelDeCuidado(ABC):
    @abstractmethod
    def planear(self, arreglo: dict) -> dict:
        pass


class CuidadoFragil(NivelDeCuidado):
    def planear(self, arreglo):
        minutos = arreglo["distancia_km"] / 25 * 60
        empaque = (
            "base antiderrapante y cuello de espuma para el florero"
            if arreglo["florero_vidrio"]
            else "caja rígida con separadores y papel de seda"
        )
        return {
            "nivel": "fragil",
            "minutos": round(minutos),
            "vehiculo": "camioneta con clima",
            "empaque": empaque,
            "costo_extra_mxn": 80,
            "indicacion": "manejo suave, arreglo fijo y sin apilar",
        }


class CuidadoEstandar(NivelDeCuidado):
    def planear(self, arreglo):
        minutos = arreglo["distancia_km"] / 35 * 60
        return {
            "nivel": "estandar",
            "minutos": round(minutos),
            "vehiculo": "moto con caja",
            "empaque": "papel kraft",
            "costo_extra_mxn": 0,
            "indicacion": "ruta directa por avenidas",
        }


class CuidadoEspecial(NivelDeCuidado):
    """Arreglos muy altos, pesados, caros o con trayecto largo."""

    def planear(self, arreglo):
        # Camioneta dedicada: sin paradas intermedias, un poco más rápida
        # que la compartida de frágil.
        minutos = arreglo["distancia_km"] / 30 * 60
        empaque = (
            "jarrón anclado a base fija, cuello de espuma y cubierta protectora"
            if arreglo["florero_vidrio"]
            else "estructura fija con anclajes y cubierta protectora"
        )
        return {
            "nivel": "especial",
            "minutos": round(minutos),
            "vehiculo": "camioneta dedicada con clima",
            "empaque": empaque,
            "costo_extra_mxn": 180,
            "indicacion": "dos repartidores, ruta sin paradas y entrega en mano",
        }


CUIDADOS = {
    "fragil": CuidadoFragil,
    "estandar": CuidadoEstandar,
    "especial": CuidadoEspecial,
}


def crear_cuidado(nombre: str) -> NivelDeCuidado:
    return CUIDADOS[nombre]()
