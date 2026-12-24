import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_export.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_month_picker.dart';
import 'package:flow_os/features/imobgrowth/presentation/erp/erp_widgets.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

const _base = '/imobgrowth/gestao';

/// Painel do ERP.
class ErpDashboardScreen extends ConsumerWidget {
  const ErpDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ErpPage(
        title: 'Painel',
        tab: '$_base/painel',
        children: erpAsync(ref.watch(erpQueryProvider(erpQ('imob:erpDashboard'))), (data) {
          final d = data as Map;
          Widget tile(String label, String value, String path) => SizedBox(
                width: 250,
                child: ErpCard(
                  onTap: () => context.go(path),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, style: imobText(12.5, color: context.imob.textSec)),
                    Text(value, style: imobText(20, weight: FontWeight.w900)),
                  ]),
                ),
              );
          return [
            Wrap(spacing: 10, runSpacing: 10, children: [
              tile('Recebido no mês', erpMoney(erpNum(d['received'])), '$_base/cobrancas'),
              tile('A receber no mês', erpMoney(erpNum(d['toReceive'])), '$_base/cobrancas'),
              tile('Em atraso (${d['overdueCount']})', erpMoney(erpNum(d['overdue'])), '$_base/regua'),
              tile('Repasses a pagar (${d['pendingPayoutCount']})', erpMoney(erpNum(d['pendingPayouts'])), '$_base/repasses'),
              tile('Contratos ativos', '${d['activeContracts']}', '$_base/contratos'),
              tile('Reajustes a fazer', '${d['adjustmentsDue']}', '$_base/reajustes'),
            ]),
            if (erpRows(d['ending']).isNotEmpty) Text('Contratos terminando em 60 dias', style: imobText(15, weight: FontWeight.w800)),
            for (final c in erpRows(d['ending']))
              ErpCard(
                onTap: () => context.go('$_base/contratos/${erpId(c)}'),
                child: Text('${erpStr(c['renterName'])} · ${erpStr(c['propertyTitle'])} · termina em ${erpDate(erpStr(c['endsOn']))}',
                    style: imobText(13)),
              ),
          ];
        }),
      );
}

/// Notas fiscais emitidas por fora e relatório para a DIMOB.
class ErpFiscalScreen extends ConsumerStatefulWidget {
  const ErpFiscalScreen({super.key});

  @override
  ConsumerState<ErpFiscalScreen> createState() => _ErpFiscalScreenState();
}

class _ErpFiscalScreenState extends ConsumerState<ErpFiscalScreen> {
  String _month = erpIso(DateTime.now()).substring(0, 7);
  int _year = DateTime.now().year - 1;

