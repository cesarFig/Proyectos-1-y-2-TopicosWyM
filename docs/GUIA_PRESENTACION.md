# Guía de estudio y presentación — Proyecto Floristería

Datos verificados el 3-dic-2026 ejecutando el código actual: se reentrenaron
los modelos y se corrieron las 39 pruebas de Django, que pasan.

> **Cómo estudiar (en orden):**
> 1. Lee la sección 1 y apréndete la "respuesta de 30 segundos".
> 2. Secciones 2–6: entiende **cómo funciona** cada pieza.
> 3. Sección 7: memoriza las **respuestas directas** (RAG/LLM, red neuronal/bosque).
> 4. Sección 9: practica en voz alta las **preguntas probables**.
> 5. Sección 11: ensaya el **guion de la presentación** con la app abierta.

---

## 1. El proyecto en 30 segundos (apréndetelo)

> "Hice un sistema para una florería con un backend en **Django** y una app
> móvil en **Flutter**. Tiene dos piezas de inteligencia artificial, todas
> entrenadas con **scikit-learn**:
> 1. Un **recomendador de traslado** que decide si un arreglo viaja
>    **estándar, frágil o especial**. Usa un **árbol de decisión** y
>    **reglas del negocio** que corrigen al modelo.
> 2. Un **asistente (chatbot)** híbrido: un **clasificador de intenciones**
>    (TF-IDF + regresión logística) más **recuperación de documentos** (el
>    "R" de RAG) sobre un corpus propio. **No usa un LLM**: no genera texto,
>    responde con datos reales de la base de datos o con fragmentos de
>    documentos que cita.
>
> Los modelos se entrenan **fuera** del servidor, se guardan como `.joblib` y
> Django solo los carga. La app Flutter no tiene modelos: solo consume JSON."

---

## 2. Arquitectura

### 2.1 Las 4 carpetas

| Carpeta | Qué es |
|---|---|
| `dataset-floristeria/` | **Entrenamiento (offline).** Scripts que generan los datasets sintéticos y entrenan los modelos → `.joblib`. |
| `floreria/` | **Backend Django 5.2** con la app `traslados` (recomendador de traslado + asistente + catálogo + envíos). BD **SQLite**. |
| `app_floristeria/` | **App Flutter** (Android, web y Windows). Solo consume la API JSON. |
| `docs/` | Análisis de patrones, casos de corrección, notas del asistente, capturas. |
| `referencia/plataforma-entregas/` | El **ejemplo de clase del profesor** (no es tu código). Te sirvió de base para la arquitectura. |

### 2.2 Diagrama (dibújalo si te lo piden)

```
 ┌─────────────── OFFLINE (se corre una vez) ───────────────┐
 │ generar_dataset.py → traslados.csv → entrenar_arbol.py ──┼──► modelo_cuidado.joblib
 │ preguntas_comprador.csv + corpus/*.md → entrenar_asistente┼─► modelo_asistente.joblib
 └───────────────────────────────────────────────────────────┘    corpus_asistente.joblib
                                                                        │ joblib.load (1 vez, lru_cache)
 ┌──────── App Flutter ────────┐   HTTP/JSON   ┌───────────── Django ─────▼────────────────┐
 │ Pantallas (setState)        │ ────────────► │ urls.py (Front Controller)                 │
 │ Provider: Config, ApiService│               │  └ views.py (vista delgada: valida)        │
 │ ApiService = único con http │ ◄──────────── │     ├ recomendador.py (Adapter del .joblib)│
 │ UbicacionService (GPS)      │    JSON       │     ├ reglas.py (corrigen al modelo)       │
 └─────────────────────────────┘               │     ├ cuidados.py (Strategy: plan)         │
                                               │     ├ estimador.py (medidas)               │
                                               │     ├ ubicacion.py (Facade: mapas/clima)   │
                                               │     ├ asistente.py + repositorio.py        │
                                               │     └ models.py → SQLite (Arreglo, Envio…) │
                                               └────────────────────────────────────────────┘
                                                 Servicios externos: Nominatim, OSRM, Open-Meteo
```

### 2.3 Estilo de arquitectura (cómo nombrarlo)

- **Cliente-servidor** con **API REST/JSON**. Flutter es un cliente "delgado".
- **Monolito**: un solo proyecto Django con la app `traslados`, que tiene
  sus URLs, modelos, migraciones y `.joblib`.
- **Por capas** dentro de Django: URLs → vistas → servicios de dominio
  (recomendador, reglas, estrategias, asistente) → repositorio/ORM → SQLite.
- **MTV de Django** (Model–Template–View, la versión de MVC de Django).
- **Separación entrenamiento / inferencia**: se entrena offline y en
  producción solo se hace `predict_proba`.

**¿Por qué los modelos están en el servidor y no en la app?** Se reentrenan
sin publicar otra versión de la app, no se filtran el modelo ni el corpus a los
teléfonos y el celular no carga scikit-learn.

### 2.4 Stack

- **Backend:** Python, Django 5.2, scikit-learn 1.9, pandas, numpy, joblib, django-cors-headers.
- **App:** Flutter/Dart con `http`, `provider`, `shared_preferences`, `geolocator` y `google_fonts`.
- **BD:** SQLite con 3 modelos en `traslados` (`Arreglo`, `Envio`, `ConsultaAsistente`). Hay 15 arreglos de catálogo cargados con un fixture.
- **APIs externas:** Nominatim/OpenStreetMap (dirección → coordenadas), OSRM (distancia por carretera), Open-Meteo (clima), ip-api/ipwho.is (ubicación de respaldo por IP).

