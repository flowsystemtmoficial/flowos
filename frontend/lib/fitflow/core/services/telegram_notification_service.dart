import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../network/convex_client.dart';
import '../providers/providers.dart';

class TelegramNotificationService {
  final ConvexClient _client;

  TelegramNotificationService({required ConvexClient client}) : _client = client;

  Future<bool> sendNotification(String message) async {
    try {
      final result = await _client.action(
        'notifications:sendTelegramNotification',
        {'message': message},
        true,
      );
      return result['success'] == true;
    } catch (e) {
      // Registrar o erro, dependendo da necessidade
      print('Erro ao enviar notificação do Telegram: $e');
      return false;
    }
  }
}

final telegramNotificationProvider = Provider<TelegramNotificationService>((ref) {
  return TelegramNotificationService(client: ref.watch(convexClientProvider));
});
