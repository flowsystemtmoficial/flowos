import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_app_bar_title.dart';
import '../../../core/theme/flow_background.dart';

const Color _textPrimary = Colors.white;
const Color _accent = Color(0xFF10B981);

class FlowOSFitflowAppClientsScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;

  const FlowOSFitflowAppClientsScreen({
    super.key,
    required this.productId,
    this.productData,
  });

  @override
  ConsumerState<FlowOSFitflowAppClientsScreen> createState() =>
      _FlowOSFitflowAppClientsScreenState();
}

class _FlowOSFitflowAppClientsScreenState
    extends ConsumerState<FlowOSFitflowAppClientsScreen> {
  List<dynamic> _clients = [];
  List<dynamic> _organizations = [];
  Map<String, dynamic>? _stats;
  bool _isLoading = true;
  String? _errorMessage;
  String? _organizationId;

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
      final results = await Future.wait([
        convex.query('app_clients:stats', {
          if (_organizationId != null) 'organizationId': _organizationId,
        }),
        convex.query('app_clients:list', {
          if (_organizationId != null) 'organizationId': _organizationId,
          'limit': 80,
        }),
        convex.query('organizations:list', {}),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = Map<String, dynamic>.from(results[0] as Map? ?? {});
        _clients = List<dynamic>.from(results[1] ?? []);
        _organizations = List<dynamic>.from(results[2] ?? []);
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
            title: 'Distribuição do App',
            icon: Icons.install_mobile_outlined,
            gradientColors: [_accent, _themeColor],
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
                child: _buildOrgFilter(),
              ),
              if (_stats != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: _buildStatsRow(),
                ),
              Expanded(child: _buildBody()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOrgFilter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: _organizationId,
          isExpanded: true,
          dropdownColor: const Color(0xFF1A1A22),
          hint: const Text('Todos os CTs', style: TextStyle(color: Colors.white70)),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('Todos os CTs', style: TextStyle(color: Colors.white)),
            ),
            ..._organizations.map((org) {
              final id = org['_id']?.toString() ?? org['id']?.toString();
              return DropdownMenuItem<String?>(
                value: id,
                child: Text(
                  org['name']?.toString() ?? org['slug']?.toString() ?? 'CT',
                  style: const TextStyle(color: Colors.white),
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

  Widget _buildStatsRow() {
    final totals = Map<String, dynamic>.from(
      _stats?['totals'] as Map? ?? {},
    );
    final recent = _stats?['recentInstalls'] as int? ?? 0;
    final totalDevices = _stats?['totalDevices'] as int? ?? 0;

    Widget statCard(String label, int value, Color color) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.25)),
          ),
          child: Column(
            children: [
              Text(
                '$value',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$totalDevices dispositivos · $recent com primeiro acesso como app (7 dias)',
          style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            statCard('APK', totals['apk'] as int? ?? 0, const Color(0xFF3B82F6)),
            const SizedBox(width: 8),
            statCard('PWA iPhone', totals['pwa_ios'] as int? ?? 0, const Color(0xFFA855F7)),
            const SizedBox(width: 8),
            statCard('PWA Android', totals['pwa_android'] as int? ?? 0, const Color(0xFF10B981)),
            const SizedBox(width: 8),
            statCard('Web', totals['web'] as int? ?? 0, Colors.white54),
          ],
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
          child: Text(
            _errorMessage!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.redAccent),
          ),
        ),
      );
    }
    if (_clients.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.phonelink_erase_rounded,
                size: 56, color: _themeColor.withValues(alpha: 0.35)),
            const SizedBox(height: 12),
            Text(
              'Nenhum dispositivo registrado ainda.',
              style: GoogleFonts.inter(color: Colors.white54),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      itemCount: _clients.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) => _ClientCard(
        client: _clients[index] as Map<String, dynamic>,
        themeColor: _themeColor,
        showOrg: _organizationId == null,
      ),
    );
  }
}

class _ClientCard extends StatelessWidget {
  final Map<String, dynamic> client;
  final Color themeColor;
  final bool showOrg;

  const _ClientCard({
    required this.client,
    required this.themeColor,
    required this.showOrg,
  });

  @override
  Widget build(BuildContext context) {
    final channel = client['channel']?.toString() ?? 'web';
    final fmt = DateFormat('dd/MM/yy HH:mm');
    final firstSeen = _parseDate(client['firstSeenAt']);
    final lastSeen = _parseDate(client['lastSeenAt']);
    final installedAt = _parseDate(client['installedAt']);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _ChannelChip(channel: channel),
              const Spacer(),
              if (showOrg && client['organizationName'] != null)
                Text(
                  client['organizationName'].toString(),
                  style: GoogleFonts.inter(
                    color: themeColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            client['userEmail']?.toString() ?? 'Dispositivo anônimo',
            style: GoogleFonts.inter(
              color: _textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            [
              client['deviceModel'],
              client['appVersion']?.toString().isNotEmpty == true
                  ? 'v${client['appVersion']}'
                  : null,
            ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
            style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Text(
            'Primeiro acesso: ${firstSeen != null ? fmt.format(firstSeen.toLocal()) : '—'}',
            style: GoogleFonts.inter(color: Colors.white38, fontSize: 11),
          ),
          Text(
            'Último acesso: ${lastSeen != null ? fmt.format(lastSeen.toLocal()) : '—'}',
            style: GoogleFonts.inter(color: Colors.white38, fontSize: 11),
          ),
          if (installedAt != null)
            Text(
              'Primeiro acesso como app: ${fmt.format(installedAt.toLocal())}',
              style: GoogleFonts.inter(color: _accent, fontSize: 11),
            ),
        ],
      ),
    );
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    try {
      return DateTime.parse(value.toString());
    } catch (_) {
      return null;
    }
  }
}

class _ChannelChip extends StatelessWidget {
  final String channel;

  const _ChannelChip({required this.channel});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (channel) {
      'apk' => ('APK', const Color(0xFF3B82F6)),
      'pwa_ios' => ('PWA iPhone', const Color(0xFFA855F7)),
      'pwa_android' => ('PWA Android', const Color(0xFF10B981)),
      _ => ('Web', Colors.white54),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
