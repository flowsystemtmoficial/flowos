import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../core/auth/auth_provider.dart';
import 'package:go_router/go_router.dart';

class AdminOnboardingPage extends ConsumerStatefulWidget {
  final bool isReplay;
  final VoidCallback? onCompleted;

  const AdminOnboardingPage({
    super.key,
    this.isReplay = false,
    this.onCompleted,
  });

  @override
  ConsumerState<AdminOnboardingPage> createState() => _AdminOnboardingPageState();
}

class _AdminOnboardingPageState extends ConsumerState<AdminOnboardingPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  late AnimationController _animationController;

  String? _profilePhotoPath;
  XFile? _profilePhotoXFile;
  bool _isUploadingPhoto = false;

  bool _isMpConfigured = false;
  bool _isConnectingMpOAuth = false;
  bool _isLoadingMpStatus = false;

  // Criar Turmas onboarding states
  final List<Map<String, dynamic>> _createdClasses = [];
  bool _showClassForm = true;
  final TextEditingController _classNameController = TextEditingController();
  final TextEditingController _classPriceController = TextEditingController(text: '100');
  final TextEditingController _classStartTimeController = TextEditingController(text: '19:00');
  final TextEditingController _classEndTimeController = TextEditingController(text: '20:00');
  final List<int> _selectedClassDays = [];
  final List<String> _selectedClassModalities = [];
  bool _isCreatingClass = false;
  String? _classCreationError;

  final List<Map<String, dynamic>> _weekDays = [
    {'value': 1, 'label': 'Seg'},
    {'value': 2, 'label': 'Ter'},
    {'value': 3, 'label': 'Qua'},
    {'value': 4, 'label': 'Qui'},
    {'value': 5, 'label': 'Sex'},
    {'value': 6, 'label': 'Sáb'},
    {'value': 7, 'label': 'Dom'},
  ];

  final List<String> _suggestedModalities = [
    'Jiu-Jitsu',
    'Muay Thai',
    'Boxe',
    'Nô-Gi',
    'Judô',
    'Funcional',
    'MMA',
    'Karate',
  ];

  final List<AdminOnboardingSlideData> _slides = [
    AdminOnboardingSlideData(
      title: 'Bem-vindo ao Painel do CT! 👊',
      description: 'Olá, Administrador. Este guia rápido foi preparado para apresentar as principais ferramentas de gestão do seu Centro de Treinamento.',
      icon: Icons.admin_panel_settings_rounded,
      gradientColors: const [Color(0xFFFF6D00), Color(0xFFFFC107)],
      illustrationBuilder: (context) => const WelcomeIllustration(),
    ),
    AdminOnboardingSlideData(
      title: 'Gestão de Alunos e Turmas',
      description: 'Tenha controle total do cadastro de membros, enturmações, planos contratados, frequências e horários das aulas em tempo real.',
      icon: Icons.people_alt_rounded,
      gradientColors: const [Color(0xFFFF6D00), Color(0xFFE65100)],
      illustrationBuilder: (context) => const StudentsClassesIllustration(),
    ),
    AdminOnboardingSlideData(
      title: 'Menu de Ações Rápidas (+)',
      description: 'Utilize o botão flutuante laranja no rodapé para acessar atalhos como realizar chamada facial, matricular alunos, cadastrar planos e produtos com um toque.',
      icon: Icons.add_circle_rounded,
      gradientColors: const [Color(0xFFFFC107), Color(0xFFFF8F00)],
      illustrationBuilder: (context) => const PlusMenuIllustration(),
    ),
    AdminOnboardingSlideData(
      title: 'Financeiro Descomplicado',
      description: 'Acompanhe o faturamento mensal, histórico de cobranças, inadimplências, despesas e a saúde financeira geral do seu CT sem planilhas complexas.',
      icon: Icons.monetization_on_rounded,
      gradientColors: const [Color(0xFF26A69A), Color(0xFF00796B)],
      illustrationBuilder: (context) => const FinanceIllustration(),
    ),
    AdminOnboardingSlideData(
      title: 'Eventos e Graduações',
      description: 'Organize exames de faixa, seminários, workshops e competições internas. Controle inscrições e pagamentos de forma totalmente digital.',
      icon: Icons.emoji_events_rounded,
      gradientColors: const [Color(0xFFFFD54F), Color(0xFFFF6D00)],
      illustrationBuilder: (context) => const EventsIllustration(),
    ),
    AdminOnboardingSlideData(
      title: 'Marketing & Notificações',
      description: 'Engaje seus alunos enviando avisos ou notificações push personalizadas em massa para toda a academia, fortalecendo a comunidade.',
      icon: Icons.campaign_rounded,
      gradientColors: const [Color(0xFF7E57C2), Color(0xFFFF6D00)],
      illustrationBuilder: (context) => const MarketingIllustration(),
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();
    _checkMercadoPagoStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    _animationController.dispose();
    _classNameController.dispose();
    _classPriceController.dispose();
    _classStartTimeController.dispose();
    _classEndTimeController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _currentPage == _slides.length) {
      _checkMercadoPagoStatus();
    }
  }

  Future<void> _checkMercadoPagoStatus() async {
    if (!mounted) return;
    setState(() => _isLoadingMpStatus = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token != null) {
        final mpStatus = await client.query('cts:getMercadoPagoStatus', {
          'token': token,
        });
        if (mpStatus != null && mounted) {
          setState(() {
            _isMpConfigured = mpStatus['configured'] ?? false;
          });
        }
      }
    } catch (e) {
      debugPrint('Erro ao verificar status do Mercado Pago: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingMpStatus = false);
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
      final success = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!success) {
        throw Exception('O navegador retornou falha ao tentar abrir o link.');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao iniciar conexão: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isConnectingMpOAuth = false);
      }
    }
  }

  int get _pageCount => widget.isReplay ? _slides.length : _slides.length + 3;

  Future<void> _completeOnboarding() async {
    if (_isUploadingPhoto) return;

    if (!widget.isReplay) {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (_profilePhotoPath != null) {
        if (mounted) {
          setState(() {
            _isUploadingPhoto = true;
          });
        }
        try {
          if (token != null) {
            // 1. Generate upload URL
            final postUrl = await client.mutation('auth:generateUploadUrl', {
              'token': token,
            });

            // 2. Upload photo bytes
            final bytes = await _profilePhotoXFile!.readAsBytes();
            final uploadResponse = await http.post(
               Uri.parse(postUrl),
               headers: {'Content-Type': 'image/jpeg'},
               body: bytes,
             );

            if (uploadResponse.statusCode == 200) {
              final responseData = jsonDecode(uploadResponse.body);
              final storageId = responseData['storageId'];

              // 3. Update member profile with imageStorageId
              await client.mutation('members:updateMyProfile', {
                'token': token,
                'imageStorageId': storageId,
              });

              // 4. Sincronizar o estado local do usuário
              await authProvider.checkAuth();
            } else {
              debugPrint('Erro ao enviar imagem ao servidor: ${uploadResponse.statusCode}');
            }
          }
        } catch (e) {
          debugPrint('Erro ao salvar foto de perfil no onboarding: $e');
        } finally {
          if (mounted) {
            setState(() {
              _isUploadingPhoto = false;
            });
          }
        }
      }

      // Marcar onboarding como concluído no backend
      if (token != null) {
        try {
          await client.mutation('auth:completeAdminOnboarding', {
            'token': token,
          });
          // Recarregar os dados do usuário para atualizar o currentUser no authProvider
          await authProvider.checkAuth();
        } catch (e) {
          debugPrint('Erro ao salvar onboardingCompleted no backend: $e');
        }
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('fightflow_admin_onboarding_completed', true);
    }
    if (!mounted) return;
    if (widget.onCompleted != null) {
      widget.onCompleted!();
    } else if (context.canPop()) {
      context.pop();
    }
  }

  void _nextPage() {
    if (_currentPage < _pageCount - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOutCubic,
      );
    } else {
      _completeOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isLastPage = _currentPage == _pageCount - 1;
    final activeGradient = _currentPage < _slides.length
        ? _slides[_currentPage].gradientColors
        : (_currentPage == _slides.length
            ? const [Color(0xFF009EE3), Color(0xFF005A87)]
            : (_currentPage == _slides.length + 1
                ? const [Color(0xFF673AB7), Color(0xFF9C27B0)]
                : const [Color(0xFFFF6D00), Color(0xFFFFC107)]));

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: Stack(
        children: [
          // Background Glow Blobs for premium aesthetics
          Positioned(
            top: -size.height * 0.2,
            right: -size.width * 0.3,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 600),
              width: size.width * 1.0,
              height: size.width * 1.0,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    activeGradient[0].withValues(alpha: 0.15),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -size.height * 0.25,
            left: -size.width * 0.35,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 600),
              width: size.width * 1.1,
              height: size.width * 1.1,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    activeGradient[1].withValues(alpha: 0.1),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // Main Content
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top actions bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Logo or small app name
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.admin_panel_settings_outlined,
                              color: AppTheme.primaryColor,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'FightFlow CT Admin',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                      // Skip / Close button
                      if (widget.isReplay)
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white70),
                          onPressed: () => context.pop(),
                        )
                      else
                        TextButton(
                          onPressed: _completeOnboarding,
                          child: Text(
                            'Pular',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                // Sliding Pages
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    onPageChanged: (index) {
                      setState(() {
                        _currentPage = index;
                      });
                      _animationController.reset();
                      _animationController.forward();
                    },
                    itemCount: _pageCount,
                    itemBuilder: (context, index) {
                      if (index == _slides.length) {
                        return _buildMercadoPagoStep();
                      }
                      if (index == _slides.length + 1) {
                        return _buildCreateClassesStep();
                      }
                      if (index == _slides.length + 2) {
                        return _buildProfilePhotoStep();
                      }
                      final slide = _slides[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Graphic/illustration in center
                            Expanded(
                              flex: 5,
                              child: Center(
                                child: AnimatedBuilder(
                                  animation: _animationController,
                                  builder: (context, child) {
                                    return Opacity(
                                      opacity: _animationController.value,
                                      child: Transform.scale(
                                        scale: 0.8 + (_animationController.value * 0.2),
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: slide.illustrationBuilder(context),
                                ),
                              ),
                            ),
                            
                            // Text contents
                            Expanded(
                              flex: 4,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.start,
                                children: [
                                  AnimatedBuilder(
                                    animation: _animationController,
                                    builder: (context, child) {
                                      return Transform.translate(
                                        offset: Offset(0, 20 * (1 - _animationController.value)),
                                        child: child,
                                      );
                                    },
                                    child: Text(
                                      slide.title,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 24,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: -0.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  AnimatedBuilder(
                                    animation: _animationController,
                                    builder: (context, child) {
                                      return Opacity(
                                        opacity: _animationController.value,
                                        child: child,
                                      );
                                    },
                                    child: Text(
                                      slide.description,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white.withValues(alpha: 0.65),
                                        fontSize: 14,
                                        height: 1.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),

                // Bottom navigation controls
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Indicator Dots
                      Row(
                        children: List.generate(
                          _pageCount,
                          (index) => AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.only(right: 6),
                            height: 6,
                            width: _currentPage == index ? 20 : 6,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(3),
                              color: _currentPage == index
                                  ? AppTheme.primaryColor
                                  : Colors.white.withValues(alpha: 0.15),
                            ),
                          ),
                        ),
                      ),

                      // Action Button (Next / Finish)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: isLastPage ? 150 : 60,
                        height: 60,
                        child: ElevatedButton(
                          onPressed: _isUploadingPhoto ? null : _nextPage,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            elevation: 8,
                            shadowColor: AppTheme.primaryColor.withValues(alpha: 0.4),
                          ),
                          child: _isUploadingPhoto
                              ? const SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: Colors.white,
                                  ),
                                )
                              : (isLastPage
                                  ? const Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Entrar',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        SizedBox(width: 8),
                                        Icon(Icons.arrow_forward_rounded, size: 18),
                                      ],
                                    )
                                  : const Icon(Icons.arrow_forward_rounded, size: 24)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfilePhotoStep() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            flex: 5,
            child: Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 160,
                    height: 160,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _profilePhotoPath != null
                            ? AppTheme.primaryColor
                            : Colors.white24,
                        width: 3.0,
                      ),
                      boxShadow: _profilePhotoPath != null
                          ? [
                              BoxShadow(
                                color: AppTheme.primaryColor.withValues(alpha: 0.3),
                                blurRadius: 20,
                                spreadRadius: 2,
                              )
                            ]
                          : null,
                    ),
                    child: CircleAvatar(
                      radius: 76,
                      backgroundColor: const Color(0xFF161616),
                      backgroundImage: _profilePhotoXFile != null
                          ? (kIsWeb
                              ? NetworkImage(_profilePhotoXFile!.path)
                              : FileImage(File(_profilePhotoXFile!.path)) as ImageProvider)
                          : null,
                      child: _profilePhotoXFile == null
                          ? const Icon(
                              Icons.person_rounded,
                              size: 80,
                              color: Colors.white30,
                            )
                          : null,
                    ),
                  ),
                  if (_profilePhotoPath != null)
                    Positioned(
                      top: 0,
                      right: 0,
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _profilePhotoPath = null;
                            _profilePhotoXFile = null;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: Colors.redAccent,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                const Text(
                  'Sua foto de perfil 📸',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Adicione uma foto para seu perfil de administrador para que a equipe e alunos te identifiquem.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _pickProfilePhoto(ImageSource.camera),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF161616),
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white10),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.camera_alt_outlined, color: AppTheme.primaryColor),
                        label: const Text(
                          'Tirar Foto',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _pickProfilePhoto(ImageSource.gallery),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF161616),
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white10),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.photo_library_outlined, color: AppTheme.primaryColor),
                        label: const Text(
                          'Galeria',
                          style: TextStyle(fontWeight: FontWeight.bold),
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
  }

  Future<void> _pickProfilePhoto(ImageSource source) async {
    final ImagePicker picker = ImagePicker();
    try {
      final XFile? image = await picker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );
      if (image != null) {
        setState(() {
          _profilePhotoPath = image.path;
          _profilePhotoXFile = image;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao selecionar imagem: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  Widget _buildMercadoPagoStep() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            flex: 5,
            child: Center(
              child: AnimatedBuilder(
                animation: _animationController,
                builder: (context, child) {
                  return Opacity(
                    opacity: _animationController.value,
                    child: Transform.scale(
                      scale: 0.8 + (_animationController.value * 0.2),
                      child: child,
                    ),
                  );
                },
                child: const MercadoPagoIllustration(),
              ),
            ),
          ),
          Expanded(
            flex: 6,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  const Text(
                    'Receba por Pix Automático ⚡',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Conecte sua conta do Mercado Pago para gerar Pix dinâmico para os alunos. As faturas serão baixadas automaticamente após o pagamento.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.65),
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6D00).withValues(alpha: 0.1),
                      border: Border.all(
                        color: const Color(0xFFFF6D00).withValues(alpha: 0.3),
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          color: Color(0xFFFF6D00),
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Lembre-se: cada transação realizada pelo Mercado Pago debita 1% do valor total.',
                            style: TextStyle(
                              color: const Color(0xFFFF6D00).withValues(alpha: 0.95),
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _isLoadingMpStatus
                      ? const Center(
                          child: SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF009EE3),
                            ),
                          ),
                        )
                      : _isMpConfigured
                          ? Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              decoration: BoxDecoration(
                                color: Colors.greenAccent.withValues(alpha: 0.1),
                                border: Border.all(color: Colors.greenAccent.withValues(alpha: 0.3)),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.check_circle_rounded, color: Colors.greenAccent, size: 20),
                                  SizedBox(width: 8),
                                  Text(
                                    'Mercado Pago conectado!',
                                    style: TextStyle(
                                      color: Colors.greenAccent,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                gradient: const LinearGradient(
                                  colors: [Color(0xFF009EE3), Color(0xFF007EB5)],
                                ),
                              ),
                              child: ElevatedButton.icon(
                                onPressed: _isConnectingMpOAuth ? null : _startOAuthFlow,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: _isConnectingMpOAuth
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          valueColor: AlwaysStoppedAnimation(Colors.white),
                                        ),
                                      )
                                    : const Icon(Icons.link_rounded, color: Colors.white),
                                label: const Text(
                                  'Conectar com Mercado Pago',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ),
                  const SizedBox(height: 12),
                  if (!_isMpConfigured)
                    TextButton(
                      onPressed: _nextPage,
                      child: const Text(
                        'Configurar manualmente mais tarde',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 13,
                          decoration: TextDecoration.underline,
                        ),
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

  Future<void> _createClass() async {
    final name = _classNameController.text.trim();
    if (name.isEmpty) {
      setState(() {
        _classCreationError = 'Por favor, digite o nome da turma.';
      });
      return;
    }

    setState(() {
      _isCreatingClass = true;
      _classCreationError = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final amount = double.tryParse(_classPriceController.text.trim()) ?? 0.0;

      final Map<String, dynamic> args = {
        'token': token,
        'name': name,
        'monthlyAmount': amount,
        'days': _selectedClassDays,
        'modalities': _selectedClassModalities,
        'startTime': _classStartTimeController.text.trim().isEmpty ? null : _classStartTimeController.text.trim(),
        'endTime': _classEndTimeController.text.trim().isEmpty ? null : _classEndTimeController.text.trim(),
        'time': _classStartTimeController.text.trim().isEmpty ? null : _classStartTimeController.text.trim(),
      };

      await client.mutation('categories:createCategory', args);

      // Adiciona na lista local para exibição
      setState(() {
        _createdClasses.add({
          'name': name,
          'monthlyAmount': amount,
          'days': List<int>.from(_selectedClassDays),
          'modalities': List<String>.from(_selectedClassModalities),
          'startTime': _classStartTimeController.text.trim(),
          'endTime': _classEndTimeController.text.trim(),
        });

        // Limpa campos
        _classNameController.clear();
        _classPriceController.text = '100';
        _classStartTimeController.text = '19:00';
        _classEndTimeController.text = '20:00';
        _selectedClassDays.clear();
        _selectedClassModalities.clear();

        _showClassForm = false; // Mostra a lista de turmas após criar a primeira
      });
    } catch (e) {
      setState(() {
        _classCreationError = 'Erro ao criar turma: $e';
      });
    } finally {
      setState(() {
        _isCreatingClass = false;
      });
    }
  }

  Widget _buildCreateClassesStep() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          const Text(
            'Criação de Turmas 🥋',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _showClassForm 
                ? 'Configure a primeira turma do seu CT. Os horários e mensalidade podem ser alterados depois.'
                : 'Suas turmas foram configuradas com sucesso! Você pode adicionar mais ou avançar.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.65),
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: _showClassForm ? _buildClassForm() : _buildClassList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClassForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Nome da Turma
        const Text(
          'Nome da Turma',
          style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _classNameController,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Ex: Jiu-Jitsu Adulto, Muay Thai Feminino',
            hintStyle: const TextStyle(color: Colors.white30),
            filled: true,
            fillColor: const Color(0xFF161616),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.white10),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.white10),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppTheme.primaryColor),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Valor Mensalidade e Horários Lado a Lado
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Mensalidade (R\$)',
                    style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _classPriceController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: '100',
                      hintStyle: const TextStyle(color: Colors.white30),
                      filled: true,
                      fillColor: const Color(0xFF161616),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.white10),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.white10),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppTheme.primaryColor),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Horário (Início - Fim)',
                    style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _classStartTimeController,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: '19:00',
                            hintStyle: const TextStyle(color: Colors.white30),
                            filled: true,
                            fillColor: const Color(0xFF161616),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.white10),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.white10),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: AppTheme.primaryColor),
                            ),
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4.0),
                        child: Text('-', style: TextStyle(color: Colors.white30)),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _classEndTimeController,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: '20:00',
                            hintStyle: const TextStyle(color: Colors.white30),
                            filled: true,
                            fillColor: const Color(0xFF161616),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.white10),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Colors.white10),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: AppTheme.primaryColor),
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
        const SizedBox(height: 16),

        // Dias da Semana
        const Text(
          'Dias da Semana',
          style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: _weekDays.map((day) {
            final int value = day['value'];
            final String label = day['label'];
            final isSelected = _selectedClassDays.contains(value);
            return GestureDetector(
              onTap: () {
                setState(() {
                  if (isSelected) {
                    _selectedClassDays.remove(value);
                  } else {
                    _selectedClassDays.add(value);
                  }
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected 
                      ? const Color(0xFF673AB7) 
                      : const Color(0xFF161616),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected 
                        ? const Color(0xFF9C27B0).withValues(alpha: 0.5) 
                        : Colors.white10,
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.white60,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    fontSize: 12,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        // Modalidades Sugeridas
        const Text(
          'Modalidades da Turma',
          style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: _suggestedModalities.map((modality) {
            final isSelected = _selectedClassModalities.contains(modality);
            return GestureDetector(
              onTap: () {
                setState(() {
                  if (isSelected) {
                    _selectedClassModalities.remove(modality);
                  } else {
                    _selectedClassModalities.add(modality);
                  }
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected 
                      ? const Color(0xFF9C27B0) 
                      : const Color(0xFF161616),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected 
                        ? const Color(0xFF673AB7).withValues(alpha: 0.5) 
                        : Colors.white10,
                  ),
                ),
                child: Text(
                  modality,
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.white60,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    fontSize: 12,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        
        if (_classCreationError != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.redAccent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
            ),
            child: Text(
              _classCreationError!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 13),
            ),
          ),
        ],

        const SizedBox(height: 24),

        // Botão Salvar
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              colors: [Color(0xFF673AB7), Color(0xFF9C27B0)],
            ),
          ),
          child: ElevatedButton(
            onPressed: _isCreatingClass ? null : _createClass,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: _isCreatingClass
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(Colors.white),
                    ),
                  )
                : const Text(
                    'Salvar Turma',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontSize: 15,
                    ),
                  ),
          ),
        ),
        
        if (_createdClasses.isNotEmpty) ...[
          const SizedBox(height: 12),
          TextButton(
            onPressed: () {
              setState(() {
                _showClassForm = false;
              });
            },
            child: const Text(
              'Ver turmas já criadas',
              style: TextStyle(
                color: Colors.white54,
                fontSize: 14,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildClassList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Turmas Cadastradas',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _createdClasses.length,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final item = _createdClasses[index];
            final List<int> days = item['days'] ?? [];
            final String daysLabel = days.map((d) {
              final dayObj = _weekDays.firstWhere((w) => w['value'] == d, orElse: () => {'label': ''});
              return dayObj['label'];
            }).join(', ');

            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white10),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF673AB7).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.sports_kabaddi_rounded,
                      color: Color(0xFF9C27B0),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['name'] ?? '',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${item['startTime'] ?? 'Sem Horário'} - ${item['endTime'] ?? ''} • R\$ ${item['monthlyAmount'] ?? '0'}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.6),
                            fontSize: 13,
                          ),
                        ),
                        if (daysLabel.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            daysLabel,
                            style: const TextStyle(
                              color: Color(0xFF9C27B0),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: () {
            setState(() {
              _showClassForm = true;
            });
          },
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: const BorderSide(color: Colors.white24),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.add_rounded, size: 20),
          label: const Text(
            'Adicionar Outra Turma',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class MercadoPagoIllustration extends ConsumerWidget {
  const MercadoPagoIllustration({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: 200,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF009EE3).withValues(alpha: 0.1),
              border: Border.all(
                color: const Color(0xFF009EE3).withValues(alpha: 0.2),
                width: 1.5,
              ),
            ),
          ),
          Container(
            width: 170,
            height: 170,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFF009EE3).withValues(alpha: 0.05),
                width: 1.0,
              ),
            ),
          ),
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF009EE3), Color(0xFF007EB5)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF009EE3).withValues(alpha: 0.4),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(
              Icons.qr_code_2_rounded,
              color: Colors.white,
              size: 50,
            ),
          ),
        ],
      ),
    );
  }
}

