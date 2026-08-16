import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/convex_client.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/theme/flow_theme.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/widgets/flow_header.dart';
import '../../../core/utils/url_helper.dart';

class FlowOSImageLibraryScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;

  const FlowOSImageLibraryScreen({
    super.key,
    required this.productId,
    this.productData,
  });

  @override
  ConsumerState<FlowOSImageLibraryScreen> createState() => _FlowOSImageLibraryScreenState();
}

class _FlowOSImageLibraryScreenState extends ConsumerState<FlowOSImageLibraryScreen> {
  final ImagePicker _picker = ImagePicker();
  List<dynamic> _images = [];
  bool _isLoading = true;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _loadImages();
  }

  Future<void> _loadImages() async {
    setState(() => _isLoading = true);
    try {
      final convex = ref.read(convexClientProvider);
      final response = await convex.query('api:getLibraryImages', {});
      if (response != null) {
        setState(() {
          _images = response as List<dynamic>;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao carregar imagens: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _addImage() async {
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
      if (image == null) return;

      setState(() => _isUploading = true);

      final token = ref.read(authTokenProvider) ?? '';
      final fileBytes = await image.readAsBytes();
      
      // 1. Upload físico do arquivo para a VPS
      final fileUrl = await ref.read(authServiceProvider).uploadFile(
        token: token,
        fileBytes: fileBytes,
        filename: image.name,
      );

      // 2. Salva a URL no simulador Convex/Postgres
      final convex = ref.read(convexClientProvider);
      await convex.mutation('api:createLibraryImage', {
        'url': fileUrl,
        'name': image.name,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Imagem adicionada com sucesso!'),
            backgroundColor: Color(0xFF00C896),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      _loadImages();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao adicionar imagem: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  Future<void> _deleteImage(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF13131A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Excluir Imagem', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Tem certeza que deseja remover esta imagem da biblioteca? Os serviços que a utilizam não serão afetados, mas ela não estará mais disponível para novas seleções.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Excluir', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('api:deleteLibraryImage', {'id': id});

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Imagem removida com sucesso!'),
            backgroundColor: Color(0xFF00C896),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      _loadImages();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao excluir imagem: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color prodColor = widget.productData?['color'] ?? Colors.purpleAccent;

    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: FlowHeader(
          title: 'BIBLIOTECA DE IMAGENS',
          icon: Icons.image_search_rounded,
          automaticallyImplyLeading: true,
          centerTitle: true,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => context.pop(),
          ),
          actions: [
            if (!_isLoading && !_isUploading)
              IconButton(
                icon: Icon(Icons.add_a_photo_outlined, color: prodColor),
                onPressed: _addImage,
                tooltip: 'Adicionar Imagem',
              ),
          ],
        ),
        body: SafeArea(
          child: Stack(
            children: [
              if (_isLoading)
                const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                )
              else if (_images.isEmpty)
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.image_not_supported_outlined, color: Colors.white30, size: 64),
                      const SizedBox(height: 16),
                      Text(
                        'Nenhuma imagem cadastrada.',
                        style: GoogleFonts.inter(color: Colors.white54, fontSize: 16),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: _addImage,
                        icon: const Icon(Icons.add, color: Colors.black),
                        label: const Text('Adicionar Primeira Foto', style: TextStyle(color: Colors.black)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: prodColor,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        ),
                      ),
                    ],
                  ),
                )
              else
                GridView.builder(
                  padding: const EdgeInsets.all(24),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.0,
                  ),
                  itemCount: _images.length,
                  itemBuilder: (context, index) {
                    final img = _images[index];
                    final imgUrl = img['url'] as String;
                    final imgId = img['_id'] as String;

                    return ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF16161C).withValues(alpha: 0.85),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                            width: 1.0,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.network(
                              normalizeUrl(imgUrl),
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => Container(
                                color: Colors.white10,
                                child: const Icon(Icons.broken_image, color: Colors.white30),
                              ),
                            ),
                            // Botão de exclusão no canto superior direito
                            Positioned(
                              top: 8,
                              right: 8,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                                  child: Container(
                                    color: Colors.black.withValues(alpha: 0.5),
                                    child: IconButton(
                                      constraints: const BoxConstraints(
                                        minWidth: 36,
                                        minHeight: 36,
                                      ),
                                      padding: EdgeInsets.zero,
                                      icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                                      onPressed: () => _deleteImage(imgId),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              if (_isUploading)
                Container(
                  color: Colors.black54,
                  child: Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                        child: Container(
                          padding: const EdgeInsets.all(32),
                          decoration: BoxDecoration(
                            color: const Color(0xFF16161C).withValues(alpha: 0.8),
                            border: Border.all(color: prodColor.withValues(alpha: 0.2)),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(color: prodColor),
                              const SizedBox(height: 20),
                              Text(
                                'Enviando imagem...',
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
