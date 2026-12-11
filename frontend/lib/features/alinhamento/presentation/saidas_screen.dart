import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../financeiro/data/financeiro_repository.dart';
import '../../financeiro/data/saida.dart';
import '../../financeiro/presentation/financeiro_theme.dart';
import '../../financeiro/presentation/widgets/pagamento_sheet.dart';
import '../data/alinhamento_repository.dart';
import '../data/zona_hub.dart';
import 'aln_page_widgets.dart';
import 'alinhamento_theme.dart' hide dataLonga, statusColor;
import 'widgets/planner_mes_seletor_barra.dart';
import 'widgets/planner_saida_detalhes_dialog.dart' show showDialogDetalhesSaida;
import 'widgets/planner_saida_dialog.dart' show showDialogEditarSaida;
import 'widgets/widget_financeiro_iphone_dialog.dart';

const _kSaiRosa = Color(0xFFF43F5E);
const _kSaiMenta = Color(0xFF10B981);
const _kSaiAgua = Color(0xFF06B6D4);

enum _Filtro {
  todas('Todas'),
  aPagar('A pagar'),
  atrasadas('Atrasadas'),
  pagas('Pagas no mês'),
  parceladas('Parceladas'),
  cartao('No cartão'),
  quitadas('Quitadas');

  final String label;
  const _Filtro(this.label);
}

enum _FaixaValor {
  todos('Todos os valores'),
  ate50('Até R\$ 50'),
  de50a200('R\$ 50 – 200'),
  acima200('Acima de R\$ 200');

  final String label;
  const _FaixaValor(this.label);
}

enum _Ordenacao {
  vencimento('Vencimento'),
  maiorGasto('Maior gasto'),
  menorGasto('Menor gasto'),
  nome('Nome (A–Z)');

  final String label;
  const _Ordenacao(this.label);
}

typedef _SubcategoriaTotal = ({String subcategoria, String categoria, double total, int count});

/// Tela unificada de Contas, Saídas e Parcelamentos do Mês dentro do Financeiro.
class SaidasScreen extends ConsumerStatefulWidget {
  const SaidasScreen({super.key});

  @override
  ConsumerState<SaidasScreen> createState() => _SaidasScreenState();
}

class _SaidasScreenState extends ConsumerState<SaidasScreen> {
  _Filtro _filtro = _Filtro.todas;
  _FaixaValor _faixaValor = _FaixaValor.todos;
  _Ordenacao _ordenacao = _Ordenacao.vencimento;
  String _busca = '';
  String? _categoria;
  String? _subcategoria;
  final Set<String> _secoesFechadas = {
    'Atrasadas',
    'Este mês',
    'Próximos vencimentos',
    'Quitadas',
  };
  final TextEditingController _buscaCtrl = TextEditingController();

  @override
  void dispose() {
    _buscaCtrl.dispose();
    super.dispose();
  }

  void _refreshAll() {
    ref.invalidate(saidasProvider);
    ref.invalidate(plannerFinanceiroProvider);
  }

