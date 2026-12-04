# app_floristeria

Cliente Flutter del recomendador de nivel de cuidado (Django en `../floreria`).
Solo consume JSON de `/traslados/api/`.

## Estructura

```
lib/
├── main.dart                 MultiProvider (Config + ApiService) y MaterialApp
├── config.dart               baseUrl (default http://10.0.2.2:8000) guardada con shared_preferences
├── models/                   Arreglo, Recomendacion (+ Ranking, Descartado, Paso, Plan) con fromJson
├── services/api_service.dart repositorio: único uso de http, timeout 10 s, errores → ApiException
├── widgets/                  TarjetaArreglo, ChipNivel, ListaProceso, ResumenRecomendacion, estados
└── screens/                  catálogo, detalle, formulario, resultado, consulta por folio, ajustes
```

## Manejo de estado

- **provider** para lo global: `Config` (ChangeNotifier con la URL) y `ApiService`.
- **setState** para lo local de cada pantalla: cargando, error y datos (con
  `FutureBuilder` en Catálogo y Detalle).

## Comandos

```bash
flutter pub get
flutter run
flutter analyze
flutter test
```

Para el emulador usa la URL por defecto. Para un celular físico usa la IP de la
PC (ver el README de `floreria/`).
