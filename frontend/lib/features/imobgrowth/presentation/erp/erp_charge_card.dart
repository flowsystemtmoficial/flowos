import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_gateway_card.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_clients_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Parcela com baixa, estorno, edição dos itens e WhatsApp do inquilino.
class ErpChargeCard extends ConsumerWidget {
  final ErpCharge charge;

  /// Na lista do mês mostra o imóvel e o inquilino; dentro do contrato, não precisa.
  final bool showContract;
  const ErpChargeCard({super.key, required this.charge, this.showContract = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = charge;
    final connected = erpGatewayConnected(ref);
    final color = c.status == 'paid'
        ? context.imob.successText
        : c.isOverdue
            ? context.imob.danger
            : context.imob.textSec;
    return ErpCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(
              showContract ? '${c.renterName} · ${c.propertyTitle}' : 'Competência ${erpMonth(c.competence)}',
              style: imobText(14, weight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 8),
          ErpBadge(c.statusLabel, color),
        ]),
        const SizedBox(height: 4),
        Text(
          [
            erpMoney(c.total),
            'vence ${erpDate(c.dueDate)}',
            if (showContract) 'competência ${erpMonth(c.competence)}',
            if (c.status == 'paid') 'recebida em ${erpDate(c.paidOn)} (${erpPayMethods[c.paidMethod] ?? c.paidMethod})',
          ].join(' · '),
          style: imobText(13, weight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text([for (final i in c.items) '${i.label} ${i.kind == 'discount' ? '-' : ''}${erpMoney(i.amount)}'].join(' · '),
            style: imobText(12, color: context.imob.textSec)),
        if (c.status != 'canceled') ...[
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            if (c.isOpen) ...[
              FilledButton(onPressed: () => _pay(context, ref), child: const Text('Dar baixa')),
              OutlinedButton(onPressed: () => _editItems(context, ref), child: const Text('Editar itens')),
              if (c.gatewayUrl.isNotEmpty) ...[
                OutlinedButton(
                  onPressed: () => launchUrl(Uri.parse(c.gatewayUrl), mode: LaunchMode.externalApplication),
                  child: const Text('Abrir boleto/Pix'),
                ),
                TextButton(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: c.gatewayUrl));
                    if (context.mounted) imobSnack(context, 'Link copiado.');
                  },
                  child: const Text('Copiar link'),
                ),
              ] else if (connected)
                OutlinedButton(
                  onPressed: () => erpRun(context, ref, 'imob:erpCreateGatewayCharge', {'id': c.id}),
                  child: const Text('Gerar boleto/Pix'),
                ),
              if (c.renterPhone.isNotEmpty)
                OutlinedButton(
                  onPressed: () => imobOpenWhatsApp(
                    c.renterPhone,
                    'Olá, ${c.renterName}! O aluguel de ${erpMonth(c.competence)} (${erpMoney(c.total)}) '
                    '${c.isOverdue ? 'venceu' : 'vence'} em ${erpDate(c.dueDate)}.'
                    '${c.gatewayUrl.isEmpty ? '' : ' Pague por aqui: ${c.gatewayUrl}'}',
                  ),
                  child: const Text('WhatsApp'),
                ),
              if (c.guaranteedPayout)
                TextButton(
                  onPressed: () async {
                    if (await erpConfirm(context, 'Gerar repasse antecipado', 'O repasse é gerado antes de o inquilino pagar.') &&
                        context.mounted) {
                      await erpRun(context, ref, 'imob:erpAdvancePayout', {'id': c.id});
                    }
                  },
                  child: const Text('Adiantar repasse'),
                ),
            ] else
              TextButton(
                onPressed: () async {
                  if (await erpConfirm(context, 'Estornar baixa', 'A parcela volta a ficar em aberto.') && context.mounted) {
                    await erpRun(context, ref, 'imob:erpReopenCharge', {'id': c.id});
                  }
                },
                child: const Text('Estornar'),
              ),
            if (showContract)
              TextButton(
                onPressed: () => context.go('/imobgrowth/gestao/contratos/${c.contractId}'),
                child: const Text('Ver contrato'),
              ),
          ]),
        ],
      ]),
    );
  }

  Future<void> _pay(BuildContext context, WidgetRef ref) async {
    final args = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _PayDialog(charge: charge));
    if (args == null || !context.mounted) return;
    await erpRun(context, ref, 'imob:erpPayCharge', {'id': charge.id, ...args});
  }

  Future<void> _editItems(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<({String dueDate, List<ErpItem> items})>(
      context: context,
      builder: (_) => _ItemsDialog(charge: charge),
    );
    if (result == null || !context.mounted) return;
    await erpRun(context, ref, 'imob:erpSaveChargeItems', {
      'id': charge.id,
      'dueDate': result.dueDate,
      'items': [for (final i in result.items) i.toJson()],
    });
  }
}

class _ItemRow {
  String kind, destination;
  final TextEditingController description, amount;
  _ItemRow(this.kind, this.destination, String text, double value)
      : description = TextEditingController(text: text),
        amount = TextEditingController(text: value == 0 ? '' : value.toStringAsFixed(2).replaceAll('.', ','));

  void dispose() {
    description.dispose();
    amount.dispose();
  }
}

class _ItemsDialog extends StatefulWidget {
  final ErpCharge charge;
  const _ItemsDialog({required this.charge});

  @override
  State<_ItemsDialog> createState() => _ItemsDialogState();
}

