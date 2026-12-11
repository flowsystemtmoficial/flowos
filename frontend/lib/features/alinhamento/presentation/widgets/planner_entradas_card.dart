import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/zona_hub.dart';
import '../alinhamento_theme.dart';
import '../assistente_bot.dart' show abrirAssistente;
import '../piramide_screen.dart' show brl;
import '../services/planner_financeiro_pdf_service.dart';
import 'planner_entradas_dialog.dart';

/// Cores temáticas para as barras de categoria de receitas
const _kCoresCategoriasEntrada = [
  Color(0xFF10B981), // Esmeralda
  Color(0xFF06B6D4), // Ciano
  Color(0xFF8B5CF6), // Roxo
  Color(0xFFF59E0B), // Âmbar
  Color(0xFFEC4899), // Rosa
  Color(0xFF3B82F6), // Azul
];

String _ddmm(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

/// Card premium e aprimorado de Entradas do Mês.
/// Consolida receitas totais, recebidas, a receber, categorias e lançamentos com ações rápidas.
class PlannerEntradasCard extends ConsumerStatefulWidget {
  final PlannerFinanceiro planner;

  const PlannerEntradasCard({
    super.key,
    required this.planner,
  });

  @override
  ConsumerState<PlannerEntradasCard> createState() => _PlannerEntradasCardState();
}

class _PlannerEntradasCardState extends ConsumerState<PlannerEntradasCard> {
  String _filtro = 'todas'; // 'todas', 'recebidas', 'pendentes', 'mensal'

  @override
  Widget build(BuildContext context) {
    final p = widget.planner;
    final entradas = p.entradas;

    final totalMes = entradas.totalMes > 0 ? entradas.totalMes : (p.financas.rendaMensal ?? 0.0);
    final recebido = entradas.totalRecebido;
    final aReceber = entradas.totalPrevisto > 0
        ? entradas.totalPrevisto
        : (totalMes > recebido ? totalMes - recebido : 0.0);

    final totalReal = math.max(totalMes, recebido + aReceber);
    final pctRecebido = totalReal > 0
        ? ((recebido / totalReal) * 100).clamp(0, aReceber > 0 ? 99 : 100).toInt()
        : 0;

    final pendentes = entradas.itens.where((e) => !e.recebido).toList();
    final recebidas = entradas.itens.where((e) => e.recebido).toList();
    final recorrentes = entradas.itens.where((e) => e.recorrencia == 'mensal').toList();

    // Agrupamento por categorias de receita
    final Map<String, double> categoriasMap = {};
    for (final item in entradas.itens) {
      final cat = item.categoria.trim().isEmpty ? 'Outros' : item.categoria.trim();
      categoriasMap[cat] = (categoriasMap[cat] ?? 0.0) + item.valor;
    }
    if (categoriasMap.isEmpty && totalReal > 0) {
      categoriasMap['Salário / Renda'] = totalReal;
    }
    final categoriasLista = categoriasMap.entries
        .map((e) => (categoria: e.key, total: e.value))
        .toList()
      ..sort((a, b) => b.total.compareTo(a.total));

    // Filtragem de itens
    final itensExibidos = switch (_filtro) {
      'recebidas' => recebidas,
      'pendentes' => pendentes,
      'mensal' => recorrentes,
      _ => entradas.itens,
    };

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
          // ── Header Principal ─────────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF059669), Color(0xFF10B981)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF10B981).withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(Icons.arrow_downward_rounded, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('💵 Entradas e receitas do mês', style: alnText(15.5, weight: FontWeight.w800)),
                    const SizedBox(height: 1),
                    Text(
                      'Salários, pró-labore, freelas, vendas e investimentos',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              if (aReceber <= 0 && recebido > 0 && pctRecebido >= 100)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle_outline_rounded, size: 13, color: Color(0xFF10B981)),
                      const SizedBox(width: 4),
                      Text(
                        '100% recebido',
                        style: alnText(10.5, weight: FontWeight.w700, color: const Color(0xFF10B981)),
                      ),
                    ],
                  ),
                )
              else if (recebido > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF06B6D4).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFF06B6D4).withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.timelapse_rounded, size: 13, color: Color(0xFF06B6D4)),
                      const SizedBox(width: 4),
                      Text(
                        '$pctRecebido% recebido',
                        style: alnText(10.5, weight: FontWeight.w700, color: const Color(0xFF06B6D4)),
                      ),
                    ],
                  ),
                )
              else if (pendentes.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.schedule_rounded, size: 13, color: Color(0xFFF59E0B)),
                      const SizedBox(width: 4),
                      Text(
                        '${pendentes.length} a receber',
                        style: alnText(10.5, weight: FontWeight.w700, color: const Color(0xFFF59E0B)),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          const SizedBox(height: 16),

          // ── Painel de KPIs das Entradas ──────────────────────────────────
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: kAlnSurfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kAlnBorder.withValues(alpha: 0.7)),
            ),
            child: Column(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isCompact = constraints.maxWidth < 420;
                    if (isCompact) {
                      return Column(
                        children: [
                          _kpiItem(
                            label: 'Total de Entradas',
                            valor: brl(totalReal),
                            corValor: Colors.white,
                            subtexto: 'Total previsto no mês',
                            icone: Icons.savings_rounded,
                            corIcone: Colors.white70,
                          ),
                          const Divider(color: kAlnBorder, height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: _kpiItem(
                                  label: 'Recebido no Mês',
                                  valor: brl(recebido),
                                  corValor: const Color(0xFF10B981),
                                  subtexto: '$pctRecebido% na conta',
                                  icone: Icons.check_circle_rounded,
                                  corIcone: const Color(0xFF10B981),
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 40,
                                color: kAlnBorder,
                                margin: const EdgeInsets.symmetric(horizontal: 8),
                              ),
                              Expanded(
                                child: _kpiItem(
                                  label: 'A Receber',
                                  valor: brl(aReceber),
                                  corValor: const Color(0xFF06B6D4),
                                  subtexto: '${pendentes.length} pendentes',
                                  icone: Icons.schedule_rounded,
                                  corIcone: const Color(0xFF06B6D4),
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(
                          child: _kpiItem(
                            label: 'Total de Entradas',
                            valor: brl(totalReal),
                            corValor: Colors.white,
                            subtexto: 'Previsto no mês',
                            icone: Icons.savings_rounded,
                            corIcone: Colors.white70,
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 44,
                          color: kAlnBorder,
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        Expanded(
                          child: _kpiItem(
                            label: 'Recebido no Mês',
                            valor: brl(recebido),
                            corValor: const Color(0xFF10B981),
                            subtexto: '$pctRecebido% na conta',
                            icone: Icons.check_circle_rounded,
                            corIcone: const Color(0xFF10B981),
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 44,
                          color: kAlnBorder,
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        Expanded(
                          child: _kpiItem(
                            label: 'A Receber',
                            valor: brl(aReceber),
                            corValor: const Color(0xFF06B6D4),
                            subtexto: '${pendentes.length} pendentes',
                            icone: Icons.schedule_rounded,
                            corIcone: const Color(0xFF06B6D4),
                          ),
                        ),
                      ],
                    );
                  },
                ),

                if (totalReal > 0) ...[
                  const Divider(color: kAlnBorder, height: 20),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Progresso de recebimento no mês',
                            style: alnText(12, color: kAlnTextSec, weight: FontWeight.w700),
                          ),
                          Text(
                            '$pctRecebido%',
                            style: alnText(
                              12,
                              color: pctRecebido >= 100 ? const Color(0xFF10B981) : const Color(0xFF06B6D4),
                              weight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: (totalReal > 0 ? (recebido / totalReal) : 0.0).clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: kAlnBorder,
                          valueColor: AlwaysStoppedAnimation(
                            (aReceber <= 0 && pctRecebido >= 100)
                                ? const Color(0xFF10B981)
                                : const Color(0xFF06B6D4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        (aReceber <= 0 && pctRecebido >= 100)
                            ? '🎉 100% das receitas previstas já caíram na conta!'
                            : 'Faltam ${brl(aReceber)} para completar o total previsto.',
                        style: alnText(11, color: kAlnTextSec),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // ── Fontes de Renda por Categoria ─────────────────────────────────
          if (categoriasLista.isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.pie_chart_outline_rounded, size: 15, color: kAlnTextSec),
                const SizedBox(width: 6),
                Text(
                  'Fontes de Renda por Categoria',
                  style: alnText(12.5, weight: FontWeight.w700, color: kAlnTextSec),
                ),
                const Spacer(),
                Text('${categoriasLista.length} categorias', style: alnText(11, color: kAlnTextSec)),
              ],
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < categoriasLista.length; i++) ...[
              _buildCategoriaLinha(
                categoria: categoriasLista[i].categoria,
                total: categoriasLista[i].total,
                totalGeral: totalReal,
                cor: _kCoresCategoriasEntrada[i % _kCoresCategoriasEntrada.length],
              ),
              const SizedBox(height: 7),
            ],
          ],

          // ── Recebimentos do Mês (Lista com Filtros) ──────────────────────
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.payments_rounded, size: 16, color: Color(0xFF10B981)),
              const SizedBox(width: 6),
              Text('Recebimentos do Mês', style: alnText(13.5, weight: FontWeight.w700)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${entradas.itens.length}',
                  style: alnText(11, weight: FontWeight.w700, color: Colors.white70),
                ),
              ),
              const Spacer(),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => PlannerFinanceiroPdfService.gerarRelatorioEntradas(context, ref),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 15, color: Color(0xFF10B981)),
                label: Text(
                  'PDF Entradas',
                  style: alnText(11.5, color: const Color(0xFF10B981), weight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 6),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => showDialogEntrada(context, ref),
                icon: const Icon(Icons.add_rounded, size: 16, color: Color(0xFF10B981)),
                label: Text(
                  'Nova entrada',
                  style: alnText(12, color: const Color(0xFF10B981), weight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Chips de filtro rápido
          if (entradas.itens.isNotEmpty) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _filtroChip('todas', 'Todas (${entradas.itens.length})'),
                  const SizedBox(width: 6),
                  _filtroChip('recebidas', 'Recebidas (${recebidas.length})', corAtiva: const Color(0xFF10B981)),
                  const SizedBox(width: 6),
                  _filtroChip('pendentes', 'A receber (${pendentes.length})', corAtiva: const Color(0xFF06B6D4)),
                  const SizedBox(width: 6),
                  _filtroChip('mensal', 'Recorrentes (${recorrentes.length})', corAtiva: const Color(0xFF8B5CF6)),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],

          if (itensExibidos.isEmpty)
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
                  const Icon(Icons.savings_outlined, size: 28, color: Color(0xFF10B981)),
                  const SizedBox(height: 8),
                  Text(
                    entradas.itens.isEmpty
                        ? 'Nenhuma entrada adicionada neste mês'
                        : 'Nenhuma entrada neste filtro',
                    style: alnText(13, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Cadastre falando com o Tri 🤖 ou pelo Telegram (ex: "Recebi 1500 salário") para compor seu fluxo.',
                    textAlign: TextAlign.center,
                    style: alnText(11.5, color: kAlnTextSec),
                  ),
                ],
              ),
            )
          else
            for (final item in itensExibidos) ...[
              _ItemEntradaAprimorado(item: item),
              const SizedBox(height: 6),
            ],

          // ── Botão de Rodapé ──────────────────────────────────────────────
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              await abrirAssistente(context, fluxo: 'entrada');
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.smart_toy_rounded, size: 16, color: Color(0xFF10B981)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Adicione novas receitas pelo Tri ou Telegram',
                          style: alnText(12.5, weight: FontWeight.w700),
                        ),
                        Text(
                          'Diga "Recebi 1500 salário" no chat ou lance novas fontes de renda',
                          style: alnText(10.5, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded, size: 13, color: Colors.white38),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filtroChip(String chave, String label, {Color corAtiva = const Color(0xFF10B981)}) {
    final ativo = _filtro == chave;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _filtro = chave),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: ativo ? corAtiva.withValues(alpha: 0.15) : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: ativo ? corAtiva.withValues(alpha: 0.4) : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Text(
          label,
          style: alnText(
            11,
            weight: ativo ? FontWeight.w700 : FontWeight.w500,
            color: ativo ? corAtiva : kAlnTextSec,
          ),
        ),
      ),
    );
  }

  Widget _kpiItem({
    required String label,
    required String valor,
    required Color corValor,
    required String subtexto,
    required IconData icone,
    required Color corIcone,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icone, size: 12.5, color: corIcone),
            const SizedBox(width: 4),
            Text(label, style: alnText(11, color: kAlnTextSec, weight: FontWeight.w600)),
          ],
        ),
        const SizedBox(height: 3),
        Text(valor, style: alnText(16, weight: FontWeight.w900, color: corValor)),
        const SizedBox(height: 1),
        Text(subtexto, style: alnText(10.5, color: kAlnTextSec)),
      ],
    );
  }

  Widget _buildCategoriaLinha({
    required String categoria,
    required double total,
    required double totalGeral,
    required Color cor,
  }) {
    final pct = totalGeral > 0 ? (total / totalGeral).clamp(0.0, 1.0) : 0.0;
    final pctFormatado = (pct * 100).toStringAsFixed(0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                categoria,
                style: alnText(12, weight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(brl(total), style: alnText(12, weight: FontWeight.w700)),
            const SizedBox(width: 8),
            Text('$pctFormatado%', style: alnText(11, color: kAlnTextSec)),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 5,
            backgroundColor: kAlnBorder,
            valueColor: AlwaysStoppedAnimation(cor),
          ),
        ),
      ],
    );
  }
}

