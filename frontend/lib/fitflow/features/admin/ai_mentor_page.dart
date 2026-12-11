import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/touch_scale_effect.dart';

// ────────────────────────────────────────────────────────────────────
// Modelos de Dados do Mentor IA
// ────────────────────────────────────────────────────────────────────

enum MentorSpecialty {
  general('Estratégia & Gestão', CupertinoIcons.chart_bar_alt_fill, Color(0xFF10B981)),
  retention('Retenção & Churn', CupertinoIcons.arrow_2_circlepath, Color(0xFF06B6D4)),
  sales('Vendas & Aquisição', CupertinoIcons.flame_fill, Color(0xFFF59E0B)),
  finance('Finanças & Planos', CupertinoIcons.money_dollar_circle_fill, Color(0xFF8B5CF6)),
  operations('Operação & Treinadores', CupertinoIcons.person_3_fill, Color(0xFFEC4899)),
  recovery('Recuperação de Inativos', CupertinoIcons.arrow_uturn_left_circle_fill, Color(0xFF3B82F6));

  final String label;
  final IconData icon;
  final Color color;

  const MentorSpecialty(this.label, this.icon, this.color);
}

class _ChatMessage {
  final String id;
  final bool isMentor;
  final String content;
  final DateTime timestamp;
  final MentorSpecialty specialty;
  final List<String>? actionSuggestions;
  final bool isSavedToMemory;

  _ChatMessage({
    required this.id,
    required this.isMentor,
    required this.content,
    required this.timestamp,
    this.specialty = MentorSpecialty.general,
    this.actionSuggestions,
    this.isSavedToMemory = false,
  });

  _ChatMessage copyWith({
    bool? isSavedToMemory,
  }) {
    return _ChatMessage(
      id: id,
      isMentor: isMentor,
      content: content,
      timestamp: timestamp,
      specialty: specialty,
      actionSuggestions: actionSuggestions,
      isSavedToMemory: isSavedToMemory ?? this.isSavedToMemory,
    );
  }
}

class _ChatSession {
  final String id;
  final String title;
  final DateTime updatedAt;
  final MentorSpecialty specialty;
  final List<_ChatMessage> messages;

  _ChatSession({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.specialty,
    required this.messages,
  });
}

// ────────────────────────────────────────────────────────────────────
// Página de Mentor IA
// ────────────────────────────────────────────────────────────────────

class AiMentorPage extends ConsumerStatefulWidget {
  const AiMentorPage({super.key});

  @override
  ConsumerState<AiMentorPage> createState() => _AiMentorPageState();
}

