import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/config/app_config.dart';
import '../../../core/config/dynamic_config_service.dart';
import '../../../core/utils/web_utils.dart';
import '../../../core/utils/url_helper.dart';

const Color scaffoldBgColor = Color(0xFF0B0C10);
const Color surfaceColor = Color(0xFF1F2833);
const Color textPrimary = Colors.white;
const Color textSecondary = Color(0xFFC5C6C7);


class FlowOSCustomizeBrandScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;

  const FlowOSCustomizeBrandScreen({
    super.key,
    required this.productId,
    this.productData,
  });

  @override
  ConsumerState<FlowOSCustomizeBrandScreen> createState() => _FlowOSCustomizeBrandScreenState();
}

class _FlowOSCustomizeBrandScreenState extends ConsumerState<FlowOSCustomizeBrandScreen> {
  final _logoUrlController = TextEditingController();
  final _videoUrlController = TextEditingController();
  final _primaryColorController = TextEditingController();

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
    _primaryColorController.dispose();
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
    final ecosystem = _getEcosystemName(widget.productId);

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final masterUrl = () {
        if (kIsWeb) {
          final host = Uri.base.host;
          if (host != 'localhost' && host != '127.0.0.1' && host.isNotEmpty) {
            return "";
          }
        }
        return "https://api.fgaos.com.br";
      }();
      final masterClient = ConvexClient(masterUrl);

      final result = await masterClient.query('system:getConfigByEcosystem', {
        'ecosystem': ecosystem,
      });