/// Item aprimorado da lista de recebimentos com ações rápidas e visual espelhado das saídas.
class _ItemEntradaAprimorado extends ConsumerWidget {
  final EntradaItem item;

  const _ItemEntradaAprimorado({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final emoji = emojiDeCategoriaEntrada(item.categoria);
    final dtStr = item.data != null ? _ddmm(item.data!) : '';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: item.recebido ? Colors.white.withValues(alpha: 0.07) : const Color(0xFF06B6D4).withValues(alpha: 0.25),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => showDialogEntrada(context, ref, entrada: item),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                // Ícone/Emoji da categoria
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: item.recebido
                        ? const Color(0xFF10B981).withValues(alpha: 0.12)
                        : const Color(0xFF06B6D4).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(emoji, style: const TextStyle(fontSize: 16)),
                ),
                const SizedBox(width: 10),

                // Descrição, data e categoria
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.descricao,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: alnText(13, weight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (dtStr.isNotEmpty) ...[
                            Text(
                              item.recebido ? 'Recebido $dtStr' : 'Previsto para $dtStr',
                              style: alnText(
                                11,
                                weight: FontWeight.w600,
                                color: item.recebido ? const Color(0xFF10B981) : const Color(0xFF06B6D4),
                              ),
                            ),
                            Text(' · ', style: alnText(11, color: kAlnTextSec)),
                          ],
                          Flexible(
                            child: Text(
                              item.categoria,
                              style: alnText(11, color: kAlnTextSec),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (item.subcategoria != null && item.subcategoria!.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '↳ ${item.subcategoria!}',
                                style: alnText(9, color: Colors.white70, weight: FontWeight.w600),
                              ),
                            ),
                          ],
                          if (item.formaPagamento.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFF06B6D4).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                item.formaPagamento.toUpperCase(),
                                style: alnText(8.5, color: const Color(0xFF67E8F9), weight: FontWeight.w700),
                              ),
                            ),
                          ],
                          if (item.significado > 0) ...[
                            const SizedBox(width: 4),
                            Text('⭐${item.significado}', style: alnText(10, color: const Color(0xFFFBBF24), weight: FontWeight.w700)),
                          ],
                          if (item.recorrencia == 'mensal') ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xFF8B5CF6).withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'Mensal',
                                style: alnText(8.5, color: const Color(0xFFC4B5FD), weight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                // Valor e Badges de Status (Recebido e Entrou na Conta)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '+ ${brl(item.valor)}',
                      style: alnText(12.5, weight: FontWeight.w900, color: const Color(0xFF10B981)),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Toggle Recebido / Previsto
                        InkWell(
                          onTap: () => alternarStatusRecebido(context, ref, item),
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: item.recebido
                                  ? const Color(0xFF10B981).withValues(alpha: 0.15)
                                  : const Color(0xFF06B6D4).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: item.recebido
                                    ? const Color(0xFF10B981).withValues(alpha: 0.4)
                                    : const Color(0xFF06B6D4).withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  item.recebido ? Icons.check_circle_rounded : Icons.schedule_rounded,
                                  size: 10,
                                  color: item.recebido ? const Color(0xFF10B981) : const Color(0xFF06B6D4),
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  item.recebido ? 'Recebido' : 'Previsto',
                                  style: alnText(
                                    9,
                                    weight: FontWeight.w700,
                                    color: item.recebido ? const Color(0xFF10B981) : const Color(0xFF06B6D4),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        // Toggle Entrou na Conta
                        InkWell(
                          onTap: () => alternarEntrouNaConta(context, ref, item),
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(
                              color: item.entrouNaConta
                                  ? const Color(0xFF059669).withValues(alpha: 0.20)
                                  : Colors.white.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: item.entrouNaConta
                                    ? const Color(0xFF10B981).withValues(alpha: 0.4)
                                    : Colors.white.withValues(alpha: 0.10),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  item.entrouNaConta ? Icons.account_balance_rounded : Icons.account_balance_outlined,
                                  size: 10,
                                  color: item.entrouNaConta ? const Color(0xFF10B981) : Colors.white60,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  item.entrouNaConta ? 'Na conta' : 'Pendente',
                                  style: alnText(
                                    9,
                                    weight: FontWeight.w700,
                                    color: item.entrouNaConta ? const Color(0xFF10B981) : Colors.white60,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(width: 4),

                // Botões de Ação Rápida (Editar e Excluir)
                IconButton(
                  tooltip: 'Editar entrada',
                  icon: const Icon(Icons.edit_outlined, size: 16, color: Colors.white70),
                  splashRadius: 16,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  onPressed: () => showDialogEntrada(context, ref, entrada: item),
                ),
                IconButton(
                  tooltip: 'Excluir entrada',
                  icon: const Icon(Icons.delete_outline_rounded, size: 17, color: Color(0xFFEF4444)),
                  splashRadius: 16,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  onPressed: () => confirmarExcluirEntrada(context, ref, item),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
