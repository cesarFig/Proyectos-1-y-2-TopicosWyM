# Guía de estudio — Proyecto Floristería (Proyectos 1 y 2)

Matrícula 22121299 · Dominio: Floristería · El recomendador decide el
**nivel de cuidado en traslado**: estándar, frágil o especial.

Cómo usar esta guía:
1. Lee las secciones 1 a 9 en orden; cada una cierra con **"Lo que debes poder decir"**.
2. Memoriza la **tabla de números** (sección 10).
3. Contesta la **autoevaluación** (sección 12) sin ver las respuestas; luego revísalas.
4. Ensaya la **demo** (sección 13) en voz alta, con la app abierta.

---

## 1. La idea del proyecto en 30 segundos

Una florería necesita saber **cómo trasladar cada arreglo** para que llegue
bien. El sistema recibe el arreglo y la dirección del cliente, calcula todo lo
demás (medidas, distancia, clima) y recomienda:

| Nivel | Vehículo | Empaque | Costo extra |
|---|---|---|---|
| **Estándar** | Moto con caja | Papel kraft | $0 |
| **Frágil** | Camioneta con clima | Caja rígida o base antiderrapante | $80 |
| **Especial** | Camioneta dedicada, 2 repartidores | Anclajes y cubierta, entrega en mano | $180 |

Cada envío se guarda con un **folio** que se puede rastrear. Un **asistente
(chatbot)** responde dudas del comprador.

**Dos inteligencias artificiales con papeles distintos:**

| | Recomendador (Proyecto 1) | Asistente (Proyecto 2) |
|---|---|---|
| Analogía | El jefe de envíos | La recepcionista |
| Recibe | 15 datos del arreglo y del viaje | Una frase del cliente |
| Aprendió de | 3,000 envíos sintéticos | 346 frases escritas a mano |
| Modelo | Árbol de decisión + reglas | Clasificador de intenciones + RAG ligero |
| ¿Decide el nivel? | **Sí** | **No**: lo explica o manda al recomendador |

**Lo que debes poder decir:**
> "El recomendador decide el nivel de cuidado con un árbol de decisión y
> reglas del negocio. El asistente entiende qué quiere el comprador y le da
> información real, pero nunca decide el nivel."

---

## 2. Arquitectura

```
App Flutter (cliente)  ──HTTP/JSON──▶  Django (1 proceso, 1 base SQLite)
  pantallas                                app "traslados"
  ApiService (único con HTTP)               views.py (vistas delgadas)
  UbicacionService (GPS)                    recomendador.py · reglas.py · cuidados.py
                                            estimador.py · ubicacion.py
                                            asistente.py · repositorio.py
                                            models.py · modelo/*.joblib
                                                 │
                         Nominatim · OSRM · Open-Meteo · ip-api (servicios externos)
```

- **Es un monolito modular con API**: un solo Django, una sola base, código
  separado por responsabilidad.
- **Cliente-servidor**: Flutter solo habla por HTTP. Los `.joblib` viven solo
  en el servidor.
- **No es microservicios**: no hay varios servicios, cada uno con su base,
  comunicándose por red.

**¿Por qué no microservicios?** Equipo de una persona, poca carga, y los
microservicios agregan red, fallos parciales, varias bases e infraestructura.
Como los módulos están separados (el asistente solo toma datos por un
Repository), se podrían sacar a un servicio después.

**Lo que debes poder decir:**
> "Es un monolito modular conectado por API: un Django con una base SQLite y
> una app Flutter que solo consume JSON. Los modelos nunca van al celular."

---

## 3. El catálogo

| Qué | Dónde |
|---|---|
| Modelo de datos `Arreglo` (nombre, tipo, flores, tallos, medidas, vidrio, agua, precio, descripción, `imagen_url`) | `floreria/traslados/models.py` |
| 15 arreglos iniciales | `traslados/fixtures/arreglos.json` (`python manage.py loaddata arreglos`) |
| Fotos | Se pegan en el admin (campo "URL de la imagen"); sin foto → placeholder |
| Listado y búsqueda | `GET /traslados/api/arreglos/?q=rosa` |
| Detalle | `GET /traslados/api/arreglos/<id>/` (404 en JSON si no existe) |
| Pantallas | `catalogo_screen.dart` (lupa, categorías, cuadrícula) y `detalle_screen.dart` |

