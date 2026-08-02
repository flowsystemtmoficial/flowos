import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

enum Flavor { barber, tracker, grillflow }

/// Armazena as configurações visuais e estruturais de cada "Flavor" (Nicho B2B)
class AppConfig {
  final Flavor flavor;
  final String appName;
  final String initialRoute;
  final Color primaryColor;

  const AppConfig({
    required this.flavor,
    required this.appName,
    required this.initialRoute,
    required this.primaryColor,
  });

  bool get isGrill => flavor == Flavor.grillflow;

  /// Inicializa o gerenciador de variáveis de ambiente carregando o arquivo correto
  /// com base na compilação do target atual.
  static Future<void> initEnv(Flavor flavor) async {
    final fileName = switch (flavor) {
      Flavor.barber     => '.env.barber',
      Flavor.tracker    => '.env.tracker',
      Flavor.grillflow  => '.env.grillflow',
    };
    await dotenv.load(fileName: fileName);
    
    // Configura o App para abrir em tela cheia (Fullscreen / Immersive Mode) em dispositivos móveis
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
}

/// Provider global arquitetural para injeção da Configuração de Ambiente.
final appConfigProvider = Provider<AppConfig>((ref) {
  throw UnimplementedError('O appConfigProvider deve ser inicializado no main()');
});
