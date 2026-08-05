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

/// Providers para armazenamento das configurações de logotipo e vídeo dinâmicos buscados do servidor
final appLogoUrlProvider = StateProvider<String?>((ref) => null);
final appVideoUrlProvider = StateProvider<String?>((ref) => null);

class DynamicConfigService {
  final Ref ref;
  DynamicConfigService(this.ref);

  /// Busca a configuração do banco mestre baseado no sabor atual do app
  Future<void> initialize() async {
    final config = ref.read(appConfigProvider);
    
    // URL dinâmica do banco mestre baseada no ambiente de compilação (debug local vs release VPS)
    final String masterUrl = () {
      if (kIsWeb) {
        final host = Uri.base.host;
        if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
          return "";
        }
      }
      return "http://167.172.136.42:4000";
    }();
        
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
        final logo = result['logoUrl'] as String?;
        final video = result['videoUrl'] as String?;
        
        // Em ambiente web de produção (Vercel), forçamos o uso de URL relativa ("")
        // para que todas as chamadas passem pelo proxy/rewrite da Vercel e evitem Mixed Content.
        final targetUrl = () {
          if (kIsWeb) {
            final host = Uri.base.host;
            if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
              return "";
            }
          }
          return url;
        }();

        // Atualiza o provider global de URL para que todos os serviços passem a usar o banco correto
        ref.read(convexUrlProvider.notifier).state = targetUrl;
        
        // Atualiza também o ConvexService estático para os locais onde ele é usado
        ConvexService.baseUrl = targetUrl;
        
        // Atualiza as mídias dinâmicas
        ref.read(appLogoUrlProvider.notifier).state = logo;
        ref.read(appVideoUrlProvider.notifier).state = video;
        
        print('[DynamicConfig] Sistema configurado para $ecosystemName em $targetUrl');
      }
    } catch (e) {
      print('[DynamicConfig] Falha ao buscar config remota: $e. Usando padrões locais.');
    }
  }
}

final dynamicConfigServiceProvider = Provider<DynamicConfigService>((ref) {
  return DynamicConfigService(ref);
});
