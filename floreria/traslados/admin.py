from django.contrib import admin

from .models import Arreglo, ConsultaAsistente, Envio

admin.site.site_header = "Floristería · Administración"
admin.site.site_title = "Floristería"
admin.site.index_title = "Catálogo, envíos y asistente"


@admin.register(Arreglo)
class ArregloAdmin(admin.ModelAdmin):
    list_display = (
        "nombre", "tipo_arreglo", "flor_principal", "flor_secundaria",
        "altura_cm", "peso_kg", "florero_vidrio", "incluye_agua", "precio_mxn",
    )
    list_filter = ("tipo_arreglo", "flor_principal", "florero_vidrio")
    search_fields = ("nombre", "flor_principal", "flor_secundaria")


@admin.register(Envio)
class EnvioAdmin(admin.ModelAdmin):
    list_display = (
        "folio", "arreglo", "direccion", "nivel", "preferido_por_modelo", "confianza",
        "corregido_por_reglas", "creado",
    )
    list_filter = ("nivel", "corregido_por_reglas")
    search_fields = ("folio", "arreglo__nombre", "direccion")
    readonly_fields = ("folio", "creado")


@admin.register(ConsultaAsistente)
class ConsultaAsistenteAdmin(admin.ModelAdmin):
    list_display = ("creado", "mensaje", "intencion", "intencion_modelo", "confianza", "folio")
    list_filter = ("intencion",)
    search_fields = ("mensaje", "respuesta", "folio")
    readonly_fields = (
        "mensaje", "intencion", "intencion_modelo", "confianza", "respuesta", "folio", "creado",
    )
