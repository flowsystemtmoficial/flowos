import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../network/convex_client.dart';
import '../services/convex_service.dart';
import '../theme/design_tokens.dart';
import '../utils/web_utils.dart';
import '../utils/url_helper.dart';
import 'app_config.dart';
import '../../fitflow/core/config/runtime_ct_config.dart';
import '../../features/imobgrowth/data/imob_runtime_config.dart';
import '../../features/alinhamento/presentation/infra_workspace_config.dart' show InfraWorkspaceConfig;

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
final appEcosystemLogoUrlProvider = StateProvider<String?>((ref) => null);
final appVideoUrlProvider = StateProvider<String?>((ref) => null);
final agendaOsFeaturesProvider = StateProvider<Map<String, dynamic>?>((ref) => null);
final grillOsFeaturesProvider = StateProvider<Map<String, dynamic>?>((ref) => null);

final _kPlatformEcosystems = [
  'fit_flow',
  'guardian_tracker',
  'barber_flow',
  'grill_flow',
  'auto_flow',
  'conecta_play',
  'alinhamento',
  'corretor_link',
  // Infraestruturas de IA com marca própria.
  for (final c in InfraWorkspaceConfig.all)
    if (c.brandEcosystem case final eco?) eco,
  'bioflow',
];

/// Logo e nome de exibição de cada ecossistema, lidos de uma única vez.
final ecosystemBrandsProvider = FutureProvider<({Map<String, String> logos, Map<String, String> names})>((ref) async {
  final client = ref.watch(convexClientProvider);
  final logos = <String, String>{};
  final names = <String, String>{};
  await Future.wait(_kPlatformEcosystems.map((eco) async {
    try {
      final res = await client.query('system:getConfigByEcosystem', {'ecosystem': eco});
      final url = res?['logoUrl']?.toString().trim() ?? '';
      if (url.isNotEmpty) logos[eco] = url;
      final name = res?['displayName']?.toString().trim() ?? '';
      if (name.isNotEmpty) names[eco] = name;
    } catch (_) {}
  }));
  return (logos: logos, names: names);
});

final ecosystemLogosProvider =
    FutureProvider<Map<String, String>>((ref) async => (await ref.watch(ecosystemBrandsProvider.future)).logos);

/// Nomes personalizados (Brand Studio › Marca) por ecossistema. Só tem entrada quem foi renomeado.
final ecosystemNamesProvider =
    FutureProvider<Map<String, String>>((ref) async => (await ref.watch(ecosystemBrandsProvider.future)).names);

class DynamicConfigService {
  final Ref ref;
  DynamicConfigService(this.ref);

  Future<String> getApiUrl() async {
    return ref.read(convexUrlProvider);
  }

  /// Busca a configuração do banco mestre baseado no sabor atual do app
  Future<void> initialize() async {
    final config = ref.read(appConfigProvider);
    final runtimeCt = ref.read(runtimeCtConfigProvider);
    
    // URL dinâmica do banco mestre baseada no ambiente de compilação (debug local vs release VPS)
    final String masterUrl = () {
      if (kIsWeb) {
        final host = Uri.base.host;
        if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
          return "";
        }
      }
      return "https://api.fgaos.com.br";
    }();
        
    final masterClient = ConvexClient(masterUrl);

    final ecosystemName = switch (config.flavor) {
      Flavor.tracker   => 'guardian_tracker',
      Flavor.barber    => 'barber_flow',
      Flavor.grillflow => 'grill_flow',
      Flavor.flowos    => 'flowos_admin',
      Flavor.fitflow   => 'fit_flow',
      Flavor.autoflow  => 'auto_flow',
      Flavor.financeiro => 'financeiro',
      Flavor.alinhamento => config.appName == 'BioFlow' ? 'bioflow' : 'alinhamento',
      Flavor.cerebro   => 'cerebro',
      Flavor.imobgrowth => 'imobgrowth',
    };

