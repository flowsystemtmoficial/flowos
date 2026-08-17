import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import 'plan_upgrade_bottom_sheet.dart';
import 'package:go_router/go_router.dart';

class SubscriptionPage extends ConsumerStatefulWidget {
  const SubscriptionPage({super.key});

  @override
  ConsumerState<SubscriptionPage> createState() => _SubscriptionPageState();
}

class _SubscriptionPageState extends ConsumerState<SubscriptionPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnim;

  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _planData;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeController, curve: Curves.easeOut);
    _loadPlan();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _loadPlan() async {
    setState(() { _loading = true; _error = null; });
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      final client = auth.authService.client;
      if (token == null) throw Exception('Sessão expirada. Faça login novamente.');
      final data = await client.query(
        'platformSubscription:getMyPlan',
        {'token': token},
        true, // skipToken: evita injeção dupla
      );
      if (mounted) {
        setState(() {
          _planData = data != null ? Map<String, dynamic>.from(data as Map) : {};
          _loading = false;
        });
        _fadeController.forward(from: 0);
      }
    } catch (e) {
      if (mounted) {
        final errStr = e.toString();
        if (errStr.contains('Sessão expirada') ||
            errStr.contains('Sessão inválida') ||
            errStr.contains('Não autenticado') ||
            errStr.contains('Token ausente')) {
          final auth = ref.read(authNotifierProvider.notifier);
          auth.logout();
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Sessão expirada. Faça login novamente.'),
            backgroundColor: Colors.redAccent,
          ));
          Navigator.of(context).popUntil((route) => route.isFirst);
          return;
        }
        setState(() {
          _error = errStr.replaceAll('Exception: ', '');
          _loading = false;
        });
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: AnimatedBackground(
        child: SafeArea(
          child: Column(
            children: [
              _buildAppBar(),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(Color(0xFFFF6D00))))
                    : _error != null
                        ? _buildError()
                        : FadeTransition(opacity: _fadeAnim, child: _buildContent()),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Color(0xFF0F0F0F),
        border: Border(bottom: BorderSide(color: Color(0xFF1E1E1E))),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => context.pop(),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
            ),
          ),
          const SizedBox(width: 12),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Meu Plano', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              Text('Assinatura FightFlow', style: TextStyle(color: Colors.white38, fontSize: 12)),
            ],
          ),
          const Spacer(),
          IconButton(
            onPressed: _loadPlan,
            icon: const Icon(Icons.refresh, color: Colors.white54, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    final data = _planData!;
    final planName = (data['planName'] ?? 'gratuito').toString();
    final planStatus = (data['planStatus'] ?? 'trial').toString();
    final renewalAt = (data['renewalAt'] as num?)?.toInt();
    
    Map<String, dynamic>? planInfo;
    if (data['planInfo'] != null) {
      planInfo = Map<String, dynamic>.from(data['planInfo'] as Map);
    }
    
    final history = (data['paymentHistory'] as List<dynamic>?) ?? [];

    return RefreshIndicator(
      onRefresh: _loadPlan,
      color: const Color(0xFFFF6D00),
      backgroundColor: const Color(0xFF161616),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
        children: [
          _buildPlanCard(planName, planStatus, renewalAt, planInfo),
          const SizedBox(height: 16),
          if (planInfo != null) _buildFeaturesCard(planInfo),
          const SizedBox(height: 16),
          _buildUpgradeButton(planName),
          const SizedBox(height: 28),
          if (history.isNotEmpty) ...[
            _buildSectionTitle('Histórico de Pagamentos'),
            const SizedBox(height: 12),
            ...history.map((p) {
              if (p == null) return const SizedBox.shrink();
              return _buildHistoryItem(Map<String, dynamic>.from(p as Map));
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildPlanCard(String planName, String planStatus, int? renewalAt, Map<String, dynamic>? planInfo) {
    final (planColor, planGradient) = _planColors(planName);
    final statusLabel = _statusLabel(planStatus);
    final statusColor = _statusColor(planStatus);
    final priceCents = (planInfo?['amountCents'] as num?)?.toInt() ?? 0;
    final priceStr = priceCents == 0 ? 'Grátis' : 'R\$ ${(priceCents / 100).toStringAsFixed(0)}/mês';

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF161616),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            planColor.withValues(alpha: 0.12),
            Colors.white.withValues(alpha: 0.01),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: planColor.withValues(alpha: 0.3), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: planGradient),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.workspace_premium, color: Colors.white, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PLANO ${planName.toUpperCase()}',
                      style: TextStyle(color: planColor, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.5),
                    ),
                    const SizedBox(height: 4),
                    Text(priceStr, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor.withValues(alpha: 0.4)),
                ),
                child: Text(statusLabel, style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          if (renewalAt != null) ...[
            const SizedBox(height: 20),
            const Divider(color: Colors.white10),
            const SizedBox(height: 14),
            Row(
              children: [
                const Icon(Icons.calendar_today_outlined, color: Colors.white38, size: 16),
                const SizedBox(width: 8),
                Text(
                  'Renovação: ${_formatDate(renewalAt)}',
                  style: const TextStyle(color: Colors.white60, fontSize: 13),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFeaturesCard(Map<String, dynamic> planInfo) {
    final features = (planInfo['features'] as List<dynamic>?) ?? [];
    return _glassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Recursos Incluídos', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
          const SizedBox(height: 14),
          ...features.map((f) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Container(
                  width: 22, height: 22,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6D00).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(Icons.check, color: Color(0xFFFF6D00), size: 14),
                ),
                const SizedBox(width: 12),
                Text(f.toString(), style: const TextStyle(color: Colors.white70, fontSize: 13)),
              ],
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildUpgradeButton(String currentPlan) {
    final isMaxPlan = currentPlan == 'white-label';
    return Container(
      decoration: BoxDecoration(
        gradient: isMaxPlan
            ? null
            : const LinearGradient(colors: [Color(0xFFFF6D00), Color(0xFFFF9100)]),
        color: isMaxPlan ? Colors.white.withValues(alpha: 0.06) : null,
        borderRadius: BorderRadius.circular(16),
      ),
      child: ElevatedButton.icon(
        onPressed: isMaxPlan ? null : _openUpgradeSheet,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        icon: Icon(isMaxPlan ? Icons.star : Icons.rocket_launch_outlined, color: Colors.white),
        label: Text(
          isMaxPlan ? 'Você está no plano máximo' : 'Fazer Upgrade de Plano',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold));
  }

  Widget _buildHistoryItem(Map<String, dynamic> p) {
    final status = p['status'] as String? ?? 'pending';
    final planName = p['planName'] as String? ?? '';
    final amountCents = (p['amountCents'] as num?)?.toInt() ?? 0;
    final paidAt = (p['paidAt'] as num?)?.toInt();
    final isPaid = status == 'paid';
    final isPending = status == 'pending';

    final cardContent = Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isPaid 
                ? Colors.greenAccent.withValues(alpha: 0.1) 
                : isPending 
                    ? const Color(0xFFFF9100).withValues(alpha: 0.1)
                    : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            isPaid 
                ? Icons.check_circle_outline 
                : isPending 
                    ? Icons.payment_outlined
                    : Icons.schedule_outlined,
            color: isPaid 
                ? Colors.greenAccent 
                : isPending 
                    ? const Color(0xFFFF9100)
                    : Colors.white38,
            size: 20,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Plano ${planName.toUpperCase()}', 
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)
              ),
              const SizedBox(height: 2),
              Text(
                isPaid && paidAt != null 
                    ? 'Pago em ${_formatDate(paidAt)}' 
                    : isPending 
                        ? 'Pendente (Toque para ver PIX)' 
                        : status.toUpperCase(),
                style: TextStyle(
                  color: isPending ? const Color(0xFFFF9100) : Colors.white38, 
                  fontSize: 11,
                  fontWeight: isPending ? FontWeight.bold : null,
                ),
              ),
            ],
          ),
        ),
        Row(
          children: [
            Text(
              'R\$ ${(amountCents / 100).toStringAsFixed(0)}',
              style: TextStyle(
                color: isPaid 
                    ? Colors.greenAccent 
                    : isPending 
                        ? const Color(0xFFFF9100)
                        : Colors.white54,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            if (isPending) ...[
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_ios, color: Color(0xFFFF9100), size: 12),
            ],
          ],
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: isPending
            ? () {
                final pixData = {
                  'mercadopagoQrCodeBase64': p['mercadopagoQrCodeBase64'],
                  'mercadopagoQrCode': p['mercadopagoQrCode'],
                  'amountCents': amountCents,
                };
                _openUpgradeSheet(
                  initialPixData: pixData,
                  initialSubscriptionPaymentId: p['_id'] as String?,
                  initialSelectedPlanId: planName,
                );
              }
            : null,
        child: _glassCard(
          child: cardContent,
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
            const SizedBox(height: 16),
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60)),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loadPlan,
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6D00)),
              child: const Text('Tentar Novamente'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _glassCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF161616),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: child,
    );
  }


  void _openUpgradeSheet({
    Map<String, dynamic>? initialPixData,
    String? initialSubscriptionPaymentId,
    String? initialSelectedPlanId,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => PlanUpgradeBottomSheet(
        currentPlanName: _planData?['planName'] as String? ?? 'gratuito',
        initialPixData: initialPixData,
        initialSubscriptionPaymentId: initialSubscriptionPaymentId,
        initialSelectedPlanId: initialSelectedPlanId,
      ),
    );
    if (result == true && mounted) {
      _loadPlan();
    }
  }


  // Helpers
  (Color, List<Color>) _planColors(String plan) {
    switch (plan) {
      case 'growth':
        return (const Color(0xFF0284C7), [const Color(0xFF0284C7), const Color(0xFF0EABF4)]);
      case 'pro':
        return (const Color(0xFF7C3AED), [const Color(0xFF7C3AED), const Color(0xFF4F46E5)]);
      case 'elite':
        return (const Color(0xFF059669), [const Color(0xFF059669), const Color(0xFF10B981)]);
      case 'white-label':
        return (const Color(0xFFFFD700), [const Color(0xFFFFD700), const Color(0xFFFF9100)]);
      default:
        return (const Color(0xFFFF6D00), [const Color(0xFFFF6D00), const Color(0xFFFF9100)]);
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'active': return 'ATIVO';
      case 'trial': return 'TRIAL';
      case 'overdue': return 'VENCIDO';
      case 'cancelled': return 'CANCELADO';
      default: return status.toUpperCase();
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'active': return Colors.greenAccent;
      case 'trial': return const Color(0xFFFF9100);
      case 'overdue': return Colors.redAccent;
      default: return Colors.white38;
    }
  }

  String _formatDate(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}
