import 'dart:convert';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../core/config/client_config.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/services/face_recognition_service.dart';
import 'package:go_router/go_router.dart';


class StudentOnboardingPage extends ConsumerStatefulWidget {
  final bool isReplay;
  final VoidCallback? onCompleted;

  const StudentOnboardingPage({
    super.key,
    this.isReplay = false,
    this.onCompleted,
  });

  @override
  ConsumerState<StudentOnboardingPage> createState() => _StudentOnboardingPageState();
}

class _StudentOnboardingPageState extends ConsumerState<StudentOnboardingPage> with SingleTickerProviderStateMixin {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  List<int> _visiblePages = [0, 1, 2, 3, 4, 5, 6, 7];
  late AnimationController _animationController;

  // Form & Wizard state
  bool _isLoadingData = false;
  bool _isSubmitting = false;
  String? _dataErrorMessage;
  String? _submitErrorMessage;

  List<Map<String, dynamic>> _plans = [];
  List<Map<String, dynamic>> _categories = [];

  String _birthDate = '';
  String _email = '';
  final TextEditingController _emailController = TextEditingController();
  Map<String, dynamic>? _selectedPlan;
  final List<Map<String, dynamic>> _selectedCategories = [];
  /// Modalities explicitly chosen by the student in the modality step.
  final Set<String> _chosenModalities = {};
  String? _profilePhotoPath;
  XFile? _profilePhotoXFile;


  // Face Registration State (mobile only — WebView is unsupported on Flutter Web/PWA)
  FaceRecognitionEngine? _faceEngine;
  CameraController? _faceCameraController;
  bool _isFaceCameraInitialized = false;
  int _currentFaceStep = 0; // 0: Consent, 1..5: Face Angles, 6: Review/Done
  bool _isFaceProcessing = false;
  bool _faceSkipped = false;
  String _faceStatusMessage = 'Inicializando câmera e modelos...';
  final List<String> _faceCapturedPaths = [];
  final List<List<double>> _faceCapturedDescriptors = [];

  final List<Map<String, String>> _faceStepsInfo = [
    {
      'title': 'Olhe para FRENTE',
      'desc': 'Posicione seu rosto no centro oval e olhe diretamente para a câmera.',
    },
    {
      'title': 'Vire para a ESQUERDA',
      'desc': 'Vire a cabeça levemente para a esquerda, mantendo o olhar na câmera.',
    },
    {
      'title': 'Vire para a DIREITA',
      'desc': 'Vire a cabeça levemente para a direita, mantendo o olhar na câmera.',
    },
    {
      'title': 'Olhe para CIMA',
      'desc': 'Incline a cabeça levemente para cima.',
    },
    {
      'title': 'Olhe para BAIXO',
      'desc': 'Incline a cabeça levemente para baixo.',
    },
  ];

  /// All unique modality names available across the CT's categories.
  Set<String> get _availableModalities {
    final set = <String>{};
    for (final cat in _categories) {
      final mods = cat['modalities'];
      if (mods is List) {
        for (final m in mods) {
          if (m is String && m.trim().isNotEmpty) set.add(m.trim());
        }
      }
    }
    return set;
  }

  // ---------------------------------------------------------------------------
  // Plan limit helpers
  // ---------------------------------------------------------------------------

  /// Collects the distinct modality names from the selected categories.
  Set<String> get _selectedModalities {
    final set = <String>{};
    for (final cat in _selectedCategories) {
      final mods = cat['modalities'];
      if (mods is List) {
        for (final m in mods) {
          if (m is String && m.trim().isNotEmpty) set.add(m.trim());
        }
      }
    }
    return set;
  }

  int get _maxCategories {
    if (_selectedPlan == null) return 0;
    final val = _selectedPlan!['maxCategories'];
    if (val is int) return val;
    if (val is double) return val.toInt();
    if (val is num) return val.toInt();
    return 0;
  }

  int get _maxModalities {
    if (_selectedPlan == null) return 0;
    final val = _selectedPlan!['maxModalities'];
    if (val is int) return val;
    if (val is double) return val.toInt();
    if (val is num) return val.toInt();
    return 0;
  }

  /// Returns a user-facing error message if current selection violates plan
  /// limits, or null if everything is OK.
  String? _getCategoryLimitError() {
    final maxCat = _maxCategories;
    if (maxCat > 0 && _selectedCategories.length > maxCat) {
      return 'Você selecionou ${_selectedCategories.length} turma${_selectedCategories.length != 1 ? "s" : ""}, mas seu plano permite apenas $maxCat.';
    }
    final maxMod = _maxModalities;
    if (maxMod > 0 && _selectedModalities.length > maxMod) {
      return 'Você selecionou turmas de ${_selectedModalities.length} modalidade${_selectedModalities.length != 1 ? "s" : ""}, mas seu plano permite apenas $maxMod.';
    }
    return null;
  }

  /// Whether adding [cat] to the selection would violate plan limits.
  bool _wouldViolateLimits(Map<String, dynamic> cat) {
    final maxCat = _maxCategories;
    if (maxCat > 0 && _selectedCategories.length >= maxCat) {
      return true;
    }
    final maxMod = _maxModalities;
    if (maxMod > 0) {
      final mods = cat['modalities'] as List?;
      if (mods != null && mods.isNotEmpty) {
        final currentMods = _selectedModalities;
        final newMods = <String>{...currentMods};
        for (final m in mods) {
          if (m is String && m.trim().isNotEmpty) {
            newMods.add(m.trim());
          }
        }
        if (newMods.length > maxMod) {
          return true;
        }
      }
    }
    return false;
  }

