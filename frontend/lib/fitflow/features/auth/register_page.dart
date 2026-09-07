import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import 'widgets/chat_bubble.dart';
import 'widgets/chat_input_bar.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/client_config.dart';
import '../../core/config/fitflow_branding_provider.dart';
import '../../core/config/runtime_ct_config.dart';
import '../../core/pwa/pwa_utils.dart';
import '../../../core/utils/email_validator.dart';

// ─── Data model ─────────────────────────────────────────────────────────────

const double _kWebBreakpoint = 800.0;

enum _MessageSender { bot, user }

class _ChatMessage {
  final String text;
  final _MessageSender sender;

  const _ChatMessage({
    required this.text,
    required this.sender,
  });
}

enum _RegistrationStep {
  roleSelection,
  ctCode,
  name,
  phone,
  modalities,
  ctName,
  subdomain,
  email,
  password,
  confirmPassword,
  submitting,
  done,
  error,
}

// ─── Page ───────────────────────────────────────────────────────────────────

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});

  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _scrollController = ScrollController();

  final List<_ChatMessage> _messages = [];
  _RegistrationStep _step = _RegistrationStep.roleSelection;
  bool _showTyping = false;
  double _lastViewInsetBottom = 0;
  /// Incrementado ao reiniciar — cancela `_botSays` / handlers em voo.
  int _flowGeneration = 0;

  // Collected data
  bool _isOwner = false;
  bool _isInstructor = false;
  bool _isLoadingCt = false;
  String _ctCode = '';
  String _ctName = '';
  String _subdomain = '';
  String _name = '';
  String _phone = '';
  String _whatsapp = '';
  List<String> _ctModalities = [];
  final List<String> _selectedModalities = [];
  String _email = '';
  bool _isCorrectingEmail = false;
  String _password = '';

  FitflowBranding get _branding => ref.watch(fitflowBrandingProvider);
  Color get _primaryColor => _branding.primaryColor;

  bool get _isCtBranded =>
      ClientConfig.isCustomClient ||
      (ref.watch(runtimeCtConfigProvider)?.orgSlug.isNotEmpty ?? false);

  String? get _ctSlug =>
      ClientConfig.isCustomClient
          ? ClientConfig.orgSlug
          : ref.watch(runtimeCtConfigProvider)?.orgSlug;

  // Input config for current step
  bool get _isObscure =>
      _step == _RegistrationStep.password ||
      _step == _RegistrationStep.confirmPassword;

  TextInputType get _keyboardType {
    switch (_step) {
      case _RegistrationStep.ctCode:
        return TextInputType.number;
      case _RegistrationStep.phone:
        return TextInputType.phone;
      case _RegistrationStep.email:
        return TextInputType.emailAddress;
      default:
        return TextInputType.text;
    }
  }

  String get _hintText {
    switch (_step) {
      case _RegistrationStep.ctCode:
        return 'Código do CT (Ex: 4034)';
      case _RegistrationStep.name:
        return 'Seu nome completo';
      case _RegistrationStep.phone:
        return '(88) 9 9999-9999';
      case _RegistrationStep.modalities:
        return 'Escolha as opções abaixo';
      case _RegistrationStep.ctName:
        return 'Nome da sua Academia / CT';
      case _RegistrationStep.subdomain:
        return 'link-da-academia';
      case _RegistrationStep.email:
        return 'seu@email.com';
      case _RegistrationStep.password:
        return 'Mínimo 6 caracteres';
      case _RegistrationStep.confirmPassword:
        return 'Repita a senha';
      default:
        return '';
    }
  }

  List<QuickReply> get _quickRepliesForStep {
    if (_step == _RegistrationStep.roleSelection) {
      if (_isCtBranded) {
        return const [
          QuickReply(label: 'Sou Aluno', value: 'student', isPrimary: true),
        ];
      }
      return const [
        QuickReply(label: 'Sou Aluno', value: 'student', isPrimary: true),
        QuickReply(label: 'Sou Dono de CT', value: 'owner'),
      ];
    }
    if (_step == _RegistrationStep.modalities) {
      final List<QuickReply> replies = [];
      for (final mod in _ctModalities) {
        final isSelected = _selectedModalities.contains(mod);
        replies.add(QuickReply(
          label: isSelected ? '✅ $mod' : mod,
          value: mod,
          isPrimary: isSelected,
        ));
      }
      replies.add(QuickReply(
        label: _selectedModalities.isEmpty ? 'Pular etapa' : 'Concluído',
        value: 'done',
        isPrimary: _selectedModalities.isNotEmpty,
      ));
      return replies;
    }
    return const [];
  }

  bool get _inputEnabled =>
      _step != _RegistrationStep.submitting &&
      _step != _RegistrationStep.done &&
      _step != _RegistrationStep.error;

  bool get _canRestartRegistration =>
      _step != _RegistrationStep.submitting &&
      _step != _RegistrationStep.done;

  Future<void> _loadCtBySlug(String slug) async {
    setState(() => _isLoadingCt = true);
    try {
      final authNotifier = ref.read(authNotifierProvider.notifier);
      final ct = await authNotifier.authService.lookupCtBySlug(slug);
      if (ct != null && mounted) {
        setState(() {
          _subdomain = slug;
          _ctCode = (ct['ctCode'] as String? ?? '').trim();
          _ctName = (ct['name'] as String? ?? _branding.appName).trim();
          final rawModalities = ct['modalities'];
          if (rawModalities is List) {
            _ctModalities = rawModalities.map((e) => e.toString()).toList();
          } else {
            _ctModalities = [];
          }
        });
      }
    } catch (e) {
      debugPrint('RegisterPage: Erro ao buscar CT: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingCt = false);
      }
    }
  }

  Future<void> _loadCustomClientCt() async {
    final slug = _ctSlug;
    if (slug == null || slug.isEmpty) return;
    await _loadCtBySlug(slug);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCustomClientCt());
    Future.delayed(const Duration(milliseconds: 600), _sendFirstMessage);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // ─── Scroll ───────────────────────────────────────────────────────────────

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 100,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  // ─── Message helpers ──────────────────────────────────────────────────────

  void _addMessage(_ChatMessage msg) {
    setState(() => _messages.add(msg));
    _scrollToBottom();
  }

  void _userSaid(String text) {
    _addMessage(_ChatMessage(text: text, sender: _MessageSender.user));
  }

  Future<void> _botSays(String text, {int delayMs = 800}) async {
    final gen = _flowGeneration;
    setState(() => _showTyping = true);
    _scrollToBottom();
    await Future.delayed(Duration(milliseconds: delayMs));
    if (!mounted || gen != _flowGeneration) return;
    setState(() => _showTyping = false);
    _addMessage(_ChatMessage(text: text, sender: _MessageSender.bot));
  }

  void _clearRegistrationData() {
    _isOwner = false;
    _isInstructor = false;
    _name = '';
    _phone = '';
    _whatsapp = '';
    _selectedModalities.clear();
    _email = '';
    _isCorrectingEmail = false;
    _password = '';
    if (!_isCtBranded) {
      _ctCode = '';
      _ctName = '';
      _subdomain = '';
      _ctModalities = [];
    }
  }

  Future<void> _restartRegistration() async {
    if (!_canRestartRegistration) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text(
          'Reiniciar cadastro?',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          'O progresso atual será apagado e o chat começará do zero.',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.75)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancelar',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Reiniciar',
              style: TextStyle(
                color: _primaryColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    _flowGeneration++;
    setState(() {
      _messages.clear();
      _showTyping = false;
      _step = _RegistrationStep.roleSelection;
      _clearRegistrationData();
    });

    if (_isCtBranded) {
      await _loadCustomClientCt();
    }
    if (!mounted) return;
    await _sendFirstMessage();
  }

  // ─── Flow ─────────────────────────────────────────────────────────────────

  Future<bool> _isOffline() async {
    if (kIsWeb) return !isBrowserOnline();
    
    try {
      final result = await InternetAddress.lookup('example.com')
          .timeout(const Duration(seconds: 2));
      return result.isEmpty || result[0].rawAddress.isEmpty;
    } catch (_) {
      return true;
    }
  }

  Future<void> _sendFirstMessage() async {
    final gen = _flowGeneration;
    final offline = await _isOffline();
    if (!mounted || gen != _flowGeneration) return;
    if (offline) {
      await _botSays(
        'Parece que você está sem conexão com a internet. 📶\n\nPor favor, verifique sua conexão para podermos realizar o seu cadastro.',
        delayMs: 400,
      );
      return;
    }

    if (_isCtBranded) {
      _isOwner = false;
      _isInstructor = false;
      if (_isLoadingCt) {
        setState(() => _showTyping = true);
        int attempts = 0;
        while (_isLoadingCt && attempts < 15) {
          await Future.delayed(const Duration(milliseconds: 200));
          attempts++;
          if (!mounted || gen != _flowGeneration) return;
        }
        if (!mounted || gen != _flowGeneration) return;
        setState(() => _showTyping = false);
      }
      if (!mounted || gen != _flowGeneration) return;
      setState(() => _step = _RegistrationStep.name);
      await _botSays(
        'Excelente! Vamos iniciar o seu cadastro na $_ctName.\n\nQual é o seu nome completo?',
        delayMs: 400,
      );
    } else {
      await _botSays(
        'Olá! Seja bem-vindo(a) ao Fit Flow. 🥋\n\nVocê é Aluno ou Dono de CT?',
        delayMs: 400,
      );
    }
  }

  Future<void> _handleInput(String input) async {
    final normalized = input.trim().toLowerCase();
    if (_canRestartRegistration &&
        (normalized == 'reiniciar' ||
            normalized == 'recomeçar' ||
            normalized == 'recomecar' ||
            normalized == 'começar de novo' ||
            normalized == 'comecar de novo')) {
      await _restartRegistration();
      return;
    }

    switch (_step) {
      case _RegistrationStep.roleSelection:
        await _handleRoleSelection(input);
        break;
      case _RegistrationStep.ctCode:
        await _handleCtCode(input);
        break;
      case _RegistrationStep.name:
        await _handleName(input);
        break;
      case _RegistrationStep.phone:
        await _handlePhone(input);
        break;
      case _RegistrationStep.modalities:
        await _handleModalities(input);
        break;
      case _RegistrationStep.ctName:
        await _handleCtName(input);
        break;
      case _RegistrationStep.subdomain:
        await _handleSubdomain(input);
        break;
      case _RegistrationStep.email:
        await _handleEmail(input);
        break;
      case _RegistrationStep.password:
        await _handlePassword(input);
        break;
      case _RegistrationStep.confirmPassword:
        await _handleConfirmPassword(input);
        break;
      default:
        break;
    }
  }

  Future<void> _handleRoleSelection(String choice) async {
    if (_isCtBranded) {
      _isOwner = false;
      _isInstructor = false;
      _userSaid('Sou Aluno');

      if (_isLoadingCt) {
        setState(() => _showTyping = true);
        int attempts = 0;
        while (_isLoadingCt && attempts < 15) {
          await Future.delayed(const Duration(milliseconds: 200));
          attempts++;
        }
        setState(() => _showTyping = false);
      }

      setState(() => _step = _RegistrationStep.name);
      await _botSays('Excelente! Vamos iniciar o seu cadastro na $_ctName.\n\nQual é o seu nome completo?');
    } else {
      _isInstructor = false;
      _userSaid(choice == 'owner' ? 'Sou Dono de CT' : 'Sou Aluno');
      if (choice == 'owner') {
        _isOwner = true;
        setState(() => _step = _RegistrationStep.name);
        await _botSays('Sensacional! Vamos criar a conta de administrador para o seu CT. 🚀\n\nQual é o seu nome completo (dono do CT)?');
      } else {
        _isOwner = false;
        setState(() => _step = _RegistrationStep.ctCode);
        await _botSays('Olá! Vamos iniciar a sua matrícula. 📝\n\nPrimeiro, digite o código do seu Centro de Treinamento (CT):');
      }
    }
  }

  Future<void> _handleCtCode(String input) async {
    final code = input.trim();
    if (code.isEmpty) {
      _userSaid(input);
      await _botSays('Por favor, informe o código do seu CT.');
      return;
    }

    _userSaid(code);
    setState(() => _showTyping = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final ct = await authProvider.authService.lookupCtByCode(code);

      if (ct == null) {
        await _botSays(
          'Código "$code" não encontrado. 😕\n\nVerifique o código com seu professor e tente novamente.',
        );
        return;
      }

      _ctCode = code;
      _ctName = (ct['name'] as String? ?? '').trim();
      final rawModalities = ct['modalities'];
      if (rawModalities is List) {
        _ctModalities = rawModalities.map((e) => e.toString()).toList();
      } else {
        _ctModalities = [];
      }

      setState(() => _step = _RegistrationStep.name);
      await _botSays('Sensacional! Encontramos o CT:\n\n🥋 $_ctName\n\nAgora, qual é o seu nome completo?');
    } catch (e) {
      debugPrint('_handleCtCode error: $e');
      final offline = await _isOffline();
      if (offline) {
        await _botSays('Sem conexão com a internet. 📶\n\nVerifique sua conexão e tente novamente.');
      } else {
        await _botSays('Ops! Ocorreu um erro ao validar o código. Tente novamente.');
      }
    } finally {
      setState(() => _showTyping = false);
    }
  }

  Future<void> _handleName(String input) async {
    final trimmed = input.trim();
    if (trimmed.split(' ').length < 2) {
      _userSaid(trimmed);
      await _botSays('Por favor, informe seu nome completo (nome e sobrenome).');
      return;
    }
    _name = trimmed;
    _userSaid(trimmed);
    setState(() => _step = _RegistrationStep.phone);
    await _botSays('Oi, $_name! 👋\n\nQual é o seu celular?');
  }

  Future<void> _handlePhone(String input) async {
    final digits = input.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10) {
      _userSaid(input);
      await _botSays('Informe um número de telefone válido com DDD.');
      return;
    }
    _phone = input.trim();
    _whatsapp = _phone; // WhatsApp = mesmo celular, sem pergunta extra
    _userSaid(_phone);

    if (_isOwner) {
      setState(() => _step = _RegistrationStep.ctName);
      await _botSays('Qual é o nome da sua academia / CT?');
    } else {
      setState(() => _step = _RegistrationStep.password);
      await _botSays('Quase lá! 🔐\n\nCrie uma senha de acesso para o app.\n(Mínimo 6 caracteres)');
    }
  }

  Future<void> _handleModalities(String input) async {
    if (input == 'done') {
      if (_selectedModalities.isEmpty) {
        _userSaid('Nenhuma modalidade selecionada');
      } else {
        _userSaid('Minhas modalidades: ${_selectedModalities.join(', ')}');
      }
      setState(() => _step = _RegistrationStep.email);
      await _botSays('Perfeito! Para finalizar, qual é o seu e-mail?');
      return;
    }

    if (_ctModalities.contains(input)) {
      setState(() {
        if (_selectedModalities.contains(input)) {
          _selectedModalities.remove(input);
        } else {
          _selectedModalities.add(input);
        }
      });
    } else {
      final trimmed = input.trim();
      if (trimmed.isNotEmpty) {
        setState(() {
          if (!_selectedModalities.contains(trimmed)) {
            _selectedModalities.add(trimmed);
            _userSaid('Adicionado: $trimmed');
          }
        });
      }
    }
  }

  Future<void> _handleCtName(String input) async {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      _userSaid(input);
      await _botSays('Por favor, informe o nome da sua academia.');
      return;
    }
    _ctName = trimmed;
    _userSaid(_ctName);

    // Sugere um subdomínio inicial baseado no nome da academia formatado (minúsculas, sem acentos, sem espaços)
    final suggestedSubdomain = _ctName
        .toLowerCase()
        .replaceAll(RegExp(r'[áàâãä]'), 'a')
        .replaceAll(RegExp(r'[éèêë]'), 'e')
        .replaceAll(RegExp(r'[íìîï]'), 'i')
        .replaceAll(RegExp(r'[óòôõö]'), 'o')
        .replaceAll(RegExp(r'[úùûü]'), 'u')
        .replaceAll(RegExp(r'[ç]'), 'c')
        .replaceAll(RegExp(r'[^a-z0-9\s-]'), '')
        .replaceAll(RegExp(r'\s+'), '-');

    setState(() => _step = _RegistrationStep.subdomain);
    await _botSays('Qual link você deseja para a página da sua academia?\nExemplo: fightflowtm.com.br/sua-academia\n\nDigite apenas o final (sugerimos: $suggestedSubdomain):');
  }

  Future<void> _handleSubdomain(String input) async {
    final trimmed = input.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '-');
    if (trimmed.isEmpty) {
      _userSaid(input);
      await _botSays('Por favor, informe o link/subdomínio desejado.');
      return;
    }
    _userSaid(trimmed);
    _subdomain = trimmed;

    setState(() => _step = _RegistrationStep.email);
    await _botSays('Qual é o seu e-mail de acesso administrativo?');
  }


  Future<void> _handleEmail(String input) async {
    final trimmed = input.trim();
    if (!isValidEmail(trimmed)) {
      _userSaid(trimmed);
      await _botSays('E-mail inválido. Por favor, tente novamente.');
      return;
    }
    _email = trimmed;
    _userSaid(_email);
    
    if (_isCorrectingEmail) {
      setState(() => _isCorrectingEmail = false);
      await _submitRegistration();
    } else {
      setState(() => _step = _RegistrationStep.password);
      await _botSays('Quase lá! 🔐\n\nCrie uma senha de acesso para o app.\n(Mínimo 6 caracteres)');
    }
  }

  Future<void> _handlePassword(String input) async {
    if (input.length < 6) {
      _userSaid('••••••');
      await _botSays('A senha precisa ter pelo menos 6 caracteres. Tente novamente.');
      return;
    }
    _password = input;
    _userSaid('••••••');
    setState(() => _step = _RegistrationStep.confirmPassword);
    await _botSays('Confirme sua senha:');
  }

  Future<void> _handleConfirmPassword(String input) async {
    if (input != _password) {
      _userSaid('••••••');
      await _botSays('As senhas não coincidem. Por favor, confirme sua senha novamente.');
      return;
    }
    _userSaid('••••••');
    await _submitRegistration();
  }

  Future<void> _submitRegistration() async {
    final authProvider = ref.read(authNotifierProvider.notifier);
    setState(() => _step = _RegistrationStep.submitting);
    await _botSays('Criando sua conta...', delayMs: 600);

    bool success;
    if (_isOwner) {
      success = await authProvider.registerCtOwner(
        name: _name,
        phone: _phone,
        email: _email,
        password: _password,
        ctName: _ctName,
        subdomain: _subdomain,
      );
    } else {
      success = await authProvider.register(
        name: _name,
        phone: _phone,
        email: _email.isNotEmpty ? _email : null,
        birthDate: null,
        password: _password,
        ctCode: _isCtBranded ? null : _ctCode,
        subdomain: _ctSlug,
        categoryId: null,
        categoryIds: null,
        planId: null,
        whatsapp: _whatsapp,
        modalities: _selectedModalities,
      );
    }

    if (!mounted) return;

    if (success) {
      // Navegação feita exclusivamente pelo redirect do GoRouter
      // (mesmo padrão do login — evita corrida de router.go + redirect no PWA).
      return;
    }

    final errorMsg = authProvider.errorMessage ?? 'Erro desconhecido';
    final isEmailError = errorMsg.toLowerCase().contains('e-mail') ||
        errorMsg.toLowerCase().contains('email');

    if (isEmailError && (_isOwner || _email.isNotEmpty)) {
      setState(() {
        _isCorrectingEmail = true;
        _step = _RegistrationStep.email;
      });
      await _botSays(
        'Ops! Esse e-mail já está cadastrado. 😕\n\nPor favor, digite outro e-mail para continuarmos:',
        delayMs: 500,
      );
    } else {
      setState(() => _step = _RegistrationStep.error);
      await _botSays(
        'Ops! Não conseguimos criar sua conta. 😕\n\n$errorMsg\n\nQuer tentar novamente?',
        delayMs: 300,
      );
    }
  }


  Widget _buildBrandLogo({double size = 60, BoxFit fit = BoxFit.contain}) {
    final logoUrl = _branding.logoUrl;
    if (logoUrl.isNotEmpty) {
      return Image.network(
        logoUrl,
        fit: fit,
        errorBuilder: (context, error, stackTrace) => Image.asset(
          'assets/images/logo-atualizada-padded.png',
          fit: fit,
        ),
      );
    }
    return Image.asset(
      'assets/images/logo-atualizada-padded.png',
      fit: fit,
    );
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Background image with gradient
          Positioned.fill(
            child: Image.asset('assets/images/imagemdefundo.png', fit: BoxFit.cover),
          ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.85),
                    Colors.black.withValues(alpha: 0.6),
                    Colors.black.withValues(alpha: 0.90),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),

          // Main content
          SafeArea(
            child: Column(
              children: [
                _buildHeader(),
                Expanded(child: _buildChatList()),
                if (_inputEnabled)
                  ChatInputBar(
                    hintText: _hintText,
                    isLoading: _step == _RegistrationStep.submitting,
                    obscureText: _isObscure,
                    keyboardType: _keyboardType,
                    inputFormatters: _step == _RegistrationStep.phone
                        ? const [BrazilianPhoneInputFormatter()]
                        : const [],
                    quickReplies: _quickRepliesForStep,
                    onSend: _handleInput,
                    onQuickReply: (r) => _handleInput(r.value),
                    hideTextField: _step == _RegistrationStep.roleSelection,
                  ),
                if (_step == _RegistrationStep.error)
                  _buildRetryButton(),
                if (_step == _RegistrationStep.done)
                  _buildDoneFooter(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWebLeftPanel() {
    return Expanded(
      flex: 55,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/imagemdefundo.png', fit: BoxFit.cover),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.black.withValues(alpha: 0.55),
                  Colors.black.withValues(alpha: 0.25),
                  Colors.black.withValues(alpha: 0.65),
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
                    SizedBox(
                      width: 60,
                      height: 60,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: _buildBrandLogo(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _branding.appName.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2.0,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                const Text(
                  'CRIE SUA\nCONTA',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 52,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: 60,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _primaryColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Inicie sua jornada no tatame agora mesmo.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 16,
                    fontWeight: FontWeight.w300,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 48),
                Text(
                  'DESENVOLVIDO POR FGA',
                  style: TextStyle(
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

  Widget _buildWebRightPanel() {
    return Expanded(
      flex: 45,
      child: Container(
        color: const Color(0xFF0F0F0F),
        alignment: Alignment.center,
        child: Container(
          width: 440,
          height: 750,
          margin: const EdgeInsets.symmetric(vertical: 40),
          decoration: BoxDecoration(
            color: const Color(0xFF141414),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.6),
                blurRadius: 40,
                offset: const Offset(0, 20),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Column(
              children: [
                _buildHeader(),
                Expanded(child: _buildChatList()),
                if (_inputEnabled)
                  ChatInputBar(
                    hintText: _hintText,
                    isLoading: _step == _RegistrationStep.submitting,
                    obscureText: _isObscure,
                    keyboardType: _keyboardType,
                    inputFormatters: _step == _RegistrationStep.phone
                        ? const [BrazilianPhoneInputFormatter()]
                        : const [],
                    quickReplies: _quickRepliesForStep,
                    onSend: _handleInput,
                    onQuickReply: (r) => _handleInput(r.value),
                    hideTextField: _step == _RegistrationStep.roleSelection,
                  ),
                if (_step == _RegistrationStep.error)
                  _buildRetryButton(),
                if (_step == _RegistrationStep.done)
                  _buildDoneFooter(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isWebLayout = size.width >= _kWebBreakpoint;

    final currentBottomInset = MediaQuery.of(context).viewInsets.bottom;
    if (currentBottomInset > 0 && _lastViewInsetBottom == 0) {
      _scrollToBottom();
    }
    _lastViewInsetBottom = currentBottomInset;

    if (isWebLayout) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Row(
          children: [
            _buildWebLeftPanel(),
            _buildWebRightPanel(),
          ],
        ),
      );
    }

    return _buildMobileLayout();
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.4),
        border: Border(
          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
          GestureDetector(
            onTap: () => context.pop(),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_back_ios_new,
                color: Colors.white70,
                size: 16,
              ),
            ),
          ),
          const SizedBox(width: 14),
          // Bot avatar
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: _primaryColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: _primaryColor.withValues(alpha: 0.3),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: ClipOval(
              child: _branding.logoUrl.isNotEmpty
                  ? Image.network(
                      _branding.logoUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.sports_martial_arts,
                        color: Colors.white,
                        size: 20,
                      ),
                    )
                  : const Icon(
                      Icons.sports_martial_arts,
                      color: Colors.white,
                      size: 20,
                    ),
            ),
          ),

          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _branding.appName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                Text(
                  'Assistente de matrícula',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.55),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (_canRestartRegistration) ...[
            const SizedBox(width: 8),
            Tooltip(
              message: 'Apaga o progresso e começa o cadastro do zero',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _restartRegistration,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.refresh_rounded,
                          color: _primaryColor,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Reiniciar',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
            ],
          ),
          const SizedBox(height: 10),
          _buildStepIndicator(),
        ],
      ),
    );
  }

  Widget _buildStepIndicator() {
    final activeSteps = _isOwner
        ? [
            _RegistrationStep.roleSelection,
            _RegistrationStep.name,
            _RegistrationStep.phone,
            _RegistrationStep.ctName,
            _RegistrationStep.subdomain,
            _RegistrationStep.email,
            _RegistrationStep.password,
            _RegistrationStep.confirmPassword,
          ]
        : [
            _RegistrationStep.roleSelection,
            if (!_isCtBranded) _RegistrationStep.ctCode,
            _RegistrationStep.name,
            _RegistrationStep.phone,
            _RegistrationStep.password,
            _RegistrationStep.confirmPassword,
          ];

    final stepIndex = activeSteps.indexOf(_step);
    final totalSteps = activeSteps.length;
    final clampedIndex = stepIndex.clamp(0, totalSteps - 1);
    final progress = (clampedIndex + 1) / totalSteps;

    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: _step == _RegistrationStep.done ? 1.0 : progress,
              backgroundColor: Colors.white.withValues(alpha: 0.1),
              valueColor: AlwaysStoppedAnimation<Color>(_primaryColor),
              minHeight: 3,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          _step == _RegistrationStep.done
              ? 'Concluído!'
              : _step == _RegistrationStep.submitting
                  ? 'Criando...'
                  : 'Etapa ${clampedIndex + 1}/$totalSteps',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.5),
            fontSize: 11,
          ),
        ),
      ],
    );
  }


  Widget _buildChatList() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      itemCount: _messages.length + (_showTyping ? 1 : 0),
      itemBuilder: (context, index) {
        if (_showTyping && index == _messages.length) {
          return const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: TypingIndicator(),
          );
        }
        final msg = _messages[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: ChatBubble(
            message: msg.text,
            isBot: msg.sender == _MessageSender.bot,
          ),
        );
      },
    );
  }

  Widget _buildRetryButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _step = _RegistrationStep.confirmPassword;
                  if (_messages.isNotEmpty) {
                    _messages.removeLast(); // Remove the error message
                  }
                });
                _botSays(
                  'Tudo bem! Confirme sua senha novamente:',
                  delayMs: 300,
                );
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Tentar novamente'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
                textStyle: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              onPressed: _restartRegistration,
              icon: Icon(Icons.restart_alt_rounded, color: _primaryColor),
              label: Text(
                'Reiniciar cadastro',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.9),
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDoneFooter() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor:
                  AlwaysStoppedAnimation<Color>(_primaryColor),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'Redirecionando...',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