  Future<void> _lancarAguaRapido() async {
    final descCtrl = TextEditingController(text: 'Água mineral');
    final valorCtrl = TextEditingController();
    bool jaPago = true;
    bool salvando = false;

    final salvo = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: kFinSurfaceAlt,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: _kSaiAgua.withValues(alpha: 0.35)),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _kSaiAgua.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _kSaiAgua.withValues(alpha: 0.35)),
                ),
                child: const Icon(Icons.water_drop_rounded, color: _kSaiAgua, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Gasto Rápido · Água', style: finText(16, weight: FontWeight.w800)),
                    Text('Alimentação → Água mineral', style: finText(11.5, color: kFinTextSec)),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Atalhos de valor', style: finText(11.5, color: kFinTextSec, weight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final v in [10.0, 12.0, 15.0, 20.0, 30.0])
                      ActionChip(
                        label: Text('R\$ ${v.toStringAsFixed(0)}'),
                        backgroundColor: kFinSurface,
                        side: BorderSide(color: _kSaiAgua.withValues(alpha: 0.35)),
                        labelStyle: finText(12, weight: FontWeight.w700, color: _kSaiAgua),
                        onPressed: () => valorCtrl.text = v.toStringAsFixed(2).replaceAll('.', ','),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: valorCtrl,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: finText(18, weight: FontWeight.w800),
                  decoration: InputDecoration(
                    labelText: 'Valor (R\$)',
                    hintText: '0,00',
                    prefixIcon: const Icon(Icons.attach_money_rounded, color: _kSaiAgua),
                    filled: true,
                    fillColor: kFinSurface,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  style: finText(14),
                  decoration: InputDecoration(
                    labelText: 'Descrição',
                    prefixIcon: const Icon(Icons.edit_note_rounded, color: kFinTextSec),
                    filled: true,
                    fillColor: kFinSurface,
                  ),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: _kSaiMenta,
                  title: Text('Já foi pago agora', style: finText(13.5, weight: FontWeight.w600)),
                  subtitle: Text(
                    jaPago ? 'Será contabilizado como pago no mês' : 'Ficará pendente para pagar depois',
                    style: finText(11, color: kFinTextSec),
                  ),
                  value: jaPago,
                  onChanged: salvando ? null : (v) => setModalState(() => jaPago = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: salvando ? null : () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _kSaiAgua,
                foregroundColor: const Color(0xFF04161A),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              onPressed: salvando
                  ? null
                  : () async {
                      final valor = double.tryParse(valorCtrl.text.trim().replaceAll(',', '.')) ?? 0;
                      if (valor <= 0) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Informe um valor válido maior que zero.'), backgroundColor: Colors.redAccent),
                        );
                        return;
                      }
                      setModalState(() => salvando = true);
                      try {
                        final hoje = DateTime.now();
                        final dataIso =
                            '${hoje.year}-${hoje.month.toString().padLeft(2, '0')}-${hoje.day.toString().padLeft(2, '0')}';
                        await ref.read(financeiroRepositoryProvider).createSaida({
                          'descricao': descCtrl.text.trim().isEmpty ? 'Água mineral' : descCtrl.text.trim(),
                          'categoria': 'Alimentação',
                          'subcategoria': 'Água mineral',
                          'tipoValor': 'variavel',
                          'valorMensal': valor,
                          'valorStatus': 'confirmado',
                          'parcelado': false,
                          'totalParcelas': null,
                          'parcelasPagasIniciais': 0,
                          'recorrencia': 'unica',
                          'frequencia': 1,
                          'dataVencimento': dataIso,
                          'inclusoCartao': false,
                          'cartaoNome': null,
                          'observacoes': 'Lançamento rápido de água potável',
                          'pagoEsteMes': jaPago,
                        });
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        setModalState(() => salvando = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Erro ao lançar água: $e'), backgroundColor: Colors.redAccent),
                          );
                        }
                      }
                    },
              icon: salvando
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.water_drop_rounded, size: 17),
              label: Text(salvando ? 'Salvando...' : 'Registrar Água', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );

    descCtrl.dispose();
    valorCtrl.dispose();

    if (salvo == true) {
      _refreshAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('💧 Gasto com água registrado em Alimentação → Água mineral!'),
            backgroundColor: _kSaiAgua,
          ),
        );
      }
    }
  }

  Future<void> _abrir(Saida s) async {
    await showDialogDetalhesSaida(context, ref, saidaId: s.id);
    _refreshAll();
  }

  Future<void> _editar(Saida s) async {
    await showDialogEditarSaida(
      context,
      ref,
      saidaId: s.id,
      descricaoInicial: s.descricao,
      valorInicial: s.valorMensal,
      dataInicial: s.dataVencimento,
      categoriaInicial: s.categoria,
    );
    _refreshAll();
  }

  Future<void> _pagar(Saida s) async {
    final ok = await showPagamentoSheet(context, s);
    if (ok) {
      _refreshAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pagamento de "${s.descricao}" registrado.'), backgroundColor: _kSaiMenta),
        );
      }
    }
  }

  Future<void> _excluir(Saida s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kFinSurfaceAlt,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: kFinAtrasado.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.delete_outline_rounded, color: kFinAtrasado, size: 20),
            ),
            const SizedBox(width: 10),
            Text('Excluir saída?', style: finText(18, weight: FontWeight.w800)),
          ],
        ),
        content: Text(
          '"${s.descricao}" e todo o histórico de pagamentos serão removidos. Essa ação não pode ser desfeita.',
          style: finText(13, color: kFinTextSec),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: kFinAtrasado,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Excluir', style: finText(14, weight: FontWeight.w800, color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(financeiroRepositoryProvider).removeSaida(s.id);
      _refreshAll();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saída "${s.descricao}" excluída com sucesso.'), backgroundColor: kFinAtrasado),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: Colors.redAccent),
        );
      }
    }
  }

  bool _quitadaNoMes(Saida s, String mesSel) {
    if (!s.quitado) return false;
    if (s.pagoEsteMes) return true;
    final d = s.dataVencimento;
    return '${d.year}-${d.month.toString().padLeft(2, '0')}' == mesSel;
  }

  bool _matchFiltro(Saida s, _Filtro f, String mesSel) => switch (f) {
        _Filtro.todas => !s.quitado || _quitadaNoMes(s, mesSel),
        _Filtro.aPagar => !s.quitado && !s.pagoEsteMes,
        _Filtro.atrasadas => s.status == StatusPagamento.atrasado,
        _Filtro.pagas => s.pagoEsteMes,
        _Filtro.parceladas => s.parcelado && !s.quitado,
        _Filtro.cartao => s.inclusoCartao,
        _Filtro.quitadas => _quitadaNoMes(s, mesSel),
      };

  bool _match(Saida s, String mesSel) {
    if (_categoria != null && s.categoria != _categoria) return false;
    if (_subcategoria != null && (s.subcategoria ?? '') != _subcategoria) return false;
    switch (_faixaValor) {
      case _FaixaValor.todos:
        break;
      case _FaixaValor.ate50:
        if (s.valorMensal > 50) return false;
      case _FaixaValor.de50a200:
        if (s.valorMensal <= 50 || s.valorMensal > 200) return false;
      case _FaixaValor.acima200:
        if (s.valorMensal <= 200) return false;
    }
    if (_busca.isNotEmpty) {
      final q = _busca.toLowerCase();
      final matchDesc = s.descricao.toLowerCase().contains(q);
      final matchCat = s.categoria.toLowerCase().contains(q);
      final matchSub = (s.subcategoria ?? '').toLowerCase().contains(q);
      final matchRec = s.recorrencia.descrever(s.frequencia).toLowerCase().contains(q);
      final valDot = s.valorMensal.toStringAsFixed(2);
      final valComma = valDot.replaceAll('.', ',');
      final valInt = s.valorMensal.toStringAsFixed(0);
      final matchVal = valDot.contains(q) || valComma.contains(q) || valInt.contains(q) || brl(s.valorMensal).toLowerCase().contains(q);
      if (!matchDesc && !matchCat && !matchSub && !matchRec && !matchVal) return false;
    }
    return _matchFiltro(s, _filtro, mesSel);
  }

  @override
  Widget build(BuildContext context) {
    final asyncSaidas = ref.watch(saidasProvider);
    final asyncPlanner = ref.watch(plannerFinanceiroProvider);
    final isWide = MediaQuery.of(context).size.width >= 900;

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
                color: _kSaiRosa.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _kSaiRosa.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.north_east_rounded, color: _kSaiRosa, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Contas & Saídas',
                style: alnText(18, weight: FontWeight.w800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (asyncSaidas.hasValue)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                ),
                onPressed: () => showDialogWidgetFinanceiroIphone(context, asyncSaidas.value!.resumo),
                icon: const Icon(Icons.phone_iphone_rounded, size: 17),
                label: const Text('Widget iPhone', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        color: _kSaiRosa,
        onRefresh: () async {
          ref.invalidate(saidasProvider);
          ref.invalidate(plannerFinanceiroProvider);
          await ref.read(saidasProvider.future);
        },
        child: asyncSaidas.when(
          loading: () => const Center(child: CircularProgressIndicator(color: _kSaiRosa)),
          error: (e, _) => _ErrorState(
            message: e.toString().replaceFirst('Exception: ', ''),
            onRetry: _refreshAll,
          ),
          data: (payload) => _buildBody(payload, asyncPlanner.valueOrNull, isWide),
        ),
      ),
    );
  }

  Widget _buildBody(SaidasPayload payload, PlannerFinanceiro? planner, bool isWide) {
    final mesSel = ref.watch(mesSelecionadoPlannerProvider);
    final filtradas = payload.saidas.where((s) => _match(s, mesSel)).toList();
    switch (_ordenacao) {
      case _Ordenacao.vencimento:
        break;
      case _Ordenacao.maiorGasto:
        filtradas.sort((a, b) => b.valorMensal.compareTo(a.valorMensal));
      case _Ordenacao.menorGasto:
        filtradas.sort((a, b) => a.valorMensal.compareTo(b.valorMensal));
      case _Ordenacao.nome:
        filtradas.sort((a, b) => a.descricao.toLowerCase().compareTo(b.descricao.toLowerCase()));
    }

    final atrasadas = filtradas.where((s) => s.status == StatusPagamento.atrasado).toList();
    final esteMes = filtradas
        .where((s) => !s.quitado && s.status != StatusPagamento.atrasado && s.venceEsteMes && !s.pagoEsteMes)
        .toList();
    final pagasMes = filtradas
        .where((s) => !s.quitado && s.status != StatusPagamento.atrasado && s.pagoEsteMes)
        .toList();
    final proximos = filtradas
        .where((s) => !s.quitado && s.status != StatusPagamento.atrasado && !s.venceEsteMes && !s.pagoEsteMes)
        .toList();
    final quitadas = filtradas.where((s) => _quitadaNoMes(s, mesSel)).toList();

    final categorias = payload.saidas.map((s) => s.categoria).toSet().toList()..sort();
    final counts = {
      for (final f in _Filtro.values) f: payload.saidas.where((s) => _matchFiltro(s, f, mesSel)).length,
    };

    // Agrupamento dinâmico de gastos por subcategoria no mês selecionado
    final subMap = <String, ({String categoria, double total, int count})>{};
    for (final s in payload.saidas) {
      final sub = (s.subcategoria ?? '').trim();
      if (sub.isEmpty) continue;
      if (_categoria != null && s.categoria != _categoria) continue;
      final movimentouMes = s.pagoEsteMes || (!s.quitado && (s.venceEsteMes || s.status == StatusPagamento.atrasado));
      if (!movimentouMes) continue;
      final prev = subMap[sub];
      subMap[sub] = (
        categoria: s.categoria,
        total: (prev?.total ?? 0) + s.valorMensal,
        count: (prev?.count ?? 0) + 1,
      );
    }
    final subcategorias = <_SubcategoriaTotal>[
      for (final e in subMap.entries)
        (subcategoria: e.key, categoria: e.value.categoria, total: e.value.total, count: e.value.count),
    ]..sort((a, b) => b.total.compareTo(a.total));

    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PlannerMesSeletorBarra(),
                const SizedBox(height: 12),
                _AcoesRapidasBar(onLancarAgua: _lancarAguaRapido),
                const SizedBox(height: 14),
                _ResumoHero(resumo: payload.resumo, planner: planner),
                const SizedBox(height: 14),
                _KpiGrid(resumo: payload.resumo, isWide: isWide),
                if (payload.resumo.porCategoria.isNotEmpty || subcategorias.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  if (isWide && payload.resumo.porCategoria.isNotEmpty && subcategorias.isNotEmpty)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _CategoriasCard(
                            itens: payload.resumo.porCategoria,
                            selecionada: _categoria,
                            onSelect: (c) => setState(() {
                              _categoria = _categoria == c ? null : c;
                              _subcategoria = null;
                            }),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: _SubcategoriasCard(
                            itens: subcategorias,
                            selecionada: _subcategoria,
                            onSelect: (sub) => setState(() => _subcategoria = _subcategoria == sub ? null : sub),
                          ),
                        ),
                      ],
                    )
                  else ...[
                    if (payload.resumo.porCategoria.isNotEmpty)
                      _CategoriasCard(
                        itens: payload.resumo.porCategoria,
                        selecionada: _categoria,
                        onSelect: (c) => setState(() {
                          _categoria = _categoria == c ? null : c;
                          _subcategoria = null;
                        }),
                      ),
                    if (subcategorias.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _SubcategoriasCard(
                        itens: subcategorias,
                        selecionada: _subcategoria,
                        onSelect: (sub) => setState(() => _subcategoria = _subcategoria == sub ? null : sub),
                      ),
                    ],
                  ],
                ],
                const SizedBox(height: 22),
                _Toolbar(
                  controller: _buscaCtrl,
                  busca: _busca,
                  filtro: _filtro,
                  faixaValor: _faixaValor,
                  ordenacao: _ordenacao,
                  counts: counts,
                  categoria: _categoria,
                  subcategoria: _subcategoria,
                  categorias: categorias,
                  onFiltro: (f) => setState(() => _filtro = f),
                  onFaixaValor: (v) => setState(() => _faixaValor = v),
                  onOrdenacao: (o) => setState(() => _ordenacao = o),
                  onBusca: (q) => setState(() => _busca = q.trim()),
                  onLimparBusca: () {
                    _buscaCtrl.clear();
                    setState(() => _busca = '');
                  },
                  onCategoria: (c) => setState(() {
                    _categoria = c;
                    _subcategoria = null;
                  }),
                  onLimparSubcategoria: () => setState(() => _subcategoria = null),
                ),
              ],
            ),
          ),
        ),
        if (payload.saidas.isEmpty)
          const SliverFillRemaining(hasScrollBody: false, child: _EmptyState())
        else if (filtradas.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 40, 20, 120),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: Column(
                  children: [
                    const Icon(Icons.search_off_rounded, size: 40, color: kFinTextSec),
                    const SizedBox(height: 10),
                    Text('Nenhuma saída encontrada para este filtro ou busca.', style: finText(13, color: kFinTextSec)),
                    if (_busca.isNotEmpty ||
                        _categoria != null ||
                        _subcategoria != null ||
                        _faixaValor != _FaixaValor.todos ||
                        _filtro != _Filtro.todas) ...[
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: () {
                          _buscaCtrl.clear();
                          setState(() {
                            _busca = '';
                            _categoria = null;
                            _subcategoria = null;
                            _faixaValor = _FaixaValor.todos;
                            _filtro = _Filtro.todas;
                          });
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text('Limpar filtros'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          )
        else ...[
          ..._section('Atrasadas', atrasadas, kFinAtrasado),
          ..._section('Este mês', esteMes, kFinPrimary),
          ..._section('Pagas no mês', pagasMes, _kSaiMenta),
          ..._section('Próximos vencimentos', proximos, kFinPendente),
          ..._section('Quitadas', quitadas, kFinQuitado),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 110)),
      ],
    );
  }

  List<Widget> _section(String title, List<Saida> items, Color color) {
    if (items.isEmpty) return const [];
    final total = items.fold<double>(0, (a, s) => a + s.valorMensal);
    final fechada = _secoesFechadas.contains(title);
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
        sliver: SliverToBoxAdapter(
          child: InkWell(
            onTap: () => setState(() {
              if (fechada) {
                _secoesFechadas.remove(title);
              } else {
                _secoesFechadas.add(title);
              }
            }),
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Row(
                children: [
                  Icon(
                    fechada ? Icons.keyboard_arrow_right_rounded : Icons.keyboard_arrow_down_rounded,
                    color: color,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 4,
                    height: 16,
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
                  ),
                  const SizedBox(width: 10),
                  Text(title, style: finText(15, weight: FontWeight.w800)),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text('${items.length}', style: finText(11.5, weight: FontWeight.w700, color: color)),
                  ),
                  const Spacer(),
                  Text(brl(total), style: finText(13.5, weight: FontWeight.w800, color: color)),
                ],
              ),
            ),
          ),
        ),
      ),
      if (!fechada)
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverList.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) => _SaidaTile(
              saida: items[i],
              onTap: () => _abrir(items[i]),
              onPagar: () => _pagar(items[i]),
              onEditar: () => _editar(items[i]),
              onExcluir: () => _excluir(items[i]),
            ),
          ),
        ),
    ];
  }
}

