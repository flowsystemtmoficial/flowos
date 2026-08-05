import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../config/dynamic_config_service.dart';

class FlowLogo extends ConsumerWidget {
  final double size;

  const FlowLogo({
    super.key,
    this.size = 80,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    final customLogoUrl = ref.watch(appLogoUrlProvider);

    if (customLogoUrl != null && customLogoUrl.isNotEmpty) {
      return Image.network(
        customLogoUrl,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          return _buildFallbackLogo(config, size);
        },
      );
    }
    return _buildFallbackLogo(config, size);
  }

  Widget _buildFallbackLogo(AppConfig config, double size) {
    if (config.flavor == Flavor.grillflow) {
      return Icon(Icons.local_fire_department, color: config.primaryColor, size: size);
    } else if (config.flavor == Flavor.tracker) {
      return Image.asset('assets/logos/barbeflow/guardiantracker.png', height: size);
    } else if (config.flavor == Flavor.flowos) {
      return Image.asset('assets/logos/FGA OS/Logo_slogan(branco).png', height: size);
    } else {
      return Image.asset('assets/logos/barbeflow/barberflow.png', height: size);
    }
  }
}
