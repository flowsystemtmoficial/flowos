import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/providers/providers.dart';

class _ScoreHistoryEntry {
  final String description;
  final int pointsA;
  final int advA;
  final int penA;
  final int pointsB;
  final int advB;
  final int penB;

  const _ScoreHistoryEntry({
    required this.description,
    required this.pointsA,
    required this.advA,
    required this.penA,
    required this.pointsB,
    required this.advB,
    required this.penB,
  });
}

class BjjScoreboardTelaoPage extends ConsumerStatefulWidget {
  final String? eventId;
  final String? initialMatId;
  final String? initialDivisionKey;
  final String? initialMatchId;
  final bool tvDisplayOnly;
  final VoidCallback? onCloseController;
  final Future<void> Function(String divisionKey, String matchId, String winnerId)?
      onAdvanceWinnerInBracket;

  const BjjScoreboardTelaoPage({
    super.key,
    this.eventId,
    this.initialMatId,
    this.initialDivisionKey,
    this.initialMatchId,
    this.tvDisplayOnly = false,
    this.onCloseController,
    this.onAdvanceWinnerInBracket,
  });

  @override
  ConsumerState<BjjScoreboardTelaoPage> createState() => _BjjScoreboardTelaoPageState();
}

class _BjjScoreboardTelaoPageState extends ConsumerState<BjjScoreboardTelaoPage> {
  final FocusNode _keyboardFocusNode = FocusNode();

  // Evento e chaves carregadas publicamente
  String _eventTitle = 'OPEN JIU-JITSU CHAMPIONSHIP';
  List<dynamic> _brackets = [];
  bool _isLoadingBrackets = true;

  // Tatame e Sincronização Ao Vivo
  late String _matId;
  final bool _liveSyncEnabled = true;
  bool _isTvDisplayOnlyMode = false; // Modo TV Limpo (oculta botões de controle)
  bool _useHorizontalIbjjfLayout = true; // true = barras horizontais IBJJF, false = Lado a Lado Arena
  int _lastSyncedTimestamp = 0;
  int _lastLocalPushMs = 0;
  Timer? _syncPollTimer;

  // Vínculo com a luta da chave (para permitir avançar vencedor na chave direto pelo app)
  String? _activeDivisionKey;
  String? _activeMatchId;
  String? _compAId;
  String? _compBId;

  // Dados da luta atual
  String _divisionLabel = 'GI • ADULTO • CATEGORIA OFICIAL';
  String _roundLabel = 'LUTA OFICIAL';
  String _nextFightLabel = '';

  // Atleta A (Superior / Esquerda)
  String _nameA = 'ATLETA 1';
  String _academyA = 'EQUIPE / ACADEMIA';
  String _beltA = 'Azul';
  String? _photoA;
  int _pointsA = 0;
  int _advA = 0;
  int _penA = 0;

  // Atleta B (Inferior / Direita)
  String _nameB = 'ATLETA 2';
  String _academyB = 'EQUIPE / ACADEMIA';
  String _beltB = 'Azul';
  String? _photoB;
  int _pointsB = 0;
  int _advB = 0;
  int _penB = 0;

  // Cronômetro
  int _initialDurationSeconds = 300; // 5:00 padrão
  int _remainingSeconds = 300;
  bool _isRunning = false;
  bool _timeExpiredAlert = false;
  Timer? _countdownTimer;

  // Vencedor declarado (Overlay de Vitória na TV)
  String? _winnerSide; // 'A' ou 'B'
  String? _winMethod; // 'PONTOS', 'FINALIZAÇÃO', 'DECISÃO DO ÁRBITRO', 'W.O. / DQ'

  // Histórico p/ Desfazer (Undo)
  final List<_ScoreHistoryEntry> _history = [];

  static String _normalizeMatId(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '1';
    final match = RegExp(r'(\d+)').firstMatch(raw);
    if (match != null) return match.group(1)!;
    return raw.trim();
  }

  @override
  void initState() {
    super.initState();
    _matId = _normalizeMatId(widget.initialMatId);
    _isTvDisplayOnlyMode = widget.tvDisplayOnly;
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _loadPublicEventBrackets();
    _fetchRemoteStateNow(forceApply: true);
    _startSyncPolling();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _syncPollTimer?.cancel();
    _keyboardFocusNode.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _loadPublicEventBrackets() async {
    setState(() => _isLoadingBrackets = true);
    try {
      final client = ref.read(convexClientProvider);
      final res = await client.query('events:getOpemPublicBrackets', {
        if (widget.eventId != null && widget.eventId!.isNotEmpty) 'eventId': widget.eventId,
      }) as Map<String, dynamic>?;

      if (!mounted) return;
      final ev = res?['event'] as Map<String, dynamic>?;
      final brackets = res?['brackets'] as List<dynamic>? ?? [];

      setState(() {
        if (ev?['title'] != null && ev!['title'].toString().trim().isNotEmpty) {
          _eventTitle = ev['title'].toString().trim().toUpperCase();
        }
        _brackets = brackets;
        _isLoadingBrackets = false;
      });

      // Se veio divisionKey/matchId na URL ou abertura do modal, seleciona a luta automaticamente
      if (widget.initialDivisionKey != null && widget.initialDivisionKey!.isNotEmpty) {
        _selectMatchFromParameters(widget.initialDivisionKey!, widget.initialMatchId);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingBrackets = false);
    }
  }

  void _selectMatchFromParameters(String divisionKey, String? matchId) {
    for (final b in _brackets) {
      if (b is! Map<String, dynamic>) continue;
      if (b['divisionKey']?.toString() != divisionKey) continue;
      final rounds = (b['bracket'] as Map<String, dynamic>?)?['rounds'] as List<dynamic>? ?? [];
      for (final r in rounds) {
        final matches = r['matches'] as List<dynamic>? ?? [];
        for (var i = 0; i < matches.length; i++) {
          final m = matches[i] as Map<String, dynamic>;
          if (matchId == null || matchId.isEmpty || m['matchId']?.toString() == matchId) {
            final compA = m['competitorA'] as Map<String, dynamic>?;
            final compB = m['competitorB'] as Map<String, dynamic>?;
            if (compA != null || compB != null) {
              _applyBracketMatchToScoreboard(
                division: b,
                match: m,
                roundTitle: _formatRoundTitle(matches.length, (r['roundIndex'] as int?) ?? 0),
              );
              return;
            }
          }
        }
      }
    }
  }

  Future<void> _fetchRemoteStateNow({bool forceApply = false}) async {
    if (!_liveSyncEnabled) return;
    Map<String, dynamic>? bestState;
    int bestUpdatedAt = 0;

    // 1. Tenta ler da VPS (sincronização entre quaisquer dispositivos / Smart TVs)
    try {
      final client = ref.read(convexClientProvider);
      final remote = await client.query('events:getPublicScoreboard', {
        'eventId': widget.eventId ?? 'default',
        'matId': _matId,
      }) as Map<String, dynamic>?;
      if (remote != null) {
        bestState = remote;
        bestUpdatedAt = (remote['updatedAt'] as num?)?.toInt() ?? 0;
      }
    } catch (_) {}

    // 2. Fallback / aceleração instantânea via SharedPreferences (abas no mesmo computador)
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final localJson = prefs.getString('bjj_live_scoreboard_mat_$_matId');
      if (localJson != null && localJson.isNotEmpty) {
        final localMap = jsonDecode(localJson) as Map<String, dynamic>;
        final localTs = (localMap['updatedAt'] as num?)?.toInt() ?? 0;
        if (localTs > bestUpdatedAt) {
          if (localMap['isRunning'] == true &&
              localMap['baseRemainingSeconds'] is num &&
              localTs > 0) {
            final elapsedSec =
                ((DateTime.now().millisecondsSinceEpoch - localTs) ~/ 1000).clamp(0, 36000);
            final baseRem = (localMap['baseRemainingSeconds'] as num).toInt();
            final liveRem = (baseRem - elapsedSec).clamp(0, 36000);
            localMap['remainingSeconds'] = liveRem;
            localMap['isRunning'] = liveRem > 0;
            localMap['timeExpired'] = liveRem == 0;
          }
          bestState = localMap;
          bestUpdatedAt = localTs;
        }
      }
    } catch (_) {}

    if (bestState == null || !mounted) return;
    if (forceApply || bestUpdatedAt >= _lastSyncedTimestamp) {
      _lastSyncedTimestamp = bestUpdatedAt;
      _applyRemoteState(bestState);
    }
  }

