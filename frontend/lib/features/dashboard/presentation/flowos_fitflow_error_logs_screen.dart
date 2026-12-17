import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/network/convex_client.dart';
import '../../alinhamento/data/error_logs_unread.dart';
import '../../../core/theme/flow_background.dart';

const Color _bgCard = Color(0xFF101218);
const Color _bgSurface = Color(0xFF161922);
const Color _errorAccent = Color(0xFFEF4444);
const Color _amberAccent = Color(0xFFF59E0B);
const Color _greenAccent = Color(0xFF10B981);
const Color _cyanAccent = Color(0xFF00E5FF);
const Color _purpleAccent = Color(0xFFA855F7);

class FlowOSFitflowErrorLogsScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;
  final bool embeddedInTriforce;

  /// Quando informado, a tela mostra só essas origens (ex.: ImobGrowth app + site).
  final List<String>? scopedSourceApps;
  final String? scopeTitle;
  final String? scopeSubtitle;

  const FlowOSFitflowErrorLogsScreen({
    super.key,
    required this.productId,
    this.productData,
    this.embeddedInTriforce = false,
    this.scopedSourceApps,
    this.scopeTitle,
    this.scopeSubtitle,
  });

  @override
  ConsumerState<FlowOSFitflowErrorLogsScreen> createState() =>
      _FlowOSFitflowErrorLogsScreenState();
}

