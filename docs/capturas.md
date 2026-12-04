# Capturas que debes tomar para la entrega

Antes de empezar:
- deja Django corriendo (`python manage.py runserver 0.0.0.0:8000`), con internet;
- ten creado el superusuario (`python manage.py createsuperuser`);
- en la app acepta el permiso de ubicación (en el emulador fija la ubicación
  en *Extended controls → Location*).

| # | Qué capturar | Dónde | Qué debe verse |
|---|---|---|---|
| 1 | **Entradas** (app, medidas automáticas) | Flutter: "Arreglo personalizado". Cambia la flor y los tallos | La tarjeta "Medidas y valor" recalculada: altura, ancho ≈, peso y valor. |
| 2 | **Entradas** (app, traslado) | Catálogo → "Centro de Mesa Rústico Girasol" → Calcular → dirección `Texcoco, Estado de Mexico` → "Ver ruta y clima" | La dirección encontrada, el origen (tu ubicación actual) y distancia, zona, clima y hora de entrega. |
| 3 | **Entradas** (formulario web, opcional) | http://127.0.0.1:8000/traslados/ | Composición, medidas calculadas y el campo de dirección. |
| 4 | **Recomendación** | Pantalla Resultado de la app (y/o el bloque "Sugerencia" del HTML) | Chip FRÁGIL en rojo, barra de confianza, ranking, "Ruta y clima" y plan (camioneta con clima, $80). |
| 5 | **Reglas** | Misma pantalla, el aviso naranja | "El modelo prefería estandar; las reglas lo corrigieron." y "Regla: distancia_km = … supera el máximo de 25 para estandar", más el paso 4 del proceso con el descartado. |
| 6 | **Caso sin corrección** (opcional, contraste) | "Ramo Clásico de 12 Rosas Rojas" a una dirección cercana | Chip ESTÁNDAR en verde, sin aviso. |
| 7 | **Registro en el admin** | http://127.0.0.1:8000/admin/traslados/envio/ | La lista de envíos con folio, dirección, nivel, preferido_por_modelo, confianza y corregido_por_reglas = ✔. Abre uno para mostrar entradas, traslado, ranking, descartados y plan. |
| 8 | **Catálogo en el admin** | http://127.0.0.1:8000/admin/traslados/arreglo/ | Los 15 arreglos cargados con `loaddata`. |
| 9 | **Folio** | App: tarjeta "FOLIO DEL ENVÍO" en Resultado y después la pantalla "Consulta por folio" con ese mismo folio | El folio de 8 caracteres y la consulta que lo recupera del servidor, con la ruta y el clima. |
| 10 | **Folio vía API** (opcional) | Navegador: `http://127.0.0.1:8000/traslados/api/envios/<FOLIO>/` | El JSON guardado. |
| 11 | **Errores** (opcional) | App: dirección inventada (p. ej. `qwzx 99999`), Ajustes con una URL incorrecta, o Consulta con el folio `00000000` | "no encontré la dirección…", el error de conexión o el 404. |
| 12 | **Pruebas** (opcional) | Terminal: `python manage.py test traslados` y `flutter test` | `OK` (35) / `All tests passed!` (9). |
