import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/utils/url_helper.dart';
import 'aln_page_widgets.dart';

/// Cockpit 360° do Cliente Sentinela GPS dentro do Triforce Operação:
/// perfil completo, visão financeira (criar/pagar/excluir faturas, LTV, mensalidade) e frota/rastreadores.
class TriforceSentinelaUserDetailScreen extends ConsumerStatefulWidget {
  final String clientId;
  final Map<String, dynamic>? clientData;
  final VoidCallback? onClientUpdated;

  const TriforceSentinelaUserDetailScreen({
    super.key,
    required this.clientId,
    this.clientData,
    this.onClientUpdated,
  });

  @override
  ConsumerState<TriforceSentinelaUserDetailScreen> createState() =>
      _TriforceSentinelaUserDetailScreenState();
}

class _TriforceSentinelaUserDetailScreenState
    extends ConsumerState<TriforceSentinelaUserDetailScreen> {
  static const _cyan = Color(0xFF00E5FF);
  static const _green = Color(0xFF00E676);
  static const _amber = Color(0xFFF59E0B);
  static const _purple = Color(0xFF8B5CF6);

  Map<String, dynamic>? _client;
  List<Map<String, dynamic>> _vehicles = [];
  List<Map<String, dynamic>> _trackers = [];
  List<Map<String, dynamic>> _invoices = [];
  bool _isLoading = true;
  bool _isRefreshing = false;
  bool _avatarFailed = false;
  Timer? _autoRefreshTimer;

  @override
  void initState() {
    super.initState();
    _client = widget.clientData;
    _loadClientDetails();
    _autoRefreshTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => _loadClientDetails(silent: true),
    );
  }

  @override
  void dispose() {
    _autoRefreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadClientDetails({bool silent = false}) async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    if (!silent) setState(() => _isLoading = true);

    try {
      final convex = ref.read(convexClientProvider);
      final futures = await Future.wait([
        (_client == null || silent)
            ? convex.query('gt_clients:get', {'id': widget.clientId}).catchError((_) => null)
            : Future.value(_client),
        convex.query('gt_vehicles:list', {}).catchError((_) => const []),
        convex.query('gt_trackers:list', {}).catchError((_) => const []),
        convex.query('gt_billing:listAllInvoices', {}).catchError((_) => const []),
      ]);

      Map<String, dynamic>? nextClient = _client;
      final clientRaw = futures[0];
      if (clientRaw is Map) {
        nextClient = Map<String, dynamic>.from(clientRaw);
      } else if (clientRaw is List && clientRaw.isNotEmpty && clientRaw.first is Map) {
        nextClient = Map<String, dynamic>.from(clientRaw.first as Map);
      }

      final currentClientId = (nextClient?['_id'] ?? nextClient?['id'] ?? widget.clientId).toString();
      final currentEmail = (nextClient?['email'] ?? '').toString().toLowerCase().trim();

      final vehicles = <Map<String, dynamic>>[];
      if (futures[1] is List) {
        for (final v in futures[1] as List) {
          if (v is! Map) continue;
          final vm = Map<String, dynamic>.from(v);
          final vClientId = (vm['clientId'] ?? vm['client_id'])?.toString();
          final vEmail = (vm['clientEmail'] ?? vm['client_email'] ?? '').toString().toLowerCase().trim();
          if ((vClientId != null && vClientId == currentClientId) ||
              (currentEmail.isNotEmpty && vEmail == currentEmail)) {
            vehicles.add(vm);
          }
        }
      }

      final trackers = <Map<String, dynamic>>[];
      if (futures[2] is List) {
        for (final t in futures[2] as List) {
          if (t is Map) trackers.add(Map<String, dynamic>.from(t));
        }
      }

      final invoices = <Map<String, dynamic>>[];
      if (futures[3] is List) {
        for (final inv in futures[3] as List) {
          if (inv is! Map) continue;
          final im = Map<String, dynamic>.from(inv);
          final invClientId = (im['clientId'] ?? im['client_id'])?.toString();
          final invEmail = (im['clientEmail'] ?? im['client_email'] ?? '').toString().toLowerCase().trim();
          if ((invClientId != null && invClientId == currentClientId) ||
              (currentEmail.isNotEmpty && invEmail == currentEmail)) {
            invoices.add(im);
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _client = nextClient;
        _vehicles = vehicles;
        _trackers = trackers;
        _invoices = invoices;
      });
    } catch (e) {
      debugPrint('[TriforceSentinelaUserDetail] Erro ao carregar detalhes: $e');
    } finally {
      _isRefreshing = false;
      if (mounted && !silent) setState(() => _isLoading = false);
    }
  }

  Future<void> _openWhatsApp(String phone, String name) async {
    final cleanPhone = phone.replaceAll(RegExp(r'\D'), '');
    if (cleanPhone.isEmpty) return;
    final url = Uri.parse(
      'https://wa.me/55$cleanPhone?text=${Uri.encodeComponent("Olá $name, sou da equipe do Sentinela GPS!")}',
    );
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _toggleBloqueioUsuario(bool isCurrentlyActive, String name) async {
    final willBlock = isCurrentlyActive;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF14161D),
        title: Text(
          willBlock ? 'Bloquear acesso do usuário' : 'Desbloquear acesso',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          willBlock
              ? 'Deseja bloquear o acesso de "$name" ao Sentinela GPS? Ele não conseguirá entrar no aplicativo até ser desbloqueado.'
              : 'Deseja restaurar o acesso de "$name" ao Sentinela GPS?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: willBlock ? Colors.redAccent : _green,
              foregroundColor: willBlock ? Colors.white : Colors.black,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(willBlock ? 'Bloquear' : 'Desbloquear'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    final cid = (_client?['_id'] ?? _client?['id'] ?? widget.clientId).toString();
    try {
      await ref.read(convexClientProvider).mutation('gt_clients:setAccessStatus', {
        'clientId': cid,
        'blocked': willBlock,
      });
      await _loadClientDetails();
      widget.onClientUpdated?.call();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(willBlock ? 'Acesso bloqueado!' : 'Acesso desbloqueado!'),
          backgroundColor: willBlock ? Colors.redAccent : _green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao alterar acesso: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  void _copy(String text, String label) {
    if (text.trim().isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copiado!'),
        backgroundColor: const Color(0xFF1E222D),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _criarFatura() async {
    final clientId = (_client?['_id'] ?? _client?['id'] ?? widget.clientId).toString();
    final clientPlanName = (_client?['plan'] ?? '').toString().trim().toLowerCase();

    List<Map<String, dynamic>> plans = [];
    double fallbackMonthly = _num(_client?['monthlyFee'] ?? _client?['monthly_fee']);
    double fallbackSetup = 50.0;

    try {
      final cfg = await ref
          .read(convexClientProvider)
          .query('system:getConfigByEcosystem', {'ecosystem': 'guardian_tracker'});
      if (cfg is Map) {
        final dbMonthly = _num(cfg['monthlyPrice']);
        final dbSetup = _num(cfg['setupFee']);
        if (dbMonthly > 0 && fallbackMonthly <= 0) fallbackMonthly = dbMonthly;
        if (dbSetup > 0) fallbackSetup = dbSetup;
        final rawJson = cfg['agendaOsFeatures']?.toString();
        if (rawJson != null && rawJson.trim().isNotEmpty) {
          final decoded = jsonDecode(rawJson);
          if (decoded is Map && decoded['plans'] is List) {
            plans = (decoded['plans'] as List)
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e))
                .where((p) => p['active'] != false)
                .toList();
          }
        }
      }
    } catch (_) {}

    if (!mounted) return;

    Map<String, dynamic>? selectedPlan;
    if (plans.isNotEmpty) {
      selectedPlan = plans.firstWhere(
        (p) => (p['name']?.toString().trim().toLowerCase() ?? '') == clientPlanName,
        orElse: () => plans.firstWhere(
          (p) => p['isDefault'] == true,
          orElse: () => plans.first,
        ),
      );
    }

    double priceFor(Map<String, dynamic>? plan, String type) {
      if (plan != null) {
        final v = type == 'installation'
            ? _num(plan['setupFee'])
            : _num(plan['monthlyPrice']);
        if (v > 0) return v;
      }
      if (type == 'installation') return fallbackSetup;
      return fallbackMonthly > 0 ? fallbackMonthly : 40.0;
    }

    var invoiceType = 'monthly';
    final amountCtrl = TextEditingController(
      text: priceFor(selectedPlan, invoiceType).toStringAsFixed(2),
    );
    final notesCtrl = TextEditingController();
    var alreadyPaid = false;
    var dueDate = DateTime.now().add(const Duration(days: 5));

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: const Color(0xFF14161D),
          title: const Text('Nova Fatura', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (plans.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    initialValue: selectedPlan?['id']?.toString(),
                    dropdownColor: const Color(0xFF1A1D26),
                    style: const TextStyle(color: Colors.white),
                    decoration: const InputDecoration(
                      labelText: 'Plano (de Planos · Sentinela GPS)',
                      labelStyle: TextStyle(color: Colors.white60),
                    ),
                    items: plans
                        .map(
                          (p) => DropdownMenuItem<String>(
                            value: p['id']?.toString(),
                            child: Text(
                              '${p['name']} — R\$ ${_num(p['monthlyPrice']).toStringAsFixed(2)}/mês',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (id) {
                      final match = plans.firstWhere(
                        (p) => p['id']?.toString() == id,
                        orElse: () => plans.first,
                      );
                      setDlg(() {
                        selectedPlan = match;
                        amountCtrl.text =
                            priceFor(selectedPlan, invoiceType).toStringAsFixed(2);
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Valor (R\$)',
                    labelStyle: TextStyle(color: Colors.white60),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: invoiceType,
                  dropdownColor: const Color(0xFF1A1D26),
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Tipo',
                    labelStyle: TextStyle(color: Colors.white60),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'monthly', child: Text('Mensalidade')),
                    DropdownMenuItem(value: 'installation', child: Text('Instalação')),
                    DropdownMenuItem(value: 'extra', child: Text('Cobrança avulsa')),
                  ],
                  onChanged: (v) {
                    setDlg(() {
                      invoiceType = v ?? 'monthly';
                      if (invoiceType != 'extra') {
                        amountCtrl.text =
                            priceFor(selectedPlan, invoiceType).toStringAsFixed(2);
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: dueDate,
                      firstDate: DateTime(2024),
                      lastDate: DateTime(2032),
                    );
                    if (picked != null) setDlg(() => dueDate = picked);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Vencimento',
                      labelStyle: TextStyle(color: Colors.white60),
                    ),
                    child: Text(
                      '${dueDate.day.toString().padLeft(2, '0')}/${dueDate.month.toString().padLeft(2, '0')}/${dueDate.year}',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                    labelText: 'Observação (opcional)',
                    labelStyle: TextStyle(color: Colors.white60),
                  ),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  value: alreadyPaid,
                  onChanged: (v) => setDlg(() => alreadyPaid = v == true),
                  contentPadding: EdgeInsets.zero,
                  activeColor: _green,
                  title: const Text('Já foi paga', style: TextStyle(color: Colors.white70, fontSize: 13)),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _cyan, foregroundColor: Colors.black),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Criar Fatura'),
            ),
          ],
        ),
      ),
    );

    if (created != true) return;
    final val = double.tryParse(amountCtrl.text.trim().replaceAll(',', '.')) ?? 0;
    if (val <= 0) return;

    try {
      final y = dueDate.year.toString().padLeft(4, '0');
      final m = dueDate.month.toString().padLeft(2, '0');
      final d = dueDate.day.toString().padLeft(2, '0');
      await ref.read(convexClientProvider).mutation('gt_billing:createInvoice', {
        'clientId': clientId,
        'amount': val,
        'invoiceType': invoiceType,
        'dueDate': '$y-$m-${d}T12:00:00.000Z',
        'notes': notesCtrl.text.trim(),
        'paid': alreadyPaid,
      });
      await _loadClientDetails();
      widget.onClientUpdated?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao criar fatura: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _marcarFaturaPaga(Map<String, dynamic> inv) async {
    final id = (inv['_id'] ?? inv['id'])?.toString() ?? '';
    if (id.isEmpty) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF14161D),
        title: const Text('Confirmar pagamento', style: TextStyle(color: Colors.white)),
        content: Text(
          'Dar baixa manual na fatura de ${_brl(_num(inv['amount']))}?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.black),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmar baixa'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await ref.read(convexClientProvider).mutation('gt_billing:markAsPaid', {'invoiceId': id});
      await _loadClientDetails();
      widget.onClientUpdated?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao dar baixa: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _marcarFaturaNaoPaga(Map<String, dynamic> inv) async {
    final id = (inv['_id'] ?? inv['id'])?.toString() ?? '';
    if (id.isEmpty) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF14161D),
        title: const Text('Marcar como não paga', style: TextStyle(color: Colors.white)),
        content: Text(
          'Reabrir a fatura de ${_brl(_num(inv['amount']))} como pendente?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _amber, foregroundColor: Colors.black),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Marcar não paga'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await ref.read(convexClientProvider).mutation('gt_billing:markAsUnpaid', {'invoiceId': id});
      await _loadClientDetails();
      widget.onClientUpdated?.call();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fatura marcada como não paga.'), backgroundColor: _amber),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao reabrir fatura: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _excluirFatura(Map<String, dynamic> inv) async {
    final id = (inv['_id'] ?? inv['id'])?.toString() ?? '';
    if (id.isEmpty) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF14161D),
        title: const Text('Excluir fatura', style: TextStyle(color: Colors.white)),
        content: Text(
          'Remover permanentemente a fatura de ${_brl(_num(inv['amount']))}?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await ref.read(convexClientProvider).mutation('gt_billing:deleteInvoice', {'invoiceId': id});
      await _loadClientDetails();
      widget.onClientUpdated?.call();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao excluir fatura: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  double _num(dynamic v) => double.tryParse('${v ?? 0}') ?? 0.0;

  String _brl(double value) => 'R\$ ${value.toStringAsFixed(2).replaceAll('.', ',')}';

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

  String _fmtDate(dynamic raw, {bool asUtcDate = false}) {
    final d = _parseDate(raw);
    if (d == null) return '-';
    final refDate = asUtcDate ? d.toUtc() : d;
    final dd = refDate.day.toString().padLeft(2, '0');
    final mm = refDate.month.toString().padLeft(2, '0');
    return '$dd/$mm/${refDate.year}';
  }

  String _invoiceTypeLabel(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'monthly':
      case 'mensalidade':
        return 'MENSALIDADE';
      case 'installation':
      case 'instalacao':
      case 'instalação':
        return 'INSTALAÇÃO';
      case 'extra':
      case 'avulsa':
        return 'COBRANÇA AVULSA';
      default:
        return raw.toUpperCase();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final name = (_client?['name'] ?? 'Cliente').toString();
    final email = (_client?['email'] ?? 'Sem e-mail').toString();
    final phone = (_client?['phone'] ?? '').toString();
    final document = (_client?['document'] ?? '').toString();
    final status = (_client?['status'] ?? 'active').toString().toLowerCase();
    final isActive = status == 'active' || status == 'ativo';
    final photoUrl = (_client?['photoUrl'] ?? _client?['photo_url'] ?? '').toString().trim();

    final paidInvoices = _invoices.where((i) => '${i['status']}'.toLowerCase() == 'paid').toList();
    final pendingInvoices = _invoices.where((i) => '${i['status']}'.toLowerCase() != 'paid').toList();
    final totalPago = paidInvoices.fold<double>(0, (s, i) => s + _num(i['amount']));
    final totalAberto = pendingInvoices.fold<double>(0, (s, i) => s + _num(i['amount']));
    final now = DateTime.now();
    final atrasadas = pendingInvoices.where((i) {
      final d = _parseDate(i['dueDate'] ?? i['due_date']);
      return d != null && d.isBefore(DateTime(now.year, now.month, now.day));
    }).toList();

    final mensalidade = _num(_client?['monthlyFee'] ?? _client?['monthly_fee']) > 0
        ? _num(_client?['monthlyFee'] ?? _client?['monthly_fee'])
        : (_invoices.isNotEmpty ? _num(_invoices.first['amount']) : 0.0);

    pendingInvoices.sort((a, b) {
      final da = _parseDate(a['dueDate'] ?? a['due_date']) ?? DateTime(2099);
      final db = _parseDate(b['dueDate'] ?? b['due_date']) ?? DateTime(2099);
      return da.compareTo(db);
    });
    final proximoVenc = pendingInvoices.isNotEmpty
        ? _fmtDate(pendingInvoices.first['dueDate'] ?? pendingInvoices.first['due_date'])
        : 'Em dia';

    return AlnScaffold(
      navIndex: AlnBottomNav.plataformas,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF14161D) : Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: isDark ? Colors.white70 : Colors.black87),
          onPressed: () => context.pop(),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: _cyan.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.gps_fixed_rounded, color: _cyan, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    'Sentinela GPS • Cockpit do Cliente',
                    style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : Colors.black54),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 14),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: _green.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, size: 7, color: _green),
                SizedBox(width: 5),
                Text('Ao vivo', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: _green)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: _cyan),
            tooltip: 'Atualizar agora',
            onPressed: _loadClientDetails,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(_cyan)))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildHeroCard(isDark, name, email, phone, document, isActive, status, photoUrl, atrasadas.length),
                      const SizedBox(height: 16),
                      _buildFinanceKpis(isDark, totalPago, paidInvoices.length, mensalidade, totalAberto, atrasadas.length, proximoVenc),
                      const SizedBox(height: 20),
                      _buildInvoicesSection(isDark),
                      const SizedBox(height: 20),
                      _buildVehiclesSection(isDark),
                      const SizedBox(height: 20),
                      _buildFullInfoSection(isDark, document, email, phone),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildHeroCard(
    bool isDark,
    String name,
    String email,
    String phone,
    String document,
    bool isActive,
    String status,
    String photoUrl,
    int overdueCount,
  ) {
    final plan = (_client?['plan'] ?? (_invoices.firstOrNull?['planName']) ?? 'Plano Sentinela').toString();
    final resolvedPhoto = normalizeUrl(photoUrl);
    final showPhoto = resolvedPhoto.isNotEmpty && !_avatarFailed;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF141824), const Color(0xFF11131A)]
              : [Colors.white, const Color(0xFFF2F7FA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cyan.withValues(alpha: 0.28)),
      ),
      child: Wrap(
        spacing: 18,
        runSpacing: 14,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 34,
                backgroundColor: _cyan.withValues(alpha: 0.15),
                backgroundImage: showPhoto ? NetworkImage(resolvedPhoto) : null,
                onBackgroundImageError: showPhoto
                    ? (_, _) {
                        if (mounted) setState(() => _avatarFailed = true);
                      }
                    : null,
                child: showPhoto
                    ? null
                    : Text(
                        name.isNotEmpty ? name[0].toUpperCase() : 'C',
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: _cyan),
                      ),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        name,
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black87),
                      ),
                      const SizedBox(width: 10),
                      _badge(
                        isActive ? 'ATIVO' : status.toUpperCase(),
                        isActive ? _green : Colors.redAccent,
                      ),
                      if (overdueCount > 0) ...[
                        const SizedBox(width: 8),
                        _badge('APP BLOQUEADO (ATRASO)', Colors.redAccent),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$email  •  $plan',
                    style: TextStyle(fontSize: 12.5, color: isDark ? Colors.white60 : Colors.black54),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (_client?['createdAt'] != null || _client?['created_at'] != null)
                        _miniTag(Icons.calendar_today_rounded, 'Cliente desde ${_fmtDate(_client?['createdAt'] ?? _client?['created_at'])}', isDark),
                      _miniTag(Icons.directions_car_rounded, '${_vehicles.length} veículo(s)', isDark),
                      _miniTag(Icons.receipt_long_rounded, '${_invoices.length} fatura(s)', isDark),
                    ],
                  ),
                ],
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (phone.isNotEmpty)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                  onPressed: () => _openWhatsApp(phone, name),
                  icon: const Icon(Icons.chat_rounded, size: 16),
                  label: const Text('WhatsApp', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _cyan,
                  side: BorderSide(color: _cyan.withValues(alpha: 0.4)),
                ),
                onPressed: () => _copy(email, 'E-mail'),
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: const Text('Copiar E-mail', style: TextStyle(fontSize: 12)),
              ),
              if (document.isNotEmpty)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white70,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
                  ),
                  onPressed: () => _copy(document, 'CPF/CNPJ'),
                  icon: const Icon(Icons.badge_outlined, size: 15),
                  label: const Text('CPF/CNPJ', style: TextStyle(fontSize: 12)),
                ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: isActive ? Colors.redAccent.withValues(alpha: 0.18) : _green.withValues(alpha: 0.18),
                  foregroundColor: isActive ? Colors.redAccent : _green,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
                onPressed: () => _toggleBloqueioUsuario(isActive, name),
                icon: Icon(isActive ? Icons.block_rounded : Icons.lock_open_rounded, size: 16),
                label: Text(
                  isActive ? 'Bloquear Acesso' : 'Desbloquear Acesso',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFinanceKpis(
    bool isDark,
    double totalPago,
    int qtdPagas,
    double mensalidade,
    double totalAberto,
    int qtdAtrasadas,
    String proximoVenc,
  ) {
    return LayoutBuilder(
      builder: (context, c) {
        final cards = [
          _kpi('Total Pago (LTV)', _brl(totalPago), '$qtdPagas fatura(s) quitada(s)', _green, Icons.payments_rounded, isDark),
          _kpi('Mensalidade', _brl(mensalidade), 'Valor recorrente do plano', _cyan, Icons.autorenew_rounded, isDark),
          _kpi(
            qtdAtrasadas > 0 ? 'Em Atraso ($qtdAtrasadas)' : 'Em Aberto',
            _brl(totalAberto),
            qtdAtrasadas > 0 ? 'Requer cobrança' : 'Faturas pendentes',
            qtdAtrasadas > 0 ? Colors.redAccent : _amber,
            Icons.warning_amber_rounded,
            isDark,
          ),
          _kpi('Próximo Vencimento', proximoVenc, totalAberto > 0 ? 'Aguardando pagamento' : 'Tudo em dia', _purple, Icons.event_available_rounded, isDark),
        ];
        if (c.maxWidth >= 720) {
          return Row(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: cards[i]),
              ],
            ],
          );
        }
        final half = (c.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [for (final k in cards) SizedBox(width: half, child: k)],
        );
      },
    );
  }

  Widget _kpi(String title, String value, String sub, Color color, IconData icon, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14161D) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(title, style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white60 : Colors.black54), overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(value, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 2),
          Text(sub, style: TextStyle(fontSize: 10.5, color: isDark ? Colors.white38 : Colors.black45), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _buildInvoicesSection(bool isDark) {
    return _sectionCard(
      isDark: isDark,
      icon: Icons.receipt_long_rounded,
      color: _green,
      title: 'Financeiro & Histórico de Faturas (${_invoices.length})',
      trailing: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: _cyan,
          foregroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
        onPressed: _criarFatura,
        icon: const Icon(Icons.add_rounded, size: 16),
        label: const Text('Nova Fatura', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
      ),
      child: _invoices.isEmpty
          ? Text('Nenhuma fatura registrada para este cliente.', style: TextStyle(color: isDark ? Colors.white54 : Colors.black54))
          : Column(
              children: _invoices.map((inv) {
                final st = '${inv['status'] ?? 'pending'}'.toLowerCase();
                final isPaid = st == 'paid';
                final dueRaw = inv['dueDate'] ?? inv['due_date'];
                final dueDate = _parseDate(dueRaw);
                final now = DateTime.now();
                final isOverdue = !isPaid && dueDate != null && dueDate.isBefore(DateTime(now.year, now.month, now.day));
                final color = isPaid ? _green : (isOverdue ? Colors.redAccent : _amber);
                final label = isPaid ? 'PAGO' : (isOverdue ? 'ATRASADA' : 'PENDENTE');
                final tipo = '${inv['invoiceType'] ?? inv['invoice_type'] ?? 'Mensalidade'}';
                final paidAt = inv['paidAt'] ?? inv['paid_at'];
                final qrCode = (inv['qrCode'] ?? inv['qr_code'] ?? '').toString();

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0E1016) : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withValues(alpha: 0.25)),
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
                          Icon(isPaid ? Icons.check_circle_rounded : Icons.schedule_rounded, color: color, size: 20),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_invoiceTypeLabel(tipo)} • ${_brl(_num(inv['amount']))}',
                                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black87),
                              ),
                              Text(
                                isPaid && paidAt != null
                                    ? 'Venc.: ${_fmtDate(dueRaw, asUtcDate: true)}  •  Pago em ${_fmtDate(paidAt)}'
                                    : 'Vencimento: ${_fmtDate(dueRaw, asUtcDate: true)}',
                                style: TextStyle(fontSize: 11.5, color: isDark ? Colors.white54 : Colors.black54),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _badge(label, color),
                          if (!isPaid && qrCode.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Copiar Pix Copia e Cola',
                              icon: const Icon(Icons.qr_code_2_rounded, color: _cyan, size: 18),
                              onPressed: () => _copy(qrCode, 'Código Pix'),
                            ),
                          ],
                          if (!isPaid) ...[
                            const SizedBox(width: 8),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: _green.withValues(alpha: 0.18),
                                foregroundColor: _green,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                minimumSize: Size.zero,
                              ),
                              onPressed: () => _marcarFaturaPaga(inv),
                              child: const Text('Pagar / Baixa', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800)),
                            ),
                          ] else ...[
                            const SizedBox(width: 8),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _amber,
                                side: BorderSide(color: _amber.withValues(alpha: 0.45)),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                minimumSize: Size.zero,
                              ),
                              onPressed: () => _marcarFaturaNaoPaga(inv),
                              child: const Text('Não paga', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                            ),
                          ],
                          const SizedBox(width: 6),
                          IconButton(
                            tooltip: 'Excluir fatura',
                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 18),
                            onPressed: () => _excluirFatura(inv),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _buildVehicleThumb(Map<String, dynamic> v, bool ignition) {
    final raw = (v['imageUrl'] ?? v['image_url'] ?? v['photoUrl'] ?? v['photo_url'] ?? '').toString().trim();
    Widget iconFallback() => Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: (ignition ? _green : Colors.white24).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(Icons.two_wheeler_rounded, color: ignition ? _green : Colors.white54, size: 24),
    );
    Widget defaultAsset() => ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.asset(
        'assets/MOTOS/broz2016.png',
        width: 52,
        height: 52,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => iconFallback(),
      ),
    );

    if (raw.isNotEmpty) {
      if (raw.startsWith('assets/')) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(raw, width: 52, height: 52, fit: BoxFit.cover, errorBuilder: (_, _, _) => defaultAsset()),
        );
      }
      final url = normalizeUrl(raw);
      if (url.isNotEmpty) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(url, width: 52, height: 52, fit: BoxFit.cover, errorBuilder: (_, _, _) => defaultAsset()),
        );
      }
    }
    return defaultAsset();
  }

  Widget _buildVehiclesSection(bool isDark) {
    return _sectionCard(
      isDark: isDark,
      icon: Icons.directions_car_rounded,
      color: _cyan,
      title: 'Frota & Rastreadores (${_vehicles.length})',
      child: _vehicles.isEmpty
          ? Text('Nenhum veículo vinculado a este cliente.', style: TextStyle(color: isDark ? Colors.white54 : Colors.black54))
          : Column(
              children: _vehicles.map((v) {
                final vId = (v['_id'] ?? v['id'])?.toString();
                final plate = (v['plate'] ?? 'Sem placa').toString();
                final model = '${v['brand'] ?? ''} ${v['model'] ?? ''} ${v['year'] ?? ''}'.trim();
                final ignition = v['ignition'] == true;
                final tracker = _trackers.where((t) {
                  final tvId = (t['vehicleId'] ?? t['vehicle_id'])?.toString();
                  final tImei = (t['imei'] ?? '').toString();
                  final vImei = (v['imei'] ?? '').toString();
                  return (vId != null && tvId == vId) || (vImei.isNotEmpty && tImei == vImei);
                }).firstOrNull;
                final imei = (tracker?['imei'] ?? v['imei'] ?? '-').toString();
                final sim = (tracker?['simNumber'] ?? tracker?['sim_number'] ?? tracker?['iccid'] ?? '').toString();
                final tModel = (tracker?['model'] ?? tracker?['protocol'] ?? '').toString();

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0E1016) : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black12),
                  ),
                  child: Row(
                    children: [
                      _buildVehicleThumb(v, ignition),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              plate,
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                            ),
                            if (model.isNotEmpty)
                              Text(model, style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : Colors.black54)),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 10,
                              runSpacing: 4,
                              children: [
                                Text('IMEI: $imei', style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : Colors.black54)),
                                if (tModel.isNotEmpty)
                                  Text('Modelo: $tModel', style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : Colors.black54)),
                                if (sim.isNotEmpty)
                                  Text('Chip: $sim', style: TextStyle(fontSize: 11, color: isDark ? Colors.white54 : Colors.black54)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      _badge(ignition ? 'IGNIÇÃO ON' : 'DESLIGADO', ignition ? _green : Colors.white54),
                    ],
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _buildFullInfoSection(bool isDark, String document, String email, String phone) {
    final address = (_client?['address'] ?? '').toString();
    final city = (_client?['city'] ?? '').toString();
    final state = (_client?['state'] ?? '').toString();
    final notes = (_client?['notes'] ?? '').toString();
    final fullAddr = [address, city, state].where((s) => s.trim().isNotEmpty).join(' • ');

    return _sectionCard(
      isDark: isDark,
      icon: Icons.badge_outlined,
      color: _purple,
      title: 'Dados Cadastrais Completos & Observações',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _infoRow('ID do Cliente', (_client?['_id'] ?? _client?['id'] ?? widget.clientId).toString(), isDark, copyable: true),
          _infoRow('CPF / CNPJ', document.isNotEmpty ? document : 'Não informado', isDark, copyable: document.isNotEmpty),
          _infoRow('E-mail Principal', email, isDark, copyable: true),
          _infoRow('Telefone / WhatsApp', phone.isNotEmpty ? phone : 'Não informado', isDark, copyable: phone.isNotEmpty),
          if (fullAddr.isNotEmpty) _infoRow('Endereço', fullAddr, isDark, copyable: true),
          _infoRow('Cadastro', _fmtDate(_client?['createdAt'] ?? _client?['created_at']), isDark),
          _infoRow('Última Atualização', _fmtDate(_client?['updatedAt'] ?? _client?['updated_at']), isDark),
          if (notes.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Observações:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? Colors.white60 : Colors.black54)),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0E1016) : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(notes, style: TextStyle(fontSize: 13, color: isDark ? Colors.white70 : Colors.black87)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionCard({
    required bool isDark,
    required IconData icon,
    required Color color,
    required String title,
    Widget? trailing,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF14161D) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 19),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87)),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(text, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color)),
    );
  }

  Widget _miniTag(IconData icon, String text, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: isDark ? Colors.white54 : Colors.black54),
          const SizedBox(width: 5),
          Text(text, style: TextStyle(fontSize: 11, color: isDark ? Colors.white70 : Colors.black87)),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value, bool isDark, {bool copyable = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 13, color: isDark ? Colors.white54 : Colors.black54)),
          const SizedBox(width: 12),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    value,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: isDark ? Colors.white : Colors.black87),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (copyable) ...[
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => _copy(value, label),
                    child: Icon(Icons.copy_rounded, size: 14, color: isDark ? Colors.white38 : Colors.black38),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
