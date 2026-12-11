import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/alinhamento_repository.dart';
import '../data/zona_hub.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart';
import 'piramide_screen.dart' show brl;
import 'services/planner_financeiro_pdf_service.dart';
import 'widgets/planner_investimentos_card.dart';
import 'widgets/planner_mes_seletor_barra.dart';

const _kInvMenta = Color(0xFF10B981);
const _kInvCiano = Color(0xFF06B6D4);
const _kInvOuro = Color(0xFFF5C542);
const _kInvRoxo = Color(0xFF8B5CF6);
const _kInvLaranja = Color(0xFFF97316);

typedef _CategoriaAtivoMeta = ({
  String id,
  String label,
  String emoji,
  Color cor,
});

const _kCategoriasAtivos = <_CategoriaAtivoMeta>[
  (id: 'cdb', label: 'CDB / LCI / LCA', emoji: '💳', cor: Color(0xFF38BDF8)),
  (id: 'renda_fixa', label: 'Renda Fixa / Tesouro', emoji: '🏛️', cor: _kInvOuro),
  (id: 'fundos_imobiliarios', label: 'Fundos Imobiliários', emoji: '🏢', cor: _kInvMenta),
  (id: 'dividendos', label: 'Dividendos', emoji: '📈', cor: _kInvCiano),
  (id: 'royalties', label: 'Royalties', emoji: '👑', cor: _kInvRoxo),
  (id: 'negocios_automatizados', label: 'Negócios Automatizados', emoji: '⚙️', cor: _kInvLaranja),
];

_CategoriaAtivoMeta _metaCategoria(String id) {
  return _kCategoriasAtivos.firstWhere(
    (c) => c.id == id,
    orElse: () => _kCategoriasAtivos.first,
  );
}

/// Tela de Investimentos — Gestão de Ativos Geradores de Caixa.
class InvestimentosScreen extends ConsumerStatefulWidget {
  const InvestimentosScreen({super.key});

  @override
  ConsumerState<InvestimentosScreen> createState() => _InvestimentosScreenState();
}

class _InvestimentosScreenState extends ConsumerState<InvestimentosScreen> {
  String _filtroCategoria = 'todos';
  int _aba = 0; // 0 = Carteira & Ativos, 1 = Aportes do Mês

  void _abrirDialogAtivo({AtivoCaixaItem? ativo}) {
    showDialog<void>(
      context: context,
      builder: (_) => _DialogAtivoCaixa(
        ativo: ativo,
        onSaved: () {
          ref.invalidate(ativosCaixaProvider);
          ref.invalidate(modeloDinheiroProvider);
        },
      ),
    );
  }

