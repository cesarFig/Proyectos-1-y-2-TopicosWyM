# Capturas del Proyecto 2

Antes: Django corriendo con los `.joblib` del asistente en `floreria/traslados/modelo/`
y la app en la pestaña **ASISTENTE**.

| # | Qué capturar | Mensaje sugerido | Qué debe verse |
|---|---|---|---|
| 1 | **Saludo** | `hola` | Respuesta de bienvenida, etiqueta `SALUDO · %` y sugerencias. |
| 2 | **Consulta con folio** | `dónde está mi pedido B326E069` (usa un folio real tuyo) | Tarjeta del envío (folio, nivel, vehículo, tiempo), fuente "Registro del folio…" y el botón VER SEGUIMIENTO. |
| 3 | **Seguimiento con contexto** | Justo después: `¿por qué salió frágil?` | Explica la regla que corrigió al modelo usando el folio anterior, sin volver a escribirlo. |
| 4 | **Pregunta del dominio (catálogo)** | `tienen orquídeas de menos de 2000` | Lista de arreglos con tarjetas. |
| 5 | **Pregunta del dominio (políticas)** | `¿cuánto cuesta el envío frágil?` | Respuesta del corpus con "Fuente: Costo extra del envío frágil". |
| 6 | **No inventa la decisión** | `mi ramo de tulipanes con florero va frágil?` | "El nivel de cuidado no lo decido yo…" y los botones PROGRAMAR… / DISEÑAR MI ARREGLO. |
| 7 | **Fuera de dominio** | `receta de pastel` | Redirige al dominio (`FUERA DE TEMA`). |
| 8 | **Un solo producto** | Toca VER SEGUIMIENTO o una tarjeta de arreglo | Se abre la pantalla normal (Rastrear o Detalle). |
| 9 | **Bitácora en el admin** | http://127.0.0.1:8000/admin/traslados/consultaasistente/ | Mensajes con su intención y confianza. |
| 10 | **Entrenamiento** | `python entrenar_asistente.py` | Exactitud, classification_report y recuperación top-1. |
