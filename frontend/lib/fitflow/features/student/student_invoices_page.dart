import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../shared/pix_payment_bottom_sheet.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/client_config.dart';
import '../../core/utils/mercadopago_config.dart';

class StudentInvoicesPage extends ConsumerStatefulWidget {
  /// Quando true, omite Scaffold/AppBar (uso como aba dentro de Meus Planos).
  final bool embedded;

  const StudentInvoicesPage({super.key, this.embedded = false});

  @override
  ConsumerState<StudentInvoicesPage> createState() => _StudentInvoicesPageState();
}

class _StudentInvoicesPageState extends ConsumerState<StudentInvoicesPage> with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  Map<String, dynamic>? _profile;
  List<dynamic> _payments = [];
  Map<String, dynamic>? _dailyEligibility;
  bool _creatingDaily = false;
  String? _error;

  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _loadData();
  }

  @override
  void dispose() {
    _animationController.dispose();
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

      // Fetch student profile to get finalAmount, paymentStatus, etc.
      final profileData = await client.query('members:getMe', {
        'token': token,
      });

      // Fetch student payments
      final paymentsData = await client.query('payments:listMyPayments', {
        'token': token,
      });

      Map<String, dynamic>? dailyEligibility;
      try {
        final dailyData = await client.mutation('payments:getMyDailyEligibility', {
          'token': token,
        });
        if (dailyData is Map) {
          dailyEligibility = Map<String, dynamic>.from(dailyData);
        }
      } catch (e) {
        debugPrint('Diária eligibility: $e');
      }

      setState(() {
        _profile = profileData;
        _payments = paymentsData ?? [];
        _dailyEligibility = dailyEligibility;
        _isLoading = false;
      });
      unawaited(_animationController.forward(from: 0.0));
    } catch (e) {
      final errorStr = e.toString().toLowerCase();
      final isNetwork = errorStr.contains('socketexception') ||
          errorStr.contains('handshakeexception') ||
          errorStr.contains('failed host lookup') ||
          errorStr.contains('certificate_verify_failed') ||
          errorStr.contains('connection failed') ||
          errorStr.contains('clientexception') ||
          errorStr.contains('network') ||
          errorStr.contains('offline') ||
          errorStr.contains('connection closed') ||
          errorStr.contains('connection abort');
      setState(() {
        _error = isNetwork
            ? 'Sem conexão com a internet. Verifique sua conexão e tente novamente.'
            : e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  String _formatReferenceMonth(String? ref) {
    if (ref == null || ref.isEmpty) return '—';
    final parts = ref.split('-');
    if (parts.length == 2) {
      final year = parts[0];
      final month = int.tryParse(parts[1]);
      if (month != null && month >= 1 && month <= 12) {
        const months = [
          'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho',
          'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro'
        ];
        return '${months[month - 1]} de $year';
      }
    }
    if (parts.length == 3) {
      return '${parts[2]}/${parts[1]}/${parts[0]}';
    }
    return ref;
  }

  String _formatDate(dynamic dateVal) {
    if (dateVal == null) return '—';
    if (dateVal is num) {
      try {
        final dt = DateTime.fromMillisecondsSinceEpoch(dateVal.toInt()).toLocal();
        return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
      } catch (e) {
        return '—';
      }
    }
    if (dateVal is! String) return dateVal.toString();
    final String dateStr = dateVal;
    if (dateStr.isEmpty) return '—';
    try {
      if (dateStr.contains('T')) {
        final dt = DateTime.parse(dateStr).toLocal();
        return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
      } else {
        final parts = dateStr.split('-');
        if (parts.length == 3) {
          final year = int.tryParse(parts[0]);
          final month = int.tryParse(parts[1]);
          final day = int.tryParse(parts[2]);
          if (year != null && month != null && day != null) {
            return '${day.toString().padLeft(2, '0')}/${month.toString().padLeft(2, '0')}/$year';
          }
        }
      }
      return dateStr;
    } catch (e) {
      return dateStr;
    }
  }

  String _getPaymentTypeLabel(String? type) {
    switch (type) {
      case 'monthly':
        return 'Mensalidade';
      case 'daily':
        return 'Diária';
      case 'event':
        return 'Inscrição de Evento';
      case 'store':
        return 'Pedido da Loja';
      case 'sponsor':
        return 'Patrocínio';
      default:
        return 'Cobrança';
    }
  }

  String _getPaymentMethodLabel(String? method) {
    switch (method) {
      case 'pix':
        return 'PIX';
      case 'credit_card':
        return 'Cartão de Crédito';
      case 'debit_card':
        return 'Cartão de Débito';
      case 'cash':
        return 'Dinheiro';
      case 'bank_transfer':
        return 'Transferência Bancária';
      case 'stripe':
        return 'Stripe';
      case 'partnership':
        return 'Parceria';
      default:
        return 'Outro';
    }
  }

  Future<void> _showPixPaymentModal(String paymentId) async {
    if (!isMercadoPagoConfiguredFromGetMe(_profile)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'PIX online indisponível: Mercado Pago não conectado neste CT.',
          ),
        ),
      );
      return;
    }
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return PixPaymentBottomSheet(paymentId: paymentId);
      },
    );
    if (result == true) {
      await _loadData();
    }
  }

  Future<void> _payDaily() async {
    if (_creatingDaily) return;
    setState(() => _creatingDaily = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final today = _dailyEligibility?['todayPayment'];
      String? paymentId = today is Map ? today['_id']?.toString() : null;
      final todayStatus = today is Map ? today['status']?.toString() : null;

      if (paymentId != null && todayStatus == 'paid') {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Você já pagou a diária de hoje.')),
        );
        return;
      }

      if (paymentId == null || todayStatus != 'pending') {
        final created = await client.mutation('payments:createMyDailyPayment', {
          'token': token,
        });
        paymentId = created['paymentId']?.toString();
      }

      if (paymentId == null || paymentId.isEmpty) {
        throw Exception('Não foi possível gerar a diária.');
      }

      if (!mounted) return;
      await _showPixPaymentModal(paymentId);
      await _loadData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
        ),
      );
    } finally {
      if (mounted) setState(() => _creatingDaily = false);
    }
  }

  Widget _buildDailyCard() {
    final eligible = _dailyEligibility?['eligible'] == true;
    if (!eligible) return const SizedBox.shrink();

    final dailyPlan = _dailyEligibility?['dailyPlan'];
    final today = _dailyEligibility?['todayPayment'];
    final amount = dailyPlan is Map
        ? (dailyPlan['amount'] as num?)?.toDouble() ?? 0
        : 0.0;
    final todayStatus = today is Map ? today['status']?.toString() : null;
    final alreadyPaid = todayStatus == 'paid';
    final hasPending = todayStatus == 'pending';

    return _buildGlassCard(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: ClientConfig.primaryColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.today_rounded,
                    color: ClientConfig.primaryColor,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'DIÁRIA DE HOJE',
                        style: TextStyle(
                          color: Colors.white38,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        alreadyPaid
                            ? 'Diária paga'
                            : hasPending
                                ? 'PIX pendente'
                                : 'Treino avulso',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                if (amount > 0)
                  Text(
                    'R\$ ${amount.toStringAsFixed(2)}',
                    style: TextStyle(
                      color: alreadyPaid
                          ? const Color(0xFF00E676)
                          : ClientConfig.primaryColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              alreadyPaid
                  ? 'Você já liberou o treino de hoje.'
                  : isMercadoPagoConfiguredFromGetMe(_profile)
                      ? 'Sem mensalidade — pague a diária por PIX para treinar hoje.'
                      : 'Sem mensalidade — pague a diária no CT (PIX online ainda não disponível).',
              style: const TextStyle(color: Colors.white60, fontSize: 13, height: 1.35),
            ),
            if (!alreadyPaid && isMercadoPagoConfiguredFromGetMe(_profile)) ...[
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _creatingDaily ? null : _payDaily,
                style: ElevatedButton.styleFrom(
                  backgroundColor: ClientConfig.primaryColor,
                  foregroundColor: Colors.black,
                  disabledBackgroundColor:
                      ClientConfig.primaryColor.withValues(alpha: 0.4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: _creatingDaily
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        hasPending ? 'Continuar PIX' : 'Pagar diária com PIX',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _restartPayment(String paymentId) async {
    final authProvider = ref.read(authNotifierProvider.notifier);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF161616),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Colors.white10),
        ),
        title: Row(
          children: [
            Icon(Icons.refresh, color: ClientConfig.primaryColor),
            const SizedBox(width: 10),
            const Text(
              'Reiniciar Pagamento',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: const Text(
          'Deseja reativar esta fatura? O vencimento será atualizado para hoje, definindo este como seu novo dia de vencimento mensal.',
          style: TextStyle(color: Colors.white70, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          TextButton(
            onPressed: () => context.pop(true),
            child: Text(
              'Reiniciar',
              style: TextStyle(color: ClientConfig.primaryColor, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('payments:restartPayment', {
        'token': token,
        'id': paymentId,
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mensalidade reativada com sucesso!')),
      );
      await _loadData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao reiniciar pagamento: $e')),
      );
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _showCashPaymentInstructions(Map<String, dynamic> payment) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF161616),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Colors.white10),
          ),
          title: Row(
            children: [
              Icon(Icons.payments, color: ClientConfig.primaryColor),
              const SizedBox(width: 10),
              const Text(
                'Pagamento no CT',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Para realizar o pagamento em dinheiro:',
                style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              const Text(
                '1. Dirija-se à recepção do seu Centro de Treinamento (CT).\n'
                '2. Informe a mensalidade de referência ao atendente.\n'
                '3. Realize o pagamento em dinheiro diretamente.\n'
                '4. O administrador dará a baixa manual da fatura no sistema assim que receber o valor.',
                style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.5),
              ),
              const SizedBox(height: 16),
              if (payment['amount'] != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Valor a pagar:',
                        style: TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      Text(
                        'R\$ ${(payment['amount'] as num).toDouble().toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Color(0xFF00E676),
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => context.pop(),
              child: Text(
                'Entendi',
                style: TextStyle(color: ClientConfig.primaryColor, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAnimatedWidget({required int delay, required Widget child}) {
    final animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: Interval(
          delay / 1000,
          (delay + 400) / 1000,
          curve: Curves.easeOutCubic,
        ),
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, widget) {
        return Opacity(
          opacity: animation.value,
          child: Transform.translate(
            offset: Offset(0, 30 * (1 - animation.value)),
            child: widget,
          ),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) {
      return _buildEmbeddedSection();
    }

    final size = MediaQuery.of(context).size;
    final body = Stack(
        children: [
          // Background Glow Blobs
          Positioned(
            top: -size.height * 0.15,
            right: -size.width * 0.3,
            child: Container(
              width: size.width * 0.9,
              height: size.width * 0.9,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                ),
            ),
          ),
          Positioned(
            bottom: -size.height * 0.25,
            left: -size.width * 0.35,
            child: Container(
              width: size.width,
              height: size.width,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                ),
            ),
          ),
          _isLoading
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
                          strokeWidth: 3,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Carregando financeiro...',
                        style: TextStyle(color: Colors.white54, fontSize: 14),
                      ),
                    ],
                  ),
                )
              : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: const Color(0xFF231F1C),
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: const Color(0x0FFFFFFF)),
                              ),
                              child: Column(
                                children: [
                                  const Icon(Icons.cloud_off_outlined, color: Colors.redAccent, size: 64),
                                  const SizedBox(height: 20),
                                  const Text(
                                    'Ops! Algo deu errado',
                                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _error!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(color: Colors.white54, fontSize: 14),
                                  ),
                                  const SizedBox(height: 24),
                                  ElevatedButton.icon(
                                    onPressed: _loadData,
                                    icon: const Icon(Icons.refresh),
                                    label: const Text('Tentar Novamente'),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: ClientConfig.primaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadData,
                      color: ClientConfig.primaryColor,
                      backgroundColor: const Color(0xFF231F1C),
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 110.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildAnimatedWidget(
                              delay: 0,
                              child: _buildStatusCard(),
                            ),
                            if (_dailyEligibility?['eligible'] == true) ...[
                              const SizedBox(height: 16),
                              _buildAnimatedWidget(
                                delay: 50,
                                child: _buildDailyCard(),
                              ),
                            ],
                            const SizedBox(height: 24),
                            _buildAnimatedWidget(
                              delay: 100,
                              child: const Padding(
                                padding: EdgeInsets.only(left: 4.0, bottom: 12.0),
                                child: Text(
                                  'HISTÓRICO DE FATURAS',
                                  style: TextStyle(
                                    color: Colors.white54,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                              ),
                            ),
                            if (_payments.isEmpty)
                              _buildAnimatedWidget(
                                delay: 150,
                                child: _buildGlassCard(
                                  child: const Padding(
                                    padding: EdgeInsets.all(24.0),
                                    child: Center(
                                      child: Text(
                                        'Nenhuma fatura registrada no momento.',
                                        style: TextStyle(color: Colors.white38, fontSize: 13),
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            else
                              ...List.generate(_payments.length, (index) {
                                final payment = _payments[index];
                                return _buildAnimatedWidget(
                                  delay: 150 + (index * 50),
                                  child: _buildInvoiceItem(payment),
                                );
                              }),
                          ],
                        ),
                      ),
                    ),
        ],
      );

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: const Color(0xFF000000),
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Minhas Faturas',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: _loadData,
          ),
        ],
      ),
      body: body,
    );
  }

  Widget _buildEmbeddedSection() {
    if (_isLoading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: ClientConfig.primaryColor,
            ),
          ),
        ),
      );
    }
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          children: [
            Text(_error!, style: const TextStyle(color: Colors.white54)),
            TextButton(
              onPressed: _loadData,
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_dailyEligibility?['eligible'] == true) ...[
          _buildDailyCard(),
          const SizedBox(height: 16),
        ],
        if (_payments.isEmpty)
          _buildGlassCard(
            child: const Padding(
              padding: EdgeInsets.all(24.0),
              child: Center(
                child: Text(
                  'Nenhuma fatura registrada no momento.',
                  style: TextStyle(color: Colors.white38, fontSize: 13),
                ),
              ),
            ),
          )
        else
          ..._payments.map((payment) => _buildInvoiceItem(payment)),
      ],
    );
  }

  Widget _buildStatusCard() {
    final member = _profile?['member'] ?? {};
    final membershipStatus = (member['status'] as String?)?.toLowerCase() ?? 'active';
    final paymentStatus = member['paymentStatus'] ?? 'pending';
    final finalAmount = (member['finalAmount'] ?? 0.0).toDouble();
    final dueDay = member['dueDay'] ?? 10;
    final dailyEligible = _dailyEligibility?['eligible'] == true;
    final todayPaid = _dailyEligibility?['todayPayment'] is Map &&
        _dailyEligibility!['todayPayment']['status'] == 'paid';

    final isMembershipPaused = membershipStatus == 'suspended' || membershipStatus == 'inactive';
    final isPaid = paymentStatus == 'paid' && !isMembershipPaused;
    final isLate = paymentStatus == 'late' && !isMembershipPaused;
    final isCancelled = isMembershipPaused || (_payments.any(
      (p) => p['status'] == 'cancelled' && p['type'] == 'monthly',
    ) && !isPaid && !isLate);

    Color statusColor;
    IconData statusIcon;
    String statusTitle;
    String statusSubtitle;

    if (dailyEligible) {
      statusColor = todayPaid ? const Color(0xFF00E676) : ClientConfig.primaryColor;
      statusIcon = todayPaid
          ? Icons.check_circle_outline_rounded
          : Icons.fitness_center_rounded;
      statusTitle = todayPaid ? 'Diária em dia' : 'Plano avulso';
      statusSubtitle = todayPaid
          ? 'Treino de hoje liberado. Sem mensalidade ativa.'
          : 'Você não tem mensalidade. Use a diária abaixo para treinar hoje.';
    } else if (isPaid) {
      statusColor = const Color(0xFF00E676);
      statusIcon = Icons.check_circle_outline_rounded;
      statusTitle = 'Mensalidade em Dia';
      statusSubtitle =
          'Sua situação está regularizada. Próximo vencimento no dia $dueDay.';
    } else if (isLate) {
      statusColor = const Color(0xFFFF1744);
      statusIcon = Icons.error_outline_rounded;
      statusTitle = 'Mensalidade Atrasada';
      statusSubtitle =
          'Regularize seu plano de R\$ ${finalAmount.toStringAsFixed(2)}.';
    } else if (isCancelled) {
      statusColor = Colors.blueGrey;
      statusIcon = Icons.pause_circle_outline_rounded;
      statusTitle = membershipStatus == 'inactive'
          ? 'Assinatura Inativa'
          : 'Mensalidade Pausada';
      statusSubtitle = membershipStatus == 'inactive'
          ? 'Sua assinatura foi encerrada pelo seu CT. '
              'Entre em contato para voltar quando quiser.'
          : 'Sua cobrança foi pausada pelo seu CT. '
              'Você pode reativar sua assinatura a qualquer momento.';
    } else {
      statusColor = const Color(0xFFFF9100);
      statusIcon = Icons.schedule_outlined;
      statusTitle = 'Mensalidade Pendente';
      statusSubtitle =
          'Seu plano de R\$ ${finalAmount.toStringAsFixed(2)} vence dia $dueDay.';
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          padding: const EdgeInsets.all(20.0),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: statusColor.withValues(alpha: 0.2),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: statusColor.withValues(alpha: 0.06),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(statusIcon, color: statusColor, size: 28),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'SITUAÇÃO FINANCEIRA',
                          style: TextStyle(
                            color: Colors.white38,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          statusTitle,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                statusSubtitle,
                style: const TextStyle(
                  color: Colors.white60,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              if (!dailyEligible && finalAmount > 0) ...[
                const SizedBox(height: 16),
                const Divider(color: Colors.white10),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Valor Mensal do Plano',
                      style: TextStyle(color: Colors.white38, fontSize: 13),
                    ),
                    Text(
                      'R\$ ${finalAmount.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInvoiceItem(dynamic payment) {
    final status = payment['status'] ?? 'pending';
    final refMonth = payment['referenceMonth'] ?? '';
    final type = payment['type'] ?? 'monthly';
    final expectedAmount = (payment['expectedAmount'] ?? 0.0).toDouble();
    final paidAmount = (payment['paidAmount'] ?? 0.0).toDouble();
    final dueDate = payment['dueDate'];
    final paidAt = payment['paidAt'];
    final paymentMethod = payment['paymentMethod'];

    final isPaid = status == 'paid';
    final isLate = status == 'late';
    final isCancelled = status == 'cancelled';

    Color statusColor;
    String statusLabel;
    if (isPaid) {
      statusColor = const Color(0xFF00E676);
      statusLabel = 'Paga';
    } else if (isLate) {
      statusColor = const Color(0xFFFF1744);
      statusLabel = 'Atrasada';
    } else if (isCancelled) {
      statusColor = Colors.white38;
      statusLabel = 'Cancelada';
    } else {
      statusColor = const Color(0xFFFF9100);
      statusLabel = 'Pendente';
    }

    final amountToDisplay = isPaid ? paidAmount : expectedAmount;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: _buildGlassCard(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header line: Type & Status badge
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _getPaymentTypeLabel(type),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: statusColor.withValues(alpha: 0.3), width: 0.8),
                    ),
                    child: Text(
                      statusLabel.toUpperCase(),
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Details
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _formatReferenceMonth(refMonth),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isPaid
                            ? 'Paga em ${_formatDate(paidAt)} via ${_getPaymentMethodLabel(paymentMethod)}'
                            : 'Vence em ${_formatDate(dueDate)}',
                        style: const TextStyle(
                          color: Colors.white38,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'R\$ ${amountToDisplay.toStringAsFixed(2)}',
                    style: TextStyle(
                      color: isPaid ? const Color(0xFF00E676) : Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),

              // Pay button for pending/late invoices
              if (!isPaid && !isCancelled) ...[
                const SizedBox(height: 14),
                const Divider(color: Colors.white10, height: 1),
                const SizedBox(height: 12),
                if (isMercadoPagoConfiguredFromGetMe(_profile))
                  ElevatedButton.icon(
                    onPressed: () => _showPixPaymentModal(payment['_id']),
                    icon: const Icon(Icons.qr_code, size: 18),
                    label: const Text(
                      'Pagar com PIX',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ClientConfig.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                  )
                else
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orangeAccent.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.orangeAccent.withValues(alpha: 0.25),
                      ),
                    ),
                    child: const Text(
                      'PIX online indisponível até a academia conectar o Mercado Pago.',
                      style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.35),
                    ),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _showCashPaymentInstructions(payment),
                  icon: const Icon(Icons.payments_outlined, size: 18),
                  label: const Text(
                    'Pagar em Dinheiro no CT',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: const BorderSide(color: Colors.white24),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
              // Exibir motivo de cancelamento se existir
              if (isCancelled) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blueGrey.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.blueGrey.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline,
                        color: Colors.blueGrey,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          payment['cancelReason'] != null &&
                                  (payment['cancelReason'] as String)
                                      .isNotEmpty
                              ? 'Motivo: ${payment['cancelReason']}'
                              : 'Cobrança pausada pelo seu CT.',
                          style: const TextStyle(
                            color: Colors.blueGrey,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (isCancelled) ...[
                const SizedBox(height: 14),
                const Divider(color: Colors.white10, height: 1),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => _restartPayment(payment['_id']),
                  icon: const Icon(Icons.play_circle_filled, size: 20),
                  label: const Text(
                    'Reativar Minha Assinatura',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ClientConfig.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGlassCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Material(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(20),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.06),
                width: 1.0,
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
