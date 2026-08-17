import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/auth/auth_provider.dart';

import '../../core/providers/visibility_provider.dart';
import '../../core/widgets/animated_background.dart';

// ─────────────────────────────────────────────────────────────────
// CONSTANTS
// ─────────────────────────────────────────────────────────────────
const _kOrange = Color(0xFFFF6B00);
const _kGreen = Color(0xFF00E676);
const _kRed = Color(0xFFFF1744);
const _kBlue = Color(0xFF00F0FF);
const _kPurple = Color(0xFFE040FB);
const _kAmber = Color(0xFFFFD740);

// ─────────────────────────────────────────────────────────────────
// ROOT PAGE
// ─────────────────────────────────────────────────────────────────
class FinanceiroPage extends ConsumerStatefulWidget {
  final bool storeEnabled;
  const FinanceiroPage({super.key, this.storeEnabled = false});

  @override
  ConsumerState<FinanceiroPage> createState() => _FinanceiroPageState();
}

class _FinanceiroPageState extends ConsumerState<FinanceiroPage>
    with TickerProviderStateMixin {
  // ── Loading / Error ──────────────────────────────────────────
  bool _isLoading = true;
  String? _error;

  // ── Controle de Pagamentos ───────────────────────────────────
  List<dynamic> _latePayments = [];
  List<dynamic> _pendingPayments = [];
  List<dynamic> _manualStudents = [];
  int _pendingPage = 0;
  int _latePage = 0;
  // ── Relatório Financeiro ─────────────────────────────────────
  Map<String, dynamic>? _report;
  late String _selectedMonth;
  late List<Map<String, String>> _monthOptions;

  int _unreadNotificationsCount = 0;

  // ── Animação ─────────────────────────────────────────────────
  late AnimationController _fadeController;
  late AnimationController _pulseController;

  // ── Helpers ──────────────────────────────────────────────────
  double get _pendingTotal => _pendingPayments.fold(0.0, (s, i) {
        final a = i['finalAmount'] ?? 0;
        return s + (a is num ? a.toDouble() : double.tryParse('$a') ?? 0.0);
      });

  double get _lateTotal => _latePayments.fold(0.0, (s, i) {
        final a = i['latePayment']?['expectedAmount'] ?? i['finalAmount'] ?? 0;
        return s + (a is num ? a.toDouble() : double.tryParse('$a') ?? 0.0);
      });

  double get _combinedTotal => _pendingTotal + _lateTotal;

  bool _isAlreadySent(String studentId, String kind) {
    if (_manualStudents.isEmpty) return false;
    final m = _manualStudents.firstWhere(
      (s) => s['studentId'] == studentId && s['kind'] == kind,
      orElse: () => null,
    );
    return m?['sentToday'] == true;
  }

  String _fmt(dynamic v) {
    if (v == null) return '0';
    final n = v is num ? v : num.tryParse('$v') ?? 0;
    if (n % 1 == 0) return n.toInt().toString();
    return n.toDouble().toStringAsFixed(2);
  }

  String _fmtCurrency(dynamic v) {
    final d = (v is num) ? v.toDouble() : double.tryParse('$v') ?? 0.0;
    return 'R\$ ${d.toStringAsFixed(2)}';
  }

  // ─────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _generateMonthOptions();
    _selectedMonth = _monthOptions.first['value']!;

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _fetchAll();
    _fetchUnreadCount();
  }

  Future<void> _fetchUnreadCount() async {
    if (!mounted) return;
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      if (token != null) {
        final count = await authProvider.authService.client.query('notifications:getUnreadCount', {'token': token});
        if (mounted) {
          setState(() {
            _unreadNotificationsCount = (count as num).toInt();
          });
        }
      }
    } catch (e) {
      debugPrint('Erro ao buscar notificações: $e');
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _generateMonthOptions() {
    final now = DateTime.now();
    final months = [
      'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho',
      'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro',
    ];
    _monthOptions = List.generate(12, (i) {
      final d = DateTime(now.year, now.month - i, 1);
      return {
        'value': '${d.year}-${d.month.toString().padLeft(2, '0')}',
        'label': '${months[d.month - 1]} / ${d.year}',
      };
    });
  }

  Future<void> _fetchAll() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      final client = auth.authService.client;
      if (token == null) throw Exception('Token não encontrado.');

      final results = await Future.wait([
        client.query('members:listPendingWithPayments', {'token': token}),
        client.query('members:listLateWithPayments', {'token': token}),
        client.query('notifications:getManualBillingStudents', {'token': token}),
        client.query('payments:getFinancialReport', {
          'token': token,
          'referenceMonth': _selectedMonth,
          'historyMonths': 6,
        }),
      ]);

      if (mounted) {
        setState(() {
          _pendingPayments = results[0] ?? [];
          _latePayments = results[1] ?? [];
          _manualStudents = results[2] ?? [];
          _report = results[3] as Map<String, dynamic>?;
          _isLoading = false;
        });
        unawaited(_fadeController.forward(from: 0.0));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _fetchReport() async {
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      final client = auth.authService.client;
      if (token == null) throw Exception('Token não encontrado.');
      final data = await client.query('payments:getFinancialReport', {
        'token': token,
        'referenceMonth': _selectedMonth,
        'historyMonths': 6,
      });
      if (mounted) setState(() => _report = data);
    } catch (_) {}
  }

  Future<void> _approvePayment(String studentId, String name) async {
    final auth = ref.read(authNotifierProvider.notifier);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => _ConfirmDialog(
        title: 'Confirmar Pagamento',
        message:
            'Registrar recebimento em dinheiro de $name para a mensalidade atual?',
        confirmLabel: 'Confirmar',
        confirmColor: _kGreen,
      ),
    );
    if (ok != true) return;
    setState(() => _isLoading = true);
    try {
      final token = await auth.authService.getToken();
      final client = auth.authService.client;
      if (token == null) throw Exception('Token não encontrado.');
      await client.mutation('members:approveCashPayment', {
        'token': token,
        'studentId': studentId,
      });
      if (mounted) {
        _showSnackbar('Mensalidade de $name aprovada!', _kGreen);
        unawaited(_fetchAll());
      }
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _cobrarWhatsApp(
    dynamic item,
    String name,
    dynamic amount,
    String dueDate,
    String kind,
  ) async {
    final auth = ref.read(authNotifierProvider.notifier);
    final token = await auth.authService.getToken();
    final client = auth.authService.client;
    if (token == null) {
      _showSnackbar('Token não encontrado.', _kRed);
      return;
    }

    if (!mounted) return;
    unawaited(showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _LoadingDialog(),
    ));

    try {
      final studentId = item['_id']?.toString();
      final paymentId = item['latePayment']?['_id']?.toString();
      final referenceMonth = item['latePayment']?['referenceMonth']?.toString();

      final result = await client.action(
        'vzapsActions:getManualMessageForStudent',
        {
          'token': token,
          'studentId': studentId,
          'paymentId': paymentId,
          'kind': kind,
        },
      ) as Map<String, dynamic>?;

      if (mounted) context.pop();
      if (result == null) throw Exception('Erro ao obter mensagem.');

      final phone = result['phone']?.toString() ?? '';
      final message = result['message']?.toString() ?? '';
      if (phone.isEmpty) throw Exception('Aluno sem telefone válido.');

      final url = Uri.parse(
        'https://api.whatsapp.com/send?phone=$phone&text=${Uri.encodeComponent(message)}',
      );
      final ok = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!ok) throw Exception('Não foi possível abrir o WhatsApp.');

      if (!mounted) return;
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => _ConfirmDialog(
          title: 'Mensagem Enviada?',
          message:
              'Confirmar envio para $name? Isso será registrado na Automação.',
          confirmLabel: 'Sim, registrar',
          confirmColor: const Color(0xFF25D366),
        ),
      );

      if (confirm == true) {
        await client.mutation('notifications:markStudentAsSentManually', {
          'token': token,
          'studentId': studentId,
          'referenceMonth': referenceMonth,
          'kind': kind,
        });
        if (mounted) _showSnackbar('Envio de $name registrado!', const Color(0xFF25D366));
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).popUntil((r) => r.isFirst);
        _showSnackbar(e.toString().replaceAll('Exception: ', ''), _kRed);
      }
    }
  }

  void _showSnackbar(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // BUILD PRINCIPAL
  // ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: _buildAppBar(),
      body: AnimatedBackground(
        child: SafeArea(
          child: _isLoading
              ? const _FullScreenLoader()
              : _error != null
                  ? _buildError()
                  : _buildContent(),
        ),
      ),
    );
  }

  AppBar _buildAppBar() {
    final user = ref.watch(authNotifierProvider).currentUser;

    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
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
          'Financeiro',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 20,
            letterSpacing: -0.5,
          ),
        ),
        actions: [
          // Notificações
          IconButton(
            icon: _unreadNotificationsCount > 0
                ? Badge(
                    label: Text(
                      _unreadNotificationsCount.toString(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    backgroundColor: const Color(0xFFFF6D00),
                    child: const Icon(Icons.notifications_outlined, color: Colors.white70),
                  )
                : const Icon(Icons.notifications_outlined, color: Colors.white70),
            onPressed: () {
              context.push('/admin/painel/notificacoes').then((_) {
                _fetchUnreadCount();
              });
            },
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            offset: const Offset(16, 50),
            color: const Color(0xFF09090B),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
            ),
            onSelected: (value) {
              if (value == 'config') {
                context.push('/admin/perfil/configuracoes/geral');
              } else if (value == 'logout') {
                ref.read(authNotifierProvider.notifier).logout();
              }
            },
            itemBuilder: (BuildContext context) => [
              const PopupMenuItem(
                value: 'config',
                child: Row(
                  children: [
                    Icon(Icons.settings_outlined, color: Colors.white70, size: 20),
                    SizedBox(width: 12),
                    Text('Configurações', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: Colors.redAccent, size: 20),
                    SizedBox(width: 12),
                    Text('Sair', style: TextStyle(color: Colors.redAccent)),
                  ],
                ),
              ),
            ],
            child: Padding(
              padding: const EdgeInsets.only(right: 16.0),
              child: Center(
                child: Hero(
                  tag: 'admin-avatar-finance',
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF00F0FF).withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xFF00F0FF).withValues(alpha: 0.15),
                      child: user?['ctLogoUrl'] != null && user!['ctLogoUrl'].toString().isNotEmpty
                          ? ClipOval(
                              child: Image.network(
                                user['ctLogoUrl'].toString(),
                                width: double.infinity,
                                height: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  final displayUnitName = user['ctName'] ?? 'U';
                                  return Text(
                                    displayUnitName.toString().isNotEmpty ? displayUnitName.toString().substring(0, 1).toUpperCase() : 'U',
                                    style: const TextStyle(color: Color(0xFF00F0FF), fontWeight: FontWeight.bold, fontSize: 16),
                                  );
                                },
                              ),
                            )
                          : Builder(
                              builder: (context) {
                                final displayUnitName = user?['ctName'] ?? 'U';
                                return Text(
                                  displayUnitName.toString().isNotEmpty ? displayUnitName.toString().substring(0, 1).toUpperCase() : 'U',
                                  style: const TextStyle(color: Color(0xFF00F0FF), fontWeight: FontWeight.bold, fontSize: 16),
                                );
                              }
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: _kRed, size: 48),
            const SizedBox(height: 16),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
            const SizedBox(height: 24),
            _GlassButton(
              label: 'Tentar novamente',
              icon: Icons.refresh_rounded,
              color: _kBlue,
              onTap: _fetchAll,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    return RefreshIndicator(
      onRefresh: _fetchAll,
      color: _kBlue,
      backgroundColor: const Color(0xFF09090B),
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          // Padding superior
          const SliverToBoxAdapter(child: SizedBox(height: 8)),

          // ── Seção 1: KPI Cards ──────────────────────────────
          SliverToBoxAdapter(child: _buildKpiSection()),

          const SliverToBoxAdapter(child: SizedBox(height: 24)),

          // ── Seção 2 Removida (Funil) ────────────────────────
          const SliverToBoxAdapter(child: SizedBox(height: 8)),

          // ── Seção 3: Controle de Pagamentos ─────────────────
          SliverToBoxAdapter(child: _buildPaymentControlSection()),

          const SliverToBoxAdapter(child: SizedBox(height: 24)),

          // ── Seção 4: Gráfico Evolução Mensal ─────────────────
          SliverToBoxAdapter(child: _buildEvolutionSection()),

          const SliverToBoxAdapter(child: SizedBox(height: 24)),

          // ── Seção 5: Breakdown por Tipo e Método ────────────
          SliverToBoxAdapter(child: _buildBreakdownSection()),

          const SliverToBoxAdapter(child: SizedBox(height: 24)),

          // ── Seção 6 Removida (Insights) ────────────────────────
          const SliverToBoxAdapter(child: SizedBox(height: 8)),

          // ── Seção 7: Histórico 6 meses ───────────────────────
          SliverToBoxAdapter(child: _buildHistoricoSection()),

          // Bottom padding
          const SliverToBoxAdapter(child: SizedBox(height: 60)),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // SEÇÃO 1 — KPI CARDS HERO
  // ─────────────────────────────────────────────────────────────
  Widget _buildKpiSection() {
    final report = _report ?? {};
    final summary = report['summary'] ?? {};
    final funnel = report['funnel'] ?? {};
    final hideValues = ref.watch(hideValuesProvider);

    final received = (summary['receivedRevenue'] ?? 0.0);
    final expected = (funnel['expected'] ?? 0.0);
    final late = _lateTotal;
    final ticket = (summary['averageTicket'] ?? 0.0);

    return _FadeInWidget(
      controller: _fadeController,
      delay: 0.0,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionLabel(label: 'VISÃO GERAL', icon: Icons.bar_chart_rounded),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 700;
                return GridView.count(
                  padding: EdgeInsets.zero,
                  crossAxisCount: isWide ? 4 : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: isWide ? 1.6 : 1.15,
                  children: [
                    _KpiCard(
                      title: 'Recebido',
                      value: hideValues ? '••••' : _fmtCurrency(received),
                      icon: Icons.trending_up_rounded,
                      color: _kGreen,
                      pulseController: _pulseController,
                    ),
                    _KpiCard(
                      title: 'Previsão',
                      value: hideValues ? '••••' : _fmtCurrency(expected),
                      icon: Icons.analytics_outlined,
                      color: _kBlue,
                      pulseController: _pulseController,
                    ),
                    _KpiCard(
                      title: 'Atrasado',
                      value: hideValues ? '••••' : _fmtCurrency(late),
                      icon: Icons.warning_amber_rounded,
                      color: _kRed,
                      pulseController: _pulseController,
                    ),
                    _KpiCard(
                      title: 'Ticket Médio',
                      value: hideValues ? '••••' : _fmtCurrency(ticket),
                      icon: Icons.confirmation_number_outlined,
                      color: _kPurple,
                      pulseController: _pulseController,
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // SEÇÃO 2 — FUNIL FINANCEIRO (com seletor de mês)
  // ─────────────────────────────────────────────────────────────
  Widget _buildFunnelSection() {
    final report = _report ?? {};
    final funnel = report['funnel'] ?? {};
    final hideValues = ref.watch(hideValuesProvider);

    final expected = (funnel['expected'] is num)
        ? (funnel['expected'] as num).toDouble()
        : 0.0;
    final received = (funnel['received'] is num)
        ? (funnel['received'] as num).toDouble()
        : 0.0;
    final lateAmt = (funnel['late'] is num)
        ? (funnel['late'] as num).toDouble()
        : 0.0;

    final recPct = expected > 0 ? (received / expected).clamp(0.0, 1.0) : 0.0;
    final latePct = expected > 0 ? (lateAmt / expected).clamp(0.0, 1.0) : 0.0;

    return _FadeInWidget(
      controller: _fadeController,
      delay: 0.1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const _SectionLabel(label: 'FUNIL DO MÊS', icon: Icons.filter_alt_rounded),
                // Seletor de mês
                Theme(
                  data: Theme.of(context).copyWith(
                    canvasColor: const Color(0xFF09090B),
                  ),
                  child: DropdownButton<String>(
                    value: _selectedMonth,
                    dropdownColor: const Color(0xFF09090B),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                    underline: const SizedBox(),
                    icon: const Icon(Icons.keyboard_arrow_down_rounded,
                        color: _kBlue, size: 18),
                    items: _monthOptions.map((opt) {
                      return DropdownMenuItem<String>(
                        value: opt['value'],
                        child: Text(opt['label']!,
                            style: const TextStyle(fontSize: 12)),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedMonth = val);
                        _fetchReport();
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _GlassCard(
              child: Column(
                children: [
                  _FunnelRow(
                    label: 'Previsto',
                    value: hideValues ? 'R\$ ••••' : _fmtCurrency(expected),
                    color: _kBlue,
                    progress: 1.0,
                  ),
                  const SizedBox(height: 14),
                  _FunnelRow(
                    label: 'Recebido',
                    value: hideValues ? 'R\$ ••••' : _fmtCurrency(received),
                    color: _kGreen,
                    progress: recPct,
                  ),
                  const SizedBox(height: 14),
                  _FunnelRow(
                    label: 'Em atraso',
                    value: hideValues ? 'R\$ ••••' : _fmtCurrency(lateAmt),
                    color: _kRed,
                    progress: latePct,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // SEÇÃO 3 — CONTROLE DE PAGAMENTOS
  // ─────────────────────────────────────────────────────────────
  Widget _buildPaymentControlSection() {
    final pendingCount = _pendingPayments.length;
    final lateCount = _latePayments.length;
    final hideValues = ref.watch(hideValuesProvider);

    return _FadeInWidget(
      controller: _fadeController,
      delay: 0.2,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const _SectionLabel(
                    label: 'CONTROLE DE PAGAMENTOS',
                    icon: Icons.people_alt_rounded),
                _GlassBadge(
                  label:
                      hideValues ? 'R\$ ••••' : 'R\$ ${_fmt(_combinedTotal)}',
                  color: _kBlue,
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 800;

                final pendingCard = _buildPaginatedCard(
                  title: 'Pendentes',
                  count: pendingCount,
                  total: _pendingTotal,
                  color: _kBlue,
                  list: _pendingPayments,
                  page: _pendingPage,
                  isPending: true,
                  hideValues: hideValues,
                  onPageChanged: (p) => setState(() => _pendingPage = p),
                );

                final lateCard = _buildPaginatedCard(
                  title: 'Atrasados',
                  count: lateCount,
                  total: _lateTotal,
                  color: _kRed,
                  list: _latePayments,
                  page: _latePage,
                  isPending: false,
                  hideValues: hideValues,
                  onPageChanged: (p) => setState(() => _latePage = p),
                );

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: pendingCard),
                      const SizedBox(width: 16),
                      Expanded(child: lateCard),
                    ],
                  );
                }
                
                return Column(
                  children: [
                    pendingCard,
                    const SizedBox(height: 16),
                    lateCard,
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaginatedCard({
    required String title,
    required int count,
    required double total,
    required Color color,
    required List<dynamic> list,
    required int page,
    required bool isPending,
    required bool hideValues,
    required Function(int) onPageChanged,
  }) {
    const int itemsPerPage = 5;
    final int totalPages = (list.length / itemsPerPage).ceil();
    final int safePage = totalPages > 0 ? page.clamp(0, totalPages - 1) : 0;
    
    final currentItems = list.skip(safePage * itemsPerPage).take(itemsPerPage).toList();

    return _GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.people_alt_outlined, color: color, size: 16),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  hideValues ? 'R\$ ••••' : 'R\$ ${_fmt(total)}',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (list.isEmpty)
            _EmptyState(
              message: isPending
                  ? 'Nenhuma mensalidade pendente 🎉'
                  : 'Nenhum aluno em atraso 🎉',
            )
          else ...[
            ...currentItems.asMap().entries.map((e) {
              final index = e.key;
              final item = e.value;
              final name = item['name'] ?? 'Membro';
              final amount = isPending
                  ? item['finalAmount'] ?? 0
                  : item['latePayment']?['expectedAmount'] ?? item['finalAmount'] ?? 0;
              final dueDate = isPending
                  ? (item['dueDate'] ?? '--')
                  : (item['latePayment']?['dueDate'] ?? '--');
              final kind = isPending ? 'student_pending' : 'student_late';
              final alreadySent = _isAlreadySent(item['_id'], kind);

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _StudentPaymentCard(
                  name: name,
                  avatarUrl: item['avatarUrl'],
                  amount: hideValues ? 'R\$ ••••' : 'R\$ ${_fmt(amount)}',
                  dueDate: dueDate,
                  isPending: isPending,
                  alreadySent: alreadySent,
                  onWhatsApp: () =>
                      _cobrarWhatsApp(item, name, amount, dueDate, kind),
                  onConfirm: () => _approvePayment(item['_id'], name),
                ),
              );
            }),
            if (totalPages > 1)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left_rounded, color: Colors.white54),
                      onPressed: safePage > 0 ? () => onPageChanged(safePage - 1) : null,
                    ),
                    Text(
                      'Página ${safePage + 1} de $totalPages',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded, color: Colors.white54),
                      onPressed: safePage < totalPages - 1 ? () => onPageChanged(safePage + 1) : null,
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // SEÇÃO 4 — GRÁFICO DE EVOLUÇÃO MENSAL
  // ─────────────────────────────────────────────────────────────
  Widget _buildEvolutionSection() {
    final history = (_report?['history'] as List<dynamic>?) ?? [];

    return _FadeInWidget(
      controller: _fadeController,
      delay: 0.4,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionLabel(
                label: 'EVOLUÇÃO MENSAL', icon: Icons.show_chart_rounded),
            const SizedBox(height: 12),
            _GlassCard(
              padding: const EdgeInsets.fromLTRB(12, 24, 16, 12),
              child: history.isEmpty
                  ? const _EmptyState(message: 'Sem histórico disponível')
                  : _EvolutionChart(history: history),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // SEÇÃO 5 — BREAKDOWN POR TIPO E MÉTODO
  // ─────────────────────────────────────────────────────────────
  Widget _buildBreakdownSection() {
    final byType = (_report?['byType'] as List<dynamic>?) ?? [];
    final byMethod = (_report?['byMethod'] as List<dynamic>?) ?? [];
    if (byType.isEmpty && byMethod.isEmpty) return const SizedBox.shrink();

    // total por tipo
    final totalType = byType.fold<double>(
        0.0, (s, i) => s + ((i['received'] is num) ? (i['received'] as num).toDouble() : 0.0));
    final totalMethod = byMethod.fold<double>(
        0.0, (s, i) => s + ((i['received'] is num) ? (i['received'] as num).toDouble() : 0.0));

    return _FadeInWidget(
      controller: _fadeController,
      delay: 0.5,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (byType.isNotEmpty) ...[
              const _SectionLabel(
                  label: 'RECEITAS POR TIPO',
                  icon: Icons.category_rounded),
              const SizedBox(height: 12),
              _GlassCard(
                child: Column(
                  children: byType.asMap().entries.map<Widget>((e) {
                    final label = e.value['label'] ?? 'Outros';
                    final val = (e.value['received'] is num)
                        ? (e.value['received'] as num).toDouble()
                        : 0.0;
                    final pct = totalType > 0 ? val / totalType : 0.0;
                    final colors = [_kBlue, _kBlue, _kPurple, _kGreen, _kAmber];
                    final color = colors[e.key % colors.length];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _ProgressRow(
                          label: label,
                          value: _fmtCurrency(val),
                          progress: pct,
                          color: color),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 20),
            ],
            if (byMethod.isNotEmpty) ...[
              const _SectionLabel(
                  label: 'MÉTODOS DE PAGAMENTO',
                  icon: Icons.payments_rounded),
              const SizedBox(height: 12),
              _GlassCard(
                child: Column(
                  children: byMethod.asMap().entries.map<Widget>((e) {
                    final label = e.value['label'] ?? 'Outros';
                    final val = (e.value['received'] is num)
                        ? (e.value['received'] as num).toDouble()
                        : 0.0;
                    final pct = totalMethod > 0 ? val / totalMethod : 0.0;
                    final colors = [_kGreen, _kBlue, _kPurple, _kAmber, _kRed];
                    final color = colors[e.key % colors.length];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _ProgressRow(
                          label: label,
                          value: _fmtCurrency(val),
                          progress: pct,
                          color: color),
                    );
                  }).toList(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // SEÇÃO 6 — INSIGHTS
  // ─────────────────────────────────────────────────────────────
  Widget _buildInsightsSection() {
    final insights = (_report?['insights'] as List<dynamic>?) ?? [];
    if (insights.isEmpty) return const SizedBox.shrink();

    return _FadeInWidget(
      controller: _fadeController,
      delay: 0.6,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionLabel(
                label: 'INSIGHTS E RECOMENDAÇÕES',
                icon: Icons.lightbulb_rounded),
            const SizedBox(height: 12),
            ...insights.map((insight) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _InsightCard(text: insight.toString()),
                )),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────
  // SEÇÃO 7 — HISTÓRICO 6 MESES
  // ─────────────────────────────────────────────────────────────
  Widget _buildHistoricoSection() {
    final history = (_report?['history'] as List<dynamic>?) ?? [];
    if (history.isEmpty) return const SizedBox.shrink();

    return _FadeInWidget(
      controller: _fadeController,
      delay: 0.7,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionLabel(
                label: 'HISTÓRICO DOS ÚLTIMOS 6 MESES',
                icon: Icons.history_rounded),
            const SizedBox(height: 12),
            _GlassCard(
              child: Column(
                children: history.asMap().entries.map<Widget>((e) {
                  final h = e.value;
                  final label = h['label'] ?? '';
                  final total = h['total'] ?? 0.0;
                  final isCurrent = h['isCurrent'] ?? false;

                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      border: e.key < history.length - 1
                          ? Border(
                              bottom: BorderSide(
                                color: Colors.white.withValues(alpha: 0.05),
                              ),
                            )
                          : null,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          height: 32,
                          margin: const EdgeInsets.only(right: 14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            color: isCurrent
                                ? _kBlue
                                : Colors.white.withValues(alpha: 0.15),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            label,
                            style: TextStyle(
                              color:
                                  isCurrent ? Colors.white : Colors.white60,
                              fontWeight: isCurrent
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        if (isCurrent)
                          Container(
                            margin: const EdgeInsets.only(right: 10),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: _kBlue.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                  color: _kBlue.withValues(alpha: 0.3)),
                            ),
                            child: const Text(
                              'Atual',
                              style: TextStyle(
                                color: _kBlue,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        Text(
                          _fmtCurrency(total),
                          style: TextStyle(
                            color: isCurrent ? _kBlue : Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════
// WIDGETS PRIVADOS REUTILIZÁVEIS
// ═════════════════════════════════════════════════════════════════

/// Fade + slide up com delay
class _FadeInWidget extends StatelessWidget {
  final AnimationController controller;
  final double delay; // 0.0 a 1.0
  final Widget child;

  const _FadeInWidget({
    required this.controller,
    required this.delay,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final end = (delay + 0.35).clamp(0.0, 1.0);
    final animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: controller,
        curve: Interval(delay.clamp(0.0, 0.9), end,
            curve: Curves.easeOutCubic),
      ),
    );
    return AnimatedBuilder(
      animation: animation,
      builder: (_, w) => Opacity(
        opacity: animation.value,
        child: Transform.translate(
          offset: Offset(0, 24 * (1 - animation.value)),
          child: w,
        ),
      ),
      child: child,
    );
  }
}

/// Card glassmorphic
class _GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets? padding;

  const _GlassCard({required this.child, this.padding});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding ?? const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF09090B),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// KPI Card
class _KpiCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final AnimationController pulseController;

  const _KpiCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.pulseController,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pulseController,
      builder: (context, _) {
        final glowAlpha = 0.15 + (0.05 * pulseController.value);
        return RepaintBoundary(
          child: Stack(
            children: [
              Positioned.fill(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: RadialGradient(
                      center: Alignment.topLeft,
                      radius: 1.5,
                      colors: [
                        color.withValues(alpha: glowAlpha),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                  child: Container(
                    width: double.infinity,
                    height: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF09090B),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF1F2937),
                        width: 1.0,
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -16,
                          bottom: -16,
                          child: Icon(
                            icon,
                            size: 72,
                            color: color.withValues(alpha: 0.08),
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: color.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Icon(icon, color: color, size: 20),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    value,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.5,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.6),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Rótulo de seção com ícone
class _SectionLabel extends StatelessWidget {
  final String label;
  final IconData icon;

  const _SectionLabel({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: _kBlue, size: 14),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white38,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
          ),
        ),
      ],
    );
  }
}

/// Linha de funil com progress bar
class _FunnelRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final double progress;

  const _FunnelRow({
    required this.label,
    required this.value,
    required this.color,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: color.withValues(alpha: 0.5),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(label,
                    style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              ],
            ),
            Text(value,
                style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w800)),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 5,
            backgroundColor: Colors.white.withValues(alpha: 0.06),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

/// Pill Tab Bar
class _PillTabBar extends StatelessWidget {
  final List<_PillTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const _PillTabBar({
    required this.tabs,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF09090B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Row(
        children: tabs.asMap().entries.map((e) {
          final i = e.key;
          final tab = e.value;
          final selected = i == selectedIndex;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                decoration: BoxDecoration(
                  color: selected ? tab.color : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: tab.color.withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          )
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      tab.label,
                      style: TextStyle(
                        color: selected ? Colors.white : Colors.white38,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    if (tab.count > 0) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: selected
                              ? Colors.white.withValues(alpha: 0.25)
                              : tab.color.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${tab.count}',
                          style: TextStyle(
                            color:
                                selected ? Colors.white : tab.color,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _PillTab {
  final String label;
  final int count;
  final Color color;
  const _PillTab(
      {required this.label, required this.count, required this.color});
}

/// Sumário da aba
class _TabSummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _TabSummaryRow(
      {required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.15)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style:
                  const TextStyle(color: Colors.white54, fontSize: 12)),
          Text(value,
              style: TextStyle(
                  color: color,
                  fontSize: 14,
                  fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

/// Card de aluno/pagamento
class _StudentPaymentCard extends StatelessWidget {
  final String name;
  final String? avatarUrl;
  final String amount;
  final String dueDate;
  final bool isPending;
  final bool alreadySent;
  final VoidCallback onWhatsApp;
  final VoidCallback onConfirm;

  const _StudentPaymentCard({
    required this.name,
    required this.avatarUrl,
    required this.amount,
    required this.dueDate,
    required this.isPending,
    required this.alreadySent,
    required this.onWhatsApp,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = isPending ? _kOrange : _kRed;
    final statusLabel = isPending ? 'PENDENTE' : 'ATRASADO';
    final statusIcon = isPending
        ? Icons.hourglass_empty_rounded
        : Icons.error_outline_rounded;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF09090B),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: statusColor.withValues(alpha: 0.12),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header do card ──
              Row(
                children: [
                  // Avatar
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.4),
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: statusColor.withValues(alpha: 0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: CircleAvatar(
                      backgroundColor: statusColor.withValues(alpha: 0.1),
                      child: _buildAvatar(name, avatarUrl, statusColor),
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Nome + status
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            _StatusBadge(
                              label: statusLabel,
                              icon: statusIcon,
                              color: statusColor,
                            ),
                            if (!isPending && dueDate != '--') ...[
                              const SizedBox(width: 8),
                              const Icon(Icons.calendar_today_rounded,
                                  color: Colors.white38, size: 10),
                              const SizedBox(width: 4),
                              Text(
                                dueDate,
                                style: const TextStyle(
                                    color: Colors.white38, fontSize: 10),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Valor
                  Text(
                    amount,
                    style: TextStyle(
                      color: isPending ? Colors.white : _kRed,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                  height: 1,
                  color: Colors.white.withValues(alpha: 0.05)),
              const SizedBox(height: 12),
              // ── Ações ──
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const Text('Ações:',
                      style: TextStyle(color: Colors.white30, fontSize: 11)),
                  const Spacer(),
                  if (alreadySent)
                    _SentBadge(
                        label:
                            isPending ? 'Lembrado Hoje' : 'Cobrado Hoje')
                  else
                    _ActionButton(
                      label: isPending ? 'Lembrar' : 'Cobrar',
                      icon: Icons.chat_bubble_outline_rounded,
                      color: const Color(0xFF25D366),
                      outlined: true,
                      onTap: onWhatsApp,
                    ),
                  const SizedBox(width: 8),
                  _ActionButton(
                    label: 'Confirmar',
                    icon: Icons.check_rounded,
                    color: _kGreen,
                    onTap: onConfirm,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(String name, String? url, Color color) {
    if (url != null && url.isNotEmpty) {
      return ClipOval(
        child: Image.network(
          url,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _avatarInitial(name, color), // ignore: unnecessary_underscores
        ),
      );
    }
    return _avatarInitial(name, color);
  }

  Widget _avatarInitial(String name, Color color) {
    return Text(
      name.isNotEmpty ? name[0].toUpperCase() : 'A',
      style: TextStyle(
        color: color,
        fontWeight: FontWeight.bold,
        fontSize: 18,
      ),
    );
  }
}

/// Badge de status
class _StatusBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;

  const _StatusBadge({
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.25), width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 9),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 8,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// Botão de ação
class _ActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool outlined;
  final VoidCallback onTap;

  const _ActionButton({
    required this.label,
    required this.icon,
    required this.color,
    this.outlined = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: outlined
                ? color.withValues(alpha: 0.09)
                : color.withValues(alpha: 0.9),
            border: outlined
                ? Border.all(color: color.withValues(alpha: 0.25))
                : null,
            boxShadow: outlined
                ? null
                : [
                    BoxShadow(
                      color: color.withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    )
                  ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: outlined ? color : Colors.black, size: 14),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: outlined ? color : Colors.black,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Badge "já enviado hoje"
class _SentBadge extends StatelessWidget {
  final String label;
  const _SentBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.white.withValues(alpha: 0.07),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle_outline_rounded,
              color: Colors.white38, size: 14),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(
                  color: Colors.white38,
                  fontSize: 12,
                  fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

/// Gráfico de evolução mensal
class _EvolutionChart extends StatelessWidget {
  final List<dynamic> history;
  const _EvolutionChart({required this.history});

  @override
  Widget build(BuildContext context) {
    final chartData = List.from(history.reversed);
    final maxVal = chartData.fold<double>(
        0, (m, e) => math.max(m, (e['total'] is num) ? (e['total'] as num).toDouble() : 0.0));

    return SizedBox(
      height: 220,
      child: LineChart(
        LineChartData(
          minY: 0,
          maxY: maxVal > 0 ? maxVal * 1.2 : 100,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: maxVal > 0 ? maxVal * 0.4 : 25,
            getDrawingHorizontalLine: (_) => FlLine(
              color: Colors.white.withValues(alpha: 0.05),
              strokeWidth: 1,
            ),
          ),
          titlesData: FlTitlesData(
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 32,
                interval: 1,
                getTitlesWidget: (val, meta) {
                  final i = val.toInt();
                  if (i < 0 || i >= chartData.length) return const SizedBox();
                  final label = chartData[i]['label'] ?? '';
                  final short = label.split('/')[0].trim();
                  return SideTitleWidget(
                    axisSide: meta.axisSide,
                    space: 8,
                    child: Text(
                      short.length > 3 ? short.substring(0, 3) : short,
                      style: const TextStyle(
                          color: Colors.white38, fontSize: 10),
                    ),
                  );
                },
              ),
            ),
            leftTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false)),
          ),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: chartData.asMap().entries.map((e) {
                final v = (e.value['total'] is num)
                    ? (e.value['total'] as num).toDouble()
                    : 0.0;
                return FlSpot(e.key.toDouble(), v);
              }).toList(),
              isCurved: true,
              curveSmoothness: 0.4,
              color: _kBlue,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, pct, bar, idx) => FlDotCirclePainter(
                  radius: 4,
                  color: Colors.white,
                  strokeWidth: 2,
                  strokeColor: _kBlue,
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  colors: [
                    _kBlue.withValues(alpha: 0.25),
                    _kBlue.withValues(alpha: 0.0),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ],
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF09090B),
              tooltipRoundedRadius: 12,
              tooltipBorder: BorderSide(
                  color: Colors.white.withValues(alpha: 0.1)),
              getTooltipItems: (spots) => spots.map((s) {
                return LineTooltipItem(
                  'R\$ ${s.y.toStringAsFixed(2)}',
                  const TextStyle(
                      color: _kBlue, fontWeight: FontWeight.bold),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }
}

/// Row com progress bar
class _ProgressRow extends StatelessWidget {
  final String label;
  final String value;
  final double progress;
  final Color color;

  const _ProgressRow({
    required this.label,
    required this.value,
    required this.progress,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final pct = (progress * 100).toStringAsFixed(0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                          color: color.withValues(alpha: 0.4),
                          blurRadius: 6)
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(label,
                    style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w500)),
              ],
            ),
            Row(
              children: [
                Text('$pct%',
                    style: TextStyle(
                        color: color,
                        fontSize: 11,
                        fontWeight: FontWeight.bold)),
                const SizedBox(width: 8),
                Text(value,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 5,
            backgroundColor: Colors.white.withValues(alpha: 0.06),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

/// Card de insight
class _InsightCard extends StatelessWidget {
  final String text;
  const _InsightCard({required this.text});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: _kAmber.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(12),
            border:
                Border.all(color: _kAmber.withValues(alpha: 0.15)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _kAmber.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.lightbulb_outline_rounded,
                    color: _kAmber, size: 16),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                      color: Colors.white70, fontSize: 13, height: 1.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Badge glass
class _GlassBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _GlassBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Text(
        label,
        style: TextStyle(
            color: color, fontSize: 12, fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// Botão glass
class _GlassButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _GlassButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Text(label,
                style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

/// Estado vazio
class _EmptyState extends StatelessWidget {
  final String message;
  const _EmptyState({required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white38, fontSize: 14),
        ),
      ),
    );
  }
}

/// Loading de tela cheia
class _FullScreenLoader extends StatelessWidget {
  const _FullScreenLoader();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(_kBlue),
            strokeWidth: 3,
          ),
          SizedBox(height: 20),
          Text(
            'Carregando financeiro…',
            style: TextStyle(color: Colors.white38, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

/// Dialog de loading
class _LoadingDialog extends StatelessWidget {
  const _LoadingDialog();

  @override
  Widget build(BuildContext context) {
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Dialog(
        backgroundColor: Colors.black.withValues(alpha: 0.6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 36, horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(_kBlue),
                strokeWidth: 3,
              ),
              SizedBox(height: 20),
              Text('Gerando mensagem…',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600)),
              SizedBox(height: 6),
              Text('Sincronizando com automação…',
                  style: TextStyle(color: Colors.white38, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dialog de confirmação
class _ConfirmDialog extends StatelessWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final Color confirmColor;

  const _ConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.confirmColor,
  });

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF09090B),
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      title: Text(title,
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold)),
      content: Text(message,
          style: const TextStyle(color: Colors.white70, height: 1.5)),
      actions: [
        TextButton(
          onPressed: () => context.pop(false),
          child: const Text('Cancelar',
              style: TextStyle(color: Colors.white38)),
        ),
        ElevatedButton(
          onPressed: () => context.pop(true),
          style: ElevatedButton.styleFrom(
            backgroundColor: confirmColor,
            foregroundColor: Colors.black,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            elevation: 0,
          ),
          child: Text(confirmLabel,
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}