**Lo que debes poder decir:**
> "El catálogo vive en la base de Django, se administra desde el admin y la app
> lo consume por dos endpoints JSON."

---

## 4. Cómo se entrenó el recomendador

**Archivos:** `dataset-floristeria/generar_dataset.py` y `entrenar_arbol.py`.

1. **Dataset sintético**: 3,000 traslados con numpy (semilla 42). No había
   datos reales.
2. **15 variables de entrada**
   - 10 numéricas: distancia, peso, altura, ancho, tallos, florero de vidrio
     (0/1), agua (0/1), temperatura, valor y hora.
   - 5 de texto: tipo de arreglo, flor principal, flor secundaria, zona y clima.
3. **Etiqueta** (dos puntajes con ruido gaussiano):
   - Riesgo: vidrio ×1.5 + agua + altura > 75 + flor delicada + secundaria
     delicada ×0.7 + calor > 29 °C + zona rural + lluvia ×0.5 − maceta ×0.5.
     Si llega a **2.5 → frágil**.
   - Tamaño/valor: valor > $2,800 ×1.4 + altura > 100 ×1.2 + peso > 8 ×1.2 +
     distancia > 45 ×0.8 + corona ×0.5. Si llega a **1.8 → especial**.
   - Resultado: 1,867 estándar · 847 frágil · 286 especial.
4. **A propósito, la etiqueta NO es igual a las reglas**: así el modelo a veces
   se equivoca y las reglas lo corrigen.
5. **Pipeline (igual que en clase)**:
   ```
   ColumnTransformer:
     numéricas → passthrough
     texto     → OneHotEncoder(handle_unknown="ignore")
   DecisionTreeClassifier(max_depth=8, min_samples_leaf=5)
   ```
6. **Evaluación**: 80/20 estratificado → **exactitud ≈ 0.80**.
7. **Guardado**: `joblib.dump` → `floreria/traslados/modelo/modelo_cuidado.joblib`.
   Se entrena fuera de Django; el servidor solo lo carga.

### "¿Cuáles son los pesos?"
Un árbol **no tiene pesos**: aprende **cortes** (preguntas sí/no como
"¿peso ≤ 6.36?"). Lo que sí se mide es la **importancia** de cada variable:

| Variable | Importancia |
|---|---|
| Florero de vidrio | 33 % |
| Peso | 23 % |
| Valor | 14 % |
| Temperatura | 6 % |
| Agua | 6 % |
| Altura | 5 % |
| Distancia | 3 % |

El árbol tiene **profundidad 8 y 81 hojas**. Los "pesos" (1.5, 1, 0.7…) solo
existieron al **crear** el dataset.

**Lo que debes poder decir:**
> "Generé 3,000 envíos sintéticos, entrené un árbol de decisión con
> OneHotEncoder en un Pipeline, obtuve 0.80 de exactitud y lo guardé en un
> .joblib. Las variables más importantes son el vidrio, el peso y el valor."

---

## 5. Cómo funciona el recomendador

**Endpoint:** `POST /traslados/api/recomendar/` → `views.recomendar`

| Paso | Qué pasa | Archivo |
|---|---|---|
| 1 | Valida el JSON (números, hora 7–21, opciones válidas) → 400 si falla | `views.py` |
| 1b | Completa las medidas (altura, ancho aprox., peso, valor) con fórmulas | `estimador.py` |
| 1c | Completa el traslado: dirección → coordenadas (Nominatim), distancia por carretera desde tu **ubicación en tiempo real** (OSRM), zona, hora de hoy y clima (Open-Meteo) | `ubicacion.py` |
| 2 | El modelo da probabilidades (`predict_proba`) | `recomendador.py` |
| 3 | Ranking de mayor a menor (en empate, primero el de menos cuidado) | `recomendador.py` |
| 4 | Las reglas descartan lo imposible, con su razón | `reglas.py` |
| 5 | Se elige el primer nivel posible; si no era el preferido → `corregido_por_reglas` | `recomendador.py` |
| 6 | La estrategia arma el plan (minutos, vehículo, empaque, costo) | `cuidados.py` |
| 7 | Se guarda el `Envio` con folio y se responde 201 | `views.py`, `models.py` |

### Reglas del negocio (`reglas.py`)
- **Estándar NO** si: > 80 cm, > 5 kg, > 25 km o > $2,500; lleva florero de
  vidrio; tiene flor delicada con > 30 °C y > 10 km; lleva agua a zona rural.