    try {
      dynamic result;
      for (int attempt = 0; attempt < 2; attempt++) {
        try {
          result = await masterClient.query('system:getConfigByEcosystem', {
            'ecosystem': ecosystemName,
          });
          if (result != null) break;
        } catch (e) {
          if (attempt == 1) rethrow;
          await Future.delayed(const Duration(milliseconds: 300));
        }
      }

      if (result != null) {
        final url = result['convexUrl'] as String;
        final logo = result['logoUrl'] as String?;
        final video = result['videoUrl'] as String?;
        final primaryColorHex = result['primaryColor'] as String?;
        final agendaOsFeaturesStr = result['agendaOsFeatures'] as String?;
        final grillOsFeaturesStr = result['grillOsFeatures'] as String?;

        if (agendaOsFeaturesStr != null) {
          try {
            final Map<String, dynamic> featuresMap = jsonDecode(agendaOsFeaturesStr) as Map<String, dynamic>;
            ref.read(agendaOsFeaturesProvider.notifier).state = featuresMap;
          } catch (e) {
            debugPrint('Erro ao decodificar agendaOsFeatures: $e');
          }
        }

        if (grillOsFeaturesStr != null) {
          try {
            final Map<String, dynamic> featuresMap = jsonDecode(grillOsFeaturesStr) as Map<String, dynamic>;
            ref.read(grillOsFeaturesProvider.notifier).state = featuresMap;
          } catch (e) {
            debugPrint('Erro ao decodificar grillOsFeatures: $e');
          }
        }
        
        // White-label: o SERVER_URL do build manda (evita Chrome em localhost
        // falar com API diferente do APK do garçom na VPS).
        final targetUrl = () {
          if (config.isWhiteLabel) {
            const defined = String.fromEnvironment('SERVER_URL', defaultValue: '');
            var wl = defined.trim().replaceAll(RegExp(r'/$'), '');
            if (wl.isNotEmpty) {
              if (wl.contains('167.172.136.42')) return 'https://api.fgaos.com.br';
              if (wl.startsWith('http://api.fgaos.com.br')) {
                return wl.replaceFirst('http://', 'https://');
              }
              return wl;
            }
          }
          if (kIsWeb) {
            final host = Uri.base.host;
            if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
              return "";
            }
          }
          // Garante o uso de HTTPS para a URL de produção a fim de evitar redirecionamentos que stripam cabeçalhos
          if (url.startsWith('http://api.fgaos.com.br')) {
            return url.replaceFirst('http://', 'https://');
          }
          return url;
        }();

        // Atualiza o provider global de URL para que todos os serviços passem a usar o banco correto
        ref.read(convexUrlProvider.notifier).state = targetUrl;
        
        // Atualiza também o ConvexService estático para os locais onde ele é usado
        ConvexService.baseUrl = targetUrl;
        
        // Busca a logo local
        final prefs = await SharedPreferences.getInstance();
        String prefix;
        switch (config.flavor) {
          case Flavor.grillflow: prefix = 'grill_'; break;
          case Flavor.tracker:   prefix = 'tracker_'; break;
          case Flavor.flowos:    prefix = 'admin_'; break;
          case Flavor.barber:
          default:               prefix = 'barber_'; break;
        }
        final localLogo = prefs.getString('${prefix}business_logo_path');
        
        // Atualiza as mídias dinâmicas
        final imobRt = ref.read(imobRuntimeConfigProvider);
        final runtimeLogo = imobRt != null && imobRt.logoUrl.isNotEmpty
            ? imobRt.logoUrl
            : runtimeCt?.logoUrl;
        ref.read(appEcosystemLogoUrlProvider.notifier).state = logo;
        ref.read(appLogoUrlProvider.notifier).state =
            localLogo ?? (runtimeLogo?.isNotEmpty == true ? runtimeLogo : logo);
        ref.read(appVideoUrlProvider.notifier).state =
            imobRt != null && imobRt.loginVideoUrl.isNotEmpty
                ? imobRt.loginVideoUrl
                : runtimeCt?.loginVideoUrl?.isNotEmpty == true
                    ? runtimeCt!.loginVideoUrl
                    : video;

        // Atualiza o favicon da aba do navegador (somente na web)
        final faviconLogo = runtimeLogo?.isNotEmpty == true ? runtimeLogo : logo;
        if (faviconLogo != null && faviconLogo.isNotEmpty) {
          setDynamicFavicon(normalizeUrl(faviconLogo));
        }

        // Atualiza a cor primária dinamicamente se configurada
        if (!config.isWhiteLabel &&
            primaryColorHex != null &&
            primaryColorHex.isNotEmpty) {
          final color = _parseColor(primaryColorHex);
          if (color != null) {
            final currentConfig = ref.read(appConfigProvider);
            ref.read(appConfigProvider.notifier).state = AppConfig(
              flavor: currentConfig.flavor,
              appName: currentConfig.appName,
              initialRoute: currentConfig.initialRoute,
              primaryColor: color,
              isWhiteLabel: currentConfig.isWhiteLabel,
            );
          }
        } else if (runtimeCt != null) {
          final currentConfig = ref.read(appConfigProvider);
          ref.read(appConfigProvider.notifier).state = AppConfig(
            flavor: currentConfig.flavor,
            appName: runtimeCt.appName,
            initialRoute: currentConfig.initialRoute,
            primaryColor: runtimeCt.primaryColor,
            isWhiteLabel: true,
          );
        }
        
        debugPrint('[DynamicConfig] Sistema configurado para $ecosystemName em $targetUrl');
      }
    } catch (e) {
      debugPrint('[DynamicConfig] Falha ao buscar config remota: $e. Usando padrões locais.');
      final currentUrl = ref.read(convexUrlProvider);
      if (currentUrl.isEmpty || currentUrl.contains('localhost:4000') || currentUrl.contains('10.0.2.2')) {
        ref.read(convexUrlProvider.notifier).state = "https://api.fgaos.com.br";
        ConvexService.baseUrl = "https://api.fgaos.com.br";
      }
    }

    await _loadDesignSystem(masterClient, config.flavor);
  }

  /// Infra e aplicação cujo Design System vale para o app em execução.
  static DesignTarget? _designTarget(Flavor flavor) => switch (flavor) {
        Flavor.imobgrowth => (ecosystem: 'imobgrowth', app: 'app'),
        Flavor.grillflow => (ecosystem: 'growth_restaurante', app: 'app'),
        Flavor.fitflow => (ecosystem: 'fightgrowth', app: 'app'),
        Flavor.autoflow => (ecosystem: 'autogrowth', app: 'app'),
        _ => null,
      };

  /// Aplica na hora o último Design System guardado (abre sem rede) e busca o atual sem segurar o boot.
  Future<void> _loadDesignSystem(ConvexClient client, Flavor flavor) async {
    final target = _designTarget(flavor);
    if (target == null) return;
    final cacheKey = 'design_system_${target.ecosystem}';
    final prefs = await SharedPreferences.getInstance();

    try {
      final cached = prefs.getString(cacheKey);
      if (cached != null) _applyDesignSystem(DesignSystem.fromJson(jsonDecode(cached)), target.app);
    } catch (e) {
      debugPrint('[DynamicConfig] Design System em cache ilegível: $e');
    }

    unawaited(() async {
      try {
        final res = await client.query('system:getConfigByEcosystem', {'ecosystem': target.ecosystem});
        if (res == null) return;
        final system = DesignSystem.fromJson(res['designSystem']);
        if (system.isEmpty) {
          await prefs.remove(cacheKey);
        } else {
          await prefs.setString(cacheKey, jsonEncode(system.toJson()));
        }
        _applyDesignSystem(system, target.app);
      } catch (e) {
        debugPrint('[DynamicConfig] Falha ao buscar o Design System: $e');
      }
    }());
  }

  void _applyDesignSystem(DesignSystem system, String app) {
    final tokens = system.resolve(app);
    ref.read(designTokensProvider.notifier).state = tokens.isEmpty ? null : tokens;

    // Telas que leem a cor direto do AppConfig também seguem. Cliente white-label mantém a dele.
    final current = ref.read(appConfigProvider);
    final primary = tokens.color('primary');
    if (primary == null || current.isWhiteLabel) return;
    ref.read(appConfigProvider.notifier).state = AppConfig(
      flavor: current.flavor,
      appName: current.appName,
      initialRoute: current.initialRoute,
      primaryColor: primary,
      isWhiteLabel: current.isWhiteLabel,
      orgSlug: current.orgSlug,
    );
  }

  Color? _parseColor(String hexString) {
    try {
      String formatted = hexString.replaceAll('#', '').trim();
      if (formatted.length == 6) {
        formatted = 'FF$formatted';
      }
      if (formatted.length == 8) {
        final intValue = int.tryParse('0x$formatted');
        if (intValue != null) {
          return Color(intValue);
        }
      }
    } catch (e) {
      debugPrint('[DynamicConfig] Erro ao parsear cor hex $hexString: $e');
    }
    return null;
  }
}

final dynamicConfigServiceProvider = Provider<DynamicConfigService>((ref) {
  return DynamicConfigService(ref);
});