class _ItemsDialogState extends State<_ItemsDialog> {
  late String _dueDate = widget.charge.dueDate;
  late final List<_ItemRow> _rows = [
    for (final i in widget.charge.items) _ItemRow(i.kind, i.destination, i.description, i.amount),
  ];
  final List<_ItemRow> _removed = [];

  @override
  void dispose() {
    for (final r in [..._rows, ..._removed]) {
      r.dispose();
    }
    super.dispose();
  }

  void _save() {
    final items = <ErpItem>[];
    for (final r in _rows) {
      final amount = erpParse(r.amount.text);
      if (amount == null || amount <= 0) return imobSnack(context, 'Informe o valor de cada item.', error: true);
      items.add(ErpItem(kind: r.kind, destination: r.destination, description: r.description.text.trim(), amount: amount));
    }
    Navigator.pop(context, (dueDate: _dueDate, items: items));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Parcela ${erpMonth(widget.charge.competence)}'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ErpDateField(label: 'Vencimento', value: _dueDate, onChanged: (v) => setState(() => _dueDate = v)),
              for (final r in _rows)
                Padding(
                  key: ObjectKey(r),
                  padding: const EdgeInsets.only(top: 14),
                  child: Column(children: [
                    Row(children: [
                      Expanded(
                        child: ErpSelect(label: 'Tipo', value: r.kind, options: erpItemKinds, onChanged: (v) => setState(() => r.kind = v ?? r.kind)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ErpSelect(
                          label: 'Fica com',
                          value: r.destination,
                          options: const {'owner': 'Proprietário', 'agency': 'Imobiliária'},
                          onChanged: (v) => setState(() => r.destination = v ?? r.destination),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Remover',
                        onPressed: () => setState(() {
                          _rows.remove(r);
                          _removed.add(r);
                        }),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(flex: 3, child: TextField(controller: r.description, decoration: imobInput(context, 'Descrição'))),
                      const SizedBox(width: 8),
                      Expanded(flex: 2, child: TextField(controller: r.amount, decoration: imobInput(context, 'Valor', prefix: 'R\$ '))),
                    ]),
                  ]),
                ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => setState(() => _rows.add(_ItemRow('extra', 'owner', '', 0))),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Adicionar item'),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: _save, child: const Text('Salvar')),
        ],
      );
}

class _PayDialog extends ConsumerStatefulWidget {
  final ErpCharge charge;
  const _PayDialog({required this.charge});

  @override
  ConsumerState<_PayDialog> createState() => _PayDialogState();
}

class _PayDialogState extends ConsumerState<_PayDialog> {
  String _paidOn = erpIso(DateTime.now());
  String _method = 'pix';
  final _fine = TextEditingController();
  final _interest = TextEditingController();
  final _discount = TextEditingController();
  final _irrf = TextEditingController();
  int _days = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _quote();
  }

  @override
  void dispose() {
    for (final c in [_fine, _interest, _discount, _irrf]) {
      c.dispose();
    }
    super.dispose();
  }

  String _decimal(dynamic v) => erpNum(v) <= 0 ? '' : erpNum(v).toStringAsFixed(2).replaceAll('.', ',');

  /// Sugestão de multa, juros ou desconto para a data escolhida; o gestor pode mudar.
  Future<void> _quote() async {
    final date = _paidOn;
    setState(() => _loading = true);
    try {
      final q = await ref.read(imobErpRepositoryProvider).query('imob:erpChargeQuote', {'id': widget.charge.id, 'paidOn': date}) as Map;
      if (!mounted || date != _paidOn) return;
      _fine.text = _decimal(q['fine']);
      _interest.text = _decimal(q['interest']);
      _discount.text = _decimal(q['discount']);
      _days = erpNum(q['days']).toInt();
    } catch (e) {
      if (mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    }
    if (mounted) setState(() => _loading = false);
  }

  double? get _total {
    final fine = erpParse(_fine.text), interest = erpParse(_interest.text), discount = erpParse(_discount.text), irrf = erpParse(_irrf.text);
    if (fine == null || interest == null || discount == null || irrf == null) return null;
    return widget.charge.total + fine + interest - discount - irrf;
  }

  Widget _field(TextEditingController c, String label) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: imobInput(context, label, prefix: 'R\$ '),
          onChanged: (_) => setState(() {}),
        ),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Dar baixa'),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              ErpDateField(
                label: 'Data do pagamento',
                value: _paidOn,
                onChanged: (v) {
                  _paidOn = v;
                  _quote();
                },
              ),
              const SizedBox(height: 10),
              ErpSelect(label: 'Forma', value: _method, options: erpPayMethods, onChanged: (v) => setState(() => _method = v ?? _method)),
              if (_days > 0) Padding(padding: const EdgeInsets.only(top: 8), child: Text('$_days dia(s) de atraso')),
              _field(_fine, 'Multa'),
              _field(_interest, 'Juros'),
              _field(_discount, 'Desconto'),
              _field(_irrf, 'IRRF retido pelo inquilino'),
              const SizedBox(height: 12),
              Text('Valor a receber: ${_total == null ? '-' : erpMoney(_total!)}', style: imobText(15, weight: FontWeight.w800)),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(
            onPressed: _loading || _total == null
                ? null
                : () => Navigator.pop(context, <String, dynamic>{
                      'paidOn': _paidOn,
                      'method': _method,
                      'fine': erpParse(_fine.text),
                      'interest': erpParse(_interest.text),
                      'discount': erpParse(_discount.text),
                      'irrfAmount': erpParse(_irrf.text),
                    }),
            child: const Text('Confirmar'),
          ),
        ],
      );
}
