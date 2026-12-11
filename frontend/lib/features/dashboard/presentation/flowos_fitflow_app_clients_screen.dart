import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';

const Color _bgCard = Color(0xFF101218);
const Color _cyanAccent = Color(0xFF00E5FF);
const Color _emeraldAccent = Color(0xFF10B981);
const Color _blueAccent = Color(0xFF3B82F6);
const Color _purpleAccent = Color(0xFFA855F7);
const Color _slateAccent = Color(0xFF94A3B8);

class FlowOSFitflowAppClientsScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;
  final bool embeddedInTriforce;

  const FlowOSFitflowAppClientsScreen({
    super.key,
    required this.productId,
    this.productData,
    this.embeddedInTriforce = false,
  });

  @override
  ConsumerState<FlowOSFitflowAppClientsScreen> createState() =>
      _FlowOSFitflowAppClientsScreenState();
}

class _FlowOSFitflowAppClientsScreenState
    extends ConsumerState<FlowOSFitflowAppClientsScreen> {
  final _searchController = TextEditingController();
  Timer? _liveTimer;

  List<Map<String, dynamic>> _clients = [];
  List<Map<String, dynamic>> _organizations = [];
  Map<String, dynamic>? _stats;

  bool _isLoading = true;
  bool _isLive = true;
  String? _errorMessage;
  String? _organizationId;
  String _channelFilter = 'all';
  String _identityFilter = 'all'; // all | identified | anonymous

  Color get _themeColor =>
      widget.productData?['color'] as Color? ?? _cyanAccent;

  @override
  void initState() {
    super.initState();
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
    _liveTimer = Timer.periodic(const Duration(seconds: 20), (_) {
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
        convex.query('app_clients:stats', {
          if (_organizationId != null) 'organizationId': _organizationId,
        }),
        convex.query('app_clients:list', {
          if (_organizationId != null) 'organizationId': _organizationId,
          'limit': 120,
        }),
        convex.query('organizations:list', {}),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = Map<String, dynamic>.from(results[0] as Map? ?? {});
        _clients = (results[1] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _organizations = (results[2] as List? ?? [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _isLoading = false;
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

  List<Map<String, dynamic>> get _filteredClients {
    final query = _searchController.text.trim().toLowerCase();
    return _clients.where((c) {
      final channel = c['channel']?.toString() ?? 'web';
      if (_channelFilter != 'all' && channel != _channelFilter) return false;

      final email = c['userEmail']?.toString().trim() ?? '';
      final isAnon = email.isEmpty;
      if (_identityFilter == 'identified' && isAnon) return false;
      if (_identityFilter == 'anonymous' && !isAnon) return false;

      if (query.isNotEmpty) {
        final hay = [
          email,
          c['deviceModel']?.toString() ?? '',
          c['organizationName']?.toString() ?? '',
          c['appVersion']?.toString() ?? '',
          channel,
        ].join(' ').toLowerCase();
        if (!hay.contains(query)) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 960;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: widget.embeddedInTriforce
            ? null
            : AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                iconTheme: IconThemeData(color: _themeColor),
                title: Text(
                  'Distribuição & Instalações do App',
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(isWide),
                const SizedBox(height: 14),
                if (_stats != null) ...[
                  _buildKpiStrip(isWide),
                  const SizedBox(height: 10),
                  _buildDistributionBar(),
                  const SizedBox(height: 14),
                ],
                _buildCommandBar(isWide),
                const SizedBox(height: 14),
                Expanded(child: _buildBody(isWide)),
              ],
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
            gradient: LinearGradient(
              colors: [_emeraldAccent, _themeColor],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: _emeraldAccent.withValues(alpha: 0.28),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: const Icon(
            Icons.install_mobile_rounded,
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
                'Distribuição & Instalações do App',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: isWide ? 20 : 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                'Telemetria de canais (APK, PWA iOS/Android, Web) e adoção por organização',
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
              color: (_isLive ? _emeraldAccent : Colors.white)
                  .withValues(alpha: _isLive ? 0.12 : 0.05),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: (_isLive ? _emeraldAccent : Colors.white24)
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
                    color: _isLive ? _emeraldAccent : Colors.white38,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  _isLive ? 'Ao vivo' : 'Pausado',
                  style: GoogleFonts.inter(
                    color: _isLive ? _emeraldAccent : Colors.white54,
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
          tooltip: 'Atualizar',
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
    final totals = Map<String, dynamic>.from(_stats?['totals'] as Map? ?? {});
    final totalDevices = _stats?['totalDevices'] as int? ?? 0;
    final recent = _stats?['recentInstalls'] as int? ?? 0;

    final apk = totals['apk'] as int? ?? 0;
    final pwaIos = totals['pwa_ios'] as int? ?? 0;
    final pwaAndroid = totals['pwa_android'] as int? ?? 0;
    final web = totals['web'] as int? ?? 0;

    String pct(int v) {
      if (totalDevices <= 0) return '0%';
      return '${((v / totalDevices) * 100).round()}% do total';
    }

    final cards = [
      _InstallKpiCard(
        label: 'Dispositivos',
        value: '$totalDevices',
        subtitle: '$recent novos como app (7d)',
        icon: Icons.devices_other_rounded,
        color: _cyanAccent,
      ),
      _InstallKpiCard(
        label: 'APK Nativo',
        value: '$apk',
        subtitle: pct(apk),
        icon: Icons.android_rounded,
        color: _blueAccent,
      ),
      _InstallKpiCard(
        label: 'PWA iPhone',
        value: '$pwaIos',
        subtitle: pct(pwaIos),
        icon: Icons.phone_iphone_rounded,
        color: _purpleAccent,
      ),
      _InstallKpiCard(
        label: 'PWA Android',
        value: '$pwaAndroid',
        subtitle: pct(pwaAndroid),
        icon: Icons.install_mobile_rounded,
        color: _emeraldAccent,
      ),
      _InstallKpiCard(
        label: 'Web / Browser',
        value: '$web',
        subtitle: pct(web),
        icon: Icons.public_rounded,
        color: _slateAccent,
      ),
    ];

    if (isWide) {
      return Row(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            Expanded(child: cards[i]),
            if (i < cards.length - 1) const SizedBox(width: 10),
          ],
        ],
      );
    }

    return SizedBox(
      height: 86,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (_, i) => SizedBox(width: 165, child: cards[i]),
      ),
    );
  }

  Widget _buildDistributionBar() {
    final totals = Map<String, dynamic>.from(_stats?['totals'] as Map? ?? {});
    final apk = (totals['apk'] as int? ?? 0).clamp(0, 999999);
    final pwaIos = (totals['pwa_ios'] as int? ?? 0).clamp(0, 999999);
    final pwaAndroid = (totals['pwa_android'] as int? ?? 0).clamp(0, 999999);
    final web = (totals['web'] as int? ?? 0).clamp(0, 999999);
    final sum = apk + pwaIos + pwaAndroid + web;

    if (sum == 0) return const SizedBox.shrink();

    return Container(
      height: 8,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(99),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          if (apk > 0)
            Expanded(flex: apk, child: Container(color: _blueAccent)),
          if (pwaIos > 0)
            Expanded(flex: pwaIos, child: Container(color: _purpleAccent)),
          if (pwaAndroid > 0)
            Expanded(flex: pwaAndroid, child: Container(color: _emeraldAccent)),
          if (web > 0)
            Expanded(flex: web, child: Container(color: _slateAccent.withValues(alpha: 0.6))),
        ],
      ),
    );
  }

  Widget _buildCommandBar(bool isWide) {
    final channels = [
      ('all', 'Todos os canais', _cyanAccent),
      ('apk', 'APK', _blueAccent),
      ('pwa_ios', 'PWA iPhone', _purpleAccent),
      ('pwa_android', 'PWA Android', _emeraldAccent),
      ('web', 'Web', _slateAccent),
    ];

    final identities = [
      ('all', 'Todos'),
      ('identified', 'Identificados'),
      ('anonymous', 'Anônimos'),
    ];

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
              ...channels.map((c) {
                final selected = _channelFilter == c.$1;
                return _PillButton(
                  label: c.$2,
                  selected: selected,
                  color: c.$3,
                  onTap: () => setState(() => _channelFilter = c.$1),
                );
              }),
              Container(
                width: 1,
                height: 20,
                color: Colors.white.withValues(alpha: 0.1),
              ),
              ...identities.map((id) {
                final selected = _identityFilter == id.$1;
                return _PillButton(
                  label: id.$2,
                  selected: selected,
                  color: _themeColor,
                  onTap: () => setState(() => _identityFilter = id.$1),
                );
              }),
            ],
          ),
          const SizedBox(height: 10),
          if (isWide)
            Row(
              children: [
                Expanded(flex: 3, child: _buildSearchField()),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: _buildOrgFilter()),
              ],
            )
          else ...[
            _buildSearchField(),
            const SizedBox(height: 8),
            _buildOrgFilter(),
          ],
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return SizedBox(
      height: 40,
      child: TextField(
        controller: _searchController,
        onChanged: (_) => setState(() {}),
        style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
        decoration: InputDecoration(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          hintText: 'Buscar e-mail, dispositivo, versão ou organização...',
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
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white54, size: 17),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                )
              : null,
        ),
      ),
    );
  }

  Widget _buildOrgFilter() {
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
          value: _organizationId,
          isExpanded: true,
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
                  org['name']?.toString() ?? org['slug']?.toString() ?? 'Org',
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

  Widget _buildBody(bool isWide) {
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
            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.redAccent, size: 42),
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

    final list = _filteredClients;
    if (list.isEmpty) {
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
              Icon(
                Icons.phonelink_erase_rounded,
                size: 46,
                color: _themeColor.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 12),
              Text(
                'Nenhum dispositivo encontrado.',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Tente ajustar os filtros de canal ou busca.',
                style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ),
      );
    }

    if (!isWide) {
      return ListView.separated(
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, index) => _DeviceCard(
          client: list[index],
          themeColor: _themeColor,
          showOrg: _organizationId == null,
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 1320 ? 3 : 2;
        return GridView.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 176,
          ),
          itemCount: list.length,
          itemBuilder: (_, index) => _DeviceCard(
            client: list[index],
            themeColor: _themeColor,
            showOrg: _organizationId == null,
          ),
        );
      },
    );
  }
}