// ── Ações Rápidas ────────────────────────────────────────────────────────────

class _AcoesRapidasBar extends StatelessWidget {
  final VoidCallback onLancarAgua;
  const _AcoesRapidasBar({required this.onLancarAgua});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: kFinSurface.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bolt_rounded, size: 16, color: _kSaiAgua),
              const SizedBox(width: 6),
              Text('Ações rápidas:', style: finText(12, weight: FontWeight.w700, color: kFinTextSec)),
            ],
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _kSaiAgua.withValues(alpha: 0.16),
              foregroundColor: _kSaiAgua,
              side: BorderSide(color: _kSaiAgua.withValues(alpha: 0.45)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: onLancarAgua,
            icon: const Icon(Icons.water_drop_rounded, size: 17),
            label: const Text('Água Potável', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}

// ── Hero & KPIs ──────────────────────────────────────────────────────────────

class _ResumoHero extends StatelessWidget {
  final ResumoSaidas resumo;
  final PlannerFinanceiro? planner;
  const _ResumoHero({required this.resumo, required this.planner});

  @override
  Widget build(BuildContext context) {
    final totalMes = resumo.pagoNoMes + resumo.aPagarNoMes;
    final progresso = totalMes <= 0 ? 0.0 : (resumo.pagoNoMes / totalMes).clamp(0.0, 1.0);
    final pct = (progresso * 100).clamp(0.0, 100.0);
    final saldoPrevisto = planner != null ? planner!.entradas.totalMes - resumo.compromissoMensal : null;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _kSaiRosa.withValues(alpha: 0.22),
            kFinSurface.withValues(alpha: 0.94),
            kFinSurface.withValues(alpha: 0.96),
          ],
        ),
        border: Border.all(color: _kSaiRosa.withValues(alpha: 0.32)),
        boxShadow: [BoxShadow(color: _kSaiRosa.withValues(alpha: 0.08), blurRadius: 28, offset: const Offset(0, 10))],
      ),
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: FinEyebrow('Compromisso mensal total')),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _kSaiMenta.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: _kSaiMenta.withValues(alpha: 0.35)),
                ),
                child: Text(
                  '${pct.toStringAsFixed(0)}% quitado',
                  style: finText(11.5, weight: FontWeight.w800, color: _kSaiMenta),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 14,
            runSpacing: 8,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(brl(resumo.compromissoMensal), style: finText(34, weight: FontWeight.w900, spacing: -1)),
              ),
              if (saldoPrevisto != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: (saldoPrevisto >= 0 ? _kSaiMenta : _kSaiRosa).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: (saldoPrevisto >= 0 ? _kSaiMenta : _kSaiRosa).withValues(alpha: 0.32)),
                  ),
                  child: Text(
                    'Saldo previsto: ${brl(saldoPrevisto)}',
                    style: finText(
                      12,
                      weight: FontWeight.w800,
                      color: saldoPrevisto >= 0 ? _kSaiMenta : _kSaiRosa,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Soma das contas fixas, saídas recorrentes e parcelas ativas do mês',
            style: finText(12, color: kFinTextSec),
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progresso,
              minHeight: 10,
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              valueColor: const AlwaysStoppedAnimation(_kSaiMenta),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _HeroStat(label: 'Pago no mês', value: brl(resumo.pagoNoMes), color: _kSaiMenta)),
              Expanded(
                child: _HeroStat(
                  label: 'Falta pagar',
                  value: brl(resumo.aPagarNoMes),
                  color: resumo.aPagarNoMes > 0 ? Colors.white : kFinTextSec,
                  alignEnd: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool alignEnd;
  const _HeroStat({required this.label, required this.value, required this.color, this.alignEnd = false});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(label, style: finText(11, color: kFinTextSec)),
        const SizedBox(height: 2),
        Text(value, style: finText(15, weight: FontWeight.w800, color: color)),
      ],
    );
  }
}