### 2.5 Endpoints

| Método | Ruta | Qué hace |
|---|---|---|
| GET | `/traslados/` | Formulario HTML para probar el modelo |
| GET | `/traslados/api/arreglos/?q=` | Catálogo con búsqueda |
| GET | `/traslados/api/arreglos/<id>/` | Detalle (404 si no existe) |
| GET | `/traslados/api/estimar/` | Composición → altura, ancho, peso y valor |
| POST | `/traslados/api/traslado/` | Dirección → distancia, zona, clima, temperatura y hora |
| POST | `/traslados/api/recomendar/` | **Recomendador** → nivel + plan + folio (201) |
| GET | `/traslados/api/envios/<folio>/` | Rastrear un envío |
| POST | `/traslados/api/asistente/` | **Chatbot** |

Códigos de error: **400** si la entrada es inválida (con `{"error": ...}`),
**404** si el recurso no existe, **503** si falta un `.joblib` o no hay internet
para mapas o clima.

---

## 3. Recomendador de traslado (Proyecto 1) — el más importante

### 3.1 El problema
Decidir con qué **nivel de cuidado** viaja un arreglo:

| Nivel | Vehículo | Velocidad usada | Costo extra |
|---|---|---|---|
| `estandar` | Moto con caja, papel kraft | 35 km/h | $0 |
| `fragil` | Camioneta con clima | 25 km/h | +$80 |
| `especial` | Camioneta dedicada, 2 repartidores, anclajes, entrega en mano | 30 km/h | +$180 |

### 3.2 Las 15 variables de entrada (features)
- **10 numéricas:** `distancia_km`, `peso_kg`, `altura_cm`, `ancho_cm`,
  `num_tallos`, `florero_vidrio` (0/1), `incluye_agua` (0/1),
  `temperatura_c`, `valor_mxn`, `hora_entrega`.
- **5 categóricas:** `tipo_arreglo`, `flor_principal`, `flor_secundaria`,
  `zona_destino`, `clima`.

El usuario **no escribe** las 15. Solo elige la composición (tipo, flores,
tallos, vidrio y agua) y escribe la dirección. El servidor calcula el resto:
- `estimador.py`: altura, ancho, peso y valor con fórmulas fijas (sin azar),
  parecidas a las del dataset, para que lo que llega al modelo caiga en lo que
  aprendió.
- `ubicacion.py` (**Facade**): Nominatim → coordenadas; OSRM → km por
  carretera desde el GPS del celular (si falla OSRM, usa línea recta × 1.3);
  zona por distancia (centro ≤ 8 km, periferia ≤ 25 km, rural si es más);
  Open-Meteo → temperatura y clima; hora de entrega = hora actual entre 7 y 21.

### 3.3 Cómo entrené el recomendador (explicado fácil)

**La idea en una frase:** le di al programa 3000 ejemplos de arreglos con la
respuesta correcta y él aprendió solo las "preguntas" que hay que hacerse para
decidir el nivel de cuidado.

Piénsalo como enseñarle a un repartidor nuevo: le muestras 3000 envíos
pasados con lo que se decidió en cada uno, y con el tiempo aprende que si
lleva vidrio casi nunca va en moto.

#### Paso 1 — Fabricar los ejemplos (`generar_dataset.py`)
No tenía datos reales de una florería, así que **los generé con un
programa**: 3000 arreglos inventados pero realistas, con pesos de tallos,
precios por flor y tamaños típicos de cada tipo de arreglo.

A cada arreglo le puse su **respuesta correcta** (estándar, frágil o
especial) con una "calificación de riesgo":
- Suman puntos el **vidrio**, el **agua**, que sea **muy alto**, que tenga
  **flores delicadas**, el **calor**, que vaya a **zona rural** y la **lluvia**.
- Si junta muchos puntos sale **frágil**. Si además es **muy caro, muy
  pesado, muy alto o va muy lejos**, sale **especial**.
- Le agregué un poco de **azar (ruido)**, porque en la vida real no todo es
  exacto.

Resultado: 1867 estándar, 847 frágil y 286 especial.

> 💡 **Dato clave para el profesor:** la calificación del dataset es
> **parecida, pero NO igual** a las reglas del negocio (`reglas.py`). Lo hice
> a propósito: así el modelo a veces se equivoca y se ve cómo las reglas lo
> corrigen.

#### Paso 2 — Preparar los datos
La computadora solo entiende números, pero varios campos son texto ("rosa",
"orquídea", "lluvia"). El **OneHotEncoder** convierte cada texto en columnas
de 0 y 1:

```
flor_principal = "rosa"  →  es_rosa=1, es_orquidea=0, es_tulipan=0, ...
```

Los números (peso, distancia…) se quedan igual. El árbol solo compara
"¿es mayor o menor que…?", así que no le importa la escala.

#### Paso 3 — Separar para examinar (`train_test_split`)
- **80 % (2400 ejemplos)** para que el modelo **estudie**.
- **20 % (600 ejemplos)** que **nunca ve**, para hacerle un **examen**.
- Es **estratificado**: el examen tiene la misma proporción de estándar,
  frágil y especial que el total.

#### Paso 4 — Entrenar el árbol de decisión (`entrenar_arbol.py`)
Un **árbol de decisión** es un diagrama de preguntas de sí/no que el modelo
construye solo, buscando en cada paso la pregunta que mejor separa los niveles:

