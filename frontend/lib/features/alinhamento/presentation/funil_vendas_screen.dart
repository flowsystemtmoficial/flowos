import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/convex_client.dart';
import '../data/funil_vendas.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'infra_workspace_config.dart';

const kFunilEmpresaRota = '/alinhamento/operacao/empresa/funil-de-vendas';
const kFunilStatusCores = {'rascunho': Color(0xFF94A3B8), 'rodando': Color(0xFF10B981), 'encerrado': Color(0xFF38BDF8)};

String funilDinheiro(double v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

void _erro(ScaffoldMessengerState msg, Object e) => msg.showSnackBar(
    SnackBar(backgroundColor: Colors.redAccent, content: Text('Não foi possível: ${'$e'.replaceFirst('Exception: ', '')}')));

/// Lista de funis. Sem [infra], é a da Empresa (todos); com [estrategias], a tela de Estratégias.
class FunilVendasScreen extends ConsumerStatefulWidget {
  final InfraWorkspaceConfig? infra;
  final bool estrategias;
  const FunilVendasScreen({super.key, this.infra, this.estrategias = false});

  @override
  ConsumerState<FunilVendasScreen> createState() => _FunilVendasScreenState();
}

class _FunilVendasScreenState extends ConsumerState<FunilVendasScreen> {
  String? _filtroInfra;
  String? _filtroStatus;

  String get _base => widget.infra == null ? kFunilEmpresaRota : '${widget.infra!.basePath}/funil-de-vendas';

  String _nomeInfra(String key) {
    final cfg = InfraWorkspaceConfig.byKey(key);
    return cfg == null ? 'Sem infra' : infraDisplayName(ref, cfg);
  }

  Future<void> _novo(List<Funil> modelos, {String? estrategia}) async {
    final r = await showDialog<Funil>(
      context: context,
      builder: (_) => _NovoFunilDialog(modelos: modelos, inicial: estrategia, infraFixa: widget.infra?.key),
    );
    if (r == null || !mounted) return;
    final msg = ScaffoldMessenger.of(context);
    try {
      final id = await salvarFunil(ref.read(convexClientProvider), r);
      ref.invalidate(funisProvider);
      if (mounted) context.go('$_base/$id');
    } catch (e) {
      _erro(msg, e);
    }
  }

  Future<void> _excluirModelo(Funil m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Excluir a estratégia "${m.nome}"?', style: alnText(16, weight: FontWeight.w800)),
        content: Text('Os funis criados com ela continuam.', style: alnText(13, color: kAlnTextSec)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Excluir')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final msg = ScaffoldMessenger.of(context);
    try {
      await ref.read(convexClientProvider).mutation('alinhamento:deleteFunil', {'id': m.id});
      ref.invalidate(funisProvider);
    } catch (e) {
      _erro(msg, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final infra = widget.infra;
    return AlnScaffold(
      navIndex: infra == null ? AlnBottomNav.operacao : AlnBottomNav.infraIa,
      body: ref.watch(funisProvider).when(
            loading: () => const Center(child: CircularProgressIndicator(color: kAlnPrimary)),
            error: (_, _) => Center(
              child: TextButton(onPressed: () => ref.invalidate(funisProvider), child: const Text('Não carregou. Tentar de novo')),
            ),
            data: (todos) {
              final modelos = [for (final f in todos) if (f.modelo) f];
              final funis = [for (final f in todos) if (!f.modelo && (infra == null || f.infra == infra.key)) f];
              return ListView(
                padding: const EdgeInsets.all(20),
                children: widget.estrategias ? _estrategias(modelos) : _lista(funis, modelos),
              );
            },
          ),
    );
  }

  Widget _cabecalho(String titulo, String apoio, List<Widget> acoes) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titulo, style: alnText(20, weight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(apoio, style: alnText(12, color: kAlnTextSec)),
            ]),
            Wrap(spacing: 8, runSpacing: 8, children: acoes),
          ],
        ),
      );

  List<Widget> _lista(List<Funil> funis, List<Funil> modelos) {
    final infra = widget.infra;
    final visiveis = [
      for (final f in funis)
        if ((_filtroInfra == null || f.infra == _filtroInfra) && (_filtroStatus == null || f.status == _filtroStatus)) f,
    ];
    double soma(double Function(Funil) v) => visiveis.fold(0, (a, f) => a + v(f));
    return [
      _cabecalho(
        infra == null ? 'Funil de Vendas' : '${_nomeInfra(infra.key)} · Funil de Vendas',
        infra == null ? 'Todos os funis, de todas as infraestruturas.' : 'Funis ligados a esta infraestrutura.',
        [
          if (infra == null)
            OutlinedButton.icon(
              onPressed: () => context.go('$kFunilEmpresaRota/estrategias'),
              icon: const Icon(Icons.auto_stories_rounded, size: 18),
              label: const Text('Estratégias'),
            ),
          FilledButton.icon(onPressed: () => _novo(modelos), icon: const Icon(Icons.add_rounded), label: const Text('Novo funil')),
        ],
      ),
      if (funis.isNotEmpty) ...[
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (infra == null)
            for (final c in InfraWorkspaceConfig.generated)
              FilterChip(
                label: Text(_nomeInfra(c.key)),
                selected: _filtroInfra == c.key,
                onSelected: (s) => setState(() => _filtroInfra = s ? c.key : null),
              ),
          for (final s in kFunilStatus.entries)
            FilterChip(
              label: Text(s.value),
              selected: _filtroStatus == s.key,
              onSelected: (v) => setState(() => _filtroStatus = v ? s.key : null),
            ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 10, runSpacing: 10, children: [
          FunilIndicador('Vendas (real / meta)', '${soma((f) => f.vendasReais).round()} / ${soma((f) => f.vendas).round()}'),
          FunilIndicador('Receita real', funilDinheiro(soma((f) => f.receitaReal))),
          FunilIndicador('Receita meta', funilDinheiro(soma((f) => f.receitaMeta))),
          FunilIndicador('Investido', funilDinheiro(soma((f) => f.investimentoReal))),
        ]),
        const SizedBox(height: 16),
      ],
      if (visiveis.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Text(
            funis.isEmpty ? 'Nenhum funil ainda. Comece por "Novo funil".' : 'Nenhum funil com esse filtro.',
            textAlign: TextAlign.center,
            style: alnText(13, color: kAlnTextSec),
          ),
        ),
      for (final f in visiveis) _card(f),
    ];
  }

  Widget _card(Funil f) {
    final estrategia = estrategiaPorKey(f.estrategia);
    final cor = estrategia?.cor ?? kAlnPrimary;
    final gargalo = f.gargalo;
    return Card(
      color: kAlnSurface,
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        onTap: () => context.go('$_base/${f.id}'),
        leading: Icon(estrategia?.icon ?? Icons.filter_alt_rounded, color: cor),
        title: Text(f.nome, style: alnText(14.5, weight: FontWeight.w800)),
        subtitle: Text(
          [
            estrategia?.nome ?? 'Personalizada',
            if (widget.infra == null) _nomeInfra(f.infra),
            '${f.vendasReais.round()}/${f.vendas.round()} vendas',
            if (f.dataD.isNotEmpty) 'Dia D ${dataLonga(DateTime.parse(f.dataD))}',
            if (gargalo != null) '⚠ gargalo em ${f.etapas[gargalo].nome}',
          ].join(' · '),
          style: alnText(11.5, color: kAlnTextSec),
        ),
        trailing: Text(kFunilStatus[f.status]!, style: alnText(11.5, weight: FontWeight.w800, color: kFunilStatusCores[f.status]!)),
      ),
    );
  }

  List<Widget> _estrategias(List<Funil> modelos) => [
        _cabecalho('Estratégias', 'Escolha um modelo para criar o funil, ou monte a sua estratégia.', [
          OutlinedButton.icon(
            onPressed: () => _novo(modelos, estrategia: 'custom'),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Criar do zero'),
          ),
        ]),
        Wrap(spacing: 12, runSpacing: 12, children: [
          for (final e in kFunilEstrategias)
            _modelo(
              icon: e.icon,
              cor: e.cor,
              nome: e.nome,
              descricao: e.descricao,
              etapas: [for (final s in e.etapas()) s.nome],
              onCriar: () => _novo(modelos, estrategia: e.key),
            ),
        ]),
        if (modelos.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('Minhas estratégias', style: alnText(15, weight: FontWeight.w900)),
          const SizedBox(height: 10),
          Wrap(spacing: 12, runSpacing: 12, children: [
            for (final m in modelos)
              _modelo(
                icon: Icons.bookmark_rounded,
                cor: kAlnGold,
                nome: m.nome,
                descricao: m.descricao,
                etapas: [for (final s in m.etapas) s.nome],
                onCriar: () => _novo(modelos, estrategia: m.id),
                onEditar: () => context.go('$kFunilEmpresaRota/${m.id}'),
                onExcluir: () => _excluirModelo(m),
              ),
          ]),
        ],
      ];

  Widget _modelo({
    required IconData icon,
    required Color cor,
    required String nome,
    required String descricao,
    required List<String> etapas,
    required VoidCallback onCriar,
    VoidCallback? onEditar,
    VoidCallback? onExcluir,
  }) =>
      Container(
        width: 340,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(14), border: Border.all(color: kAlnBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: cor),
            const SizedBox(width: 8),
            Expanded(child: Text(nome, style: alnText(15, weight: FontWeight.w900))),
            if (onEditar != null) IconButton(onPressed: onEditar, icon: const Icon(Icons.edit_outlined, size: 18), tooltip: 'Editar'),
            if (onExcluir != null)
              IconButton(onPressed: onExcluir, icon: const Icon(Icons.delete_outline_rounded, size: 18), tooltip: 'Excluir'),
          ]),
          if (descricao.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(descricao, style: alnText(12, color: kAlnTextSec)),
          ],
          const SizedBox(height: 10),
          Text(etapas.join(' → '), style: alnText(11.5, weight: FontWeight.w700, color: cor)),
          const SizedBox(height: 12),
          FilledButton(onPressed: onCriar, child: const Text('Criar funil')),
        ]),
      );
}

