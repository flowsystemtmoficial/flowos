import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/alinhamento_repository.dart';
import '../../data/triforce.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show brl;

const _kCorMenta = Color(0xFF10B981);
const _kCorCiano = Color(0xFF06B6D4);
const _kCorOuro = Color(0xFFF5C542);
const _kCorRosa = Color(0xFFEC4899);
const _kCorVermelho = Color(0xFFEF4444);

/// Card interativo do "Framework de Decisão Financeira 🧠💰" (@gurisonhador)
/// Contempla:
/// 1. "Pensar em longo prazo: A cada 1 real economize R$ 0,30"
/// 2. Citação: "Para lidar com R$ 1 milhão você precisa aprender a gerenciar R$ 1"
/// 3. Matriz de Gastos: Preciso, Amo, Gosto, Quero (+COMUM e +SIGNIFICATIVO)
/// 4. Gráfico Visual: Juros Compostos vs. Inflação ao Longo do Tempo
/// 5. Simulador Interativo "Devo Comprar?" com teste de categorias e juros compostos.
class DecisaoFinanceiraCard extends ConsumerStatefulWidget {
  const DecisaoFinanceiraCard({super.key});

  @override
  ConsumerState<DecisaoFinanceiraCard> createState() => _DecisaoFinanceiraCardState();
}

class _DecisaoFinanceiraCardState extends ConsumerState<DecisaoFinanceiraCard> {
  void _abrirSimuladorCompra(BuildContext context, DecisaoFinanceiraDados dados) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ModalSimuladorCompra(dados: dados),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncDados = ref.watch(decisaoFinanceiraProvider);

