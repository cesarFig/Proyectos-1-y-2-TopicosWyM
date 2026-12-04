import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'screens/inicio_screen.dart';
import 'services/api_service.dart';
import 'services/ubicacion_service.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = await Config.cargar();
  runApp(AppFloristeria(config: config));
}

/// Raíz de la app. `provider` comparte tres objetos con todas las pantallas:
///   - Config (ChangeNotifier): la URL del backend.
///   - ApiService: el repositorio, el único que habla HTTP.
///   - UbicacionService: el único que habla con el GPS.
/// El estado propio de cada pantalla (cargando, error, datos) va con setState.
class AppFloristeria extends StatelessWidget {
  final Config config;
  final ApiService? api;

  const AppFloristeria({super.key, required this.config, this.api});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<Config>.value(value: config),
        Provider<ApiService>(create: (_) => api ?? ApiService(config)),
        Provider<UbicacionService>(create: (_) => UbicacionService()),
      ],
      child: MaterialApp(
        title: 'Floristería · Traslados',
        debugShowCheckedModeBanner: false,
        theme: Tema.claro(),
        home: const InicioScreen(),
      ),
    );
  }
}
