import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../providers/settings_provider.dart';
import '../../features/tracking/domain/tracking_provider.dart';
import '../router/router.dart';
import 'notifications_provider.dart';

void showIgnitionSnackBar({
  required String title,
  required String message,
  required bool ignition,
}) {
  final state = scaffoldMessengerKey.currentState;
  if (state == null) return;

  // Cor de destaque baseada no estado de ignição
  // Ligado: Ciano/Neon (#00F0FF). Desligado: Laranja Quente/Brasa (#FF6B00)
  final accentColor = ignition ? const Color(0xFF00F0FF) : const Color(0xFFFF6B00);

  state.clearSnackBars();
  state.showSnackBar(
    SnackBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 4),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      content: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF16161C).withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: accentColor.withValues(alpha: 0.35),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: accentColor.withValues(alpha: 0.15),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                ignition ? Icons.power_settings_new_rounded : Icons.power_off_rounded,
                color: accentColor,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    message,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

final ignitionListenerProvider = Provider<void>((ref) {
  final settingsAsync = ref.watch(settingsProvider);
  final settings = settingsAsync.valueOrNull;

  if (settings == null || !settings.enableIgnitionNotifications) {
    return;
  }

  final Map<String, bool> previousIgnitionStates = {};
  bool isFirstEmission = true;

  ref.listen<AsyncValue<List<TrackerModel>>>(installedTrackingStreamProvider, (previous, next) {
    final nextList = next.valueOrNull ?? [];
    if (nextList.isEmpty) return;

    // Inscreve dinamicamente nos tópicos do FCM de cada veículo disponível
    for (final tracker in nextList) {
      if (tracker.vehicleId != null) {
        try {
          FirebaseMessaging.instance.subscribeToTopic('vehicle_${tracker.vehicleId}');
        } catch (e) {
          debugPrint('[FCM] Erro ao inscrever no tópico do veículo ${tracker.vehicleId}: $e');
        }
      }
    }

    if (isFirstEmission) {
      for (final tracker in nextList) {
        previousIgnitionStates[tracker.id] = tracker.ignition;
      }
      isFirstEmission = false;
      return;
    }

    for (final tracker in nextList) {
      final prevIgnition = previousIgnitionStates[tracker.id];
      if (prevIgnition != null && prevIgnition != tracker.ignition) {
        final stateStr = tracker.ignition ? 'LIGADA' : 'DESLIGADA';
        final title = tracker.ignition ? 'Moto Ligada 🔑' : 'Moto Desligada 🛡️';
        final message = 'A moto ${tracker.brand} ${tracker.vehicleModel} (${tracker.plate}) foi $stateStr.';

        ref.read(notificationsProvider.notifier).addNotification(
          AppNotification(
            title: title,
            message: message,
            creationTime: DateTime.now().millisecondsSinceEpoch,
          ),
        );

        showIgnitionSnackBar(
          title: title,
          message: message,
          ignition: tracker.ignition,
        );
      }

      previousIgnitionStates[tracker.id] = tracker.ignition;
    }
  });
});