- **Frágil NO** si: > 110 cm, > 10 kg, > 60 km o > $5,000; es un jarrón de
  vidrio de > 85 cm.
- **Especial**: límites amplios; es el respaldo si nada pasa.

### Ubicación (origen)
1. GPS del dispositivo, seguido en vivo.
2. Sin GPS → ubicación aproximada por IP (ip-api / ipwho.is).
3. Último respaldo → ubicación fija de `settings.py`.

### Ejemplos para defender (`docs/caso_correccion.md`)
- Girasol + hortensia, 15 km, 32 °C → el modelo dice **estándar (86 %)**; la
  regla de flor delicada con calor lo corrige a **frágil**.
- Jarrón alto de rosas (90 cm, vidrio) → el modelo dice **frágil**; la regla
  del jarrón > 85 cm lo sube a **especial**.

**Lo que debes poder decir:**
> "El modelo sugiere, las reglas deciden. El recomendador recorre el ranking
> de probabilidades y se queda con el primer nivel que las reglas permiten;
> luego la estrategia de ese nivel arma el plan y se guarda con un folio."

---

## 6. Rastrear folio

- **Folio**: `uuid4().hex[:8].upper()` → 8 caracteres hexadecimales, por
  ejemplo `B326E069`; único en la base.
- **Endpoint**: `GET /traslados/api/envios/<folio>/` (404 en JSON si no existe).
- **Pantalla** (`consulta_folio_screen.dart`): folio en 8 casillas → comprobante
  con línea de tiempo: 01 registrado → 02 nivel (y si se corrigió) → 03 ruta y
  clima → 04 plan. Al final, el detalle del modelo, plegable.
- **Desde dónde se abre**: pestaña Rastrear, botón "Rastrear este folio" del
  resultado, o botón "Ver seguimiento" del chat.
- **No recalcula nada**: muestra la decisión tal como se guardó.

**Lo que debes poder decir:**
> "Cada recomendación se guarda como un Envio con un folio único; rastrear es
> consultar ese registro por folio, sin volver a calcular."

---

## 7. El asistente (Proyecto 2)

### Enfoque: híbrido
1. **Clasificador de intenciones** → qué quiere el comprador.
2. **RAG ligero** → busca la respuesta en documentos de la florería.

**No usa LLM ni API comercial.** Todo se entrenó con datos propios.

### Entrenamiento (`dataset-floristeria/asistente/entrenar_asistente.py`)
- **Dataset**: `preguntas_comprador.csv`, **346 frases** escritas a mano en
  **8 intenciones**: saludo, agradecimiento, rastreo_folio, pregunta_nivel,
  recomendar_cuidado, buscar_producto, informacion, fuera_dominio.
- **Modelo**:
  ```
  FeatureUnion(TF-IDF de palabras 1-2, TF-IDF de caracteres 2-5)
  → LogisticRegression(C=8, class_weight="balanced")
  ```
  Los n-gramas de caracteres toleran faltas de ortografía.
- **Evaluación**: 75/25 estratificado → **exactitud ≈ 0.79**.
- **Artefacto**: `modelo_asistente.joblib`.

**Aquí sí hay pesos** (regresión logística, uno por palabra e intención):

| Intención | Palabras con más peso |
|---|---|
| saludo | hola (2.7), saludos, buenas |
| agradecimiento | gracias (3.0), adiós |
| rastreo_folio | mi (2.4), pedido, folio |
| pregunta_nivel | por qué (2.9), frágil |
| buscar_producto | tienen (2.4), busco |
| informacion | entregan, cuánto, cómo |

### Corpus y RAG
- **Corpus**: 8 documentos en `dataset-floristeria/asistente/corpus/`
  (horarios, niveles, reglas, cómo decide el recomendador, zonas, folios,
  cuidado de flores, garantía), partidos por `##` en **39 fragmentos**.
- **Índice**: TF-IDF (palabras + caracteres) → `corpus_asistente.joblib`.
- **Búsqueda**: similitud de coseno; se devuelve el fragmento más parecido
  **con su fuente**. Si la similitud es < 0.25 → "no tengo ese dato".
- **Métrica**: el documento correcto sale primero en **22/22** preguntas.
- **"Ligero"** = recupera y entrega el texto tal cual, **sin LLM que redacte**.
  Por eso no alucina.