```
¿Lleva florero de vidrio?
 ├─ No → ¿Pesa más de 5 kg?
 │        ├─ No → ¿Hace más de 29 °C? ... → ESTÁNDAR
 │        └─ Sí → ... → FRÁGIL
 └─ Sí → ¿Vale más de $2800?
          ├─ No → FRÁGIL
          └─ Sí → ESPECIAL
```

(Es un ejemplo para explicar. El árbol real tiene 81 "hojas" o finales.)

Le puse dos límites para que **no memorice** (eso se llama **sobreajuste**):
- `max_depth=8`: máximo 8 preguntas seguidas.
- `min_samples_leaf=5`: cada final debe tener por lo menos 5 ejemplos.

Todo esto va en un **Pipeline**, una "línea de producción" que primero
prepara los datos y luego aplica el árbol:

```python
Pipeline([
  ("preparacion", ColumnTransformer([
      ("numericas", "passthrough", CAMPOS_NUMERICOS),
      ("categoricas", OneHotEncoder(handle_unknown="ignore"), CAMPOS_TEXTO),
  ])),
  ("arbol", DecisionTreeClassifier(max_depth=8, min_samples_leaf=5, random_state=42)),
])
```

#### Paso 5 — Calificar el examen
Acertó **80 de cada 100** (exactitud 0.80) en los 600 ejemplos que no había
visto.

| Nivel | Precisión | Recall | F1 |
|---|---|---|---|
| especial | 0.80 | 0.68 | 0.74 |
| estándar | 0.83 | 0.89 | 0.86 |
| frágil | 0.71 | 0.64 | 0.67 |

- **Precisión:** cuando dijo "frágil", ¿qué tan seguido era cierto?
- **Recall:** de todos los frágiles reales, ¿cuántos encontró?
- **F1:** el promedio equilibrado de las dos.

Lo que más le importa al árbol para decidir: **florero de vidrio (33 %)**,
**peso (23 %)** y **valor (14 %)**.

**¿Por qué solo 80 %?** Porque metí ruido a propósito. El 20 % de error no es
peligroso, porque **las reglas del negocio revisan cada decisión**.

#### Paso 6 — Guardar el modelo
`joblib.dump` guarda todo el Pipeline en un archivo:
`modelo_cuidado.joblib` (19 KB). Django **solo lo carga**; nunca entrena
dentro del servidor.

```
generar_dataset.py → traslados.csv → entrenar_arbol.py → modelo_cuidado.joblib → Django
```

### 3.4 Cómo funciona en tiempo real (`recomendador.py`, 6 pasos)
1. La vista valida los 15 campos.
2. El **adaptador** `RecomendadorSklearn` llama a `predict_proba`, que da un %
   por nivel.
3. **Ranking** de mayor a menor probabilidad. Si hay empate, gana el nivel de
   menos cuidado.
4. **Las reglas filtran**: recorre el ranking y descarta cada nivel que
   `razon_imposible()` invalide. Se queda con el **primero posible**.
5. Si ninguno pasa, usa el **respaldo `especial`**, el más seguro: cuidar de
   más cuesta $180 y cuidar de menos arruina el arreglo.
6. La **estrategia** `crear_cuidado(nivel).planear(arreglo)` arma el plan
   (minutos, vehículo, empaque y costo). Se guarda un `Envio` con **folio**
   (`uuid4().hex[:8].upper()`) y se responde **201**.

La respuesta es **explicable**: trae `preferido_por_modelo`,
`corregido_por_reglas`, `ranking`, `descartados` (con la razón) y `proceso`.

### 3.5 Las reglas (`reglas.py`), que el modelo no puede saltarse
- **Límites por nivel** (altura/peso/distancia/valor): estándar 80 cm / 5 kg /
  25 km / $2500; frágil 110 / 10 / 60 / $5000; especial con límites amplios.
- **Estándar no** si: lleva florero de vidrio (se rompe en moto); lleva flor
  delicada con más de 30 °C y más de 10 km (se deshidrata); lleva agua y va a
  zona rural (se derrama).
- **Frágil no** si: lleva un jarrón de vidrio de más de 85 cm (se vuelca en
  camioneta compartida).
- Flores delicadas: orquídea, tulipán, lilium, lisianthus y hortensia.

**Ejemplo real** (`docs/caso_correccion.md`): un ramo de girasoles con
hortensia, 32 °C y 15 km. El modelo prefiere **estándar**, pero la regla de
flor delicada con calor lo descarta y queda **frágil**.

---

## 4. El asistente (Proyecto 2) — cómo funciona y cómo lo entrené

### 4.1 La idea en una frase
El asistente es como un **recepcionista con dos herramientas**:
1. **Un "oído" que entiende QUÉ quieres** (el clasificador de intenciones):
   ¿quieres rastrear un pedido, buscar flores, preguntar horarios…?
2. **Un "archivero" donde busca la respuesta** (la recuperación del corpus):
   carpetas con la información oficial de la florería.

No "piensa" ni redacta como ChatGPT. **Entiende la intención y luego busca
el dato real**: en la base de datos (tu pedido, el catálogo) o en los
documentos de la florería. Por eso **no inventa**.

### 4.2 Cómo funciona, paso a paso (un mensaje)

Ejemplo: el comprador escribe *"¿dónde está mi pedido B326E069?"*

