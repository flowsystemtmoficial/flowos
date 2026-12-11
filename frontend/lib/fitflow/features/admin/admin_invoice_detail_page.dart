import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import '../../core/auth/auth_provider.dart';
import 'package:go_router/go_router.dart';
import '../../../core/widgets/glass_container.dart';

class AdminInvoiceDetailPage extends ConsumerStatefulWidget {
  final Map<String, dynamic> payment;
  final String studentName;

  const AdminInvoiceDetailPage({
    super.key,
    required this.payment,
    required this.studentName,
  });

  @override
  ConsumerState<AdminInvoiceDetailPage> createState() => _AdminInvoiceDetailPageState();
}

class _AdminInvoiceDetailPageState extends ConsumerState<AdminInvoiceDetailPage> {
  bool _isLoading = true;
  Map<String, dynamic>? _paymentData;
  String? _error;
  bool _mpConfigured = false;

  @override
  void initState() {
    super.initState();
    _paymentData = widget.payment;
    _refreshPaymentData();
    _loadMpStatus();
  }

  Future<void> _loadMpStatus() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) return;
      final mpStatus = await client.query('cts:getMercadoPagoStatus', {
        'token': token,
      });
      if (!mounted) return;
      setState(() {
        _mpConfigured = mpStatus?['configured'] == true;
      });
    } catch (_) {
      // Mantém false — botão Pix MP fica oculto
    }
  }

  Future<void> _refreshPaymentData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final updated = await client.query('payments:getPaymentById', {
        'token': token,
        'id': _paymentData?['_id'] ?? widget.payment['_id'],
      });

      if (mounted) {
        setState(() {
          _paymentData = Map<String, dynamic>.from(updated);
          _isLoading = false;
        });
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

  String _formatReferenceMonth(String? ref) {
    if (ref == null || !ref.contains('-')) return ref ?? '--';
    try {
      final parts = ref.split('-');
      final year = parts[0];
      final monthInt = int.tryParse(parts[1]) ?? 1;
      final date = DateTime(int.parse(year), monthInt);
      return DateFormat('MMMM / yyyy', 'pt_BR').format(date);
    } catch (_) {
      return ref;
    }
  }

  String _formatDueDate(dynamic dueDateVal) {
    final parsed = _parseLocalDate(dueDateVal);
    if (parsed == null) return '--';
    return DateFormat('dd/MM/yyyy').format(parsed);
  }

  DateTime? _parseLocalDate(dynamic dueDateVal) {
    if (dueDateVal == null) return null;
    if (dueDateVal is int) {
      final dt = DateTime.fromMillisecondsSinceEpoch(dueDateVal, isUtc: true);
      return DateTime(dt.year, dt.month, dt.day);
    }
    if (dueDateVal is String) {
      final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(dueDateVal);
      if (match != null) {
        return DateTime(
          int.parse(match.group(1)!),
          int.parse(match.group(2)!),
          int.parse(match.group(3)!),
        );
      }
      final parsed = DateTime.tryParse(dueDateVal);
      if (parsed != null) {
        return DateTime(parsed.year, parsed.month, parsed.day);
      }
    }
    return null;
  }

  String _formatDateOnly(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  String _translateMethod(String? method) {
    switch (method) {
      case 'pix':
        return 'PIX';
      case 'credit_card':
        return 'Cartão de Crédito';
      case 'debit_card':
        return 'Cartão de Débito';
      case 'cash':
        return 'Dinheiro / Caixa';
      case 'bank_transfer':
        return 'Transferência Bancária';
      case 'stripe':
        return 'Stripe';
      case 'partnership':
        return 'Parceria / Isento';
      case 'other':
        return 'Outro';
      default:
        return 'Não especificado';
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'paid':
        return Colors.green;
      case 'late':
        return Colors.redAccent;
      case 'cancelled':
        return Colors.grey;
      case 'pending':
      default:
        return Colors.orangeAccent;
    }
  }

  String _translateStatus(String status) {
    switch (status) {
      case 'paid':
        return 'Pago';
      case 'late':
        return 'Atrasado';
      case 'cancelled':
        return 'Cancelado';
      case 'pending':
      default:
        return 'Pendente';
    }
  }

  Future<void> _updateDueDate() async {
    final currentDueDateStr = _paymentData?['dueDate'];
    DateTime initialDate = _parseLocalDate(currentDueDateStr) ?? DateTime.now();

    final primaryColor = Theme.of(context).colorScheme.primary;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.dark(
              primary: primaryColor,
              onPrimary: Colors.black,
              surface: const Color(0xFF161616),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked == null || !mounted) return;

    setState(() => _isLoading = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final formatted = _formatDateOnly(picked);

      await client.mutation('payments:updatePayment', {
        'token': token,
        'id': _paymentData!['_id'],
        'dueDate': formatted,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data de vencimento atualizada!'), backgroundColor: Colors.green),
        );
        _refreshPaymentData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.red),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _updateAmount() async {
    final expectedAmount = _paymentData?['expectedAmount'] ?? 0.0;
    final controller = TextEditingController(text: expectedAmount.toString());
    final primaryColor = Theme.of(context).colorScheme.primary;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Alterar Valor Esperado', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Informe o novo valor para esta cobrança:', style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                prefixText: 'R\$ ',
                prefixStyle: const TextStyle(color: Colors.white70),
                filled: true,
                fillColor: const Color(0xFF262626),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: primaryColor, width: 1.5),
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => context.pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Salvar', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    final newAmt = double.tryParse(controller.text);
    if (newAmt == null || newAmt < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Valor inválido.'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('payments:updatePayment', {
        'token': token,
        'id': _paymentData!['_id'],
        'expectedAmount': newAmt,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Valor da fatura atualizado!'), backgroundColor: Colors.green),
        );
        _refreshPaymentData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.red),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _markAsPaid() async {
    final expectedAmount = _paymentData?['expectedAmount'] ?? 0.0;
    final controller = TextEditingController(text: expectedAmount.toString());
    String selectedMethod = 'pix';

    final confirm = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: const Color(0xFF161616),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                top: 24,
                left: 24,
                right: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Registrar Pagamento',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                  const SizedBox(height: 16),
                  const Text('Valor Recebido:', style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      prefixText: 'R\$ ',
                      prefixStyle: const TextStyle(color: Colors.white70),
                      filled: true,
                      fillColor: const Color(0xFF262626),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Método de Pagamento:', style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: selectedMethod,
                    dropdownColor: const Color(0xFF262626),
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFF262626),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'pix', child: Text('PIX')),
                      DropdownMenuItem(value: 'cash', child: Text('Dinheiro')),
                      DropdownMenuItem(value: 'credit_card', child: Text('Cartão de Crédito')),
                      DropdownMenuItem(value: 'debit_card', child: Text('Cartão de Débito')),
                      DropdownMenuItem(value: 'bank_transfer', child: Text('Transferência Bancária')),
                      DropdownMenuItem(value: 'partnership', child: Text('Parceria / Isento')),
                      DropdownMenuItem(value: 'other', child: Text('Outro')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setModalState(() => selectedMethod = val);
                      }
                    },
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context, false),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.white24),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text('Cancelar', style: TextStyle(color: Colors.white70)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text('Confirmar', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (confirm != true || !mounted) return;

    final paidAmt = double.tryParse(controller.text);
    if (paidAmt == null || paidAmt < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Valor pago inválido.'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('payments:markAsPaid', {
        'token': token,
        'id': _paymentData!['_id'],
        'paidAmount': paidAmt,
        'paymentMethod': selectedMethod,
        'paidAt': DateTime.now().toIso8601String(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pagamento registrado com sucesso!'), backgroundColor: Colors.green),
        );
        _refreshPaymentData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.red),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _revertToPending() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Estornar Pagamento', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: const Text('Deseja reverter esta fatura para o status Pendente e apagar os dados de pagamento?',
            style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => context.pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orangeAccent,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Estornar', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isLoading = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('payments:updatePayment', {
        'token': token,
        'id': _paymentData!['_id'],
        'status': 'pending',
        'paidAmount': 0.0,
        'clearPaymentMethod': true,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Fatura revertida para pendente.'), backgroundColor: Colors.orange),
        );
        _refreshPaymentData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.red),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _cancelPayment() async {
    final reasonController = TextEditingController();

    final confirm = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: const Color(0xFF161616),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            top: 24,
            left: 24,
            right: 24,
            bottom: MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.pause_circle_outline,
                      color: Colors.grey,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cancelar Fatura do Mês',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 17,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'O aluno poderá reativar quando quiser.',
                          style: TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Text(
                'Motivo (opcional)',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: reasonController,
                style: const TextStyle(color: Colors.white),
                maxLines: 2,
                decoration: InputDecoration(
                  hintText:
                      'Ex: Viagem, lesão, motivo financeiro...',
                  hintStyle: const TextStyle(color: Colors.white24),
                  filled: true,
                  fillColor: const Color(0xFF262626),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: Colors.amber.withValues(alpha: 0.2),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Colors.amber,
                      size: 16,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'A cobrança será pausada. O aluno pode '
                        'reativar a qualquer momento pelo app.',
                        style: TextStyle(
                          color: Colors.amber,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.white24),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                        ),
                      ),
                      child: const Text(
                        'Voltar',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.grey.shade700,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                        ),
                      ),
                      child: const Text(
                        'Cancelar Fatura',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );

    if (confirm != true || !mounted) return;

    setState(() => _isLoading = true);

    try {
      final authProvider =
          ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('payments:cancelPayment', {
        'token': token,
        'id': _paymentData!['_id'],
        if (reasonController.text.trim().isNotEmpty)
          'cancelReason': reasonController.text.trim(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fatura cancelada. O aluno pode reativar pelo app.'),
            backgroundColor: Colors.grey,
          ),
        );
        _refreshPaymentData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro: ${e.toString().replaceAll('Exception: ', '')}'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _restartPaymentAdmin() async {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        title: const Text(
          'Reiniciar Fatura',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: const Text(
          'Deseja reativar esta fatura? O vencimento será '
          'atualizado para hoje e o aluno voltará a ser cobrado.',
          style: TextStyle(color: Colors.white70),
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
              backgroundColor: primaryColor,
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Reiniciar',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isLoading = true);

    try {
      final authProvider =
          ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('payments:restartPayment', {
        'token': token,
        'id': _paymentData!['_id'],
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fatura reativada com sucesso!'),
            backgroundColor: Colors.green,
          ),
        );
        _refreshPaymentData();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro: ${e.toString().replaceAll('Exception: ', '')}'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => _isLoading = false);
      }
    }
  }



  Future<void> _handleDelete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Excluir Fatura', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: const Text(
          'Tem certeza de que deseja excluir permanentemente esta fatura?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => context.pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Excluir', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isLoading = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      // Wait, in order to allow deleting any payment, we will check if the backend allows it.
      // Let's make sure we temporarily mark it as paid, or we modify payments.ts to allow deleting any payment.
      // Let's modify payments.ts to allow deleting any payment if the token validates as CT admin!
      // Yes, modifying the backend to support deleting pending/late payments by admin makes total sense!
      await client.mutation('payments:deletePayment', {
        'token': token,
        'id': _paymentData!['_id'],
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Fatura excluída com sucesso!'), backgroundColor: Colors.green),
        );
        context.pop(true); // Return true to indicate change
      }
    } catch (e) {
      if (mounted) {
        // If it failed because it's not paid, we catch it and explain.
        final errorMsg = e.toString().replaceAll('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao excluir: $errorMsg'), backgroundColor: Colors.red),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _generateMpPix() async {
    if (!_mpConfigured) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Conecte o Mercado Pago em Integrações antes de gerar PIX.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    setState(() => _isLoading = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final res = await client.action('mercadopago:preparePixPayment', {
        'token': token,
        'paymentId': _paymentData!['_id'],
      });

      if (mounted) {
        setState(() => _isLoading = false);
      }

      if (res != null && res['mercadopagoTicketUrl'] != null) {
        final mpLink = res['mercadopagoTicketUrl'] as String;
        final pixCopiaECola = res['pixCopiaECola'] as String?;
        final qrCodeBase64 = res['mercadopagoQrCodeBase64'] as String?;

        final primaryColor = Theme.of(context).colorScheme.primary;

        if (!mounted) return;

        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: Theme.of(context).colorScheme.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: const Text('Pix Gerado', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Link do Mercado Pago e chave Pix gerados com sucesso.',
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 16),
                  if (qrCodeBase64 != null && qrCodeBase64.isNotEmpty) ...[
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Image.memory(
                          base64Decode(qrCodeBase64),
                          width: 180,
                          height: 180,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (pixCopiaECola != null) ...[
                    ElevatedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: pixCopiaECola));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Copia e Cola copiado!')),
                        );
                      },
                      icon: const Icon(Icons.copy),
                      label: const Text('Copiar Pix Copia e Cola'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  ElevatedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: mpLink));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Link copiado!')),
                      );
                    },
                    icon: const Icon(Icons.link),
                    label: const Text('Copiar Link de Pagamento'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blueAccent,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => context.pop(),
                child: const Text('Fechar', style: TextStyle(color: Colors.white54)),
              ),
            ],
          ),
        );
      } else {
        throw Exception('Mercado Pago não retornou URL do ticket.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao gerar Pix: ${e.toString().replaceAll('Exception: ', '')}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _paymentData?['status'] ?? 'pending';
    final expectedAmount = _paymentData?['expectedAmount'] ?? 0.0;
    final paidAmount = _paymentData?['paidAmount'] ?? 0.0;
    final paymentMethod = _paymentData?['paymentMethod'];
    final notes = _paymentData?['notes'];
    final paidAt = _paymentData?['paidAt'];

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
          onPressed: () => context.pop(true), // Return true to trigger refresh
        ),
        title: const Text(
          'Detalhes da Fatura',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: _refreshPaymentData,
          )
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0.0, -0.9),
            radius: 1.3,
            colors: [
              _getStatusColor(status).withValues(alpha: 0.12),
              const Color(0xFF000000),
            ],
            stops: const [0.0, 1.0],
          ),
        ),
        child: Stack(
          children: [
          if (_error != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, color: Colors.redAccent, size: 48),
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      style: const TextStyle(color: Colors.white70),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _refreshPaymentData,
                      child: const Text('Tentar Novamente'),
                    )
                  ],
                ),
              ),
            )
          else if (_paymentData != null)
            SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Status Header Banner
                  GlassContainer(
                    borderRadius: BorderRadius.circular(24),
                    blurSigma: 12,
                    mobileWebBgColor: const Color(0xFF0F1115),
                    nativeBgColor: const Color(0xFF0F1115).withOpacity(0.4),
                    border: Border.all(
                      color: _getStatusColor(status).withOpacity(0.35),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _getStatusColor(status).withOpacity(0.08),
                        blurRadius: 16,
                        spreadRadius: 2,
                      ),
                    ],
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        // Ícone neon correspondente ao status
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _getStatusColor(status).withOpacity(0.08),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            status == 'paid'
                                ? Icons.check_circle_outline_rounded
                                : (status == 'late'
                                    ? Icons.error_outline_rounded
                                    : (status == 'cancelled'
                                        ? Icons.cancel_outlined
                                        : Icons.pending_actions_rounded)),
                            color: _getStatusColor(status),
                            size: 40,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _translateStatus(status).toUpperCase(),
                          style: TextStyle(
                            color: _getStatusColor(status),
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          widget.studentName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            letterSpacing: 0.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatReferenceMonth(_paymentData?['referenceMonth']),
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Invoice Info Details Card
                  const Padding(
                    padding: EdgeInsets.only(left: 4),
                    child: Text(
                      'Informações da Fatura',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ),
                  const SizedBox(height: 12),
                  GlassContainer(
                    borderRadius: BorderRadius.circular(24),
                    blurSigma: 12,
                    mobileWebBgColor: const Color(0xFF0F1115),
                    nativeBgColor: const Color(0xFF0F1115).withOpacity(0.4),
                    border: Border.all(
                      color: Colors.white.withOpacity(0.06),
                      width: 1,
                    ),
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      children: [
                        _buildDetailRow('Data de Vencimento', _formatDueDate(_paymentData?['dueDate'])),
                        Divider(color: Colors.white.withOpacity(0.05), height: 24),
                        _buildDetailRow('Valor Esperado', 'R\$ ${expectedAmount.toStringAsFixed(2)}'),
                        if (status == 'paid') ...[
                          Divider(color: Colors.white.withOpacity(0.05), height: 24),
                          _buildDetailRow('Valor Pago', 'R\$ ${paidAmount.toStringAsFixed(2)}'),
                          Divider(color: Colors.white.withOpacity(0.05), height: 24),
                          _buildDetailRow('Data do Pagamento', _formatDueDate(paidAt)),
                          Divider(color: Colors.white.withOpacity(0.05), height: 24),
                          _buildDetailRow('Método de Pagamento', _translateMethod(paymentMethod)),
                        ],
                        if (notes != null && notes.toString().trim().isNotEmpty) ...[
                          Divider(color: Colors.white.withOpacity(0.05), height: 24),
                          _buildDetailRow('Observações', notes.toString()),
                        ],
                        if (status == 'cancelled') ...[
                          Divider(color: Colors.white.withOpacity(0.05), height: 24),
                          _buildDetailRow(
                            'Motivo do Cancelamento',
                            (_paymentData?['cancelReason'] as String?)
                                        ?.isNotEmpty ==
                                    true
                                ? _paymentData!['cancelReason'] as String
                                : 'Aluno não frequentará este mês',
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Actions
                  const Text(
                    'Ações do Administrador',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 12),

                  GridView(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      mainAxisExtent: 52,
                    ),
                    children: [
                      if (status != 'paid')
                        ElevatedButton.icon(
                          onPressed: _markAsPaid,
                          icon: const Icon(Icons.check_circle_outline),
                          label: const Text('Registrar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.greenAccent,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                        ),

                      if (status == 'paid')
                        OutlinedButton.icon(
                          onPressed: _revertToPending,
                          icon: const Icon(Icons.undo, color: Colors.orangeAccent),
                          label: const Text('Estornar', style: TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold, fontSize: 13)),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.orangeAccent.withOpacity(0.05),
                            side: const BorderSide(color: Colors.orangeAccent),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                        ),

                      _buildActionButton(
                        icon: Icons.calendar_month,
                        label: 'Vencimento',
                        onPressed: _updateDueDate,
                      ),

                      _buildActionButton(
                        icon: Icons.edit,
                        label: 'Valor',
                        onPressed: _updateAmount,
                      ),

                      if (status == 'cancelled')
                        ElevatedButton.icon(
                          onPressed: _restartPaymentAdmin,
                          icon: const Icon(Icons.play_circle_outline),
                          label: const Text('Reiniciar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).colorScheme.primary,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                        ),

                      if (status != 'paid' && status != 'cancelled')
                        OutlinedButton.icon(
                          onPressed: _cancelPayment,
                          icon: const Icon(Icons.pause_circle_outline, color: Colors.grey),
                          label: const Text('Cancelar Mês', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold, fontSize: 13)),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: Colors.white.withOpacity(0.02),
                            side: const BorderSide(color: Colors.white24),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                        ),

                      if (status != 'paid' && status != 'cancelled' && _mpConfigured)
                        ElevatedButton.icon(
                          onPressed: _generateMpPix,
                          icon: const Icon(Icons.pix_outlined),
                          label: const Text('Pix MP', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blueAccent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                        ),

                      OutlinedButton.icon(
                        onPressed: _handleDelete,
                        icon: const Icon(Icons.delete_forever, color: Colors.redAccent),
                        label: const Text('Excluir', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 13)),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.redAccent.withOpacity(0.05),
                          side: const BorderSide(color: Colors.redAccent),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          if (_isLoading)
            Container(
              color: Colors.black54,
              child: Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).colorScheme.primary),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 14)),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    final primaryColor = Theme.of(context).colorScheme.primary;
    return SizedBox(
      height: 52,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, color: primaryColor, size: 18),
        label: Text(label, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white.withOpacity(0.02),
          side: BorderSide(color: primaryColor.withOpacity(0.15)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }
}
