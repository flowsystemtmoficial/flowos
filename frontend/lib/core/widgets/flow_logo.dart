import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../config/dynamic_config_service.dart';
import '../utils/url_helper.dart';
import 'brand_logo_image.dart';

class FlowLogo extends ConsumerWidget {
  final double size;
  final bool forceEcosystem;

  const FlowLogo({
    super.key,
    this.size = 80,
    this.forceEcosystem = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final customLogoUrl = ref.watch(forceEcosystem ? appEcosystemLogoUrlProvider : appLogoUrlProvider);

    if (customLogoUrl != null && customLogoUrl.isNotEmpty) {
      if (customLogoUrl.startsWith('http://') || customLogoUrl.startsWith('https://') || customLogoUrl.startsWith('blob:') || kIsWeb) {
        return BrandLogoImage(
          customLogoUrl,
          height: size,
          fit: BoxFit.contain,
          errorWidget: _buildFallbackLogo(config, size),
        );
      } else {
        final file = File(customLogoUrl);
        if (file.existsSync()) {
          return Image.file(
            file,
            height: size,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) {
              return _buildFallbackLogo(config, size);
            },
          );
        }
      }
    }
    return _buildFallbackLogo(config, size);
  }

  Widget _buildFallbackLogo(AppConfig config, double size) {
    if (config.flavor == Flavor.grillflow) {
      return Icon(Icons.local_fire_department, color: config.primaryColor, size: size);
    } else if (config.flavor == Flavor.fitflow) {
      return Image.asset('assets/images/logo-atualizada.png', height: size);
    } else if (config.flavor == Flavor.alinhamento) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF8B5CF6), Color(0xFF6366F1)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: Padding(
          padding: EdgeInsets.all(size * 0.16),
          child: Image.asset('assets/icons/trident.png', fit: BoxFit.contain),
        ),
      );
    } else {
      // Sem logo da Marca (offline ou ainda carregando): monograma neutro, sem arquivo embutido.
      final initial = config.appName.trim().isEmpty ? 'F' : config.appName.trim()[0].toUpperCase();
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: config.primaryColor.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(size * 0.28),
          border: Border.all(color: config.primaryColor.withValues(alpha: 0.5)),
        ),
        child: Text(
          initial,
          style: TextStyle(color: config.primaryColor, fontSize: size * 0.5, fontWeight: FontWeight.w800),
        ),
      );
    }
  }
}
