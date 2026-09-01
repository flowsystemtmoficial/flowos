export '../../../core/services/app_error_reporter.dart';

import 'package:flutter/foundation.dart';

import '../../../core/services/app_error_reporter.dart';
import '../config/client_config.dart';

typedef FitflowErrorReporter = AppErrorReporter;
typedef FitflowRouteObserver = AppErrorRouteObserver;

AppErrorReporterConfig fitflowErrorReporterConfig() => AppErrorReporterConfig(
      sourceApp: 'fitflow',
      appName: ClientConfig.appName,
      orgSlug: ClientConfig.orgSlug,
      userCacheKey: 'fightflow_cached_user',
      resolveBaseUrl: () {
        if (kIsWeb) {
          final host = Uri.base.host;
          if (host.isNotEmpty &&
              host != 'localhost' &&
              host != '127.0.0.1') {
            return Uri.base.origin;
          }
        }
        if (ClientConfig.serverUrl.isNotEmpty &&
            !ClientConfig.serverUrl.contains('localhost')) {
          return ClientConfig.serverUrl.replaceFirst('http://', 'https://');
        }
        return defaultErrorReporterBaseUrl(productionUrl: ClientConfig.serverUrl);
      },
    );
