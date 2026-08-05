import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/config/dynamic_config_service.dart';

const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF1F2833);
const Color textPrimary = Colors.white;
const Color textSecondary = Color(0xFFC5C6C7);

class FlowOSProductDetailsScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic>? productData;

  const FlowOSProductDetailsScreen({Key? key, this.productData}) : super(key: key);

  @override
  ConsumerState<FlowOSProductDetailsScreen> createState() => _FlowOSProductDetailsScreenState();
}

class _FlowOSProductDetailsScreenState extends ConsumerState<FlowOSProductDetailsScreen> {
  final _logoUrlController = TextEditingController();
  final _videoUrlController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUploadingLogo = false;
  bool _isUploadingVideo = false;
  String? _errorMessage;
  String? _successMessage;

  @override
  void initState() {
    super.initState();
    _fetchCurrentConfig();
  }

  @override
  void dispose() {
    _logoUrlController.dispose();
    _videoUrlController.dispose();
    super.dispose();
  }

  String _getEcosystemName(String productId) {
    switch (productId) {
      case 'guardian':
        return 'guardian_tracker';
      case 'barberflow':
        return 'barber_flow';
      case 'grillflow':
        return 'grill_flow';
      default:
        return productId;
    }
  }

  Future<void> _fetchCurrentConfig() async {
    if (widget.productData == null) return;
    final productId = widget.productData!['id'] as String;
    final ecosystem = _getEcosystemName(productId);

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // URL master de conexão
      final masterUrl = () {
        if (kIsWeb) {
          final host = Uri.base.host;
          if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
            return "";
          }
        }
        return "http://167.172.136.42:4000";
      }();
      final masterClient = ConvexClient(masterUrl);

      final result = await masterClient.query('system:getConfigByEcosystem', {
        'ecosystem': ecosystem,
      });

