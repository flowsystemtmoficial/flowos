import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';
import 'package:go_router/go_router.dart';

class AdminEventDetailPage extends ConsumerStatefulWidget {
  final String eventId;
  const AdminEventDetailPage({super.key, required this.eventId});

  @override
  ConsumerState<AdminEventDetailPage> createState() => _AdminEventDetailPageState();
}

class _AdminEventDetailPageState extends ConsumerState<AdminEventDetailPage> {
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _event;
  Map<String, dynamic>? _stats;
  List<dynamic> _registrations = [];
  bool _isBusy = false;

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
    'confirmed': {'label': 'Confirmado', 'color': Color(0xFF66BB6A)},
    'cancelled': {'label': 'Cancelado', 'color': Color(0xFFEF5350)},
    'waitlist': {'label': 'Lista espera', 'color': Color(0xFF616161)},
    'checked_in': {'label': 'Check-in feito', 'color': Color(0xFF42A5F5)},
  };

  @override
  void initState() {
    super.initState();
    _loadData();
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

      final results = await Future.wait([
        client.query('events:getById', {'token': token, 'id': widget.eventId}),
        client.query('events:getEventStats', {'token': token, 'eventId': widget.eventId}),
        client.query('events:listRegistrations', {'token': token, 'eventId': widget.eventId}),
      ]);

      if (!mounted) return;

      setState(() {
        _event = results[0] as Map<String, dynamic>?;
        _stats = results[1] as Map<String, dynamic>?;
        _registrations = results[2] as List<dynamic>? ?? [];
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
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(_primary)))
          : _error != null
              ? _buildError()
              : _buildContent(),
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
            if (!_isBusy)
              IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.edit_outlined, color: Colors.white, size: 20),
                ),
                onPressed: () => context.push('/admin/academia/eventos/formulario', extra: event).then((_) => _loadData()),
              ),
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
              const SizedBox(height: 20),

              // Action buttons
              _buildActionButtons(event),
              const SizedBox(height: 24),

              // Registrations
              _buildRegistrationsSection(),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoGrid(Map<String, dynamic> event) {
    final price = event['priceCents'] != null && (event['priceCents'] as num) > 0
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
        _infoTile(Icons.confirmation_number_outlined, 'Preço', price,
            hint: event['allowCoupons'] == true ? 'Aceita cupons' : null),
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

  Widget _buildActionButtons(Map<String, dynamic> event) {
    final status = event['status'] as String? ?? 'draft';
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        if (status == 'draft')
          _actionBtn('Publicar', Icons.check_circle_outline, const Color(0xFF66BB6A), () => _performAction('publish')),
        if (status == 'published')
          _actionBtn('Concluir', Icons.flag_outlined, const Color(0xFF42A5F5), () => _performAction('complete')),
        if (status != 'cancelled' && status != 'completed')
          _actionBtn('Cancelar Evento', Icons.cancel_outlined, const Color(0xFFEF5350), () => _performAction('cancel'), isOutline: true),
        _actionBtn('Excluir Evento', Icons.delete_forever_outlined, const Color(0xFFEF5350), () => _performAction('delete'), isOutline: true),
      ],
    );
  }

  Widget _actionBtn(String label, IconData icon, Color color, VoidCallback onTap, {bool isOutline = false}) {
    return ElevatedButton.icon(
      onPressed: _isBusy ? null : onTap,
      icon: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
      style: ElevatedButton.styleFrom(
        backgroundColor: isOutline ? Colors.transparent : color,
        foregroundColor: isOutline ? color : Colors.white,
        side: isOutline ? BorderSide(color: color.withValues(alpha: 0.5)) : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
    );
  }

  Widget _buildRegistrationsSection() {
    final status = _event?['status'] as String? ?? 'draft';
    final canAddStudent = status != 'cancelled' && status != 'completed';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'INSCRITOS (${_registrations.length})',
              style: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5),
            ),
            if (canAddStudent && !_isBusy)
              TextButton.icon(
                onPressed: _showAddStudentDialog,
                icon: Icon(Icons.add, size: 16, color: _primary),
                label: Text('Adicionar Aluno', style: TextStyle(color: _primary, fontSize: 12, fontWeight: FontWeight.bold)),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  backgroundColor: _primary.withValues(alpha: 0.1),
                ),
              ),
          ],
        ),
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
        else
          ..._registrations.map((reg) => _buildRegCard(reg)),
      ],
    );
  }

  Widget _buildRegCard(dynamic reg) {
    final status = reg['status'] as String? ?? 'pending';
    final statusMeta = _regStatusMeta[status] ?? _regStatusMeta['pending']!;
    final student = reg['student'] as Map<String, dynamic>?;
    final name = student?['name'] ?? 'Externo';
    final email = student?['email'] ?? '';
    final avatarUrl = student?['avatarUrl'] as String?;

    final belt = reg['belt'] as String? ?? '';
    final academy = reg['academy'] as String? ?? '';
    final weight = reg['weight'] as String? ?? '';
    final modality = reg['modality'] as String? ?? '';
    final notes = reg['notes'] as String? ?? '';

    final details = [
      if (academy.isNotEmpty) academy,
      if (belt.isNotEmpty) 'Faixa $belt',
      if (modality.isNotEmpty) modality,
      if (weight.isNotEmpty) '$weight kg',
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: _primary.withValues(alpha: 0.1),
            backgroundImage: avatarUrl != null ? NetworkImage(avatarUrl) : null,
            child: avatarUrl == null
                ? Text(name.isNotEmpty ? name[0].toUpperCase() : '?', style: TextStyle(color: _primary, fontWeight: FontWeight.bold, fontSize: 14))
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                if (email.isNotEmpty)
                  Text(email, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                if (details.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      details.join(' • '),
                      style: TextStyle(color: _primary.withValues(alpha: 0.85), fontSize: 11, fontWeight: FontWeight.w500),
                    ),
                  ),
                if (notes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Obs: $notes',
                      style: const TextStyle(color: Colors.white54, fontSize: 11, fontStyle: FontStyle.italic),
                    ),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: (statusMeta['color'] as Color).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(statusMeta['label'] as String,
                style: TextStyle(color: statusMeta['color'] as Color, fontSize: 10, fontWeight: FontWeight.bold)),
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
