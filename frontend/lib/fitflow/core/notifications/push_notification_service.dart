import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import '../auth/auth_provider.dart';

class PushNotificationService {
  static FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  /// Initializes push notification permissions and registers token.
  static Future<void> initialize(AuthNotifier authProvider) async {
    // Push notifications não são suportadas na web.
    if (kIsWeb) return;
    try {
      // 1. Request Notification Permissions
      final NotificationSettings settings = await _messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        if (kDebugMode) {
          print('User granted notification permissions');
        }

        // 3. Register token with Convex backend
        await _registerToken(authProvider);

        // 4. Listen for token refreshes
        _messaging.onTokenRefresh.listen((newToken) {
          _sendTokenToConvex(authProvider, newToken);
        });

        // 5. Handle foreground messages
        FirebaseMessaging.onMessage.listen((RemoteMessage message) {
          if (kDebugMode) {
            print('Received foreground notification: ${message.notification?.title}');
          }
          // Here you can use flutter_local_notifications to show a heads-up banner if desired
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
      final String? deviceToken = await _messaging.getToken();
      if (deviceToken != null) {
        await _sendTokenToConvex(authProvider, deviceToken);
      }
    } catch (e) {
      if (kDebugMode) {
        print('Failed to get FCM device token: $e');
      }
    }
  }

  static Future<void> _sendTokenToConvex(AuthNotifier authProvider, String deviceToken) async {
    try {
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) return;

      final platform = defaultTargetPlatform == TargetPlatform.iOS
          ? 'ios'
          : 'android';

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
