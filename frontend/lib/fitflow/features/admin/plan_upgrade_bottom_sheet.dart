import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import 'package:go_router/go_router.dart';

const _kPlans = [
  {
    'id': 'starter',
    'name': 'Starter',
    'amountCents': 5000,
    'priceLabel': 'R\$ 50/mês',
    'description': 'Ideal para academias iniciantes',
    'highlighted': false,
    'features': [
      'Até 100 alunos ativos',
      'Até 5 instrutores',
      'Controle de Mensalidade',
      'Suporte via WhatsApp',
    ],
  },
  {
    'id': 'growth',
    'name': 'Growth',
    'amountCents': 9700,
    'priceLabel': 'R\$ 97/mês',
    'description': 'Para academias em expansão rápida',
    'highlighted': false,
    'features': [
      'Até 200 alunos',
      'Até 5 instrutores',
      'Gestão de mensalidades',
      'Chamada por foto (facial)',
      'App personalizado',
      'Site de divulgação (Básico)',
      'Suporte por WhatsApp',
    ],
  },
  {
    'id': 'pro',
    'name': 'Pro',
    'amountCents': 14700,
    'priceLabel': 'R\$ 147/mês',
    'description': 'Para academias consolidadas',
    'highlighted': true,
    'features': [
      'Até 500 alunos',
      'Até 10 instrutores',
      'Gestão de mensalidades',
      'Chamada por foto (facial)',
      'App personalizado',
      'Site de divulgação (Completo)',
      'Marketing e tutoriais',
      'Suporte prioritário',
    ],
  },
  {
    'id': 'elite',
    'name': 'Elite',
    'amountCents': 24700,
    'priceLabel': 'R\$ 247/mês',
    'description': 'Para academias que buscam alta performance',
    'highlighted': false,
    'features': [
      'Alunos ilimitados',
      'Instrutores ilimitados',
      'Tudo do plano Pro',
      'Relatórios e dashboards avançados',
      'Suporte prioritário VIP',
    ],
  },
  {
    'id': 'white-label',
    'name': 'White-label',
    'amountCents': 44700,
    'priceLabel': 'R\$ 447/mês',
    'description': 'Identidade total da sua academia',
    'highlighted': false,
    'features': [
      'Tudo do plano Elite',
      'Domínio personalizado',
      'Sem marca FightFlow',
      'Launcher personalizado',
      'Onboarding dedicado',
      'Suporte VIP',
    ],
  },
];

class PlanUpgradeBottomSheet extends ConsumerStatefulWidget {
  final String currentPlanName;
  final Map<String, dynamic>? initialPixData;
  final String? initialSubscriptionPaymentId;
  final String? initialSelectedPlanId;

  const PlanUpgradeBottomSheet({
    super.key,
    required this.currentPlanName,
    this.initialPixData,
    this.initialSubscriptionPaymentId,
    this.initialSelectedPlanId,
  });

  @override
  ConsumerState<PlanUpgradeBottomSheet> createState() => _PlanUpgradeBottomSheetState();
}

class _PlanUpgradeBottomSheetState extends ConsumerState<PlanUpgradeBottomSheet> {
  int _selectedIndex = 0;
  bool _loadingPix = false;
  String? _error;
  Map<String, dynamic>? _pixData;
  String? _subscriptionPaymentId;
  Timer? _pollingTimer;
  bool _isPaid = false;

  late final List<Map<String, dynamic>> _upgradePlans;

