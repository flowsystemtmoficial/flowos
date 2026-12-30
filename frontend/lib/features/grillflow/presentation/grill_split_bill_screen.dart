import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/providers/settings_provider.dart';
import '../core/grill_access.dart';
import '../core/grill_split_math.dart';
import '../core/offline/grill_sync_engine.dart';
import '../data/models/mesa_model.dart';
import 'grill_theme.dart';
import 'providers/grill_pdv_config_provider.dart';
import 'providers/grill_pdv_provider.dart';
import 'widgets/grill_caixa_closed_banner.dart';
import 'widgets/grill_comanda_panel.dart';
import 'widgets/grill_page_scaffold.dart';

final _currency = NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$');

/// Pagamentos já recebidos da mesa, direto do servidor (o PDV também grava aqui).
Future<List<Map<String, dynamic>>> grillListTablePayments(WidgetRef ref, int tableNumber) async {
  final result = await ref
      .read(convexClientProvider)
      .query('grill:listTablePayments', {'tableNumber': tableNumber});
  return [for (final p in result as List? ?? const []) Map<String, dynamic>.from(p as Map)];
}

enum _SplitMode { pessoas, valor, itens }

/// Linha da mesa com o que ainda falta pagar.
class _Line {
  const _Line(this.id, this.item, this.remaining);

  /// lineId, ou a mesma chave posicional que o PDV usa em itens antigos.
  final String id;
  final ItemComanda item;
  final double remaining;
}

/// "Dividir a conta": pagamentos parciais por pessoas, valor ou itens. Só caixa, só com internet.
class GrillSplitBillScreen extends ConsumerStatefulWidget {
  const GrillSplitBillScreen({super.key, required this.mesaNumero});

  final int mesaNumero;

  @override
  ConsumerState<GrillSplitBillScreen> createState() => _GrillSplitBillScreenState();
}

class _GrillSplitBillScreenState extends ConsumerState<GrillSplitBillScreen> {
  final _discountCtrl = TextEditingController();
  final _valueCtrl = TextEditingController();

  /// Valor por item colocado na parcela atual.
  final _picked = <String, double>{};