      if (result != null) {
        setState(() {
          _logoUrlController.text = result['logoUrl'] as String? ?? '';
          _videoUrlController.text = result['videoUrl'] as String? ?? '';
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Falha ao buscar configurações de marca: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _pickAndUploadFile(bool isVideo) async {
    final picker = ImagePicker();
    XFile? file;

    if (isVideo) {
      file = await picker.pickVideo(source: ImageSource.gallery);
    } else {
      file = await picker.pickImage(source: ImageSource.gallery);
    }

    if (file == null) return;

    setState(() {
      if (isVideo) {
        _isUploadingVideo = true;
      } else {
        _isUploadingLogo = true;
      }
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final bytes = await file.readAsBytes();
      
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';

      final authService = ref.read(authServiceProvider);
      final uploadedUrl = await authService.uploadFile(
        token: token,
        fileBytes: bytes,
        filename: file.name,
      );

      setState(() {
        if (isVideo) {
          _videoUrlController.text = uploadedUrl;
        } else {
          _logoUrlController.text = uploadedUrl;
        }
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Falha no upload do arquivo: $e';
      });
    } finally {
      setState(() {
        if (isVideo) {
          _isUploadingVideo = false;
        } else {
          _isUploadingLogo = false;
        }
      });
    }
  }

  Future<void> _saveVisualChanges() async {
    if (widget.productData == null) return;
    final productId = widget.productData!['id'] as String;
    final ecosystem = _getEcosystemName(productId);

    setState(() {
      _isSaving = true;
      _errorMessage = null;
      _successMessage = null;
    });

    try {
      final masterUrl = () {
        if (kIsWeb) {
          final host = Uri.base.host;
          if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
            return "";
          }
        }
        return "http://167.172.136.42:4000";
      }();
      final masterClient = ConvexClient(masterUrl);

      await masterClient.mutation('system:updateEcosystemVisuals', {
        'ecosystem': ecosystem,
        'logoUrl': _logoUrlController.text.trim(),
        'videoUrl': _videoUrlController.text.trim(),
      });

      setState(() {
        _successMessage = 'Personalização de marca salva com sucesso!';
      });

      // Se o app ativo for o próprio sabor sendo editado, atualiza na hora os providers
      final activeLogoUrl = _logoUrlController.text.trim();
      final activeVideoUrl = _videoUrlController.text.trim();
      ref.read(appLogoUrlProvider.notifier).state = activeLogoUrl.isNotEmpty ? activeLogoUrl : null;
      ref.read(appVideoUrlProvider.notifier).state = activeVideoUrl.isNotEmpty ? activeVideoUrl : null;

    } catch (e) {
      setState(() {
        _errorMessage = 'Falha ao salvar personalização: $e';
      });
    } finally {
      setState(() {
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.productData == null) {
      return Scaffold(
        backgroundColor: scaffoldBgColor,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: const Center(
          child: Text('Produto não encontrado.', style: TextStyle(color: textPrimary)),
        ),
      );
    }

    final String name = widget.productData!['name'] ?? 'Produto';
    final String description = widget.productData!['description'] ?? '';
    final IconData icon = widget.productData!['icon'] ?? Icons.apps;
    final Color color = widget.productData!['color'] ?? Colors.blueAccent;
    final List<String> features = List<String>.from(widget.productData!['features'] ?? []);

    return Scaffold(
      backgroundColor: scaffoldBgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: color),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(width: 8),
            Text(
              name,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
          ],
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: Colors.white))
            : SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeroSection(name, description, icon, color),
                    const SizedBox(height: 32),
                    _buildBrandingSection(color),
                    const SizedBox(height: 32),
                    _buildFeaturesList(features, color),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildHeroSection(String name, String description, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: surfaceColor.withOpacity(0.5),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withOpacity(0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.1),
            blurRadius: 20,
            spreadRadius: 5,
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 64),
          ),
          const SizedBox(height: 24),
          Text(
            name,
            style: const TextStyle(
              color: textPrimary,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Text(
            description,
            style: const TextStyle(
              color: textSecondary,
              fontSize: 16,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildBrandingSection(Color color) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: surfaceColor.withOpacity(0.4),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.palette_outlined, color: color, size: 24),
              const SizedBox(width: 10),
              const Text(
                'Personalização de Marca',
                style: TextStyle(
                  color: textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Defina os assets visuais deste ecossistema por meio de links de mídia ou faça o upload de arquivos locais diretamente para a VPS.',
            style: TextStyle(color: textSecondary, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 24),
          _buildBrandingField(
            controller: _logoUrlController,
            label: 'Logotipo do Produto (Imagem PNG/JPG)',
            icon: Icons.image_outlined,
            hint: 'Link ou faça upload de imagem local',
            accentColor: color,
            isVideo: false,
            isUploading: _isUploadingLogo,
          ),
          const SizedBox(height: 20),
          _buildBrandingField(
            controller: _videoUrlController,
            label: 'Vídeo de Fundo do Login (MP4)',
            icon: Icons.video_collection_outlined,
            hint: 'Link ou faça upload de vídeo local',
            accentColor: color,
            isVideo: true,
            isUploading: _isUploadingVideo,
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 16),
            Text(
              _errorMessage!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 14),
            ),
          ],
          if (_successMessage != null) ...[
            const SizedBox(height: 16),
            Text(
              _successMessage!,
              style: const TextStyle(color: Colors.green, fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ],
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _isSaving ? null : _saveVisualChanges,
              style: ElevatedButton.styleFrom(
                backgroundColor: color,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                    )
                  : const Text(
                      'SALVAR ALTERAÇÕES VISUAIS',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBrandingField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required String hint,
    required Color accentColor,
    required bool isVideo,
    required bool isUploading,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: const TextStyle(color: Colors.white30),
                  prefixIcon: Icon(icon, color: Colors.white38, size: 20),
                  filled: true,
                  fillColor: const Color(0xFF0B0C10),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.white.withOpacity(0.05)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: accentColor, width: 1.5),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: isUploading ? null : () => _pickAndUploadFile(isVideo),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentColor.withOpacity(0.12),
                  foregroundColor: accentColor,
                  side: BorderSide(color: accentColor.withOpacity(0.3)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                icon: isUploading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 1.5),
                      )
                    : Icon(isVideo ? Icons.video_call : Icons.upload, size: 18),
                label: Text(
                  isUploading ? 'Enviando...' : 'Fazer Upload',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFeaturesList(List<String> features, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Principais Funcionalidades',
          style: TextStyle(
            color: textPrimary,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        ...features.map((feature) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surfaceColor.withOpacity(0.3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withOpacity(0.1)),
            ),
            child: Row(
              children: [
                Icon(Icons.check_circle, color: color, size: 24),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    feature,
                    style: const TextStyle(
                      color: textPrimary,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ],
    );
  }
}
