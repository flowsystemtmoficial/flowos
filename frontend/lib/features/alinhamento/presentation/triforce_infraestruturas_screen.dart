import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/convex_client.dart';
import '../data/bu_metrics_io.dart' show kBuStages;
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'bu_panel_section.dart';

/// Infras da empresa com estágio, apps e clientes (`alinhamento:getInfraestruturas`).
final infraestruturasProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final r = await ref.watch(convexClientProvider).query('alinhamento:getInfraestruturas', {});
  return [for (final i in r as List) Map<String, dynamic>.from(i as Map)];
});

const _tipos = {'pagante': 'Pagante', 'piloto': 'Piloto', 'demo': 'Teste/Demo', '': 'Sem classificação'};
const _cores = {'pagante': Color(0xFF10B981), 'piloto': Color(0xFF38BDF8), 'demo': Color(0xFF94A3B8), '': Color(0xFFF59E0B)};
const _status = {
  'ideia': 'Ideia',
  'construcao': 'Em construção',
  'piloto': 'Em teste (piloto)',
  'venda': 'À venda, sem pagantes',
  'operacao': 'Com clientes pagantes',
  'pausado': 'Pausado',
};
const _apps = {'app': 'App', 'pdv': 'PDV', 'sites': 'Sites'};

String _dinheiro(Object? v) => v is num ? 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}' : 'R\$ 0,00';

int? _diasDesde(Object? data) {
  final d = DateTime.tryParse('${data ?? ''}'.replaceFirst(' ', 'T'));
  if (d == null) return null;
  final dias = DateTime.now().difference(d).inDays;
  return dias < 0 ? 0 : dias;
}

String _ha(int dias) => dias == 0 ? 'hoje' : dias == 1 ? 'ontem' : 'há $dias dias';

/// Triforce › Empresa › Infraestruturas.
class TriforceInfraestruturasScreen extends ConsumerWidget {
  const TriforceInfraestruturasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AlnScaffold(
      navIndex: AlnBottomNav.operacao,
      body: ref.watch(infraestruturasProvider).when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (_, _) => Center(
              child: TextButton(onPressed: () => ref.invalidate(infraestruturasProvider), child: const Text('Não carregou. Tentar de novo')),
            ),
            data: (infras) => ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text('Infraestruturas', style: alnText(20, weight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(
                  'Estágio e clientes reais de cada uma. Esses números entram no prompt da Odisseia, sem os nomes.',
                  style: alnText(12, color: kAlnTextSec),
                ),
                const SizedBox(height: 16),
                const BuPanelSection(),
                const SizedBox(height: 16),
                for (final i in infras) _InfraCard(infra: i),
              ],
            ),
          ),
    );
  }
}

class _InfraCard extends ConsumerWidget {
  final Map<String, dynamic> infra;
  const _InfraCard({required this.infra});

  Future<void> _mutar(BuildContext context, WidgetRef ref, String nome, Map<String, dynamic> args) async {
    final msg = ScaffoldMessenger.of(context);
    try {
      await ref.read(convexClientProvider).mutation(nome, args);
      ref.invalidate(infraestruturasProvider);
      ref.invalidate(buOverviewProvider);
    } catch (e) {
      msg.showSnackBar(SnackBar(backgroundColor: Colors.redAccent, content: Text('Não foi possível salvar: ${'$e'.replaceFirst('Exception: ', '')}')));
    }
  }

