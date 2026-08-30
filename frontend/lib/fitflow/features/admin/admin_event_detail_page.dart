import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import '../../core/auth/admin_access.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';
import 'package:go_router/go_router.dart';
import 'widgets/admin_event_bracket_section.dart';

enum AdminEventDetailSection { overview, priceLots, registrations, bracket }

class AdminEventDetailPage extends ConsumerStatefulWidget {
  final String eventId;
  final AdminEventDetailSection section;

  const AdminEventDetailPage({
    super.key,
    required this.eventId,
    this.section = AdminEventDetailSection.overview,
  });

  @override
  ConsumerState<AdminEventDetailPage> createState() => _AdminEventDetailPageState();
}

class _AdminEventDetailPageState extends ConsumerState<AdminEventDetailPage> {
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _event;
  Map<String, dynamic>? _stats;
  List<dynamic> _registrations = [];
  List<dynamic> _priceLots = [];
  bool _isBusy = false;
  String _regFilter = 'all';
  final TextEditingController _regSearchCtrl = TextEditingController();

  Color get _primary => ClientConfig.primaryColor;

  Map<String, Map<String, dynamic>> get _typeMeta => {
    'graduation': {'label': 'Graduação', 'icon': Icons.military_tech_outlined, 'color': ClientConfig.primaryColor},
    'tournament': {'label': 'Torneio', 'icon': Icons.emoji_events_outlined, 'color': const Color(0xFFFFC107)},
    'seminar': {'label': 'Seminário', 'icon': Icons.school_outlined, 'color': const Color(0xFF64B5F6)},
  };

  static const Map<String, Map<String, dynamic>> _statusMeta = {
    'draft': {'label': 'Rascunho', 'color': Color(0xFF616161), 'bg': Color(0x14616161)},
    'published': {'label': 'Publicado', 'color': Color(0xFF66BB6A), 'bg': Color(0x1466BB6A)},
    'cancelled': {'label': 'Cancelado', 'color': Color(0xFFEF5350), 'bg': Color(0x14EF5350)},
    'completed': {'label': 'Concluído', 'color': Color(0xFF42A5F5), 'bg': Color(0x1442A5F5)},
  };

  static const Map<String, Map<String, dynamic>> _regStatusMeta = {
    'pending': {'label': 'Aguardando', 'color': Color(0xFFFFC107)},
    'paid': {'label': 'Pago', 'color': Color(0xFF66BB6A)},
    'confirmed': {'label': 'Confirmado', 'color': Color(0xFF66BB6A)},
    'cancelled': {'label': 'Cancelado', 'color': Color(0xFFEF5350)},
    'waitlist': {'label': 'Lista espera', 'color': Color(0xFF616161)},
    'checked_in': {'label': 'Check-in feito', 'color': Color(0xFF42A5F5)},
  };

  bool get _isOverview => widget.section == AdminEventDetailSection.overview;

  int get _registrationCountFromStats {
    if (_stats == null) return _registrations.length;
    final s = _stats!;
    return ((s['confirmed'] as num?) ?? 0).toInt() +
        ((s['pending'] as num?) ?? 0).toInt() +
        ((s['cancelled'] as num?) ?? 0).toInt() +
        ((s['checkedIn'] as num?) ?? 0).toInt();
  }

  @override
  void initState() {
    super.initState();
    _regSearchCtrl.addListener(() => setState(() {}));
    _loadData();
  }

  @override
  void dispose() {
    _regSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final futures = <Future<dynamic>>[
        client.query('events:getById', {'token': token, 'id': widget.eventId}),
      ];

      if (_isOverview) {
        futures.addAll([
          client.query('events:getEventStats', {'token': token, 'eventId': widget.eventId}),
          client.query('events:listPriceLots', {'token': token, 'eventId': widget.eventId}),
        ]);
      } else if (widget.section == AdminEventDetailSection.priceLots) {
        futures.add(client.query('events:listPriceLots', {'token': token, 'eventId': widget.eventId}));
      } else if (widget.section == AdminEventDetailSection.registrations) {
        futures.addAll([
          client.query('events:listRegistrations', {'token': token, 'eventId': widget.eventId}),
          client.query('events:listPriceLots', {'token': token, 'eventId': widget.eventId}),
        ]);
      }

      final results = await Future.wait(futures);

      if (!mounted) return;

      setState(() {
        _event = results[0] as Map<String, dynamic>?;
        var index = 1;
        if (_isOverview) {
          _stats = results[index++] as Map<String, dynamic>?;
          _priceLots = results[index] as List<dynamic>? ?? [];
        } else if (widget.section == AdminEventDetailSection.priceLots) {
          _priceLots = results[index] as List<dynamic>? ?? [];
        } else if (widget.section == AdminEventDetailSection.registrations) {
          _registrations = results[index++] as List<dynamic>? ?? [];
          _priceLots = results[index] as List<dynamic>? ?? [];
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _performAction(String action) async {
    final user = ref.read(authNotifierProvider).currentUser;
    final isRestricted = hasRestrictedAdminAccess(user);
    if (isRestricted && (action == 'cancel' || action == 'complete' || action == 'delete')) {
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: Text(_actionLabel(action), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Text(_actionMessage(action), style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => context.pop(false), child: const Text('Cancelar', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            onPressed: () => context.pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: action == 'cancel' || action == 'delete' ? Colors.red : _primary),
            child: Text(_actionLabel(action), style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;
    setState(() => _isBusy = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final mutationName = {
        'publish': 'events:publishEvent',
        'cancel': 'events:cancelEvent',
        'complete': 'events:completeEvent',
        'delete': 'events:deleteEvent',
      }[action];

      await client.mutation(mutationName!, {'token': token, 'id': widget.eventId});

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${_actionLabel(action)} concluído!'), backgroundColor: const Color(0xFF1A1A1A)),
        );
        if (action == 'delete') {
          context.pop();
        } else {
          _loadData();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  String _actionLabel(String action) {
    switch (action) {
      case 'publish': return 'Publicar';
      case 'cancel': return 'Cancelar evento';
      case 'complete': return 'Concluir';
      case 'delete': return 'Excluir';
      default: return action;
    }
  }

  String _actionMessage(String action) {
    switch (action) {
      case 'publish': return 'Publicar o evento para que os alunos possam se inscrever?';
      case 'cancel': return 'Cancelar o evento? As inscrições existentes serão canceladas.';
      case 'complete': return 'Marcar o evento como concluído?';
      case 'delete': return 'Tem certeza que deseja excluir permanentemente este evento e suas inscrições? Esta ação não pode ser desfeita.';
      default: return '';
    }
  }

  String _formatDateFull(int? ts, {int? endsAt}) {
    if (ts == null) return '—';
    final start = DateTime.fromMillisecondsSinceEpoch(ts);
    final weekdays = ['Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado', 'Domingo'];
    final months = ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez'];
    final day = weekdays[start.weekday - 1];
    final dateStr = '$day, ${start.day} de ${months[start.month - 1]} de ${start.year}';
    final timeStr = '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}';
    if (endsAt != null) {
      final end = DateTime.fromMillisecondsSinceEpoch(endsAt);
      final endTime = '${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}';
      return '$dateStr · $timeStr – $endTime';
    }
    return '$dateStr · $timeStr';
  }

  @override
  Widget build(BuildContext context) {
    if (!_isOverview) {
      return Scaffold(
        backgroundColor: const Color(0xFF000000),
        appBar: AppBar(
          backgroundColor: const Color(0xFF000000),
          foregroundColor: Colors.white,
          elevation: 0,
          title: Text(
            _sectionTitle(),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
        ),
        body: _isLoading
            ? Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(_primary)))
            : _error != null
                ? _buildError()
                : _buildSectionContent(),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(_primary)))
          : _error != null
              ? _buildError()
              : _buildContent(),
    );
  }

  String _sectionTitle() {
    switch (widget.section) {
      case AdminEventDetailSection.priceLots:
        return 'Lotes de preço';
      case AdminEventDetailSection.registrations:
        return 'Inscritos';
      case AdminEventDetailSection.bracket:
        return 'Chaveamento';
      case AdminEventDetailSection.overview:
        return 'Evento';
    }
  }

  Widget _buildSectionContent() {
    if (_event == null) {
      return const Center(child: Text('Evento não encontrado.', style: TextStyle(color: Colors.white54)));
    }

    return RefreshIndicator(
      color: _primary,
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        children: [
          if (_event?['title'] != null) ...[
            Text(
              _event!['title'] as String,
              style: const TextStyle(color: Colors.white54, fontSize: 13),
            ),
            const SizedBox(height: 16),
          ],
          switch (widget.section) {
            AdminEventDetailSection.priceLots => _buildPriceLotsSection(),
            AdminEventDetailSection.registrations => _buildRegistrationsSection(),
            AdminEventDetailSection.bracket => AdminEventBracketSection(eventId: widget.eventId, primary: _primary),
            AdminEventDetailSection.overview => const SizedBox.shrink(),
          },
        ],
      ),
    );
  }

  void _openSection(AdminEventDetailSection section) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => AdminEventDetailPage(eventId: widget.eventId, section: section),
          ),
        )
        .then((_) => _loadData());
  }

  Widget _buildSectionNavCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: _primary, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: const TextStyle(color: Colors.white38, fontSize: 12)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white38, size: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildManagementLinks() {
    final isTournament = _event?['type'] == 'tournament';
    final lotsLabel = _priceLots.isEmpty
        ? 'Nenhum lote cadastrado'
        : '${_priceLots.length} lote${_priceLots.length == 1 ? '' : 's'} configurado${_priceLots.length == 1 ? '' : 's'}';
    final regCount = _registrationCountFromStats;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'GERENCIAR',
          style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5),
        ),
        const SizedBox(height: 10),
        _buildSectionNavCard(
          title: 'Lotes de preço',
          subtitle: lotsLabel,
          icon: Icons.local_offer_outlined,
          onTap: () => _openSection(AdminEventDetailSection.priceLots),
        ),
        _buildSectionNavCard(
          title: 'Inscritos',
          subtitle: regCount == 0 ? 'Nenhum inscrito' : '$regCount inscrito${regCount == 1 ? '' : 's'}',
          icon: Icons.people_outline,
          onTap: () => _openSection(AdminEventDetailSection.registrations),
        ),
        if (isTournament)
          _buildSectionNavCard(
            title: 'Chaveamento',
            subtitle: 'Gerar chaves e registrar resultados',
            icon: Icons.emoji_events_outlined,
            onTap: () => _openSection(AdminEventDetailSection.bracket),
          ),
      ],
    );
  }

