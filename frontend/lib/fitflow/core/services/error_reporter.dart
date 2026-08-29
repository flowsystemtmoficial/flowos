export '../../../core/services/app_error_reporter.dart';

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
        if (ClientConfig.serverUrl.isNotEmpty &&
            !ClientConfig.serverUrl.contains('localhost')) {
          return ClientConfig.serverUrl.replaceFirst('http://', 'https://');
        }
        return defaultErrorReporterBaseUrl(productionUrl: ClientConfig.serverUrl);
      },
    );
