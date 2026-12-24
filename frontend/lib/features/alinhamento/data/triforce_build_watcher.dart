import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/utils/web_utils.dart';

/// Workflow de build (parâmetro `workflow` da API) → nome e tela de versões.
const _kWorkflows = <String, ({String label, String route})>{
  'fitflow': (label: 'FitFlow', route: '/alinhamento/operacao/plataformas/fitflow/versoes'),
  'sentinela': (label: 'Sentinela GPS', route: '/alinhamento/operacao/plataformas/sentinela/versoes'),
  'autoflow': (label: 'AutoFlow', route: '/alinhamento/operacao/plataformas/autoflow/versoes'),
  'imobgrowth': (label: 'ImobGrowth', route: '/alinhamento/operacao/infra-ia/imobgrowth/app'),
  'corretorlink': (label: 'CorretorLink', route: '/alinhamento/operacao/plataformas/corretorlink/versoes'),
  'bioflow': (label: 'BioFlow', route: '/alinhamento/operacao/plataformas/bioflow/versoes'),
  'triforce': (label: 'Triforce', route: '/alinhamento/operacao/plataformas/triforce/versoes'),
};

/// Aviso de build finalizado, exibido na central de notificações.
class BuildNotice {
  final String chave;
  final String app;
  final int runNumber;
  final String conclusion; // success | failure | cancelled
  final String route;
  final DateTime at;

  const BuildNotice({
    required this.chave,
    required this.app,
    required this.runNumber,
    required this.conclusion,
    required this.route,
    required this.at,
  });

  bool get ok => conclusion == 'success';

  String get titulo => switch (conclusion) {
        'success' => 'Build do $app #$runNumber concluído',
        'cancelled' => 'Build do $app #$runNumber cancelado',
        _ => 'Build do $app #$runNumber falhou',
      };

  String get texto => switch (conclusion) {
        'success' => 'APK pronto para distribuição. Toque para ver as versões.',
        'cancelled' => 'A execução foi cancelada no GitHub Actions.',
        _ => 'Houve erro na compilação. Toque para abrir os logs.',
      };

  /// Formato compatível com os itens da Central de Notificações.
  Map<String, dynamic> toItem() => {
        'chave': chave,
        'tipo': 'build',
        'ok': ok,
        'emoji': ok ? '✅' : (conclusion == 'cancelled' ? '⚠️' : '❌'),
        'titulo': titulo,
        'texto': texto,
        'rota': route,
      };
}

class BuildWatcherState {
  final List<BuildNotice> notices;

  /// Aviso ainda não exibido como toast (consumido por [BuildWatcher.takeToast]).
  final BuildNotice? pendingToast;

  const BuildWatcherState({this.notices = const [], this.pendingToast});
}

/// Vigia global: enquanto o Triforce estiver aberto, acompanha os builds do
/// GitHub Actions e avisa (som + sino + notificação do navegador) quando um
/// termina, em qualquer tela. Rápido (5s) só enquanto há build rodando; caso
/// contrário varre todos os apps a cada 60s para descobrir builds novos.
class BuildWatcher extends Notifier<BuildWatcherState> {
  static const _fastEvery = Duration(seconds: 5);
  static const _discoveryEvery = Duration(seconds: 60);

  Timer? _timer;
  bool _busy = false;
  bool _baselineDone = false;
  DateTime _lastFull = DateTime.fromMillisecondsSinceEpoch(0);
  final DateTime _startedAt = DateTime.now().toUtc();

  /// runId → já visto em andamento.
  final Set<int> _seenActive = {};

  /// runId → já notificado/ignorado (concluído).
  final Set<int> _done = {};

  /// Workflows com build em andamento (poll rápido).
  final Set<String> _activeWorkflows = {};

  @override
  BuildWatcherState build() {
    requestWebNotificationPermission();
    _timer = Timer.periodic(_fastEvery, (_) => _tick());
    ref.onDispose(() => _timer?.cancel());
    Future.microtask(_tick);
    return const BuildWatcherState();
  }

  Future<void> _tick() async {
    if (_busy) return;
    _busy = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      if (token.isEmpty) return;

      final now = DateTime.now();
      final full = now.difference(_lastFull) >= _discoveryEvery;
      final targets = full ? _kWorkflows.keys.toList() : _activeWorkflows.toList();
      if (targets.isEmpty) return;
      if (full) _lastFull = now;

      final auth = ref.read(authServiceProvider);
      final results = await Future.wait(
        targets.map((wf) => auth
            .getAndroidBuildRuns(token: token, workflow: wf)
            .then((r) => (wf, r))
            .catchError((_) => (wf, const <Map<String, dynamic>>[]))),
      );

      for (final (wf, runs) in results) {
        var active = false;
        for (final run in runs) {
          final id = (run['id'] as num?)?.toInt();
          if (id == null) continue;
          final status = run['status']?.toString() ?? '';
          if (status == 'queued' || status == 'in_progress') {
            active = true;
            _seenActive.add(id);
          } else if (status == 'completed' && !_done.contains(id)) {
            _done.add(id);
            if (_shouldNotify(id, run)) _notify(wf, run);
          }
        }
        if (active) {
          _activeWorkflows.add(wf);
        } else {
          _activeWorkflows.remove(wf);
        }
      }
      _baselineDone = true;
    } catch (e) {
      if (kDebugMode) debugPrint('BuildWatcher: $e');
    } finally {
      _busy = false;
    }
  }

  /// Só avisa builds vistos em andamento, ou que nasceram depois que o
  /// Triforce abriu (terminaram entre duas varreduras). Histórico antigo não.
  bool _shouldNotify(int id, Map<String, dynamic> run) {
    if (!_baselineDone) return false;
    if (_seenActive.contains(id)) return true;
    final created = DateTime.tryParse(run['createdAt']?.toString() ?? '');
    return created != null && created.toUtc().isAfter(_startedAt);
  }

  void _notify(String wf, Map<String, dynamic> run) {
    final meta = _kWorkflows[wf]!;
    final conclusion = run['conclusion']?.toString() ?? 'failure';
    final notice = BuildNotice(
      chave: 'build:$wf:${run['id']}',
      app: meta.label,
      runNumber: (run['runNumber'] as num?)?.toInt() ?? 0,
      conclusion: conclusion,
      route: meta.route,
      at: DateTime.now(),
    );
    state = BuildWatcherState(
      notices: [notice, ...state.notices].take(20).toList(),
      pendingToast: notice,
    );

    // Com o push ativo, o som e a notificação chegam por ele (triforce_push.dart).
    if (isWebPushActive) return;
    final played = playWebNotificationSound(success: notice.ok);
    if (!played && !kIsWeb) {
      SystemSound.play(SystemSoundType.alert);
    }
    showWebNotification(notice.titulo, notice.texto);
  }

  /// Entrega o toast pendente uma única vez (vários widgets podem escutar).
  BuildNotice? takeToast() {
    final t = state.pendingToast;
    if (t == null) return null;
    state = BuildWatcherState(notices: state.notices);
    return t;
  }

  void dismiss(Iterable<String> chaves) {
    final set = chaves.toSet();
    state = BuildWatcherState(
      notices: state.notices.where((n) => !set.contains(n.chave)).toList(),
      pendingToast: state.pendingToast,
    );
  }
}

final buildWatcherProvider =
    NotifierProvider<BuildWatcher, BuildWatcherState>(BuildWatcher.new);