  Widget _buildContent() {
    if (_event == null) {
      return const Center(child: Text('Evento não encontrado.', style: TextStyle(color: Colors.white54)));
    }

    final event = _event!;
    final type = event['type'] as String? ?? 'seminar';
    final status = event['status'] as String? ?? 'draft';
    final typeMeta = _typeMeta[type] ?? _typeMeta['seminar']!;
    final statusMeta = _statusMeta[status] ?? _statusMeta['draft']!;
    final typeColor = typeMeta['color'] as Color;
    final typeIcon = typeMeta['icon'] as IconData;
    final statusColor = statusMeta['color'] as Color;

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          expandedHeight: event['coverUrl'] != null ? 220.0 : 0,
          pinned: true,
          backgroundColor: const Color(0xFF000000),
          leading: IconButton(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
            ),
            onPressed: () => context.pop(),
          ),
          actions: [
            if (!_isBusy) ..._buildHeaderActions(event),
          ],
          flexibleSpace: event['coverUrl'] != null
              ? FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(event['coverUrl'], fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(color: const Color(0xFF1A1A1A))),
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xFF000000)],
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : null,
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              // Badges
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: typeColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                    child: Icon(typeIcon, color: typeColor, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Text(typeMeta['label'] as String, style: TextStyle(color: typeColor, fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(statusMeta['label'] as String, style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 11)),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          event['visibility'] == 'public' ? Icons.public : Icons.lock_outline,
                          size: 11,
                          color: event['visibility'] == 'public' ? const Color(0xFF66BB6A) : Colors.white38,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          event['visibility'] == 'public' ? 'Público' : 'Interno',
                          style: TextStyle(
                            color: event['visibility'] == 'public' ? const Color(0xFF66BB6A) : Colors.white38,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Title
              Text(event['title'] ?? 'Sem título',
                  style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: -0.5)),
              if (event['description'] != null && (event['description'] as String).isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(event['description'], style: const TextStyle(color: Colors.white54, fontSize: 14, height: 1.5)),
              ],
              const SizedBox(height: 20),

              // Info grid
              _buildInfoGrid(event),
              const SizedBox(height: 20),

              // Stats
              if (_stats != null) _buildStatsCard(),
              const SizedBox(height: 24),

              _buildManagementLinks(),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoGrid(Map<String, dynamic> event) {
    final hasLots = _priceLots.isNotEmpty;
    final price = hasLots
        ? '${_priceLots.length} lote${_priceLots.length == 1 ? '' : 's'} configurado${_priceLots.length == 1 ? '' : 's'}'
        : event['priceCents'] != null && (event['priceCents'] as num) > 0
            ? 'R\$ ${((event['priceCents'] as num) / 100).toStringAsFixed(2)}'
            : 'Gratuito';
    return Column(
      children: [
        _infoTile(Icons.calendar_today_outlined, 'Quando', _formatDateFull(
          _parseTimestamp(event['startsAt']),
          endsAt: _parseTimestamp(event['endsAt']),
        )),
        if (event['location'] != null && (event['location'] as String).isNotEmpty)
          _infoTile(Icons.place_outlined, 'Onde', event['location']),
        _infoTile(
          Icons.confirmation_number_outlined,
          hasLots ? 'Lotes' : 'Preço',
          price,
          hint: hasLots
              ? _priceLots.map((l) => '${l['name']}: ${_formatCents((l['priceCents'] as num?) ?? 0)}').join(' • ')
              : (event['allowCoupons'] == true ? 'Aceita cupons' : null),
        ),
        if (event['capacity'] != null)
          _infoTile(Icons.people_outline, 'Capacidade', '${event['capacity']} vagas'),
        if (event['requiresApproval'] == true)
          _infoTile(Icons.how_to_reg_outlined, 'Aprovação', 'Requer aprovação manual'),
      ],
    );
  }

  Widget _infoTile(IconData icon, String label, String value, {String? hint}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Row(
        children: [
          Icon(icon, color: _primary, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label.toUpperCase(), style: const TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                const SizedBox(height: 3),
                Text(value, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
                if (hint != null)
                  Text(hint, style: const TextStyle(color: Colors.white38, fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsCard() {
    final stats = _stats!;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('INSCRIÇÕES', style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _statBubble('Confirmados', ((stats['confirmed'] as num?)?.toInt() ?? 0).toString(), const Color(0xFF66BB6A)),
              _statBubble('Pendentes', ((stats['pending'] as num?)?.toInt() ?? 0).toString(), const Color(0xFFFFC107)),
              _statBubble('Cancelados', ((stats['cancelled'] as num?)?.toInt() ?? 0).toString(), const Color(0xFFEF5350)),
              _statBubble('Check-in', ((stats['checkedIn'] as num?)?.toInt() ?? 0).toString(), const Color(0xFF42A5F5)),
            ],
          ),
          if (stats['totalRevenueCents'] != null && (stats['totalRevenueCents'] as num) > 0) ...[
            const Divider(color: Colors.white10, height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Receita total: ', style: TextStyle(color: Colors.white54, fontSize: 12)),
                Text(
                  'R\$ ${((stats['totalRevenueCents'] as num) / 100).toStringAsFixed(2)}',
                  style: const TextStyle(color: Color(0xFF66BB6A), fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _statBubble(String label, String value, Color color) {
    return Column(
      children: [
        Text(value, style: TextStyle(color: color, fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10)),
      ],
    );
  }

  List<Widget> _buildHeaderActions(Map<String, dynamic> event) {
    final status = event['status'] as String? ?? 'draft';
    final isRestricted = hasRestrictedAdminAccess(ref.watch(authNotifierProvider).currentUser);
    return [
      IconButton(
        tooltip: 'Editar evento',
        icon: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.edit_outlined, color: Colors.white, size: 20),
        ),
        onPressed: () => context.push('/admin/academia/eventos/formulario', extra: event).then((_) => _loadData()),
      ),
      if (status == 'draft')
        _headerIconAction(
          tooltip: 'Publicar evento',
          icon: Icons.check_circle_outline,
          color: const Color(0xFF66BB6A),
          onTap: () => _performAction('publish'),
        ),
      if (status == 'published' && !isRestricted)
        _headerIconAction(
          tooltip: 'Concluir evento',
          icon: Icons.flag_outlined,
          color: const Color(0xFF42A5F5),
          onTap: () => _performAction('complete'),
        ),
      if (!isRestricted && status != 'cancelled' && status != 'completed')
        _headerIconAction(
          tooltip: 'Cancelar evento',
          icon: Icons.cancel_outlined,
          color: const Color(0xFFEF5350),
          onTap: () => _performAction('cancel'),
        ),
      if (!isRestricted)
        _headerIconAction(
          tooltip: 'Excluir evento',
          icon: Icons.delete_forever_outlined,
          color: const Color(0xFFEF5350),
          onTap: () => _performAction('delete'),
        ),
    ];
  }

  Widget _headerIconAction({
    required String tooltip,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: _isBusy ? null : onTap,
      icon: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
    );
  }

  String _formatCents(num cents) => 'R\$ ${(cents / 100).toStringAsFixed(2)}';

  String _formatShortDate(int? ts) {
    if (ts == null) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(ts);
    const months = ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez'];
    final time = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    return '${dt.day} ${months[dt.month - 1]} ${dt.year} · $time';
  }

  String _formatLotPeriod(dynamic lot) {
    final opens = _parseTimestamp(lot['opensAt']);
    final closes = _parseTimestamp(lot['closesAt']);
    if (opens == null && closes == null) return '';
    if (opens != null && closes != null) {
      return '${_formatShortDate(opens)} → ${_formatShortDate(closes)}';
    }
    if (opens != null) return 'A partir de ${_formatShortDate(opens)}';
    return 'Até ${_formatShortDate(closes)}';
  }

  Widget _buildPriceLotsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'LOTES DE PREÇO (${_priceLots.length})',
              style: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5),
            ),
            if (!_isBusy)
              GestureDetector(
                onTap: () => _showPriceLotDialog(),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, size: 16, color: _primary),
                      const SizedBox(width: 6),
                      Text('Novo lote', style: TextStyle(color: _primary, fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (_priceLots.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
            ),
            child: const Center(
              child: Text(
                'Nenhum lote cadastrado. Crie lotes para dividir o valor do campeonato.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white38, fontSize: 13),
              ),
            ),
          )
        else
          ..._priceLots.map((lot) => _buildPriceLotCard(lot)),
      ],
    );
  }

  Widget _buildPriceLotCard(dynamic lot) {
    final name = lot['name'] as String? ?? 'Lote';
    final priceCents = (lot['priceCents'] as num?) ?? 0;
    final assigned = (lot['assignedCount'] as num?)?.toInt() ?? 0;
    final maxReg = lot['maxRegistrations'] as num?;
    final status = lot['status'] as String? ?? 'active';
    final isActive = status == 'active';
    final isFull = maxReg != null && assigned >= maxReg.toInt();
    final period = _formatLotPeriod(lot);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isActive ? _primary.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: _primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.local_offer_outlined, color: _primary, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 2),
                Text(
                  '${_formatCents(priceCents)}${maxReg != null ? ' • $assigned/${maxReg.toInt()} vagas' : ' • $assigned inscrito${assigned == 1 ? '' : 's'}'}',
                  style: TextStyle(color: _primary.withValues(alpha: 0.85), fontSize: 11, fontWeight: FontWeight.w500),
                ),
                if (period.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.event_outlined, size: 11, color: Colors.white38),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          period,
                          style: const TextStyle(color: Colors.white38, fontSize: 10, height: 1.3),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: (isFull ? Colors.redAccent : isActive ? const Color(0xFF66BB6A) : Colors.white38).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              isFull ? 'Esgotado' : isActive ? 'Ativo' : 'Fechado',
              style: TextStyle(
                color: isFull ? Colors.redAccent : isActive ? const Color(0xFF66BB6A) : Colors.white38,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            onPressed: _isBusy ? null : () => _showPriceLotDialog(lot: lot),
            icon: const Icon(Icons.edit_outlined, color: Colors.white38, size: 18),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          IconButton(
            onPressed: _isBusy ? null : () => _deletePriceLot(lot),
            icon: Icon(Icons.delete_outline, color: Colors.red.shade300, size: 18),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ),
    );
  }

  Future<void> _showPriceLotDialog({dynamic lot}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _PriceLotFormDialog(eventId: widget.eventId, lot: lot),
    );
    if (saved == true) _loadData();
  }

  Future<void> _deletePriceLot(dynamic lot) async {
    final lotId = lot['_id'] as String?;
    if (lotId == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Excluir lote', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Text(
          'Deseja excluir o lote "${lot['name']}"? Esta ação não pode ser desfeita.',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Excluir', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('events:deletePriceLot', {'token': token, 'lotId': lotId});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lote excluído.'), backgroundColor: Color(0xFF1A1A1A)),
        );
        _loadData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _showAssignLotDialog(dynamic reg) async {
    if (_priceLots.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Crie um lote antes de atribuir.'), backgroundColor: Colors.orange),
      );
      return;
    }

    final student = reg['student'] as Map<String, dynamic>?;
    final studentName = student?['name'] ?? 'Aluno';
    String? selectedLotId = reg['priceLotId'] as String?;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text('Atribuir lote — $studentName', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
          content: DropdownButtonFormField<String?>(
            value: selectedLotId,
            dropdownColor: const Color(0xFF2A2A2A),
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'LOTE',
              labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.05),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            ),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Sem lote', style: TextStyle(color: Colors.white54))),
              ..._priceLots.map((lot) {
                final id = lot['_id'] as String;
                final price = _formatCents((lot['priceCents'] as num?) ?? 0);
                return DropdownMenuItem<String?>(
                  value: id,
                  child: Text('${lot['name']} — $price', overflow: TextOverflow.ellipsis),
                );
              }),
            ],
            onChanged: (val) => setDialogState(() => selectedLotId = val),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar', style: TextStyle(color: Colors.white54))),
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: _primary),
              child: const Text('Salvar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('events:assignRegistrationLot', {
        'token': token,
        'registrationId': reg['_id'],
        if (selectedLotId != null) 'priceLotId': selectedLotId,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lote atribuído.'), backgroundColor: Color(0xFF1A1A1A)),
        );
        _loadData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _markRegistrationPaid(dynamic reg) async {
    final student = reg['student'] as Map<String, dynamic>?;
    final studentName = student?['name'] ?? 'Aluno';
    final priceLot = reg['priceLot'] as Map<String, dynamic>?;
    final hasLot = priceLot != null;
    final eventPrice = (_event?['priceCents'] as num?) ?? 0;
    if (!hasLot && eventPrice <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Atribua um lote com valor antes de marcar como pago.'), backgroundColor: Colors.orange),
      );
      return;
    }

    final lotPrice = hasLot ? _formatCents((priceLot['priceCents'] as num?) ?? 0) : _formatCents(eventPrice);

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Confirmar pagamento', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Text(
          'Marcar a inscrição de $studentName como paga no valor de $lotPrice?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF66BB6A)),
            child: const Text('Marcar como pago', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('events:markRegistrationPaid', {
        'token': token,
        'registrationId': reg['_id'],
        'paymentMethod': 'cash',
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pagamento registrado.'), backgroundColor: Color(0xFF1A1A1A)),
        );
        _loadData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Widget _buildRegistrationsSection() {
    final status = _event?['status'] as String? ?? 'draft';
    final canAddStudent = status != 'cancelled' && status != 'completed';
    final eventType = _event?['type'] as String?;
    final filtered = _filteredRegistrations(eventType);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _regSearchCtrl.text.trim().isNotEmpty || _regFilter != 'all'
                  ? 'INSCRITOS (${filtered.length}/${_registrations.length})'
                  : 'INSCRITOS (${_registrations.length})',
              style: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5),
            ),
            if (canAddStudent && !_isBusy)
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'existing') _showAddStudentDialog();
                  if (value == 'external') _showAddExternalRegistrationDialog();
                },
                color: const Color(0xFF1E1E1E),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                offset: const Offset(0, 36),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, size: 16, color: _primary),
                      const SizedBox(width: 6),
                      Text('Adicionar', style: TextStyle(color: _primary, fontSize: 12, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 4),
                      Icon(Icons.arrow_drop_down, size: 16, color: _primary),
                    ],
                  ),
                ),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'existing',
                    child: Row(
                      children: [
                        Icon(Icons.person_search_outlined, size: 18, color: _primary),
                        const SizedBox(width: 10),
                        const Text('Aluno da CT', style: TextStyle(color: Colors.white70, fontSize: 13)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'external',
                    child: Row(
                      children: [
                        Icon(Icons.person_add_outlined, size: 18, color: _primary),
                        const SizedBox(width: 10),
                        const Text('Inscrito Externo', style: TextStyle(color: Colors.white70, fontSize: 13)),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
        if (_registrations.isNotEmpty) ...[
          const SizedBox(height: 10),
          TextField(
            controller: _regSearchCtrl,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Buscar inscrito por nome, e-mail, faixa...',
              hintStyle: const TextStyle(color: Colors.white30, fontSize: 13),
              prefixIcon: Icon(Icons.search, color: _primary.withValues(alpha: 0.8), size: 20),
              suffixIcon: _regSearchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close, color: Colors.white38, size: 18),
                      onPressed: () => _regSearchCtrl.clear(),
                    )
                  : null,
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.04),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: _primary.withValues(alpha: 0.5)),
              ),
            ),
          ),
        ],
        if (_registrations.length > 3) ...[
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _regFilterChip('Todos', 'all'),
                _regFilterChip('Pendentes', 'pending'),
                _regFilterChip('Incompletos', 'incomplete'),
                _regFilterChip('Pagos', 'paid'),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (_registrations.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
            ),
            child: const Center(
              child: Text('Nenhuma inscrição ainda.', style: TextStyle(color: Colors.white38, fontSize: 13)),
            ),
          )
        else if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
            ),
            child: Center(
              child: Text(
                _regSearchCtrl.text.trim().isNotEmpty
                    ? 'Nenhum inscrito encontrado para "${_regSearchCtrl.text.trim()}".'
                    : 'Nenhum inscrito neste filtro.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white38, fontSize: 13),
              ),
            ),
          )
        else
          ...filtered.map((reg) => _buildRegCard(reg, eventType)),
      ],
    );
  }

  List<dynamic> _filteredRegistrations(String? eventType) {
    return _registrations.where((reg) {
      if (!_matchesRegFilter(reg, eventType)) return false;
      return _matchesRegSearch(reg, _regSearchCtrl.text);
    }).toList();
  }

  bool _matchesRegFilter(dynamic reg, String? eventType) {
    if (_regFilter == 'all') return true;
    final isPaid = reg['isPaid'] == true;
    final missing = _getRegistrationMissingFields(reg, eventType: eventType);
    final regStatus = reg['status'] as String? ?? 'pending';
    switch (_regFilter) {
      case 'paid':
        return isPaid;
      case 'incomplete':
        return missing.isNotEmpty;
      case 'pending':
        return !isPaid && regStatus != 'cancelled';
      default:
        return true;
    }
  }

  bool _matchesRegSearch(dynamic reg, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;

    final student = reg['student'] as Map<String, dynamic>?;
    final lot = reg['priceLot'] as Map<String, dynamic>?;
    final haystack = [
      student?['name'],
      student?['email'],
      student?['phone'],
      reg['belt'],
      reg['academy'],
      reg['weight'],
      reg['modality'],
      reg['notes'],
      lot?['name'],
    ].whereType<String>().join(' ').toLowerCase();

    final words = q.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    return words.every((word) => haystack.contains(word));
  }

  Widget _regFilterChip(String label, String value) {
    final selected = _regFilter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => _regFilter = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? _primary.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? _primary.withValues(alpha: 0.45) : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? _primary : Colors.white54,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRegInfoChip(String label, Color color, {IconData? icon}) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 4),
          ],
          Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  void _showRegActionsSheet(
    dynamic reg,
    String name,
    List<String> missingFields,
    bool isPaid,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF141414),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              _regActionTile(
                icon: Icons.edit_outlined,
                label: 'Editar inscrição',
                color: Colors.white70,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showEditRegistrationDialog(reg);
                },
              ),
              _regActionTile(
                icon: Icons.layers_outlined,
                label: 'Atribuir lote',
                color: _primary,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showAssignLotDialog(reg);
                },
              ),
              if (!isPaid)
                _regActionTile(
                  icon: Icons.payments_outlined,
                  label: 'Marcar como pago',
                  color: const Color(0xFF66BB6A),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _markRegistrationPaid(reg);
                  },
                ),
              if (missingFields.isNotEmpty)
                _regActionTile(
                  icon: Icons.warning_amber_rounded,
                  label: 'Ver pendências (${missingFields.length})',
                  color: Colors.orangeAccent,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showMissingFieldsDialog(name, missingFields, reg);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _regActionTile({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(label, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500)),
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  Widget _buildRegCard(dynamic reg, String? eventType) {
    final status = reg['status'] as String? ?? 'pending';
    final statusMeta = _regStatusMeta[status] ?? _regStatusMeta['pending']!;
    final statusColor = statusMeta['color'] as Color;
    final student = reg['student'] as Map<String, dynamic>?;
    final name = student?['name'] ?? 'Externo';
    final email = student?['email'] ?? '';
    final avatarUrl = student?['avatarUrl'] as String?;
    final missingFields = _getRegistrationMissingFields(reg, eventType: eventType);
    final priceLot = reg['priceLot'] as Map<String, dynamic>?;
    final isPaid = reg['isPaid'] == true;

    final belt = reg['belt'] as String? ?? '';
    final academy = reg['academy'] as String? ?? '';
    final weight = reg['weight'] as String? ?? '';
    final modality = reg['modality'] as String? ?? '';
    final notes = reg['notes'] as String? ?? '';

    final chips = <Widget>[
      _buildRegInfoChip(
        priceLot != null ? '${priceLot['name']} · ${_formatCents((priceLot['priceCents'] as num?) ?? 0)}' : 'Sem lote',
        priceLot != null ? _primary : Colors.white38,
        icon: Icons.local_offer_outlined,
      ),
      _buildRegInfoChip(
        isPaid ? 'Pago' : 'Pendente',
        isPaid ? const Color(0xFF66BB6A) : Colors.orangeAccent,
        icon: isPaid ? Icons.check_circle_outline : Icons.schedule,
      ),
      _buildRegInfoChip(statusMeta['label'] as String, statusColor),
      if (belt.isNotEmpty) _buildRegInfoChip('Faixa $belt', _primary, icon: Icons.military_tech_outlined),
      if (weight.isNotEmpty) _buildRegInfoChip('$weight kg', const Color(0xFF64B5F6), icon: Icons.monitor_weight_outlined),
      if (modality.isNotEmpty) _buildRegInfoChip(modality, const Color(0xFFBA68C8), icon: Icons.sports_martial_arts),
      if (academy.isNotEmpty) _buildRegInfoChip(academy, Colors.white54, icon: Icons.groups_outlined),
    ];

    final hasIncomplete = missingFields.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasIncomplete
              ? Colors.orangeAccent.withValues(alpha: 0.28)
              : Colors.white.withValues(alpha: 0.06),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showEditRegistrationDialog(reg),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: _primary.withValues(alpha: 0.12),
                          backgroundImage: avatarUrl != null ? NetworkImage(avatarUrl) : null,
                          child: avatarUrl == null
                              ? Text(
                                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                                  style: TextStyle(color: _primary, fontWeight: FontWeight.bold, fontSize: 16),
                                )
                              : null,
                        ),
                        if (hasIncomplete)
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: Colors.orangeAccent,
                                shape: BoxShape.circle,
                                border: Border.all(color: const Color(0xFF141414), width: 2),
                              ),
                              child: const Icon(Icons.priority_high, size: 10, color: Colors.black),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (email.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              email,
                              style: const TextStyle(color: Colors.white38, fontSize: 11),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => _showRegActionsSheet(reg, name, missingFields, isPaid),
                      icon: const Icon(Icons.more_horiz, color: Colors.white54),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      tooltip: 'Ações',
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: chips),
                ),
                if (notes.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    notes,
                    style: const TextStyle(color: Colors.white54, fontSize: 11, fontStyle: FontStyle.italic, height: 1.3),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showMissingFieldsDialog(String studentName, List<String> missingFields, dynamic reg) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent, size: 22),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Cadastro incompleto',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$studentName está com as seguintes informações pendentes:',
              style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 14),
            ...missingFields.map(
              (field) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 5),
                      child: Icon(Icons.circle, size: 6, color: Colors.orangeAccent),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(field, style: const TextStyle(color: Colors.white, fontSize: 13)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Fechar', style: TextStyle(color: Colors.white54)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _showEditRegistrationDialog(reg);
            },
            child: Text('Completar cadastro', style: TextStyle(color: _primary, fontWeight: FontWeight.bold)),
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
            const Icon(Icons.cloud_off_outlined, color: Colors.redAccent, size: 48),
            const SizedBox(height: 16),
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54)),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _loadData,
              style: ElevatedButton.styleFrom(backgroundColor: _primary),
              child: const Text('Tentar Novamente', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddStudentDialog() async {
    final success = await showDialog<bool>(
      context: context,
      builder: (context) => _AddStudentDialog(eventId: widget.eventId),
    );
    if (success == true) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Aluno adicionado com sucesso!'), backgroundColor: Colors.green),
        );
        await _loadData();
      }
    }
  }

  Future<void> _showAddExternalRegistrationDialog() async {
    final success = await showDialog<bool>(
      context: context,
      builder: (context) => _AddExternalRegistrationDialog(eventId: widget.eventId),
    );
    if (success == true) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Inscrito adicionado com sucesso!'), backgroundColor: Colors.green),
        );
        await _loadData();
      }
    }
  }

  Future<void> _showEditRegistrationDialog(dynamic reg) async {
    final result = await showDialog<dynamic>(
      context: context,
      builder: (context) => _EditRegistrationDialog(registration: reg as Map<String, dynamic>),
    );
    if (result == true || result == 'deleted') {
      if (mounted) {
        final msg = result == 'deleted' ? 'Inscrição excluída com sucesso!' : 'Inscrição atualizada com sucesso!';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: result == 'deleted' ? Colors.red.shade700 : Colors.green),
        );
        await _loadData();
      }
    }
  }
}

