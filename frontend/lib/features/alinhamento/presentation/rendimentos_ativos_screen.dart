import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/alinhamento_repository.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show brl;
import 'package:flow_os/core/widgets/flow_error_view.dart';

const _kRaCiano = Color(0xFF06B6D4);
const _kRaMenta = Color(0xFF10B981);
const _kRaOuro = Color(0xFFF5C542);
const _kRaRoxo = Color(0xFF8B5CF6);

typedef _FaixaMeta = ({
  String id,
  String label,
  String sublabel,
  String emoji,
  Color cor,
});

const _kFaixas = <_FaixaMeta>[
  (id: 'big_money', label: 'Big Money', sublabel: 'R\$ 100k+', emoji: '👑', cor: _kRaOuro),
  (id: 'good_money', label: 'Good Money', sublabel: 'R\$ 10k+', emoji: '💎', cor: _kRaMenta),
  (id: 'base', label: 'Em Escala', sublabel: '< R\$ 10k', emoji: '🌱', cor: _kRaCiano),
];

_FaixaMeta _metaFaixa(String id) {
  return _kFaixas.firstWhere((f) => f.id == id, orElse: () => _kFaixas[1]);
}

/// Tela de Rendimentos Ativos — Receitas classificadas em Big Money (R$ 100k+) e Good Money (R$ 10k+).
class RendimentosAtivosScreen extends ConsumerStatefulWidget {
  const RendimentosAtivosScreen({super.key});

  @override
  ConsumerState<RendimentosAtivosScreen> createState() => _RendimentosAtivosScreenState();
}

class _RendimentosAtivosScreenState extends ConsumerState<RendimentosAtivosScreen> {
  String _filtroFaixa = 'todos';

  void _abrirDialogRendimento({RendimentoAtivoItem? item}) {
    showDialog<void>(
      context: context,
      builder: (_) => _DialogRendimentoAtivo(
        item: item,
        onSaved: () => ref.invalidate(rendimentosAtivosProvider),
      ),
    );
  }

