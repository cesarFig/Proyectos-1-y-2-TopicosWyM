# Floristería: nivel de cuidado en traslado (modelo en Django)

Proyecto 1 individual de Tópicos Web y Móvil (matrícula 22121299).

El recomendador decide con qué nivel de cuidado viaja un arreglo floral:
**`estandar`** (moto con caja), **`fragil`** (camioneta con clima, +$80) o
**`especial`** (camioneta dedicada, anclajes y entrega en mano, +$180):

formulario HTML / app Flutter → `POST /traslados/api/recomendar/` → adaptador
(árbol `.joblib`) + reglas del negocio → estrategia del nivel → JSON con el
proceso y un **folio** guardado en SQLite.

```
proyecto-floristeria/
├── dataset-floristeria/   generar_dataset.py, entrenar_arbol.py, traslados.csv
├── floreria/              este proyecto Django (app "traslados")
├── app_floristeria/       app Flutter (solo consume JSON)
└── docs/                  análisis de patrones, caso de corrección, comparación, capturas
```

## Entorno

Mismas versiones que el proyecto de clase (`requirements.txt`) más
`django-cors-headers`. Desde `proyecto-floristeria/`:

```bash
python -m venv .venv
.venv\Scripts\activate            # Windows (en Linux/macOS: source .venv/bin/activate)
pip install -r floreria/requirements.txt
```

## Base de datos y catálogo

```bash
cd floreria
python manage.py migrate
python manage.py loaddata arreglos      # 15 arreglos de traslados/fixtures/arreglos.json
python manage.py createsuperuser        # para entrar a /admin/
```

## Correr el servidor

```bash
python manage.py runserver 0.0.0.0:8000
```

`0.0.0.0` hace que también lo vean el emulador y un celular en la misma red
(`ALLOWED_HOSTS = ["*"]` y CORS abierto, solo para desarrollo).

- Formulario: http://127.0.0.1:8000/traslados/
- Admin: http://127.0.0.1:8000/admin/ (Arreglos y Envíos)

## Endpoints

| Método | Ruta | Qué hace |
|---|---|---|
| GET | `/traslados/` | Template HTML para probar el modelo (como el de clase). |
| GET | `/traslados/api/arreglos/?q=` | Catálogo; `q` busca en nombre, flores y tipo. |
| GET | `/traslados/api/arreglos/<id>/` | Detalle (404 en JSON si no existe). |
| GET | `/traslados/api/estimar/?tipo_arreglo=&flor_principal=&flor_secundaria=&num_tallos=&florero_vidrio=&incluye_agua=` | Calcula altura, ancho **aproximado**, peso y valor con la composición (`traslados/estimador.py`). |
| POST | `/traslados/api/traslado/` | `{"direccion": "...", "origen": {"lat", "lon"}?}` → distancia, zona, clima, temperatura y hora de entrega de hoy (`traslados/ubicacion.py`). |
| POST | `/traslados/api/recomendar/` | Valida, completa lo que falte (medidas y traslado), ejecuta modelo + reglas, arma el plan, guarda un `Envio` y responde **201**. |
| GET | `/traslados/api/envios/<folio>/` | Consulta un envío por folio (404 si no existe). |

### Datos que se calculan solos

El usuario solo elige la **composición** (tipo, flor principal, flor
secundaria, tallos, florero de vidrio, agua) y escribe la **dirección** del
cliente. `POST /traslados/api/recomendar/` completa lo que no venga:

- **altura_cm, ancho_cm (aprox.), peso_kg y valor_mxn** salen de
  `estimador.py`, con fórmulas sin azar parecidas a las del dataset (largo y
  peso típico del tallo de cada flor, forma por tipo de arreglo, florero y
  agua). La respuesta indica en `medidas_estimadas` cuáles calculó.
- **distancia_km, zona_destino, clima, temperatura_c y hora_entrega** salen de
  `ubicacion.py` (fachada `calcular_traslado`):
  1. Nominatim (OpenStreetMap) convierte la dirección en coordenadas
     (país `FLORERIA_PAIS = "mx"`).
  2. OSRM da la distancia por carretera **desde `origen`**, que es la
     **ubicación en tiempo real** del dispositivo: la app y la web siguen el
     GPS en vivo y mandan la última posición en cada cálculo. Si no viene
     `origen`, `origen_tiempo_real()` usa la ubicación actual aproximada de
     la conexión por IP (ip-api.com, con respaldo ipwho.is; se renueva cada
     10 min). Solo si eso también falla se usa `FLORERIA_UBICACION` de
     `settings.py`. Si OSRM falla, se usa la línea recta × 1.3.
  3. Zona: `centro` ≤ 8 km, `periferia` ≤ 25 km; `rural` si está más lejos o
     si OpenStreetMap lo marca como poblado (village, hamlet…).
  4. Hora de entrega: la hora local actual del destino, dentro de 7–21 (la
     entrega es el **mismo día**).
  5. Open-Meteo da el pronóstico de esa hora: temperatura y código de clima
     (soleado / nublado / lluvia).

  Las consultas se cachean con `lru_cache` y la respuesta trae el objeto
  `traslado` con la dirección encontrada, el origen y el método de distancia.
  El `Envio` guarda `direccion` y `traslado`.