```
1. La app manda el mensaje → POST /traslados/api/asistente/
2. La vista revisa que no venga vacío ni pase de 500 letras
3. EL OÍDO (clasificador) dice:  "rastreo_folio" con 92 % de seguridad
4. Ajustes de seguridad (reglas fijas):
     - ¿Trae un folio escrito? → sí es rastreo, sin duda
     - ¿Seguridad menor a 30 %? → no adivina: "No te entendí, ¿quieres…?"
5. Se elige al "encargado" de esa intención:
     rastreo_folio → busca el envío B326E069 en la base de datos
6. Arma la respuesta: "Tu envío viaja como frágil en camioneta, 25 min…"
   + botones (acciones) como "Ver seguimiento"
7. Guarda la pregunta en la bitácora (admin) y responde JSON a la app
```

#### Qué hace cada "encargado" (una por intención)

| Si el comprador quiere… | Intención | Qué hace el asistente |
|---|---|---|
| Saludar / dar gracias | `saludo`, `agradecimiento` | Responde amable y da sugerencias. |
| Saber dónde va su pedido | `rastreo_folio` | Saca el folio del texto y **lo busca en la BD**. |
| Saber por qué salió frágil | `pregunta_nivel` | Lee la **decisión guardada** del envío: qué quería el modelo y qué regla lo cambió. |
| Que le digan qué nivel necesita | `recomendar_cuidado` | **No decide.** Le da un botón para abrir el recomendador. |
| Ver flores | `buscar_producto` | Detecta flor, tipo y precio ("rosas de menos de 800") y busca en el catálogo. |
| Horarios, zonas, garantía, cuidados | `informacion` | Busca en los documentos y **cita la fuente**. |
| Algo que no es de flores | `fuera_dominio` | "Eso no lo sé, soy el asistente de la florería". |
| No se entiende | `no_entendido` | Pide aclarar en vez de adivinar. |

**Memoria de la conversación:** si primero preguntas por el folio B326E069 y
luego *"¿y por qué salió frágil?"*, la app manda ese último folio
(`folio_contexto`) y el asistente sabe de qué envío hablas.

**Regla de oro:** el asistente **explica** decisiones, pero **nunca decide**
el nivel de cuidado. Para decidirlo se necesitan las 15 medidas del arreglo,
y una frase de chat no las tiene.

### 4.3 Cómo entrené "el oído" (clasificador de intenciones)

**Paso 1 — Escribir ejemplos.** Hice un archivo
`preguntas_comprador.csv` con **344 frases** que diría un comprador, cada una
con su intención:

```
"hola buenas"                    → saludo
"donde esta mi pedido"           → rastreo_folio
"por que mi envio salio fragil"  → pregunta_nivel
"tienen rosas baratas"           → buscar_producto
"a que hora entregan"            → informacion
"quien gano el partido"          → fuera_dominio
```

Son 8 intenciones, con entre 36 y 54 frases cada una.

**Paso 2 — Convertir texto en números (TF-IDF).** La computadora no lee, así
que cada frase se vuelve una lista de números. **TF-IDF** le da más peso a las
palabras **importantes y poco comunes** ("folio", "entregan") y menos a las
que aparecen en todas partes ("el", "de", "mi").

Usé dos "lentes" al mismo tiempo (`FeatureUnion`):
- **Por palabras** (sueltas y en pares): "mi pedido", "envío frágil".
- **Por pedacitos de letras** (de 2 a 5 letras): así entiende aunque
  escribas mal. "fragil", "orquideas" y "pedio" siguen pareciéndose a la
  palabra correcta.

**Paso 3 — El que decide (regresión logística).** Con esos números, la
**regresión logística** aprende qué palabras empujan hacia cada intención y
da una **probabilidad** para cada una, por ejemplo: "rastreo 92 %, pregunta
nivel 5 %…". Usé la probabilidad para el umbral: si la mejor no llega a 30 %,
no adivina. `class_weight="balanced"` evita que las intenciones con más
frases dominen.

**Paso 4 — Examen.** Separé **75 % para estudiar y 25 % para examen**: acertó
**79 %** (0.791). Después lo **reentrené con todas las frases** para que el
modelo final sepa lo más posible.
- Lo que mejor reconoce: saludos, agradecimientos, rastreo y preguntas por el
  nivel.
- Lo que más confunde: `fuera_dominio` (temas abiertos que se parecen a
  otros) y `buscar_producto`.

**Paso 5 — Guardar:** `modelo_asistente.joblib`.

### 4.4 Cómo armé "el archivero" (recuperación / RAG ligero)

**Paso 1 — Escribir los documentos.** 8 archivos Markdown en
`asistente/corpus/`: horarios y entregas, zonas, garantía, cuidado de flores,
niveles de cuidado, reglas de traslado, folios y cómo funciona el
recomendador.

**Paso 2 — Partirlos en fichas (chunking).** Cada subtítulo `## ...` es una
ficha. En total son **39 fichas**. El título cuenta doble, porque resume de
qué trata la ficha.

**Paso 3 — Convertir las fichas en números.** Cada ficha se convierte con
TF-IDF igual que antes (palabras + pedacitos de letras) y todo se guarda en
`corpus_asistente.joblib`.

**Paso 4 — Buscar.** Cuando llega una pregunta, también se convierte en
números y se compara con las 39 fichas usando la **similitud coseno**, que
mide qué tan parecidas son (más alto = más parecida).
- Si la mejor ficha se parece lo suficiente (≥ 0.25), responde **con el texto
  de esa ficha** y dice de qué documento salió.
- Si no se parece a nada: *"No tengo ese dato y prefiero no inventarlo"*.

**Paso 5 — Examen.** Hice 22 preguntas de prueba
(`preguntas_recuperacion.csv`) y revisé si la ficha encontrada era del
documento correcto: **22 de 22**.

