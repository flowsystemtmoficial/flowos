import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';
import '../network/convex_client.dart';

class AppNotification {
  final String? id;
  final String title;
  final String message;
  final int creationTime;
  final String status; // 'read', 'unread'

  AppNotification({
    this.id,
    required this.title,
    required this.message,
    required this.creationTime,
    this.status = 'unread',
  });

  AppNotification copyWith({
    String? id,
    String? title,
    String? message,
    int? creationTime,
    String? status,
  }) {
    return AppNotification(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      creationTime: creationTime ?? this.creationTime,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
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
      // Inicia a busca assíncrona de alertas reais em background
      Future.microtask(() => fetchNotifications());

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
          title: 'Bem-vindo ao Agenda OS!',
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

  Future<void> fetchNotifications() async {
    try {
      final convex = ref.read(convexClientProvider);
      final config = ref.read(appConfigProvider);

      if (config.flavor == Flavor.tracker) {
        final List<AppNotification> list = [];

        final rawAlerts = await convex.query('gt_alerts:list', {});
        if (rawAlerts != null && rawAlerts is List) {
          for (final t in rawAlerts) {
            final alertId = t['_id'] as String?;
            final alertType = t['alertType'] as String? ?? 'info';
            final message = t['message'] as String? ?? 'Alerta recebido';
            final createdAt = t['createdAt'] as int? ?? DateTime.now().millisecondsSinceEpoch;
            final acknowledged = t['acknowledged'] as bool? ?? false;

            String title = 'Alerta de Segurança ⚠️';
            if (alertType == 'ignition_on') {
              title = 'Moto Ligada 🔑';
            } else if (alertType == 'ignition_off') {
              title = 'Moto Desligada 🛡️';
            } else if (alertType == 'speed') {
              title = 'Excesso de Velocidade ⚡';
            } else if (alertType == 'fence_enter') {
              title = 'Entrou na Cerca Virtual 📍';
            } else if (alertType == 'fence_exit') {
              title = 'Saiu da Cerca Virtual 🚨';
            } else if (alertType == 'sos') {
              title = 'Alerta de Pânico SOS 🆘';
            } else if (alertType == 'low_battery') {
              title = 'Bateria Fraca 🔋';
            } else if (alertType == 'power_cut') {
              title = 'Energia Desconectada 🔌';
            } else if (alertType == 'tow') {
              title = 'Possível Reboque 🚜';
            }

            list.add(AppNotification(
              id: alertId,
              title: title,
              message: message,
              creationTime: createdAt,
              status: acknowledged ? 'read' : 'unread',
            ));
          }
        }

        try {
          final rawBilling = await convex.query('gt_notifications:list', {});
          if (rawBilling != null && rawBilling is List) {
            for (final n in rawBilling) {
              final id = (n['_id'] ?? n['id']) as String?;
              final title = n['title'] as String? ?? 'Mensalidade';
              final message = n['message'] as String? ?? '';
              final status = n['status'] as String? ?? 'unread';
              final createdRaw = n['createdAt'] ?? n['_creationTime'];
              int creationTime;
              if (createdRaw is int) {
                creationTime = createdRaw;
              } else if (createdRaw is String) {
                creationTime = DateTime.tryParse(createdRaw)?.millisecondsSinceEpoch
                    ?? DateTime.now().millisecondsSinceEpoch;
              } else {
                creationTime = DateTime.now().millisecondsSinceEpoch;
              }

              list.add(AppNotification(
                id: id == null ? null : 'billing:$id',
                title: title,
                message: message,
                creationTime: creationTime,
                status: status == 'read' ? 'read' : 'unread',
              ));
            }
          }
        } catch (e) {
          print('[NotificationsNotifier] Erro ao carregar notificações de cobrança: $e');
        }

        list.sort((a, b) => b.creationTime.compareTo(a.creationTime));
        state = list;
      }
    } catch (e) {
      print('[NotificationsNotifier] Erro ao carregar notificações do servidor: $e');
    }
  }

  void addNotification(AppNotification notification) {
    state = [notification, ...state];
  }

  Future<void> markAsRead(int index) async {
    if (index >= 0 && index < state.length) {
      final target = state[index];
      
      // Atualização otimista local
      final updated = state.toList();
      updated[index] = target.copyWith(status: 'read');
      state = updated;

      if (target.id != null) {
        try {
          final convex = ref.read(convexClientProvider);
          if (target.id!.startsWith('billing:')) {
            await convex.mutation('gt_notifications:acknowledge', {
              'id': target.id!.substring('billing:'.length),
            });
          } else {
            await convex.mutation('gt_alerts:acknowledge', {'id': target.id});
          }
        } catch (e) {
          print('[NotificationsNotifier] Erro ao marcar alerta como lido no servidor: $e');
        }
      }
    }
  }

  Future<void> markAllAsRead() async {
    // Atualização otimista local
    state = state.map((notification) => notification.copyWith(status: 'read')).toList();

    final config = ref.read(appConfigProvider);
    if (config.flavor == Flavor.tracker) {
      try {
        final convex = ref.read(convexClientProvider);
        await Future.wait([
          convex.mutation('gt_alerts:acknowledgeAll', {}),
          convex.mutation('gt_notifications:acknowledgeAll', {}),
        ]);
      } catch (e) {
        print('[NotificationsNotifier] Erro ao marcar todos os alertas como lidos no servidor: $e');
      }
    }
  }
}

final notificationsProvider = NotifierProvider<NotificationsNotifier, List<AppNotification>>(() {
  return NotificationsNotifier();
});