class _InstallKpiCard extends StatelessWidget {
  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  const _InstallKpiCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: _bgCard.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 19),
          ),
          const SizedBox(width: 10),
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

class _PillButton extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  const _PillButton({
    required this.label,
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
        child: Text(
          label,
          style: GoogleFonts.inter(
            color: selected ? color : Colors.white70,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  final Map<String, dynamic> client;
  final Color themeColor;
  final bool showOrg;

  const _DeviceCard({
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
    final email = client['userEmail']?.toString().trim();
    final isAnon = email == null || email.isEmpty;
    final modelText = [
      client['deviceModel'],
      client['appVersion']?.toString().isNotEmpty == true
          ? 'v${client['appVersion']}'
          : null,
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');

    final (channelLabel, channelColor, channelIcon) = switch (channel) {
      'apk' => ('APK', _blueAccent, Icons.android_rounded),
      'pwa_ios' => ('PWA iPhone', _purpleAccent, Icons.phone_iphone_rounded),
      'pwa_android' => ('PWA Android', _emeraldAccent, Icons.install_mobile_rounded),
      _ => ('Web', _slateAccent, Icons.public_rounded),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _bgCard.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: installedAt != null
              ? channelColor.withValues(alpha: 0.28)
              : Colors.white.withValues(alpha: 0.08),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: channelColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: channelColor.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(channelIcon, size: 12, color: channelColor),
                    const SizedBox(width: 5),
                    Text(
                      channelLabel,
                      style: GoogleFonts.inter(
                        color: channelColor,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (showOrg && client['organizationName'] != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: themeColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    client['organizationName'].toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: themeColor,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: (isAnon ? Colors.white24 : channelColor)
                    .withValues(alpha: 0.18),
                child: Text(
                  isAnon ? '?' : email[0].toUpperCase(),
                  style: GoogleFonts.inter(
                    color: isAnon ? Colors.white54 : channelColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isAnon ? 'Dispositivo anônimo' : email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: isAnon ? Colors.white70 : Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    Text(
                      modelText.isEmpty ? '-' : modelText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: Colors.white54,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Spacer(),
          Divider(color: Colors.white.withValues(alpha: 0.06), height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  '1º acesso: ${firstSeen != null ? fmt.format(firstSeen.toLocal()) : '—'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.jetBrainsMono(
                    color: Colors.white38,
                    fontSize: 10,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Último: ${lastSeen != null ? fmt.format(lastSeen.toLocal()) : '—'}',
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.jetBrainsMono(
                    color: Colors.white54,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          if (installedAt != null) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(
                  Icons.verified_rounded,
                  size: 12,
                  color: _emeraldAccent,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'App instalado em ${fmt.format(installedAt.toLocal())}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: _emeraldAccent,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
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