  @override
  Widget build(BuildContext context) => ErpPage(
        title: 'Fiscal',
        tab: '$_base/fiscal',
        children: [
          Text('Notas de serviço', style: imobText(16, weight: FontWeight.w800)),
          Text('Emita na prefeitura e registre aqui o número.', style: imobText(12, color: context.imob.textSec)),
          ErpMonthPicker(month: _month, onChanged: (m) => setState(() => _month = m)),
          ...erpAsync(ref.watch(erpQueryProvider(erpQ('imob:erpListNotes', {'month': _month}))), (data) {
            final rows = erpRows(data);
            return [
              if (rows.isEmpty) const ErpEmpty('Nenhuma receita neste mês.'),
              for (final r in rows)
                ErpCard(
                  onTap: () => _note(r),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(erpStr(r['description']), style: imobText(13.5, weight: FontWeight.w700)),
                        Text(erpMoney(erpNum(r['amount'])), style: imobText(12.5, color: context.imob.textSec)),
                      ]),
                    ),
                    if (erpStr(r['number']).isEmpty)
                      ErpBadge('Sem nota', context.imob.danger)
                    else
                      ErpBadge('NFS-e ${erpStr(r['number'])}', context.imob.successText),
                    if (erpStr(r['url']).isNotEmpty)
                      IconButton(
                        tooltip: 'Abrir nota',
                        onPressed: () => launchUrl(Uri.parse(erpStr(r['url'])), mode: LaunchMode.externalApplication),
                        icon: const Icon(Icons.open_in_new_rounded),
                      ),
                  ]),
                ),
            ];
          }),
          const Divider(),
          Row(children: [
            Expanded(child: Text('DIMOB', style: imobText(16, weight: FontWeight.w800))),
            IconButton(tooltip: 'Ano anterior', onPressed: () => setState(() => _year--), icon: const Icon(Icons.chevron_left_rounded)),
            Text('$_year', style: imobText(15, weight: FontWeight.w800)),
            IconButton(tooltip: 'Próximo ano', onPressed: () => setState(() => _year++), icon: const Icon(Icons.chevron_right_rounded)),
          ]),
          Text('Relatório de conferência para o contador. Não é o arquivo no leiaute da Receita.',
              style: imobText(12, color: context.imob.textSec)),
          ...erpAsync(ref.watch(erpQueryProvider(erpQ('imob:erpDimob', {'year': _year}))), (data) {
            final d = data as Map;
            final rentals = erpRows(d['rentals']);
            final sales = erpRows(d['sales']);
            final missing = {
              for (final r in rentals) ...[
                if (erpStr(r['ownerDocument']).isEmpty) erpStr(r['ownerName']),
                if (erpStr(r['renterDocument']).isEmpty) erpStr(r['renterName']),
              ],
            };
            return [
              Text('${rentals.length} linha(s) de locação · ${sales.length} venda(s)', style: imobText(13)),
              if (missing.isNotEmpty)
                Text('Falta CPF/CNPJ: ${missing.join(', ')}. Corrija em Contratos, editando a pessoa.',
                    style: imobText(12.5, color: context.imob.danger)),
              for (final s in sales)
                ErpCard(
                  onTap: () => _saleDocuments(s),
                  child: Row(children: [
                    Expanded(child: Text('Venda ${erpDate(erpStr(s['date']))} · ${erpStr(s['propertyTitle'])}', style: imobText(13))),
                    if (erpStr(s['sellerDocument']).isEmpty || erpStr(s['buyerDocument']).isEmpty)
                      ErpBadge('Falta CPF/CNPJ', context.imob.danger)
                    else
                      ErpBadge('Completa', context.imob.successText),
                  ]),
                ),
              if (rentals.isNotEmpty || sales.isNotEmpty)
                OutlinedButton(onPressed: () => _export(rentals, sales), child: const Text('Exportar CSV')),
            ];
          }),
        ],
      );

  void _export(List<Map<String, dynamic>> rentals, List<Map<String, dynamic>> sales) {
    String money(dynamic v) => erpNum(v).toStringAsFixed(2).replaceAll('.', ',');
    erpSaveCsv(context, 'dimob-$_year', [
      ['Tipo', 'Data ou mês', 'Locador ou vendedor', 'CPF/CNPJ', 'Locatário ou comprador', 'CPF/CNPJ', 'Imóvel', 'Início do contrato',
        'Valor do aluguel ou da venda', 'Comissão', 'IRRF'],
      for (final r in rentals)
        ['Locação', '${erpStr(r['month'])}/$_year', erpStr(r['ownerName']), erpStr(r['ownerDocument']), erpStr(r['renterName']),
          erpStr(r['renterDocument']), erpStr(r['propertyTitle']), erpDate(erpStr(r['startDate'])), money(r['rent']),
          money(r['commission']), money(r['irrf'])],
      for (final s in sales)
        ['Venda', erpDate(erpStr(s['date'])), erpStr(s['sellerName']), erpStr(s['sellerDocument']), erpStr(s['buyerName']),
          erpStr(s['buyerDocument']), erpStr(s['propertyTitle']), '', money(s['amount']), money(s['commission']), ''],
    ]);
  }

  Future<bool> _ask(String title, List<(String, TextEditingController)> fields) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final (label, controller) in fields)
                Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: controller, decoration: imobInput(ctx, label))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
          ],
        ),
      ) ??
      false;

  Future<void> _note(Map<String, dynamic> r) async {
    final number = TextEditingController(text: erpStr(r['number']));
    final url = TextEditingController(text: erpStr(r['url']));
    var issuedOn = erpStr(r['issuedOn']).isEmpty ? erpIso(DateTime.now()) : erpStr(r['issuedOn']);
    final picked = await showDatePicker(
      context: context,
      helpText: 'Data de emissão da nota',
      initialDate: DateTime.parse(issuedOn),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    issuedOn = erpIso(picked);
    if (!await _ask('Nota de ${erpDate(issuedOn)}', [('Número (vazio apaga)', number), ('Link do PDF (opcional)', url)]) || !mounted) return;
    await erpRun(context, ref, 'imob:erpSaveNote', {'ref': r['ref'], 'number': number.text.trim(), 'issuedOn': issuedOn, 'url': url.text.trim()});
  }

  Future<void> _saleDocuments(Map<String, dynamic> s) async {
    final seller = TextEditingController(text: erpStr(s['sellerDocument']));
    final buyer = TextEditingController(text: erpStr(s['buyerDocument']));
    final ok = await _ask('Documentos da venda', [
      ('CPF/CNPJ do vendedor ${erpStr(s['sellerName'])}', seller),
      ('CPF/CNPJ do comprador ${erpStr(s['buyerName'])}', buyer),
    ]);
    if (!ok || !mounted) return;
    await erpRun(context, ref, 'imob:erpSaveSaleDocuments',
        {'proposalId': s['proposalId'], 'sellerDocument': seller.text, 'buyerDocument': buyer.text});
  }
}