class _AddStudentDialog extends ConsumerStatefulWidget {
  final String eventId;
  const _AddStudentDialog({required this.eventId});

  @override
  ConsumerState<_AddStudentDialog> createState() => _AddStudentDialogState();
}

class _AddStudentDialogState extends ConsumerState<_AddStudentDialog> {
  bool _isLoading = true;
  String? _error;
  List<dynamic> _students = [];
  List<dynamic> _filteredStudents = [];
  Map<String, dynamic>? _selectedStudent;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  Future<void> _loadStudents() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final data = await client.query('members:listAllActiveStudents', {'token': token});
      if (!mounted) return;
      setState(() {
        _students = data as List<dynamic>? ?? [];
        _filteredStudents = _students;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  void _filterStudents(String query) {
    setState(() {
      if (query.trim().isEmpty) {
        _filteredStudents = _students;
      } else {
        final q = query.toLowerCase().trim();
        _filteredStudents = _students.where((s) {
          final name = (s['name'] as String? ?? '').toLowerCase();
          final email = (s['email'] as String? ?? '').toLowerCase();
          return name.contains(q) || email.contains(q);
        }).toList();
      }
    });
  }

  Future<void> _addStudent() async {
    if (_selectedStudent == null) return;
    setState(() => _isSaving = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('events:registerStudentByAdmin', {
        'token': token,
        'eventId': widget.eventId,
        'studentId': _selectedStudent!['_id'],
      });

      if (!mounted) return;
      context.pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1A1A1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Adicionar Aluno', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      content: SizedBox(
        width: double.maxFinite,
        height: 350,
        child: Column(
          children: [
            TextField(
              onChanged: _filterStudents,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Buscar por nome ou e-mail...',
                hintStyle: const TextStyle(color: Colors.white30),
                prefixIcon: const Icon(Icons.search, color: Colors.white54, size: 20),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.05),
                contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _isLoading
                  ? Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor)))
                  : _error != null
                      ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent, fontSize: 13), textAlign: TextAlign.center))
                      : _filteredStudents.isEmpty
                          ? const Center(child: Text('Nenhum aluno encontrado.', style: TextStyle(color: Colors.white30, fontSize: 13)))
                          : ListView.builder(
                              itemCount: _filteredStudents.length,
                              itemBuilder: (context, index) {
                                final s = _filteredStudents[index];
                                final isSelected = _selectedStudent?['_id'] == s['_id'];
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  decoration: BoxDecoration(
                                    color: isSelected ? ClientConfig.primaryColor.withValues(alpha: 0.15) : Colors.transparent,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected ? ClientConfig.primaryColor : Colors.white.withValues(alpha: 0.05),
                                    ),
                                  ),
                                  child: Material(color: Colors.transparent, child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                                    leading: CircleAvatar(
                                      radius: 16,
                                      backgroundColor: ClientConfig.primaryColor.withValues(alpha: 0.1),
                                      backgroundImage: s['avatarUrl'] != null ? NetworkImage(s['avatarUrl'] as String) : null,
                                      child: s['avatarUrl'] == null
                                          ? Text(
                                              (s['name'] as String? ?? '').isNotEmpty ? (s['name'] as String)[0].toUpperCase() : '?',
                                              style: TextStyle(color: ClientConfig.primaryColor, fontWeight: FontWeight.bold, fontSize: 12),
                                            )
                                          : null,
                                    ),
                                    title: Text(
                                      s['name'] ?? 'Sem nome',
                                      style: TextStyle(
                                        color: isSelected ? Colors.white : Colors.white70,
                                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                        fontSize: 13,
                                      ),
                                    ),
                                    subtitle: s['email'] != null && (s['email'] as String).isNotEmpty
                                        ? Text(s['email'], style: const TextStyle(color: Colors.white30, fontSize: 11))
                                        : null,
                                    onTap: () {
                                      setState(() {
                                        _selectedStudent = s;
                                      });
                                    },
                                  )),
                                );
                              },
                            ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => context.pop(),
          child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
        ),
        ElevatedButton(
          onPressed: _selectedStudent == null || _isSaving ? null : _addStudent,
          style: ElevatedButton.styleFrom(
            backgroundColor: ClientConfig.primaryColor,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: _isSaving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(Colors.white)))
              : const Text('Adicionar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}

int? _parseTimestamp(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? double.tryParse(value)?.toInt();
  return null;
}

bool _isFieldEmpty(dynamic value) {
  if (value == null) return true;
  return value.toString().trim().isEmpty;
}

List<String> _getRegistrationMissingFields(dynamic reg, {String? eventType}) {
  final missing = <String>[];
  final student = reg['student'] as Map<String, dynamic>?;

  final phone = student?['phone']?.toString() ?? '';
  final whatsapp = student?['whatsapp']?.toString() ?? '';
  if (phone.trim().isEmpty && whatsapp.trim().isEmpty) {
    missing.add('Telefone / WhatsApp');
  }

  if (_isFieldEmpty(reg['weight'])) missing.add('Peso');
  if (_isFieldEmpty(reg['belt'])) missing.add('Faixa');
  if (_isFieldEmpty(reg['modality'])) missing.add('Modalidade');
  if (_isFieldEmpty(reg['academy'])) missing.add('Academia / Equipe');

  final avatarUrl = student?['avatarUrl']?.toString() ?? '';
  if (avatarUrl.trim().isEmpty) missing.add('Foto de perfil');

  if (eventType == 'tournament' && _isFieldEmpty(student?['birthDate'])) {
    missing.add('Data de nascimento');
  }

  return missing;
}

// ─── Dialog: Adicionar Inscrito Externo ──────────────────────────────────────

class _AddExternalRegistrationDialog extends ConsumerStatefulWidget {
  final String eventId;
  const _AddExternalRegistrationDialog({required this.eventId});

  @override
  ConsumerState<_AddExternalRegistrationDialog> createState() =>
      _AddExternalRegistrationDialogState();
}

class _AddExternalRegistrationDialogState
    extends ConsumerState<_AddExternalRegistrationDialog> {
  final _nomeController = TextEditingController();
  final _emailController = TextEditingController();
  final _telefoneController = TextEditingController();
  final _academiaController = TextEditingController();
  final _pesoController = TextEditingController();
  final _observacoesController = TextEditingController();

  String _faixa = '';
  String _modalidade = '';
  bool _isSaving = false;

  // Foto de perfil
  String? _avatarUrl;
  String? _imageStorageId;
  bool _isUploading = false;

  static const _faixas = ['Branca', 'Cinza', 'Amarela', 'Azul', 'Roxa', 'Marrom', 'Preta'];
  static const _modalidades = [
    'Gi — Adulto Masculino',
    'Gi — Adulto Feminino',
    'Gi — Juvenil Masculino',
    'Gi — Juvenil Feminino',
    'No-Gi — Adulto Masculino',
    'No-Gi — Adulto Feminino',
    'No-Gi — Juvenil Masculino',
    'No-Gi — Juvenil Feminino',
    'Absoluto Gi Masculino',
    'Absoluto Gi Feminino',
    'Absoluto No-Gi Masculino',
    'Absoluto No-Gi Feminino',
  ];

  @override
  void dispose() {
    _nomeController.dispose();
    _emailController.dispose();
    _telefoneController.dispose();
    _academiaController.dispose();
    _pesoController.dispose();
    _observacoesController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadImage() async {
    final scaffoldMsg = ScaffoldMessenger.of(context);
    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      useRootNavigator: true,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            const ListTile(title: Text('Foto de Perfil', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
            ListTile(
              leading: Icon(Icons.photo_library_outlined, color: ClientConfig.primaryColor),
              title: const Text('Escolher da Galeria', style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
            ListTile(
              leading: Icon(Icons.camera_alt_outlined, color: ClientConfig.primaryColor),
              title: const Text('Tirar Foto', style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null) return;

    final XFile? image = await ImagePicker().pickImage(source: source, maxWidth: 800, maxHeight: 800, imageQuality: 85);
    if (image == null) return;

    setState(() => _isUploading = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final postUrl = await client.mutation('auth:generateUploadUrl', {'token': token});
      final bytes = await image.readAsBytes();
      final uploadResponse = await http.post(Uri.parse(postUrl), headers: {'Content-Type': 'image/jpeg'}, body: bytes);
      if (uploadResponse.statusCode != 200) throw Exception('Erro ao enviar imagem.');

      final responseData = jsonDecode(uploadResponse.body);
      final storageId = responseData['storageId'];
      final baseUrl = postUrl.replaceAll('/api/convex_upload', '');

      setState(() {
        _imageStorageId = storageId;
        _avatarUrl = '$baseUrl/uploads/$storageId';
        _isUploading = false;
      });
    } catch (e) {
      setState(() => _isUploading = false);
      scaffoldMsg.showSnackBar(SnackBar(content: Text('Erro no upload: $e'), backgroundColor: Colors.red.shade900));
    }
  }

  Future<void> _save() async {
    final nome = _nomeController.text.trim();
    if (nome.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nome é obrigatório.'), backgroundColor: Colors.orange),
      );
      return;
    }
    final email = _emailController.text.trim();
    if (email.isNotEmpty && !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe um e-mail válido ou deixe em branco.'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('events:addRegistrationByAdmin', {
        'token': token,
        'eventId': widget.eventId,
        'nome': nome,
        if (email.isNotEmpty) 'email': email,
        if (_telefoneController.text.trim().isNotEmpty) 'telefone': _telefoneController.text.trim(),
        if (_academiaController.text.trim().isNotEmpty) 'academia': _academiaController.text.trim(),
        if (_faixa.isNotEmpty) 'faixa': _faixa,
        if (_modalidade.isNotEmpty) 'modalidade': _modalidade,
        if (_pesoController.text.trim().isNotEmpty) 'peso': _pesoController.text.trim(),
        if (_observacoesController.text.trim().isNotEmpty) 'observacoes': _observacoesController.text.trim(),
        if (_imageStorageId != null) 'imageStorageId': _imageStorageId,
      });

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1A1A1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(Icons.person_add_outlined, color: ClientConfig.primaryColor, size: 20),
          const SizedBox(width: 10),
          const Text('Novo Inscrito', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
        ],
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Avatar ──────────────────────────────────────────────────────
              Center(
                child: GestureDetector(
                  onTap: _isSaving || _isUploading ? null : _pickAndUploadImage,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircleAvatar(
                        radius: 38,
                        backgroundColor: Colors.grey.shade900,
                        backgroundImage: _avatarUrl != null ? NetworkImage(_avatarUrl!) : null,
                        child: _avatarUrl == null
                            ? const Icon(Icons.person, size: 38, color: Colors.white24)
                            : null,
                      ),
                      if (_isUploading)
                        Container(
                          width: 76, height: 76,
                          decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                          child: const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(Colors.white)))),
                        )
                      else
                        Positioned(
                          bottom: 0, right: 0,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(color: ClientConfig.primaryColor, shape: BoxShape.circle),
                            child: const Icon(Icons.camera_alt, size: 13, color: Colors.white),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const Center(child: Text('Foto (opcional)', style: TextStyle(color: Colors.white30, fontSize: 10))),
              const SizedBox(height: 16),

              // ── Dados do Atleta ──────────────────────────────────────────────
              _sectionLabel('DADOS DO ATLETA'),
              const SizedBox(height: 10),
              _buildTextField('Nome completo *', _nomeController),
              const SizedBox(height: 10),
              _buildTextField('E-mail (opcional)', _emailController, keyboardType: TextInputType.emailAddress),
              const SizedBox(height: 10),
              _buildTextField('Telefone / WhatsApp (opcional)', _telefoneController, keyboardType: TextInputType.phone),
              const SizedBox(height: 16),

              // ── Dados da Inscrição ───────────────────────────────────────────
              _sectionLabel('DADOS DA INSCRIÇÃO'),
              const SizedBox(height: 10),
              _buildTextField('Academia / Equipe (opcional)', _academiaController),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _buildDropdown('Faixa', _faixas, _faixa, (v) => setState(() => _faixa = v ?? ''))),
                  const SizedBox(width: 10),
                  Expanded(child: _buildTextField('Peso (kg)', _pesoController, keyboardType: TextInputType.number)),
                ],
              ),
              const SizedBox(height: 10),
              _buildDropdown('Modalidade / Categoria', _modalidades, _modalidade, (v) => setState(() => _modalidade = v ?? '')),
              const SizedBox(height: 10),
              _buildTextField('Observações (opcional)', _observacoesController, maxLines: 2),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
        ),
        ElevatedButton.icon(
          onPressed: _isSaving ? null : _save,
          icon: _isSaving
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(Colors.white)))
              : const Icon(Icons.check, size: 16, color: Colors.white),
          label: const Text('Adicionar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          style: ElevatedButton.styleFrom(
            backgroundColor: ClientConfig.primaryColor,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ],
    );
  }

  Widget _sectionLabel(String text) => Text(
        text,
        style: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5),
      );

  Widget _buildTextField(String label, TextEditingController controller, {TextInputType? keyboardType, int maxLines = 1}) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        labelText: label.toUpperCase(),
        labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }

  Widget _buildDropdown(String label, List<String> options, String value, ValueChanged<String?> onChanged) {
    return DropdownButtonFormField<String>(
      value: value.isEmpty ? null : value,
      dropdownColor: const Color(0xFF2A2A2A),
      style: const TextStyle(color: Colors.white, fontSize: 14),
      hint: Text(label, style: const TextStyle(color: Colors.white38, fontSize: 13)),
      decoration: InputDecoration(
        labelText: label.toUpperCase(),
        labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      items: options.map((o) => DropdownMenuItem(value: o, child: Text(o, overflow: TextOverflow.ellipsis))).toList(),
      onChanged: onChanged,
    );
  }
}

