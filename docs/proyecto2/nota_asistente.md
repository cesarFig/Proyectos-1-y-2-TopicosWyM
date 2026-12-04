# Proyecto 2: asistente del comprador (Floristería · 22121299)

## Enfoque elegido: híbrido

De los tres caminos que propone el curso (clasificador, modelo de lenguaje
pequeño afinado o híbrido), elegí el **híbrido**, con dos piezas entrenadas
fuera de la petición HTTP:

1. **Clasificador de intenciones**: TF-IDF de palabras (1-2) + TF-IDF de
   caracteres (2-5) + regresión logística, con scikit-learn. Los n-gramas de
   caracteres toleran faltas de ortografía ("fragil", "orquideas", "rastreo").
2. **Índice de recuperación (RAG ligero)** sobre un corpus propio de la
   florería: 8 documentos Markdown partidos por sección (`##`), 39
   fragmentos. Para preguntas de horarios, costos, zonas, cuidados o garantía,
   el bot responde con el fragmento más parecido y cita la fuente; no redacta
   políticas que no estén escritas.

No afiné un modelo de lenguaje: en el laboratorio sería lento, y el
clasificador más la recuperación cubren las preguntas del comprador con
respuestas verificables.

| Pieza | Archivo |
|---|---|
| Dataset de intenciones (344 frases, 8 intenciones) | `dataset-floristeria/asistente/preguntas_comprador.csv` |
| Corpus de la florería | `dataset-floristeria/asistente/corpus/*.md` |
| Preguntas para evaluar la recuperación | `dataset-floristeria/asistente/preguntas_recuperacion.csv` |
| Entrenamiento | `dataset-floristeria/asistente/entrenar_asistente.py` |
| Métricas | `dataset-floristeria/asistente/metricas_asistente.txt` |
| Artefactos | `floreria/traslados/modelo/modelo_asistente.joblib` y `corpus_asistente.joblib` |

**Métricas** (al ejecutar el script):
- exactitud del clasificador con el 25 % de prueba estratificado: **0.79**;
- recuperación top-1 del corpus (el fragmento devuelto es del documento correcto): **22/22**.

El clasificador final se reentrena con todas las frases antes de guardarse.

### Intenciones
| Intención | Qué hace el backend |
|---|---|
| `saludo`, `agradecimiento` | Respuesta de cortesía y sugerencias. |
| `rastreo_folio` | Extrae el folio (8 hex) y consulta el `Envio` real en SQLite. |
| `pregunta_nivel` | Explica la decisión **ya guardada** del envío: lo que prefería el modelo, la regla que lo corrigió, el vehículo y el costo. Sin folio, explica los niveles con el corpus. |
| `recomendar_cuidado` | **No decide.** Remite al recomendador (botones *Programar envío* / *Diseñar mi arreglo*) y, como orientación, cita una regla pública del corpus. |
| `buscar_producto` | Extrae flores, tipos y precio del texto y consulta el catálogo. |
| `informacion` | Recuperación sobre el corpus; si nada es parecido, dice que no tiene el dato. |
| `fuera_dominio` | Redirige al dominio de la florería. |
| `no_entendido` | Se usa cuando la confianza baja de 0.30: pide aclarar en lugar de adivinar. |

## Por qué el asistente no inventa la decisión del recomendador

- **Responsabilidades separadas.** El nivel (estándar, frágil o especial) sale solo de
  `recomendador.py` (árbol `.joblib`) + `reglas.py`, con las 15 entradas
  completas: medidas, ruta, clima. El asistente recibe una frase y no tiene
  esos datos, así que cualquier nivel que diera sería inventado.
- **Pregunta por un envío existente.** Lee el `Envio` guardado (nivel,
  `preferido_por_modelo`, `descartados[].razon`, plan) y lo explica. No
  recalcula nada.
- **Pregunta por un envío nuevo.** La intención `recomendar_cuidado` responde
  que la decisión la toma el recomendador y devuelve acciones para abrir ese
  flujo en la app (`programar_envio`, `disenar_arreglo`).
- **No adivina.** Con poca confianza pide aclarar (`no_entendido`). Si el
  corpus no tiene el dato, lo dice en lugar de inventarlo. Con un folio que no
  existe, responde que no lo encontró.

## Flujo
```
Flutter (AsistenteScreen) --POST /traslados/api/asistente/--> views.asistente
   └─ ApiService.preguntarAsistente          └─ obtener_asistente() (lru_cache: carga 2 .joblib)
                                               └─ InterpreteSklearn → intención
                                               └─ manejador de la intención
                                                    ├─ RepositorioTienda (Envio / Arreglo en SQLite)
                                                    ├─ BuscadorCorpus (fragmentos + fuente)
                                                    └─ acciones → pantallas del recomendador
                                               └─ ConsultaAsistente (bitácora en el admin)
   ← JSON {intencion, respuesta, confianza, folio, envio, arreglos, fuentes, acciones, sugerencias}
```

## Mejora continua
Cada pregunta queda en *Consultas al asistente* (admin), con la intención
elegida y la que dio el modelo. Las frases mal clasificadas se agregan a
`preguntas_comprador.csv` y se vuelve a ejecutar el entrenamiento.