    return asyncDados.when(
      loading: () => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: kAlnBorder),
        ),
        child: const Center(
          child: CircularProgressIndicator(color: _kCorOuro),
        ),
      ),
      error: (e, _) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: kAlnSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.redAccent),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Erro ao carregar Decisão Financeira: $e',
                style: alnText(12, color: kAlnTextSec),
              ),
            ),
          ],
        ),
      ),
      data: (dados) => _buildCard(context, dados),
    );
  }

  Widget _buildCard(BuildContext context, DecisaoFinanceiraDados d) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF13100B),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _kCorOuro.withValues(alpha: 0.4), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: _kCorOuro.withValues(alpha: 0.08),
            blurRadius: 28,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header Principal ──
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _kCorOuro.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _kCorOuro.withValues(alpha: 0.4)),
                  ),
                  child: const Text('🧠', style: TextStyle(fontSize: 24)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              'Framework de Decisão Financeira',
                              style: alnText(17, weight: FontWeight.w900, color: Colors.white),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: _kCorOuro.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: _kCorOuro.withValues(alpha: 0.3)),
                            ),
                            child: Text(
                              d.autor,
                              style: alnText(10, weight: FontWeight.bold, color: _kCorOuro),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Matriz de Gastos Conscientes & O Efeito dos Juros Compostos',
                        style: alnText(11.5, color: kAlnTextSec),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: _kCorOuro,
                    foregroundColor: const Color(0xFF1E1706),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => _abrirSimuladorCompra(context, d),
                  icon: const Icon(Icons.calculate_rounded, size: 16),
                  label: const Text('Simular', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12)),
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: Color(0xFF261E10)),

          // ── Regra de Longo Prazo (Pill Azul) ──
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0C243B),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _kCorCiano.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Text('💡', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: 'Pensar em longo prazo: ',
                            style: alnText(12, weight: FontWeight.w700, color: const Color(0xFF93C5FD)),
                          ),
                          TextSpan(
                            text: 'A cada 1 real economize R\$ 0,30 (30% de retenção)',
                            style: alnText(12, weight: FontWeight.w900, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Banner Citação Magna em Amarelo/Ouro (igual à ilustração) ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFFBBF24),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Text('👑', style: TextStyle(fontSize: 20)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '"${d.citacaoMagna}"',
                      style: const TextStyle(
                        fontFamily: 'Caveat, Roboto, sans-serif',
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF1E1706),
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // ── Corpo Central: Matriz de Gastos (Esquerda) e Gráfico de Juros vs Inflação (Direita) ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: LayoutBuilder(
              builder: (ctx, constraints) {
                final isNarrow = constraints.maxWidth < 750;
                if (isNarrow) {
                  return Column(
                    children: [
                      _buildQuadroCategoriasGastos(d),
                      const SizedBox(height: 16),
                      _buildQuadroGraficoInflacao(d),
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: _buildQuadroCategoriasGastos(d)),
                    const SizedBox(width: 16),
                    Expanded(flex: 6, child: _buildQuadroGraficoInflacao(d)),
                  ],
                );
              },
            ),
          ),

          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────────────
  // Quadro da Esquerda: Matriz de Gastos (Preciso, Amo, Gosto, Quero)
  // ────────────────────────────────────────────────────────────────────────────
  Widget _buildQuadroCategoriasGastos(DecisaoFinanceiraDados d) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF18150F),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _kCorOuro.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🏷️', style: TextStyle(fontSize: 16)),
              const SizedBox(width: 8),
              Text(
                'Filtro de Consciência de Gastos',
                style: alnText(13, weight: FontWeight.w800, color: _kCorOuro),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Itens: Preciso, Amo, Gosto, Quero
          for (final cat in d.categorias) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Color(int.parse(cat.cor.replaceFirst('#', '0xFF'))).withValues(alpha: 0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cat.emoji, style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              '${cat.nome}: ',
                              style: alnText(
                                13,
                                weight: FontWeight.w900,
                                color: Color(int.parse(cat.cor.replaceFirst('#', '0xFF'))),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                cat.rotulo,
                                style: alnText(12, color: Colors.white),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          cat.descricao,
                          style: alnText(10.5, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 6),
          const Divider(height: 1, color: Color(0xFF2E2413)),
          const SizedBox(height: 10),

          // Combinações de Ouro (+COMUM e +SIGNIFICATIVO)
          for (final comb in d.combinacoesDeOuro) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: comb.tipo == 'mais_significativo'
                    ? const Color(0xFF260D12)
                    : const Color(0xFF0C1F2E),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: comb.tipo == 'mais_significativo'
                      ? _kCorVermelho.withValues(alpha: 0.4)
                      : _kCorCiano.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  Text(comb.emoji, style: const TextStyle(fontSize: 16)),
                  const SizedBox(width: 8),
                  Text(
                    '${comb.tag}: ',
                    style: alnText(
                      11,
                      weight: FontWeight.w900,
                      color: comb.tipo == 'mais_significativo' ? _kCorVermelho : _kCorCiano,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      comb.titulo,
                      style: alnText(11.5, weight: FontWeight.w800, color: Colors.white),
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

  // ────────────────────────────────────────────────────────────────────────────
  // Quadro da Direita: Gráfico Juros Compostos vs. Inflação
  // ────────────────────────────────────────────────────────────────────────────
  Widget _buildQuadroGraficoInflacao(DecisaoFinanceiraDados d) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF18150F),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _kCorMenta.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Text('📈', style: TextStyle(fontSize: 16)),
                  const SizedBox(width: 8),
                  Text(
                    d.resumoInflacao.titulo,
                    style: alnText(13, weight: FontWeight.w800, color: _kCorMenta),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: _kCorMenta.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('Exponencial', style: alnText(10, weight: FontWeight.bold, color: _kCorMenta)),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Canvas do Gráfico Estilizado reproduzindo fielmente a imagem
          SizedBox(
            height: 160,
            width: double.infinity,
            child: CustomPaint(
              painter: _GraficoJurosVsInflacaoPainter(),
            ),
          ),

          const SizedBox(height: 10),

          // Conclusão Magna destacada
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF0A261C),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _kCorMenta.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, color: _kCorMenta, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      d.resumoInflacao.lema,
                      style: alnText(12, weight: FontWeight.w900, color: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Enquanto a inflação corrói o poder de compra suavemente, os juros compostos a 13% a.a. explodem exponencialmente no longo prazo.',
                  style: alnText(10.5, color: const Color(0xFFA7F3D0)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────────────────────────────────────
// Painter Customizado que desenha as duas curvas da imagem
// ────────────────────────────────────────────────────────────────────────────
class _GraficoJurosVsInflacaoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Eixos X e Y
    final paintEixo = Paint()
      ..color = Colors.white.withValues(alpha: 0.6)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    // Linha Y
    canvas.drawLine(const Offset(35, 10), Offset(35, h - 25), paintEixo);
    // Linha X
    canvas.drawLine(Offset(35, h - 25), Offset(w - 10, h - 25), paintEixo);

    // Labels dos Eixos
    _desenharTexto(canvas, '💰 Valor', const Offset(4, 8), 10, Colors.white70);
    _desenharTexto(canvas, '⏰ Tempo', Offset(w / 2 - 20, h - 18), 10, Colors.white70);

    // Curva Verde: Juros Compostos (cresce exponencialmente)
    final pathVerde = Path();
    pathVerde.moveTo(35, h - 25);
    pathVerde.cubicTo(
      w * 0.3,
      h * 0.45,
      w * 0.6,
      h * 0.40,
      w - 25,
      25,
    );

    final paintVerde = Paint()
      ..color = const Color(0xFF10B981)
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(pathVerde, paintVerde);

    // Curva Vermelha: Inflação (cresce mais devagar e achata)
    final pathVermelho = Path();
    pathVermelho.moveTo(35, h - 25);
    pathVermelho.cubicTo(
      w * 0.3,
      h * 0.60,
      w * 0.6,
      h * 0.65,
      w - 25,
      h * 0.58,
    );

    final paintVermelho = Paint()
      ..color = const Color(0xFFEF4444)
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(pathVermelho, paintVermelho);

    // Tags / Anotações no gráfico
    _desenharTag(canvas, 'Juros compostos', Offset(w * 0.45, 18), const Color(0xFF10B981));
    _desenharTexto(canvas, 'Inflação não cresce exp.', Offset(w * 0.55, h * 0.72), 9, const Color(0xFFF87171));
  }

  void _desenharTexto(Canvas canvas, String texto, Offset pos, double tamanho, Color cor) {
    final tp = TextPainter(
      text: TextSpan(
        text: texto,
        style: TextStyle(fontSize: tamanho, color: cor, fontWeight: FontWeight.bold),
      ),
      textDirection: TextDirection.ltr,
    );
    tp.layout();
    tp.paint(canvas, pos);
  }

  void _desenharTag(Canvas canvas, String texto, Offset pos, Color cor) {
    final tp = TextPainter(
      text: TextSpan(
        text: texto,
        style: TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w900),
      ),
      textDirection: TextDirection.ltr,
    );
    tp.layout();
    final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(pos.dx - 6, pos.dy - 3, tp.width + 12, tp.height + 6),
      const Radius.circular(6),
    );
    final pBg = Paint()..color = cor.withValues(alpha: 0.85);
    canvas.drawRRect(r, pBg);
    tp.paint(canvas, pos);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ────────────────────────────────────────────────────────────────────────────
// Modal Simulador Interativo "Devo Comprar?"
// ────────────────────────────────────────────────────────────────────────────
class _ModalSimuladorCompra extends ConsumerStatefulWidget {
  final DecisaoFinanceiraDados dados;

  const _ModalSimuladorCompra({required this.dados});

  @override
  ConsumerState<_ModalSimuladorCompra> createState() => _ModalSimuladorCompraState();
}

class _ModalSimuladorCompraState extends ConsumerState<_ModalSimuladorCompra> {
  final _valorCtrl = TextEditingController(text: '500,00');
  String _categoriaSelecionada = 'quero'; // preciso, amo, gosto, quero

  double _getValor() {
    return double.tryParse(_valorCtrl.text.replaceAll('.', '').replaceAll(',', '.')) ?? 0.0;
  }

  @override
  void dispose() {
    _valorCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valor = _getValor();
    final economia30 = valor * 0.30;
    final valor5Anos = valor * 1.84; // 13% a.a. em 5 anos
    final valor10Anos = valor * 3.39; // 13% a.a. em 10 anos
    final valor20Anos = valor * 11.52; // 13% a.a. em 20 anos

    return Container(
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                const Text('🧠', style: TextStyle(fontSize: 24)),
                const SizedBox(width: 10),
                Text('Simulador: Devo Comprar?', style: alnText(18, weight: FontWeight.w900, color: Colors.white)),
              ],
            ),
            Text(
              'Aplique o filtro de consciência e meça o custo de oportunidade no seu império:',
              style: alnText(12, color: kAlnTextSec),
            ),

            const SizedBox(height: 18),

            // Input do valor
            TextField(
              controller: _valorCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: alnText(16, weight: FontWeight.bold, color: Colors.white),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Valor da Compra Pretendida (R\$)',
                labelStyle: alnText(12, color: _kCorOuro),
                prefixIcon: const Icon(Icons.attach_money_rounded, color: _kCorOuro),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF334155)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _kCorOuro, width: 2),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Seletor da Categoria (Preciso, Amo, Gosto, Quero)
            Text('Em qual categoria este gasto se encaixa?', style: alnText(12, weight: FontWeight.bold, color: Colors.white70)),
            const SizedBox(height: 8),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final cat in widget.dados.categorias)
                  ChoiceChip(
                    label: Text('${cat.emoji} ${cat.nome}'),
                    selected: _categoriaSelecionada == cat.id,
                    selectedColor: Color(int.parse(cat.cor.replaceFirst('#', '0xFF'))).withValues(alpha: 0.3),
                    onSelected: (val) {
                      if (val) setState(() => _categoriaSelecionada = cat.id);
                    },
                  ),
              ],
            ),

            const SizedBox(height: 18),

            // Diagnóstico de Poupança (Regra dos 30 centavos por real)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0C243B),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _kCorCiano.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Text('🛡️', style: TextStyle(fontSize: 20)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Retenção Obrigatória de 30%:', style: alnText(11, color: const Color(0xFF93C5FD))),
                        Text(
                          'Guarde ${brl(economia30)} para compensar este gasto',
                          style: alnText(14, weight: FontWeight.w900, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Potencial a Juros Compostos
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0A261C),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _kCorMenta.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Se investido a 13% a.a., esses ${brl(valor)} virariam:', style: alnText(11, color: const Color(0xFFA7F3D0))),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _projItem('Em 5 anos', brl(valor5Anos)),
                      _projItem('Em 10 anos', brl(valor10Anos)),
                      _projItem('Em 20 anos', brl(valor20Anos)),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Veredito com base na categoria
            _buildVeredito(),
          ],
        ),
      ),
    );
  }

  Widget _projItem(String prazo, String valor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(prazo, style: alnText(10, color: Colors.white60)),
        Text(valor, style: alnText(13, weight: FontWeight.w900, color: _kCorMenta)),
      ],
    );
  }

  Widget _buildVeredito() {
    if (_categoriaSelecionada == 'quero') {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF3B1219),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _kCorVermelho),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: _kCorVermelho, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Alerta de Impulso! "Quero" traz apenas satisfação temporária. Aplique o resfriamento de 72 horas antes de comprar.',
                style: alnText(12, weight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ],
        ),
      );
    } else if (_categoriaSelecionada == 'amo') {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF2C1024),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _kCorRosa),
        ),
        child: Row(
          children: [
            const Icon(Icons.favorite_rounded, color: _kCorRosa, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Gasto Altamente Significativo! Alinhado com quem você é. Vá em frente com propósito e sem culpa.',
                style: alnText(12, weight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ],
        ),
      );
    } else if (_categoriaSelecionada == 'preciso') {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF0F2B20),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _kCorMenta),
        ),
        child: Row(
          children: [
            const Icon(Icons.verified_rounded, color: _kCorMenta, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Necessidade Essencial! Cuide com excelência para garantir a fundação e tranquilidade do seu presente.',
                style: alnText(12, weight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ],
        ),
      );
    } else {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF2E240C),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _kCorOuro),
        ),
        child: Row(
          children: [
            const Icon(Icons.sentiment_satisfied_alt_rounded, color: _kCorOuro, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Alegria de Médio Prazo (até 6 meses). Válido se couber no orçamento sem comprometer a sua meta de liberdade.',
                style: alnText(12, weight: FontWeight.bold, color: Colors.white),
              ),
            ),
          ],
        ),
      );
    }
  }
}
