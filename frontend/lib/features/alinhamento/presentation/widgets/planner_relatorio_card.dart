import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/zona_hub.dart';
import '../alinhamento_theme.dart';
import '../piramide_screen.dart' show brl;
import '../services/planner_financeiro_pdf_service.dart';

/// Card premium de Relatório & Fechamento Financeiro Mensal e Anual.
/// Apresenta as 21+ propriedades fiéis ao banco de dados Notion, com pílulas informativas,
/// status de conciliação bancária, despesas com cartões e agregados anuais em tempo real.
class PlannerRelatorioCard extends ConsumerStatefulWidget {
  final PlannerFinanceiro planner;

  const PlannerRelatorioCard({
    super.key,
    required this.planner,
  });

  @override
  ConsumerState<PlannerRelatorioCard> createState() => _PlannerRelatorioCardState();
}

class _PlannerRelatorioCardState extends ConsumerState<PlannerRelatorioCard> {
  bool _mostrarTodasPropriedades = true;

  @override
  Widget build(BuildContext context) {
    final rel = widget.planner.relatorio;
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF191919),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header do Relatório
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
                ),
                child: const Icon(Icons.analytics_rounded, color: Color(0xFF8B5CF6), size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Relatório & Fechamento Financeiro',
                      style: alnText(16, weight: FontWeight.w800, color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Fechamento Mensal • Mapeamento Notion DB & Acumulados Anuais',
                      style: alnText(12, color: kAlnTextSec),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF262626),
                  foregroundColor: const Color(0xFFE2E8F0),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => PlannerFinanceiroPdfService.gerarRelatorioExecutivoFechamento(context, ref),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 16, color: Color(0xFF8B5CF6)),
                label: Text(
                  isDesktop ? 'Exportar Relatório' : 'PDF',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Divider(height: 1, color: Color(0xFF2B2B2B)),
          const SizedBox(height: 14),

          // Lista de Propriedades (Estilo Notion DB)
          _buildPropriedadeLinha(
            icone: Icons.local_offer_outlined,
            rotulo: 'Tipo',
            valorWidget: Text(
              rel.tipo.isNotEmpty ? rel.tipo : 'Vazio',
              style: alnText(13, color: rel.tipo.isNotEmpty ? Colors.white70 : const Color(0xFF6B7280)),
            ),
          ),

          _buildPropriedadeLinha(
            icone: Icons.arrow_upward_rounded,
            rotulo: 'Positivo?',
            valorWidget: _buildCheckboxIndicador(rel.positivo),
          ),

          _buildPropriedadeLinha(
            icone: Icons.calendar_today_outlined,
            rotulo: 'Data',
            valorWidget: Text(
              rel.dataFormatada.isNotEmpty ? rel.dataFormatada : (rel.data.isNotEmpty ? rel.data : 'Vazio'),
              style: alnText(13, color: Colors.white, weight: FontWeight.w600),
            ),
          ),

          _buildPropriedadeLinha(
            icone: Icons.receipt_long_outlined,
            rotulo: 'Orçamento do Mês',
            valorWidget: Text(
              brl(rel.orcamentoMes),
              style: alnText(13, color: Colors.white, weight: FontWeight.w700),
            ),
          ),

          _buildPropriedadeLinha(
            icone: Icons.attach_money_rounded,
            rotulo: 'Renda',
            valorWidget: Text(
              brl(rel.renda),
              style: alnText(13, color: const Color(0xFF34D399), weight: FontWeight.w700),
            ),
          ),

          _buildPropriedadeLinha(
            icone: Icons.savings_outlined,
            rotulo: 'Investimentos Mês',
            valorWidget: Text(
              brl(rel.investimentosMes),
              style: alnText(13, color: const Color(0xFFFBBF24), weight: FontWeight.w700),
            ),
          ),

          _buildPropriedadeLinha(
            icone: Icons.pie_chart_outline_rounded,
            rotulo: 'Orçamento Usado',
            valorWidget: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  brl(rel.orcamentoUsado),
                  style: alnText(13, color: Colors.white, weight: FontWeight.w700),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: rel.orcamentoUsadoPct > 100
                          ? const Color(0xFFEF4444)
                          : (rel.orcamentoUsadoPct > 80 ? const Color(0xFFF59E0B) : const Color(0xFF10B981)),
                      width: 3,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '${rel.orcamentoUsadoPct}%',
                  style: alnText(11, color: kAlnTextSec, weight: FontWeight.w600),
                ),
              ],
            ),
          ),

          _buildPropriedadeLinha(
            icone: Icons.remove_circle_outline_rounded,
            rotulo: 'Total Saídas',
            valorWidget: Text(
              brl(rel.totalSaidas),
              style: alnText(13, color: const Color(0xFFF87171), weight: FontWeight.w700),
            ),
          ),

          _buildPropriedadeLinha(
            icone: Icons.show_chart_rounded,
            rotulo: 'Balanço Mensal',
            valorWidget: Text(
              brl(rel.balancoMensal),
              style: alnText(
                13,
                color: rel.positivo ? const Color(0xFF34D399) : const Color(0xFFEF4444),
                weight: FontWeight.w800,
              ),
            ),
          ),

          _buildPropriedadeLinha(
            icone: Icons.info_outline_rounded,
            rotulo: 'Info Mês',
            valorWidget: _buildInfoMesPilulas(rel),
            alinhamentoTopo: true,
          ),

          _buildPropriedadeLinha(
            icone: Icons.account_balance_outlined,
            rotulo: 'Conta',
            valorWidget: Text(
              rel.conta.isNotEmpty ? rel.conta : 'Vazio',
              style: alnText(13, color: rel.conta.isNotEmpty ? Colors.white70 : const Color(0xFF6B7280)),
            ),
          ),

          _buildPropriedadeLinha(
            icone: Icons.receipt_outlined,
            rotulo: 'Contas Fixas',
            valorWidget: Text(
              rel.contasFixas > 0 ? brl(rel.contasFixas) : 'Vazio',
              style: alnText(13, color: rel.contasFixas > 0 ? Colors.white70 : const Color(0xFF6B7280)),
            ),
          ),

          _buildPropriedadeLinha(
            icone: Icons.credit_card_outlined,
            rotulo: 'Cartão 1',
            valorWidget: Text(
              rel.cartao1Valor > 0
                  ? '${rel.cartao1Nome ?? "Cartão 1"}: ${brl(rel.cartao1Valor)}'
                  : (rel.cartao1Nome != null && rel.cartao1Nome!.isNotEmpty ? rel.cartao1Nome! : 'Vazio'),
              style: alnText(13, color: rel.cartao1Valor > 0 ? Colors.white : const Color(0xFF6B7280)),
            ),
          ),

          _buildPropriedadeLinha(
            icone: Icons.credit_card_outlined,
            rotulo: 'Cartão 2',
            valorWidget: Text(
              rel.cartao2Valor > 0
                  ? '${rel.cartao2Nome ?? "Cartão 2"}: ${brl(rel.cartao2Valor)}'
                  : (rel.cartao2Nome != null && rel.cartao2Nome!.isNotEmpty ? rel.cartao2Nome! : 'Vazio'),
              style: alnText(13, color: rel.cartao2Valor > 0 ? Colors.white : const Color(0xFF6B7280)),
            ),
          ),

          _buildPropriedadeLinha(
            icone: Icons.remove_circle_outline_rounded,
            rotulo: 'Outras saídas',
            valorWidget: Text(
              rel.outrasSaidas > 0 ? brl(rel.outrasSaidas) : 'Vazio',
              style: alnText(13, color: rel.outrasSaidas > 0 ? Colors.white70 : const Color(0xFF6B7280)),
            ),
          ),

          _buildPropriedadeLinha(
            icone: Icons.credit_card_outlined,
            rotulo: 'Saídas Crédito',
            valorWidget: Text(
              brl(rel.saidasCredito),
              style: alnText(13, color: Colors.white, weight: FontWeight.w700),
            ),
          ),

          // Seção expandida de propriedades (21 propriedades adicionais)
          if (_mostrarTodasPropriedades) ...[
            _buildPropriedadeLinha(
              icone: Icons.remove_circle_outline_rounded,
              rotulo: 'Custo Diário',
              valorWidget: Text(
                brl(rel.custoDiario),
                style: alnText(13, color: Colors.white, weight: FontWeight.w700),
              ),
            ),

            _buildPropriedadeLinha(
              icone: Icons.payments_outlined,
              rotulo: 'Ganho Diário',
              valorWidget: Text(
                brl(rel.ganhoDiario),
                style: alnText(13, color: const Color(0xFF34D399), weight: FontWeight.w700),
              ),
            ),

            _buildPropriedadeLinha(
              icone: Icons.calendar_month_outlined,
              rotulo: 'Ano',
              valorWidget: Text(
                '${rel.ano}',
                style: alnText(13, color: Colors.white, weight: FontWeight.w700),
              ),
            ),

            _buildPropriedadeLinha(
              icone: Icons.calendar_today_outlined,
              rotulo: 'Este Ano?',
              valorWidget: _buildCheckboxIndicador(rel.esteAno),
            ),

            _buildPropriedadeLinha(
              icone: Icons.calendar_month_outlined,
              rotulo: 'Mês Número',
              valorWidget: Text(
                rel.mesNumero.isNotEmpty ? rel.mesNumero : 'Vazio',
                style: alnText(13, color: Colors.white, weight: FontWeight.w700),
              ),
            ),

            _buildPropriedadeLinha(
              icone: Icons.calendar_today_outlined,
              rotulo: 'Este mês?',
              valorWidget: rel.esteMes
                  ? _buildCheckboxIndicador(true)
                  : Text('Vazio', style: alnText(13, color: const Color(0xFF6B7280))),
            ),

            _buildPropriedadeLinha(
              icone: Icons.calendar_view_month_outlined,
              rotulo: 'Trimestre',
              valorWidget: Text(
                '${rel.trimestre}',
                style: alnText(13, color: Colors.white, weight: FontWeight.w700),
              ),
            ),

            _buildPropriedadeLinha(
              icone: Icons.calendar_today_outlined,
              rotulo: 'Este Trimestre?',
              valorWidget: rel.esteTrimestre
                  ? _buildCheckboxIndicador(true)
                  : Text('Vazio', style: alnText(13, color: const Color(0xFF6B7280))),
            ),

            _buildPropriedadeLinha(
              icone: Icons.payments_outlined,
              rotulo: 'Renda Anual',
              valorWidget: Text(
                brl(rel.rendaAnual),
                style: alnText(13, color: Colors.white, weight: FontWeight.w700),
              ),
            ),

            _buildPropriedadeLinha(
              icone: Icons.payments_outlined,
              rotulo: 'Renda Média Anual',
              valorWidget: Text(
                rel.rendaMediaAnual > 0 ? brl(rel.rendaMediaAnual) : 'Vazio',
                style: alnText(13, color: rel.rendaMediaAnual > 0 ? Colors.white : const Color(0xFF6B7280)),
              ),
            ),

            _buildPropriedadeLinha(
              icone: Icons.remove_circle_outline_rounded,
              rotulo: 'Saídas Ano',
              valorWidget: Text(
                brl(rel.saidasAno),
                style: alnText(13, color: Colors.white, weight: FontWeight.w700),
              ),
            ),

            _buildPropriedadeLinha(
              icone: Icons.remove_circle_outline_rounded,
              rotulo: 'Média Anual Saídas',
              valorWidget: Text(
                rel.mediaAnualSaidas > 0 ? brl(rel.mediaAnualSaidas) : 'Vazio',
                style: alnText(13, color: rel.mediaAnualSaidas > 0 ? Colors.white : const Color(0xFF6B7280)),
              ),
            ),

            _buildPropriedadeLinha(
              icone: Icons.analytics_outlined,
              rotulo: 'Balanço Anual',
              valorWidget: Text(
                brl(rel.balancoAnual),
                style: alnText(
                  13,
                  color: rel.balancoAnual >= 0 ? const Color(0xFF34D399) : const Color(0xFFEF4444),
                  weight: FontWeight.w700,
                ),
              ),
            ),

            _buildPropriedadeLinha(
              icone: Icons.savings_outlined,
              rotulo: 'Investimentos Ano',
              valorWidget: Text(
                brl(rel.investimentosAno),
                style: alnText(13, color: const Color(0xFFFBBF24), weight: FontWeight.w700),
              ),
            ),

            _buildPropriedadeLinha(
              icone: Icons.info_outline_rounded,
              rotulo: 'Info Anual',
              valorWidget: _buildInfoAnualPilulas(rel),
              alinhamentoTopo: true,
            ),
          ],

          const SizedBox(height: 10),
          const Divider(height: 1, color: Color(0xFF2B2B2B)),
          const SizedBox(height: 8),

          // Botão Notion: "Ocultar / Mostrar 21 propriedades"
          InkWell(
            onTap: () {
              setState(() {
                _mostrarTodasPropriedades = !_mostrarTodasPropriedades;
              });
            },
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(
                children: [
                  Icon(
                    _mostrarTodasPropriedades ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                    color: const Color(0xFF9CA3AF),
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _mostrarTodasPropriedades ? 'Ocultar propriedades' : 'Mostrar propriedades',
                    style: alnText(13, color: const Color(0xFF9CA3AF), weight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Linha individual com ícone, rótulo e valor (Notion property style)
  Widget _buildPropriedadeLinha({
    required IconData icone,
    required String rotulo,
    required Widget valorWidget,
    bool alinhamentoTopo = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: alinhamentoTopo ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 175,
            child: Row(
              children: [
                Icon(icone, size: 16, color: const Color(0xFF9CA3AF)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    rotulo,
                    style: alnText(13, color: const Color(0xFF9CA3AF), weight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: valorWidget),
        ],
      ),
    );
  }

  /// Checkbox visual fiel ao Notion
  Widget _buildCheckboxIndicador(bool marcado) {
    return Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: marcado ? const Color(0xFF8B5CF6) : Colors.transparent,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(
          color: marcado ? const Color(0xFF8B5CF6) : const Color(0xFF4B5563),
          width: 1.5,
        ),
      ),
      child: marcado ? const Icon(Icons.check, size: 12, color: Colors.white) : null,
    );
  }

  /// Pílulas visuais de Info Mês idênticas ao print Notion:
  /// 🛒 Orçamento: R$7000
  /// 🟢 Entradas: R$0
  /// ⛔ Saídas: R$0
  /// 📊 Balanço Mensal: R$0
  /// 🔒 Investido: R$0
  Widget _buildInfoMesPilulas(RelatorioFinanceiro rel) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        _buildPilula(
          texto: '🛒 Orçamento: ${brl(rel.orcamentoMes)}',
          corFundo: const Color(0xFF262626),
          corTexto: Colors.white,
          corBorda: const Color(0xFF3F3F46),
        ),
        _buildPilula(
          texto: '🟢 Entradas: ${brl(rel.renda)}',
          corFundo: const Color(0xFF143023),
          corTexto: const Color(0xFF4ADE80),
          corBorda: const Color(0xFF1E5B3A),
        ),
        _buildPilula(
          texto: '⛔ Saídas: ${brl(rel.totalSaidas)}',
          corFundo: const Color(0xFF331A1A),
          corTexto: const Color(0xFFF87171),
          corBorda: const Color(0xFF5E2727),
        ),
        _buildPilula(
          texto: '📊 Balanço Mensal: ${brl(rel.balancoMensal)}',
          corFundo: const Color(0xFF1E293B),
          corTexto: rel.positivo ? const Color(0xFF4ADE80) : const Color(0xFFF87171),
          corBorda: const Color(0xFF334155),
        ),
        _buildPilula(
          texto: '🔒 Investido: ${brl(rel.investimentosMes)}',
          corFundo: const Color(0xFF2E2713),
          corTexto: const Color(0xFFFBBF24),
          corBorda: const Color(0xFF52431C),
        ),
      ],
    );
  }

  /// Pílulas visuais de Info Anual
  Widget _buildInfoAnualPilulas(RelatorioFinanceiro rel) {
    if (rel.rendaAnual == 0 && rel.saidasAno == 0 && rel.investimentosAno == 0) {
      return Text('Vazio', style: alnText(13, color: const Color(0xFF6B7280)));
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        _buildPilula(
          texto: '📈 Renda Ano: ${brl(rel.rendaAnual)}',
          corFundo: const Color(0xFF143023),
          corTexto: const Color(0xFF4ADE80),
          corBorda: const Color(0xFF1E5B3A),
        ),
        _buildPilula(
          texto: '⛔ Saídas Ano: ${brl(rel.saidasAno)}',
          corFundo: const Color(0xFF331A1A),
          corTexto: const Color(0xFFF87171),
          corBorda: const Color(0xFF5E2727),
        ),
        _buildPilula(
          texto: '⚖️ Balanço Ano: ${brl(rel.balancoAnual)}',
          corFundo: const Color(0xFF1E293B),
          corTexto: rel.balancoAnual >= 0 ? const Color(0xFF4ADE80) : const Color(0xFFF87171),
          corBorda: const Color(0xFF334155),
        ),
        _buildPilula(
          texto: '🔒 Investido Ano: ${brl(rel.investimentosAno)}',
          corFundo: const Color(0xFF2E2713),
          corTexto: const Color(0xFFFBBF24),
          corBorda: const Color(0xFF52431C),
        ),
      ],
    );
  }

  Widget _buildPilula({
    required String texto,
    required Color corFundo,
    required Color corTexto,
    required Color corBorda,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: corFundo,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: corBorda, width: 0.8),
      ),
      child: Text(
        texto,
        style: alnText(11, color: corTexto, weight: FontWeight.w700),
      ),
    );
  }
}
