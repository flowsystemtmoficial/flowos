import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import '../auth/auth_provider.dart';

class PushNotificationService {
  static FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  /// Chave VAPID do Firebase Console (Cloud Messaging → Web Push certificates).
  /// Opcional via --dart-define=FCM_VAPID_KEY=...
  static const String _vapidKey = String.fromEnvironment(
    'FCM_VAPID_KEY',
    defaultValue: '',
  );

  /// Initializes push notification permissions and registers token.
  static Future<void> initialize(AuthNotifier authProvider) async {
    try {
      final NotificationSettings settings = await _messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        if (kDebugMode) {
          print('User granted notification permissions');
        }

        await _registerToken(authProvider);

        _messaging.onTokenRefresh.listen((newToken) {
          _sendTokenToConvex(authProvider, newToken);
        });

        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          if (kDebugMode) {
            print(
              'Received foreground notification: ${message.notification?.title}',
            );
          }
        });
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error initializing push notification service: $e');
      }
    }
  }

  static Future<void> _registerToken(AuthNotifier authProvider) async {
    try {
      String? deviceToken;
      if (kIsWeb) {
        if (_vapidKey.isNotEmpty) {
          deviceToken = await _messaging.getToken(vapidKey: _vapidKey);
        } else {
          deviceToken = await _messaging.getToken();
        }
      } else {
        deviceToken = await _messaging.getToken();
      }

      if (deviceToken != null) {
        await _sendTokenToConvex(authProvider, deviceToken);
      }
    } catch (e) {
      if (kDebugMode) {
        print('Failed to get FCM device token: $e');
      }
    }
  }

  static Future<void> _sendTokenToConvex(
    AuthNotifier authProvider,
    String deviceToken,
  ) async {
    try {
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) return;

      final platform = kIsWeb
          ? 'web'
          : (defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android');

      await client.mutation('pushNotifications:registerDeviceToken', {
        'token': token,
        'deviceToken': deviceToken,
        'platform': platform,
      });

      if (kDebugMode) {
        print('FCM device token registered to Convex successfully: $deviceToken');
      }
    } catch (e) {
      if (kDebugMode) {
        print('Failed to register device token to Convex backend: $e');
      }
    }
  }
}