  final List<OnboardingSlideData> _slides = [
    OnboardingSlideData(
      title: 'Bem-vindo ao FightFlow! 👊',
      description: 'Seu CT conectado na palma da sua mão. Preparamos este guia rápido para te apresentar às principais ferramentas do aplicativo!',
      icon: Icons.sports_mma,
      gradientColors: const [Color(0xFFFF6D00), Color(0xFFFFC107)],
      illustrationBuilder: (context) => const WelcomeIllustration(),
    ),
    OnboardingSlideData(
      title: 'Painel do Aluno',
      description: 'Acompanhe seu progresso de graduação, aulas assistidas, situação de suas faturas e os dados da sua modalidade atual de forma simplificada.',
      icon: Icons.dashboard_rounded,
      gradientColors: const [Color(0xFFFF6D00), Color(0xFFE65100)],
      illustrationBuilder: (context) => const DashboardIllustration(),
    ),
    OnboardingSlideData(
      title: 'Treinar e Presença',
      description: 'Registre sua presença nas aulas escaneando o QR Code do seu centro de treinamento ou usando o reconhecimento facial no balcão.',
      icon: Icons.qr_code_scanner_rounded,
      gradientColors: const [Color(0xFFFFC107), Color(0xFFFF8F00)],
      illustrationBuilder: (context) => const AttendanceIllustration(),
    ),
    OnboardingSlideData(
      title: 'Eventos e Seminários',
      description: 'Fique por dentro de todos os eventos, competições, seminários e das datas importantes organizados pelo seu CT.',
      icon: Icons.emoji_events_rounded,
      gradientColors: const [Color(0xFFFFD54F), Color(0xFFFF6D00)],
      illustrationBuilder: (context) => const EventsIllustration(),
    ),
    OnboardingSlideData(
      title: 'Lojinha do CT',
      description: 'Navegue pelos produtos oficiais do seu CT. Garanta kimonos, faixas, suplementos e equipamentos diretamente no app.',
      icon: Icons.shopping_bag_rounded,
      gradientColors: const [Color(0xFFFF6D00), Color(0xFFFFAB40)],
      illustrationBuilder: (context) => const StoreIllustration(),
    ),
    OnboardingSlideData(
      title: 'Perfil e Biometria',
      description: 'Atualize seus dados cadastrais, altere sua senha, visualize suas faturas detalhadas e configure seu Face ID para acesso rápido.',
      icon: Icons.person_rounded,
      gradientColors: const [Color(0xFF26A69A), Color(0xFFFF6D00)],
      illustrationBuilder: (context) => const ProfileIllustration(),
    ),
  ];

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _faceEngine = FaceRecognitionEngine();
    } else {
      _faceSkipped = true;
    }
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..forward();

    if (!widget.isReplay) {
      _loadCtDetails();
    }
  }

  @override
  void dispose() {
    _faceCameraController?.dispose();
    _faceEngine?.dispose();
    _pageController.dispose();
    _animationController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  int get _pageCount => widget.isReplay ? _slides.length : _visiblePages.length;

  Future<void> _loadCtDetails() async {
    if (!mounted) return;
    setState(() {
      _isLoadingData = true;
      _dataErrorMessage = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final ctId = authProvider.currentUser?['ctId'] as String?;
      if (ctId == null) {
        throw Exception('Centro de Treinamento não vinculado a este usuário.');
      }

      final plansFuture = authProvider.authService.lookupPlansByCtId(ctId);
      final categoriesFuture = authProvider.authService.lookupCategoriesByCtId(ctId);

      final results = await Future.wait([plansFuture, categoriesFuture]);

      final memberBirthDate = authProvider.currentUser?['memberBirthDate'] as String? ?? authProvider.currentUser?['birthDate'] as String?;
      final memberPlanId = authProvider.currentUser?['memberPlanId'] as String?;
      final memberCategoryId = authProvider.currentUser?['memberCategoryId'] as String?;
      final memberAvatarUrl = authProvider.currentUser?['avatarUrl'] as String?;

      final pages = [0]; // Intro is always first

      final memberEmail = (authProvider.currentUser?['email'] as String?) ?? '';
      final needsEmail = authProvider.currentUser?['needsEmail'] == true ||
          memberEmail.toLowerCase().endsWith('@phone.fitflow.local');
      if (needsEmail) {
        pages.add(8); // E-mail (após cadastro só com telefone)
      } else if (memberEmail.isNotEmpty) {
        _email = memberEmail;
        _emailController.text = memberEmail;
      }

      if (memberBirthDate == null || memberBirthDate.isEmpty) {
        pages.add(1);
      } else {
        _birthDate = memberBirthDate;
      }

      if (memberPlanId == null || memberPlanId.isEmpty) {
        pages.add(2);
      } else {
        final plan = _plans.firstWhere((p) => p['_id'] == memberPlanId, orElse: () => {});
        if (plan.isNotEmpty) {
          _selectedPlan = plan;
        }
      }

      if (memberCategoryId == null || memberCategoryId.isEmpty) {
        pages.add(3);
        pages.add(4);
      } else {
        final category = _categories.firstWhere((c) => c['_id'] == memberCategoryId, orElse: () => {});
        if (category.isNotEmpty) {
          _selectedCategories.clear();
          _selectedCategories.add(category);
          
          final mods = category['modalities'];
          if (mods is List) {
            for (final m in mods) {
              if (m is String && m.trim().isNotEmpty) {
                _chosenModalities.add(m.trim());
              }
            }
          }
        }
      }

      if (memberAvatarUrl == null || memberAvatarUrl.isEmpty) {
        pages.add(5);
      }

      // Facial oculta por enquanto — reativar: pages.add(6) no mobile e _faceSkipped = false
      _faceSkipped = true;
      pages.add(7); // Confirmation

      setState(() {
        _plans = results[0];
        _categories = results[1];
        _visiblePages = pages;
        _isLoadingData = false;
      });
    } catch (e) {
      setState(() {
        _dataErrorMessage = e.toString().replaceAll('Exception: ', '');
        _isLoadingData = false;
      });
    }
  }

  Future<void> _completeOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('fightflow_onboarding_completed', true);
    if (!mounted) return;
    if (widget.onCompleted != null) {
      widget.onCompleted!();
    } else if (Navigator.canPop(context)) {
      context.pop();
    }
  }

  Future<void> _submitSetup() async {
    if (_selectedPlan == null) return;
    setState(() {
      _isSubmitting = true;
      _submitErrorMessage = null;
    });

    final authProvider = ref.read(authNotifierProvider.notifier);
    final success = await authProvider.completeStudentOnboarding(
      birthDate: _birthDate,
      planId: _selectedPlan!['_id'],
      categoryIds: _selectedCategories.map((c) => c['_id'] as String).toList(),
    );

    if (mounted) {
      if (success) {
        if (_profilePhotoPath != null) {
          try {
            final token = await authProvider.authService.getToken();
            final client = authProvider.authService.client;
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
          }
        }

        if (_faceCapturedDescriptors.isNotEmpty) {
          try {
            final token = await authProvider.authService.getToken();
            final client = authProvider.authService.client;
            if (token != null) {
              await client.mutation('students:updateMyFaceID', {
                'token': token,
                'faceDescriptors': _faceCapturedDescriptors,
              });
            }
          } catch (e) {
            debugPrint('Erro ao salvar Face ID no onboarding: $e');
          }
        }
        await _completeOnboarding();
      } else {
        setState(() {
          _submitErrorMessage = authProvider.errorMessage ?? 'Ocorreu um erro ao salvar.';
          _isSubmitting = false;
        });
      }
    }
  }

  void _nextPage() {
    if (widget.isReplay) {
      if (_currentPage < _slides.length - 1) {
        _pageController.nextPage(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOutCubic,
        );
      } else {
        _completeOnboarding();
      }
    } else {
      // Setup Wizard Validation & Transitions
      final realStep = _visiblePages[_currentPage];
      if (realStep == 8) {
        final email = _emailController.text.trim();
        final emailOk = RegExp(r'^[\w\-\.]+@([\w\-]+\.)+[\w\-]{2,}$').hasMatch(email);
        if (!emailOk) {
          _showSnackBar('Por favor, informe um e-mail válido.');
          return;
        }
        _saveEmailAndContinue(email);
        return;
      } else if (realStep == 1) {
        if (_birthDate.isEmpty) {
          _showSnackBar('Por favor, informe sua data de nascimento.');
          return;
        }
      } else if (realStep == 2) {
        if (_selectedPlan == null) {
          _showSnackBar('Por favor, selecione um plano para continuar.');
          return;
        }
      } else if (realStep == 3) {
        // Modality step validation
        if (_chosenModalities.isEmpty) {
          _showSnackBar('Por favor, selecione pelo menos uma modalidade.');
          return;
        }
      } else if (realStep == 4) {
        if (_selectedCategories.isEmpty) {
          _showSnackBar('Por favor, selecione pelo menos uma turma.');
          return;
        }
        final limitError = _getCategoryLimitError();
        if (limitError != null) {
          _showSnackBar(limitError);
          return;
        }
      } else if (realStep == 6) {
        if (!_faceSkipped && _faceCapturedDescriptors.length < 5) {
          _showSnackBar('Por favor, realize o cadastro facial antes de continuar.');
          return;
        }
      }

      if (_currentPage < _visiblePages.length - 1) {
        _pageController.nextPage(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOutCubic,
        );
      } else {
        _submitSetup();
      }
    }
  }

  void _previousPage() {
    if (_currentPage > 0) {
      final realStep = _visiblePages[_currentPage];
      if (realStep == 6) {
        // Clean up camera and face registration state
        _faceCameraController?.dispose();
        _faceCameraController = null;
        setState(() {
          _isFaceCameraInitialized = false;
          _currentFaceStep = 0;
          _faceCapturedPaths.clear();
          _faceCapturedDescriptors.clear();
        });
      }
      _pageController.previousPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _saveEmailAndContinue(String email) async {
    setState(() => _isSubmitting = true);
    final authProvider = ref.read(authNotifierProvider.notifier);
    final ok = await authProvider.updateMyEmail(email);
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (!ok) {
      _showSnackBar(authProvider.errorMessage ?? 'Não foi possível salvar o e-mail.');
      return;
    }
    _email = email;
    if (_currentPage < _visiblePages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isLastPage = _currentPage == _pageCount - 1;
    final isFaceRegistrationPage = !widget.isReplay &&
        _currentPage < _visiblePages.length &&
        _visiblePages[_currentPage] == 6;
    final activeGradient = widget.isReplay
        ? _slides[_currentPage].gradientColors
        : const [Color(0xFFFF6D00), Color(0xFFFFAB40)];

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: Stack(
        children: [
          if (_faceEngine != null)
            SizedBox(
              width: 1,
              height: 1,
              child: WebViewWidget(controller: _faceEngine!.controller),
            ),
          // Background Glow Blobs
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

          // Main Layout
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: ClientConfig.primaryColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: ClientConfig.logoUrl.isNotEmpty
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Image.network(
                                      ClientConfig.logoUrl,
                                      width: 18,
                                      height: 18,
                                      fit: BoxFit.contain,
                                      errorBuilder: (context, error, stackTrace) => Icon(
                                        Icons.bolt,
                                        color: ClientConfig.primaryColor,
                                        size: 18,
                                      ),
                                    ),
                                  )
                                : Icon(
                                    Icons.bolt,
                                    color: ClientConfig.primaryColor,
                                    size: 18,
                                  ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            ClientConfig.appName,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                      if (widget.isReplay)
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white70),
                          onPressed: () => context.pop(),
                        )
                      else if (_currentPage > 0 && !_isSubmitting)
                        TextButton.icon(
                          onPressed: _previousPage,
                          icon: const Icon(Icons.arrow_back_rounded, size: 16, color: Colors.white60),
                          label: const Text(
                            'Voltar',
                            style: TextStyle(color: Colors.white60, fontSize: 13),
                          ),
                        ),
                    ],
                  ),
                ),

                // Content View
                Expanded(
                  child: widget.isReplay
                      ? PageView.builder(
                          controller: _pageController,
                          onPageChanged: (index) {
                            setState(() => _currentPage = index);
                            _animationController.reset();
                            _animationController.forward();
                          },
                          itemCount: _slides.length,
                          itemBuilder: (context, index) => _buildReplaySlide(index),
                        )
                      : PageView.builder(
                          controller: _pageController,
                          physics: const NeverScrollableScrollPhysics(), // Force wizard flow
                          onPageChanged: (index) {
                            setState(() {
                              _currentPage = index;
                              final realStep = _visiblePages[index];
                              if (realStep == 6) {
                                _faceSkipped = false;
                                if (_faceCapturedDescriptors.length == 5) {
                                  _currentFaceStep = 6;
                                }
                              }
                            });
                            _animationController.reset();
                            _animationController.forward();
                          },
                          itemCount: _pageCount,
                          itemBuilder: (context, index) => _buildSetupWizardSlide(index),
                        ),
                ),

                // Bottom Actions Bar
                if (!_isSubmitting)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Page indicators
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
                                    ? ClientConfig.primaryColor
                                    : Colors.white.withValues(alpha: 0.15),
                              ),
                            ),
                          ),
                        ),

                        // Face step has its own capture UI; hide the wizard nav button only there.
                        if (!isFaceRegistrationPage)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            width: isLastPage ? 180 : 60,
                            height: 60,
                            child: ElevatedButton(
                              onPressed: _nextPage,
                              style: ElevatedButton.styleFrom(
                              backgroundColor: ClientConfig.primaryColor,
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                              ),
                              elevation: 8,
                              shadowColor: ClientConfig.primaryColor.withValues(alpha: 0.4),
                            ),
                            child: isLastPage
                                ? Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        widget.isReplay ? 'Entrar' : 'Finalizar',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Icon(Icons.check_rounded, size: 18),
                                    ],
                                  )
                                : const Icon(Icons.arrow_forward_rounded, size: 24),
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

  // ---------------------------------------------------------------------------
  // Slides Builders
  // ---------------------------------------------------------------------------

  Widget _buildReplaySlide(int index) {
    final slide = _slides[index];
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
                child: slide.illustrationBuilder(context),
              ),
            ),
          ),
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
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 26,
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
                      fontSize: 15,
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
  }

  Widget _buildSetupWizardSlide(int index) {
    final realStep = _visiblePages[index];
    switch (realStep) {
      case 0:
        return _buildIntroStep();
      case 8:
        return _buildEmailStep();
      case 1:
        return _buildBirthDateStep();
      case 2:
        return _buildPlanStep();
      case 3:
        return _buildModalityStep();
      case 4:
        return _buildCategoryStep();
      case 5:
        return _buildProfilePhotoStep();
      case 6:
        return _buildFaceRegistrationStep();
      case 7:
        return _buildConfirmationStep();
      default:
        return const SizedBox();
    }
  }

  // ---------------------------------------------------------------------------
  // Individual Steps for Setup Wizard
  // ---------------------------------------------------------------------------

  Widget _buildIntroStep() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Expanded(
            flex: 5,
            child: Center(
              child: WelcomeIllustration(),
            ),
          ),
          Expanded(
            flex: 4,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                const Text(
                  'Falta bem pouco!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Para liberar o seu acesso completo, precisamos configurar alguns dados rápidos da sua matrícula.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontSize: 15,
                    height: 1.5,
                  ),
                ),
                if ((ref.watch(authNotifierProvider).currentUser?['username'] as String?)
                        ?.trim()
                        .isNotEmpty ==
                    true) ...[
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'Seu usuário de login',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.5),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          (ref.watch(authNotifierProvider).currentUser?['username'] as String?)
                                  ?.trim() ??
                              '',
                          style: TextStyle(
                            color: ClientConfig.primaryColor,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmailStep() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.email_outlined, size: 80, color: ClientConfig.primaryColor),
          const SizedBox(height: 24),
          const Text(
            'Seu e-mail',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Text(
            'Usamos o e-mail para recuperação de senha e avisos importantes da academia.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 15, height: 1.4),
          ),
          const SizedBox(height: 32),
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            style: const TextStyle(color: Colors.white, fontSize: 16),
            decoration: InputDecoration(
              hintText: 'seu@email.com',
              hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.06),
              prefixIcon: const Icon(Icons.alternate_email, color: Colors.white54),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: ClientConfig.primaryColor, width: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBirthDateStep() {
    final friendlyDate = _birthDate.isNotEmpty
        ? _birthDate.split('-').reversed.join('/')
        : 'Selecionar Data';

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.cake_rounded, size: 80, color: ClientConfig.primaryColor),
          const SizedBox(height: 24),
          const Text(
            'Sua data de nascimento',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Text(
            'Precisamos da sua data de nascimento para registrar no sistema da academia.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 14),
          ),
          const SizedBox(height: 40),
          GestureDetector(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: DateTime(2000),
                firstDate: DateTime(1920),
                lastDate: DateTime.now(),
                locale: const Locale('pt', 'BR'),
                builder: (context, child) {
                  return Theme(
                    data: Theme.of(context).copyWith(
                      colorScheme: ColorScheme.dark(
                        primary: ClientConfig.primaryColor,
                        onPrimary: Colors.white,
                        surface: const Color(0xFF161616),
                        onSurface: Colors.white,
                      ),
                    ),
                    child: child!,
                  );
                },
              );
              if (picked != null) {
                setState(() {
                  _birthDate = "${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
                });
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 20),
              decoration: BoxDecoration(
                color: const Color(0xFF161616),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _birthDate.isNotEmpty ? ClientConfig.primaryColor : Colors.white10,
                  width: 1.5,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    friendlyDate,
                    style: TextStyle(
                      color: _birthDate.isNotEmpty ? Colors.white : Colors.white38,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Icon(Icons.calendar_today_rounded, color: Colors.white54, size: 20),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfilePhotoStep() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Sua foto de perfil',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Adicione uma foto para que seus professores e colegas te reconheçam na academia.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 40),
          Center(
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
                          ? ClientConfig.primaryColor
                          : Colors.white24,
                      width: 3.0,
                    ),
                    boxShadow: _profilePhotoPath != null
                        ? [
                            BoxShadow(
                              color: ClientConfig.primaryColor.withValues(alpha: 0.3),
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
                    child: _profilePhotoPath == null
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
          const SizedBox(height: 40),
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
                  icon: Icon(Icons.camera_alt_outlined, color: ClientConfig.primaryColor),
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
                  icon: Icon(Icons.photo_library_outlined, color: ClientConfig.primaryColor),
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
      _showSnackBar('Erro ao selecionar imagem: $e');
    }
  }

  Widget _buildPlanStep() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Selecione seu Plano',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Escolha o plano de sua matrícula no Centro de Treinamento.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: _isLoadingData
                ? Center(child: CircularProgressIndicator(color: ClientConfig.primaryColor))
                : _dataErrorMessage != null
                    ? _buildErrorWidget()
                    : _plans.isEmpty
                        ? _buildEmptyWidget('Nenhum plano ativo encontrado.')
                        : ListView.separated(
                            itemCount: _plans.length,
                            separatorBuilder: (context, index) => const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final plan = _plans[index];
                              final isSelected = _selectedPlan?['_id'] == plan['_id'];
                              final price = (plan['amount'] as num?)?.toDouble() ?? 0.0;
                              final priceStr = price.toStringAsFixed(2).replaceAll('.', ',');

                              return GestureDetector(
                                onTap: () {
                                  if (_selectedPlan?['_id'] != plan['_id']) {
                                    setState(() {
                                      _selectedPlan = plan;
                                      _chosenModalities.clear();
                                      _selectedCategories.clear();
                                    });
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? ClientConfig.primaryColor.withValues(alpha: 0.1)
                                        : const Color(0xFF161616),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isSelected ? ClientConfig.primaryColor : Colors.white12,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              plan['name'] ?? '',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            if (plan['description'] != null &&
                                                (plan['description'] as String).isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                plan['description'],
                                                style: TextStyle(
                                                  color: Colors.white54,
                                                  fontSize: 12,
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Text(
                                        'R\$ $priceStr',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildModalityStep() {
    final available = _availableModalities.toList()..sort();
    final maxMod = _maxModalities;

    final subtitle = maxMod > 0
        ? 'Seu plano permite até $maxMod modalidade${maxMod != 1 ? "s" : ""}. Escolha abaixo.'
        : 'Selecione as modalidades que você quer praticar.';

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Qual modalidade? 👊',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 24),
          if (_isLoadingData)
            Expanded(
              child: Center(
                child: CircularProgressIndicator(color: ClientConfig.primaryColor),
              ),
            )
          else if (_dataErrorMessage != null)
            Expanded(child: _buildErrorWidget())
          else if (available.isEmpty)
            Expanded(
              child: _buildEmptyWidget(
                'Nenhuma modalidade encontrada. Verifique as turmas cadastradas no CT.',
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                itemCount: available.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final modality = available[index];
                  final isSelected = _chosenModalities.contains(modality);
                  final wouldExceed = !isSelected &&
                      maxMod > 0 &&
                      _chosenModalities.length >= maxMod;

                  return GestureDetector(
                    onTap: () {
                      if (isSelected) {
                        setState(() {
                          _chosenModalities.remove(modality);
                          // Remove categories that no longer match chosen modalities
                          _selectedCategories.removeWhere((cat) {
                            final mods = cat['modalities'] as List?;
                            return mods == null ||
                                !mods.any((m) => _chosenModalities.contains(m));
                          });
                        });
                        return;
                      }
                      if (wouldExceed) {
                        _showSnackBar(
                          'Seu plano permite no máximo $maxMod modalidade${maxMod != 1 ? "s" : ""}.',
                        );
                        return;
                      }
                      setState(() => _chosenModalities.add(modality));
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 20,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? ClientConfig.primaryColor.withValues(alpha: 0.12)
                            : wouldExceed
                                ? const Color(0xFF111111)
                                : const Color(0xFF161616),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? ClientConfig.primaryColor
                              : wouldExceed
                                  ? Colors.white12.withValues(alpha: 0.04)
                                  : Colors.white12,
                          width: isSelected ? 2 : 1.5,
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: ClientConfig.primaryColor.withValues(alpha: 0.2),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : null,
                      ),
                      child: Opacity(
                        opacity: wouldExceed ? 0.4 : 1.0,
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? ClientConfig.primaryColor.withValues(alpha: 0.2)
                                    : Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                _modalityIcon(modality),
                                color: isSelected
                                    ? ClientConfig.primaryColor
                                    : Colors.white54,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Text(
                                modality,
                                style: TextStyle(
                                  color: isSelected ? Colors.white : Colors.white70,
                                  fontSize: 17,
                                  fontWeight: isSelected
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 200),
                              child: isSelected
                                  ? Icon(
                                      Icons.check_circle_rounded,
                                      key: ValueKey('checked'),
                                      color: ClientConfig.primaryColor,
                                      size: 26,
                                    )
                                  : Icon(
                                      wouldExceed
                                          ? Icons.block_rounded
                                          : Icons.radio_button_unchecked_rounded,
                                      key: ValueKey('unchecked_$wouldExceed'),
                                      color: Colors.white24,
                                      size: 26,
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  /// Returns a sport icon for a given modality name (best-effort matching).
  IconData _modalityIcon(String modality) {
    final lower = modality.toLowerCase();
    if (lower.contains('jiu') || lower.contains('bjj') || lower.contains('grappl')) {
      return Icons.sports_mma_rounded;
    }
    if (lower.contains('muay') || lower.contains('kickbox') || lower.contains('thai')) {
      return Icons.sports_martial_arts_rounded;
    }
    if (lower.contains('box')) return Icons.sports_mma;
    if (lower.contains('luta') || lower.contains('livre')) return Icons.sports_martial_arts;
    if (lower.contains('judo')) return Icons.self_improvement_rounded;
    if (lower.contains('karate') || lower.contains('carãte')) {
      return Icons.sports_martial_arts_rounded;
    }
    if (lower.contains('yoga') || lower.contains('pilates') || lower.contains('funcional')) {
      return Icons.self_improvement_rounded;
    }
    if (lower.contains('wrestling') || lower.contains('greco')) {
      return Icons.sports_mma_rounded;
    }
    return Icons.fitness_center_rounded;
  }

  Widget _buildCategoryStep() {
    final maxCat = _maxCategories;
    final maxMod = _maxModalities;

    // Build a subtitle that describes the plan constraint
    String subtitle = 'Selecione as turmas e horários que você planeja treinar.';
    if (maxCat > 0 && maxMod > 0) {
      subtitle = 'Seu plano permite até $maxCat turma${maxCat != 1 ? "s" : ""} '
          'e $maxMod modalidade${maxMod != 1 ? "s" : ""}.';
    } else if (maxCat > 0) {
      subtitle = 'Seu plano permite até $maxCat turma${maxCat != 1 ? "s" : ""}.';
    } else if (maxMod > 0) {
      subtitle = 'Seu plano permite até $maxMod modalidade${maxMod != 1 ? "s" : ""}.';
    }

    // Filter categories to only those matching a chosen modality.
    // If no modality was chosen (shouldn't happen, but safe fallback),
    // show all categories.
    final filteredCategories = _chosenModalities.isEmpty
        ? _categories
        : _categories.where((cat) {
            final mods = cat['modalities'] as List?;
            if (mods == null || mods.isEmpty) return false;
            return mods.any((m) => _chosenModalities.contains(m));
          }).toList();

    // Chosen modalities shown as active chips at the top
    final chosenList = _chosenModalities.toList()..sort();

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Escolha suas Turmas',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13),
          ),
          const SizedBox(height: 10),
          // Active modality chips
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: chosenList.map((m) => Chip(
              label: Text(m, style: TextStyle(color: Colors.white, fontSize: 12)),
              backgroundColor: ClientConfig.primaryColor.withValues(alpha: 0.18),
              side: BorderSide(color: ClientConfig.primaryColor, width: 1),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              visualDensity: VisualDensity.compact,
              avatar: Icon(Icons.sports_martial_arts_rounded, color: ClientConfig.primaryColor, size: 14),
            )).toList(),
          ),
          const SizedBox(height: 12),
          // Live counter badge
          if (maxCat > 0 || maxMod > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A1A),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ClientConfig.primaryColor.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  if (maxCat > 0)
                    _buildLimitBadge(
                      label: 'Turmas',
                      current: _selectedCategories.length,
                      max: maxCat,
                      icon: Icons.groups_rounded,
                    ),
                  if (maxCat > 0 && maxMod > 0)
                    Container(width: 1, height: 30, color: Colors.white12),
                  if (maxMod > 0)
                    _buildLimitBadge(
                      label: 'Modalidades',
                      current: _selectedModalities.length,
                      max: maxMod,
                      icon: Icons.sports_mma_rounded,
                    ),
                ],
              ),
            ),
          if (maxCat > 0 || maxMod > 0) const SizedBox(height: 12),
          Expanded(
            child: _isLoadingData
                ? Center(child: CircularProgressIndicator(color: ClientConfig.primaryColor))
                : _dataErrorMessage != null
                    ? _buildErrorWidget()
                    : filteredCategories.isEmpty
                        ? _buildEmptyWidget('Nenhuma turma ativa encontrada para as modalidades selecionadas.')
                        : ListView.separated(
                            itemCount: filteredCategories.length,
                            separatorBuilder: (context, index) => const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final cat = filteredCategories[index];
                              final isSelected =
                                  _selectedCategories.any((c) => c['_id'] == cat['_id']);
                              final schedule = cat['schedule'] as String?;
                              final time = cat['time'] as String?;
                              final modalities = cat['modalities'] as List?;
                              final modalityTags = modalities
                                      ?.whereType<String>()
                                      .where((m) => m.trim().isNotEmpty)
                                      .toList() ??
                                  [];

                              // Is this card disabled because adding it would
                              // violate plan limits?
                              final isDisabled =
                                  !isSelected && _wouldViolateLimits(cat);

                              return GestureDetector(
                                onTap: () {
                                  if (isSelected) {
                                    setState(() {
                                      _selectedCategories
                                          .removeWhere((c) => c['_id'] == cat['_id']);
                                    });
                                    return;
                                  }
                                  if (isDisabled) {
                                    final error = maxCat > 0 &&
                                            _selectedCategories.length >= maxCat
                                        ? 'Você já atingiu o limite de $maxCat turma${maxCat != 1 ? "s" : ""} do seu plano.'
                                        : 'Seu plano permite no máximo $maxMod modalidade${maxMod != 1 ? "s" : ""}. Escolha turmas da mesma modalidade.';
                                    _showSnackBar(error);
                                    return;
                                  }
                                  setState(() => _selectedCategories.add(cat));
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? ClientConfig.primaryColor.withValues(alpha: 0.1)
                                        : isDisabled
                                            ? const Color(0xFF111111)
                                            : const Color(0xFF161616),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: isSelected
                                          ? ClientConfig.primaryColor
                                          : isDisabled
                                              ? Colors.white12.withValues(alpha: 0.04)
                                              : Colors.white12,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Opacity(
                                    opacity: isDisabled ? 0.4 : 1.0,
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                cat['name'] ?? '',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              if ((schedule != null && schedule.isNotEmpty) ||
                                                  (time != null && time.isNotEmpty)) ...[
                                                const SizedBox(height: 4),
                                                Text(
                                                  [schedule ?? '', time ?? '']
                                                      .where((s) => s.isNotEmpty)
                                                      .join(' - '),
                                                  style: TextStyle(
                                                    color: Colors.white54,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                              if (modalityTags.isNotEmpty) ...[
                                                const SizedBox(height: 8),
                                                Wrap(
                                                  spacing: 6,
                                                  runSpacing: 4,
                                                  children: modalityTags
                                                      .map(
                                                        (m) => Container(
                                                          padding: const EdgeInsets.symmetric(
                                                              horizontal: 8, vertical: 3),
                                                          decoration: BoxDecoration(
                                                            color: ClientConfig.primaryColor
                                                                .withValues(alpha: 0.15),
                                                            borderRadius:
                                                                BorderRadius.circular(6),
                                                          ),
                                                          child: Text(
                                                            m,
                                                            style: TextStyle(
                                                              color: ClientConfig.primaryColor,
                                                              fontSize: 10,
                                                              fontWeight: FontWeight.bold,
                                                            ),
                                                          ),
                                                        ),
                                                      )
                                                      .toList(),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 16),
                                        Icon(
                                          isSelected
                                              ? Icons.check_box_rounded
                                              : isDisabled
                                                  ? Icons.block_rounded
                                                  : Icons.check_box_outline_blank_rounded,
                                          color: isSelected
                                              ? ClientConfig.primaryColor
                                              : isDisabled
                                                  ? Colors.white24
                                                  : Colors.white24,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }

  /// Small counter badge shown in the plan limit bar.
  Widget _buildLimitBadge({
    required String label,
    required int current,
    required int max,
    required IconData icon,
  }) {
    final isAtLimit = current >= max;
    final color = isAtLimit ? Colors.orangeAccent : ClientConfig.primaryColor;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 6),
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: '$current',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              TextSpan(
                text: ' / $max $label',
                style: TextStyle(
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

  Widget _buildConfirmationStep() {
    final birthDateStr = _birthDate.split('-').reversed.join('/');
    final planName = _selectedPlan?['name'] ?? '';
    final planPrice = (_selectedPlan?['amount'] as num?)?.toDouble();
    final planPriceStr = planPrice != null
        ? 'R\$ ${planPrice.toStringAsFixed(2).replaceAll('.', ',')}'
        : '';
    final categoriesStr = _selectedCategories.map((c) => c['name'] as String).join(', ');

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_isSubmitting) ...[
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: ClientConfig.primaryColor),
                    const SizedBox(height: 24),
                    const Text(
                      'Salvando sua matrícula...',
                      style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ] else ...[
              const Icon(Icons.check_circle_outline_rounded, size: 80, color: Colors.greenAccent),
              const SizedBox(height: 20),
              const Text(
                'Tudo Pronto!',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                'Confirme seus dados antes de finalizar o cadastro.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13),
              ),
              const SizedBox(height: 28),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF111111),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildSummaryRow('E-mail', _email.isNotEmpty ? _email : '—'),
                    _buildSummaryRow('Nascimento', birthDateStr),
                    const Divider(color: Colors.white10, height: 24),
                    _buildSummaryRow('Plano', '$planName ($planPriceStr)'),
                    const Divider(color: Colors.white10, height: 24),
                    _buildSummaryRow('Turmas', categoriesStr),
                    const Divider(color: Colors.white10, height: 24),
                    _buildSummaryRow(
                      'Foto de Perfil',
                      _profilePhotoPath != null ? 'Adicionada ✅' : 'Não selecionada ❌',
                    ),
                    const Divider(color: Colors.white10, height: 24),
                    _buildSummaryRow(
                      'Biometria Facial',
                      _faceCapturedDescriptors.isNotEmpty ? 'Cadastrado ✅' : 'Não Cadastrado ❌',
                    ),
                  ],
                ),
              ),
              if (_submitErrorMessage != null) ...[
                const SizedBox(height: 16),
                Text(
                  _submitErrorMessage!,
                  style: TextStyle(color: Colors.redAccent, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: TextStyle(color: ClientConfig.primaryColor, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildErrorWidget() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 48),
          const SizedBox(height: 12),
          Text(
            _dataErrorMessage ?? 'Erro ao carregar dados.',
            style: TextStyle(color: Colors.white70, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loadCtDetails,
            child: const Text('Tentar Novamente'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyWidget(String text) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.info_outline_rounded, color: Colors.white30, size: 48),
          const SizedBox(height: 12),
          Text(
            text,
            style: TextStyle(color: Colors.white30, fontSize: 14),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Facial Registration Step Methods & Widgets
  // ---------------------------------------------------------------------------

  Future<void> _initializeFaceCamera() async {
    try {
      final cameras = await availableCameras();
      final frontCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      _faceCameraController = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await _faceCameraController!.initialize();
      if (mounted) {
        setState(() {
          _isFaceCameraInitialized = true;
        });
      }
    } catch (e) {
      if (mounted) {
        _showFaceErrorDialog('Erro ao inicializar câmera: $e');
      }
    }
  }

  Future<void> _captureFaceAngle() async {
    if (_isFaceProcessing || !_isFaceCameraInitialized || _faceCameraController == null) return;

    try {
      setState(() {
        _isFaceProcessing = true;
        _faceStatusMessage = 'Analisando características faciais...';
      });

      final XFile photo = await _faceCameraController!.takePicture();
      final bytes = await photo.readAsBytes();
      final base64Image = base64Encode(bytes);

      final engine = _faceEngine;
      if (engine == null) {
        throw StateError('Reconhecimento facial indisponível nesta plataforma.');
      }
      final descriptor = await engine.extractDescriptor(base64Image);

      setState(() {
        _faceCapturedPaths.add(photo.path);
        _faceCapturedDescriptors.add(descriptor);
        _currentFaceStep++;
        _isFaceProcessing = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            content: Text('Captura $_currentFaceStep/5 realizada com sucesso!'),
            backgroundColor: Colors.greenAccent.shade700,
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isFaceProcessing = false;
      });

      if (mounted) {
        _showFaceErrorDialog(
          e.toString().replaceAll('Exception: ', ''),
        );
      }
    }
  }

  void _showFaceErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF121212),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.06)),
        ),
        title: const Text('Rosto Não Detectado', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Text(
          message.contains('Nenhum rosto')
              ? 'Certifique-se de estar em um local bem iluminado, posicione seu rosto no centro e evite acessórios.'
              : message,
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ClientConfig.primaryColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            ),
            onPressed: () => context.pop(),
            child: const Text('Tentar Novamente', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }



  Widget _buildFaceRegistrationStep() {
    return Stack(
      children: [
        if (_currentFaceStep == 0)
          _buildFaceConsentStep()
        else if (_currentFaceStep <= 5)
          _buildFaceCaptureStep()
        else
          _buildFaceReviewStep(),

        // Loading overlay for face extraction and submission processing
        if (_isFaceProcessing)
          Positioned.fill(
            child: Container(
              color: Colors.black.withValues(alpha: 0.85),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: ClientConfig.primaryColor),
                      const SizedBox(height: 24),
                      Text(
                        _faceStatusMessage,
                        style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Isso pode levar alguns segundos...',
                        style: TextStyle(color: Colors.white54, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFaceConsentStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: ClientConfig.primaryColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.face_unlock_outlined,
                size: 80,
                color: ClientConfig.primaryColor,
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Check-In Dinâmico por Face ID',
            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          const Text(
            'Para facilitar sua entrada nas aulas, cadastre sua biometria facial agora. A captura é dinâmica e em tempo real. Suas fotos serão processadas exclusivamente no seu dispositivo (em conformidade com a LGPD).',
            style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.5),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          Card(
            color: const Color(0xFF121212),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  _buildFaceInstructionItem(Icons.light_mode_outlined, 'Iluminação', 'Procure um ambiente claro e com iluminação uniforme.'),
                  const Divider(color: Colors.white10, height: 24),
                  _buildFaceInstructionItem(Icons.no_photography_outlined, 'Sem Acessórios', 'Remova óculos escuros, bonés, chapéus ou máscaras.'),
                  const Divider(color: Colors.white10, height: 24),
                  _buildFaceInstructionItem(Icons.photo_camera_front_outlined, '5 Ângulos', 'O app abrirá uma câmera viva e pedirá para você registrar 5 poses da cabeça.'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 32),
          if (_faceEngine != null)
            ValueListenableBuilder<bool>(
              valueListenable: _faceEngine!.isModelLoaded,
            builder: (context, loaded, child) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ClientConfig.primaryColor,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: loaded
                        ? () {
                            setState(() => _currentFaceStep = 1);
                            _initializeFaceCamera();
                          }
                        : null,
                    child: Text(
                      loaded ? 'Iniciar Cadastro' : 'Carregando Modelos AI...',
                      style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.15), width: 1.5),
                      ),
                    ),
                    onPressed: () {
                      setState(() {
                        _faceSkipped = true;
                      });
                      _nextPage();
                    },
                    child: const Text(
                      'Pular esta etapa',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFaceInstructionItem(IconData icon, String title, String subtitle) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: ClientConfig.primaryColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: ClientConfig.primaryColor, size: 24),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(subtitle, style: TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildFaceCaptureStep() {
    final stepIndex = _currentFaceStep - 1;
    final info = _faceStepsInfo[stepIndex];

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              final isActive = index == stepIndex;
              final isCompleted = index < stepIndex;
              return Container(
                width: 12,
                height: 12,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isCompleted
                      ? Colors.greenAccent
                      : isActive
                          ? ClientConfig.primaryColor
                          : Colors.white.withValues(alpha: 0.1),
                  boxShadow: isActive
                      ? [BoxShadow(color: ClientConfig.primaryColor.withValues(alpha: 0.4), blurRadius: 8, spreadRadius: 1)]
                      : null,
                ),
              );
            }),
          ),
          const SizedBox(height: 24),

          Expanded(
            child: Center(
              child: _isFaceCameraInitialized && _faceCameraController != null
                  ? Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 260,
                          height: 360,
                          decoration: BoxDecoration(
                            color: Colors.black,
                            borderRadius: BorderRadius.circular(180),
                            border: Border.all(
                              color: ClientConfig.primaryColor.withValues(alpha: 0.8),
                              width: 4,
                            ),
                            boxShadow: [
                              BoxShadow(color: ClientConfig.primaryColor.withValues(alpha: 0.2), blurRadius: 20, spreadRadius: 5)
                            ]
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(180),
                            child: FittedBox(
                              fit: BoxFit.cover,
                              child: SizedBox(
                                width: _faceCameraController!.value.previewSize?.height ?? 1,
                                height: _faceCameraController!.value.previewSize?.width ?? 1,
                                child: CameraPreview(_faceCameraController!),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 16,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              shape: BoxShape.circle,
                            ),
                            child: _buildFaceGuidanceIcon(stepIndex, size: 36),
                          ),
                        ),
                      ],
                    )
                  : CircularProgressIndicator(color: ClientConfig.primaryColor),
            ),
          ),

          const SizedBox(height: 24),
          Text(
            info['title']!,
            style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0),
            child: Text(
              info['desc']!,
              style: TextStyle(color: Colors.white54, fontSize: 13, height: 1.4),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 24),

          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: ClientConfig.primaryColor,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _captureFaceAngle,
            icon: const Icon(Icons.camera_alt, color: Colors.white),
            label: const Text(
              'Capturar Face',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.white.withValues(alpha: 0.15), width: 1.5),
              ),
            ),
            onPressed: () {
              _faceCameraController?.dispose();
              _faceCameraController = null;
              setState(() {
                _isFaceCameraInitialized = false;
                _faceSkipped = true;
              });
              _nextPage();
            },
            child: const Text(
              'Pular esta etapa',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildFaceGuidanceIcon(int stepIndex, {double size = 80}) {
    IconData iconData;
    switch (stepIndex) {
      case 0:
        iconData = Icons.face;
        break;
      case 1:
        iconData = Icons.keyboard_double_arrow_left;
        break;
      case 2:
        iconData = Icons.keyboard_double_arrow_right;
        break;
      case 3:
        iconData = Icons.keyboard_double_arrow_up;
        break;
      case 4:
        iconData = Icons.keyboard_double_arrow_down;
        break;
      default:
        iconData = Icons.face;
    }

    return Icon(
      iconData,
      size: size,
      color: ClientConfig.primaryColor,
    );
  }

  Widget _buildFaceReviewStep() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 10),
          const Text(
            'Revisar Capturas',
            style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            'Verifique se as 5 poses foram registradas corretamente.',
            style: TextStyle(color: Colors.white54, fontSize: 12),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),

          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 0.8,
              ),
              itemCount: 5,
              itemBuilder: (context, index) {
                final path = _faceCapturedPaths[index];
                return Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.file(
                          File(path),
                          fit: BoxFit.cover,
                        ),
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            color: Colors.black.withValues(alpha: 0.6),
                            child: Text(
                              ['Frente', 'Esquerda', 'Direita', 'Cima', 'Baixo'][index],
                              style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 24),

          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ClientConfig.primaryColor,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () {
              // Mark step as complete by moving face screen to step 6,
              // then we go to the next page in onboarding flow.
              _nextPage();
            },
            child: const Text(
              'Avançar',
              style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () {
              _faceCameraController?.dispose();
              _faceCameraController = null;
              setState(() {
                _isFaceCameraInitialized = false;
                _faceCapturedPaths.clear();
                _faceCapturedDescriptors.clear();
                _currentFaceStep = 0;
              });
            },
            child: const Text('Recomeçar', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

class OnboardingSlideData {
  final String title;
  final String description;
  final IconData icon;
  final List<Color> gradientColors;
  final WidgetBuilder illustrationBuilder;

  OnboardingSlideData({
    required this.title,
    required this.description,
    required this.icon,
    required this.gradientColors,
    required this.illustrationBuilder,
  });
}

// -----------------------------------------------------------------------------
// Vector Illustrations for Slides
// -----------------------------------------------------------------------------

class WelcomeIllustration extends ConsumerWidget {
  const WelcomeIllustration({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ClientConfig.logoUrl.isNotEmpty) {
      return Image.network(
        ClientConfig.logoUrl,
        width: 120,
        height: 120,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Icon(
          Icons.sports_mma_rounded,
          color: ClientConfig.primaryColor,
          size: 80,
        ),
      );
    }
    return Icon(
      Icons.sports_mma_rounded,
      color: ClientConfig.primaryColor,
      size: 80,
    );
  }
}

class DashboardIllustration extends ConsumerWidget {
  const DashboardIllustration({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: 220,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            bottom: 20,
            child: Container(
              width: 180,
              height: 100,
              decoration: BoxDecoration(
                color: const Color(0xFF161616),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
              ),
            ),
          ),
          Positioned(
            top: 30,
            child: Container(
              width: 200,
              height: 110,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF222222),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.4),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF6D00).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.sports_mma_outlined, color: Color(0xFFFF6D00), size: 14),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Jiu-Jitsu Aluno',
                        style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const Spacer(),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Graduação', style: TextStyle(color: Colors.white54, fontSize: 9)),
                      Text('Faixa Azul', style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Stack(
                    children: [
                      Container(
                        height: 6,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      Container(
                        height: 6,
                        width: 120,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFFFF6D00), Color(0xFFFFC107)]),
                          borderRadius: BorderRadius.circular(3),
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
}

class AttendanceIllustration extends ConsumerWidget {
  const AttendanceIllustration({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: 200,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 150,
            height: 150,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFFFFC107).withValues(alpha: 0.15),
                width: 1.5,
              ),
            ),
          ),
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: SweepGradient(
                colors: [
                  Colors.transparent,
                  const Color(0xFFFFC107).withValues(alpha: 0.2),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),
          Container(
            width: 85,
            height: 85,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1E1E),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFFC107).withValues(alpha: 0.3)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFC107).withValues(alpha: 0.15),
                  blurRadius: 20,
                ),
              ],
            ),
            child: const Icon(
              Icons.qr_code_2_rounded,
              color: Color(0xFFFFC107),
              size: 55,
            ),
          ),
        ],
      ),
    );
  }
}

class EventsIllustration extends ConsumerWidget {
  const EventsIllustration({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: 200,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 130,
            height: 130,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFFD54F).withValues(alpha: 0.08),
            ),
          ),
          Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFFFFD54F), Color(0xFFFF6D00)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF6D00).withValues(alpha: 0.35),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.emoji_events_rounded,
              color: Colors.black,
              size: 44,
            ),
          ),
          Positioned(
            top: 40,
            left: 40,
            child: Icon(Icons.star_rounded, color: const Color(0xFFFFD54F).withValues(alpha: 0.6), size: 16),
          ),
          Positioned(
            bottom: 40,
            right: 40,
            child: Icon(Icons.star_rounded, color: const Color(0xFFFF6D00).withValues(alpha: 0.6), size: 20),
          ),
        ],
      ),
    );
  }
}

class StoreIllustration extends ConsumerWidget {
  const StoreIllustration({super.key});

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
              color: const Color(0xFFFF9E80).withValues(alpha: 0.05),
            ),
          ),
          Container(
            width: 95,
            height: 95,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFFFF6D00), Color(0xFFFFAB40)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF6D00).withValues(alpha: 0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.shopping_bag_rounded,
              color: Colors.black,
              size: 44,
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileIllustration extends ConsumerWidget {
  const ProfileIllustration({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      width: 200,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 150,
            height: 150,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.greenAccent.withValues(alpha: 0.15),
                width: 1.5,
              ),
            ),
          ),
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF26A69A), Color(0xFF00796B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF26A69A).withValues(alpha: 0.35),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.person_rounded,
              color: Colors.white,
              size: 48,
            ),
          ),
          Positioned(
            right: 48,
            bottom: 48,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.greenAccent,
              ),
              child: const Icon(
                Icons.check,
                color: Colors.black,
                size: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
