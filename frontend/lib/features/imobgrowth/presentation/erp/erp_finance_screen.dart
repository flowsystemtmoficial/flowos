import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_month_picker.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

const erpAccountKinds = {'revenue': 'Receita', 'expense': 'Despesa', 'transfer': 'De terceiros'};

/// Contas a pagar e a receber.
class ErpFinanceScreen extends ConsumerStatefulWidget {
  const ErpFinanceScreen({super.key});

  @override
  ConsumerState<ErpFinanceScreen> createState() => _ErpFinanceScreenState();
}

class _ErpFinanceScreenState extends ConsumerState<ErpFinanceScreen> {
  String _month = erpIso(DateTime.now()).substring(0, 7);

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(erpQueryProvider(erpQ('imob:erpFinanceOptions'))).valueOrNull as Map?;
    final accounts = erpRows(options?['accounts']);
    final banks = erpRows(options?['banks']);
    return ErpPage(
      title: 'Financeiro',
      tab: '/imobgrowth/gestao/financeiro',
      trailing: FilledButton.icon(
        onPressed: options == null ? null : () => _editEntry(accounts, banks),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Lançar'),
      ),
      children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final b in banks)
            ActionChip(label: Text('${erpStr(b['name'])}: ${erpMoney(erpNum(b['balance']))}'), onPressed: () => _editBank(b)),
          ActionChip(avatar: const Icon(Icons.add_rounded, size: 16), label: const Text('Conta bancária'), onPressed: () => _editBank(null)),
          ActionChip(
            avatar: const Icon(Icons.account_tree_outlined, size: 16),
            label: const Text('Plano de contas'),
            onPressed: options == null ? null : () => showDialog<void>(context: context, builder: (_) => const _AccountsDialog()),
          ),
        ]),
        ErpMonthPicker(month: _month, onChanged: (m) => setState(() => _month = m)),
        ...erpAsync(ref.watch(erpQueryProvider(erpQ('imob:erpListEntries', {'month': _month}))), (data) {
          final rows = erpRows(data);
          double sum(String direction, bool paid) => rows
              .where((r) => r['direction'] == direction && erpStr(r['paidOn']).isNotEmpty == paid)
              .fold(0, (s, r) => s + erpNum(r['amount']));
          return [
            if (rows.isEmpty)
              const ErpEmpty('Nenhum lançamento neste mês.')
            else
              Text(
                'A receber ${erpMoney(sum('in', false))} · recebido ${erpMoney(sum('in', true))}\n'
                'A pagar ${erpMoney(sum('out', false))} · pago ${erpMoney(sum('out', true))}',
                textAlign: TextAlign.center,
                style: imobText(13, color: context.imob.textSec),
              ),
            for (final r in rows) _card(r, accounts, banks),
          ];
        }),
      ],
    );
  }

  Widget _card(Map<String, dynamic> r, List<Map<String, dynamic>> accounts, List<Map<String, dynamic>> banks) {
    final paidOn = erpStr(r['paidOn']);
    final source = erpStr(r['source']);
    final entering = r['direction'] == 'in';
    final manual = source == 'manual';
    final canSettle = manual || source == 'sale' || source == 'broker';
    return ErpCard(
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(erpStr(r['description']), style: imobText(13.5, weight: FontWeight.w800)),
            Text(
              '${erpStr(r['accountName'])} · ${paidOn.isEmpty ? 'vence ${erpDate(erpStr(r['dueDate']))}' : '${entering ? 'recebido' : 'pago'} em ${erpDate(paidOn)}'}',
              style: imobText(12, color: context.imob.textSec),
            ),
          ]),
        ),
        const SizedBox(width: 8),
        Text(
          '${entering ? '+' : '-'} ${erpMoney(erpNum(r['amount']))}',
          style: imobText(14, weight: FontWeight.w900, color: entering ? context.imob.successText : context.imob.danger),
        ),
        if (canSettle)
          PopupMenuButton<String>(
            onSelected: (v) => _act(v, r, accounts, banks),
            itemBuilder: (_) => [
              PopupMenuItem(value: paidOn.isEmpty ? 'pay' : 'reopen', child: Text(paidOn.isEmpty ? 'Dar baixa' : 'Reabrir')),
              if (manual) ...const [
                PopupMenuItem(value: 'edit', child: Text('Editar')),
                PopupMenuItem(value: 'delete', child: Text('Excluir')),
              ],
              if (manual && erpStr(r['seriesId']).isNotEmpty)
                const PopupMenuItem(value: 'deleteAll', child: Text('Excluir este e os próximos')),
            ],
          ),
      ]),
    );
  }

  Future<void> _act(String action, Map<String, dynamic> r, List<Map<String, dynamic>> accounts, List<Map<String, dynamic>> banks) async {
    final id = erpId(r);
    switch (action) {
      case 'pay':
        final p = await erpAskPayment(context, erpStr(r['description']));
        if (p == null || !mounted) return;
        await erpRun(context, ref, 'imob:erpSetEntryPaid', {'id': id, 'paidOn': p.paidOn, 'method': p.method});
      case 'reopen':
        await erpRun(context, ref, 'imob:erpSetEntryPaid', {'id': id, 'paidOn': null});
      case 'edit':
        await _editEntry(accounts, banks, r);
      default:
        if (!await erpConfirm(context, 'Excluir lançamento', 'A exclusão não pode ser desfeita.', action: 'Excluir') || !mounted) return;
        await erpRun(context, ref, 'imob:erpDeleteEntry', {'id': id, 'following': action == 'deleteAll'});
    }
  }

  Future<void> _editEntry(List<Map<String, dynamic>> accounts, List<Map<String, dynamic>> banks, [Map<String, dynamic>? entry]) async {
    final args = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _EntryDialog(accounts: accounts, banks: banks, entry: entry),
    );
    if (args == null || !mounted) return;
    await erpRun(context, ref, 'imob:erpSaveEntry', args);
  }

  Future<void> _editBank(Map<String, dynamic>? bank) async {
    final name = TextEditingController(text: erpStr(bank?['name']));
    final balance = TextEditingController(text: bank == null ? '' : erpStr(bank['openingBalance']).replaceAll('.', ','));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Conta bancária'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: imobInput(ctx, 'Nome (ex.: Itaú)')),
          const SizedBox(height: 10),
          TextField(controller: balance, decoration: imobInput(ctx, 'Saldo inicial', prefix: 'R\$ ')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    // Saldo pode ser negativo.
    final negative = balance.text.trim().startsWith('-');
    final value = erpParse(balance.text.replaceFirst('-', ''));
    if (value == null) return imobSnack(context, 'Saldo inválido.', error: true);
    await erpRun(context, ref, 'imob:erpSaveBankAccount', {
      'id': ?(bank == null ? null : erpId(bank)),
      'name': name.text.trim(),
      'openingBalance': negative ? -value : value,
    });
  }
}

