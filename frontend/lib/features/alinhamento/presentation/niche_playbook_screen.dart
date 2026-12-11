import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/business.dart';
import '../data/business_market.dart';
import '../data/company_map.dart';
import '../data/playbook_data.dart';
import 'alinhamento_theme.dart';
import 'business_brands.dart';
import 'services/playbook_pdf_service.dart';

/// Tela centralizada de visualização e exportação de Business Playbook AI-First.
/// Permite carregar os dados de qualquer nicho do sistema ou importar a partir de um arquivo/JSON GrowthAI,
/// visualizar todas as seções e exportar o PDF idêntico ao modelo de 19 páginas.
class NichePlaybookScreen extends ConsumerStatefulWidget {
  final String? initialNicheId;
  final String? initialMarketId;
  final PlaybookData? initialPlaybookData;
  final bool embedded;

  const NichePlaybookScreen({
    super.key,
    this.initialNicheId,
    this.initialMarketId,
    this.initialPlaybookData,
    this.embedded = false,
  });

  @override
  ConsumerState<NichePlaybookScreen> createState() => _NichePlaybookScreenState();
}

class _NichePlaybookScreenState extends ConsumerState<NichePlaybookScreen>
    with SingleTickerProviderStateMixin {
  static const String _kPrefsPlaybooksKey = 'aln_generated_playbooks_v2';

  late TabController _tabController;
  final TextEditingController _nichoCustomController = TextEditingController();

  List<PlaybookData> _savedPlaybooks = [];
  bool _loadingPlaybooks = true;
  PlaybookData? _selectedPlaybook;
  String? _selectedNicheId;

  // JSON padrão fornecido pelo usuário (Clínicas Odontológicas) como fallback inicial
  static const Map<String, dynamic> _kDefaultOdontoJson = {
    "app": "growthai-playbook",
    "version": 1,
    "salvoEm": "2026-10-26T13:58:51.981Z",
    "respostas": {
      "m01": "Clínicas Odontológicas",
      "n_nicho": "Clínicas Odontológicas",
      "atlas_market": "saude",
      "atlas_niche": "clinicas-odontologicas",
      "md_0_1": "25 a 40 consultórios/clínicas",
      "md_1_1": "+6% a +9% a.a.",
      "md_2_1": "R\$ 360 mil a R\$ 1,2 mi",
      "md_3_1": "R\$ 150–300 (avaliação)\nR\$ 2,5–4 mil (implante)",
      "md_4_1": "R\$ 3.000 a R\$ 8.000",
      "md_5_1": "5",
      "md_6_1": "4",
      "md_7_1": "5",
      "mg1": "  • Cadeira vazia por falta sem aviso. O custo fixo (aluguel, equipe, material esterilizado) é pago mesmo sem paciente.\n  • Orçamentos de alto valor que não fecham. Implantes, próteses, facetas e ortodontia ficam parados depois da avaliação.\n  • Tratamento abandonado no meio. O paciente faz 2 de 5 etapas e some.\n  • Paciente antigo sem retorno. Revisão e limpeza a cada 6 meses não são lembradas.\n  • Horário vago por cancelamento. Sem fila de espera, o horário fica perdido.",
      "mg2": "  • Indicação boca a boca: ainda é o principal canal em cidade do porte de Itapipoca.\n  • Instagram: posts de antes e depois e anúncios impulsionados com alcance local.\n  • WhatsApp: praticamente toda conversa termina ali.\n  • Google Maps: quem busca \"dentista perto de mim\".\n  • Pacientes de cidades vizinhas: Amontada, Trairi, Tururu e Uruburetama vêm por indicação e por falta de especialistas lá.\n  • Convênios odontológicos: trazem volume, mas pagam pouco.",
      "mg3": "  • Mensagem fora do horário. Quem chama à noite ou no fim de semana só é respondido no dia seguinte e já falou com outra clínica.\n  • Pedido de preço que não vira avaliação. A recepção passa o valor seco e a conversa morre.\n  • Paciente que fez limpeza ou extração e nunca recebeu proposta do tratamento maior que precisa.\n  • Base antiga parada. Centenas ou milhares de contatos no WhatsApp ou no sistema que nunca recebem campanha de retorno.\n  • Paciente de outra cidade. É o que mais falta (distância), e ninguém confirma nem oferece remarcação.",
      "mg4": "  • Responder WhatsApp, que costuma ficar com uma recepcionista sobrecarregada.\n  • Confirmar consultas um a um, por mensagem ou ligação.\n  • Remarcar faltas e cancelamentos.\n  • Cobrar retorno de orçamento, quando alguém faz.\n  • Controlar quem está em tratamento e qual a próxima etapa.\n  • Lembrar a revisão de 6 meses.\n  • Organizar a lista de espera, muitas vezes em caderno ou de memória.",
      "mg5": "A perda de receita da clínica acontece de forma contínua em cada etapa da jornada do paciente: tudo começa no primeiro contato, prejudicado pela demora na resposta (principalmente fora do horário comercial); ao tentar converter o contato em avaliação, a venda trava quando o preço é passado de forma seca, sem conduzir a pessoa para a consulta; no momento entre o agendamento e o comparecimento, as faltas sem aviso chegam a consumir de 20% a 35% da agenda; já entre a avaliação e o fechamento do tratamento, a falta de acompanhamento faz com que 40% a 70% dos orçamentos sejam perdidos; com o tratamento em andamento, o risco passa a ser o abandono entre as etapas; e, finalmente, após o tratamento concluído, a clínica deixa de faturar ao não buscar o retorno do paciente nem solicitar novas indicações.",
      "mg6": "  A falta de um \"próximo passo\" com responsável. Ninguém tem como função retomar o paciente depois da avaliação, depois de uma falta ou depois do tratamento. A recepção só reage a quem chama, e a clínica perde quem fica em silêncio.",
      "mg7": " O orçamento de alto valor que não fecha.\n\n  Conta ilustrativa com uma clínica média (hipótese):\n\n  • 40 avaliações por mês, ticket médio de orçamento de R\$ 2.500.\n  • Fechando 40%, são 16 tratamentos, ou R\$ 40 mil.\n  • Ficam 24 orçamentos sem fechar, cerca de R\$ 60 mil por mês parados.\n  • Recuperar só 4 deles por mês com acompanhamento automático dá +R\$ 10 mil por mês.\n\nA falta sem aviso vem em segundo lugar. Ela custa menos por caso (uma consulta de R\$ 150 a 300), mas acontece todo dia e é o problema mais fácil de provar na primeira reunião.\n\nComo usar na venda: use a falta sem aviso para abrir a conversa, porque é dor visível e de resultado rápido. Ganhe o contrato com a recuperação de orçamentos, que é onde está o dinheiro grande.",
      "sc_0": "5",
      "sc_1": "3",
      "sc_2": "5",
      "sc_3": "5",
      "sc_4": "5",
      "sc_5": "5",
      "sc_6": "4",
      "sc_7": "5",
      "sc_8": "5",
      "sc_9": "5",
      "n_icp": "Tipo: Clínica particular e independente, não franquia\nPorte: De 2 a 5 cadeiras, com 2 a 6 dentistas (dono e associados)\nEquipe: De 1 a 3 recepcionistas ou secretárias\nProcedimentos: Implante, prótese, ortodontia/alinhador ou estética dental (acima de R\$ 2 mil)\nFaturamento: R\$ 30 a 100 mil/mês (estimativa)\nAquisição: Já tem Instagram ativo/impulsiona posts. Recebe de 10 a 50 contatos/semana no WhatsApp\nDecisor: Cirurgião-dentista dono (30 a 50 anos) focado em agenda cheia e parar de apagar incêndios\nInfluenciadora: Esposa ou sócia que cuida do financeiro (controle e ROI claro)\nUsuária: Recepcionista (menos trabalho repetitivo; IA como apoio)",
      "n_pq1": "1. Dor cara e medida por fontes do setor: 20% a 35% de faltas sem aviso e só 30% a 60% de orçamentos fechados.\n2. Ticket alto: 1 implante recuperado (R\$ 2,5k a 4k) paga de 2 a 4 meses de serviço.\n3. Volume regional: dezenas de clínicas particulares atendendo a microrregião.\n4. Recorrência natural: limpeza, revisão e manutenção mantêm a carteira ativa.\n5. Acesso direto com o dono sem barreiras burocráticas.",
      "n_pq2": "1. Todo paciente chama no WhatsApp e a recepção não dá conta de responder rápido e acompanhar.\n2. A IA conversacional ficou acessível e de alta qualidade em linguagem natural.\n3. Mais concorrência de franquias pressionando clínicas independentes a converterem melhor.\n4. Anúncios mais caros: perder lead que já chamou custa caro.\n5. Janela de pioneirismo: primeiro a chegar vira referência e ganha o mercado regional.",
      "g_p1": "O paciente faz a avaliação, recebe o orçamento de implante, prótese, ortodontia ou faceta, diz \"vou pensar\" e ninguém da clínica retoma o contato. O orçamento morre em silêncio.",
      "g_p2": "Entre a avaliação e o fechamento do tratamento. A clínica já pagou para atrair o paciente e já investiu a hora clínica do dentista. Falta só o \"sim\".",
      "g_p3": "A venda de maior valor da clínica (R\$ 2,5 mil ou mais por caso), o custo de aquisição já gasto e o paciente que fecha com o concorrente.",
      "g_p4": "A secretária liga ou manda mensagem \"quando sobra tempo\", planilhas ou cadernos soltos, ou desconto improvisado para fechar logo.",
      "g_p5": "Depende de uma pessoa sobrecarregada lembrar, sem cadência definida, sem saber a objeção real (preço, medo, prazo) e sem ninguém responsável pelo resultado.",
      "g_ow1": "Entregar o orçamento impresso ou por WhatsApp e esperar o paciente voltar. Às vezes alguém faz uma ligação solta dias depois.",
      "g_ow2": "Recepção ocupada atendendo quem chega no balcão, sem lista priorizada e sem roteiro. Objeção real nunca é identificada.",
      "g_ow3": "Aparece como receita que nunca entrou. Não fica visível no caixa, por isso o dono não percebe o tamanho da perda (ex: 40 avaliações × R\$ 2.500 × 60% não fechados ≈ R\$ 60 mil/mês parados).",
      "g_c1": "O orçamento fica parado. O paciente esfria em poucos dias e começa a pesquisar outras clínicas.",
      "g_c2": "A agenda de procedimentos de alto valor fica vazia. A clínica compensa investindo mais em anúncio (custo maior) ou dando desconto (margem menor).",
      "g_c3": "Faturamento imprevisível, margem comprimida e dependência de convênio. A clínica independente perde espaço para franquias.",
      "g_pv1": "Só 30% a 60% dos orçamentos viram tratamento no Brasil (40% a 70% não fecham). Faltas sem aviso ficam entre 20% e 35% sem confirmação ativa e caem para 5% a 10% com lembrete automático no WhatsApp.",
      "g_pv2": "Recuperar 4 de 24 orçamentos parados por mês gera +R\$ 10 mil por mês.",
      "g_pv3": "Principais softwares odontológicos (Clinicorp, Simples Dental) investem maciçamente em recursos de conversão. Teste empírico: envie mensagem fora do horário para 5 clínicas e meça o tempo de resposta.",
      "tf1": "Logo após a avaliação, a clínica registra o dossiê: paciente, telefone, procedimento, valor, opções de parcelamento, dentista e data. Também entram o histórico do WhatsApp e reações do paciente.",
      "tf2": "Classifica a objeção (preço, medo/dor, tempo, cônjuge, concorrente). Prioriza orçamentos por valor e sinal de interesse. Decide próxima mensagem e quando transferir para humano.",
      "tf3": "Cadência de acompanhamento (D+1, D+3, D+7, D+15, D+30) no WhatsApp, respostas comerciais pré-aprovadas, simulação de parcelamento e encerramento com registro de motivo.",
      "tf4": "Mensagem personalizada no WhatsApp, agendamento de início do tratamento, tarefa de ligação com resumo mastigado e atualização do status no CRM.",
      "tf5": "Mais orçamentos fechados, tempo menor entre avaliação e fechamento, receita recuperada em R\$ por mês e lista clara dos motivos de perda para o dono agir.",
      "ai1": "Ser o responsável pelo acompanhamento que hoje não existe. Retoma todo orçamento aberto, entende a hesitação e conduz até o fechamento ou handoff humano.",
      "ai2": "Montar a lista de pendentes, enviar as mensagens de cadência, responder dúvidas comerciais e registrar resultado e motivo de perda.",
      "ai3": "Consistência (100% dos orçamentos acompanhados), velocidade (resposta no fim de semana/noite), personalização de objeção, mensuração em reais e escala sem novas contratações.",
      "ai_val": "Não",
      "ai_case": "Não",
      "ts1": true,
      "ts1_desc": "Supabase / CRM Próprio + Google Calendar / Clinicorp",
      "ts2": true,
      "ts2_desc": "OpenAI GPT-4o-mini + Whisper (Áudio)",
      "ts3": true,
      "ts3_desc": "n8n (Self-hosted em VPS)",
      "ts4": true,
      "ts4_desc": "PostgreSQL + pgvector (RAG Odontológico)",
      "ts5": true,
      "ts5_desc": "Evolution API / Z-API (WhatsApp) + Webhooks",
      "ts6": true,
      "ts6_desc": "Relatório Executivo Automatizado via WhatsApp",
      "ca1": true,
      "ca2": true,
      "ca3": true,
      "ca4": true,
      "ca5": true,
      "ca6": true,
      "ca7": true,
      "ca8": true,
      "ca9": true,
      "ca10": true,
      "ca_o": "Calculadora de ROI para venda (orçamentos/mês × ticket × % recuperado) e script da 1ª conversa.",
      "cv1": "Identidade e tom da clínica",
      "cv2": "Catálogo comercial",
      "cv3": "Fonte dos orçamentos",
      "cv4": "Regras de passagem para humano e agenda",
      "pt": "80%",
      "pt_q": "1. Sistemas odontológicos diferentes sem API aberta.\n2. Agenda não integrada exigindo confirmação de secretária.\n3. Aprovação de conteúdo e compliance CFO por clínica.\n4. Dados iniciais dispersos em cadernos/planilhas.\n5. Necessidade de consolidação das primeiras métricas de pilotos.",
      "nm_final": "OdontoFlow OS™",
      "nm1": "OdontoFlow OS™",
      "nm2": "Protocolo Cadeira Ativa™",
      "nm3": "Dental Recovery Engine™",
      "nm4": "Protocolo Recall 360™",
      "nm5": "OdontoConversion System™",
      "wd1": "Lê o contexto clínico de cada procedimento, identifica a hesitação específica por linguagem natural e responde com argumentos clínicos pré-aprovados sem ser robô de menu.",
      "wd2": "Softwares tradicionais são sistemas passivos de registro. OdontoFlow OS™ é um motor ativo de busca e reconversão de pacientes.",
      "wd3": "O dentista não compra robô ou tecnologia; compra o resultado financeiro no mocho: cadeiras cheias e orçamentos recuperados.",
      "ol1": "OdontoFlow OS™",
      "ol2": "agentes conversacionais com inteligência de objeções no WhatsApp",
      "ol3": "orçamentos parados e pacientes hesitantes",
      "ol4": "tratamentos fechados e cadeiras ocupadas",
      "ol5": "secretárias sobrecarregadas lembrarem de cobrar retorno.",
      "pr1": "clínicas odontológicas particulares",
      "pr2": "recuperarem de R\$ 10.000 a R\$ 30.000/mês em orçamentos de alto valor e reduzirem o no-show para menos de 10%",
      "pr3": "OdontoFlow OS™",
      "pr4": "contratar mais recepcionistas CLT ou aumentar um único centavo em tráfego pago",
      "ve1": "Orçamentos caros (implantes, próteses, ortodontia) esquecidos no WhatsApp após o paciente dizer \"vou pensar\", e faltas sem aviso.",
      "ve2": "Acompanhamento conversacional ativo de 100% dos orçamentos abertos, quebra de objeções em tempo hábil e recall contínuo.",
      "ve3": "Adição imediata de R\$ 10.000 a R\$ 35.000/mês em faturamento bruto reaproveitando pacientes já avaliados.",
      "ve4": "Custo de tráfego em alta e concorrência de franquias. Queimar lead já pago corrói a margem do dentista.",
      "wg1": "Motor de Recuperação de Orçamentos OdontoFlow™ (Cadência D+1 a D+30 e quebra de objeções)",
      "wg2": "Escudo Anti No-Show & Encaixe Ativo (Confirmação 24h/48h e lista de espera automática)",
      "wg3": "Recepção Digital 24/7 de Alta Conversão (Plantão no WhatsApp para novos leads)",
      "wg4": "Protocolo de Reativação de Carteira (Recall Semestral de profilaxia e novos planos)",
      "wg5": "Painel Executivo de R\$ Recuperados (FlowOS Dashboard em tempo real)",
      "mo_setup": "R\$ 3.000,00 (ou 2x de R\$ 1.650 no cartão)",
      "mo_ful": "~R\$ 120,00 a R\$ 150,00/mês por clínica",
      "mo_ret": "R\$ 1.200,00/mês (no débito recorrente/pix)",
      "mo_mrg": "~88% a 90%",
      "mo_cac": "R\$ 200,00 a R\$ 400,00 (Prospecção presencial/WhatsApp)",
      "roi1": "1",
      "roi2": "De R\$ 2.500,00 a R\$ 5.000,00 (LTV acima de R\$ 6.000,00)",
      "roi3": "R\$ 60.000,00 parados na mesa todo mês em uma clínica de 40 avaliações.",
      "roi4": "O dentista investe R\$ 1.200/mês para estancar uma perda de R\$ 60.000/mês. 1 implante recuperado já paga o mês inteiro e dá lucro líquido.",
      "k_setup": "3000",
      "k_mrr": "1200",
      "k_novos": "2",
      "k_rec": "15",
      "f_nicho": "Clínicas Odontológicas Particulares (com foco em procedimentos de alto ticket).",
      "f_icp": "Cirurgião-dentista proprietário de clínica independente (2 a 5 cadeiras) em polo regional, que realiza implantes e próteses.",
      "f_prob": "Orçamentos de alto valor que morrem no WhatsApp após a avaliação porque ninguém faz acompanhamento estruturado.",
      "f_infra": "FlowOS CRM + Motor de automação de cadência (D+1 a D+30) + WhatsApp Business API + Agente de IA com compliance CFO + Dashboard de R\$ recuperados.",
      "f_mec": "OdontoFlow OS™ (Protocolo de Recuperação e Cadeira Ativa).",
      "f_prom": "\"Nós ajudamos clínicas odontológicas particulares a recuperarem de R\$ 10.000 a R\$ 30.000/mês em orçamentos de alto valor e reduzirem o no-show para menos de 10% por meio do OdontoFlow OS™, sem depender de secretárias sobrecarregadas lembrarem de cobrar retorno no WhatsApp.\"",
      "f_setup": "3000",
      "f_mrr": "1200",
      "f_meta": "Meta de clientes: 20 a 25 clínicas na fase regional (R\$ 24K a R\$ 30K de MRR líquido) → expansão estadual para 70 a 80 clínicas para atingir a meta de R\$ 100K/mês.",
      "ot_0": true,
      "ot_1": true,
      "ot_2": true,
      "ot_3": true,
      "ot_4": true,
      "ot_5": true,
      "ot_6": true,
      "ot_7": true,
      "ot_8": true,
      "ot_9": true,
      "ot_10": true,
      "ot_11": true,
      "ot_12": true,
      "ot_13": true,
      "ot_14": true,
      "ot_15": true,
      "ot_16": true,
      "ot_17": true,
      "ot_18": true
    }
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 9, vsync: this);
    _selectedNicheId = widget.initialNicheId;
    if (widget.initialPlaybookData != null) {
      _selectedPlaybook = widget.initialPlaybookData;
    }
    _carregarPlaybooksSalvos();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nichoCustomController.dispose();
    super.dispose();
  }

  Future<void> _carregarPlaybooksSalvos() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawList = prefs.getStringList(_kPrefsPlaybooksKey);
      final List<PlaybookData> list = [];
      if (rawList != null && rawList.isNotEmpty) {
        for (final item in rawList) {
          try {
            final decoded = jsonDecode(item) as Map<String, dynamic>;
            list.add(PlaybookData.fromJson(decoded));
          } catch (_) {}
        }
      }

      // Se ainda não houver nenhum playbook salvo, inicializa com o de Clínicas Odontológicas
      if (list.isEmpty) {
        final defaultPlaybook = PlaybookData.fromJson(_kDefaultOdontoJson);
        list.add(defaultPlaybook);
        await prefs.setStringList(
          _kPrefsPlaybooksKey,
          [jsonEncode(defaultPlaybook.toJson())],
        );
      }

      if (mounted) {
        setState(() {
          _savedPlaybooks = list;
          _loadingPlaybooks = false;

          // Se veio com nicho inicial por queryParam, seleciona se existir
          if (_selectedPlaybook == null && widget.initialNicheId != null) {
            final targetId = widget.initialNicheId!.toLowerCase().trim();
            final found = list.where((p) =>
              p.atlasNiche.toLowerCase().trim() == targetId ||
              p.nomeNicho.toLowerCase().trim() == targetId
            ).firstOrNull;
            if (found != null) {
              _selectedPlaybook = found;
            }
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _savedPlaybooks = [PlaybookData.fromJson(_kDefaultOdontoJson)];
          _loadingPlaybooks = false;
        });
      }
    }
  }

  Future<void> _persistirPlaybooks(List<PlaybookData> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stringList = list.map((p) => jsonEncode(p.toJson())).toList();
      await prefs.setStringList(_kPrefsPlaybooksKey, stringList);
    } catch (_) {}
  }

  void _gerarESalvarPlaybook({
    required String nomeNicho,
    MarketNiche? niche,
    BizInfra? infra,
    BizOffer? offer,
    String? marketName,
  }) async {
    final biz = ref.read(businessProvider).valueOrNull;
    BizBrand? targetBrand;
    if (biz != null) {
      if (infra != null) {
        for (final b in biz.brands) {
          if (b.infrastructureId == infra.id) {
            targetBrand = b;
            break;
          }
        }
      }
      targetBrand ??= biz.brands.isNotEmpty ? biz.brands.first : null;
    }

    final gerado = PlaybookData.gerarParaNicho(
      nomeNicho: nomeNicho,
      niche: niche,
      infra: infra,
      offer: offer,
      brand: targetBrand,
      allBrands: biz?.brands,
      marketName: marketName,
    );

    setState(() {
      final idx = _savedPlaybooks.indexWhere(
        (p) => p.nomeNicho.toLowerCase().trim() == gerado.nomeNicho.toLowerCase().trim(),
      );
      if (idx >= 0) {
        _savedPlaybooks[idx] = gerado;
      } else {
        _savedPlaybooks.insert(0, gerado);
      }
      _selectedPlaybook = gerado;
      if (niche != null) {
        _selectedNicheId = niche.id;
      }
    });

    await _persistirPlaybooks(_savedPlaybooks);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('⚡ Playbook gerado com sucesso para "${gerado.nomeNicho}"! (19 seções)'),
          backgroundColor: const Color(0xFF6366F1),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _removerPlaybook(PlaybookData playbook) async {
    setState(() {
      _savedPlaybooks.removeWhere(
        (p) => p.nomeNicho.toLowerCase().trim() == playbook.nomeNicho.toLowerCase().trim(),
      );
      if (_selectedPlaybook?.nomeNicho.toLowerCase().trim() == playbook.nomeNicho.toLowerCase().trim()) {
        _selectedPlaybook = null;
      }
    });
    await _persistirPlaybooks(_savedPlaybooks);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Playbook "${playbook.nomeNicho}" removido.'),
          backgroundColor: Colors.white24,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _abrirModalImportarJson() {
    final textController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16161C),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: const Text('Importar JSON do Playbook', style: TextStyle(color: Colors.white, fontSize: 16)),
        content: SizedBox(
          width: 500,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Cole o conteúdo JSON do playbook GrowthAI para carregar todas as 19 seções automaticamente:',
                style: TextStyle(color: kAlnTextSec, fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: textController,
                maxLines: 8,
                style: const TextStyle(color: Colors.white, fontSize: 11, fontFamily: 'monospace'),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: const Color(0xFF0E0E13),
                  hintText: '{\n  "app": "growthai-playbook",\n  "respostas": { ... }\n}',
                  hintStyle: const TextStyle(color: Colors.white30, fontSize: 11),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: kAlnBorder)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            child: const Text('Cancelar', style: TextStyle(color: Colors.white60)),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: kAlnPrimary),
            child: const Text('Carregar JSON', style: TextStyle(color: Colors.white)),
            onPressed: () {
              final raw = textController.text.trim();
              if (raw.isEmpty) return;
              try {
                final decoded = jsonDecode(raw) as Map<String, dynamic>;
                final imported = PlaybookData.fromJson(decoded);
                Navigator.of(ctx).pop();
                setState(() {
                  final idx = _savedPlaybooks.indexWhere(
                    (p) => p.nomeNicho.toLowerCase().trim() == imported.nomeNicho.toLowerCase().trim(),
                  );
                  if (idx >= 0) {
                    _savedPlaybooks[idx] = imported;
                  } else {
                    _savedPlaybooks.insert(0, imported);
                  }
                  _selectedPlaybook = imported;
                });
                _persistirPlaybooks(_savedPlaybooks);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Playbook "${imported.nomeNicho}" importado com sucesso!')),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Erro ao decodificar JSON: $e'), backgroundColor: Colors.redAccent),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  void _abrirModalVisualizarJson(PlaybookData d) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16161C),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: [
            const Icon(Icons.code_rounded, color: kAlnPrimary, size: 20),
            const SizedBox(width: 8),
            Text('JSON · ${d.nomeNicho}', style: const TextStyle(color: Colors.white, fontSize: 16)),
          ],
        ),
        content: SizedBox(
          width: 550,
          child: SingleChildScrollView(
            child: SelectableText(
              d.toPrettyJson(),
              style: const TextStyle(color: Colors.white70, fontSize: 11, fontFamily: 'monospace'),
            ),
          ),
        ),
        actions: [
          TextButton(
            child: const Text('Fechar', style: TextStyle(color: Colors.white70)),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      ),
    );
  }

  void _abrirModalGerarPlaybook({
    required List<({MarketNiche niche, String marketName, String marketId})> systemNiches,
    required AsyncValue<BusinessData> businessAsync,
  }) {
    final uniqueSystemNiches = <({MarketNiche niche, String marketName, String marketId})>[];
    final seenIds = <String>{};
    for (final item in systemNiches) {
      if (seenIds.add(item.niche.id)) {
        uniqueSystemNiches.add(item);
      }
    }

    String? modalSelectedNicheId;
    if (_selectedNicheId != null && uniqueSystemNiches.any((i) => i.niche.id == _selectedNicheId)) {
      modalSelectedNicheId = _selectedNicheId;
    } else if (uniqueSystemNiches.isNotEmpty) {
      modalSelectedNicheId = uniqueSystemNiches.first.niche.id;
    }

    final customNameController = TextEditingController();

    if (modalSelectedNicheId != null && uniqueSystemNiches.any((i) => i.niche.id == modalSelectedNicheId)) {
      final item = uniqueSystemNiches.firstWhere((i) => i.niche.id == modalSelectedNicheId);
      customNameController.text = item.niche.name;
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final currentMatched = uniqueSystemNiches.where((i) => i.niche.id == modalSelectedNicheId).firstOrNull;

          final biz = businessAsync.valueOrNull;
          BizInfra? matchingInfra;
          BizOffer? matchingOffer;
          if (biz != null && currentMatched != null) {
            for (final i in biz.infrastructures) {
              if (currentMatched.niche.infrastructureIds.contains(i.id) ||
                  i.name.toLowerCase().contains(currentMatched.niche.name.toLowerCase())) {
                matchingInfra = i;
                break;
              }
            }
            for (final o in biz.offers) {
              if (o.offerTarget.toLowerCase().contains(currentMatched.niche.name.toLowerCase()) ||
                  (matchingInfra != null && o.infrastructureId == matchingInfra.id)) {
                matchingOffer = o;
                break;
              }
            }
          }

          return AlertDialog(
            backgroundColor: const Color(0xFF15161E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: Color(0xFF282A3A)),
            ),
            contentPadding: const EdgeInsets.all(24),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: kAlnPrimary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.auto_awesome_rounded, color: kAlnPrimary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Gerar Playbook AI-First',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Consolide as 19 seções estratégicas a partir do nicho selecionado',
                        style: TextStyle(color: kAlnTextSec, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white60, size: 20),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
            content: SizedBox(
              width: 540,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Seletor de Nichos do Sistema
                    if (systemNiches.isNotEmpty) ...[
                      const Text(
                        '1. SELECIONE UM NICHO CADASTRADO NO SISTEMA',
                        style: TextStyle(color: kAlnTextSec, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.8),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0E0E14),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF2E3040)),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: uniqueSystemNiches.any((i) => i.niche.id == modalSelectedNicheId)
                                ? modalSelectedNicheId
                                : null,
                            isExpanded: true,
                            dropdownColor: const Color(0xFF161622),
                            style: const TextStyle(color: Colors.white, fontSize: 13),
                            icon: const Icon(Icons.arrow_drop_down, color: kAlnPrimary),
                            items: [
                              for (final item in uniqueSystemNiches)
                                DropdownMenuItem(
                                  value: item.niche.id,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.niche.name,
                                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                                        ),
                                      ),
                                      if (item.marketName.isNotEmpty)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(alpha: 0.08),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            item.marketName,
                                            style: const TextStyle(color: Colors.white70, fontSize: 10),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                            onChanged: (id) {
                              if (id == null) return;
                              setModalState(() {
                                modalSelectedNicheId = id;
                                final item = uniqueSystemNiches.firstWhere((i) => i.niche.id == id);
                                customNameController.text = item.niche.name;
                              });
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Chips de atalho rápido
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final item in uniqueSystemNiches.take(8))
                            InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () {
                                setModalState(() {
                                  modalSelectedNicheId = item.niche.id;
                                  customNameController.text = item.niche.name;
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: modalSelectedNicheId == item.niche.id
                                      ? kAlnPrimary.withValues(alpha: 0.25)
                                      : Colors.white.withValues(alpha: 0.04),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: modalSelectedNicheId == item.niche.id
                                        ? kAlnPrimary
                                        : Colors.white10,
                                  ),
                                ),
                                child: Text(
                                  item.niche.name,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: modalSelectedNicheId == item.niche.id
                                        ? Colors.white
                                        : Colors.white60,
                                    fontWeight: modalSelectedNicheId == item.niche.id
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Ou nome customizado
                    const Text(
                      'OU NOME DO NICHO / SEGMENTO',
                      style: TextStyle(color: kAlnTextSec, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.8),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: customNameController,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: const Color(0xFF0E0E14),
                        hintText: 'Ex.: Barbearias e Salões Premium, Estética Automotiva...',
                        hintStyle: const TextStyle(color: Colors.white30, fontSize: 13),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: Color(0xFF2E3040)),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(color: kAlnPrimary),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Card de Cruzamento Inteligente
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0E0E14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF242636)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.hub_rounded, size: 14, color: Color(0xFF34D399)),
                              const SizedBox(width: 6),
                              const Text(
                                'Cruzamento Automático com o Ecossistema',
                                style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            currentMatched != null
                                ? '• Nicho: ${currentMatched.niche.name} (${currentMatched.marketName})\n'
                                  '• Infraestrutura vinculada: ${matchingInfra?.name ?? "Auto-gerada via IA"}\n'
                                  '• Oferta Modelo: ${matchingOffer?.name ?? "Auto-gerada via IA"}\n'
                                  '• Niche Score: ${currentMatched.niche.score.totalScore > 0 ? "${currentMatched.niche.score.totalScore}/50" : "Auto-calculado"}'
                                : '• O gerador criará as 19 seções AI-First com inteligência estratégica, mecanismo único e modelagem de R\$ 100K/mês para este nicho.',
                            style: const TextStyle(color: kAlnTextSec, fontSize: 11, height: 1.5),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                child: const Text('Cancelar', style: TextStyle(color: Colors.white60)),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kAlnPrimary,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.bolt_rounded, size: 18, color: Colors.white),
                label: const Text(
                  'Gerar Playbook Completo',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                ),
                onPressed: () {
                  final finalName = customNameController.text.trim().isNotEmpty
                      ? customNameController.text.trim()
                      : (currentMatched?.niche.name ?? 'Novo Nicho');
                  Navigator.of(ctx).pop();
                  _gerarESalvarPlaybook(
                    nomeNicho: finalName,
                    niche: currentMatched?.niche,
                    infra: matchingInfra,
                    offer: matchingOffer,
                    marketName: currentMatched?.marketName,
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final marketsAsync = ref.watch(businessMarketsProvider);
    final businessAsync = ref.watch(businessProvider);

    // Extrai todos os nichos de todos os mercados do sistema
    final marketsData = marketsAsync.valueOrNull;
    final marketRows = marketsData != null
        ? companyRows(marketsData['markets'])
        : <CompanyRow>[];

    final systemNiches = <({MarketNiche niche, String marketName, String marketId})>[];
    final seenNicheIds = <String>{};
    for (final m in marketRows) {
      final marketName = '${m['name'] ?? ''}'.trim();
      final marketId = '${m['id'] ?? ''}'.trim();
      final details = m['details'] is Map ? (m['details'] as Map) : const {};
      final structured = MarketStructuredData.fromDetails(details);
      for (final n in structured.niches) {
        if (n.name.trim().isNotEmpty && seenNicheIds.add(n.id)) {
          systemNiches.add((niche: n, marketName: marketName, marketId: marketId));
        }
      }
    }

    final initialId = widget.initialNicheId;
    if (_selectedPlaybook == null && initialId != null && systemNiches.isNotEmpty) {
      final match = systemNiches.where((i) =>
        i.niche.id == initialId ||
        i.niche.name.toLowerCase().trim() == initialId.toLowerCase().trim()
      ).firstOrNull;
      if (match != null) {
        final biz = businessAsync.valueOrNull;
        BizInfra? matchingInfra;
        BizOffer? matchingOffer;
        BizBrand? matchingBrand;
        if (biz != null) {
          for (final i in biz.infrastructures) {
            if (match.niche.infrastructureIds.contains(i.id) ||
                (i.foundation.niche.trim().isNotEmpty && i.foundation.niche.toLowerCase() == match.niche.name.toLowerCase()) ||
                i.name.toLowerCase().contains(match.niche.name.toLowerCase())) {
              matchingInfra = i;
              break;
            }
          }
          for (final o in biz.offers) {
            if (o.offerTarget.toLowerCase().contains(match.niche.name.toLowerCase()) ||
                (matchingInfra != null && o.infrastructureId == matchingInfra.id) ||
                (o.marketId != null && o.marketId!.isNotEmpty && o.marketId == match.marketId)) {
              matchingOffer = o;
              break;
            }
          }
          if (matchingInfra != null) {
            for (final b in biz.brands) {
              if (b.infrastructureId == matchingInfra.id) {
                matchingBrand = b;
                break;
              }
            }
          }
          matchingBrand ??= biz.brands.isNotEmpty ? biz.brands.first : null;
        }
        final generated = PlaybookData.gerarParaNicho(
          nomeNicho: match.niche.name,
          niche: match.niche,
          infra: matchingInfra,
          offer: matchingOffer,
          brand: matchingBrand,
          allBrands: biz?.brands,
          marketName: match.marketName,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _selectedPlaybook != null) return;
          setState(() {
            _selectedPlaybook = generated;
            _selectedNicheId = match.niche.id;
            if (!_savedPlaybooks.any((p) => p.nomeNicho.toLowerCase().trim() == generated.nomeNicho.toLowerCase().trim())) {
              _savedPlaybooks.insert(0, generated);
              _persistirPlaybooks(_savedPlaybooks);
            }
          });
        });
      }
    }

    if (_selectedPlaybook != null) {
      return _buildPlaybookDetailView(_selectedPlaybook!, systemNiches, businessAsync);
    }

    return _buildPlaybooksCardsView(systemNiches, businessAsync);
  }

  Widget _buildPlaybooksCardsView(
    List<({MarketNiche niche, String marketName, String marketId})> systemNiches,
    AsyncValue<BusinessData> businessAsync,
  ) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: const Color(0xFF16161C),
        elevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          icon: Icon(widget.embedded ? Icons.home_rounded : Icons.arrow_back, color: Colors.white),
          tooltip: widget.embedded ? 'Voltar ao Início da Infra IA' : 'Voltar',
          onPressed: () {
            if (widget.embedded) {
              context.go('/alinhamento/business?aba=9');
            } else if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              context.go('/alinhamento/business');
            }
          },
        ),
        title: Row(
          children: [
            Image.asset(
              'assets/icons/playbook.png',
              width: 24,
              height: 24,
              errorBuilder: (context, error, stackTrace) => const Icon(Icons.auto_stories_rounded, color: kAlnPrimary, size: 22),
            ),
            const SizedBox(width: 10),
            const Text(
              'Playbooks AI-First',
              style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: kAlnPrimary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kAlnPrimary.withValues(alpha: 0.4)),
              ),
              child: Text(
                '${_savedPlaybooks.length} gerado${_savedPlaybooks.length != 1 ? 's' : ''}',
                style: const TextStyle(color: kAlnPrimary, fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Importar JSON',
            icon: const Icon(Icons.upload_file_rounded, color: Colors.white70),
            onPressed: _abrirModalImportarJson,
          ),
          Container(
            margin: const EdgeInsets.only(right: 16, top: 8, bottom: 8),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: kAlnPrimary,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
              label: const Text(
                'Gerar Playbook',
                style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
              ),
              onPressed: () => _abrirModalGerarPlaybook(
                systemNiches: systemNiches,
                businessAsync: businessAsync,
              ),
            ),
          ),
        ],
      ),
      body: _loadingPlaybooks
          ? const Center(child: CircularProgressIndicator(color: kAlnPrimary))
          : _savedPlaybooks.isEmpty
              ? _buildEmptyState(systemNiches, businessAsync)
              : ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    // Banner informativo moderno
                    Container(
                      padding: const EdgeInsets.all(18),
                      margin: const EdgeInsets.only(bottom: 24),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF181A26),
                            Color(0xFF13141D),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF2A2D40)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: kAlnPrimary.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.auto_stories_rounded, color: kAlnPrimary, size: 24),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Playbooks Operacionais de Nicho (19 Seções AI-First)',
                                  style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Cada playbook consolida Pesquisa de Mercado, Gap Analysis, Infraestrutura de IA, Oferta, Monetização e Blueprint para acelerar a validação e escala.',
                                  style: TextStyle(color: kAlnTextSec, fontSize: 12, height: 1.4),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Color(0xFF3E4259)),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.bolt_rounded, size: 16, color: kAlnPrimary),
                            label: const Text('Novo Playbook', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            onPressed: () => _abrirModalGerarPlaybook(
                              systemNiches: systemNiches,
                              businessAsync: businessAsync,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Grid responsivo de Cards
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth;
                        final crossAxisCount = width > 1300 ? 3 : (width > 800 ? 2 : 1);
                        final cardWidth = (width - ((crossAxisCount - 1) * 16)) / crossAxisCount;

                        return Wrap(
                          spacing: 16,
                          runSpacing: 16,
                          children: [
                            for (final playbook in _savedPlaybooks)
                              SizedBox(
                                width: cardWidth,
                                child: _buildPlaybookCard(playbook),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
    );
  }

  Widget _buildEmptyState(
    List<({MarketNiche niche, String marketName, String marketId})> systemNiches,
    AsyncValue<BusinessData> businessAsync,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: kAlnPrimary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
                border: Border.all(color: kAlnPrimary.withValues(alpha: 0.3)),
              ),
              child: const Icon(Icons.auto_stories_rounded, color: kAlnPrimary, size: 48),
            ),
            const SizedBox(height: 20),
            const Text(
              'Nenhum Playbook Gerado',
              style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const SizedBox(
              width: 450,
              child: Text(
                'Crie seu primeiro playbook estratégico com 19 seções AI-First para validar e empacotar qualquer nicho dos seus mercados.',
                textAlign: TextAlign.center,
                style: TextStyle(color: kAlnTextSec, fontSize: 13, height: 1.5),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: kAlnPrimary,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.bolt_rounded, size: 18, color: Colors.white),
              label: const Text('Gerar Primeiro Playbook', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
              onPressed: () => _abrirModalGerarPlaybook(
                systemNiches: systemNiches,
                businessAsync: businessAsync,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlaybookCard(PlaybookData d) {
    final score = d.totalNicheScore > 0 ? d.totalNicheScore : 47;
    final promessa = d.promessaResultado.isNotEmpty
        ? d.promessaResultado
        : (d.finalPromessa.isNotEmpty ? d.finalPromessa : d.mgProblemaMaisCaro);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF14151E),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF262838)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => _selectedPlaybook = d),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Topo: Tag de Mercado + Score + Menu
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: kAlnPrimary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: kAlnPrimary.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        (d.atlasMarket.isNotEmpty ? d.atlasMarket : 'GERAL').toUpperCase(),
                        style: const TextStyle(
                          color: Color(0xFFA5B4FC),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.star_rounded, size: 12, color: Color(0xFF34D399)),
                          const SizedBox(width: 4),
                          Text(
                            'Score: $score/50',
                            style: const TextStyle(
                              color: Color(0xFF34D399),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert_rounded, color: Colors.white60, size: 18),
                      color: const Color(0xFF1B1C26),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      onSelected: (val) {
                        if (val == 'pdf') {
                          PlaybookPdfService.gerarPdf(context: context, data: d);
                        } else if (val == 'json') {
                          _abrirModalVisualizarJson(d);
                        } else if (val == 'delete') {
                          _removerPlaybook(d);
                        }
                      },
                      itemBuilder: (ctx) => [
                        const PopupMenuItem(
                          value: 'pdf',
                          child: Row(
                            children: [
                              Icon(Icons.picture_as_pdf_rounded, size: 16, color: Colors.redAccent),
                              SizedBox(width: 8),
                              Text('Exportar PDF', style: TextStyle(color: Colors.white, fontSize: 12)),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'json',
                          child: Row(
                            children: [
                              Icon(Icons.code_rounded, size: 16, color: Colors.white70),
                              SizedBox(width: 8),
                              Text('Ver / Copiar JSON', style: TextStyle(color: Colors.white, fontSize: 12)),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(height: 1),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline_rounded, size: 16, color: Colors.white60),
                              SizedBox(width: 8),
                              Text('Excluir Playbook', style: TextStyle(color: Colors.white60, fontSize: 12)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Nome do Nicho
                Text(
                  d.nomeNicho,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),

                // Mecanismo Único
                Row(
                  children: [
                    const Icon(Icons.bolt_rounded, size: 14, color: kAlnPrimary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        d.nomeMecanismoFinal,
                        style: const TextStyle(
                          color: Color(0xFF818CF8),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Resumo da Promessa / Problema
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0E0E14),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF1E202C)),
                  ),
                  child: Text(
                    promessa.isNotEmpty ? promessa : 'Playbook AI-First estruturado e pronto para execução comercial.',
                    style: const TextStyle(color: kAlnTextSec, fontSize: 11, height: 1.4),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(height: 14),

                // 4 Métricas Chave
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF181924),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildMetricMini('Setup', d.kSetup.isNotEmpty ? (d.kSetup.startsWith('R') ? d.kSetup : 'R\$ ${d.kSetup}') : 'R\$ 3.500'),
                      Container(width: 1, height: 24, color: Colors.white10),
                      _buildMetricMini('MRR', d.kMrr.isNotEmpty ? (d.kMrr.startsWith('R') ? d.kMrr : 'R\$ ${d.kMrr}/mês') : 'R\$ 1.800/mês'),
                      Container(width: 1, height: 24, color: Colors.white10),
                      _buildMetricMini('Produtiz.', d.productizationPct.isNotEmpty ? d.productizationPct : '80%'),
                      Container(width: 1, height: 24, color: Colors.white10),
                      _buildMetricMini('Seções', '19/19'),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Rodapé do Card com Ações
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kAlnPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          elevation: 0,
                        ),
                        icon: const Icon(Icons.auto_stories_rounded, size: 14, color: Colors.white),
                        label: const Text(
                          'Abrir Playbook',
                          style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                        onPressed: () => setState(() => _selectedPlaybook = d),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF383A4E)),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      icon: const Icon(Icons.picture_as_pdf_rounded, size: 14, color: Colors.redAccent),
                      label: const Text(
                        'PDF',
                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      onPressed: () => PlaybookPdfService.gerarPdf(context: context, data: d),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMetricMini(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(label, style: const TextStyle(color: kAlnTextSec, fontSize: 9, fontWeight: FontWeight.w500)),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildPlaybookDetailView(
    PlaybookData d,
    List<({MarketNiche niche, String marketName, String marketId})> systemNiches,
    AsyncValue<BusinessData> businessAsync,
  ) {
    return Scaffold(
      backgroundColor: kAlnBackground,
      appBar: AppBar(
        backgroundColor: const Color(0xFF16161C),
        elevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          tooltip: 'Voltar aos Playbooks',
          onPressed: () => setState(() => _selectedPlaybook = null),
        ),
        title: Row(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => setState(() => _selectedPlaybook = null),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  children: [
                    Image.asset(
                      'assets/icons/playbook.png',
                      width: 20,
                      height: 20,
                      errorBuilder: (context, error, stackTrace) => const Icon(Icons.auto_stories_rounded, color: kAlnPrimary, size: 18),
                    ),
                    const SizedBox(width: 6),
                    const Text('Playbooks', style: TextStyle(color: kAlnTextSec, fontSize: 13)),
                    const Icon(Icons.chevron_right_rounded, size: 18, color: kAlnTextSec),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: kAlnPrimary.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: kAlnPrimary.withValues(alpha: 0.4)),
              ),
              child: const Text(
                'AI-FIRST PLAYBOOK',
                style: TextStyle(color: kAlnPrimary, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.8),
              ),
            ),
            const SizedBox(width: 8),
            if (d.hasBrandLogo) ...[
              BrandLogoWidget(logoUrl: d.brandLogoUrl, size: 28, radius: 6),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                d.nomeNicho,
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          // Alternar rapidamente entre outros playbooks já gerados
          if (_savedPlaybooks.length > 1)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF0E0E13),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: kAlnBorder),
              ),
              child: DropdownButtonHideUnderline(
                child: Builder(
                  builder: (context) {
                    final uniquePlaybooks = <PlaybookData>[];
                    final seenNames = <String>{};
                    for (final p in _savedPlaybooks) {
                      if (seenNames.add(p.nomeNicho.trim().toLowerCase())) {
                        uniquePlaybooks.add(p);
                      }
                    }
                    final currentVal = uniquePlaybooks
                        .where((p) => p.nomeNicho.trim().toLowerCase() == d.nomeNicho.trim().toLowerCase())
                        .map((p) => p.nomeNicho)
                        .firstOrNull;

                    return DropdownButton<String>(
                      value: currentVal,
                      hint: const Text('Trocar Playbook...', style: TextStyle(color: kAlnTextSec, fontSize: 11)),
                      dropdownColor: const Color(0xFF16161C),
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                      icon: const Icon(Icons.arrow_drop_down, color: kAlnPrimary, size: 18),
                      items: [
                        for (final p in uniquePlaybooks)
                          DropdownMenuItem(
                            value: p.nomeNicho,
                            child: Text(p.nomeNicho),
                          ),
                      ],
                      onChanged: (name) {
                        if (name == null) return;
                        final target = uniquePlaybooks.where((p) => p.nomeNicho == name).firstOrNull;
                        if (target != null) {
                          setState(() => _selectedPlaybook = target);
                        }
                      },
                    );
                  },
                ),
              ),
            ),

          // Botão Novo Playbook no Modal
          IconButton(
            tooltip: 'Gerar Novo Playbook',
            icon: const Icon(Icons.add_circle_outline_rounded, color: kAlnPrimary),
            onPressed: () => _abrirModalGerarPlaybook(
              systemNiches: systemNiches,
              businessAsync: businessAsync,
            ),
          ),

          // Botão Apresentação Comercial (Slides / Deck Interativo)
          Container(
            margin: const EdgeInsets.only(right: 8, top: 8, bottom: 8),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF38BDF8),
                side: const BorderSide(color: Color(0xFF38BDF8), width: 1.2),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              icon: const Icon(Icons.slideshow_rounded, size: 16),
              label: const Text('Apresentação (Slides)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              onPressed: () {
                context.push(
                  '/alinhamento/business/apresentacao?nicheId=${d.atlasNiche}&marketId=${d.atlasMarket}',
                  extra: d,
                );
              },
            ),
          ),

          // Botão Exportar PDF
          Container(
            margin: const EdgeInsets.only(right: 14, top: 8, bottom: 8),
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: kAlnPrimary,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 15, color: Colors.white),
              label: const Text('Exportar em PDF', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
              onPressed: () => PlaybookPdfService.gerarPdf(context: context, data: d),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(44),
          child: Container(
            color: const Color(0xFF121217),
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              indicatorColor: kAlnPrimary,
              labelColor: kAlnPrimary,
              unselectedLabelColor: kAlnTextSec,
              labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              unselectedLabelStyle: const TextStyle(fontSize: 12),
              tabs: const [
                Tab(text: '01 · Pesquisa & Market Data'),
                Tab(text: '02 · Escolha & Score'),
                Tab(text: '03 · Gap Analysis'),
                Tab(text: '04 · AI Growth Infra'),
                Tab(text: '05 · Produtização'),
                Tab(text: '06 · Mecanismo Único'),
                Tab(text: '07 · Oferta'),
                Tab(text: r'08 · R$100K/mês Model'),
                Tab(text: '09 · Blueprint & Teste (19)'),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildTab01Pesquisa(d),
          _buildTab02EscolhaScore(d),
          _buildTab03GapAnalysis(d),
          _buildTab04Infra(d),
          _buildTab05Produtizacao(d),
          _buildTab06Mecanismo(d),
          _buildTab07Oferta(d),
          _buildTab08Modelo100k(d),
          _buildTab09BlueprintETeste(d),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 1: 01 PESQUISA & MARKET DATA & MONEY GAP
  // ==========================================================================
  Widget _buildTab01Pesquisa(PlaybookData d) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderBanner(
            title: '01 Pesquisa de Mercado',
            subtitle: 'Encontre mercados em que resolver um único problema possa gerar valor desproporcional.',
          ),
          const SizedBox(height: 16),

          // Card: Nicho Foco do Playbook
          _buildCard(
            overline: 'FOCO ESTRATÉGICO · NICHO SELECIONADO',
            title: 'Nicho validado: ${d.nomeNicho}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0E0E13),
                    border: Border.all(color: kAlnPrimary.withValues(alpha: 0.6)),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: kAlnPrimary.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: kAlnPrimary.withValues(alpha: 0.5)),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.verified_rounded, color: kAlnPrimary, size: 14),
                                SizedBox(width: 5),
                                Text(
                                  'NICHO ALVO VALIDADO',
                                  style: TextStyle(color: kAlnPrimary, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.8),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF16161C),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: kAlnBorder),
                            ),
                            child: Text(
                              'Score do Nicho: ${d.totalNicheScore}/50',
                              style: const TextStyle(color: kAlnPrimary, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (d.hasBrandLogo) ...[
                        Row(
                          children: [
                            BrandLogoWidget(logoUrl: d.brandLogoUrl, size: 44, radius: 10),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    d.nomeMecanismoFinal,
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                                  ),
                                  Text(
                                    d.brandName.isNotEmpty ? 'Marca: ${d.brandName}' : 'Identidade Visual & Mecanismo Conectado',
                                    style: const TextStyle(color: Color(0xFF93C5FD), fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                      Text(
                        d.nomeNicho,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        d.icpDetalhado.isNotEmpty ? d.icpDetalhado : 'Empresas e prestadores de serviços de ${d.nomeNicho} com alto volume de atendimentos e orçamentos represados no WhatsApp.',
                        style: const TextStyle(fontSize: 12, color: kAlnTextSec, height: 1.4),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF16161C),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: kAlnBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.filter_alt_outlined, size: 14, color: kAlnPrimary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Filtro AI-First aprovado: ${d.nomeNicho} possui demanda constante, ticket atraente e alta perda de receita em processos manuais.',
                          style: const TextStyle(fontSize: 11, color: kAlnTextSec, fontStyle: FontStyle.italic),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // B · Market Data Tabela Focada no Nicho Único
          _buildSectionTag('B · MARKET DATA DO NICHO (${d.nomeNicho.toUpperCase()})'),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF16161C),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: kAlnBorder),
            ),
            child: Table(
              border: TableBorder.all(color: kAlnBorder.withValues(alpha: 0.6), width: 0.5),
              children: [
                _buildTableRow(['CRITÉRIO DE MERCADO', 'DADOS CONSOLIDADOS (${d.nomeNicho})', 'DIAGNÓSTICO E VIABILIDADE'], isHeader: true),
                _buildTableRow(['Nº de empresas na região', d.mdNumEmpresas, 'Alta densidade de estabelecimentos locais']),
                _buildTableRow(['Crescimento do mercado', d.mdCrescimento, 'Setor em contínua expansão']),
                _buildTableRow(['Receita média anual', d.mdReceitaMedia, 'Poder financeiro para absorver tecnologia']),
                _buildTableRow(['Ticket médio / AOV', d.mdTicketMedio, 'Alto retorno em cada fechamento adicional']),
                _buildTableRow(['LTV estimado do cliente', d.mdLtv, 'Forte potencial de retenção e recorrência']),
                _buildTableRow(['Facilidade de prospecção', '${d.mdFacilidadeEncontrar} / 5', 'Canais diretos e acessíveis (WhatsApp / Maps)']),
                _buildTableRow(['Facilidade de gerar reuniões', '${d.mdFacilidadeReunioes} / 5', 'Alta dor e urgência do proprietário']),
                _buildTableRow(['Potencial econômico geral', '${d.mdPotencialEconomico} / 5', r'Aprovado para escala e modelo R$ 100K/mês']),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // C · Money Gap
          _buildSectionTag('C · MONEY GAP'),
          const Text(
            'Agora use o candidato que mais se destacou no Market Data e investigue onde esse mercado perde dinheiro.',
            style: TextStyle(color: kAlnTextSec, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    _buildFieldCard('Onde o dinheiro está sendo perdido?', d.mgOndeDinheiroPerdido),
                    _buildFieldCard('Como essas empresas geram clientes hoje?', d.mgComoGeramClientes),
                    _buildFieldCard('Onde existe perda de oportunidade?', d.mgPerdaOportunidade),
                    _buildFieldCard('O que ainda depende de processos manuais?', d.mgProcessosManuais),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    _buildFieldCard('Onde leads, vendas ou receita escapam?', d.mgOndeLeadsEscapam),
                    _buildFieldCard('Qual problema aparece repetidamente?', d.mgProblemaRepetido),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: kAlnPrimary.withValues(alpha: 0.12),
                        border: Border.all(color: kAlnPrimary.withValues(alpha: 0.5)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Qual desses problemas parece mais caro para o negócio?',
                            style: TextStyle(color: kAlnPrimary, fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(d.mgProblemaMaisCaro, style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.4)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 2: 02 ESCOLHA DO NICHO & SCORE
  // ==========================================================================
  Widget _buildTab02EscolhaScore(PlaybookData d) {
    final criterios = [
      {'nome': 'Mercado grande', 'valor': d.scMercadoGrande},
      {'nome': 'Mercado crescendo', 'valor': d.scMercadoCrescendo},
      {'nome': 'Capacidade financeira', 'valor': d.scCapacidadeFinanceira},
      {'nome': 'Dor frequente', 'valor': d.scDorFrequente},
      {'nome': 'Dor financeiramente relevante', 'valor': d.scDorRelevante},
      {'nome': 'Fácil de encontrar empresas', 'valor': d.scFacilEncontrar},
      {'nome': 'Fácil de gerar reuniões', 'valor': d.scFacilReunioes},
      {'nome': 'Valor gerado é mensurável', 'valor': d.scValorMensuravel},
      {'nome': 'IA consegue fechar o gap', 'valor': d.scIaFechaGap},
      {'nome': 'Potencial de recorrência', 'valor': d.scPotencialRecorrencia},
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderBanner(
            title: '02 Escolha do Nicho',
            subtitle: 'Não escolha pelo que parece interessante. Escolha pela combinação de oportunidade, dor e economics.',
          ),
          const SizedBox(height: 16),

          // Card: O desenho da sua avaliação
          _buildCard(
            overline: 'TRANSFORME INTUIÇÃO EM CRITÉRIO.',
            title: 'O desenho da sua avaliação',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Tamanho · Crescimento · Capacidade · Frequência · Impacto\nAcesso · Reuniões · Medição · Aderência IA · Recorrência',
                    style: TextStyle(color: kAlnTextSec, fontSize: 12, height: 1.5),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0E0E13),
                    border: Border.all(color: kAlnPrimary),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      const Text('SEU NICHO', style: TextStyle(fontSize: 10, color: kAlnTextSec)),
                      Text(d.nomeNicho, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white)),
                      const SizedBox(height: 4),
                      Text('${d.totalNicheScore}/50', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: kAlnPrimary)),
                      const Text('10 de 10 critérios avaliados', style: TextStyle(fontSize: 9, color: kAlnTextSec)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // A · Niche Score 1 a 5
          _buildSectionTag('A · NICHE SCORE — AVALIE CADA CRITÉRIO DE 1 A 5'),
          for (final c in criterios)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF16161C),
                border: Border.all(color: kAlnBorder),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(c['nome'] as String, style: const TextStyle(color: Colors.white, fontSize: 13)),
                  Row(
                    children: [
                      for (int n = 1; n <= 5; n++)
                        Container(
                          margin: const EdgeInsets.only(left: 6),
                          width: 28,
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: (c['valor'] as int) == n ? kAlnPrimary : const Color(0xFF0E0E13),
                            border: Border.all(color: (c['valor'] as int) == n ? kAlnPrimary : kAlnBorder),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '$n',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: (c['valor'] as int) == n ? Colors.white : kAlnTextSec,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),

          // B · Decisão
          _buildSectionTag('B · DECISÃO'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    _buildFieldCard('Nicho escolhido', d.nomeNicho),
                    _buildFieldCard('Por que este mercado?', d.porQueEsteMercado),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    _buildFieldCard('ICP — quem exatamente compra dentro desse nicho?', d.icpDetalhado),
                    _buildFieldCard('Por que agora?', d.porQueAgora),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Card The Niche Rule
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFF16161C),
              border: Border.all(color: kAlnPrimary.withValues(alpha: 0.6)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Column(
              children: [
                Text('◆ THE NICHE RULE', style: TextStyle(color: kAlnPrimary, fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                SizedBox(height: 8),
                Text(
                  'DEMANDA × DOR × CAPACIDADE DE PAGAMENTO × FACILIDADE DE AQUISIÇÃO × POTENCIAL DE VALOR',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 0.8),
                ),
                SizedBox(height: 6),
                Text(
                  'O melhor nicho não é necessariamente o mais popular. É aquele em que essas variáveis se alinham melhor.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: kAlnTextSec, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 3: 03 GAP ANALYSIS
  // ==========================================================================
  Widget _buildTab03GapAnalysis(PlaybookData d) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderBanner(
            title: '03 Gap Analysis',
            subtitle: 'Antes de construir a solução, entenda profundamente o que precisa ser corrigido.',
          ),
          const SizedBox(height: 16),

          // Card: Do problema à consequência (3 blocos)
          _buildCard(
            overline: 'ENCONTRE A ORIGEM DA PERDA.',
            title: 'Do problema à consequência',
            child: Row(
              children: [
                _buildFlowBox('◎ O PROBLEMA', d.gapProblema, kAlnPrimary),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Icon(Icons.arrow_forward, color: kAlnTextSec, size: 20)),
                _buildFlowBox('⌁ EFEITO IMEDIATO', d.chainOrdem1, const Color(0xFF8B5CF6)),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Icon(Icons.arrow_forward, color: kAlnTextSec, size: 20)),
                _buildFlowBox('↘ CONSEQUÊNCIA FINAL', d.chainOrdem3, Colors.redAccent),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    _buildSectionTag('A · PROBLEMA Nº 1'),
                    _buildFieldCard('Qual problema vamos atacar?', d.gapProblema),
                    _buildFieldCard('Em que momento da jornada ele acontece?', d.gapMomento),
                    _buildFieldCard('O que a empresa perde quando isso acontece?', d.gapPerda),
                    _buildFieldCard('Como o mercado tenta resolver isso hoje?', d.gapTentativaAtual),
                    _buildFieldCard('Por que o processo atual é insuficiente?', d.gapPorQueInsuficiente),

                    const SizedBox(height: 12),
                    _buildSectionTag('C · CONSEQUENCE CHAIN'),
                    _buildFieldCard('1ª ORDEM: O que acontece imediatamente?', d.chainOrdem1),
                    const Center(child: Icon(Icons.arrow_downward, color: kAlnTextSec, size: 16)),
                    _buildFieldCard('2ª ORDEM: O que esse problema passa a causar?', d.chainOrdem2),
                    const Center(child: Icon(Icons.arrow_downward, color: kAlnTextSec, size: 16)),
                    _buildFieldCard('3ª ORDEM: Qual é a consequência final para o negócio?', d.chainOrdem3),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    _buildSectionTag('B · THE OLD WAY'),
                    _buildFieldCard('Método atual — o que fazem hoje?', d.oldWayMetodo),
                    _buildFieldCard('Ineficiência — por que isso não funciona bem?', d.oldWayIneficiencia),
                    _buildFieldCard('Impacto financeiro — onde aparece a perda?', d.oldWayImpactoFinanceiro),

                    const SizedBox(height: 12),
                    _buildSectionTag('D · PROVA'),
                    _buildFieldCard('Dado / benchmark', d.proofDadoBenchmark),
                    _buildFieldCard('Caso / exemplo', d.proofCasoExemplo),
                    _buildFieldCard('Evidência encontrada no mercado', d.proofEvidenciaMercado),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 4: 04 AI GROWTH INFRASTRUCTURE
  // ==========================================================================
  Widget _buildTab04Infra(PlaybookData d) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderBanner(
            title: '04 AI Growth Infrastructure',
            subtitle: 'Converta o gap em uma infraestrutura que produza um resultado de negócio.',
          ),
          const SizedBox(height: 16),

          // 5 etapas da visão
          _buildCard(
            overline: 'FAÇA O RESULTADO APARECER NO FLUXO.',
            title: 'Sua infraestrutura em uma visão',
            child: Row(
              children: [
                _buildFlowBox('◎ ENTRADA', d.tfInput, kAlnPrimary),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.arrow_forward, color: kAlnTextSec, size: 16)),
                _buildFlowBox('✧ INTELIGÊNCIA', d.tfIntelligence, const Color(0xFF6366F1)),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.arrow_forward, color: kAlnTextSec, size: 16)),
                _buildFlowBox('⌁ AUTOMAÇÃO', d.tfAutomation, const Color(0xFF8B5CF6)),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.arrow_forward, color: kAlnTextSec, size: 16)),
                _buildFlowBox('↗ AÇÃO', d.tfAction, const Color(0xFFA855F7)),
                const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Icon(Icons.arrow_forward, color: kAlnTextSec, size: 16)),
                _buildFlowBox('◇ RESULTADO', d.tfOutput, Colors.greenAccent),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Transformation Flow 5 colunas
          _buildSectionTag('A · TRANSFORMATION FLOW'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildFlowColumnUI('INPUT', 'O que entra no sistema?', d.tfInput),
              const SizedBox(width: 8),
              _buildFlowColumnUI('INTELLIGENCE', 'O que a IA decide?', d.tfIntelligence),
              const SizedBox(width: 8),
              _buildFlowColumnUI('AUTOMATION', 'O que roda automático?', d.tfAutomation),
              const SizedBox(width: 8),
              _buildFlowColumnUI('ACTION', 'Qual ação é executada?', d.tfAction),
              const SizedBox(width: 8),
              _buildFlowColumnUI('OUTPUT', 'Qual resultado de negócio?', d.tfOutput),
            ],
          ),
          const SizedBox(height: 20),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  children: [
                    _buildSectionTag('B · AI USE CASE'),
                    _buildFieldCard('Qual é o papel específico da IA? Qual gargalo ela elimina?', d.aiPapelEspecifico),
                    _buildFieldCard('Qual ação antes manual passa a ser automatizada?', d.aiAcaoAutomatizada),
                    _buildFieldCard('Por que esse mecanismo é superior ao processo atual?', d.aiPorQueSuperior),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionTag('C · TECH STACK'),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF16161C),
                        border: Border.all(color: kAlnBorder),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          _buildCheckTileUI('CRM / System of Record', d.tsCrm, subtitle: d.tsCrmDesc),
                          _buildCheckTileUI('AI / Agent', d.tsAiAgent, subtitle: d.tsAiAgentDesc),
                          _buildCheckTileUI('Automation', d.tsAutomation, subtitle: d.tsAutomationDesc),
                          _buildCheckTileUI('Data / Knowledge', d.tsDataKnowledge, subtitle: d.tsDataKnowledgeDesc),
                          _buildCheckTileUI('Integrations', d.tsIntegrations, subtitle: d.tsIntegrationsDesc),
                          _buildCheckTileUI('Reporting', d.tsReporting, subtitle: d.tsReportingDesc),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 5: 05 PRODUTIZAÇÃO
  // ==========================================================================
  Widget _buildTab05Produtizacao(PlaybookData d) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderBanner(
            title: '05 Produtização',
            subtitle: 'Build once. Deploy many. Comunica escala — não velocidade.',
          ),
          const SizedBox(height: 16),

          _buildCard(
            overline: 'CONSTRUA A BASE. ADAPTE O CONTEXTO.',
            title: 'Um sistema, diferentes clientes',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ESTRUTURA REUTILIZÁVEL: 10 componentes escolhidos', style: TextStyle(color: kAlnPrimary, fontSize: 13, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                const Text('Estrutura do CRM · Workflows · Automações · Prompt Master · AI Agent · Knowledge Base · Templates · Integrações-base · Dashboard / Reporting · SOPs / Checklists', style: TextStyle(color: kAlnTextSec, fontSize: 11)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _buildVarBox('VARIÁVEL 01', d.cvVariavel1),
                    const SizedBox(width: 8),
                    _buildVarBox('VARIÁVEL 02', d.cvVariavel2),
                    const SizedBox(width: 8),
                    _buildVarBox('VARIÁVEL 03', d.cvVariavel3),
                    const SizedBox(width: 8),
                    _buildVarBox('VARIÁVEL 04', d.cvVariavel4),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionTag('A · CORE ASSETS — O QUE SERÁ CONSTRUÍDO UMA ÚNICA VEZ?'),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF16161C),
                        border: Border.all(color: kAlnBorder),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          _buildCheckTileUI('Estrutura do CRM', d.caCrmStructure),
                          _buildCheckTileUI('Workflows', d.caWorkflows),
                          _buildCheckTileUI('Automações', d.caAutomations),
                          _buildCheckTileUI('Prompt Master', d.caPromptMaster),
                          _buildCheckTileUI('AI Agent', d.caAiAgent),
                          _buildCheckTileUI('Knowledge Base', d.caKnowledgeBase),
                          _buildCheckTileUI('Templates', d.caTemplates),
                          _buildCheckTileUI('Integrações-base', d.caBaseIntegrations),
                          _buildCheckTileUI('Dashboard / Reporting', d.caDashboardReporting),
                          _buildCheckTileUI('SOPs / Checklists', d.caSopsChecklists),
                          if (d.caOutro.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            _buildFieldCard('Outro', d.caOutro),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 2,
                child: Column(
                  children: [
                    _buildSectionTag('B · CLIENT VARIABLES'),
                    _buildFieldCard('01', d.cvVariavel1),
                    _buildFieldCard('02', d.cvVariavel2),
                    _buildFieldCard('03', d.cvVariavel3),
                    _buildFieldCard('04', d.cvVariavel4),

                    const SizedBox(height: 12),
                    _buildSectionTag('C · DEPLOYMENT LOGIC'),
                    _buildStepRow('01', 'Duplicar a estrutura-base'),
                    _buildStepRow('02', 'Inserir dados e contexto do cliente'),
                    _buildStepRow('03', 'Conectar contas e fontes de dados'),
                    _buildStepRow('04', 'Configurar variáveis específicas'),
                    _buildStepRow('05', 'Validar o funcionamento'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          _buildSectionTag('PRODUCTIZATION TEST — QUANTO PODE SER PADRONIZADO?'),
          Row(
            children: [
              for (final p in ['20%', '40%', '60%', '80%', '90%+'])
                Container(
                  margin: const EdgeInsets.only(right: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: d.productizationPct.contains(p.replaceAll('%', '').replaceAll('+', '')) ? kAlnPrimary : const Color(0xFF16161C),
                    border: Border.all(color: d.productizationPct.contains(p.replaceAll('%', '').replaceAll('+', '')) ? kAlnPrimary : kAlnBorder),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    p,
                    style: TextStyle(
                      color: d.productizationPct.contains(p.replaceAll('%', '').replaceAll('+', '')) ? Colors.white : kAlnTextSec,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _buildFieldCard('O que ainda impede essa infraestrutura de ser altamente replicável?', d.productizationImpediments),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 6: 06 MECANISMO ÚNICO
  // ==========================================================================
  Widget _buildTab06Mecanismo(PlaybookData d) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderBanner(
            title: '06 Mecanismo Único',
            subtitle: 'Não venda ferramentas. Dê uma identidade própria à transformação.',
          ),
          const SizedBox(height: 16),

          _buildCard(
            overline: 'DÊ NOME À TRANSFORMAÇÃO.',
            title: 'A identidade da sua solução',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('SEU MECANISMO', style: TextStyle(fontSize: 10, color: kAlnTextSec)),
                Text(d.nomeMecanismoFinal, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: kAlnPrimary)),
                const SizedBox(height: 4),
                Text('${d.oneLinerInput} → ${d.oneLinerResultado}', style: const TextStyle(fontSize: 13, color: Colors.white)),
                const SizedBox(height: 6),
                const Text('O nome ganha força quando explica como você produz o resultado.', style: TextStyle(fontSize: 11, color: kAlnTextSec)),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Column(
                  children: [
                    _buildSectionTag('A · NAME THE MECHANISM'),
                    _buildFieldCard('01', d.nomeMec1),
                    _buildFieldCard('02', d.nomeMec2),
                    _buildFieldCard('03', d.nomeMec3),
                    _buildFieldCard('04', d.nomeMec4),
                    _buildFieldCard('05', d.nomeMec5),

                    const SizedBox(height: 10),
                    _buildSectionTag('B · NOME ESCOLHIDO'),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: kAlnPrimary.withValues(alpha: 0.15),
                        border: Border.all(color: kAlnPrimary),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.nomeMecanismoFinal, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: kAlnPrimary)),
                          const SizedBox(height: 4),
                          const Text('SYSTEM · ENGINE · PROTOCOL · OS · METHOD · FRAMEWORK', style: TextStyle(fontSize: 9, color: kAlnTextSec, letterSpacing: 0.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 3,
                child: Column(
                  children: [
                    _buildSectionTag('C · WHY IT\'S DIFFERENT'),
                    _buildFieldCard('O que existe de novo nessa abordagem?', d.whyDiffNovo),
                    _buildFieldCard('O que torna a solução difícil de comparar diretamente?', d.whyDiffDificilComparar),
                    _buildFieldCard('Por que o cliente compraria isso em vez de "uma automação"?', d.whyDiffPorQueComprar),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          _buildSectionTag('D · ONE-LINER — COMO O MECANISMO FUNCIONA?'),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF16161C),
              border: Border.all(color: kAlnBorder),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'O ${d.oneLinerMecanismo} utiliza ${d.oneLinerOQue} para transformar ${d.oneLinerInput} em ${d.oneLinerResultado}, sem depender de ${d.oneLinerMetodoAntigo}',
              style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 7: 07 OFERTA
  // ==========================================================================
  Widget _buildTab07Oferta(PlaybookData d) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderBanner(
            title: '07 Oferta',
            subtitle: 'Transforme a infraestrutura em uma proposta de valor premium.',
          ),
          const SizedBox(height: 16),

          _buildCard(
            overline: 'TORNE O VALOR FÁCIL DE ENTENDER.',
            title: 'Sua oferta começa a tomar forma',
            child: Row(
              children: [
                _buildFlowBox('PARA QUEM', d.promessaNicho, kAlnPrimary),
                const SizedBox(width: 10),
                _buildFlowBox('QUAL RESULTADO', d.promessaResultado, const Color(0xFF8B5CF6)),
                const SizedBox(width: 10),
                _buildFlowBox('POR QUAL MECANISMO', d.promessaMecanismo, const Color(0xFFA855F7)),
              ],
            ),
          ),
          const SizedBox(height: 20),

          _buildSectionTag('A · THE PROMISE'),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF16161C),
              border: Border.all(color: kAlnBorder),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Nós ajudamos ${d.promessaNicho} a ${d.promessaResultado} por meio do ${d.promessaMecanismo} sem depender de ${d.promessaMetodoAntigo}',
              style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
            ),
          ),
          const SizedBox(height: 20),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    _buildSectionTag('B · VALUE EQUATION'),
                    _buildFieldCard('Problema que eliminamos', d.valueProblema),
                    _buildFieldCard('Resultado que criamos', d.valueResultado),
                    _buildFieldCard('Impacto financeiro potencial', d.valueImpactoFinanceiro),
                    _buildFieldCard('Por que isso importa agora?', d.valuePorQueAgora),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    _buildSectionTag('C · WHAT THEY GET — ENTREGÁVEIS PRINCIPAIS'),
                    _buildFieldCard('01', d.wgDeliverable1),
                    _buildFieldCard('02', d.wgDeliverable2),
                    _buildFieldCard('03', d.wgDeliverable3),
                    _buildFieldCard('04', d.wgDeliverable4),
                    _buildFieldCard('05', d.wgDeliverable5),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          _buildSectionTag('D · MONETIZATION'),
          Row(
            children: [
              _buildMonBox('Setup / Release Fee', d.monSetupFee),
              const SizedBox(width: 8),
              _buildMonBox('Management / Retainer', d.monRetainer),
              const SizedBox(width: 8),
              _buildMonBox('Custo de Fulfillment', d.monFulfillmentCost),
              const SizedBox(width: 8),
              _buildMonBox('Margem Bruta Estimada', d.monGrossMargin),
              const SizedBox(width: 8),
              _buildMonBox('CAC-alvo', d.monTargetCac),
            ],
          ),
          const SizedBox(height: 20),

          _buildSectionTag('💎 MODELOS DE ENTREGA & PLANOS (DIY / DWY / DFY)'),
          _buildPlansCard(d),
          const SizedBox(height: 20),

          _buildSectionTag('E · ROI LOGIC'),
          _buildFieldCard('Quantos clientes/resultados o cliente precisa gerar para recuperar o investimento?', d.roiBreakeven),
          _buildFieldCard('Quanto vale um novo cliente para ele?', d.roiNewClientValue),
          _buildFieldCard('Quanto vale o problema que estamos resolvendo?', d.roiProblemValue),
          _buildFieldCard('Por que o investimento é economicamente óbvio?', d.roiWhyObvious),
        ],
      ),
    );
  }

  Widget _buildPlansCard(PlaybookData d) {
    final plans = d.plans;
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;
        final cards = plans.map((p) {
          final model = '${p['model'] ?? 'DIY'}'.toUpperCase();
          String capText(String text) {
            final t = text.trim();
            if (t.isEmpty) return t;
            if (t.startsWith('mplementação')) return 'I$t';
            return '${t[0].toUpperCase()}${t.substring(1)}';
          }

          final name = capText('${p['name'] ?? ''}');
          final headline = capText('${p['headline'] ?? ''}');
          final setup = (p['setup_price'] as num?)?.toDouble() ?? 0.0;
          final monthly = (p['monthly_price'] as num?)?.toDouble() ?? 0.0;
          final bullets = (p['bullets'] as List? ?? const []).map((b) => capText('$b')).toList();

          final Color badgeColor = model == 'DFY'
              ? const Color(0xFF34D399)
              : (model == 'DWY' ? const Color(0xFF818CF8) : const Color(0xFF22D3EE));

          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF16161C),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: model == 'DFY' ? badgeColor.withValues(alpha: 0.5) : kAlnBorder,
                width: model == 'DFY' ? 1.4 : 1.0,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        model,
                        style: TextStyle(color: badgeColor, fontSize: 11, fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (model == 'DFY')
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF34D399).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text('RECOMENDADO', style: TextStyle(color: Color(0xFF34D399), fontSize: 9.5, fontWeight: FontWeight.bold)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(name, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.bold)),
                if (headline.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(headline, style: const TextStyle(color: kAlnTextSec, fontSize: 11, height: 1.3)),
                ],
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('SETUP', style: TextStyle(color: kAlnTextSec, fontSize: 9, fontWeight: FontWeight.bold)),
                            Text('R\$ ${setup.toStringAsFixed(0)}', style: TextStyle(color: badgeColor, fontSize: 13, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 24, color: kAlnBorder),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('MENSAL', style: TextStyle(color: kAlnTextSec, fontSize: 9, fontWeight: FontWeight.bold)),
                            Text('R\$ ${monthly.toStringAsFixed(0)}/mês', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (bullets.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  for (final bullet in bullets)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.check_rounded, size: 13, color: badgeColor),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(bullet, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          );
        }).toList();

        if (isWide && cards.length <= 3) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final c in cards)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: c,
                  ),
                ),
            ],
          );
        }

        return Column(
          children: [
            for (final c in cards)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: c,
              ),
          ],
        );
      },
    );
  }

  // ==========================================================================
  // TAB 8: 08 THE R$100K/MÊS MODEL
  // ==========================================================================
  Widget _buildTab08Modelo100k(PlaybookData d) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderBanner(
            title: '08 The R\$100K/Mês Model',
            subtitle: 'Desenhe a matemática do seu negócio AI-First. O R\$100K deixa de ser aspiração e vira conta.',
          ),
          const SizedBox(height: 16),

          _buildCard(
            overline: 'UMA META PRECISA DE UMA CONTA.',
            title: 'A composição da sua receita',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('RECEITA NO CENÁRIO', style: TextStyle(fontSize: 10, color: kAlnTextSec)),
                        Text(
                          'R\$ ${d.totalReceitaCenario.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}',
                          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: kAlnPrimary),
                        ),
                        const Text('por mês · antes dos custos', style: TextStyle(fontSize: 11, color: kAlnTextSec)),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text('META DO PLAYBOOK', style: TextStyle(fontSize: 10, color: kAlnTextSec)),
                        const Text('R\$ 100 mil / mês', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                        Text('${d.pctMeta100k.toStringAsFixed(0)}% da meta no cenário', style: const TextStyle(fontSize: 11, color: kAlnPrimary)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Barra bipartida
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Row(
                    children: [
                      Expanded(
                        flex: (d.totalSetupCenario / (d.totalReceitaCenario > 0 ? d.totalReceitaCenario : 1) * 100).toInt(),
                        child: Container(
                          height: 28,
                          color: kAlnPrimary,
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            'Implantação R\$ ${d.totalSetupCenario.toStringAsFixed(0)}',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      Expanded(
                        flex: (d.totalMrrCenario / (d.totalReceitaCenario > 0 ? d.totalReceitaCenario : 1) * 100).toInt(),
                        child: Container(
                          height: 28,
                          color: const Color(0xFF7C3AED),
                          alignment: Alignment.centerLeft,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            'Recorrência R\$ ${d.totalMrrCenario.toStringAsFixed(0)}',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Text('O cenário acompanha os valores de setup, mensalidade e clientes.', style: TextStyle(fontSize: 11, color: kAlnTextSec)),
              ],
            ),
          ),
          const SizedBox(height: 20),

          Row(
            children: [
              _buildStatBoxUI('SETUP MÉDIO POR CLIENTE', d.kSetup),
              const SizedBox(width: 12),
              _buildStatBoxUI('MRR MÉDIO POR CLIENTE', d.kMrr),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildStatBoxUI('NOVOS CLIENTES / MÊS', d.kNovosClientes),
              const SizedBox(width: 12),
              _buildStatBoxUI('CLIENTES RECORRENTES', d.kRecorrentes),
            ],
          ),
          const SizedBox(height: 24),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF16161C),
              border: Border.all(color: kAlnPrimary),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${d.numNovos} novos clientes × R\$${d.numSetup.toStringAsFixed(0)} de setup = R\$${d.totalSetupCenario.toStringAsFixed(0)}',
                  style: const TextStyle(color: kAlnTextSec, fontSize: 14),
                ),
                const SizedBox(height: 6),
                Text(
                  '${d.numRecorrentes} recorrentes × R\$${d.numMrr.toStringAsFixed(0)}/mês = R\$${d.totalMrrCenario.toStringAsFixed(0)}',
                  style: const TextStyle(color: kAlnTextSec, fontSize: 14),
                ),
                const SizedBox(height: 12),
                Text(
                  'R\$${d.totalReceitaCenario.toStringAsFixed(0)} / mês',
                  style: const TextStyle(color: kAlnPrimary, fontSize: 28, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // TAB 9: 09 BLUEPRINT & TESTE DE VALIDAÇÃO (19 CHECKS)
  // ==========================================================================
  Widget _buildTab09BlueprintETeste(PlaybookData d) {
    final questions = [
      'Estou em um mercado grande o suficiente?',
      'Existe crescimento e dinheiro nesse mercado?',
      'Meu ICP tem capacidade real de pagamento?',
      'É fácil encontrar essas empresas?',
      'Consigo gerar reuniões com esse público?',
      'Resolvo um problema específico?',
      'Esse problema tem impacto financeiro?',
      'Entendi claramente o "Old Way"?',
      'Mapeei as consequências do problema?',
      'Existe evidência real da dor?',
      'Minha IA fecha um gap de negócio?',
      'O resultado pode ser mensurado?',
      'Minha infraestrutura é replicável?',
      'O mecanismo possui identidade própria?',
      'Minha solução foge da commoditização?',
      'Meu setup é justificável pelo valor criado?',
      'Existe lógica clara de ROI?',
      'Consigo explicar minha oferta em uma frase?',
      'A matemática permite chegar a R\$100K/mês?',
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeaderBanner(
            title: '◆ THE AI-FIRST BUSINESS BLUEPRINT',
            subtitle: 'Decisão final. Reúna as decisões. Enxergue o todo.',
          ),
          const SizedBox(height: 16),

          _buildCard(
            overline: 'REÚNA AS DECISÕES. ENXERGUE O TODO.',
            title: 'Seu negócio em uma página',
            child: Column(
              children: [
                Row(
                  children: [
                    _buildBpCard('◇ MERCADO', d.finalNicho),
                    const SizedBox(width: 8),
                    _buildBpCard('◇ PROBLEMA', d.finalProblema),
                    const SizedBox(width: 8),
                    _buildBpCard('◇ INFRAESTRUTURA', d.finalInfra),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _buildBpCard('◇ MECANISMO', d.finalMecanismo),
                    const SizedBox(width: 8),
                    _buildBpCard('◇ PROMESSA', d.finalPromessa),
                    const SizedBox(width: 8),
                    _buildBpCard('◇ CLIENTES', d.finalMeta),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Tabela dos 9 pilares
          Row(
            children: [
              Expanded(child: _buildFieldCard('Meu nicho', d.finalNicho)),
              const SizedBox(width: 10),
              Expanded(child: _buildFieldCard('Meu ICP', d.finalIcp)),
              const SizedBox(width: 10),
              Expanded(child: _buildFieldCard('Meu problema Nº 1', d.finalProblema)),
            ],
          ),
          Row(
            children: [
              Expanded(child: _buildFieldCard('Minha infraestrutura', d.finalInfra)),
              const SizedBox(width: 10),
              Expanded(child: _buildFieldCard('Meu mecanismo', d.finalMecanismo)),
              const SizedBox(width: 10),
              Expanded(child: _buildFieldCard('Minha promessa', d.finalPromessa)),
            ],
          ),
          Row(
            children: [
              Expanded(child: _buildFieldCard('Meu setup', 'R\$ ${d.finalSetup}')),
              const SizedBox(width: 10),
              Expanded(child: _buildFieldCard('Meu MRR', 'R\$ ${d.finalMrr}')),
              const SizedBox(width: 10),
              Expanded(child: _buildFieldCard('Meta de clientes', d.finalMeta)),
            ],
          ),
          const SizedBox(height: 16),

          // Banner: META R$ 100K/MÊS
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF16161C),
              border: Border.all(color: kAlnPrimary, width: 2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('META   ', style: TextStyle(color: kAlnTextSec, fontSize: 13, letterSpacing: 2)),
                  Text('R\$100K / MÊS', style: TextStyle(color: kAlnPrimary, fontSize: 24, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),

          // The AI-First Offer Test
          _buildHeaderBanner(
            title: '◆ The AI-First Offer Test',
            subtitle: 'Valide sua oferta antes de construir. Marque cada item honestamente.',
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    for (int i = 0; i < 10; i++)
                      _buildCheckTileUI(questions[i], d.isChecklistChecked(i)),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    for (int i = 10; i < questions.length; i++)
                      _buildCheckTileUI(questions[i], d.isChecklistChecked(i)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: kAlnPrimary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: kAlnPrimary),
            ),
            child: Text(
              '${d.totalChecklistChecked} / 19 marcados',
              style: const TextStyle(color: kAlnPrimary, fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // HELPERS VISUAIS DA TELA
  // ==========================================================================
  Widget _buildHeaderBanner({required String title, required String subtitle}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(fontSize: 12, color: kAlnTextSec)),
        ],
      ],
    );
  }

  Widget _buildSectionTag(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 6),
      child: Row(
        children: [
          Container(width: 6, height: 6, decoration: const BoxDecoration(color: kAlnPrimary, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text(text, style: const TextStyle(color: kAlnPrimary, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1)),
        ],
      ),
    );
  }

  Widget _buildCard({required String overline, required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF16161C),
        border: Border.all(color: kAlnBorder),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(overline, style: const TextStyle(fontSize: 10, color: kAlnTextSec, letterSpacing: 1)),
          const SizedBox(height: 4),
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _buildFieldCard(String label, String value) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF16161C),
        border: Border.all(color: kAlnBorder),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: kAlnTextSec, fontSize: 11, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(value.isEmpty ? '-' : value, style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.4)),
        ],
      ),
    );
  }

  TableRow _buildTableRow(List<String> cells, {bool isHeader = false}) {
    return TableRow(
      decoration: BoxDecoration(color: isHeader ? const Color(0xFF121217) : Colors.transparent),
      children: [
        for (final c in cells)
          Padding(
            padding: const EdgeInsets.all(10),
            child: Text(
              c,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isHeader ? FontWeight.bold : FontWeight.normal,
                color: isHeader ? kAlnPrimary : Colors.white,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFlowBox(String title, String content, Color accent) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFF0E0E13),
          border: Border.all(color: accent.withValues(alpha: 0.6)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(color: accent, fontSize: 10, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(
              content.isEmpty ? '-' : content,
              style: const TextStyle(color: Colors.white, fontSize: 10, height: 1.3),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFlowColumnUI(String title, String subtitle, String text) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFF16161C),
          border: Border.all(color: kAlnBorder),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(color: kAlnPrimary, fontSize: 11, fontWeight: FontWeight.bold)),
            Text(subtitle, style: const TextStyle(color: kAlnTextSec, fontSize: 9)),
            const SizedBox(height: 8),
            Text(text.isEmpty ? '-' : text, style: const TextStyle(color: Colors.white, fontSize: 10, height: 1.3)),
          ],
        ),
      ),
    );
  }

  Widget _buildCheckTileUI(String label, bool isChecked, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: subtitle != null ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Padding(
            padding: EdgeInsets.only(top: subtitle != null ? 2 : 0),
            child: Icon(
              isChecked ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
              color: isChecked ? kAlnPrimary : kAlnTextSec,
              size: 18,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                if (subtitle != null && subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(color: kAlnPrimary, fontSize: 11)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVarBox(String tag, String text) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF0E0E13),
          border: Border.all(color: kAlnBorder),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tag, style: const TextStyle(color: kAlnTextSec, fontSize: 9)),
            const SizedBox(height: 2),
            Text(text, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildStepRow(String num, String text) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFF16161C),
        border: Border.all(color: kAlnBorder),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          Text(num, style: const TextStyle(color: kAlnPrimary, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(width: 10),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildMonBox(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFF16161C),
          border: Border.all(color: kAlnBorder),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: kAlnTextSec, fontSize: 9)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildStatBoxUI(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF16161C),
          border: Border.all(color: kAlnBorder),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: kAlnTextSec, fontSize: 11)),
            const SizedBox(height: 6),
            Text(value, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _buildBpCard(String tag, String text) {
    return Expanded(
      child: Container(
        constraints: const BoxConstraints(minHeight: 80),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFF0E0E13),
          border: Border.all(color: kAlnBorder),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tag, style: const TextStyle(color: kAlnPrimary, fontSize: 10, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(text, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 10, height: 1.3)),
          ],
        ),
      ),
    );
  }
}
