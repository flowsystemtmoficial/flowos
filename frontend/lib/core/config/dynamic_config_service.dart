import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../network/convex_client.dart';
import '../services/convex_service.dart';
import 'app_config.dart';

class DynamicConfig {
  final String convexUrl;
  final String? googleMapsKey;
  final String? clerkKey;

  DynamicConfig({
    required this.convexUrl,
    this.googleMapsKey,
    this.clerkKey,
  });
}

class DynamicConfigService {
  final Ref ref;
  DynamicConfigService(this.ref);

  /// Busca a configuração do banco mestre baseado no sabor atual do app
  Future<void> initialize() async {
    final config = ref.read(appConfigProvider);
    
    // URL dinâmica do banco mestre baseada no ambiente de compilação (debug local vs release VPS)
    final String masterUrl = kDebugMode 
        ? (kIsWeb ? "http://localhost:4000" : "http://10.0.2.2:4000")
        : "http://167.172.136.42";
        
    final masterClient = ConvexClient(masterUrl);

    final ecosystemName = switch (config.flavor) {
      Flavor.tracker   => 'guardian_tracker',
      Flavor.barber    => 'barber_flow',
      Flavor.grillflow => 'grill_flow',
      Flavor.flowos    => 'flowos_admin',
    };

    try {
      final result = await masterClient.query('system:getConfigByEcosystem', {
        'ecosystem': ecosystemName,
      });

      if (result != null) {
        final url = result['convexUrl'] as String;
        final mapsKey = result['googleMapsKey'] as String?;
        
        // Atualiza o provider global de URL para que todos os serviços passem a usar o banco correto
        ref.read(convexUrlProvider.notifier).state = url;
        
        // Atualiza também o ConvexService estático para os locais onde ele é usado
        ConvexService.baseUrl = url;
        
        print('[DynamicConfig] Sistema configurado para $ecosystemName em $url');
      }
    } catch (e) {
      print('[DynamicConfig] Falha ao buscar config remota: $e. Usando padrões locais.');
    }
  }
}

final dynamicConfigServiceProvider = Provider<DynamicConfigService>((ref) {
  return DynamicConfigService(ref);
});
