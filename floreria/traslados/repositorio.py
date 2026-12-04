"""Repository: el asistente consulta datos vivos solo por aquí.

`asistente.py` no importa modelos de Django ni escribe consultas del ORM; recibe
un objeto con estos métodos. Así el asistente se puede probar con un
repositorio falso y la base de datos puede cambiar sin tocar el bot.
"""
from django.db.models import Q

from .models import Arreglo, Envio


class RepositorioTienda:
    """Acceso de solo lectura a envíos y catálogo para el asistente."""

    def envio_por_folio(self, folio):
        envio = (
            Envio.objects.select_related("arreglo")
            .filter(folio=(folio or "").upper())
            .first()
        )
        return envio.a_dict() if envio else None

    def buscar_arreglos(
        self, flores=(), tipos=(), precio_max=None, orden=None, limite=4,
    ):
        """Arreglos del catálogo que coinciden con los filtros."""
        consulta = Arreglo.objects.all()
        if flores:
            filtro = Q()
            for flor in flores:
                filtro |= Q(flor_principal=flor) | Q(flor_secundaria=flor)
            consulta = consulta.filter(filtro)
        if tipos:
            consulta = consulta.filter(tipo_arreglo__in=list(tipos))
        if precio_max is not None:
            consulta = consulta.filter(precio_mxn__lte=precio_max)
        if orden == "barato":
            consulta = consulta.order_by("precio_mxn")
        elif orden == "caro":
            consulta = consulta.order_by("-precio_mxn")
        return [a.a_dict() for a in consulta[:limite]]

    def arreglos_destacados(self, limite=4):
        return [a.a_dict() for a in Arreglo.objects.order_by("precio_mxn")[:limite]]
