import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../../core/theme/flow_background.dart';

const Color _textPrimary = Colors.white;
const Color _errorAccent = Color(0xFFEF4444);

class FlowOSFitflowErrorLogsScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;

  const FlowOSFitflowErrorLogsScreen({
    super.key,
    required this.productId,
    this.productData,
  });

  @override
  ConsumerState<FlowOSFitflowErrorLogsScreen> createState() =>
      _FlowOSFitflowErrorLogsScreenState();
}

class _FlowOSFitflowErrorLogsScreenState
    extends ConsumerState<FlowOSFitflowErrorLogsScreen> {
  final _searchController = TextEditingController();
  List<dynamic> _logs = [];
  List<dynamic> _organizations = [];
  bool _isLoading = true;
  String? _errorMessage;
  String _status = 'open';
  String? _organizationId;
  String _sourceApp = 'all';

  static const _sourceApps = [
    ('all', 'Todos os apps'),
    ('fitflow', 'FitFlow'),
    ('flowos', 'FGA Admin'),
    ('barber', 'Agenda OS'),
    ('grillflow', 'GrillFlow'),
    ('tracker', 'Sentinela GPS'),
  ];

  Color get _themeColor =>
      widget.productData?['color'] as Color? ?? const Color(0xFF00F0FF);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final convex = ref.read(convexClientProvider);
      final results = await Future.wait([
        convex.query('app_errors:list', {
          'status': _status,
          'search': _searchController.text.trim(),
          'sourceApp': _sourceApp,
          if (_organizationId != null) 'organizationId': _organizationId,
        }),
        convex.query('organizations:list', {}),
      ]);
      if (!mounted) return;
      setState(() {
        _logs = List<dynamic>.from(results[0] ?? []);
        _organizations = List<dynamic>.from(results[1] ?? []);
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

  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: IconThemeData(color: _themeColor),
          title: FlowAppBarTitle(
            title: 'Logs de erros — Ecossistema',
            icon: Icons.bug_report_outlined,
            gradientColors: [_errorAccent, _themeColor],
          ),
          actions: [
            IconButton(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Atualizar',
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Column(
                  children: [
                    _buildStatusChips(),
                    const SizedBox(height: 12),
                    _buildSourceAppChips(),
                    const SizedBox(height: 12),
                    _buildFilters(),
                  ],
                ),
              ),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusChips() {
    Widget chip(String value, String label) {
      final selected = _status == value;
      return ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) {
          setState(() => _status = value);
          _load();
        },
        selectedColor: _errorAccent.withValues(alpha: 0.25),
        labelStyle: GoogleFonts.inter(
          color: selected ? _errorAccent : Colors.white70,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
        backgroundColor: Colors.white.withValues(alpha: 0.04),
        side: BorderSide(
          color: selected ? _errorAccent : Colors.white.withValues(alpha: 0.08),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        chip('open', 'Abertos'),
        chip('resolved', 'Resolvidos'),
        chip('all', 'Todos'),
      ],
    );
  }

  Widget _buildSourceAppChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: _sourceApps.map((entry) {
          final selected = _sourceApp == entry.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(entry.$2),
              selected: selected,
              onSelected: (_) {
                setState(() => _sourceApp = entry.$1);
                _load();
              },
              selectedColor: _themeColor.withValues(alpha: 0.25),
              labelStyle: GoogleFonts.inter(
                color: selected ? _themeColor : Colors.white70,
                fontWeight: FontWeight.w600,
                fontSize: 11,
              ),
              backgroundColor: Colors.white.withValues(alpha: 0.04),
              side: BorderSide(
                color: selected ? _themeColor : Colors.white.withValues(alpha: 0.08),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildFilters() {
    return Column(
      children: [
        TextField(
          controller: _searchController,
          style: const TextStyle(color: _textPrimary),
          onSubmitted: (_) => _load(),
          decoration: InputDecoration(
            hintText: 'Buscar mensagem, e-mail, rota...',
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.35)),
            prefixIcon: const Icon(Icons.search, color: Colors.white38),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            suffixIcon: IconButton(
              icon: const Icon(Icons.arrow_forward, color: Colors.white38),
              onPressed: _load,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(14),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String?>(
              isExpanded: true,
              value: _organizationId,
              dropdownColor: const Color(0xFF16161C),
              hint: Text(
                'Todas as academias',
                style: GoogleFonts.inter(color: Colors.white54, fontSize: 13),
              ),
              style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Todas as academias'),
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
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.redAccent),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _load,
                style: ElevatedButton.styleFrom(backgroundColor: _themeColor),
                child: const Text('Tentar novamente', style: TextStyle(color: Colors.black)),
              ),
            ],
          ),
        ),
      );
    }
    if (_logs.isEmpty) {
      return Center(
        child: Text(
          'Nenhum erro registrado.',
          style: GoogleFonts.inter(color: Colors.white38, fontSize: 15),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      itemCount: _logs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) => _ErrorLogCard(
        log: Map<String, dynamic>.from(_logs[index] as Map),
        themeColor: _themeColor,
        productId: widget.productId,
        productData: widget.productData,
        onOpened: _load,
      ),
    );
  }
}

class _ErrorLogCard extends StatelessWidget {
  final Map<String, dynamic> log;
  final Color themeColor;
  final String productId;
  final Map<String, dynamic>? productData;
  final VoidCallback onOpened;

  const _ErrorLogCard({
    required this.log,
    required this.themeColor,
    required this.productId,
    required this.productData,
    required this.onOpened,
  });

  @override
  Widget build(BuildContext context) {
    final isOpen = log['status'] == 'open';
    final count = log['occurrenceCount'] ?? 1;
    final when = _formatTs(log['lastSeenAt']);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () async {
          await context.push(
            '/admin/products/$productId/error-logs/${log['_id']}',
            extra: productData,
          );
          onOpened();
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF16161C).withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: (isOpen ? _errorAccent : Colors.white).withValues(alpha: 0.12),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Badge(
                    label: (log['errorType'] ?? 'flutter').toString().toUpperCase(),
                    color: isOpen ? _errorAccent : Colors.greenAccent,
                  ),
                  const SizedBox(width: 8),
                  _Badge(
                    label: '${count}x',
                    color: themeColor,
                  ),
                  const Spacer(),
                  Text(
                    when,
                    style: GoogleFonts.inter(color: Colors.white38, fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                log['message']?.toString() ?? 'Erro sem mensagem',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  _Meta(Icons.apps, _sourceLabel(log['sourceApp'])),
                  _Meta(Icons.apartment, log['organizationName'] ?? log['organizationSlug'] ?? 'sem academia'),
                  _Meta(Icons.person_outline, log['userEmail'] ?? 'anônimo'),
                  _Meta(Icons.devices, log['platform'] ?? '-'),
                  if (log['currentRoute'] != null)
                    _Meta(Icons.alt_route, log['currentRoute']),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  final IconData icon;
  final dynamic value;
  const _Meta(this.icon, this.value);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: Colors.white38),
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 180),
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
    default:
      return value?.toString() ?? '-';
  }
}

String _formatTs(dynamic value) {
  final dt = _parseTs(value);
  if (dt == null) return '';
  return DateFormat('dd/MM HH:mm').format(dt.toLocal());
}

DateTime? _parseTs(dynamic value) {
  if (value == null) return null;
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  if (value is num) return DateTime.fromMillisecondsSinceEpoch(value.toInt());
  if (value is String) return DateTime.tryParse(value);
  return null;
}