```
entrenar_asistente.py
  ├─ preguntas_comprador.csv → clasificador → modelo_asistente.joblib  (el oído)
  └─ corpus/*.md → 39 fichas → índice      → corpus_asistente.joblib (el archivero)
```

### 4.5 ¿Por qué "RAG ligero" y no un LLM?
- **RAG** = *Recuperar* información y luego *Generar* una respuesta con un
  modelo de lenguaje (LLM, como ChatGPT).
- Yo hago **solo la R**: recupero la ficha y la muestro **tal cual**. No hay
  un LLM que la reescriba.
- **Ventajas:** no inventa, es rápido, no necesita GPU ni pagar una API y se
  puede medir (79 % y 22/22).
- **Mejora futura:** pasarle las fichas a un LLM pequeño para que redacte más
  natural. Eso ya sería RAG completo.

### 4.6 Cómo se mejora con el uso
Cada pregunta se guarda en **Consultas al asistente** (admin), con lo que
entendió el bot. Si alguna frase se clasificó mal, se agrega al CSV con la
intención correcta y se vuelve a correr `entrenar_asistente.py`.

---

## 5. Patrones de diseño (explicados fácil)

Un **patrón de diseño** es una "receta" conocida para resolver un problema
que se repite al programar. Para cada uno: **qué es (con un ejemplo de la vida
diaria)**, **dónde lo usé** y **qué problema me evitó**.

### 1. Strategy (Estrategia)
- **Qué es:** tener varias formas de hacer la misma tarea, cada una en su
  propia clase, y escoger cuál usar según el caso.
- **Ejemplo diario:** para llegar a un lugar puedes ir en moto, en camioneta
  o en camioneta dedicada. La tarea ("llevar el arreglo") es la misma; cambia
  la forma.
- **Dónde:** `traslados/cuidados.py`. La clase base `NivelDeCuidado` tiene el
  método `planear()`, y `CuidadoEstandar`, `CuidadoFragil` y
  `CuidadoEspecial` lo hacen a su manera (vehículo, empaque, minutos y costo).
  También en el diccionario `MANEJADORES` del asistente (un encargado por intención).
- **Qué me evitó:** un `if nivel == "fragil" ... elif ... elif ...` enorme.
  Cuando agregué el nivel **especial**, solo creé una clase nueva, sin tocar
  lo demás.

### 2. Factory (Fábrica)
- **Qué es:** una función que **crea el objeto correcto** a partir de un
  nombre.
- **Ejemplo diario:** en una cafetería pides "un capuchino" y no tienes que
  saber prepararlo; la barra te lo da.
- **Dónde:** `crear_cuidado("fragil")` te da un `CuidadoFragil()`;
  `obtener_recomendador("arbol")` carga el modelo correcto.
- **Qué me evitó:** que la vista tenga que saber qué clase crear. Solo pasa el
  texto que llegó en el JSON.
- **Strategy + Factory juntos:** `crear_cuidado(nivel).planear(arreglo)`. La
  fábrica elige la estrategia y la estrategia hace el trabajo.

### 3. Adapter (Adaptador)
- **Qué es:** un "traductor" entre dos piezas que hablan distinto.
- **Ejemplo diario:** el adaptador del cargador para enchufes de otro país.
- **Dónde:** `RecomendadorSklearn` en `recomendador.py`. scikit-learn
  responde con tablas de números (`predict_proba`, `classes_`) y el adaptador
  lo traduce a algo que mi sistema entiende: nivel, ranking, motivo y proceso.
  Lo mismo hacen `InterpreteSklearn` y `BuscadorCorpus` en el asistente, y
  `UbicacionService` (sobre el GPS) en Flutter.
- **Qué me evitó:** si mañana cambio el árbol por una red neuronal, **solo
  cambio el adaptador**. La vista y la app no se enteran.

### 4. Facade (Fachada)
- **Qué es:** una "ventanilla única" que esconde un proceso complicado.
- **Ejemplo diario:** en el restaurante le pides al mesero y él habla con la
  cocina, la caja y la barra. Tú no.
- **Dónde:** `ubicacion.py` → `calcular_traslado(direccion, origen)`. Por
  dentro llama a **3 servicios de internet**: Nominatim (dirección →
  coordenadas), OSRM (distancia por carretera) y Open-Meteo (clima). También
  calcula la zona y la hora.
- **Qué me evitó:** que la vista tenga que hablar con 3 APIs. Hace **una sola
  llamada** y recibe todo listo.
- **Adapter vs. Facade:** el Adapter **traduce** una pieza; la Facade
  **simplifica varias** detrás de una puerta.

### 5. Singleton (una sola instancia, con `lru_cache`)
- **Qué es:** asegurar que de algo exista **solo uno** y reutilizarlo.
- **Ejemplo diario:** sacas el libro de recetas del librero una vez y lo
  dejas en la mesa, en lugar de ir por él en cada receta.
- **Dónde:** `@lru_cache` en `obtener_recomendador()` y `obtener_asistente()`.
- **Qué me evitó:** cargar el archivo `.joblib` del disco **en cada
  petición**, que sería lento. Se carga una vez y se reutiliza. También evita
  repetir consultas de mapas y clima por la misma dirección.

### 6. Repository (Repositorio)
- **Qué es:** un solo lugar encargado de **ir por los datos**. Los demás le
  piden y no saben de dónde vienen.
- **Ejemplo diario:** el bibliotecario. Le pides un libro y no te importa en
  qué estante está.