class _EditRegistrationDialog extends ConsumerStatefulWidget {
  final Map<String, dynamic> registration;
  const _EditRegistrationDialog({required this.registration});

  @override
  ConsumerState<_EditRegistrationDialog> createState() => _EditRegistrationDialogState();
}

class _EditRegistrationDialogState extends ConsumerState<_EditRegistrationDialog> {
  late String _status;
  late TextEditingController _beltController;
  late TextEditingController _academyController;
  late TextEditingController _weightController;
  late TextEditingController _modalityController;
  late TextEditingController _notesController;
  bool _isSaving = false;

  String? _currentAvatarUrl;
  String? _newImageStorageId;
  bool _isUploading = false;

  static const _editRegistrationStatuses = [
    'pending',
    'paid',
    'confirmed',
    'cancelled',
    'checked_in',
    'waitlist',
  ];

  @override
  void initState() {
    super.initState();
    final rawStatus = widget.registration['status'] as String? ?? 'pending';
    _status = _editRegistrationStatuses.contains(rawStatus) ? rawStatus : 'pending';
    _beltController = TextEditingController(text: widget.registration['belt'] ?? '');
    _academyController = TextEditingController(text: widget.registration['academy'] ?? '');
    _weightController = TextEditingController(text: widget.registration['weight'] ?? '');
    _modalityController = TextEditingController(text: widget.registration['modality'] ?? '');
    _notesController = TextEditingController(text: widget.registration['notes'] ?? '');

    final student = widget.registration['student'] as Map<String, dynamic>?;
    _currentAvatarUrl = student?['avatarUrl'];
  }

