import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/convex_client.dart';

const Color _scaffoldBgColor = Color(0xFF0B0C10);
const Color _glassColor = Color(0xFF0F111A);
const Color _textPrimary = Colors.white;
const Color _textSecondary = Color(0xFFC5C6C7);
const Color _accentColor = Color(0xFF00E5FF);
const Color _paidColor = Color(0xFF34D399);
const Color _pendingColor = Color(0xFFFBBF24);
const Color _overdueColor = Color(0xFFFB923C);
const Color _failedColor = Color(0xFFF87171);

const List<String> _monthNamesPt = [
  'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho',
  'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro',
];

class FgaFinanceiroScreen extends ConsumerStatefulWidget {
  final bool embeddedInTriforce;
  const FgaFinanceiroScreen({super.key, this.embeddedInTriforce = false});

  @override
  ConsumerState<FgaFinanceiroScreen> createState() => _FgaFinanceiroScreenState();
}

class _FgaFinanceiroScreenState extends ConsumerState<FgaFinanceiroScreen> with TickerProviderStateMixin {
  List<dynamic> _invoices = [];
  bool _isLoading = true;
  bool _isMutating = false;
  String? _errorMessage;

  late final TabController _tabController;

  String _selectedProduct = 'guardian';
  String _selectedPlan = 'Todos';
  String _selectedMonthKey = 'Todos';
  String _selectedStatus = 'Todos';

  Timer? _autoRefreshTimer;
  static const Duration _autoRefreshInterval = Duration(seconds: 20);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _fetchInvoices();
    _autoRefreshTimer = Timer.periodic(_autoRefreshInterval, (_) => _fetchInvoices(silent: true));
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  // ─── Dados ───────────────────────────────────────────────────────────────

  Future<void> _fetchInvoices({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final masterClient = ref.read(convexClientProvider);
      final result = await masterClient.query(
        _selectedProduct == 'guardian' ? 'gt_billing:listAllInvoices' : 'fit_billing:listAllInvoices',
        {},
      );

      if (result != null && mounted) {
        setState(() => _invoices = List<dynamic>.from(result));
      }
    } catch (e) {
      if (mounted && !silent) setState(() => _errorMessage = 'Falha ao buscar mensalidades: $e');
    } finally {
      if (mounted && !silent) setState(() => _isLoading = false);
    }
  }

  void _onProductChanged(String product) {
    if (product == _selectedProduct) return;
    setState(() {
      _selectedProduct = product;
      _invoices = [];
      _selectedPlan = 'Todos';
      _selectedMonthKey = 'Todos';
      _selectedStatus = 'Todos';
    });
    _fetchInvoices();
  }

