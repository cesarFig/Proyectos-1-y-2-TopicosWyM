"""
URL configuration for floreria project.

    /admin/      → panel de Django (catálogo de arreglos y registro de envíos)
    /traslados/  → formulario HTML + API JSON del recomendador de traslado
"""
from django.contrib import admin
from django.urls import include, path
from django.views.generic import RedirectView

urlpatterns = [
    path('admin/', admin.site.urls),
    path("traslados/", include("traslados.urls")),
    path("", RedirectView.as_view(url="/traslados/", permanent=False)),
]