  @override
  void dispose() {
    _beltController.dispose();
    _academyController.dispose();
    _weightController.dispose();
    _modalityController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadImage() async {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final ImagePicker picker = ImagePicker();

    final ImageSource? source = await showModalBottomSheet<ImageSource>(
      context: context,
      useRootNavigator: true,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              const ListTile(
                title: Text(
                  'Alterar Foto de Perfil',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
              ListTile(
                leading: Icon(Icons.photo_library_outlined, color: ClientConfig.primaryColor),
                title: const Text('Escolher da Galeria', style: TextStyle(color: Colors.white)),
                onTap: () => Navigator.of(context).pop(ImageSource.gallery),
              ),
              ListTile(
                leading: Icon(Icons.camera_alt_outlined, color: ClientConfig.primaryColor),
                title: const Text('Tirar Foto', style: TextStyle(color: Colors.white)),
                onTap: () => Navigator.of(context).pop(ImageSource.camera),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );

    if (source == null) return;

    final XFile? image = await picker.pickImage(
      source: source,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (image == null) return;

    setState(() {
      _isUploading = true;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final postUrl = await client.mutation('auth:generateUploadUrl', {
        'token': token,
      });

      final bytes = await image.readAsBytes();
      final uploadResponse = await http.post(
        Uri.parse(postUrl),
        headers: {'Content-Type': 'image/jpeg'},
        body: bytes,
      );

      if (uploadResponse.statusCode != 200) {
        throw Exception('Erro ao enviar imagem ao servidor.');
      }

      final responseData = jsonDecode(uploadResponse.body);
      final storageId = responseData['storageId'];

      final baseUrl = postUrl.replaceAll('/api/convex_upload', '');
      final newAvatarUrl = '$baseUrl/uploads/$storageId';

      setState(() {
        _newImageStorageId = storageId;
        _currentAvatarUrl = newAvatarUrl;
        _isUploading = false;
      });
    } catch (e) {
      setState(() {
        _isUploading = false;
      });
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text('Erro ao fazer upload da foto: $e'),
          backgroundColor: Colors.red.shade900,
        ),
      );
    }
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final Map<String, dynamic> updateArgs = {
        'token': token,
        'registrationId': widget.registration['_id'],
        'status': _status,
        'belt': _beltController.text.trim(),
        'academy': _academyController.text.trim(),
        'weight': _weightController.text.trim(),
        'modality': _modalityController.text.trim(),
        'notes': _notesController.text.trim(),
      };
      if (_newImageStorageId != null) {
        updateArgs['imageStorageId'] = _newImageStorageId;
      }

      await client.mutation('events:updateRegistrationByAdmin', updateArgs);

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
      );
    }
  }


  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Excluir Inscrição',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Tem certeza que deseja excluir esta inscrição? Esta ação não pode ser desfeita.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Excluir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isSaving = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('events:deleteRegistrationByAdmin', {
        'token': token,
        'registrationId': widget.registration['_id'],
      });

