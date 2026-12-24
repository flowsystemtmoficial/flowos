import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/business.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import 'alinhamento_theme.dart';
import 'aln_page_widgets.dart';
import 'business_widgets.dart';
import 'package:flow_os/core/widgets/flow_error_view.dart';

/// Página dedicada para visualização e gestão de uma Oferta do Negócio.
class OfferDetailsScreen extends ConsumerStatefulWidget {
  final String offerId;
  final BizOffer? initialOffer;

  const OfferDetailsScreen({
    super.key,
    required this.offerId,
    this.initialOffer,
  });

  @override
  ConsumerState<OfferDetailsScreen> createState() => _OfferDetailsScreenState();
}

class _OfferDetailsScreenState extends ConsumerState<OfferDetailsScreen> {
  int _selectedTab = 0; // 0: Frase & Tese, 1: Planos, 2: Entregáveis & Garantia, 3: Mercado & Estratégia

  BizOffer? _findOffer(BusinessData data) {
    if (widget.initialOffer != null && widget.initialOffer!.id == widget.offerId) {
      return widget.initialOffer;
    }
    for (final o in data.offers) {
      if (o.id == widget.offerId) return o;
    }
    for (final s in data.strategies) {
      for (final o in s.offers) {
        if (o.id == widget.offerId) return o;
      }
    }
    return widget.initialOffer;
  }

  Future<void> _editar(BuildContext context, BizOffer offer) async {
    await context.push('/alinhamento/business/oferta/editar?id=${offer.id}', extra: offer);
    ref.invalidate(businessProvider);
  }

