import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';
import '../../core/utils/mercadopago_config.dart';
import '../shared/pix_payment_bottom_sheet.dart';
import 'student_invoices_page.dart';

/// Hub financeiro do aluno: planos + faturas/PIX (substitui o tile antigo de faturas).
class StudentPlansPage extends ConsumerStatefulWidget {
  const StudentPlansPage({super.key});

  @override
  ConsumerState<StudentPlansPage> createState() => _StudentPlansPageState();
}

class _StudentPlansPageState extends ConsumerState<StudentPlansPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool _loading = true;
  bool _switching = false;
  String? _error;
  Map<String, dynamic>? _member;
  List<Map<String, dynamic>> _plans = [];

  Color get _primary => ClientConfig.primaryColor;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      final client = auth.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final me = await client.query('members:getMe', {'token': token});
      final member = Map<String, dynamic>.from(me['member'] as Map? ?? {});

      final plansRaw = await client.query('plans:getPlans', {'token': token});
      final plans = (plansRaw is List ? plansRaw : <dynamic>[])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

      if (!mounted) return;
      setState(() {
        _member = member;
        _plans = plans;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _loading = false;
      });
    }
  }

  String get _currentPlanId =>
      (_member?['planId'] ?? _member?['plan']?['id'] ?? '').toString();

  String get _currentPlanName {
    final fromMember = (_member?['planName'] ?? _member?['plan']?['name'] ?? '')
        .toString()
        .trim();
    if (fromMember.isNotEmpty) return fromMember;
    return 'Sem plano';
  }

  double get _currentAmount =>
      (_member?['finalAmount'] as num?)?.toDouble() ?? 0;

  String get _paymentStatus =>
      (_member?['paymentStatus'] ?? 'pending').toString();

  Future<void> _confirmAndSwitch(Map<String, dynamic> plan) async {
    final planId = (plan['_id'] ?? plan['id'] ?? '').toString();
    if (planId.isEmpty || planId == _currentPlanId || _switching) return;

    final name = (plan['name'] ?? 'Plano').toString();
    final amount = (plan['amount'] as num?)?.toDouble() ?? 0;
    final type = (plan['type'] ?? 'monthly').toString();
    final typeLabel = type == 'daily' ? 'diária' : 'mensal';

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
            decoration: BoxDecoration(
              color: const Color(0xFF121212).withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'TROCAR PARA',
                  style: GoogleFonts.spaceGrotesk(
                    color: _primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  name,
                  style: GoogleFonts.spaceGrotesk(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  amount <= 0
                      ? 'Plano $typeLabel'
                      : 'R\$ ${amount.toStringAsFixed(2)} / $typeLabel',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7),
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: _primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _primary.withValues(alpha: 0.25)),
                  ),
                  child: Text(
                    'O novo valor vale a partir do próximo ciclo. '
                    'A fatura aberta (se houver) mantém o valor atual — '
                    'pague o PIX para liberar o acesso.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      height: 1.4,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Confirmar troca',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(
                    'Cancelar',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.55)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (ok != true || !mounted) return;
    await _switchPlan(planId);
  }

  Future<void> _switchPlan(String planId) async {
    setState(() => _switching = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      final client = auth.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final result = await client.mutation('students:changeMyPlan', {
        'token': token,
        'planId': planId,
      });

      if (!mounted) return;
      final msg = (result['message'] ?? 'Plano atualizado.').toString();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

      await _load();

      final pendingId =
          (result['pendingPaymentId'] ?? result['pendingPayment']?['id'])
              ?.toString();
      if (pendingId != null &&
          pendingId.isNotEmpty &&
          mounted &&
          isMercadoPagoConfiguredFromMember(_member)) {
        final paid = await showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => PixPaymentBottomSheet(paymentId: pendingId),
        );
        if (paid == true) await _load();
      } else if (_paymentStatus != 'paid' && mounted) {
        _tabs.animateTo(1);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  Future<void> _payOpenInvoice() async {
    setState(() => _switching = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      final client = auth.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final payments = await client.query('payments:listMyPayments', {
        'token': token,
      });
      final list = payments is List ? payments : <dynamic>[];
      Map? pending;
      for (final p in list) {
        if (p is! Map) continue;
        final st = p['status']?.toString();
        if (st == 'pending' || st == 'late') {
          pending = p;
          break;
        }
      }
      if (pending == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nenhuma fatura aberta para pagar.')),
        );
        return;
      }
      final id = (pending['_id'] ?? pending['id']).toString();
      if (!mounted) return;
      final paid = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => PixPaymentBottomSheet(paymentId: id),
      );
      if (paid == true) await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF050505),
      body: NestedScrollView(
        headerSliverBuilder: (context, inner) => [
          SliverAppBar(
            pinned: true,
            expandedHeight: 148,
            backgroundColor: const Color(0xFF050505),
            foregroundColor: Colors.white,
            title: Text(
              'Meus Planos',
              style: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w700),
            ),
            actions: [
              IconButton(
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0.7, -0.6),
                        radius: 1.1,
                        colors: [
                          _primary.withValues(alpha: 0.35),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.2),
                          const Color(0xFF050505),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 56,
                    child: Text(
                      'Escolha o ritmo.\nPague. Liberte o tatame.',
                      style: GoogleFonts.spaceGrotesk(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            bottom: TabBar(
              controller: _tabs,
              indicatorColor: _primary,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white54,
              labelStyle: GoogleFonts.spaceGrotesk(
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
              tabs: const [
                Tab(text: 'PLANOS'),
                Tab(text: 'FATURAS'),
              ],
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabs,
          children: [
            _buildPlansTab(),
            const StudentInvoicesPage(embedded: true),
          ],
        ),
      ),
    );
  }

  Widget _buildPlansTab() {
    if (_loading) {
      return Center(
        child: CircularProgressIndicator(color: _primary),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 16),
              ElevatedButton(onPressed: _load, child: const Text('Tentar de novo')),
            ],
          ),
        ),
      );
    }

    final needsPay = _paymentStatus == 'pending' || _paymentStatus == 'late';
    final canPix = isMercadoPagoConfiguredFromMember(_member);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        _CurrentPlanHero(
          primary: _primary,
          planName: _currentPlanName,
          amount: _currentAmount,
          paymentStatus: _paymentStatus,
          dueDay: (_member?['dueDay'] as num?)?.toInt() ?? 10,
          onPay: needsPay && canPix ? _payOpenInvoice : null,
          busy: _switching,
        ),
        if (needsPay && !canPix) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.orangeAccent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.25)),
            ),
            child: const Text(
              'PIX online indisponível: a academia ainda não conectou o Mercado Pago. '
              'Pague no CT (dinheiro) ou peça ao professor para ativar a integração.',
              style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.35),
            ),
          ),
        ],
        const SizedBox(height: 22),
        Text(
          'CATÁLOGO DA ACADEMIA',
          style: GoogleFonts.spaceGrotesk(
            color: Colors.white38,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.8,
          ),
        ),
        const SizedBox(height: 12),
        if (_plans.isEmpty)
          _EmptyPlans(primary: _primary)
        else
          ..._plans.map((plan) {
            final id = (plan['_id'] ?? plan['id'] ?? '').toString();
            final isCurrent = id == _currentPlanId;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _PlanCard(
                plan: plan,
                primary: _primary,
                isCurrent: isCurrent,
                busy: _switching,
                onSelect: isCurrent ? null : () => _confirmAndSwitch(plan),
              ),
            );
          }),
      ],
    );
  }
}

