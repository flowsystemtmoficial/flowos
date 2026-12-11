import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Configuração de lembretes de água de um hábito.
class AguaLembreteConfig {
  final bool ativo;
  final List<int> horas;
  final int alvoMl;
  const AguaLembreteConfig({required this.ativo, required this.horas, required this.alvoMl});

  static const horasPadrao = [10, 13, 16, 19];

  Map<String, dynamic> toJson() => {'ativo': ativo, 'horas': horas, 'alvoMl': alvoMl};

  factory AguaLembreteConfig.fromJson(Map<String, dynamic> j) => AguaLembreteConfig(
    ativo: j['ativo'] == true,
    horas: [for (final x in (j['horas'] as List? ?? horasPadrao)) (x as num).toInt()],
    alvoMl: (j['alvoMl'] as num?)?.toInt() ?? 2000,
  );
}

typedef AguaAddMlHandler = Future<void> Function(String habitoId, int ml);

/// Lembretes locais de água, com botões "+300 ml" e "+500 ml" na própria notificação.
/// Só Android/iOS; nas demais plataformas todos os métodos são no-op.
class AguaLembretes {
  AguaLembretes._();
  static final AguaLembretes instance = AguaLembretes._();

  static const _prefPrefix = 'agua_lembretes_';
  static const _acao300 = 'agua_300';
  static const _acao500 = 'agua_500';
  static const _idBase = 71000;

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _pronto = false;
  AguaAddMlHandler? _onAddMl;
  final List<(String, int)> _pendentes = [];
  int _tentativas = 0;

  bool get suportado => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// [onAddMl] registra a água no backend quando o usuário toca num botão da notificação.
  Future<void> init({required AguaAddMlHandler onAddMl}) async {
    if (!suportado) return;
    _onAddMl = onAddMl;
    if (!_pronto) {
      tzdata.initializeTimeZones();
      // Produto atende o Brasil (sem horário de verão desde 2019).
      tz.setLocalLocation(tz.getLocation('America/Sao_Paulo'));
      await _plugin.initialize(
        settings: InitializationSettings(
          android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
            notificationCategories: [
              DarwinNotificationCategory(
                'agua',
                actions: [
                  DarwinNotificationAction.plain(_acao300, '+300 ml'),
                  DarwinNotificationAction.plain(_acao500, '+500 ml'),
                ],
              ),
            ],
          ),
        ),
        onDidReceiveNotificationResponse: _aoResponder,
      );
      _pronto = true;
      // App aberto a partir de um botão da notificação (app estava fechado).
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final r = launch?.notificationResponse;
      if (launch?.didNotificationLaunchApp == true && r != null) _aoResponder(r);
    }
    await _processarPendentes();
    await reagendarTodos();
  }

  void _aoResponder(NotificationResponse r) {
    final ml = switch (r.actionId) {
      _acao300 => 300,
      _acao500 => 500,
      _ => null,
    };
    final habitoId = r.payload;
    if (ml == null || habitoId == null || habitoId.isEmpty) return; // toque no corpo: só abre o app
    _pendentes.add((habitoId, ml));
    _processarPendentes();
  }

  Future<void> _processarPendentes() async {
    final handler = _onAddMl;
    if (handler == null) return;
    while (_pendentes.isNotEmpty) {
      final (id, ml) = _pendentes.first;
      try {
        await handler(id, ml);
        _pendentes.removeAt(0);
      } catch (e) {
        // Sessão ainda não pronta (abertura a frio) ou sem rede: tenta de novo em alguns segundos.
        debugPrint('AguaLembretes: falha ao registrar $ml ml: $e');
        if (_tentativas++ < 3) {
          Future.delayed(const Duration(seconds: 6), _processarPendentes);
        } else {
          _pendentes.clear();
          _tentativas = 0;
        }
        return;
      }
      _tentativas = 0;
    }
  }

  Future<bool> pedirPermissao() async {
    if (!suportado) return false;
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(alert: true, badge: false, sound: true) ?? false;
  }

  Future<AguaLembreteConfig?> carregar(String habitoId) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('$_prefPrefix$habitoId');
    if (raw == null) return null;
    try {
      return AguaLembreteConfig.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (_) {
      return null;
    }
  }

  Future<void> salvar(String habitoId, AguaLembreteConfig cfg) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('$_prefPrefix$habitoId', jsonEncode(cfg.toJson()));
    await _agendar(habitoId, cfg);
  }

  /// Reagenda tudo (atualiza o texto com a meta parcial e recupera lembretes após reinício).
  Future<void> reagendarTodos() async {
    if (!_pronto) return;
    final p = await SharedPreferences.getInstance();
    for (final k in p.getKeys().where((k) => k.startsWith(_prefPrefix))) {
      final id = k.substring(_prefPrefix.length);
      final cfg = await carregar(id);
      if (cfg != null) await _agendar(id, cfg);
    }
  }

  int _notifId(String habitoId, int hora) => _idBase + (habitoId.hashCode.abs() % 900) * 30 + hora;

  Future<void> _agendar(String habitoId, AguaLembreteConfig cfg) async {
    if (!_pronto) return;
    for (var h = 0; h < 24; h++) {
      await _plugin.cancel(id: _notifId(habitoId, h));
    }
    if (!cfg.ativo) return;

    final agora = tz.TZDateTime.now(tz.local);
    for (final hora in cfg.horas.toSet().where((h) => h >= 0 && h < 24)) {
      var quando = tz.TZDateTime(tz.local, agora.year, agora.month, agora.day, hora);
      if (!quando.isAfter(agora)) quando = quando.add(const Duration(days: 1));
      final frac = ((hora - 7) / 14).clamp(0.0, 1.0);
      final parcialMl = (cfg.alvoMl * frac / 50).round() * 50;
      final corpo = parcialMl > 0
          ? 'Meta até agora: ${_fmt(parcialMl)} de ${_fmt(cfg.alvoMl)}. Já bebeu? Registre com um toque.'
          : 'Comece o dia bebendo um copo. Registre com um toque.';
      await _plugin.zonedSchedule(
        id: _notifId(habitoId, hora),
        title: '💧 Hora de beber água',
        body: corpo,
        scheduledDate: quando,
        payload: habitoId,
        matchDateTimeComponents: DateTimeComponents.time,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'agua_lembretes',
            'Lembretes de água',
            channelDescription: 'Lembretes para beber água e registrar no Triforce',
            importance: Importance.high,
            priority: Priority.high,
            actions: const [
              AndroidNotificationAction(_acao300, '+300 ml', showsUserInterface: true, cancelNotification: true),
              AndroidNotificationAction(_acao500, '+500 ml', showsUserInterface: true, cancelNotification: true),
            ],
          ),
          iOS: const DarwinNotificationDetails(categoryIdentifier: 'agua'),
        ),
      );
    }
  }

  static String _fmt(int ml) => ml >= 1000 ? '${(ml / 1000).toStringAsFixed(ml % 1000 == 0 ? 0 : 1)} L' : '$ml ml';
}