  List<Map<String, dynamic>> _payments = const [];
  _SplitMode _mode = _SplitMode.pessoas;
  int _people = 2;
  int _methodIndex = 0;
  bool _chargeService = true;
  bool _serviceOnItems = true;
  bool _busy = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _run(_load);
  }

  @override
  void dispose() {
    _discountCtrl.dispose();
    _valueCtrl.dispose();
    super.dispose();
  }

  /// O saldo é calculado no servidor: nada pode estar esperando envio neste aparelho.
  Future<void> _ensureSynced() async {
    final engine = await ref.read(grillSyncEngineProvider.future);
    await engine?.syncNow();
    final orgSlug = await ref.read(grillOrgSlugProvider.future);
    if (orgSlug == null) throw Exception('Organização não configurada');
    final db = await ref.read(grillLocalDatabaseProvider.future);
    if (await db.countPendingOutbox(orgSlug) > 0) {
      throw Exception('Há lançamentos esperando envio. Conecte à internet e tente de novo.');
    }
  }

  Future<void> _load() async {
    await _ensureSynced();
    _payments = await grillListTablePayments(ref, widget.mesaNumero);
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _busy = false);
  }

  double _paidOf(String lineId) {
    var total = 0.0;
    for (final payment in _payments) {
      for (final a in payment['allocations'] as List? ?? const []) {
        if ((a as Map)['lineId'] == lineId) total += (a['amount'] as num?)?.toDouble() ?? 0;
      }
    }
    return total;
  }

  List<_Line> _lines(MesaModel mesa) {
    final lines = <_Line>[];
    for (var i = 0; i < mesa.itens.length; i++) {
      final item = mesa.itens[i];
      final id = (item.lineId?.isNotEmpty ?? false) ? item.lineId! : 'n$i:${item.descricao}';
      final remaining = grillRound(item.subtotal - _paidOf(id));
      if (remaining > grillSplitEps) lines.add(_Line(id, item, remaining));
    }
    return lines;
  }

  void _pick(_Line line, double amount) {
    final next = grillRound((_picked[line.id] ?? 0) + amount);
    setState(() {
      if (next <= grillSplitEps) {
        _picked.remove(line.id);
      } else {
        _picked[line.id] = next > line.remaining ? line.remaining : next;
      }
    });
  }

  Future<void> _pickShare(_Line line) async {
    final parts = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Dividir ${line.item.descricao} por'),
        children: [
          for (var n = 2; n <= 8; n++)
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, n), child: Text('$n pessoas')),
        ],
      ),
    );
    if (parts == null || !mounted) return;
    _pick(line, grillSplitParts(line.item.subtotal, parts).first);
  }

  Future<void> _addPayment({
    required double amount,
    required List<GrillAllocation> allocations,
    required PaymentMethodModel method,
    required double service,
    required double discount,
  }) async {
    await _run(() async {
      await _ensureSynced();
      await ref.read(convexClientProvider).mutation('grill:addTablePayment', {
        'tableNumber': widget.mesaNumero,
        if (method.id.isNotEmpty) 'paymentMethodId': method.id,
        'paymentMethodName': method.name,
        'paymentType': method.type,
        'isOnCredit': method.type == 'credit_account',
        'amount': amount,
        'allocations': [for (final a in allocations) a.toMap()],
        'serviceFee': service,
        'discount': discount,
      });
      _picked.clear();
      _valueCtrl.clear();
      // Um pagamento a menos para dividir na próxima parcela.
      if (_mode == _SplitMode.pessoas && _people > 1) _people--;
      await _load();
    });
  }

  Future<void> _removePayment(String id) async {
    await _run(() async {
      await ref.read(convexClientProvider).mutation('grill:removeTablePayment', {
        'tableNumber': widget.mesaNumero,
        'paymentId': id,
      });
      await _load();
    });
  }

  Future<void> _closeTable(MesaModel mesa, double service, double discount) async {
    // O servidor não fecha mesa sem garçom.
    String? waiter;
    if ((mesa.garcom ?? '').trim().isEmpty) {
      waiter = await showDialog<String>(
        context: context,
        builder: (_) => const GrillSelectWaiterDialog(title: 'Garçom obrigatório para finalizar'),
      );
      if (waiter == null || waiter.trim().isEmpty || !mounted) return;
    }

    var closed = false;
    await _run(() async {
      await _ensureSynced();
      if (waiter != null) {
        await ref.read(convexClientProvider).mutation('grill:setTableWaiter', {
          'tableNumber': widget.mesaNumero,
          'waiterName': waiter.trim(),
        });
      }
      await ref.read(convexClientProvider).mutation('grill:closeTable', {
        'tableNumber': widget.mesaNumero,
        'serviceFee': service,
        'discount': discount,
      });
      closed = true;
      final engine = await ref.read(grillSyncEngineProvider.future);
      await engine?.syncNow();
    });
    if (!closed || !mounted) return;
    ref.invalidate(grillPdvProvider);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mesa fechada')));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final garcom = ref.watch(grillGarcomModeProvider);
    final caixaAberto = ref.watch(grillCaixaIsOpenProvider);
    final encontradas = ref
        .watch(grillPdvProvider)
        .valueOrNull
        ?.mesas
        .where((m) => m.numero == widget.mesaNumero);
    final mesa = encontradas == null || encontradas.isEmpty ? null : encontradas.first;

    return GrillPageScaffold(
      appBar: AppBar(
        title: Text('Dividir conta · Mesa ${widget.mesaNumero.toString().padLeft(2, '0')}'),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            onPressed: _busy ? null : () => _run(_load),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: garcom
          ? const Center(child: Text('Só o caixa pode receber pagamentos.'))
          : mesa == null
              ? const Center(child: CircularProgressIndicator())
              : _buildBody(context, mesa, caixaAberto),
    );
  }

  Widget _buildBody(BuildContext context, MesaModel mesa, bool caixaAberto) {
    final primary = grillPrimary(context);
    final config = ref.watch(grillPdvConfigProvider).valueOrNull;
    final feeEnabled = ref.watch(settingsProvider).valueOrNull?.enableServiceFee ?? true;
    final feePct = config?.serviceFeePercent ?? 10.0;
    final methods = config?.paymentMethods ?? const <PaymentMethodModel>[];

    final subtotal = grillRound(mesa.valorAtual);
    final service = feeEnabled && _chargeService ? grillRound(subtotal * feePct / 100) : 0.0;
    final discount = grillParseMoney(_discountCtrl.text, basis: subtotal) ?? 0;
    final total = grillSplitTotal(subtotal, service, discount);
    final paid = grillRound(
      _payments.fold<double>(0, (s, p) => s + ((p['amount'] as num?)?.toDouble() ?? 0)),
    );
    final balance = grillSplitBalance(total, paid);
    final lines = _lines(mesa);

    // Parcela atual, conforme o modo escolhido.
    var amount = 0.0;
    var allocations = const <GrillAllocation>[];
    switch (_mode) {
      case _SplitMode.pessoas:
        amount = grillSplitParts(balance, _people).first;
      case _SplitMode.valor:
        amount = grillParseMoney(_valueCtrl.text, basis: balance) ?? 0;
      case _SplitMode.itens:
        final entries = [
          for (final l in lines)
            if (_picked[l.id] != null)
              GrillAllocation(
                lineId: l.id,
                name: l.item.descricao,
                amount: _picked[l.id]! > l.remaining ? l.remaining : _picked[l.id]!,
              ),
        ];
        final sum = grillRound(entries.fold<double>(0, (s, e) => s + e.amount));
        final extra = _serviceOnItems && subtotal > 0 ? grillRound(sum * service / subtotal) : 0.0;
        amount = grillRound(sum + extra);
        if (amount > balance) amount = balance;
        allocations = grillScaleAllocations(entries, amount < sum ? amount : sum);
    }

    final overBalance = amount > balance + grillSplitEps;
    final canPay = !_busy && caixaAberto && methods.isNotEmpty && amount > grillSplitEps && !overBalance;
    final canClose = !_busy && caixaAberto && _payments.isNotEmpty && balance <= grillSplitEps;
    final methodIndex = _methodIndex < methods.length ? _methodIndex : 0;

    Widget row(String label, double value, {bool strong = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: TextStyle(fontWeight: strong ? FontWeight.w800 : FontWeight.w400)),
              Text(
                _currency.format(value),
                style: TextStyle(
                  fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
                  fontSize: strong ? 20 : 14,
                  color: strong ? primary : null,
                ),
              ),
            ],
          ),
        );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
              ),
            if (!caixaAberto) const GrillCaixaClosedBanner(compact: true),
            row('Itens', subtotal),
            if (feeEnabled)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: _chargeService,
                onChanged: (v) => setState(() => _chargeService = v),
                title: Text('Serviço (${feePct.toStringAsFixed(0)}%): ${_currency.format(service)}'),
              ),
            TextField(
              controller: _discountCtrl,
              onChanged: (_) => setState(() {}),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Desconto (R\$ ou %)'),
            ),
            const SizedBox(height: 8),
            row('Total', total),
            row('Pago', paid),
            row('Falta', balance, strong: true),
            if (_payments.isNotEmpty) ...[
              const Divider(height: 24),
              for (final p in _payments)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.check_circle_outline, size: 18),
                  title: Text('${p['paymentMethodName'] ?? p['paymentType'] ?? 'Pagamento'}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_currency.format((p['amount'] as num?)?.toDouble() ?? 0)),
                      IconButton(
                        tooltip: 'Remover pagamento',
                        onPressed: _busy || !caixaAberto ? null : () => _removePayment('${p['id']}'),
                        icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                      ),
                    ],
                  ),
                ),
            ],
            if (balance > grillSplitEps) ...[
              const Divider(height: 24),
              SegmentedButton<_SplitMode>(
                segments: const [
                  ButtonSegment(value: _SplitMode.pessoas, label: Text('Pessoas')),
                  ButtonSegment(value: _SplitMode.valor, label: Text('Valor')),
                  ButtonSegment(value: _SplitMode.itens, label: Text('Itens')),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => setState(() => _mode = s.first),
              ),
              const SizedBox(height: 12),
              if (_mode == _SplitMode.pessoas)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: _people > 1 ? () => setState(() => _people--) : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text('Falta dividir por $_people'),
                    IconButton(
                      onPressed: _people < 99 ? () => setState(() => _people++) : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
              if (_mode == _SplitMode.valor)
                TextField(
                  controller: _valueCtrl,
                  onChanged: (_) => setState(() {}),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Valor a receber (R\$ ou %)',
                    errorText: overBalance ? 'Maior que o que falta' : null,
                  ),
                ),
              if (_mode == _SplitMode.itens) ...[
                if (service > 0)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    value: _serviceOnItems,
                    onChanged: (v) => setState(() => _serviceOnItems = v),
                    title: const Text('Somar o serviço dos itens escolhidos'),
                  ),
                for (final l in lines)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${l.item.quantidade}x ${l.item.descricao}'),
                    subtitle: Text(
                      'Falta ${_currency.format(l.remaining)}'
                      '${_picked[l.id] != null ? ' · nesta parcela ${_currency.format(_picked[l.id])}' : ''}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Tirar da parcela',
                          onPressed: _picked[l.id] == null ? null : () => _pick(l, -l.remaining),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                        IconButton(
                          tooltip: 'Dividir este item',
                          onPressed: () => _pickShare(l),
                          icon: const Icon(Icons.call_split, size: 18),
                        ),
                        IconButton(
                          tooltip: 'Somar 1 unidade',
                          onPressed: () => _pick(l, l.item.valorUnitario),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < methods.length; i++)
                    ChoiceChip(
                      label: Text(methods[i].name),
                      selected: i == methodIndex,
                      onSelected: (_) => setState(() => _methodIndex = i),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: primary, foregroundColor: Colors.white),
                  onPressed: canPay
                      ? () => _addPayment(
                            amount: amount,
                            allocations: allocations,
                            method: methods[methodIndex],
                            service: service,
                            discount: discount,
                          )
                      : null,
                  child: Text('Receber ${_currency.format(amount)}'),
                ),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: OutlinedButton(
                onPressed: canClose ? () => _closeTable(mesa, service, discount) : null,
                child: const Text('Fechar mesa'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
