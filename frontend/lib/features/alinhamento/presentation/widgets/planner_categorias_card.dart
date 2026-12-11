import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../financeiro/data/categoria_financeira.dart';
import '../../../financeiro/data/financeiro_repository.dart';
import '../../../financeiro/data/saida.dart';
import '../../data/alinhamento_repository.dart' show plannerFinanceiroProvider;
import '../../data/zona_hub.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show brl;
import 'categoria_form_dialog.dart';
import 'planner_saida_detalhes_dialog.dart' show showDialogDetalhesSaida;
import 'subcategoria_form_dialog.dart';

Color _parseCor(String? hex) {
  if (hex == null || hex.isEmpty) return const Color(0xFF8B5CF6);
  final clean = hex.replaceAll('#', '');
  final val = int.tryParse('FF$clean', radix: 16) ?? 0xFF8B5CF6;
  return Color(val);
}

IconData _parseIcone(String? icone) {
  switch (icone) {
    case 'home':
      return Icons.home_rounded;
    case 'restaurant':
      return Icons.restaurant_rounded;
    case 'trending_up':
      return Icons.trending_up_rounded;
    case 'receipt_long':
      return Icons.receipt_long_rounded;
    case 'spa':
      return Icons.spa_rounded;
    case 'celebration':
      return Icons.celebration_rounded;
    case 'directions_car':
      return Icons.directions_car_rounded;
    case 'school':
      return Icons.school_rounded;
    case 'shopping_bag':
      return Icons.shopping_bag_rounded;
    case 'flight':
      return Icons.flight_rounded;
    case 'pets':
      return Icons.pets_rounded;
    case 'local_hospital':
      return Icons.local_hospital_rounded;
    case 'sports_soccer':
      return Icons.sports_soccer_rounded;
    case 'fitness_center':
      return Icons.fitness_center_rounded;
    default:
      return Icons.category_rounded;
  }
}

String _tipoLabel(String tipo) {
  switch (tipo) {
    case 'fixo':
      return 'Fixo';
    case 'variavel':
      return 'Variável';
    case 'investimento':
      return 'Investimento';
    case 'desejo':
      return 'Desejo';
    default:
      return tipo;
  }
}

class PlannerCategoriasCard extends ConsumerStatefulWidget {
  final PlannerFinanceiro planner;

  const PlannerCategoriasCard({
    super.key,
    required this.planner,
  });

  @override
  ConsumerState<PlannerCategoriasCard> createState() => _PlannerCategoriasCardState();
}

class _PlannerCategoriasCardState extends ConsumerState<PlannerCategoriasCard> {
  final Set<String> _expandidas = {};
  final Set<String> _subExpandidas = {};

  void _toggleExpandida(String catId) {
    setState(() {
      if (_expandidas.contains(catId)) {
        _expandidas.remove(catId);
      } else {
        _expandidas.add(catId);
      }
    });
  }