      if (!mounted) return;
      Navigator.of(context).pop('deleted');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final student = widget.registration['student'] as Map<String, dynamic>?;
    final studentName = student?['name'] ?? 'Inscrito';

    return AlertDialog(
      backgroundColor: const Color(0xFF1A1A1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Editar Inscrição', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(height: 4),
          Text(studentName, style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ],
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Avatar Interativo
              GestureDetector(
                onTap: _isSaving || _isUploading ? null : _pickAndUploadImage,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: Colors.grey.shade900,
                      backgroundImage: _currentAvatarUrl != null && _currentAvatarUrl!.isNotEmpty
                          ? NetworkImage(_currentAvatarUrl!)
                          : null,
                      child: _currentAvatarUrl == null || _currentAvatarUrl!.isEmpty
                          ? const Icon(Icons.person, size: 40, color: Colors.white24)
                          : null,
                    ),
                    if (_isUploading)
                      Container(
                        width: 80,
                        height: 80,
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                        ),
                      )
                    else
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: ClientConfig.primaryColor,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Status Dropdown
              DropdownButtonFormField<String>(
                value: _status,
                dropdownColor: const Color(0xFF2A2A2A),
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'STATUS DA INSCRIÇÃO',
                  labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.05),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                items: const [
                  DropdownMenuItem(value: 'pending', child: Text('Aguardando Pagamento')),
                  DropdownMenuItem(value: 'paid', child: Text('Pago')),
                  DropdownMenuItem(value: 'confirmed', child: Text('Confirmado')),
                  DropdownMenuItem(value: 'cancelled', child: Text('Cancelado')),
                  DropdownMenuItem(value: 'checked_in', child: Text('Check-in Realizado')),
                  DropdownMenuItem(value: 'waitlist', child: Text('Lista de Espera')),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _status = val);
                },
              ),
              const SizedBox(height: 12),
              // Academia
              _buildTextField('Academia', _academyController),
              const SizedBox(height: 12),
              // Faixa e Peso lado a lado
              Row(
                children: [
                  Expanded(child: _buildTextField('Faixa / Graduação', _beltController)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildTextField('Peso (kg)', _weightController)),
                ],
              ),
              const SizedBox(height: 12),
              // Modalidade
              _buildTextField('Modalidade / Categoria', _modalityController),
              const SizedBox(height: 12),
              // Observações / Notas
              _buildTextField('Observações / Anotações', _notesController, maxLines: 2),
            ],
          ),
        ),
      ),
      actions: [
        // Botão Excluir (esquerda)
        IconButton(
          onPressed: _isSaving ? null : _delete,
          tooltip: 'Excluir inscrição',
          icon: Icon(Icons.delete_outline, color: Colors.red.shade400),
        ),
        const Spacer(),
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: ClientConfig.primaryColor,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: _isSaving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(Colors.white)))
              : const Text('Salvar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _buildTextField(String label, TextEditingController controller, {int maxLines = 1}) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        labelText: label.toUpperCase(),
        labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }
}