> El servidor necesita **internet** para la dirección y el clima. Si falta,
> responde 503. Las pruebas no usan red: simulan los servicios.
> `FLORERIA_UBICACION` en `floreria/settings.py` es solo el último respaldo
> (sin GPS y sin servicio de ubicación por IP).

También se pueden mandar los 15 campos ya calculados (ver `arreglo.json`), como
en el ejemplo de clase; lo que venga explícito no se recalcula. Acepta además:

- `"modelo": "arbol"`: el único registrado en `MODELOS`.
- `"arreglo_id": 8`: liga el envío al catálogo y **rellena** los campos del
  arreglo que no vengan. Con eso basta mandar distancia, temperatura, hora,
  zona y clima.

Errores (todos con `{"error": ...}`):

- **400** si el cuerpo no es JSON, faltan campos (`"campos": [...]`), un campo
  numérico no es número, `florero_vidrio`/`incluye_agua` no es 0 o 1,
  `hora_entrega` está fuera de 7–21, un texto no está en las opciones válidas,
  el modelo es desconocido o el `arreglo_id` no existe.
- **503** si falta el `.joblib`.

```bash
curl -X POST http://127.0.0.1:8000/traslados/api/recomendar/ \
     -H "Content-Type: application/json" --data @arreglo.json
```

## Qué muestra la respuesta

Además de `nivel`, `motivo` y `plan`, el JSON trae:

- `folio`: 8 caracteres hex en mayúsculas (uuid4) para consultar después
- `confianza`: probabilidad que el modelo dio al nivel **final**
- `preferido_por_modelo`: lo que el modelo eligió antes de las reglas
- `corregido_por_reglas`: si el nivel final no fue el preferido del modelo
- `ranking`: probabilidades del modelo
- `descartados`: niveles que las reglas invalidaron, **con la razón**
- `proceso`: pasos 1 a 6 (arreglo recibido, probabilidades, ranking, reglas,
  nivel sugerido, plan)
- `plan`: lo arma `crear_cuidado(nivel).planear(arreglo)` con minutos,
  vehículo, empaque, `costo_extra_mxn` e indicación
- `entradas` y `arreglo_id`: lo que realmente recibió el modelo

`docs/caso_correccion.md` tiene un caso real donde el modelo prefiere
`estandar` y las reglas lo corrigen a `fragil`.

## Modelo

| id | Archivo | Qué es |
|----|---------|--------|
| `arbol` | `traslados/modelo/modelo_cuidado.joblib` | Árbol de decisión (~20 KB): Pipeline `preparacion` (ColumnTransformer numéricas passthrough + OneHotEncoder) + `arbol` (DecisionTreeClassifier max_depth=8, min_samples_leaf=5) |

Regenerar el dataset y reentrenar (desde `dataset-floristeria/`):

```bash
python generar_dataset.py
python entrenar_arbol.py --salida ../floreria/traslados/modelo/modelo_cuidado.joblib
```

`entrenar_arbol.py` imprime el `classification_report` (exactitud ≈ 0.78 con
3000 filas). El dataset tiene ruido y su etiqueta **no** es igual a
`reglas.py`, a propósito: así el modelo a veces se equivoca y las reglas lo
corrigen. Si cambias el modelo, reinicia `runserver`, porque
`obtener_recomendador` lo guarda con `lru_cache`.

## Reglas del negocio (`traslados/reglas.py`)

`estandar` **no** es posible si se cumple cualquiera de estas condiciones:

- supera `altura_cm` 80, `peso_kg` 5, `distancia_km` 25 o `valor_mxn` 2500;
- lleva florero de vidrio;
- la flor principal o la secundaria es delicada (orquídea, tulipán, lilium,
  lisianthus, hortensia), hace más de 30 °C y el viaje pasa de 10 km;
- lleva agua y va a zona rural.

