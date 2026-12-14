import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'assistente_bot.dart' show abrirAssistente;
import 'business_market_card.dart';
import 'business_widgets.dart';

class BusinessMarkets extends ConsumerStatefulWidget {
  const BusinessMarkets({super.key});
  @override
  ConsumerState<BusinessMarkets> createState() => _BusinessMarketsState();
}

class _BusinessMarketsState extends ConsumerState<BusinessMarkets> {
  bool busy = false;
  String? error;
  String _statusFilter = 'ativo'; // 'todos' | 'ativo' | 'arquivado'

  Widget _buildFilterChip({
    required String id,
    required String label,
    required IconData icon,
    required Color color,
  }) {
    final isSelected = _statusFilter == id;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () => setState(() => _statusFilter = id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5.5),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.16)
              : const Color(0xFF131722),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected
                ? color
                : kAlnBorder.withValues(alpha: 0.8),
            width: isSelected ? 1.2 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: isSelected ? color : kAlnTextSec,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: alnText(
                11,
                weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? Colors.white : kAlnTextSec,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> remove(CompanyRow row) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir mercado?'),
        content: const Text(
          'Mercados vinculados devem ser desvinculados ou arquivados para preservar as referências.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => busy = true);
    try {
      await ref.read(marketRepositoryProvider).remove(row);
      ref.invalidate(businessMarketsProvider);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _abrirModalPromptPesquisa(List<CompanyRow> markets) async {
    final regiaoController = TextEditingController();

    // Contagem de nichos
    int totalNichos = 0;
    for (final m in markets) {
      final details = companyRow(m['details']);
      final structured = MarketStructuredData.fromDetails(details);
      totalNichos += structured.niches.length;
    }

    final copiou = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF131722),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF272B3C), width: 1.2),
        ),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        actionsPadding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF818CF8).withValues(alpha: 0.4)),
              ),
              child: const Icon(Icons.travel_explore_rounded, color: Color(0xFF818CF8), size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Pesquisa de Nicho Único com IA',
                    style: alnText(15, weight: FontWeight.w800, color: Colors.white),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'A IA fará uma pesquisa de mercado real na sua região',
                    style: alnText(11.5, color: kAlnTextSec),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'O prompt não usará textos pré-fabricados do sistema. Ele instruirá o ChatGPT, Claude ou Perplexity a pesquisar a fundo dados econômicos, volume de empresas e concorrência na sua região para escolher 1 ÚNICO NICHO definitivo.',
              style: alnText(12, color: const Color(0xFFCBD5E1)),
            ),
            const SizedBox(height: 16),
            Text(
              'Sua Cidade / Região de atuação:',
              style: alnText(12, weight: FontWeight.w700, color: Colors.white),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: regiaoController,
              style: alnText(13, color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Ex: São Paulo - SP, Curitiba, Campinas, Grande BH...',
                hintStyle: alnText(12, color: kAlnTextSec),
                prefixIcon: const Icon(Icons.location_on_rounded, size: 18, color: Color(0xFF22D3EE)),
                filled: true,
                fillColor: const Color(0xFF0E0F14),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF272B3C)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF272B3C)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF818CF8), width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0E0F14),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF272B3C)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.hub_rounded, size: 16, color: Color(0xFF34D399)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${markets.length} mercados e $totalNichos nichos candidatos para pesquisa comparativa.',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar', style: alnText(13, color: kAlnTextSec)),
          ),
          FilledButton.icon(
            onPressed: () async {
              await _gerarECopiarPromptPesquisa(markets, regiaoController.text.trim());
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: Text('Copiar Prompt de Pesquisa', style: alnText(13, weight: FontWeight.w700)),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF6366F1),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );

    if (copiou == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF131722),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFF22D3EE), width: 1.2),
          ),
          content: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF22D3EE).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.check_circle_rounded, color: Color(0xFF22D3EE), size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Prompt de Pesquisa de Mercado copiado!',
                      style: alnText(13, weight: FontWeight.w800, color: Colors.white),
                    ),
                    Text(
                      'Cole no ChatGPT, Claude, Perplexity ou Gemini com modo de busca/web ativo.',
                      style: alnText(11.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> _gerarECopiarPromptPesquisa(List<CompanyRow> markets, String regiaoInformada) async {
    final buffer = StringBuffer();
    final regiao = regiaoInformada.isNotEmpty ? regiaoInformada : '[INFORME SUA CIDADE / REGIÃO / ESTADO AQUI]';

    buffer.writeln('# 🔬 PESQUISA DE MERCADO REGIONAL & INTELIGÊNCIA COMPETITIVA');
    buffer.writeln('## MISSÃO CRÍTICA: DESCOBERTA E SELEÇÃO DE 1 (UM) ÚNICO NICHO DEFINITIVO');
    buffer.writeln();
    buffer.writeln('### 📍 REGIÃO ALVO DE ATUAÇÃO:');
    buffer.writeln('**$regiao**');
    buffer.writeln();
    buffer.writeln('---');
    buffer.writeln();
    buffer.writeln('### 🎯 SEU PAPEL & DIRETRIZ DE PESQUISA:');
    buffer.writeln('Você é um economista e consultor sênior de inteligência de mercado regional especializado em crescimento de empresas B2B e soluções de automação com Inteligência Artificial.');
    buffer.writeln();
    buffer.writeln('⚠️ DIRETRIZ OBRIGATÓRIA — NÃO UTILIZE SUPOSIÇÕES OU TEXTOS PRONTOS:');
    buffer.writeln('Ative suas ferramentas de PESQUISA NA WEB / BUSCA DE DADOS DE MERCADO (Search / Deep Research).');
    buffer.writeln('Você deve conduzir uma INVESTIGAÇÃO REAL sobre a densidade econômica, o volume de empresas ativas e a concorrência na região alvo informada ($regiao) para comparar e avaliar os mercados e nichos candidatos listados abaixo.');
    buffer.writeln();
    buffer.writeln('⚠️ REGRA INVIOLÁVEL:');
    buffer.writeln('Ao final da sua pesquisa, você deve escolher EXATAMENTE 1 (UM) ÚNICO NICHO CAMPEÃO.');
    buffer.writeln('• Não me dê uma lista de opções.');
    buffer.writeln('• Não responda com "depende do seu perfil".');
    buffer.writeln('• Não divida em "Top 3".');
    buffer.writeln('O nicho escolhido será o meu FOCO 100% EXCLUSIVO. Vou dedicar toda a minha energia de prospecção e fechamento nele.');
    buffer.writeln();
    buffer.writeln('---');
    buffer.writeln();
    buffer.writeln('### 📋 MERCADOS E NICHOS CANDIDATOS PARA INVESTIGAÇÃO:');
    buffer.writeln('Abaixo estão apenas as categorias e nichos candidatos que você deve pesquisar e comparar competitivamente na minha região:');
    buffer.writeln();

    int idxMercado = 1;
    for (final m in markets) {
      final nomeMercado = (m['name'] ?? 'Mercado').toString().trim();
      final details = companyRow(m['details']);
      final structured = MarketStructuredData.fromDetails(details);
      final niches = structured.niches;

      buffer.writeln('$idxMercado. 🏢 MERCADO: $nomeMercado');
      if (niches.isEmpty) {
        buffer.writeln('   • Nichos gerais do setor de $nomeMercado');
      } else {
        for (final n in niches) {
          final nomeNicho = n.name.trim();
          if (nomeNicho.isNotEmpty) {
            buffer.writeln('   • $nomeNicho');
          }
        }
      }
      buffer.writeln();
      idxMercado++;
    }

    buffer.writeln('---');
    buffer.writeln();
    buffer.writeln('### 🔍 CRITÉRIOS DA SUA PESQUISA DE MERCADO NA REGIÃO:');
    buffer.writeln('Para determinar qual é o melhor nicho para focar, pesquise na internet e cruze os seguintes pilares na região ($regiao):');
    buffer.writeln('1. **Densidade & Volume Real**: Quantos estabelecimentos desse nicho operam na região? É viável mapear rapidamente 100+ empresas ativas no Google Maps / Instagram / cadastros locais?');
    buffer.writeln('2. **Poder Aquisitivo & Ticket Médio**: Esse empresário tem margem saudável para pagar com facilidade contratos de Setup (R\$ 2.000 a R\$ 5.000) + Mensalidade recorrente (R\$ 1.500 a R\$ 3.000/mês)?');
    buffer.writeln('3. **Gargalo Real & Urgência da Dor**: Onde esse negócio perde dinheiro todos os dias? (Ex: demora para atender no WhatsApp, perda de leads fora do horário comercial, no-show em agendamentos, equipe de recepção sobrecarregada).');
    buffer.writeln('4. **Acessibilidade do Tomador de Decisão**: Quão fácil é falar diretamente com o dono/gestor pelo WhatsApp ou direct sem ser bloqueado por secretárias?');
    buffer.writeln('5. **Velocidade de Fechamento**: Qual desses nichos tem o ciclo de fechamento mais rápido (7 a 14 dias) devido à dor ser óbvia e mensurável?');
    buffer.writeln();
    buffer.writeln('---');
    buffer.writeln();
    buffer.writeln('### 📊 FORMATO OBRIGATÓRIO DA SUA RESPOSTA (SEM TEXTÕES):');
    buffer.writeln('• **SEM TEXTÕES NEM INTRODUÇÕES LONGAS:** Responda direto ao ponto, em tópicos concisos de 1 a 2 linhas.');
    buffer.writeln('• **FORMATO MONETÁRIO BRASILEIRO:** Todos os valores obrigatoriamente com ponto separador de milhar (ex.: R\$ 2.000, R\$ 10.000, R\$ 480.000).');
    buffer.writeln('• **MONEY GAP COMPACTO:** Entregue o vazamento de dinheiro em 1 parágrafo único e denso, sem múltiplos subtópicos.');
    buffer.writeln();
    buffer.writeln('#### 1. 🏆 O NICHO ESCOLHIDO (CAMPEÃO ÚNICO)');
    buffer.writeln('• **Mercado**: [Nome do Mercado]');
    buffer.writeln('• **Nicho Exato**: [Nome do Único Nicho Selecionado]');
    buffer.writeln('• **Perfil do Cliente Ideal (ICP)**: [Tamanho da empresa, faturamento estimado e equipe em 1 a 2 linhas]');
    buffer.writeln('• **Por que ele venceu TODOS os outros**: [Justificativa comparativa direta em até 2 linhas]');
    buffer.writeln();
    buffer.writeln('#### 2. 📈 DADOS DA SUA PESQUISA NA REGIÃO ($regiao)');
    buffer.writeln('• Estimativa de empresas ativas encontradas');
    buffer.writeln('• Ticket médio praticado e margem típica do nicho');
    buffer.writeln('• Como os concorrentes locais operam e onde estão falhando no atendimento e vendas (máx. 2 linhas)');
    buffer.writeln();
    buffer.writeln('#### 3. 💸 O GARGALO FINANCEIRO MAIS CARO (MONEY GAP)');
    buffer.writeln('• Parágrafo único e denso demonstrando exatamente onde o dinheiro vaza e quanto escapa do caixa todo mês');
    buffer.writeln();
    buffer.writeln('#### 4. 💎 A PROPOSTA DE VALOR & OFERTA IRRESISTÍVEL');
    buffer.writeln('• **Headline da Promessa**: [Frase direta de transformação de negócios]');
    buffer.writeln('• **O que você entrega**: [A infraestrutura / agentes de IA que resolvem o gargalo em 1 a 2 linhas]');
    buffer.writeln('• **Precificação Sugerida**: [Valor exato de Setup + Mensalidade recomendados com ponto de milhar]');
    buffer.writeln();
    buffer.writeln('#### 5. 🚀 PLANO DE ATAQUE DOS PRIMEIROS 14 DIAS');
    buffer.writeln('• **Dias 1 a 3 (Mapeamento)**: Como extrair a lista dos primeiros 100 estabelecimentos na região');
    buffer.writeln('• **Dias 4 a 8 (Abordagem Direta)**: O script exato de mensagem para WhatsApp/Direct que gera curiosidade imediata');
    buffer.writeln('• **Dias 9 a 14 (Diagnóstico & Fechamento)**: Roteiro para conduzir a reunião de 20 minutos e fechar os primeiros 3 clientes');

    await Clipboard.setData(ClipboardData(text: buffer.toString()));
  }

  Widget _buildCopyPromptButton(List<CompanyRow> markets) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () => _abrirModalPromptPesquisa(markets),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5.5),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
          ),
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF6366F1).withValues(alpha: 0.35),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.travel_explore_rounded, size: 14, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              'Pesquisar Nicho Único com IA',
              style: alnText(11.5, weight: FontWeight.w800, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExtrairMapsButton() {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: () => context.go('/alinhamento/operacao/infra-ia/imobgrowth/extracao-maps'),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5.5),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF00E5FF), Color(0xFF6366F1)],
          ),
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00E5FF).withValues(alpha: 0.3),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.place_rounded, size: 14, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              'Extrair Leads no Maps (Operação)',
              style: alnText(11.5, weight: FontWeight.w800, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (error != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(error!, style: alnText(12, color: Colors.orangeAccent)),
        ),
      ref
          .watch(businessMarketsProvider)
          .when(
            skipLoadingOnRefresh: true,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => TextButton(
              onPressed: () => ref.invalidate(businessMarketsProvider),
              child: const Text('Não foi possível carregar. Tentar novamente'),
            ),
            data: (data) {
              final rawMarkets = companyRows(data['markets']);
              final markets = [...rawMarkets]..sort((a, b) {
                final aActive =
                    (a['status'] ?? 'ativo').toString().toLowerCase() == 'ativo';
                final bActive =
                    (b['status'] ?? 'ativo').toString().toLowerCase() == 'ativo';
                if (aActive != bActive) {
                  return aActive ? -1 : 1;
                }
                final aName = (a['name'] ?? '').toString();
                final bName = (b['name'] ?? '').toString();
                return aName.compareTo(bName);
              });
              final infras = companyRows(data['infrastructures']),
                  links = companyRows(data['links']);

              final activeCount = markets
                  .where(
                    (m) =>
                        (m['status'] ?? 'ativo').toString().toLowerCase() ==
                        'ativo',
                  )
                  .length;
              final archivedCount = markets.length - activeCount;

              final filteredMarkets = markets.where((m) {
                final isAtivo = (m['status'] ?? 'ativo').toString().toLowerCase() == 'ativo';
                if (_statusFilter == 'ativo') return isAtivo;
                if (_statusFilter == 'arquivado') return !isAtivo;
                return true;
              }).toList();

              final totalNiches = markets.fold<int>(0, (acc, m) {
                final count = (m['niche_count'] as num?)?.toInt();
                if (count != null) return acc + count;
                return acc +
                    MarketStructuredData.countNiches(companyRow(m['details']));
              });

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Card de Observação / Diretriz Estratégica ──
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131722),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFF22D3EE).withValues(alpha: 0.35),
                        width: 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF22D3EE).withValues(alpha: 0.05),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: const Color(0xFF22D3EE).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.filter_alt_outlined,
                            size: 16,
                            color: Color(0xFF22D3EE),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              style: alnText(12.5, color: Colors.white70),
                              children: const [
                                TextSpan(
                                  text: 'Filtro: ',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF22D3EE),
                                  ),
                                ),
                                TextSpan(
                                  text:
                                      'priorize prestadores de serviços locais ou online com capacidade real de investir em crescimento.',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  if (markets.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _buildFilterChip(
                            id: 'todos',
                            label: 'Todos (${markets.length})',
                            icon: Icons.apps_rounded,
                            color: kBizCyan,
                          ),
                          _buildFilterChip(
                            id: 'ativo',
                            label: 'Ativos ($activeCount)',
                            icon: Icons.check_circle_outline_rounded,
                            color: const Color(0xFF34D399),
                          ),
                          _buildFilterChip(
                            id: 'arquivado',
                            label: 'Arquivados ($archivedCount)',
                            icon: Icons.archive_outlined,
                            color: const Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 4),
                          AlnPill(
                            label:
                                '$totalNiches ${totalNiches == 1 ? 'nicho mapeado' : 'nichos mapeados'}',
                            color: const Color(0xFF818CF8),
                            icon: Icons.hub_outlined,
                          ),
                          const SizedBox(width: 4),
                          _buildCopyPromptButton(markets),
                          const SizedBox(width: 4),
                          _buildExtrairMapsButton(),
                        ],
                      ),
                    ),
                  if (markets.isEmpty) ...[
                    Text(
                      'Nenhum mercado cadastrado ou encontrado.',
                      style: alnText(13, color: kAlnTextSec),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: () => abrirAssistente(
                            context,
                            fluxo: 'business_market',
                          ),
                          icon: const Icon(Icons.smart_toy_outlined),
                          label: const Text('Cadastrar mercado com o Tri'),
                        ),
                      ],
                    ),
                  ] else if (filteredMarkets.isEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                      margin: const EdgeInsets.only(top: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF131722),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: kAlnBorder),
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _statusFilter == 'arquivado'
                                  ? Icons.archive_outlined
                                  : Icons.inbox_outlined,
                              size: 32,
                              color: kAlnTextSec,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _statusFilter == 'arquivado'
                                  ? 'Nenhum mercado arquivado encontrado.'
                                  : 'Nenhum mercado ativo encontrado.',
                              style: alnText(13, color: Colors.white70),
                            ),
                            const SizedBox(height: 10),
                            TextButton.icon(
                              onPressed: () => setState(() => _statusFilter = 'todos'),
                              icon: const Icon(Icons.refresh_rounded, size: 14),
                              label: const Text('Exibir todos os mercados'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ] else ...[
                    // Grid Responsivo que preenche toda a largura da tela
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        final int crossAxisCount = width >= 1800
                            ? 5
                            : (width >= 1400
                                ? 4
                                : (width >= 980
                                    ? 3
                                    : (width >= 640 ? 2 : 1)));
                        const double spacing = 14;
                        final double itemWidth =
                            (width - (crossAxisCount - 1) * spacing) /
                            crossAxisCount;

                        return Wrap(
                          spacing: spacing,
                          runSpacing: spacing,
                          children: [
                            for (final market in filteredMarkets)
                              SizedBox(
                                width: crossAxisCount > 1
                                    ? itemWidth
                                    : double.infinity,
                                child: BusinessMarketCard(
                                  market: market,
                                  infrastructures: infras,
                                  links: links,
                                  busy: busy,
                                  onRemove: () => remove(market),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ],
              );
            },
          ),
    ],
  );
}
