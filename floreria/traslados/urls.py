from django.urls import path

from . import views

urlpatterns = [
    path("", views.formulario_recomendar, name="inicio"),
    path("api/arreglos/", views.lista_arreglos, name="lista_arreglos"),
    path("api/arreglos/<int:arreglo_id>/", views.detalle_arreglo, name="detalle_arreglo"),
    path("api/estimar/", views.estimar, name="estimar"),
    path("api/traslado/", views.traslado, name="traslado"),
    path("api/recomendar/", views.recomendar, name="recomendar"),
    path("api/asistente/", views.asistente, name="asistente"),
    path("api/envios/<str:folio>/", views.consultar_envio, name="consultar_envio"),
]