`fragil` **no** es posible si:

- supera `altura_cm` 110, `peso_kg` 10, `distancia_km` 60 o `valor_mxn` 5000;
- lleva un jarrón de vidrio de más de 85 cm (se vuelca en camioneta compartida).

`especial` tiene límites amplios. Si nada pasa las reglas, el respaldo es
`especial`, el nivel más seguro.

El modelo se entrena con 3 clases (estandar 1867, fragil 847, especial 286
de 3000 filas; exactitud ≈ 0.80). En el dataset, el nivel especial sale de un
segundo puntaje de tamaño y valor (valor > $2,800, altura > 100 cm, peso > 8 kg,
distancia > 45 km, coronas), que tampoco es idéntico a las reglas.

## Pruebas

```bash
python manage.py test traslados
```

Son 35 pruebas (`tests.py` y `tests_automaticos.py`): reglas (`es_posible`),
estrategias, POST con caso corregido por reglas, POST con `arreglo_id`, GET por
folio, catálogo, detalle, errores 400/404/503, estimador de medidas, zona,
clima, hora de entrega y el flujo con dirección. Los servicios externos se
simulan con `unittest.mock`, así que no necesitan internet.

## App Flutter

Desde `app_floristeria/`:

```bash
flutter pub get
flutter run                   # elige el dispositivo
flutter analyze && flutter test
```

La URL del backend se cambia en la app (ícono de engrane → Ajustes) y se guarda
con shared_preferences. El valor por defecto está en `lib/config.dart`.

- **Emulador Android:** `http://10.0.2.2:8000` (valor por defecto). 10.0.2.2 es
  la PC vista desde el emulador.
- **Celular físico:** conéctalo a la misma Wi-Fi que la PC. Corre Django con
  `runserver 0.0.0.0:8000` y en Ajustes pon `http://<IP de la PC>:8000`. La IP
  sale de `ipconfig`, en "Dirección IPv4", p. ej. `http://192.168.1.74:8000`.
  Si no conecta, permite Python en el Firewall de Windows (red privada).
- **Web / Windows:** `http://127.0.0.1:8000` (chip "Misma PC" en Ajustes).

El manifiesto de Android ya incluye el permiso `INTERNET` y
`usesCleartextTraffic="true"` para poder usar `http://` en la red local.
También incluye los permisos de ubicación (`ACCESS_FINE_LOCATION` y
`ACCESS_COARSE_LOCATION`). La app usa el paquete `geolocator` para mandar la
ubicación actual como origen del traslado. En el emulador, fija la ubicación
en *Extended controls → Location*. Si no se da permiso, el origen es la
florería.

## Proyecto 2: asistente del comprador

Chat que ayuda al comprador: rastrea folios, explica por qué un envío salió
estándar, frágil o especial, busca arreglos y responde dudas de horarios, costos,
zonas y cuidados. **No decide el nivel de cuidado**: eso sigue siendo del
recomendador. Detalles en `docs/proyecto2/nota_asistente.md`.

### Entrenar (fuera de Django)
Desde `dataset-floristeria/asistente/`:

```bash
python entrenar_asistente.py
```

Lee `preguntas_comprador.csv` (344 frases, 8 intenciones) y `corpus/*.md`,
imprime la exactitud del clasificador y la recuperación top-1, y guarda dos
archivos en `floreria/traslados/modelo/`:

- `modelo_asistente.joblib`: clasificador de intenciones (TF-IDF + regresión logística);
- `corpus_asistente.joblib`: índice TF-IDF del corpus de la florería.

Usa `--salida` para guardarlos en otra carpeta. Después de reentrenar,
reinicia `runserver`, porque los modelos se cargan una vez con `lru_cache`.

### Endpoint
`POST /traslados/api/asistente/`

```json
{"mensaje": "dónde está mi pedido B326E069", "folio_contexto": "B326E069"}
```

`folio_contexto` es opcional: es el último folio de la conversación y
permite seguir con preguntas como "¿y por qué salió frágil?".

La respuesta trae `intencion`, `respuesta`, `confianza`, `intencion_modelo`,
`folio`, `envio` (resumen), `arreglos`, `fuentes`, `acciones` (para abrir
pantallas de la app) y `sugerencias`. Errores: 400 (JSON inválido, mensaje
vacío o de más de 500 caracteres) y 503 (falta un `.joblib`).

Cada consulta se guarda en **Consultas al asistente** del admin.

En la app Flutter: pestaña **ASISTENTE** (`lib/screens/asistente_screen.dart`).
