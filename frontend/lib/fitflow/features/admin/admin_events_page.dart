import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/admin_access.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';
import '../../core/widgets/animated_background.dart';
import 'admin_event_detail_page.dart';
import 'admin_event_form_page.dart';

class AdminEventsPage extends ConsumerStatefulWidget {
  const AdminEventsPage({super.key});

  @override
  ConsumerState<AdminEventsPage> createState() => _AdminEventsPageState();
}

class _AdminEventsPageState extends ConsumerState<AdminEventsPage> {
  bool _isLoading = true;
  String? _error;
  List<dynamic> _events = [];

  Color get _primary => ClientConfig.primaryColor;

  Map<String, Map<String, dynamic>> get _typeMeta => {
    'graduation': {
      'label': 'Graduação',
      'icon': Icons.military_tech_outlined,
      'color': ClientConfig.primaryColor,
    },
    'tournament': {
      'label': 'Torneio',
      'icon': Icons.emoji_events_outlined,
      'color': const Color(0xFFFFC107),
    },
    'seminar': {
      'label': 'Seminário',
      'icon': Icons.school_outlined,
      'color': const Color(0xFF64B5F6),
    },
  };

  static const Map<String, Map<String, dynamic>> _statusMeta = {
    'draft': {
      'label': 'Rascunho',
      'color': Color(0xFF616161),
      'bg': Color(0x14616161),
    },
    'published': {
      'label': 'Publicado',
      'color': Color(0xFF66BB6A),
      'bg': Color(0x1466BB6A),
    },
    'cancelled': {
      'label': 'Cancelado',
      'color': Color(0xFFEF5350),
      'bg': Color(0x14EF5350),
    },
    'completed': {
      'label': 'Concluído',
      'color': Color(0xFF42A5F5),
      'bg': Color(0x1442A5F5),
    },
  };

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');
      final data = await client.query('events:listByCT', {'token': token});
      setState(() {
        _events = data ?? [];
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  String _formatDate(int? ts, {int? endsAt}) {
    if (ts == null) return '—';
    final start = DateTime.fromMillisecondsSinceEpoch(ts);
    final day = start.day.toString().padLeft(2, '0');
    final months = [
      'jan',
      'fev',
      'mar',
      'abr',
      'mai',
      'jun',
      'jul',
      'ago',
      'set',
      'out',
      'nov',
      'dez',
    ];
    final mon = months[start.month - 1];
    final h = start.hour.toString().padLeft(2, '0');
    final m = start.minute.toString().padLeft(2, '0');
    final dateStr = '$day $mon ${start.year} · $h:$m';
    if (endsAt != null) {
      final end = DateTime.fromMillisecondsSinceEpoch(endsAt);
      final eh = end.hour.toString().padLeft(2, '0');
      final em = end.minute.toString().padLeft(2, '0');
      return '$dateStr – $eh:$em';
    }
    return dateStr;
  }

  void _openCreate() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => const AdminEventFormPage(event: null),
          ),
        )
        .then((_) => _loadEvents());
  }

  void _openDetail(dynamic event) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => AdminEventDetailPage(eventId: event['_id']),
          ),
        )
        .then((_) => _loadEvents());
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
        title: const Text(
          'Sair',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Deseja realmente sair da sua conta?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              ref.read(authNotifierProvider.notifier).logout();
            },
            style: ElevatedButton.styleFrom(backgroundColor: _primary),
            child: const Text('Sair'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authNotifierProvider).currentUser;
    final isEventsHome = hasRestrictedAdminAccess(user);

    return PopScope(
      canPop: !isEventsHome,
      child: Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        automaticallyImplyLeading: !isEventsHome,
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          'Eventos',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          if (isEventsHome)
            IconButton(
              icon: const Icon(Icons.logout_outlined, color: Colors.redAccent),
              tooltip: 'Sair',
              onPressed: _confirmLogout,
            ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: _loadEvents,
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: _isLoading
              ? Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(_primary),
                  ),
                )
              : _error != null
              ? _buildError()
              : RefreshIndicator(
                  onRefresh: _loadEvents,
                  color: _primary,
                  backgroundColor: const Color(0xFF1A1A1A),
                  child: CustomScrollView(
                    slivers: [
                      if (_events.isEmpty)
                        SliverFillRemaining(child: _buildEmpty())
                      else
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, i) => _buildEventCard(_events[i]),
                              childCount: _events.length,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ),
    ),
    );
  }

  Widget _buildEventCard(dynamic event) {
    final type = event['type'] as String? ?? 'seminar';
    final status = event['status'] as String? ?? 'draft';
    final typeMeta = _typeMeta[type] ?? _typeMeta['seminar']!;
    final statusMeta = _statusMeta[status] ?? _statusMeta['draft']!;
    final typeColor = typeMeta['color'] as Color;
    final typeIcon = typeMeta['icon'] as IconData;
    final statusColor = statusMeta['color'] as Color;
    final statusBg = statusMeta['bg'] as Color;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: GestureDetector(
          onTap: () => _openDetail(event),
          child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.07),
            width: 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Column(
            children: [
              // Cover image
              if (event['coverUrl'] != null &&
                  (event['coverUrl'] as String).isNotEmpty)
                SizedBox(
                  height: 130,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        event['coverUrl'],
                        fit: BoxFit.cover,
                        cacheWidth: 800,
                        errorBuilder: (_, _, _) => Container(
                          color: Colors.white.withValues(alpha: 0.03),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.6),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: typeColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(typeIcon, color: typeColor, size: 14),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          typeMeta['label'] as String,
                          style: TextStyle(
                            color: typeColor,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            statusMeta['label'] as String,
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      event['title'] ?? 'Sem título',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 12,
                          color: Colors.white38,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            _formatDate(
                              _parseTimestamp(event['startsAt']),
                              endsAt: _parseTimestamp(event['endsAt']),
                            ),
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (event['location'] != null &&
                        (event['location'] as String).isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.place_outlined,
                            size: 12,
                            color: Colors.white38,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              event['location'],
                              style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 11,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        // Price
                        _buildInfoBadge(
                          event['priceCents'] != null &&
                                  (event['priceCents'] as num) > 0
                              ? 'R\$ ${((event['priceCents'] as num) / 100).toStringAsFixed(2)}'
                              : 'Gratuito',
                          event['priceCents'] != null &&
                                  (event['priceCents'] as num) > 0
                              ? _primary
                              : const Color(0xFF66BB6A),
                        ),
                        const SizedBox(width: 6),
                        // Visibility
                        _buildInfoBadge(
                          event['visibility'] == 'public'
                              ? 'Público'
                              : 'Interno',
                          event['visibility'] == 'public'
                              ? const Color(0xFF66BB6A)
                              : Colors.white38,
                          icon: event['visibility'] == 'public'
                              ? Icons.public
                              : Icons.lock_outline,
                        ),
                        const Spacer(),
                        const Icon(
                          Icons.chevron_right,
                          color: Colors.white24,
                          size: 18,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  ),
);
  }

  Widget _buildInfoBadge(String text, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.2), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _primary.withValues(alpha: 0.08),
              shape: BoxShape.circle,
              border: Border.all(color: _primary.withValues(alpha: 0.2)),
            ),
            child: Icon(Icons.event_outlined, color: _primary, size: 40),
          ),
          const SizedBox(height: 20),
          const Text(
            'Nenhum evento encontrado',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Crie o primeiro evento do CT\nou ajuste os filtros.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white38, fontSize: 13),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _openCreate,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Criar Evento'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              color: Colors.redAccent,
              size: 48,
            ),
            const SizedBox(height: 16),
            const Text(
              'Erro ao carregar eventos',
              style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, fontSize: 13),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _loadEvents,
              icon: const Icon(Icons.refresh),
              label: const Text('Tentar Novamente'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  int? _parseTimestamp(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? double.tryParse(value)?.toInt();
    return null;
  }
}
