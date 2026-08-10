import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:ui';

import 'package:video_player/video_player.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/config/app_config.dart';
import '../../../core/config/dynamic_config_service.dart';
import '../../../core/widgets/flow_logo.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _otpController = TextEditingController();
  bool _obscurePassword = true;
  VideoPlayerController? _videoController;
  bool _isLoginMode = true;
  bool _isLoading = false;
  String? _errorMsg;
  bool _showForm = false;
  int _step = 1;
  bool _rememberUsername = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      final config = ref.read(appConfigProvider);
      final customVideoUrl = ref.read(appVideoUrlProvider);

      if (customVideoUrl != null && customVideoUrl.isNotEmpty) {
        try {
          _videoController = VideoPlayerController.networkUrl(Uri.parse(customVideoUrl));
          _videoController!.initialize().then((_) {
            _videoController!.setLooping(true);
            _videoController!.setVolume(0.0);
            _videoController!.play();
            if (mounted) setState(() {});
          }).catchError((e) {
            print('Erro ao inicializar vídeo remoto ($customVideoUrl): $e. Usando padrão local.');
            _loadLocalVideoFallback(config);
          });
        } catch (e) {
          print('Erro no plugin de vídeo remoto: $e. Usando padrão local.');
          _loadLocalVideoFallback(config);
        }
      } else {
        _loadLocalVideoFallback(config);
      }
    });
  }

  void _loadLocalVideoFallback(AppConfig config) {
    String? videoPath;
    if (config.flavor == Flavor.barber) {
      videoPath = 'assets/videos/barberflow_login.mp4';
    } else if (config.flavor == Flavor.grillflow) {
      videoPath = 'assets/videos/grillflow_login.mp4';
    } else if (config.flavor == Flavor.tracker) {
      videoPath = 'assets/videos/sentinelaGpsLogin.mp4';
    } else if (config.flavor == Flavor.flowos) {
      videoPath = 'assets/videos/flowos_login.mp4';
    }

    if (videoPath != null) {
      try {
        _videoController = VideoPlayerController.asset(videoPath);
        _videoController!.initialize().then((_) {
          _videoController!.setLooping(true);
          _videoController!.setVolume(0.0);
          _videoController!.play();
          if (mounted) setState(() {});
        }).catchError((e) {
          print('Vídeo local não suportado ou erro ao carregar: $e');
        });
      } catch (e) {
        print('Erro no plugin de vídeo local: $e');
      }
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();
    final rawLogin = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (rawLogin.isEmpty || password.isEmpty) return;

    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });

    try {
      // Passa o input bruto (username ou email) diretamente
      await ref.read(authStateProvider.notifier).login(rawLogin, password);
      // AuthNotifier.state = true → o roteador navega automaticamente
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.message;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = 'Ocorreu um erro inesperado.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleRegister() async {
    FocusScope.of(context).unfocus();
    final rawEmail = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (rawEmail.isEmpty || password.isEmpty) return;

    // Para registro (cadastro), precisamos de um e-mail válido. Se digitou apenas username, cria fallback.
    final email = rawEmail.contains('@') ? rawEmail : '$rawEmail@flowos.com';

    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });

    try {
      // Registro é restrito a admins — esta rota não é exibida para usuários normais,
      // mas mantemos a lógica aqui para o fluxo de onboarding futuro.
      await ref.read(authStateProvider.notifier).login(email, password);
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.message;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = 'Ocorreu um erro inesperado.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleVerifyOTP() async {
    setState(() {
      _errorMsg = 'Código de verificação (OTP) não suportado neste sistema.';
    });
  }

  Widget _buildLogo(AppConfig config, {double size = 80}) {
    return FlowLogo(size: size, forceEcosystem: true);
  }

  Widget _buildForm(AppConfig config) {
    if (_step == 2) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'CÓDIGO DE VERIFICAÇÃO',
            style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.5),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _otpController,
            style: const TextStyle(color: Colors.white),
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            decoration: InputDecoration(
              hintText: 'Digite o código enviado para o email',
              hintStyle: const TextStyle(color: Colors.white30),
              filled: true,
              fillColor: Colors.transparent,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.white24, width: 1.0),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.white24, width: 1.0),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: config.primaryColor, width: 1.5),
              ),
            ),
          ),
          if (_errorMsg != null) ...[
            const SizedBox(height: 16),
            Text(_errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 14), textAlign: TextAlign.center),
          ],
          const SizedBox(height: 32),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: config.primaryColor.withValues(alpha: 0.35),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ElevatedButton(
              onPressed: _isLoading ? null : _handleVerifyOTP,
              style: ElevatedButton.styleFrom(
                backgroundColor: config.primaryColor,
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _isLoading 
                  ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                  : const Text('Verificar', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black, inherit: true)),
            ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () async {
              setState(() {
                _step = 1;
                _errorMsg = null;
              });
            },
            child: const Text('Voltar', style: TextStyle(color: Colors.white54)),
          )
        ],
      );
    }

    final labelText = config.flavor == Flavor.flowos ? 'USUÁRIO OU EMAIL' : 'USUÁRIO';
    final hintText = config.flavor == Flavor.flowos ? 'Digite seu usuário ou email' : 'Digite seu usuário';
    final inputIcon = config.flavor == Flavor.flowos ? Icons.email_outlined : Icons.person_outline;
    final keyboardType = config.flavor == Flavor.flowos ? TextInputType.emailAddress : TextInputType.text;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          labelText,
          style: const TextStyle(color: Colors.white54, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.5),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _emailController,
          style: const TextStyle(color: Colors.white),
          keyboardType: keyboardType,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: const TextStyle(color: Colors.white30),
            filled: true,
            fillColor: Colors.transparent,
            prefixIcon: Icon(inputIcon, color: Colors.white54),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.white24, width: 1.0),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.white24, width: 1.0),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: config.primaryColor, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'SENHA',
          style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.5),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          style: const TextStyle(color: Colors.white),
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _isLoginMode ? _handleLogin() : _handleRegister(),
          decoration: InputDecoration(
            hintText: 'Senha',
            hintStyle: const TextStyle(color: Colors.white30),
            filled: true,
            fillColor: Colors.transparent,
            prefixIcon: const Icon(Icons.lock_outline, color: Colors.white54),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_off : Icons.visibility,
                color: Colors.white54,
              ),
              onPressed: () {
                setState(() {
                  _obscurePassword = !_obscurePassword;
                });
              },
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12), 
              borderSide: const BorderSide(color: Colors.white24, width: 1.0),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.white24, width: 1.0),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: config.primaryColor, width: 1.5),
            ),
          ),
        ),
        if (_isLoginMode) ...[
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Lembrar usuário', style: TextStyle(color: Colors.grey, fontSize: 14)),
              Switch(
                value: _rememberUsername,
                onChanged: (v) => setState(() => _rememberUsername = v),
                activeThumbColor: config.primaryColor,
                inactiveThumbColor: Colors.grey,
                inactiveTrackColor: const Color(0xFF2A2A2A),
              ),
            ],
          ),
        ],
        if (_errorMsg != null) ...[
          const SizedBox(height: 16),
          Text(_errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 14), textAlign: TextAlign.center),
        ],
        const SizedBox(height: 32),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: config.primaryColor.withValues(alpha: 0.35),
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ElevatedButton(
            onPressed: _isLoading ? null : (_isLoginMode ? _handleLogin : _handleRegister),
            style: ElevatedButton.styleFrom(
              backgroundColor: config.primaryColor,
              foregroundColor: config.flavor == Flavor.grillflow ? Colors.white : Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
                inherit: false,
              ),
            ),
            child: _isLoading
                ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2))
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(_isLoginMode ? 'Entrar' : 'Criar Conta'),
                      const SizedBox(width: 8),
                      const Icon(Icons.arrow_forward_rounded, size: 20),
                    ],
                  ),
          ),

        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isDesktop = size.width > 800;
    final config = ref.watch(appConfigProvider);

    // --- 1. Widget de Fundo (Vídeo ou Padrão) ---
    Widget backgroundWidget = (_videoController != null && _videoController!.value.isInitialized)
        ? SizedBox.expand(
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: _videoController!.value.size.width,
                height: _videoController!.value.size.height,
                child: VideoPlayer(_videoController!),
              ),
            ),
          )
        : Container(
            color: config.flavor == Flavor.grillflow ? const Color(0xFF0B0C10) : FlowTheme.background,
            child: Stack(
              children: [
                Positioned(
                  top: -50,
                  right: -50,
                  child: Container(
                    width: 300,
                    height: 300,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: config.primaryColor.withValues(alpha: 0.08),
                    ),
                  ),
                ),
              ],
            ),
          );

    // Adiciona o gradiente escuro por cima do vídeo
    Widget backgroundWithOverlay = Stack(
      fit: StackFit.expand,
      children: [
        backgroundWidget,
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.2),
                Colors.black.withValues(alpha: 0.8),
              ],
            ),
          ),
        ),
      ],
    );

    // --- 2. Widget do Formulário ---
    Widget formWidget = Container(
      width: double.infinity,
      height: double.infinity,
      color: isDesktop ? const Color(0xFF101010) : Colors.transparent,
      child: SafeArea(
        child: Stack(
          children: [
            if (!isDesktop)
              Positioned(
                top: 16,
                right: 16,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white54),
                  onPressed: () => setState(() {
                    _showForm = false;
                    _step = 1;
                    _errorMsg = null;
                  }),
                ),
              ),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Logo Dinâmica
                      _buildLogo(config, size: config.flavor == Flavor.flowos ? 120 : 48),
                      const SizedBox(height: 24),
                      
                      Text(
                        _isLoginMode ? 'ACESSE SUA CONTA' : 'CRIE SUA CONTA',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      
                      Text(
                        _isLoginMode ? 'Informe seu email para continuar' : 'Informe seu email para começar',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Formulário de Login
                      _buildForm(config),

                      const SizedBox(height: 24),
                      
                      // Cadastre-se no site (Oculto para Sentinela GPS no fluxo A e FGA OS)
                      if (config.flavor != Flavor.tracker && config.flavor != Flavor.flowos)
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _isLoginMode = !_isLoginMode;
                              _step = 1;
                              _errorMsg = null;
                            });
                          },
                          child: RichText(
                            text: TextSpan(
                              text: _isLoginMode ? 'Não tem conta? ' : 'Já tem conta? ',
                              style: const TextStyle(color: Colors.grey, fontSize: 14),
                              children: [
                                TextSpan(
                                  text: _isLoginMode ? 'Cadastre-se' : 'Acesse agora',
                                  style: TextStyle(
                                    color: config.primaryColor,
                                    fontWeight: FontWeight.bold,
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
          ],
        ),
      ),
    );

    return Scaffold(
      backgroundColor: FlowTheme.background,
      body: isDesktop
          ? Row(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      backgroundWithOverlay,
                      _buildPremiumOverlay(config),
                    ],
                  ),
                ),
                Expanded(
                  child: formWidget,
                ),
              ],
            )
          : Stack(
              fit: StackFit.expand,
              children: [
                backgroundWithOverlay,
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 500),
                  child: _showForm 
                      ? Stack(
                          children: [
                            GestureDetector(
                              onTap: () => setState(() => _showForm = false),
                              behavior: HitTestBehavior.opaque,
                              child: Container(color: Colors.transparent),
                            ),
                            Center(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(24),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(sigmaX: 30.0, sigmaY: 30.0),
                                  child: Container(
                                    color: Colors.black.withValues(alpha: 0.6),
                                    child: formWidget,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      : _buildPremiumOverlay(config),
                ),
              ],
            ),
    );
  }

  Widget _buildPremiumOverlay(AppConfig config) {
    final title = config.flavor == Flavor.grillflow ? 'GRILL FLOW' : (config.flavor == Flavor.tracker ? 'SENTINELA GPS' : (config.flavor == Flavor.flowos ? 'FGA OS' : 'BARBER FLOW'));
    final subtitle = config.flavor == Flavor.grillflow ? 'PDV DO SEU\n RESTAURANTE' : (config.flavor == Flavor.tracker ? 'SISTEMA DE\nMONITORAMENTO' : (config.flavor == Flavor.flowos ? 'FGA OS\n' : 'ÁREA DO\nMEMBRO'));
    final desc = config.flavor == Flavor.grillflow 
      ? 'Acesse e controle todo o\nfaturamento do seu restaurante.'
      : (config.flavor == Flavor.tracker 
          ? 'Monitore e proteja seu veículo\nem tempo real.'
          : (config.flavor == Flavor.flowos ? 'Gestão completa do ecossistema.' : 'Acompanhe seus agendamentos e\nfaturamento no seu celular.'));

    return GestureDetector(
      onTap: () => setState(() => _showForm = true),
      behavior: HitTestBehavior.opaque,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 40.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Logo Top-Left
              Row(
                children: [
                  _buildLogo(config, size: config.flavor == Flavor.flowos ? 150 : 28),
                  if (config.flavor != Flavor.flowos) ...[
                    const SizedBox(width: 12),
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ],
              ),
              const Spacer(),
              // Bottom Texts
              Text(
                subtitle,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 24),
              Container(
                height: 4,
                width: 60,
                color: config.primaryColor,
              ),
              const SizedBox(height: 32),
              Text(
                desc,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontSize: 16,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 48),
              Text(
                'DESENVOLVIDO POR FGA GROUP',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.4),
                  fontSize: 10,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
