import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/providers/visibility_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:go_router/go_router.dart';

class ControlePagamentosPage extends ConsumerStatefulWidget {
  const ControlePagamentosPage({super.key});

  @override
  ConsumerState<ControlePagamentosPage> createState() => _ControlePagamentosPageState();
}

class _ControlePagamentosPageState extends ConsumerState<ControlePagamentosPage>
    with TickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  List<dynamic> _latePayments = [];
  List<dynamic> _pendingPayments = [];
  List<dynamic> _manualStudents = [];
  String? _error;

  late AnimationController _listAnimationController;

  double get _pendingTotal {
    return _pendingPayments.fold(0.0, (sum, item) {
      final amt = item['finalAmount'] ?? 0;
      return sum +
          (amt is num
              ? amt.toDouble()
              : (double.tryParse(amt.toString()) ?? 0.0));
    });
  }

  double get _lateTotal {
    return _latePayments.fold(0.0, (sum, item) {
      final amt =
          item['latePayment']?['expectedAmount'] ?? item['finalAmount'] ?? 0;
      return sum +
          (amt is num
              ? amt.toDouble()
              : (double.tryParse(amt.toString()) ?? 0.0));
    });
  }

  double get _combinedTotal => _pendingTotal + _lateTotal;

  bool _isAlreadySent(String studentId, String kind) {
    if (_manualStudents.isEmpty) return false;
    final match = _manualStudents.firstWhere(
      (s) => s['studentId'] == studentId && s['kind'] == kind,
      orElse: () => null,
    );
    return match?['sentToday'] == true;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_onTabChanged);

    _listAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _fetchData();
  }

  void _onTabChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _listAnimationController.dispose();
    super.dispose();
  }

  String _formatAmount(dynamic value) {
    if (value == null) return '0';
    final num val = value is num
        ? value
        : (num.tryParse(value.toString()) ?? 0);
    if (val % 1 == 0) {
      return val.toInt().toString();
    }
    return val.toDouble().toStringAsFixed(2);
  }

  Future<void> _fetchData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) {
        throw Exception('Token não encontrado.');
      }

      final results = await Future.wait([
        client.query('members:listPendingWithPayments', {'token': token}),
        client.query('members:listLateWithPayments', {'token': token}),
        client.query('notifications:getManualBillingStudents', {'token': token}),
      ]);

      if (mounted) {
        setState(() {
          _pendingPayments = results[0] ?? [];
          _latePayments = results[1] ?? [];
          _manualStudents = results[2] ?? [];
          _isLoading = false;
        });
        unawaited(_listAnimationController.forward(from: 0.0));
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

  Future<void> _approvePayment(String studentId, String studentName) async {
    final authProvider = ref.read(authNotifierProvider.notifier);

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Confirmar Pagamento',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Deseja registrar o recebimento em dinheiro de $studentName para a mensalidade atual?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white54),
            ),
          ),
          ElevatedButton(
            onPressed: () => context.pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.greenAccent.withValues(alpha: 0.8),
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Confirmar',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);

    try {
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      await client.mutation('members:approveCashPayment', {
        'token': token,
        'studentId': studentId,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Mensalidade de $studentName aprovada com sucesso!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
        unawaited(_fetchData());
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
    final authProvider = ref.read(authNotifierProvider.notifier);
    final token = await authProvider.authService.getToken();
    final client = authProvider.authService.client;

    if (token == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Token não encontrado.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
      return;
    }

    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Dialog(
            backgroundColor: Colors.black.withValues(alpha: 0.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.1), width: 1.0),
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 32, horizontal: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
                    strokeWidth: 3,
                  ),
                  SizedBox(height: 24),
                  Text(
                    'Gerando mensagem...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Sincronizando com automação...',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    try {
      final studentId = item['_id']?.toString();
      final paymentId = item['latePayment']?['_id']?.toString();
      // Em caso de 'pending', referenceMonth pode ser o dueDate ou null. 
      // O ideal é passar o referenceMonth que veio do backend ou deixar o backend resolver.
      final referenceMonth = item['latePayment']?['referenceMonth']?.toString();

      final result = await client.action('vzapsActions:getManualMessageForStudent', {
        'token': token,
        'studentId': studentId,
        'paymentId': paymentId,
        'kind': kind,
      }) as Map<String, dynamic>?;

      if (mounted) {
        context.pop(); // fecha o modal de loading
      }

      if (result == null) throw Exception('Erro ao obter mensagem padronizada.');

      final phone = result['phone']?.toString() ?? '';
      final message = result['message']?.toString() ?? '';

      if (phone.isEmpty) {
        throw Exception('O aluno não possui telefone válido para envio.');
      }

      final url = Uri.parse(
        'https://api.whatsapp.com/send?phone=$phone&text=${Uri.encodeComponent(message)}',
      );

      final success = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!success) {
        throw Exception('Não foi possível abrir o link do WhatsApp.');
      }

      // Dialog de confirmação para marcar como enviado e sincronizar
      if (!mounted) return;
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF1A1A1A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text(
            'Mensagem Enviada?',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          content: Text(
            'Você conseguiu enviar a mensagem para $name no WhatsApp? Se confirmar, isso será registrado nos logs de Automação.',
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => context.pop(false),
              child: const Text('Não', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              onPressed: () => context.pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF25D366),
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Sim, registrar log', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );

      if (confirm == true) {
        await client.mutation('notifications:markStudentAsSentManually', {
          'token': token,
          'studentId': studentId,
          'referenceMonth': referenceMonth,
          'kind': kind,
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Envio para $name registrado na Automação!'),
              backgroundColor: const Color(0xFF25D366),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          );
        }
      }

    } catch (e) {
      if (mounted) {
        // Se ainda estiver mostrando o modal de loading, fecha-o
        Navigator.of(context).popUntil((route) => route.isFirst);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro: ${e.toString().replaceAll('Exception: ', '')}'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  Widget _buildAnimatedItem({required int index, required Widget child}) {
    final animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _listAnimationController,
        curve: Interval(
          (index * 50) / 1000 > 0.9 ? 0.9 : (index * 50) / 1000,
          ((index * 50) + 350) / 1000 > 1.0 ? 1.0 : ((index * 50) + 350) / 1000,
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
            offset: Offset(0, 20 * (1 - animation.value)),
            child: widget,
          ),
        );
      },
      child: child,
    );
  }

  Widget _buildStatsGrid() {
    final hideValues = ref.watch(hideValuesProvider);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        children: [
          _buildStatCard(
            title: 'A Receber',
            value: hideValues
                ? 'R\$ ••••'
                : 'R\$ ${_formatAmount(_pendingTotal)}',
            icon: Icons.hourglass_empty_rounded,
            color: const Color(0xFFFF6D00),
            onTap: () {
              _tabController.animateTo(0);
            },
          ),
          const SizedBox(width: 12),
          _buildStatCard(
            title: 'Atrasados',
            value: hideValues ? 'R\$ ••••' : 'R\$ ${_formatAmount(_lateTotal)}',
            icon: Icons.error_outline_rounded,
            color: Colors.redAccent,
            onTap: () {
              _tabController.animateTo(1);
            },
          ),
          const SizedBox(width: 12),
          _buildStatCard(
            title: 'Previsto',
            value: hideValues
                ? 'R\$ ••••'
                : 'R\$ ${_formatAmount(_combinedTotal)}',
            icon: Icons.monetization_on_outlined,
            color: Colors.greenAccent,
            onTap: () {},
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.02),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white38,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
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

  Widget _buildLateTab() {
    final hideValues = ref.watch(hideValuesProvider);
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.redAccent),
          ),
        ),
      );
    }
    if (_latePayments.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 40.0),
          child: Text(
            'Nenhum aluno em atraso.',
            style: TextStyle(color: Colors.white54),
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
      itemCount: _latePayments.length,
      itemBuilder: (context, index) {
        final item = _latePayments[index];
        final name = item['name'] ?? 'Membro';
        final amount =
            item['latePayment']?['expectedAmount'] ?? item['finalAmount'] ?? 0;
        final dueDate = item['latePayment']?['dueDate'] ?? '--';

        return _buildAnimatedItem(
          index: index,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 1.0,
                ),
              ),
              child: Material(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(24),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(
                                  0xFFFF6D00,
                                ).withValues(alpha: 0.3),
                                width: 2.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFFFF6D00,
                                  ).withValues(alpha: 0.15),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: CircleAvatar(
                              backgroundColor: const Color(
                                0xFFFF6D00,
                              ).withValues(alpha: 0.1),
                              child:
                                  item['avatarUrl'] != null &&
                                      item['avatarUrl'].toString().isNotEmpty
                                  ? ClipOval(
                                      child: Image.network(
                                        item['avatarUrl'].toString(),
                                        width: double.infinity,
                                        height: double.infinity,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                Text(
                                                  name.isNotEmpty
                                                      ? name
                                                            .substring(0, 1)
                                                            .toUpperCase()
                                                      : 'A',
                                                  style: const TextStyle(
                                                    color: Color(0xFFFF6D00),
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 18,
                                                  ),
                                                ),
                                      ),
                                    )
                                  : Text(
                                      name.isNotEmpty
                                          ? name.substring(0, 1).toUpperCase()
                                          : 'A',
                                      style: const TextStyle(
                                        color: Color(0xFFFF6D00),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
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
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.redAccent.withValues(
                                          alpha: 0.15,
                                        ),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: Colors.redAccent.withValues(
                                            alpha: 0.25,
                                          ),
                                          width: 0.5,
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.error_outline_rounded,
                                            color: Colors.redAccent,
                                            size: 9,
                                          ),
                                          SizedBox(width: 3),
                                          Text(
                                            'ATRASADO',
                                            style: TextStyle(
                                              color: Colors.redAccent,
                                              fontSize: 8,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(
                                      Icons.calendar_today_rounded,
                                      color: Colors.white38,
                                      size: 10,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      dueDate,
                                      style: const TextStyle(
                                        color: Colors.white54,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            hideValues
                                ? 'R\$ ••••'
                                : 'R\$ ${_formatAmount(amount)}',
                            style: const TextStyle(
                              color: Colors.redAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.05),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          const Text(
                            'Ações:',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 11,
                            ),
                          ),
                          const Spacer(),
                          if (_isAlreadySent(item['_id'], 'student_late'))
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                color: Colors.white.withValues(alpha: 0.1),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.check_circle_outline_rounded,
                                    color: Colors.white54,
                                    size: 14,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Cobrado Hoje',
                                    style: TextStyle(
                                      color: Colors.white54,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () =>
                                    _cobrarWhatsApp(item, name, amount, dueDate, 'student_late'),
                                borderRadius: BorderRadius.circular(30),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    color: Colors.greenAccent.withValues(
                                      alpha: 0.08,
                                    ),
                                    border: Border.all(
                                      color: Colors.greenAccent.withValues(
                                        alpha: 0.15,
                                      ),
                                      width: 1,
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.chat_bubble_outline_rounded,
                                        color: Colors.greenAccent,
                                        size: 14,
                                      ),
                                      SizedBox(width: 6),
                                      Text(
                                        'Cobrar',
                                        style: TextStyle(
                                          color: Colors.greenAccent,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(width: 8),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => _approvePayment(item['_id'], name),
                              borderRadius: BorderRadius.circular(30),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  color: Colors.greenAccent.withValues(
                                    alpha: 0.8,
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.check_rounded,
                                      color: Colors.black,
                                      size: 14,
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'Confirmar',
                                      style: TextStyle(
                                        color: Colors.black,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPendingTab() {
    final hideValues = ref.watch(hideValuesProvider);
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.redAccent),
          ),
        ),
      );
    }
    if (_pendingPayments.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 40.0),
          child: Text(
            'Nenhuma mensalidade pendente.',
            style: TextStyle(color: Colors.white54),
          ),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
      itemCount: _pendingPayments.length,
      itemBuilder: (context, index) {
        final item = _pendingPayments[index];
        final name = item['name'] ?? 'Membro';
        final amount = item['finalAmount'] ?? 0;
        final dueDate = item['dueDate'] ?? '--';

        return _buildAnimatedItem(
          index: index,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 1.0,
                ),
              ),
              child: Material(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(24),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(
                                  0xFFFF6D00,
                                ).withValues(alpha: 0.3),
                                width: 2.0,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFFFF6D00,
                                  ).withValues(alpha: 0.15),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: CircleAvatar(
                              backgroundColor: const Color(
                                0xFFFF6D00,
                              ).withValues(alpha: 0.1),
                              child:
                                  item['avatarUrl'] != null &&
                                      item['avatarUrl'].toString().isNotEmpty
                                  ? ClipOval(
                                      child: Image.network(
                                        item['avatarUrl'].toString(),
                                        width: double.infinity,
                                        height: double.infinity,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                Text(
                                                  name.isNotEmpty
                                                      ? name
                                                            .substring(0, 1)
                                                            .toUpperCase()
                                                      : 'A',
                                                  style: const TextStyle(
                                                    color: Color(0xFFFF6D00),
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 18,
                                                  ),
                                                ),
                                      ),
                                    )
                                  : Text(
                                      name.isNotEmpty
                                          ? name.substring(0, 1).toUpperCase()
                                          : 'A',
                                      style: const TextStyle(
                                        color: Color(0xFFFF6D00),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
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
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(
                                          0xFFFF6D00,
                                        ).withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: const Color(
                                            0xFFFF6D00,
                                          ).withValues(alpha: 0.25),
                                          width: 0.5,
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.hourglass_empty_rounded,
                                            color: Color(0xFFFF6D00),
                                            size: 9,
                                          ),
                                          SizedBox(width: 3),
                                          Text(
                                            'PENDENTE',
                                            style: TextStyle(
                                              color: Color(0xFFFF6D00),
                                              fontSize: 8,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            hideValues
                                ? 'R\$ ••••'
                                : 'R\$ ${_formatAmount(amount)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        height: 1,
                        color: Colors.white.withValues(alpha: 0.05),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          const Text(
                            'Ações:',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 11,
                            ),
                          ),
                          const Spacer(),
                          if (_isAlreadySent(item['_id'], 'student_pending'))
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                color: Colors.white.withValues(alpha: 0.1),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.check_circle_outline_rounded,
                                    color: Colors.white54,
                                    size: 14,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Lembrado Hoje',
                                    style: TextStyle(
                                      color: Colors.white54,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                onTap: () =>
                                    _cobrarWhatsApp(item, name, amount, dueDate, 'student_pending'),
                                borderRadius: BorderRadius.circular(30),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    color: Colors.greenAccent.withValues(
                                      alpha: 0.08,
                                    ),
                                    border: Border.all(
                                      color: Colors.greenAccent.withValues(
                                        alpha: 0.15,
                                      ),
                                      width: 1,
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.chat_bubble_outline_rounded,
                                        color: Colors.greenAccent,
                                        size: 14,
                                      ),
                                      SizedBox(width: 6),
                                      Text(
                                        'Lembrar',
                                        style: TextStyle(
                                          color: Colors.greenAccent,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          const SizedBox(width: 8),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => _approvePayment(item['_id'], name),
                              borderRadius: BorderRadius.circular(30),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  color: Colors.greenAccent.withValues(
                                    alpha: 0.8,
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.check_rounded,
                                      color: Colors.black,
                                      size: 14,
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'Confirmar',
                                      style: TextStyle(
                                        color: Colors.black,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Alunos Mensalistas',
                style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 14),
              ),
              Row(
                children: [
                  Consumer(
                    builder: (context, ref, child) {
                      final hideValues = ref.watch(visibilityProvider);
                      return IconButton(
                        icon: Icon(
                          (hideValues.value ?? false)
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: Colors.white70,
                          size: 20,
                        ),
                        onPressed: () => ref.read(visibilityProvider.notifier).toggleVisibility(),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      );
                    },
                  ),
                  const SizedBox(width: 16),
                  IconButton(
                    icon: const Icon(Icons.refresh, color: Colors.white70, size: 20),
                    onPressed: _fetchData,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _fetchData,
            color: const Color(0xFFFF6D00),
            backgroundColor: const Color(0xFF1A1A1A),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      height: 50,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: TabBar(
                        controller: _tabController,
                        indicator: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: const Color(0xFFFF6D00),
                        ),
                        indicatorSize: TabBarIndicatorSize.tab,
                        dividerColor: Colors.transparent,
                        labelColor: Colors.white,
                        unselectedLabelColor: Colors.white38,
                        labelStyle: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                        tabs: const [
                          Tab(text: 'Pendentes'),
                          Tab(text: 'Atrasados'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: MediaQuery.of(context).size.height * 0.6,
                    ),
                    child: _tabController.index == 0
                        ? _buildPendingTab()
                        : _buildLateTab(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
