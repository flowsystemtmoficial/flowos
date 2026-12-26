import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:flow_os/core/screens/screen_access.dart';
import 'package:flow_os/features/imobgrowth/data/imob_erp.dart';
import 'package:flow_os/features/imobgrowth/data/imobgrowth_repository.dart';
import 'package:flow_os/features/imobgrowth/presentation/imob_shell.dart';

/// Áreas do ERP, na ordem das abas, do menu e da barra superior.
const erpTabs = [
  (path: '/imobgrowth/gestao/painel', label: 'Painel', icon: Icons.space_dashboard_outlined),
  (path: '/imobgrowth/gestao/contratos', label: 'Contratos', icon: Icons.description_outlined),
  (path: '/imobgrowth/gestao/cobrancas', label: 'Cobranças', icon: Icons.request_quote_outlined),
  (path: '/imobgrowth/gestao/regua', label: 'Régua', icon: Icons.notifications_active_outlined),
  (path: '/imobgrowth/gestao/reajustes', label: 'Reajustes', icon: Icons.trending_up_rounded),
  (path: '/imobgrowth/gestao/repasses', label: 'Repasses', icon: Icons.payments_outlined),
  (path: '/imobgrowth/gestao/financeiro', label: 'Financeiro', icon: Icons.account_balance_wallet_outlined),
  (path: '/imobgrowth/gestao/dre', label: 'Fluxo e DRE', icon: Icons.bar_chart_rounded),
  (path: '/imobgrowth/gestao/conciliacao', label: 'Conciliação', icon: Icons.account_balance_outlined),
  (path: '/imobgrowth/gestao/fiscal', label: 'Fiscal', icon: Icons.receipt_long_outlined),
  (path: '/imobgrowth/gestao/checklists', label: 'Checklists', icon: Icons.checklist_rounded),
];

/// Cabeçalho, abas do ERP e conteúdo rolável.
class ErpPage extends ConsumerWidget {
  final String title;

  /// Aba marcada; nula nas telas internas, que mostram o botão de voltar.
  final String? tab;
  final Widget? trailing;
  final List<Widget> children;
  const ErpPage({super.key, required this.title, this.tab, this.trailing, required this.children});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = imobAccent(ref);
    final allowed = ref.watch(screenGateProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ImobCentered(
        maxWidth: 860,
        child: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
          ImobHeader(eyebrow: 'Gestão de aluguéis', title: title, trailing: trailing),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: tab == null
                ? Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => context.go('/imobgrowth/gestao/contratos'),
                      icon: Icon(Icons.arrow_back_rounded, size: 18, color: accent),
                      label: Text('Contratos', style: imobText(13, weight: FontWeight.w700, color: accent)),
                    ),
                  )
                : Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final t in erpTabs.where((t) => allowed(t.path)))
                      ChoiceChip(label: Text(t.label), selected: t.path == tab, onSelected: (_) => context.go(t.path)),
                  ]),
          ),
          for (final child in children) Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: child),
        ]),
      ),
    );
  }
}

class ErpCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  const ErpCard({super.key, required this.child, this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: context.imob.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(context.imob.card(16)),
          side: BorderSide(color: context.imob.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.all(14), child: child)),
      );
}

class ErpEmpty extends StatelessWidget {
  final String text;
  const ErpEmpty(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Text(text, textAlign: TextAlign.center, style: imobText(14, color: context.imob.textSec)),
      );
}

class ErpBadge extends StatelessWidget {
  final String text;
  final Color color;
  const ErpBadge(this.text, this.color, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: imobText(11.5, weight: FontWeight.w800, color: color)),
      );
}

/// Carregando, erro ou os widgets montados com o dado.
List<Widget> erpAsync<T>(AsyncValue<T> value, List<Widget> Function(T data) data) => value.when(
      loading: () => const [Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()))],
      error: (e, _) => [
        Consumer(
          builder: (context, ref, _) => ImobError(e, onRetry: () {
            ref.invalidate(erpOptionsProvider);
            ref.invalidate(erpContractsProvider);
            ref.invalidate(erpContractProvider);
            ref.invalidate(erpContractChargesProvider);
            ref.invalidate(erpMonthChargesProvider);
            ref.invalidate(erpPayoutsProvider);
            ref.invalidate(erpQueryProvider);
          }),
        ),
      ],
      data: data,
    );

/// Executa uma ação do ERP, recarrega as listas e mostra o erro, se houver.
Future<bool> erpRun(
  BuildContext context,
  WidgetRef ref,
  String path,
  Map<String, dynamic> args, {
  void Function(dynamic result)? onResult,
}) async {
  try {
    final result = await ref.read(imobErpRepositoryProvider).run(path, args);
    if (!context.mounted) return true;
    onResult?.call(result);
    ref.invalidate(erpOptionsProvider);
    ref.invalidate(erpContractsProvider);
    ref.invalidate(erpContractProvider);
    ref.invalidate(erpContractChargesProvider);
    ref.invalidate(erpMonthChargesProvider);
    ref.invalidate(erpPayoutsProvider);
    ref.invalidate(erpQueryProvider);
    // O contrato muda o status do imóvel.
    ref.invalidate(imobPropertiesProvider);
    return true;
  } catch (e) {
    if (context.mounted) imobSnack(context, '$e'.replaceFirst('Exception: ', ''), error: true);
    return false;
  }
}

Future<bool> erpConfirm(BuildContext context, String title, String message, {String action = 'Confirmar'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
        ],
      ),
    ) ??
    false;

/// Campo de data: toca para abrir o calendário. [value] em 'YYYY-MM-DD'.
class ErpDateField extends StatelessWidget {
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  const ErpDateField({super.key, required this.label, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: DateTime.tryParse(value) ?? DateTime.now(),
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          );
          if (picked != null) onChanged(erpIso(picked));
        },
        child: InputDecorator(
          decoration: imobInput(context, label),
          child: Text(erpDate(value), style: imobText(14)),
        ),
      );
}

class ErpSelect extends StatelessWidget {
  final String label;
  final String? value;
  final Map<String, String> options;
  final ValueChanged<String?> onChanged;
  const ErpSelect({super.key, required this.label, required this.value, required this.options, required this.onChanged});

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
        key: ValueKey('$label-$value-${options.length}'),
        initialValue: options.containsKey(value) ? value : null,
        isExpanded: true,
        decoration: imobInput(context, label),
        items: [
          for (final e in options.entries)
            DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis, style: imobText(14))),
        ],
        onChanged: onChanged,
      );
}

/// Data e forma de um pagamento (repasse ou lançamento).
Future<({String paidOn, String method})?> erpAskPayment(BuildContext context, String title) {
  var paidOn = erpIso(DateTime.now());
  var method = 'pix';
  return showDialog<({String paidOn, String method})>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 360,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ErpDateField(label: 'Data do pagamento', value: paidOn, onChanged: (v) => setState(() => paidOn = v)),
            const SizedBox(height: 10),
            ErpSelect(label: 'Forma', value: method, options: erpPayMethods, onChanged: (v) => setState(() => method = v ?? method)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, (paidOn: paidOn, method: method)),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    ),
  );
}