  void _startSyncPolling() {
    _syncPollTimer?.cancel();
    _syncPollTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!_liveSyncEnabled) return;
      // Se este dispositivo acabou de enviar uma atualização, aguarda 1.2s para não sobrescrever
      if (!_isTvDisplayOnlyMode &&
          DateTime.now().millisecondsSinceEpoch - _lastLocalPushMs < 1200) {
        return;
      }
      await _fetchRemoteStateNow(forceApply: _isTvDisplayOnlyMode);
    });
  }

  Future<void> _pushLiveState() async {
    if (!_liveSyncEnabled || _isTvDisplayOnlyMode) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    _lastLocalPushMs = now;
    _lastSyncedTimestamp = now;
    final statePayload = <String, dynamic>{
      'eventTitle': _eventTitle,
      'divisionLabel': _divisionLabel,
      'roundLabel': _roundLabel,
      'nextFightLabel': _nextFightLabel,
      'nameA': _nameA,
      'academyA': _academyA,
      'beltA': _beltA,
      'photoA': _photoA,
      'pointsA': _pointsA,
      'advA': _advA,
      'penA': _penA,
      'nameB': _nameB,
      'academyB': _academyB,
      'beltB': _beltB,
      'photoB': _photoB,
      'pointsB': _pointsB,
      'advB': _advB,
      'penB': _penB,
      'initialDurationSeconds': _initialDurationSeconds,
      'remainingSeconds': _remainingSeconds,
      'baseRemainingSeconds': _remainingSeconds,
      'isRunning': _isRunning,
      'winnerSide': _winnerSide,
      'winMethod': _winMethod,
      'useHorizontalIbjjfLayout': _useHorizontalIbjjfLayout,
      'updatedAt': now,
    };

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('bjj_live_scoreboard_mat_$_matId', jsonEncode(statePayload));
    } catch (_) {}

    try {
      final client = ref.read(convexClientProvider);
      final res = await client.mutation('events:setPublicScoreboard', {
        'eventId': widget.eventId ?? 'default',
        'matId': _matId,
        'state': statePayload,
      }) as Map<String, dynamic>?;
      final serverTs = (res?['updatedAt'] as num?)?.toInt();
      if (serverTs != null) _lastSyncedTimestamp = serverTs;
    } catch (_) {}
  }

  void _startPassiveDisplayTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (!_isRunning) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds > 1) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
        setState(() {
          _remainingSeconds = 0;
          _isRunning = false;
          _timeExpiredAlert = true;
        });
        _triggerEndBuzzer();
      }
    });
  }

  void _applyRemoteState(Map<String, dynamic> remote) {
    final remoteRunning = remote['isRunning'] == true;
    final remoteRemaining = (remote['remainingSeconds'] as num?)?.toInt() ?? _remainingSeconds;
    final remoteExpired = remote['timeExpired'] == true || (remoteRemaining == 0 && _isRunning);

    final wasRunning = _isRunning;
    final wasExpired = _timeExpiredAlert;

    setState(() {
      if (remote['eventTitle'] != null && remote['eventTitle'].toString().trim().isNotEmpty) {
        _eventTitle = remote['eventTitle'].toString();
      }
      _divisionLabel = (remote['divisionLabel'] ?? _divisionLabel).toString();
      _roundLabel = (remote['roundLabel'] ?? _roundLabel).toString();
      _nextFightLabel = (remote['nextFightLabel'] ?? _nextFightLabel).toString();
      _nameA = (remote['nameA'] ?? _nameA).toString();
      _academyA = (remote['academyA'] ?? _academyA).toString();
      _beltA = (remote['beltA'] ?? _beltA).toString();
      _photoA = remote['photoA']?.toString();
      _pointsA = (remote['pointsA'] as num?)?.toInt() ?? _pointsA;
      _advA = (remote['advA'] as num?)?.toInt() ?? _advA;
      _penA = (remote['penA'] as num?)?.toInt() ?? _penA;
      _nameB = (remote['nameB'] ?? _nameB).toString();
      _academyB = (remote['academyB'] ?? _academyB).toString();
      _beltB = (remote['beltB'] ?? _beltB).toString();
      _photoB = remote['photoB']?.toString();
      _pointsB = (remote['pointsB'] as num?)?.toInt() ?? _pointsB;
      _advB = (remote['advB'] as num?)?.toInt() ?? _advB;
      _penB = (remote['penB'] as num?)?.toInt() ?? _penB;
      _initialDurationSeconds =
          (remote['initialDurationSeconds'] as num?)?.toInt() ?? _initialDurationSeconds;
      if (remote['useHorizontalIbjjfLayout'] is bool) {
        _useHorizontalIbjjfLayout = remote['useHorizontalIbjjfLayout'] as bool;
      }
      _winnerSide = remote['winnerSide']?.toString();
      _winMethod = remote['winMethod']?.toString();

      if (remoteRunning && !wasRunning) {
        _remainingSeconds = remoteRemaining;
        _isRunning = true;
        _timeExpiredAlert = false;
      } else if (!remoteRunning && wasRunning) {
        _countdownTimer?.cancel();
        _isRunning = false;
        _remainingSeconds = remoteRemaining;
        if (remoteExpired) _timeExpiredAlert = true;
      } else if (remoteRunning && wasRunning) {
        if ((remoteRemaining - _remainingSeconds).abs() > 1) {
          _remainingSeconds = remoteRemaining;
        }
      } else {
        _remainingSeconds = remoteRemaining;
        if (remoteRemaining > 0) _timeExpiredAlert = false;
      }
    });

    if (remoteRunning && !wasRunning) {
      _startPassiveDisplayTimer();
    }
    if (remoteExpired && !wasExpired && remoteRemaining == 0) {
      _triggerEndBuzzer();
    }
  }

  // ── Controle de Tempo ──────────────────────────────────────────────────
  void _toggleTimer() {
    if (_isRunning) {
      _pauseTimer();
    } else {
      _startTimer();
    }
  }

  void _startTimer() {
    if (_remainingSeconds <= 0) {
      setState(() {
        _remainingSeconds = _initialDurationSeconds;
        _timeExpiredAlert = false;
      });
    }
    _countdownTimer?.cancel();
    setState(() {
      _isRunning = true;
      _timeExpiredAlert = false;
      _winnerSide = null;
      _winMethod = null;
    });
    _pushLiveState();

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds > 1) {
        setState(() => _remainingSeconds--);
      } else {
        timer.cancel();
        setState(() {
          _remainingSeconds = 0;
          _isRunning = false;
          _timeExpiredAlert = true;
        });
        _triggerEndBuzzer();
        _pushLiveState();
      }
    });
  }

  void _pauseTimer() {
    _countdownTimer?.cancel();
    setState(() => _isRunning = false);
    _pushLiveState();
  }

  void _resetTimer({int? newDurationSeconds, bool resetScores = false}) {
    _countdownTimer?.cancel();
    setState(() {
      _isRunning = false;
      _timeExpiredAlert = false;
      if (newDurationSeconds != null) {
        _initialDurationSeconds = newDurationSeconds;
      }
      _remainingSeconds = _initialDurationSeconds;
      if (resetScores) {
        _pointsA = 0;
        _advA = 0;
        _penA = 0;
        _pointsB = 0;
        _advB = 0;
        _penB = 0;
        _winnerSide = null;
        _winMethod = null;
        _history.clear();
      }
    });
    _pushLiveState();
  }

  void _adjustSeconds(int delta) {
    setState(() {
      _remainingSeconds = (_remainingSeconds + delta).clamp(0, 3600);
      _timeExpiredAlert = false;
    });
    _pushLiveState();
  }

  Future<void> _triggerEndBuzzer() async {
    // Emite sequência de alertas sonoros e táteis do sistema
    for (var i = 0; i < 4; i++) {
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.heavyImpact();
      await Future.delayed(const Duration(milliseconds: 280));
    }
  }

  // ── Controle de Pontos / Vantagens / Punições ──────────────────────────
  void _saveHistorySnapshot(String description) {
    _history.add(
      _ScoreHistoryEntry(
        description: description,
        pointsA: _pointsA,
        advA: _advA,
        penA: _penA,
        pointsB: _pointsB,
        advB: _advB,
        penB: _penB,
      ),
    );
    if (_history.length > 40) {
      _history.removeAt(0);
    }
  }

  void _undoLastScore() {
    if (_history.isEmpty) return;
    final last = _history.removeLast();
    setState(() {
      _pointsA = last.pointsA;
      _advA = last.advA;
      _penA = last.penA;
      _pointsB = last.pointsB;
      _advB = last.advB;
      _penB = last.penB;
      _winnerSide = null;
      _winMethod = null;
    });
    _pushLiveState();
  }

  void _addPoints(String side, int delta, {String? moveLabel}) {
    final athleteName = side == 'A' ? _nameA : _nameB;
    _saveHistorySnapshot('${delta > 0 ? '+$delta' : '$delta'} pts (${moveLabel ?? 'Ajuste'}) — $athleteName');
    setState(() {
      if (side == 'A') {
        _pointsA = (_pointsA + delta).clamp(0, 999);
      } else {
        _pointsB = (_pointsB + delta).clamp(0, 999);
      }
    });
    _pushLiveState();
  }

  void _addAdvantage(String side, int delta) {
    final athleteName = side == 'A' ? _nameA : _nameB;
    _saveHistorySnapshot('${delta > 0 ? '+$delta' : '$delta'} Vantagem — $athleteName');
    setState(() {
      if (side == 'A') {
        _advA = (_advA + delta).clamp(0, 99);
      } else {
        _advB = (_advB + delta).clamp(0, 99);
      }
    });
    _pushLiveState();
  }

  void _addPenalty(String side, int delta) {
    final athleteName = side == 'A' ? _nameA : _nameB;
    _saveHistorySnapshot('${delta > 0 ? '+$delta' : '$delta'} Punição — $athleteName');
    setState(() {
      if (side == 'A') {
        _penA = (_penA + delta).clamp(0, 99);
      } else {
        _penB = (_penB + delta).clamp(0, 99);
      }
    });
    _pushLiveState();
  }

  // ── Seleção de Luta a partir das Chaves do Evento ─────────────────────
  int _suggestDurationForDivision(String divisionLabel, String belt) {
    final upper = '$divisionLabel $belt'.toUpperCase();
    if (upper.contains('MIRIM') || upper.contains('4-5') || upper.contains('6-7') || upper.contains('8-9')) {
      return 180; // 3:00
    }
    if (upper.contains('KIDS') ||
        upper.contains('INFANTIL') ||
        upper.contains('10-11') ||
        upper.contains('12-13') ||
        upper.contains('14-15') ||
        ['CINZA', 'AMARELA', 'LARANJA', 'VERDE'].any((b) => upper.contains(b))) {
      return 240; // 4:00
    }
    if (upper.contains('MASTER')) {
      return 300; // 5:00
    }
    if (upper.contains('PRETA')) return 600; // 10:00
    if (upper.contains('MARROM')) return 480; // 8:00
    if (upper.contains('ROXA')) return 420; // 7:00
    if (upper.contains('AZUL')) return 360; // 6:00
    return 300; // 5:00 (Branca / Juvenil / Padrão)
  }

  String _formatRoundTitle(int matchesCount, int roundIndex) {
    if (matchesCount == 1) return 'GRANDE FINAL';
    if (matchesCount == 2) return 'SEMIFINAL';
    if (matchesCount == 4) return 'QUARTAS DE FINAL';
    return 'RODADA ${roundIndex + 1}';
  }

  void _applyBracketMatchToScoreboard({
    required Map<String, dynamic> division,
    required Map<String, dynamic> match,
    required String roundTitle,
    String? nextFightText,
  }) {
    final divLabel = (division['divisionLabel'] ?? division['divisionKey'] ?? 'CATEGORIA').toString();
    final compA = match['competitorA'] as Map<String, dynamic>?;
    final compB = match['competitorB'] as Map<String, dynamic>?;

    final beltA = (compA?['belt'] ?? _extractBeltFromLabel(divLabel)).toString();
    final beltB = (compB?['belt'] ?? beltA).toString();
    final suggestedDuration = _suggestDurationForDivision(divLabel, beltA);

    _countdownTimer?.cancel();
    setState(() {
      _activeDivisionKey = division['divisionKey']?.toString();
      _activeMatchId = match['matchId']?.toString();
      _compAId = (compA?['id'] ?? compA?['registrationId'])?.toString();
      _compBId = (compB?['id'] ?? compB?['registrationId'])?.toString();

      _divisionLabel = divLabel.toUpperCase();
      _roundLabel = roundTitle.toUpperCase();
      if (nextFightText != null) _nextFightLabel = nextFightText;

      _nameA = (compA?['name'] ?? 'ATLETA 1').toString().toUpperCase();
      _academyA = (compA?['academy'] ?? 'EQUIPE').toString().trim().isEmpty
          ? 'ATLETA OFICIAL'
          : compA!['academy'].toString().toUpperCase();
      _beltA = beltA.isEmpty ? 'Azul' : beltA;
      _photoA = compA?['photoUrl']?.toString();

      _nameB = (compB?['name'] ?? 'ATLETA 2').toString().toUpperCase();
      _academyB = (compB?['academy'] ?? 'EQUIPE').toString().trim().isEmpty
          ? 'ATLETA OFICIAL'
          : compB!['academy'].toString().toUpperCase();
      _beltB = beltB.isEmpty ? 'Azul' : beltB;
      _photoB = compB?['photoUrl']?.toString();

      _pointsA = 0;
      _advA = 0;
      _penA = 0;
      _pointsB = 0;
      _advB = 0;
      _penB = 0;
      _winnerSide = null;
      _winMethod = null;
      _history.clear();

      _isRunning = false;
      _timeExpiredAlert = false;
      _initialDurationSeconds = suggestedDuration;
      _remainingSeconds = suggestedDuration;
    });
    _pushLiveState();
  }

  String _extractBeltFromLabel(String label) {
    for (final b in const ['Branca', 'Cinza', 'Amarela', 'Laranja', 'Verde', 'Azul', 'Roxa', 'Marrom', 'Preta']) {
      if (label.toLowerCase().contains(b.toLowerCase())) return b;
    }
    return 'Azul';
  }

  Color _getBeltColor(String belt) {
    final b = belt.toLowerCase();
    if (b.contains('branca')) return const Color(0xFFF8FAFC);
    if (b.contains('cinza')) return const Color(0xFF94A3B8);
    if (b.contains('amarela')) return const Color(0xFFFACC15);
    if (b.contains('laranja')) return const Color(0xFFFB923C);
    if (b.contains('verde')) return const Color(0xFF22C55E);
    if (b.contains('azul')) return const Color(0xFF3B82F6);
    if (b.contains('roxa')) return const Color(0xFFA855F7);
    if (b.contains('marrom')) return const Color(0xFF92400E);
    if (b.contains('preta')) return const Color(0xFFEF4444);
    return const Color(0xFF3B82F6);
  }

  String _formatClock(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  String? _computeLeadingSide() {
    if (_pointsA != _pointsB) return _pointsA > _pointsB ? 'A' : 'B';
    if (_advA != _advB) return _advA > _advB ? 'A' : 'B';
    if (_penA != _penB) return _penA < _penB ? 'A' : 'B';
    return null;
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.space) {
      _toggleTimer();
    } else if (key == LogicalKeyboardKey.keyR) {
      _resetTimer();
    } else if (key == LogicalKeyboardKey.keyZ) {
      _undoLastScore();
    } else if (key == LogicalKeyboardKey.keyH) {
      setState(() => _isTvDisplayOnlyMode = !_isTvDisplayOnlyMode);
    } else if (key == LogicalKeyboardKey.keyQ) {
      _addPoints('A', 2, moveLabel: 'Queda/Raspagem');
    } else if (key == LogicalKeyboardKey.keyW) {
      _addPoints('A', 3, moveLabel: 'Passagem');
    } else if (key == LogicalKeyboardKey.keyE) {
      _addPoints('A', 4, moveLabel: 'Montada/Costas');
    } else if (key == LogicalKeyboardKey.keyA) {
      _addAdvantage('A', 1);
    } else if (key == LogicalKeyboardKey.keyS) {
      _addPenalty('A', 1);
    } else if (key == LogicalKeyboardKey.keyU) {
      _addPoints('B', 2, moveLabel: 'Queda/Raspagem');
    } else if (key == LogicalKeyboardKey.keyI) {
      _addPoints('B', 3, moveLabel: 'Passagem');
    } else if (key == LogicalKeyboardKey.keyO) {
      _addPoints('B', 4, moveLabel: 'Montada/Costas');
    } else if (key == LogicalKeyboardKey.keyJ) {
      _addAdvantage('B', 1);
    } else if (key == LogicalKeyboardKey.keyK) {
      _addPenalty('B', 1);
    }
  }

  // ── Modais de Apoio (Selecionar Luta da Chave / Editar Nomes / Declarar Vencedor) ──
  Future<void> _openMatchSelectorModal() async {
    String searchQuery = '';
    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final allMatches = <Map<String, dynamic>>[];
            for (final b in _brackets) {
              if (b is! Map<String, dynamic>) continue;
              final divLabel = (b['divisionLabel'] ?? b['divisionKey'] ?? '').toString();
              final rounds = (b['bracket'] as Map<String, dynamic>?)?['rounds'] as List<dynamic>? ?? [];
              for (final r in rounds) {
                final rIdx = (r['roundIndex'] as int?) ?? 0;
                final matches = r['matches'] as List<dynamic>? ?? [];
                for (var mIdx = 0; mIdx < matches.length; mIdx++) {
                  final m = matches[mIdx] as Map<String, dynamic>;
                  final compA = m['competitorA'] as Map<String, dynamic>?;
                  final compB = m['competitorB'] as Map<String, dynamic>?;
                  if (compA == null && compB == null) continue;
                  final nameA = (compA?['name'] ?? 'A definir').toString();
                  final nameB = (compB?['name'] ?? 'A definir').toString();
                  final q = searchQuery.trim().toLowerCase();
                  if (q.isNotEmpty &&
                      !divLabel.toLowerCase().contains(q) &&
                      !nameA.toLowerCase().contains(q) &&
                      !nameB.toLowerCase().contains(q)) {
                    continue;
                  }
                  allMatches.add({
                    'division': b,
                    'divisionLabel': divLabel,
                    'match': m,
                    'roundTitle': _formatRoundTitle(matches.length, rIdx),
                    'matchNumber': mIdx + 1,
                    'compA': compA,
                    'compB': compB,
                    'isClosed': compA != null && compB != null,
                  });
                }
              }
            }

            // Ordena para mostrar primeiro as lutas já casadas (com 2 atletas)
            allMatches.sort((a, b) {
              final aClosed = a['isClosed'] == true ? 0 : 1;
              final bClosed = b['isClosed'] == true ? 0 : 1;
              return aClosed.compareTo(bClosed);
            });

            return Dialog(
              backgroundColor: const Color(0xFF11131A),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720, maxHeight: 620),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.sports_kabaddi_rounded, color: Color(0xFFFBBF24), size: 24),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'PUXAR LUTA OFICIAL DAS CHAVES DO EVENTO',
                                  style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900),
                                ),
                                Text(
                                  'Clique em uma luta para carregar nomes, fotos, faixa e tempo oficial automaticamente no telão',
                                  style: TextStyle(color: Colors.white54, fontSize: 11.5),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            icon: const Icon(Icons.close, color: Colors.white54),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        autofocus: true,
                        style: const TextStyle(color: Colors.white, fontSize: 13),
                        onChanged: (v) => setModalState(() => searchQuery = v),
                        decoration: InputDecoration(
                          hintText: 'Pesquisar por nome do atleta, faixa, peso ou categoria...',
                          hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
                          prefixIcon: const Icon(Icons.search, color: Color(0xFFFBBF24)),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.05),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: _isLoadingBrackets
                            ? const Center(child: CircularProgressIndicator())
                            : allMatches.isEmpty
                                ? const Center(
                                    child: Text(
                                      'Nenhuma luta encontrada com esse filtro.',
                                      style: TextStyle(color: Colors.white54),
                                    ),
                                  )
                                : ListView.separated(
                                    itemCount: allMatches.length,
                                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                                    itemBuilder: (ctx, idx) {
                                      final item = allMatches[idx];
                                      final compA = item['compA'] as Map<String, dynamic>?;
                                      final compB = item['compB'] as Map<String, dynamic>?;
                                      final nameA = (compA?['name'] ?? '— Aguardando —').toString();
                                      final nameB = (compB?['name'] ?? '— Aguardando —').toString();
                                      final divLabel = item['divisionLabel'].toString();
                                      final roundTitle = item['roundTitle'].toString();
                                      final isClosed = item['isClosed'] == true;

                                      // Próxima luta sugerida
                                      String? nextSuggested;
                                      if (idx + 1 < allMatches.length) {
                                        final nextItem = allMatches[idx + 1];
                                        final nA = (nextItem['compA']?['name'] ?? '').toString();
                                        final nB = (nextItem['compB']?['name'] ?? '').toString();
                                        if (nA.isNotEmpty && nB.isNotEmpty) {
                                          nextSuggested = '$nA vs $nB (${nextItem['divisionLabel']})';
                                        }
                                      }

                                      return Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: isClosed
                                              ? const Color(0xFF10B981).withValues(alpha: 0.07)
                                              : Colors.white.withValues(alpha: 0.03),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: isClosed
                                                ? const Color(0xFF10B981).withValues(alpha: 0.35)
                                                : Colors.white.withValues(alpha: 0.08),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color: isClosed
                                                              ? const Color(0xFF10B981).withValues(alpha: 0.2)
                                                              : Colors.orange.withValues(alpha: 0.2),
                                                          borderRadius: BorderRadius.circular(5),
                                                        ),
                                                        child: Text(
                                                          isClosed ? '⚔️ LUTA CASADA • $roundTitle' : roundTitle,
                                                          style: TextStyle(
                                                            color: isClosed ? const Color(0xFF34D399) : Colors.orangeAccent,
                                                            fontSize: 9.5,
                                                            fontWeight: FontWeight.bold,
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Expanded(
                                                        child: Text(
                                                          divLabel,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: const TextStyle(
                                                            color: Colors.white70,
                                                            fontSize: 11,
                                                            fontWeight: FontWeight.w600,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    '$nameA   ⚡ VS ⚡   $nameB',
                                                    style: const TextStyle(
                                                      color: Colors.white,
                                                      fontSize: 14,
                                                      fontWeight: FontWeight.w800,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            OutlinedButton.icon(
                                              onPressed: () {
                                                setState(() {
                                                  _nextFightLabel = '$nameA vs $nameB ($divLabel)';
                                                });
                                                _pushLiveState();
                                                Navigator.of(ctx).pop();
                                              },
                                              icon: const Icon(Icons.queue_play_next_rounded, size: 15, color: Color(0xFF38BDF8)),
                                              label: const Text(
                                                'Pôr na Fila',
                                                style: TextStyle(color: Color(0xFF38BDF8), fontSize: 11, fontWeight: FontWeight.bold),
                                              ),
                                              style: OutlinedButton.styleFrom(
                                                side: BorderSide(color: const Color(0xFF38BDF8).withValues(alpha: 0.4)),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            ElevatedButton.icon(
                                              onPressed: () {
                                                _applyBracketMatchToScoreboard(
                                                  division: item['division'] as Map<String, dynamic>,
                                                  match: item['match'] as Map<String, dynamic>,
                                                  roundTitle: roundTitle,
                                                  nextFightText: nextSuggested,
                                                );
                                                Navigator.of(ctx).pop();
                                              },
                                              icon: const Icon(Icons.tv_rounded, size: 15, color: Colors.black),
                                              label: const Text(
                                                'Carregar no Placar',
                                                style: TextStyle(color: Colors.black, fontSize: 11.5, fontWeight: FontWeight.w900),
                                              ),
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: const Color(0xFFFBBF24),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openEditFightDialog() async {
    final divCtrl = TextEditingController(text: _divisionLabel);
    final roundCtrl = TextEditingController(text: _roundLabel);
    final nextCtrl = TextEditingController(text: _nextFightLabel);
    final nameACtrl = TextEditingController(text: _nameA);
    final acadACtrl = TextEditingController(text: _academyA);
    final nameBCtrl = TextEditingController(text: _nameB);
    final acadBCtrl = TextEditingController(text: _academyB);
    String beltA = _beltA;
    String beltB = _beltB;

    const belts = ['Branca', 'Cinza', 'Amarela', 'Laranja', 'Verde', 'Azul', 'Roxa', 'Marrom', 'Preta'];

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF14161F),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Text(
                'Editar Atletas & Categoria no Telão',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
              ),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _dialogField('Categoria / Divisão', divCtrl),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _dialogField('Fase (ex: SEMIFINAL, FINAL)', roundCtrl)),
                          const SizedBox(width: 8),
                          Expanded(child: _dialogField('Próxima Luta (Rodapé TV)', nextCtrl)),
                        ],
                      ),
                      const Divider(color: Colors.white12, height: 24),
                      Row(
                        children: [
                          Expanded(child: _dialogField('Nome Atleta 1', nameACtrl)),
                          const SizedBox(width: 8),
                          Expanded(child: _dialogField('Academia Atleta 1', acadACtrl)),
                          const SizedBox(width: 8),
                          DropdownButton<String>(
                            value: belts.contains(beltA) ? beltA : 'Azul',
                            dropdownColor: const Color(0xFF1E2230),
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                            items: belts.map((b) => DropdownMenuItem(value: b, child: Text('Faixa $b'))).toList(),
                            onChanged: (v) => setModalState(() => beltA = v ?? 'Azul'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: _dialogField('Nome Atleta 2', nameBCtrl)),
                          const SizedBox(width: 8),
                          Expanded(child: _dialogField('Academia Atleta 2', acadBCtrl)),
                          const SizedBox(width: 8),
                          DropdownButton<String>(
                            value: belts.contains(beltB) ? beltB : 'Azul',
                            dropdownColor: const Color(0xFF1E2230),
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                            items: belts.map((b) => DropdownMenuItem(value: b, child: Text('Faixa $b'))).toList(),
                            onChanged: (v) => setModalState(() => beltB = v ?? 'Azul'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFBBF24)),
                  onPressed: () {
                    setState(() {
                      _divisionLabel = divCtrl.text.trim().isEmpty ? _divisionLabel : divCtrl.text.trim().toUpperCase();
                      _roundLabel = roundCtrl.text.trim().isEmpty ? 'LUTA OFICIAL' : roundCtrl.text.trim().toUpperCase();
                      _nextFightLabel = nextCtrl.text.trim();
                      _nameA = nameACtrl.text.trim().isEmpty ? 'ATLETA 1' : nameACtrl.text.trim().toUpperCase();
                      _academyA = acadACtrl.text.trim().isEmpty ? 'EQUIPE' : acadACtrl.text.trim().toUpperCase();
                      _beltA = beltA;
                      _nameB = nameBCtrl.text.trim().isEmpty ? 'ATLETA 2' : nameBCtrl.text.trim().toUpperCase();
                      _academyB = acadBCtrl.text.trim().isEmpty ? 'EQUIPE' : acadBCtrl.text.trim().toUpperCase();
                      _beltB = beltB;
                    });
                    _pushLiveState();
                    Navigator.of(ctx).pop();
                  },
                  child: const Text('Salvar no Telão', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _dialogField(String label, TextEditingController controller) {
    return TextField(
      controller: controller,
      style: const TextStyle(color: Colors.white, fontSize: 13),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white54, fontSize: 11.5),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
      ),
    );
  }

  Future<void> _openDeclareWinnerModal() async {
    final autoLeader = _computeLeadingSide() ?? 'A';
    String selectedSide = autoLeader;
    String selectedMethod = 'POR PONTOS ($_pointsA x $_pointsB)';
    final canAdvanceInBracket = widget.onAdvanceWinnerInBracket != null &&
        _activeDivisionKey != null &&
        _activeMatchId != null &&
        (_compAId != null || _compBId != null);
    bool advanceInBracket = canAdvanceInBracket;

    await showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final methods = [
              'POR PONTOS ($_pointsA x $_pointsB)',
              'FINALIZAÇÃO / SUBMISSÃO',
              'DECISÃO DO ÁRBITRO',
              'VANTAGENS ($_advA x $_advB)',
              'W.O. / DESCLASSIFICAÇÃO',
            ];
            return AlertDialog(
              backgroundColor: const Color(0xFF14161F),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: const Row(
                children: [
                  Icon(Icons.emoji_events_rounded, color: Color(0xFFFBBF24)),
                  SizedBox(width: 8),
                  Text('Declarar Vencedor na TV', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Quem venceu a luta?', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _winnerChoiceTile(
                          name: _nameA,
                          subtitle: '$_pointsA pts • $_advA vant • $_penA pun',
                          selected: selectedSide == 'A',
                          color: const Color(0xFF10B981),
                          onTap: () => setModalState(() => selectedSide = 'A'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _winnerChoiceTile(
                          name: _nameB,
                          subtitle: '$_pointsB pts • $_advB vant • $_penB pun',
                          selected: selectedSide == 'B',
                          color: const Color(0xFF3B82F6),
                          onTap: () => setModalState(() => selectedSide = 'B'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('Método da Vitória:', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: methods.map((m) {
                      final isSel = selectedMethod == m;
                      return ChoiceChip(
                        label: Text(m),
                        selected: isSel,
                        selectedColor: const Color(0xFFFBBF24),
                        backgroundColor: Colors.white.withValues(alpha: 0.06),
                        labelStyle: TextStyle(
                          color: isSel ? Colors.black : Colors.white70,
                          fontWeight: FontWeight.bold,
                          fontSize: 11.5,
                        ),
                        onSelected: (_) => setModalState(() => selectedMethod = m),
                      );
                    }).toList(),
                  ),
                  if (canAdvanceInBracket) ...[
                    const SizedBox(height: 14),
                    InkWell(
                      onTap: () => setModalState(() => advanceInBracket = !advanceInBracket),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          children: [
                            Checkbox(
                              value: advanceInBracket,
                              activeColor: const Color(0xFF10B981),
                              onChanged: (v) => setModalState(() => advanceInBracket = v ?? true),
                            ),
                            const Expanded(
                              child: Text(
                                'Já avançar este vencedor automaticamente na chave do evento',
                                style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFBBF24)),
                  onPressed: () async {
                    _pauseTimer();
                    setState(() {
                      _winnerSide = selectedSide;
                      _winMethod = selectedMethod;
                    });
                    _triggerEndBuzzer();
                    await _pushLiveState();
                    final winId = selectedSide == 'A' ? _compAId : _compBId;
                    if (advanceInBracket &&
                        widget.onAdvanceWinnerInBracket != null &&
                        _activeDivisionKey != null &&
                        _activeMatchId != null &&
                        winId != null) {
                      await widget.onAdvanceWinnerInBracket!(
                        _activeDivisionKey!,
                        _activeMatchId!,
                        winId,
                      );
                      await _loadPublicEventBrackets();
                    }
                    if (ctx.mounted) Navigator.of(ctx).pop();
                  },
                  icon: const Icon(Icons.emoji_events_rounded, color: Colors.black, size: 18),
                  label: const Text(
                    'Exibir Campeão na TV',
                    style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _winnerChoiceTile({
    required String name,
    required String subtitle,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? color : Colors.white12, width: selected ? 2 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13),
            ),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  String get _shortTvUrl {
    final scheme = Uri.base.scheme;
    final base = (scheme == 'http' || scheme == 'https')
        ? Uri.base.origin
        : 'https://openitapipoca.com.br';
    return '$base/tatame$_matId';
  }

  Future<void> _copyPublicLink() async {
    final url = _shortTvUrl;
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Link curto da TV copiado: $url (abra na Smart TV!)'),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ── Build Principal ────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return KeyboardListener(
      focusNode: _keyboardFocusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: const Color(0xFF07080C),
        body: SafeArea(
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildTopHeaderBar(),
                  Expanded(
                    child: _useHorizontalIbjjfLayout
                        ? _buildIbjjfHorizontalBoard()
                        : _buildArenaSideBySideBoard(),
                  ),
                  _buildCenterClockAndControlsBar(),
                  if (_nextFightLabel.trim().isNotEmpty) _buildNextFightTickerBar(),
                ],
              ),
              if (_winnerSide != null) _buildWinnerCelebrationOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeaderBar() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1017),
        border: Border(bottom: BorderSide(color: Colors.white.withValues(alpha: 0.1))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                if (widget.onCloseController != null && !_isTvDisplayOnlyMode) ...[
                  IconButton(
                    onPressed: widget.onCloseController,
                    tooltip: 'Voltar para as Chaves do Evento',
                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 4),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFD97706)]),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'TATAME $_matId',
                    style: const TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$_eventTitle  •  $_roundLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFFBBF24),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                      Text(
                        _divisionLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (_isTvDisplayOnlyMode)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.45)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 8, color: Color(0xFF10B981)),
                  SizedBox(width: 6),
                  Text(
                    'PLACAR AO VIVO',
                    style: TextStyle(
                      color: Color(0xFF34D399),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
            )
          else
            Flexible(
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // Seletor rápido de Tatame (1, 2, 3)
                  for (final m in const ['1', '2', '3'])
                    InkWell(
                      onTap: () {
                        setState(() {
                          _matId = m;
                          _lastSyncedTimestamp = 0;
                        });
                        _fetchRemoteStateNow(forceApply: true);
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _matId == m
                              ? const Color(0xFFFBBF24).withValues(alpha: 0.2)
                              : Colors.white.withValues(alpha: 0.04),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _matId == m ? const Color(0xFFFBBF24) : Colors.white12,
                          ),
                        ),
                        child: Text(
                          'Tatame $m',
                          style: TextStyle(
                            color: _matId == m ? const Color(0xFFFBBF24) : Colors.white54,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ElevatedButton.icon(
                    onPressed: _openMatchSelectorModal,
                    icon: const Icon(Icons.account_tree_rounded, size: 15, color: Colors.black),
                    label: Text(
                      _brackets.isEmpty ? 'Puxar Luta' : 'Puxar Luta (${_brackets.length} chaves)',
                      style: const TextStyle(color: Colors.black, fontSize: 11.5, fontWeight: FontWeight.w900),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFBBF24),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      minimumSize: Size.zero,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _openEditFightDialog,
                    icon: const Icon(Icons.edit_rounded, size: 14, color: Colors.white70),
                    label: const Text(
                      'Editar Nomes',
                      style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.white24),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      minimumSize: Size.zero,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() => _useHorizontalIbjjfLayout = !_useHorizontalIbjjfLayout);
                      _pushLiveState();
                    },
                    icon: const Icon(Icons.view_carousel_rounded, size: 14, color: Color(0xFF38BDF8)),
                    label: Text(
                      _useHorizontalIbjjfLayout ? 'Layout: IBJJF' : 'Layout: Arena',
                      style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: const Color(0xFF38BDF8).withValues(alpha: 0.4)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      minimumSize: Size.zero,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _copyPublicLink,
                    icon: const Icon(Icons.tv_rounded, size: 15, color: Color(0xFF10B981)),
                    label: Text(
                      'TV: /tatame$_matId',
                      style: const TextStyle(color: Color(0xFF10B981), fontSize: 11, fontWeight: FontWeight.w900),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: const Color(0xFF10B981).withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      minimumSize: Size.zero,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ── Layout 1: Barras Horizontais Estilo IBJJF Oficial ─────────────────
  Widget _buildIbjjfHorizontalBoard() {
    final leader = _computeLeadingSide();
    return Column(
      children: [
        Expanded(
          child: _buildHorizontalFighterRow(
            side: 'A',
            name: _nameA,
            academy: _academyA,
            belt: _beltA,
            photoUrl: _photoA,
            points: _pointsA,
            adv: _advA,
            pen: _penA,
            isLeading: leader == 'A',
            rowBgColor: const Color(0xFF0D1F17), // Verde/Amarelo Brasil / Oficial
            accentColor: const Color(0xFF10B981),
            stripeLabel: 'FAIXA VERDE / AMARELA',
          ),
        ),
        Container(height: 3, color: Colors.black),
        Expanded(
          child: _buildHorizontalFighterRow(
            side: 'B',
            name: _nameB,
            academy: _academyB,
            belt: _beltB,
            photoUrl: _photoB,
            points: _pointsB,
            adv: _advB,
            pen: _penB,
            isLeading: leader == 'B',
            rowBgColor: const Color(0xFF0E1B33), // Azul Royal Oficial
            accentColor: const Color(0xFF3B82F6),
            stripeLabel: 'KIMONO AZUL / OFICIAL',
          ),
        ),
      ],
    );
  }

  Widget _buildHorizontalFighterRow({
    required String side,
    required String name,
    required String academy,
    required String belt,
    required String? photoUrl,
    required int points,
    required int adv,
    required int pen,
    required bool isLeading,
    required Color rowBgColor,
    required Color accentColor,
    required String stripeLabel,
  }) {
    final beltColor = _getBeltColor(belt);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            rowBgColor,
            const Color(0xFF0B0D13),
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        border: Border(
          left: BorderSide(color: accentColor, width: 10),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 760;
          final scoreFontSize = isCompact ? 64.0 : (constraints.maxHeight * 0.56).clamp(68.0, 148.0);
          final subScoreFontSize = isCompact ? 38.0 : (constraints.maxHeight * 0.34).clamp(40.0, 86.0);

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            child: Row(
              children: [
                // Avatar + Identificação do Atleta + Botões Rápidos de Pontuação
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _buildFighterAvatar(name, photoUrl, accentColor, size: isCompact ? 54 : 76),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                      decoration: BoxDecoration(
                                        color: beltColor.withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: beltColor, width: 1.4),
                                      ),
                                      child: Text(
                                        'FAIXA ${belt.toUpperCase()}',
                                        style: TextStyle(
                                          color: beltColor,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      stripeLabel,
                                      style: TextStyle(
                                        color: accentColor.withValues(alpha: 0.9),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                    if (isLeading)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFBBF24).withValues(alpha: 0.2),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: const Text(
                                          '★ VENCENDO',
                                          style: TextStyle(
                                            color: Color(0xFFFBBF24),
                                            fontSize: 10,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    if (pen >= 3)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.redAccent.withValues(alpha: 0.25),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          pen >= 4 ? '⚠️ 4ª PUNIÇÃO (DQ)' : '⚠️ 3ª PUNIÇÃO',
                                          style: const TextStyle(
                                            color: Colors.redAccent,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: isCompact ? 22 : 34,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                Text(
                                  academy,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: isCompact ? 13 : 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (!_isTvDisplayOnlyMode) ...[
                        const SizedBox(height: 10),
                        _buildQuickScoringControls(side, accentColor),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // Colunas de VANTAGEM, PUNIÇÃO e PONTOS GIGANTES
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildScoreBox(
                      label: 'VANTAGEM',
                      value: adv,
                      fontSize: subScoreFontSize,
                      bgColor: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                      borderColor: const Color(0xFFFBBF24),
                      textColor: const Color(0xFFFBBF24),
                      width: isCompact ? 80 : 124,
                      onTapPlus: () => _addAdvantage(side, 1),
                      onTapMinus: () => _addAdvantage(side, -1),
                    ),
                    const SizedBox(width: 8),
                    _buildScoreBox(
                      label: 'PUNIÇÃO',
                      value: pen,
                      fontSize: subScoreFontSize,
                      bgColor: const Color(0xFFEF4444).withValues(alpha: 0.16),
                      borderColor: const Color(0xFFEF4444),
                      textColor: const Color(0xFFF87171),
                      width: isCompact ? 80 : 124,
                      onTapPlus: () => _addPenalty(side, 1),
                      onTapMinus: () => _addPenalty(side, -1),
                    ),
                    const SizedBox(width: 10),
                    _buildScoreBox(
                      label: 'PONTOS',
                      value: points,
                      fontSize: scoreFontSize,
                      bgColor: accentColor.withValues(alpha: 0.22),
                      borderColor: accentColor,
                      textColor: Colors.white,
                      width: isCompact ? 115 : 185,
                      isMainScore: true,
                      onTapPlus: () => _addPoints(side, 2, moveLabel: '+2 Pontos'),
                      onTapMinus: () => _addPoints(side, -1, moveLabel: '-1 Ponto'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ── Layout 2: Lado a Lado Arena ───────────────────────────────────────
  Widget _buildArenaSideBySideBoard() {
    final leader = _computeLeadingSide();
    return Row(
      children: [
        Expanded(
          child: _buildArenaCornerCard(
            side: 'A',
            name: _nameA,
            academy: _academyA,
            belt: _beltA,
            photoUrl: _photoA,
            points: _pointsA,
            adv: _advA,
            pen: _penA,
            isLeading: leader == 'A',
            accentColor: const Color(0xFF10B981),
          ),
        ),
        Container(width: 3, color: Colors.white10),
        Expanded(
          child: _buildArenaCornerCard(
            side: 'B',
            name: _nameB,
            academy: _academyB,
            belt: _beltB,
            photoUrl: _photoB,
            points: _pointsB,
            adv: _advB,
            pen: _penB,
            isLeading: leader == 'B',
            accentColor: const Color(0xFF3B82F6),
          ),
        ),
      ],
    );
  }

  Widget _buildArenaCornerCard({
    required String side,
    required String name,
    required String academy,
    required String belt,
    required String? photoUrl,
    required int points,
    required int adv,
    required int pen,
    required bool isLeading,
    required Color accentColor,
  }) {
    final beltColor = _getBeltColor(belt);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accentColor.withValues(alpha: 0.14),
            const Color(0xFF090A0F),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildFighterAvatar(name, photoUrl, accentColor, size: 64),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: beltColor.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: beltColor),
                      ),
                      child: Text(
                        'FAIXA ${belt.toUpperCase()}',
                        style: TextStyle(color: beltColor, fontSize: 10, fontWeight: FontWeight.w900),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900),
                    ),
                    Text(
                      academy,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildScoreBox(
                label: 'PONTOS',
                value: points,
                fontSize: 96,
                bgColor: accentColor.withValues(alpha: 0.22),
                borderColor: accentColor,
                textColor: Colors.white,
                width: 170,
                isMainScore: true,
                onTapPlus: () => _addPoints(side, 2, moveLabel: '+2 Pontos'),
                onTapMinus: () => _addPoints(side, -1, moveLabel: '-1 Ponto'),
              ),
              const SizedBox(width: 12),
              Column(
                children: [
                  _buildScoreBox(
                    label: 'VANTAGEM',
                    value: adv,
                    fontSize: 38,
                    bgColor: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                    borderColor: const Color(0xFFFBBF24),
                    textColor: const Color(0xFFFBBF24),
                    width: 110,
                    onTapPlus: () => _addAdvantage(side, 1),
                    onTapMinus: () => _addAdvantage(side, -1),
                  ),
                  const SizedBox(height: 8),
                  _buildScoreBox(
                    label: 'PUNIÇÃO',
                    value: pen,
                    fontSize: 38,
                    bgColor: const Color(0xFFEF4444).withValues(alpha: 0.16),
                    borderColor: const Color(0xFFEF4444),
                    textColor: const Color(0xFFF87171),
                    width: 110,
                    onTapPlus: () => _addPenalty(side, 1),
                    onTapMinus: () => _addPenalty(side, -1),
                  ),
                ],
              ),
            ],
          ),
          if (!_isTvDisplayOnlyMode) _buildQuickScoringControls(side, accentColor),
        ],
      ),
    );
  }

  Widget _buildFighterAvatar(String name, String? photoUrl, Color accentColor, {double size = 68}) {
    final trimmed = name.trim();
    final initials = trimmed.isNotEmpty
        ? trimmed.split(RegExp(r'\s+')).take(2).map((w) => w.isNotEmpty ? w[0] : '').join().toUpperCase()
        : 'JJ';

    final fallbackInitials = Center(
      child: Text(
        initials,
        style: TextStyle(color: Colors.white, fontSize: size * 0.36, fontWeight: FontWeight.w900),
      ),
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: photoUrl != null && photoUrl.trim().isNotEmpty
          ? Image.network(
              photoUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => fallbackInitials,
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return fallbackInitials;
              },
            )
          : fallbackInitials,
    );
  }

  Widget _buildScoreBox({
    required String label,
    required int value,
    required double fontSize,
    required Color bgColor,
    required Color borderColor,
    required Color textColor,
    required double width,
    required VoidCallback onTapPlus,
    required VoidCallback onTapMinus,
    bool isMainScore = false,
  }) {
    return GestureDetector(
      onTap: _isTvDisplayOnlyMode ? null : onTapPlus,
      onSecondaryTap: _isTvDisplayOnlyMode ? null : onTapMinus,
      onLongPress: _isTvDisplayOnlyMode ? null : onTapMinus,
      child: Container(
        width: width,
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor, width: isMainScore ? 2.2 : 1.4),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                color: textColor.withValues(alpha: 0.9),
                fontSize: isMainScore ? 12 : 10,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.1,
              ),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$value',
                style: TextStyle(
                  color: textColor,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w900,
                  height: 1.05,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickScoringControls(String side, Color accentColor) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        _scoreButton(
          label: '+2 Queda / Rasp.',
          color: accentColor,
          onTap: () => _addPoints(side, 2, moveLabel: 'Queda/Raspagem'),
        ),
        _scoreButton(
          label: '+3 Passagem',
          color: accentColor,
          onTap: () => _addPoints(side, 3, moveLabel: 'Passagem de Guarda'),
        ),
        _scoreButton(
          label: '+4 Montada / Costas',
          color: accentColor,
          onTap: () => _addPoints(side, 4, moveLabel: 'Montada/Costas'),
        ),
        _scoreButton(
          label: '+Vant',
          color: const Color(0xFFFBBF24),
          onTap: () => _addAdvantage(side, 1),
        ),
        _scoreButton(
          label: '+Pun',
          color: const Color(0xFFEF4444),
          onTap: () => _addPenalty(side, 1),
        ),
        _scoreButton(
          label: '-1 Pt',
          color: Colors.white54,
          isOutlined: true,
          onTap: () => _addPoints(side, -1, moveLabel: 'Correção'),
        ),
        _scoreButton(
          label: '-Vant',
          color: Colors.white54,
          isOutlined: true,
          onTap: () => _addAdvantage(side, -1),
        ),
        _scoreButton(
          label: '-Pun',
          color: Colors.white54,
          isOutlined: true,
          onTap: () => _addPenalty(side, -1),
        ),
      ],
    );
  }

  Widget _scoreButton({
    required String label,
    required Color color,
    required VoidCallback onTap,
    bool isOutlined = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isOutlined ? Colors.white.withValues(alpha: 0.04) : color.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isOutlined ? Colors.white24 : color.withValues(alpha: 0.7)),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isOutlined ? Colors.white70 : Colors.white,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  // ── Barra Central / Inferior do Cronômetro Gigante e Controles da Mesa ──
  Widget _buildCenterClockAndControlsBar() {
    final isWarning = _remainingSeconds <= 30 && _remainingSeconds > 10;
    final isCritical = _remainingSeconds <= 10;

    final clockColor = _timeExpiredAlert || isCritical
        ? const Color(0xFFEF4444)
        : isWarning
            ? const Color(0xFFF59E0B)
            : (_isRunning ? const Color(0xFF10B981) : Colors.white);

    if (_isTvDisplayOnlyMode) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF0E1017),
          border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.12))),
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          decoration: BoxDecoration(
            color: clockColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: clockColor, width: 2.2),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _formatClock(_remainingSeconds),
                style: TextStyle(
                  color: clockColor,
                  fontSize: 64,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  height: 1.0,
                ),
              ),
              if (_timeExpiredAlert) ...[
                const SizedBox(width: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    '🔔 FIM DE TEMPO!',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1017),
        border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.12))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Relógio Gigante + Play/Pause
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: _toggleTimer,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
                  decoration: BoxDecoration(
                    color: clockColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: clockColor, width: 2.2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isRunning ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                        color: clockColor,
                        size: 38,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _formatClock(_remainingSeconds),
                        style: TextStyle(
                          color: clockColor,
                          fontSize: 54,
                          fontWeight: FontWeight.w900,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          height: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_timeExpiredAlert) ...[
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    '🔔 FIM DE TEMPO!',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 15),
                  ),
                ),
              ],
            ],
          ),

          // Tempos Rápidos por Faixa (Presets)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final preset in const [
                    ('3m Kids', 180),
                    ('4m Inf.', 240),
                    ('5m Branca/Master', 300),
                    ('6m Azul', 360),
                    ('7m Roxa', 420),
                    ('8m Marrom', 480),
                    ('10m Preta', 600),
                  ])
                    InkWell(
                      onTap: () => _resetTimer(newDurationSeconds: preset.$2),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        decoration: BoxDecoration(
                          color: _initialDurationSeconds == preset.$2
                              ? const Color(0xFFFBBF24).withValues(alpha: 0.22)
                              : Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _initialDurationSeconds == preset.$2
                                ? const Color(0xFFFBBF24)
                                : Colors.white12,
                          ),
                        ),
                        child: Text(
                          preset.$1,
                          style: TextStyle(
                            color: _initialDurationSeconds == preset.$2
                                ? const Color(0xFFFBBF24)
                                : Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  _smallIconBtn('+10s', () => _adjustSeconds(10)),
                  _smallIconBtn('-10s', () => _adjustSeconds(-10)),
                ],
              ),
            ),
          ),

          // Ações de Mesa: Desfazer, Zerar Luta, Gongo e Declarar Campeão
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.end,
            children: [
              if (_history.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: _undoLastScore,
                  icon: const Icon(Icons.undo_rounded, size: 15, color: Colors.orangeAccent),
                  label: const Text(
                    'Desfazer',
                    style: TextStyle(color: Colors.orangeAccent, fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.orangeAccent),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () => _resetTimer(resetScores: true),
                icon: const Icon(Icons.restart_alt_rounded, size: 16, color: Colors.white70),
                label: const Text(
                  'Nova Luta (Zerar)',
                  style: TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.white24)),
              ),
              ElevatedButton.icon(
                onPressed: _openDeclareWinnerModal,
                icon: const Icon(Icons.emoji_events_rounded, size: 16, color: Colors.black),
                label: const Text(
                  'Declarar Vencedor',
                  style: TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.w900),
                ),
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFBBF24)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _smallIconBtn(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.white12),
        ),
        child: Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _buildNextFightTickerBar() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      color: const Color(0xFF141824),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF38BDF8).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text(
              '🔥 PRÓXIMA LUTA (AQUECIMENTO)',
              style: TextStyle(color: Color(0xFF38BDF8), fontSize: 10, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _nextFightLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
          if (!_isTvDisplayOnlyMode)
            InkWell(
              onTap: () {
                setState(() => _nextFightLabel = '');
                _pushLiveState();
              },
              child: const Icon(Icons.close, size: 15, color: Colors.white38),
            ),
        ],
      ),
    );
  }

  // ── Overlay de Celebração do Vencedor na TV ───────────────────────────
  Widget _buildWinnerCelebrationOverlay() {
    final isA = _winnerSide == 'A';
    final winnerName = isA ? _nameA : _nameB;
    final winnerAcademy = isA ? _academyA : _academyB;
    final winnerBelt = isA ? _beltA : _beltB;
    final winnerPhoto = isA ? _photoA : _photoB;
    final accent = isA ? const Color(0xFF10B981) : const Color(0xFF3B82F6);

    return Positioned.fill(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _winnerSide = null;
            _winMethod = null;
          });
          _pushLiveState();
        },
        child: Container(
          color: Colors.black.withValues(alpha: 0.88),
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 680),
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFF59E0B).withValues(alpha: 0.22),
                    const Color(0xFF11131A),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFFBBF24), width: 2.5),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.emoji_events_rounded, color: Color(0xFFFBBF24), size: 64),
                  const SizedBox(height: 8),
                  const Text(
                    '🏆 VENCEDOR OFICIAL DA LUTA 🏆',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFFFBBF24),
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$_divisionLabel • $_roundLabel',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 18),
                  _buildFighterAvatar(winnerName, winnerPhoto, accent, size: 104),
                  const SizedBox(height: 14),
                  Text(
                    winnerName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 38,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$winnerAcademy  •  FAIXA ${winnerBelt.toUpperCase()}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFFBBF24),
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'VITÓRIA: ${_winMethod ?? 'OFICIAL'}',
                      style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800),
                    ),
                  ),
                  if (!_isTvDisplayOnlyMode) ...[
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 12,
                      children: [
                        OutlinedButton(
                          onPressed: () {
                            setState(() {
                              _winnerSide = null;
                              _winMethod = null;
                            });
                            _pushLiveState();
                          },
                          child: const Text('Fechar Anúncio na TV', style: TextStyle(color: Colors.white70)),
                        ),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFBBF24)),
                          onPressed: () {
                            setState(() {
                              _winnerSide = null;
                              _winMethod = null;
                            });
                            _pushLiveState();
                            _openMatchSelectorModal();
                          },
                          icon: const Icon(Icons.skip_next_rounded, color: Colors.black),
                          label: const Text(
                            'Próxima Luta da Chave',
                            style: TextStyle(color: Colors.black, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