class _KpiGrid extends StatelessWidget {
  final ResumoSaidas resumo;
  final bool isWide;
  const _KpiGrid({required this.resumo, required this.isWide});

  @override
  Widget build(BuildContext context) {
    final cards = [
      _Kpi(
        icon: Icons.event_note_rounded,
        label: 'A pagar no mês',
        value: brl(resumo.aPagarNoMes),
        hint: '${resumo.contasAPagarNoMes} ${resumo.contasAPagarNoMes == 1 ? 'conta' : 'contas'}',
        color: kFinPendente,
      ),
      _Kpi(
        icon: Icons.error_outline_rounded,
        label: 'Em atraso',
        value: brl(resumo.atrasadoTotal),
        hint: resumo.atrasadas == 0 ? 'Tudo em dia' : '${resumo.atrasadas} vencida(s)',
        color: resumo.atrasadas == 0 ? kFinPago : kFinAtrasado,
      ),
      _Kpi(
        icon: Icons.stacked_line_chart_rounded,
        label: 'Saldo parcelado',
        value: brl(resumo.dividaParcelada),
        hint: '${resumo.parcelamentosAtivos} parcelamento(s)',
        color: kFinQuitado,
      ),
      _Kpi(
        icon: Icons.credit_card_rounded,
        label: 'No cartão (mês)',
        value: brl(resumo.noCartaoMes),
        hint: 'Saídas na fatura',
        color: kFinVenceHoje,
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final cols = isWide ? 4 : 2;
        final w = (c.maxWidth - (cols - 1) * 12) / cols;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [for (final k in cards) SizedBox(width: w, child: k)],
        );
      },
    );
  }
}

