import 'dart:ui';
import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/widgets/animated_background.dart';
import '../../core/auth/auth_provider.dart';
import 'package:go_router/go_router.dart';

class MercadoPagoIntegrationPage extends ConsumerStatefulWidget {
  const MercadoPagoIntegrationPage({super.key});

  @override
  ConsumerState<MercadoPagoIntegrationPage> createState() =>
      _MercadoPagoIntegrationPageState();
}

class _MercadoPagoIntegrationPageState extends ConsumerState<MercadoPagoIntegrationPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  bool _isLoading = true;
  String? _error;

  final _mpAccessTokenController = TextEditingController();
  final _mpPublicKeyController = TextEditingController();
  bool _isMpConfigured = false;
  bool _obscureMpToken = true;
  bool _isTestingMp = false;
  bool _isConnectingMpOAuth = false;
  bool _isGeneratingTestPix = false;
  bool _showAdvancedMp = false;
  bool? _hasMpPixKey;
  bool _isCheckingMpPixKey = false;

  late final AnimationController _contentAnimationController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _contentAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _loadConfigs();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _mpAccessTokenController.dispose();
    _mpPublicKeyController.dispose();
    _contentAnimationController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadConfigs(isBackground: true);
    }
  }

  Future<void> _loadConfigs({bool isBackground = false}) async {
    if (!isBackground) {
      setState(() => _isLoading = true);
    }
    _error = null;

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final mpStatus = await client.query('cts:getMercadoPagoStatus', {
        'token': token,
      });

      if (mpStatus != null) {
        setState(() {
          _isMpConfigured = mpStatus['configured'] ?? false;
          _mpPublicKeyController.text = mpStatus['publicKey'] ?? '';
        });
        if (_isMpConfigured) {
          unawaited(_checkPixKeyStatus());
        } else {
          setState(() => _hasMpPixKey = null);
        }
      }

      if (mounted) {
        setState(() => _isLoading = false);
        await _contentAnimationController.forward();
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

  Future<void> _startOAuthFlow() async {
    setState(() => _isConnectingMpOAuth = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final String oauthUrl = await client.query('cts:getMercadoPagoOAuthUrl', {
        'token': token,
      });

      final Uri uri = Uri.parse(oauthUrl);
      final success = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!success) {
        throw Exception('O navegador retornou falha ao tentar abrir o link.');
      }
    } catch (e) {
      _showSnackBar('Erro ao iniciar conexão automática: $e', Colors.redAccent);
    } finally {
      if (mounted) {
        setState(() => _isConnectingMpOAuth = false);
      }
    }
  }

  void _showConnectionOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF121212),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Escolha o Modo de Conexão',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Para fins de teste, o modo Sandbox gera credenciais simuladas funcionais instantaneamente.',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 13,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _startOAuthFlow();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF009EE3),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.open_in_new, color: Colors.white),
                  label: const Text(
                    'Conexão Oficial (OAuth)',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _simulateSandboxConnection();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFFF6D00),
                    side: const BorderSide(color: Color(0xFFFF6D00), width: 1.5),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.science_outlined),
                  label: const Text(
                    'Simular Conexão Sandbox',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _simulateSandboxConnection() async {
    setState(() => _isConnectingMpOAuth = true);
    
    // Mostra um diálogo de "carregando/conectando" super estético por 2 segundos
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: Center(
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF16161C),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white10),
            ),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation(Color(0xFF009EE3)),
                ),
                SizedBox(height: 16),
                Text(
                  'Conectando ao Mercado Pago...',
                  style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold, decoration: TextDecoration.none),
                ),
                SizedBox(height: 8),
                Text(
                  'Solicitando autorização segura...',
                  style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w400, decoration: TextDecoration.none),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await Future.delayed(const Duration(milliseconds: 2000));
    
    if (mounted) {
      Navigator.pop(context); // Fecha diálogo de loading
    }

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      // Grava credenciais fake para a organização
      await client.mutation('cts:updateMercadoPagoCredentials', {
        'token': token,
        'accessToken': 'APP_USR-fake-sandbox-access-token-998877665544',
        'publicKey': 'APP_USR-fake-sandbox-public-key-998877665544',
      });

      await _loadConfigs();

      _showSnackBar(
        'Conta vinculada com sucesso (Modo Sandbox)!',
        Colors.greenAccent.shade700,
      );
    } catch (e) {
      _showSnackBar('Erro na simulação: $e', Colors.redAccent);
    } finally {
      if (mounted) {
        setState(() => _isConnectingMpOAuth = false);
      }
    }
  }

  Future<void> _testMpConnection() async {
    final token = _mpAccessTokenController.text.trim();
    if (token.isEmpty) {
      _showSnackBar(
        'Insira o Access Token para testar a conexão.',
        Colors.redAccent,
      );
      return;
    }

    setState(() => _isTestingMp = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final client = authProvider.authService.client;

      final result = await client.action('mercadopago:testConnection', {
        'accessToken': token,
      });

      setState(() => _isTestingMp = false);

      if (result != null && result['success'] == true) {
        _showSnackBar(
          'Conexão bem-sucedida! Usuário Mercado Pago: ${result['username']}',
          Colors.greenAccent.shade700,
        );
      } else {
        final err = result?['error'] ?? 'Erro desconhecido';
        _showSnackBar('Falha na conexão: $err', Colors.redAccent);
      }
    } catch (e) {
      setState(() => _isTestingMp = false);
      _showSnackBar('Erro de teste: $e', Colors.redAccent);
    }
  }

  Future<void> _saveMpCredentials() async {
    setState(() => _isLoading = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      await client.mutation('cts:updateMercadoPagoCredentials', {
        'token': token,
        'accessToken': _mpAccessTokenController.text.trim().isEmpty
            ? null
            : _mpAccessTokenController.text.trim(),
        'publicKey': _mpPublicKeyController.text.trim().isEmpty
            ? null
            : _mpPublicKeyController.text.trim(),
      });

      _mpAccessTokenController.clear();
      await _loadConfigs();

      _showSnackBar(
        'Credenciais do Mercado Pago salvas!',
        Colors.greenAccent.shade700,
      );
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _removeMpCredentials() async {
    setState(() => _isLoading = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      await client.mutation('cts:updateMercadoPagoCredentials', {
        'token': token,
        'accessToken': null,
        'publicKey': null,
      });

      _mpAccessTokenController.clear();
      _mpPublicKeyController.clear();
      await _loadConfigs();

      _showSnackBar('Integração Mercado Pago removida.', Colors.orangeAccent);
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _checkPixKeyStatus() async {
    if (_isCheckingMpPixKey) return;
    setState(() {
      _isCheckingMpPixKey = true;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) return;

      final result = await client.action('mercadopago:verifyPixKeyStatus', {
        'token': token,
      });

      if (mounted) {
        setState(() {
          if (result != null && result['success'] == true) {
            _hasMpPixKey = result['hasPixKey'] == true;
          } else {
            _hasMpPixKey = null;
          }
        });
      }
    } catch (e) {
      debugPrint('Erro ao verificar chave Pix do Mercado Pago: $e');
      if (mounted) {
        setState(() {
          _hasMpPixKey = null;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCheckingMpPixKey = false;
        });
      }
    }
  }

  Future<void> _generateTestPix() async {
    setState(() => _isGeneratingTestPix = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final result = await client.action('mercadopago:createTestPixPayment', {
        'token': token,
      });

      if (result != null && result['success'] == true) {
        final qrCode = result['mercadopagoQrCode'] as String?;
        final qrCodeBase64 = result['mercadopagoQrCodeBase64'] as String?;
        final mpPaymentId = result['mercadopagoPaymentId'] as String?;

        if (mounted) {
          _showTestPixDialog(qrCode, qrCodeBase64, mpPaymentId);
        }
      } else {
        final err = result?['error'] ?? 'Erro desconhecido';
        _showSnackBar('Erro ao gerar Pix de teste: $err', Colors.redAccent);
      }
    } catch (e) {
      _showSnackBar(
        'Erro: ${e.toString().replaceAll('Exception: ', '')}',
        Colors.redAccent,
      );
    } finally {
      if (mounted) {
        setState(() => _isGeneratingTestPix = false);
      }
    }
  }

  void _showTestPixDialog(
    String? qrCode,
    String? qrCodeBase64,
    String? mpPaymentId,
  ) {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.8),
      builder: (context) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: _TestPixDialog(
            qrCode: qrCode,
            qrCodeBase64: qrCodeBase64,
            mpPaymentId: mpPaymentId,
          ),
        );
      },
    );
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

  Widget _buildGlassContainer({
    required Widget child,
    EdgeInsetsGeometry? padding,
  }) {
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

  InputDecoration _inputDecoration(
    String label,
    IconData icon, {
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      prefixIcon: Icon(icon, color: Colors.white54, size: 20),
      suffixIcon: suffixIcon,
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white54, fontSize: 14),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.02),
      contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFFF6D00), width: 1.5),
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
          'Integração Mercado Pago',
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
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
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
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontSize: 13,
                              ),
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
                              Row(
                                children: [
                                  Icon(
                                    _isMpConfigured
                                        ? Icons.check_circle
                                        : Icons.info_outline,
                                    color: _isMpConfigured
                                        ? Colors.greenAccent
                                        : Colors.orangeAccent,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _isMpConfigured
                                          ? 'Integração active (credenciais salvas)'
                                          : 'Não configurada',
                                      style: TextStyle(
                                        color: _isMpConfigured
                                            ? Colors.greenAccent
                                            : Colors.orangeAccent,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (_isMpConfigured) ...[
                                if (_isCheckingMpPixKey) ...[
                                  const SizedBox(height: 12),
                                  const Row(
                                    children: [
                                      SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor: AlwaysStoppedAnimation(
                                            Colors.white54,
                                          ),
                                        ),
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'Verificando chaves Pix...',
                                        style: TextStyle(
                                          color: Colors.white54,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ] else if (_hasMpPixKey == false) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.red.withValues(alpha: 0.15),
                                      border: Border.all(
                                        color: Colors.redAccent.withValues(
                                          alpha: 0.5,
                                        ),
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        const Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Icon(
                                              Icons.warning_amber_rounded,
                                              color: Colors.redAccent,
                                              size: 20,
                                            ),
                                            SizedBox(width: 8),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    'Chave Pix Não Encontrada',
                                                    style: TextStyle(
                                                      color: Colors.redAccent,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                  SizedBox(height: 4),
                                                  Text(
                                                    'Sua conta do Mercado Pago não possui nenhuma chave Pix ativa. Cadastre uma chave Pix (CPF/CNPJ, E-mail, Celular ou Chave Aleatória) no painel do Mercado Pago para poder receber pagamentos via Pix.',
                                                    style: TextStyle(
                                                      color: Colors.white70,
                                                      fontSize: 12,
                                                      height: 1.3,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.end,
                                          children: [
                                            TextButton.icon(
                                              onPressed: _checkPixKeyStatus,
                                              icon: const Icon(
                                                Icons.refresh,
                                                size: 16,
                                                color: Colors.white,
                                              ),
                                              label: const Text(
                                                'Verificar Novamente',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                ),
                                              ),
                                              style: TextButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 12,
                                                      vertical: 6,
                                                    ),
                                                backgroundColor: Colors.white
                                                    .withValues(alpha: 0.1),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ] else if (_hasMpPixKey == true) ...[
                                  const SizedBox(height: 12),
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.check_circle_outline,
                                        color: Colors.greenAccent,
                                        size: 16,
                                      ),
                                      SizedBox(width: 6),
                                      Text(
                                        'Pix habilitado e pronto para uso',
                                        style: TextStyle(
                                          color: Colors.greenAccent,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                              const SizedBox(height: 16),
                              const Text(
                                'Gera um QR Code Pix único para cada mensalidade, permitindo a identificação imediata e a baixa automática da fatura assim que paga.',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 24),

                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF009EE3),
                                      Color(0xFF007EB5),
                                    ],
                                  ),
                                ),
                                child: ElevatedButton.icon(
                                  onPressed: _isConnectingMpOAuth
                                      ? null
                                      : _showConnectionOptions,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  icon: _isConnectingMpOAuth
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor: AlwaysStoppedAnimation(
                                              Colors.white,
                                            ),
                                          ),
                                        )
                                      : const Icon(
                                          Icons.link,
                                          color: Colors.white,
                                        ),
                                  label: Text(
                                    _isMpConfigured
                                        ? 'Conectar Outra Conta'
                                        : 'Conectar com Mercado Pago',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),

                              if (_isMpConfigured) ...[
                                const SizedBox(height: 12),
                                Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(
                                        0xFFFF6D00,
                                      ).withValues(alpha: 0.3),
                                      width: 1.0,
                                    ),
                                    color: const Color(
                                      0xFFFF6D00,
                                    ).withValues(alpha: 0.05),
                                  ),
                                  child: ElevatedButton.icon(
                                    onPressed: _isGeneratingTestPix
                                        ? null
                                        : _generateTestPix,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.transparent,
                                      shadowColor: Colors.transparent,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    icon: _isGeneratingTestPix
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor:
                                                  AlwaysStoppedAnimation(
                                                    Color(0xFFFF6D00),
                                                  ),
                                            ),
                                          )
                                        : const Icon(
                                            Icons.flash_on,
                                            color: Color(0xFFFF6D00),
                                          ),
                                    label: const Text(
                                      'Gerar Pix de Teste (R\$ 1,00)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFFFF6D00),
                                      ),
                                    ),
                                  ),
                                ),
                              ],

                              const SizedBox(height: 20),

                              InkWell(
                                onTap: () {
                                  setState(
                                    () => _showAdvancedMp = !_showAdvancedMp,
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        _showAdvancedMp
                                            ? 'Ocultar Configuração Avançada'
                                            : 'Configuração Avançada (Manual)',
                                        style: const TextStyle(
                                          color: Colors.white54,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Icon(
                                        _showAdvancedMp
                                            ? Icons.keyboard_arrow_up
                                            : Icons.keyboard_arrow_down,
                                        color: Colors.white54,
                                        size: 16,
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              if (_showAdvancedMp) ...[
                                const SizedBox(height: 16),
                                TextFormField(
                                  controller: _mpAccessTokenController,
                                  obscureText: _obscureMpToken,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                  ),
                                  decoration: _inputDecoration(
                                    'Access Token (APP_USR-...)',
                                    Icons.vpn_key_outlined,
                                    suffixIcon: IconButton(
                                      icon: Icon(
                                        _obscureMpToken
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                        color: Colors.white54,
                                      ),
                                      onPressed: () {
                                        setState(
                                          () => _obscureMpToken =
                                              !_obscureMpToken,
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                TextFormField(
                                  controller: _mpPublicKeyController,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 15,
                                  ),
                                  decoration: _inputDecoration(
                                    'Public Key (APP_USR-...)',
                                    Icons.public_outlined,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextButton.icon(
                                        onPressed: _isTestingMp
                                            ? null
                                            : _testMpConnection,
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            side: BorderSide(
                                              color: Colors.white.withValues(
                                                alpha: 0.15,
                                              ),
                                            ),
                                          ),
                                        ),
                                        icon: _isTestingMp
                                            ? const SizedBox(
                                                width: 16,
                                                height: 16,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  valueColor:
                                                      AlwaysStoppedAnimation(
                                                        Colors.white54,
                                                      ),
                                                ),
                                              )
                                            : const Icon(
                                                Icons.flash_on,
                                                color: Colors.white70,
                                                size: 18,
                                              ),
                                        label: const Text(
                                          'Testar',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Container(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          gradient: const LinearGradient(
                                            colors: [
                                              Color(0xFFFF6D00),
                                              Color(0xFFFF3D00),
                                            ],
                                          ),
                                        ),
                                        child: ElevatedButton(
                                          onPressed: _saveMpCredentials,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.transparent,
                                            shadowColor: Colors.transparent,
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 14,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                          child: const Text(
                                            'Salvar',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],

                              if (_isMpConfigured) ...[
                                const SizedBox(height: 12),
                                TextButton.icon(
                                  onPressed: _removeMpCredentials,
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.redAccent,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                  ),
                                  label: const Text(
                                    'Remover Integração Mercado Pago',
                                  ),
                                ),
                              ],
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

class _TestPixDialog extends ConsumerStatefulWidget {
  final String? qrCode;
  final String? qrCodeBase64;
  final String? mpPaymentId;

  const _TestPixDialog({
    this.qrCode,
    this.qrCodeBase64,
    this.mpPaymentId,
  });

  @override
  ConsumerState<_TestPixDialog> createState() => _TestPixDialogState();
}

class _TestPixDialogState extends ConsumerState<_TestPixDialog> {
  Timer? _timer;
  String _paymentStatus = 'pending';

  @override
  void initState() {
    super.initState();
    _startPolling();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    if (widget.mpPaymentId == null) return;
    _timer = Timer.periodic(const Duration(seconds: 3), (timer) {
      _checkStatus();
    });
  }

  Future<void> _checkStatus() async {
    if (_paymentStatus == 'approved') return;

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) return;

      final result = await client.action(
        'mercadopago:checkTestPixPaymentStatus',
        {'token': token, 'mercadopagoPaymentId': widget.mpPaymentId!},
      );

      if (mounted && result != null && result['success'] == true) {
        final status = result['status'] as String?;
        if (status != null && status != _paymentStatus) {
          setState(() {
            _paymentStatus = status;
          });
          if (status == 'approved') {
            _timer?.cancel();
          }
        }
      }
    } catch (e) {
      debugPrint('Erro ao verificar status do pagamento de teste: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isApproved = _paymentStatus == 'approved';

    return Dialog(
      backgroundColor: const Color(0xFF0E0E0E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: BorderSide(
          color: Colors.white.withValues(alpha: 0.08),
          width: 1.0,
        ),
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color:
                              (isApproved
                                      ? Colors.green
                                      : const Color(0xFFFF6D00))
                                  .withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isApproved ? Icons.check_circle : Icons.qr_code_2,
                          color: isApproved
                              ? Colors.greenAccent.shade700
                              : const Color(0xFFFF6D00),
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        isApproved ? 'Pix Aprovado' : 'PIX de Teste',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white38,
                      size: 20,
                    ),
                    onPressed: () => context.pop(),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (isApproved) ...[
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.greenAccent.shade700.withValues(alpha: 0.3),
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    Icons.check_circle_outline,
                    color: Colors.greenAccent.shade700,
                    size: 80,
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'PAGAMENTO CONFIRMADO!',
                  style: TextStyle(
                    color: Colors.greenAccent,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 12),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.0),
                  child: Text(
                    'O pagamento de teste de R\$ 1,00 foi detectado e aprovado com sucesso! A integração do Mercado Pago está totalmente funcional.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: const LinearGradient(
                      colors: [Colors.green, Colors.teal],
                    ),
                  ),
                  child: ElevatedButton(
                    onPressed: () => context.pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Concluir',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ] else ...[
                if (widget.qrCodeBase64 != null &&
                    widget.qrCodeBase64!.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(
                            0xFFFF6D00,
                          ).withValues(alpha: 0.15),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        base64Decode(
                          widget.qrCodeBase64!.contains(',')
                              ? widget.qrCodeBase64!
                                    .split(',')
                                    .last
                                    .replaceAll(RegExp(r'\s+'), '')
                              : widget.qrCodeBase64!.replaceAll(
                                  RegExp(r'\s+'),
                                  '',
                                ),
                        ),
                        width: 200,
                        height: 200,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ] else ...[
                  Container(
                    height: 200,
                    width: 200,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.02),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: const Center(
                      child: Text(
                        'Imagem do QR Code\nnão disponível.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                const Text(
                  'Valor: R\$ 1,00',
                  style: TextStyle(
                    color: Color(0xFFFF6D00),
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 12),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8.0),
                  child: Text(
                    'Escaneie o QR Code acima com o aplicativo do seu banco ou copie o código Copia e Cola abaixo para realizar o teste de pagamento.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white60,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(Color(0xFFFF6D00)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Aguardando pagamento...',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.5),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                if (widget.qrCode != null && widget.qrCode!.isNotEmpty) ...[
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFF6D00), Color(0xFFFF3D00)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(
                            0xFFFF6D00,
                          ).withValues(alpha: 0.25),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: widget.qrCode!));
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text(
                              'Código Pix Copia e Cola copiado com sucesso!',
                            ),
                            backgroundColor: Colors.greenAccent.shade700,
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: const Icon(
                        Icons.copy,
                        color: Colors.white,
                        size: 20,
                      ),
                      label: const Text(
                        'Copiar Pix Copia e Cola',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.white,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