class _FlowOSFitflowErrorLogsScreenState
    extends ConsumerState<FlowOSFitflowErrorLogsScreen> {
  final _searchController = TextEditingController();
  Timer? _liveTimer;

  List<Map<String, dynamic>> _logs = [];
  List<Map<String, dynamic>> _organizations = [];
  Map<String, dynamic>? _selectedLogDetail;
  String? _selectedLogId;

  bool _isLoading = true;
  bool _isLoadingDetail = false;
  bool _isResolving = false;
  bool _isLive = true;
  String? _errorMessage;

  String _status = 'open';
  String? _organizationId;
  String _sourceApp = 'all';
  String? _errorType;
  bool _sortByCount = false;

  static const _sourceApps = [
    ('all', 'Todos os apps', _cyanAccent, Icons.apps_rounded),
    ('tracker', 'Sentinela GPS', Color(0xFF00E5FF), Icons.gps_fixed_rounded),
    ('fitflow', 'FitFlow', Color(0xFF10B981), Icons.fitness_center_rounded),
    ('barber', 'Agenda OS', Color(0xFF8B5CF6), Icons.calendar_month_rounded),
    ('grillflow', 'GrillFlow', Color(0xFFFF6B00), Icons.restaurant_rounded),
    ('flowos', 'FGA Admin', Color(0xFF3B82F6), Icons.admin_panel_settings_rounded),
    ('alinhamento', 'Triforce', Color(0xFFA855F7), Icons.auto_awesome_rounded),
    ('imobgrowth', 'ImobGrowth App', Color(0xFF0EA5E9), Icons.apartment_rounded),
    ('imobgrowth_site', 'ImobGrowth Site', Color(0xFF14B8A6), Icons.language_rounded),
  ];

  /// Chips visíveis: todos, ou só o escopo (com "Todos" = o escopo inteiro).
  List<(String, String, Color, IconData)> get _visibleSourceApps {
    final scope = widget.scopedSourceApps;
    if (scope == null) {
      return _sourceApps
          .where((e) => !e.$1.startsWith('imobgrowth'))
          .toList();
    }
    return [
      (
        'all',
        scope.length > 1 ? 'App + Site' : 'Todos',
        _cyanAccent,
        Icons.apps_rounded,
      ),
      ..._sourceApps.where((e) => scope.contains(e.$1)),
    ];
  }

  static const _errorTypes = [
    (null, 'Todos tipos'),
    ('native', 'NATIVE'),
    ('flutter', 'FLUTTER'),
    ('api', 'API'),
    ('js', 'JS'),
  ];

  Color get _themeColor =>
      widget.productData?['color'] as Color? ?? _cyanAccent;

  @override
  void initState() {
    super.initState();
    if (widget.productId == 'alinhamento') {
      _sourceApp = 'alinhamento';
    }
    _load();
    _startLiveTimer();
  }

  @override
  void dispose() {
    _liveTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _startLiveTimer() {
    _liveTimer?.cancel();
    if (!_isLive) return;
    _liveTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && !_isLoading) {
        _load(silent: true);
      }
    });
  }

  void _toggleLive() {
    setState(() => _isLive = !_isLive);
    _startLiveTimer();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }
    try {
      final convex = ref.read(convexClientProvider);
      final results = await Future.wait([
        convex.query('app_errors:list', {
          'status': _status,
          'search': _searchController.text.trim(),
          'sourceApp': _sourceApp,
          if (_sourceApp == 'all' && widget.scopedSourceApps != null)
            'sourceApps': widget.scopedSourceApps,
          if (_errorType != null) 'errorType': _errorType,
          'sort': _sortByCount ? 'count' : 'recent',
          if (_organizationId != null) 'organizationId': _organizationId,
        }),
        convex.query('organizations:list', {}),
      ]);
      if (!mounted) return;
      // Tela aberta = logs vistos: apaga o bullet do menu.
      ref.read(errorLogsUnreadProvider.notifier).marcarComoLidos();
      final logs = (results[0] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final orgs = (results[1] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      setState(() {
        _logs = logs;
        _organizations = orgs;
        _isLoading = false;
        if (_selectedLogId != null &&
            !_logs.any((l) => l['_id']?.toString() == _selectedLogId)) {
          _selectedLogId = null;
          _selectedLogDetail = null;
        }
        if (_selectedLogId == null && _logs.isNotEmpty) {
          final firstId = _logs.first['_id']?.toString();
          if (firstId != null) {
            _selectedLogId = firstId;
            _fetchDetail(firstId);
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      if (!silent) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _fetchDetail(String id) async {
    setState(() {
      _selectedLogId = id;
      _isLoadingDetail = true;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final res = await convex.query('app_errors:get', {'id': id});
      if (!mounted || _selectedLogId != id) return;
      setState(() {
        _selectedLogDetail =
            res is Map ? Map<String, dynamic>.from(res) : null;
        _isLoadingDetail = false;
      });
    } catch (_) {
      if (!mounted || _selectedLogId != id) return;
      setState(() => _isLoadingDetail = false);
    }
  }

  Future<void> _resolveLog(String id) async {
    setState(() => _isResolving = true);
    try {
      final convex = ref.read(convexClientProvider);
      final res = await convex.mutation('app_errors:resolve', {'id': id});
      if (!mounted) return;
      if (res is Map) {
        _selectedLogDetail = Map<String, dynamic>.from(res);
      }
      setState(() => _isResolving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Incidente marcado como resolvido.'),
          backgroundColor: _greenAccent,
        ),
      );
      await _load(silent: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isResolving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Falha ao resolver: $e'),
          backgroundColor: _errorAccent,
        ),
      );
    }
  }

  Future<void> _ignoreLog(String id) async {
    setState(() => _isResolving = true);
    try {
      final convex = ref.read(convexClientProvider);
      final res = await convex.mutation(
        'app_errors:setStatus',
        {'id': id, 'status': 'ignored'},
      );
      if (!mounted) return;
      if (res is Map) _selectedLogDetail = Map<String, dynamic>.from(res);
      setState(() => _isResolving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Incidente ignorado.'),
          backgroundColor: _bgSurface,
        ),
      );
      await _load(silent: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isResolving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Falha ao ignorar: $e'),
          backgroundColor: _errorAccent,
        ),
      );
    }
  }

  /// Resolve todos os abertos do mesmo app + tipo + mensagem do erro selecionado.
  Future<void> _resolveSimilar(Map<String, dynamic> log) async {
    final message = log['message']?.toString() ?? '';
    final app = _sourceLabel(log['sourceApp']);
    final type = (log['errorType'] ?? '').toString();
    if (message.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _bgCard,
        title: Text(
          'Resolver todos iguais?',
          style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Todos os incidentes ABERTOS de $app, tipo ${type.toUpperCase()}, com a mesma mensagem serão marcados como resolvidos.',
          style: GoogleFonts.inter(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Resolver todos'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      final convex = ref.read(convexClientProvider);
      final res = await convex.mutation('app_errors:resolveMany', {
        'sourceApp': log['sourceApp'],
        'errorType': type,
        'messageContains': message.length > 120 ? message.substring(0, 120) : message,
        'status': 'resolved',
      });
      if (!mounted) return;
      final n = res is Map ? res['updated'] : null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$n incidente(s) resolvido(s).'),
          backgroundColor: _greenAccent,
        ),
      );
      _selectedLogId = null;
      _selectedLogDetail = null;
      await _load(silent: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Falha ao resolver em lote: $e'),
          backgroundColor: _errorAccent,
        ),
      );
    }
  }

  Future<void> _copyText(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copiado para a área de transferência.'),
        backgroundColor: _bgSurface,
      ),
    );
  }

  Future<void> _copyAiPrompt(Map<String, dynamic> log) async {
    final prompt = StringBuffer()
      ..writeln('Preciso corrigir um erro em produção no FlowOS (monorepo Flutter + Node.js).')
      ..writeln('Encontre a causa raiz no código, explique em poucas linhas e aplique a correção mínima.')
      ..writeln()
      ..writeln('App: ${_sourceLabel(log['sourceApp'])} (${log['appName'] ?? '-'} ${log['appVersion'] ?? ''})')
      ..writeln('Tipo: ${log['errorType'] ?? '-'} | Ocorrências: ${log['occurrenceCount'] ?? 1}')
      ..writeln('Rota/tela: ${log['currentRoute'] ?? '-'}')
      ..writeln('Dispositivo: ${log['platform'] ?? '-'} ${log['osVersion'] ?? ''} ${log['deviceModel'] ?? ''}')
      ..writeln()
      ..writeln('Erro:')
      ..writeln(log['message'])
      ..writeln()
      ..writeln('Stack trace:')
      ..writeln(log['stack'] ?? '(sem stack trace)');
    await _copyText(prompt.toString(), 'Prompt para IA');
  }

  Future<void> _copyFullDump(Map<String, dynamic> log) async {
    final dump = StringBuffer()
      ..writeln('FlowOS Error #${log['_id']}')
      ..writeln('app: ${_sourceLabel(log['sourceApp'])} (${log['appName']} ${log['appVersion']})')
      ..writeln('type: ${log['errorType']} | status: ${log['status']} | count: ${log['occurrenceCount']}')
      ..writeln('when: ${log['lastSeenAt']}')
      ..writeln('user: ${log['userEmail'] ?? 'anônimo'} (${log['userRole'] ?? '-'})')
      ..writeln('org: ${log['organizationName'] ?? log['organizationSlug'] ?? '-'}')
      ..writeln('route: ${log['currentRoute'] ?? '-'}')
      ..writeln('device: ${log['platform']} ${log['osVersion'] ?? ''} ${log['deviceModel'] ?? ''} ${log['screenSize'] ?? ''}')
      ..writeln('--- message ---')
      ..writeln(log['message'])
      ..writeln('--- stack ---')
      ..writeln(log['stack'] ?? '(sem stack trace)')
      ..writeln('--- breadcrumbs ---')
      ..writeln(log['breadcrumbs'] ?? '[]');
    await _copyText(dump.toString(), 'Dump completo');
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 1020;

    // Embutida no Triforce: usa o fundo do AlnScaffold (igual às outras páginas).
    Widget wrapBackground(Widget child) =>
        widget.embeddedInTriforce ? child : FlowBackground(child: child);

    return wrapBackground(
      Scaffold(
        backgroundColor: Colors.transparent,
        appBar: widget.embeddedInTriforce
            ? null
            : AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                iconTheme: IconThemeData(color: _themeColor),
                title: Text(
                  'Central de Telemetria & Logs',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              isWide ? 24 : 14,
              isWide ? 18 : 10,
              isWide ? 24 : 14,
              isWide ? 20 : 12,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                // Em telas baixas a página inteira rola; a lista ganha altura mínima.
                final mainHeight = constraints.maxHeight < 760
                    ? 520.0
                    : null;
                final main = _buildMainContent(isWide);
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(minHeight: constraints.maxHeight),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHeader(isWide),
                        const SizedBox(height: 14),
                        _buildKpiStrip(isWide),
                        const SizedBox(height: 14),
                        _buildCommandBar(isWide),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: mainHeight ?? (constraints.maxHeight - 300).clamp(520.0, 4000.0),
                          child: main,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isWide) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: const LinearGradient(
              colors: [_errorAccent, _purpleAccent],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: _errorAccent.withValues(alpha: 0.3),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(
            Icons.monitor_heart_rounded,
            color: Colors.white,
            size: 22,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.scopeTitle ?? 'Central de Telemetria & Logs',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: isWide ? 20 : 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                widget.scopeSubtitle ??
                    'Monitoramento unificado de exceções, crashes e stack traces do ecossistema',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: Colors.white54,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        InkWell(
          onTap: _toggleLive,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: (_isLive ? _greenAccent : Colors.white)
                  .withValues(alpha: _isLive ? 0.12 : 0.05),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: (_isLive ? _greenAccent : Colors.white24)
                    .withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isLive ? _greenAccent : Colors.white38,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _isLive ? 'Ao vivo' : 'Pausado',
                  style: GoogleFonts.inter(
                    color: _isLive ? _greenAccent : Colors.white54,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          onPressed: () => _load(),
          tooltip: 'Atualizar agora',
          style: IconButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.06),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: Icon(Icons.refresh_rounded, color: _themeColor, size: 20),
        ),
      ],
    );
  }

  Widget _buildKpiStrip(bool isWide) {
    final openCount = _logs.where((l) => l['status'] == 'open').length;
    final totalOccurrences = _logs.fold<int>(
      0,
      (sum, l) => sum + ((l['occurrenceCount'] as num?)?.toInt() ?? 1),
    );
    final nativeCount = _logs
        .where((l) => l['errorType']?.toString().toLowerCase() == 'native')
        .length;
    final appsMap = <String, int>{};
    for (final l in _logs) {
      final app = _sourceLabel(l['sourceApp']);
      appsMap[app] = (appsMap[app] ?? 0) + 1;
    }
    String topApp = '-';
    int topAppCount = 0;
    appsMap.forEach((k, v) {
      if (v > topAppCount) {
        topApp = k;
        topAppCount = v;
      }
    });

    final cards = [
      _TelemetryKpiCard(
        label: 'Incidentes Listados',
        value: '${_logs.length}',
        subtitle: '$openCount aberto(s) no filtro',
        icon: Icons.bug_report_rounded,
        color: _errorAccent,
      ),
      _TelemetryKpiCard(
        label: 'Ocorrências Totais',
        value: '$totalOccurrences',
        subtitle: 'Eventos acumulados',
        icon: Icons.bolt_rounded,
        color: _amberAccent,
      ),
      _TelemetryKpiCard(
        label: 'Crashes Nativos',
        value: '$nativeCount',
        subtitle: 'Encerramentos críticos',
        icon: Icons.warning_amber_rounded,
        color: _purpleAccent,
      ),
      _TelemetryKpiCard(
        label: 'App Mais Afetado',
        value: topApp,
        subtitle: topAppCount > 0 ? '$topAppCount registro(s)' : 'Sem registros',
        icon: Icons.radar_rounded,
        color: _cyanAccent,
      ),
    ];

    if (isWide) {
      return Row(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            Expanded(child: cards[i]),
            if (i < cards.length - 1) const SizedBox(width: 12),
          ],
        ],
      );
    }

    return SizedBox(
      height: 88,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => SizedBox(width: 175, child: cards[i]),
      ),
    );
  }

  Widget _buildCommandBar(bool isWide) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _bgCard.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildStatusGroup(),
              Container(
                width: 1,
                height: 22,
                color: Colors.white.withValues(alpha: 0.1),
              ),
              ..._errorTypes.map((t) {
                final selected = _errorType == t.$1;
                return _FilterPill(
                  label: t.$2,
                  selected: selected,
                  color: _purpleAccent,
                  onTap: () {
                    setState(() => _errorType = t.$1);
                    _load();
                  },
                );
              }),
              Container(
                width: 1,
                height: 22,
                color: Colors.white.withValues(alpha: 0.1),
              ),
              _FilterPill(
                label: _sortByCount ? 'Mais frequentes' : 'Mais recentes',
                icon: Icons.sort_rounded,
                selected: _sortByCount,
                color: _amberAccent,
                onTap: () {
                  setState(() => _sortByCount = !_sortByCount);
                  _load();
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _visibleSourceApps.map((entry) {
                final selected = _sourceApp == entry.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _FilterPill(
                    label: entry.$2,
                    icon: entry.$4,
                    selected: selected,
                    color: entry.$3,
                    onTap: () {
                      setState(() => _sourceApp = entry.$1);
                      _load();
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          if (isWide)
            Row(
              children: [
                Expanded(flex: 3, child: _buildSearchField()),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: _buildOrgDropdown()),
              ],
            )
          else ...[
            _buildSearchField(),
            const SizedBox(height: 8),
            _buildOrgDropdown(),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusGroup() {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _statusTab('open', 'Abertos', _errorAccent),
          _statusTab('resolved', 'Resolvidos', _greenAccent),
          _statusTab('ignored', 'Ignorados', _amberAccent),
          _statusTab('all', 'Todos', _cyanAccent),
        ],
      ),
    );
  }

  Widget _statusTab(String value, String label, Color color) {
    final selected = _status == value;
    return InkWell(
      onTap: () {
        setState(() => _status = value);
        _load();
      },
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? color.withValues(alpha: 0.6) : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.inter(
            color: selected ? color : Colors.white60,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return SizedBox(
      height: 40,
      child: TextField(
        controller: _searchController,
        style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
        onSubmitted: (_) => _load(),
        decoration: InputDecoration(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          hintText: 'Buscar mensagem, e-mail, rota, app...',
          hintStyle: GoogleFonts.inter(color: Colors.white38, fontSize: 13),
          prefixIcon: const Icon(Icons.search_rounded, color: Colors.white38, size: 18),
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.04),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: _themeColor.withValues(alpha: 0.6)),
          ),
          suffixIcon: IconButton(
            icon: const Icon(Icons.arrow_forward_rounded, color: Colors.white54, size: 18),
            onPressed: _load,
          ),
        ),
      ),
    );
  }

  Widget _buildOrgDropdown() {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          isExpanded: true,
          value: _organizationId,
          dropdownColor: const Color(0xFF161922),
          hint: Text(
            'Todas as organizações',
            style: GoogleFonts.inter(color: Colors.white54, fontSize: 13),
          ),
          style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('Todas as organizações'),
            ),
            ..._organizations.map((org) {
              final id = org['_id']?.toString() ?? org['id']?.toString();
              return DropdownMenuItem<String?>(
                value: id,
                child: Text(
                  org['name']?.toString() ?? id ?? '',
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }),
          ],
          onChanged: (value) {
            setState(() => _organizationId = value);
            _load();
          },
        ),
      ),
    );
  }

  Widget _buildMainContent(bool isWide) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: _cyanAccent),
      );
    }
    if (_errorMessage != null) {
      return Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _bgCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _errorAccent.withValues(alpha: 0.3)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: _errorAccent, size: 42),
              const SizedBox(height: 10),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed: _load,
                style: ElevatedButton.styleFrom(backgroundColor: _themeColor),
                icon: const Icon(Icons.refresh_rounded, color: Colors.black, size: 18),
                label: const Text(
                  'Tentar novamente',
                  style: TextStyle(color: Colors.black, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_logs.isEmpty) {
      return Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 36),
          decoration: BoxDecoration(
            color: _bgCard.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.verified_user_rounded, color: _greenAccent, size: 44),
              const SizedBox(height: 12),
              Text(
                'Tudo limpo por aqui!',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Nenhum erro encontrado com os filtros atuais.',
                style: GoogleFonts.inter(color: Colors.white54, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    final listWidget = ListView.separated(
      itemCount: _logs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final log = _logs[index];
        final id = log['_id']?.toString() ?? '';
        final isSelected = isWide && id == _selectedLogId;
        return _ErrorLogTile(
          log: log,
          isSelected: isSelected,
          onTap: () async {
            if (isWide) {
              _fetchDetail(id);
            } else {
              await context.push(
                '/admin/products/${widget.productId}/error-logs/$id',
                extra: widget.productData,
              );
              _load(silent: true);
            }
          },
          onQuickResolve: log['status'] == 'open'
              ? () => _resolveLog(id)
              : null,
        );
      },
    );

    if (!isWide) {
      return listWidget;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 5, child: listWidget),
        const SizedBox(width: 14),
        Expanded(
          flex: 6,
          child: _ErrorInspectorPanel(
            log: _selectedLogDetail,
            isLoading: _isLoadingDetail,
            isResolving: _isResolving,
            onResolve: _selectedLogDetail != null &&
                    _selectedLogDetail!['status'] == 'open'
                ? () => _resolveLog(_selectedLogDetail!['_id'].toString())
                : null,
            onIgnore: _selectedLogDetail != null &&
                    _selectedLogDetail!['status'] == 'open'
                ? () => _ignoreLog(_selectedLogDetail!['_id'].toString())
                : null,
            onResolveSimilar: _selectedLogDetail != null &&
                    _selectedLogDetail!['status'] == 'open'
                ? () => _resolveSimilar(_selectedLogDetail!)
                : null,
            onCopyDump: _selectedLogDetail != null
                ? () => _copyFullDump(_selectedLogDetail!)
                : null,
            onCopyAiPrompt: _selectedLogDetail != null
                ? () => _copyAiPrompt(_selectedLogDetail!)
                : null,
            onCopyStack: _selectedLogDetail?['stack'] != null
                ? () => _copyText(
                    _selectedLogDetail!['stack'].toString(), 'Stack trace')
                : null,
            onOpenFullScreen: _selectedLogDetail != null
                ? () async {
                    final id = _selectedLogDetail!['_id'].toString();
                    await context.push(
                      '/admin/products/${widget.productId}/error-logs/$id',
                      extra: widget.productData,
                    );
                    _load(silent: true);
                  }
                : null,
          ),
        ),
      ],
    );
  }
}