- **Dónde:** en el backend, `repositorio.py` (`RepositorioTienda`):
  `envio_por_folio()` y `buscar_arreglos()` para el asistente. En Flutter,
  `ApiService`, que es **el único archivo que hace peticiones HTTP**.
- **Qué me evitó:** que el asistente esté amarrado a la base de datos (se
  puede probar con datos falsos) y que las pantallas de Flutter tengan URLs y
  JSON regados por todos lados.

### 7. DTO (Objeto de Transferencia de Datos)
- **Qué es:** una "caja con etiquetas" que lleva datos de una capa a otra.
- **Ejemplo diario:** un formulario con campos fijos. Todos saben qué va en
  cada casilla.
- **Dónde:** las `@dataclass` `ResultadoRecomendacion`, `Sugerencia`,
  `RespuestaAsistente`, `Interpretacion` y `Fragmento`. En Flutter, las clases
  `Recomendacion`, `Arreglo`… con `fromJson`.
- **Qué me evitó:** pasar diccionarios sueltos donde una llave mal escrita
  rompe todo sin avisar.

### 8. Specification / Reglas del negocio
- **Qué es:** poner las reglas del negocio en un lugar aparte, como funciones
  que dicen "sí se puede / no se puede, y por qué".
- **Ejemplo diario:** el reglamento del gimnasio. El entrenador te sugiere un
  ejercicio, pero el reglamento manda.
- **Dónde:** `reglas.py` → `razon_imposible(nivel, arreglo)`. Por ejemplo:
  "lleva florero de vidrio; en moto se puede romper".
- **Qué me evitó:** mezclar lo que el **modelo cree** con lo que el **negocio
  exige**. Además, la razón llega a la app y el usuario ve **por qué** se
  corrigió.

### 9. Front Controller y MTV (lo que ya trae Django)
- **Front Controller:** todas las peticiones entran por **una sola puerta**
  (`urls.py`), que decide qué vista atiende cada URL. Es como la recepción de
  un hospital que te manda al consultorio correcto.
- **MTV (el MVC de Django):** **Model** (`models.py`, los datos), **Template**
  (`recomendar.html`, lo que se ve) y **View** (`views.py`, la lógica de cada
  petición). Cada cosa en su lugar.
- **Vista delgada:** mis vistas solo **validan, delegan y responden**. No
  deciden nada; eso lo hacen el recomendador, las reglas y las estrategias.

### 10. Inyección de dependencias
- **Qué es:** en lugar de que una clase cree lo que necesita, **se lo pasan
  desde fuera**.
- **Ejemplo diario:** a un chef le das los ingredientes, así puedes cambiarlos
  sin cambiar al chef.
- **Dónde:** `Asistente(interprete, buscador)`; la vista le pasa el
  `RepositorioTienda()`; en Flutter, `ApiService(config, cliente:)`.
- **Qué me evitó:** en las pruebas paso piezas falsas (`MockClient`, un
  repositorio de prueba) sin tocar el código real.

### 11. Patrones del lado de la app (Flutter)
- **Provider (estado global):** comparte con todas las pantallas la URL del
  servidor y los servicios. Si cambias la URL en Ajustes, el catálogo se
  entera solo.
- **setState (estado local):** cada pantalla controla lo suyo: "cargando",
  "error" o "datos".
- **Composición de widgets:** piezas reutilizables como `ResumenRecomendacion`
  y `ChipNivel`. Por ejemplo, la pantalla de Resultado y la de Rastrear usan
  la misma pieza.
- **Command (ligero):** el asistente manda "acciones" (`ver_folio`,
  `programar_envio`) y la app decide qué pantalla abrir.

### Resumen para decir en 20 segundos
> "Usé **Strategy** para los niveles de cuidado, con una **Factory** que crea
> el correcto. Un **Adapter** traduce el modelo de scikit-learn a mi sistema;
> una **Facade** esconde las 3 APIs de mapas y clima. Con **lru_cache** cargo
> el modelo una sola vez (**Singleton**). El **Repository** centraliza el
> acceso a datos, los **DTO** fijan qué viaja entre capas y las **reglas**
> corrigen al modelo. Todo dentro del **MTV** de Django con **Front
> Controller**."

---

## 6. La app Flutter

- **Pantallas:** Inicio (barra inferior con `IndexedStack`: Catálogo, Rastrear,
  Asistente, Ajustes; conserva el estado de cada pestaña) → Catálogo → Detalle
  → Formulario → Resultado; Consulta por folio; Asistente (chat); Ajustes (URL del backend).
- **Estado:** `provider` para lo global (`Config` como `ChangeNotifier` con la
  URL guardada en `shared_preferences`, `ApiService` y `UbicacionService`) y
  `setState` para lo local (cargando, error, datos).
- **Red:** `ApiService` centraliza timeouts (10 s; 20 s para mapas y clima),
  errores de red y errores del backend con `ApiException`.
- **GPS:** `geolocator` manda la ubicación del celular como origen del traslado.
- **Navegación:** imperativa con `Navigator.push(MaterialPageRoute)`.
- **Widgets reutilizables:** `ResumenRecomendacion` se usa en Resultado y en
  Consulta por folio, sin duplicar código. Además hay `ChipNivel`,
  `ListaProceso`, `TarjetaTraslado`, etc.
- **Conexión:** el emulador usa `10.0.2.2:8000`; un celular físico usa la IP de
  la PC con `runserver 0.0.0.0:8000`.

---

## 7. Respuestas directas a las preguntas "trampa"

