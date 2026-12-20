import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:flow_os/features/alinhamento/data/bu_metrics_io.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'infra_workspace_config.dart';

String buBrl(double v) {
  final neg = v < 0;
  final parts = v.abs().toStringAsFixed(2).split('.');
  final int = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
  return '${neg ? '-' : ''}R\$ $int,${parts[1]}';
}

String _mes(String ym) {
  const nomes = ['jan', 'fev', 'mar', 'abr', 'mai', 'jun', 'jul', 'ago', 'set', 'out', 'nov', 'dez'];
  final p = ym.split('-');
  final m = p.length == 2 ? int.tryParse(p[1]) : null;
  return m == null || m < 1 || m > 12 ? ym : '${nomes[m - 1]}/${p[0].substring(2)}';
}

String buMetricLabel(String metric) => kBuTargetMetrics.firstWhere((m) => m.$1 == metric, orElse: () => (metric, metric, false)).$2;

String buMetricValue(String metric, double v) {
  final money = kBuTargetMetrics.firstWhere((m) => m.$1 == metric, orElse: () => (metric, metric, false)).$3;
  return money ? buBrl(v) : v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1);
}

String buDate(String iso) {
  final p = iso.split('-');
  return p.length == 3 ? '${p[2]}/${p[1]}/${p[0]}' : iso;
}

/// Triforce › Infraestruturas de IA › `<infra>` › Visão geral: KPIs e DRE mensal da BU.
class InfraOverviewScreen extends ConsumerStatefulWidget {
  const InfraOverviewScreen({super.key});

  @override
  ConsumerState<InfraOverviewScreen> createState() => _InfraOverviewScreenState();
}

class _InfraOverviewScreenState extends ConsumerState<InfraOverviewScreen> {
  BuMetrics? _data;
  Object? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final m = await ref.read(buMetricsApiProvider).load(InfraWorkspaceScope.read(context).key);
      if (mounted) setState(() {
        _data = m;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _toast(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _run(Future<void> Function() op, String ok) async {
    try {
      await op();
      _toast(ok);
      await _load();
    } catch (e) {
      _toast('Não foi possível concluir: $e');
    }
  }

  Future<void> _editProfile(BuMetrics m) async {
    final nome = TextEditingController(text: m.responsavel);
    var stage = kBuStages.any((s) => s.$1 == m.estagio) ? m.estagio : 'ideia';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('Responsável e estágio', style: alnText(16, weight: FontWeight.w800)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nome, maxLength: 120, decoration: const InputDecoration(labelText: 'Responsável')),
            DropdownButtonFormField<String>(
              initialValue: stage,
              decoration: const InputDecoration(labelText: 'Estágio'),
              items: [for (final s in kBuStages) DropdownMenuItem(value: s.$1, child: Text(s.$2))],
              onChanged: (v) => setSt(() => stage = v ?? stage),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      await _run(() => ref.read(buMetricsApiProvider).saveProfile(m.key, responsible: nome.text.trim(), stage: stage), 'Perfil da BU salvo.');
    }
  }

  Future<void> _addTarget(BuMetrics m) async {
    var metric = kBuTargetMetrics.first.$1;
    final valor = TextEditingController();
    var due = DateTime.now().add(const Duration(days: 90));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('Nova meta', style: alnText(16, weight: FontWeight.w800)),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              initialValue: metric,
              decoration: const InputDecoration(labelText: 'Métrica'),
              items: [for (final t in kBuTargetMetrics) DropdownMenuItem(value: t.$1, child: Text(t.$2))],
              onChanged: (v) => setSt(() => metric = v ?? metric),
            ),
            TextField(
              controller: valor,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: const InputDecoration(labelText: 'Valor da meta'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final d = await showDatePicker(context: ctx, initialDate: due, firstDate: DateTime.now().subtract(const Duration(days: 30)), lastDate: DateTime.now().add(const Duration(days: 3650)));
                if (d != null) setSt(() => due = d);
              },
              icon: const Icon(Icons.event_rounded),
              label: Text('Prazo: ${buDate(due.toIso8601String().substring(0, 10))}'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salvar')),
          ],
        ),
      ),
    );
    final target = double.tryParse(valor.text.trim().replaceAll(',', '.'));
    if (ok != true || !mounted) return;
    if (target == null || target == 0) {
      _toast('Informe um valor de meta válido.');
      return;
    }
    await _run(
      () => ref.read(buMetricsApiProvider).saveTarget(m.key, metric: metric, target: target, dueOn: due.toIso8601String().substring(0, 10)),
      'Meta salva.',
    );
  }