  void _copyPromiseAiPrompt(BuildContext context, BizOffer offer) {
    final companyRow = ref.read(businessMarketsProvider).valueOrNull;
    final biz = ref.read(businessProvider).valueOrNull;

    final offerName = offer.name.isNotEmpty ? offer.name : 'Oferta Comercial';
    final currentTarget = offer.offerTarget;
    final currentMechanism = offer.offerMechanism;

    MarketNiche? nicho;
    if (companyRow != null) {
      final rawMarkets = companyRow['markets'];
      final List<Map<String, dynamic>> marketsList = rawMarkets is List
          ? rawMarkets.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
          : const [];
      for (final m in marketsList) {
        if (offer.marketId != null && m['id']?.toString() == offer.marketId) {
          final details = Map<String, dynamic>.from(m['details'] as Map? ?? const {});
          final structured = MarketStructuredData.fromDetails(details);
          if (structured.niches.isNotEmpty) {
            nicho = structured.niches.first;
            break;
          }
        }
      }
      if (nicho == null && marketsList.isNotEmpty) {
        for (final m in marketsList) {
          final details = Map<String, dynamic>.from(m['details'] as Map? ?? const {});
          final structured = MarketStructuredData.fromDetails(details);
          if (structured.niches.isNotEmpty) {
            nicho = structured.niches.first;
            break;
          }
        }
      }
    }

    String connectedInfraName = '';
    if (offer.infrastructureId != null && biz != null) {
      final infra = biz.infrastructures.where((i) => i.id == offer.infrastructureId).firstOrNull;
      if (infra != null) {
        connectedInfraName = infra.name;
      }
    }

    final nomeNicho = nicho?.name ?? (currentTarget.isNotEmpty ? currentTarget : 'Nicho de Mercado');
    final mecanismoNome = currentMechanism.isNotEmpty
        ? currentMechanism
        : (connectedInfraName.isNotEmpty ? connectedInfraName : (offer.infrastructureName.isNotEmpty ? offer.infrastructureName : 'Mecanismo Único'));
    final gapProblem = nicho?.gapAnalysis['problem_attack'] ?? offer.problemEliminated;
    final gapLoss = nicho?.gapAnalysis['problem_loss'] ?? '';
    final moneyWhere = nicho?.moneyGap.ondeDinheiroPerdido ?? '';
    final thesis = nicho?.opportunity.thesis ?? '';

    final prompt = StringBuffer();
    prompt.writeln('# 💎 CRIAÇÃO DA PROMESSA DA OFERTA (THE ONE-SENTENCE OFFER · \$100M OFFERS)');
    prompt.writeln('No mesmo chat e contexto anterior do nicho e do Mecanismo Único, agora vamos construir a **Promessa Central Irresistível (The Promise)** para esta oferta:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** $offerName');
    prompt.writeln('- **Nicho / Segmento:** $nomeNicho');
    if (mecanismoNome.isNotEmpty) prompt.writeln('- **Mecanismo Único:** $mecanismoNome');
    if (connectedInfraName.isNotEmpty) prompt.writeln('- **Infraestrutura Conectada:** $connectedInfraName');
    if (gapProblem.isNotEmpty) prompt.writeln('- **Problema Nº 1 a eliminar:** $gapProblem');
    if (gapLoss.isNotEmpty) prompt.writeln('- **O que a empresa perde hoje:** $gapLoss');
    if (moneyWhere.isNotEmpty) prompt.writeln('- **Vazamento de dinheiro identificado:** $moneyWhere');
    if (thesis.isNotEmpty) prompt.writeln('- **Tese da oportunidade:** $thesis');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 ESTRUTURAÇÃO DA PROMESSA (MAD-LIBS FRAMEWORK):');
    prompt.writeln('Crie 3 opções poderosas e persuasivas da promessa na fórmula:');
    prompt.writeln('**"Nós ajudamos [1. Nicho/ICP] a [2. Resultado Específico & Mensurável] através de [3. Mecanismo Único] sem [4. Maior Dor / Método Antigo / Sacrifício]."**');
    prompt.writeln();
    prompt.writeln('### 1. PÚBLICO / NICHO (Nós ajudamos):');
    prompt.writeln('- Definição clara e atrativa do cliente ideal (ICP).');
    prompt.writeln();
    prompt.writeln('### 2. RESULTADO DOS SONHOS (A alcançarem / conquistarem):');
    prompt.writeln('- Benefício financeiro, de tempo ou operacional tangível.');
    prompt.writeln();
    prompt.writeln('### 3. MECANISMO ÚNICO (Por meio do):');
    prompt.writeln('- O nome do veículo/stack proprietária que dá autoridade imediata à promessa.');
    prompt.writeln();
    prompt.writeln('### 4. MÉTODO ANTIGO / DOR EVITADA (Sem depender de):');
    prompt.writeln('- O esforço, processo manual frustrante ou custo que o cliente quer evitar.');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- SEM TEXTÕES NEM EXPLICAÇÕES: Apresente a frase completa pronta para o campo Headline, seguida dos 4 campos individuais em 1 única linha cada.');
    prompt.writeln('- Todos os valores monetários em R\$ com ponto separador de milhar (ex.: R\$ 2.000, R\$ 10.000).');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas da Promessa copiadas! Cole no mesmo chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF34D399),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyValueEquationAiPrompt(BuildContext context, BizOffer offer) {
    final offerName = offer.name.isNotEmpty ? offer.name : 'Oferta Comercial';
    final nicho = offer.offerTarget.isNotEmpty ? offer.offerTarget : 'Nicho de Mercado';
    final mecanismo = offer.offerMechanism.isNotEmpty ? offer.offerMechanism : 'Mecanismo Único';

    final prompt = StringBuffer();
    prompt.writeln('# ⚖️ EQUAÇÃO DE VALOR DA OFERTA (\$100M OFFERS · ALEX HORMOZI)');
    prompt.writeln('No mesmo chat e contexto anterior da oferta e da promessa, vamos agora destrinchar a **Equação de Valor** para maximizar a conversão:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** $offerName');
    prompt.writeln('- **Nicho / Segmento:** $nicho');
    prompt.writeln('- **Mecanismo Único:** $mecanismo');
    if (offer.fullSentence.isNotEmpty) prompt.writeln('- **Promessa Central:** ${offer.fullSentence}');
    if (offer.problemEliminated.isNotEmpty) prompt.writeln('- **Problema Eliminado:** ${offer.problemEliminated}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 PERGUNTAS ESTRATÉGICAS DA EQUAÇÃO DE VALOR:');
    prompt.writeln('Com base na fórmula do Valor = (Dream Outcome × Likelihood) / (Time Delay × Effort & Sacrifice), responda:');
    prompt.writeln();
    prompt.writeln('### 1. PROBLEMA QUE ELIMINAMOS:');
    prompt.writeln('- Qual a dor central, gargalo ou sangramento estancado definitivamente? Como o cliente sofre sem a nossa solução?');
    prompt.writeln();
    prompt.writeln('### 2. RESULTADO QUE CRIAMOS:');
    prompt.writeln('- O que passa a acontecer no dia a dia do cliente quando o sistema está ativo? (Dream outcome claro e tangível)');
    prompt.writeln();
    prompt.writeln('### 3. IMPACTO FINANCEIRO POTENCIAL:');
    prompt.writeln('- Qual o retorno financeiro esperado em R\$ por mês? (Ex.: recuperação de orçamentos perdidos, novas vendas geradas)');
    prompt.writeln();
    prompt.writeln('### 4. POR QUE ISSO IMPORTA AGORA?:');
    prompt.writeln('- Qual o custo de inação? O que o cliente perde a cada semana ou mês adiando a decisão?');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- SEM TEXTÕES NEM SUBTÓPICOS: Responda em parágrafos únicos e ultra-compactos (1 a 2 linhas por campo), direto ao ponto.');
    prompt.writeln('- Todos os valores monetários em R\$ com ponto separador de milhar brasileiro (ex.: R\$ 2.000, R\$ 10.000, R\$ 480.000).');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas da Equação de Valor copiadas! Cole no mesmo chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF6366F1),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyWhatTheyGetAiPrompt(BuildContext context, BizOffer offer) {
    final offerName = offer.name.isNotEmpty ? offer.name : 'Oferta Comercial';
    final nicho = offer.offerTarget.isNotEmpty ? offer.offerTarget : 'Nicho de Mercado';
    final mecanismo = offer.offerMechanism.isNotEmpty ? offer.offerMechanism : 'Mecanismo Único';

    final prompt = StringBuffer();
    prompt.writeln('# 📦 O QUE ELES GANHAM · ENTREGÁVEIS, GARANTIA & BÔNUS (\$100M OFFERS)');
    prompt.writeln('No mesmo chat e contexto anterior, vamos empilhar valor e reverter o risco para a oferta:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** $offerName');
    prompt.writeln('- **Nicho / Segmento:** $nicho');
    prompt.writeln('- **Mecanismo Único:** $mecanismo');
    if (offer.fullSentence.isNotEmpty) prompt.writeln('- **Promessa:** ${offer.fullSentence}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 ESTRUTURAÇÃO DE ENTREGÁVEIS & GARANTIA:');
    prompt.writeln('### 1. ENTREGÁVEIS PRINCIPAIS (What They Get):');
    prompt.writeln('- Liste de 3 a 5 entregáveis centrais de alto valor percebido (soluções, não tarefas operacionais). Foco no resultado e no Mecanismo.');
    prompt.writeln();
    prompt.writeln('### 2. GARANTIA IRRESISTÍVEL (Reversão de Risco):');
    prompt.writeln('- Crie 2 opções de garantia poderosa: uma condicional (baseada em ação/resultado) e uma incondicional (satisfação).');
    prompt.writeln('- Ex.: "30 dias de garantia incondicional ou acompanhamento gratuito até recuperar os primeiros R\$ 10.000".');
    prompt.writeln();
    prompt.writeln('### 3. BÔNUS DE ACELERAÇÃO:');
    prompt.writeln('- Crie de 2 a 3 bônus exclusivos que resolvem o próximo problema do cliente (ex.: treinamentos, scripts prontos, playbooks).');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- Direto ao ponto e sem enrolação: Entregáveis em tópicos de 1 linha cada, Garantia em parágrafo único de 2 linhas e Bônus em 1 linha cada.');
    prompt.writeln('- Todos os valores monetários em R\$ com ponto separador de milhar (ex.: R\$ 2.000, R\$ 10.000).');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas de O Que Eles Ganham copiadas! Cole no mesmo chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFF59E0B),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyMonetizationAiPrompt(BuildContext context, BizOffer offer) {
    final offerName = offer.name.isNotEmpty ? offer.name : 'Oferta Comercial';
    final nicho = offer.offerTarget.isNotEmpty ? offer.offerTarget : 'Nicho de Mercado';
    final mecanismo = offer.offerMechanism.isNotEmpty ? offer.offerMechanism : 'Mecanismo Único';

    final prompt = StringBuffer();
    prompt.writeln('# 💰 MONETIZAÇÃO & PRECIFICAÇÃO PREMIUM (SETUP + RECORRÊNCIA)');
    prompt.writeln('No mesmo chat e contexto anterior, vamos calibrar a precificação e unit economics da oferta:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** $offerName');
    prompt.writeln('- **Nicho / Segmento:** $nicho');
    prompt.writeln('- **Mecanismo Único:** $mecanismo');
    if (offer.fullSentence.isNotEmpty) prompt.writeln('- **Promessa:** ${offer.fullSentence}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 DEFINIÇÃO DE PRECIFICAÇÃO E MARGENS:');
    prompt.writeln('Considerando um modelo híbrido de implementação de alto valor (Setup) + acompanhamento contínuo (Retainer/MRR):');
    prompt.writeln();
    prompt.writeln('### 1. SETUP / RELEASE FEE:');
    prompt.writeln('- Qual o valor justo e defensável de taxa de implementação na entrada? (Ex.: R\$ 3.000 a R\$ 15.000)');
    prompt.writeln();
    prompt.writeln('### 2. CUSTO DE FULFILLMENT:');
    prompt.writeln('- Qual o custo estimado mensal de APIs, servidores e horas operacionais para entregar e manter essa solução?');
    prompt.writeln();
    prompt.writeln('### 3. CAC ALVO (Custo de Aquisição de Cliente):');
    prompt.writeln('- Quanto podemos pagar para adquirir um cliente e manter payback imediato no setup?');
    prompt.writeln();
    prompt.writeln('### 4. MANAGEMENT / RETAINER MENSAL:');
    prompt.writeln('- Qual a mensalidade recorrente (MRR) justa para sustentação, evolução e suporte técnico? (Ex.: R\$ 1.200 a R\$ 3.500/mês)');
    prompt.writeln();
    prompt.writeln('### 5. MARGEM BRUTA ALVO (%):');
    prompt.writeln('- Qual a projeção de margem bruta percentual saudável? (Meta: > 75%)');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- Respostas ultra-sintéticas de 1 linha por item, sem justificativas longas.');
    prompt.writeln('- Valores obrigatórios em R\$ com ponto separador de milhar (ex.: Setup: R\$ 5.000, Retainer: R\$ 2.500/mês).');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas de Monetização copiadas! Cole no mesmo chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyRoiLogicAiPrompt(BuildContext context, BizOffer offer) {
    final offerName = offer.name.isNotEmpty ? offer.name : 'Oferta Comercial';
    final nicho = offer.offerTarget.isNotEmpty ? offer.offerTarget : 'Nicho de Mercado';
    final mecanismo = offer.offerMechanism.isNotEmpty ? offer.offerMechanism : 'Mecanismo Único';

    final prompt = StringBuffer();
    prompt.writeln('# 📈 LÓGICA DE ROI · A CONTA ECONOMICAMENTE ÓBVIA (NO-BRAINER)');
    prompt.writeln('No mesmo chat e contexto anterior, vamos construir a matemática de ROI e o argumento de fechamento:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** $offerName');
    prompt.writeln('- **Nicho / Segmento:** $nicho');
    prompt.writeln('- **Mecanismo Único:** $mecanismo');
    if (offer.fullSentence.isNotEmpty) prompt.writeln('- **Promessa:** ${offer.fullSentence}');
    if (offer.problemEliminated.isNotEmpty) prompt.writeln('- **Problema Resolvido:** ${offer.problemEliminated}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 MATEMÁTICA DE RETORNO DO INVESTIMENTO (ROI):');
    prompt.writeln('Responda às 4 perguntas que tornam o investimento óbvio na mesa de negociação:');
    prompt.writeln();
    prompt.writeln('### 1. QUANTOS CLIENTES/RESULTADOS PARA O BREAKEVEN?');
    prompt.writeln('- Quantas vendas ou clientes fechados o cliente precisa conquistar para pagar 100% da solução? (Ex.: "Apenas 1 a 2 novos clientes já pagam o setup integralmente")');
    prompt.writeln();
    prompt.writeln('### 2. QUANTO VALE UM NOVO CLIENTE PARA ELE?');
    prompt.writeln('- Qual o ticket médio ou LTV que um cliente gera no negócio dele?');
    prompt.writeln();
    prompt.writeln('### 3. QUANTO VALE O PROBLEMA QUE ESTAMOS RESOLVENDO?');
    prompt.writeln('- Quanto dinheiro ele perde hoje todo mês deixando esse problema sem solução?');
    prompt.writeln();
    prompt.writeln('### 4. POR QUE O INVESTIMENTO É ECONOMICAMENTE ÓBVIO?');
    prompt.writeln('- O pitch irrefutável comparando o custo da inação vs o valor da contratação (ex.: "O investimento custa menos de 10% do dinheiro que já fica na mesa todo mês").');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- Responda às 4 perguntas em parágrafos únicos e ultra-compactos (1 a 2 linhas cada), sem textão ou floreios.');
    prompt.writeln('- Todos os valores monetários em R\$ com ponto separador de milhar (ex.: R\$ 2.000, R\$ 10.000).');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas de Lógica de ROI copiadas! Cole no mesmo chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF8B5CF6),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyMetasAiPrompt(BuildContext context, BizOffer offer) {
    final offerName = offer.name.isNotEmpty ? offer.name : 'Oferta Comercial';
    final nicho = offer.offerTarget.isNotEmpty ? offer.offerTarget : 'Nicho de Mercado';
    final mecanismo = offer.offerMechanism.isNotEmpty ? offer.offerMechanism : 'Mecanismo Único';

    final prompt = StringBuffer();
    prompt.writeln('# 🎯 METAS & MATEMÁTICA DO NEGÓCIO AI-FIRST (THE \$100K MATH)');
    prompt.writeln('No mesmo chat e contexto anterior da oferta, do nicho e da precificação, vamos agora desenhar a **Matemática do Negócio**:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** $offerName');
    prompt.writeln('- **Nicho / Segmento:** $nicho');
    prompt.writeln('- **Mecanismo Único:** $mecanismo');
    if (offer.fullSentence.isNotEmpty) prompt.writeln('- **Promessa:** ${offer.fullSentence}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 PARÂMETROS DA CONTA (CENÁRIO DE CRESCIMENTO):');
    prompt.writeln('Com o objetivo de construir uma receita previsível de R\$ 30K a R\$ 100K/mês combinando setup + mensalidade recorrente (MRR):');
    prompt.writeln();
    prompt.writeln('### 1. SETUP MÉDIO POR CLIENTE:');
    prompt.writeln('- Qual o valor sugerido de setup por novo cliente? (Ex.: R\$ 3.000 a R\$ 5.000)');
    prompt.writeln();
    prompt.writeln('### 2. MRR MÉDIO POR CLIENTE:');
    prompt.writeln('- Qual a mensalidade recorrente média por cliente retido? (Ex.: R\$ 1.200 a R\$ 2.000/mês)');
    prompt.writeln();
    prompt.writeln('### 3. NOVOS CLIENTES / MÊS:');
    prompt.writeln('- Quantos novos clientes por mês é uma meta realista para o ritmo de aquisição? (Ex.: 2 a 4 novos clientes/mês)');
    prompt.writeln();
    prompt.writeln('### 4. CLIENTES RECORRENTES ATIVOS:');
    prompt.writeln('- Quantos clientes ativos na base para atingir estabilidade de caixa? (Ex.: 10 a 20 clientes recorrentes)');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- Indique apenas os números exatos recomendados para os 4 parâmetros e o cálculo final em formato conciso de 1 linha por item.');
    prompt.writeln('- Utilize sempre o ponto como separador de milhar (ex.: R\$ 3.000, R\$ 10.000, R\$ 50.000/mês).');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas de Metas copiadas! Cole no mesmo chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFA78BFA),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyAiFirstAiPrompt(BuildContext context, BizOffer offer) {
    final offerName = offer.name.isNotEmpty ? offer.name : 'Oferta Comercial';
    final nicho = offer.offerTarget.isNotEmpty ? offer.offerTarget : 'Nicho de Mercado';
    final mecanismo = offer.offerMechanism.isNotEmpty ? offer.offerMechanism : 'Mecanismo Único';

    final prompt = StringBuffer();
    prompt.writeln('# 🤖 CONSOLIDAÇÃO DO NEGÓCIO AI-FIRST & VALIDAÇÃO (OFFER TEST)');
    prompt.writeln('No mesmo chat e contexto anterior, vamos consolidar o **One-Pager AI-First** e responder aos critérios do AI-First Offer Test:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** $offerName');
    prompt.writeln('- **Nicho / Segmento:** $nicho');
    prompt.writeln('- **Mecanismo Único:** $mecanismo');
    if (offer.infrastructureName.isNotEmpty) prompt.writeln('- **Infraestrutura:** ${offer.infrastructureName}');
    if (offer.fullSentence.isNotEmpty) prompt.writeln('- **Promessa:** ${offer.fullSentence}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 OS 9 PILARES DO NEGÓCIO AI-FIRST:');
    prompt.writeln('Entregue os textos refinados para os seguintes 9 campos de cadastro:');
    prompt.writeln('1. **Meu nicho:**');
    prompt.writeln('2. **Meu ICP:**');
    prompt.writeln('3. **Meu problema Nº 1:**');
    prompt.writeln('4. **Minha infraestrutura:**');
    prompt.writeln('5. **Meu mecanismo:**');
    prompt.writeln('6. **Minha promessa:**');
    prompt.writeln('7. **Meu setup (R\$):**');
    prompt.writeln('8. **Meu MRR (R\$):**');
    prompt.writeln('9. **Meta de clientes:**');
    prompt.writeln();
    prompt.writeln('## 🔍 VALIDAÇÃO DO AI-FIRST OFFER TEST:');
    prompt.writeln('Faça um diagnóstico rápido: a oferta possui alta probabilidade de sucesso, margem bruta acima de 75%, resolução de dor real e alavancagem de IA sem sobrecarregar horas manuais?');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- Liste os 9 campos prontos para preenchimento, com cada resposta em 1 única linha concisa.');
    prompt.writeln('- Valores em R\$ obrigatoriamente com ponto separador de milhar (ex.: R\$ 2.000, R\$ 10.000).');
    prompt.writeln('- Diagnóstico do Offer Test em no máximo 2 linhas compactas.');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas de AI-First copiadas! Cole no mesmo chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF34D399),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  void _copyPlansAiPrompt(BuildContext context, BizOffer offer) {
    final offerName = offer.name.isNotEmpty ? offer.name : 'Oferta Comercial';
    final nicho = offer.offerTarget.isNotEmpty ? offer.offerTarget : 'Nicho de Mercado';
    final mecanismo = offer.offerMechanism.isNotEmpty ? offer.offerMechanism : 'Mecanismo Único';

    final prompt = StringBuffer();
    prompt.writeln('# 📦 ARQUITETURA DE PLANOS DA OFERTA (DIY / DWY / DFY)');
    prompt.writeln('No mesmo chat e contexto anterior da oferta, vamos estruturar os **Planos Multi-Níveis da Oferta** para permitir ancoragem de preço e atender diferentes perfis de clientes:');
    prompt.writeln();
    prompt.writeln('## 📌 CONTEXTO ATIVO:');
    prompt.writeln('- **Oferta Comercial:** $offerName');
    prompt.writeln('- **Nicho / Segmento:** $nicho');
    prompt.writeln('- **Mecanismo Único:** $mecanismo');
    if (offer.fullSentence.isNotEmpty) prompt.writeln('- **Promessa:** ${offer.fullSentence}');
    prompt.writeln();
    prompt.writeln('---');
    prompt.writeln();
    prompt.writeln('## 📋 ESTRUTURE OS 3 NÍVEIS DE PLANO:');
    prompt.writeln('Para cada um dos 3 modelos (DIY, DWY e DFY), forneça:');
    prompt.writeln('- **Nome do Plano**');
    prompt.writeln('- **Modelo de Entrega:** DIY (Faça você mesmo), DWY (Faça com você) ou DFY (Feito para você)');
    prompt.writeln('- **Preço de Implementação (Setup R\$)**');
    prompt.writeln('- **Mensalidade (MRR R\$)**');
    prompt.writeln('- **Headline do Plano** (Frase de chamada em 1 linha)');
    prompt.writeln('- **O que está incluído** (Lista de 3 a 5 entregáveis/benefícios)');
    prompt.writeln();
    prompt.writeln('### 1. PLANO DIY (Do It Yourself):');
    prompt.writeln('- Opção de entrada / capacitação / autoatendimento.');
    prompt.writeln();
    prompt.writeln('### 2. PLANO DWY (Done With You):');
    prompt.writeln('- Plano recomendado (Core): Implementação guiada + mentoria + sistema configurado.');
    prompt.writeln();
    prompt.writeln('### 3. PLANO DFY (Done For You):');
    prompt.writeln('- Plano VIP / Full Service: Chave na mão, tudo implementado e gerido por nós.');
    prompt.writeln();
    prompt.writeln('### 💡 FORMATO DE RESPOSTA OBRIGATÓRIO (SEM TEXTÕES):');
    prompt.writeln('- Estruture cada plano de forma compacta (Nome, Modelo, Setup, MRR, Headline em 1 linha e 3 bullets de entregáveis rápidos).');
    prompt.writeln('- Todos os valores monetários com ponto separador de milhar (ex.: Setup: R\$ 3.000, Mensalidade: R\$ 1.500).');

    Clipboard.setData(ClipboardData(text: prompt.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Perguntas de Planos copiadas! Cole no mesmo chat da IA.',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF38BDF8),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _excluir(BuildContext context, BizOffer offer) async {
    final ok = await confirmarBiz(context, 'Excluir definitivamente a oferta "${offer.name}"?');
    if (!ok) return;
    try {
      await ref.read(businessRepositoryProvider).remover('offer', offer.id);
      ref.invalidate(businessProvider);
      if (context.mounted) {
        context.pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Oferta excluída com sucesso.')),
        );
      }
    } catch (e) {
      if (context.mounted) avisoBiz(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bizAsync = ref.watch(businessProvider);
    final marketsAsync = ref.watch(businessMarketsProvider);

    return bizAsync.when(
      loading: () => const Scaffold(
        backgroundColor: kAlnBackground,
        body: Center(child: CircularProgressIndicator(color: kAlnPrimary)),
      ),
      error: (err, _) => Scaffold(
        backgroundColor: kAlnBackground,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          iconTheme: const IconThemeData(color: Colors.white),
          title: Text('Oferta', style: alnText(17, weight: FontWeight.w700)),
        ),
        body: FlowErrorView(error: err, onRetry: () => ref.invalidate(businessProvider)),
      ),
      data: (data) {
        final offer = _findOffer(data);
        if (offer == null) {
          return Scaffold(
            backgroundColor: kAlnBackground,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              iconTheme: const IconThemeData(color: Colors.white),
              title: Text('Oferta não encontrada', style: alnText(17, weight: FontWeight.w700)),
            ),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.search_off_rounded, size: 48, color: kAlnTextSec),
                  const SizedBox(height: 12),
                  Text('Esta oferta não foi encontrada ou foi removida.', style: alnText(14, color: kAlnTextSec)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => context.pop(),
                    style: ElevatedButton.styleFrom(backgroundColor: kAlnPrimary),
                    child: const Text('Voltar para Business'),
                  ),
                ],
              ),
            ),
          );
        }

        // Buscar dados do mercado conectado se houver
        Map<String, dynamic>? connectedMarket;
        if (offer.marketId != null && offer.marketId!.isNotEmpty) {
          final marketsList = (marketsAsync.asData?.value['markets'] as List? ?? []).cast<Map>();
          for (final m in marketsList) {
            if (m['id'] == offer.marketId) {
              connectedMarket = Map<String, dynamic>.from(m);
              break;
            }
          }
        }

        const cor = Color(0xFF34D399);

        return AlnScaffold(
          backgroundColor: kAlnBackground,
          bottomNavigationBar: const AlnBottomNav(index: AlnBottomNav.business),
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              tooltip: 'Voltar',
              onPressed: () => context.pop(),
            ),
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: cor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.diamond_rounded, color: cor, size: 18),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    offer.name,
                    overflow: TextOverflow.ellipsis,
                    style: alnText(16.5, weight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            actions: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF818CF8),
                  side: const BorderSide(color: Color(0xFF6366F1), width: 1),
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                ),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 14),
                label: const Text('Playbook / PDF', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                onPressed: () => context.push('/alinhamento/business/playbook'),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.edit_outlined, color: Color(0xFFA7F3D0)),
                tooltip: 'Editar Oferta',
                onPressed: () => _editar(context, offer),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFF87171)),
                tooltip: 'Excluir Oferta',
                onPressed: () => _excluir(context, offer),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── HERO CARD ──
                    _buildHeroCard(context, offer, cor),
                    const SizedBox(height: 18),

                    // ── CARD: SUA OFERTA COMEÇA A TOMAR FORMA (IMAGEM 1) ──
                    _buildOfferDirectionHeaderCard(offer, cor),
                    const SizedBox(height: 18),

                    // ── SELETOR DE ABAS DA OFERTA ──
                    _buildTabSelector(offer, cor),
                    const SizedBox(height: 20),

                    // ── CONTEÚDO DA ABA ATIVA ──
                    if (_selectedTab == 0) ...[
                      // 0: A · THE PROMISE
                      _buildPromiseOfferSection(context, offer, cor),
                      if (offer.expandedPromise.isNotEmpty || offer.positioning.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        _buildPromiseSection(offer),
                      ],
                    ] else if (_selectedTab == 1) ...[
                      // 1: B · VALUE EQUATION
                      _buildValueEquationSection(context, offer, cor),
                    ] else if (_selectedTab == 2) ...[
                      // 2: C · WHAT THEY GET
                      _buildWhatTheyGetSection(context, offer, cor),
                    ] else if (_selectedTab == 3) ...[
                      // 3: D · MONETIZATION
                      _buildMonetizationSection(context, offer, cor),
                    ] else if (_selectedTab == 4) ...[
                      // 4: E · ROI LOGIC
                      _buildRoiLogicSection(context, offer, cor),
                    ] else if (_selectedTab == 5) ...[
                      // 5: F · METAS
                      _buildMetasSection(context, offer, cor),
                    ] else if (_selectedTab == 6) ...[
                      // 6: G · AI-FIRST
                      _buildAiFirstSection(context, offer, cor),
                    ] else if (_selectedTab == 7) ...[
                      // 7: 💎 PLANOS (DIY / DWY / DFY)
                      _buildPlansSection(context, offer, cor),
                    ] else if (_selectedTab == 8) ...[
                      // 8: 🌐 MERCADO & ESTRATÉGIA
                      _buildMarketConnectionSection(context, offer, connectedMarket),
                      if (offer.notes.isNotEmpty || offer.strategyName.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        _buildMetaSection(offer),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ── SELETOR DE ABAS DA OFERTA ──
  Widget _buildTabSelector(BizOffer offer, Color cor) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kAlnBorder),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _tabButton(
              index: 0,
              icon: Icons.format_quote_rounded,
              label: 'A promessa',
              count: offer.fullSentence.isNotEmpty ? '✓' : null,
              cor: cor,
            ),
            const SizedBox(width: 8),
            _tabButton(
              index: 1,
              icon: Icons.functions_rounded,
              label: 'Equação de valor',
              count: offer.valueEquation.isNotEmpty ? '✓' : null,
              cor: cor,
            ),
            const SizedBox(width: 8),
            _tabButton(
              index: 2,
              icon: Icons.inventory_2_outlined,
              label: 'O que eles ganham?',
              count: '${offer.deliverables.length}',
              cor: cor,
            ),
            const SizedBox(width: 8),
            _tabButton(
              index: 3,
              icon: Icons.monetization_on_outlined,
              label: 'Monetização',
              count: offer.monetization.isNotEmpty ? '✓' : null,
              cor: cor,
            ),
            const SizedBox(width: 8),
            _tabButton(
              index: 4,
              icon: Icons.trending_up_rounded,
              label: 'Lógica de ROI',
              count: offer.roiLogic.isNotEmpty ? '✓' : null,
              cor: cor,
            ),
            const SizedBox(width: 8),
            _tabButton(
              index: 5,
              icon: Icons.calculate_outlined,
              label: 'Metas',
              count: offer.metaMath.isNotEmpty ? '✓' : null,
              cor: cor,
            ),
            const SizedBox(width: 8),
            _tabButton(
              index: 6,
              icon: Icons.psychology_outlined,
              label: 'AI-First',
              count: '${offer.aiFirstChecklist.values.where((v) => v).length}/19',
              cor: cor,
            ),
            const SizedBox(width: 8),
            _tabButton(
              index: 7,
              icon: Icons.layers_outlined,
              label: 'Planos',
              count: '${offer.plans.length}',
              cor: cor,
            ),
            const SizedBox(width: 8),
            _tabButton(
              index: 8,
              icon: Icons.public_rounded,
              label: 'Mercado & Estratégia',
              count: offer.marketId != null && offer.marketId!.isNotEmpty ? '✓' : null,
              cor: cor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabButton({
    required int index,
    required IconData icon,
    required String label,
    String? count,
    required Color cor,
  }) {
    final active = _selectedTab == index;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() => _selectedTab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: active ? cor.withValues(alpha: 0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? cor.withValues(alpha: 0.6) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: active ? cor : kAlnTextSec),
            const SizedBox(width: 8),
            Text(
              label,
              style: alnText(
                13,
                weight: active ? FontWeight.w800 : FontWeight.w600,
                color: active ? Colors.white : kAlnTextSec,
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: active ? cor.withValues(alpha: 0.28) : Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  count,
                  style: alnText(10.5, weight: FontWeight.w800, color: active ? cor : kAlnTextSec),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── SEÇÃO: A · THE PROMISE (TAB 0) ──
  Widget _buildPromiseOfferSection(BuildContext context, BizOffer offer, Color cor) {
    final hasSentence = offer.fullSentence.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── HERO BANNER DA PROMESSA ──
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                cor.withValues(alpha: 0.15),
                const Color(0xFF064E3B).withValues(alpha: 0.25),
                kAlnSurface,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cor.withValues(alpha: 0.35)),
            boxShadow: [
              BoxShadow(
                color: cor.withValues(alpha: 0.08),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: cor.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.format_quote_rounded, color: cor, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'A PROMESSA CENTRAL',
                          style: alnText(11.5, weight: FontWeight.w900, color: cor),
                        ),
                        Text(
                          'A promessa central e o mecanismo traduzidos em clareza cirúrgica.',
                          style: alnText(12, color: kAlnTextSec),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    icon: const Icon(Icons.copy_rounded, size: 14),
                    label: const Text('Copiar perguntas para IA'),
                    style: FilledButton.styleFrom(
                      backgroundColor: cor,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    onPressed: () => _copyPromiseAiPrompt(context, offer),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: Text(hasSentence ? 'Editar Promessa' : 'Montar Promessa'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: cor,
                      side: BorderSide(color: cor.withValues(alpha: 0.4)),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    onPressed: () => _editar(context, offer),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: cor.withValues(alpha: 0.2)),
                ),
                child: Text(
                  hasSentence
                      ? '"${offer.fullSentence}"'
                      : '"Nós ajudamos clínicas odontológicas particulares a recuperarem de R\$ 10.000 a R\$ 30.000/mês em orçamentos de alto valor e reduzirem o no-show para menos de 10% por meio do OdontoFlow OS™ sem depender de secretárias sobrecarregadas lembrarem de cobrar retorno no WhatsApp."',
                  style: alnText(16.5, weight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // ── OS 4 PILARES DA PROMESSA MAD-LIBS ──
        Text('🎯 Os 4 Pilares da Promessa', style: alnText(15.5, weight: FontWeight.w800)),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 720;
            final cards = [
              _buildPillarCard(
                icon: Icons.gps_fixed_rounded,
                cor: const Color(0xFF00E5FF),
                pilar: 'Nós ajudamos',
                instrucao: 'nicho / ICP',
                valor: offer.offerTarget,
                fallback: 'clínicas odontológicas particulares',
              ),
              _buildPillarCard(
                icon: Icons.trending_up_rounded,
                cor: const Color(0xFF10B981),
                pilar: 'a',
                instrucao: 'resultado',
                valor: offer.offerResult,
                fallback: 'recuperarem de R\$ 10.000 a R\$ 30.000/mês em orçamentos de alto valor e reduzirem o no-show para menos de 10%',
              ),
              _buildPillarCard(
                icon: Icons.precision_manufacturing_rounded,
                cor: const Color(0xFFA78BFA),
                pilar: 'por meio do',
                instrucao: 'mecanismo',
                valor: offer.offerMechanism,
                fallback: 'OdontoFlow OS™',
              ),
              _buildPillarCard(
                icon: Icons.block_flipped,
                cor: const Color(0xFFF59E0B),
                pilar: 'sem depender de',
                instrucao: 'método antigo',
                valor: offer.offerOldMethod,
                fallback: 'secretárias sobrecarregadas lembrarem de cobrar retorno no WhatsApp.',
              ),
            ];

            if (isWide) {
              return Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: cards[0]),
                      const SizedBox(width: 14),
                      Expanded(child: cards[1]),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: cards[2]),
                      const SizedBox(width: 14),
                      Expanded(child: cards[3]),
                    ],
                  ),
                ],
              );
            }

            return Column(
              children: [
                for (final c in cards) ...[
                  c,
                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  // ── SEÇÃO: B · VALUE EQUATION (TAB 1) ──
  Widget _buildValueEquationSection(BuildContext context, BizOffer offer, Color cor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF6366F1).withValues(alpha: 0.16),
                const Color(0xFF4F46E5).withValues(alpha: 0.08),
                kAlnSurface,
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF6366F1).withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.functions_rounded, color: Color(0xFF818CF8), size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'EQUAÇÃO DE VALOR',
                      style: alnText(12, weight: FontWeight.w900, color: const Color(0xFF818CF8)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'A anatomia do valor percebido: resolução definitiva da dor com alto retorno tangível.',
                      style: alnText(12.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.copy_rounded, size: 14),
                label: const Text('Copiar perguntas para IA'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: () => _copyValueEquationAiPrompt(context, offer),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.edit_outlined, size: 14),
                label: const Text('Editar Equação'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF818CF8),
                  side: BorderSide(color: const Color(0xFF818CF8).withValues(alpha: 0.4)),
                ),
                onPressed: () => _editar(context, offer),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 720;
            final cards = [
              _buildValueEquationCard(
                icon: Icons.cancel_outlined,
                cor: const Color(0xFFF87171),
                titulo: 'Problema que eliminamos',
                valor: offer.problemEliminated,
                fallback: 'Gargalos de agendamento, desorganização no WhatsApp e orçamentos esquecidos sem cobrança ativa.',
              ),
              _buildValueEquationCard(
                icon: Icons.auto_awesome_rounded,
                cor: const Color(0xFF34D399),
                titulo: 'Resultado que criamos',
                valor: offer.resultCreated,
                fallback: 'Taxa de conversão acelerada, previsibilidade de caixa e presença no horário sem no-show.',
              ),
              _buildValueEquationCard(
                icon: Icons.attach_money_rounded,
                cor: const Color(0xFF60A5FA),
                titulo: 'Impacto financeiro potencial',
                valor: offer.financialImpact,
                fallback: 'Ganhos estimados entre R\$ 10.000 a R\$ 30.000/mês recuperados em orçamentos de ticket alto.',
              ),
              _buildValueEquationCard(
                icon: Icons.hourglass_top_rounded,
                cor: const Color(0xFFFBBF24),
                titulo: 'Por que isso importa agora?',
                valor: offer.whyNow,
                fallback: 'Cada mês sem processo estruturado drena margem líquida direto para concorrentes mais ágeis.',
              ),
            ];

            if (isWide) {
              return Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: cards[0]),
                      const SizedBox(width: 14),
                      Expanded(child: cards[1]),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: cards[2]),
                      const SizedBox(width: 14),
                      Expanded(child: cards[3]),
                    ],
                  ),
                ],
              );
            }

            return Column(
              children: [
                for (final c in cards) ...[
                  c,
                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildValueEquationCard({
    required IconData icon,
    required Color cor,
    required String titulo,
    required String valor,
    required String fallback,
  }) {
    final preenchido = valor.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: preenchido ? cor.withValues(alpha: 0.35) : kAlnBorder,
          width: preenchido ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: cor, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(titulo, style: alnText(13.5, weight: FontWeight.w800, color: cor)),
              ),
              if (preenchido)
                Icon(Icons.check_circle_rounded, size: 16, color: cor),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Text(
              preenchido ? valor : fallback,
              style: alnText(
                13,
                weight: preenchido ? FontWeight.w700 : FontWeight.w400,
                color: preenchido ? Colors.white : kAlnTextSec.withValues(alpha: 0.7),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── SEÇÃO: C · WHAT THEY GET (TAB 2) ──
  Widget _buildWhatTheyGetSection(BuildContext context, BizOffer offer, Color cor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Subtítulo e Callout
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFFF59E0B).withValues(alpha: 0.14),
                const Color(0xFFD97706).withValues(alpha: 0.06),
                kAlnSurface,
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.35)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.inventory_2_outlined, color: Color(0xFFFBBF24), size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'O QUE ELES GANHAM? — ENTREGÁVEIS PRINCIPAIS',
                      style: alnText(12, weight: FontWeight.w900, color: const Color(0xFFFBBF24)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'O valor percebido vem do resultado e do mecanismo, não da quantidade de tarefas. Evite a lista enorme.',
                      style: alnText(13, weight: FontWeight.w600, color: Colors.white),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.copy_rounded, size: 14),
                label: const Text('Copiar perguntas para IA'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFF59E0B),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: () => _copyWhatTheyGetAiPrompt(context, offer),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.edit_outlined, size: 14),
                label: const Text('Editar Entregáveis'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFFBBF24),
                  side: BorderSide(color: const Color(0xFFFBBF24).withValues(alpha: 0.4)),
                ),
                onPressed: () => _editar(context, offer),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        if (offer.deliverables.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: kAlnSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kAlnBorder),
            ),
            child: Column(
              children: [
                const Icon(Icons.inventory_2_outlined, size: 40, color: kAlnTextSec),
                const SizedBox(height: 12),
                Text('Nenhum entregável cadastrado ainda.', style: alnText(14, weight: FontWeight.w700, color: Colors.white70)),
                const SizedBox(height: 6),
                Text('Adicione de 3 a 5 entregáveis essenciais que sustentam a promessa.', style: alnText(12, color: kAlnTextSec)),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF59E0B), foregroundColor: Colors.black),
                  onPressed: () => _editar(context, offer),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Adicionar Entregáveis'),
                ),
              ],
            ),
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < offer.deliverables.length; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: kAlnSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF34D399).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${i + 1}',
                          style: alnText(11.5, weight: FontWeight.w900, color: const Color(0xFF34D399)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          offer.deliverables[i],
                          style: alnText(13.5, weight: FontWeight.w700, color: Colors.white),
                        ),
                      ),
                      const Icon(Icons.check_circle_rounded, color: Color(0xFF34D399), size: 18),
                    ],
                  ),
                ),
            ],
          ),

        if (offer.guarantee.isNotEmpty || offer.bonuses.isNotEmpty) ...[
          const SizedBox(height: 20),
          _buildValueElementsSection(offer),
        ],
      ],
    );
  }

  // ── SEÇÃO: D · MONETIZATION (TAB 3) ──
  Widget _buildMonetizationSection(BuildContext context, BizOffer offer, Color cor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Card de Observação
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF10B981).withValues(alpha: 0.18),
                const Color(0xFF047857).withValues(alpha: 0.1),
                kAlnSurface,
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.4)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF34D399).withValues(alpha: 0.08),
                blurRadius: 20,
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF34D399).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.monetization_on_rounded, color: Color(0xFF34D399), size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MONETIZAÇÃO & UNIT ECONOMICS',
                      style: alnText(12, weight: FontWeight.w900, color: const Color(0xFF34D399)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '💡 Prefira fee premium no setup + mensalidade depois: captura valor na entrada e libera caixa para reinvestir em aquisição.',
                      style: alnText(13, weight: FontWeight.w700, color: const Color(0xFFA7F3D0)),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.copy_rounded, size: 14),
                label: const Text('Copiar perguntas para IA'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF34D399),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: () => _copyMonetizationAiPrompt(context, offer),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.edit_outlined, size: 14),
                label: const Text('Editar Finanças'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF34D399),
                  side: BorderSide(color: const Color(0xFF34D399).withValues(alpha: 0.4)),
                ),
                onPressed: () => _editar(context, offer),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 720;
            final cards = [
              _buildMetricFinancialCard(
                icon: Icons.rocket_launch_outlined,
                titulo: 'Setup / Release Fee',
                valor: offer.setupFee,
                fallback: 'R\$ 5.000 a R\$ 15.000',
                cor: const Color(0xFF34D399),
              ),
              _buildMetricFinancialCard(
                icon: Icons.precision_manufacturing_outlined,
                titulo: 'Custo de fulfillment',
                valor: offer.fulfillmentCost,
                fallback: 'R\$ 350 - R\$ 800/mês (APIs + Cloud)',
                cor: const Color(0xFF60A5FA),
              ),
              _buildMetricFinancialCard(
                icon: Icons.track_changes_rounded,
                titulo: 'CAC-alvo',
                valor: offer.targetCac,
                fallback: 'R\$ 1.200 por cliente fechado',
                cor: const Color(0xFFFBBF24),
              ),
              _buildMetricFinancialCard(
                icon: Icons.repeat_rounded,
                titulo: 'Management / Retainer (por mês)',
                valor: offer.managementRetainer,
                fallback: 'R\$ 2.500/mês',
                cor: const Color(0xFFA78BFA),
              ),
              _buildMetricFinancialCard(
                icon: Icons.pie_chart_outline_rounded,
                titulo: 'Margem bruta estimada (%)',
                valor: offer.grossMargin,
                fallback: '75% a 85%',
                cor: const Color(0xFF34D399),
              ),
            ];

            if (isWide) {
              return Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: cards[0]),
                      const SizedBox(width: 14),
                      Expanded(child: cards[1]),
                      const SizedBox(width: 14),
                      Expanded(child: cards[2]),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(child: cards[3]),
                      const SizedBox(width: 14),
                      Expanded(child: cards[4]),
                    ],
                  ),
                ],
              );
            }

            return Column(
              children: [
                for (final c in cards) ...[
                  c,
                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildMetricFinancialCard({
    required IconData icon,
    required String titulo,
    required String valor,
    required String fallback,
    required Color cor,
  }) {
    final preenchido = valor.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: preenchido ? cor.withValues(alpha: 0.35) : kAlnBorder,
          width: preenchido ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: cor, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(titulo, style: alnText(12, weight: FontWeight.w700, color: kAlnTextSec)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            preenchido ? valor : fallback,
            style: alnText(15, weight: FontWeight.w900, color: preenchido ? Colors.white : Colors.white60),
          ),
        ],
      ),
    );
  }

  // ── SEÇÃO: E · ROI LOGIC (TAB 4) ──
  Widget _buildRoiLogicSection(BuildContext context, BizOffer offer, Color cor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF8B5CF6).withValues(alpha: 0.16),
                const Color(0xFF6D28D9).withValues(alpha: 0.08),
                kAlnSurface,
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.trending_up_rounded, color: Color(0xFFA78BFA), size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'LÓGICA DE ROI · MATEMÁTICA DA DECISÃO',
                      style: alnText(12, weight: FontWeight.w900, color: const Color(0xFFA78BFA)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'A lógica que transforma a contratação em uma decisão matemática sem risco.',
                      style: alnText(12.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.copy_rounded, size: 14),
                label: const Text('Copiar perguntas para IA'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF8B5CF6),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: () => _copyRoiLogicAiPrompt(context, offer),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.edit_outlined, size: 14),
                label: const Text('Editar ROI'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFA78BFA),
                  side: BorderSide(color: const Color(0xFFA78BFA).withValues(alpha: 0.4)),
                ),
                onPressed: () => _editar(context, offer),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 720;
            final cards = [
              _buildValueEquationCard(
                icon: Icons.check_circle_outline_rounded,
                cor: const Color(0xFFA78BFA),
                titulo: 'Quantos clientes/resultados o cliente precisa gerar para recuperar o investimento?',
                valor: offer.resultsToBreakeven,
                fallback: 'Apenas 1 a 2 novos procedimentos ou orçamentos fechados já pagam o setup integralmente.',
              ),
              _buildValueEquationCard(
                icon: Icons.person_search_rounded,
                cor: const Color(0xFF38BDF8),
                titulo: 'Quanto vale um novo cliente para ele?',
                valor: offer.newClientValue,
                fallback: 'LTV médio estimado de R\$ 4.500 a R\$ 8.000 ao longo do tratamento completo.',
              ),
              _buildValueEquationCard(
                icon: Icons.shield_outlined,
                cor: const Color(0xFFF87171),
                titulo: 'Quanto vale o problema que estamos resolvendo?',
                valor: offer.problemValue,
                fallback: 'A clínica drena de R\$ 15.000 a R\$ 40.000/mês em orçamentos perdidos por falta de follow-up.',
              ),
              _buildValueEquationCard(
                icon: Icons.auto_graph_rounded,
                cor: const Color(0xFF34D399),
                titulo: 'Por que o investimento é economicamente óbvio?',
                valor: offer.whyObvious,
                fallback: 'O investimento custa uma fração minúscula do desperdício mensal evitado; o ROI é praticamente imediato.',
              ),
            ];

            if (isWide) {
              return Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: cards[0]),
                      const SizedBox(width: 14),
                      Expanded(child: cards[1]),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: cards[2]),
                      const SizedBox(width: 14),
                      Expanded(child: cards[3]),
                    ],
                  ),
                ],
              );
            }

            return Column(
              children: [
                for (final c in cards) ...[
                  c,
                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildPillarCard({
    required IconData icon,
    required Color cor,
    required String pilar,
    required String instrucao,
    required String valor,
    required String fallback,
  }) {
    final preenchido = valor.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: preenchido ? cor.withValues(alpha: 0.35) : kAlnBorder,
          width: preenchido ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: cor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: cor, size: 16),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(pilar, style: alnText(13.5, weight: FontWeight.w800, color: cor)),
                    Text(instrucao, style: alnText(11, color: kAlnTextSec)),
                  ],
                ),
              ),
              if (preenchido)
                Icon(Icons.check_circle_rounded, size: 16, color: cor),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Text(
              preenchido ? valor : fallback,
              style: alnText(
                12.5,
                weight: preenchido ? FontWeight.w700 : FontWeight.w400,
                color: preenchido ? Colors.white : kAlnTextSec.withValues(alpha: 0.7),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── HERO CARD ──
  Widget _buildHeroCard(BuildContext context, BizOffer offer, Color cor) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: cor.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [cor.withValues(alpha: 0.25), cor.withValues(alpha: 0.08)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cor.withValues(alpha: 0.4)),
                ),
                child: Icon(Icons.diamond_rounded, color: cor, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          offer.name,
                          style: alnText(22, weight: FontWeight.w900),
                        ),
                        _badge(
                          texto: offer.category.isEmpty ? 'Oferta' : offer.category,
                          cor: cor,
                        ),
                        _badge(
                          texto: offer.status.toUpperCase(),
                          cor: offer.status == 'ativa' ? const Color(0xFF22C55E) : kAlnTextSec,
                        ),
                        if (offer.pricingModel.isNotEmpty)
                          _badge(
                            texto: _formatPricingModel(offer.pricingModel),
                            cor: const Color(0xFFA78BFA),
                          ),
                      ],
                    ),
                    if (offer.description.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        offer.description,
                        style: alnText(13.5, color: kAlnTextSec),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (offer.headline.isNotEmpty) ...[
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: cor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: cor.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  Icon(Icons.campaign_rounded, color: cor, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      offer.headline,
                      style: alnText(14.5, weight: FontWeight.w700, color: const Color(0xFFA7F3D0)),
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

  // ── MERCADO CONECTADO (DESTAQUE) ──
  Widget _buildMarketConnectionSection(
    BuildContext context,
    BizOffer offer,
    Map<String, dynamic>? market,
  ) {
    final hasMarket = market != null || (offer.marketName.isNotEmpty);
    final marketName = market?['name']?.toString() ?? offer.marketName;
    final details = market != null ? companyRow(market['details']) : null;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasMarket ? kBizCyan.withValues(alpha: 0.4) : kAlnBorder,
          width: hasMarket ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: (hasMarket ? kBizCyan : kAlnTextSec).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.public_rounded,
                  color: hasMarket ? kBizCyan : kAlnTextSec,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mercado Conectado',
                      style: alnText(15.5, weight: FontWeight.w800),
                    ),
                    Text(
                      hasMarket
                          ? 'Esta oferta está estrategicamente ancorada a este mercado e público.'
                          : 'Nenhum mercado conectado a esta oferta ainda.',
                      style: alnText(12, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                icon: Icon(hasMarket ? Icons.sync_rounded : Icons.add_link_rounded, size: 16),
                label: Text(hasMarket ? 'Trocar Mercado' : 'Conectar Mercado'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: hasMarket ? kBizCyan : Colors.white,
                  side: BorderSide(color: (hasMarket ? kBizCyan : Colors.white24)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: () => _editar(context, offer),
              ),
            ],
          ),
          if (hasMarket) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    kBizCyan.withValues(alpha: 0.12),
                    kBizCyan.withValues(alpha: 0.03),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kBizCyan.withValues(alpha: 0.25)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        marketName,
                        style: alnText(16, weight: FontWeight.w800, color: Colors.white),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        icon: const Icon(Icons.open_in_new_rounded, size: 15),
                        label: const Text('Ver Mercado'),
                        style: TextButton.styleFrom(foregroundColor: kBizCyan),
                        onPressed: () => context.go('/alinhamento/business?aba=8'),
                      ),
                    ],
                  ),
                  if (details != null) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        if ('${details['niches'] ?? ''}'.isNotEmpty)
                          _marketDetailChip(
                            icon: Icons.layers_outlined,
                            label: 'Nichos: ${details['niches']}',
                          ),
                        if ('${details['audience'] ?? ''}'.isNotEmpty)
                          _marketDetailChip(
                            icon: Icons.people_outline_rounded,
                            label: 'Decisor: ${details['audience']}',
                          ),
                        if ('${details['urgencia'] ?? ''}'.isNotEmpty)
                          _marketDetailChip(
                            icon: Icons.bolt_rounded,
                            label: 'Urgência: ${details['urgencia']}',
                          ),
                        if ('${details['poder_compra'] ?? ''}'.isNotEmpty)
                          _marketDetailChip(
                            icon: Icons.account_balance_wallet_outlined,
                            label: 'Poder de compra: ${details['poder_compra']}',
                          ),
                      ],
                    ),
                    if ('${details['pains'] ?? ''}'.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Dores e necessidades: ${details['pains']}',
                        style: alnText(12, color: Colors.white70),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: kAlnBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, color: kAlnTextSec, size: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Conectar um mercado permite alinhar seus planos e entregáveis com as dores reais do cliente.',
                      style: alnText(12, color: kAlnTextSec),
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

  Widget _marketDetailChip({required IconData icon, required String label}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: kBizCyan.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: kBizCyan),
          const SizedBox(width: 5),
          Text(label, style: alnText(11.5, color: Colors.white)),
        ],
      ),
    );
  }

  // ── PROMESSA & POSICIONAMENTO ──
  Widget _buildPromiseSection(BizOffer offer) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('🎯 Promessa & Posicionamento', style: alnText(15.5, weight: FontWeight.w800)),
          const SizedBox(height: 12),
          if (offer.expandedPromise.isNotEmpty) ...[
            Text('Promessa Expandida (Resultado Final):', style: alnText(12, color: kAlnTextSec, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(offer.expandedPromise, style: alnText(14)),
            const SizedBox(height: 12),
          ],
          if (offer.positioning.isNotEmpty) ...[
            Text('Posicionamento Único de Mercado:', style: alnText(12, color: kAlnTextSec, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(offer.positioning, style: alnText(13.5, color: Colors.white70)),
          ],
          if (offer.personality.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Personalidade / Tom da Oferta:', style: alnText(12, color: kAlnTextSec, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(offer.personality, style: alnText(13.5, color: Colors.white70)),
          ],
        ],
      ),
    );
  }

  // ── PLANOS DA OFERTA (DIY / DWY / DFY) ──
  Widget _buildPlansSection(BuildContext context, BizOffer offer, Color cor) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('📦 Planos da Oferta', style: alnText(15.5, weight: FontWeight.w800)),
              const Spacer(),
              FilledButton.icon(
                icon: const Icon(Icons.copy_rounded, size: 14),
                label: const Text('Copiar perguntas para IA'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF8B5CF6),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: () => _copyPlansAiPrompt(context, offer),
              ),
              const SizedBox(width: 8),
              if (offer.plans.isNotEmpty)
                Text(
                  '${offer.plans.length} ${offer.plans.length == 1 ? 'modelo' : 'modelos'} configurados',
                  style: alnText(12, color: kAlnTextSec),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (offer.plans.isEmpty) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.sell_outlined, color: kAlnTextSec, size: 24),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Preço base direto: ${brl(offer.price)}', style: alnText(14, weight: FontWeight.w800)),
                        Text('Nenhum plano multi-nível (DIY / DWY / DFY) cadastrado.', style: alnText(12, color: kAlnTextSec)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 700;
                final planCards = offer.plans.map((p) => _buildPlanCard(p, cor)).toList();

                if (isWide && offer.plans.length <= 3) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final card in planCards)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: card,
                          ),
                        ),
                    ],
                  );
                }

                return Column(
                  children: [
                    for (final card in planCards)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: card,
                      ),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlanCard(Map<String, dynamic> plan, Color cor) {
    final model = '${plan['model'] ?? 'DIY'}'.toUpperCase();
    final name = '${plan['name'] ?? ''}';
    final headline = '${plan['headline'] ?? ''}';
    final setup = (plan['setup_price'] as num?)?.toDouble() ?? 0;
    final monthly = (plan['monthly_price'] as num?)?.toDouble() ?? 0;
    final rawBullets = plan['bullets'];
    final bullets = rawBullets is List ? rawBullets.map((e) => e.toString()).toList() : <String>[];

    Color modelColor;
    switch (model) {
      case 'DFY':
        modelColor = const Color(0xFFF59E0B);
        break;
      case 'DWY':
        modelColor = const Color(0xFF38BDF8);
        break;
      default:
        modelColor = const Color(0xFF10B981);
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: modelColor.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _badge(texto: model, cor: modelColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  name,
                  style: alnText(15, weight: FontWeight.w800),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (headline.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(headline, style: alnText(12, color: kAlnTextSec)),
          ],
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (setup > 0)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Setup', style: alnText(10, color: kAlnTextSec)),
                      Text(brl(setup), style: alnText(13, weight: FontWeight.w700, color: Colors.white)),
                    ],
                  ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Recorrência', style: alnText(10, color: kAlnTextSec)),
                    Text(
                      monthly > 0 ? '${brl(monthly)}/mês' : (setup > 0 ? 'Sem mensalidade' : brl(0)),
                      style: alnText(13, weight: FontWeight.w700, color: modelColor),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (bullets.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(color: kAlnBorder, height: 1),
            const SizedBox(height: 8),
            for (final bullet in bullets)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.check_circle_rounded, size: 14, color: modelColor),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(bullet, style: alnText(12, color: Colors.white70)),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  // ── ENTREGÁVEIS & GARANTIA & BÔNUS ──
  Widget _buildValueElementsSection(BizOffer offer) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('✨ Elementos de Valor & Fechamento', style: alnText(15.5, weight: FontWeight.w800)),
          const SizedBox(height: 14),

          // Entregáveis
          if (offer.deliverables.isNotEmpty) ...[
            Row(
              children: [
                const Icon(Icons.inventory_2_outlined, color: Color(0xFF6EE7B7), size: 18),
                const SizedBox(width: 8),
                Text('Entregáveis:', style: alnText(13, weight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final d in offer.deliverables)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
                    ),
                    child: Text(d, style: alnText(12, color: Colors.white)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
          ],

          // Garantia
          if (offer.guarantee.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF38BDF8).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified_user_rounded, color: Color(0xFF38BDF8), size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Garantia Blindada:', style: alnText(11.5, color: kAlnTextSec, weight: FontWeight.w700)),
                        Text(offer.guarantee, style: alnText(13, weight: FontWeight.w600, color: Colors.white)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Bônus
          if (offer.bonuses.isNotEmpty) ...[
            Row(
              children: [
                const Icon(Icons.card_giftcard_rounded, color: Color(0xFFFBBF24), size: 18),
                const SizedBox(width: 8),
                Text('Bônus Inclusos:', style: alnText(13, weight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 6),
            for (final b in offer.bonuses)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    const Icon(Icons.star_rounded, size: 15, color: Color(0xFFFBBF24)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(b, style: alnText(12.5, color: Colors.white70))),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  // ── METADADOS E ESTRATÉGIA ──
  Widget _buildMetaSection(BizOffer offer) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (offer.strategyName.isNotEmpty) ...[
            Row(
              children: [
                const Icon(Icons.auto_awesome_motion_rounded, size: 16, color: Color(0xFFA78BFA)),
                const SizedBox(width: 8),
                Text('Estratégia Vinculada: ', style: alnText(12, color: kAlnTextSec)),
                Text(offer.strategyName, style: alnText(13, weight: FontWeight.w700, color: const Color(0xFFA78BFA))),
              ],
            ),
            if (offer.notes.isNotEmpty) const SizedBox(height: 10),
          ],
          if (offer.notes.isNotEmpty) ...[
            Text('Notas Estratégicas:', style: alnText(12, color: kAlnTextSec, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(offer.notes, style: alnText(12.5, color: Colors.white60)),
          ],
        ],
      ),
    );
  }

  String _formatMoeda(double valor) {
    final inteiro = valor.round();
    final s = inteiro.toString();
    final reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    final formatado = s.replaceAllMapped(reg, (Match m) => '${m[1]}.');
    return 'R\$ $formatado';
  }

  // ── CARD: SUA OFERTA COMEÇA A TOMAR FORMA (IMAGEM 1) ──
  Widget _buildOfferDirectionHeaderCard(BizOffer offer, Color cor) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0E17),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF261D3B), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Overline
          Text(
            'TORNE O VALOR FÁCIL DE ENTENDER.',
            style: alnText(10.5, weight: FontWeight.w800, color: const Color(0xFF907AA9)),
          ),
          const SizedBox(height: 6),
          // Título
          Text(
            'Sua oferta começa a tomar forma',
            style: alnText(20, weight: FontWeight.w800, color: Colors.white),
          ),
          const SizedBox(height: 20),

          // Sub-label
          Text(
            'UMA PROPOSTA COM DIREÇÃO',
            style: alnText(10, weight: FontWeight.w800, color: const Color(0xFF75618A)),
          ),
          const SizedBox(height: 12),

          // 3 Cards da Direção
          LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 720;
              final card1 = _buildDirectionItem(
                iconWidget: const Icon(Icons.adjust_rounded, size: 18, color: Color(0xFFC4B5FD)),
                label: 'PARA QUEM',
                content: offer.offerTarget.isNotEmpty ? offer.offerTarget : 'clínicas odontológicas particulares',
              );
              final card2 = _buildDirectionItem(
                iconWidget: const Icon(Icons.north_east_rounded, size: 18, color: Color(0xFFC4B5FD)),
                label: 'QUAL RESULTADO',
                content: offer.offerResult.isNotEmpty
                    ? offer.offerResult
                    : 'recuperarem de R\$ 10.000 a R\$ 30.000/mês em orçamentos de alto valor e | reduzirem o no-show para menos de 10%',
              );
              final card3 = _buildDirectionItem(
                iconWidget: const Icon(Icons.auto_awesome, size: 18, color: Color(0xFFC4B5FD)),
                label: 'POR QUAL MECANISMO',
                content: offer.offerMechanism.isNotEmpty ? offer.offerMechanism : 'OdontoFlow OS™',
              );

              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: card1),
                    const SizedBox(width: 14),
                    Expanded(child: card2),
                    const SizedBox(width: 14),
                    Expanded(child: card3),
                  ],
                );
              }

              return Column(
                children: [
                  card1,
                  const SizedBox(height: 12),
                  card2,
                  const SizedBox(height: 12),
                  card3,
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          const Divider(color: Color(0xFF1E182D), height: 1),
          const SizedBox(height: 14),
          Text(
            'Público, resultado e mecanismo precisam caber na mesma conversa.',
            style: alnText(12, color: const Color(0xFF86759B)),
          ),
        ],
      ),
    );
  }

  Widget _buildDirectionItem({
    required Widget iconWidget,
    required String label,
    required String content,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF14121F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2B2144)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: iconWidget,
              ),
              const Icon(Icons.north_east_rounded, size: 15, color: Color(0xFF86759B)),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            label,
            style: alnText(10.5, weight: FontWeight.w800, color: const Color(0xFF7E6B93)),
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: alnText(13.5, weight: FontWeight.w700, color: Colors.white),
          ),
        ],
      ),
    );
  }

  // ── SEÇÃO: F · METAS (TAB 5) ──
  Widget _buildMetasSection(BuildContext context, BizOffer offer, Color cor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── CARD: A COMPOSIÇÃO DA SUA RECEITA (IMAGEM 2) ──
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFF0F0E17),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF261D3B), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'UMA META PRECISA DE UMA CONTA.',
                style: alnText(10.5, weight: FontWeight.w800, color: const Color(0xFF907AA9)),
              ),
              const SizedBox(height: 6),
              Text(
                'A composição da sua receita',
                style: alnText(20, weight: FontWeight.w800, color: Colors.white),
              ),
              const SizedBox(height: 24),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('RECEITA NO CENÁRIO', style: alnText(10, weight: FontWeight.w800, color: const Color(0xFF75618A))),
                      const SizedBox(height: 6),
                      Text(_formatMoeda(offer.totalReceitaCenario), style: alnText(32, weight: FontWeight.w900, color: Colors.white)),
                      const SizedBox(height: 2),
                      Text('por mês · antes dos custos', style: alnText(11.5, color: const Color(0xFF86759B))),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('META DO PLAYBOOK', style: alnText(10, weight: FontWeight.w800, color: const Color(0xFF75618A))),
                      const SizedBox(height: 6),
                      Text('R\$ 100 mil / mês', style: alnText(18, weight: FontWeight.w800, color: Colors.white)),
                      const SizedBox(height: 2),
                      Text('${offer.pctMeta100k.toStringAsFixed(0)}% da meta no cenário', style: alnText(11.5, color: const Color(0xFF86759B))),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),

              _buildBipartiteProgressBar(offer),
              const SizedBox(height: 12),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF9061F9))),
                      const SizedBox(width: 6),
                      Text('● Implantação ${_formatMoeda(offer.totalSetup)}', style: alnText(11.5, weight: FontWeight.w700, color: const Color(0xFFC4B5FD))),
                    ],
                  ),
                  Row(
                    children: [
                      Container(width: 8, height: 8, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFD8B4FE))),
                      const SizedBox(width: 6),
                      Text('● Recorrência ${_formatMoeda(offer.totalMrr)}', style: alnText(11.5, weight: FontWeight.w700, color: const Color(0xFFE9D5FF))),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Divider(color: Color(0xFF1E182D), height: 1),
              const SizedBox(height: 14),
              Text(
                'O cenário acompanha os valores de setup, mensalidade e clientes.',
                style: alnText(11.5, color: const Color(0xFF86759B)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // ── CARD DE OBSERVAÇÃO ──
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                const Color(0xFF6D28D9).withValues(alpha: 0.08),
                kAlnSurface,
              ],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              const Icon(Icons.lightbulb_outline_rounded, color: Color(0xFFA78BFA), size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Desenhe a matemática do seu negócio AI-First. O R\$100K deixa de ser aspiração e vira conta.',
                  style: alnText(13, weight: FontWeight.w700, color: const Color(0xFFDDD6FE)),
                ),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.copy_rounded, size: 14),
                label: const Text('Copiar perguntas para IA'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF8B5CF6),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: () => _copyMetasAiPrompt(context, offer),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.edit_outlined, size: 14),
                label: const Text('Editar Metas'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFA78BFA),
                  side: BorderSide(color: const Color(0xFFA78BFA).withValues(alpha: 0.4)),
                ),
                onPressed: () => _editar(context, offer),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // ── OS 4 PARÂMETROS DA CONTA ──
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 720;
            final cards = [
              _buildMetricFinancialCard(
                icon: Icons.rocket_launch_outlined,
                titulo: 'Setup médio por cliente',
                valor: _formatMoeda(offer.parsedSetupMedio),
                fallback: 'R\$ 3.000',
                cor: const Color(0xFF9061F9),
              ),
              _buildMetricFinancialCard(
                icon: Icons.repeat_rounded,
                titulo: 'MRR médio por cliente',
                valor: _formatMoeda(offer.parsedMrrMedio),
                fallback: 'R\$ 1.200',
                cor: const Color(0xFFD8B4FE),
              ),
              _buildMetricFinancialCard(
                icon: Icons.person_add_alt_1_outlined,
                titulo: 'Novos clientes / mês',
                valor: '${offer.parsedNovosClientes}',
                fallback: '2',
                cor: const Color(0xFF38BDF8),
              ),
              _buildMetricFinancialCard(
                icon: Icons.groups_outlined,
                titulo: 'Clientes recorrentes',
                valor: '${offer.parsedClientesRecorrentes}',
                fallback: '15',
                cor: const Color(0xFF34D399),
              ),
            ];

            if (isWide) {
              return Row(
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[1]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[2]),
                  const SizedBox(width: 12),
                  Expanded(child: cards[3]),
                ],
              );
            }
            return Column(
              children: [
                for (final c in cards) ...[c, const SizedBox(height: 10)],
              ],
            );
          },
        ),
        const SizedBox(height: 20),

        // ── BLOCO DE CÁLCULO DETALHADO ──
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: kAlnSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.calculate_rounded, color: Color(0xFFA78BFA), size: 22),
                  const SizedBox(width: 10),
                  Text('Demonstrativo Matemático do Cenário', style: alnText(14.5, weight: FontWeight.w800, color: Colors.white)),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${offer.parsedNovosClientes} novos clientes × ${_formatMoeda(offer.parsedSetupMedio)} de setup = ${_formatMoeda(offer.totalSetup)}',
                      style: alnText(14, weight: FontWeight.w600, color: const Color(0xFFC4B5FD)),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${offer.parsedClientesRecorrentes} recorrentes × ${_formatMoeda(offer.parsedMrrMedio)}/mês = ${_formatMoeda(offer.totalMrr)}',
                      style: alnText(14, weight: FontWeight.w600, color: const Color(0xFFE9D5FF)),
                    ),
                    const Divider(color: Colors.white12, height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Total Mensal Projetado:', style: alnText(14, weight: FontWeight.w700, color: kAlnTextSec)),
                        Text(
                          '${_formatMoeda(offer.totalReceitaCenario)} / mês',
                          style: alnText(22, weight: FontWeight.w900, color: const Color(0xFF34D399)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBipartiteProgressBar(BizOffer offer) {
    const meta100k = 100000.0;
    final totalSetup = offer.totalSetup;
    final totalMrr = offer.totalMrr;

    final setupRatio = (totalSetup / meta100k).clamp(0.0, 1.0);
    final mrrRatio = (totalMrr / meta100k).clamp(0.0, 1.0 - setupRatio);
    final remainRatio = (1.0 - setupRatio - mrrRatio).clamp(0.0, 1.0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 16,
        color: const Color(0xFF211D32),
        child: Row(
          children: [
            if (setupRatio > 0)
              Flexible(
                flex: (setupRatio * 1000).round(),
                child: Container(color: const Color(0xFF9061F9)),
              ),
            if (mrrRatio > 0)
              Flexible(
                flex: (mrrRatio * 1000).round(),
                child: Container(color: const Color(0xFFD8B4FE)),
              ),
            if (remainRatio > 0)
              Flexible(
                flex: (remainRatio * 1000).round(),
                child: const SizedBox(),
              ),
          ],
        ),
      ),
    );
  }

  // ── SEÇÃO: G · AI-FIRST (TAB 6) ──
  Widget _buildAiFirstSection(BuildContext context, BizOffer offer, Color cor) {
    final validatedCount = offer.aiFirstChecklist.values.where((v) => v).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── HEADER AI-FIRST ──
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF06B6D4).withValues(alpha: 0.15),
                const Color(0xFF0891B2).withValues(alpha: 0.08),
                kAlnSurface,
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF06B6D4).withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF06B6D4).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.psychology_outlined, color: Color(0xFF22D3EE), size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ARQUITETURA DE OFERTA AI-FIRST',
                      style: alnText(12, weight: FontWeight.w900, color: const Color(0xFF22D3EE)),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Estruture sua oferta enxuta, escalável e de margem superior com tecnologia própria.',
                      style: alnText(12.5, color: kAlnTextSec),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.copy_rounded, size: 14),
                label: const Text('Copiar perguntas para IA'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF0891B2),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: () => _copyAiFirstAiPrompt(context, offer),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.edit_outlined, size: 14),
                label: const Text('Editar Campos'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF22D3EE),
                  side: BorderSide(color: const Color(0xFF22D3EE).withValues(alpha: 0.4)),
                ),
                onPressed: () => _editar(context, offer),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // ── OS 9 CAMPOS DA OFERTA AI-FIRST ──
        Text('🏛️ Os 9 Pilares da Oferta AI-First', style: alnText(15.5, weight: FontWeight.w800)),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 720;
            final items = [
              _buildAiFirstCard('Meu nicho', offer.aiFirstNicho, Icons.business_center_outlined, const Color(0xFF00E5FF)),
              _buildAiFirstCard('Meu ICP', offer.aiFirstIcp, Icons.gps_fixed_rounded, const Color(0xFF38BDF8)),
              _buildAiFirstCard('Meu problema Nº 1', offer.aiFirstProblema1, Icons.warning_amber_rounded, const Color(0xFFF87171)),
              _buildAiFirstCard('Minha infraestrutura', offer.aiFirstInfra, Icons.account_tree_outlined, const Color(0xFFA78BFA)),
              _buildAiFirstCard('Meu mecanismo', offer.aiFirstMecanismo, Icons.precision_manufacturing_rounded, const Color(0xFF818CF8)),
              _buildAiFirstCard('Minha promessa', offer.aiFirstPromessa, Icons.auto_awesome, const Color(0xFF34D399)),
              _buildAiFirstCard('Meu setup', offer.aiFirstSetup, Icons.rocket_launch_outlined, const Color(0xFFFBBF24)),
              _buildAiFirstCard('Meu MRR', offer.aiFirstMrr, Icons.repeat_rounded, const Color(0xFFC084FC)),
              _buildAiFirstCard('Meta de clientes', offer.aiFirstMetaClientes, Icons.flag_outlined, const Color(0xFF10B981)),
            ];

            if (isWide) {
              return Column(
                children: [
                  Row(children: [Expanded(child: items[0]), const SizedBox(width: 12), Expanded(child: items[1]), const SizedBox(width: 12), Expanded(child: items[2])]),
                  const SizedBox(height: 12),
                  Row(children: [Expanded(child: items[3]), const SizedBox(width: 12), Expanded(child: items[4]), const SizedBox(width: 12), Expanded(child: items[5])]),
                  const SizedBox(height: 12),
                  Row(children: [Expanded(child: items[6]), const SizedBox(width: 12), Expanded(child: items[7]), const SizedBox(width: 12), Expanded(child: items[8])]),
                ],
              );
            }
            return Column(
              children: [
                for (final item in items) ...[item, const SizedBox(height: 10)],
              ],
            );
          },
        ),
        const SizedBox(height: 24),

        // ── CARD: THE AI-FIRST OFFER TEST ──
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFF0F0E17),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF261D3B), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF34D399), size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('The AI-First Offer Test', style: alnText(18, weight: FontWeight.w800, color: Colors.white)),
                        const SizedBox(height: 4),
                        Text('Valide sua oferta antes de construir. Marque cada item honestamente.', style: alnText(12.5, color: const Color(0xFF86759B))),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: validatedCount >= 15 ? const Color(0xFF10B981).withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: validatedCount >= 15 ? const Color(0xFF34D399) : Colors.white12),
                    ),
                    child: Text(
                      '$validatedCount / 19 validados',
                      style: alnText(11.5, weight: FontWeight.w800, color: validatedCount >= 15 ? const Color(0xFF34D399) : Colors.white70),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Divider(color: Color(0xFF1E182D), height: 1),
              const SizedBox(height: 12),

              for (var i = 0; i < kAiFirstChecklistQuestions.length; i++) ...[
                Builder(
                  builder: (context) {
                    final q = kAiFirstChecklistQuestions[i];
                    final checked = offer.aiFirstChecklist[q] == true;
                    return InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _toggleAiFirstChecklist(offer, q, !checked),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 4),
                        child: Row(
                          children: [
                            Checkbox(
                              value: checked,
                              activeColor: const Color(0xFF34D399),
                              checkColor: Colors.black,
                              onChanged: (val) => _toggleAiFirstChecklist(offer, q, val),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                q,
                                style: alnText(
                                  13,
                                  weight: checked ? FontWeight.w700 : FontWeight.w500,
                                  color: checked ? Colors.white : Colors.white70,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAiFirstCard(String label, String value, IconData icon, Color cor) {
    final preenchido = value.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kAlnSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: preenchido ? cor.withValues(alpha: 0.3) : kAlnBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: cor, size: 15),
              const SizedBox(width: 8),
              Expanded(
                child: Text(label, style: alnText(11.5, weight: FontWeight.w700, color: kAlnTextSec)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            preenchido ? value : 'Não informado',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: alnText(13, weight: preenchido ? FontWeight.w700 : FontWeight.w400, color: preenchido ? Colors.white : Colors.white38),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleAiFirstChecklist(BizOffer offer, String question, bool? val) async {
    final current = Map<String, bool>.from(offer.aiFirstChecklist);
    current[question] = val == true;

    final updatedOneSentence = Map<String, dynamic>.from(offer.oneSentenceOffer);
    final currentAiFirst = Map<String, dynamic>.from(offer.aiFirstData);
    currentAiFirst['checklist'] = current;
    updatedOneSentence['ai_first'] = currentAiFirst;

    try {
      await ref.read(businessRepositoryProvider).salvar('offer', {
        'id': offer.id,
        'name': offer.name,
        'category': offer.category,
        'price': offer.price,
        'pricing_model': offer.pricingModel,
        'status': offer.status,
        'one_sentence_offer': updatedOneSentence,
      });
      ref.invalidate(businessProvider);
    } catch (e) {
      if (mounted) avisoBiz(context, e);
    }
  }

  Widget _badge({required String texto, required Color cor}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: cor.withValues(alpha: 0.3)),
      ),
      child: Text(
        texto,
        style: alnText(11, weight: FontWeight.w700, color: cor),
      ),
    );
  }

  String _formatPricingModel(String model) {
    switch (model) {
      case 'recorrente_mensal':
        return 'Recorrente';
      case 'setup_mais_mensal':
        return 'Setup + Mensal';
      case 'unico':
        return 'Pagamento Único';
      case 'por_performance':
        return 'Performance';
      default:
        return model;
    }
  }
}
