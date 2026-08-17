import 'dart:ui';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import 'whatsapp_automation_page.dart';
import 'package:go_router/go_router.dart';

class VzapsIntegrationPage extends ConsumerStatefulWidget {
  const VzapsIntegrationPage({super.key});

  @override
  ConsumerState<VzapsIntegrationPage> createState() => _VzapsIntegrationPageState();
}

class _VzapsIntegrationPageState extends ConsumerState<VzapsIntegrationPage>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  String? _error;

  bool _vzapsEnabled = false;
  bool _isVzapsConfigured = false; // Indica se as credenciais globais estão ativas no backend

  late final AnimationController _contentAnimationController;

  @override
  void initState() {
    super.initState();

    _contentAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _loadConfigs();
  }

  @override
  void dispose() {
    _contentAnimationController.dispose();
    super.dispose();
  }

  Future<void> _loadConfigs() async {
    setState(() => _isLoading = true);
    _error = null;

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final vzapsConfig = await client.query('cts:getVzapsConfig', {
        'token': token,
      });

      if (vzapsConfig != null) {
        setState(() {
          _vzapsEnabled = vzapsConfig['vzapsEnabled'] ?? false;
          _isVzapsConfigured = (vzapsConfig['vzapsClientTokenConfigured'] ?? false) &&
                               (vzapsConfig['vzapsClientSecretConfigured'] ?? false) &&
                               (vzapsConfig['vzapsInstanceTokenConfigured'] ?? false);
        });
      }

      if (mounted) {
        setState(() => _isLoading = false);
        await _contentAnimationController.forward(from: 0.0);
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

  Future<void> _saveVzapsConfig() async {
    setState(() => _isLoading = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      await client.mutation('cts:updateVzapsConfig', {
        'token': token,
        'vzapsEnabled': _vzapsEnabled,
      });

      await _loadConfigs();
      _showSnackBar('Integração de WhatsApp salva com sucesso!', Colors.greenAccent.shade700);
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _showVzapsTestDialog() async {
    final phoneController = TextEditingController();
    final messageController = TextEditingController(
      text: 'Olá! Esta é uma mensagem de teste enviada a partir das configurações do FightFlow.',
    );
    bool testing = false;

    unawaited(showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF111111),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
              ),
              title: const Row(
                children: [
                  Icon(Icons.send_rounded, color: Color(0xFF25D366), size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Testar Envio WhatsApp',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Digite um número de telefone com DDD (somente números) para receber a mensagem de teste enviada pelo número central.',
                    style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Ex: 11999998888',
                      hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3), fontSize: 13),
                      labelText: 'Telefone do Destinatário',
                      labelStyle: const TextStyle(color: Color(0xFF25D366), fontSize: 13),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFF25D366)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: messageController,
                    maxLines: 3,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'Mensagem',
                      labelStyle: const TextStyle(color: Color(0xFF25D366), fontSize: 13),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFF25D366)),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: testing ? null : () => context.pop(),
                  child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: testing
                      ? null
                      : () async {
                          final testPhone = phoneController.text.trim();
                          if (testPhone.isEmpty) {
                            _showSnackBar('Digite um número de telefone.', Colors.redAccent);
                            return;
                          }

                          setDialogState(() => testing = true);

                          try {
                            final authProvider = ref.read(authNotifierProvider.notifier);
                            final token = await authProvider.authService.getToken();
                            final client = authProvider.authService.client;

                            if (token == null) throw Exception('Token não encontrado.');

                            final result = await client.action('vzapsActions:sendTestWhatsappMessage', {
                              'token': token,
                              'phone': testPhone,
                              'message': messageController.text.trim(),
                            });

                            if (!context.mounted) return;
                            context.pop();

                            if (result != null && result['success'] == true) {
                              _showSnackBar('Mensagem de teste enviada com sucesso!', Colors.green);
                            } else {
                              final err = result != null ? result['error'] : 'Erro desconhecido';
                              _showSnackBar('Falha no teste: $err', Colors.redAccent);
                            }
                          } catch (e) {
                            if (context.mounted) {
                              context.pop();
                              _showSnackBar('Erro ao testar envio: $e', Colors.redAccent);
                            }
                          }
                        },
                  child: testing
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation(Colors.white),
                          ),
                        )
                      : const Text('Enviar Teste', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    ));
  }

  void _showSnackBar(String text, Color bgColor) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildAnimatedWidget({required int delay, required Widget child}) {
    final animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _contentAnimationController,
        curve: Interval(
          (delay / 1000).clamp(0.0, 1.0),
          ((delay + 400) / 1000).clamp(0.0, 1.0),
          curve: Curves.easeOutCubic,
        ),
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, widget) {
        return Opacity(
          opacity: animation.value,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - animation.value)),
            child: widget,
          ),
        );
      },
      child: child,
    );
  }

  Widget _buildGlassContainer({required Widget child, EdgeInsetsGeometry? padding}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 1.0,
            ),
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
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
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          'WhatsApp (VZAPS)',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
      ),
      body: AnimatedBackground(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF25D366)),
                ),
              )
            : SafeArea(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 40.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null)
                        _buildAnimatedWidget(
                          delay: 0,
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            margin: const EdgeInsets.only(bottom: 24),
                            decoration: BoxDecoration(
                              color: Colors.redAccent.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.redAccent.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              _error!,
                              style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                            ),
                          ),
                        ),

                      _buildAnimatedWidget(
                        delay: 100,
                        child: _buildGlassContainer(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Header da Integração
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF25D366).withValues(alpha: 0.12),
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.chat_bubble_outline_rounded,
                                      color: Color(0xFF25D366),
                                      size: 28,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'WhatsApp Centralizado',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          _isVzapsConfigured
                                              ? 'Serviço Centralizado Ativo'
                                              : 'Aguardando Ativação Global',
                                          style: TextStyle(
                                            color: _isVzapsConfigured
                                                ? Colors.greenAccent
                                                : Colors.amberAccent,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              const Divider(color: Colors.white10),
                              const SizedBox(height: 16),

                              // Descritivo Principal
                              const Text(
                                'Agora as automações de WhatsApp do FightFlow funcionam de maneira centralizada e simplificada. '
                                'Todo o disparo de mensagens para lembretes de cobrança e pendências financeiras será feito por meio de nossa conta oficial de suporte da plataforma.',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                '🔒 Você não precisa criar chaves de API, pagar assinaturas adicionais de WhatsApp ou escanear QR codes para fazer disparos.',
                                style: TextStyle(
                                  color: Colors.white60,
                                  fontSize: 12.5,
                                  height: 1.45,
                                ),
                              ),
                              const SizedBox(height: 24),

                              // Status do Servidor Alerta
                              if (!_isVzapsConfigured)
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  margin: const EdgeInsets.only(bottom: 24),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: Colors.amber.withValues(alpha: 0.2)),
                                  ),
                                  child: const Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Icon(Icons.warning_amber_rounded, color: Colors.amber, size: 20),
                                      SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          'Aviso: O serviço de WhatsApp ainda não foi ativado globalmente pelo administrador do FightFlow. O envio de mensagens não funcionará temporariamente. Entre em contato com o suporte para mais detalhes.',
                                          style: TextStyle(color: Colors.amber, fontSize: 12, height: 1.4),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                              // Toggle do Cliente
                              if (_isVzapsConfigured) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.02),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Enviar Cobranças pelo WhatsApp',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            SizedBox(height: 2),
                                            Text(
                                              'Ativa o robô de lembrete diário para os alunos.',
                                              style: TextStyle(
                                                color: Colors.white38,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Switch(
                                        value: _vzapsEnabled,
                                        activeThumbColor: const Color(0xFF25D366),
                                        activeTrackColor: const Color(0xFF25D366).withValues(alpha: 0.3),
                                        inactiveThumbColor: Colors.grey.shade400,
                                        inactiveTrackColor: Colors.white12,
                                        onChanged: (val) {
                                          setState(() {
                                            _vzapsEnabled = val;
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 24),
                              ],

                              // Ações
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: _isVzapsConfigured ? _showVzapsTestDialog : null,
                                      icon: const Icon(Icons.send_rounded, size: 16),
                                      label: const Text(
                                        'Testar Envio',
                                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: const Color(0xFF25D366),
                                        disabledForegroundColor: Colors.white12,
                                        side: BorderSide(
                                          color: _isVzapsConfigured
                                              ? const Color(0xFF25D366).withValues(alpha: 0.3)
                                              : Colors.white12,
                                        ),
                                        padding: const EdgeInsets.symmetric(vertical: 14),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(builder: (_) => const WhatsappAutomationPage()),
                                        );
                                      },
                                      icon: const Icon(Icons.tune_rounded, size: 16),
                                      label: const Text(
                                        'Templates e Logs',
                                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
                                        padding: const EdgeInsets.symmetric(vertical: 14),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Botão principal de Salvar
                              if (_isVzapsConfigured)
                                Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFF25D366), Color(0xFF197739)],
                                    ),
                                  ),
                                  child: ElevatedButton(
                                    onPressed: _saveVzapsConfig,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      shadowColor: Colors.transparent,
                                      padding: const EdgeInsets.symmetric(vertical: 16),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: const Text(
                                      'Salvar Alterações',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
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
      ),
    );
  }
}
