import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../financeiro/data/financeiro_repository.dart' show saidasProvider;
import '../../../financeiro/data/saida.dart';
import '../../data/alinhamento_repository.dart' show mesSelecionadoPlannerProvider, plannerFinanceiroProvider;
import '../../data/zona_hub.dart';

class PlannerFinanceiroPdfService {
  static const _kMesesNomes = [
    'Janeiro',
    'Fevereiro',
    'Março',
    'Abril',
    'Maio',
    'Junho',
    'Julho',
    'Agosto',
    'Setembro',
    'Outubro',
    'Novembro',
    'Dezembro',
  ];

  static String _formatarMesExtenso(String yyyyMm) {
    final partes = yyyyMm.split('-');
    if (partes.length < 2) return yyyyMm;
    final ano = int.tryParse(partes[0]) ?? DateTime.now().year;
    final mes = int.tryParse(partes[1]) ?? 1;
    final nomeMes = (mes >= 1 && mes <= 12) ? _kMesesNomes[mes - 1] : 'Mês $mes';
    return '$nomeMes de $ano';
  }

  static String _brl(num? v) {
    final val = (v ?? 0.0).toDouble();
    return NumberFormat.currency(locale: 'pt_BR', symbol: 'R\$ ').format(val);
  }

  static String _fmtData(DateTime? d) {
    if (d == null) return '-';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  /// Gera e abre o visualizador/impressão de PDF com todo o relatório financeiro do mês ativo.
  static Future<void> gerarRelatorio(BuildContext context, WidgetRef ref) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            SizedBox(width: 12),
            Text('Gerando relatório financeiro completo em PDF...'),
          ],
        ),
        duration: Duration(seconds: 2),
      ),
    );

    try {
      final mesAtivo = ref.read(mesSelecionadoPlannerProvider);
      final plannerAsync = ref.read(plannerFinanceiroProvider);
      final PlannerFinanceiro planner =
          plannerAsync.value ?? await ref.read(plannerFinanceiroProvider.future);

      // Busca saídas detalhadas completas do repositório (com fallback se vazio)
      List<Saida> todasSaidas = [];
      try {
        final payload = await ref.read(saidasProvider.future);
        todasSaidas = payload.saidas;
      } catch (_) {
        // Fallback para as saídas do próprio planner
      }

      final catPorDescricao = <String, String>{};
      for (final t in todasSaidas) {
        catPorDescricao[t.id] = t.categoria;
        catPorDescricao[t.descricao.trim().toLowerCase()] = t.categoria;
      }

      final doc = pw.Document();

      // Carrega fontes de forma resiliente
      pw.Font fontRegular;
      pw.Font fontBold;
      try {
        fontRegular = await PdfGoogleFonts.interRegular();
        fontBold = await PdfGoogleFonts.interBold();
      } catch (_) {
        fontRegular = pw.Font.helvetica();
        fontBold = pw.Font.helveticaBold();
      }

      final mesExtenso = _formatarMesExtenso(mesAtivo);
      final agora = DateTime.now();
      final dataGeracao =
          '${agora.day.toString().padLeft(2, '0')}/${agora.month.toString().padLeft(2, '0')}/${agora.year} às ${agora.hour.toString().padLeft(2, '0')}:${agora.minute.toString().padLeft(2, '0')}';

      // Cálculos consolidados
      final entradasTotal = planner.entradas.totalMes;
      final entradasRecebido = planner.entradas.totalRecebido;
      final entradasPrevisto = planner.entradas.totalPrevisto;

      final pago = planner.pagoNoMes ?? 0.0;
      final aPagar = planner.aPagarNoMes ?? 0.0;
      final compromissoTotal = (planner.compromissoMensal != null && planner.compromissoMensal! > 0)
          ? planner.compromissoMensal!
          : (pago + aPagar);

      final saldoMargem = entradasTotal - compromissoTotal;
      final pctQuitado = compromissoTotal > 0 ? ((pago / compromissoTotal) * 100).clamp(0, 100).toInt() : 0;

      // Cores para o PDF
      final cPrimary = PdfColor.fromHex('#7C3AED');
      final cDark = PdfColor.fromHex('#0F172A');
      final cTextSec = PdfColor.fromHex('#64748B');
      final cBgCard = PdfColor.fromHex('#F8FAFC');
      final cBorder = PdfColor.fromHex('#E2E8F0');
      final cGreen = PdfColor.fromHex('#059669');
      final cRed = PdfColor.fromHex('#DC2626');
      final cAmber = PdfColor.fromHex('#D97706');

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          header: (ctx) => pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 14),
            padding: const pw.EdgeInsets.only(bottom: 10),
            decoration: pw.BoxDecoration(
              border: pw.Border(bottom: pw.BorderSide(color: cPrimary, width: 2)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: pw.BoxDecoration(
                            color: cPrimary,
                            borderRadius: pw.BorderRadius.circular(4),
                          ),
                          child: pw.Text(
                            'FLOWOS · TRIFORCE',
                            style: pw.TextStyle(
                              font: fontBold,
                              fontSize: 8,
                              color: PdfColors.white,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ),
                        pw.SizedBox(width: 8),
                        pw.Text(
                          'RELATÓRIO FINANCEIRO',
                          style: pw.TextStyle(
                            font: fontBold,
                            fontSize: 13,
                            color: cDark,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      'Mês de Referência: $mesExtenso',
                      style: pw.TextStyle(
                        font: fontBold,
                        fontSize: 11,
                        color: cPrimary,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Emissão: $dataGeracao',
                      style: pw.TextStyle(font: fontRegular, fontSize: 8, color: cTextSec),
                    ),
                    pw.Text(
                      'Documento Consolidado',
                      style: pw.TextStyle(font: fontRegular, fontSize: 8, color: cTextSec),
                    ),
                  ],
                ),
              ],
            ),
          ),
          footer: (ctx) => pw.Container(
            margin: const pw.EdgeInsets.only(top: 10),
            padding: const pw.EdgeInsets.only(top: 8),
            decoration: pw.BoxDecoration(
              border: pw.Border(top: pw.BorderSide(color: cBorder, width: 0.8)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'FlowOS Triforce · Planejamento e Inteligência Financeira',
                  style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cTextSec),
                ),
                pw.Text(
                  'Página ${ctx.pageNumber} de ${ctx.pagesCount}',
                  style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cTextSec),
                ),
              ],
            ),
          ),
          build: (ctx) {
            return [
              // ── 1. CARDS DE RESUMO EXECUTIVO ─────────────────────────────
              pw.Row(
                children: [
                  // Total Entradas
                  pw.Expanded(
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(10),
                      decoration: pw.BoxDecoration(
                        color: cBgCard,
                        borderRadius: pw.BorderRadius.circular(8),
                        border: pw.Border.all(color: cBorder),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('ENTRADAS TOTAIS',
                              style: pw.TextStyle(font: fontBold, fontSize: 8, color: cGreen, letterSpacing: 0.5)),
                          pw.SizedBox(height: 4),
                          pw.Text(_brl(entradasTotal),
                              style: pw.TextStyle(font: fontBold, fontSize: 13, color: cDark)),
                          pw.SizedBox(height: 3),
                          pw.Text('Recebido: ${_brl(entradasRecebido)}',
                              style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cTextSec)),
                          pw.Text('A Receber: ${_brl(entradasPrevisto)}',
                              style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cTextSec)),
                        ],
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 8),

                  // Total Saídas
                  pw.Expanded(
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(10),
                      decoration: pw.BoxDecoration(
                        color: cBgCard,
                        borderRadius: pw.BorderRadius.circular(8),
                        border: pw.Border.all(color: cBorder),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('SAÍDAS E CONTAS',
                              style: pw.TextStyle(font: fontBold, fontSize: 8, color: cRed, letterSpacing: 0.5)),
                          pw.SizedBox(height: 4),
                          pw.Text(_brl(compromissoTotal),
                              style: pw.TextStyle(font: fontBold, fontSize: 13, color: cDark)),
                          pw.SizedBox(height: 3),
                          pw.Text('Pago: ${_brl(pago)}',
                              style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cTextSec)),
                          pw.Text('A Pagar: ${_brl(aPagar)}',
                              style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cTextSec)),
                        ],
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 8),

                  // Margem Livre / Saldo
                  pw.Expanded(
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(10),
                      decoration: pw.BoxDecoration(
                        color: saldoMargem >= 0 ? PdfColor.fromHex('#F0FDF4') : PdfColor.fromHex('#FEF2F2'),
                        borderRadius: pw.BorderRadius.circular(8),
                        border: pw.Border.all(color: saldoMargem >= 0 ? cGreen : cRed, width: 1),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('MARGEM LIVRE / SALDO',
                              style: pw.TextStyle(
                                font: fontBold,
                                fontSize: 8,
                                color: saldoMargem >= 0 ? cGreen : cRed,
                                letterSpacing: 0.5,
                              )),
                          pw.SizedBox(height: 4),
                          pw.Text(_brl(saldoMargem),
                              style: pw.TextStyle(
                                font: fontBold,
                                fontSize: 13,
                                color: saldoMargem >= 0 ? cGreen : cRed,
                              )),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            saldoMargem >= 0 ? 'Superávit no período' : 'Déficit previsto',
                            style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cTextSec),
                          ),
                          pw.Text(
                            'Quitação: $pctQuitado% das contas',
                            style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cDark),
                          ),
                        ],
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 8),

                  // Reserva / Segurança
                  pw.Expanded(
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(10),
                      decoration: pw.BoxDecoration(
                        color: cBgCard,
                        borderRadius: pw.BorderRadius.circular(8),
                        border: pw.Border.all(color: cBorder),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('SEGURANÇA FINANCEIRA',
                              style: pw.TextStyle(font: fontBold, fontSize: 8, color: cPrimary, letterSpacing: 0.5)),
                          pw.SizedBox(height: 4),
                          pw.Text(
                            planner.financas.reservaAtual != null ? _brl(planner.financas.reservaAtual) : 'Não configurada',
                            style: pw.TextStyle(font: fontBold, fontSize: 13, color: cDark),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            planner.financas.mesesReserva != null
                                ? '${planner.financas.mesesReserva!.toStringAsFixed(1)} meses de reserva'
                                : 'Meta: ${planner.financas.reservaMetaMeses} meses',
                            style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cTextSec),
                          ),
                          pw.Text(
                            planner.financas.rendaMensal != null
                                ? 'Renda base: ${_brl(planner.financas.rendaMensal)}'
                                : 'Sem renda base',
                            style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cTextSec),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 16),

              // ── 2. ESTRUTURA ESTRATÉGICA DE CATEGORIAS E SUBCATEGORIAS ────
              if (planner.categorias.isNotEmpty) ...[
                pw.Text('ANÁLISE ESTRATÉGICA POR ÁREAS, CATEGORIAS E SUBCATEGORIAS',
                    style: pw.TextStyle(font: fontBold, fontSize: 10, color: cDark, letterSpacing: 0.5)),
                pw.SizedBox(height: 6),
                pw.TableHelper.fromTextArray(
                  border: pw.TableBorder(
                    horizontalInside: pw.BorderSide(color: cBorder, width: 0.5),
                    bottom: pw.BorderSide(color: cBorder, width: 1),
                  ),
                  headerStyle: pw.TextStyle(font: fontBold, fontSize: 7, color: cDark),
                  headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F1F5F9')),
                  cellStyle: pw.TextStyle(font: fontRegular, fontSize: 7, color: cDark),
                  cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(3.4),
                    1: const pw.FlexColumnWidth(1.3),
                    2: const pw.FlexColumnWidth(1.6),
                    3: const pw.FlexColumnWidth(1.7),
                    4: const pw.FlexColumnWidth(1.7),
                    5: const pw.FlexColumnWidth(1.7),
                    6: const pw.FlexColumnWidth(1.2),
                    7: const pw.FlexColumnWidth(1.8),
                  },
                  cellAlignments: {
                    0: pw.Alignment.centerLeft,
                    1: pw.Alignment.centerLeft,
                    2: pw.Alignment.center,
                    3: pw.Alignment.centerRight,
                    4: pw.Alignment.centerRight,
                    5: pw.Alignment.centerRight,
                    6: pw.Alignment.centerRight,
                    7: pw.Alignment.center,
                  },
                  headers: [
                    'Área / Subcategoria',
                    'Tipo',
                    'Felicidade / Significado',
                    'Gasto Real',
                    'Meta Mensal',
                    'Teto Máximo',
                    '% Gasto',
                    'Saúde / Status',
                  ],
                  data: [
                    for (final cat in planner.categorias) ...[
                      // Linha da Categoria Principal
                      [
                        '● ${cat.nome.toUpperCase()}',
                        cat.tipo.toUpperCase(),
                        '${cat.felicidade}/10 · ${cat.significado}/10',
                        _brl(cat.totalGasto),
                        cat.orcamentoMensal > 0 ? _brl(cat.orcamentoMensal) : '-',
                        cat.orcamentoMaximo > 0 ? _brl(cat.orcamentoMaximo) : '-',
                        cat.orcamentoMensal > 0 ? '${cat.pctGastoMensal.toStringAsFixed(0)}%' : '-',
                        cat.statusOrcamento,
                      ],
                      // Subcategorias filhas
                      for (final sub in cat.subcategorias)
                        [
                          '   ↳ ${sub.nome}',
                          sub.tipo,
                          '${sub.felicidade}/10 · ${sub.significado}/10',
                          _brl(sub.totalGasto),
                          sub.orcamentoMensal > 0 ? _brl(sub.orcamentoMensal) : '-',
                          sub.orcamentoMaximo > 0 ? _brl(sub.orcamentoMaximo) : '-',
                          sub.orcamentoMensal > 0 ? '${sub.pctGastoMensal.toStringAsFixed(0)}%' : '-',
                          sub.statusOrcamento,
                        ],
                    ],
                    // Totalizador
                    [
                      'TOTAL CONSOLIDADO',
                      '-',
                      '-',
                      _brl(planner.categorias.fold<double>(0.0, (acc, x) => acc + x.totalGasto)),
                      _brl(planner.categorias.fold<double>(0.0, (acc, x) => acc + x.orcamentoMensal)),
                      _brl(planner.categorias.fold<double>(0.0, (acc, x) => acc + x.orcamentoMaximo)),
                      '-',
                      'Consolidado',
                    ],
                  ],
                ),
                pw.SizedBox(height: 16),
              ] else if (planner.porCategoria.isNotEmpty) ...[
                pw.Text('DISTRIBUIÇÃO DE DESPESAS POR CATEGORIA',
                    style: pw.TextStyle(font: fontBold, fontSize: 10, color: cDark, letterSpacing: 0.5)),
                pw.SizedBox(height: 6),
                pw.TableHelper.fromTextArray(
                  border: pw.TableBorder(
                    horizontalInside: pw.BorderSide(color: cBorder, width: 0.5),
                    bottom: pw.BorderSide(color: cBorder, width: 1),
                  ),
                  headerStyle: pw.TextStyle(font: fontBold, fontSize: 8.5, color: cDark),
                  headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F1F5F9')),
                  cellStyle: pw.TextStyle(font: fontRegular, fontSize: 8, color: cDark),
                  cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(3),
                    1: const pw.FlexColumnWidth(2),
                    2: const pw.FlexColumnWidth(1.5),
                  },
                  cellAlignments: {
                    0: pw.Alignment.centerLeft,
                    1: pw.Alignment.centerRight,
                    2: pw.Alignment.centerRight,
                  },
                  headers: ['Categoria', 'Total Comprometido', '% do Total'],
                  data: [
                    for (final c in planner.porCategoria)
                      [
                        c.categoria,
                        _brl(c.total),
                        compromissoTotal > 0
                            ? '${((c.total / compromissoTotal) * 100).toStringAsFixed(1)}%'
                            : '-',
                      ],
                    // Totalizador
                    [
                      'TOTAL DAS CATEGORIAS',
                      _brl(planner.porCategoria.fold<double>(0.0, (acc, x) => acc + x.total)),
                      '100.0%',
                    ],
                  ],
                ),
                pw.SizedBox(height: 16),
              ],

              // ── 3. DETALHAMENTO DE ENTRADAS DO MÊS ────────────────────────
              pw.Text('ENTRADAS E RECEITAS DO MÊS (${planner.entradas.itens.length})',
                  style: pw.TextStyle(font: fontBold, fontSize: 10, color: cDark, letterSpacing: 0.5)),
              pw.SizedBox(height: 6),
              if (planner.entradas.itens.isEmpty)
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: cBgCard,
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(color: cBorder),
                  ),
                  child: pw.Text('Nenhuma entrada registrada para este mês.',
                      style: pw.TextStyle(font: fontRegular, fontSize: 8.5, color: cTextSec)),
                )
              else ...[
                pw.TableHelper.fromTextArray(
                  border: pw.TableBorder(
                    horizontalInside: pw.BorderSide(color: cBorder, width: 0.5),
                    bottom: pw.BorderSide(color: cBorder, width: 1),
                  ),
                  headerStyle: pw.TextStyle(font: fontBold, fontSize: 8, color: cDark),
                  headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F1F5F9')),
                  cellStyle: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cDark),
                  cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3.5),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(2.6),
                    1: const pw.FlexColumnWidth(2.2),
                    2: const pw.FlexColumnWidth(1.2),
                    3: const pw.FlexColumnWidth(1.2),
                    4: const pw.FlexColumnWidth(1.1),
                    5: const pw.FlexColumnWidth(1.1),
                    6: const pw.FlexColumnWidth(1.6),
                  },
                  cellAlignments: {
                    0: pw.Alignment.centerLeft,
                    1: pw.Alignment.centerLeft,
                    2: pw.Alignment.center,
                    3: pw.Alignment.center,
                    4: pw.Alignment.center,
                    5: pw.Alignment.center,
                    6: pw.Alignment.centerRight,
                  },
                  headers: ['Descrição', 'Categoria / Subcategoria', 'Forma Pagto', 'Data', 'Recebido', 'Na Conta', 'Valor'],
                  data: [
                    for (final item in planner.entradas.itens)
                      [
                        item.descricao,
                        '${item.categoria}${(item.subcategoria != null && item.subcategoria!.isNotEmpty) ? ' / ${item.subcategoria!}' : ''}',
                        item.formaPagamento.toUpperCase(),
                        _fmtData(item.data),
                        item.recebido ? 'Sim' : 'Pendente',
                        item.entrouNaConta ? 'Sim' : 'Não',
                        _brl(item.valor),
                      ],
                    [
                      'SUBTOTAL DE ENTRADAS',
                      '-',
                      '-',
                      '-',
                      '${planner.entradas.itens.where((e) => e.recebido).length} recebidas',
                      '${planner.entradas.itens.where((e) => e.entrouNaConta).length} na conta',
                      _brl(entradasTotal),
                    ],
                  ],
                ),
              ],
              pw.SizedBox(height: 16),

              // ── 4. DETALHAMENTO DE CONTAS E SAÍDAS DO MÊS ───────────────────
              pw.Text(
                'CONTAS E SAÍDAS DO MÊS (${planner.proximas.isNotEmpty ? planner.proximas.length : todasSaidas.length})',
                style: pw.TextStyle(font: fontBold, fontSize: 10, color: cDark, letterSpacing: 0.5),
              ),
              pw.SizedBox(height: 6),
              if (planner.proximas.isEmpty && todasSaidas.isEmpty)
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: cBgCard,
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(color: cBorder),
                  ),
                  child: pw.Text('Nenhuma saída ou conta cadastrada no momento.',
                      style: pw.TextStyle(font: fontRegular, fontSize: 8.5, color: cTextSec)),
                )
              else if (planner.proximas.isNotEmpty) ...[
                // Usa os vencimentos do próprio mês do planner com novos campos
                pw.TableHelper.fromTextArray(
                  border: pw.TableBorder(
                    horizontalInside: pw.BorderSide(color: cBorder, width: 0.5),
                    bottom: pw.BorderSide(color: cBorder, width: 1),
                  ),
                  headerStyle: pw.TextStyle(font: fontBold, fontSize: 8, color: cDark),
                  headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F1F5F9')),
                  cellStyle: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cDark),
                  cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3.5),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(2.6),
                    1: const pw.FlexColumnWidth(2.2),
                    2: const pw.FlexColumnWidth(1.2),
                    3: const pw.FlexColumnWidth(1.2),
                    4: const pw.FlexColumnWidth(1.1),
                    5: const pw.FlexColumnWidth(1.1),
                    6: const pw.FlexColumnWidth(1.6),
                  },
                  cellAlignments: {
                    0: pw.Alignment.centerLeft,
                    1: pw.Alignment.centerLeft,
                    2: pw.Alignment.center,
                    3: pw.Alignment.center,
                    4: pw.Alignment.center,
                    5: pw.Alignment.center,
                    6: pw.Alignment.centerRight,
                  },
                  headers: ['Descrição da Conta', 'Categoria / Subcategoria', 'Forma Pagto', 'Vencimento', 'Status', 'Saiu Conta', 'Valor'],
                  data: [
                    for (final s in planner.proximas)
                      [
                        s.descricao,
                        '${s.categoria}${(s.subcategoria != null && s.subcategoria!.isNotEmpty) ? ' / ${s.subcategoria!}' : ''}',
                        s.formaPagamento.toUpperCase(),
                        _fmtData(s.dia),
                        s.status == 'pago'
                            ? 'Pago'
                            : (s.status == 'atrasado'
                                ? 'Atrasado'
                                : (s.status == 'vence_hoje' ? 'Vence Hoje' : 'Pendente')),
                        s.saiuDaConta ? 'Sim' : 'Não',
                        _brl(s.valor),
                      ],
                    [
                      'SUBTOTAL DE CONTAS E SAÍDAS',
                      '-',
                      '-',
                      '-',
                      'Quitado: $pctQuitado%',
                      '${planner.proximas.where((e) => e.saiuDaConta).length} debitadas',
                      _brl(compromissoTotal),
                    ],
                  ],
                ),
              ] else ...[
                // Se o planner.proximas estiver vazio mas houver saídas no repositório
                pw.TableHelper.fromTextArray(
                  border: pw.TableBorder(
                    horizontalInside: pw.BorderSide(color: cBorder, width: 0.5),
                    bottom: pw.BorderSide(color: cBorder, width: 1),
                  ),
                  headerStyle: pw.TextStyle(font: fontBold, fontSize: 8.5, color: cDark),
                  headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F1F5F9')),
                  cellStyle: pw.TextStyle(font: fontRegular, fontSize: 8, color: cDark),
                  cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(3),
                    1: const pw.FlexColumnWidth(2),
                    2: const pw.FlexColumnWidth(1.5),
                    3: const pw.FlexColumnWidth(1.8),
                    4: const pw.FlexColumnWidth(2),
                  },
                  cellAlignments: {
                    0: pw.Alignment.centerLeft,
                    1: pw.Alignment.centerLeft,
                    2: pw.Alignment.center,
                    3: pw.Alignment.center,
                    4: pw.Alignment.centerRight,
                  },
                  headers: ['Descrição', 'Categoria', 'Tipo / Recorrência', 'Status', 'Valor Mensal'],
                  data: [
                    for (final s in todasSaidas)
                      [
                        s.descricao,
                        s.categoria,
                        s.parcelado
                            ? 'Parcelado (${s.parcelasPagas ?? 0}/${s.totalParcelas ?? 0})'
                            : s.recorrencia.descrever(s.frequencia),
                        s.status.label,
                        _brl(s.valorMensal),
                      ],
                    [
                      'SUBTOTAL DE SAÍDAS',
                      '-',
                      '-',
                      '-',
                      _brl(todasSaidas.fold<double>(0.0, (acc, s) => acc + s.valorMensal)),
                    ],
                  ],
                ),
              ],
              pw.SizedBox(height: 16),

              // ── 5. INVESTIMENTOS E APORTES DO MÊS ─────────────────────────
              if (planner.investimentos.itens.isNotEmpty) ...[
                pw.Text('INVESTIMENTOS E APORTES DO MÊS (${planner.investimentos.itens.length})',
                    style: pw.TextStyle(font: fontBold, fontSize: 10, color: cDark, letterSpacing: 0.5)),
                pw.SizedBox(height: 6),
                pw.TableHelper.fromTextArray(
                  border: pw.TableBorder(
                    horizontalInside: pw.BorderSide(color: cBorder, width: 0.5),
                    bottom: pw.BorderSide(color: cBorder, width: 1),
                  ),
                  headerStyle: pw.TextStyle(font: fontBold, fontSize: 8, color: cDark),
                  headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F1F5F9')),
                  cellStyle: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cDark),
                  cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3.5),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(2.6),
                    1: const pw.FlexColumnWidth(2.0),
                    2: const pw.FlexColumnWidth(1.8),
                    3: const pw.FlexColumnWidth(1.2),
                    4: const pw.FlexColumnWidth(1.2),
                    5: const pw.FlexColumnWidth(1.1),
                    6: const pw.FlexColumnWidth(1.6),
                  },
                  cellAlignments: {
                    0: pw.Alignment.centerLeft,
                    1: pw.Alignment.centerLeft,
                    2: pw.Alignment.centerLeft,
                    3: pw.Alignment.center,
                    4: pw.Alignment.center,
                    5: pw.Alignment.center,
                    6: pw.Alignment.centerRight,
                  },
                  headers: ['Descrição / Ativo', 'Meta / Subcategoria', 'Instituição', 'Data', 'Investido', 'Saiu Conta', 'Valor'],
                  data: [
                    for (final item in planner.investimentos.itens)
                      [
                        item.descricao,
                        item.subcategoria,
                        item.instituicao ?? '-',
                        _fmtData(item.data),
                        item.investidoNaConta ? 'Sim' : 'Pendente',
                        item.saiuDaConta ? 'Sim' : 'Não',
                        _brl(item.valor),
                      ],
                    [
                      'TOTAL DE APORTES',
                      '-',
                      '-',
                      '-',
                      '${planner.investimentos.itens.where((e) => e.investidoNaConta).length} aplicados',
                      '${planner.investimentos.itens.where((e) => e.saiuDaConta).length} debitados',
                      _brl(planner.investimentos.totalMes),
                    ],
                  ],
                ),
                pw.SizedBox(height: 16),
              ],

              // ── 6. PLANOS E METAS (INVESTIMENTOS VINCULADOS) ───────────────
              if (planner.projetos.isNotEmpty || planner.metas.isNotEmpty) ...[
                pw.Text('PLANOS DE AÇÃO E METAS VINCULADOS AO FINANCEIRO',
                    style: pw.TextStyle(font: fontBold, fontSize: 10, color: cDark, letterSpacing: 0.5)),
                pw.SizedBox(height: 6),
                pw.TableHelper.fromTextArray(
                  border: pw.TableBorder(
                    horizontalInside: pw.BorderSide(color: cBorder, width: 0.5),
                    bottom: pw.BorderSide(color: cBorder, width: 1),
                  ),
                  headerStyle: pw.TextStyle(font: fontBold, fontSize: 8.5, color: cDark),
                  headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F1F5F9')),
                  cellStyle: pw.TextStyle(font: fontRegular, fontSize: 8, color: cDark),
                  cellPadding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  columnWidths: {
                    0: const pw.FlexColumnWidth(3),
                    1: const pw.FlexColumnWidth(2),
                    2: const pw.FlexColumnWidth(2),
                    3: const pw.FlexColumnWidth(2),
                  },
                  cellAlignments: {
                    0: pw.Alignment.centerLeft,
                    1: pw.Alignment.center,
                    2: pw.Alignment.centerRight,
                    3: pw.Alignment.centerRight,
                  },
                  headers: ['Título do Plano / Meta', 'Tipo', 'Orçamento Previsto', 'Investido Real'],
                  data: [
                    for (final p in planner.projetos)
                      [p.titulo, 'Projeto / Ação', _brl(p.orcamento), _brl(p.investido)],
                    for (final m in planner.metas)
                      [m.titulo, 'Meta Anual', _brl(m.orcamento), _brl(m.investido)],
                    [
                      'TOTAL INVESTIDO / ORÇADO',
                      '-',
                      _brl(planner.orcado),
                      _brl(planner.investido),
                    ],
                  ],
                ),
                pw.SizedBox(height: 16),
              ],

              // ── 6. ALERTAS E OBSERVAÇÕES DO SISTEMA ────────────────────────
              if (planner.alertas.isNotEmpty) ...[
                pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#FFFBEB'),
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(color: cAmber, width: 0.8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        children: [
                          pw.Text('NOTAS E ALERTAS DO DIAGNÓSTICO FINANCEIRO',
                              style: pw.TextStyle(font: fontBold, fontSize: 8.5, color: cAmber)),
                        ],
                      ),
                      pw.SizedBox(height: 4),
                      for (final alerta in planner.alertas)
                        pw.Padding(
                          padding: const pw.EdgeInsets.only(bottom: 2),
                          child: pw.Text('• $alerta',
                              style: pw.TextStyle(font: fontRegular, fontSize: 8, color: cDark)),
                        ),
                    ],
                  ),
                ),
              ],
            ];
          },
        ),
      );

      // Abre a janela nativa de impressão/salvar PDF
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => doc.save(),
        name: 'Relatorio_Financeiro_Triforce_${mesAtivo.replaceAll('-', '_')}.pdf',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Falha ao gerar o PDF: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  /// Relatório analítico dedicado exclusivamente para Entradas e Receitas do Mês.
  static Future<void> gerarRelatorioEntradas(BuildContext context, WidgetRef ref) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
            SizedBox(width: 12),
            Text('Gerando relatório analítico de entradas em PDF...'),
          ],
        ),
        duration: Duration(seconds: 2),
      ),
    );

    try {
      final mesAtivo = ref.read(mesSelecionadoPlannerProvider);
      final plannerAsync = ref.read(plannerFinanceiroProvider);
      final PlannerFinanceiro planner =
          plannerAsync.value ?? await ref.read(plannerFinanceiroProvider.future);

      final doc = pw.Document();
      pw.Font fontRegular;
      pw.Font fontBold;
      try {
        fontRegular = await PdfGoogleFonts.interRegular();
        fontBold = await PdfGoogleFonts.interBold();
      } catch (_) {
        fontRegular = pw.Font.helvetica();
        fontBold = pw.Font.helveticaBold();
      }

      final mesExtenso = _formatarMesExtenso(mesAtivo);
      final agora = DateTime.now();
      final dataGeracao =
          '${agora.day.toString().padLeft(2, '0')}/${agora.month.toString().padLeft(2, '0')}/${agora.year} às ${agora.hour.toString().padLeft(2, '0')}:${agora.minute.toString().padLeft(2, '0')}';

      final totalMes = planner.entradas.totalMes;
      final recebido = planner.entradas.totalRecebido;
      final aReceber = planner.entradas.totalPrevisto;
      final naConta = planner.entradas.itens.where((e) => e.entrouNaConta).fold<double>(0.0, (acc, e) => acc + e.valor);
      final pctRecebido = totalMes > 0 ? ((recebido / totalMes) * 100).clamp(0, 100).toInt() : 0;

      final cGreen = PdfColor.fromHex('#059669');
      final cCyan = PdfColor.fromHex('#0891B2');
      final cDark = PdfColor.fromHex('#0F172A');
      final cTextSec = PdfColor.fromHex('#64748B');
      final cBgCard = PdfColor.fromHex('#F8FAFC');
      final cBorder = PdfColor.fromHex('#E2E8F0');

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          header: (ctx) => pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 14),
            padding: const pw.EdgeInsets.only(bottom: 10),
            decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: cGreen, width: 2))),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('FLOWOS · RELATÓRIO ANALÍTICO DE ENTRADAS & RECEITAS',
                        style: pw.TextStyle(font: fontBold, fontSize: 12, color: cDark)),
                    pw.SizedBox(height: 2),
                    pw.Text('Mês de Referência: $mesExtenso',
                        style: pw.TextStyle(font: fontBold, fontSize: 10, color: cGreen)),
                  ],
                ),
                pw.Text('Emissão: $dataGeracao', style: pw.TextStyle(font: fontRegular, fontSize: 8, color: cTextSec)),
              ],
            ),
          ),
          footer: (ctx) => pw.Container(
            margin: const pw.EdgeInsets.only(top: 10),
            padding: const pw.EdgeInsets.only(top: 8),
            decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: cBorder, width: 0.8))),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('FlowOS Triforce · Inteligência Financeira de Receitas',
                    style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cTextSec)),
                pw.Text('Página ${ctx.pageNumber} de ${ctx.pagesCount}',
                    style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cTextSec)),
              ],
            ),
          ),
          build: (ctx) => [
            // KPIs
            pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(color: cBgCard, borderRadius: pw.BorderRadius.circular(8), border: pw.Border.all(color: cBorder)),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('TOTAL PREVISTO', style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cDark)),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(totalMes), style: pw.TextStyle(font: fontBold, fontSize: 13, color: cDark)),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(color: cBgCard, borderRadius: pw.BorderRadius.circular(8), border: pw.Border.all(color: cBorder)),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('RECEBIDO', style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cGreen)),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(recebido), style: pw.TextStyle(font: fontBold, fontSize: 13, color: cGreen)),
                        pw.Text('$pctRecebido% realizado', style: pw.TextStyle(font: fontRegular, fontSize: 7, color: cTextSec)),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(color: cBgCard, borderRadius: pw.BorderRadius.circular(8), border: pw.Border.all(color: cBorder)),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('A RECEBER', style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cCyan)),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(aReceber), style: pw.TextStyle(font: fontBold, fontSize: 13, color: cCyan)),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(color: cBgCard, borderRadius: pw.BorderRadius.circular(8), border: pw.Border.all(color: cBorder)),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('ENTROU NA CONTA', style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cDark)),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(naConta), style: pw.TextStyle(font: fontBold, fontSize: 13, color: cDark)),
                        pw.Text('${planner.entradas.itens.where((e) => e.entrouNaConta).length} confirmadas', style: pw.TextStyle(font: fontRegular, fontSize: 7, color: cTextSec)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 16),

            // Tabela Analítica de Entradas
            pw.Text('RECEBIMENTOS E LANÇAMENTOS DO PERÍODO (${planner.entradas.itens.length})',
                style: pw.TextStyle(font: fontBold, fontSize: 10, color: cDark)),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder(horizontalInside: pw.BorderSide(color: cBorder, width: 0.5), bottom: pw.BorderSide(color: cBorder, width: 1)),
              headerStyle: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cDark),
              headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F1F5F9')),
              cellStyle: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cDark),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3.5),
              columnWidths: {
                0: const pw.FlexColumnWidth(2.6),
                1: const pw.FlexColumnWidth(1.6),
                2: const pw.FlexColumnWidth(1.6),
                3: const pw.FlexColumnWidth(1.2),
                4: const pw.FlexColumnWidth(1.2),
                5: const pw.FlexColumnWidth(1.1),
                6: const pw.FlexColumnWidth(1.1),
                7: const pw.FlexColumnWidth(1.0),
                8: const pw.FlexColumnWidth(1.6),
              },
              cellAlignments: {
                0: pw.Alignment.centerLeft,
                1: pw.Alignment.centerLeft,
                2: pw.Alignment.centerLeft,
                3: pw.Alignment.center,
                4: pw.Alignment.center,
                5: pw.Alignment.center,
                6: pw.Alignment.center,
                7: pw.Alignment.center,
                8: pw.Alignment.centerRight,
              },
              headers: ['Descrição', 'Categoria', 'Subcategoria', 'Forma Pagto', 'Data', 'Recorrência', 'Recebido', 'Na Conta', 'Valor'],
              data: [
                for (final e in planner.entradas.itens)
                  [
                    e.descricao,
                    e.categoria,
                    (e.subcategoria != null && e.subcategoria!.isNotEmpty) ? e.subcategoria! : '-',
                    e.formaPagamento.toUpperCase(),
                    _fmtData(e.data),
                    e.recorrencia == 'mensal' ? 'Mensal' : (e.recorrencia == 'recorrente' ? 'Recorrente' : 'Única'),
                    e.recebido ? 'Sim' : 'Pendente',
                    e.entrouNaConta ? 'Sim' : 'Não',
                    _brl(e.valor),
                  ],
                [
                  'TOTAL CONSOLIDADO',
                  '-',
                  '-',
                  '-',
                  '-',
                  '-',
                  '$pctRecebido% recebido',
                  _brl(naConta),
                  _brl(totalMes),
                ],
              ],
            ),
          ],
        ),
      );

      await Printing.layoutPdf(
        onLayout: (format) async => doc.save(),
        name: 'Relatorio_Entradas_${mesAtivo.replaceAll('-', '_')}.pdf',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao gerar o PDF de entradas: $e'), backgroundColor: Colors.redAccent));
      }
    }
  }

  /// Relatório analítico dedicado exclusivamente para Contas, Saídas e Parcelamentos.
  static Future<void> gerarRelatorioSaidas(BuildContext context, WidgetRef ref) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
            SizedBox(width: 12),
            Text('Gerando relatório analítico de saídas em PDF...'),
          ],
        ),
        duration: Duration(seconds: 2),
      ),
    );

    try {
      final mesAtivo = ref.read(mesSelecionadoPlannerProvider);
      final plannerAsync = ref.read(plannerFinanceiroProvider);
      final PlannerFinanceiro planner =
          plannerAsync.value ?? await ref.read(plannerFinanceiroProvider.future);

      List<Saida> todasSaidas = [];
      try {
        final payload = await ref.read(saidasProvider.future);
        todasSaidas = payload.saidas;
      } catch (_) {}

      final doc = pw.Document();
      pw.Font fontRegular;
      pw.Font fontBold;
      try {
        fontRegular = await PdfGoogleFonts.interRegular();
        fontBold = await PdfGoogleFonts.interBold();
      } catch (_) {
        fontRegular = pw.Font.helvetica();
        fontBold = pw.Font.helveticaBold();
      }

      final mesExtenso = _formatarMesExtenso(mesAtivo);
      final agora = DateTime.now();
      final dataGeracao =
          '${agora.day.toString().padLeft(2, '0')}/${agora.month.toString().padLeft(2, '0')}/${agora.year} às ${agora.hour.toString().padLeft(2, '0')}:${agora.minute.toString().padLeft(2, '0')}';

      final pago = planner.pagoNoMes ?? 0.0;
      final aPagar = planner.aPagarNoMes ?? 0.0;
      final compromissoTotal = (planner.compromissoMensal != null && planner.compromissoMensal! > 0)
          ? planner.compromissoMensal!
          : (pago + aPagar);
      final pctQuitado = compromissoTotal > 0 ? ((pago / compromissoTotal) * 100).clamp(0, 100).toInt() : 0;
      final debitadasNaConta = planner.proximas.where((e) => e.saiuDaConta).fold<double>(0.0, (acc, e) => acc + (e.valor ?? 0.0));

      final cRed = PdfColor.fromHex('#DC2626');
      final cDark = PdfColor.fromHex('#0F172A');
      final cTextSec = PdfColor.fromHex('#64748B');
      final cBgCard = PdfColor.fromHex('#F8FAFC');
      final cBorder = PdfColor.fromHex('#E2E8F0');

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          header: (ctx) => pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 14),
            padding: const pw.EdgeInsets.only(bottom: 10),
            decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: cRed, width: 2))),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('FLOWOS · RELATÓRIO ANALÍTICO DE CONTAS & SAÍDAS',
                        style: pw.TextStyle(font: fontBold, fontSize: 12, color: cDark)),
                    pw.SizedBox(height: 2),
                    pw.Text('Mês de Referência: $mesExtenso',
                        style: pw.TextStyle(font: fontBold, fontSize: 10, color: cRed)),
                  ],
                ),
                pw.Text('Emissão: $dataGeracao', style: pw.TextStyle(font: fontRegular, fontSize: 8, color: cTextSec)),
              ],
            ),
          ),
          footer: (ctx) => pw.Container(
            margin: const pw.EdgeInsets.only(top: 10),
            padding: const pw.EdgeInsets.only(top: 8),
            decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: cBorder, width: 0.8))),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('FlowOS Triforce · Inteligência Financeira de Contas e Compromissos',
                    style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cTextSec)),
                pw.Text('Página ${ctx.pageNumber} de ${ctx.pagesCount}',
                    style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cTextSec)),
              ],
            ),
          ),
          build: (ctx) => [
            // KPIs
            pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(color: cBgCard, borderRadius: pw.BorderRadius.circular(8), border: pw.Border.all(color: cBorder)),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('COMPROMISSO TOTAL', style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cDark)),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(compromissoTotal), style: pw.TextStyle(font: fontBold, fontSize: 13, color: cDark)),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(color: cBgCard, borderRadius: pw.BorderRadius.circular(8), border: pw.Border.all(color: cBorder)),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('TOTAL PAGO', style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: PdfColor.fromHex('#059669'))),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(pago), style: pw.TextStyle(font: fontBold, fontSize: 13, color: PdfColor.fromHex('#059669'))),
                        pw.Text('$pctQuitado% quitado', style: pw.TextStyle(font: fontRegular, fontSize: 7, color: cTextSec)),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(color: cBgCard, borderRadius: pw.BorderRadius.circular(8), border: pw.Border.all(color: cBorder)),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('A PAGAR / PENDENTE', style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cRed)),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(aPagar), style: pw.TextStyle(font: fontBold, fontSize: 13, color: cRed)),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(color: cBgCard, borderRadius: pw.BorderRadius.circular(8), border: pw.Border.all(color: cBorder)),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('SAIU DA CONTA (DÉBITO)', style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cDark)),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(debitadasNaConta), style: pw.TextStyle(font: fontBold, fontSize: 13, color: cDark)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 16),

            // Tabela Analítica de Saídas
            pw.Text('CONTAS E VENCIMENTOS DO MÊS (${planner.proximas.isNotEmpty ? planner.proximas.length : todasSaidas.length})',
                style: pw.TextStyle(font: fontBold, fontSize: 10, color: cDark)),
            pw.SizedBox(height: 6),
            if (planner.proximas.isNotEmpty)
              pw.TableHelper.fromTextArray(
                border: pw.TableBorder(horizontalInside: pw.BorderSide(color: cBorder, width: 0.5), bottom: pw.BorderSide(color: cBorder, width: 1)),
                headerStyle: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cDark),
                headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F1F5F9')),
                cellStyle: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cDark),
                cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3.5),
                columnWidths: {
                  0: const pw.FlexColumnWidth(2.5),
                  1: const pw.FlexColumnWidth(1.6),
                  2: const pw.FlexColumnWidth(1.6),
                  3: const pw.FlexColumnWidth(1.2),
                  4: const pw.FlexColumnWidth(1.2),
                  5: const pw.FlexColumnWidth(1.1),
                  6: const pw.FlexColumnWidth(1.1),
                  7: const pw.FlexColumnWidth(1.0),
                  8: const pw.FlexColumnWidth(1.6),
                },
                cellAlignments: {
                  0: pw.Alignment.centerLeft,
                  1: pw.Alignment.centerLeft,
                  2: pw.Alignment.centerLeft,
                  3: pw.Alignment.center,
                  4: pw.Alignment.center,
                  5: pw.Alignment.center,
                  6: pw.Alignment.center,
                  7: pw.Alignment.center,
                  8: pw.Alignment.centerRight,
                },
                headers: ['Descrição', 'Categoria', 'Subcategoria', 'Forma Pagto', 'Vencimento', 'Parcela', 'Status', 'Saiu Conta', 'Valor'],
                data: [
                  for (final s in planner.proximas)
                    [
                      s.descricao,
                      s.categoria,
                      s.subcategoria != null && s.subcategoria!.isNotEmpty ? s.subcategoria! : '-',
                      s.formaPagamento.toUpperCase(),
                      _fmtData(s.dia),
                      s.parcelado ? '${s.parcelasPagas}/${s.totalParcelas ?? "?"}' : '-',
                      s.status == 'pago' ? 'Pago' : (s.status == 'atrasado' ? 'Atrasado' : 'Pendente'),
                      s.saiuDaConta ? 'Sim' : 'Não',
                      _brl(s.valor),
                    ],
                  [
                    'TOTAL DE SAÍDAS',
                    '-',
                    '-',
                    '-',
                    '-',
                    '-',
                    'Quitado: $pctQuitado%',
                    '${planner.proximas.where((e) => e.saiuDaConta).length} debitadas',
                    _brl(compromissoTotal),
                  ],
                ],
              )
            else
              pw.TableHelper.fromTextArray(
                border: pw.TableBorder(horizontalInside: pw.BorderSide(color: cBorder, width: 0.5), bottom: pw.BorderSide(color: cBorder, width: 1)),
                headerStyle: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cDark),
                headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F1F5F9')),
                cellStyle: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cDark),
                cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3.5),
                headers: ['Descrição', 'Categoria', 'Forma Pagto', 'Parcelamento', 'Status', 'Valor Mensal'],
                data: [
                  for (final s in todasSaidas)
                    [
                      s.descricao,
                      s.categoria,
                      s.formaPagamento.toUpperCase(),
                      s.parcelado ? 'Parcelado (${s.parcelasPagas}/${s.totalParcelas ?? 0})' : 'Recorrente',
                      s.status.label,
                      _brl(s.valorMensal),
                    ],
                  ['TOTAL', '-', '-', '-', '-', _brl(compromissoTotal)],
                ],
              ),
          ],
        ),
      );

      await Printing.layoutPdf(
        onLayout: (format) async => doc.save(),
        name: 'Relatorio_Saidas_${mesAtivo.replaceAll('-', '_')}.pdf',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao gerar o PDF de saídas: $e'), backgroundColor: Colors.redAccent));
      }
    }
  }

  /// Relatório analítico dedicado exclusivamente para Investimentos, Metas e Aportes.
  static Future<void> gerarRelatorioInvestimentos(BuildContext context, WidgetRef ref) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
            SizedBox(width: 12),
            Text('Gerando relatório analítico de investimentos em PDF...'),
          ],
        ),
        duration: Duration(seconds: 2),
      ),
    );

    try {
      final mesAtivo = ref.read(mesSelecionadoPlannerProvider);
      final plannerAsync = ref.read(plannerFinanceiroProvider);
      final PlannerFinanceiro planner =
          plannerAsync.value ?? await ref.read(plannerFinanceiroProvider.future);

      final doc = pw.Document();
      pw.Font fontRegular;
      pw.Font fontBold;
      try {
        fontRegular = await PdfGoogleFonts.interRegular();
        fontBold = await PdfGoogleFonts.interBold();
      } catch (_) {
        fontRegular = pw.Font.helvetica();
        fontBold = pw.Font.helveticaBold();
      }

      final mesExtenso = _formatarMesExtenso(mesAtivo);
      final agora = DateTime.now();
      final dataGeracao =
          '${agora.day.toString().padLeft(2, '0')}/${agora.month.toString().padLeft(2, '0')}/${agora.year} às ${agora.hour.toString().padLeft(2, '0')}:${agora.minute.toString().padLeft(2, '0')}';

      final inv = planner.investimentos;
      final totalAportado = inv.totalMes;
      final investidoNaConta = inv.totalInvestidoNaConta;
      final saiuDaConta = inv.totalSaiuDaConta;
      final pendente = inv.totalPendente;

      final cPurple = PdfColor.fromHex('#7C3AED');
      final cDark = PdfColor.fromHex('#0F172A');
      final cTextSec = PdfColor.fromHex('#64748B');
      final cBgCard = PdfColor.fromHex('#F8FAFC');
      final cBorder = PdfColor.fromHex('#E2E8F0');

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          header: (ctx) => pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 14),
            padding: const pw.EdgeInsets.only(bottom: 10),
            decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: cPurple, width: 2))),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('FLOWOS · RELATÓRIO ANALÍTICO DE INVESTIMENTOS & PATRIMÔNIO',
                        style: pw.TextStyle(font: fontBold, fontSize: 12, color: cDark)),
                    pw.SizedBox(height: 2),
                    pw.Text('Mês de Referência: $mesExtenso',
                        style: pw.TextStyle(font: fontBold, fontSize: 10, color: cPurple)),
                  ],
                ),
                pw.Text('Emissão: $dataGeracao', style: pw.TextStyle(font: fontRegular, fontSize: 8, color: cTextSec)),
              ],
            ),
          ),
          footer: (ctx) => pw.Container(
            margin: const pw.EdgeInsets.only(top: 10),
            padding: const pw.EdgeInsets.only(top: 8),
            decoration: pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: cBorder, width: 0.8))),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('FlowOS Triforce · Inteligência Patrimonial e Multiplicação de Capital',
                    style: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cTextSec)),
                pw.Text('Página ${ctx.pageNumber} de ${ctx.pagesCount}',
                    style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cTextSec)),
              ],
            ),
          ),
          build: (ctx) => [
            // KPIs
            pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(color: cBgCard, borderRadius: pw.BorderRadius.circular(8), border: pw.Border.all(color: cBorder)),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('TOTAL APORTADO', style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cDark)),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(totalAportado), style: pw.TextStyle(font: fontBold, fontSize: 13, color: cDark)),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(color: cBgCard, borderRadius: pw.BorderRadius.circular(8), border: pw.Border.all(color: cBorder)),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('CONFIRMADO NA CORRETORA', style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: PdfColor.fromHex('#059669'))),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(investidoNaConta), style: pw.TextStyle(font: fontBold, fontSize: 13, color: PdfColor.fromHex('#059669'))),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(color: cBgCard, borderRadius: pw.BorderRadius.circular(8), border: pw.Border.all(color: cBorder)),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('DEBITADO DA CONTA', style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cPurple)),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(saiuDaConta), style: pw.TextStyle(font: fontBold, fontSize: 13, color: cPurple)),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(color: cBgCard, borderRadius: pw.BorderRadius.circular(8), border: pw.Border.all(color: cBorder)),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('PENDENTE DE APLICAÇÃO', style: pw.TextStyle(font: fontBold, fontSize: 7.5, color: PdfColor.fromHex('#D97706'))),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(pendente), style: pw.TextStyle(font: fontBold, fontSize: 13, color: PdfColor.fromHex('#D97706'))),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 16),

            // Tabela Analítica de Investimentos
            pw.Text('APLICAÇÕES E APORTES REGISTRADOS (${inv.itens.length})',
                style: pw.TextStyle(font: fontBold, fontSize: 10, color: cDark)),
            pw.SizedBox(height: 6),
            if (inv.itens.isEmpty)
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(color: cBgCard, borderRadius: pw.BorderRadius.circular(6), border: pw.Border.all(color: cBorder)),
                child: pw.Text('Nenhum aporte ou investimento registrado para este mês.',
                    style: pw.TextStyle(font: fontRegular, fontSize: 8.5, color: cTextSec)),
              )
            else
              pw.TableHelper.fromTextArray(
                border: pw.TableBorder(horizontalInside: pw.BorderSide(color: cBorder, width: 0.5), bottom: pw.BorderSide(color: cBorder, width: 1)),
                headerStyle: pw.TextStyle(font: fontBold, fontSize: 7.5, color: cDark),
                headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#F1F5F9')),
                cellStyle: pw.TextStyle(font: fontRegular, fontSize: 7.5, color: cDark),
                cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3.5),
                columnWidths: {
                  0: const pw.FlexColumnWidth(2.5),
                  1: const pw.FlexColumnWidth(1.8),
                  2: const pw.FlexColumnWidth(1.8),
                  3: const pw.FlexColumnWidth(1.2),
                  4: const pw.FlexColumnWidth(1.2),
                  5: const pw.FlexColumnWidth(1.1),
                  6: const pw.FlexColumnWidth(1.1),
                  7: const pw.FlexColumnWidth(1.6),
                },
                cellAlignments: {
                  0: pw.Alignment.centerLeft,
                  1: pw.Alignment.centerLeft,
                  2: pw.Alignment.centerLeft,
                  3: pw.Alignment.center,
                  4: pw.Alignment.center,
                  5: pw.Alignment.center,
                  6: pw.Alignment.center,
                  7: pw.Alignment.centerRight,
                },
                headers: ['Descrição / Ativo', 'Meta / Subcategoria', 'Instituição / Corretora', 'Data', 'Forma Pagto', 'Na Corretora', 'Saiu Conta', 'Valor'],
                data: [
                  for (final item in inv.itens)
                    [
                      item.descricao,
                      item.subcategoria,
                      item.instituicao ?? 'Não informada',
                      _fmtData(item.data),
                      item.formaPagamento.toUpperCase(),
                      item.investidoNaConta ? 'Sim' : 'Pendente',
                      item.saiuDaConta ? 'Sim' : 'Não',
                      _brl(item.valor),
                    ],
                  [
                    'TOTAL INVESTIDO',
                    '-',
                    '-',
                    '-',
                    '-',
                    '${inv.itens.where((e) => e.investidoNaConta).length} aplicados',
                    '${inv.itens.where((e) => e.saiuDaConta).length} debitados',
                    _brl(totalAportado),
                  ],
                ],
              ),
          ],
        ),
      );

      await Printing.layoutPdf(
        onLayout: (format) async => doc.save(),
        name: 'Relatorio_Investimentos_${mesAtivo.replaceAll('-', '_')}.pdf',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao gerar o PDF de investimentos: $e'), backgroundColor: Colors.redAccent));
      }
    }
  }

  /// Gera e abre o visualizador/impressão de PDF com o Relatório Executivo de Fechamento Mensal & Anual (estilo Notion DB).
  static Future<void> gerarRelatorioExecutivoFechamento(BuildContext context, WidgetRef ref) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            SizedBox(width: 12),
            Text('Gerando relatório executivo de fechamento em PDF...'),
          ],
        ),
        duration: Duration(seconds: 2),
      ),
    );

    try {
      final mesAtivo = ref.read(mesSelecionadoPlannerProvider);
      final plannerAsync = ref.read(plannerFinanceiroProvider);
      final PlannerFinanceiro planner =
          plannerAsync.value ?? await ref.read(plannerFinanceiroProvider.future);

      final rel = planner.relatorio;
      final doc = pw.Document();

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (pw.Context ctx) => [
            // Cabeçalho Executivo
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'FLOWOS • PLANNER FINANCEIRO',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.deepPurple700,
                        letterSpacing: 1.2,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Relatório Executivo & Fechamento',
                      style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold, color: PdfColors.grey900),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Competência: ${_formatarMesExtenso(mesAtivo)} | Data de Fechamento: ${rel.dataFormatada.isNotEmpty ? rel.dataFormatada : rel.data}',
                      style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
                    ),
                  ],
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: pw.BoxDecoration(
                    color: rel.positivo ? PdfColors.green50 : PdfColors.red50,
                    borderRadius: pw.BorderRadius.circular(8),
                    border: pw.Border.all(color: rel.positivo ? PdfColors.green300 : PdfColors.red300),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        rel.positivo ? 'FECHAMENTO NO AZUL' : 'FECHAMENTO COM DÉFICIT',
                        style: pw.TextStyle(
                          fontSize: 10,
                          fontWeight: pw.FontWeight.bold,
                          color: rel.positivo ? PdfColors.green800 : PdfColors.red800,
                        ),
                      ),
                      pw.Text(
                        _brl(rel.balancoMensal),
                        style: pw.TextStyle(
                          fontSize: 14,
                          fontWeight: pw.FontWeight.bold,
                          color: rel.positivo ? PdfColors.green900 : PdfColors.red900,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 18),
            pw.Divider(color: PdfColors.grey300),
            pw.SizedBox(height: 14),

            // Métricas Principais em Cards 3x2
            pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.grey100,
                      borderRadius: pw.BorderRadius.circular(6),
                      border: pw.Border.all(color: PdfColors.grey300),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('Orçamento do Mês', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(rel.orcamentoMes), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.green50,
                      borderRadius: pw.BorderRadius.circular(6),
                      border: pw.Border.all(color: PdfColors.green200),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('Renda / Entradas', style: const pw.TextStyle(fontSize: 9, color: PdfColors.green800)),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(rel.renda), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColors.green900)),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.red50,
                      borderRadius: pw.BorderRadius.circular(6),
                      border: pw.Border.all(color: PdfColors.red200),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('Total de Saídas', style: const pw.TextStyle(fontSize: 9, color: PdfColors.red800)),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(rel.totalSaidas), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColors.red900)),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 8),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.amber50,
                      borderRadius: pw.BorderRadius.circular(6),
                      border: pw.Border.all(color: PdfColors.amber200),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('Investimentos Mês', style: const pw.TextStyle(fontSize: 9, color: PdfColors.amber800)),
                        pw.SizedBox(height: 4),
                        pw.Text(_brl(rel.investimentosMes), style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColors.amber900)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 16),

            // Tabela Detalhada com os 21+ Campos do Notion DB
            pw.Text(
              'PROPRIEDADES EXECUTIVAS (MAPEAMENTO NOTION DB)',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
            ),
            pw.SizedBox(height: 8),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                  children: [
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text('Propriedade', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text('Valor Mensal', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text('Propriedade Temporal / Anual', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                    ),
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(6),
                      child: pw.Text('Acumulado / Indicador', style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
                    ),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Tipo', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(rel.tipo, style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Ano', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('${rel.ano} (Este Ano: ${rel.esteAno ? "Sim" : "Não"})', style: const pw.TextStyle(fontSize: 9))),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Positivo?', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(rel.positivo ? 'Sim (Verde)' : 'Não (Vermelho)', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Mês Número', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('${rel.mesNumero} (Este Mês: ${rel.esteMes ? "Sim" : "Não"})', style: const pw.TextStyle(fontSize: 9))),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Data Fechamento', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(rel.dataFormatada.isNotEmpty ? rel.dataFormatada : rel.data, style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Trimestre', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Q${rel.trimestre} (Este Tri: ${rel.esteTrimestre ? "Sim" : "Não"})', style: const pw.TextStyle(fontSize: 9))),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Orçamento Usado', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('${_brl(rel.orcamentoUsado)} (${rel.orcamentoUsadoPct}%)', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Renda Anual', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_brl(rel.rendaAnual), style: const pw.TextStyle(fontSize: 9))),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Conta Principal', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(rel.conta, style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Renda Média Anual', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_brl(rel.rendaMediaAnual), style: const pw.TextStyle(fontSize: 9))),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Contas Fixas', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_brl(rel.contasFixas), style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Saídas Ano', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_brl(rel.saidasAno), style: const pw.TextStyle(fontSize: 9))),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Cartão 1', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(rel.cartao1Valor > 0 ? '${rel.cartao1Nome ?? "Cartão 1"}: ${_brl(rel.cartao1Valor)}' : '-', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Média Anual Saídas', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_brl(rel.mediaAnualSaidas), style: const pw.TextStyle(fontSize: 9))),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Cartão 2', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(rel.cartao2Valor > 0 ? '${rel.cartao2Nome ?? "Cartão 2"}: ${_brl(rel.cartao2Valor)}' : '-', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Investimentos Ano', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_brl(rel.investimentosAno), style: const pw.TextStyle(fontSize: 9))),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Saídas Crédito Total', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_brl(rel.saidasCredito), style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Balanço Anual', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_brl(rel.balancoAnual), style: const pw.TextStyle(fontSize: 9))),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Outras Saídas', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_brl(rel.outrasSaidas), style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Custo Diário', style: const pw.TextStyle(fontSize: 9))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_brl(rel.custoDiario), style: const pw.TextStyle(fontSize: 9))),
                  ],
                ),
                pw.TableRow(
                  children: [
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Balanço Mensal', style: const pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_brl(rel.balancoMensal), style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text('Ganho Diário', style: const pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold))),
                    pw.Padding(padding: const pw.EdgeInsets.all(6), child: pw.Text(_brl(rel.ganhoDiario), style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold))),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 18),

            // Seção de Contas Bancárias (9 Propriedades Notion)
            if (planner.contas.itens.isNotEmpty) ...[
              pw.Text(
                'CONTAS BANCÁRIAS (9 PROPRIEDADES NOTION DB)',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.indigo800),
              ),
              pw.SizedBox(height: 8),
              pw.TableHelper.fromTextArray(
                border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
                headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.indigo700),
                cellStyle: const pw.TextStyle(fontSize: 8),
                cellAlignment: pw.Alignment.centerLeft,
                cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                cellAlignments: {
                  1: pw.Alignment.center,
                  2: pw.Alignment.centerRight,
                  3: pw.Alignment.centerRight,
                  4: pw.Alignment.centerRight,
                  5: pw.Alignment.centerRight,
                  6: pw.Alignment.centerRight,
                  7: pw.Alignment.centerRight,
                },
                headers: ['Conta / Banco', 'Ativa?', 'Saldo da Conta', 'Crédito Disp.', 'Entrada (Mês)', 'Saídas (Mês)', 'Investimento', 'Investido Conta'],
                data: [
                  for (final c in planner.contas.itens)
                    [
                      c.nome,
                      c.ativa ? 'Sim' : 'Não',
                      _brl(c.saldoDaConta),
                      _brl(c.creditoDisponivel),
                      _brl(c.entrada),
                      _brl(c.saidas),
                      _brl(c.investimento),
                      _brl(c.investidoNaConta),
                    ],
                ],
              ),
              pw.SizedBox(height: 6),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: pw.BoxDecoration(color: PdfColors.grey100, borderRadius: pw.BorderRadius.circular(4)),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Saldo Total: ${_brl(planner.contas.totalSaldo)}  •  Crédito Disp: ${_brl(planner.contas.totalCreditoDisponivel)}',
                      style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
                    ),
                    pw.Text(
                      'Patrimônio Líquido em Contas: ${_brl(planner.contas.totalPatrimonioLiquido)}',
                      style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.indigo900),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 16),
            ],

            // Seção de Planejamento Financeiro & Metas de Aquisição
            if (planner.planejamentos.itens.isNotEmpty) ...[
              pw.Text(
                'PLANEJAMENTO FINANCEIRO & DESEJOS (21 PROPRIEDADES NOTION)',
                style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: PdfColors.purple800),
              ),
              pw.SizedBox(height: 8),
              pw.TableHelper.fromTextArray(
                border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
                headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.purple700),
                cellStyle: const pw.TextStyle(fontSize: 8),
                cellAlignment: pw.Alignment.centerLeft,
                cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                cellAlignments: {
                  2: pw.Alignment.centerRight,
                  3: pw.Alignment.centerRight,
                  4: pw.Alignment.center,
                  5: pw.Alignment.centerRight,
                  6: pw.Alignment.center,
                },
                headers: ['Desejo Principal', 'Tipo / Prioridade', 'Valor Total', 'Guardado', 'Progresso', 'Reserva Mensal', 'Expectativa'],
                data: [
                  for (final item in planner.planejamentos.itens)
                    [
                      item.desejoPrincipal,
                      '${item.tipo.toUpperCase()} • ${item.prioridade.toUpperCase()}',
                      _brl(item.valor),
                      _brl(item.totalEconomizado + item.investimento),
                      '${item.progresso.toStringAsFixed(0)}%',
                      item.reservaMensalNecessaria > 0 ? '${_brl(item.reservaMensalNecessaria)}/mês' : '-',
                      item.expectativa != null ? _fmtData(item.expectativa) : '-',
                    ],
                ],
              ),
              pw.SizedBox(height: 16),
            ],

            // Rodapé
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(color: PdfColors.grey100, borderRadius: pw.BorderRadius.circular(6)),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('Emitido pelo ecossistema FlowOS • Gestão Financeira Pessoal de Alta Performance', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
                  pw.Text('Data de geração: ${_fmtData(DateTime.now())}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
                ],
              ),
            ),
          ],
        ),
      );

      await Printing.layoutPdf(
        onLayout: (format) async => doc.save(),
        name: 'Relatorio_Fechamento_${mesAtivo.replaceAll('-', '_')}.pdf',
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Falha ao gerar o PDF de fechamento: $e'), backgroundColor: Colors.redAccent));
      }
    }
  }
}
