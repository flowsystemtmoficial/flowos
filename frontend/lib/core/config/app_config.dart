import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum Flavor { barber, tracker, grillflow, flowos, fitflow, autoflow, financeiro, alinhamento, cerebro, imobgrowth }

/// Armazena as configurações visuais e estruturais de cada "Flavor" (Nicho B2B)
class AppConfig {
  final Flavor flavor;
  final String appName;
  final String initialRoute;
  final Color primaryColor;
  final bool isWhiteLabel;
  final String? orgSlug;

  const AppConfig({
    required this.flavor,
    required this.appName,
    required this.initialRoute,
    required this.primaryColor,
    this.isWhiteLabel = false,
    this.orgSlug,
  });

  bool get isGrill => flavor == Flavor.grillflow;

  /// Inicializa o gerenciador de variáveis de ambiente
  static Future<void> initEnv(Flavor flavor) async {
    // Agora o sistema carrega os dados dinamicamente do banco mestre
    // Não dependemos mais obrigatoriamente de arquivos .env locais
    // A chamada remota é feita pelo DynamicConfigService
    
    // Configura o App para abrir em tela cheia (Fullscreen / Immersive Mode) em dispositivos móveis
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }
}

/// Provider global arquitetural para injeção da Configuração de Ambiente.
final appConfigProvider = StateProvider<AppConfig>((ref) {
  throw UnimplementedError('O appConfigProvider deve ser inicializado no main()');
});
