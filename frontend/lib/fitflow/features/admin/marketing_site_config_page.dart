import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';

class MarketingSiteConfigPage extends ConsumerStatefulWidget {
  const MarketingSiteConfigPage({super.key});

  @override
  ConsumerState<MarketingSiteConfigPage> createState() => _MarketingSiteConfigPageState();
}

class _MarketingSiteConfigPageState extends ConsumerState<MarketingSiteConfigPage> {
  final _formKey = GlobalKey<FormState>();
  
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUploading = false;
  String? _error;

  Map<String, dynamic>? _ct;
  
  final _taglineController = TextEditingController();
  final _titleController = TextEditingController();
  final _subtitleController = TextEditingController();

  String? _backgroundImageUrl;
  String? _backgroundImageId;

  @override
  void initState() {
    super.initState();
    _loadCTData();
  }

  @override
  void dispose() {
    _taglineController.dispose();
    _titleController.dispose();
    _subtitleController.dispose();
    super.dispose();
  }

  Future<void> _loadCTData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final ctData = await client.query('cts:getMyCT', {'token': token});
      final landingPageData = await client.query('cts:getMyCTLandingPage', {'token': token});
      
      if (mounted) {
        setState(() {
          _ct = ctData;
          
          if (_ct != null && landingPageData != null) {
            _ct!['landingPage'] = landingPageData['landingPage'];
          }
          
          final landingPage = _ct?['landingPage'] as Map<String, dynamic>?;
          final hero = landingPage?['hero'] as Map<String, dynamic>?;
          
          if (hero != null) {
            _taglineController.text = hero['tagline'] ?? '';
            _titleController.text = hero['title'] ?? '';
            _subtitleController.text = hero['subtitle'] ?? '';
            _backgroundImageUrl = hero['backgroundImage'];
            _backgroundImageId = hero['backgroundImageId'];
          }
          
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _pickAndUploadImage() async {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final authProvider = ref.read(authNotifierProvider.notifier);
    final ImagePicker picker = ImagePicker();

    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1920,
      maxHeight: 1080,
      imageQuality: 85,
    );

    if (image == null) return;

    setState(() {
      _isUploading = true;
    });

    try {
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      // 1. Generate upload URL
      final postUrl = await client.mutation('auth:generateUploadUrl', {'token': token});

      // 2. Upload photo bytes
      final bytes = await image.readAsBytes();
      final uploadResponse = await http.post(
        Uri.parse(postUrl),
        headers: {
          'Content-Type': 'image/jpeg',
        },
        body: bytes,
      );

      if (uploadResponse.statusCode != 200) {
        throw Exception('Erro ao enviar imagem ao servidor.');
      }

      final responseData = jsonDecode(uploadResponse.body);
      final storageId = responseData['storageId'] as String;

      // Get temporary display url
      final storageUrl = await client.query('files:getUrl', {'storageId': storageId}, true);

      if (mounted) {
        setState(() {
          _backgroundImageId = storageId;
          _backgroundImageUrl = storageUrl;
          _isUploading = false;
        });
        scaffoldMessenger.showSnackBar(
          const SnackBar(content: Text('Imagem enviada com sucesso! Lembre-se de salvar.')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
        scaffoldMessenger.showSnackBar(
          SnackBar(content: Text('Erro no upload: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    }
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
    });

    final scaffoldMessenger = ScaffoldMessenger.of(context);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      // Build updated landing page payload
      final currentLandingPage = Map<String, dynamic>.from(_ct?['landingPage'] ?? {});
      
      final heroPayload = {
        'tagline': _taglineController.text.trim(),
        'title': _titleController.text.trim(),
        'subtitle': _subtitleController.text.trim(),
        'backgroundImage': _backgroundImageUrl,
        'backgroundImageId': _backgroundImageId,
      };

      currentLandingPage['hero'] = heroPayload;

      // Update CT config
      await client.mutation('cts:updateCT', {
        'token': token,
        'landingPage': currentLandingPage,
      });

      if (mounted) {
        scaffoldMessenger.showSnackBar(
          const SnackBar(content: Text('Configurações salvas com sucesso!')),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
        scaffoldMessenger.showSnackBar(
          SnackBar(content: Text('Erro ao salvar: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    }
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white54, fontSize: 13),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.03),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFF00F0FF), width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text('Configurações', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        actions: [
          if (!_isLoading && _error == null)
            TextButton(
              onPressed: _isSaving ? null : _saveChanges,
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF00F0FF)),
                    )
                  : const Text('Salvar', style: TextStyle(color: Color(0xFF00F0FF), fontWeight: FontWeight.bold)),
            ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(Color(0xFF00F0FF))))
              : _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                  : Form(
                      key: _formKey,
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Cover photo / Hero background selector
                            const Text(
                              'IMAGEM DE DESTAQUE (HERO)',
                              style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                            ),
                            const SizedBox(height: 12),
                            GestureDetector(
                              onTap: _isUploading ? null : _pickAndUploadImage,
                              child: Container(
                                height: 180,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.03),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                                  image: _backgroundImageUrl != null
                                      ? DecorationImage(
                                          image: NetworkImage(_backgroundImageUrl!),
                                          fit: BoxFit.cover,
                                        )
                                      : null,
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    if (_backgroundImageUrl != null)
                                      Positioned.fill(
                                        child: Container(color: Colors.black45),
                                      ),
                                    if (_isUploading)
                                      const CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(Color(0xFF00F0FF)))
                                    else
                                      Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            _backgroundImageUrl != null ? Icons.change_circle_outlined : Icons.add_photo_alternate_outlined,
                                            color: const Color(0xFF00F0FF),
                                            size: 40,
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            _backgroundImageUrl != null ? 'Alterar Imagem de Fundo' : 'Enviar Imagem de Fundo',
                                            style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 28),

                            // Form fields
                            const Text(
                              'CONTEÚDO DE APRESENTAÇÃO',
                              style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                            ),
                            const SizedBox(height: 16),

                            // Tagline
                            TextFormField(
                              controller: _taglineController,
                              style: const TextStyle(color: Colors.white, fontSize: 14),
                              decoration: _inputDecoration('Tagline / Slogan Curto (ex: O Caminho da Vitória)'),
                            ),
                            const SizedBox(height: 16),

                            // Title
                            TextFormField(
                              controller: _titleController,
                              style: const TextStyle(color: Colors.white, fontSize: 14),
                              decoration: _inputDecoration('Título Principal (ex: Evolua Seu Jiu-Jitsu)'),
                              validator: (value) => value == null || value.isEmpty ? 'Título principal é obrigatório' : null,
                            ),
                            const SizedBox(height: 16),

                            // Subtitle
                            TextFormField(
                              controller: _subtitleController,
                              style: const TextStyle(color: Colors.white, fontSize: 14),
                              maxLines: 3,
                              decoration: _inputDecoration('Subtítulo descritivo'),
                            ),
                          ],
                        ),
                      ),
                    ),
        ),
      ),
    );
  }
}