class _AiMentorPageState extends ConsumerState<AiMentorPage> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();

  bool _isThinking = false;
  MentorSpecialty _selectedSpecialty = MentorSpecialty.general;
  bool _showSidebar = false;

  late List<_ChatSession> _sessions;
  late String _activeSessionId;

  // Sugestões rápidas por especialidade
  final Map<MentorSpecialty, List<String>> _promptLibrary = {
    MentorSpecialty.general: [
      'Como estruturar as metas operacionais e financeiras para os próximos 3 meses?',
      'Qual o modelo ideal de comissionamento para professores e consultores de vendas?',
      'Quais são os 5 principais indicadores (KPIs) que todo dono de academia deve monitorar semanalmente?',
      'Como preparar a academia para o período de pico do verão mantendo alta rentabilidade?',
    ],
    MentorSpecialty.retention: [
      'Como reduzir o Churn de 10% para menos de 4% com um plano de onboarding nos primeiros 30 dias?',
      'Como criar uma régua de contato para alunos que faltam 3 vezes consecutivas?',
      'Qual a estratégia de gamificação para aumentar a frequência semanal dos alunos?',
      'Como usar pesquisas de satisfação (NPS) para antecipar cancelamentos antes que aconteçam?',
    ],
    MentorSpecialty.sales: [
      'Qual o script de abordagem por WhatsApp para leads vindos do tráfego pago (Instagram)?',
      'Como treinar a equipe de recepção para contornar a objeção "achei caro"?',
      'Como estruturar uma campanha de indicação premiada (Member Get Member)?',
      'Qual a melhor estratégia para vender planos anuais sem dar descontos agressivos?',
    ],
    MentorSpecialty.finance: [
      'Como estruturar planos de recorrência no cartão de crédito sem consumir o limite do aluno?',
      'Qual deve ser a margem de lucro líquida ideal para academias e estúdios fitness?',
      'Como calcular o CAC (Custo de Aquisição) e LTV (Tempo de Permanência) da minha academia?',
      'Qual a porcentagem máxima recomendada do faturamento destinada à folha de pagamento?',
    ],
    MentorSpecialty.operations: [
      'Como otimizar os horários de vale (10h às 16h) para aumentar o ticket médio por metro quadrado?',
      'Qual a proporção recomendada de instrutores por número de alunos na sala de musculação?',
      'Como desenhar uma grade de aulas coletivas atrativa com spinning, funcional e lutas?',
      'Qual o protocolo de manutenção preventiva de esteiras e musculação para evitar quebras?',
    ],
    MentorSpecialty.recovery: [
      'Crie um script humanizado de WhatsApp para reativar alunos sumidos há mais de 30 dias.',
      'Qual a melhor oferta irresistível para resgatar ex-alunos que cancelaram no último semestre?',
      'Como fazer uma ação relâmpago de "Semana do Retorno" com isenção de matrícula?',
      'Como identificar o motivo real do cancelamento para ajustar a operação?',
    ],
  };

  @override
  void initState() {
    super.initState();
    _initDefaultSessions();
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _initDefaultSessions() {
    final now = DateTime.now();

    final initialMessages = [
      _ChatMessage(
        id: 'msg_welcome',
        isMentor: true,
        specialty: MentorSpecialty.general,
        timestamp: now.subtract(const Duration(minutes: 5)),
        content: '''Olá! Sou o seu **Mentor Estratégico FitFlow**. 🏋️‍♂️

Estou aqui para acelerar o crescimento, a rentabilidade e a retenção da sua academia. Domino:
• **Retenção & Onboarding**: Redução drástica de churn e aumento de LTV.
• **Vendas & Scripts**: Abordagens de WhatsApp, balcão e recuperação de ex-alunos.
• **Engenharia de Preços**: Recorrência inteligente, planos anuais e margens saudáveis.
• **Operação & Liderança**: Grade de aulas, ocupação de horários e gestão de instrutores.

Selecione um tópico rápido acima ou me envie uma pergunta direta sobre o desafio atual do seu negócio.''',
        actionSuggestions: [
          'Reduzir Churn nos primeiros 30 dias',
          'Script para leads do WhatsApp',
          'Estruturar plano de recorrência',
          'Otimizar horários ociosos (10h às 16h)',
        ],
      ),
    ];

    _sessions = [
      _ChatSession(
        id: 'sess_1',
        title: 'Mentoria & Estratégia Geral',
        updatedAt: now,
        specialty: MentorSpecialty.general,
        messages: initialMessages,
      ),
      _ChatSession(
        id: 'sess_2',
        title: 'Campanha de Reativação WhatsApp',
        updatedAt: now.subtract(const Duration(days: 1)),
        specialty: MentorSpecialty.recovery,
        messages: [
          _ChatMessage(
            id: 'm_old_1',
            isMentor: false,
            specialty: MentorSpecialty.recovery,
            timestamp: now.subtract(const Duration(days: 1, hours: 2)),
            content: 'Como estruturar uma mensagem para chamar ex-alunos sem parecer chato ou apelativo?',
          ),
          _ChatMessage(
            id: 'm_old_2',
            isMentor: true,
            specialty: MentorSpecialty.recovery,
            timestamp: now.subtract(const Duration(days: 1, hours: 1, minutes: 58)),
            content: '''Aqui está a metodologia validada de **Reconexão Humanizada** em 3 etapas:

### 1. O Que Nunca Fazer
❌ Não envie *"Sentimos sua falta, volte com 50% de desconto"*. O aluno não volta por preço baixo se não tiver tempo ou motivação.

### 2. O Script Recomendado (WhatsApp):
*"Olá, [Nome]! Tudo bem?*
*Estava revisando aqui a evolução dos nossos alunos e lembrei dos seus treinos de [objetivo: musculação/perda de peso].*
*Sei que a rotina aperta, mas queria saber: você conseguiu continuar treinando por conta própria ou está parado no momento?*
*Sem pressão nenhuma de matrícula, queria só te mandar uma dica rápida pra você não perder o ritmo que conquistou aqui."*

### 3. Mecânica do Fechamento:
Quando ele responder que está parado, ofereça um **Passe Vip de 3 Dias** com avaliação física gratuita para ele reencontrar os amigos e professores, não uma venda imediata.''',
            actionSuggestions: [
              'Copiar script de reativação',
              'Criar oferta de retorno irresistível',
            ],
          ),
        ],
      ),
    ];

    _activeSessionId = _sessions.first.id;
  }

  _ChatSession get _activeSession {
    return _sessions.firstWhere(
      (s) => s.id == _activeSessionId,
      orElse: () => _sessions.first,
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutQuad,
        );
      }
    });
  }

  void _sendMessage([String? predefinedText]) {
    final text = predefinedText ?? _inputController.text.trim();
    if (text.isEmpty || _isThinking) return;

    final userMessage = _ChatMessage(
      id: 'usr_${DateTime.now().millisecondsSinceEpoch}',
      isMentor: false,
      content: text,
      timestamp: DateTime.now(),
      specialty: _selectedSpecialty,
    );

    setState(() {
      _activeSession.messages.add(userMessage);
      _inputController.clear();
      _isThinking = true;
    });

    _scrollToBottom();

    // Simulação de raciocínio estratégico inteligente
    Timer(const Duration(milliseconds: 1400), () {
      if (!mounted) return;

      final mentorResponse = _generateMentorResponse(text, _selectedSpecialty);

      setState(() {
        _activeSession.messages.add(mentorResponse);
        _isThinking = false;
      });

      _scrollToBottom();
    });
  }

  _ChatMessage _generateMentorResponse(String prompt, MentorSpecialty specialty) {
    final lower = prompt.toLowerCase();
    String content = '';
    List<String> suggestions = [];

    if (lower.contains('churn') || lower.contains('reten') || lower.contains('desist')) {
      content = '''### 🎯 Plano Tático: Redução Sistemática de Churn

O churn de academia não acontece no dia do cancelamento; ele acontece **30 dias antes**, quando o aluno cai para menos de 2 frequências semanais.

#### 1. Régua Crítica dos 30 Primeiros Dias (Onboarding):
• **Dia 1 (Primeiro Treino)**: O instrutor deve dar atenção personalizada nos primeiros 15 minutos. A sensação de acolhimento define a permanência.
• **Dia 7 (WhatsApp de Parabenização)**: Mensagem automática parabenizando pela primeira semana completa.
• **Dia 14 (Ajuste de Treino)**: Pergunta rápida: *"O treino está muito pesado ou leve demais para sua rotina?"*.
• **Dia 30 (Check-in de Resultados)**: Medição de evolução e reforço do hábito.

#### 2. Gatilhos de Alerta Vermelho:
• **Falta de 5 dias seguidos**: Acionar mensagem consultiva do professor (não do setor financeiro).
• **Frequência < 1,5x/semana**: Aluno com risco crítico de desistência em até 45 dias.

#### 3. Métrica de Ouro:
Aluno que frequenta **3 ou mais vezes por semana nos primeiros 60 dias** tem taxa de renovação superior a **82%**.''';
      suggestions = [
        'Criar mensagem de alerta de 5 dias sem treinar',
        'Estruturar bônus do professor por retenção',
        'Salvar estratégia na Memória da IA',
      ];
    } else if (lower.contains('preço') || lower.contains('recorr') || lower.contains('financeiro') || lower.contains('plano')) {
      content = '''### 💰 Engenharia de Precificação & Modelo Recorrente

A forma mais sólida de estabilizar o fluxo de caixa de uma academia é a transição para a **Recorrência no Cartão de Crédito (RaaS)**.

#### 1. Arquitetura de Planos Ideal:
1. **Plano Mensal Avulso (Preço Âncora)**: R\$ 179,90/mês (sem compromisso, serve para valorizar os outros planos).
2. **Plano Recorrente VIP (Foco de Venda)**: R\$ 129,90/mês cobrado mensalmente no cartão, **sem comprometer o limite total do aluno**. Fidelidade de 12 meses com taxa de cancelamento branda.
3. **Plano Anual À Vista/Parcelado**: R\$ 1.199,00 (equivalente a R\$ 99,90/mês com benefício de congelamento de 30 dias).

#### 2. Como Eliminar o Churn Involuntário de Cartão:
• Configure retentativas automáticas nos dias 1, 3, 5 e 10 do mês.
• Notifique o aluno no WhatsApp 5 dias antes de expirar a validade do cartão cadastrado.

#### 3. Regra de Ouro dos Custos:
• **Folha de Pagamento**: Máximo de **35% a 40%** do faturamento bruto.
• **Aluguel + Condomínio**: Máximo de **15% a 20%** do faturamento bruto.
• **Margem EBITDA Saudável**: Mínimo de **25% a 30%**.''';
      suggestions = [
        'Como calcular o ponto de equilíbrio (Break-even)?',
        'Como reajustar mensalidade sem perder alunos?',
        'Salvar política de preços na Memória da IA',
      ];
    } else if (lower.contains('script') || lower.contains('venda') || lower.contains('whatsapp') || lower.contains('lead') || lower.contains('obje')) {
      content = '''### 🚀 Script Estratégico de Vendas no WhatsApp (Alta Conversão)

Quando um lead chama no WhatsApp interessado na academia, o maior erro da recepção é mandar a tabela de preços imediatamente.

#### Regra Fundamental:
Quem passa o preço antes de gerar valor perde a venda para a academia mais barata do bairro.

#### Roteiro Validado em 4 Etapas:

**1. Conexão Imediata (responder em < 5 minutos):**
*"Olá, [Nome]! Que excelente seu contato. Aqui é a [Nome da Consultora] da FitFlow! Pra te indicar a modalidade ou plano perfeito pro que você procura: qual é o seu principal objetivo hoje? Emagrecimento, hipertrofia ou saúde/condicionamento?"*

**2. Aprofundamento do Desejo:**
*"Maravilha! E você já treina atualmente em alguma academia ou está recomeçando agora?"*

**3. O Convite Irresistível (Visita / Aula Experimental):**
*"Perfeito! Antes de falar de planos, quero que você conheça a estrutura e sinta o clima aqui sem nenhum compromisso.*
*Tenho 2 vagas VIPs amanhã para você fazer uma aula com acompanhamento de um instrutor: prefere pela manhã às 09h ou no final da tarde às 18h?"*

**4. No Balcão:**
A taxa de conversão sobe de **15% (online)** para **68%** quando o aluno pisa na recepção.''';
      suggestions = [
        'Como treinar a equipe para contornar "vou pensar"?',
        'Criar script para recuperar leads que pararam de responder',
      ];
    } else if (lower.contains('horário') || lower.contains('oper') || lower.contains('professor') || lower.contains('aula')) {
      content = '''### 🏋️‍♂️ Otimização Operacional & Monetização de Horários Ociosos

O maior custo fixo de uma academia é o metro quadrado ocioso entre **10h e 16h**.

#### 1. Estratégias para Preencher o Vale da Tarde:
• **Plano Off-Peak (Horário Reduzido)**: Crie um plano com desconto de 25% para quem treina exclusivamente das 10h às 16h (ideal para estudantes, autônomos e público sênior).
• **Parcerias Corporativas Locais**: Ofereça condições especiais para o comércio, clínicas e escritórios do raio de 2 km no horário de almoço.
• **Aulas de Baixo Impacto às 10h30 e 15h**: Pilates solo, alongamento ou funcional sênior.

#### 2. Gestão de Equipe & Instrutores:
• Estabeleça uma meta clara de **relacionamento diário**: cada professor deve conversar ativamente e orientar pelo menos 15 alunos por turno com anotações na ficha.
• Crie um bônus de pontualidade e satisfação medido pelo aplicativo.''';
      suggestions = [
        'Como calcular a capacidade máxima simultânea da sala?',
        'Modelo de contrato para personal trainer terceirizado',
      ];
    } else {
      content = '''### 💡 Diagnóstico do Mentor para: "$prompt"

Analisando a operação fitness moderna, este é o caminho mais seguro e lucrativo para executar essa ideia:

#### 1. Diagnóstico Inicial:
Para transformar essa necessidade em resultado prático, você precisa conectar 3 pilares: **Equipe alinhada**, **Comunicação ágil (WhatsApp)** e **Métrica de controle**.

#### 2. Plano de Ação em 3 Passos:
1. **Padronização**: Documente a regra clara no sistema e compartilhe com os professores e recepção.
2. **Execução Focada**: Rode um teste piloto de 14 dias antes de mudar toda a estrutura da academia.
3. **Avaliação**: Meça o impacto no caixa ou na frequência dos alunos ao final da segunda semana.

Deseja que eu aprofunde em scripts prontos, números de referência de mercado ou cálculos de margem sobre esse ponto?''';
      suggestions = [
        'Aprofundar em números e metas práticas',
        'Gerar mensagem para alinhar com a equipe',
        'Salvar insight na Memória da IA',
      ];
    }

    return _ChatMessage(
      id: 'mentor_${DateTime.now().millisecondsSinceEpoch}',
      isMentor: true,
      content: content,
      timestamp: DateTime.now(),
      specialty: specialty,
      actionSuggestions: suggestions,
    );
  }

  void _createNewSession() {
    final newSession = _ChatSession(
      id: 'sess_${DateTime.now().millisecondsSinceEpoch}',
      title: 'Nova Consulta (${DateFormat('dd/MM HH:mm').format(DateTime.now())})',
      updatedAt: DateTime.now(),
      specialty: _selectedSpecialty,
      messages: [
        _ChatMessage(
          id: 'welcome_new',
          isMentor: true,
          content: 'Nova sessão iniciada com foco em **${_selectedSpecialty.label}**. Como posso acelerar os resultados da sua academia hoje?',
          timestamp: DateTime.now(),
          specialty: _selectedSpecialty,
          actionSuggestions: _promptLibrary[_selectedSpecialty]?.take(3).toList(),
        ),
      ],
    );

    setState(() {
      _sessions.insert(0, newSession);
      _activeSessionId = newSession.id;
      _showSidebar = false;
    });
  }

  void _saveMessageToMemory(_ChatMessage message) {
    setState(() {
      final index = _activeSession.messages.indexWhere((m) => m.id == message.id);
      if (index != -1) {
        _activeSession.messages[index] = _activeSession.messages[index].copyWith(isSavedToMemory: true);
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        content: Row(
          children: [
            const Icon(CupertinoIcons.checkmark_seal_fill, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Insight estratégico salvo com sucesso na Memória da IA!',
                style: GoogleFonts.plusJakartaSans(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ),
            TextButton(
              onPressed: () => context.go('/admin/painel/memoria'),
              child: const Text('VER', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1F2937),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 2),
        content: Row(
          children: [
            const Icon(CupertinoIcons.doc_on_clipboard, color: Color(0xFF00E5FF), size: 18),
            const SizedBox(width: 10),
            Text(
              'Copiado para a área de transferência!',
              style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeMessages = _activeSession.messages;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: AnimatedBackground(
        child: SafeArea(
          child: Row(
            children: [
              // Painel lateral de histórico em telas largas ou quando aberto
              if (_showSidebar) _buildHistorySidebar(),

                // Área principal de chat
                Expanded(
                  child: Column(
                    children: [
                      _buildHeader(),
                      _buildSpecialtySelector(),
                      Expanded(
                        child: activeMessages.isEmpty
                            ? _buildEmptyState()
                            : _buildMessagesList(activeMessages),
                      ),
                      if (_isThinking) _buildThinkingIndicator(),
                      _buildInputBar(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Header Superior
  // ────────────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0E131F).withValues(alpha: 0.85),
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: Row(
        children: [
          // Botão Voltar
          TouchScaleEffect(
            onTap: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/admin/painel');
              }
            },
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: const Icon(CupertinoIcons.arrow_left, color: Colors.white, size: 18),
            ),
          ),
          const SizedBox(width: 12),

          // Botão Histórico de Sessões
          TouchScaleEffect(
            onTap: () => setState(() => _showSidebar = !_showSidebar),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _showSidebar ? const Color(0xFF10B981).withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _showSidebar ? const Color(0xFF10B981).withValues(alpha: 0.4) : Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: Icon(
                CupertinoIcons.clock_fill,
                color: _showSidebar ? const Color(0xFF10B981) : Colors.white70,
                size: 18,
              ),
            ),
          ),
          const SizedBox(width: 14),

          // Avatar & Títulos
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF10B981), Color(0xFF06B6D4)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10B981).withValues(alpha: 0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Icon(CupertinoIcons.sparkles, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Mentor IA Fitness',
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        'EXPERT FIT',
                        style: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF10B981),
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Consultoria sênior em gestão, retenção, precificação e vendas',
                  style: GoogleFonts.inter(
                    color: Colors.white54,
                    fontSize: 11,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          // Acesso Rápido à Memória da IA
          TouchScaleEffect(
            onTap: () => context.go('/admin/painel/memoria'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.memory_rounded, color: Color(0xFFA78BFA), size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'Memória IA',
                    style: GoogleFonts.plusJakartaSans(
                      color: const Color(0xFFA78BFA),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Botão Nova Conversa
          TouchScaleEffect(
            onTap: _createNewSession,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF10B981), Color(0xFF059669)],
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF10B981).withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(CupertinoIcons.plus, color: Colors.white, size: 15),
                  const SizedBox(width: 6),
                  Text(
                    'Novo Chat',
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Seletor de Especialidade
  // ────────────────────────────────────────────────────────────────────
  Widget _buildSpecialtySelector() {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: const Color(0xFF0A0D14).withValues(alpha: 0.6),
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
        ),
      ),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: MentorSpecialty.values.length,
        separatorBuilder: (_, unused) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final spec = MentorSpecialty.values[index];
          final isSelected = _selectedSpecialty == spec;

          return TouchScaleEffect(
            onTap: () {
              setState(() => _selectedSpecialty = spec);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: isSelected ? spec.color.withValues(alpha: 0.2) : Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected ? spec.color.withValues(alpha: 0.5) : Colors.white.withValues(alpha: 0.08),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    spec.icon,
                    size: 14,
                    color: isSelected ? spec.color : Colors.white54,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    spec.label,
                    style: GoogleFonts.plusJakartaSans(
                      color: isSelected ? Colors.white : Colors.white60,
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Lista de Mensagens
  // ────────────────────────────────────────────────────────────────────
  Widget _buildMessagesList(List<_ChatMessage> messages) {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      physics: const BouncingScrollPhysics(),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final message = messages[index];
        return _buildMessageItem(message);
      },
    );
  }

  Widget _buildMessageItem(_ChatMessage message) {
    final isMentor = message.isMentor;

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: isMentor ? MainAxisAlignment.start : MainAxisAlignment.end,
        children: [
          if (isMentor) ...[
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: message.specialty.color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: message.specialty.color.withValues(alpha: 0.4)),
              ),
              child: Icon(message.specialty.icon, color: message.specialty.color, size: 17),
            ),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 780),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isMentor
                    ? const Color(0xFF111726).withValues(alpha: 0.9)
                    : const Color(0xFF10B981).withValues(alpha: 0.18),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isMentor ? 4 : 16),
                  bottomRight: Radius.circular(isMentor ? 16 : 4),
                ),
                border: Border.all(
                  color: isMentor
                      ? Colors.white.withValues(alpha: 0.1)
                      : const Color(0xFF10B981).withValues(alpha: 0.4),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Cabeçalho da Mensagem
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isMentor ? 'Mentor FitFlow' : 'Você',
                        style: GoogleFonts.plusJakartaSans(
                          color: isMentor ? message.specialty.color : const Color(0xFF34D399),
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        DateFormat('HH:mm').format(message.timestamp),
                        style: GoogleFonts.inter(color: Colors.white38, fontSize: 10),
                      ),
                      if (message.isSavedToMemory) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF8B5CF6).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.memory_rounded, size: 10, color: Color(0xFFA78BFA)),
                              const SizedBox(width: 4),
                              Text(
                                'Na Memória',
                                style: GoogleFonts.inter(color: const Color(0xFFA78BFA), fontSize: 9, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Conteúdo Formatado da Mensagem
                  _buildFormattedContent(message.content),

                  // Ações Rápidas da Resposta do Mentor
                  if (isMentor) ...[
                    const SizedBox(height: 14),
                    const Divider(color: Colors.white12, height: 1),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        // Copiar Resposta
                        TouchScaleEffect(
                          onTap: () => _copyToClipboard(message.content),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                const Icon(CupertinoIcons.doc_on_clipboard, size: 13, color: Colors.white70),
                                const SizedBox(width: 6),
                                Text(
                                  'Copiar',
                                  style: GoogleFonts.plusJakartaSans(color: Colors.white70, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Salvar na Memória da IA
                        TouchScaleEffect(
                          onTap: message.isSavedToMemory ? null : () => _saveMessageToMemory(message),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: message.isSavedToMemory
                                  ? const Color(0xFF8B5CF6).withValues(alpha: 0.25)
                                  : const Color(0xFF8B5CF6).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFF8B5CF6).withValues(alpha: message.isSavedToMemory ? 0.6 : 0.25),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  message.isSavedToMemory ? CupertinoIcons.checkmark_alt : Icons.memory_rounded,
                                  size: 13,
                                  color: const Color(0xFFA78BFA),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  message.isSavedToMemory ? 'Salvo na Memória' : 'Salvar na Memória da IA',
                                  style: GoogleFonts.plusJakartaSans(
                                    color: const Color(0xFFA78BFA),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Sugestões de Próximos Passos
                    if (message.actionSuggestions != null && message.actionSuggestions!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: message.actionSuggestions!.map((sug) {
                          return TouchScaleEffect(
                            onTap: () => _sendMessage(sug),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.25)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(CupertinoIcons.arrow_right_circle, size: 12, color: Color(0xFF10B981)),
                                  const SizedBox(width: 6),
                                  Text(
                                    sug,
                                    style: GoogleFonts.plusJakartaSans(
                                      color: const Color(0xFF10B981),
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          if (!isMentor) ...[
            const SizedBox(width: 10),
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF10B981), Color(0xFF059669)],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(CupertinoIcons.person_fill, color: Colors.white, size: 17),
            ),
          ],
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Renderizador de Conteúdo Rico
  // ────────────────────────────────────────────────────────────────────
  Widget _buildFormattedContent(String text) {
    final lines = text.split('\n');
    final List<Widget> children = [];

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];

      if (line.trim().startsWith('### ')) {
        // Título H3
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              line.replaceFirst('### ', ''),
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
      } else if (line.trim().startsWith('#### ')) {
        // Título H4
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 2),
            child: Text(
              line.replaceFirst('#### ', ''),
              style: GoogleFonts.plusJakartaSans(
                color: const Color(0xFF34D399),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        );
      } else if (line.trim().startsWith('• ') || line.trim().startsWith('- ')) {
        // Marcador Bullet
        final content = line.trim().substring(2);
        children.add(
          Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('• ', style: TextStyle(color: Color(0xFF10B981), fontSize: 14, fontWeight: FontWeight.bold)),
                Expanded(child: _buildInlineFormattedText(content)),
              ],
            ),
          ),
        );
      } else if (line.trim().startsWith('*"') && line.trim().endsWith('*"')) {
        // Bloco de citação de script de WhatsApp
        final clean = line.trim().substring(2, line.trim().length - 2);
        children.add(
          Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF0F2027).withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF00E5FF).withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(CupertinoIcons.chat_bubble_2_fill, color: Color(0xFF00E5FF), size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    clean,
                    style: GoogleFonts.inter(
                      color: const Color(0xFFE0F2FE),
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      } else if (line.trim().isEmpty) {
        children.add(const SizedBox(height: 6));
      } else {
        children.add(_buildInlineFormattedText(line));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget _buildInlineFormattedText(String text) {
    // Processamento de negrito com **palavra**
    final parts = text.split('**');
    if (parts.length == 1) {
      return Text(
        text,
        style: GoogleFonts.inter(color: Colors.white.withValues(alpha: 0.9), fontSize: 13, height: 1.45),
      );
    }

    final spans = <TextSpan>[];
    for (int i = 0; i < parts.length; i++) {
      final isBold = i % 2 == 1;
      spans.add(
        TextSpan(
          text: parts[i],
          style: GoogleFonts.inter(
            color: isBold ? Colors.white : Colors.white.withValues(alpha: 0.88),
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
            fontSize: 13,
            height: 1.45,
          ),
        ),
      );
    }

    return RichText(text: TextSpan(children: spans));
  }

  // ────────────────────────────────────────────────────────────────────
  // Estado Vazio com Sugestões de Prompts
  // ────────────────────────────────────────────────────────────────────
  Widget _buildEmptyState() {
    final prompts = _promptLibrary[_selectedSpecialty] ?? [];

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF10B981), Color(0xFF06B6D4)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF10B981).withValues(alpha: 0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(CupertinoIcons.sparkles, color: Colors.white, size: 30),
              ),
              const SizedBox(height: 16),
              Text(
                'Como posso impulsionar sua academia hoje?',
                style: GoogleFonts.plusJakartaSans(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Pergunte sobre churn, vendas no WhatsApp, planos recorrentes, precificação ou escolha um dos temas estratégicos abaixo:',
                style: GoogleFonts.inter(color: Colors.white54, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),

              // Grade de Prompts Rápidos
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: prompts.length,
                separatorBuilder: (_, unused) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final prompt = prompts[index];
                  return TouchScaleEffect(
                    onTap: () => _sendMessage(prompt),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF111726).withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      child: Row(
                        children: [
                          Icon(CupertinoIcons.lightbulb_fill, color: _selectedSpecialty.color, size: 16),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              prompt,
                              style: GoogleFonts.plusJakartaSans(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(CupertinoIcons.arrow_right, color: Colors.white38, size: 14),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Indicador de Raciocínio (Thinking)
  // ────────────────────────────────────────────────────────────────────
  Widget _buildThinkingIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF111726).withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF10B981)),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Mentor formulando estratégia tática...',
                  style: GoogleFonts.plusJakartaSans(
                    color: const Color(0xFF10B981),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Barra de Input Inferior
  // ────────────────────────────────────────────────────────────────────
  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0E131F).withValues(alpha: 0.9),
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Campo de Texto Multilinha
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: TextField(
                controller: _inputController,
                focusNode: _focusNode,
                maxLines: 4,
                minLines: 1,
                style: GoogleFonts.inter(color: Colors.white, fontSize: 14),
                cursorColor: const Color(0xFF10B981),
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
                decoration: InputDecoration(
                  hintText: 'Pergunte qualquer coisa sobre retenção, vendas, precificação ou operação de academia...',
                  hintStyle: GoogleFonts.inter(color: Colors.white38, fontSize: 13),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Botão de Envio
          TouchScaleEffect(
            onTap: _isThinking ? null : () => _sendMessage(),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: _isThinking
                      ? [Colors.white24, Colors.white12]
                      : [const Color(0xFF10B981), const Color(0xFF059669)],
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: _isThinking
                    ? []
                    : [
                        BoxShadow(
                          color: const Color(0xFF10B981).withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
              ),
              child: const Icon(CupertinoIcons.arrow_up, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  // ────────────────────────────────────────────────────────────────────
  // Sidebar de Histórico de Conversas
  // ────────────────────────────────────────────────────────────────────
  Widget _buildHistorySidebar() {
    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: const Color(0xFF0B0F19).withValues(alpha: 0.95),
        border: Border(
          right: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Topo da Sidebar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(CupertinoIcons.clock, color: Colors.white70, size: 16),
                    const SizedBox(width: 8),
                    Text(
                      'Sessões Anteriores',
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(CupertinoIcons.xmark, color: Colors.white54, size: 16),
                  onPressed: () => setState(() => _showSidebar = false),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white12, height: 1),

          // Lista de Sessões
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              itemCount: _sessions.length,
              separatorBuilder: (_, unused) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final session = _sessions[index];
                final isActive = session.id == _activeSessionId;

                return TouchScaleEffect(
                  onTap: () {
                    setState(() {
                      _activeSessionId = session.id;
                      _showSidebar = false;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: isActive
                          ? const Color(0xFF10B981).withValues(alpha: 0.15)
                          : Colors.white.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isActive
                            ? const Color(0xFF10B981).withValues(alpha: 0.4)
                            : Colors.transparent,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(session.specialty.icon, size: 12, color: session.specialty.color),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                session.title,
                                style: GoogleFonts.plusJakartaSans(
                                  color: isActive ? Colors.white : Colors.white70,
                                  fontSize: 12,
                                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          DateFormat('dd/MM/yyyy HH:mm').format(session.updatedAt),
                          style: GoogleFonts.inter(color: Colors.white38, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