/// Modelos de checklist.
class ErpChecklistsScreen extends ConsumerWidget {
  const ErpChecklistsScreen({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, [Map<String, dynamic>? template]) async {
    final name = TextEditingController(text: erpStr(template?['name']));
    final items = TextEditingController(text: (template?['items'] as List? ?? const []).join('\n'));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Modelo de checklist'),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: imobInput(ctx, 'Nome')),
            const SizedBox(height: 10),
            TextField(controller: items, minLines: 5, maxLines: 12, decoration: imobInput(ctx, 'Itens, um por linha')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await erpRun(context, ref, 'imob:erpSaveChecklistTemplate', {
      'id': ?(template == null ? null : erpId(template)),
      'name': name.text.trim(),
      'items': items.text.split('\n'),
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => ErpPage(
        title: 'Checklists',
        tab: '$_base/checklists',
        trailing: FilledButton(onPressed: () => _edit(context, ref), child: const Text('Novo modelo')),
        children: erpAsync(ref.watch(erpQueryProvider(erpQ('imob:erpListChecklistTemplates'))), (data) => [
              Text('Aplique um modelo dentro de cada contrato.', style: imobText(12, color: context.imob.textSec)),
              for (final t in erpRows(data))
                ErpCard(
                  onTap: () => _edit(context, ref, t),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(erpStr(t['name']), style: imobText(14, weight: FontWeight.w800)),
                        Text((t['items'] as List).join(' · '), style: imobText(12, color: context.imob.textSec)),
                      ]),
                    ),
                    IconButton(
                      tooltip: 'Excluir modelo',
                      onPressed: () async {
                        if (await erpConfirm(context, 'Excluir modelo', 'Os contratos que já usam continuam iguais.', action: 'Excluir') &&
                            context.mounted) {
                          await erpRun(context, ref, 'imob:erpSaveChecklistTemplate', {'id': erpId(t), 'remove': true});
                        }
                      },
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ]),
                ),
            ]),
      );
}

/// Checklists dentro do contrato.
class ErpContractChecklist extends ConsumerWidget {
  final String contractId;
  const ErpContractChecklist({super.key, required this.contractId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = erpRows(ref.watch(erpQueryProvider(erpQ('imob:erpContractChecklist', {'contractId': contractId}))).valueOrNull);
    final templates = erpRows(ref.watch(erpQueryProvider(erpQ('imob:erpListChecklistTemplates'))).valueOrNull);
    void update(Map<String, dynamic> i, {bool? done, String? url}) => erpRun(context, ref, 'imob:erpUpdateChecklistItem', {
          'id': erpId(i),
          'done': done ?? i['done'] == true,
          'url': url ?? erpStr(i['url']),
        });
    return ErpCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Checklists', style: imobText(14, weight: FontWeight.w800))),
          PopupMenuButton<String>(
            tooltip: 'Adicionar checklist',
            icon: const Icon(Icons.add_rounded),
            onSelected: (id) => erpRun(context, ref, 'imob:erpApplyChecklist', {'contractId': contractId, 'templateId': id}),
            itemBuilder: (_) => [for (final t in templates) PopupMenuItem(value: erpId(t), child: Text(erpStr(t['name'])))],
          ),
        ]),
        for (final group in {for (final i in items) erpStr(i['checklist'])}) ...[
          Text(group, style: imobText(13, weight: FontWeight.w700, color: context.imob.textSec)),
          for (final i in items.where((i) => i['checklist'] == group))
            Row(children: [
              Checkbox(value: i['done'] == true, onChanged: (v) => update(i, done: v ?? false)),
              Expanded(child: Text(erpStr(i['label']), style: imobText(13))),
              if (erpStr(i['url']).isNotEmpty)
                IconButton(
                  tooltip: 'Abrir documento',
                  onPressed: () => launchUrl(Uri.parse(erpStr(i['url'])), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                ),
              IconButton(
                tooltip: 'Link do documento',
                onPressed: () async {
                  final url = TextEditingController(text: erpStr(i['url']));
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Link do documento'),
                      content: TextField(controller: url, decoration: imobInput(ctx, 'https://')),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
                      ],
                    ),
                  );
                  if (ok == true && context.mounted) update(i, url: url.text.trim());
                },
                icon: const Icon(Icons.link_rounded, size: 18),
              ),
            ]),
        ],
      ]),
    );
  }
}
