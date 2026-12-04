# Análisis de patrones — Proyecto 1 Floristería (matrícula 22121299)

Rutas relativas a `proyecto-floristeria/`. Cada patrón indica dónde está en el
código y qué problema evita.

## Backend (Django)

| Patrón | Dónde está | Qué problema evita |
|---|---|---|
| **Strategy** | `floreria/traslados/cuidados.py`: la clase abstracta `NivelDeCuidado.planear()` con `CuidadoEstandar`, `CuidadoFragil` y `CuidadoEspecial`. | Sin él, la vista tendría un `if nivel == "fragil": … else: …` con velocidades, vehículos, empaques y costos mezclados. Cada nivel encapsula su forma de planear. El tercer nivel, "especial", se agregó con una clase nueva (`CuidadoEspecial`) y una entrada en `CUIDADOS`, sin tocar la vista ni el recomendador. |
| **Factory** (método fábrica simple) | `cuidados.py`: el dict `CUIDADOS` y `crear_cuidado(nombre)`. `recomendador.py`: el dict `MODELOS` y `obtener_recomendador(clave)`. | Quien usa un nivel o un modelo no hace `CuidadoFragil()` ni `joblib.load(...)` a mano. Pasa un texto que viene del JSON (`"fragil"`, `"arbol"`) y la fábrica decide la clase o el archivo. Así no se repiten condicionales en `views.py`. |
| **Adapter** | `floreria/traslados/recomendador.py`: `RecomendadorSklearn` implementa la interfaz `RecomendadorIA` (`sugerir`, `explicar`). | El Pipeline de scikit-learn habla en DataFrames, `predict_proba` y `classes_`. El resto del sistema habla en diccionarios y `ResultadoRecomendacion`. El adaptador traduce entre los dos. Si mañana el modelo es una red neuronal o un servicio externo, solo cambia el adaptador. |
| **Facade** | `floreria/traslados/ubicacion.py`: `calcular_traslado(direccion, origen)`. | Detrás hay tres servicios externos (Nominatim, OSRM y Open-Meteo), además de la zona y la hora de entrega. La vista hace **una** llamada y recibe los 5 campos del traslado. Las funciones `geocodificar`, `distancia_km` y `clima_en` adaptan cada API a un dict propio. Si se cambia de proveedor de mapas, la vista no se entera. |
| **Caché / Singleton por clave** | `recomendador.py`: `@lru_cache(maxsize=8)` sobre `obtener_recomendador`. `ubicacion.py`: `@lru_cache` sobre `geocodificar`, `_ruta_km` y `_pronostico_del_dia`. | Cargar el `.joblib` desde disco en cada petición sería lento. `lru_cache` hace que exista **una sola** instancia por clave de modelo durante la vida del proceso: es un singleton perezoso, sin variables globales a mano. En `ubicacion.py` evita repetir consultas a internet. "Ver ruta y clima" y luego "Recomendar" usan la misma dirección, y Nominatim pide máximo 1 consulta por segundo. |
| **Cálculo derivado en el servidor** | `floreria/traslados/estimador.py`: `estimar_medidas()`, que expone `GET /api/estimar/` y usa `recomendar` cuando faltan medidas. | Altura, ancho, peso y valor se calculan **en un solo lugar**. La app, el formulario HTML y el POST usan la misma fórmula, sin duplicarla en Dart y JavaScript. |
| **DTO** (Data Transfer Object) | `recomendador.py`: `@dataclass Sugerencia` (inmutable, `frozen=True`) y `@dataclass ResultadoRecomendacion` (con `confianza` y `a_dict()`). En Flutter, `lib/models/recomendacion.dart` (`Recomendacion`, `PlanTraslado`…) y `lib/models/arreglo.dart`. | Evita pasar diccionarios sueltos con llaves mal escritas entre capas. El DTO fija qué campos viajan (nivel, ranking, descartados, proceso…), y `asdict()` / `fromJson` lo convierten en JSON en la frontera. |
| **Reglas de negocio / Specification** | `floreria/traslados/reglas.py`: `LIMITES`, `tiene_flor_delicada()`, `razon_imposible()` y `es_posible()`. | Separa lo que el modelo *cree* de lo que el negocio *exige*. Las reglas son funciones puras y fáciles de probar (`ReglasTests`). Además devuelven la **razón**, que llega a la app como "Regla: …". |
| **Front Controller** | `floreria/floreria/urls.py` (despacho global: `/admin/`, `/traslados/`) → `floreria/traslados/urls.py` (las 7 rutas) → funciones de `views.py`. Detrás está el manejador WSGI de Django (`floreria/wsgi.py`). | Todas las peticiones entran por un solo punto que decide a qué vista mandar cada URL. Sin él, cada endpoint tendría que repetir middleware (CORS, CSRF, sesiones) y el ruteo estaría disperso. |
| **MVC / MTV** | **Model:** `traslados/models.py` (`Arreglo`, `Envio`). **Template:** `traslados/templates/traslados/recomendar.html`. **View:** `traslados/views.py`. | Separa los datos, la presentación y la lógica de la petición. La API JSON reutiliza los mismos modelos y vistas, y el template HTML es solo otra "vista" para probar desde el navegador. |
| **Repository** | Lado servidor: el ORM de Django (`Arreglo.objects.filter(...)`, `Envio.objects.create(...)`) hace de repositorio. No se escribió una clase extra porque sería una capa vacía sobre el ORM. Lado cliente: `app_floristeria/lib/services/api_service.dart` (ver abajo). | En Django evita escribir SQL a mano y amarrar el código a SQLite. |

