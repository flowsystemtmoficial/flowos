import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_finance_screen.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

class ErpReconciliationScreen extends ConsumerStatefulWidget {
  const ErpReconciliationScreen({super.key});

  @override
  ConsumerState<ErpReconciliationScreen> createState() => _ErpReconciliationScreenState();
}

class _ErpReconciliationScreenState extends ConsumerState<ErpReconciliationScreen> {
  String? _bankId;
  String _status = 'pending';

  Future<void> _import(String bankId) async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['ofx']);
      if (files.isEmpty) return;
      final bytes = await files.first.readAsBytes();
      // Muitos bancos exportam em Latin-1.
      String content;
      try {
        content = utf8.decode(bytes);
      } on FormatException {
        content = latin1.decode(bytes);
      }
      final res = await ref.read(imobErpRepositoryProvider).run('imob:erpImportOfx', {'bankAccountId': bankId, 'content': content}) as Map;
      ref.invalidate(erpQueryProvider);
      if (mounted) imobSnack(context, '${res['imported']} transação(ões) importada(s), ${res['repeated']} já existiam.');
    } catch (e) {
      if (mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(erpQueryProvider(erpQ('imob:erpFinanceOptions'))).valueOrNull as Map?;
    final banks = erpRows(options?['banks']);
    final accounts = erpRows(options?['accounts']);
    final bankId = _bankId ?? (banks.isEmpty ? null : erpId(banks.first));
    return ErpPage(
      title: 'Conciliação',
      tab: '/imobgrowth/gestao/conciliacao',
      trailing: bankId == null
          ? null
          : FilledButton.icon(
              onPressed: () => _import(bankId),
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: const Text('Importar OFX'),
            ),
      children: [
        if (options != null && banks.isEmpty) const ErpEmpty('Cadastre uma conta bancária em Financeiro para importar o extrato.'),
        if (bankId != null) ...[
          ErpSelect(
            label: 'Conta bancária',
            value: bankId,
            options: {for (final b in banks) erpId(b): erpStr(b['name'])},
            onChanged: (v) => setState(() => _bankId = v),
          ),
          SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'pending', label: Text('A conciliar')), ButtonSegment(value: 'done', label: Text('Conciliadas'))],
            selected: {_status},
            onSelectionChanged: (s) => setState(() => _status = s.first),
          ),
          ...erpAsync(ref.watch(erpQueryProvider(erpQ('imob:erpListTransactions', {'bankAccountId': bankId, 'status': _status}))), (data) {
            final rows = erpRows(data);
            return [
              if (rows.isEmpty) const ErpEmpty('Nada por aqui.'),
              for (final t in rows) _card(t, accounts),
            ];
          }),
        ],
      ],
    );
  }

  Widget _card(Map<String, dynamic> t, List<Map<String, dynamic>> accounts) {
    final amount = erpNum(t['amount']);
    final id = erpId(t);
    return ErpCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(erpStr(t['memo']), style: imobText(13.5, weight: FontWeight.w800))),
          Text(erpMoney(amount), style: imobText(14, weight: FontWeight.w900, color: amount > 0 ? context.imob.successText : context.imob.danger)),
        ]),
        Text(erpDate(erpStr(t['postedOn'])), style: imobText(12, color: context.imob.textSec)),
        if (_status == 'done') ...[
          Text(erpStr(t['entryDescription']), style: imobText(12.5)),
          TextButton(onPressed: () => erpRun(context, ref, 'imob:erpUnreconcile', {'id': id}), child: const Text('Desfazer')),
        ] else ...[
          for (final s in erpRows(t['suggestions']))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: OutlinedButton(
                onPressed: () => erpRun(context, ref, 'imob:erpReconcile', {'id': id, 'entryId': erpId(s)}),
                child: Text('Conciliar com: ${erpStr(s['description'])} (${erpDate(erpStr(s['day']))})'),
              ),
            ),
          TextButton(
            onPressed: () async {
              final accountId = await showDialog<String>(
                context: context,
                builder: (ctx) => SimpleDialog(
                  title: const Text('Criar lançamento em qual conta?'),
                  children: [
                    for (final a in accounts)
                      if (a['active'] != false && a['kind'] != (amount > 0 ? 'expense' : 'revenue'))
                        SimpleDialogOption(
                          onPressed: () => Navigator.pop(ctx, erpId(a)),
                          child: Text('${erpAccountKinds[a['kind']]}: ${erpStr(a['name'])}'),
                        ),
                  ],
                ),
              );
              if (accountId != null && mounted) {
                await erpRun(context, ref, 'imob:erpCreateFromTransaction', {'id': id, 'accountId': accountId});
              }
            },
            child: const Text('Criar lançamento'),
          ),
        ],
      ]),
    );
  }
}
