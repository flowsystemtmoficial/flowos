import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/utils/url_helper.dart';
import 'aln_page_widgets.dart';

class _ClientBillingHealth {
  final int overdueCount;
  final double overdueAmount;
  final int maxDaysOverdue;
  final bool isManualBlocked;

  const _ClientBillingHealth({
    required this.overdueCount,
    required this.overdueAmount,
    required this.maxDaysOverdue,
    required this.isManualBlocked,
  });

  bool get isOverdue => overdueCount > 0;
  bool get isBlockedAny => isManualBlocked || isOverdue;
}

/// Tela dedicada para gestão e visualização de clientes, inadimplência e veículos do Sentinela GPS dentro do Triforce Operação.
class TriforceSentinelaUsersScreen extends ConsumerStatefulWidget {
  const TriforceSentinelaUsersScreen({super.key});

  @override
  ConsumerState<TriforceSentinelaUsersScreen> createState() =>
      _TriforceSentinelaUsersScreenState();
}

class _TriforceSentinelaUsersScreenState
    extends ConsumerState<TriforceSentinelaUsersScreen> {
  bool _isLoading = true;
  bool _isRefreshing = false;
  String? _error;
  List<dynamic> _clients = [];
  List<dynamic> _vehicles = [];
  List<dynamic> _invoices = [];
  Timer? _autoRefreshTimer;

  final _searchCtrl = TextEditingController();
  String _selectedStatus = 'all'; // 'all' | 'up_to_date' | 'overdue' | 'blocked'

  @override
  void initState() {
    super.initState();
    _loadData();
    _autoRefreshTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _loadData(silent: true),
    );
    _searchCtrl.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData({bool silent = false}) async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final convex = ref.read(convexClientProvider);
      final results = await Future.wait([
        convex.query('gt_clients:list', {}),
        convex.query('gt_vehicles:list', {}),
        convex.query('gt_billing:listAllInvoices', {}),
      ]);

      if (!mounted) return;
      setState(() {
        if (results[0] is List) _clients = results[0] as List;
        if (results[1] is List) _vehicles = results[1] as List;
        if (results[2] is List) _invoices = results[2] as List;
        _error = null;
      });
    } catch (e) {
      if (!silent) {
        _error = e.toString();
      }
      debugPrint('[TriforceSentinelaUsers] Erro ao carregar dados: $e');
    } finally {
      _isRefreshing = false;
      if (mounted && !silent) setState(() => _isLoading = false);
    }
  }

  DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) {
      final n = raw.toInt();
      if (n <= 0) return null;
      return DateTime.fromMillisecondsSinceEpoch(n < 1000000000000 ? n * 1000 : n);
    }
    final s = '$raw'.trim();
    if (s.isEmpty) return null;
    final asNum = num.tryParse(s);
    if (asNum != null) {
      final n = asNum.toInt();
      if (n <= 0) return null;
      return DateTime.fromMillisecondsSinceEpoch(n < 1000000000000 ? n * 1000 : n);
    }
    return DateTime.tryParse(s);
  }

  _ClientBillingHealth _healthFor(Map<dynamic, dynamic> client) {
    final cid = (client['_id'] ?? client['id'])?.toString() ?? '';
    final status = (client['status'] ?? 'active').toString().toLowerCase();
    final isManualBlocked = status != 'active' && status != 'ativo';

    final now = DateTime.now().toUtc();
    final todayUtc = DateTime.utc(now.year, now.month, now.day);

    int overdueCount = 0;
    double overdueAmount = 0;
    int maxDays = 0;

    for (final inv in _invoices) {
      if (inv is! Map) continue;
      final invCid = (inv['clientId'] ?? inv['client_id'])?.toString() ?? '';
      if (invCid != cid) continue;
      final invStatus = (inv['status'] ?? 'pending').toString().toLowerCase();
      if (invStatus == 'paid' || invStatus == 'cancelled') continue;

      final dueRaw = inv['dueDate'] ?? inv['due_date'];
      final due = _parseDate(dueRaw)?.toUtc();
      if (due == null) continue;
      final dueDayUtc = DateTime.utc(due.year, due.month, due.day);
      final days = todayUtc.difference(dueDayUtc).inDays;
      if (days >= 1) {
        overdueCount++;
        overdueAmount += (inv['amount'] as num?)?.toDouble() ?? 0.0;
        if (days > maxDays) maxDays = days;
      }
    }

    return _ClientBillingHealth(
      overdueCount: overdueCount,
      overdueAmount: overdueAmount,
      maxDaysOverdue: maxDays,
      isManualBlocked: isManualBlocked,
    );
  }

  List<dynamic> _getFilteredClients() {
    final query = _searchCtrl.text.trim().toLowerCase();

    final list = _clients.where((c) {
      if (c is! Map) return false;

      final name = (c['name'] ?? '').toString().toLowerCase();
      final email = (c['email'] ?? '').toString().toLowerCase();
      final phone = (c['phone'] ?? '').toString().toLowerCase();
      final document = (c['document'] ?? '').toString().toLowerCase();
      final health = _healthFor(c);

      if (_selectedStatus == 'up_to_date' && health.isBlockedAny) return false;
      if (_selectedStatus == 'overdue' && !health.isOverdue) return false;
      if (_selectedStatus == 'blocked' && !health.isBlockedAny) return false;

      if (query.isNotEmpty) {
        final matchesBasic = name.contains(query) ||
            email.contains(query) ||
            phone.contains(query) ||
            document.contains(query);

        if (matchesBasic) return true;

        return _vehicles.any((v) {
          if (v is! Map || !_vehicleBelongsToClient(v, c)) return false;
          final plate = (v['plate'] ?? '').toString().toLowerCase();
          final model = (v['model'] ?? '').toString().toLowerCase();
          return plate.contains(query) || model.contains(query);
        });
      }

      return true;
    }).toList();

    // Prioriza atrasados e bloqueados no topo quando em "Todos"
    list.sort((a, b) {
      final ha = _healthFor(a as Map);
      final hb = _healthFor(b as Map);
      final scoreA = ha.isOverdue ? 2 : (ha.isManualBlocked ? 1 : 0);
      final scoreB = hb.isOverdue ? 2 : (hb.isManualBlocked ? 1 : 0);
      if (scoreA != scoreB) return scoreB.compareTo(scoreA);
      return hb.maxDaysOverdue.compareTo(ha.maxDaysOverdue);
    });

    return list;
  }

  bool _vehicleBelongsToClient(Map<dynamic, dynamic> v, Map<dynamic, dynamic> client) {
    final clientId = (client['_id'] ?? client['id'])?.toString();
    final clientEmail = (client['email'] ?? '').toString().toLowerCase().trim();
    final vClientId = (v['clientId'] ?? v['client_id'])?.toString();
    final vEmail = (v['clientEmail'] ?? v['client_email'] ?? '').toString().toLowerCase().trim();
    return (clientId != null && vClientId == clientId) ||
        (clientEmail.isNotEmpty && vEmail == clientEmail);
  }

  List<dynamic> _getClientVehicles(Map<String, dynamic> client) {
    return _vehicles.where((v) => v is Map && _vehicleBelongsToClient(v, client)).toList();
  }

  Future<void> _openWhatsApp(String phone, String name, {double overdueAmount = 0}) async {
    final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    if (cleanPhone.isEmpty) return;
    final msg = overdueAmount > 0
        ? 'Olá $name, identificamos uma pendência de R\$ ${overdueAmount.toStringAsFixed(2)} no seu plano Sentinela GPS. Podemos regularizar por aqui para liberar seu acesso?'
        : 'Olá $name, sou da equipe do Sentinela GPS!';
    final url = Uri.parse(
      'https://wa.me/55$cleanPhone?text=${Uri.encodeComponent(msg)}',
    );
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final filteredClients = _getFilteredClients();
    final totalClients = _clients.length;

    int upToDateCount = 0;
    int overdueClientsCount = 0;
    int blockedClientsCount = 0;
    double totalOverdueAmount = 0;

    for (final c in _clients) {
      if (c is! Map) continue;
      final h = _healthFor(c);
      if (h.isOverdue) {
        overdueClientsCount++;
        totalOverdueAmount += h.overdueAmount;
      }
      if (h.isBlockedAny) {
        blockedClientsCount++;
      } else {
        upToDateCount++;
      }
    }
    final totalVehicles = _vehicles.length;

    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00E5FF)),
              ),
            )
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
                      const SizedBox(height: 12),
                      Text(
                        'Erro ao carregar clientes do Sentinela',
                        style: TextStyle(
                          color: isDark ? Colors.white : Colors.black87,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: _loadData,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF00E5FF),
                        ),
                        child: const Text('Tentar novamente', style: TextStyle(color: Colors.black)),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildKpiRow(
                        isDark,
                        totalClients,
                        upToDateCount,
                        overdueClientsCount,
                        totalOverdueAmount,
                        blockedClientsCount,
                        totalVehicles,
                      ),
                      if (overdueClientsCount > 0 || blockedClientsCount > 0) ...[
                        const SizedBox(height: 14),
                        _buildOverdueAlertBanner(
                          isDark,
                          overdueClientsCount,
                          totalOverdueAmount,
                          blockedClientsCount,
                        ),
                      ],
                      const SizedBox(height: 16),
                      _buildFilters(isDark, totalClients, upToDateCount, overdueClientsCount, blockedClientsCount),
                      const SizedBox(height: 16),
                      if (filteredClients.isEmpty)
                        _buildEmptyState(isDark)
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: filteredClients.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final client = Map<String, dynamic>.from(filteredClients[index] as Map);
                            return _buildClientCard(client, isDark);
                          },
                        ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildOverdueAlertBanner(
    bool isDark,
    int overdueClients,
    double totalOverdue,
    int blockedClients,
  ) {
    final isFiltered = _selectedStatus == 'overdue' || _selectedStatus == 'blocked';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.redAccent.withValues(alpha: 0.16),
            Colors.orangeAccent.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.45)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.gpp_bad_rounded, color: Colors.redAccent, size: 22),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Radar de Inadimplência & Bloqueios',
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    '$overdueClients atrasado(s) (R\$ ${totalOverdue.toStringAsFixed(2)} em aberto) • $blockedClients app(s) bloqueado(s)',
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
          FilledButton.icon(
            onPressed: () {
              setState(() {
                _selectedStatus = isFiltered ? 'all' : 'blocked';
              });
            },
            style: FilledButton.styleFrom(
              backgroundColor: isFiltered ? Colors.white12 : Colors.redAccent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            icon: Icon(
              isFiltered ? Icons.clear_all_rounded : Icons.filter_alt_rounded,
              size: 16,
            ),
            label: Text(
              isFiltered ? 'Mostrar Todos' : 'Ver Atrasados / Bloqueados',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiRow(
    bool isDark,
    int total,
    int upToDate,
    int overdue,
    double overdueAmount,
    int blocked,
    int vehiclesCount,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 900;
        final cardWidth = isWide
            ? (constraints.maxWidth - 48) / 5
            : (constraints.maxWidth - 12) / 2;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _buildKpiCard(
              'Total de Clientes',
              total.toString(),
              'Base cadastrada',
              Icons.people_alt_rounded,
              const Color(0xFF00E5FF),
              cardWidth,
              isDark,
              isSelected: _selectedStatus == 'all',
              onTap: () => setState(() => _selectedStatus = 'all'),
            ),
            _buildKpiCard(
              'Em Dia',
              upToDate.toString(),
              'Acesso liberado',
              Icons.check_circle_rounded,
              const Color(0xFF00E676),
              cardWidth,
              isDark,
              isSelected: _selectedStatus == 'up_to_date',
              onTap: () => setState(() => _selectedStatus = 'up_to_date'),
            ),
            _buildKpiCard(
              'Atrasados',
              overdue.toString(),
              'R\$ ${overdueAmount.toStringAsFixed(2)} em aberto',
              Icons.warning_amber_rounded,
              Colors.redAccent,
              cardWidth,
              isDark,
              isSelected: _selectedStatus == 'overdue',
              onTap: () => setState(() => _selectedStatus = 'overdue'),
            ),
            _buildKpiCard(
              'Bloqueados',
              blocked.toString(),
              'Manual ou atraso',
              Icons.lock_rounded,
              Colors.orangeAccent,
              cardWidth,
              isDark,
              isSelected: _selectedStatus == 'blocked',
              onTap: () => setState(() => _selectedStatus = 'blocked'),
            ),
            _buildKpiCard(
              'Veículos',
              vehiclesCount.toString(),
              'Frota monitorada',
              Icons.directions_car_rounded,
              const Color(0xFF7C4DFF),
              cardWidth,
              isDark,
            ),
          ],
        );
      },
    );
  }

  Widget _buildKpiCard(
    String label,
    String value,
    String subtitle,
    IconData icon,
    Color color,
    double width,
    bool isDark, {
    bool isSelected = false,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: width,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF14161D) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? color.withValues(alpha: 0.75)
                : (isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black12),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 10,
                      color: color.withValues(alpha: 0.85),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters(
    bool isDark,
    int total,
    int upToDate,
    int overdue,
    int blocked,
  ) {
    Widget pill(String key, String label, int count, Color color) {
      final sel = _selectedStatus == key;
      return InkWell(
        onTap: () => setState(() => _selectedStatus = key),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: sel
                ? color.withValues(alpha: 0.18)
                : (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.black.withValues(alpha: 0.04)),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: sel ? color.withValues(alpha: 0.7) : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Text(
            '$label ($count)',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
              color: sel ? color : (isDark ? Colors.white70 : Colors.black54),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14161D) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black12,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'Buscar por nome, e-mail, telefone, CPF/CNPJ ou placa...',
              hintStyle: TextStyle(
                fontSize: 13,
                color: isDark ? Colors.white38 : Colors.black38,
              ),
              prefixIcon: const Icon(Icons.search, size: 20, color: Color(0xFF00E5FF)),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () => _searchCtrl.clear(),
                    )
                  : null,
              isDense: true,
              border: InputBorder.none,
            ),
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              pill('all', 'Todos', total, const Color(0xFF00E5FF)),
              pill('up_to_date', 'Em Dia', upToDate, const Color(0xFF00E676)),
              pill('overdue', 'Atrasados', overdue, Colors.redAccent),
              pill('blocked', 'Bloqueados', blocked, Colors.orangeAccent),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildClientCard(Map<String, dynamic> client, bool isDark) {
    final name = (client['name'] ?? 'Cliente').toString();
    final email = (client['email'] ?? 'Sem e-mail').toString();
    final phone = (client['phone'] ?? '').toString();
    final vehicles = _getClientVehicles(client);
    final health = _healthFor(client);

    final borderColor = health.isOverdue
        ? Colors.redAccent.withValues(alpha: 0.45)
        : health.isManualBlocked
            ? Colors.orangeAccent.withValues(alpha: 0.45)
            : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black12);

    return InkWell(
      onTap: () {
        final cid = (client['_id'] ?? client['id'] ?? '').toString();
        context.push(
          '/alinhamento/operacao/plataformas/sentinela/usuarios/$cid',
          extra: client,
        );
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF14161D) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            _buildClientAvatar(
              name: name,
              rawPhotoUrl: (client['photoUrl'] ?? client['photo_url'])?.toString(),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        name,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      if (health.isManualBlocked)
                        _statusBadge('BLOQUEIO MANUAL', Colors.orangeAccent)
                      else if (health.isOverdue) ...[
                        _statusBadge('ATRASADO (${health.maxDaysOverdue}d)', Colors.redAccent),
                        _statusBadge('APP BLOQUEADO', Colors.redAccent),
                        _statusBadge('R\$ ${health.overdueAmount.toStringAsFixed(2)}', Colors.amberAccent),
                      ] else
                        _statusBadge('EM DIA', const Color(0xFF00E676)),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    email,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white60 : Colors.black54,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF00E5FF).withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.directions_car_rounded, size: 14, color: Color(0xFF00E5FF)),
                  const SizedBox(width: 4),
                  Text(
                    '${vehicles.length} veíc.',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF00E5FF),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (phone.isNotEmpty) ...[
              if (health.isOverdue)
                FilledButton.icon(
                  onPressed: () => _openWhatsApp(
                    phone,
                    name,
                    overdueAmount: health.overdueAmount,
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366).withValues(alpha: 0.18),
                    foregroundColor: const Color(0xFF25D366),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                  ),
                  icon: const Icon(Icons.chat_bubble_rounded, size: 14),
                  label: const Text('Cobrar', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                )
              else
                IconButton(
                  icon: const Icon(Icons.chat_bubble_rounded, size: 18, color: Color(0xFF25D366)),
                  tooltip: 'Abrir WhatsApp',
                  onPressed: () => _openWhatsApp(phone, name),
                ),
            ],
            Icon(Icons.chevron_right, color: isDark ? Colors.white30 : Colors.black26),
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.search_off_rounded, size: 48, color: isDark ? Colors.white24 : Colors.black26),
            const SizedBox(height: 12),
            Text(
              'Nenhum cliente encontrado com esse filtro',
              style: TextStyle(
                fontSize: 14,
                color: isDark ? Colors.white60 : Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClientAvatar({required String name, String? rawPhotoUrl}) {
    final resolved = normalizeUrl(rawPhotoUrl);
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'C';
    final fallback = Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF00E5FF).withValues(alpha: 0.15),
      ),
      child: Text(
        initial,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Color(0xFF00E5FF),
        ),
      ),
    );

    if (resolved.isEmpty) return fallback;

    return ClipOval(
      child: Image.network(
        resolved,
        width: 40,
        height: 40,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}