  Future<void> _editarCliente(BuildContext context, WidgetRef ref, Map<String, dynamic> c) async {
    final r = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => _ClienteDialog(cliente: c));
    if (r == null || !context.mounted) return;
    await _mutar(context, ref, 'alinhamento:saveInfraCliente', {'key': infra['key'], 'ref': c['ref'], ...r});
  }

  Widget _cliente(BuildContext context, WidgetRef ref, Map<String, dynamic> c) {
    final tipo = _tipos.containsKey(c['tipo']) ? '${c['tipo']}' : '';
    final uso = _diasDesde(c['ultimoUso']);
    final estoque = _diasDesde(c['estoqueMexidoEm']);
    final veiculos = c['veiculosEmEstoque'];
    final linhas = [
      uso == null ? 'Sem uso registrado (${c['fonteUso']})' : 'Último uso ${_ha(uso)} (${c['fonteUso']})',
      if (c['semanasComUso'] != null) 'Usou em ${c['semanasComUso']} das últimas 4 semanas',
      if (veiculos != null)
        estoque == null
            ? 'Estoque nunca preenchido'
            : '$veiculos veículos · ${estoque <= 7 ? 'estoque atualizado' : 'estoque parado'} (mexido ${_ha(estoque)})',
      if (tipo == 'pagante') 'Mensalidade ${_dinheiro(c['mensalidade'])}',
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      onTap: () => _editarCliente(context, ref, c),
      title: Text('${c['nome']}', style: alnText(13.5, weight: FontWeight.w700)),
      subtitle: Text(linhas.join('\n'), style: alnText(11.5, color: kAlnTextSec)),
      trailing: Text(_tipos[tipo]!, style: alnText(11.5, weight: FontWeight.w800, color: _cores[tipo]!)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chave = '${infra['key']}';
    final kpis = infra['kpis'] as Map?;
    final clientes = [for (final c in (infra['clientes'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)];
    final apps = [for (final a in (infra['apps'] as List? ?? const [])) Map<String, dynamic>.from(a as Map)];
    final estagio = kBuStages.any((s) => s.$1 == infra['estagio']) ? '${infra['estagio']}' : 'ideia';
    final semClasse = clientes.where((c) => !_tipos.containsKey(c['tipo']) || c['tipo'] == '').length;

    return Card(
      color: kAlnSurface,
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('${infra['nome']}', style: alnText(16, weight: FontWeight.w900))),
                if (chave.isEmpty)
                  Text(kBuStages.firstWhere((s) => s.$1 == estagio).$2, style: alnText(12.5, color: kAlnTextSec))
                else
                  DropdownButton<String>(
                    value: estagio,
                    underline: const SizedBox.shrink(),
                    dropdownColor: kAlnSurface,
                    style: alnText(13, weight: FontWeight.w700),
                    items: [for (final s in kBuStages) DropdownMenuItem(value: s.$1, child: Text(s.$2))],
                    onChanged: (v) {
                      if (v == null || v == estagio) return;
                      _mutar(context, ref, 'alinhamento:saveBuProfile', {'key': chave, 'stage': v, 'responsible': infra['responsavel'] ?? ''});
                    },
                  ),
              ],
            ),
            if (kpis != null) ...[
              const SizedBox(height: 6),
              Text(
                'Pagantes: ${kpis['clientesAtivos']} · Pilotos: ${kpis['emTeste'] ?? 0} · MRR: ${_dinheiro(kpis['mrr'])}',
                style: alnText(13.5, weight: FontWeight.w800),
              ),
            ],
            if (apps.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                [for (final a in apps) '${_apps[a['app']] ?? a['app']}: ${_status[a['status']] ?? 'status não definido'}'].join(' · '),
                style: alnText(11.5, color: kAlnTextSec),
              ),
            ],
            if (chave.isNotEmpty)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                shape: const Border(),
                collapsedShape: const Border(),
                title: Text(
                  'Clientes (${clientes.length})${semClasse > 0 ? ' · $semClasse sem classificação' : ''}',
                  style: alnText(12.5, weight: FontWeight.w700),
                ),
                children: [
                  if (clientes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text('Nenhum cliente no app.', style: alnText(12, color: kAlnTextSec)),
                    ),
                  for (final c in clientes) _cliente(context, ref, c),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _ClienteDialog extends StatefulWidget {
  final Map<String, dynamic> cliente;
  const _ClienteDialog({required this.cliente});

  @override
  State<_ClienteDialog> createState() => _ClienteDialogState();
}

class _ClienteDialogState extends State<_ClienteDialog> {
  late String _tipo = widget.cliente['manual'] == true ? '${widget.cliente['tipo']}' : '';
  late final _mensal = TextEditingController(
    text: widget.cliente['mensalidadeManual'] is num
        ? '${widget.cliente['mensalidadeManual']}'.replaceAll(RegExp(r'\.0$'), '').replaceAll('.', ',')
        : '',
  );

  @override
  void dispose() {
    _mensal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final automatico = _tipos['${widget.cliente['auto']}'] ?? 'Sem classificação';
    return AlertDialog(
      backgroundColor: kAlnSurface,
      title: Text('${widget.cliente['nome']}', style: alnText(17, weight: FontWeight.w800)),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _tipo,
              dropdownColor: kAlnSurface,
              style: alnText(14),
              decoration: const InputDecoration(labelText: 'Situação'),
              items: [
                DropdownMenuItem(value: '', child: Text('Automático ($automatico)')),
                for (final k in ['pagante', 'piloto', 'demo']) DropdownMenuItem(value: k, child: Text(_tipos[k]!)),
              ],
              onChanged: (v) => setState(() => _tipo = v ?? ''),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _mensal,
              keyboardType: TextInputType.number,
              style: alnText(14),
              decoration: const InputDecoration(labelText: 'Mensalidade (R\$), se for diferente da do app'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => Navigator.pop(context, {
            'tipo': _tipo,
            'mensalidade': num.tryParse(_mensal.text.trim().replaceAll('.', '').replaceAll(',', '.')),
          }),
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