  Future<void> _excluir(RendimentoAtivoItem item) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Excluir receita', style: alnText(16, weight: FontWeight.w800)),
        content: Text('Deseja remover "${item.nome}" dos seus rendimentos ativos?', style: alnText(13, color: kAlnTextSec)),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    await ref.read(alinhamentoRepositoryProvider).deleteRendimentoAtivo(item.id);
    ref.invalidate(rendimentosAtivosProvider);
  }

  @override
  Widget build(BuildContext context) {
    final asyncDados = ref.watch(rendimentosAtivosProvider);

    return AlnScaffold(
      navIndex: AlnBottomNav.financeiro,
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: _kRaOuro.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kRaOuro.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.rocket_launch_rounded, color: _kRaOuro, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Rendimentos Ativos · Receitas',
                style: alnText(18, weight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _kRaOuro,
                foregroundColor: const Color(0xFF1A1204),
              ),
              onPressed: () => _abrirDialogRendimento(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Nova Receita', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: _kRaOuro,
        onRefresh: () async => ref.invalidate(rendimentosAtivosProvider),
        child: asyncDados.when(
          loading: () => const Center(child: CircularProgressIndicator(color: _kRaOuro)),
          error: (e, _) => FlowErrorView(error: e, onRetry: () => ref.invalidate(rendimentosAtivosProvider)),
          data: (dados) {
            final filtrados = _filtroFaixa == 'todos'
                ? dados.rendimentos
                : dados.rendimentos.where((r) => r.faixa == _filtroFaixa).toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
              children: [
                _buildResumoKpis(dados),
                const SizedBox(height: 16),
                _buildFiltroFaixas(dados),
                const SizedBox(height: 16),
                if (filtrados.isEmpty)
                  _buildEmptyState()
                else
                  Wrap(
                    spacing: 14,
                    runSpacing: 14,
                    children: [
                      for (final item in filtrados)
                        _buildRendimentoCard(item),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildResumoKpis(RendimentosAtivosDados d) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _kpiCard('Receita Ativa / mês', brl(d.totalMensal), 'Capacidade atual de gerar caixa', _kRaCiano, Icons.payments_rounded),
        _kpiCard('Big Money (R\$ 100k+)', brl(d.totalBigMoney), '${d.qtdBigMoney} fonte(s) de alto impacto', _kRaOuro, Icons.workspace_premium_rounded),
        _kpiCard('Good Money (R\$ 10k+)', brl(d.totalGoodMoney), '${d.qtdGoodMoney} fonte(s) consistentes', _kRaMenta, Icons.diamond_outlined),
        _kpiCard('Potencial Mensal', brl(d.totalPotencial), 'Capacidade máxima projetada', _kRaRoxo, Icons.bolt_rounded),
      ],
    );
  }

  Widget _kpiCard(String label, String valor, String sub, Color cor, IconData icon) {
    return Container(
      width: 260,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: cor, size: 17),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: alnText(12, color: kAlnTextSec), overflow: TextOverflow.ellipsis)),
            ],
          ),
          const SizedBox(height: 8),
          Text(valor, style: alnText(20, weight: FontWeight.w900, color: cor)),
          const SizedBox(height: 3),
          Text(sub, style: alnText(11, color: kAlnTextSec.withValues(alpha: 0.8))),
        ],
      ),
    );
  }

  Widget _buildFiltroFaixas(RendimentosAtivosDados dados) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          label: Text('Todas (${dados.rendimentos.length})'),
          selected: _filtroFaixa == 'todos',
          selectedColor: _kRaCiano.withValues(alpha: 0.25),
          onSelected: (_) => setState(() => _filtroFaixa = 'todos'),
        ),
        for (final f in _kFaixas)
          ChoiceChip(
            label: Text('${f.emoji} ${f.label} (${f.sublabel}) · ${dados.rendimentos.where((r) => r.faixa == f.id).length}'),
            selected: _filtroFaixa == f.id,
            selectedColor: f.cor.withValues(alpha: 0.25),
            onSelected: (_) => setState(() => _filtroFaixa = f.id),
          ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        children: [
          const Text('🚀', style: TextStyle(fontSize: 36)),
          const SizedBox(height: 12),
          Text('Nenhuma fonte de rendimento ativo cadastrada', style: alnText(15, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
            'Mapeie suas receitas e classifique o que é Big Money (R\$ 100k+) e Good Money (R\$ 10k+).',
            textAlign: TextAlign.center,
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _kRaOuro, foregroundColor: const Color(0xFF1A1204)),
            onPressed: () => _abrirDialogRendimento(),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Adicionar Primeira Receita', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Widget _buildRendimentoCard(RendimentoAtivoItem item) {
    final faixa = _metaFaixa(item.faixa);
    return Container(
      width: 340,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: item.status == 'pausado' ? kAlnBorder : faixa.cor.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(faixa.emoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.nome,
                      style: alnText(15, weight: FontWeight.w800, color: item.status == 'pausado' ? kAlnTextSec : Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text('${faixa.label} (${faixa.sublabel})', style: alnText(11, weight: FontWeight.w800, color: faixa.cor)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Editar',
                icon: const Icon(Icons.edit_outlined, size: 18, color: kAlnTextSec),
                onPressed: () => _abrirDialogRendimento(item: item),
              ),
              IconButton(
                tooltip: 'Excluir',
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                onPressed: () => _excluir(item),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Receita Mensal', style: alnText(10.5, color: kAlnTextSec)),
                    Text(brl(item.valorMensal), style: alnText(16, weight: FontWeight.w900, color: faixa.cor)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Potencial / Meta', style: alnText(10.5, color: kAlnTextSec)),
                    Text(
                      item.potencialMensal > 0 ? brl(item.potencialMensal) : '—',
                      style: alnText(15, weight: FontWeight.w800, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _tag(item.categoria, _kRaCiano),
              if (item.habilidadeChave != null && item.habilidadeChave!.isNotEmpty)
                _tag(item.habilidadeChave!, _kRaRoxo),
              _tag(
                item.status == 'ativo'
                    ? 'Ativo'
                    : (item.status == 'em_escala' ? 'Em Escala' : 'Pausado'),
                item.status == 'pausado' ? Colors.grey : _kRaMenta,
              ),
            ],
          ),
          if (item.observacoes != null && item.observacoes!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(item.observacoes!, style: alnText(11.5, color: kAlnTextSec), maxLines: 2, overflow: TextOverflow.ellipsis),
          ],
        ],
      ),
    );
  }

  Widget _tag(String text, Color cor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
      ),
      child: Text(text, style: alnText(10.5, weight: FontWeight.w700, color: cor)),
    );
  }
}

class _DialogRendimentoAtivo extends ConsumerStatefulWidget {
  final RendimentoAtivoItem? item;
  final VoidCallback onSaved;

  const _DialogRendimentoAtivo({this.item, required this.onSaved});

  @override
  ConsumerState<_DialogRendimentoAtivo> createState() => _DialogRendimentoAtivoState();
}

class _DialogRendimentoAtivoState extends ConsumerState<_DialogRendimentoAtivo> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomeCtrl;
  late final TextEditingController _valorCtrl;
  late final TextEditingController _potencialCtrl;
  late final TextEditingController _categoriaCtrl;
  late final TextEditingController _habilidadeCtrl;
  late final TextEditingController _obsCtrl;
  late String _faixa;
  late String _status;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    final r = widget.item;
    _nomeCtrl = TextEditingController(text: r?.nome ?? '');
    _valorCtrl = TextEditingController(text: r != null ? r.valorMensal.toStringAsFixed(2) : '');
    _potencialCtrl = TextEditingController(text: r != null && r.potencialMensal > 0 ? r.potencialMensal.toStringAsFixed(2) : '');
    _categoriaCtrl = TextEditingController(text: r?.categoria ?? 'SaaS / Produto Digital');
    _habilidadeCtrl = TextEditingController(text: r?.habilidadeChave ?? '');
    _obsCtrl = TextEditingController(text: r?.observacoes ?? '');
    _faixa = r?.faixa ?? 'good_money';
    _status = r?.status ?? 'ativo';
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _valorCtrl.dispose();
    _potencialCtrl.dispose();
    _categoriaCtrl.dispose();
    _habilidadeCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  double _parseNum(String s) => double.tryParse(s.trim().replaceAll(',', '.')) ?? 0;

  void _atualizarFaixaAutomatica(String val) {
    final v = _parseNum(val);
    if (v >= 100000) {
      setState(() => _faixa = 'big_money');
    } else if (v >= 10000) {
      setState(() => _faixa = 'good_money');
    }
  }

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _salvando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).saveRendimentoAtivo({
        if (widget.item != null) 'id': widget.item!.id,
        'nome': _nomeCtrl.text.trim(),
        'faixa': _faixa,
        'valorMensal': _parseNum(_valorCtrl.text),
        'potencialMensal': _parseNum(_potencialCtrl.text),
        'categoria': _categoriaCtrl.text.trim(),
        'habilidadeChave': _habilidadeCtrl.text.trim(),
        'status': _status,
        'observacoes': _obsCtrl.text.trim(),
      });
      widget.onSaved();
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: kAlnSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: _kRaOuro, width: 1.2),
      ),
      title: Text(
        widget.item == null ? 'Nova Fonte de Rendimento Ativo' : 'Editar Rendimento Ativo',
        style: alnText(16, weight: FontWeight.w900),
      ),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nomeCtrl,
                  decoration: const InputDecoration(labelText: 'Nome da Receita / Projeto *', hintText: 'Ex: FlowOS SaaS, Consultoria High-Ticket...'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _faixa,
                  decoration: const InputDecoration(labelText: 'Classificação de Dinheiro'),
                  items: [
                    for (final f in _kFaixas)
                      DropdownMenuItem(value: f.id, child: Text('${f.emoji} ${f.label} (${f.sublabel})')),
                  ],
                  onChanged: (v) => setState(() => _faixa = v ?? 'good_money'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _valorCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Receita Mensal (R\$)'),
                        onChanged: _atualizarFaixaAutomatica,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _potencialCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Potencial / Meta (R\$)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _categoriaCtrl,
                        decoration: const InputDecoration(labelText: 'Modelo / Categoria'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _status,
                        decoration: const InputDecoration(labelText: 'Status'),
                        items: const [
                          DropdownMenuItem(value: 'ativo', child: Text('Ativo')),
                          DropdownMenuItem(value: 'em_escala', child: Text('Em Escala')),
                          DropdownMenuItem(value: 'pausado', child: Text('Pausado')),
                        ],
                        onChanged: (v) => setState(() => _status = v ?? 'ativo'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _habilidadeCtrl,
                  decoration: const InputDecoration(labelText: 'Habilidade de Alto Valor (opcional)'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _obsCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Observações (opcional)'),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _kRaOuro, foregroundColor: const Color(0xFF1A1204)),
          onPressed: _salvando ? null : _salvar,
          child: Text(_salvando ? 'Salvando...' : 'Salvar', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}