class AdminOnboardingSlideData {
  final String title;
  final String description;
  final IconData icon;
  final List<Color> gradientColors;
  final WidgetBuilder illustrationBuilder;

  AdminOnboardingSlideData({
    required this.title,
    required this.description,
    required this.icon,
    required this.gradientColors,
    required this.illustrationBuilder,
  });
}

// ----------------------------------------------------
// Vector Illustrations for Admin Onboarding
// ----------------------------------------------------

class WelcomeIllustration extends ConsumerWidget {
  const WelcomeIllustration({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: 200,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.primaryColor.withValues(alpha: 0.1),
              border: Border.all(
                color: AppTheme.primaryColor.withValues(alpha: 0.2),
                width: 1.5,
              ),
            ),
          ),
          Container(
            width: 170,
            height: 170,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppTheme.primaryColor.withValues(alpha: 0.05),
                width: 1.0,
              ),
            ),
          ),
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFFFF6D00), Color(0xFFFFC107)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryColor.withValues(alpha: 0.4),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(
              Icons.admin_panel_settings_rounded,
              color: Colors.black,
              size: 50,
            ),
          ),
        ],
      ),
    );
  }
}

class StudentsClassesIllustration extends ConsumerWidget {
  const StudentsClassesIllustration({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: 220,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background class block mock
          Positioned(
            bottom: 20,
            child: Container(
              width: 170,
              height: 90,
              decoration: BoxDecoration(
                color: const Color(0xFF161616),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
              ),
            ),
          ),
          // Roster card representation
          Positioned(
            top: 30,
            child: Container(
              width: 195,
              height: 115,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF222222),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Turma: Jiu-Jitsu No-Gi',
                        style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.greenAccent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('18:00', style: TextStyle(color: Colors.greenAccent, fontSize: 8, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const Divider(color: Colors.white10, height: 16),
                  Row(
                    children: [
                      _buildMiniAvatar(Colors.orange),
                      const SizedBox(width: 4),
                      _buildMiniAvatar(Colors.blue),
                      const SizedBox(width: 4),
                      _buildMiniAvatar(Colors.green),
                      const SizedBox(width: 6),
                      const Text(
                        '+18 alunos presentes',
                        style: TextStyle(color: Colors.white60, fontSize: 9),
                      ),
                    ],
                  ),
                  const Spacer(),
                  // Custom progress bar simulating target occupancy
                  Row(
                    children: [
                      const Icon(Icons.people_outline, color: Color(0xFFFF6D00), size: 12),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Stack(
                          children: [
                            Container(
                              height: 4,
                              decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(2)),
                            ),
                            Container(
                              height: 4,
                              width: 90,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(colors: [Color(0xFFFF6D00), Color(0xFFFFB300)]),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMiniAvatar(Color color) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 1.0),
      ),
      child: Icon(Icons.person, color: color, size: 10),
    );
  }
}

class PlusMenuIllustration extends ConsumerWidget {
  const PlusMenuIllustration({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: 220,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Orbital Ring path
          Container(
            width: 130,
            height: 130,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white12, width: 1, style: BorderStyle.solid),
            ),
          ),
          // Orbital Option 1
          Positioned(
            top: 20,
            left: 30,
            child: _buildSmallOrbital(Icons.face_retouching_natural, Colors.pinkAccent),
          ),
          // Orbital Option 2
          Positioned(
            top: 20,
            right: 30,
            child: _buildSmallOrbital(Icons.person_add_alt_1, const Color(0xFFFF6D00)),
          ),
          // Orbital Option 3
          Positioned(
            bottom: 25,
            left: 25,
            child: _buildSmallOrbital(Icons.card_membership, Colors.blueAccent),
          ),
          // Orbital Option 4
          Positioned(
            bottom: 25,
            right: 25,
            child: _buildSmallOrbital(Icons.shopping_bag_outlined, Colors.tealAccent),
          ),
          // Central Glowing Plus Button
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: const Color(0xFFFF6D00),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF6D00).withValues(alpha: 0.4),
                  blurRadius: 20,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: const Icon(Icons.add, color: Colors.white, size: 36),
          ),
        ],
      ),
    );
  }

  Widget _buildSmallOrbital(IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        shape: BoxShape.circle,
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.1),
            blurRadius: 10,
          ),
        ],
      ),
      child: Icon(icon, color: color, size: 18),
    );
  }
}