/// Número em destaque (usado na lista e no detalhe).
class FunilIndicador extends StatelessWidget {
  final String rotulo;
  final String valor;
  const FunilIndicador(this.rotulo, this.valor, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: kAlnSurface, borderRadius: BorderRadius.circular(12), border: Border.all(color: kAlnBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(rotulo, style: alnText(11, color: kAlnTextSec)),
          const SizedBox(height: 2),
          Text(valor, style: alnText(15, weight: FontWeight.w900)),
        ]),
      );
}

class _NovoFunilDialog extends ConsumerStatefulWidget {
  final List<Funil> modelos;

  /// Chave da estratégia pronta, id de uma estratégia própria ou `custom`.
  final String? inicial;
  final String? infraFixa;
  const _NovoFunilDialog({required this.modelos, this.inicial, this.infraFixa});

  @override
  ConsumerState<_NovoFunilDialog> createState() => _NovoFunilDialogState();
}

class _NovoFunilDialogState extends ConsumerState<_NovoFunilDialog> {
  final _nome = TextEditingController();
  late String _estrategia = widget.inicial ?? kFunilEstrategias.first.key;
  late String _infra = widget.infraFixa ?? '';
  DateTime? _dataD;

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  void _criar() {
    final pronta = estrategiaPorKey(_estrategia);
    final modelo = widget.modelos.where((m) => m.id == _estrategia).firstOrNull;
    final nome = _nome.text.trim().isEmpty ? pronta?.nome ?? modelo?.nome ?? 'Novo funil' : _nome.text.trim();
    final funil = modelo != null
        ? modelo.copia(nome: nome, infra: _infra)
        : Funil(
            nome: nome,
            infra: _infra,
            estrategia: pronta?.key ?? 'custom',
            descricao: pronta?.descricao ?? '',
            etapas: pronta?.etapas() ?? [FunilEtapa(nome: 'Primeira etapa')],
          );
    final d = _dataD;
    if (d != null) funil.dataD = d.toIso8601String().substring(0, 10);
    Navigator.pop(context, funil);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Novo funil', style: alnText(17, weight: FontWeight.w800)),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            DropdownButtonFormField<String>(
              initialValue: _estrategia,
              isExpanded: true,
              dropdownColor: kAlnSurface,
              style: alnText(14),
              decoration: const InputDecoration(labelText: 'Estratégia'),
              items: [
                for (final e in kFunilEstrategias) DropdownMenuItem(value: e.key, child: Text(e.nome)),
                for (final m in widget.modelos) DropdownMenuItem(value: m.id, child: Text('★ ${m.nome}')),
                const DropdownMenuItem(value: 'custom', child: Text('Do zero')),
              ],
              onChanged: (v) => setState(() => _estrategia = v ?? _estrategia),
            ),
            const SizedBox(height: 10),
            TextField(controller: _nome, style: alnText(14), decoration: const InputDecoration(labelText: 'Nome (opcional)')),
            const SizedBox(height: 10),
            if (widget.infraFixa == null)
              DropdownButtonFormField<String>(
                initialValue: _infra,
                isExpanded: true,
                dropdownColor: kAlnSurface,
                style: alnText(14),
                decoration: const InputDecoration(labelText: 'Infraestrutura'),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Nenhuma por enquanto')),
                  for (final c in InfraWorkspaceConfig.generated)
                    DropdownMenuItem(value: c.key, child: Text(infraDisplayName(ref, c))),
                ],
                onChanged: (v) => setState(() => _infra = v ?? ''),
              ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _dataD ?? DateTime.now().add(const Duration(days: 14)),
                  firstDate: DateTime(2025),
                  lastDate: DateTime(2035),
                );
                if (d != null && mounted) setState(() => _dataD = d);
              },
              icon: const Icon(Icons.event_rounded, size: 18),
              label: Text(_dataD == null ? 'Dia D (opcional)' : 'Dia D: ${dataLonga(_dataD!)}'),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: _criar, child: const Text('Criar')),
        ],
      );
}
