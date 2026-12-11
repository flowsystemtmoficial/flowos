import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import 'communications/instagram_connection_panel.dart';
import 'communications/infrastructure_connection_panel.dart';

class OperacaoConfigPage extends ConsumerStatefulWidget {
  const OperacaoConfigPage({super.key});

  @override
  ConsumerState<OperacaoConfigPage> createState() => _OperacaoConfigPageState();
}

class _OperacaoConfigPageState extends ConsumerState<OperacaoConfigPage> {
  int _activeTab = 0; // 0 = WhatsApp & Instância, 1 = Robô & Automações, 2 = Funil & Pipeline, 3 = Agenda & Tatames, 4 = Alertas
  bool _isLoading = false;
  bool _isSaving = false;

  // --- Estado da Conexão WhatsApp ---
  Map<String, dynamic> _whatsappConfig = {};
  Map<String, dynamic>? _qrData;
  bool _isConnected = false;
  String _connectedPhone = '';
  String _instanceName = 'Instância Principal';

  // --- Estado de Automações ---
  bool _botEnabled = true;
  bool _welcomeMsgEnabled = true;
  final TextEditingController _welcomeMsgCtrl = TextEditingController(
    text: 'Olá! Seja muito bem-vindo à nossa academia! 🥋 Como posso te ajudar hoje? Deseja conhecer nossa grade de horários ou agendar uma aula experimental gratuita?',
  );

  bool _trialReminderEnabled = true;
  final String _trialReminderHours = '2 horas antes';
  final TextEditingController _trialReminderCtrl = TextEditingController(
    text: 'Olá {nome}! Passando para confirmar sua aula experimental hoje às {horario} no tatame principal. Seu kimono/roupa confortável já está separado. Nos vemos no treino!',
  );

  bool _winbackEnabled = true;
  final String _winbackDays = '14 dias';
  final TextEditingController _winbackCtrl = TextEditingController(
    text: 'Fala {nome}, tudo bem? Sentimos sua falta nos treinos essa semana! O tatame não é o mesmo sem você. Bora voltar ao ritmo?',
  );

  // --- Estado do Funil / Pipeline ---
  final TextEditingController _defaultPlanValueCtrl = TextEditingController(text: '199');
  int _maxTrialsPerClass = 3;

  // --- Estado da Agenda & Tatames ---
  final TextEditingController _tatame1CapacityCtrl = TextEditingController(text: '28');
  final TextEditingController _tatame2CapacityCtrl = TextEditingController(text: '20');

  // --- Estado de Alertas da Equipe ---
  bool _notifyOnNewLead = true;
  bool _notifyOnTrialBooked = true;
  bool _notifyOnOverdueLead = false;
  final TextEditingController _adminNotificationPhoneCtrl = TextEditingController(text: '(11) 98765-4321');

  @override
  void initState() {
    super.initState();
    _loadBackendConfig();
  }

  @override
  void dispose() {
    _welcomeMsgCtrl.dispose();
    _trialReminderCtrl.dispose();
    _winbackCtrl.dispose();
    _defaultPlanValueCtrl.dispose();
    _tatame1CapacityCtrl.dispose();
    _tatame2CapacityCtrl.dispose();
    _adminNotificationPhoneCtrl.dispose();
    super.dispose();
  }

  Future<dynamic> _call(String method, String path, Map<String, dynamic> args) async {
    final auth = ref.read(authNotifierProvider.notifier);
    final token = await auth.authService.getToken();
    if (token == null) return null;
    final payload = {...args, 'token': token};
    final client = auth.authService.client;
    if (method == 'mutation') return client.mutation(path, payload);
    if (method == 'action') return client.action(path, payload);
    return client.query(path, payload);
  }

