import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter_android/google_maps_flutter_android.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'firebase_options.dart';
import 'core/router/route_bundle_core.dart';
import 'core/config/app_config.dart';
import 'core/utils/http_overrides.dart';
import 'core/services/app_error_reporter.dart';
import 'app.dart';

void main() {
  HttpOverrides.global = MyHttpOverrides();
  runWithErrorReporting(
    config: AppErrorReporterConfig(
      sourceApp: 'tracker',
      appName: 'SentinelaGPS',
      resolveBaseUrl: () => defaultErrorReporterBaseUrl(),
    ),
    body: () async {
      try {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
        final messaging = FirebaseMessaging.instance;
        await messaging.requestPermission(alert: true, badge: true, sound: true);
        await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      } catch (e) {
        debugPrint('[FCM] Erro ao inicializar Firebase: $e');
      }

      final mapsImplementation = GoogleMapsFlutterPlatform.instance;
      if (mapsImplementation is GoogleMapsFlutterAndroid) {
        mapsImplementation.useAndroidViewSurface = true;
        try {
          await mapsImplementation.initializeWithRenderer(AndroidMapRenderer.latest);
        } catch (e) {
          debugPrint('[MapInit] Erro ao inicializar mapa: $e');
        }
      }

      await AppConfig.initEnv(Flavor.tracker);
      const trackerConfig = AppConfig(
        flavor: Flavor.tracker,
        appName: 'SentinelaGPS',
        initialRoute: '/guardian-center',
        primaryColor: Color(0xFF00E5FF),
      );

      registerAllCoreRoutes();

      runApp(
        ProviderScope(
          overrides: [
            appConfigProvider.overrideWith((ref) => trackerConfig),
          ],
          child: const FlowOSApp(),
        ),
      );
    },
  );
}