  void _toggleSubExpandida(String subId) {
    setState(() {
      if (_subExpandidas.contains(subId)) {
        _subExpandidas.remove(subId);
      } else {
        _subExpandidas.add(subId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final categorias = widget.planner.categorias;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: kAlnBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header do Card ─────────────────────────────────────────────────
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF8B5CF6), Color(0xFF6366F1)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(Icons.folder_special_rounded, size: 20, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('Áreas & Categorias', style: alnText(15.5, weight: FontWeight.w800)),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${categorias.length}',
                            style: alnText(11, weight: FontWeight.w700, color: const Color(0xFF8B5CF6)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 1),
                    Text(
                      'Limites, saúde financeira e alinhamento emocional',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),

              // Botão Nova Categoria
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF8B5CF6),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => showDialogCategoriaForm(context, ref),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Nova', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
              ),

              const SizedBox(width: 6),
              // Menu de opções (reseed)
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, size: 18, color: kAlnTextSec),
                color: kAlnSurfaceAlt,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: kAlnBorder),
                ),
                onSelected: (val) async {
                  if (val == 'reseed') {
                    final confirma = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        backgroundColor: kAlnSurfaceAlt,
                        title: const Text('Restaurar categorias padrão?'),
                        content: const Text(
                          'Isso recriará as 8 categorias e subcategorias recomendadas (Lar, Alimentação, Investimentos, etc.). Suas saídas continuarão preservadas.',
                        ),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                          FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Restaurar'),
                          ),
                        ],
                      ),
                    );
                    if (confirma == true) {
                      await ref.read(financeiroRepositoryProvider).reseedCategorias();
                      ref.invalidate(plannerFinanceiroProvider);
                      ref.invalidate(categoriasFinanceirasProvider);
                    }
                  }
                },
                itemBuilder: (ctx) => [
                  const PopupMenuItem(
                    value: 'reseed',
                    child: Row(
                      children: [
                        Icon(Icons.restart_alt_rounded, size: 16, color: Colors.orangeAccent),
                        SizedBox(width: 8),
                        Text('Restaurar Categorias Padrão', style: TextStyle(fontSize: 12.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── Lista de Categorias ─────────────────────────────────────────────
          if (categorias.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                color: kAlnSurfaceAlt.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kAlnBorder.withValues(alpha: 0.5)),
              ),
              child: Column(
                children: [
                  const Icon(Icons.category_outlined, size: 32, color: kAlnTextSec),
                  const SizedBox(height: 8),
                  Text('Nenhuma categoria configurada', style: alnText(13, weight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                    'Carregue a estrutura recomendada para gerenciar seus gastos.',
                    textAlign: TextAlign.center,
                    style: alnText(11.5, color: kAlnTextSec),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: kAlnPrimary),
                    onPressed: () async {
                      await ref.read(financeiroRepositoryProvider).reseedCategorias();
                      ref.invalidate(plannerFinanceiroProvider);
                    },
                    icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: const Text('Carregar Categorias Padrão', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: categorias.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (ctx, i) {
                final cat = categorias[i];
                final isExpandida = _expandidas.contains(cat.id);
                return _buildCategoriaItem(cat, isExpandida);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildCategoriaItem(CategoriaFinanceira cat, bool isExpandida) {
    final cor = _parseCor(cat.cor);
    final iconeData = _parseIcone(cat.icone);

    // Cor do status / saúde
    final corSaude = switch (cat.saude) {
      'verde' => const Color(0xFF10B981),
      'amarelo' => const Color(0xFFF59E0B),
      _ => const Color(0xFFEF4444),
    };

    final pctGastoClamped = cat.orcamentoMensal > 0
        ? (cat.totalGasto / cat.orcamentoMensal).clamp(0.0, 1.5)
        : (cat.totalGasto > 0 ? 1.0 : 0.0);

    return Container(
      decoration: BoxDecoration(
        color: kAlnSurfaceAlt.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isExpandida ? cor.withValues(alpha: 0.5) : kAlnBorder.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Topo do Card de Categoria ──────────────────────────────────────
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _toggleExpandida(cat.id),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Ícone da Categoria
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: cor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: cor.withValues(alpha: 0.3)),
                        ),
                        child: Icon(iconeData, color: cor, size: 18),
                      ),
                      const SizedBox(width: 10),

                      // Nome e Badges de Tipo
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    cat.nome,
                                    style: alnText(13.5, weight: FontWeight.w800),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.06),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    _tipoLabel(cat.tipo),
                                    style: alnText(10, weight: FontWeight.w600, color: Colors.white70),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            // Indicadores Emocionais: Felicidade & Significado
                            Row(
                              children: [
                                Text('😊 ${cat.felicidade}/10', style: alnText(10.5, color: const Color(0xFFF59E0B), weight: FontWeight.w600)),
                                const SizedBox(width: 8),
                                Text('🧭 ${cat.significado}/10', style: alnText(10.5, color: const Color(0xFF8B5CF6), weight: FontWeight.w600)),
                                if (cat.pctOrcamentoTotal > 0) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    '${cat.pctOrcamentoTotal.toStringAsFixed(0)}% do orçamento',
                                    style: alnText(10, color: kAlnTextSec),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Status & Saúde Badge
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: corSaude.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: corSaude.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(color: corSaude, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  cat.statusOrcamento,
                                  style: alnText(10, weight: FontWeight.w700, color: corSaude),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            brl(cat.totalGasto),
                            style: alnText(13, weight: FontWeight.w800, color: corSaude),
                          ),
                        ],
                      ),

                      const SizedBox(width: 6),
                      Icon(
                        isExpandida ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                        size: 20,
                        color: kAlnTextSec,
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // Barra de Progresso & Metas
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        cat.orcamentoMensal > 0
                            ? '${cat.pctGastoMensal.toStringAsFixed(0)}% da meta de ${brl(cat.orcamentoMensal)}'
                            : 'Sem meta definida',
                        style: alnText(10.5, color: kAlnTextSec),
                      ),
                      if (cat.orcamentoMaximo > 0)
                        Text(
                          'Teto máx: ${brl(cat.orcamentoMaximo)}',
                          style: alnText(10.5, weight: FontWeight.w600, color: const Color(0xFFEF4444)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: pctGastoClamped > 1.0 ? 1.0 : pctGastoClamped,
                      minHeight: 5,
                      backgroundColor: Colors.white.withValues(alpha: 0.08),
                      valueColor: AlwaysStoppedAnimation<Color>(corSaude),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Corpo Expandido (Subcategorias & Ações) ─────────────────────────
          if (isExpandida) ...[
            const Divider(height: 1, thickness: 0.5, color: kAlnBorder),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Ações Rápidas da Categoria Pai
                  Row(
                    children: [
                      Text(
                        'Subcategorias (${cat.subcategorias.length})',
                        style: alnText(11.5, weight: FontWeight.w700, color: kAlnTextSec),
                      ),
                      const Spacer(),
                      // Botão Adicionar Subcategoria
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => showDialogSubcategoriaForm(
                          context,
                          ref,
                          categoriaId: cat.id,
                          categoriaNome: cat.nome,
                        ),
                        icon: const Icon(Icons.add_rounded, size: 14, color: kAlnPrimary),
                        label: Text('Nova Subcategoria', style: alnText(11, weight: FontWeight.w700, color: kAlnPrimary)),
                      ),
                      const SizedBox(width: 4),
                      // Editar Categoria
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 15, color: kAlnTextSec),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        tooltip: 'Editar Categoria',
                        onPressed: () => showDialogCategoriaForm(context, ref, categoria: cat),
                      ),
                      const SizedBox(width: 6),
                      // Excluir Categoria
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, size: 15, color: Color(0xFFEF4444)),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        tooltip: 'Excluir Categoria',
                        onPressed: () async {
                          final confirma = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              backgroundColor: kAlnSurfaceAlt,
                              title: Text('Excluir ${cat.nome}?'),
                              content: Text(
                                'Tem certeza que deseja remover esta categoria e suas ${cat.subcategorias.length} subcategorias?',
                              ),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
                                FilledButton(
                                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Excluir'),
                                ),
                              ],
                            ),
                          );
                          if (confirma == true) {
                            await ref.read(financeiroRepositoryProvider).deleteCategoria(cat.id);
                            ref.invalidate(plannerFinanceiroProvider);
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Lista de Subcategorias
                  if (cat.subcategorias.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Nenhuma subcategoria cadastrada nesta área.',
                        style: alnText(11, color: kAlnTextSec),
                      ),
                    )
                  else
                    for (final sub in cat.subcategorias) ...[
                      _buildSubcategoriaItem(
                        cat,
                        sub,
                        ref.watch(saidasProvider).valueOrNull?.saidas ?? const <Saida>[],
                      ),
                      const SizedBox(height: 6),
                    ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSubcategoriaItem(CategoriaFinanceira catPai, SubcategoriaFinanceira sub, List<Saida> saidasMes) {
    final corSaudeSub = switch (sub.saude) {
      'verde' => const Color(0xFF10B981),
      'amarelo' => const Color(0xFFF59E0B),
      _ => const Color(0xFFEF4444),
    };

    final subNorm = sub.nome.trim().toLowerCase();
    final gastosSub = saidasMes.where((s) {
      final matchId = s.subcategoriaId != null && s.subcategoriaId == sub.id;
      final matchNome = (s.subcategoria ?? '').trim().toLowerCase() == subNorm;
      if (!matchId && !matchNome) return false;
      return s.pagoEsteMes || (!s.quitado && (s.venceEsteMes || s.status == StatusPagamento.atrasado));
    }).toList();
    final isSubExpandida = _subExpandidas.contains(sub.id);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isSubExpandida ? corSaudeSub.withValues(alpha: 0.35) : Colors.white.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: gastosSub.isEmpty ? null : () => _toggleSubExpandida(sub.id),
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(color: corSaudeSub, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          sub.nome,
                          style: alnText(12.5, weight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '😊 ${sub.felicidade} · 🧭 ${sub.significado}',
                        style: alnText(10, color: kAlnTextSec),
                      ),
                      if (gastosSub.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: corSaudeSub.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${gastosSub.length} ${gastosSub.length == 1 ? 'gasto' : 'gastos'}',
                                style: alnText(9.5, weight: FontWeight.w700, color: corSaudeSub),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                isSubExpandida ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                                size: 13,
                                color: corSaudeSub,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                Text(
                  brl(sub.totalGasto),
                  style: alnText(12, weight: FontWeight.w800, color: corSaudeSub),
                ),
                const SizedBox(width: 4),

                // Botão editar subcategoria
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 14, color: kAlnTextSec),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: 'Editar Subcategoria',
                  onPressed: () => showDialogSubcategoriaForm(
                    context,
                    ref,
                    categoriaId: catPai.id,
                    categoriaNome: catPai.nome,
                    subcategoria: sub,
                  ),
                ),
                const SizedBox(width: 6),
                // Botão excluir subcategoria
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 14, color: Colors.white38),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: 'Remover Subcategoria',
                  onPressed: () async {
                    await ref.read(financeiroRepositoryProvider).deleteSubcategoria(sub.id);
                    ref.invalidate(plannerFinanceiroProvider);
                  },
                ),
              ],
            ),
          ),

          if (sub.orcamentoMensal > 0 || sub.orcamentoMaximo > 0 || sub.pctOrcamentoCategoria > 0) ...[
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  sub.orcamentoMensal > 0
                      ? '${sub.pctGastoMensal.toStringAsFixed(0)}% da meta (${brl(sub.orcamentoMensal)})'
                      : 'Sem meta',
                  style: alnText(10, color: kAlnTextSec),
                ),
                if (sub.pctOrcamentoCategoria > 0)
                  Text(
                    '${sub.pctOrcamentoCategoria.toStringAsFixed(0)}% de ${catPai.nome}',
                    style: alnText(10, color: kAlnTextSec),
                  ),
                if (sub.orcamentoMaximo > 0)
                  Text(
                    'Máx: ${brl(sub.orcamentoMaximo)}',
                    style: alnText(10, weight: FontWeight.w600, color: const Color(0xFFEF4444)),
                  ),
              ],
            ),
          ],

          if (isSubExpandida && gastosSub.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
              ),
              child: Column(
                children: [
                  for (final g in gastosSub)
                    InkWell(
                      onTap: () => showDialogDetalhesSaida(context, ref, saidaId: g.id),
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                        child: Row(
                          children: [
                            Icon(
                              g.pagoEsteMes
                                  ? Icons.check_circle_rounded
                                  : (g.status == StatusPagamento.atrasado
                                      ? Icons.error_rounded
                                      : Icons.schedule_rounded),
                              size: 13,
                              color: g.pagoEsteMes
                                  ? const Color(0xFF10B981)
                                  : (g.status == StatusPagamento.atrasado
                                      ? const Color(0xFFEF4444)
                                      : const Color(0xFFF59E0B)),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                g.descricao,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: alnText(11.5, weight: FontWeight.w600),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              g.pagoEsteMes ? 'Pago' : g.status.label,
                              style: alnText(
                                10,
                                color: g.pagoEsteMes
                                    ? const Color(0xFF10B981)
                                    : (g.status == StatusPagamento.atrasado
                                        ? const Color(0xFFEF4444)
                                        : kAlnTextSec),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(brl(g.valorMensal), style: alnText(11.5, weight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