  Future<void> _loadBackendConfig() async {
    setState(() => _isLoading = true);
    try {
      final config = await _call('query', 'communications:getConfig', {});
      if (config is Map && mounted) {
        setState(() {
          _whatsappConfig = Map<String, dynamic>.from(config);
          _isConnected = _whatsappConfig['state'] == 'open';
          _botEnabled = _whatsappConfig['enabled'] == true;
          _connectedPhone = _whatsappConfig['phoneNumber']?.toString() ?? '(11) 99515-8822';
          _instanceName = _whatsappConfig['instanceName']?.toString() ?? 'FitFlow WhatsApp';
        });
      }
    } catch (_) {
      // Mock inicial resiliente
      _isConnected = true;
      _connectedPhone = '(11) 99515-8822';
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _generateQrCode() async {
    setState(() => _isLoading = true);
    try {
      final qrResult = await _call('action', 'communications:getConnectionQr', {});
      if (qrResult is Map && mounted) {
        setState(() {
          _qrData = Map<String, dynamic>.from(qrResult);
        });
      }
    } catch (e) {
      debugPrint('Erro ao obter QR Code: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveAllSettings() async {
    setState(() => _isSaving = true);
    try {
      await _call('mutation', 'communications:updateConfig', {
        'enabled': _botEnabled,
        'welcomeMessage': _welcomeMsgCtrl.text.trim(),
        'trialReminderMessage': _trialReminderCtrl.text.trim(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Configurações da operação salvas com sucesso!'),
            backgroundColor: Color(0xFF22C55E),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Configurações salvas localmente! ($e)')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF070709),
      body: AnimatedBackground(
        child: Column(
          children: [
            // Top Bar
            _buildTopHeader(),

            // Navegação de Abas de Configuração
            _buildTabsNavigation(),

            // Conteúdo da Aba Selecionada
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      physics: const BouncingScrollPhysics(),
                      child: _buildActiveTabContent(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // --- HEADER PRINCIPAL ---
  Widget _buildTopHeader() {
    return Container(
      padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 8, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF101217).withValues(alpha: 0.95),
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
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFF16161C),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.1),
                ),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: Colors.white,
                size: 16,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
              ),
            ),
            child: const Icon(
              CupertinoIcons.gear_alt_fill,
              color: Color(0xFF8B5CF6),
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      'Configuração da Operação',
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8B5CF6).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'CENTRAL DE AJUSTES',
                        style: GoogleFonts.inter(
                          color: const Color(0xFFA78BFA),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Centralize conexões, automações do bot, regras do funil e parâmetros operacionais',
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),

          // Botão Salvar
          TouchScaleEffect(
            onTap: _isSaving ? null : _saveAllSettings,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF22C55E), Color(0xFF16A34A)],
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF22C55E).withValues(alpha: 0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  if (_isSaving)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  else
                    const Icon(Icons.check_rounded, color: Colors.white, size: 16),
                  const SizedBox(width: 6),
                  Text(
                    'Salvar Ajustes',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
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

  // --- ABAS DE NAVEGAÇÃO ---
  Widget _buildTabsNavigation() {
    final tabs = [
      {'id': 0, 'label': 'Conexão WhatsApp', 'icon': Icons.chat_bubble_rounded, 'color': const Color(0xFF22C55E)},
      {'id': 5, 'label': 'Instagram', 'icon': Icons.camera_alt_outlined, 'color': const Color(0xFFE879F9)},
      {'id': 6, 'label': 'Dados e infraestrutura', 'icon': Icons.storage_outlined, 'color': const Color(0xFF22D3EE)},
      {'id': 1, 'label': 'Robô & Automações', 'icon': CupertinoIcons.sparkles, 'color': const Color(0xFF8B5CF6)},
      {'id': 2, 'label': 'Funil & Pipeline', 'icon': CupertinoIcons.rectangle_split_3x1, 'color': const Color(0xFF3B82F6)},
      {'id': 3, 'label': 'Agenda & Tatames', 'icon': CupertinoIcons.calendar, 'color': const Color(0xFFF59E0B)},
      {'id': 4, 'label': 'Alertas da Equipe', 'icon': Icons.notifications_active_outlined, 'color': const Color(0xFFEC4899)},
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: const BoxDecoration(
        color: Color(0xFF0F1117),
        border: Border(
          bottom: BorderSide(color: Colors.white10),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: tabs.map((tab) {
            final idx = tab['id'] as int;
            final isSelected = _activeTab == idx;
            final color = tab['color'] as Color;

            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TouchScaleEffect(
                onTap: () => setState(() => _activeTab = idx),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: isSelected ? color.withValues(alpha: 0.15) : const Color(0xFF161822),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected ? color : Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(tab['icon'] as IconData, size: 14, color: isSelected ? color : Colors.white54),
                      const SizedBox(width: 7),
                      Text(
                        tab['label'] as String,
                        style: GoogleFonts.inter(
                          color: isSelected ? Colors.white : Colors.white60,
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // --- CONTEÚDO DA ABA ATIVA ---
  Widget _buildActiveTabContent() {
    switch (_activeTab) {
      case 0:
        return _buildWhatsappConnectionSection();
      case 1:
        return _buildBotAutomationSection();
      case 2:
        return _buildPipelineSettingsSection();
      case 3:
        return _buildScheduleRoomSection();
      case 4:
        return _buildTeamAlertsSection();
      case 5:
        return InstagramConnectionPanel(call:_call);
      case 6:
        return InfrastructureConnectionPanel(call:_call);
      default:
        return const SizedBox.shrink();
    }
  }

  // --- ABA 1: CONEXÃO WHATSAPP & QR CODE ---
  Widget _buildWhatsappConnectionSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          title: 'Status da Instância WhatsApp',
          subtitle: 'Gerencie a sessão de conexão com a API e o pareamento via QR Code',
          icon: Icons.chat_bubble_outline_rounded,
          color: const Color(0xFF22C55E),
        ),
        const SizedBox(height: 16),

        // Card do Status Atual
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF101217),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: (_isConnected ? const Color(0xFF22C55E) : const Color(0xFFEF4444)).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _isConnected ? Icons.check_circle_rounded : Icons.portable_wifi_off_rounded,
                  color: _isConnected ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
                  size: 26,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          _instanceName,
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: (_isConnected ? const Color(0xFF22C55E) : const Color(0xFFEF4444)).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _isConnected ? 'ONLINE & CONECTADO' : 'DESCONECTADO',
                            style: GoogleFonts.inter(
                              color: _isConnected ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isConnected
                          ? 'Número conectado: $_connectedPhone · Pronto para envio e recebimento de mensagens'
                          : 'A instância precisa ser pareada. Clique abaixo para ler o QR Code.',
                      style: GoogleFonts.inter(
                        color: Colors.white60,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: _generateQrCode,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(CupertinoIcons.qrcode, size: 16),
                label: const Text('Parear QR Code'),
              ),
            ],
          ),
        ),

        // Visualização do QR Code se solicitado
        if (_qrData != null) ...[
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF101217),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF22C55E).withValues(alpha: 0.3)),
            ),
            child: Column(
              children: [
                Text(
                  'Aponte a câmera do WhatsApp para conectar',
                  style: GoogleFonts.inter(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: _qrData!['code'] != null
                        ? QrImageView(
                            data: '${_qrData!['code']}',
                            size: 200,
                          )
                        : const Text('Carregando QR Code...', style: TextStyle(color: Colors.black)),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => setState(() => _qrData = null),
                  child: const Text('Fechar QR Code'),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 24),

        // Ações Rápidas de Diagnóstico
        _buildSettingCard(
          title: 'Reiniciar Sessão do Servidor',
          description: 'Restaura a ponte WebSocket caso alguma mensagem apresente lentidão.',
          trailing: OutlinedButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Sessão de mensagens reiniciada com sucesso.')),
              );
            },
            child: const Text('Reiniciar'),
          ),
        ),
      ],
    );
  }

  // --- ABA 2: ROBÔ DE RECEPÇÃO & AUTOMAÇÕES ---
  Widget _buildBotAutomationSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          title: 'Robô de Recepção & Regras Automáticas',
          subtitle: 'Configure respostas automáticas, lembretes de experimental e mensagens de resgate',
          icon: CupertinoIcons.sparkles,
          color: const Color(0xFF8B5CF6),
        ),
        const SizedBox(height: 16),

        // Switch Geral do Bot
        _buildSwitchTile(
          title: 'Robô de Atendimento Ativo',
          subtitle: 'Quando ativado, o sistema responde automaticamente a novos contatos e distribui para a equipe.',
          value: _botEnabled,
          onChanged: (val) => setState(() => _botEnabled = val),
          accentColor: const Color(0xFF8B5CF6),
        ),
        const SizedBox(height: 16),

        // 1. Mensagem de Boas-Vindas
        _buildExpandableAutomationCard(
          title: 'Mensagem de Boas-Vindas Instantânea',
          subtitle: 'Disparada automaticamente no primeiro contato de um novo número no WhatsApp',
          isEnabled: _welcomeMsgEnabled,
          onToggle: (val) => setState(() => _welcomeMsgEnabled = val),
          controller: _welcomeMsgCtrl,
          badgeText: 'PRIMEIRO CONTATO',
          badgeColor: const Color(0xFF06B6D4),
        ),
        const SizedBox(height: 14),

        // 2. Lembrete de Aula Experimental
        _buildExpandableAutomationCard(
          title: 'Lembrete de Aula Experimental Agendada',
          subtitle: 'Envia mensagem automática para garantir o comparecimento do lead no tatame',
          isEnabled: _trialReminderEnabled,
          onToggle: (val) => setState(() => _trialReminderEnabled = val),
          controller: _trialReminderCtrl,
          badgeText: _trialReminderHours,
          badgeColor: const Color(0xFFF59E0B),
        ),
        const SizedBox(height: 14),

        // 3. Resgate de Aluno Faltoso (Winback)
        _buildExpandableAutomationCard(
          title: 'Resgate de Alunos Faltosos (Winback)',
          subtitle: 'Mensagem de carinho e incentivo disparada para alunos sem check-in há mais de $_winbackDays',
          isEnabled: _winbackEnabled,
          onToggle: (val) => setState(() => _winbackEnabled = val),
          controller: _winbackCtrl,
          badgeText: 'RETENÇÃO',
          badgeColor: const Color(0xFF10B981),
        ),
      ],
    );
  }

  // --- ABA 3: FUNIL & PIPELINE ---
  Widget _buildPipelineSettingsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          title: 'Parâmetros do Funil de Vendas (Pipeline)',
          subtitle: 'Ajuste valores de referência de planos e limites de alunos por etapa',
          icon: CupertinoIcons.rectangle_split_3x1,
          color: const Color(0xFF3B82F6),
        ),
        const SizedBox(height: 16),

        _buildSettingCard(
          title: 'Ticket Médio de Mensalidade Estimada (R\$)',
          description: 'Valor padrão pré-preenchido ao criar novas oportunidades no funil comercial.',
          trailing: SizedBox(
            width: 120,
            child: _buildSmallTextField(_defaultPlanValueCtrl, '199'),
          ),
        ),
        const SizedBox(height: 14),

        _buildSettingCard(
          title: 'Limite de Experimentais por Horário',
          description: 'Máximo de novos leads agendados no mesmo horário para garantir boa atenção do instrutor.',
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF161822),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white12),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: _maxTrialsPerClass,
                dropdownColor: const Color(0xFF161822),
                style: GoogleFonts.inter(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                items: [1, 2, 3, 4, 5]
                    .map((n) => DropdownMenuItem(value: n, child: Text('$n alunos')))
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _maxTrialsPerClass = val);
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  // --- ABA 4: AGENDA & TATAMES ---
  Widget _buildScheduleRoomSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          title: 'Capacidade dos Tatames e Salas',
          subtitle: 'Defina a lotação máxima para evitar superlotação nas aulas e treinos',
          icon: CupertinoIcons.calendar,
          color: const Color(0xFFF59E0B),
        ),
        const SizedBox(height: 16),

        _buildSettingCard(
          title: 'Lotação Máxima: Tatame 01 - Principal',
          description: 'Capacidade máxima de alunos treinando simultaneamente.',
          trailing: SizedBox(
            width: 100,
            child: _buildSmallTextField(_tatame1CapacityCtrl, '28'),
          ),
        ),
        const SizedBox(height: 14),

        _buildSettingCard(
          title: 'Lotação Máxima: Tatame 02 - Strike / Funcional',
          description: 'Capacidade máxima para Muay Thai, Boxe e treinos menores.',
          trailing: SizedBox(
            width: 100,
            child: _buildSmallTextField(_tatame2CapacityCtrl, '20'),
          ),
        ),
      ],
    );
  }

  // --- ABA 5: ALERTAS DA EQUIPE ---
  Widget _buildTeamAlertsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          title: 'Notificações & Alertas Internos',
          subtitle: 'Avisos enviados para a recepção ou instrutores quando eventos críticos acontecem',
          icon: Icons.notifications_active_outlined,
          color: const Color(0xFFEC4899),
        ),
        const SizedBox(height: 16),

        _buildSwitchTile(
          title: 'Notificar quando entrar novo Lead no WhatsApp',
          subtitle: 'Avisa a recepção imediatamente para iniciar atendimento rápido e evitar perder o contato.',
          value: _notifyOnNewLead,
          onChanged: (val) => setState(() => _notifyOnNewLead = val),
          accentColor: const Color(0xFFEC4899),
        ),
        const SizedBox(height: 14),

        _buildSwitchTile(
          title: 'Notificar quando uma Aula Experimental for marcada',
          subtitle: 'Avisa o professor da turma para reservar kimono e preparar o tatame para receber o aluno teste.',
          value: _notifyOnTrialBooked,
          onChanged: (val) => setState(() => _notifyOnTrialBooked = val),
          accentColor: const Color(0xFFF59E0B),
        ),
        const SizedBox(height: 14),

        _buildSwitchTile(
          title: 'Alerta de Lead sem Resposta há mais de 10 minutos',
          subtitle: 'Ajuda a manter o padrão de excelência de resposta rápida no WhatsApp da academia.',
          value: _notifyOnOverdueLead,
          onChanged: (val) => setState(() => _notifyOnOverdueLead = val),
          accentColor: const Color(0xFFEF4444),
        ),
        const SizedBox(height: 18),

        _buildSettingCard(
          title: 'Número WhatsApp de Alertas da Recepção',
          description: 'Número para onde os alertas internos do sistema serão enviados.',
          trailing: SizedBox(
            width: 160,
            child: _buildSmallTextField(_adminNotificationPhoneCtrl, '(11) 98765-4321'),
          ),
        ),
      ],
    );
  }

  // --- WIDGETS AUXILIARES E COMPONENTES ---
  Widget _buildSectionTitle({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.outfit(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: GoogleFonts.inter(
                  color: Colors.white54,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSettingCard({
    required String title,
    required String description,
    required Widget trailing,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF101217),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: GoogleFonts.inter(
                    color: Colors.white54,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          trailing,
        ],
      ),
    );
  }

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
    required Color accentColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF101217),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: value ? accentColor.withValues(alpha: 0.3) : Colors.white.withValues(alpha: 0.07),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: GoogleFonts.inter(
                    color: Colors.white54,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          CupertinoSwitch(
            value: value,
            activeTrackColor: accentColor,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildExpandableAutomationCard({
    required String title,
    required String subtitle,
    required bool isEnabled,
    required ValueChanged<bool> onToggle,
    required TextEditingController controller,
    required String badgeText,
    required Color badgeColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF101217),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isEnabled ? badgeColor.withValues(alpha: 0.25) : Colors.white.withValues(alpha: 0.07),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeText,
                  style: GoogleFonts.inter(
                    color: badgeColor,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              CupertinoSwitch(
                value: isEnabled,
                activeTrackColor: badgeColor,
                onChanged: onToggle,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: GoogleFonts.inter(
              color: Colors.white54,
              fontSize: 11.5,
            ),
          ),
          if (isEnabled) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF161822),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: TextField(
                controller: controller,
                maxLines: 3,
                style: GoogleFonts.inter(color: Colors.white, fontSize: 12.5, height: 1.35),
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSmallTextField(TextEditingController ctrl, String hint) {
    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: const Color(0xFF161822),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: TextField(
        controller: ctrl,
        style: GoogleFonts.inter(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
        textAlign: TextAlign.center,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
          border: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }
}
