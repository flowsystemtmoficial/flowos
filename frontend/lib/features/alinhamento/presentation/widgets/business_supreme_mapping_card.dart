import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/business.dart';
import '../../data/business_market.dart';
import '../../data/company_map.dart';
import '../alinhamento_theme.dart';

/// Central de Mapeamento Supremo com IA no Dashboard de Business.
/// Permite escolher Mercado, Nicho e Lugar, copiar o Prompt Supremo e importar o JSON
/// criando/preenchendo/conectando Nicho, Infraestrutura, Oferta, Persona e Marca de uma vez.
class BusinessSupremeMappingCard extends ConsumerStatefulWidget {
  const BusinessSupremeMappingCard({super.key});

  @override
  ConsumerState<BusinessSupremeMappingCard> createState() => _BusinessSupremeMappingCardState();
}

class _BusinessSupremeMappingCardState extends ConsumerState<BusinessSupremeMappingCard> {
  String? _selectedMarketId;
  String _selectedNicheId = '__novo__';
  final _lugarCtrl = TextEditingController();
  final _novoNichoCtrl = TextEditingController();
  bool _importing = false;

  @override
  void dispose() {
    _lugarCtrl.dispose();
    _novoNichoCtrl.dispose();
    super.dispose();
  }

  void _syncSelection(List<CompanyRow> markets) {
    if (markets.isEmpty) return;
    final currentMarket = markets.where((m) => '${m['id']}' == _selectedMarketId).firstOrNull ?? markets.first;
    _selectedMarketId = '${currentMarket['id']}';
    final structured = MarketStructuredData.fromDetails(companyRow(currentMarket['details']));
    if (_selectedNicheId != '__novo__' && !structured.niches.any((n) => n.id == _selectedNicheId)) {
      _selectedNicheId = structured.niches.isNotEmpty ? structured.niches.first.id : '__novo__';
    }
    if (_lugarCtrl.text.trim().isEmpty && _selectedNicheId != '__novo__') {
      final n = structured.niches.where((x) => x.id == _selectedNicheId).firstOrNull;
      if (n != null && n.marketData.cidadeFoco.isNotEmpty) {
        _lugarCtrl.text = n.marketData.cidadeFoco;
      }
    }
  }