class FinanceIllustration extends ConsumerWidget {
  const FinanceIllustration({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: 220,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background gradient mesh or grid lines
          Positioned(
            bottom: 30,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _buildBar(30, Colors.white10),
                const SizedBox(width: 12),
                _buildBar(50, Colors.white10),
                const SizedBox(width: 12),
                _buildBar(70, const Color(0xFF26A69A).withValues(alpha: 0.25)),
                const SizedBox(width: 12),
                _buildBar(100, const Color(0xFF26A69A)),
              ],
            ),
          ),
          // Finance Summary Box
          Positioned(
            top: 25,
            child: Container(
              width: 160,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF26A69A).withValues(alpha: 0.2), width: 1.5),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black54,
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: const Column(
                children: [
                  Text('Faturamento Mensal', style: TextStyle(color: Colors.white54, fontSize: 10)),
                  SizedBox(height: 4),
                  Text(
                    'R\$ 15.420,00',
                    style: TextStyle(color: Color(0xFF26A69A), fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBar(double height, Color color) {
    return Container(
      width: 18,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
      ),
    );
  }
}

class EventsIllustration extends ConsumerWidget {
  const EventsIllustration({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: 220,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background Card - Calendar
          Positioned(
            left: 20,
            bottom: 30,
            child: Container(
              width: 110,
              height: 100,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF161616),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('DEZEMBRO', style: TextStyle(color: Colors.redAccent, fontSize: 9, fontWeight: FontWeight.bold)),
                  Divider(color: Colors.white10, height: 10),
                  Text('15 - Exame Faixa', style: TextStyle(color: Colors.white70, fontSize: 10)),
                  SizedBox(height: 4),
                  Text('20 - Seminário', style: TextStyle(color: Colors.white70, fontSize: 10)),
                ],
              ),
            ),
          ),
          // Foreground Emblem - Trophy
          Positioned(
            right: 25,
            top: 25,
            child: Container(
              width: 90,
              height: 120,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFD54F), Color(0xFFFF6D00)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF6D00).withValues(alpha: 0.3),
                    blurRadius: 16,
                  ),
                ],
              ),
              child: const Icon(Icons.emoji_events, color: Colors.black, size: 48),
            ),
          ),
        ],
      ),
    );
  }
}

class MarketingIllustration extends ConsumerWidget {
  const MarketingIllustration({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: 220,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Megaphone emitting sound waves
          Positioned(
            left: 25,
            child: Transform.rotate(
              angle: -0.2,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF7E57C2).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFF7E57C2).withValues(alpha: 0.3), width: 1.5),
                ),
                child: const Icon(Icons.campaign, color: Color(0xFF7E57C2), size: 44),
              ),
            ),
          ),
          // Soundwaves or notifications mockups on the right
          Positioned(
            right: 20,
            top: 40,
            child: _buildPushBanner('CT: Treino especial amanhã! 🥋'),
          ),
          Positioned(
            right: 10,
            top: 90,
            child: _buildPushBanner('Graduação: Inscrições abertas ⚡'),
          ),
        ],
      ),
    );
  }

  Widget _buildPushBanner(String text) {
    return Container(
      width: 140,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.notifications_active, color: Color(0xFFFF6D00), size: 12),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
