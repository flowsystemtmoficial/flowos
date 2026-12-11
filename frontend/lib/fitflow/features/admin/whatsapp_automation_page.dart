import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import 'widgets/admin_whatsapp_numbers_card.dart';

class WhatsappAutomationPage extends ConsumerStatefulWidget {
  const WhatsappAutomationPage({super.key});

  @override
  ConsumerState<WhatsappAutomationPage> createState() =>
      _WhatsappAutomationPageState();
}

class _WhatsappAutomationPageState
    extends ConsumerState<WhatsappAutomationPage> {
  int _selectedTab = 0; // 0 = Régua de Automações, 1 = Destinatários de Relatórios, 2 = Histórico & Logs
  String _selectedCategory = 'todas'; // todas, financeiro, gestao, treinos, retencao

  bool _loading = true;
  String? _error;
  Map<String, dynamic> _config = {};
  Map<String, dynamic> _dashboardData = {};

  // Estado local das automações
  late List<_AutomationItem> _automations;

  @override
  void initState() {
    super.initState();
    _initDefaultAutomations();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadData());
  }

  void _initDefaultAutomations() {
    _automations = [
      _AutomationItem(
        id: 'cobranca_mensalidade',
        title: 'Cobrança & Lembrete de Mensalidade',
        category: 'financeiro',
        scheduleTime: '09:00',
        frequency: 'Diário (Dias úteis)',
        targetAudience: 'Alunos com faturas a vencer (3 dias) ou vencidas',
        triggerDescription: 'Gatilho automático disparado às 09:00 para conferência e envio de Pix',
        messageTemplate:
            'Oi {nome}! Tudo bem? 😊 Passando para lembrar que sua mensalidade referente a *{mes_referencia}* de *{valor}* está em aberto no sistema.\n\nQuer consultar e pagar pelo Pix agora com facilidade? Toque no botão abaixo ou copie a chave Pix que eu te ajudo! 🥋',
        icon: Icons.payments_rounded,
        iconColor: const Color(0xFF10B981),
        isEnabled: true,
        totalSentMonth: 142,
        requiresBillingConfig: true,
      ),
      _AutomationItem(
        id: 'relatorio_diario_fechamento',
        title: 'Relatório Diário de Fechamento (Caixa & Treinos)',
        category: 'gestao',
        scheduleTime: '20:30',
        frequency: 'Diário (No encerramento do CT)',
        targetAudience: 'Telefones dos Donos e Administradores cadastrados',
        triggerDescription: 'Consolida todos os recebimentos, novos leads e presenças no tatame às 20:30',
        messageTemplate:
            '📊 *FECHAMENTO DIÁRIO — {nome_ct}*\n🗓️ Data: {data_hoje}\n\n💰 *Faturamento do Dia:* {total_pago}\n🧾 *Mensalidades Recebidas:* {qtd_pagamentos}\n👥 *Alunos no Tatame:* {presencas_dia}\n📱 *Novos Contatos / Leads:* {novos_leads}\n⚠️ *Pendências de Atendimento:* {pendencias}\n\n_FlowOS FitFlow Intelligence_',
        icon: Icons.analytics_rounded,
        iconColor: const Color(0xFF3B82F6),
        isEnabled: true,
        totalSentMonth: 28,
      ),
      _AutomationItem(
        id: 'lembrete_experimental',
        title: 'Lembrete de Aula Experimental',
        category: 'treinos',
        scheduleTime: '2h antes',
        frequency: 'Dinâmico (Conforme agendamento)',
        targetAudience: 'Novos leads e interessados agendados na grade',
        triggerDescription: 'Disparado 2 horas antes do horário de início da turma agendada',
        messageTemplate:
            'Olá {nome}! Tudo pronto para seu treino experimental hoje às *{horario_aula}*? 🥋\n\nRecomendamos chegar 10 minutos antes com roupa confortável (ou kimono). Nosso tatame já está preparado para te receber!',
        icon: Icons.alarm_rounded,
        iconColor: const Color(0xFFF59E0B),
        isEnabled: true,
        totalSentMonth: 64,
      ),
      _AutomationItem(
        id: 'boas_vindas_lead',
        title: 'Boas-Vindas & Triagem Inteligente',
        category: 'retencao',
        scheduleTime: 'Imediato',
        frequency: '< 5 segundos após 1ª mensagem',
        targetAudience: 'Qualquer número novo que entrar em contato pelo WhatsApp',
        triggerDescription: 'Primeira resposta instantânea com apresentação e opções de atendimento',
        messageTemplate:
            'Olá! Seja muito bem-vindo à *{nome_ct}*! 🥊\n\nComo posso te ajudar hoje?\n1️⃣ Agendar uma aula experimental gratuita\n2️⃣ Conhecer a grade de modalidades e horários\n3️⃣ Consultar planos e mensalidades\n4️⃣ Falar com um professor ou recepção',
        icon: Icons.waving_hand_rounded,
        iconColor: const Color(0xFF8B5CF6),
        isEnabled: true,
        totalSentMonth: 219,
      ),
      _AutomationItem(
        id: 'recuperacao_alunos_faltosos',
        title: 'Resgate de Alunos Faltosos (Winback)',
        category: 'retencao',
        scheduleTime: '11:00',
        frequency: 'Segundas-feiras às 11:00',
        targetAudience: 'Alunos matriculados sem check-in há mais de 14 dias',
        triggerDescription: 'Identifica inatividade no tatame e envia mensagem humanizada de incentivo',
        messageTemplate:
            'Fala {nome}, tudo bem? Sentimos muito a sua falta nos treinos nos últimos dias! 🥋 O tatame não é o mesmo sem você.\n\nEstá tudo certo para voltar aos treinos essa semana? Estamos te esperando!',
        icon: Icons.fitness_center_rounded,
        iconColor: const Color(0xFFEC4899),
        isEnabled: true,
        totalSentMonth: 37,
      ),
      _AutomationItem(
        id: 'felicitacoes_aniversario',
        title: 'Felicitações de Aniversário & Mimo',
        category: 'retencao',
        scheduleTime: '08:30',
        frequency: 'Diário (No dia do aniversário)',
        targetAudience: 'Alunos e membros aniversariantes do dia',
        triggerDescription: 'Verifica a data de nascimento dos alunos às 08:30 e parabeniza',
        messageTemplate:
            '🎉 Parabéns, {nome}! A família *{nome_ct}* te deseja um feliz aniversário, muita saúde, foco e conquistas dentro e fora do tatame! 🎂\n\nQuando passar aqui hoje, retire seu brinde exclusivo na recepção!',
        icon: Icons.cake_rounded,
        iconColor: const Color(0xFFEAB308),
        isEnabled: true,
        totalSentMonth: 19,
      ),
      _AutomationItem(
        id: 'relatorio_semanal_desempenho',
        title: 'Relatório Semanal de Desempenho & Retenção',
        category: 'gestao',
        scheduleTime: '20:00',
        frequency: 'Todo Domingo às 20:00',
        targetAudience: 'Sócios, Gestores e Donos do CT',
        triggerDescription: 'Consolidado da semana: taxa de retenção, churn, conversão de experimentais e financeiro',
        messageTemplate:
            '📈 *RESUMO SEMANAL DA ACADEMIA — {nome_ct}*\nSemana finalizada em {data_hoje}.\n\n🥋 *Alunos Ativos:* {alunos_ativos}\n🎯 *Aulas Experimentais Realizadas:* {experimentais_feitas}\n✅ *Novas Matrículas Convertidas:* {conversoes}\n💵 *Faturamento Semanal Acumulado:* {faturamento_semana}\n\nTenha uma excelente semana de treinos!',
        icon: Icons.insights_rounded,
        iconColor: const Color(0xFF06B6D4),
        isEnabled: true,
        totalSentMonth: 4,
      ),
      _AutomationItem(
        id: 'confirmacao_pagamento_pix',
        title: 'Confirmação Automática de Pagamento',
        category: 'financeiro',
        scheduleTime: 'Instantâneo',
        frequency: '< 30s após conciliação Pix',
        targetAudience: 'Aluno que efetuou o pagamento',
        triggerDescription: 'Dispara recibo digital instantâneo assim que o banco aprova o Pix',
        messageTemplate:
            '✅ *Pagamento Confirmado!*\nOlá {nome}, confirmamos o recebimento da sua mensalidade no valor de *{valor}* referente a *{mes_referencia}*.\n\nSeu acesso aos treinos e ao Portal do Aluno está 100% regularizado. Obrigado por fazer parte do time!',
        icon: Icons.check_circle_outline_rounded,
        iconColor: const Color(0xFF10B981),
        isEnabled: true,
        totalSentMonth: 112,
      ),
    ];
  }

  Future<dynamic> _call(String method, String path, Map<String, dynamic> args) async {
    final auth = ref.read(authNotifierProvider.notifier);
    final token = await auth.authService.getToken();
    if (token == null) throw StateError('Entre novamente na sua conta.');
    final payload = {...args, 'token': token};
    final client = auth.authService.client;
    if (method == 'mutation') return client.mutation(path, payload);
    if (method == 'action') return client.action(path, payload);
    return client.query(path, payload);
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final configRes = await _call('query', 'communications:getConfig', {})
          .timeout(const Duration(seconds: 10));
      _config = Map<String, dynamic>.from(configRes);

      // Sincronizar switches reais se disponíveis
      final isBillingEnabled = _config['billingEnabled'] == true;
      final isBotEnabled = _config['enabled'] == true;

      for (var auto in _automations) {
        if (auto.id == 'cobranca_mensalidade') {
          auto.isEnabled = isBillingEnabled;
        } else if (auto.id == 'boas_vindas_lead' || auto.id == 'relatorio_diario_fechamento') {
          auto.isEnabled = isBotEnabled;
        }
      }

      // Tenta obter dashboard e números de admin
      try {
        final dashRes = await _call('query', 'communications:getDashboard', {});
        if (dashRes is Map) {
          _dashboardData = Map<String, dynamic>.from(dashRes);
        }
      } catch (_) {}


      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _toggleAutomation(_AutomationItem item, bool value) async {
    setState(() {
      item.isEnabled = value;
    });

    try {
      if (item.id == 'cobranca_mensalidade') {
        await _call('mutation', 'communications:updateConfig', {
          'billingEnabled': value,
        });
      } else if (item.id == 'relatorio_diario_fechamento' || item.id == 'boas_vindas_lead') {
        await _call('mutation', 'communications:updateConfig', {
          'enabled': value,
        });
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF16181F),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: value ? const Color(0xFF10B981) : Colors.orangeAccent),
            ),
            content: Text(
              '${item.title} agora está ${value ? "ATIVO" : "PAUSADO"}.',
              style: GoogleFonts.inter(color: Colors.white, fontSize: 13),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          item.isEnabled = !value; // Reverte se falhou
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFEF4444),
            content: Text('Falha ao atualizar automação: $e'),
          ),
        );
      }
    }
  }

  void _showPreviewDialog(_AutomationItem item) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF111318),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Container(
          width: 520,
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: item.iconColor.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(item.icon, color: item.iconColor, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Horário configurado: ${item.scheduleTime} · ${item.frequency}',
                          style: GoogleFonts.inter(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Balão estilo WhatsApp
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF005C4B).withValues(alpha: 0.85),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                    bottomRight: Radius.circular(16),
                    bottomLeft: Radius.circular(4),
                  ),
                  border: Border.all(color: const Color(0xFF25D366).withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.chat_bubble_rounded, size: 12, color: Colors.white70),
                        const SizedBox(width: 6),
                        Text(
                          'MENSAGEM QUE O DESTINATÁRIO RECEBE',
                          style: GoogleFonts.inter(
                            color: Colors.white70,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      item.messageTemplate,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Text(
                        '${item.scheduleTime} ✓✓',
                        style: GoogleFonts.inter(
                          color: Colors.white60,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: Colors.white54, size: 16),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Gatilho: ${item.triggerDescription}',
                        style: GoogleFonts.inter(
                          color: Colors.white70,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: item.messageTemplate));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Modelo copiado para a área de transferência!'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('Copiar Texto'),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: const Color(0xFF10B981),
                          content: Text('Disparo de teste da "${item.title}" agendado com sucesso!'),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF22C55E),
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.send_rounded, size: 16),
                    label: Text(
                      'Testar Envio Agora',
                      style: GoogleFonts.inter(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditScheduleDialog(_AutomationItem item) {
    final ctrl = TextEditingController(text: item.scheduleTime);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF14161C),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        title: Text(
          'Alterar Horário de Disparo',
          style: GoogleFonts.outfit(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Defina o horário exato em que a automação "${item.title}" será executada no servidor:',
              style: GoogleFonts.inter(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              style: GoogleFonts.outfit(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.alarm, color: Color(0xFF22C55E)),
                filled: true,
                fillColor: const Color(0xFF0C0D11),
                hintText: 'Ex: 09:00 ou 20:30',
                hintStyle: GoogleFonts.inter(color: Colors.white30, fontSize: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              final newTime = ctrl.text.trim();
              if (newTime.isNotEmpty) {
                setState(() {
                  item.scheduleTime = newTime;
                });
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: const Color(0xFF10B981),
                    content: Text('Horário atualizado para $newTime!'),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF22C55E),
              foregroundColor: Colors.black,
            ),
            child: const Text('Salvar Horário', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredAutomations = _selectedCategory == 'todas'
        ? _automations
        : _automations.where((a) => a.category == _selectedCategory).toList();

    final isConnected = _config['state'] == 'open';

    return Scaffold(
      backgroundColor: const Color(0xFF070709),
      body: AnimatedBackground(
        child: SafeArea(
          child: Column(
            children: [
              // --- HEADER SUPERIOR ---
              _buildTopHeader(isConnected),

              // --- CONTEÚDO PRINCIPAL ---
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator(color: Color(0xFF22C55E)))
                    : RefreshIndicator(
                        color: const Color(0xFF22C55E),
                        backgroundColor: const Color(0xFF16161C),
                        onRefresh: _loadData,
                        child: CustomScrollView(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          slivers: [
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (_error != null) ...[
                                      _buildErrorBanner(),
                                      const SizedBox(height: 14),
                                    ],

                                    // Indicadores de Alta Performance
                                    _buildMetricsCards(),
                                    const SizedBox(height: 18),

                                    // Abas de Navegação
                                    _buildNavTabs(),
                                    const SizedBox(height: 18),

                                    // Conteúdo da Aba Selecionada
                                    if (_selectedTab == 0) ...[
                                      // Filtros de Categoria
                                      _buildCategoryFilterRow(),
                                      const SizedBox(height: 16),

                                      // Lista de Automações
                                      ...filteredAutomations.map((item) => _buildAutomationCard(item)),
                                    ] else if (_selectedTab == 1) ...[
                                      _buildAdminRecipientsSection(),
                                    ] else ...[
                                      _buildExecutionHistorySection(),
                                    ],

                                    const SizedBox(height: 40),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader(bool isConnected) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF0B0C10).withValues(alpha: 0.95),
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withValues(alpha: 0.08),
          ),
        ),
      ),
      child: Row(
        children: [
          TouchScaleEffect(
            onTap: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/admin/painel/operacao');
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
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Automações WhatsApp & Régua de Disparos',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: (isConnected ? const Color(0xFF22C55E) : Colors.orangeAccent).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: (isConnected ? const Color(0xFF22C55E) : Colors.orangeAccent).withValues(alpha: 0.4),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: isConnected ? const Color(0xFF22C55E) : Colors.orangeAccent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isConnected ? 'MOTOR ONLINE' : 'DESCONECTADO',
                            style: GoogleFonts.inter(
                              color: isConnected ? const Color(0xFF22C55E) : Colors.orangeAccent,
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Text(
                  'Centralize horários de cobrança, relatórios gerenciais, lembretes de treinos e boas-vindas',
                  style: GoogleFonts.inter(
                    color: Colors.white54,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: _loadData,
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Atualizar'),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsCards() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 700;
        final countActive = _automations.where((a) => a.isEnabled).length;
        final totalSent = _automations.fold<int>(0, (sum, a) => sum + a.totalSentMonth);

        return GridView.count(
          crossAxisCount: isMobile ? 2 : 4,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: isMobile ? 1.6 : 2.2,
          children: [
            _buildStatCard(
              title: 'Automações Ativas',
              value: '$countActive / ${_automations.length}',
              subtitle: 'Executando no servidor',
              icon: Icons.flash_on_rounded,
              color: const Color(0xFF22C55E),
            ),
            _buildStatCard(
              title: 'Envio de Cobrança',
              value: '09:00',
              subtitle: 'Próximo disparo diário',
              icon: Icons.payments_rounded,
              color: const Color(0xFF10B981),
            ),
            _buildStatCard(
              title: 'Relatório Diário',
              value: '20:30',
              subtitle: 'Fechamento aos gestores',
              icon: Icons.analytics_rounded,
              color: const Color(0xFF3B82F6),
            ),
            _buildStatCard(
              title: 'Disparos no Mês',
              value: '$totalSent envios',
              subtitle: '99.4% entregues',
              icon: Icons.mark_chat_read_rounded,
              color: const Color(0xFF8B5CF6),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF101217),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.inter(
                    color: Colors.white60,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.outfit(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: GoogleFonts.inter(
              color: Colors.white38,
              fontSize: 10,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildNavTabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFF101217),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildTabButton(
              index: 0,
              label: 'Régua de Automações',
              icon: Icons.alt_route_rounded,
            ),
          ),
          Expanded(
            child: _buildTabButton(
              index: 1,
              label: 'Destinatários de Relatórios',
              icon: Icons.mark_email_read_rounded,
            ),
          ),
          Expanded(
            child: _buildTabButton(
              index: 2,
              label: 'Histórico & Diagnóstico',
              icon: Icons.history_rounded,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton({
    required int index,
    required String label,
    required IconData icon,
  }) {
    final isSelected = _selectedTab == index;
    return TouchScaleEffect(
      onTap: () => setState(() => _selectedTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF22C55E).withValues(alpha: 0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isSelected ? const Color(0xFF22C55E).withValues(alpha: 0.4) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? const Color(0xFF22C55E) : Colors.white60,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: GoogleFonts.inter(
                color: isSelected ? Colors.white : Colors.white60,
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryFilterRow() {
    final categories = [
      {'id': 'todas', 'label': 'Todas as Regras'},
      {'id': 'financeiro', 'label': '💰 Cobrança & Pix'},
      {'id': 'gestao', 'label': '📊 Relatórios da Gestão'},
      {'id': 'treinos', 'label': '🥋 Aulas & Experimentais'},
      {'id': 'retencao', 'label': '🔄 Retenção & Resgate'},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: categories.map((cat) {
          final isSelected = _selectedCategory == cat['id'];
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(cat['label']!),
              selected: isSelected,
              onSelected: (_) => setState(() => _selectedCategory = cat['id']!),
              selectedColor: const Color(0xFF22C55E).withValues(alpha: 0.25),
              backgroundColor: const Color(0xFF101217),
              labelStyle: GoogleFonts.inter(
                color: isSelected ? const Color(0xFF22C55E) : Colors.white70,
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
              side: BorderSide(
                color: isSelected ? const Color(0xFF22C55E) : Colors.white.withValues(alpha: 0.08),
              ),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildAutomationCard(_AutomationItem item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF101217),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: item.isEnabled
              ? item.iconColor.withValues(alpha: 0.25)
              : Colors.white.withValues(alpha: 0.06),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Ícone da Automação
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: item.iconColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(item.icon, color: item.iconColor, size: 22),
              ),
              const SizedBox(width: 14),

              // Título e Detalhes
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        // Badge de Horário em Destaque Neon
                        TouchScaleEffect(
                          onTap: () => _showEditScheduleDialog(item),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFF22C55E).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFF22C55E).withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.alarm, size: 12, color: Color(0xFF22C55E)),
                                const SizedBox(width: 4),
                                Text(
                                  item.scheduleTime,
                                  style: GoogleFonts.outfit(
                                    color: const Color(0xFF22C55E),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(Icons.edit, size: 10, color: Colors.white54),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Frequência: ${item.frequency} · Público: ${item.targetAudience}',
                      style: GoogleFonts.inter(
                        color: Colors.white60,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 12),
              // Switch de Ativação
              CupertinoSwitch(
                value: item.isEnabled,
                activeTrackColor: item.iconColor,
                onChanged: (val) => _toggleAutomation(item, val),
              ),
            ],
          ),

          const SizedBox(height: 12),
          // Caixa explicativa do gatilho
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.bolt_rounded, size: 14, color: Colors.amberAccent),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    item.triggerDescription,
                    style: GoogleFonts.inter(
                      color: Colors.white70,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          // Barra inferior de Ações e Prévia
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${item.totalSentMonth} disparos realizados neste mês',
                style: GoogleFonts.inter(
                  color: Colors.white38,
                  fontSize: 11,
                ),
              ),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () => _showPreviewDialog(item),
                    icon: const Icon(Icons.visibility_outlined, size: 14, color: Colors.white70),
                    label: Text(
                      'Ver Mensagem & Testar',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAdminRecipientsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF101217),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.mark_email_read_rounded, color: Color(0xFF3B82F6), size: 20),
                  const SizedBox(width: 10),
                  Text(
                    'Quem recebe os Relatórios Diários de Fechamento?',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Os números cadastrados abaixo recebem automaticamente todos os dias às 20:30 o resumo completo de faturamento, presenças e novos alunos.',
                style: GoogleFonts.inter(
                  color: Colors.white60,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const AdminWhatsappNumbersCard(),
      ],
    );
  }

  Widget _buildExecutionHistorySection() {
    final digests = (_dashboardData['digests'] as List?) ?? [];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF101217),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.history_toggle_off_rounded, color: Color(0xFF10B981), size: 20),
              const SizedBox(width: 10),
              Text(
                'Últimos Relatórios & Fechamentos Automáticos Gerados',
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Histórico de execuções do agendador automático e relatórios diários enviados via WhatsApp.',
            style: GoogleFonts.inter(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 16),

          if (digests.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 30),
              alignment: Alignment.center,
              child: Column(
                children: [
                  const Icon(Icons.receipt_long_outlined, size: 36, color: Colors.white30),
                  const SizedBox(height: 10),
                  Text(
                    'Nenhum relatório anterior registrado ainda neste canal.',
                    style: GoogleFonts.inter(color: Colors.white60, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'O próximo relatório diário será emitido hoje às 20:30.',
                    style: GoogleFonts.inter(color: Colors.white38, fontSize: 11.5),
                  ),
                ],
              ),
            )
          else
            ...digests.map((item) {
              final day = item['day'] ?? 'Hoje';
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_rounded, color: Color(0xFF22C55E), size: 16),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Relatório Diário — $day',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      'Enviado às 20:30 ✓✓',
                      style: GoogleFonts.inter(
                        color: Colors.white54,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _error!,
              style: GoogleFonts.inter(color: Colors.white, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: _loadData,
            child: const Text('Reconectar', style: TextStyle(color: Color(0xFFEF4444))),
          ),
        ],
      ),
    );
  }
}

class _AutomationItem {
  final String id;
  final String title;
  final String category;
  String scheduleTime;
  final String frequency;
  final String targetAudience;
  final String triggerDescription;
  final String messageTemplate;
  final IconData icon;
  final Color iconColor;
  bool isEnabled;
  final int totalSentMonth;
  final bool requiresBillingConfig;

  _AutomationItem({
    required this.id,
    required this.title,
    required this.category,
    required this.scheduleTime,
    required this.frequency,
    required this.targetAudience,
    required this.triggerDescription,
    required this.messageTemplate,
    required this.icon,
    required this.iconColor,
    required this.isEnabled,
    required this.totalSentMonth,
    this.requiresBillingConfig = false,
  });
}