### ¿Usaste RAG o un LLM?
> **No usé un LLM** (ni GPT, ni Llama, ni un modelo de lenguaje afinado). Usé
> **recuperación**, la parte "R" de RAG: un índice TF-IDF sobre mis
> documentos y búsqueda por similitud coseno. Lo honesto es llamarlo **"RAG
> ligero" o "recuperación extractiva"**: en un RAG completo, el fragmento
> recuperado se le da a un LLM para que **redacte** la respuesta. En mi
> proyecto, el bot **devuelve el fragmento tal cual y cita la fuente**. No hay
> generación de texto, así que **no puede alucinar** políticas. Las respuestas
> de rastreo y de catálogo salen de la **base de datos real**.

Si pregunta "¿por qué no un LLM?": hubiera sido lento en el laboratorio, con
costo o hardware de GPU, riesgo de inventar datos (decir un nivel o un precio
falso) y difícil de evaluar. El clasificador + recuperación cubre las 8
intenciones del comprador con respuestas verificables y medibles (0.79 y
22/22). **Mejora futura:** usar los fragmentos recuperados como contexto de un
LLM pequeño para redactar más natural. Eso sería RAG completo.

### ¿Red neuronal o random forest?
> **Ninguno de los dos.** El recomendador usa un **árbol de decisión**
> (`DecisionTreeClassifier`) y el asistente usa **regresión logística**.

- ¿Por qué un árbol y no un random forest? Es **interpretable** (se pueden
  seguir las decisiones y ver `feature_importances_`), es **ligero** (19 KB),
  responde en milisegundos y, con ruido en los datos, las **reglas** cubren
  los errores. Un bosque ganaría unos puntos de exactitud a costa de ser una
  "caja más negra". Un random forest es **muchos árboles** entrenados con
  muestras aleatorias que votan.
- ¿Por qué no una red neuronal? Con 3000 filas tabulares, una red no tiene
  ventaja. Necesita escalar datos, más ajuste y es menos explicable.
- El **ejemplo de clase del profesor** (`referencia/plataforma-entregas`) sí
  tenía `modelo_bosque` y `modelo_red`. Ese no es tu código. Tu diseño con
  **Adapter** permite cambiar a cualquiera de ellos registrando otro archivo
  en el dict `MODELOS`, sin tocar la vista.

### ¿Es aprendizaje supervisado?
Sí, los dos modelos son **clasificación supervisada** con etiquetas: nivel
e intención. El índice del corpus **no** es aprendizaje supervisado:
es una representación vectorial para buscar.

### ¿Qué es `predict_proba`?
Devuelve la probabilidad de cada clase. En un árbol, es la proporción de
clases en la hoja donde cae el ejemplo. Se usa para hacer el **ranking** que
luego filtran las reglas.

---

## 8. Números para memorizar

| Dato | Valor |
|---|---|
| Filas del dataset de traslado | 3000 (estándar 1867 / frágil 847 / especial 286) |
| Features del recomendador | 15 (10 numéricas + 5 categóricas) |
| Exactitud del árbol de traslado | **0.80** (prueba 20 %) |
| Árbol de traslado | max_depth 8, min_samples_leaf 5 → 81 hojas, 18.9 KB |
| Variable más importante | `florero_vidrio` (0.33), después `peso_kg` (0.23) |
| Frases del asistente | 344, 8 intenciones |
| Exactitud del clasificador | **0.791** (prueba 25 %) |
| Corpus | 8 documentos → 39 fragmentos; recuperación top-1 **22/22** |
| Umbrales del asistente | intención < 0.30 → no_entendido; corpus < 0.25 → "no tengo el dato"; ≥ 0.75 → usa el corpus |
| Catálogo | 15 arreglos |
| Pruebas automáticas | **39**, todas pasan (`python manage.py test traslados`) |
| Folio | 8 caracteres hex en mayúsculas (`uuid4`) |

---

## 9. Preguntas probables (practica en voz alta)

**Arquitectura**
1. *¿Por qué Django y Flutter separados?* Por la separación de
   responsabilidades: el modelo y las reglas viven en un solo lugar (el
   servidor) y la app, la web y `curl` usan la misma API.
2. *¿Dónde se entrena el modelo?* Fuera de Django, con scripts en
   `dataset-floristeria/`. Django solo hace `joblib.load` una vez, con
   `lru_cache`.
3. *¿Qué pasa si borro el `.joblib`?* La API responde 503 con un mensaje
   claro.
4. *¿Cómo se comunican?* HTTP con JSON. `ApiService` en Flutter y
   `JsonResponse` en Django. CORS está abierto solo para desarrollo.
5. *¿Por qué guardar el `Envio`?* Para rastrear por folio y para que el
   asistente pueda explicar la decisión después, sin recalcularla.

**Modelo**
6. *¿Por qué OneHotEncoder?* Porque scikit-learn necesita números y las
   categorías no tienen orden.
7. *¿Por qué estratificar?* Para que el 20 % de prueba tenga la misma
   proporción de clases. `especial` es minoritaria (9.5 %).
8. *¿Qué es sobreajuste y cómo lo evitaste?* Es cuando el modelo memoriza el
   entrenamiento y falla con datos nuevos. Lo evité con `max_depth=8`,
   `min_samples_leaf=5` y evaluando con datos que no vio.
9. *¿Qué significan precisión y recall?* Precisión: de lo que predijo como
   frágil, cuánto era frágil. Recall: de lo que era frágil, cuánto detectó.
   F1 es su media armónica.
