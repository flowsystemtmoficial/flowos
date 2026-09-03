import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/auth/auth_service.dart';
import '../../core/widgets/haptic_feedback_wrapper.dart';
import '../../core/widgets/fitflow_background_video.dart';
import '../../core/config/client_config.dart';
import '../../core/config/fitflow_branding_provider.dart';
import '../../core/config/runtime_ct_config.dart';
import '../../core/network/error_handler.dart';
import '../shared/widgets/pwa_install_banner.dart';
import 'widgets/login_arena_background.dart';
import 'widgets/login_creative_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

/// Largura mínima para exibir o layout web (split-screen).
const double _kWebBreakpoint = 800.0;


class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _subdomainController = TextEditingController();
  final _codeController = TextEditingController();
  final _newPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _rememberMe = false;
  bool _showLoginForm = false;
  int _loginStep = 1;
  bool _isCheckingEmail = false;
  List<dynamic> _accounts = [];
  String? _loginErrorMessage;

  FitflowBranding get _branding => ref.watch(fitflowBrandingProvider);
  Color get _primaryColor => _branding.primaryColor;

  bool get _isCtContext {
    if (ClientConfig.isCustomClient) return true;
    final slug = ref.watch(runtimeCtConfigProvider)?.orgSlug;
    return slug != null && slug.isNotEmpty;
  }

  bool _useCombinedLogin(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= _kWebBreakpoint;
    return isWide || _isCtContext;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyHostnameSubdomain());
  }

  void _applyHostnameSubdomain() {
    final runtimeSlug = ref.read(runtimeCtConfigProvider)?.orgSlug;
    if (runtimeSlug != null && runtimeSlug.isNotEmpty) {
      _subdomainController.text = runtimeSlug;
    }
  }

  String? get _effectiveSubdomain {
    if (ClientConfig.isCustomClient) return ClientConfig.orgSlug;
    final runtimeSlug = ref.read(runtimeCtConfigProvider)?.orgSlug;
    if (runtimeSlug != null && runtimeSlug.isNotEmpty) return runtimeSlug;
    final sub = _subdomainController.text.trim();
    return sub.isEmpty ? null : sub;
  }

  Widget _buildBackgroundVideo() {
    return FitflowBackgroundVideo(
      key: ValueKey(_branding.loginVideoUrl ?? 'default-login-video'),
      networkUrl: _branding.loginVideoUrl,
    );
  }

  /// Escurece o vídeo para melhorar contraste do texto e dos efeitos da arena.
  Widget _buildVideoDarkOverlay() {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.68),
            Colors.black.withValues(alpha: 0.52),
            Colors.black.withValues(alpha: 0.74),
          ],
        ),
      ),
    );
  }

  Widget _buildBrandLogo({
    double? width,
    double? height,
    BoxFit fit = BoxFit.contain,
    bool nameFallback = false,
    double nameFontSize = 36,
    FontWeight nameWeight = FontWeight.w900,
    double nameLetterSpacing = 4.0,
  }) {
    final branding = _branding;
    if (branding.logoUrl.isNotEmpty) {
      return Image.network(
        branding.logoUrl,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (context, error, stackTrace) {
          if (!nameFallback) {
            return const SizedBox.shrink();
          }
          return Text(
            branding.appName.toUpperCase(),
            style: TextStyle(
              color: Colors.white,
              fontSize: nameFontSize,
              fontWeight: nameWeight,
              letterSpacing: nameLetterSpacing,
            ),
          );
        },
      );
    }

    if (!nameFallback) {
      return Image.asset(
        'assets/images/logo-atualizada.png',
        width: width,
        height: height,
        fit: fit,
      );
    }

    return Text(
      branding.appName.toUpperCase(),
      style: TextStyle(
        color: Colors.white,
        fontSize: nameFontSize,
        fontWeight: nameWeight,
        letterSpacing: nameLetterSpacing,
      ),
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _subdomainController.dispose();
    _codeController.dispose();
    _newPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    _clearLoginError();

    final authProvider = ref.read(authNotifierProvider.notifier);
    final result = await authProvider.login(
      email: _emailController.text.trim(),
      password: _passwordController.text,
      subdomain: _effectiveSubdomain,
    );

    if (result == 'needs_second_factor') {
      if (mounted) {
        setState(() {
          _loginStep = 6;
          _codeController.clear();
        });
      }
    } else if (result != 'success' && mounted) {
      _showErrorSnackBar(authProvider.errorMessage ?? 'Erro de autenticação');
    }
  }

  Future<void> _handleCombinedLogin() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    _clearLoginError();

    final identifier = _emailController.text.trim();
    final subdomain = _effectiveSubdomain;

    if (subdomain != null) {
      await _handleLogin();
      return;
    }

    setState(() => _isCheckingEmail = true);
    final result = await ref.read(authNotifierProvider.notifier).checkLoginStatus(
      email: identifier,
      subdomain: null,
    );
    if (!mounted) return;

    setState(() => _isCheckingEmail = false);

    if (result == null) {
      final currentError = ref.read(authNotifierProvider).errorMessage;
      if (currentError != null) {
        _showErrorSnackBar(currentError);
      }
      return;
    }

    if (result['exists'] == false) {
      _showErrorSnackBar('Usuário não cadastrado. Verifique os dados ou crie uma conta.');
      return;
    }

    if (result['multiple'] == true && result['accounts'] != null) {
      setState(() {
        _accounts = List<dynamic>.from(result['accounts']);
        _loginStep = 2;
      });
      return;
    }

    final singleAccount = (result['accounts'] as List?)?.isNotEmpty == true
        ? result['accounts'][0]
        : null;
    if (singleAccount != null && singleAccount['subdomain'] != null) {
      _subdomainController.text = singleAccount['subdomain'];
    }
    await _handleLogin();
  }

  void _handleSecondFactorLogin() async {
    FocusScope.of(context).unfocus();
    final authProvider = ref.read(authNotifierProvider.notifier);
    final currentState = ref.read(authNotifierProvider);
    if (currentState.isLoading) return; // Prevent double submission

    if (_codeController.text.trim().length != 6) {
      _showErrorSnackBar('O código deve ter 6 dígitos');
      return;
    }
    
    final success = await authProvider.completeSecondFactor(_codeController.text.trim());
    
    if (!success && mounted) {
      _showErrorSnackBar(authProvider.errorMessage ?? 'Código inválido ou expirado');
    }
  }

  void _showLoginError(String message) {
    final friendly = ErrorHandler.getFriendlyMessage(message);
    setState(() => _loginErrorMessage = friendly);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        elevation: 0,
        backgroundColor: Colors.transparent,
        padding: EdgeInsets.zero,
        content: LoginErrorBanner(
          message: friendly,
          accentColor: const Color(0xFFFF6B6B),
          onDismiss: () {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            if (mounted) setState(() => _loginErrorMessage = null);
          },
        ),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  void _clearLoginError() {
    if (_loginErrorMessage != null) {
      setState(() => _loginErrorMessage = null);
    }
  }

  void _showErrorSnackBar(String message) {
    _showLoginError(message);
  }

  void _openRegisterPage() {
    context.push('/cadastro');
  }


  Widget _buildWelcomeView() {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 56),
          Center(
            child: LoginLogoHalo(
              accentColor: _primaryColor,
              child: SizedBox(
                width: 88,
                height: 88,
                child: _buildBrandLogo(fit: BoxFit.contain),
              ),
            ),
          ),
          const SizedBox(height: 28),
          LoginRotatingTagline(accentColor: _primaryColor),
          const SizedBox(height: 20),
          LoginStatStrip(accentColor: _primaryColor),
          const Spacer(),
          if (_isCtContext)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: _primaryColor.withValues(alpha: 0.3)),
                  ),
                  child: Text(
                    _branding.appName.toUpperCase(),
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LoginCreativeButton(
                  label: 'Abrir conta',
                  accentColor: _primaryColor,
                  onTap: _openRegisterPage,
                ),
                const SizedBox(height: 14),
                LoginCreativeButton(
                  label: 'Já tenho conta',
                  accentColor: _primaryColor,
                  filled: false,
                  haptic: HapticType.selection,
                  onTap: () {
                    setState(() {
                      _showLoginForm = true;
                      _loginStep = 1;
                    });
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardHeader() {
    final showBackButton = _loginStep > 1;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (showBackButton)
          GestureDetector(
            onTap: () {
              setState(() {
                if (_loginStep == 6) {
                  _loginStep = 3; // Go back to Password
                } else if (_loginStep == 5) {
                  _loginStep = 4; // Go back to Forgot Password email
                } else if (_loginStep == 4) {
                  _loginStep = 3; // Go back to Password
                } else if (_loginStep == 3 && _accounts.isNotEmpty) {
                  _loginStep = 2; // Go back to CT Selection
                } else {
                  _loginStep = 1; // Go back to Email
                }
              });
            },
            child: const Row(
              children: [
                Icon(Icons.arrow_back_ios_new, color: Colors.white70, size: 16),
                SizedBox(width: 6),
                Text(
                  'Voltar',
                  style: TextStyle(color: Colors.white70, fontSize: 15, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          )
        else
          const SizedBox(width: 60), // Spacer para balancear
        
        // Drag indicator
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        
        // Botão fechar
        GestureDetector(
          onTap: () {
            setState(() {
              _showLoginForm = false;
              _loginStep = 1;
              _accounts = [];
              _subdomainController.clear();
            });
          },
          child: const Row(
            children: [
              Text(
                'Fechar',
                style: TextStyle(color: Colors.white70, fontSize: 15, fontWeight: FontWeight.w500),
              ),
              SizedBox(width: 4),
              Icon(Icons.close, color: Colors.white70, size: 18),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActiveLoginStep(AuthState authProvider) {
    if (_loginStep == 2) {
      return _buildCtSelectionStep();
    }
    if (_loginStep == 4) {
      return _buildForgotPasswordStep(authProvider);
    }
    if (_loginStep == 5) {
      return _buildResetPasswordStep(authProvider);
    }
    if (_loginStep == 6) {
      return _build2FAStep(authProvider);
    }
    if (_useCombinedLogin(context)) {
      return _buildCombinedCredentialsStep(authProvider);
    }
    if (_loginStep == 1) {
      return _buildEmailStep(authProvider);
    }
    if (_loginStep == 3) {
      return _buildPasswordStep(authProvider);
    }
    return _buildCombinedCredentialsStep(authProvider);
  }

  Widget _buildCombinedCredentialsStep(AuthState authProvider) {
    final identifier = _emailController.text;
    final password = _passwordController.text;
    final canSubmit = identifier.trim().isNotEmpty &&
        password.isNotEmpty &&
        !authProvider.isLoading &&
        !_isCheckingEmail;

    return Column(
      key: const ValueKey('CombinedCredentialsStep'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Acesse sua conta',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 24),
        TextFormField(
          controller: _emailController,
          style: const TextStyle(color: Colors.white, fontSize: 16),
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            hintText: 'E-mail ou usuário',
            hintStyle: const TextStyle(color: Colors.white30),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            prefixIcon: const Icon(Icons.person_outline, color: Colors.white54, size: 22),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Colors.transparent),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: _primaryColor, width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          ),
          onChanged: (_) => setState(() {}),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Informe seu e-mail ou usuário';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _passwordController,
          style: const TextStyle(color: Colors.white, fontSize: 16),
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            hintText: 'Senha',
            hintStyle: const TextStyle(color: Colors.white30),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            prefixIcon: const Icon(Icons.lock_outline, color: Colors.white54, size: 22),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Colors.transparent),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: _primaryColor, width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                color: Colors.white54,
                size: 20,
              ),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          onChanged: (_) => setState(() {}),
          onFieldSubmitted: (_) {
            if (canSubmit) {
              _handleCombinedLogin();
            }
          },
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Informe sua senha';
            }
            return null;
          },
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => setState(() => _loginStep = 4),
            child: Text(
              'Esqueci minha senha',
              style: TextStyle(
                color: _primaryColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 54,
          child: ElevatedButton(
            onPressed: canSubmit ? _handleCombinedLogin : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.white.withValues(alpha: 0.08),
              disabledForegroundColor: Colors.white38,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 0,
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
            child: _isCheckingEmail || authProvider.isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Text('Entrar'),
          ),
        ),
      ],
    );
  }

  Widget _buildEmailStep(AuthState authProvider) {
    final email = _emailController.text;
    final isEmailNotEmpty = email.trim().isNotEmpty;

    return Column(
      key: const ValueKey('EmailStep'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Digite seu E-mail',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 24),
        TextFormField(
          controller: _emailController,
          style: const TextStyle(color: Colors.white, fontSize: 16),
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofocus: false,
          decoration: InputDecoration(
            hintText: 'E-mail',
            hintStyle: const TextStyle(color: Colors.white30),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            prefixIcon: const Icon(Icons.email_outlined, color: Colors.white54, size: 22),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Colors.transparent),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: _primaryColor, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Colors.redAccent.shade400, width: 1.5),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Colors.redAccent.shade400, width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          ),
          onChanged: (val) {
            setState(() {});
          },
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Informe seu e-mail';
            }
            if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(value)) {
              return 'E-mail inválido';
            }
            return null;
          },
        ),
        const SizedBox(height: 24),
        // Lembrar e-mail Switch
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Lembrar e-mail',
              style: TextStyle(color: Colors.white70, fontSize: 15),
            ),
            Switch(
              value: _rememberMe,
              activeThumbColor: _primaryColor,
              activeTrackColor: _primaryColor.withValues(alpha: 0.3),
              inactiveThumbColor: Colors.white54,
              inactiveTrackColor: Colors.white10,
              onChanged: (val) {
                setState(() {
                  _rememberMe = val;
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 32),
        // Botão Continuar
        SizedBox(
          height: 54,
          child: ElevatedButton(
            onPressed: (isEmailNotEmpty && !_isCheckingEmail)
                ? () async {
                    FocusScope.of(context).unfocus();
                    if (_formKey.currentState!.validate()) {
                      setState(() {
                        _isCheckingEmail = true;
                      });
                      final emailVal = _emailController.text.trim();
                      final result = await ref.read(authNotifierProvider.notifier).checkLoginStatus(
                        email: emailVal,
                        subdomain: _effectiveSubdomain,
                      );
                      if (!mounted) return;
                      
                      setState(() {
                        _isCheckingEmail = false;
                      });
                      
                      if (result == null) {
                        final currentError = ref.read(authNotifierProvider).errorMessage;
                        if (currentError != null) {
                          _showErrorSnackBar(currentError);
                        }
                        return;
                      }

                      if (result['exists'] == false) {
                        _showErrorSnackBar('E-mail não cadastrado. Verifique o e-mail informado ou crie uma conta.');
                        return;
                      }

                      if (result['multiple'] == true && result['accounts'] != null) {
                        setState(() {
                          _accounts = List<dynamic>.from(result['accounts']);
                          _loginStep = 2;
                        });
                      } else {
                        final singleAccount = (result['accounts'] as List?)?.isNotEmpty == true
                            ? result['accounts'][0]
                            : null;
                        setState(() {
                          _accounts = [];
                          if (singleAccount != null && singleAccount['subdomain'] != null) {
                            _subdomainController.text = singleAccount['subdomain'];
                          } else {
                            _subdomainController.clear();
                          }
                          _loginStep = 3;
                        });
                      }
                    }
                  }
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.white.withValues(alpha: 0.08),
              disabledForegroundColor: Colors.white38,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 0,
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
            child: _isCheckingEmail
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Text('Continuar'),
          ),
        ),
      ],
    );
  }

  Widget _buildCtSelectionStep() {
    return Column(
      key: const ValueKey('CtSelectionStep'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Selecione a academia',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Encontramos mais de um CT associado a este e-mail. Escolha qual deseja acessar:',
          style: TextStyle(
            color: Colors.white60,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 24),
        ..._accounts.map((acc) {
          final ctName = acc['ctName'] ?? '';
          final role = acc['role'] ?? 'user';
          final subdomain = acc['subdomain'] ?? '';
          
          String roleText = 'Aluno';
          IconData iconData = Icons.sports_martial_arts;
          if (role == 'admin') {
            roleText = 'Administrador';
            iconData = Icons.admin_panel_settings_outlined;
          } else if (role == 'instructor') {
            roleText = 'Instrutor';
            iconData = Icons.school_outlined;
          }

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.1),
                width: 1,
              ),
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  setState(() {
                    _subdomainController.text = subdomain;
                  });
                  if (_useCombinedLogin(context)) {
                    _handleLogin();
                  } else {
                    setState(() => _loginStep = 3);
                  }
                },
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 16.0),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _primaryColor.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          iconData,
                          color: _primaryColor,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ctName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              roleText,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward_ios,
                        color: Colors.white30,
                        size: 14,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildPasswordStep(AuthState authProvider) {
    final password = _passwordController.text;
    final isPasswordNotEmpty = password.isNotEmpty;

    return Column(
      key: const ValueKey('PasswordStep'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Digite sua senha',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 24),
        TextFormField(
          controller: _passwordController,
          style: const TextStyle(color: Colors.white, fontSize: 16),
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.done,
          autofocus: false,
          decoration: InputDecoration(
            hintText: 'Senha',
            hintStyle: const TextStyle(color: Colors.white30),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            prefixIcon: const Icon(Icons.lock_outline, color: Colors.white54, size: 22),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Colors.transparent),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: _primaryColor, width: 1.5),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Colors.redAccent.shade400, width: 1.5),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: Colors.redAccent.shade400, width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                color: Colors.white54,
                size: 20,
              ),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          onChanged: (val) {
            setState(() {});
          },
          onFieldSubmitted: (val) {
            if (isPasswordNotEmpty && !authProvider.isLoading) {
              _handleLogin();
            }
          },
          validator: (value) {
            if (value == null || value.isEmpty) {
              return 'Informe sua senha';
            }
            return null;
          },
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () {
              setState(() {
                _loginStep = 4;
              });
            },
            child: Text(
              'Esqueci minha senha',
              style: TextStyle(
                color: _primaryColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: 32),
        // Botão Entrar
        SizedBox(
          height: 54,
          child: ElevatedButton(
            onPressed: (isPasswordNotEmpty && !authProvider.isLoading)
                ? _handleLogin
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.white.withValues(alpha: 0.08),
              disabledForegroundColor: Colors.white38,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              elevation: 0,
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
            child: authProvider.isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.black),
                    ),
                  )
                : const Text('Entrar'),
          ),
        ),
      ],
    );
  }

  Widget _buildForgotPasswordStep(AuthState authProvider) {
    return Column(
      key: const ValueKey('ForgotPasswordStep'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Esqueci minha senha',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Enviaremos um código para ${_emailController.text} para redefinir sua senha.',
          style: const TextStyle(
            color: Colors.white60,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 32),
        SizedBox(
          height: 54,
          child: ElevatedButton(
            onPressed: authProvider.isLoading
                ? null
                : () async {
                    FocusScope.of(context).unfocus();
                    final success = await ref
                        .read(authNotifierProvider.notifier)
                        .sendPasswordResetCode(_emailController.text);
                    if (success && mounted) {
                      setState(() {
                        _loginStep = 5;
                      });
                    } else if (mounted) {
                      _showErrorSnackBar(
                        authProvider.errorMessage ?? 'Erro ao enviar código.',
                      );
                    }
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: authProvider.isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Text('Enviar Código'),
          ),
        ),
      ],
    );
  }

  Widget _buildResetPasswordStep(AuthState authProvider) {
    final code = _codeController.text;
    final newPassword = _newPasswordController.text;
    final isFormValid = code.isNotEmpty && newPassword.length >= 6;

    return Column(
      key: const ValueKey('ResetPasswordStep'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Redefinir senha',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Digite o código enviado e sua nova senha.',
          style: TextStyle(
            color: Colors.white60,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 24),
        TextFormField(
          controller: _codeController,
          style: const TextStyle(color: Colors.white, fontSize: 16),
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            hintText: 'Código de 6 dígitos',
            hintStyle: const TextStyle(color: Colors.white30),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            prefixIcon: const Icon(Icons.numbers_outlined, color: Colors.white54, size: 22),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Colors.transparent),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: _primaryColor, width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          ),
          onChanged: (val) => setState(() {}),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _newPasswordController,
          style: const TextStyle(color: Colors.white, fontSize: 16),
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            hintText: 'Nova Senha',
            hintStyle: const TextStyle(color: Colors.white30),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            prefixIcon: const Icon(Icons.lock_outline, color: Colors.white54, size: 22),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Colors.transparent),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: _primaryColor, width: 1.5),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            suffixIcon: IconButton(
              icon: Icon(
                _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                color: Colors.white54,
                size: 20,
              ),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          onChanged: (val) => setState(() {}),
        ),
        const SizedBox(height: 32),
        SizedBox(
          height: 54,
          child: ElevatedButton(
            onPressed: (isFormValid && !authProvider.isLoading)
                ? () async {
                    FocusScope.of(context).unfocus();
                    final success = await ref
                        .read(authNotifierProvider.notifier)
                        .completePasswordReset(
                          code: code,
                          newPassword: newPassword,
                        );
                    if (!success && mounted) {
                      _showErrorSnackBar(
                        authProvider.errorMessage ?? 'Erro ao redefinir senha.',
                      );
                    }
                  }
                : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.white.withValues(alpha: 0.08),
              disabledForegroundColor: Colors.white38,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: authProvider.isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.black),
                    ),
                  )
                : const Text('Redefinir e Entrar'),
          ),
        ),
      ],
    );
  }

  Widget _build2FAStep(AuthState authProvider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Verificação de 2 Fatores',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w600,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        const Text(
          'Um código foi enviado para o seu e-mail. Insira-o abaixo para continuar.',
          style: TextStyle(color: Colors.white70, fontSize: 14),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        TextFormField(
          controller: _codeController,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: Colors.white, fontSize: 16),
          textAlign: TextAlign.center,
          maxLength: 6,
          decoration: InputDecoration(
            hintText: '000000',
            hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.05),
            counterText: '',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
          onChanged: (val) {
            if (val.length == 6) {
              _handleSecondFactorLogin();
            }
          },
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 52,
          child: ElevatedButton(
            onPressed: authProvider.isLoading ? null : _handleSecondFactorLogin,
            style: ElevatedButton.styleFrom(
              backgroundColor: _primaryColor,
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.white.withValues(alpha: 0.08),
              disabledForegroundColor: Colors.white38,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: authProvider.isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.black),
                    ),
                  )
                : const Text('Confirmar'),
          ),
        ),
      ],
    );
  }

  Widget _buildLoginBottomCard(AuthState authProvider, Size size) {
    return LoginGlassSheet(
      accentColor: _primaryColor,
      child: Padding(
        padding: const EdgeInsets.only(
          left: 24.0,
          right: 24.0,
          top: 12.0,
          bottom: 24.0,
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  _buildCardHeader(),
                  if (_loginErrorMessage != null) ...[
                    const SizedBox(height: 16),
                    LoginErrorBanner(
                      message: _loginErrorMessage!,
                      accentColor: const Color(0xFFFF6B6B),
                      onDismiss: _clearLoginError,
                    ),
                  ],
                  const SizedBox(height: 28),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeInOut,
                    child: _buildActiveLoginStep(authProvider),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────
  // Layout Web (Split-Screen)
  // ──────────────────────────────────────────────

  /// Painel esquerdo: imagem de fundo + texto de boas-vindas.
  Widget _buildWebLeftPanel() {
    return Expanded(
      flex: 55,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _buildBackgroundVideo(),
          Positioned.fill(child: _buildVideoDarkOverlay()),
          LoginArenaBackground(accentColor: _primaryColor),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withValues(alpha: 0.18),
                  Colors.transparent,
                  Colors.black.withValues(alpha: 0.28),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(48.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    LoginLogoHalo(
                      accentColor: _primaryColor,
                      child: SizedBox(
                        width: 52,
                        height: 52,
                        child: _buildBrandLogo(fit: BoxFit.contain),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      _branding.appName.toUpperCase(),
                      style: GoogleFonts.outfit(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2.0,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                Text(
                  'ÁREA DO\nMEMBRO',
                  style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 52,
                    fontWeight: FontWeight.w900,
                    height: 1.05,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 16),
                LoginRotatingTagline(accentColor: _primaryColor),
                const SizedBox(height: 28),
                LoginStatStrip(accentColor: _primaryColor),
                const SizedBox(height: 48),
                Text(
                  'DESENVOLVIDO POR FGA',
                  style: GoogleFonts.inter(
                    color: Colors.white.withValues(alpha: 0.35),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Painel direito: formulário de login.
  Widget _buildWebRightPanel(AuthState authProvider) {
    return Expanded(
      flex: 45,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF121214),
              Color(0xFF0A0A0C),
            ],
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 40.0,
                  vertical: 60.0,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Logo centralizada
                      Center(
                        child: SizedBox(
                          width: 130,
                          height: 130,
                          child: _buildBrandLogo(fit: BoxFit.contain),
                        ),
                      ),
                      const SizedBox(height: 32),
                      // Título
                      const Text(
                        'ACESSE SUA CONTA',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _useCombinedLogin(context)
                            ? 'Informe seu e-mail ou usuário e senha'
                            : 'Informe seu e-mail para continuar',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.5),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 40),
                      if (_loginErrorMessage != null) ...[
                        LoginErrorBanner(
                          message: _loginErrorMessage!,
                          accentColor: const Color(0xFFFF6B6B),
                          onDismiss: _clearLoginError,
                        ),
                        const SizedBox(height: 20),
                      ],
                      // Conteúdo dos passos
                      AnimatedSize(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeInOut,
                        child: _buildActiveLoginStep(authProvider),
                      ),
                      const SizedBox(height: 32),
                      // Back step button
                      if (_loginStep > 1)
                        Center(
                          child: TextButton.icon(
                            onPressed: () {
                              setState(() {
                                if (_loginStep == 6) {
                                  _loginStep = 3;
                                } else if (_loginStep == 5) {
                                  _loginStep = 4;
                                } else if (_loginStep == 4) {
                                  _loginStep = 3;
                                } else if (_loginStep == 3 && _accounts.isNotEmpty) {
                                  _loginStep = 2;
                                } else {
                                  _loginStep = 1;
                                }
                              });
                            },
                            icon: const Icon(
                              Icons.arrow_back_ios_new,
                              size: 14,
                              color: Colors.white54,
                            ),
                            label: const Text(
                              'Voltar',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),
                      // Linha separadora
                      Divider(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                      const SizedBox(height: 16),
                      // Link cadastro
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Não tem conta? ',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 14,
                            ),
                          ),
                          GestureDetector(
                            onTap: _openRegisterPage,
                            child: Text(
                              'Cadastre-se no site',
                              style: TextStyle(
                                color: _primaryColor,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Layout completo para web/tablet (split-screen horizontal).
  Widget _buildWebLayout(AuthState authProvider) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Row(
        children: [
          _buildWebLeftPanel(),
          _buildWebRightPanel(authProvider),
        ],
      ),
    );
  }

  // ──────────────────────────────────────────────
  // Layout Mobile (original)
  // ──────────────────────────────────────────────

  Widget _buildMobileLayout(AuthState authProvider, Size size) {
    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          Positioned.fill(child: _buildBackgroundVideo()),
          Positioned.fill(child: _buildVideoDarkOverlay()),
          Positioned.fill(
            child: LoginArenaBackground(accentColor: _primaryColor),
          ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.12),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.22),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: PwaInstallBanner(),
          ),
          _buildWelcomeView(),
          IgnorePointer(
            ignoring: !_showLoginForm,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 300),
              opacity: _showLoginForm ? 1.0 : 0.0,
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _showLoginForm = false;
                    _loginStep = 1;
                    _accounts = [];
                    _subdomainController.clear();
                  });
                },
                child: Container(
                  color: Colors.black.withValues(alpha: 0.55),
                ),
              ),
            ),
          ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            left: 0,
            right: 0,
            bottom: _showLoginForm
                ? MediaQuery.of(context).viewInsets.bottom
                : -size.height * 0.7,
            child: _buildLoginBottomCard(authProvider, size),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = ref.watch(authNotifierProvider);
    final size = MediaQuery.of(context).size;
    final isWebLayout = size.width >= _kWebBreakpoint;

    if (isWebLayout) {
      return _buildWebLayout(authProvider);
    }
    return _buildMobileLayout(authProvider, size);
  }
}