class _Kpi extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String hint;
  final Color color;
  const _Kpi({required this.icon, required this.label, required this.value, required this.hint, required this.color});

  @override
  Widget build(BuildContext context) {
    return FinGlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(height: 12),
          Text(label, style: finText(11.5, color: kFinTextSec)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: finText(18, weight: FontWeight.w800)),
          ),
          const SizedBox(height: 2),
          Text(hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: finText(11, color: color)),
        ],
      ),
    );
  }
}

class _CategoriasCard extends StatelessWidget {
  final List<CategoriaTotal> itens;
  final String? selecionada;
  final ValueChanged<String> onSelect;
  const _CategoriasCard({required this.itens, required this.selecionada, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final top = itens.take(6).toList();
    final max = top.isEmpty ? 1.0 : top.first.total;
    return FinGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const FinEyebrow('Gastos por categoria (clique para filtrar)'),
              const Spacer(),
              Text('valor mensal', style: finText(11, color: kFinTextSec)),
            ],
          ),
          const SizedBox(height: 14),
          for (final c in top) ...[
            InkWell(
              onTap: () => onSelect(c.categoria),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                decoration: BoxDecoration(
                  color: selecionada == c.categoria ? categoriaColor(c.categoria).withValues(alpha: 0.12) : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(categoriaIcon(c.categoria), size: 16, color: categoriaColor(c.categoria)),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 130,
                      child: Text(
                        c.categoria,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: finText(
                          12.5,
                          weight: selecionada == c.categoria ? FontWeight.w800 : FontWeight.w500,
                          color: selecionada == null || selecionada == c.categoria ? Colors.white : kFinTextSec,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: max <= 0 ? 0 : (c.total / max).clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: Colors.white.withValues(alpha: 0.06),
                          valueColor: AlwaysStoppedAnimation(categoriaColor(c.categoria)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(brl(c.total), style: finText(12, weight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SubcategoriasCard extends StatelessWidget {
  final List<_SubcategoriaTotal> itens;
  final String? selecionada;
  final ValueChanged<String> onSelect;
  const _SubcategoriasCard({required this.itens, required this.selecionada, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final top = itens.take(6).toList();
    final max = top.isEmpty ? 1.0 : top.first.total;
    return FinGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const FinEyebrow('Gastos por subcategoria (clique para filtrar)'),
              const Spacer(),
              Text('${itens.length} subcategoria(s)', style: finText(11, color: kFinTextSec)),
            ],
          ),
          const SizedBox(height: 14),
          for (final s in top) ...[
            InkWell(
              onTap: () => onSelect(s.subcategoria),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                decoration: BoxDecoration(
                  color: selecionada == s.subcategoria ? categoriaColor(s.categoria).withValues(alpha: 0.14) : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(Icons.subdirectory_arrow_right_rounded, size: 16, color: categoriaColor(s.categoria)),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 135,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.subcategoria,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: finText(
                              12.5,
                              weight: selecionada == s.subcategoria ? FontWeight.w800 : FontWeight.w600,
                              color: selecionada == null || selecionada == s.subcategoria ? Colors.white : kFinTextSec,
                            ),
                          ),
                          Text(
                            '${s.categoria} · ${s.count}x',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: finText(10, color: kFinTextSec),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: max <= 0 ? 0 : (s.total / max).clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: Colors.white.withValues(alpha: 0.06),
                          valueColor: AlwaysStoppedAnimation(categoriaColor(s.categoria)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(brl(s.total), style: finText(12, weight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Busca e Filtros ──────────────────────────────────────────────────────────

class _Toolbar extends StatelessWidget {
  final TextEditingController controller;
  final String busca;
  final _Filtro filtro;
  final _FaixaValor faixaValor;
  final _Ordenacao ordenacao;
  final Map<_Filtro, int> counts;
  final String? categoria;
  final String? subcategoria;
  final List<String> categorias;
  final ValueChanged<_Filtro> onFiltro;
  final ValueChanged<_FaixaValor> onFaixaValor;
  final ValueChanged<_Ordenacao> onOrdenacao;
  final ValueChanged<String> onBusca;
  final VoidCallback onLimparBusca;
  final ValueChanged<String?> onCategoria;
  final VoidCallback onLimparSubcategoria;

  const _Toolbar({
    required this.controller,
    required this.busca,
    required this.filtro,
    required this.faixaValor,
    required this.ordenacao,
    required this.counts,
    required this.categoria,
    required this.subcategoria,
    required this.categorias,
    required this.onFiltro,
    required this.onFaixaValor,
    required this.onOrdenacao,
    required this.onBusca,
    required this.onLimparBusca,
    required this.onCategoria,
    required this.onLimparSubcategoria,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onBusca,
                style: finText(14),
                decoration: InputDecoration(
                  hintText: 'Pesquisar gasto, valor (ex: 12), categoria ou subcategoria...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: busca.isNotEmpty
                      ? IconButton(
                          tooltip: 'Limpar pesquisa',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: onLimparBusca,
                        )
                      : null,
                  filled: true,
                  fillColor: kFinSurface.withValues(alpha: 0.85),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 8),
            PopupMenuButton<_FaixaValor>(
              tooltip: 'Filtrar por faixa de gasto',
              color: kFinSurfaceAlt,
              onSelected: onFaixaValor,
              itemBuilder: (_) => [
                for (final v in _FaixaValor.values) PopupMenuItem<_FaixaValor>(value: v, child: Text(v.label)),
              ],
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: kFinSurface.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: faixaValor != _FaixaValor.todos ? _kSaiMenta : const Color(0xFF1F2833)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.attach_money_rounded,
                      size: 18,
                      color: faixaValor != _FaixaValor.todos ? _kSaiMenta : Colors.white70,
                    ),
                    if (faixaValor != _FaixaValor.todos) ...[
                      const SizedBox(width: 4),
                      Text(faixaValor.label, style: finText(12, weight: FontWeight.w700, color: _kSaiMenta)),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            PopupMenuButton<_Ordenacao>(
              tooltip: 'Ordenar gastos',
              color: kFinSurfaceAlt,
              onSelected: onOrdenacao,
              itemBuilder: (_) => [
                for (final o in _Ordenacao.values) PopupMenuItem<_Ordenacao>(value: o, child: Text(o.label)),
              ],
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: kFinSurface.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: ordenacao != _Ordenacao.vencimento ? _kSaiAgua : const Color(0xFF1F2833)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.swap_vert_rounded,
                      size: 18,
                      color: ordenacao != _Ordenacao.vencimento ? _kSaiAgua : Colors.white70,
                    ),
                    if (ordenacao != _Ordenacao.vencimento) ...[
                      const SizedBox(width: 4),
                      Text(ordenacao.label, style: finText(12, weight: FontWeight.w700, color: _kSaiAgua)),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            PopupMenuButton<String?>(
              tooltip: 'Filtrar por categoria',
              color: kFinSurfaceAlt,
              onSelected: onCategoria,
              itemBuilder: (_) => [
                const PopupMenuItem<String?>(value: null, child: Text('Todas as categorias')),
                for (final c in categorias) PopupMenuItem<String?>(value: c, child: Text(c)),
              ],
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: kFinSurface.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: categoria != null ? _kSaiRosa : const Color(0xFF1F2833)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.filter_list_rounded, size: 18, color: categoria != null ? _kSaiRosa : Colors.white70),
                    if (categoria != null) ...[
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 110),
                        child: Text(
                          categoria!,
                          overflow: TextOverflow.ellipsis,
                          style: finText(12, weight: FontWeight.w700, color: _kSaiRosa),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
        if (subcategoria != null) ...[
          const SizedBox(height: 10),
          InputChip(
            label: Text('Subcategoria: $subcategoria'),
            labelStyle: finText(12, weight: FontWeight.w700, color: _kSaiAgua),
            backgroundColor: _kSaiAgua.withValues(alpha: 0.14),
            side: BorderSide(color: _kSaiAgua.withValues(alpha: 0.4)),
            deleteIcon: const Icon(Icons.close_rounded, size: 16, color: _kSaiAgua),
            onDeleted: onLimparSubcategoria,
          ),
        ],
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in _Filtro.values) ...[
                ChoiceChip(
                  label: Text('${f.label} (${counts[f] ?? 0})'),
                  selected: filtro == f,
                  onSelected: (_) => onFiltro(f),
                  showCheckmark: false,
                  labelStyle: finText(
                    12.5,
                    weight: FontWeight.w700,
                    color: filtro == f ? Colors.white : Colors.white70,
                  ),
                  selectedColor: _kSaiRosa,
                  backgroundColor: kFinSurface.withValues(alpha: 0.85),
                  side: BorderSide(color: filtro == f ? _kSaiRosa : Colors.white12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ── Item da lista ────────────────────────────────────────────────────────────

class _SaidaTile extends StatelessWidget {
  final Saida saida;
  final VoidCallback onTap;
  final VoidCallback onPagar;
  final VoidCallback onEditar;
  final VoidCallback onExcluir;
  const _SaidaTile({
    required this.saida,
    required this.onTap,
    required this.onPagar,
    required this.onEditar,
    required this.onExcluir,
  });

  @override
  Widget build(BuildContext context) {
    final s = saida;
    final sc = statusColor(s.status);
    final catColor = categoriaColor(s.categoria);
    final podePagar = !s.quitado && !s.pagoEsteMes;

    return FinGlassCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      borderColor: s.status == StatusPagamento.atrasado ? kFinAtrasado.withValues(alpha: 0.4) : null,
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: catColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(categoriaIcon(s.categoria), color: catColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.descricao,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: finText(15, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${s.categoria}${s.subcategoria != null && s.subcategoria!.trim().isNotEmpty ? ' → ${s.subcategoria}' : ''} · ${s.parcelado ? 'Parcelado' : s.recorrencia.descrever(s.frequencia)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: finText(11.5, color: kFinTextSec),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        FinStatusPill(label: s.status.label, color: sc, icon: statusIcon(s.status)),
                        if (s.subcategoria != null && s.subcategoria!.trim().isNotEmpty)
                          FinStatusPill(
                            label: s.subcategoria!,
                            color: catColor,
                            icon: Icons.subdirectory_arrow_right_rounded,
                          ),
                        if (s.inclusoCartao)
                          const FinStatusPill(label: 'Cartão', color: kFinVenceHoje, icon: Icons.credit_card_rounded),
                        if (s.valorVariavel)
                          FinStatusPill(
                            label: s.valorEstimado ? 'Estimado' : 'Variável',
                            color: Colors.white70,
                            icon: Icons.tune_rounded,
                          ),
                        if (s.temBoleto)
                          const FinStatusPill(label: 'Boleto', color: kFinPendente, icon: Icons.attach_file_rounded),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(brl(s.valorMensal), style: finText(16, weight: FontWeight.w800)),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Editar saída',
                        icon: const Icon(Icons.edit_outlined, size: 17, color: Colors.white54),
                        hoverColor: Colors.white12,
                        splashRadius: 16,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                        onPressed: onEditar,
                      ),
                      IconButton(
                        tooltip: 'Excluir saída',
                        icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Colors.white38),
                        hoverColor: kFinAtrasado.withValues(alpha: 0.1),
                        splashRadius: 16,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                        onPressed: onExcluir,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    s.pagoEsteMes && !s.quitado
                        ? 'Pago no mês · Próx. ${s.dataVencimento.day.toString().padLeft(2, '0')}/${s.dataVencimento.month.toString().padLeft(2, '0')}/${s.dataVencimento.year}'
                        : vencimentoLabel(s).split(' · ').first,
                    style: finText(11, weight: FontWeight.w600, color: s.quitado ? kFinQuitado : sc),
                  ),
                  const SizedBox(height: 6),
                  if (podePagar)
                    SizedBox(
                      height: 30,
                      child: TextButton.icon(
                        onPressed: onPagar,
                        style: TextButton.styleFrom(
                          foregroundColor: _kSaiMenta,
                          backgroundColor: _kSaiMenta.withValues(alpha: 0.12),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.check_rounded, size: 16),
                        label: Text('Pagar', style: finText(12, weight: FontWeight.w800, color: _kSaiMenta)),
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (s.parcelado && s.totalParcelas != null) ...[
            const SizedBox(height: 14),
            _ParcelasBar(saida: s),
          ],
        ],
      ),
    );
  }
}

class _ParcelasBar extends StatelessWidget {
  final Saida saida;
  const _ParcelasBar({required this.saida});

  @override
  Widget build(BuildContext context) {
    final s = saida;
    final pct = (s.parcelasPagasPct ?? 0) / 100;
    final cor = progressoColor(s.progresso ?? ProgressoParcelamento.emAndamento);
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: pct.clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: Colors.white.withValues(alpha: 0.07),
            valueColor: AlwaysStoppedAnimation(cor),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text(
              '${s.parcelasPagas}/${s.totalParcelas} parcelas · ${(s.parcelasPagasPct ?? 0).toStringAsFixed(0)}%',
              style: finText(11, color: kFinTextSec),
            ),
            const Spacer(),
            Text(
              s.quitado ? 'Quitado' : 'Restam ${brl(s.totalAPagar)}',
              style: finText(11, weight: FontWeight.w700, color: cor),
            ),
          ],
        ),
      ],
    );
  }
}

// ── Estados vazios / erro ────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _kSaiRosa.withValues(alpha: 0.1),
              border: Border.all(color: _kSaiRosa.withValues(alpha: 0.3)),
            ),
            child: const Icon(Icons.account_balance_wallet_rounded, size: 44, color: _kSaiRosa),
          ),
          const SizedBox(height: 22),
          Text('Nenhuma saída cadastrada', style: finText(20, weight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(
            'Lance suas contas e despesas enviando uma mensagem no Telegram ou conversando com o Tri ⚡.',
            textAlign: TextAlign.center,
            style: finText(13, color: kFinTextSec),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 48, color: kFinAtrasado),
          const SizedBox(height: 14),
          Text('Não foi possível carregar suas saídas', style: finText(16, weight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(message, textAlign: TextAlign.center, style: finText(12, color: kFinTextSec)),
          const SizedBox(height: 18),
          OutlinedButton(onPressed: onRetry, child: const Text('Tentar novamente')),
        ],
      ),
    );
  }
}
