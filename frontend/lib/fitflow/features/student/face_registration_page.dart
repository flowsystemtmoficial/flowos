import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/services/face_recognition_service.dart';
import '../../core/config/client_config.dart';
import 'package:go_router/go_router.dart';

class FaceRegistrationPage extends ConsumerStatefulWidget {
  final VoidCallback onRegisterComplete;

  const FaceRegistrationPage({super.key, required this.onRegisterComplete});

  @override
  ConsumerState<FaceRegistrationPage> createState() => _FaceRegistrationPageState();
}

class _FaceRegistrationPageState extends ConsumerState<FaceRegistrationPage> {
  late final FaceRecognitionEngine _engine;
  CameraController? _cameraController;
  bool _isCameraInitialized = false;

  int _currentStep = 0; // 0: Consentment, 1..5: Face Angles, 6: Success/Submit
  bool _isProcessing = false;
  String _statusMessage = 'Inicializando câmera e modelos...';
  
  final List<String> _capturedPaths = [];
  final List<List<double>> _capturedDescriptors = [];

  final List<Map<String, String>> _stepsInfo = [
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

  @override
  void initState() {
    super.initState();
    _engine = FaceRecognitionEngine();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      final frontCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      _cameraController = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await _cameraController!.initialize();
      if (mounted) {
        setState(() {
          _isCameraInitialized = true;
        });
      }
    } catch (e) {
      if (mounted) {
        _showErrorDialog('Erro ao inicializar câmera: $e');
      }
    }
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _engine.dispose();
    super.dispose();
  }

  Future<void> _captureAngle() async {
    if (_isProcessing || !_isCameraInitialized || _cameraController == null) return;

    try {
      setState(() {
        _isProcessing = true;
        _statusMessage = 'Analisando características faciais...';
      });

      final XFile photo = await _cameraController!.takePicture();
      final bytes = await photo.readAsBytes();
      final base64Image = base64Encode(bytes);

      // Extract descriptor using the WebView engine
      final descriptor = await _engine.extractDescriptor(base64Image);

      setState(() {
        _capturedPaths.add(photo.path);
        _capturedDescriptors.add(descriptor);
        _currentStep++;
        _isProcessing = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            content: Text('Captura $_currentStep/5 realizada com sucesso!'),
            backgroundColor: Colors.greenAccent.shade700,
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });

      if (mounted) {
        _showErrorDialog(
          e.toString().replaceAll('Exception: ', ''),
        );
      }
    }
  }