### Cómo responde (`POST /traslados/api/asistente/`)
1. Valida el mensaje (no vacío, ≤ 500 caracteres).
2. `obtener_asistente()` carga los dos `.joblib` **una sola vez**.
3. `InterpreteSklearn` → intención + confianza.
4. Protecciones: confianza < 0.30 → `no_entendido` (no adivina); si trae
   folio → rastreo; si duda pero el corpus coincide mucho → información.
5. El manejador de la intención responde:

| Intención | Respuesta |
|---|---|
| rastreo_folio | Busca el Envio real por el Repository |
| pregunta_nivel | Explica la decisión **guardada** (preferido, regla, plan) |
| recomendar_cuidado | "El nivel no lo decido yo" + botones al recomendador |
| buscar_producto | Extrae flores, tipo y precio y consulta el catálogo |
| informacion | RAG: fragmento del corpus + fuente |
| fuera_dominio | Redirige amablemente |

6. Recuerda el último folio (`folio_contexto`) para preguntas de seguimiento.
7. Guarda cada consulta en `ConsultaAsistente` (admin) para mejorar el dataset.

### Corpus vs. dataset vs. datos vivos
| | Para qué |
|---|---|
| `preguntas_comprador.csv` | Entrenar a **entender** qué quieres |
| `corpus/*.md` | **Encontrar la respuesta** de políticas |
| Base de datos (Envio, Arreglo) | **Datos vivos**: tu folio, el catálogo |

**Lo que debes poder decir:**
> "Es híbrido: un clasificador TF-IDF + regresión logística entrenado con 346
> frases propias detecta la intención, y un RAG ligero busca en 8 documentos de
> la florería. No usa LLM, cita la fuente y nunca decide el nivel: explica
> decisiones guardadas o manda al recomendador."

---

## 8. La app Flutter

| Qué | Dónde |
|---|---|
| Objetos con `fromJson` | `lib/models/` (Arreglo, Recomendacion, Traslado, RespuestaAsistente…) |
| Único que usa HTTP (timeouts 10/20 s, errores) | `lib/services/api_service.dart` |
| Único que usa GPS (seguimiento en vivo) | `lib/services/ubicacion_service.dart` |
| Pestañas Catálogo · Rastrear · Asistente · Ajustes | `lib/screens/inicio_screen.dart` (IndexedStack) |
| Flujo Detalle → Formulario → Resultado | `Navigator.push` |
| Estado global (URL del servidor, servicios) | provider en `main.dart` (+ `shared_preferences`) |
| Estado de cada pantalla | `setState` |
| Piezas reutilizables | `lib/widgets/` |
| Diseño (monocromático, PT Serif, esquinas rectas) | `lib/theme.dart` |

En el formulario el usuario **solo elige el arreglo y escribe la dirección**;
lo demás se calcula en el servidor.

**Lo que debes poder decir:**
> "La app solo consume JSON. ApiService es el único que habla HTTP,
> UbicacionService el único que usa el GPS, provider guarda lo global y
> setState lo de cada pantalla."

---

## 9. Patrones de diseño

| Patrón | Dónde | Para qué (una línea) |
|---|---|---|
| **Strategy** | `cuidados.py` (3 niveles); `MANEJADORES` del asistente | Cada opción a su manera; agregar "especial" fue una clase nueva |
| **Factory** | `crear_cuidado()`, `obtener_recomendador()` | La vista pasa un texto y recibe el objeto |
| **Adapter** | `RecomendadorSklearn`, `InterpreteSklearn`, `BuscadorCorpus`, `UbicacionService` | Traduce la salida del modelo o del GPS; cambiar el modelo no rompe nada |
| **Facade** | `calcular_traslado()` | Una llamada en vez de 4 servicios externos |
| **Singleton (caché)** | `@lru_cache` en `obtener_recomendador` / `obtener_asistente` | Los `.joblib` se cargan una vez |
| **Repository** | `repositorio.py`; `api_service.dart` | El asistente no conoce el ORM; las pantallas no conocen HTTP |
| **DTO** | dataclasses (`ResultadoRecomendacion`, `RespuestaAsistente`…); modelos Dart | Datos con forma fija que viajan como JSON |
| **Reglas / Specification** | `reglas.py` | Separar lo que el modelo cree de lo que el negocio exige |
| **Front Controller** | `urls.py` → `views.py` | Una sola portería para todas las peticiones |
| **MVC / MTV** | models · template · views | Datos, presentación y lógica separados |
| **Composición de UI** | `lib/widgets/` | Reutilizar piezas entre pantallas |
| **Estado / navegación** | provider + setState; IndexedStack + Navigator | Lo global vs. lo local; pestañas que no pierden estado |
| **Inyección de dependencias** | `AppFloristeria(api:)`, `ApiService(cliente:)` | Probar con un cliente HTTP falso |