class _TelemetryKpiCard extends StatelessWidget {
  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _TelemetryKpiCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _bgCard.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: Colors.white54,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: color.withValues(alpha: 0.85),
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    this.icon,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? color.withValues(alpha: 0.7)
                : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 13,
                color: selected ? color : Colors.white54,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: GoogleFonts.inter(
                color: selected ? color : Colors.white70,
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorLogTile extends StatelessWidget {
  final Map<String, dynamic> log;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onQuickResolve;

  const _ErrorLogTile({
    required this.log,
    required this.isSelected,
    required this.onTap,
    this.onQuickResolve,
  });

  @override
  Widget build(BuildContext context) {
    final isOpen = log['status'] == 'open';
    final count = log['occurrenceCount'] ?? 1;
    final when = _formatTs(log['lastSeenAt']);
    final appColor = _sourceColor(log['sourceApp']);
    final typeLabel = (log['errorType'] ?? 'flutter').toString().toUpperCase();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isSelected
                ? _bgSurface
                : _bgCard.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected
                  ? _cyanAccent.withValues(alpha: 0.7)
                  : (isOpen ? _errorAccent : _greenAccent)
                      .withValues(alpha: 0.16),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _TagBadge(
                          label: typeLabel,
                          color: isOpen ? _errorAccent : _greenAccent,
                        ),
                        _TagBadge(
                          label: '${count}x',
                          color: _amberAccent,
                        ),
                        _TagBadge(
                          label: _sourceLabel(log['sourceApp']),
                          color: appColor,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    when,
                    style: GoogleFonts.jetBrainsMono(
                      color: Colors.white38,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Text(
                log['message']?.toString() ?? 'Erro sem mensagem',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        _MetaItem(
                          Icons.person_outline_rounded,
                          log['userEmail'] ?? 'anônimo',
                        ),
                        _MetaItem(
                          Icons.devices_rounded,
                          log['platform'] ?? '-',
                        ),
                        if (log['currentRoute'] != null &&
                            log['currentRoute'].toString().isNotEmpty)
                          _MetaItem(
                            Icons.alt_route_rounded,
                            log['currentRoute'],
                          ),
                      ],
                    ),
                  ),
                  if (onQuickResolve != null)
                    InkWell(
                      onTap: onQuickResolve,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _greenAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _greenAccent.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check_rounded,
                              size: 13,
                              color: _greenAccent,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Resolver',
                              style: GoogleFonts.inter(
                                color: _greenAccent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorInspectorPanel extends StatelessWidget {
  final Map<String, dynamic>? log;
  final bool isLoading;
  final bool isResolving;
  final VoidCallback? onResolve;
  final VoidCallback? onIgnore;
  final VoidCallback? onResolveSimilar;
  final VoidCallback? onCopyDump;
  final VoidCallback? onCopyAiPrompt;
  final VoidCallback? onCopyStack;
  final VoidCallback? onOpenFullScreen;

  const _ErrorInspectorPanel({
    required this.log,
    required this.isLoading,
    required this.isResolving,
    this.onResolve,
    this.onIgnore,
    this.onResolveSimilar,
    this.onCopyDump,
    this.onCopyAiPrompt,
    this.onCopyStack,
    this.onOpenFullScreen,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _bgCard.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: _cyanAccent),
            )
          : log == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.manage_search_rounded,
                        color: Colors.white24,
                        size: 46,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Selecione um incidente à esquerda para inspecionar',
                        style: GoogleFonts.inter(
                          color: Colors.white38,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                )
              : _buildInspectorBody(log!),
    );
  }

  Widget _buildInspectorBody(Map<String, dynamic> data) {
    final isOpen = data['status'] == 'open';
    final appColor = _sourceColor(data['sourceApp']);
    final stack = data['stack']?.toString().trim();
    final breadcrumbs = data['breadcrumbs'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
            ),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _TagBadge(
                label: isOpen
                    ? 'ABERTO'
                    : data['status'] == 'ignored'
                        ? 'IGNORADO'
                        : 'RESOLVIDO',
                color: isOpen
                    ? _errorAccent
                    : data['status'] == 'ignored'
                        ? _amberAccent
                        : _greenAccent,
              ),
              const SizedBox(width: 8),
              _TagBadge(
                label: _sourceLabel(data['sourceApp']),
                color: appColor,
              ),
              const SizedBox(width: 8),
              _TagBadge(
                label: ((data['occurrenceCount'] as num?)?.toInt() ?? 1) == 1
                    ? '1 ocorrência'
                    : '${data['occurrenceCount']} ocorrências',
                color: _amberAccent,
              ),
              if (onIgnore != null)
                IconButton(
                  onPressed: isResolving ? null : onIgnore,
                  tooltip: 'Ignorar (ruído conhecido)',
                  icon: const Icon(Icons.visibility_off_rounded,
                      color: Colors.white70, size: 18),
                ),
              if (onResolveSimilar != null)
                IconButton(
                  onPressed: isResolving ? null : onResolveSimilar,
                  tooltip: 'Resolver todos iguais a este',
                  icon: const Icon(Icons.done_all_rounded,
                      color: Colors.white70, size: 18),
                ),
              if (onCopyAiPrompt != null)
                Tooltip(
                  message: 'Copiar prompt + erro para colar numa IA',
                  child: TextButton.icon(
                    onPressed: onCopyAiPrompt,
                    style: TextButton.styleFrom(
                      foregroundColor: _purpleAccent,
                      backgroundColor: _purpleAccent.withValues(alpha: 0.12),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 15),
                    label: Text('Corrigir com IA',
                        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ),
              if (onCopyDump != null)
                IconButton(
                  onPressed: onCopyDump,
                  tooltip: 'Copiar dump completo',
                  icon: const Icon(
                    Icons.copy_all_rounded,
                    color: Colors.white70,
                    size: 18,
                  ),
                ),
              if (onOpenFullScreen != null)
                IconButton(
                  onPressed: onOpenFullScreen,
                  tooltip: 'Abrir em tela cheia',
                  icon: const Icon(
                    Icons.open_in_full_rounded,
                    color: Colors.white70,
                    size: 17,
                  ),
                ),
              if (onResolve != null) ...[
                const SizedBox(width: 6),
                ElevatedButton.icon(
                  onPressed: isResolving ? null : onResolve,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _greenAccent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: isResolving
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.black,
                          ),
                        )
                      : const Icon(Icons.check_rounded, size: 16),
                  label: Text(
                    'Marcar Resolvido',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              SelectableText(
                data['message']?.toString() ?? 'Erro sem mensagem',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _ContextTile(
                    icon: Icons.person_outline_rounded,
                    label: 'Usuário',
                    value: '${data['userEmail'] ?? 'anônimo'}'
                        '${data['userRole'] != null ? ' (${data['userRole']})' : ''}',
                  ),
                  _ContextTile(
                    icon: Icons.apartment_rounded,
                    label: 'Organização',
                    value: data['organizationName']?.toString() ??
                        data['organizationSlug']?.toString() ??
                        'Sem organização',
                  ),
                  _ContextTile(
                    icon: Icons.alt_route_rounded,
                    label: 'Rota Atual',
                    value: data['currentRoute']?.toString() ?? '-',
                  ),
                  _ContextTile(
                    icon: Icons.devices_rounded,
                    label: 'Dispositivo / SO',
                    value: [
                      data['platform'],
                      data['osVersion'],
                      data['deviceModel'],
                    ].where((e) => e != null && e.toString().isNotEmpty).join(' • '),
                  ),
                  _ContextTile(
                    icon: Icons.apps_rounded,
                    label: 'App & Versão',
                    value: [
                      data['appName'],
                      data['appVersion'],
                    ].where((e) => e != null && e.toString().isNotEmpty).join(' v'),
                  ),
                  _ContextTile(
                    icon: Icons.schedule_rounded,
                    label: 'Última Ocorrência',
                    value: _formatTs(data['lastSeenAt']),
                  ),
                ],
              ),
              if (data['resolvedBy'] != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _greenAccent.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _greenAccent.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    'Resolvido por ${data['resolvedBy']} em ${_formatTs(data['resolvedAt'])}',
                    style: GoogleFonts.inter(
                      color: _greenAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Text(
                    'STACK TRACE',
                    style: GoogleFonts.inter(
                      color: Colors.white54,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const Spacer(),
                  if (onCopyStack != null)
                    TextButton.icon(
                      onPressed: onCopyStack,
                      icon: const Icon(Icons.copy_rounded, size: 14, color: _cyanAccent),
                      label: Text(
                        'Copiar Stack',
                        style: GoogleFonts.inter(
                          color: _cyanAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF090A0F),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
                ),
                child: SelectableText(
                  (stack == null || stack.isEmpty)
                      ? '// Sem stack trace: a sessão anterior não foi encerrada normalmente '
                          '(crash nativo ou kill pelo SO). Veja "lastRoute" e "lastLifecycleState" nos dados extras.'
                      : stack,
                  style: GoogleFonts.jetBrainsMono(
                    color: (stack == null || stack.isEmpty)
                        ? Colors.white38
                        : const Color(0xFFE2E8F0),
                    fontSize: 11.5,
                    height: 1.5,
                  ),
                ),
              ),
              if (breadcrumbs is List && breadcrumbs.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  'BREADCRUMBS (${breadcrumbs.length})',
                  style: GoogleFonts.inter(
                    color: Colors.white54,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 8),
                ...breadcrumbs.map((b) {
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      b.toString(),
                      style: GoogleFonts.jetBrainsMono(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  );
                }),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ContextTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ContextTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 220,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: _cyanAccent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.inter(
                    color: Colors.white38,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value.isEmpty ? '-' : value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TagBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _TagBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  final IconData icon;
  final dynamic value;

  const _MetaItem(this.icon, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12.5, color: Colors.white38),
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 160),
          child: Text(
            value?.toString() ?? '-',
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(color: Colors.white54, fontSize: 11),
          ),
        ),
      ],
    );
  }
}

String _sourceLabel(dynamic value) {
  switch (value?.toString()) {
    case 'flowos':
      return 'FGA Admin';
    case 'barber':
      return 'Agenda OS';
    case 'grillflow':
      return 'GrillFlow';
    case 'tracker':
      return 'Sentinela GPS';
    case 'fitflow':
      return 'FitFlow';
    case 'alinhamento':
      return 'Triforce';
    case 'imobgrowth':
      return 'ImobGrowth App';
    case 'imobgrowth_site':
      return 'ImobGrowth Site';
    default:
      return value?.toString() ?? '-';
  }
}

Color _sourceColor(dynamic value) {
  switch (value?.toString()) {
    case 'flowos':
      return const Color(0xFF3B82F6);
    case 'barber':
      return const Color(0xFF8B5CF6);
    case 'grillflow':
      return const Color(0xFFFF6B00);
    case 'tracker':
      return const Color(0xFF00E5FF);
    case 'fitflow':
      return const Color(0xFF10B981);
    case 'alinhamento':
      return const Color(0xFFA855F7);
    case 'imobgrowth':
      return const Color(0xFF0EA5E9);
    case 'imobgrowth_site':
      return const Color(0xFF14B8A6);
    default:
      return const Color(0xFF94A3B8);
  }
}

String _formatTs(dynamic value) {
  final dt = _parseTs(value);
  if (dt == null) return '-';
  return DateFormat('dd/MM HH:mm').format(dt.toLocal());
}

DateTime? _parseTs(dynamic value) {
  if (value == null) return null;
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  if (value is num) return DateTime.fromMillisecondsSinceEpoch(value.toInt());
  if (value is String) return DateTime.tryParse(value);
  return null;
}