  void _showErrorDialog(String message) {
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
          style: const TextStyle(color: Colors.white70),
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

  Future<void> _submitRegistration() async {
    setState(() {
      _isProcessing = true;
      _statusMessage = 'Salvando sua biometria com segurança...';
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('students:updateMyFaceID', {
        'token': token,
        'faceDescriptors': _capturedDescriptors,
      });

      setState(() {
        _isProcessing = false;
      });

      if (mounted) {
        widget.onRegisterComplete();
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF121212),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: Colors.greenAccent.withValues(alpha: 0.3), width: 1.5),
            ),
            title: const Text(
              'Sucesso!',
              style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            content: const Text(
              'Biometria facial cadastrada com sucesso! Agora você já pode realizar o check-in por foto.',
              style: TextStyle(color: Colors.white70),
              textAlign: TextAlign.center,
            ),
            actions: [
              Center(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ClientConfig.primaryColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  ),
                  onPressed: () {
                    context.pop(); // pop dialog
                    context.pop(); // pop page
                  },
                  child: const Text('Excelente', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            content: Text('Erro ao salvar biometria: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      appBar: AppBar(
        backgroundColor: const Color(0xFF000000),
        title: const Text('Cadastro Facial', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white70, size: 18),
          onPressed: () => context.pop(),
        ),
      ),
      body: Stack(
        children: [
          // Background Glow Blobs
          Positioned(
            top: -size.height * 0.15,
            right: -size.width * 0.3,
            child: Container(
              width: size.width * 0.9,
              height: size.width * 0.9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    ClientConfig.primaryColor.withValues(alpha: 0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -size.height * 0.25,
            left: -size.width * 0.35,
            child: Container(
              width: size.width,
              height: size.width,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFFFC107).withValues(alpha: 0.08),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // Invisible WebView for processing
          SizedBox(
            width: 1,
            height: 1,
            child: WebViewWidget(controller: _engine.controller),
          ),

          // Main UI
          _buildBody(),

          // Processing Overlay
          if (_isProcessing)
            Container(
              color: Colors.black.withValues(alpha: 0.85),
              child: Center(
                child: Card(
                  color: const Color(0xFF121212),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
                  ),
                  margin: const EdgeInsets.symmetric(horizontal: 40),
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(ClientConfig.primaryColor),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          _statusMessage,
                          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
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
      ),
    );
  }

  Widget _buildBody() {
    if (_currentStep == 0) {
      return _buildConsentStep();
    } else if (_currentStep <= 5) {
      return _buildCaptureStep();
    } else {
      return _buildReviewStep();
    }
  }

  Widget _buildConsentStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 20),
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
          const SizedBox(height: 32),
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
          const SizedBox(height: 32),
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
                  _buildInstructionItem(Icons.light_mode_outlined, 'Iluminação', 'Procure um ambiente claro e com iluminação uniforme.'),
                  const Divider(color: Colors.white10, height: 24),
                  _buildInstructionItem(Icons.no_photography_outlined, 'Sem Acessórios', 'Remova óculos escuros, bonés, chapéus ou máscaras.'),
                  const Divider(color: Colors.white10, height: 24),
                  _buildInstructionItem(Icons.photo_camera_front_outlined, '5 Ângulos', 'O app abrirá uma câmera viva e pedirá para você registrar 5 poses da cabeça.'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 40),
          ValueListenableBuilder<bool>(
            valueListenable: _engine.isModelLoaded,
            builder: (context, loaded, child) {
              return ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: ClientConfig.primaryColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: loaded ? () => setState(() => _currentStep = 1) : null,
                child: Text(
                  loaded ? 'Iniciar Cadastro' : 'Carregando Modelos AI...',
                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildInstructionItem(IconData icon, String title, String subtitle) {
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
              Text(title, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        )
      ],
    );
  }

  Widget _buildCaptureStep() {
    final stepIndex = _currentStep - 1;
    final info = _stepsInfo[stepIndex];

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Custom progress dots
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
          const SizedBox(height: 32),

          // Dynamic Camera Feed
          Expanded(
            child: Center(
              child: _isCameraInitialized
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
                                width: _cameraController!.value.previewSize?.height ?? 1,
                                height: _cameraController!.value.previewSize?.width ?? 1,
                                child: CameraPreview(_cameraController!),
                              ),
                            ),
                          ),
                        ),
                        // Guidance Icon overlaid at the bottom of the oval
                        Positioned(
                          bottom: 16,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              shape: BoxShape.circle,
                            ),
                            child: _buildGuidanceIcon(stepIndex, size: 36),
                          ),
                        ),
                      ],
                    )
                  : CircularProgressIndicator(color: ClientConfig.primaryColor),
            ),
          ),

          const SizedBox(height: 32),
          Text(
            info['title']!,
            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0),
            child: Text(
              info['desc']!,
              style: const TextStyle(color: Colors.white54, fontSize: 13, height: 1.4),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 32),

          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: ClientConfig.primaryColor,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _captureAngle,
            icon: const Icon(Icons.camera_alt, color: Colors.white),
            label: const Text(
              'Capturar Face',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildGuidanceIcon(int stepIndex, {double size = 80}) {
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

  Widget _buildReviewStep() {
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
          const SizedBox(height: 32),

          // Grid list of previews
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
                final path = _capturedPaths[index];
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
                              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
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

          const SizedBox(height: 32),

          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ClientConfig.primaryColor,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _submitRegistration,
            child: const Text(
              'Finalizar Cadastro',
              style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () {
              setState(() {
                _capturedPaths.clear();
                _capturedDescriptors.clear();
                _currentStep = 0;
              });
            },
            child: const Text('Recomeçar', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