  @override
  void initState() {
    super.initState();
    final order = ['gratuito', 'starter', 'growth', 'pro', 'elite', 'white-label'];
    final currentIdx = order.indexOf(widget.currentPlanName);
    // Mostra todos os planos diferentes do atual (permite upgrade e downgrade)
    _upgradePlans = _kPlans.where((p) {
      final idx = order.indexOf(p['id'] as String);
      return idx != currentIdx;
    }).toList();

    final targetPlanId = widget.initialSelectedPlanId;
    if (targetPlanId == 'site-addon') {
      final addonPlan = {
        'id': 'site-addon',
        'name': 'Adicional Site da Academia',
        'amountCents': 30000,
        'priceLabel': 'R\$ 300 pago único',
        'description': 'Site de divulgação completo e integrado',
        'highlighted': false,
        'features': [
          'Site institucional próprio',
          'Domínio personalizado ou subdomínio',
          'Integrado com quadro de horários',
          'Grade de turmas atualizada em tempo real',
        ],
      };
      _upgradePlans.clear();
      _upgradePlans.add(addonPlan);
      _selectedIndex = 0;
    } else if (targetPlanId == 'events-addon') {
      final addonPlan = {
        'id': 'events-addon',
        'name': 'Módulo de Eventos & Graduações',
        'amountCents': 3990,
        'priceLabel': 'R\$ 39,90/mês',
        'description': 'Gerenciamento profissional de campeonatos, seminários e graduações',
        'highlighted': false,
        'features': [
          'Gestão de exames de faixas e graduações',
          'Inscrições e vendas online integradas via Pix',
          'Chaves de lutas e cronogramas automatizados',
          'Emissão de certificados digitais inclusa',
        ],
      };
      _upgradePlans.clear();
      _upgradePlans.add(addonPlan);
      _selectedIndex = 0;
    } else if (targetPlanId == 'sponsors-addon') {
      final addonPlan = {
        'id': 'sponsors-addon',
        'name': 'Módulo de Patrocinadores',
        'amountCents': 2990,
        'priceLabel': 'R\$ 29,90/mês',
        'description': 'Monetize com logos no site, telão e cards de luta',
        'highlighted': false,
        'features': [
          'Telão de patrocinadores em eventos ao vivo',
          'Vitrine de marcas no site da academia',
          'Branding em cards de luta e campeonatos',
          'Planos Bronze, Prata e Ouro personalizáveis',
        ],
      };
      _upgradePlans.clear();
      _upgradePlans.add(addonPlan);
      _selectedIndex = 0;
    } else if (targetPlanId == 'store-addon') {
      final addonPlan = {
        'id': 'store-addon',
        'name': 'Loja Online do CT',
        'amountCents': 2990,
        'priceLabel': 'R\$ 29,90/mês',
        'description': 'Catálogo, estoque e vendas com PIX no app dos alunos',
        'highlighted': false,
        'features': [
          'Catálogo de produtos no app do aluno',
          'Controle de estoque e pedidos',
          'Checkout com PIX automático',
          'Venda assistida na recepção',
        ],
      };
      _upgradePlans.clear();
      _upgradePlans.add(addonPlan);
      _selectedIndex = 0;
    } else if (targetPlanId != null) {
      final globalPlan = _kPlans.firstWhere((p) => p['id'] == targetPlanId, orElse: () => _kPlans.first);
      final hasPlan = _upgradePlans.any((p) => p['id'] == targetPlanId);
      if (!hasPlan) {
        _upgradePlans.add(globalPlan);
      }
      final planIdx = _upgradePlans.indexWhere((p) => p['id'] == targetPlanId);
      if (planIdx >= 0) {
        _selectedIndex = planIdx;
      }
    } else {
      final highlightedIdx = _upgradePlans.indexWhere((p) => p['highlighted'] == true);
      if (highlightedIdx >= 0) _selectedIndex = highlightedIdx;
    }

    if (widget.initialPixData != null && widget.initialSubscriptionPaymentId != null) {
      _pixData = widget.initialPixData;
      _subscriptionPaymentId = widget.initialSubscriptionPaymentId;
      _startPolling();
    } else if (widget.initialSelectedPlanId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _generatePix();
      });
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  Map<String, dynamic> get _selected => _upgradePlans[_selectedIndex];

  Color _planAccent(String id) {
    switch (id) {
      case 'growth':
        return const Color(0xFF0284C7);
      case 'pro':
        return const Color(0xFF7C3AED);
      case 'elite':
        return const Color(0xFF059669);
      case 'white-label':
        return const Color(0xFFFFD700);
      case 'site-addon':
        return const Color(0xFFFF6D00);
      case 'events-addon':
        return const Color(0xFF9333EA);
      case 'sponsors-addon':
        return const Color(0xFFF59E0B);
      case 'store-addon':
        return const Color(0xFF10B981);
      default:
        return const Color(0xFFFF6D00);
    }
  }

  // ── PIX ──────────────────────────────────────────────