**Frase resumen:**
> "Strategy para los niveles, Factory para crearlos, Adapter para los modelos y
> el GPS, Facade para mapas y clima, Singleton con caché para cargar los
> modelos una vez, Repository para los datos, DTO para los resultados, y en
> Flutter composición de widgets, provider + setState y navegación por pestañas."

---

## 10. Tabla de números (memorízala)

| Dato | Valor |
|---|---|
| Filas del dataset del recomendador | 3,000 (1,867 / 847 / 286) |
| Variables de entrada | 15 (10 numéricas + 5 de texto) |
| Árbol | max_depth 8, min_samples_leaf 5 → 81 hojas |
| Exactitud del recomendador | ≈ 0.80 (prueba 20 %) |
| Variables más importantes | vidrio 33 %, peso 23 %, valor 14 % |
| Frases del asistente | 344 en 8 intenciones |
| Exactitud del asistente | ≈ 0.79 (prueba 25 %) |
| Corpus | 8 documentos, 39 fragmentos |
| Recuperación top-1 | 22/22 |
| Umbral de confianza del asistente | 0.30 |
| Umbral de similitud del corpus | 0.25 |
| Folio | 8 caracteres hex (uuid4) |
| Costos extra | $0 · $80 · $180 |
| Zonas | centro ≤ 8 km · periferia ≤ 25 km · rural > 25 km |
| Horario de entrega | 7 a 21 h, mismo día |

---

## 11. Glosario rápido

- **Pipeline**: cadena de pasos de scikit-learn (preparar datos + modelo) que
  se guarda como un solo objeto.
- **OneHotEncoder**: convierte texto ("rosa", "tulipán") en columnas de 0/1.
- **Árbol de decisión**: modelo que decide con preguntas sí/no aprendidas.
- **predict_proba**: probabilidad que el modelo da a cada clase.
- **joblib / .joblib**: formato para guardar y cargar el modelo entrenado.
- **Exactitud (accuracy)**: % de aciertos en datos que el modelo no vio.
- **stratify**: que el reparto entrenamiento/prueba conserve la proporción de
  cada clase.
- **TF-IDF**: convierte texto en números según qué tan importante es cada
  palabra.
- **Regresión logística**: clasificador que da un peso a cada palabra por
  clase.
- **Intención**: lo que el usuario quiere hacer (rastrear, buscar…).
- **Corpus**: los documentos de la florería que el bot puede consultar.
- **RAG**: buscar en el corpus antes de responder; "ligero" = sin LLM.
- **Similitud de coseno**: qué tan parecidos son dos textos convertidos en
  números.
- **Monolito modular**: una sola aplicación, separada por dentro en módulos.
- **Microservicios**: varios servicios independientes, cada uno con su base,
  que se hablan por red.

---

## 12. Autoevaluación

Contesta en voz alta y luego revisa.

1. ¿Qué decide el recomendador y cuáles son las opciones?
2. ¿Por qué usaste datos sintéticos y por qué la etiqueta no es igual a las reglas?
3. ¿Qué hace el OneHotEncoder en el Pipeline?
4. ¿El árbol tiene pesos? ¿Qué variables importan más?
5. ¿Qué pasa si el modelo prefiere estándar pero el arreglo lleva florero de vidrio?
6. ¿Qué significa una confianza baja en el resultado?
7. ¿De dónde sale la distancia si el celular no da GPS?
8. ¿Cómo se genera el folio y qué hace el rastreo?
9. ¿El asistente usa un LLM? ¿Qué usa?
10. ¿Qué es el corpus, dónde está y qué es el RAG?
11. ¿Por qué el asistente no puede decidir el nivel de cuidado?
12. ¿Qué hace el bot si no está seguro de la intención?
13. ¿Es monolito o microservicios? ¿Por qué?
14. ¿Por qué los `.joblib` no están en la app Flutter?
15. Nombra 5 patrones de diseño con su archivo.

<details>
<summary>Respuestas</summary>

