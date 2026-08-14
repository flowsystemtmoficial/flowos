import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';

class AppNotification {
  final String title;
  final String message;
  final int creationTime;
  final String status; // 'read', 'unread'

  AppNotification({
    required this.title,
    required this.message,
    required this.creationTime,
    this.status = 'unread',
  });

  AppNotification copyWith({
    String? title,
    String? message,
    int? creationTime,
    String? status,
  }) {
    return AppNotification(
      title: title ?? this.title,
      message: message ?? this.message,
      creationTime: creationTime ?? this.creationTime,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'message': message,
      '_creationTime': creationTime,
      'status': status,
    };
  }
}

class NotificationsNotifier extends Notifier<List<AppNotification>> {
  @override
  List<AppNotification> build() {
    final config = ref.watch(appConfigProvider);
    if (config.flavor == Flavor.tracker) {
      return [
        AppNotification(
          title: 'Sistema Sentinela Inicializado',
          message: 'Seu rastreador Sentinela GPS está online e monitorando.',
          creationTime: DateTime.now().subtract(const Duration(hours: 2)).millisecondsSinceEpoch,
          status: 'unread',
        ),
        AppNotification(
          title: 'Cerca Virtual Ativa',
          message: 'A cerca de segurança foi ativada com sucesso para todos os veículos.',
          creationTime: DateTime.now().subtract(const Duration(days: 1)).millisecondsSinceEpoch,
          status: 'read',
        ),
      ];
    } else if (config.flavor == Flavor.grillflow) {
      return [
        AppNotification(
          title: 'Bem-vindo ao GrillFlow!',
          message: 'Gerencie suas comandas e mesas em tempo real.',
          creationTime: DateTime.now().subtract(const Duration(hours: 2)).millisecondsSinceEpoch,
          status: 'unread',
        ),
      ];
    } else {
      return [
        AppNotification(
          title: 'Bem-vindo ao BarberFlow!',
          message: 'Seu aplicativo foi configurado com sucesso. Comece a agendar seus clientes.',
          creationTime: DateTime.now().subtract(const Duration(hours: 2)).millisecondsSinceEpoch,
          status: 'unread',
        ),
        AppNotification(
          title: 'Novo Agendamento',
          message: 'João Silva agendou um Corte Degradê para amanhã às 14:00.',
          creationTime: DateTime.now().subtract(const Duration(days: 1)).millisecondsSinceEpoch,
          status: 'read',
        ),
      ];
    }
  }

  void addNotification(AppNotification notification) {
    state = [notification, ...state];
  }

  void markAsRead(int index) {
    if (index >= 0 && index < state.length) {
      final updated = state.toList();
      updated[index] = updated[index].copyWith(status: 'read');
      state = updated;
    }
  }
}

final notificationsProvider = NotifierProvider<NotificationsNotifier, List<AppNotification>>(() {
  return NotificationsNotifier();
});