class _EntryDialog extends StatefulWidget {
  final List<Map<String, dynamic>> accounts, banks;
  final Map<String, dynamic>? entry;
  const _EntryDialog({required this.accounts, required this.banks, this.entry});

  @override
  State<_EntryDialog> createState() => _EntryDialogState();
}

class _EntryDialogState extends State<_EntryDialog> {
  late final _description = TextEditingController(text: erpStr(widget.entry?['description']));
  late final _amount = TextEditingController(
      text: widget.entry == null ? '' : erpNum(widget.entry!['amount']).toStringAsFixed(2).replaceAll('.', ','));
  final _repeat = TextEditingController(text: '1');
  late String? _accountId = widget.entry == null ? null : erpStr(widget.entry!['accountId']);
  late String? _bankId = widget.entry == null ? null : erpStr(widget.entry!['bankAccountId']);
  late String _dueDate = widget.entry == null ? erpIso(DateTime.now()) : erpStr(widget.entry!['dueDate']);
  late String _competence = widget.entry == null ? erpIso(DateTime.now()) : erpStr(widget.entry!['competenceDate']);
  late String _direction = widget.entry == null ? 'out' : erpStr(widget.entry!['direction']);

  @override
  void dispose() {
    _description.dispose();
    _amount.dispose();
    _repeat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final account = widget.accounts.where((a) => erpId(a) == _accountId).firstOrNull;
    return AlertDialog(
      title: Text(widget.entry == null ? 'Novo lançamento' : 'Editar lançamento'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ErpSelect(
              label: 'Conta do plano',
              value: _accountId,
              options: {
                for (final a in widget.accounts)
                  if (a['active'] != false || erpId(a) == _accountId) erpId(a): '${erpAccountKinds[a['kind']]}: ${erpStr(a['name'])}',
              },
              onChanged: (v) => setState(() => _accountId = v),
            ),
            if (account?['kind'] == 'transfer') ...[
              const SizedBox(height: 10),
              ErpSelect(
                label: 'Sentido',
                value: _direction,
                options: const {'in': 'Entrada', 'out': 'Saída'},
                onChanged: (v) => setState(() => _direction = v ?? _direction),
              ),
            ],
            const SizedBox(height: 10),
            TextField(controller: _description, decoration: imobInput(context, 'Descrição')),
            const SizedBox(height: 10),
            TextField(controller: _amount, decoration: imobInput(context, 'Valor', prefix: 'R\$ ')),
            const SizedBox(height: 10),
            ErpDateField(label: 'Vencimento', value: _dueDate, onChanged: (v) => setState(() => _dueDate = v)),
            const SizedBox(height: 10),
            ErpDateField(label: 'Competência', value: _competence, onChanged: (v) => setState(() => _competence = v)),
            if (widget.banks.isNotEmpty) ...[
              const SizedBox(height: 10),
              ErpSelect(
                label: 'Conta bancária (opcional)',
                value: _bankId,
                options: {for (final b in widget.banks) erpId(b): erpStr(b['name'])},
                onChanged: (v) => setState(() => _bankId = v),
              ),
            ],
            if (widget.entry == null) ...[
              const SizedBox(height: 10),
              TextField(controller: _repeat, keyboardType: TextInputType.number, decoration: imobInput(context, 'Repetir por quantos meses')),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () {
            final amount = erpParse(_amount.text);
            final repeat = int.tryParse(_repeat.text.trim());
            if (_accountId == null || amount == null || amount <= 0 || repeat == null) {
              return imobSnack(context, 'Informe a conta, o valor e a repetição.', error: true);
            }
            Navigator.pop(context, <String, dynamic>{
              'id': ?(widget.entry == null ? null : erpId(widget.entry!)),
              'accountId': _accountId,
              'direction': _direction,
              'description': _description.text.trim(),
              'amount': amount,
              'dueDate': _dueDate,
              'competenceDate': _competence,
              'bankAccountId': _bankId?.isEmpty ?? true ? null : _bankId,
              'repeat': repeat,
            });
          },
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}

/// Renomear, desativar e criar contas do plano.
class _AccountsDialog extends ConsumerStatefulWidget {
  const _AccountsDialog();

  @override
  ConsumerState<_AccountsDialog> createState() => _AccountsDialogState();
}

class _AccountsDialogState extends ConsumerState<_AccountsDialog> {
  final _name = TextEditingController();
  String _kind = 'expense';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(erpQueryProvider(erpQ('imob:erpFinanceOptions'))).valueOrNull as Map?;
    return AlertDialog(
      title: const Text('Plano de contas'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final a in erpRows(options?['accounts']))
              SwitchListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(erpStr(a['name'])),
                subtitle: Text(erpAccountKinds[a['kind']] ?? ''),
                value: a['active'] != false,
                onChanged: (v) => erpRun(context, ref, 'imob:erpSaveAccount', {'id': erpId(a), 'name': a['name'], 'active': v}),
              ),
            const Divider(),
            TextField(controller: _name, decoration: imobInput(context, 'Nova conta')),
            const SizedBox(height: 10),
            ErpSelect(label: 'Tipo', value: _kind, options: erpAccountKinds, onChanged: (v) => setState(() => _kind = v ?? _kind)),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () async {
                if (await erpRun(context, ref, 'imob:erpSaveAccount', {'name': _name.text.trim(), 'kind': _kind})) _name.clear();
              },
              child: const Text('Criar conta'),
            ),
          ]),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fechar'))],
    );
  }
}