  Future<void> _excluirAtivo(AtivoCaixaItem ativo) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kAlnSurface,
        title: Text('Excluir ativo', style: alnText(16, weight: FontWeight.w800)),
        content: Text('Deseja remover "${ativo.nome}" dos seus ativos geradores de caixa?', style: alnText(13, color: kAlnTextSec)),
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
    await ref.read(alinhamentoRepositoryProvider).deleteAtivoCaixa(ativo.id);
    ref.invalidate(ativosCaixaProvider);
    ref.invalidate(modeloDinheiroProvider);
  }

  @override
  Widget build(BuildContext context) {
    final asyncDados = ref.watch(ativosCaixaProvider);
    final asyncPlanner = ref.watch(plannerFinanceiroProvider);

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
                color: _kInvMenta.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kInvMenta.withValues(alpha: 0.3)),
              ),
              child: const Icon(Icons.trending_up_rounded, color: _kInvMenta, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Investimentos & Aportes',
                style: alnText(18, weight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (asyncPlanner.hasValue)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: _kInvRoxo,
                  side: BorderSide(color: _kInvRoxo.withValues(alpha: 0.45)),
                ),
                onPressed: () => PlannerFinanceiroPdfService.gerarRelatorioInvestimentos(context, ref),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
                label: const Text('PDF Aportes', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _kInvMenta,
                foregroundColor: const Color(0xFF041812),
              ),
              onPressed: () => _abrirDialogAtivo(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Novo Ativo', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: _kInvMenta,
        onRefresh: () async {
          ref.invalidate(ativosCaixaProvider);
          ref.invalidate(plannerFinanceiroProvider);
        },
        child: asyncDados.when(
          loading: () => const Center(child: CircularProgressIndicator(color: _kInvMenta)),
          error: (e, _) => Center(
            child: Text('Erro ao carregar investimentos: $e', style: alnText(13, color: Colors.redAccent)),
          ),
          data: (dados) {
            final filtrados = _filtroCategoria == 'todos'
                ? dados.ativos
                : dados.ativos.where((a) => a.categoria == _filtroCategoria).toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
              children: [
                const PlannerMesSeletorBarra(),
                const SizedBox(height: 16),
                _buildResumoKpis(dados, asyncPlanner.value),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _abaChip(0, '🏦 Carteira & Ativos (${dados.ativos.length})', _kInvMenta),
                    _abaChip(
                      1,
                      '💎 Aportes do Mês (${asyncPlanner.value?.investimentos.itens.length ?? 0})',
                      _kInvRoxo,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_aba == 0) ...[
                  _buildFiltroCategorias(dados),
                  const SizedBox(height: 16),
                  if (filtrados.isEmpty)
                    _buildEmptyState()
                  else
                    Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: [
                        for (final ativo in filtrados)
                          _buildAtivoCard(ativo),
                      ],
                    ),
                ] else
                  asyncPlanner.when(
                    loading: () => Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: kAlnSurface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: kAlnBorder),
                      ),
                      child: const Center(child: CircularProgressIndicator(color: _kInvRoxo)),
                    ),
                    error: (e, _) => Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: kAlnSurface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                      ),
                      child: Text('Erro ao carregar aportes do mês: $e', style: alnText(13, color: Colors.redAccent)),
                    ),
                    data: (p) => PlannerInvestimentosCard(planner: p),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _abaChip(int idx, String label, Color cor) {
    final active = _aba == idx;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() => _aba = idx),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: active ? cor.withValues(alpha: 0.18) : kAlnSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? cor : kAlnBorder),
        ),
        child: Text(
          label,
          style: alnText(12.5, weight: FontWeight.w700, color: active ? cor : kAlnTextSec),
        ),
      ),
    );
  }

  Widget _buildResumoKpis(AtivosCaixaDados d, PlannerFinanceiro? planner) {
    final aportadoMes = planner?.investimentos.totalInvestidoNaConta ?? 0;
    final planejadoMes = planner?.investimentos.totalMes ?? 0;
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _kpiCard('Total Investido', brl(d.totalInvestido), '${d.quantidade} ativo(s) na carteira', _kInvCiano, Icons.account_balance_wallet_rounded),
        _kpiCard('Renda Passiva / mês', brl(d.rendaMensalTotal), 'Fluxo mensal dos ativos', _kInvMenta, Icons.all_inclusive_rounded),
        _kpiCard('Yield Médio Anual', '${d.yieldAnualMedio.toStringAsFixed(2)}% a.a.', 'Retorno médio da carteira', _kInvOuro, Icons.percent_rounded),
        _kpiCard('Aportado no Mês', brl(aportadoMes), 'Planejado: ${brl(planejadoMes)}', _kInvRoxo, Icons.diamond_outlined),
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

  Widget _buildFiltroCategorias(AtivosCaixaDados dados) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          label: Text('Todos (${dados.ativos.length})'),
          selected: _filtroCategoria == 'todos',
          selectedColor: _kInvMenta.withValues(alpha: 0.25),
          onSelected: (_) => setState(() => _filtroCategoria = 'todos'),
        ),
        for (final cat in _kCategoriasAtivos)
          ChoiceChip(
            label: Text('${cat.emoji} ${cat.label} (${dados.ativos.where((a) => a.categoria == cat.id).length})'),
            selected: _filtroCategoria == cat.id,
            selectedColor: cat.cor.withValues(alpha: 0.25),
            onSelected: (_) => setState(() => _filtroCategoria = cat.id),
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
          const Text('🌳', style: TextStyle(fontSize: 36)),
          const SizedBox(height: 12),
          Text('Nenhum ativo gerador de caixa nesta categoria', style: alnText(15, weight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(
            'Cadastre Fundos Imobiliários, Dividendos, Renda Fixa / Tesouro, Royalties ou Negócios Automatizados.',
            textAlign: TextAlign.center,
            style: alnText(12, color: kAlnTextSec),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _kInvMenta, foregroundColor: const Color(0xFF041812)),
            onPressed: () => _abrirDialogAtivo(),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Adicionar Primeiro Ativo', style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Widget _buildAtivoCard(AtivoCaixaItem ativo) {
    final meta = _metaCategoria(ativo.categoria);
    final yieldAa = ativo.valorInvestido > 0
        ? ((ativo.rendaMensal * 12) / ativo.valorInvestido) * 100
        : ativo.taxaAnualPct;

    return Container(
      width: 340,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: ativo.ativo ? meta.cor.withValues(alpha: 0.4) : kAlnBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(meta.emoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ativo.nome,
                      style: alnText(15, weight: FontWeight.w800, color: ativo.ativo ? Colors.white : kAlnTextSec),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(meta.label, style: alnText(11, weight: FontWeight.w700, color: meta.cor)),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Editar',
                icon: const Icon(Icons.edit_outlined, size: 18, color: kAlnTextSec),
                onPressed: () => _abrirDialogAtivo(ativo: ativo),
              ),
              IconButton(
                tooltip: 'Excluir',
                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                onPressed: () => _excluirAtivo(ativo),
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
                    Text('Valor Investido', style: alnText(10.5, color: kAlnTextSec)),
                    Text(brl(ativo.valorInvestido), style: alnText(15, weight: FontWeight.w900, color: Colors.white)),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Renda Mensal', style: alnText(10.5, color: kAlnTextSec)),
                    Text(brl(ativo.rendaMensal), style: alnText(15, weight: FontWeight.w900, color: _kInvMenta)),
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
              _tag('Yield ${yieldAa.toStringAsFixed(2)}% a.a.', _kInvOuro),
              if (ativo.instituicao != null && ativo.instituicao!.isNotEmpty)
                _tag(ativo.instituicao!, _kInvCiano),
              if (!ativo.ativo)
                _tag('Inativo', Colors.grey),
            ],
          ),
          if (ativo.observacoes != null && ativo.observacoes!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(ativo.observacoes!, style: alnText(11.5, color: kAlnTextSec), maxLines: 2, overflow: TextOverflow.ellipsis),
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

class _DialogAtivoCaixa extends ConsumerStatefulWidget {
  final AtivoCaixaItem? ativo;
  final VoidCallback onSaved;

  const _DialogAtivoCaixa({this.ativo, required this.onSaved});

  @override
  ConsumerState<_DialogAtivoCaixa> createState() => _DialogAtivoCaixaState();
}

class _DialogAtivoCaixaState extends ConsumerState<_DialogAtivoCaixa> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nomeCtrl;
  late final TextEditingController _valorCtrl;
  late final TextEditingController _rendaCtrl;
  late final TextEditingController _instituicaoCtrl;
  late final TextEditingController _obsCtrl;
  late String _categoria;
  bool _ativo = true;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    final a = widget.ativo;
    _nomeCtrl = TextEditingController(text: a?.nome ?? '');
    _valorCtrl = TextEditingController(text: a != null ? a.valorInvestido.toStringAsFixed(2) : '');
    _rendaCtrl = TextEditingController(text: a != null ? a.rendaMensal.toStringAsFixed(2) : '');
    _instituicaoCtrl = TextEditingController(text: a?.instituicao ?? '');
    _obsCtrl = TextEditingController(text: a?.observacoes ?? '');
    _categoria = a?.categoria ?? 'fundos_imobiliarios';
    _ativo = a?.ativo ?? true;
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _valorCtrl.dispose();
    _rendaCtrl.dispose();
    _instituicaoCtrl.dispose();
    _obsCtrl.dispose();
    super.dispose();
  }

  double _parseNum(String s) => double.tryParse(s.trim().replaceAll(',', '.')) ?? 0;

  Future<void> _salvar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _salvando = true);
    try {
      await ref.read(alinhamentoRepositoryProvider).saveAtivoCaixa({
        if (widget.ativo != null) 'id': widget.ativo!.id,
        'nome': _nomeCtrl.text.trim(),
        'categoria': _categoria,
        'valorInvestido': _parseNum(_valorCtrl.text),
        'rendaMensal': _parseNum(_rendaCtrl.text),
        'instituicao': _instituicaoCtrl.text.trim(),
        'observacoes': _obsCtrl.text.trim(),
        'ativo': _ativo,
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
        side: const BorderSide(color: _kInvMenta, width: 1.2),
      ),
      title: Text(
        widget.ativo == null ? 'Novo Ativo Gerador de Caixa' : 'Editar Ativo',
        style: alnText(16, weight: FontWeight.w900),
      ),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nomeCtrl,
                  decoration: const InputDecoration(labelText: 'Nome / Ticker do Ativo *', hintText: 'Ex: HGLG11, Tesouro Selic, SaaS...'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Informe o nome' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _categoria,
                  decoration: const InputDecoration(labelText: 'Categoria'),
                  items: [
                    for (final c in _kCategoriasAtivos)
                      DropdownMenuItem(value: c.id, child: Text('${c.emoji} ${c.label}')),
                  ],
                  onChanged: (v) => setState(() => _categoria = v ?? 'fundos_imobiliarios'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _valorCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Valor Investido (R\$)'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _rendaCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Renda Mensal (R\$)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _instituicaoCtrl,
                  decoration: const InputDecoration(labelText: 'Corretora / Plataforma (opcional)'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _obsCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Observações (opcional)'),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Ativo em operação', style: alnText(13)),
                  value: _ativo,
                  onChanged: (v) => setState(() => _ativo = v),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _kInvMenta, foregroundColor: const Color(0xFF041812)),
          onPressed: _salvando ? null : _salvar,
          child: Text(_salvando ? 'Salvando...' : 'Salvar', style: const TextStyle(fontWeight: FontWeight.w800)),
        ),
      ],
    );
  }
}
