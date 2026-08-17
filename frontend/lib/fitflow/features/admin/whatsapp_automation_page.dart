import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import 'package:go_router/go_router.dart';

/// Tela de Automação WhatsApp — exibe logs de envios automáticos e
/// permite customizar os templates de mensagem para alunos em atraso
/// e alunos com pagamento pendente.
class WhatsappAutomationPage extends ConsumerStatefulWidget {
  const WhatsappAutomationPage({super.key});

  @override
  ConsumerState<WhatsappAutomationPage> createState() => _WhatsappAutomationPageState();
}

class _WhatsappAutomationPageState extends ConsumerState<WhatsappAutomationPage>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  // Dados
  List<dynamic> _logs = [];
  List<dynamic> _manualStudents = [];
  final Set<String> _selectedManualStudents = {};
  bool _vzapsEnabled = false;
  bool _vzapsConfigured = false;

  // Filtro
  String _filter = 'today'; // today | week | all

  // Templates
  final _lateTemplateController = TextEditingController();
  final _pendingTemplateController = TextEditingController();
  bool _templatesExpanded = false;

  late final AnimationController _contentController;

  static const _defaultLate =
      'Atenção, {nome}! Sua mensalidade de {mes} está em atraso no {ct}. '
      'Por favor, acerte sua pendência pelo aplicativo ou procure a recepção.';
  static const _defaultPending =
      'Olá, {nome}! Sua mensalidade de {mes} está pendente no {ct}. '
      'Acesse o aplicativo do FightFlow para efetuar o pagamento.';

  @override
  void initState() {
    super.initState();
    _contentController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _load();
  }

  @override
  void dispose() {
    _contentController.dispose();
    _lateTemplateController.dispose();
    _pendingTemplateController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _selectedManualStudents.clear();
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      final client = auth.authService.client;
      if (token == null) throw Exception('Token não encontrado.');

      final results = await Future.wait([
        client.query('notifications:listBillingReminderLogs', {
          'token': token,
          'limit': 200,
        }),
        client.query('cts:getVzapsConfig', {'token': token}),
        client.query('notifications:getManualBillingStudents', {
          'token': token,
        }),
      ]);

      final logs = (results[0] as List<dynamic>?) ?? [];
      final cfg = results[1] as Map<String, dynamic>?;
      final manualStudents = (results[2] as List<dynamic>?) ?? [];

      if (mounted) {
        setState(() {
          _logs = logs;
          _vzapsEnabled = cfg?['vzapsEnabled'] == true;
          _vzapsConfigured =
              (cfg?['vzapsClientTokenConfigured'] == true) &&
              (cfg?['vzapsClientSecretConfigured'] == true) &&
              (cfg?['vzapsInstanceTokenConfigured'] == true);
          _lateTemplateController.text =
              cfg?['vzapsLateMessageTemplate'] as String? ?? '';
          _pendingTemplateController.text =
              cfg?['vzapsPendingMessageTemplate'] as String? ?? '';
          _manualStudents = manualStudents;
          _isLoading = false;
        });
        _contentController.forward(from: 0);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _saveTemplates() async {
    setState(() => _isSaving = true);
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      final client = auth.authService.client;
      if (token == null) throw Exception('Token não encontrado.');

      await client.mutation('cts:updateVzapsConfig', {
        'token': token,
        'vzapsEnabled': _vzapsEnabled,
        'vzapsLateMessageTemplate': _lateTemplateController.text.trim().isEmpty
            ? null
            : _lateTemplateController.text.trim(),
        'vzapsPendingMessageTemplate':
            _pendingTemplateController.text.trim().isEmpty
            ? null
            : _pendingTemplateController.text.trim(),
      });

      _showSnack('Templates salvos com sucesso!', Colors.greenAccent.shade700);
    } catch (e) {
      _showSnack('Erro ao salvar: $e', Colors.redAccent);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showSnack(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  /// Monta a mensagem de preview com dados fictícios para o teste.
  String _buildPreviewMessage(String kind) {
    final now = DateTime.now();
    final month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final templateRaw = kind == 'late'
        ? _lateTemplateController.text.trim()
        : _pendingTemplateController.text.trim();
    final defaultMsg = kind == 'late' ? _defaultLate : _defaultPending;
    final template = templateRaw.isEmpty ? defaultMsg : templateRaw;

    final substituted = template
        .replaceAll('{nome}', 'Aluno Exemplo')
        .replaceAll('{mes}', month)
        .replaceAll('{ct}', 'Meu CT');

    const mpLinkSim = 'https://link.mercadopago.com.br/teste';
    if (substituted.contains('{link}')) {
      return substituted.replaceAll('{link}', mpLinkSim);
    } else {
      return '$substituted\n\nVocê também pode realizar o pagamento diretamente por este link do Mercado Pago:\n$mpLinkSim';
    }
  }

  /// Dialog para enviar mensagem de teste com o template atual.
  Future<void> _showTestDialog() async {
    final phoneController = TextEditingController();
    String selectedKind = 'late';

    await showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          bool sending = false;
          final preview = _buildPreviewMessage(selectedKind);

          Future<void> doSend() async {
            final phone = phoneController.text.trim();
            if (phone.isEmpty) {
              _showSnack('Informe um número de telefone.', Colors.orangeAccent);
              return;
            }
            setDialogState(() => sending = true);
            try {
              final auth = ref.read(authNotifierProvider.notifier);
              final token = await auth.authService.getToken();
              final client = auth.authService.client;
              if (token == null) throw Exception('Token não encontrado.');

              final result = await client
                  .action('vzapsActions:sendTestWhatsappMessage', {
                    'token': token,
                    'instanceId': '',
                    'instanceToken': '',
                    'clientToken': '',
                    'clientSecret': '',
                    'phone': phone,
                    'message': preview,
                  });

              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();
              final success = result?['success'] == true;
              _showSnack(
                success
                    ? '✅ Mensagem de teste enviada!'
                    : '❌ Falha: ${result?["error"] ?? "Erro desconhecido"}',
                success ? Colors.greenAccent.shade700 : Colors.redAccent,
              );
            } catch (e) {
              if (!ctx.mounted) return;
              setDialogState(() => sending = false);
              _showSnack('Erro: $e', Colors.redAccent);
            }
          }

          return Dialog(
            backgroundColor: const Color(0xFF111111),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF25D366,
                          ).withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.send_rounded,
                          color: Color(0xFF25D366),
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Testar Envio',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close,
                          color: Colors.white38,
                          size: 18,
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Seletor de tipo
                  Row(
                    children: [
                      _testKindBtn(
                        label: 'Em atraso',
                        value: 'late',
                        selected: selectedKind,
                        color: Colors.orangeAccent,
                        onTap: () =>
                            setDialogState(() => selectedKind = 'late'),
                      ),
                      const SizedBox(width: 8),
                      _testKindBtn(
                        label: 'Pendente',
                        value: 'pending',
                        selected: selectedKind,
                        color: Colors.amberAccent,
                        onTap: () =>
                            setDialogState(() => selectedKind = 'pending'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Preview da mensagem
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF25D366).withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF25D366).withValues(alpha: 0.15),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.preview_rounded,
                              color: Color(0xFF25D366),
                              size: 13,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Preview da mensagem',
                              style: TextStyle(
                                color: const Color(
                                  0xFF25D366,
                                ).withValues(alpha: 0.8),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          preview,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Campo de telefone
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      labelText: 'Telefone (com DDD)',
                      labelStyle: const TextStyle(
                        color: Color(0xFF25D366),
                        fontSize: 13,
                      ),
                      hintText: '11999999999',
                      hintStyle: const TextStyle(
                        color: Colors.white24,
                        fontSize: 13,
                      ),
                      prefixIcon: const Icon(
                        Icons.phone_rounded,
                        color: Color(0xFF25D366),
                        size: 18,
                      ),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.04),
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 16,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: Colors.white.withValues(alpha: 0.1),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                          color: Color(0xFF25D366),
                          width: 1.5,
                        ),
                      ),
                    ),
                    onSubmitted: (_) => doSend(),
                  ),
                  const SizedBox(height: 20),

                  // Botão enviar
                  Container(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF25D366), Color(0xFF1DA851)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: ElevatedButton.icon(
                      onPressed: sending ? null : doSend,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: sending
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation(
                                  Colors.white,
                                ),
                              ),
                            )
                          : const Icon(
                              Icons.send_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                      label: Text(
                        sending ? 'Enviando...' : 'Enviar Teste',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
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

  Widget _testKindBtn({
    required String label,
    required String value,
    required String selected,
    required Color color,
    required VoidCallback onTap,
  }) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected == value
              ? color.withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected == value
                ? color.withValues(alpha: 0.4)
                : Colors.white.withValues(alpha: 0.08),
            width: selected == value ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: selected == value ? color : Colors.white38,
            fontSize: 12,
            fontWeight: selected == value ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    ),
  );

  List<dynamic> get _filteredLogs {
    if (_filter == 'all') return _logs;
    final now = DateTime.now();
    return _logs.where((l) {
      final ts = (l['createdAt'] as num?)?.toInt() ?? 0;
      final dt = DateTime.fromMillisecondsSinceEpoch(ts);
      if (_filter == 'today') {
        return dt.year == now.year &&
            dt.month == now.month &&
            dt.day == now.day;
      }
      // week
      return now.difference(dt).inDays <= 7;
    }).toList();
  }

  int get _todayCount {
    final now = DateTime.now();
    return _logs.where((l) {
      final ts = (l['createdAt'] as num?)?.toInt() ?? 0;
      final dt = DateTime.fromMillisecondsSinceEpoch(ts);
      return dt.year == now.year &&
          dt.month == now.month &&
          dt.day == now.day &&
          l['whatsappSent'] == true;
    }).length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: _buildAppBar(),
      body: AnimatedBackground(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation(Color(0xFF25D366)),
                ),
              )
            : SafeArea(
                child: RefreshIndicator(
                  onRefresh: _load,
                  color: const Color(0xFF25D366),
                  backgroundColor: const Color(0xFF161616),
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_error != null) _buildError(),
                        _buildStatusCard(),
                        const SizedBox(height: 20),
                        _buildTemplatesCard(),
                        const SizedBox(height: 24),
                        _buildManualSendSection(),
                        const SizedBox(height: 24),
                        _buildLogsSection(),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() => AppBar(
    backgroundColor: Colors.transparent,
    elevation: 0,
    scrolledUnderElevation: 0,
    leading: IconButton(
      icon: const Icon(Icons.arrow_back, color: Colors.white),
      onPressed: () => context.pop(),
    ),
    flexibleSpace: ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.transparent,
            border: Border(
              bottom: BorderSide(
                color: Colors.white.withValues(alpha: 0.08),
                width: 1,
              ),
            ),
          ),
        ),
      ),
    ),
    title: const Text(
      'Automação WhatsApp',
      style: TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.2,
      ),
    ),
    actions: [
      IconButton(
        icon: const Icon(Icons.refresh, color: Colors.white70),
        onPressed: _load,
      ),
    ],
  );

  Widget _buildError() => Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.redAccent.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
    ),
    child: Text(
      _error!,
      style: const TextStyle(color: Colors.redAccent, fontSize: 13),
    ),
  );

  Widget _buildStatusCard() => _glass(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF25D366).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.smart_toy_outlined,
                  color: Color(0xFF25D366),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Automação Diária',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      _vzapsEnabled
                          ? (_vzapsConfigured
                                ? 'Ativa — envia às 8h todos os dias'
                                : 'VZaps não configurado')
                          : 'VZaps desativado',
                      style: TextStyle(
                        color: _vzapsEnabled && _vzapsConfigured
                            ? const Color(0xFF25D366)
                            : Colors.white38,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              _statusBadge(),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _statChip(
                Icons.send_rounded,
                '$_todayCount enviados hoje',
                const Color(0xFF25D366),
              ),
              const SizedBox(width: 10),
              _statChip(
                Icons.history_rounded,
                '${_logs.length} total',
                Colors.white38,
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _vzapsEnabled && _vzapsConfigured
                    ? [const Color(0xFF25D366), const Color(0xFF1DA851)]
                    : [Colors.grey.shade800, Colors.grey.shade900],
              ),
              borderRadius: BorderRadius.circular(14),
              boxShadow: _vzapsEnabled && _vzapsConfigured
                  ? [
                      BoxShadow(
                        color: const Color(0xFF25D366).withValues(alpha: 0.25),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : [],
            ),
            child: ElevatedButton.icon(
              onPressed: (_vzapsEnabled && _vzapsConfigured)
                  ? _showBulkSendDialog
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(
                Icons.rocket_launch_rounded,
                color: Colors.white,
                size: 18,
              ),
              label: const Text(
                'Disparar Envio em Massa (Atrasados & Pendentes)',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  /// Dialog para prévia e confirmação de disparo em massa de cobranças.
  Future<void> _showBulkSendDialog() async {
    bool forceResend = false;
    bool isExecuting = false;
    bool isFetchingPreview = true;
    String? previewError;

    int lateCount = 0;
    int pendingCount = 0;
    int alreadySentTodayCount = 0;

    await showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          void fetchPreview() async {
            try {
              final auth = ref.read(authNotifierProvider.notifier);
              final token = await auth.authService.getToken();
              final client = auth.authService.client;
              if (token == null) throw Exception('Token não encontrado.');

              final data =
                  await client.query(
                        'notifications:getManualBillingRemindersPreview',
                        {'token': token},
                      )
                      as Map<String, dynamic>?;

              if (ctx.mounted) {
                setDialogState(() {
                  lateCount = (data?['lateCount'] as num?)?.toInt() ?? 0;
                  pendingCount = (data?['pendingCount'] as num?)?.toInt() ?? 0;
                  alreadySentTodayCount =
                      (data?['alreadySentTodayCount'] as num?)?.toInt() ?? 0;
                  isFetchingPreview = false;
                });
              }
            } catch (e) {
              if (ctx.mounted) {
                setDialogState(() {
                  previewError = e.toString().replaceAll('Exception: ', '');
                  isFetchingPreview = false;
                });
              }
            }
          }

          if (isFetchingPreview && previewError == null) {
            fetchPreview();
          }

          Future<void> executeBulkSend() async {
            setDialogState(() => isExecuting = true);
            try {
              final auth = ref.read(authNotifierProvider.notifier);
              final token = await auth.authService.getToken();
              final client = auth.authService.client;
              if (token == null) throw Exception('Token não encontrado.');

              final result =
                  await client.mutation(
                        'notifications:triggerManualBillingReminders',
                        {'token': token, 'forceResend': forceResend},
                      )
                      as Map<String, dynamic>?;

              if (!ctx.mounted) return;
              Navigator.of(ctx).pop();

              final processed =
                  (result?['processedCount'] as num?)?.toInt() ?? 0;
              final lateSent = (result?['lateSent'] as num?)?.toInt() ?? 0;
              final pendingSent =
                  (result?['pendingSent'] as num?)?.toInt() ?? 0;
              final skipped =
                  (result?['skippedAlreadySent'] as num?)?.toInt() ?? 0;

              _showSnack(
                '✅ Disparo concluído! $processed mensagens agendadas ($lateSent em atraso, $pendingSent pendentes, $skipped já notificados hoje).',
                Colors.greenAccent.shade700,
              );
              _load();
            } catch (e) {
              if (!ctx.mounted) return;
              setDialogState(() => isExecuting = false);
              _showSnack('Erro ao disparar mensagens: $e', Colors.redAccent);
            }
          }

          return Dialog(
            backgroundColor: const Color(0xFF111111),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header do Modal
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF25D366,
                          ).withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.rocket_launch_rounded,
                          color: Color(0xFF25D366),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Disparo Manual em Massa',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close,
                          color: Colors.white38,
                          size: 18,
                        ),
                        onPressed: isExecuting
                            ? null
                            : () => Navigator.of(ctx).pop(),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  if (isFetchingPreview)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation(Color(0xFF25D366)),
                        ),
                      ),
                    )
                  else if (previewError != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Erro ao obter prévia: $previewError',
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 13,
                        ),
                      ),
                    )
                  else ...[
                    const Text(
                      'Dispara os lembretes via WhatsApp e Push para alunos em atraso e com mensalidades vencendo hoje.',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Card de resumo das contagens
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Column(
                        children: [
                          _previewRow(
                            icon: Icons.warning_amber_rounded,
                            color: Colors.orangeAccent,
                            label: 'Alunos em ATRASO',
                            value: '$lateCount',
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Divider(color: Colors.white12, height: 1),
                          ),
                          _previewRow(
                            icon: Icons.access_time_rounded,
                            color: Colors.amberAccent,
                            label: 'Alunos PENDENTES (Hoje)',
                            value: '$pendingCount',
                          ),
                          if (alreadySentTodayCount > 0) ...[
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: Divider(color: Colors.white12, height: 1),
                            ),
                            _previewRow(
                              icon: Icons.check_circle_outline_rounded,
                              color: Colors.blueAccent,
                              label: 'Já notificados hoje',
                              value: '$alreadySentTodayCount',
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Switch para reenviar
                    InkWell(
                      onTap: isExecuting
                          ? null
                          : () => setDialogState(
                              () => forceResend = !forceResend,
                            ),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 4,
                          horizontal: 4,
                        ),
                        child: Row(
                          children: [
                            Checkbox(
                              value: forceResend,
                              onChanged: isExecuting
                                  ? null
                                  : (val) => setDialogState(
                                      () => forceResend = val ?? false,
                                    ),
                              activeColor: const Color(0xFF25D366),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const Expanded(
                              child: Text(
                                'Reenviar mesmo para quem já recebeu hoje',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Botão Confirmar Disparo
                    Container(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF25D366), Color(0xFF1DA851)],
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: ElevatedButton.icon(
                        onPressed: isExecuting ? null : executeBulkSend,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: isExecuting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation(
                                    Colors.white,
                                  ),
                                ),
                              )
                            : const Icon(
                                Icons.rocket_launch_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                        label: Text(
                          isExecuting
                              ? 'Enviando...'
                              : 'Confirmar Disparo em Massa',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _previewRow({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
  }) => Row(
    children: [
      Icon(icon, color: color, size: 16),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
      ),
      Text(
        value,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
    ],
  );

  Widget _statusBadge() {
    final ok = _vzapsEnabled && _vzapsConfigured;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: (ok ? const Color(0xFF25D366) : Colors.redAccent).withValues(
          alpha: 0.12,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: (ok ? const Color(0xFF25D366) : Colors.redAccent).withValues(
            alpha: 0.3,
          ),
        ),
      ),
      child: Text(
        ok ? 'ATIVO' : 'INATIVO',
        style: TextStyle(
          color: ok ? const Color(0xFF25D366) : Colors.redAccent,
          fontSize: 10,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _statChip(IconData icon, String label, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: color, size: 14),
      const SizedBox(width: 5),
      Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    ],
  );

  Widget _buildTemplatesCard() => _glass(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header (Toggable)
        InkWell(
          onTap: () {
            setState(() {
              _templatesExpanded = !_templatesExpanded;
            });
          },
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                const Icon(
                  Icons.edit_note_rounded,
                  color: Color(0xFF25D366),
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Templates de Mensagem',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Icon(
                  _templatesExpanded
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.keyboard_arrow_right_rounded,
                  color: Colors.white54,
                ),
              ],
            ),
          ),
        ),
        
        // Expanded Content
        if (_templatesExpanded)
          Padding(
            padding: const EdgeInsets.only(left: 20, right: 20, bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Divider(color: Colors.white12, height: 1),
                const SizedBox(height: 16),
                // Info link Mercado Pago
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF009EE3).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF009EE3).withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        color: Color(0xFF009EE3),
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: RichText(
                          text: TextSpan(
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 12,
                              height: 1.5,
                            ),
                            children: [
                              const TextSpan(
                                text:
                                    'O link de pagamento do Mercado Pago é incluído automaticamente ao final. '
                                    'Para posicioná-lo no meio da mensagem, use a variável ',
                              ),
                              TextSpan(
                                text: '{link}',
                                style: TextStyle(
                                  color: const Color(0xFF009EE3),
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                  background: Paint()
                                    ..color = const Color(
                                      0xFF009EE3,
                                    ).withValues(alpha: 0.12),
                                ),
                              ),
                              const TextSpan(
                                text:
                                    '. Quando o aluno pagar, o status é atualizado automaticamente.',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Chips de variáveis
                _buildVariableChips(),
                const SizedBox(height: 16),

                // Campo: Em atraso
                _templateField(
                  controller: _lateTemplateController,
                  label: 'Mensagem — Aluno em ATRASO',
                  defaultText: _defaultLate,
                  color: Colors.orangeAccent,
                ),
                const SizedBox(height: 14),

                // Campo: Pendente
                _templateField(
                  controller: _pendingTemplateController,
                  label: 'Mensagem — Aluno PENDENTE',
                  defaultText: _defaultPending,
                  color: Colors.amberAccent,
                ),
                const SizedBox(height: 20),

                // Botões de ação: Testar + Salvar
                Row(
                  children: [
                    // Botão Testar
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _vzapsConfigured ? _showTestDialog : null,
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: _vzapsConfigured
                                ? const Color(0xFF25D366).withValues(alpha: 0.5)
                                : Colors.white12,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: Icon(
                          Icons.send_rounded,
                          color: _vzapsConfigured
                              ? const Color(0xFF25D366)
                              : Colors.white24,
                          size: 16,
                        ),
                        label: Text(
                          'Testar',
                          style: TextStyle(
                            color: _vzapsConfigured
                                ? const Color(0xFF25D366)
                                : Colors.white24,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Botão Salvar
                    Expanded(
                      flex: 2,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF25D366), Color(0xFF1DA851)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ElevatedButton.icon(
                          onPressed: _isSaving ? null : _saveTemplates,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: _isSaving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation(Colors.white),
                                  ),
                                )
                              : const Icon(
                                  Icons.save_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                          label: Text(
                            _isSaving ? 'Salvando...' : 'Salvar Templates',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    ),
  );

  /// Chips clicáveis que inserem a variável no campo focado.
  Widget _buildVariableChips() {
    final vars = ['{nome}', '{mes}', '{ct}', '{link}'];
    final colors = [
      Colors.purpleAccent,
      Colors.blueAccent,
      Colors.tealAccent,
      const Color(0xFF009EE3),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: List.generate(vars.length, (i) {
        return GestureDetector(
          onTap: () => _insertVariable(vars[i]),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: colors[i].withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colors[i].withValues(alpha: 0.25)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_rounded, color: colors[i], size: 12),
                const SizedBox(width: 3),
                Text(
                  vars[i],
                  style: TextStyle(
                    color: colors[i],
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  /// Insere a variável na posição do cursor do campo atualmente focado.
  void _insertVariable(String variable) {
    for (final ctrl in [_lateTemplateController, _pendingTemplateController]) {
      if (ctrl.selection.isValid) {
        final text = ctrl.text;
        final sel = ctrl.selection;
        final newText = text.replaceRange(sel.start, sel.end, variable);
        ctrl.value = TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(
            offset: sel.start + variable.length,
          ),
        );
        return;
      }
    }
    // Se nenhum estava focado, insere no campo "atraso"
    _lateTemplateController.text += variable;
  }

  Widget _templateField({
    required TextEditingController controller,
    required String label,
    required String defaultText,
    required Color color,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          TextButton.icon(
            onPressed: () => setState(() => controller.text = ''),
            style: TextButton.styleFrom(
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: Icon(
              Icons.restore_rounded,
              color: color.withValues(alpha: 0.7),
              size: 13,
            ),
            label: Text(
              'Usar padrão',
              style: TextStyle(
                color: color.withValues(alpha: 0.7),
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      TextFormField(
        controller: controller,
        maxLines: 4,
        style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.5),
        decoration: InputDecoration(
          hintText: defaultText,
          hintStyle: TextStyle(
            color: Colors.white.withValues(alpha: 0.2),
            fontSize: 12,
            height: 1.5,
          ),
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.03),
          contentPadding: const EdgeInsets.symmetric(
            vertical: 14,
            horizontal: 16,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: color, width: 1.5),
          ),
        ),
      ),
      // Preview do texto padrão quando campo está vazio
      if (controller.text.trim().isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: color.withValues(alpha: 0.12),
                style: BorderStyle.solid,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_rounded,
                      color: color.withValues(alpha: 0.6),
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Mensagem padrão que será usada:',
                      style: TextStyle(
                        color: color.withValues(alpha: 0.6),
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '$defaultText\n\n[Link do Mercado Pago gerado automaticamente]',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.35),
                    fontSize: 11,
                    height: 1.4,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _buildLogsSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Histórico de Envios',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          _filterSelector(),
        ],
      ),
      const SizedBox(height: 12),
      if (_filteredLogs.isEmpty)
        _buildEmptyLogs()
      else
        ...(_filteredLogs.map(_buildLogCard).toList()),
    ],
  );

  Widget _filterSelector() => Container(
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.04),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _filterBtn('Hoje', 'today'),
        _filterBtn('7 dias', 'week'),
        _filterBtn('Todos', 'all'),
      ],
    ),
  );

  Widget _filterBtn(String label, String value) {
    final active = _filter == value;
    return GestureDetector(
      onTap: () => setState(() => _filter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? const Color(0xFF25D366).withValues(alpha: 0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? const Color(0xFF25D366) : Colors.white38,
            fontSize: 11,
            fontWeight: active ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyLogs() => Container(
    padding: const EdgeInsets.all(32),
    margin: const EdgeInsets.only(top: 8),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.02),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
    ),
    child: const Column(
      children: [
        Icon(Icons.inbox_outlined, color: Colors.white24, size: 40),
        SizedBox(height: 12),
        Text(
          'Nenhum envio encontrado',
          style: TextStyle(color: Colors.white38, fontSize: 14),
        ),
        SizedBox(height: 4),
        Text(
          'Os logs aparecem aqui depois do envio automático das 8h.',
          style: TextStyle(color: Colors.white24, fontSize: 12),
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );

  Widget _buildLogCard(dynamic log) {
    final name = log['studentName'] as String? ?? 'Aluno desconhecido';
    final phone = log['phone'] as String?;
    final kind = log['kind'] as String? ?? '';
    final refMonth = log['referenceMonth'] as String?;
    final sentDate = log['sentDate'] as String? ?? '';
    final whatsappLink = log['whatsappLink'] as String?;
    final whatsappSent = log['whatsappSent'] == true;
    final ts = (log['createdAt'] as num?)?.toInt() ?? 0;
    final dt = DateTime.fromMillisecondsSinceEpoch(ts);
    final timeStr =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

    final isLate = kind == 'student_late';
    final kindColor = isLate ? Colors.orangeAccent : Colors.amberAccent;
    final kindLabel = isLate ? 'Em atraso' : 'Pendente';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: kindColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isLate
                      ? Icons.warning_amber_rounded
                      : Icons.access_time_rounded,
                  color: kindColor,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: kindColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: kindColor.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Text(
                            kindLabel,
                            style: TextStyle(
                              color: kindColor,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (refMonth != null) ...[
                          const SizedBox(width: 6),
                          Text(
                            _formatMonth(refMonth),
                            style: const TextStyle(
                              color: Colors.white38,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(
                          Icons.schedule_rounded,
                          color: Colors.white24,
                          size: 11,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '$sentDate · $timeStr',
                          style: const TextStyle(
                            color: Colors.white24,
                            fontSize: 10,
                          ),
                        ),
                        if (whatsappSent) ...[
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.check_circle_rounded,
                            color: Color(0xFF25D366),
                            size: 11,
                          ),
                          const SizedBox(width: 2),
                          const Text(
                            'WhatsApp',
                            style: TextStyle(
                              color: Color(0xFF25D366),
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (whatsappLink != null && phone != null)
                GestureDetector(
                  onTap: () => _openWhatsapp(whatsappLink),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF25D366).withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF25D366).withValues(alpha: 0.3),
                      ),
                    ),
                    child: const Icon(
                      Icons.chat_rounded,
                      color: Color(0xFF25D366),
                      size: 18,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openWhatsapp(String url) async {
    final uri = Uri.parse(url);
    try {
      final success = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!success) {
        _showSnack('Não foi possível abrir o WhatsApp.', Colors.redAccent);
      }
    } catch (e) {
      _showSnack('Erro ao abrir o WhatsApp: $e', Colors.redAccent);
    }
  }

  String _formatMonth(String refMonth) {
    final parts = refMonth.split('-');
    if (parts.length != 2) return refMonth;
    const months = [
      '',
      'Jan',
      'Fev',
      'Mar',
      'Abr',
      'Mai',
      'Jun',
      'Jul',
      'Ago',
      'Set',
      'Out',
      'Nov',
      'Dez',
    ];
    final m = int.tryParse(parts[1]) ?? 0;
    return '${months[m]}/${parts[0]}';
  }

  Future<void> _askIfPaidInCashMessage(Map<String, dynamic> student) async {
    try {
      final phone = student['phone'] as String?;
      if (phone == null || phone.isEmpty) throw Exception('Telefone não cadastrado.');
      
      final name = student['name'] ?? 'Aluno';
      final refMonth = _formatMonth(student['referenceMonth'] as String);
      
      final message = 'Olá, $name! Tudo bem? A sua mensalidade de $refMonth consta em aberto no nosso sistema. Você por acaso realizou o pagamento em espécie na recepção?';

      final url = Uri.parse(
        'https://api.whatsapp.com/send?phone=$phone&text=${Uri.encodeComponent(message)}',
      );
      final success = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!success) {
        throw Exception('Não foi possível abrir o link do WhatsApp.');
      }
    } catch (e) {
      _showSnack('Erro ao preparar/abrir o WhatsApp: $e', Colors.redAccent);
    }
  }

  Future<void> _sendManualMessage(Map<String, dynamic> student) async {
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      final client = auth.authService.client;
      if (token == null) throw Exception('Token não encontrado.');

      final result =
          await client.action('vzapsActions:getManualMessageForStudent', {
                'token': token,
                'studentId': student['studentId'],
                'paymentId': student['paymentId'],
                'kind': student['kind'],
              })
              as Map<String, dynamic>?;

      if (result == null) throw Exception('Erro ao obter mensagem.');

      final phone = result['phone'] as String;
      final message = result['message'] as String;

      final url = Uri.parse(
        'https://api.whatsapp.com/send?phone=$phone&text=${Uri.encodeComponent(message)}',
      );
      final success = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!success) {
        throw Exception('Não foi possível abrir o link do WhatsApp.');
      }
    } catch (e) {
      _showSnack('Erro ao preparar/abrir o WhatsApp: $e', Colors.redAccent);
    }
  }

  Future<void> _markAsSentManually(Map<String, dynamic> student) async {
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      final client = auth.authService.client;
      if (token == null) throw Exception('Token não encontrado.');

      await client.mutation('notifications:markStudentAsSentManually', {
        'token': token,
        'studentId': student['studentId'],
        'referenceMonth': student['referenceMonth'],
        'kind': student['kind'],
      });

      _showSnack(
        'Envio confirmado para ${student['name']}!',
        Colors.greenAccent.shade700,
      );
      await _load();
    } catch (e) {
      _showSnack('Erro ao confirmar envio: $e', Colors.redAccent);
    }
  }

  Future<void> _markSelectedAsSentManually() async {
    if (_selectedManualStudents.isEmpty) return;
    try {
      final auth = ref.read(authNotifierProvider.notifier);
      final token = await auth.authService.getToken();
      final client = auth.authService.client;
      if (token == null) throw Exception('Token não encontrado.');

      int count = 0;
      for (final uniqueKey in _selectedManualStudents) {
        final student = _manualStudents.firstWhere(
          (s) => '${s['studentId']}_${s['kind']}' == uniqueKey,
        );
        await client.mutation('notifications:markStudentAsSentManually', {
          'token': token,
          'studentId': student['studentId'],
          'referenceMonth': student['referenceMonth'],
          'kind': student['kind'],
        });
        count++;
      }

      _showSnack(
        '$count envios confirmados com sucesso!',
        Colors.greenAccent.shade700,
      );
      _selectedManualStudents.clear();
      await _load();
    } catch (e) {
      _showSnack('Erro ao confirmar envios: $e', Colors.redAccent);
    }
  }

  Widget _buildManualSendSection() {
    return _glass(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.perm_phone_msg_rounded,
                      color: Color(0xFF25D366),
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Envios Manuais de Hoje',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF25D366).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${_manualStudents.where((s) => s['sentToday'] == true).length}/${_manualStudents.length} Enviados',
                    style: const TextStyle(
                      color: Color(0xFF25D366),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Clique no botão de WhatsApp para abrir a conversa com a mensagem de cobrança preenchida. Depois de enviar no WhatsApp, clique em confirmar para marcar como enviado.',
              style: TextStyle(
                color: Colors.white38,
                fontSize: 11,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            if (_manualStudents.isEmpty)
              _buildEmptyManualStudents()
            else ...[
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        final unconfirmed = _manualStudents.where((s) => s['sentToday'] != true).toList();
                        if (_selectedManualStudents.length == unconfirmed.length) {
                          _selectedManualStudents.clear();
                        } else {
                          for (final s in unconfirmed) {
                            _selectedManualStudents.add('${s['studentId']}_${s['kind']}');
                          }
                        }
                      });
                    },
                    icon: Icon(
                      _selectedManualStudents.length == _manualStudents.where((s) => s['sentToday'] != true).length && _manualStudents.where((s) => s['sentToday'] != true).isNotEmpty
                          ? Icons.deselect_rounded
                          : Icons.select_all_rounded,
                      size: 16,
                      color: Colors.white70,
                    ),
                    label: Text(
                      _selectedManualStudents.length == _manualStudents.where((s) => s['sentToday'] != true).length && _manualStudents.where((s) => s['sentToday'] != true).isNotEmpty
                          ? 'Desmarcar Todos'
                          : 'Selecionar Todos',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ),
                  const Spacer(),
                  if (_selectedManualStudents.isNotEmpty)
                    ElevatedButton.icon(
                      onPressed: _markSelectedAsSentManually,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF25D366),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      icon: const Icon(Icons.check_circle_rounded, size: 16),
                      label: Text('Confirmar (${_selectedManualStudents.length})'),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              ...(_manualStudents
                  .map(
                    (s) =>
                        _buildManualStudentCard(Map<String, dynamic>.from(s)),
                  )
                  .toList()),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyManualStudents() => Container(
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.01),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.white.withValues(alpha: 0.04)),
    ),
    child: const Column(
      children: [
        Icon(
          Icons.check_circle_outline_rounded,
          color: Color(0xFF25D366),
          size: 36,
        ),
        SizedBox(height: 10),
        Text(
          'Nenhum aluno elegível hoje',
          style: TextStyle(
            color: Colors.white60,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: 4),
        Text(
          'Todos os alunos pendentes e atrasados já receberam ou não há cobranças hoje!',
          style: TextStyle(color: Colors.white24, fontSize: 11),
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );

  Widget _buildManualStudentCard(Map<String, dynamic> student) {
    final bool isLate = student['kind'] == 'student_late';
    final bool sentToday = student['sentToday'] == true;
    final String refMonth = student['referenceMonth'] as String;
    final String? phone = student['phone'] as String?;
    final bool hasPhone = phone != null && phone.trim().isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.02),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: sentToday
              ? const Color(0xFF25D366).withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.05),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (!sentToday)
                Checkbox(
                  value: _selectedManualStudents.contains('${student['studentId']}_${student['kind']}'),
                  onChanged: (val) {
                    setState(() {
                      final key = '${student['studentId']}_${student['kind']}';
                      if (val == true) {
                        _selectedManualStudents.add(key);
                      } else {
                        _selectedManualStudents.remove(key);
                      }
                    });
                  },
                  activeColor: const Color(0xFF25D366),
                  checkColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.5)),
                ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isLate
                      ? Colors.amber.withValues(alpha: 0.1)
                      : Colors.cyan.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isLate ? Icons.warning_amber_rounded : Icons.schedule_rounded,
                  color: isLate ? Colors.amber : Colors.cyan,
                  size: 16,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student['name'] ?? '',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          hasPhone ? phone : '⚠️ Sem número cadastrado',
                          style: TextStyle(
                            color: hasPhone ? Colors.white38 : Colors.orangeAccent,
                            fontSize: 11,
                            fontWeight: hasPhone ? FontWeight.normal : FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Ref: ${_formatMonth(refMonth)}',
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: sentToday
                ? const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: Color(0xFF25D366),
                        size: 18,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Enviado',
                        style: TextStyle(
                          color: Color(0xFF25D366),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      if (hasPhone) ...[
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.orangeAccent,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () => _askIfPaidInCashMessage(student),
                          icon: const Icon(Icons.help_outline_rounded, size: 16),
                          label: const Text('Dinheiro?', style: TextStyle(fontSize: 12)),
                        ),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF25D366),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () => _sendManualMessage(student),
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: const Text('WhatsApp', style: TextStyle(fontSize: 12)),
                        ),
                      ] else
                        const Tooltip(
                          message: 'Aluno sem número de telefone cadastrado',
                          child: Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            child: Icon(
                              Icons.open_in_new_rounded,
                              color: Colors.white24,
                              size: 16,
                            ),
                          ),
                        ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white70,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => _markAsSentManually(student),
                        icon: const Icon(Icons.check_circle_outline_rounded, size: 16),
                        label: const Text('Confirmar', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _glass({required Widget child}) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: child,
      ),
    ),
  );
}