      if (result != null) {
        setState(() {
          _logoUrlController.text = result['logoUrl'] as String? ?? '';
          _videoUrlController.text = result['videoUrl'] as String? ?? '';
          _primaryColorController.text = result['primaryColor'] as String? ?? '';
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
    final ecosystem = _getEcosystemName(widget.productId);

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
        return "https://api.fgaos.com.br";
      }();
      final masterClient = ConvexClient(masterUrl);

      // Busca as configurações atuais de preço para não sobrescrevê-las no banco mestre
      final double defaultPrice = (widget.productData?['monthly_price'] as num?)?.toDouble() ?? 0.0;
      final double defaultSetup = (widget.productData?['setup_fee'] as num?)?.toDouble() ?? 0.0;

      double monthlyPrice = defaultPrice;
      double setupFee = defaultSetup;

      try {
        final currentConfig = await masterClient.query('system:getConfigByEcosystem', {
          'ecosystem': ecosystem,
        });
        if (currentConfig != null) {
          monthlyPrice = (currentConfig['monthlyPrice'] as num?)?.toDouble() ?? defaultPrice;
          setupFee = (currentConfig['setupFee'] as num?)?.toDouble() ?? defaultSetup;
        }
      } catch (e) {
        debugPrint('Erro ao obter precificação atual: $e');
      }

      await masterClient.mutation('system:updateEcosystemVisuals', {
        'ecosystem': ecosystem,
        'logoUrl': _logoUrlController.text.trim(),
        'videoUrl': _videoUrlController.text.trim(),
        'primaryColor': _primaryColorController.text.trim(),
        'monthlyPrice': monthlyPrice,
        'setupFee': setupFee,
      });

      setState(() {
        _successMessage = 'Configurações de marca salvas com sucesso!';
      });

      final activeLogoUrl = _logoUrlController.text.trim();
      final activeVideoUrl = _videoUrlController.text.trim();
      final activeColorHex = _primaryColorController.text.trim();

      final currentConfig = ref.read(appConfigProvider);
      final currentEcosystem = switch (currentConfig.flavor) {
        Flavor.tracker   => 'guardian_tracker',
        Flavor.barber    => 'barber_flow',
        Flavor.grillflow => 'grill_flow',
        Flavor.flowos    => 'flowos_admin',
        Flavor.fitflow   => 'fit_flow',
      };

      if (ecosystem == currentEcosystem) {
        ref.read(appEcosystemLogoUrlProvider.notifier).state = activeLogoUrl.isNotEmpty ? activeLogoUrl : null;
        ref.read(appLogoUrlProvider.notifier).state = activeLogoUrl.isNotEmpty ? activeLogoUrl : null;
        ref.read(appVideoUrlProvider.notifier).state = activeVideoUrl.isNotEmpty ? activeVideoUrl : null;

        // Atualiza o favicon do navegador na hora
        if (activeLogoUrl.isNotEmpty) {
          setDynamicFavicon(normalizeUrl(activeLogoUrl));
        }

        if (activeColorHex.isNotEmpty) {
          final parsedColor = _parseColor(activeColorHex);
          if (parsedColor != null) {
            ref.read(appConfigProvider.notifier).state = AppConfig(
              flavor: currentConfig.flavor,
              appName: currentConfig.appName,
              initialRoute: currentConfig.initialRoute,
              primaryColor: parsedColor,
            );
          }
        }
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Falha ao salvar configurações de marca: $e';
      });
    } finally {
      setState(() {
        _isSaving = false;
      });
    }
  }

  Color? _parseColor(String hexString) {
    try {
      String formatted = hexString.replaceAll('#', '').trim();
      if (formatted.length == 6) {
        formatted = 'FF$formatted';
      }
      if (formatted.length == 8) {
        final intValue = int.tryParse('0x$formatted');
        if (intValue != null) {
          return Color(intValue);
        }
      }
    } catch (e) {
      debugPrint('Erro ao parsear cor hex: $hexString ($e)');
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final String productName = widget.productData?['name'] ?? 'Produto';
    final Color color = widget.productData?['color'] ?? Colors.blueAccent;
    final IconData icon = widget.productData?['icon'] ?? Icons.apps;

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
              'Personalizar Marca - $productName',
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
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: surfaceColor.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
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
                          const SizedBox(height: 20),
                          _buildColorField(
                            controller: _primaryColorController,
                            label: 'Cor Primária do Aplicativo',
                            hint: 'Ex: #00FF66',
                            accentColor: color,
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
                                      'SALVAR CONFIGURAÇÕES DO PRODUTO',
                                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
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
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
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
                  backgroundColor: accentColor.withValues(alpha: 0.12),
                  foregroundColor: accentColor,
                  side: BorderSide(color: accentColor.withValues(alpha: 0.3)),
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
        if (!isVideo)
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, val, child) {
              final url = val.text.trim();
              if (url.isEmpty) return const SizedBox.shrink();

              return Padding(
                padding: const EdgeInsets.only(top: 12.0),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF16161C).withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.05),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 64,
                          height: 64,
                          color: Colors.black26,
                          child: Image.network(
                            url,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) {
                              return const Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: Colors.white30,
                                  size: 24,
                                ),
                              );
                            },
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return const Center(
                                child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white30,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Visualização do Logo',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              url,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white30,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  void _openColorPicker({
    required BuildContext context,
    required TextEditingController controller,
    required Color accentColor,
  }) {
    Color pickerColor = _parseColor(controller.text.trim()) ?? accentColor;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Dialog(
              backgroundColor: const Color(0xFF1A1A2E),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Selecionar Cor',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    ColorPicker(
                      pickerColor: pickerColor,
                      onColorChanged: (c) {
                        setDialogState(() => pickerColor = c);
                      },
                      enableAlpha: false,
                      displayThumbColor: true,
                      labelTypes: const [],
                      pickerAreaHeightPercent: 0.7,
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: pickerColor,
                              foregroundColor: pickerColor.computeLuminance() > 0.5 ? Colors.black : Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () {
                              final hex = '#${(pickerColor.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
                              controller.text = hex;
                              Navigator.of(ctx).pop();
                            },
                            child: const Text('Aplicar', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildColorField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required Color accentColor,
  }) {
    // Paleta de cores predefinidas comuns
    const List<Color> presetColors = [
      Color(0xFF00FF65), Color(0xFF00BFFF), Color(0xFFFF6B35),
      Color(0xFFFF3CAC), Color(0xFF784BA0), Color(0xFF2B86C5),
      Color(0xFFFFD700), Color(0xFF00E5FF), Color(0xFFFF4500),
      Color(0xFF7CFC00), Color(0xFFFF69B4), Color(0xFFADFF2F),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: textPrimary, fontSize: 14, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        // Grade de cores rápidas
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ...presetColors.map((c) {
              return ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, val, _) {
                  final currentColor = _parseColor(val.text.trim());
                  final isSelected = currentColor != null &&
                      currentColor.toARGB32() == c.toARGB32();
                  return GestureDetector(
                    onTap: () {
                      controller.text = '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected ? Colors.white : Colors.white24,
                          width: isSelected ? 3 : 1.5,
                        ),
                        boxShadow: isSelected
                            ? [BoxShadow(color: c.withValues(alpha: 0.6), blurRadius: 10, spreadRadius: 2)]
                            : null,
                      ),
                      child: isSelected
                          ? const Icon(Icons.check, color: Colors.white, size: 18)
                          : null,
                    ),
                  );
                },
              );
            }),
            // Bотão para abrir o picker completo
            GestureDetector(
              onTap: () => _openColorPicker(
                context: context,
                controller: controller,
                accentColor: accentColor,
              ),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24, width: 1.5),
                  gradient: const SweepGradient(
                    colors: [
                      Colors.red, Colors.yellow, Colors.green,
                      Colors.cyan, Colors.blue, Colors.purple, Colors.red,
                    ],
                  ),
                ),
                child: const Icon(Icons.add, color: Colors.white, size: 18),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Campo hex + preview + botão picker
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, child) {
            final previewColor = _parseColor(value.text.trim());

            return Row(
              children: [
                // Preview circle
                GestureDetector(
                  onTap: () => _openColorPicker(
                    context: context,
                    controller: controller,
                    accentColor: accentColor,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: previewColor ?? Colors.grey[800],
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: previewColor != null ? Colors.white54 : Colors.white24,
                        width: 2,
                      ),
                      boxShadow: previewColor != null
                          ? [BoxShadow(color: previewColor.withValues(alpha: 0.5), blurRadius: 10, spreadRadius: 1)]
                          : null,
                    ),
                    child: previewColor == null
                        ? const Icon(Icons.colorize, color: Colors.white38, size: 20)
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                // Campo hex editável
                Expanded(
                  child: TextField(
                    controller: controller,
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontFamily: 'monospace'),
                    decoration: InputDecoration(
                      hintText: hint,
                      hintStyle: const TextStyle(color: Colors.white30),
                      prefixIcon: const Icon(Icons.tag, color: Colors.white38, size: 18),
                      filled: true,
                      fillColor: const Color(0xFF0B0C10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                          color: previewColor ?? accentColor,
                          width: 1.5,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                // Botão picker completo
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => _openColorPicker(
                      context: context,
                      controller: controller,
                      accentColor: accentColor,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: (previewColor ?? accentColor).withValues(alpha: 0.15),
                      foregroundColor: previewColor ?? accentColor,
                      side: BorderSide(color: (previewColor ?? accentColor).withValues(alpha: 0.4)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.palette, size: 18),
                        SizedBox(width: 6),
                        Text('Abrir', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