  Future<void> _generatePix() async {
    setState(() {
      _loadingPix = true;
      _error = null;
      _pixData = null;
    });
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      if (token == null) throw Exception('Sessão expirada. Faça login novamente.');
      final client = auth.authService.client;

      final result = await client.action(
        'platformSubscription:createUpgradePixPayment',
        {'token': token, 'targetPlanName': _selected['id']},
        true,
      );

      if (result == null) throw Exception('Resposta vazia do servidor.');

      final map = Map<String, dynamic>.from(result as Map);
      if (map['success'] != true) {
        throw Exception(map['error']?.toString() ?? 'Erro ao gerar PIX. Tente novamente.');
      }

      if (mounted) {
        setState(() {
          _subscriptionPaymentId = map['subscriptionPaymentId'] as String?;
          _pixData = map;
          _loadingPix = false;
        });
        _startPolling();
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
          context.pop(); // fecha o bottom sheet
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Sessão expirada. Faça login novamente.'),
            backgroundColor: Colors.redAccent,
          ));
          return;
        }
        setState(() {
          _error = errStr.replaceAll('Exception: ', '');
          _loadingPix = false;
        });
      }
    }
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (_subscriptionPaymentId == null || !mounted) return;
      try {
        final auth = ref.read(authNotifierProvider.notifier);
        final token = await auth.authService.getToken();
        if (token == null) return;
        final client = auth.authService.client;
        final result = await client.action(
          'platformSubscription:checkUpgradePaymentStatus',
          {'token': token, 'subscriptionPaymentId': _subscriptionPaymentId},
          true,
        );
        if (result != null && result['isPaid'] == true) {
          _pollingTimer?.cancel();
          if (mounted) setState(() => _isPaid = true);
        }
      } catch (_) {}
    });
  }

  void _copyCode(String code) {
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Código PIX copiado!'),
      backgroundColor: Color(0xFFFF6D00),
      duration: Duration(seconds: 2),
    ));
  }

  // ── Build ─────────────────────────────────────────────

  Widget _buildLoadingPixView() {
    final accent = _planAccent(_selected['id'] as String);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              valueColor: AlwaysStoppedAnimation(accent),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Gerando pagamento PIX...',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Estamos gerando o QR Code para o plano ${_selected['name']}. Por favor, aguarde.',
            style: const TextStyle(color: Colors.white54, fontSize: 13),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0F0F0F),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: Color(0xFF2A2A2A)),
          left: BorderSide(color: Color(0xFF2A2A2A)),
          right: BorderSide(color: Color(0xFF2A2A2A)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                child: _upgradePlans.isEmpty
                    ? _buildAlreadyMax()
                    : _pixData != null
                        ? _buildPixView()
                        : (_loadingPix && widget.initialSelectedPlanId != null)
                            ? _buildLoadingPixView()
                            : _buildPlanSelector(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Plan Selector ─────────────────────────────────────

  Widget _buildPlanSelector() {
    final accent = _planAccent(_selected['id'] as String);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Escolha seu novo plano',
            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          const Text(
            'Faça upgrade a qualquer momento',
            style: TextStyle(color: Colors.white38, fontSize: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ..._upgradePlans.asMap().entries.map((e) => _buildPlanCard(e.key, e.value)),
          const SizedBox(height: 16),
          if (_error != null) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_loadingPix)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation(Color(0xFFFF6D00)),
                ),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [accent, accent.withValues(alpha: 0.75)],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _generatePix,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.qr_code, color: Colors.white),
                        const SizedBox(width: 10),
                        Text(
                          'Gerar PIX · ${_selected['priceLabel']}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPlanCard(int index, Map<String, dynamic> plan) {
    final isSelected = _selectedIndex == index;
    final accent = _planAccent(plan['id'] as String);
    final isHighlighted = plan['highlighted'] == true;
    final features = (plan['features'] as List<dynamic>).cast<String>();

    return GestureDetector(
      onTap: () => setState(() => _selectedIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? accent.withValues(alpha: 0.08) : const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? accent : const Color(0xFF2A2A2A),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: isSelected ? accent : Colors.white30, width: 2),
                    color: isSelected ? accent : Colors.transparent,
                  ),
                  child: isSelected
                      ? const Icon(Icons.check, color: Colors.white, size: 14)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          plan['name'] as String,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.white70,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      if (isHighlighted) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: accent.withValues(alpha: 0.5)),
                          ),
                          child: Text(
                            'POPULAR',
                            style: TextStyle(
                              color: accent,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Text(
                  plan['priceLabel'] as String,
                  style: TextStyle(
                    color: isSelected ? accent : Colors.white54,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(left: 34),
              child: Text(
                plan['description'] as String,
                style: const TextStyle(color: Colors.white38, fontSize: 12),
              ),
            ),
            if (isSelected) ...[
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.only(left: 34),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: features
                      .map((f) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: accent.withValues(alpha: 0.25)),
                            ),
                            child: Text(
                              f,
                              style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w500),
                            ),
                          ))
                      .toList(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── PIX View ─────────────────────────────────────────

  Widget _buildPixView() {
    if (_isPaid) return _buildPaidView();

    final qrBase64 = _pixData?['mercadopagoQrCodeBase64'] as String?;
    final qrCode = _pixData?['mercadopagoQrCode'] as String?;
    final amountCents = (_pixData?['amountCents'] as num?)?.toInt() ?? 0;
    final accent = _planAccent(_selected['id'] as String);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.of(context).viewInsets.bottom + 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            children: [
              GestureDetector(
                onTap: () {
                  _pollingTimer?.cancel();
                  if (widget.initialPixData != null) {
                    context.pop();
                  } else {
                    setState(() => _pixData = null);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.arrow_back_ios_new, color: Colors.white54, size: 16),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Pagamento via PIX',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'R\$ ${(amountCents / 100).toStringAsFixed(2).replaceAll('.', ',')}',
            style: TextStyle(color: accent, fontSize: 32, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            _selected['id'] == 'site-addon'
                ? 'Ativação Adicional Site · Único'
                : _selected['id'] == 'events-addon'
                    ? 'Ativação Adicional Eventos · Mensal'
                    : _selected['id'] == 'sponsors-addon'
                        ? 'Ativação Adicional Patrocinadores · Mensal'
                        : _selected['id'] == 'store-addon'
                            ? 'Ativação Adicional Loja Online · Mensal'
                            : 'Plano ${_selected['name']} · Mensal',
            style: const TextStyle(color: Colors.white38, fontSize: 13),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          if (qrBase64 != null && qrBase64.isNotEmpty)
            Center(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Image.memory(
                  base64Decode(qrBase64),
                  width: 180,
                  height: 180,
                  fit: BoxFit.contain,
                ),
              ),
            )
          else
            Center(
              child: Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1A1A),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation(Color(0xFFFF6D00)),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 20),
          // Status
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation(accent),
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'Aguardando confirmação do pagamento...',
                  style: TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (qrCode != null && qrCode.isNotEmpty)
            OutlinedButton.icon(
              onPressed: () => _copyCode(qrCode),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white70,
                side: const BorderSide(color: Color(0xFF2A2A2A)),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.copy_outlined, size: 18),
              label: const Text('Copiar Código PIX', style: TextStyle(fontSize: 13)),
            ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: Colors.white38, size: 16),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'O upgrade é ativado automaticamente após a confirmação do pagamento.',
                    style: TextStyle(color: Colors.white38, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaidView() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      child: Column(
        children: [
          const SizedBox(height: 16),
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: Colors.greenAccent.withValues(alpha: 0.1),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.4), width: 2),
            ),
            child: const Icon(Icons.check, color: Colors.greenAccent, size: 40),
          ),
          const SizedBox(height: 20),
          Text(
            _selected['id'] == 'site-addon' || _selected['id'] == 'events-addon' || _selected['id'] == 'sponsors-addon' || _selected['id'] == 'store-addon'
                ? 'Adicional Ativado!'
                : 'Upgrade Confirmado!',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 22),
          ),
          const SizedBox(height: 10),
          Text(
            _selected['id'] == 'site-addon'
                ? 'O adicional Site da Academia foi ativado com sucesso.'
                : _selected['id'] == 'events-addon'
                    ? 'O adicional Módulo de Eventos & Graduações foi ativado com sucesso.'
                    : _selected['id'] == 'sponsors-addon'
                        ? 'O adicional Módulo de Patrocinadores foi ativado com sucesso.'
                        : _selected['id'] == 'store-addon'
                            ? 'O adicional Loja Online do CT foi ativado com sucesso.'
                            : 'Seu plano foi atualizado para ${_selected['name']} com sucesso.',
            style: const TextStyle(color: Colors.white60, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => context.pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.greenAccent.shade700,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text(
                'Fechar',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlreadyMax() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      child: Column(
        children: [
          const SizedBox(height: 16),
          const Icon(Icons.star, color: Color(0xFFFFD700), size: 60),
          const SizedBox(height: 16),
          const Text(
            'Você está no plano máximo!',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20),
          ),
          const SizedBox(height: 8),
          const Text(
            'Aproveite todos os recursos do plano White-label.',
            style: TextStyle(color: Colors.white38),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: () => context.pop(),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white54,
              side: const BorderSide(color: Color(0xFF2A2A2A)),
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 32),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }
}
