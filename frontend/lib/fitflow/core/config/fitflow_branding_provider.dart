import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/dynamic_config_service.dart';
import '../../../core/utils/url_helper.dart';
import '../config/client_config.dart';
import 'runtime_ct_config.dart';

class FitflowBranding {
  const FitflowBranding({
    required this.appName,
    required this.logoUrl,
    required this.primaryColor,
    this.loginVideoUrl,
  });

  final String appName;
  final String logoUrl;
  final Color primaryColor;
  final String? loginVideoUrl;
}

final fitflowBrandingProvider = Provider<FitflowBranding>((ref) {
  final runtime = ref.watch(runtimeCtConfigProvider);
  final appConfig = ref.watch(appConfigProvider);
  final dynamicLogo = ref.watch(appLogoUrlProvider);
  final dynamicVideo = ref.watch(appVideoUrlProvider);

  String resolveLogoUrl() {
    if (runtime != null && runtime.logoUrl.isNotEmpty) {
      return normalizeUrl(runtime.logoUrl);
    }
    if (dynamicLogo != null && dynamicLogo.isNotEmpty) {
      return normalizeUrl(dynamicLogo);
    }
    if (ClientConfig.logoUrl.isNotEmpty) {
      return normalizeUrl(ClientConfig.logoUrl);
    }
    return '';
  }

  String? resolveLoginVideoUrl() {
    if (runtime?.loginVideoUrl != null && runtime!.loginVideoUrl!.isNotEmpty) {
      return normalizeUrl(runtime.loginVideoUrl!);
    }
    if (dynamicVideo != null && dynamicVideo.isNotEmpty) {
      return normalizeUrl(dynamicVideo);
    }
    return null;
  }

  return FitflowBranding(
    appName: runtime?.appName ?? appConfig.appName,
    logoUrl: resolveLogoUrl(),
    primaryColor: runtime?.primaryColor ?? appConfig.primaryColor,
    loginVideoUrl: resolveLoginVideoUrl(),
  );
});