## App Flutter (`app_floristeria/`)

| Patrón | Dónde está | Qué problema evita |
|---|---|---|
| **Repository** | `lib/services/api_service.dart`: `ApiService` es el **único** archivo que importa `package:http`. Expone `listarArreglos`, `obtenerArreglo`, `estimar`, `calcularTraslado`, `recomendar` y `consultarEnvio`, y devuelve DTOs (`Arreglo`, `Medidas`, `Traslado`, `Recomendacion`) o lanza `ApiException`. | Las pantallas no conocen URLs, códigos HTTP, JSON, los timeouts (10 s; 20 s para ruta y clima) ni `SocketException`/`TimeoutException`. Si cambia el backend o se agrega caché local, solo cambia este archivo. Además se puede probar con `MockClient` (`test/api_service_test.dart`). |
| **Adapter (GPS)** | `lib/services/ubicacion_service.dart`: `UbicacionService.obtener()` envuelve el paquete `geolocator` y devuelve `ResultadoUbicacion` (un `Origen` o null, más un mensaje). | Permisos, servicio apagado, tiempo límite y "última ubicación conocida" quedan en un solo lugar. El formulario solo recibe "hay origen o no". Si no hay, el backend usa la florería. |
| **Composición de UI** | `lib/widgets/`: `TarjetaArreglo`, `ChipNivel` (rojo/verde), `ListaProceso`, `BarraConfianza`, `TarjetaFolio`, `AvisoCorreccion`, `TarjetaMedidas`, `TarjetaTraslado`, `VistaCarga`, `VistaError` y `AvisoError`. `ResumenRecomendacion` los combina. | La pantalla de Resultado y la de Consulta por folio muestran lo mismo **sin duplicar código**: ambas usan `ResumenRecomendacion`. `TarjetaTraslado` se reutiliza en la vista previa del formulario y en el resultado. Los estados de carga y error se ven igual en todas las pantallas. |
| **Navegación** | Navegación imperativa con `Navigator.push(MaterialPageRoute(...))`: Catálogo → Detalle → Formulario → Resultado → Consulta. Resultado usa `popUntil(isFirst)` para volver al catálogo. | Cada pantalla recibe por constructor lo que necesita (`arregloId`, `Arreglo`, `Recomendacion`, `folioInicial`). No hay estado global de "pantalla actual". No se usaron rutas con nombre ni go_router porque con 6 pantallas lineales no aportan nada. |
| **Manejo de estado** | **provider** para lo global: en `lib/main.dart`, `ChangeNotifierProvider<Config>` (URL del backend, se guarda con shared_preferences en `lib/config.dart`), `Provider<ApiService>` y `Provider<UbicacionService>`. **setState** para lo local de cada pantalla (`_enviando`, `_error`, el `Future` del `FutureBuilder`). | Cambiar la URL en Ajustes **notifica** al Catálogo, que se recarga solo (`didChangeDependencies`). No hace falta un gestor de estado más pesado (Bloc, Riverpod) para datos que solo vive una pantalla. |
| **Inyección de dependencias** | `AppFloristeria(config:, api:)` en `main.dart` y `ApiService(config, cliente:)`. | Las pruebas inyectan un `MockClient` y una `Config` falsa sin tocar el código de producción. |

## Patrones que no aplican (justificación)

- **Observer explícito en Django:** no se usaron *signals*. El `Envio` se crea en
  la misma vista que calcula la recomendación, así que no hay un segundo
  interesado que deba enterarse.
- **Singleton "clásico" en Flutter:** `ApiService` no es singleton por código.
  Su única instancia la da `Provider`, lo que mantiene la clase fácil de probar.

---

# Proyecto 2: asistente del comprador (patrones añadidos)

## Backend