class _PriceLotFormDialog extends ConsumerStatefulWidget {
  final String eventId;
  final dynamic lot;

  const _PriceLotFormDialog({required this.eventId, this.lot});

  @override
  ConsumerState<_PriceLotFormDialog> createState() => _PriceLotFormDialogState();
}

class _PriceLotFormDialogState extends ConsumerState<_PriceLotFormDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _maxCtrl;
  late final TextEditingController _sortCtrl;
  String _status = 'active';
  DateTime? _opensAt;
  DateTime? _closesAt;
  bool _isSaving = false;

  bool get _isEditing => widget.lot != null;

  @override
  void initState() {
    super.initState();
    final lot = widget.lot;
    _nameCtrl = TextEditingController(text: lot?['name'] ?? '');
    final priceCents = (lot?['priceCents'] as num?) ?? 0;
    _priceCtrl = TextEditingController(
      text: priceCents > 0 ? (priceCents / 100).toStringAsFixed(2) : '',
    );
    _maxCtrl = TextEditingController(text: lot?['maxRegistrations']?.toString() ?? '');
    _sortCtrl = TextEditingController(text: (lot?['sortOrder'] as num?)?.toString() ?? '0');
    _status = lot?['status'] as String? ?? 'active';

    final opensTs = _parseTimestamp(lot?['opensAt']);
    if (opensTs != null) _opensAt = DateTime.fromMillisecondsSinceEpoch(opensTs);
    final closesTs = _parseTimestamp(lot?['closesAt']);
    if (closesTs != null) _closesAt = DateTime.fromMillisecondsSinceEpoch(closesTs);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _maxCtrl.dispose();
    _sortCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe o nome do lote.'), backgroundColor: Colors.orange),
      );
      return;
    }

    final price = double.tryParse(_priceCtrl.text.replaceAll(',', '.'));
    if (price == null || price < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe um preço válido.'), backgroundColor: Colors.orange),
      );
      return;
    }

    if (_opensAt != null && _closesAt != null && !_opensAt!.isBefore(_closesAt!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A data de início deve ser anterior à data de fim.'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final maxText = _maxCtrl.text.trim();
      final sortText = _sortCtrl.text.trim();

      await client.mutation('events:savePriceLot', {
        'token': token,
        'eventId': widget.eventId,
        if (_isEditing) 'lotId': widget.lot['_id'],
        'name': name,
        'priceCents': (price * 100).round(),
        'sortOrder': int.tryParse(sortText) ?? 0,
        if (maxText.isNotEmpty) 'maxRegistrations': int.parse(maxText),
        'status': _status,
        'opensAt': _opensAt?.millisecondsSinceEpoch,
        'closesAt': _closesAt?.millisecondsSinceEpoch,
      });

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade900),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF1A1A1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(Icons.local_offer_outlined, color: ClientConfig.primaryColor, size: 20),
          const SizedBox(width: 10),
          Text(
            _isEditing ? 'Editar lote' : 'Novo lote',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field('Nome do lote *', _nameCtrl, hint: 'Ex: 1º Lote, Absoluto'),
              const SizedBox(height: 10),
              _field('Preço (R\$) *', _priceCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true)),
              const SizedBox(height: 10),
              _field('Limite de vagas (opcional)', _maxCtrl, keyboardType: TextInputType.number),
              const SizedBox(height: 10),
              _field('Ordem de exibição', _sortCtrl, keyboardType: TextInputType.number),
              const SizedBox(height: 10),
              _dateTile(
                label: 'Início do lote (opcional)',
                value: _opensAt,
                onPick: () => _pickDateTime(
                  initial: _opensAt,
                  onPicked: (dt) => setState(() => _opensAt = dt),
                ),
                onClear: () => setState(() => _opensAt = null),
              ),
              const SizedBox(height: 10),
              _dateTile(
                label: 'Fim do lote (opcional)',
                value: _closesAt,
                onPick: () => _pickDateTime(
                  initial: _closesAt,
                  onPicked: (dt) => setState(() => _closesAt = dt),
                ),
                onClear: () => setState(() => _closesAt = null),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _status,
                dropdownColor: const Color(0xFF2A2A2A),
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'STATUS',
                  labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.05),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                ),
                items: const [
                  DropdownMenuItem(value: 'active', child: Text('Ativo')),
                  DropdownMenuItem(value: 'closed', child: Text('Fechado')),
                ],
                onChanged: _isSaving ? null : (val) => setState(() => _status = val ?? 'active'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _save,
          style: ElevatedButton.styleFrom(backgroundColor: ClientConfig.primaryColor),
          child: _isSaving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(Colors.white)))
              : Text(_isEditing ? 'Salvar' : 'Criar lote', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _field(String label, TextEditingController controller, {String? hint, TextInputType? keyboardType}) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        labelText: label.toUpperCase(),
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
        labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }

  Future<void> _pickDateTime({
    DateTime? initial,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final primary = ClientConfig.primaryColor;
    final date = await showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime(2040),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.dark(primary: primary, onPrimary: Colors.white, surface: const Color(0xFF1A1A1A), onSurface: Colors.white),
        ),
        child: child!,
      ),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: initial != null ? TimeOfDay.fromDateTime(initial) : const TimeOfDay(hour: 0, minute: 0),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.dark(primary: primary, onPrimary: Colors.white, surface: const Color(0xFF1A1A1A), onSurface: Colors.white),
        ),
        child: child!,
      ),
    );
    if (time == null || !mounted) return;
    onPicked(DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  String _formatDt(DateTime? dt) {
    if (dt == null) return 'Selecionar data e hora';
    const months = ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez'];
    final time = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    return '${dt.day} ${months[dt.month - 1]} ${dt.year} · $time';
  }

  Widget _dateTile({
    required String label,
    required DateTime? value,
    required VoidCallback onPick,
    required VoidCallback onClear,
  }) {
    return InkWell(
      onTap: _isSaving ? null : onPick,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_today_outlined, size: 16, color: ClientConfig.primaryColor.withValues(alpha: 0.85)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label.toUpperCase(), style: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 3),
                  Text(_formatDt(value), style: TextStyle(color: value != null ? Colors.white : Colors.white38, fontSize: 13)),
                ],
              ),
            ),
            if (value != null)
              IconButton(
                onPressed: _isSaving ? null : onClear,
                icon: const Icon(Icons.close, color: Colors.white38, size: 18),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              ),
          ],
        ),
      ),
    );
  }
}
