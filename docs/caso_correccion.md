# Casos reales de corrección por reglas

El recomendador tiene **tres niveles** de cuidado: estándar < frágil < especial.
Abajo hay dos casos ejecutados con el modelo actual
(`traslados/modelo/modelo_cuidado.joblib`, entrenado con
`dataset-floristeria/entrenar_arbol.py` sobre 3 clases). En los dos, el modelo
prefiere un nivel y una regla de negocio lo sube al siguiente.

> **Nota:** el caso 1 manda los 15 campos escritos (como en el ejemplo de
> clase) para poder fijar 32 °C. En la app la temperatura y la distancia salen
> solas de la dirección y del pronóstico del día. Para ver una corrección
> desde la app, usa el recorrido de `GUIA_COMANDOS.txt` (sección 6).

---

## Caso 1: el modelo dice "estandar" y las reglas lo corrigen a "fragil"

### Entrada
Un ramo de girasoles con **hortensia** de flor secundaria, sin florero ni agua,
que va a 15 km con 32 °C. Es el contenido de `floreria/arreglo.json`.

```bash
curl -X POST http://127.0.0.1:8000/traslados/api/recomendar/ \
     -H "Content-Type: application/json" \
     --data @arreglo.json
```

```json
{
  "distancia_km": 15.0, "peso_kg": 1.3, "altura_cm": 50.0, "ancho_cm": 35.0,
  "num_tallos": 8, "florero_vidrio": 0, "incluye_agua": 0, "temperatura_c": 32.0,
  "valor_mxn": 520, "hora_entrega": 13, "tipo_arreglo": "ramo",
  "flor_principal": "girasol", "flor_secundaria": "hortensia",
  "zona_destino": "periferia", "clima": "soleado"
}
```

### Salida (HTTP 201, partes principales)
```json
{
  "nivel": "fragil",
  "motivo": "árbol de decisión, confianza 14%; se descartó estandar por las reglas del negocio",
  "preferido_por_modelo": "estandar",
  "confianza": 0.14,
  "corregido_por_reglas": true,
  "ranking": [
    {"nivel": "estandar", "confianza": 0.86},
    {"nivel": "fragil", "confianza": 0.14},
    {"nivel": "especial", "confianza": 0.0}
  ],
  "descartados": [
    {"nivel": "estandar", "confianza": 0.86,
     "razon": "flor delicada con más de 30 °C y más de 10 km; se deshidrata sin clima"}
  ],
  "plan": {
    "nivel": "fragil", "minutos": 36, "vehiculo": "camioneta con clima",
    "empaque": "caja rígida con separadores y papel de seda",
    "costo_extra_mxn": 80, "indicacion": "manejo suave, arreglo fijo y sin apilar"
  },
  "folio": "…"
}
```
(El folio cambia en cada ejecución. `proceso` trae los pasos 1 a 6.)

### Qué pasó
1. **El modelo prefiere `estandar` con 86 %.** La ruta real del árbol
   (`decision_path`) es:
   ```
   florero_vidrio <= 0.5 → peso_kg <= 6.36 → valor_mxn <= 2492.5
   → temperatura_c > 28.95 → valor_mxn <= 1809 → distancia_km <= 26.91
   → incluye_agua <= 0.5 → altura_cm <= 72.9
   → hoja con 107 ejemplos: 86 % estandar, 14 % fragil, 0 % especial
   ```
   En el dataset, la etiqueta sale de un puntaje con ruido. Para este arreglo
   suma solo `0.7 (hortensia) + 1 (temperatura > 29) = 1.7`, lejos del umbral
   de 2.5. La mayoría de los ejemplos parecidos (baratos, sin vidrio ni agua)
   salieron "estandar".
2. **La regla de negocio no está de acuerdo.** `reglas.py` dice que si la flor
   principal **o la secundaria** es delicada (orquídea, tulipán, lilium,
   lisianthus u hortensia), hace más de 30 °C y el viaje pasa de 10 km, el
   nivel estándar no es posible.
3. **El recomendador recorre el ranking.** Descarta `estandar` y toma el
   siguiente, `fragil`, que sí pasa las reglas.
4. **`confianza` vale 0.14**: es la probabilidad del nivel **final**, no la del
   preferido. Es baja porque lo decidió la regla, no el modelo.
5. **La estrategia arma el plan.** `CuidadoFragil` calcula 15 km a 25 km/h =
   36 min, con $80 de costo extra.

**Contraste:** el mismo ramo a **8 km** sale `estandar` (86 %) sin corrección
(moto, 14 min), porque la regla exige más de 10 km.

---

## Caso 2 (nivel nuevo): el modelo dice "fragil" y las reglas lo suben a "especial"

### Entrada
El arreglo del catálogo **"Arreglo Alto de Rosas en Jarrón"**: 36 rosas en
jarrón de **vidrio de 90 cm**, con agua, 4.8 kg y $2,300, a 12 km, nublado,
20 °C.

```bash
curl -X POST http://127.0.0.1:8000/traslados/api/recomendar/ \
     -H "Content-Type: application/json" \
     -d '{"arreglo_id": 10, "distancia_km": 12, "zona_destino": "periferia", "clima": "nublado", "temperatura_c": 20, "hora_entrega": 13}'
```
(Usa el `id` que tenga ese arreglo en tu catálogo; con el fixture es el 10.
Desde la app basta abrirlo, tocar **Programar envío** y escribir una dirección
a menos de 25 km.)

### Salida (partes principales)
```json
{
  "nivel": "especial",
  "preferido_por_modelo": "fragil",
  "corregido_por_reglas": true,
  "ranking": [
    {"nivel": "fragil", "confianza": 1.0},
    {"nivel": "estandar", "confianza": 0.0},
    {"nivel": "especial", "confianza": 0.0}
  ],
  "descartados": [
    {"nivel": "fragil", "confianza": 1.0,
     "razon": "jarrón de vidrio de más de 85 cm; se vuelca en una camioneta compartida y necesita anclajes"},
    {"nivel": "estandar", "confianza": 0.0,
     "razon": "lleva florero de vidrio; en moto se puede romper"}
  ],
  "plan": {
    "nivel": "especial", "minutos": 24, "vehiculo": "camioneta dedicada con clima",
    "empaque": "jarrón anclado a base fija, cuello de espuma y cubierta protectora",
    "costo_extra_mxn": 180, "indicacion": "dos repartidores, ruta sin paradas y entrega en mano"
  }
}
```

### Qué pasó
1. El modelo ve vidrio y agua y prefiere **frágil**. En el dataset, el nivel
   especial depende sobre todo del valor (> $2,800), la altura (> 100 cm), el
   peso (> 8 kg) y la distancia, y este arreglo no llega a esos umbrales.
2. La regla nueva de `reglas.py` dice que un **jarrón de vidrio de más de
   85 cm no puede ir como frágil**: en una camioneta compartida se vuelca.
3. El recomendador recorre el ranking: descarta `fragil` (jarrón alto),
   descarta `estandar` (lleva vidrio) y queda `especial`. Ante empates de
   probabilidad el ranking pone primero el nivel de menos cuidado, por eso
   `estandar` (0 %) aparece antes que `especial` (0 %). `CuidadoEspecial` arma
   el plan: camioneta dedicada, anclajes, dos repartidores y $180 de costo
   extra.

Las pruebas de `floreria/traslados/tests.py` cubren el caso 1 y las reglas del
nivel especial.
