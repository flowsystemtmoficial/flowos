import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../../core/theme/flow_background.dart';

const Color _errorAccent = Color(0xFFEF4444);

class FlowOSFitflowErrorLogDetailScreen extends ConsumerStatefulWidget {
  final String productId;
  final String logId;
  final Map<String, dynamic>? productData;

  const FlowOSFitflowErrorLogDetailScreen({
    super.key,
    required this.productId,
    required this.logId,
    this.productData,
  });

  @override
  ConsumerState<FlowOSFitflowErrorLogDetailScreen> createState() =>
      _FlowOSFitflowErrorLogDetailScreenState();
}

class _FlowOSFitflowErrorLogDetailScreenState
    extends ConsumerState<FlowOSFitflowErrorLogDetailScreen> {
  Map<String, dynamic>? _log;
  bool _isLoading = true;
  bool _resolving = false;
  String? _errorMessage;

  Color get _themeColor =>
      widget.productData?['color'] as Color? ?? const Color(0xFF00F0FF);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.query('app_errors:get', {'id': widget.logId});
      if (!mounted) return;
      setState(() {
        _log = result == null ? null : Map<String, dynamic>.from(result as Map);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _resolve() async {
    setState(() => _resolving = true);
    try {
      final convex = ref.read(convexClientProvider);
      final result = await convex.mutation('app_errors:resolve', {'id': widget.logId});
      if (!mounted) return;
      setState(() {
        _log = result == null ? _log : Map<String, dynamic>.from(result as Map);
        _resolving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Marcado como resolvido.'), backgroundColor: Colors.green),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _resolving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Falha ao resolver: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _copyDump() async {
    final log = _log;
    if (log == null) return;
    final dump = StringBuffer()
      ..writeln('FitFlow error ${log['_id']}')
      ..writeln('type: ${log['errorType']}')
      ..writeln('status: ${log['status']}')
      ..writeln('count: ${log['occurrenceCount']}')
      ..writeln('when: ${log['lastSeenAt']}')
      ..writeln('user: ${log['userEmail']} (${log['userRole']})')
      ..writeln('org: ${log['organizationName']} ${log['organizationSlug']}')
      ..writeln('route: ${log['currentRoute']}')
      ..writeln('device: ${log['platform']} ${log['osVersion']} ${log['screenSize']}')
      ..writeln('app: ${log['appName']} ${log['appVersion']}')
      ..writeln('--- message ---')
      ..writeln(log['message'])
      ..writeln('--- stack ---')
      ..writeln(log['stack'] ?? '')
      ..writeln('--- breadcrumbs ---')
      ..writeln(log['breadcrumbs']);
    await Clipboard.setData(ClipboardData(text: dump.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Dump copiado.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isOpen = _log?['status'] == 'open';
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: IconThemeData(color: _themeColor),
          title: FlowAppBarTitle(
            title: 'Detalhe do erro',
            icon: Icons.bug_report_outlined,
            gradientColors: [_errorAccent, _themeColor],
          ),
          actions: [
            IconButton(
              onPressed: _log == null ? null : _copyDump,
              icon: const Icon(Icons.copy_all_outlined),
              tooltip: 'Copiar dump',
            ),
            const SizedBox(width: 8),
          ],
        ),
        floatingActionButton: isOpen
            ? FloatingActionButton.extended(
                onPressed: _resolving ? null : _resolve,
                backgroundColor: Colors.greenAccent.shade400,
                foregroundColor: Colors.black,
                icon: _resolving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                      )
                    : const Icon(Icons.check),
                label: const Text('Marcar resolvido'),
              )
            : null,
        body: SafeArea(child: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    if (_errorMessage != null || _log == null) {
      return Center(
        child: Text(
          _errorMessage ?? 'Log não encontrado.',
          style: const TextStyle(color: Colors.redAccent),
        ),
      );
    }
    final log = _log!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
      children: [
        Text(
          log['message']?.toString() ?? '',
          style: GoogleFonts.inter(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _chip((log['errorType'] ?? 'flutter').toString().toUpperCase(), _errorAccent),
            _chip('${log['occurrenceCount'] ?? 1} ocorrências', _themeColor),
            _chip((log['status'] ?? '').toString(), log['status'] == 'open' ? _errorAccent : Colors.greenAccent),
          ],
        ),
        const SizedBox(height: 20),
        _section('Contexto', [
          _kv('App origem', _sourceLabel(log['sourceApp'])),
          _kv('Academia', log['organizationName'] ?? log['organizationSlug']),
          _kv('Usuário', log['userEmail']),
          _kv('Papel', log['userRole']),
          _kv('Rota', log['currentRoute']),
          _kv('Plataforma', '${log['platform'] ?? '-'} · ${log['osVersion'] ?? ''}'),
          _kv('Tela', log['screenSize']),
          _kv('App', '${log['appName'] ?? 'FitFlow'} ${log['appVersion'] ?? ''}'),
          _kv('Primeira vez', _formatTs(log['createdAt'])),
          _kv('Última vez', _formatTs(log['lastSeenAt'])),
          if (log['resolvedBy'] != null) _kv('Resolvido por', log['resolvedBy']),
        ]),
        const SizedBox(height: 16),
        _section('Stack', [
          SelectableText(
            log['stack']?.toString().trim().isNotEmpty == true
                ? log['stack'].toString()
                : 'Sem stack disponível.',
            style: GoogleFonts.robotoMono(
              color: Colors.white70,
              fontSize: 11,
              height: 1.45,
            ),
          ),
        ]),
        const SizedBox(height: 16),
        _section('Últimas chamadas', [_breadcrumbs(log['breadcrumbs'])]),
      ],
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF16161C).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: GoogleFonts.inter(
              color: _themeColor,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _kv(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: GoogleFonts.inter(color: Colors.white38, fontSize: 12),
            ),
          ),
          Expanded(
            child: SelectableText(
              value?.toString().trim().isNotEmpty == true ? value.toString() : '-',
              style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(color: color, fontSize: 11, fontWeight: FontWeight.w700),
      ),
    );
  }

  Widget _breadcrumbs(dynamic raw) {
    final items = raw is List ? raw : const [];
    if (items.isEmpty) {
      return Text('Nenhuma chamada recente.', style: GoogleFonts.inter(color: Colors.white38));
    }
    return Column(
      children: items.map((item) {
        final map = item is Map ? Map<String, dynamic>.from(item) : <String, dynamic>{};
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${map['status'] ?? '-'}  ${map['path'] ?? ''}',
                style: GoogleFonts.robotoMono(color: Colors.white, fontSize: 12),
              ),
              if (map['snippet'] != null)
                Text(
                  map['snippet'].toString(),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.robotoMono(color: Colors.white38, fontSize: 10),
                ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

String _formatTs(dynamic value) {
  DateTime? dt;
  if (value is int) dt = DateTime.fromMillisecondsSinceEpoch(value);
  if (value is num) dt = DateTime.fromMillisecondsSinceEpoch(value.toInt());
  if (value is String) dt = DateTime.tryParse(value);
  if (dt == null) return '-';
  return DateFormat('dd/MM/yyyy HH:mm:ss').format(dt.toLocal());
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
