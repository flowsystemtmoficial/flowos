import 'package:flow_os/core/widgets/brand_logo_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';
import 'dart:ui';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:video_player/video_player.dart';

import '../../../core/auth/auth_service.dart';
import 'grill_operator_picker.dart';
import 'package:flow_os/features/grillflow/core/config/grill_runtime_bootstrap.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/config/app_config.dart';
import '../../../core/config/dynamic_config_service.dart';
import '../../../core/utils/email_validator.dart';
import '../../../core/widgets/flow_logo.dart';
import '../../../fitflow/core/config/client_config.dart';
import 'package:flow_os/features/grillflow/core/config/client_config.dart' as grill_config;
import 'package:flow_os/features/barberflow/core/config/client_config.dart' as barber_config;

/// Chave própria: o logout não pode apagar o usuário lembrado.
const _kRememberedUser = 'login_remembered_user';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocusNode = FocusNode();
  final _passwordFocusNode = FocusNode();
  final _otpController = TextEditingController();
  final _forgotEmailController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureForgotPassword = true;
  VideoPlayerController? _videoController;
  bool _isLoginMode = true;
  bool _isForgotPasswordMode = false;
  bool _isLoading = false;
  String? _errorMsg;
  bool _showForm = false;
  /// GrillFlow: dono e caixa saem dos cards de garçom para o formulário de e-mail.
  bool _useEmail = false;
  int _step = 1;
  bool _rememberUsername = false;

  // ── Verificação de e-mail em tempo real ──────────────────────
  Timer? _emailCheckDebounce;
  // null = neutro, true = existe, false = não existe
  bool? _emailExists;
  bool _emailChecking = false;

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
            if (!mounted) return;
            _videoController!.setLooping(true);
            _videoController!.setVolume(0.0);
            _videoController!.play();
            setState(() {});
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
    // Listener de verificação de e-mail com debounce
    _forgotEmailController.addListener(_onForgotEmailChanged);
    _loadRememberedUser();
  }

  Future<void> _loadRememberedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final user = prefs.getString(_kRememberedUser) ?? '';
    // Não sobrescreve o que já foi digitado.
    if (!mounted || user.isEmpty || _emailController.text.isNotEmpty) return;
    setState(() {
      _emailController.text = user;
      _rememberUsername = true;
    });
  }

  void _onForgotEmailChanged() {
    final email = _forgotEmailController.text.trim();
    _emailCheckDebounce?.cancel();
    if (email.isEmpty || !isValidEmail(email)) {
      setState(() { _emailExists = null; _emailChecking = false; });
      return;
    }
    setState(() { _emailChecking = true; _emailExists = null; });
    _emailCheckDebounce = Timer(const Duration(milliseconds: 600), () => _checkEmailExists(email));
  }

  Future<void> _checkEmailExists(String email) async {
    final authService = ref.read(authServiceProvider);
    final config = ref.read(appConfigProvider);
    // Nome do app como o servidor grava em auth_users.app.
    final app = config.flavor == Flavor.barber
        ? 'barberflow'
        : (config.flavor == Flavor.alinhamento && config.appName == 'BioFlow' ? 'bioflow' : config.flavor.name);
    final exists = await authService.checkEmail(email, app: app);
    if (mounted) setState(() { _emailExists = exists; _emailChecking = false; });
  }

  void _loadLocalVideoFallback(AppConfig config) {
    String? videoPath;
    // Vídeos de login vêm da Marca (appVideoUrlProvider); só o FitFlow mantém um vídeo embutido.
    if (config.flavor == Flavor.fitflow) {
      videoPath = 'assets/images/video_login.mp4';
    }

    if (videoPath != null) {
      try {
        _videoController = VideoPlayerController.asset(videoPath);
        _videoController!.initialize().then((_) {
          if (!mounted) return;
          _videoController!.setLooping(true);
          _videoController!.setVolume(0.0);
          _videoController!.play();
          setState(() {});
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
    _emailCheckDebounce?.cancel();
    _forgotEmailController.removeListener(_onForgotEmailChanged);
    _videoController?.dispose();
    _emailFocusNode.dispose();
    _passwordFocusNode.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    _forgotEmailController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // No Flutter web, chamar requestFocus() no mesmo frame em que o Enter acabou de
  // desfocar o campo deixa o <input> do navegador dessincronizado (não digita/apaga).
  // Por isso, na web não forçamos o foco: o usuário clica no campo e segue normalmente.
  void _refocusPassword() {
    if (kIsWeb) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _passwordFocusNode.requestFocus();
    });
  }

  Future<void> _handleLogin() async {
    if (!kIsWeb) {
      FocusScope.of(context).unfocus();
    }
    final rawLogin = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (rawLogin.isEmpty || password.isEmpty) {
      setState(() => _errorMsg = 'Preencha usuário e senha.');
      return;
    }

    final identifierError = validateLoginIdentifier(rawLogin);
    if (identifierError != null) {
      setState(() => _errorMsg = identifierError);
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });

    // Lido antes do await: após o login o roteador pode descartar esta tela.
    final remember = _rememberUsername;

    try {
      // Passa o input bruto (username ou email) diretamente
      await ref.read(authStateProvider.notifier).login(rawLogin, password);
      final prefs = await SharedPreferences.getInstance();
      if (remember) {
        await prefs.setString(_kRememberedUser, rawLogin);
      } else {
        await prefs.remove(_kRememberedUser);
      }
      // AuthNotifier.state = true → o roteador navega automaticamente
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.message;
          _isLoading = false;
        });
        _refocusPassword();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = 'Ocorreu um erro inesperado.';
          _isLoading = false;
        });
        _refocusPassword();
      }
    } finally {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleRegister() async {
    FocusScope.of(context).unfocus();
    final rawEmail = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (rawEmail.isEmpty || password.isEmpty) return;

    // Cadastro exige e-mail real (não username solto).
    if (!isValidEmail(rawEmail)) {
      setState(() => _errorMsg = 'Informe um e-mail válido para cadastro.');
      return;
    }
    final email = rawEmail;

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

  Future<void> _handleForgotPassword() async {
    FocusScope.of(context).unfocus();
    final email = _forgotEmailController.text.trim();

    if (email.isEmpty) {
      setState(() { _errorMsg = 'Informe o seu e-mail para recuperar a senha.'; });
      return;
    }

    if (!isValidEmail(email)) {
      setState(() { _errorMsg = 'Informe um e-mail válido.'; });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      await authService.forgotPassword(email);
      if (mounted) {
        setState(() {
          _isLoading = false;
          _step = 11; // Avança para o passo de digitar o código e nova senha
          _errorMsg = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Código de recuperação enviado para o seu e-mail!')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleVerifyCode() async {
    FocusScope.of(context).unfocus();
    final code = _otpController.text.trim();

    if (code.isEmpty) {
      setState(() { _errorMsg = 'Digite o código de 6 dígitos recebido no seu e-mail.'; });
      return;
    }
    if (code.length != 6 || int.tryParse(code) == null) {
      setState(() { _errorMsg = 'O código deve conter exatamente 6 dígitos numéricos.'; });
      return;
    }

    setState(() { _errorMsg = null; _step = 12; });
  }

  Future<void> _handleResetPassword() async {
    FocusScope.of(context).unfocus();
    final email = _forgotEmailController.text.trim();
    final code = _otpController.text.trim();
    final newPassword = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();

    if (newPassword.isEmpty || confirmPassword.isEmpty) {
      setState(() { _errorMsg = 'Preencha os campos de senha.'; });
      return;
    }

    if (newPassword.length < 6) {
      setState(() {
        _errorMsg = 'A nova senha deve ter no mínimo 6 caracteres.';
      });
      return;
    }

    if (newPassword != confirmPassword) {
      setState(() {
        _errorMsg = 'As senhas digitadas não coincidem.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });

    try {
      final authService = ref.read(authServiceProvider);
      await authService.resetPassword(email, code, newPassword);
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isForgotPasswordMode = false;
          _step = 1;
          _forgotEmailController.clear();
          _otpController.clear();
          _passwordController.clear();
          _confirmPasswordController.clear();
          _errorMsg = null;
          _emailExists = null;
          _emailChecking = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Senha redefinida com sucesso! Faça login com a nova senha.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  String _resolveAppName(AppConfig config) {
    if (config.flavor == Flavor.fitflow && ClientConfig.appName.isNotEmpty) {
      return ClientConfig.appName;
    }
    if (config.flavor == Flavor.grillflow && grill_config.ClientConfig.isCustomClient) {
      return grill_config.ClientConfig.appName;
    }
    if (config.flavor == Flavor.barber && barber_config.ClientConfig.isCustomClient) {
      return barber_config.ClientConfig.appName;
    }
    if (config.flavor == Flavor.tracker) return 'Sentinela GPS';
    if (config.flavor == Flavor.grillflow) return 'GrillFlow';
    if (config.flavor == Flavor.autoflow) return 'AutoFlow';
    if (config.flavor == Flavor.financeiro) return 'Financeiro';
    if (config.flavor == Flavor.alinhamento) return 'Triforce';
    if (config.flavor == Flavor.cerebro) return 'Segundo Cérebro';
    if (config.flavor == Flavor.imobgrowth) {
      return config.isWhiteLabel && config.appName.isNotEmpty ? config.appName : 'ImobGrowth';
    }
    return 'sistema';
  }

  String _formHeadline(AppConfig config) {
    if (_isForgotPasswordMode) return 'RECUPERAÇÃO DE SENHA';
    if (config.flavor == Flavor.grillflow && grill_config.ClientConfig.isCustomClient) {
      return 'ENTRE NO SALÃO';
    }
    return 'ACESSE SUA CONTA';
  }

  String _formSubtitle(AppConfig config) {
    if (_isForgotPasswordMode) {
      return _step == 10
          ? 'Informe seu e-mail para receber o código'
          : 'Digite o código recebido e sua nova senha';
    }
    if (config.flavor == Flavor.grillflow) {
      return grill_config.ClientConfig.isCustomClient
          ? 'Use o usuário da equipe para continuar'
          : 'Informe seu usuário para continuar';
    }
    if (config.flavor == Flavor.fitflow) {
      return 'Informe suas credenciais para continuar';
    }
    if (_isTriforce(config)) {
      return 'Entre para continuar construindo quem você quer ser';
    }
    return 'Informe seu email para continuar';
  }

  /// Visual refinado do login: Triforce e BioFlow (flavor `alinhamento`).
  bool _isAlinhamento(AppConfig config) => config.flavor == Flavor.alinhamento;

  bool _isTriforce(AppConfig config) =>
      config.flavor == Flavor.alinhamento && config.appName != 'BioFlow';

  InputDecoration _alnFieldDecoration({
    required AppConfig config,
    required IconData icon,
    String? hint,
    Widget? suffix,
  }) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c, width: w),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white38),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.04),
      prefixIcon: Icon(icon, color: Colors.white60),
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      border: border(Colors.white12),
      enabledBorder: border(Colors.white12),
      focusedBorder: border(config.primaryColor, 1.6),
    );
  }

  Widget _buildLogo(AppConfig config, {double size = 80}) {
    final logoUrl = config.flavor == Flavor.fitflow
        ? ClientConfig.logoUrl
        : (config.flavor == Flavor.grillflow
            ? grill_config.ClientConfig.logoUrl
            : (config.flavor == Flavor.barber
                ? barber_config.ClientConfig.logoUrl
                : (config.flavor == Flavor.imobgrowth && config.isWhiteLabel
                    ? (ref.watch(appLogoUrlProvider) ?? '')
                    : '')));
    if (logoUrl.isNotEmpty) {
      return BrandLogoImage(
        logoUrl,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorWidget: FlowLogo(size: size, forceEcosystem: true),
      );
    }
    return FlowLogo(size: size, forceEcosystem: true);
  }

  Widget _buildForm(AppConfig config) {
    if (_isForgotPasswordMode) {
      if (_step == 10) {
        // Passo 10: Digitar Email de Recuperação
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'RECUPERAR SENHA',
              style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _forgotEmailController,
              style: const TextStyle(color: Colors.white),
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                hintText: 'Digite o seu e-mail cadastrado',
                hintStyle: const TextStyle(color: Colors.white54),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.06),
                prefixIcon: const Icon(Icons.email_outlined, color: Colors.white54),
                suffixIcon: _emailChecking
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white54),
                        ),
                      )
                    : _emailExists == true
                        ? const Icon(Icons.check_circle, color: Colors.greenAccent, size: 22)
                        : _emailExists == false
                            ? const Icon(Icons.cancel, color: Colors.redAccent, size: 22)
                            : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white24, width: 1.0),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: _emailExists == true
                        ? Colors.greenAccent.withValues(alpha: 0.7)
                        : _emailExists == false
                            ? Colors.redAccent.withValues(alpha: 0.7)
                            : Colors.white24,
                    width: 1.0,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(
                    color: _emailExists == true
                        ? Colors.greenAccent
                        : _emailExists == false
                            ? Colors.redAccent
                            : config.primaryColor,
                    width: 1.5,
                  ),
                ),
              ),
            ),
            if (_emailExists == false && !_emailChecking) ...[
              const SizedBox(height: 8),
              Text(
                'E-mail não encontrado no ${_resolveAppName(config)}.',
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
            if (_emailExists == true && !_emailChecking) ...[
              const SizedBox(height: 8),
              const Text(
                'E-mail encontrado! Clique em Enviar Código.',
                style: TextStyle(color: Colors.greenAccent, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ],
            if (config.flavor == Flavor.grillflow) ...[
              const SizedBox(height: 12),
              const Text(
                'Garçom ou caixa sem e-mail: peça ao dono para redefinir.',
                style: TextStyle(color: Colors.white70, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
            if (_errorMsg != null) ...[
              const SizedBox(height: 8),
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
                onPressed: _isLoading ? null : _handleForgotPassword,
                style: ElevatedButton.styleFrom(
                  backgroundColor: config.primaryColor,
                  foregroundColor: config.flavor == Flavor.grillflow ? Colors.white : Colors.black,
                  disabledBackgroundColor: config.primaryColor.withValues(alpha: 0.6),
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _isLoading 
                    ? SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: config.flavor == Flavor.grillflow ? Colors.white : Colors.black, strokeWidth: 2))
                    : const Text('Enviar Código', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, inherit: true)),
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () {
                setState(() {
                  _isForgotPasswordMode = false;
                  _step = 1;
                  _errorMsg = null;
                  _emailExists = null;
                  _emailChecking = false;
                  _forgotEmailController.clear();
                });
              },
              child: const Text('Voltar ao Login', style: TextStyle(color: Colors.white54)),
            )
          ],
        );
      }

      if (_step == 11) {
        // Passo 11: Digitar apenas o Código de Verificação
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'CÓDIGO DE VERIFICAÇÃO',
              style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.5),
            ),
            const SizedBox(height: 4),
            Text(
              'Enviamos um código de 6 dígitos para ${_forgotEmailController.text.trim()}',
              style: const TextStyle(color: Colors.white38, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _otpController,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
                letterSpacing: 8,
              ),
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 6,
              decoration: InputDecoration(
                hintText: '000000',
                hintStyle: const TextStyle(color: Colors.white24, fontSize: 24, letterSpacing: 8),
                counterText: '',
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.05),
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
                  borderSide: BorderSide(color: config.primaryColor, width: 2.0),
                ),
              ),
            ),
            if (_errorMsg != null) ...[
              const SizedBox(height: 12),
              Text(_errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 13), textAlign: TextAlign.center),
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
                onPressed: _isLoading ? null : _handleVerifyCode,
                style: ElevatedButton.styleFrom(
                  backgroundColor: config.primaryColor,
                  foregroundColor: config.flavor == Flavor.grillflow ? Colors.white : Colors.black,
                  disabledBackgroundColor: config.primaryColor.withValues(alpha: 0.6),
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Verificar Código', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () {
                setState(() {
                  _step = 10;
                  _otpController.clear();
                  _errorMsg = null;
                });
              },
              child: const Text('Voltar', style: TextStyle(color: Colors.white54)),
            ),
          ],
        );
      }

      if (_step == 12) {
        // Passo 12: Definir Nova Senha
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'NOVA SENHA',
              style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.5),
            ),
            const SizedBox(height: 4),
            const Text(
              'Agora crie a nova senha.',
              style: TextStyle(color: Colors.white38, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _passwordController,
              obscureText: _obscureForgotPassword,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Nova senha (mín. 6 caracteres)',
                hintStyle: const TextStyle(color: Colors.white54),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.06),
                prefixIcon: const Icon(Icons.lock_outline, color: Colors.white54),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureForgotPassword ? Icons.visibility_off : Icons.visibility,
                    color: Colors.white54,
                  ),
                  onPressed: () => setState(() => _obscureForgotPassword = !_obscureForgotPassword),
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
            const SizedBox(height: 16),
            const Text(
              'CONFIRMAR NOVA SENHA',
              style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.5),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _confirmPasswordController,
              obscureText: _obscureForgotPassword,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Confirme a nova senha',
                hintStyle: const TextStyle(color: Colors.white54),
                filled: true,
                fillColor: Colors.white.withValues(alpha: 0.06),
                prefixIcon: const Icon(Icons.lock_outline, color: Colors.white54),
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
              const SizedBox(height: 12),
              Text(_errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 13), textAlign: TextAlign.center),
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
                onPressed: _isLoading ? null : _handleResetPassword,
                style: ElevatedButton.styleFrom(
                  backgroundColor: config.primaryColor,
                  foregroundColor: config.flavor == Flavor.grillflow ? Colors.white : Colors.black,
                  disabledBackgroundColor: config.primaryColor.withValues(alpha: 0.6),
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _isLoading
                    ? SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: config.flavor == Flavor.grillflow ? Colors.white : Colors.black, strokeWidth: 2))
                    : const Text('Redefinir Senha', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () {
                setState(() {
                  _step = 11;
                  _passwordController.clear();
                  _confirmPasswordController.clear();
                  _errorMsg = null;
                });
              },
              child: const Text('Voltar', style: TextStyle(color: Colors.white54)),
            ),
          ],
        );
      }
    }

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
              hintStyle: const TextStyle(color: Colors.white54),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.06),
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
                  ? SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: config.flavor == Flavor.grillflow ? Colors.white : Colors.black, strokeWidth: 2))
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

    final labelText = (config.flavor == Flavor.flowos || config.flavor == Flavor.fitflow) ? 'USUÁRIO OU E-MAIL' : 'USUÁRIO';
    final hintText = (config.flavor == Flavor.flowos || config.flavor == Flavor.fitflow) ? 'Digite seu usuário ou e-mail' : 'Digite seu usuário';
    final inputIcon = (config.flavor == Flavor.flowos || config.flavor == Flavor.fitflow) ? Icons.email_outlined : Icons.person_outline;
    final keyboardType = (config.flavor == Flavor.flowos || config.flavor == Flavor.fitflow) ? TextInputType.emailAddress : TextInputType.text;

    final aln = _isAlinhamento(config);
    final labelColor = aln ? Colors.white70 : Colors.white54;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          labelText,
          style: TextStyle(color: labelColor, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.5),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _emailController,
          focusNode: _emailFocusNode,
          style: const TextStyle(color: Colors.white),
          keyboardType: keyboardType,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.username],
          decoration: aln
              ? _alnFieldDecoration(config: config, icon: inputIcon)
              : InputDecoration(
                  hintText: hintText,
                  hintStyle: const TextStyle(color: Colors.white54),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.06),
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
        Text(
          'SENHA',
          style: TextStyle(color: labelColor, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 1.5),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _passwordController,
          focusNode: _passwordFocusNode,
          obscureText: _obscurePassword,
          style: const TextStyle(color: Colors.white),
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.password],
          onSubmitted: (_) => _isLoginMode ? _handleLogin() : _handleRegister(),
          decoration: () {
            final toggle = IconButton(
              tooltip: _obscurePassword ? 'Mostrar senha' : 'Ocultar senha',
              icon: Icon(
                _obscurePassword ? Icons.visibility_off : Icons.visibility,
                color: aln ? Colors.white60 : Colors.white54,
              ),
              onPressed: () {
                setState(() {
                  _obscurePassword = !_obscurePassword;
                });
              },
            );
            if (aln) {
              return _alnFieldDecoration(
                config: config,
                icon: Icons.lock_outline,
                suffix: toggle,
              );
            }
            return InputDecoration(
              hintText: 'Senha',
              hintStyle: const TextStyle(color: Colors.white54),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.06),
              prefixIcon: const Icon(Icons.lock_outline, color: Colors.white54),
              suffixIcon: toggle,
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
            );
          }(),
        ),
        if (_isLoginMode) ...[
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text('Lembrar usuário', style: TextStyle(color: aln ? Colors.white70 : Colors.grey, fontSize: 14)),
                  const SizedBox(width: 4),
                  Transform.scale(
                    scale: aln ? 0.9 : 0.8,
                    child: Switch(
                      value: _rememberUsername,
                      onChanged: (v) => setState(() => _rememberUsername = v),
                      activeThumbColor: config.primaryColor,
                      inactiveThumbColor: Colors.grey,
                      inactiveTrackColor: const Color(0xFF2A2A2A),
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => setState(() {
                  _isForgotPasswordMode = true;
                  _step = 10;
                  _errorMsg = null;
                }),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: Size(0, aln ? 40 : 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Esqueci minha senha',
                  style: TextStyle(
                    color: config.primaryColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (config.flavor == Flavor.autoflow)
                TextButton(
                  onPressed: () => context.push('/autoflow/convite'),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'Tenho um convite',
                    style: TextStyle(color: config.primaryColor, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
              if (config.flavor == Flavor.autoflow)
                TextButton(
                  onPressed: () => context.push('/autoflow/cadastro'),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'Criar minha revenda',
                    style: TextStyle(
                      color: config.primaryColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (_errorMsg != null) ...[
          const SizedBox(height: 16),
          if (aln)
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.redAccent.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 13.5)),
                    ),
                  ],
                ),
              ),
            )
          else
            Text(_errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 14), textAlign: TextAlign.center),
        ],
        const SizedBox(height: 32),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: config.primaryColor.withValues(alpha: aln ? 0.2 : 0.35),
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ElevatedButton(
            onPressed: _isLoading ? null : (_isLoginMode ? _handleLogin : _handleRegister),
            style: ElevatedButton.styleFrom(
              backgroundColor: config.primaryColor,
              foregroundColor: (config.flavor == Flavor.grillflow || aln) ? Colors.white : Colors.black,
              padding: EdgeInsets.symmetric(vertical: aln ? 16 : 18),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              disabledBackgroundColor: config.primaryColor.withValues(alpha: 0.6),
              elevation: 0,
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
                inherit: false,
              ),
            ),
            child: _isLoading
                ? SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: (config.flavor == Flavor.grillflow || aln) ? Colors.white : Colors.black, strokeWidth: 2))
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

  /// Volta do formulário para a abertura (celular).
  void _closeForm() {
    setState(() {
      _showForm = false;
      _isForgotPasswordMode = false;
      _step = 1;
      _errorMsg = null;
      _emailExists = null;
      _emailChecking = false;
      _forgotEmailController.clear();
      _otpController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isDesktop = size.width > 800;
    final config = ref.watch(appConfigProvider);

    ref.listen<String?>(appVideoUrlProvider, (prev, next) {
      if (next != null && next.isNotEmpty && next != prev) {
        final old = _videoController;
        _videoController = VideoPlayerController.networkUrl(Uri.parse(next));
        _videoController!.initialize().then((_) {
          old?.dispose();
          _videoController!.setLooping(true);
          _videoController!.setVolume(0.0);
          _videoController!.play();
          if (mounted) setState(() {});
        }).catchError((_) {});
      }
    });

    final grillOrg = GrillRuntimeBootstrap.appliedSlug ?? config.orgSlug;
    final hasCards = config.flavor == Flavor.grillflow &&
        grillOrg != null &&
        grillOrg.isNotEmpty &&
        grillOrg != 'grillflow';
    if (hasCards && !_useEmail) {
      return GrillOperatorPicker(orgSlug: grillOrg, onUseEmail: () => setState(() => _useEmail = true));
    }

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
                  onPressed: _closeForm,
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
                      _isAlinhamento(config)
                          ? DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: config.primaryColor.withValues(alpha: 0.35),
                                    blurRadius: 36,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: _buildLogo(config, size: 56),
                            )
                          : _buildLogo(config, size: config.flavor == Flavor.flowos ? 72 : 48),
                      const SizedBox(height: 24),
                      
                      Text(
                        _formHeadline(config),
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
                        _formSubtitle(config),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _isAlinhamento(config) ? Colors.white70 : Colors.grey,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 32),

                      // Formulário de Login
                      _buildForm(config),

                      const SizedBox(height: 24),
                      
                      // Cadastro público: FitFlow. GrillFlow é PDV da equipe.
                      if (!_isForgotPasswordMode && config.flavor == Flavor.fitflow)
                        GestureDetector(
                          onTap: () => context.push('/cadastro'),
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
                      if (_isAlinhamento(config)) ...[
                        const SizedBox(height: 32),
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
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    // No celular, o voltar do sistema fecha o formulário em vez de sair do app.
    return PopScope(
      canPop: (isDesktop || !_showForm) && !(hasCards && _useEmail),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_showForm && !isDesktop) {
          _closeForm();
        } else {
          setState(() => _useEmail = false);
        }
      },
      child: Stack(
      children: [
      Scaffold(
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
                              onTap: _closeForm,
                              behavior: HitTestBehavior.opaque,
                              child: Container(color: Colors.transparent),
                            ),
                            Center(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(24),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(sigmaX: 30.0, sigmaY: 30.0),
                                  child: Container(
                                    color: Colors.black.withValues(alpha: 0.8),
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
      ),
        if (hasCards)
          Positioned(
            top: 0,
            left: 0,
            child: SafeArea(
              child: TextButton.icon(
                onPressed: () => setState(() {
                  _useEmail = false;
                  _showForm = false;
                }),
                icon: const Icon(Icons.arrow_back, color: Colors.white, size: 18),
                label: const Text('Garçons', style: TextStyle(color: Colors.white)),
              ),
            ),
          ),
      ],
      ),
    );
  }

  Widget _buildPremiumOverlay(AppConfig config) {
    final grillWhiteLabel = config.flavor == Flavor.grillflow && grill_config.ClientConfig.isCustomClient;
    String title;
    String subtitle;
    String desc;
    final isTriforce = _isTriforce(config);
    final isMobile = MediaQuery.of(context).size.width <= 800;
    if (config.flavor == Flavor.grillflow) {
      title = grillWhiteLabel ? grill_config.ClientConfig.appName.toUpperCase() : 'GRILL FLOW';
      subtitle = grillWhiteLabel ? 'O SALÃO NA\nPALMA DA MÃO' : 'PDV DA SUA\nCHURRASCARIA';
      desc = grillWhiteLabel
          ? 'Entre para gerir mesas, comandas e o movimento da casa.'
          : 'Controle mesas, comandas e o faturamento da sua churrascaria.';
    } else if (config.flavor == Flavor.barber) {
      title = barber_config.ClientConfig.isCustomClient ? barber_config.ClientConfig.appName.toUpperCase() : 'AGENDA OS';
      subtitle = 'ÁREA DO\nMEMBRO';
      desc = 'Acompanhe seus agendamentos e\nfaturamento no seu celular.';
    } else if (config.flavor == Flavor.tracker) {
      title = 'SENTINELA GPS';
      subtitle = 'SISTEMA DE\nMONITORAMENTO';
      desc = 'Monitore e proteja seu veículo\nem tempo real.';
    } else if (config.flavor == Flavor.flowos) {
      title = 'FGA';
      subtitle = 'FGA\n';
      desc = 'Gestão completa do ecossistema.';
    } else if (config.flavor == Flavor.fitflow) {
      title = ClientConfig.appName.isNotEmpty ? ClientConfig.appName.toUpperCase() : 'FITFLOW';
      subtitle = 'ÁREA DO ALUNO\nE DO GESTOR';
      desc = 'Área exclusiva para alunos acompanharem treinos e gestores gerenciarem o CT';
    } else if (config.flavor == Flavor.autoflow) {
      title = 'AUTOFLOW';
      subtitle = 'GESTÃO DA\nSUA REVENDA';
      desc = 'Estoque, vendas parceladas e financeiro da sua revenda de veículos.';
    } else if (config.flavor == Flavor.financeiro) {
      title = 'FINANCEIRO';
      subtitle = 'SUAS CONTAS\nSOB CONTROLE';
      desc = 'Saídas, parcelamentos, boletos e vencimentos em um só lugar.';
    } else if (config.flavor == Flavor.alinhamento) {
      if (config.appName == 'BioFlow') {
        title = 'BIOFLOW';
        subtitle = 'SEU BIOSITE\nNO CONTROLE';
        desc = 'Gerencie seu BioSite, cardápio, links, Wi-Fi e plaquinhas NFC em um só lugar.';
      } else {
        title = config.appName.isNotEmpty ? config.appName.toUpperCase() : 'TRIFORCE';
        subtitle = 'QUEM VOCÊ\nQUER SER';
        desc = 'Sua vision board: identidade, pilares da vida e grandes sonhos.';
      }
    } else if (config.flavor == Flavor.imobgrowth) {
      title = config.isWhiteLabel && config.appName.isNotEmpty ? config.appName.toUpperCase() : 'IMOBGROWTH';
      subtitle = 'SEUS IMÓVEIS\nNA VITRINE';
      desc = 'Cadastre seus imóveis e envie seu catálogo digital aos clientes.';
    } else if (config.flavor == Flavor.cerebro) {
      title = 'SEGUNDO CÉREBRO';
      subtitle = 'SUA MENTE\nORGANIZADA';
      desc = 'Biblioteca de livros, aprendizados, frases e tópicos em um só lugar.';
    } else {
      title = 'AGENDA OS';
      subtitle = 'ÁREA DO\nMEMBRO';
      desc = 'Acompanhe seus agendamentos e\nfaturamento no seu celular.';
    }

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
                  _buildLogo(
                    config,
                    size: config.flavor == Flavor.flowos
                        ? 80
                        : (config.flavor == Flavor.alinhamento ? 40 : 28),
                  ),
                  if (config.flavor != Flavor.flowos) ...[
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 2,
                          fontSize: 16,
                        ),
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
              if (isTriforce)
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final p in const ['Identidade', 'Pilares', 'Grandes sonhos'])
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: config.primaryColor.withValues(alpha: 0.5)),
                        ),
                        child: Text(
                          p,
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                  ],
                )
              else
                Text(
                  desc,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 16,
                    height: 1.4,
                  ),
                ),
              SizedBox(height: isTriforce ? 32 : 48),
              if (isTriforce && isMobile) ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => setState(() => _showForm = true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: config.primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, inherit: false),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('Entrar'),
                        SizedBox(width: 8),
                        Icon(Icons.arrow_forward_rounded, size: 20),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
              if (config.flavor == Flavor.grillflow)
                Text(
                  'TOQUE PARA ENTRAR',
                  style: TextStyle(
                    color: config.primaryColor.withValues(alpha: 0.95),
                    fontSize: 12,
                    letterSpacing: 2.4,
                    fontWeight: FontWeight.w800,
                  ),
                )
              else
                Text(
                  config.flavor == Flavor.imobgrowth ? 'DESENVOLVIDO POR LAISNEX' : 'DESENVOLVIDO POR FGA GROUP',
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