  Widget _profile(BuMetrics m) {
    final estagio = kBuStages.firstWhere((s) => s.$1 == m.estagio, orElse: () => kBuStages.first).$2;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(14), border: Border.all(color: kAlnBorder)),
      child: Row(children: [
        Expanded(
          child: Text(
            'Responsável: ${m.responsavel.isEmpty ? 'não definido' : m.responsavel}  ·  Estágio: $estagio',
            style: alnText(13),
          ),
        ),
        TextButton.icon(onPressed: () => _editProfile(m), icon: const Icon(Icons.edit_rounded, size: 16), label: const Text('Editar')),
      ]),
    );
  }

  Widget _targets(BuMetrics m, Color accent) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(14), border: Border.all(color: kAlnBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Metas', style: alnText(15, weight: FontWeight.w800))),
            TextButton.icon(onPressed: () => _addTarget(m), icon: const Icon(Icons.add_rounded, size: 18), label: const Text('Nova meta')),
          ]),
          if (m.metas.isEmpty) Text('Nenhuma meta definida. Ex.: MRR de R\$ 1.000 até o fim do trimestre.', style: alnText(12, color: kAlnTextSec)),
          for (final t in m.metas)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(
                      '${buMetricLabel(t.metric)}: ${t.realizado == null ? 'sem dado' : buMetricValue(t.metric, t.realizado!)} de ${buMetricValue(t.metric, t.alvo)} até ${buDate(t.dueOn)}',
                      style: alnText(13),
                    ),
                  ),
                  Text(
                    t.atingida ? 'Atingida' : (t.atrasada ? 'Atrasada' : 'Em andamento'),
                    style: alnText(12, weight: FontWeight.w700, color: t.atingida ? const Color(0xFF22C55E) : (t.atrasada ? Colors.redAccent : kAlnTextSec)),
                  ),
                  IconButton(
                    tooltip: 'Remover meta',
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    onPressed: () => _run(() => ref.read(buMetricsApiProvider).removeTarget(m.key, t.id), 'Meta removida.'),
                  ),
                ]),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: ((t.progressoPct ?? 0) / 100).clamp(0.0, 1.0),
                  minHeight: 6,
                  backgroundColor: kAlnBorder,
                  color: t.atrasada ? Colors.redAccent : accent,
                ),
              ]),
            ),
        ]),
      );

  Widget _kpi(String label, String value, {Color? color, String? hint}) => Container(
        width: 190,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: alnText(12, color: kAlnTextSec)),
          const SizedBox(height: 6),
          Text(value, style: alnText(22, weight: FontWeight.w800, color: color ?? Colors.white)),
          if (hint != null) ...[
            const SizedBox(height: 4),
            Text(hint, style: alnText(11, color: kAlnTextSec)),
          ],
        ]),
      );

  Widget _dre(BuMetrics m) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: kAlnBorder),
        ),
        child: Column(children: [
          Row(children: [
            Expanded(flex: 2, child: Text('Mês', style: alnText(12, color: kAlnTextSec))),
            for (final h in const ['Receita', 'Custo', 'Resultado'])
              Expanded(flex: 3, child: Text(h, textAlign: TextAlign.right, style: alnText(12, color: kAlnTextSec))),
          ]),
          const Divider(color: kAlnBorder),
          for (final r in m.dre)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Expanded(flex: 2, child: Text(_mes(r.mes), style: alnText(13))),
                Expanded(flex: 3, child: Text(buBrl(r.receita), textAlign: TextAlign.right, style: alnText(13))),
                Expanded(flex: 3, child: Text(buBrl(r.custo), textAlign: TextAlign.right, style: alnText(13))),
                Expanded(
                  flex: 3,
                  child: Text(
                    buBrl(r.resultado),
                    textAlign: TextAlign.right,
                    style: alnText(13,
                        weight: FontWeight.w700,
                        color: r.resultado < 0 ? Colors.redAccent : (r.resultado > 0 ? const Color(0xFF22C55E) : kAlnTextSec)),
                  ),
                ),
              ]),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final cfg = InfraWorkspaceScope.of(context);
    final m = _data;
    return AlnScaffold(
      navIndex: AlnBottomNav.infraIa,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Row(children: [
          Icon(Icons.insights_rounded, color: cfg.accent),
          const SizedBox(width: 10),
          Flexible(child: Text('${cfg.label} · Visão geral', style: alnText(18, weight: FontWeight.w800))),
        ]),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded), tooltip: 'Atualizar')],
      ),
      body: _error != null
          ? Center(child: Text('Não foi possível carregar a BU.\n$_error', textAlign: TextAlign.center, style: alnText(13, color: Colors.redAccent)))
          : m == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 96), children: [
                  Wrap(spacing: 12, runSpacing: 12, children: [
                    _kpi('MRR', buBrl(m.mrr), color: cfg.accent),
                    _kpi('Clientes ativos', '${m.clientesAtivos}', hint: 'de ${m.clientesTotal} cadastrados'),
                    if (m.emTeste != null) _kpi('Em teste', '${m.emTeste}'),
                    _kpi('Inadimplentes', '${m.inadimplentes}', color: m.inadimplentes > 0 ? Colors.redAccent : null),
                    if (m.leads30d != null) _kpi('Leads (30 dias)', '${m.leads30d}'),
                    _kpi('Custo mensal', buBrl(m.custoMensal)),
                    _kpi('Margem mensal', buBrl(m.margemMensal),
                        color: m.margemMensal < 0 ? Colors.redAccent : const Color(0xFF22C55E),
                        hint: m.margemPct == null ? 'sem receita' : '${m.margemPct!.toStringAsFixed(1)}% do MRR'),
                    _kpi('Tarefas abertas', '${m.tarefasAbertas}',
                        hint: m.tarefasAtrasadas > 0 ? '${m.tarefasAtrasadas} atrasadas' : 'nenhuma atrasada'),
                  ]),
                  const SizedBox(height: 20),
                  _profile(m),
                  const SizedBox(height: 12),
                  _targets(m, cfg.accent),
                  const SizedBox(height: 20),
                  Text('DRE · últimos 6 meses (caixa realizado)', style: alnText(15, weight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  _dre(m),
                  const SizedBox(height: 12),
                  Text(m.observacao, style: alnText(11, color: kAlnTextSec)),
                ]),
    );
  }
}