  Future<void> _markAsPaid(String invoiceId) async {
    setState(() => _isMutating = true);
    try {
      final masterClient = ref.read(convexClientProvider);
      if (_selectedProduct == 'guardian') {
        await masterClient.mutation('gt_billing:markAsPaid', {'invoiceId': invoiceId});
      } else {
        await masterClient.mutation('platformSubscription:markAsPaid', {'subscriptionPaymentId': invoiceId});
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Fatura marcada como paga com sucesso!'), backgroundColor: Colors.green),
        );
      }
      await _fetchInvoices();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Falha ao marcar fatura como paga: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _deleteInvoice(String invoiceId) async {
    setState(() => _isMutating = true);
    try {
      final masterClient = ref.read(convexClientProvider);
      await masterClient.mutation(
        _selectedProduct == 'guardian' ? 'gt_billing:deleteInvoice' : 'fit_billing:deleteInvoice',
        {'invoiceId': invoiceId},
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Fatura excluída com sucesso!'), backgroundColor: Colors.green),
        );
      }
      await _fetchInvoices();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Falha ao excluir fatura: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  void _showConfirmDeleteDialog(Map<String, dynamic> invoice) {
    final String clientName = invoice['clientName'] ?? 'Cliente Desconhecido';
    final double amount = (invoice['amount'] as num?)?.toDouble() ?? 0.0;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: _glassColor.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: _failedColor.withValues(alpha: 0.25)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: _failedColor.withValues(alpha: 0.12), shape: BoxShape.circle),
                    child: const Icon(Icons.delete_forever_rounded, color: _failedColor, size: 26),
                  ),
                  const SizedBox(height: 16),
                  const Text('Excluir Fatura', style: TextStyle(color: _textPrimary, fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(
                    'Excluir permanentemente a fatura de $clientName (R\$ ${amount.toStringAsFixed(2)})? Essa ação não pode ser desfeita.',
                    style: const TextStyle(color: _textSecondary, fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                          child: const Text('CANCELAR', style: TextStyle(color: _textSecondary, fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            _deleteInvoice(invoice['_id'] as String);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _failedColor,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text('EXCLUIR', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
  }

  void _showConfirmMarkAsPaidDialog(Map<String, dynamic> invoice) {
    final String clientName = invoice['clientName'] ?? 'Cliente Desconhecido';
    final double amount = (invoice['amount'] as num?)?.toDouble() ?? 0.0;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: _glassColor.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: _paidColor.withValues(alpha: 0.25)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: _paidColor.withValues(alpha: 0.12), shape: BoxShape.circle),
                    child: const Icon(Icons.price_check_rounded, color: _paidColor, size: 26),
                  ),
                  const SizedBox(height: 16),
                  const Text('Confirmar Pagamento', style: TextStyle(color: _textPrimary, fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(
                    'Marcar a mensalidade de $clientName (R\$ ${amount.toStringAsFixed(2)}) como paga manualmente? Isso ativa ou estende a assinatura do cliente.',
                    style: const TextStyle(color: _textSecondary, fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                          child: const Text('CANCELAR', style: TextStyle(color: _textSecondary, fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            _markAsPaid(invoice['_id'] as String);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _paidColor,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text('CONFIRMAR', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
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
  }

  // ─── Helpers ─────────────────────────────────────────────────────────────

  int? _ts(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return DateTime.tryParse(value)?.millisecondsSinceEpoch;
    return null;
  }

  String _formatTimestamp(int timestampMs, {bool withTime = true}) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    if (!withTime) return '$day/$month/$year';
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/$year $hour:$minute';
  }

  String _monthKey(int timestampMs) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    return '${date.year}-${date.month.toString().padLeft(2, '0')}';
  }

  String _monthLabel(String key) {
    final parts = key.split('-');
    final monthIndex = int.parse(parts[1]) - 1;
    return '${_monthNamesPt[monthIndex]}/${parts[0]}';
  }

  bool _isOverdue(Map<String, dynamic> invoice) {
    if (invoice['status'] != 'pending') return false;
    final dueDateMs = _ts(invoice['dueDate']);
    if (dueDateMs == null) return false;
    return DateTime.fromMillisecondsSinceEpoch(dueDateMs).isBefore(DateTime.now());
  }

  ({Color color, IconData icon, String label}) _statusVisuals(Map<String, dynamic> invoice) {
    final status = invoice['status'] as String? ?? 'pending';
    if (status == 'paid') return (color: _paidColor, icon: Icons.check_circle_rounded, label: 'PAGO');
    if (status == 'failed') return (color: _failedColor, icon: Icons.error_rounded, label: 'FALHOU');
    if (status == 'expired') return (color: _failedColor, icon: Icons.timer_off_rounded, label: 'EXPIRADO');
    if (_isOverdue(invoice)) return (color: _overdueColor, icon: Icons.warning_rounded, label: 'ATRASADO');
    return (color: _pendingColor, icon: Icons.hourglass_top_rounded, label: 'PENDENTE');
  }

  List<dynamic> get _filteredInvoices {
    return _invoices.where((raw) {
      final invoice = Map<String, dynamic>.from(raw as Map);
      final String planName = invoice['planName'] ?? 'N/A';
      if (_selectedPlan != 'Todos' && planName != _selectedPlan) return false;

      final createdAtMs = _ts(invoice['createdAt']);
      if (_selectedMonthKey != 'Todos' && (createdAtMs == null || _monthKey(createdAtMs) != _selectedMonthKey)) {
        return false;
      }

      if (_selectedStatus == 'paid' && invoice['status'] != 'paid') return false;
      if (_selectedStatus == 'pending' && !(invoice['status'] == 'pending' && !_isOverdue(invoice))) return false;
      if (_selectedStatus == 'overdue' && !_isOverdue(invoice)) return false;

      return true;
    }).toList();
  }

  // ─── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _scaffoldBgColor,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: !widget.embeddedInTriforce,
        iconTheme: const IconThemeData(color: _accentColor),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.account_balance_wallet_rounded, color: _accentColor, size: 22),
            SizedBox(width: 8),
            Text('Financeiro FGA', style: TextStyle(color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 17)),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: _accentColor,
          indicatorWeight: 3,
          labelColor: _accentColor,
          unselectedLabelColor: _textSecondary,
          labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          tabs: const [
            Tab(icon: Icon(Icons.dashboard_customize_rounded, size: 18), text: 'Visão Geral'),
            Tab(icon: Icon(Icons.receipt_long_rounded, size: 18), text: 'Faturas'),
            Tab(icon: Icon(Icons.description_rounded, size: 18), text: 'Contratos'),
            Tab(icon: Icon(Icons.shopping_cart_checkout_rounded, size: 18), text: 'Ordens de Compra'),
          ],
        ),
      ),
      body: Stack(
        children: [
          Positioned(
            top: -140,
            right: -60,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(shape: BoxShape.circle, color: _accentColor.withValues(alpha: 0.06)),
            ),
          ),
          Positioned(
            bottom: -120,
            left: -80,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(shape: BoxShape.circle, color: _paidColor.withValues(alpha: 0.045)),
            ),
          ),
          SafeArea(
            child: TabBarView(
              controller: _tabController,
              children: [
                _OverviewTab(onGoToTab: (index) => setState(() => _tabController.index = index)),
                _buildFaturasTab(),
                const _ContractsTabView(),
                const _PurchaseOrdersTabView(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Aba: Faturas ────────────────────────────────────────────────────────

  Widget _buildFaturasTab() {
    final List<String> planOptions = [
      'Todos',
      ..._invoices.map((i) => (i['planName'] ?? 'N/A') as String).toSet().toList()..sort(),
    ];
    final String selectedPlan = planOptions.contains(_selectedPlan) ? _selectedPlan : 'Todos';

    final List<String> monthKeys = _invoices
        .map((i) => _ts(i['createdAt']))
        .whereType<int>()
        .map(_monthKey)
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a));
    final List<String> monthOptions = ['Todos', ...monthKeys];
    final String selectedMonthKey = monthOptions.contains(_selectedMonthKey) ? _selectedMonthKey : 'Todos';

    final List<dynamic> filteredInvoices = _filteredInvoices;

    final double totalPaid = filteredInvoices.fold(
      0.0,
      (sum, i) => sum + (i['status'] == 'paid' ? ((i['amount'] as num?)?.toDouble() ?? 0.0) : 0.0),
    );
    final double totalPending = filteredInvoices.fold(
      0.0,
      (sum, i) => sum + (i['status'] == 'pending' ? ((i['amount'] as num?)?.toDouble() ?? 0.0) : 0.0),
    );
    final int pendingCount = filteredInvoices.where((i) => i['status'] == 'pending').length;
    final double collectionRatio = (totalPaid + totalPending) > 0 ? totalPaid / (totalPaid + totalPending) : 0.0;

    final bool hasActiveFilters = selectedPlan != 'Todos' || selectedMonthKey != 'Todos' || _selectedStatus != 'Todos';

    return _isLoading && _invoices.isEmpty
        ? const Center(child: CircularProgressIndicator(color: _accentColor))
        : RefreshIndicator(
            onRefresh: _fetchInvoices,
            color: _accentColor,
            backgroundColor: _glassColor,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildProductSwitcher(),
                  const SizedBox(height: 16),
                  _buildKpiRow(totalPaid, totalPending, pendingCount, filteredInvoices.length),
                  const SizedBox(height: 16),
                  _buildCollectionBar(collectionRatio),
                  const SizedBox(height: 24),
                  _buildFiltersSection(planOptions, selectedPlan, monthOptions, selectedMonthKey, hasActiveFilters),
                  const SizedBox(height: 24),
                  if (_errorMessage != null) ...[
                    Text(_errorMessage!, style: const TextStyle(color: Colors.redAccent)),
                    const SizedBox(height: 16),
                  ],
                  _buildInvoicesList(filteredInvoices, selectedMonthKey),
                ],
              ),
            ),
          );
  }

  // ─── Seletor de produto ─────────────────────────────────────────────────

  Widget _buildProductSwitcher() {
    return Row(
      children: [
        _buildProductTab(
          label: 'Sentinela GPS',
          value: 'guardian',
          icon: Icons.gps_fixed_rounded,
        ),
        const SizedBox(width: 8),
        _buildProductTab(
          label: 'FitFlow',
          value: 'fitflow',
          icon: Icons.fitness_center_rounded,
        ),
      ],
    );
  }

  Widget _buildProductTab({required String label, required String value, required IconData icon}) {
    final bool selected = _selectedProduct == value;
    return GestureDetector(
      onTap: () => _onProductChanged(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? _accentColor.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? _accentColor.withValues(alpha: 0.5) : Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: selected ? _accentColor : _textSecondary),
            const SizedBox(width: 8),
            Text(label, style: TextStyle(color: selected ? _accentColor : _textSecondary, fontSize: 13, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  // ─── KPIs ────────────────────────────────────────────────────────────────

  Widget _buildKpiRow(double totalPaid, double totalPending, int pendingCount, int totalCount) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWide = constraints.maxWidth >= 720;
        final int columns = isWide ? 4 : 2;
        final double gap = 12;
        final double cardWidth = (constraints.maxWidth - gap * (columns - 1)) / columns;

        final cards = [
          _buildKpiCard(width: cardWidth, icon: Icons.savings_rounded, color: _paidColor, label: 'RECEBIDO', value: 'R\$ ${totalPaid.toStringAsFixed(2)}'),
          _buildKpiCard(width: cardWidth, icon: Icons.hourglass_top_rounded, color: _pendingColor, label: 'A RECEBER', value: 'R\$ ${totalPending.toStringAsFixed(2)}'),
          _buildKpiCard(width: cardWidth, icon: Icons.warning_rounded, color: _overdueColor, label: 'PENDENTES', value: '$pendingCount'),
          _buildKpiCard(width: cardWidth, icon: Icons.receipt_long_rounded, color: _accentColor, label: 'FATURAS', value: '$totalCount'),
        ];

        return Wrap(spacing: gap, runSpacing: gap, children: cards);
      },
    );
  }

  Widget _buildKpiCard({required double width, required IconData icon, required Color color, required String label, required String value}) {
    return SizedBox(
      width: width,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _glassColor.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color.withValues(alpha: 0.25)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
                  child: Icon(icon, color: color, size: 18),
                ),
                const SizedBox(height: 12),
                Text(label, style: TextStyle(color: color.withValues(alpha: 0.85), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: _textPrimary, fontSize: 20, fontWeight: FontWeight.w900),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCollectionBar(double ratio) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            color: _glassColor.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Taxa de recebimento no período',
                      style: TextStyle(color: _textSecondary.withValues(alpha: 0.8), fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LayoutBuilder(
                        builder: (context, constraints) => Stack(
                          children: [
                            Container(height: 8, width: constraints.maxWidth, color: Colors.white.withValues(alpha: 0.06)),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 500),
                              curve: Curves.easeOutCubic,
                              height: 8,
                              width: constraints.maxWidth * ratio.clamp(0.0, 1.0),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(colors: [_paidColor, _accentColor]),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Text('${(ratio * 100).toStringAsFixed(0)}%', style: const TextStyle(color: _textPrimary, fontSize: 20, fontWeight: FontWeight.w900)),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Filtros ─────────────────────────────────────────────────────────────

  Widget _buildFiltersSection(
    List<String> planOptions,
    String selectedPlan,
    List<String> monthOptions,
    String selectedMonthKey,
    bool hasActiveFilters,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _buildPillDropdown(
              icon: Icons.category_rounded,
              placeholder: 'Plano',
              value: selectedPlan,
              options: planOptions,
              onChanged: (val) => setState(() => _selectedPlan = val),
            ),
            _buildPillDropdown(
              icon: Icons.calendar_month_rounded,
              placeholder: 'Mês',
              value: selectedMonthKey,
              options: monthOptions,
              displayText: _monthLabel,
              onChanged: (val) => setState(() => _selectedMonthKey = val),
            ),
            if (hasActiveFilters)
              TextButton.icon(
                onPressed: () => setState(() {
                  _selectedPlan = 'Todos';
                  _selectedMonthKey = 'Todos';
                  _selectedStatus = 'Todos';
                }),
                icon: const Icon(Icons.filter_alt_off_rounded, color: _textSecondary, size: 15),
                label: const Text('Limpar filtros', style: TextStyle(color: _textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildStatusChip('Todos', 'Todos', _accentColor, Icons.apps_rounded),
              const SizedBox(width: 8),
              _buildStatusChip('Pago', 'paid', _paidColor, Icons.check_circle_rounded),
              const SizedBox(width: 8),
              _buildStatusChip('Pendente', 'pending', _pendingColor, Icons.hourglass_top_rounded),
              const SizedBox(width: 8),
              _buildStatusChip('Atrasado', 'overdue', _overdueColor, Icons.warning_rounded),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPillDropdown({
    required IconData icon,
    required String placeholder,
    required String value,
    required List<String> options,
    required ValueChanged<String> onChanged,
    String Function(String)? displayText,
  }) {
    final String Function(String) toLabel = displayText ?? (opt) => opt;
    final bool isActive = value != 'Todos';

    return Container(
      constraints: const BoxConstraints(minWidth: 170),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        color: isActive ? _accentColor.withValues(alpha: 0.08) : Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isActive ? _accentColor.withValues(alpha: 0.35) : Colors.white.withValues(alpha: 0.08)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isDense: true,
          dropdownColor: _glassColor,
          borderRadius: BorderRadius.circular(14),
          icon: const Icon(Icons.expand_more_rounded, color: _textSecondary, size: 18),
          style: TextStyle(color: isActive ? _accentColor : _textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
          items: options
              .map((opt) => DropdownMenuItem(
                    value: opt,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, color: _accentColor.withValues(alpha: 0.8), size: 15),
                        const SizedBox(width: 8),
                        Text(opt == 'Todos' ? '$placeholder: Todos' : toLabel(opt)),
                      ],
                    ),
                  ))
              .toList(),
          onChanged: (val) {
            if (val != null) onChanged(val);
          },
        ),
      ),
    );
  }

  Widget _buildStatusChip(String label, String value, Color color, IconData icon) {
    final bool selected = _selectedStatus == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedStatus = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.15) : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: selected ? color.withValues(alpha: 0.5) : Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: selected ? color : _textSecondary),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: selected ? color : _textSecondary, fontSize: 12, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  // ─── Lista de faturas ────────────────────────────────────────────────────

  Widget _buildInvoicesList(List<dynamic> invoices, String selectedMonthKey) {
    if (invoices.isEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
            decoration: BoxDecoration(
              color: _glassColor.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Column(
              children: [
                Icon(Icons.receipt_long_outlined, color: Colors.white.withValues(alpha: 0.15), size: 44),
                const SizedBox(height: 12),
                Text(
                  _invoices.isEmpty ? 'Nenhuma mensalidade registrada no momento.' : 'Nenhuma mensalidade encontrada para os filtros selecionados.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _textSecondary, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Ordena por data de criação (mais recente primeiro)
    final sorted = List<dynamic>.from(invoices)
      ..sort((a, b) => (_ts(b['createdAt']) ?? 0).compareTo(_ts(a['createdAt']) ?? 0));

    // Sem filtro de mês: agrupa por mês para facilitar a leitura
    if (selectedMonthKey == 'Todos') {
      final Map<String, List<dynamic>> groups = {};
      for (final raw in sorted) {
        final invoice = Map<String, dynamic>.from(raw as Map);
        final createdAtMs = _ts(invoice['createdAt']);
        final key = createdAtMs != null ? _monthKey(createdAtMs) : 'Sem data';
        groups.putIfAbsent(key, () => []).add(invoice);
      }
      final orderedKeys = groups.keys.toList()..sort((a, b) => b.compareTo(a));

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final key in orderedKeys) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10, top: 4),
              child: Text(
                key == 'Sem data' ? 'SEM DATA' : _monthLabel(key).toUpperCase(),
                style: TextStyle(color: _textSecondary.withValues(alpha: 0.6), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5),
              ),
            ),
            ...groups[key]!.map((inv) => _buildInvoiceCard(Map<String, dynamic>.from(inv as Map))),
            const SizedBox(height: 12),
          ],
        ],
      );
    }

    return Column(
      children: sorted.map((inv) => _buildInvoiceCard(Map<String, dynamic>.from(inv as Map))).toList(),
    );
  }

  Widget _buildInvoiceCard(Map<String, dynamic> invoice) {
    final String clientName = invoice['clientName'] ?? 'Cliente Desconhecido';
    final String clientEmail = invoice['clientEmail'] ?? '';
    final String planName = invoice['planName'] ?? 'N/A';
    final double amount = (invoice['amount'] as num?)?.toDouble() ?? 0.0;
    final String paymentMethod = invoice['paymentMethod'] ?? 'N/A';
    final int? createdAtMs = _ts(invoice['createdAt']);
    final int? paidAtMs = _ts(invoice['paidAt']);
    final bool isPending = invoice['status'] == 'pending';

    final visuals = _statusVisuals(invoice);

    final String dateLabel = paidAtMs != null
        ? 'Pago em ${_formatTimestamp(paidAtMs, withTime: false)}'
        : createdAtMs != null
            ? 'Gerada em ${_formatTimestamp(createdAtMs, withTime: false)}'
            : 'Data indisponível';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _glassColor.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: visuals.color.withValues(alpha: isPending ? 0.3 : 0.1), width: isPending ? 1.2 : 1.0),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: visuals.color.withValues(alpha: 0.1), shape: BoxShape.circle),
                      child: Icon(visuals.icon, color: visuals.color, size: 18),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(clientName, style: const TextStyle(color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 14)),
                          if (clientEmail.isNotEmpty)
                            Text(clientEmail, style: const TextStyle(color: _textSecondary, fontSize: 11), overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('R\$ ${amount.toStringAsFixed(2)}', style: const TextStyle(color: _textPrimary, fontWeight: FontWeight.w900, fontSize: 15)),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: visuals.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: visuals.color.withValues(alpha: 0.3)),
                          ),
                          child: Text(visuals.label, style: TextStyle(color: visuals.color, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Divider(color: Colors.white10, height: 1),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _buildInfoTag(Icons.category_outlined, planName),
                    const SizedBox(width: 14),
                    _buildInfoTag(Icons.payments_outlined, paymentMethod.toUpperCase()),
                    const Spacer(),
                    Text(dateLabel, style: const TextStyle(color: _textSecondary, fontSize: 11)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (isPending)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isMutating ? null : () => _showConfirmMarkAsPaidDialog(invoice),
                          icon: const Icon(Icons.check_circle_outline_rounded, size: 16, color: _paidColor),
                          label: const Text('Marcar como paga', style: TextStyle(color: _paidColor, fontSize: 12, fontWeight: FontWeight.bold)),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: _paidColor.withValues(alpha: 0.35)),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      )
                    else
                      const Spacer(),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _isMutating ? null : () => _showConfirmDeleteDialog(invoice),
                      icon: const Icon(Icons.delete_outline_rounded, size: 16, color: _failedColor),
                      label: const Text('Excluir', style: TextStyle(color: _failedColor, fontSize: 12, fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: _failedColor.withValues(alpha: 0.3)),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoTag(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: _textSecondary.withValues(alpha: 0.7), size: 13),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(color: _textSecondary, fontSize: 11, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

// ─── Diálogo de Ordens de Compra ─────────────────────────────────────────────

class _PurchaseOrdersTabView extends ConsumerStatefulWidget {
  const _PurchaseOrdersTabView();

  @override
  ConsumerState<_PurchaseOrdersTabView> createState() => _PurchaseOrdersTabViewState();
}

class _PurchaseOrdersTabViewState extends ConsumerState<_PurchaseOrdersTabView> {
  final _formKey = GlobalKey<FormState>();
  final _pedidoController = TextEditingController();
  final _solicitanteController = TextEditingController();
  final _motivoController = TextEditingController();
  final _produtoController = TextEditingController();
  bool _aprovado = false;

  List<dynamic> _orders = [];
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchOrders();
  }

  @override
  void dispose() {
    _pedidoController.dispose();
    _solicitanteController.dispose();
    _motivoController.dispose();
    _produtoController.dispose();
    super.dispose();
  }

  Future<void> _fetchOrders() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final masterClient = ref.read(convexClientProvider);
      final result = await masterClient.query('fga_purchase_orders:list', {});
      if (mounted) setState(() => _orders = List<dynamic>.from(result ?? []));
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'Falha ao buscar ordens de compra: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);
    try {
      final masterClient = ref.read(convexClientProvider);
      await masterClient.mutation('fga_purchase_orders:create', {
        'pedido': _pedidoController.text.trim(),
        'solicitante': _solicitanteController.text.trim(),
        'motivo': _motivoController.text.trim(),
        'produto': _produtoController.text.trim(),
        'aprovado': _aprovado,
      });
      _pedidoController.clear();
      _solicitanteController.clear();
      _motivoController.clear();
      _produtoController.clear();
      if (mounted) setState(() => _aprovado = false);
      await _fetchOrders();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Falha ao criar ordem de compra: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _toggleApproved(Map<String, dynamic> order, bool value) async {
    final String orderId = order['_id'] as String;
    setState(() {
      final index = _orders.indexOf(order);
      if (index != -1) _orders[index] = {...order, 'aprovado': value};
    });
    try {
      final masterClient = ref.read(convexClientProvider);
      await masterClient.mutation('fga_purchase_orders:setApproved', {'orderId': orderId, 'aprovado': value});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Falha ao atualizar aprovação: $e'), backgroundColor: Colors.redAccent),
        );
      }
      await _fetchOrders();
    }
  }

  InputDecoration _fieldDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _textSecondary, fontSize: 13),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.03),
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
        borderSide: const BorderSide(color: _accentColor),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _fetchOrders,
      color: _accentColor,
      backgroundColor: _glassColor,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: _accentColor.withValues(alpha: 0.12), shape: BoxShape.circle),
                    child: const Icon(Icons.shopping_cart_checkout_rounded, color: _accentColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  const Text('Ordens de Compra', style: TextStyle(color: _textPrimary, fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 16),
              _buildFormCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _pedidoController,
                            style: const TextStyle(color: _textPrimary, fontSize: 13),
                            decoration: _fieldDecoration('Pedido'),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _solicitanteController,
                            style: const TextStyle(color: _textPrimary, fontSize: 13),
                            decoration: _fieldDecoration('Solicitante'),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _motivoController,
                      style: const TextStyle(color: _textPrimary, fontSize: 13),
                      decoration: _fieldDecoration('Motivo'),
                      maxLines: 2,
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _produtoController,
                      style: const TextStyle(color: _textPrimary, fontSize: 13),
                      decoration: _fieldDecoration('Produto'),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      value: _aprovado,
                      onChanged: (v) => setState(() => _aprovado = v),
                      activeColor: _paidColor,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Aprovado', style: TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _isSaving ? null : _submit,
                        icon: _isSaving
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                            : const Icon(Icons.add_rounded, size: 18, color: Colors.black),
                        label: Text(_isSaving ? 'Salvando...' : 'Adicionar Ordem de Compra', style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accentColor,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'ORDENS REGISTRADAS',
                style: TextStyle(color: _textSecondary.withValues(alpha: 0.6), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5),
              ),
              const SizedBox(height: 12),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator(color: _accentColor)),
                )
              else if (_errorMessage != null)
                Text(_errorMessage!, style: const TextStyle(color: Colors.redAccent))
              else if (_orders.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('Nenhuma ordem de compra registrada.', style: TextStyle(color: _textSecondary, fontSize: 13)),
                )
              else
                ..._orders.map((raw) => _buildOrderCard(Map<String, dynamic>.from(raw as Map))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFormCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: _glassColor.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final bool aprovado = order['aprovado'] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: (aprovado ? _paidColor : _pendingColor).withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(order['pedido']?.toString() ?? '', style: const TextStyle(color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 14)),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    aprovado ? 'APROVADO' : 'PENDENTE',
                    style: TextStyle(color: aprovado ? _paidColor : _pendingColor, fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                  ),
                  Switch(
                    value: aprovado,
                    onChanged: (v) => _toggleApproved(order, v),
                    activeColor: _paidColor,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          _buildOrderInfoRow(Icons.person_outline_rounded, 'Solicitante', order['solicitante']?.toString() ?? ''),
          const SizedBox(height: 4),
          _buildOrderInfoRow(Icons.inventory_2_outlined, 'Produto', order['produto']?.toString() ?? ''),
          const SizedBox(height: 4),
          _buildOrderInfoRow(Icons.notes_rounded, 'Motivo', order['motivo']?.toString() ?? ''),
        ],
      ),
    );
  }

  Widget _buildOrderInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: _textSecondary.withValues(alpha: 0.7), size: 13),
        const SizedBox(width: 6),
        Text('$label: ', style: const TextStyle(color: _textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
        Expanded(child: Text(value, style: const TextStyle(color: _textSecondary, fontSize: 12))),
      ],
    );
  }
}

// ─── Diálogo de Gerenciador de Contratos ────────────────────────────────────

const Map<String, String> _contractStatusLabels = {
  'ativo': 'Ativo',
  'expirado': 'Expirado',
  'encerrado': 'Encerrado',
};

Color _contractStatusColor(String status) {
  if (status == 'expirado') return _overdueColor;
  if (status == 'encerrado') return _failedColor;
  return _paidColor;
}

class _ContractsTabView extends ConsumerStatefulWidget {
  const _ContractsTabView();

  @override
  ConsumerState<_ContractsTabView> createState() => _ContractsTabViewState();
}

class _ContractsTabViewState extends ConsumerState<_ContractsTabView> {
  final _formKey = GlobalKey<FormState>();
  final _tituloController = TextEditingController();
  final _contraparteController = TextEditingController();
  final _valorController = TextEditingController();

  DateTime? _dataInicio;
  DateTime? _dataVencimento;
  String _status = 'ativo';
  String? _anexoStorageId;
  String? _anexoFileName;
  bool _isUploadingFile = false;

  String? _editingId;
  List<dynamic> _contracts = [];
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchContracts();
  }

  @override
  void dispose() {
    _tituloController.dispose();
    _contraparteController.dispose();
    _valorController.dispose();
    super.dispose();
  }

  int? _ts(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return DateTime.tryParse(value)?.millisecondsSinceEpoch;
    return null;
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _fetchContracts() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final masterClient = ref.read(convexClientProvider);
      final result = await masterClient.query('fga_contracts:list', {});
      if (mounted) setState(() => _contracts = List<dynamic>.from(result ?? []));
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'Falha ao buscar contratos: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _clearForm() {
    _tituloController.clear();
    _contraparteController.clear();
    _valorController.clear();
    setState(() {
      _editingId = null;
      _dataInicio = null;
      _dataVencimento = null;
      _status = 'ativo';
      _anexoStorageId = null;
      _anexoFileName = null;
    });
  }

  void _startEdit(Map<String, dynamic> contract) {
    _tituloController.text = contract['titulo']?.toString() ?? '';
    _contraparteController.text = contract['contraparte']?.toString() ?? '';
    final dynamic valor = contract['valor'];
    _valorController.text = valor != null ? (double.tryParse(valor.toString())?.toStringAsFixed(2) ?? '') : '';
    final int? inicioMs = _ts(contract['dataInicio']);
    final int? vencimentoMs = _ts(contract['dataVencimento']);
    setState(() {
      _editingId = contract['_id'] as String;
      _dataInicio = inicioMs != null ? DateTime.fromMillisecondsSinceEpoch(inicioMs) : null;
      _dataVencimento = vencimentoMs != null ? DateTime.fromMillisecondsSinceEpoch(vencimentoMs) : null;
      _status = _contractStatusLabels.containsKey(contract['status']) ? contract['status'] as String : 'ativo';
      _anexoStorageId = contract['anexoStorageId']?.toString();
      _anexoFileName = _anexoStorageId;
    });
  }

  Future<void> _pickDate({required bool isStart}) async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: (isStart ? _dataInicio : _dataVencimento) ?? now,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _dataInicio = picked;
        } else {
          _dataVencimento = picked;
        }
      });
    }
  }

  Future<void> _pickAndUploadFile() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();

    setState(() => _isUploadingFile = true);
    try {
      final masterClient = ref.read(convexClientProvider);
      final postUrl = await masterClient.mutation('auth:generateUploadUrl', {});
      final uploadResponse = await http.post(
        Uri.parse(postUrl as String),
        headers: {'Content-Type': 'application/pdf'},
        body: bytes,
      );
      if (uploadResponse.statusCode != 200) {
        throw Exception('Erro ao enviar arquivo ao servidor.');
      }
      final responseData = jsonDecode(uploadResponse.body);
      final storageId = responseData['storageId'] as String;
      if (mounted) {
        setState(() {
          _anexoStorageId = storageId;
          _anexoFileName = picked.name;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Falha ao enviar o arquivo: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingFile = false);
    }
  }

  Future<void> _openAttachment(String storageId) async {
    try {
      final masterClient = ref.read(convexClientProvider);
      final url = await masterClient.query('files:getUrl', {'storageId': storageId});
      if (url != null) {
        await launchUrl(Uri.parse(url as String), mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Falha ao abrir anexo: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSaving = true);
    try {
      final masterClient = ref.read(convexClientProvider);
      final double? valor = double.tryParse(_valorController.text.trim().replaceAll(',', '.'));
      final args = {
        'titulo': _tituloController.text.trim(),
        'contraparte': _contraparteController.text.trim(),
        'valor': valor,
        'dataInicio': _dataInicio?.millisecondsSinceEpoch,
        'dataVencimento': _dataVencimento?.millisecondsSinceEpoch,
        'status': _status,
        'anexoStorageId': _anexoStorageId,
      };
      if (_editingId != null) {
        await masterClient.mutation('fga_contracts:update', {'contractId': _editingId, ...args});
      } else {
        await masterClient.mutation('fga_contracts:create', args);
      }
      _clearForm();
      await _fetchContracts();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Falha ao salvar contrato: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteContract(String contractId) async {
    try {
      final masterClient = ref.read(convexClientProvider);
      await masterClient.mutation('fga_contracts:delete', {'contractId': contractId});
      if (_editingId == contractId) _clearForm();
      await _fetchContracts();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Falha ao excluir contrato: $e'), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  void _confirmDelete(Map<String, dynamic> contract) {
    final String titulo = contract['titulo']?.toString() ?? 'este contrato';
    showDialog(
      context: context,
      builder: (confirmContext) => Dialog(
        backgroundColor: Colors.transparent,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: _glassColor.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: _failedColor.withValues(alpha: 0.25)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: _failedColor.withValues(alpha: 0.12), shape: BoxShape.circle),
                    child: const Icon(Icons.delete_forever_rounded, color: _failedColor, size: 26),
                  ),
                  const SizedBox(height: 16),
                  const Text('Excluir Contrato', style: TextStyle(color: _textPrimary, fontSize: 17, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(
                    'Excluir permanentemente o contrato "$titulo"? Essa ação não pode ser desfeita.',
                    style: const TextStyle(color: _textSecondary, fontSize: 13, height: 1.4),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.of(confirmContext).pop(),
                          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                          child: const Text('CANCELAR', style: TextStyle(color: _textSecondary, fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.of(confirmContext).pop();
                            _deleteContract(contract['_id'] as String);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _failedColor,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: const Text('EXCLUIR', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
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
  }

  InputDecoration _fieldDecoration(String label, {bool required = false}) {
    return InputDecoration(
      labelText: required ? '$label *' : label,
      labelStyle: const TextStyle(color: _textSecondary, fontSize: 13),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.03),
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
        borderSide: const BorderSide(color: _accentColor),
      ),
    );
  }

  Widget _buildDateButton({required String label, required DateTime? value, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_month_rounded, color: _textSecondary, size: 16),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                value != null ? _formatDate(value) : label,
                style: TextStyle(color: value != null ? _textPrimary : _textSecondary, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isEditing = _editingId != null;
    return RefreshIndicator(
      onRefresh: _fetchContracts,
      color: _accentColor,
      backgroundColor: _glassColor,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: _accentColor.withValues(alpha: 0.12), shape: BoxShape.circle),
                    child: const Icon(Icons.description_rounded, color: _accentColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  const Text('Gerenciador de Contratos', style: TextStyle(color: _textPrimary, fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 16),
              _buildFormCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isEditing) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: _pendingColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _pendingColor.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.edit_rounded, color: _pendingColor, size: 14),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text('Editando contrato', style: TextStyle(color: _pendingColor, fontSize: 12, fontWeight: FontWeight.w600)),
                            ),
                            GestureDetector(
                              onTap: _clearForm,
                              child: const Text('Cancelar', style: TextStyle(color: _textSecondary, fontSize: 12, fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                      ),
                    ],
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            controller: _tituloController,
                            style: const TextStyle(color: _textPrimary, fontSize: 13),
                            decoration: _fieldDecoration('Título', required: true),
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _valorController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: const TextStyle(color: _textPrimary, fontSize: 13),
                            decoration: _fieldDecoration('Valor (R\$)'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _contraparteController,
                      style: const TextStyle(color: _textPrimary, fontSize: 13),
                      decoration: _fieldDecoration('Contraparte (cliente/fornecedor)', required: true),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _buildDateButton(label: 'Data de início', value: _dataInicio, onTap: () => _pickDate(isStart: true))),
                        const SizedBox(width: 12),
                        Expanded(child: _buildDateButton(label: 'Data de vencimento', value: _dataVencimento, onTap: () => _pickDate(isStart: false))),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _status,
                          isDense: true,
                          isExpanded: true,
                          dropdownColor: _glassColor,
                          icon: const Icon(Icons.expand_more_rounded, color: _textSecondary, size: 18),
                          style: const TextStyle(color: _textPrimary, fontSize: 13, fontWeight: FontWeight.w600),
                          items: _contractStatusLabels.entries
                              .map((entry) => DropdownMenuItem(
                                    value: entry.key,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.circle, color: _contractStatusColor(entry.key), size: 10),
                                        const SizedBox(width: 8),
                                        Text('Status: ${entry.value}'),
                                      ],
                                    ),
                                  ))
                              .toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _status = val);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isUploadingFile ? null : _pickAndUploadFile,
                            icon: _isUploadingFile
                                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: _accentColor))
                                : const Icon(Icons.attach_file_rounded, size: 16, color: _accentColor),
                            label: Text(
                              _anexoFileName ?? 'Anexar contrato (PDF)',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: _accentColor, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: _accentColor.withValues(alpha: 0.35)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                        if (_anexoStorageId != null)
                          IconButton(
                            onPressed: () => setState(() {
                              _anexoStorageId = null;
                              _anexoFileName = null;
                            }),
                            icon: const Icon(Icons.close_rounded, color: _textSecondary, size: 18),
                            tooltip: 'Remover anexo',
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _isSaving ? null : _submit,
                        icon: _isSaving
                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                            : Icon(isEditing ? Icons.save_rounded : Icons.add_rounded, size: 18, color: Colors.black),
                        label: Text(
                          _isSaving ? 'Salvando...' : (isEditing ? 'Salvar Alterações' : 'Adicionar Contrato'),
                          style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accentColor,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'CONTRATOS CADASTRADOS',
                style: TextStyle(color: _textSecondary.withValues(alpha: 0.6), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5),
              ),
              const SizedBox(height: 12),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator(color: _accentColor)),
                )
              else if (_errorMessage != null)
                Text(_errorMessage!, style: const TextStyle(color: Colors.redAccent))
              else if (_contracts.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text('Nenhum contrato cadastrado.', style: TextStyle(color: _textSecondary, fontSize: 13)),
                )
              else
                ..._contracts.map((raw) => _buildContractCard(Map<String, dynamic>.from(raw as Map))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFormCard({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: _glassColor.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _buildContractCard(Map<String, dynamic> contract) {
    final String titulo = contract['titulo']?.toString() ?? '';
    final String contraparte = contract['contraparte']?.toString() ?? '';
    final dynamic valorRaw = contract['valor'];
    final double? valor = valorRaw != null ? double.tryParse(valorRaw.toString()) : null;
    final String status = _contractStatusLabels.containsKey(contract['status']) ? contract['status'] as String : 'ativo';
    final int? inicioMs = _ts(contract['dataInicio']);
    final int? vencimentoMs = _ts(contract['dataVencimento']);
    final String? anexoStorageId = contract['anexoStorageId']?.toString();
    final bool isBeingEdited = _editingId == contract['_id'];
    final Color statusColor = _contractStatusColor(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: (isBeingEdited ? _pendingColor : statusColor).withValues(alpha: isBeingEdited ? 0.4 : 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(titulo, style: const TextStyle(color: _textPrimary, fontWeight: FontWeight.bold, fontSize: 14)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                ),
                child: Text(
                  _contractStatusLabels[status]!.toUpperCase(),
                  style: TextStyle(color: statusColor, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 0.5),
                ),
              ),
              IconButton(
                onPressed: () => _startEdit(contract),
                icon: const Icon(Icons.edit_outlined, color: _accentColor, size: 18),
                visualDensity: VisualDensity.compact,
                tooltip: 'Editar',
              ),
              IconButton(
                onPressed: () => _confirmDelete(contract),
                icon: const Icon(Icons.delete_outline_rounded, color: _failedColor, size: 18),
                visualDensity: VisualDensity.compact,
                tooltip: 'Excluir',
              ),
            ],
          ),
          const SizedBox(height: 2),
          _buildContractInfoRow(Icons.handshake_outlined, 'Contraparte', contraparte),
          if (valor != null) ...[
            const SizedBox(height: 4),
            _buildContractInfoRow(Icons.payments_outlined, 'Valor', 'R\$ ${valor.toStringAsFixed(2)}'),
          ],
          if (inicioMs != null || vencimentoMs != null) ...[
            const SizedBox(height: 4),
            _buildContractInfoRow(
              Icons.event_rounded,
              'Vigência',
              '${inicioMs != null ? _formatDate(DateTime.fromMillisecondsSinceEpoch(inicioMs)) : '—'} até ${vencimentoMs != null ? _formatDate(DateTime.fromMillisecondsSinceEpoch(vencimentoMs)) : '—'}',
            ),
          ],
          if (anexoStorageId != null) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => _openAttachment(anexoStorageId),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.picture_as_pdf_rounded, color: _accentColor, size: 14),
                  const SizedBox(width: 6),
                  Text('Ver documento anexado', style: TextStyle(color: _accentColor, fontSize: 12, fontWeight: FontWeight.w600, decoration: TextDecoration.underline)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildContractInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: _textSecondary.withValues(alpha: 0.7), size: 13),
        const SizedBox(width: 6),
        Text('$label: ', style: const TextStyle(color: _textSecondary, fontSize: 12, fontWeight: FontWeight.w600)),
        Expanded(child: Text(value, style: const TextStyle(color: _textSecondary, fontSize: 12))),
      ],
    );
  }
}

// ─── Aba: Visão Geral (painel consolidado) ──────────────────────────────────

class _ActivityEvent {
  _ActivityEvent({required this.timestampMs, required this.icon, required this.color, required this.text});
  final int timestampMs;
  final IconData icon;
  final Color color;
  final String text;
}

class _OverviewTab extends ConsumerStatefulWidget {
  const _OverviewTab({required this.onGoToTab});
  final ValueChanged<int> onGoToTab;

  @override
  ConsumerState<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends ConsumerState<_OverviewTab> {
  bool _isLoading = true;
  List<dynamic> _guardianInvoices = [];
  List<dynamic> _fitflowInvoices = [];
  List<dynamic> _contracts = [];
  List<dynamic> _suppliers = [];
  List<dynamic> _purchaseOrders = [];

  @override
  void initState() {
    super.initState();
    _fetchAll();
  }

  int? _ts(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return DateTime.tryParse(value)?.millisecondsSinceEpoch;
    return null;
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<List<dynamic>> _safeQuery(String path) async {
    try {
      final masterClient = ref.read(convexClientProvider);
      final result = await masterClient.query(path, {});
      return List<dynamic>.from(result ?? []);
    } catch (e) {
      return [];
    }
  }

  Future<void> _fetchAll() async {
    setState(() => _isLoading = true);
    final results = await Future.wait([
      _safeQuery('gt_billing:listAllInvoices'),
      _safeQuery('fit_billing:listAllInvoices'),
      _safeQuery('fga_contracts:list'),
      _safeQuery('fga_suppliers:list'),
      _safeQuery('fga_purchase_orders:list'),
    ]);
    if (!mounted) return;
    setState(() {
      _guardianInvoices = results[0];
      _fitflowInvoices = results[1];
      _contracts = results[2];
      _suppliers = results[3];
      _purchaseOrders = results[4];
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: _accentColor));
    }

    final List<dynamic> allInvoices = [..._guardianInvoices, ..._fitflowInvoices];
    double totalPaid = 0;
    double totalPending = 0;
    int overdueCount = 0;
    for (final raw in allInvoices) {
      final invoice = Map<String, dynamic>.from(raw as Map);
      final double amount = (invoice['amount'] as num?)?.toDouble() ?? 0.0;
      if (invoice['status'] == 'paid') totalPaid += amount;
      if (invoice['status'] == 'pending') {
        totalPending += amount;
        final int? dueMs = _ts(invoice['dueDate']);
        if (dueMs != null && DateTime.fromMillisecondsSinceEpoch(dueMs).isBefore(DateTime.now())) {
          overdueCount++;
        }
      }
    }

    final List<Map<String, dynamic>> contracts = _contracts.map((raw) => Map<String, dynamic>.from(raw as Map)).toList();
    final List<Map<String, dynamic>> activeContracts = contracts.where((c) => (c['status'] ?? 'ativo') == 'ativo').toList();
    double compromissoMensal = 0;
    for (final c in activeContracts) {
      final dynamic v = c['valor'];
      if (v != null) compromissoMensal += double.tryParse(v.toString()) ?? 0;
    }
    final DateTime now = DateTime.now();
    final List<Map<String, dynamic>> expiringSoon = activeContracts.where((c) {
      final int? ms = _ts(c['dataVencimento']);
      if (ms == null) return false;
      final int days = DateTime.fromMillisecondsSinceEpoch(ms).difference(now).inDays;
      return days >= 0 && days <= 30;
    }).toList()
      ..sort((a, b) => _ts(a['dataVencimento'])!.compareTo(_ts(b['dataVencimento'])!));

    final int pendingPOs = _purchaseOrders.where((raw) => (raw as Map)['aprovado'] != true).length;

    final Map<String, int> categoriaCounts = {};
    for (final raw in _suppliers) {
      final supplier = Map<String, dynamic>.from(raw as Map);
      final String? cat = (supplier['categoria'] as String?)?.trim();
      final String key = (cat == null || cat.isEmpty) ? 'Sem categoria' : cat;
      categoriaCounts[key] = (categoriaCounts[key] ?? 0) + 1;
    }
    final sortedCategorias = categoriaCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    final List<_ActivityEvent> activity = [];
    for (final raw in allInvoices) {
      final invoice = Map<String, dynamic>.from(raw as Map);
      final int? paidMs = _ts(invoice['paidAt']);
      if (paidMs != null) {
        final double amount = (invoice['amount'] as num?)?.toDouble() ?? 0.0;
        activity.add(_ActivityEvent(
          timestampMs: paidMs,
          icon: Icons.check_circle_rounded,
          color: _paidColor,
          text: 'Fatura de ${invoice['clientName'] ?? 'cliente'} paga — R\$ ${amount.toStringAsFixed(2)}',
        ));
      }
    }
    for (final c in contracts) {
      final int? ms = _ts(c['createdAt']);
      if (ms != null) {
        activity.add(_ActivityEvent(
          timestampMs: ms,
          icon: Icons.description_rounded,
          color: _accentColor,
          text: 'Novo contrato: ${c['titulo'] ?? ''}',
        ));
      }
    }
    for (final raw in _suppliers) {
      final supplier = Map<String, dynamic>.from(raw as Map);
      final int? ms = _ts(supplier['createdAt']);
      if (ms != null) {
        activity.add(_ActivityEvent(
          timestampMs: ms,
          icon: Icons.local_shipping_rounded,
          color: _accentColor,
          text: 'Novo fornecedor: ${supplier['nome'] ?? ''}',
        ));
      }
    }
    for (final raw in _purchaseOrders) {
      final order = Map<String, dynamic>.from(raw as Map);
      final int? ms = _ts(order['createdAt']);
      if (ms != null) {
        activity.add(_ActivityEvent(
          timestampMs: ms,
          icon: Icons.shopping_cart_checkout_rounded,
          color: _accentColor,
          text: 'Nova ordem de compra: ${order['pedido'] ?? ''}',
        ));
      }
    }
    activity.sort((a, b) => b.timestampMs.compareTo(a.timestampMs));
    final List<_ActivityEvent> recentActivity = activity.take(8).toList();

    final bool tudoEmDia = overdueCount == 0 && expiringSoon.isEmpty && pendingPOs == 0;

    return RefreshIndicator(
      onRefresh: _fetchAll,
      color: _accentColor,
      backgroundColor: _glassColor,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeroBanner(tudoEmDia, overdueCount, expiringSoon.length, pendingPOs),
            const SizedBox(height: 20),
            _buildKpiGrid(totalPaid, totalPending, overdueCount, activeContracts.length, compromissoMensal, _suppliers.length, pendingPOs),
            const SizedBox(height: 24),
            _buildAlertsPanel(overdueCount, expiringSoon, pendingPOs, tudoEmDia),
            const SizedBox(height: 24),
            if (sortedCategorias.isNotEmpty) ...[
              _buildSectionTitle('FORNECEDORES POR CATEGORIA'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: sortedCategorias
                    .map((entry) => _buildCategoryChip(entry.key, entry.value))
                    .toList(),
              ),
              const SizedBox(height: 24),
            ],
            _buildSectionTitle('ATIVIDADE RECENTE'),
            const SizedBox(height: 12),
            if (recentActivity.isEmpty)
              const Text('Nenhuma atividade registrada ainda.', style: TextStyle(color: _textSecondary, fontSize: 13))
            else
              _buildActivityFeed(recentActivity),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String text) {
    return Text(text, style: TextStyle(color: _textSecondary.withValues(alpha: 0.6), fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1.5));
  }

  Widget _buildHeroBanner(bool tudoEmDia, int overdueCount, int expiringSoonCount, int pendingPOs) {
    final String subtitle = tudoEmDia
        ? 'Tudo em dia — nenhuma pendência crítica no momento.'
        : [
            if (overdueCount > 0) '$overdueCount fatura(s) atrasada(s)',
            if (expiringSoonCount > 0) '$expiringSoonCount contrato(s) vencendo em breve',
            if (pendingPOs > 0) '$pendingPOs ordem(ns) de compra aguardando aprovação',
          ].join(' • ');

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_accentColor.withValues(alpha: 0.1), _glassColor.withValues(alpha: 0.7)],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _accentColor.withValues(alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: _accentColor.withValues(alpha: 0.15), shape: BoxShape.circle),
                    child: Icon(tudoEmDia ? Icons.verified_rounded : Icons.insights_rounded, color: _accentColor, size: 22),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Text('Painel Financeiro FGA', style: TextStyle(color: _textPrimary, fontSize: 19, fontWeight: FontWeight.w900)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(subtitle, style: const TextStyle(color: _textSecondary, fontSize: 13, height: 1.4)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKpiGrid(
    double totalPaid,
    double totalPending,
    int overdueCount,
    int activeContractsCount,
    double compromissoMensal,
    int suppliersCount,
    int pendingPOs,
  ) {
    final cards = [
      _KpiTile(icon: Icons.savings_rounded, color: _paidColor, label: 'RECEBIDO (TOTAL)', value: 'R\$ ${totalPaid.toStringAsFixed(2)}'),
      _KpiTile(icon: Icons.hourglass_top_rounded, color: _pendingColor, label: 'A RECEBER', value: 'R\$ ${totalPending.toStringAsFixed(2)}'),
      _KpiTile(icon: Icons.warning_rounded, color: _overdueColor, label: 'FATURAS ATRASADAS', value: '$overdueCount'),
      _KpiTile(icon: Icons.description_rounded, color: _accentColor, label: 'CONTRATOS ATIVOS', value: '$activeContractsCount'),
      _KpiTile(icon: Icons.account_balance_rounded, color: _accentColor, label: 'COMPROMETIDO EM CONTRATOS', value: 'R\$ ${compromissoMensal.toStringAsFixed(2)}'),
      _KpiTile(icon: Icons.local_shipping_rounded, color: _accentColor, label: 'FORNECEDORES', value: '$suppliersCount'),
      _KpiTile(icon: Icons.shopping_cart_checkout_rounded, color: _pendingColor, label: 'OCs PENDENTES', value: '$pendingPOs'),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isWide = constraints.maxWidth >= 900;
        final int columns = isWide ? 4 : (constraints.maxWidth >= 560 ? 3 : 2);
        const double gap = 12;
        final double cardWidth = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: cards.map((c) => SizedBox(width: cardWidth, child: _buildKpiCard(c))).toList(),
        );
      },
    );
  }

  Widget _buildKpiCard(_KpiTile tile) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _glassColor.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: tile.color.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: tile.color.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: Icon(tile.icon, color: tile.color, size: 18),
              ),
              const SizedBox(height: 12),
              Text(tile.label, style: TextStyle(color: tile.color.withValues(alpha: 0.85), fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)),
              const SizedBox(height: 4),
              Text(
                tile.value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _textPrimary, fontSize: 18, fontWeight: FontWeight.w900),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAlertsPanel(int overdueCount, List<Map<String, dynamic>> expiringSoon, int pendingPOs, bool tudoEmDia) {
    if (tudoEmDia) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _paidColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _paidColor.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: _paidColor, size: 20),
            const SizedBox(width: 12),
            const Expanded(
              child: Text('Nenhum alerta no momento. Faturas, contratos e ordens de compra estão em dia.', style: TextStyle(color: _textPrimary, fontSize: 13)),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle('ALERTAS & PENDÊNCIAS'),
        const SizedBox(height: 12),
        if (overdueCount > 0)
          _buildAlertRow(
            icon: Icons.warning_rounded,
            color: _overdueColor,
            text: '$overdueCount fatura(s) atrasada(s) aguardando pagamento.',
            actionLabel: 'Ver faturas',
            onAction: () => widget.onGoToTab(1),
          ),
        if (expiringSoon.isNotEmpty) ...[
          const SizedBox(height: 8),
          for (final contract in expiringSoon.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _buildAlertRow(
                icon: Icons.event_busy_rounded,
                color: _pendingColor,
                text: 'Contrato "${contract['titulo'] ?? ''}" vence em ${DateTime.fromMillisecondsSinceEpoch(_ts(contract['dataVencimento'])!).difference(DateTime.now()).inDays} dia(s) (${_formatDate(DateTime.fromMillisecondsSinceEpoch(_ts(contract['dataVencimento'])!))}).',
                actionLabel: 'Ver contratos',
                onAction: () => widget.onGoToTab(2),
              ),
            ),
        ],
        if (pendingPOs > 0)
          _buildAlertRow(
            icon: Icons.pending_actions_rounded,
            color: _accentColor,
            text: '$pendingPOs ordem(ns) de compra aguardando aprovação.',
            actionLabel: 'Ver ordens',
            onAction: () => widget.onGoToTab(3),
          ),
      ],
    );
  }

  Widget _buildAlertRow({required IconData icon, required Color color, required String text, required String actionLabel, required VoidCallback onAction}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(color: _textPrimary, fontSize: 13))),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onAction,
            child: Text(actionLabel, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChip(String label, int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: _accentColor.withValues(alpha: 0.2)),
      ),
      child: Text(
        '$label · $count',
        style: const TextStyle(color: _textSecondary, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildActivityFeed(List<_ActivityEvent> events) {
    return Column(
      children: events
          .map((event) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: event.color.withValues(alpha: 0.12), shape: BoxShape.circle),
                      child: Icon(event.icon, color: event.color, size: 14),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(event.text, style: const TextStyle(color: _textPrimary, fontSize: 13)),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatDate(DateTime.fromMillisecondsSinceEpoch(event.timestampMs)),
                      style: const TextStyle(color: _textSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ))
          .toList(),
    );
  }
}

class _KpiTile {
  const _KpiTile({required this.icon, required this.color, required this.label, required this.value});
  final IconData icon;
  final Color color;
  final String label;
  final String value;
}