10. *¿Por qué el modelo se equivoca a propósito?* Porque la etiqueta del
    dataset usa otra lógica que las reglas y tiene ruido. Así se demuestra que
    las reglas protegen al negocio.
11. *Si el modelo dice estándar y no se puede, ¿qué pasa?* Se recorre el
    ranking y gana el siguiente nivel posible. Como los niveles están
    ordenados, casi siempre **sube** el cuidado. Si ninguno pasa: `especial`.

**Asistente**
12. *¿Cómo sabe qué quiere el usuario?* Con el clasificador de intenciones
    (TF-IDF + regresión logística).
13. *¿Cómo evita inventar?* Usa umbrales de confianza y de similitud, toma los
    datos reales de la BD, cita la fuente y no decide niveles.
14. *¿Cómo recuerda el folio?* La app guarda `_folioContexto` y lo manda como
    `folio_contexto`. El servidor no tiene sesión.
15. *¿Cómo lo mejorarías?* Con la bitácora `ConsultaAsistente` → agregar
    frases reales al CSV → reentrenar. Más adelante, un LLM sobre los
    fragmentos (RAG completo).

**Patrones**
16. *Dame un ejemplo de Strategy y por qué.* `cuidados.py`: agregar
    `especial` fue una clase nueva + una entrada en `CUIDADOS`, sin tocar la
    vista (principio abierto/cerrado).
17. *¿Diferencia entre Adapter y Facade?* El Adapter **traduce una
    interfaz** a otra (scikit-learn → `RecomendadorIA`). La Facade
    **simplifica varias** detrás de una sola llamada (3 APIs →
    `calcular_traslado`).

**Debilidades (si te las pregunta, reconócelas con calma)**
- Los datos son **sintéticos**; con datos reales habría que reentrenar.
- Seguridad de desarrollo: `ALLOWED_HOSTS=["*"]`, CORS abierto,
  `csrf_exempt` en la API, sin autenticación, SQLite. Para producción:
  tokens/JWT, PostgreSQL, HTTPS y CORS restringido.
- Depende de internet para mapas y clima (si falla → 503; las pruebas usan
  `unittest.mock`).

---

## 10. Glosario de 1 línea

- **Pipeline:** une el preprocesamiento y el modelo en un solo objeto.
- **ColumnTransformer:** aplica una transformación distinta por columna.
- **TF-IDF:** frecuencia del término × rareza en el conjunto.
- **Similitud coseno:** qué tan "en la misma dirección" están dos vectores (0 a 1).
- **Chunking:** partir documentos en fragmentos para buscarlos.
- **joblib:** serializa el modelo entrenado a disco.
- **lru_cache:** guarda el resultado de una función para no repetir el trabajo.
- **Exactitud (accuracy):** aciertos / total.
- **Stratify:** mantiene la proporción de clases al dividir los datos.

---

## 11. Cómo presentar (9–10 minutos)

**Antes de entrar:** abre el servidor (`python manage.py runserver
0.0.0.0:8000`), el emulador con la app, el admin en el navegador y un folio ya
creado a la mano.

| Min | Qué dices / haces |
|---|---|
| 0–1 | **Problema:** "Una florería pierde arreglos por trasladarlos mal y los clientes no saben dónde va su pedido". Di tu respuesta de 30 segundos (sección 1). |
| 1–3 | **Arquitectura:** muestra el diagrama de la sección 2.2. Recalca el entrenamiento offline, el `.joblib` en el servidor y que Flutter solo consume JSON. |
| 3–5 | **Demo del recomendador:** Catálogo → arreglo → dirección → *Ver ruta y clima* → *Recomendar*. Señala el nivel, el **ranking**, el **proceso de 6 pasos** y el folio. Si puedes, muestra un caso **corregido por reglas** (`docs/caso_correccion.md` o `arreglo.json` con curl). |
| 5–6 | **Cómo lo entrené:** dataset sintético con ruido → Pipeline (OneHot + árbol, profundidad 8) → 0.80. Explica por qué el modelo + las reglas es mejor que solo el modelo. |
| 6–8 | **Demo del asistente:** "hola" → "dónde está mi pedido XXXXXXXX" → "¿y por qué salió frágil?" (contexto) → "¿entregan en domingo?" (corpus con fuente) → "rosas de menos de 800" (catálogo). Termina con algo fuera de tema para que se vea que no inventa. |
| 8–9 | **Patrones:** Strategy, Factory, Adapter, Facade, Repository y Singleton por caché. Abre `cuidados.py` y `recomendador.py` como ejemplos. |
| 9–10 | **Cierre:** métricas (0.80 del árbol; 0.79 y 22/22 del asistente), 39 pruebas en verde, limitaciones y mejoras (datos reales, RAG completo con un LLM, autenticación). |

**Consejos:**
- Si no sabes algo: "Eso no lo implementé, pero lo haría así…". Nunca
  inventes.
- Cuando expliques el código, abre el archivo y señala la línea. Los archivos
  clave son `recomendador.py`, `reglas.py`, `cuidados.py` y `asistente.py`.
- Repite la idea central: **"el modelo sugiere, las reglas del negocio deciden
  qué es seguro, y el asistente explica, pero no decide"**.

### Checklist de último momento
- [ ] `python manage.py test traslados` → 39 OK.
- [ ] El servidor corre y la app conecta (la URL está en Ajustes).
- [ ] Hay internet (mapas y clima).
- [ ] Un folio válido anotado.
- [ ] Puedes explicar sin ver: el Pipeline, el recorrido del ranking, TF-IDF, la similitud coseno y la diferencia entre RAG y LLM.