1. El nivel de cuidado en traslado: **estándar, frágil o especial**.
2. No había historial real. La etiqueta es parecida pero no igual a las
   reglas para que el modelo a veces se equivoque y las reglas lo corrijan.
3. Convierte las variables de texto (tipo, flores, zona, clima) en columnas
   de 0/1 que el árbol puede usar.
4. No: tiene cortes sí/no. Las más importantes son vidrio (33 %), peso (23 %)
   y valor (14 %).
5. La regla "lleva florero de vidrio" descarta estándar, y se toma el
   siguiente nivel posible del ranking (normalmente frágil);
   `corregido_por_reglas = true`.
6. Que el nivel final lo impuso una regla y no el modelo (es la probabilidad
   del nivel final, no la del preferido).
7. De la ubicación aproximada por IP de la conexión; si eso falla, de la
   ubicación fija de `settings.py`.
8. `uuid4().hex[:8].upper()`. El rastreo consulta el Envio guardado por folio
   y muestra la línea de tiempo; no recalcula nada.
9. No. Usa un clasificador TF-IDF + regresión logística entrenado con 346
   frases propias, más un RAG ligero.
10. El corpus son 8 documentos de la florería (`dataset-floristeria/asistente/corpus/`,
    39 fragmentos). El RAG busca el fragmento más parecido (TF-IDF + coseno) y
    responde con él, citando la fuente.
11. Porque necesita los 15 datos del arreglo y del viaje, y una frase no los
    trae. Solo explica decisiones guardadas o manda al recomendador.
12. Si la confianza es < 0.30, responde `no_entendido` y pide reformular.
13. Monolito modular con API: un Django, una base SQLite y un cliente Flutter.
    No microservicios por tamaño de equipo y carga; se podría separar después.
14. Para reentrenar sin publicar otra app, no exponer el modelo y no cargar
    scikit-learn en el teléfono.
15. Por ejemplo: Strategy (`cuidados.py`), Factory (`crear_cuidado`), Adapter
    (`RecomendadorSklearn`), Facade (`calcular_traslado`), Repository
    (`repositorio.py` / `api_service.dart`).

</details>

---

## 13. Guion de la demo (5 minutos)

1. **Arranque**: Django con `python manage.py runserver 0.0.0.0:8000`; app en el
   celular con la URL en Ajustes.
2. **Catálogo**: usa la lupa, filtra por categoría y abre "Arreglo Alto de
   Rosas en Jarrón".
3. **Programar envío**: muestra que solo eliges el arreglo y escribes la
   dirección; señala el punto verde "ubicación en tiempo real".
4. **Resultado**: nivel **ESPECIAL**, aviso "el modelo prefería frágil; regla:
   jarrón > 85 cm", ranking de los 3 niveles, plan y **folio**.
5. **Rastrear**: escribe el folio en las 8 casillas y recorre la línea de tiempo.
6. **Asistente**:
   - "hola" → saludo.
   - "dónde está mi pedido FOLIO" → tarjeta del envío.
   - "¿por qué salió especial?" → explica la regla (usa el folio anterior).
   - "¿tienen orquídeas?" → tarjetas del catálogo.
   - "¿cuánto cuesta el envío frágil?" → respuesta del corpus con fuente.
   - "mi corona va frágil?" → "no lo decido yo" + botones.
   - "receta de pastel" → fuera de tema.
7. **Admin**: Envíos (con nivel, preferido, corregido) y Consultas al asistente.

---

## 14. Checklist antes de presentar

- [ ] Puedo explicar la diferencia entre recomendador y asistente.
- [ ] Sé cómo se generó el dataset y por qué no es igual a las reglas.
- [ ] Sé que el árbol no tiene pesos, pero sí importancias (vidrio, peso, valor).
- [ ] Puedo recitar las reglas de estándar y frágil.
- [ ] Sé explicar el ejemplo girasol + hortensia y el del jarrón.
- [ ] Sé qué es el corpus, dónde está y qué es el RAG ligero.
- [ ] Puedo decir por qué no usé LLM.
- [ ] Puedo explicar monolito modular vs. microservicios.
- [ ] Puedo nombrar 5 patrones con su archivo.
- [ ] Probé la demo completa en el celular.

**Documentos de apoyo:** `docs/analisis_patrones.md`, `docs/caso_correccion.md`,
`docs/comparacion.md`, `docs/proyecto2/nota_asistente.md`, `GUIA_COMANDOS.txt`.