class _CurrentPlanHero extends StatelessWidget {
  final Color primary;
  final String planName;
  final double amount;
  final String paymentStatus;
  final int dueDay;
  final VoidCallback? onPay;
  final bool busy;

  const _CurrentPlanHero({
    required this.primary,
    required this.planName,
    required this.amount,
    required this.paymentStatus,
    required this.dueDay,
    required this.onPay,
    required this.busy,
  });

  @override
  Widget build(BuildContext context) {
    final isPaid = paymentStatus == 'paid';
    final isLate = paymentStatus == 'late';
    final statusColor = isPaid
        ? const Color(0xFF00E676)
        : isLate
            ? const Color(0xFFFF1744)
            : const Color(0xFFFF9100);
    final statusLabel = isPaid
        ? 'LIBERADO'
        : isLate
            ? 'ATRASADO'
            : 'AGUARDANDO PIX';

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                primary.withValues(alpha: 0.28),
                Colors.white.withValues(alpha: 0.04),
                Colors.black.withValues(alpha: 0.35),
              ],
            ),
            border: Border.all(color: primary.withValues(alpha: 0.45), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: primary.withValues(alpha: 0.18),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Icon(Icons.workspace_premium_rounded, color: primary, size: 28),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'PLANO ATUAL',
                style: GoogleFonts.spaceGrotesk(
                  color: Colors.white54,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                planName,
                style: GoogleFonts.spaceGrotesk(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                amount <= 0
                    ? 'Sem mensalidade fixa · venc. dia $dueDay'
                    : 'R\$ ${amount.toStringAsFixed(2)} no próximo ciclo · venc. dia $dueDay',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: 13,
                ),
              ),
              if (onPay != null) ...[
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: busy ? null : onPay,
                    icon: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.qr_code_2_rounded),
                    label: Text(
                      isLate ? 'Pagar e liberar (PIX)' : 'Gerar QR Code PIX',
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final Map<String, dynamic> plan;
  final Color primary;
  final bool isCurrent;
  final bool busy;
  final VoidCallback? onSelect;

  const _PlanCard({
    required this.plan,
    required this.primary,
    required this.isCurrent,
    required this.busy,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final name = (plan['name'] ?? 'Plano').toString();
    final amount = (plan['amount'] as num?)?.toDouble() ?? 0;
    final type = (plan['type'] ?? 'monthly').toString();
    final features = plan['features'];
    final featureList = features is List
        ? features.map((e) => e.toString()).where((e) => e.isNotEmpty).take(4).toList()
        : <String>[];

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: busy ? null : onSelect,
        borderRadius: BorderRadius.circular(22),
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: Colors.white.withValues(alpha: isCurrent ? 0.06 : 0.03),
            border: Border.all(
              color: isCurrent
                  ? primary.withValues(alpha: 0.55)
                  : Colors.white.withValues(alpha: 0.08),
              width: isCurrent ? 1.4 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: GoogleFonts.spaceGrotesk(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (isCurrent)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: primary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'ATUAL',
                        style: TextStyle(
                          color: primary,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                amount <= 0
                    ? (type == 'daily' ? 'Diária' : 'Sob consulta')
                    : 'R\$ ${amount.toStringAsFixed(2)}'
                        '${type == 'daily' ? ' / dia' : ' / mês'}',
                style: TextStyle(
                  color: primary,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (featureList.isNotEmpty) ...[
                const SizedBox(height: 12),
                ...featureList.map(
                  (f) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle_outline, size: 14, color: primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            f,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.7),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (!isCurrent) ...[
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    'Escolher →',
                    style: TextStyle(
                      color: primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyPlans extends StatelessWidget {
  final Color primary;
  const _EmptyPlans({required this.primary});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white10),
      ),
      child: Text(
        'Nenhum plano ativo cadastrado pela academia ainda. '
        'Fale com a recepção.',
        style: TextStyle(color: Colors.white.withValues(alpha: 0.6), height: 1.4),
      ),
    );
  }
}