  void _copySupremePrompt(CompanyRow market, MarketNiche? niche) {
    final marketName = '${market['name'] ?? 'Mercado'}'.trim();
    final nichoName = niche != null
        ? niche.name
        : (_novoNichoCtrl.text.trim().isNotEmpty ? _novoNichoCtrl.text.trim() : 'Novo Nicho');
    final lugar = _lugarCtrl.text.trim().isNotEmpty ? _lugarCtrl.text.trim() : 'Brasil / Região';
    final desc = niche?.description ?? '';

    final buf = StringBuffer()
      ..writeln('# 🚀 PROMPT SUPREMO DE MAPEAMENTO COMPLETO (PLAYBOOK + INFRA + OFERTA + PERSONA + MARCA)')
      ..writeln('Atue como um estrategista sênior de mercado, ofertas (\$100M Offers), operações AI-First e branding.')
      ..writeln('Sua missão é pesquisar e mapear COMPLETAMENTE o nicho abaixo para preencher de uma só vez:')
      ..writeln('1) Playbook do Nicho, 2) Infraestrutura de IA, 3) Oferta Comercial, 4) Persona e 5) Diretrizes de Marca.')
      ..writeln()
      ..writeln('## 📌 CONTEXTO DO MAPEAMENTO')
      ..writeln('- **Mercado:** $marketName')
      ..writeln('- **Nicho:** $nichoName')
      ..writeln('- **Cidade / Região (Lugar):** $lugar');
    if (desc.isNotEmpty) buf.writeln('- **Descrição atual:** $desc');
    buf
      ..writeln()
      ..writeln('## ⚠️ REGRA DE SAÍDA OBRIGATÓRIA')
      ..writeln('Retorne **EXCLUSIVAMENTE UM ÚNICO BLOCO JSON VÁLIDO** (sem texto antes ou depois), exatamente com esta estrutura:')
      ..writeln('```json')
      ..writeln('{')
      ..writeln('  "name": "$nichoName",')
      ..writeln('  "description": "Resumo de 1 linha da dor central e oportunidade deste nicho",')
      ..writeln('  "why_market": "Por que este mercado é excelente para atuar agora",')
      ..writeln('  "why_now": "Por que o momento atual favorece automação e IA neste nicho",')
      ..writeln('  "market_data": {')
      ..writeln('    "cidade_foco": "$lugar",')
      ..writeln('    "num_empresas_min": "12", "num_empresas_max": "25",')
      ..writeln('    "crescimento_min": "8", "crescimento_max": "15",')
      ..writeln('    "capacidade_min": "70", "capacidade_max": "220",')
      ..writeln('    "receita_min": "120000", "receita_max": "600000",')
      ..writeln('    "ltv_min": "1200", "ltv_max": "4500",')
      ..writeln('    "tickets": [{"label": "Mensalidade / Serviço Principal", "type": "Mensal", "min": "200", "max": "450"}],')
      ..writeln('    "facilidade_encontrar": "4", "facilidade_reunioes": "4", "potencial_economico": "4"')
      ..writeln('  },')
      ..writeln('  "money_gap": {')
      ..writeln('    "onde_dinheiro_perdido": "1 parágrafo denso com números reais",')
      ..writeln('    "como_geram_clientes_hoje": "1 parágrafo denso",')
      ..writeln('    "onde_perda_oportunidade": "1 parágrafo denso",')
      ..writeln('    "o_que_depende_manual": "1 parágrafo denso",')
      ..writeln('    "onde_leads_receita_escapam": "1 parágrafo denso",')
      ..writeln('    "problema_aparece_repetidamente": "1 parágrafo denso",')
      ..writeln('    "problema_mais_caro": "1 parágrafo denso"')
      ..writeln('  },')
      ..writeln('  "score": {')
      ..writeln('    "mercado_grande": 4, "mercado_crescendo": 4, "capacidade_financeira": 4,')
      ..writeln('    "dor_frequente": 5, "dor_relevante": 5, "facil_encontrar": 4,')
      ..writeln('    "facil_reunioes": 4, "valor_mensuravel": 5, "ia_fecha_gap": 5, "potencial_recorrencia": 5')
      ..writeln('  },')
      ..writeln('  "opportunity": {')
      ..writeln('    "thesis": "Tese central da oportunidade neste nicho",')
      ..writeln('    "value_losses": [{"stage": "Captura", "title": "Leads sem resposta rápida", "impact": "Perda de 40% das vendas"}],')
      ..writeln('    "stakeholders": [{"role": "Dono / Gestor", "pain": "Sobrecarga operacional", "desire": "Agenda cheia e previsível"}]')
      ..writeln('  },')
      ..writeln('  "solution": {')
      ..writeln('    "what_to_sell": "O que vender como oferta principal",')
      ..writeln('    "start_with_cut": "Qual dor cortar primeiro para gerar ROI rápido",')
      ..writeln('    "track_result": "Qual KPI acompanhar com o cliente",')
      ..writeln('    "operation_steps": [')
      ..writeln('      {"code": "ATRAI", "title": "Atrai", "description": "Como a IA apoia a atração"},')
      ..writeln('      {"code": "CAPTURA", "title": "Captura", "description": "Atendimento instantâneo 24/7"},')
      ..writeln('      {"code": "CONVERTE", "title": "Converte", "description": "Qualificação e agendamento automático"},')
      ..writeln('      {"code": "ENTREGA", "title": "Entrega", "description": "Onboarding e acompanhamento"},')
      ..writeln('      {"code": "FIDELIZA", "title": "Fideliza", "description": "Reativação e prevenção de churn"}')
      ..writeln('    ],')
      ..writeln('    "first_conversation_questions": ["Pergunta de diagnóstico 1", "Pergunta 2", "Pergunta 3"]')
      ..writeln('  },')
      ..writeln('  "account": {')
      ..writeln('    "monthly_opportunities": 80,')
      ..writeln('    "conversion_improvement_percent": 25,')
      ..writeln('    "contribution_margin_per_sale": 1200,')
      ..writeln('    "implementation_description": "Setup e implantação inicial",')
      ..writeln('    "recurrence_description": "Mensalidade recorrente de operação e IA"')
      ..writeln('  },')
      ..writeln('  "infrastructure": {')
      ..writeln('    "name": "Nome da Infraestrutura Engine",')
      ..writeln('    "description": "Descrição da infraestrutura de crescimento com IA",')
      ..writeln('    "mechanism": "Mecanismo único proprietário",')
      ..writeln('    "pains": "Principais dores resolvidas",')
      ..writeln('    "offer_definition": "Definição da oferta comercial",')
      ..writeln('    "transformation_flow": {')
      ..writeln('      "input": "1. Entrada: gatilhos comerciais e operacionais",')
      ..writeln('      "intelligence": "2. Inteligência: o que a IA analisa e decide",')
      ..writeln('      "automation": "3. Automação: fluxos e réguas automáticas",')
      ..writeln('      "action": "4. Ação: execução em WhatsApp, CRM e agenda",')
      ..writeln('      "result": "5. Resultado: impacto financeiro mensurável"')
      ..writeln('    }')
      ..writeln('  },')
      ..writeln('  "offer": {')
      ..writeln('    "name": "Nome da Oferta Irresistível",')
      ..writeln('    "category": "servico",')
      ..writeln('    "headline": "Headline principal da promessa",')
      ..writeln('    "expanded_promise": "Promessa completa no formato \$100M Offers",')
      ..writeln('    "positioning": "Posicionamento estratégico no nicho",')
      ..writeln('    "personality": "Tom e estilo da oferta",')
      ..writeln('    "pricing_model": "recorrente_mensal",')
      ..writeln('    "price": 1500,')
      ..writeln('    "deliverables": ["Entregável 1", "Entregável 2", "Entregável 3"],')
      ..writeln('    "guarantee": "Garantia clara de resultado ou risco zero",')
      ..writeln('    "bonuses": ["Bônus 1", "Bônus 2"],')
      ..writeln('    "plans": [')
      ..writeln('      {"name": "Plano DIY (Essencial)", "model": "DIY", "setup_price": 997, "monthly_price": 497, "headline": "Implante com nosso guia", "bullets": ["Entregável 1", "Entregável 2"]},')
      ..writeln('      {"name": "Plano DWY (Recomendado)", "model": "DWY", "setup_price": 1497, "monthly_price": 997, "headline": "Implante guiado + IA", "bullets": ["Entregável 1", "Entregável 2", "Entregável 3"]},')
      ..writeln('      {"name": "Plano DFY (Full Service)", "model": "DFY", "setup_price": 3000, "monthly_price": 1997, "headline": "Tudo gerido chave na mão", "bullets": ["Entregável 1", "Entregável 2", "Entregável 3"]}')
      ..writeln('    ],')
      ..writeln('    "one_sentence_offer": {')
      ..writeln('      "target": "donos de $nichoName em $lugar",')
      ..writeln('      "result": "recuperarem receita perdida e converterem leads em menos de 1 minuto",')
      ..writeln('      "mechanism": "Nome do Mecanismo",')
      ..writeln('      "old_method": "depender de atendimento manual fora do horário",')
      ..writeln('      "value_equation": {')
      ..writeln('        "problem_eliminated": "Qual problema central eliminamos",')
      ..writeln('        "result_created": "Qual resultado tangível criamos",')
      ..writeln('        "financial_impact": "Qual impacto financeiro mensal e anual",')
      ..writeln('        "why_now": "Por que isso importa agora"')
      ..writeln('      },')
      ..writeln('      "monetization": {')
      ..writeln('        "setup_fee": "1497",')
      ..writeln('        "fulfillment_cost": "180",')
      ..writeln('        "target_cac": "350",')
      ..writeln('        "management_retainer": "997",')
      ..writeln('        "gross_margin": "82%"')
      ..writeln('      },')
      ..writeln('      "roi_logic": {')
      ..writeln('        "results_to_breakeven": "1 a 2 novas matrículas/clientes já pagam o investimento",')
      ..writeln('        "new_client_value": "LTV médio por cliente (ex.: R\$ 1.500)",')
      ..writeln('        "problem_value": "Quanto custa o vazamento mensal atual",')
      ..writeln('        "why_obvious": "Por que o ROI é matematicamente óbvio"')
      ..writeln('      },')
      ..writeln('      "meta_math": {')
      ..writeln('        "setup_medio": "1500",')
      ..writeln('        "mrr_medio": "997",')
      ..writeln('        "novos_clientes": "3",')
      ..writeln('        "clientes_recorrentes": "15"')
      ..writeln('      },')
      ..writeln('      "ai_first": {')
      ..writeln('        "meu_nicho": "$nichoName",')
      ..writeln('        "meu_icp": "Perfil resumido do decisor",')
      ..writeln('        "meu_problema_1": "Maior dor #1 do nicho",')
      ..writeln('        "minha_infraestrutura": "Nome da Infraestrutura",')
      ..writeln('        "meu_mecanismo": "Nome do Mecanismo",')
      ..writeln('        "minha_promessa": "Promessa de 1 frase",')
      ..writeln('        "meu_setup": "R\$ 1.497",')
      ..writeln('        "meu_mrr": "R\$ 997/mês",')
      ..writeln('        "meta_clientes": "15 a 30"')
      ..writeln('      }')
      ..writeln('    }')
      ..writeln('  },')
      ..writeln('  "persona": {')
      ..writeln('    "name": "Nome do Perfil / Cargo do Decisor",')
      ..writeln('    "profile": "Quem é e em que contexto toma decisões",')
      ..writeln('    "characteristics": "Característica 1\\nCaracterística 2\\nCaracterística 3",')
      ..writeln('    "mindset_pains": "Mentalidade e dores diárias",')
      ..writeln('    "central_problem": "O problema central mais caro",')
      ..writeln('    "inaction_cost": "Quanto custa não resolver agora",')
      ..writeln('    "desires": "Desejos práticos e financeiros",')
      ..writeln('    "aspirations": "Aspirações de longo prazo",')
      ..writeln('    "transformation": "Transformação do Ponto A ao Ponto B",')
      ..writeln('    "language_quotes": "Frase real 1\\nFrase real 2",')
      ..writeln('    "objections": "Objeção 1 + Resposta\\nObjeção 2 + Resposta"')
      ..writeln('  },')
      ..writeln('  "brand": {')
      ..writeln('    "name": "Nome da Marca / Mecanismo",')
      ..writeln('    "voice_tone": "Tom de voz principal da marca",')
      ..writeln('    "personality": "Traço 1\\nTraço 2\\nTraço 3",')
      ..writeln('    "keywords": "Palavra-chave 1\\nPalavra-chave 2",')
      ..writeln('    "avoid_terms": "Termo a evitar 1\\nTermo a evitar 2",')
      ..writeln('    "master_message": "Mensagem-mestra da marca",')
      ..writeln('    "commercial_message": "Mensagem comercial complementar"')
      ..writeln('  }')
      ..writeln('}')
      ..writeln('```');

    Clipboard.setData(ClipboardData(text: buf.toString()));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✨ Prompt Supremo copiado! Cole na IA e depois importe o JSON aqui.'),
        backgroundColor: Color(0xFF10B981),
      ),
    );
  }

  Future<void> _openImportDialog(CompanyRow market, MarketNiche? existingNiche) async {
    final ctrl = TextEditingController();
    String? err;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: kAlnSurface,
          title: Text('📥 Importar Mapeamento Supremo (JSON)', style: alnText(16.5, weight: FontWeight.w800)),
          content: SizedBox(
            width: 580,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Mercado: ${market['name']} · Nicho: ${existingNiche?.name ?? (_novoNichoCtrl.text.trim().isEmpty ? 'Novo Nicho' : _novoNichoCtrl.text.trim())}'
                  '${_lugarCtrl.text.trim().isNotEmpty ? ' · Lugar: ${_lugarCtrl.text.trim()}' : ''}',
                  style: alnText(12, color: const Color(0xFFA78BFA), weight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Cole o JSON gerado pela IA para criar/preencher e conectar Nicho, Infraestrutura, Oferta, Persona e Marca de uma vez.',
                  style: alnText(12, color: kAlnTextSec),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ctrl,
                  maxLines: 11,
                  style: alnText(12),
                  decoration: const InputDecoration(
                    hintText: '{ "name": "...", "infrastructure": { ... }, "offer": { ... }, "persona": { ... }, "brand": { ... } }',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (err != null) ...[
                  const SizedBox(height: 8),
                  Text(err!, style: alnText(11.5, color: const Color(0xFFEF4444))),
                ],
              ],
            ),
          ),
          actions: [
            TextButton.icon(
              icon: const Icon(Icons.paste_rounded, size: 16),
              label: const Text('Colar'),
              onPressed: () async {
                final data = await Clipboard.getData('text/plain');
                if (data?.text != null) {
                  setD(() {
                    ctrl.text = data!.text!;
                    err = null;
                  });
                }
              },
            ),
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
              icon: const Icon(Icons.rocket_launch_rounded, size: 17),
              label: const Text('Importar e Conectar Tudo'),
              onPressed: () async {
                try {
                  var raw = ctrl.text.trim();
                  if (raw.contains('```')) {
                    final start = raw.indexOf('{');
                    final end = raw.lastIndexOf('}');
                    if (start != -1 && end > start) raw = raw.substring(start, end + 1);
                  }
                  final decoded = jsonDecode(raw);
                  if (decoded is! Map) {
                    setD(() => err = 'O JSON precisa ser um objeto { ... }.');
                    return;
                  }
                  Navigator.pop(ctx);
                  await _executeSupremeImport(market, existingNiche, Map<String, dynamic>.from(decoded));
                } catch (e) {
                  setD(() => err = 'JSON inválido: $e');
                }
              },
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
  }

  Future<void> _executeSupremeImport(
    CompanyRow market,
    MarketNiche? existingNiche,
    Map<String, dynamic> decoded,
  ) async {
    setState(() => _importing = true);
    try {
      final bizRepo = ref.read(businessRepositoryProvider);
      final marketRepo = ref.read(marketRepositoryProvider);
      final marketId = '${market['id']}';
      final marketName = '${market['name'] ?? 'Mercado'}'.trim();

      var parsed = MarketNiche.fromJson(decoded);
      if (existingNiche != null) {
        parsed = parsed.copyWith(
          id: existingNiche.id,
          status: existingNiche.status,
          personaIds: existingNiche.personaIds,
          infrastructureIds: existingNiche.infrastructureIds,
        );
      } else if (_novoNichoCtrl.text.trim().isNotEmpty && parsed.name.isEmpty) {
        parsed = parsed.copyWith(name: _novoNichoCtrl.text.trim());
      }
      if (_lugarCtrl.text.trim().isNotEmpty && parsed.marketData.cidadeFoco.isEmpty) {
        parsed = parsed.copyWith(
          marketData: parsed.marketData.copyWith(cidadeFoco: _lugarCtrl.text.trim()),
        );
      }
      final nichoName = parsed.name.isNotEmpty ? parsed.name : 'Nicho';

      // 1. Infraestrutura
      String? infraId = parsed.infrastructureIds.firstOrNull;
      if (decoded['infrastructure'] is Map) {
        final infraMap = Map<String, dynamic>.from(decoded['infrastructure'] as Map);
        final infraName = '${infraMap['name'] ?? ''}'.trim();
        final resolvedInfraName = infraName.isNotEmpty ? infraName : 'Infraestrutura · $nichoName';
        final rawFlow = infraMap['transformation_flow'] is Map
            ? Map<String, dynamic>.from(infraMap['transformation_flow'] as Map)
            : const <String, dynamic>{};
        final flowJson = {
          'input': '${rawFlow['input'] ?? ''}'.trim(),
          'intelligence': '${rawFlow['intelligence'] ?? ''}'.trim(),
          'automation': '${rawFlow['automation'] ?? ''}'.trim(),
          'action': '${rawFlow['action'] ?? ''}'.trim(),
          'result': '${rawFlow['result'] ?? ''}'.trim(),
        };
        final mechanism = '${infraMap['mechanism'] ?? resolvedInfraName}'.trim();
        infraId = await bizRepo.salvar('infrastructure', {
          'name': resolvedInfraName,
          'description': '${infraMap['description'] ?? ''}'.trim(),
          'market': marketName,
          'niche': nichoName,
          'mechanism': mechanism,
          'pains': '${infraMap['pains'] ?? 'Gargalos manuais e perda de leads'}'.trim(),
          'offer_definition': '${infraMap['offer_definition'] ?? '$resolvedInfraName · Oferta'}'.trim(),
          'environment': 'producao',
          'status': 'planejada',
          'revenue': 0,
          'architecture': {'transformation_flow': flowJson},
          'primary_kpi': {
            'transformation_flow': flowJson,
            'unique_mechanism': {'name': mechanism},
          },
        });
        parsed = parsed.copyWith(
          infrastructureIds: [
            ...parsed.infrastructureIds,
            if (!parsed.infrastructureIds.contains(infraId)) infraId,
          ],
        );
      }

      // 2. Oferta
      if (decoded['offer'] is Map) {
        final offerMap = Map<String, dynamic>.from(decoded['offer'] as Map);
        final deliverables = offerMap['deliverables'] is List
            ? [for (final e in offerMap['deliverables'] as List) '$e'.trim()]
            : <String>[];
        final bonuses = offerMap['bonuses'] is List
            ? [for (final e in offerMap['bonuses'] as List) '$e'.trim()]
            : <String>[];
        final plans = offerMap['plans'] is List
            ? [
                for (final p in (offerMap['plans'] as List).whereType<Map>())
                  Map<String, dynamic>.from(p),
              ]
            : <Map<String, dynamic>>[];
        final rawOne = offerMap['one_sentence_offer'] is Map
            ? Map<String, dynamic>.from(offerMap['one_sentence_offer'] as Map)
            : <String, dynamic>{};
        final normalizedOne = <String, dynamic>{
          ...rawOne,
          'target': '${rawOne['target'] ?? rawOne['who'] ?? ''}'.trim(),
          'old_method': '${rawOne['old_method'] ?? rawOne['without'] ?? ''}'.trim(),
        };
        await bizRepo.salvar('offer', {
          'name': '${offerMap['name'] ?? 'Oferta · $nichoName'}'.trim(),
          'description': '${offerMap['description'] ?? offerMap['expanded_promise'] ?? ''}'.trim(),
          'category': '${offerMap['category'] ?? 'servico'}'.trim(),
          'positioning': '${offerMap['positioning'] ?? ''}'.trim(),
          'personality': '${offerMap['personality'] ?? ''}'.trim(),
          'headline': '${offerMap['headline'] ?? ''}'.trim(),
          'expanded_promise': '${offerMap['expanded_promise'] ?? ''}'.trim(),
          'price': offerMap['price'] is num ? (offerMap['price'] as num).toDouble() : 0,
          'pricing_model': '${offerMap['pricing_model'] ?? 'recorrente_mensal'}'.trim(),
          if (plans.isNotEmpty) 'plans': plans,
          'deliverables': deliverables,
          'guarantee': '${offerMap['guarantee'] ?? ''}'.trim(),
          'bonuses': bonuses,
          'status': 'ativa',
          'market_id': marketId,
          'infrastructure_id': ?infraId,
          if (normalizedOne.isNotEmpty) 'one_sentence_offer': normalizedOne,
        });
      }

      // 3. Persona
      if (decoded['persona'] is Map && infraId != null) {
        final pMap = Map<String, dynamic>.from(decoded['persona'] as Map);
        final personaId = await bizRepo.salvar('persona', {
          'infrastructure_id': infraId,
          'status': 'ativa',
          'name': '${pMap['name'] ?? 'Decisor · $nichoName'}'.trim(),
          'profile': '${pMap['profile'] ?? ''}'.trim(),
          'characteristics': '${pMap['characteristics'] ?? ''}'.trim(),
          'mindset_pains': '${pMap['mindset_pains'] ?? ''}'.trim(),
          'central_problem': '${pMap['central_problem'] ?? ''}'.trim(),
          'inaction_cost': '${pMap['inaction_cost'] ?? ''}'.trim(),
          'desires': '${pMap['desires'] ?? ''}'.trim(),
          'aspirations': '${pMap['aspirations'] ?? ''}'.trim(),
          'transformation': '${pMap['transformation'] ?? ''}'.trim(),
          'language_quotes': '${pMap['language_quotes'] ?? ''}'.trim(),
          'objections': '${pMap['objections'] ?? ''}'.trim(),
        });
        parsed = parsed.copyWith(
          personaIds: [
            ...parsed.personaIds,
            if (!parsed.personaIds.contains(personaId)) personaId,
          ],
        );
      }

      // 4. Marca
      if (decoded['brand'] is Map && infraId != null) {
        final bMap = Map<String, dynamic>.from(decoded['brand'] as Map);
        await bizRepo.salvar('brand', {
          'infrastructure_id': infraId,
          'status': 'ativa',
          'name': '${bMap['name'] ?? 'Marca · $nichoName'}'.trim(),
          'voice_tone': '${bMap['voice_tone'] ?? ''}'.trim(),
          'personality': '${bMap['personality'] ?? ''}'.trim(),
          'keywords': '${bMap['keywords'] ?? ''}'.trim(),
          'avoid_terms': '${bMap['avoid_terms'] ?? ''}'.trim(),
          'master_message': '${bMap['master_message'] ?? ''}'.trim(),
          'commercial_message': '${bMap['commercial_message'] ?? ''}'.trim(),
        });
      }

      // 5. Atualiza/adiciona Nicho no Mercado com data do mapeamento
      parsed = parsed.copyWith(lastMappedAt: DateTime.now().toIso8601String());
      final structured = MarketStructuredData.fromDetails(companyRow(market['details']));
      final nextNiches = [...structured.niches];
      final idx = nextNiches.indexWhere((n) => n.id == parsed.id);
      if (idx >= 0) {
        nextNiches[idx] = parsed;
      } else {
        nextNiches.add(parsed);
      }
      final nextStructured = structured.copyWith(niches: nextNiches);
      final nextDetails = <String, dynamic>{
        ...companyRow(market['details']),
        ...nextStructured.toDetailsFields(),
      };
      try {
        await marketRepo.save({
          ...market,
          'details': nextDetails,
        });
      } catch (_) {
        final freshData = await marketRepo.list();
        final freshMarkets = companyRows(freshData['markets']);
        final found = freshMarkets.where((m) => '${m['id']}' == marketId).firstOrNull;
        if (found == null) rethrow;
        final freshStructured = MarketStructuredData.fromDetails(companyRow(found['details']));
        final mergedNiches = [...freshStructured.niches];
        final fIdx = mergedNiches.indexWhere((n) => n.id == parsed.id);
        if (fIdx >= 0) {
          mergedNiches[fIdx] = parsed;
        } else {
          mergedNiches.add(parsed);
        }
        await marketRepo.save({
          ...found,
          'details': <String, dynamic>{
            ...companyRow(found['details']),
            ...freshStructured.copyWith(niches: mergedNiches).toDetailsFields(),
          },
        });
      }

      _selectedNicheId = parsed.id;
      ref.invalidate(businessMarketsProvider);
      ref.invalidate(businessProvider);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🚀 Mapeamento completo! Nicho, Infraestrutura, Oferta, Persona e Marca criados e conectados.'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao importar: $e'), backgroundColor: const Color(0xFFEF4444)),
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final marketsAsync = ref.watch(businessMarketsProvider);
    return marketsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (raw) {
        final markets = companyRows(raw['markets']).where((m) => '${m['status'] ?? 'ativo'}' != 'arquivado').toList();
        if (markets.isEmpty) return const SizedBox.shrink();
        _syncSelection(markets);
        final selectedMarket = markets.where((m) => '${m['id']}' == _selectedMarketId).firstOrNull ?? markets.first;
        final structured = MarketStructuredData.fromDetails(companyRow(selectedMarket['details']));
        final selectedNiche = _selectedNicheId == '__novo__'
            ? null
            : structured.niches.where((n) => n.id == _selectedNicheId).firstOrNull;

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF8B5CF6).withValues(alpha: 0.14),
                kAlnSurface,
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.45)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome_rounded, color: Color(0xFFFDE047), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Central de Mapeamento Supremo com IA',
                      style: alnText(14.5, weight: FontWeight.w800),
                    ),
                  ),
                  if (selectedNiche != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: (selectedNiche.lastMappedAt != null ? const Color(0xFF10B981) : kAlnTextSec)
                            .withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        selectedNiche.lastMappedAt != null
                            ? '🗓️ Mapeado: ${selectedNiche.lastMappedLabel}'
                            : 'Não mapeado',
                        style: alnText(
                          10.5,
                          weight: FontWeight.w700,
                          color: selectedNiche.lastMappedAt != null ? const Color(0xFF10B981) : kAlnTextSec,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Escolha o mercado, o nicho e o lugar para gerar o Prompt Supremo e importar de uma vez Nicho, Infraestrutura, Oferta, Persona e Marca.',
                style: alnText(12, color: kAlnTextSec),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, c) {
                  final wide = c.maxWidth >= 720;
                  final marketDrop = DropdownButtonFormField<String>(
                    initialValue: _selectedMarketId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Mercado',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    dropdownColor: kAlnSurfaceAlt,
                    items: [
                      for (final m in markets)
                        DropdownMenuItem(
                          value: '${m['id']}',
                          child: Text('${m['name'] ?? 'Mercado'}', overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() {
                        _selectedMarketId = v;
                        final nextM = markets.where((m) => '${m['id']}' == v).firstOrNull;
                        final nextS = nextM == null
                            ? null
                            : MarketStructuredData.fromDetails(companyRow(nextM['details']));
                        _selectedNicheId =
                            (nextS != null && nextS.niches.isNotEmpty) ? nextS.niches.first.id : '__novo__';
                        final n = nextS?.niches.where((x) => x.id == _selectedNicheId).firstOrNull;
                        _lugarCtrl.text = n?.marketData.cidadeFoco ?? '';
                      });
                    },
                  );

                  final nicheDrop = DropdownButtonFormField<String>(
                    initialValue: _selectedNicheId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Nicho',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    dropdownColor: kAlnSurfaceAlt,
                    items: [
                      const DropdownMenuItem(
                        value: '__novo__',
                        child: Text('✨ Criar novo nicho'),
                      ),
                      for (final n in structured.niches)
                        DropdownMenuItem(
                          value: n.id,
                          child: Text(
                            '${n.isEmFoco ? '🎯 ' : ''}${n.name}${n.lastMappedAt != null ? ' ✓' : ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() {
                        _selectedNicheId = v;
                        final n = structured.niches.where((x) => x.id == v).firstOrNull;
                        if (n != null && n.marketData.cidadeFoco.isNotEmpty) {
                          _lugarCtrl.text = n.marketData.cidadeFoco;
                        }
                      });
                    },
                  );

                  final lugarField = TextField(
                    controller: _lugarCtrl,
                    style: alnText(13),
                    decoration: const InputDecoration(
                      labelText: 'Lugar (Cidade / Região)',
                      hintText: 'Ex.: Itapipoca CE',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  );

                  if (!wide) {
                    return Column(
                      children: [
                        marketDrop,
                        const SizedBox(height: 10),
                        nicheDrop,
                        if (_selectedNicheId == '__novo__') ...[
                          const SizedBox(height: 10),
                          TextField(
                            controller: _novoNichoCtrl,
                            style: alnText(13),
                            decoration: const InputDecoration(
                              labelText: 'Nome do Novo Nicho',
                              hintText: 'Ex.: Academias de Artes Marciais',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        lugarField,
                      ],
                    );
                  }

                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: marketDrop),
                          const SizedBox(width: 10),
                          Expanded(child: nicheDrop),
                          const SizedBox(width: 10),
                          Expanded(child: lugarField),
                        ],
                      ),
                      if (_selectedNicheId == '__novo__') ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: _novoNichoCtrl,
                          style: alnText(13),
                          decoration: const InputDecoration(
                            labelText: 'Nome do Novo Nicho',
                            hintText: 'Ex.: Academias de Artes Marciais',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF8B5CF6),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 16, color: Color(0xFFFDE047)),
                    label: Text('Copiar Prompt Supremo (JSON)', style: alnText(12, weight: FontWeight.w800)),
                    onPressed: _importing ? null : () => _copySupremePrompt(selectedMarket, selectedNiche),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF10B981),
                      side: const BorderSide(color: Color(0xFF10B981)),
                    ),
                    icon: _importing
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF10B981)),
                          )
                        : const Icon(Icons.download_rounded, size: 16),
                    label: Text(
                      _importing ? 'Importando e conectando…' : 'Importar JSON e Criar Tudo',
                      style: alnText(12, weight: FontWeight.w800, color: const Color(0xFF10B981)),
                    ),
                    onPressed: _importing ? null : () => _openImportDialog(selectedMarket, selectedNiche),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