| Patrón | Dónde está | Qué problema evita |
|---|---|---|
| **Adapter** | `floreria/traslados/asistente.py`: `InterpreteSklearn` (implementa `InterpreteIntenciones`) convierte `predict_proba` + `classes_` del Pipeline en una `Interpretacion` (intención, confianza, alternativas). `BuscadorCorpus` convierte la matriz TF-IDF del corpus en objetos `Fragmento` (documento, título, texto, similitud). | La salida del modelo es un arreglo de probabilidades sin nombres, en otro formato que el que espera el chat. El resto del código solo ve DTOs. Cambiar a otro clasificador o a un modelo de lenguaje pequeño solo cambia el adaptador. |
| **Strategy** (tabla de manejadores) | `asistente.py`: el diccionario `Asistente.MANEJADORES` (`intención → método`): `_rastreo_folio`, `_pregunta_nivel`, `_buscar_producto`, `_informacion`… | Evita un `if/elif` gigante en la vista. Cada intención tiene su forma de responder, y una intención nueva es una entrada más. |
| **Repository** | `floreria/traslados/repositorio.py`: `RepositorioTienda` (`envio_por_folio`, `buscar_arreglos`, `arreglos_destacados`). | `asistente.py` no importa el ORM ni sabe de SQLite. La vista le inyecta el repositorio, así que el bot se puede probar con un repositorio falso. |
| **Singleton por caché** | `asistente.py`: `@lru_cache(maxsize=1)` en `obtener_asistente()`. | Los dos `.joblib` (clasificador + corpus) se cargan una vez por proceso y no en cada mensaje. |
| **DTO** | `asistente.py`: `Interpretacion`, `Fragmento` y `RespuestaAsistente` (dataclasses con `a_dict()`). En Flutter, `lib/models/asistente.dart`. | El contrato JSON (`intencion`, `respuesta`, `envio`, `arreglos`, `fuentes`, `acciones`, `sugerencias`) queda fijo de los dos lados. |
| **Front Controller / vista delgada** | `traslados/urls.py` → `views.asistente`. | La vista solo valida (JSON, vacío, más de 500 caracteres, `folio_contexto`), delega en el asistente y guarda la bitácora `ConsultaAsistente`. No entrena ni decide. |
| **RAG ligero (recuperación)** | Índice en `corpus_asistente.joblib`, generado por `dataset-floristeria/asistente/entrenar_asistente.py` a partir de `corpus/*.md`. | Las políticas viven en documentos que el negocio puede actualizar. El bot cita la fuente y, si nada es parecido (similitud < 0.25), dice que no tiene el dato. |

## Separación cliente / servidor
- Los `.joblib` del asistente (y el del recomendador) **viven solo en el
  servidor**, en `floreria/traslados/modelo/`. Flutter no los carga ni los
  incluye en el APK. Solo llama `POST /traslados/api/asistente/` desde
  `ApiService.preguntarAsistente`, el único lugar que usa `http`.
- Así el modelo se reentrena y reemplaza sin publicar otra versión de la app,
  no se filtra el corpus ni el modelo a los teléfonos, y el teléfono no gasta
  memoria en scikit-learn.

## Qué cambia en el cliente y qué en el backend
| Cliente (Flutter) | Backend (Django) |
|---|---|
| `lib/screens/asistente_screen.dart`: lista de mensajes con estado local (`setState`): burbujas, indicador "escribiendo", burbuja de error con REINTENTAR (timeout o sin red vía `ApiException`), sugerencias y scroll automático. | `views.asistente`: valida y responde JSON, y guarda `ConsultaAsistente` (visible en el admin). |
| Recuerda el último folio de la conversación (`_folioContexto`) y lo manda como `folio_contexto`. | `asistente.py` usa ese folio si la pregunta de seguimiento no trae uno. |
| Ejecuta las **acciones** que manda el servidor (`ver_folio`, `programar_envio`, `disenar_arreglo`, `abrir_rastreo`) abriendo las pantallas normales (Command ligero: el servidor manda la orden y la app decide cómo abrirla). | Decide qué acciones ofrecer según la intención y los datos encontrados. |
| Nueva pestaña **ASISTENTE** en `InicioScreen` (IndexedStack: la conversación no se pierde al cambiar de pestaña). | Carga perezosa de los modelos (`lru_cache`) y 503 si falta un `.joblib`. |

## Recomendador del dominio frente al asistente
| | Recomendador (Proyecto 1) | Asistente (Proyecto 2) |
|---|---|---|
| Pregunta que responde | ¿Cómo debe viajar **este** arreglo: estándar, frágil o especial? | ¿Qué quiere el comprador y qué dato del sistema le sirve? |
| Entrada | 15 campos (medidas, ruta, clima, hora…) | Texto libre del comprador |
| Modelo | Árbol de decisión + reglas (`recomendador.py`, `reglas.py`) | Clasificador de intenciones + recuperación (`asistente.py`) |
| Salida | Nivel, ranking, reglas aplicadas, plan, folio | Intención + respuesta + datos (envío, arreglos, fuentes) + acciones |
| ¿Decide el nivel? | **Sí** | **No.** Explica decisiones guardadas o abre el flujo del recomendador. |
