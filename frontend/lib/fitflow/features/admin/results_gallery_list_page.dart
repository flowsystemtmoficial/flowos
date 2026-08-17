import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';

class ResultsGalleryListPage extends ConsumerStatefulWidget {
  const ResultsGalleryListPage({super.key});

  @override
  ConsumerState<ResultsGalleryListPage> createState() => _ResultsGalleryListPageState();
}

class _ResultsGalleryListPageState extends ConsumerState<ResultsGalleryListPage> {
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUploadingPhoto = false;
  String? _error;

  String _galleryTitle = '';
  String _gallerySubtitle = '';
  bool _showAchievements = true;
  List<Map<String, String>> _achievements = [];
  List<Map<String, String>> _galleryItems = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final ctRes = await client.query('cts:getMyCT', {'token': token});

      if (mounted) {
        setState(() {
          if (ctRes != null && ctRes['gallery'] != null) {
            final gallery = ctRes['gallery'];
            _galleryTitle = (gallery['title'] ?? '').toString();
            _gallerySubtitle = (gallery['subtitle'] ?? '').toString();
            _showAchievements = gallery['showAchievements'] == true;

            final achList = gallery['achievements'] as List<dynamic>? ?? [];
            _achievements = achList
                .map((a) => {
                      'value': (a['value'] ?? '').toString(),
                      'label': (a['label'] ?? '').toString(),
                    })
                .toList();

            final itemsList = gallery['items'] as List<dynamic>? ?? [];
            _galleryItems = itemsList
                .map((item) => {
                      'image': (item['image'] ?? '').toString(),
                      'span': (item['span'] ?? '').toString(),
                      'alt': (item['alt'] ?? '').toString(),
                    })
                .toList();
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

  Future<void> _pickAndUploadPhoto() async {
    final authProvider = ref.read(authNotifierProvider.notifier);
    final picker = ImagePicker();
    final List<XFile> files = await picker.pickMultiImage(
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 85,
    );
    if (files.isEmpty) return;

    setState(() {
      _isUploadingPhoto = true;
    });

    try {
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      for (final file in files) {
        final postUrl = await client.mutation('auth:generateUploadUrl', {'token': token});
        final bytes = await file.readAsBytes();
        final uploadResponse = await http.post(
          Uri.parse(postUrl),
          headers: {'Content-Type': 'image/jpeg'},
          body: bytes,
        );

        if (uploadResponse.statusCode != 200) throw Exception('Erro ao enviar imagem.');

        final responseData = jsonDecode(uploadResponse.body);
        final storageId = responseData['storageId'] as String;
        final fileUrl = await client.query('files:getUrl', {'storageId': storageId}, true);

        if (mounted) {
          setState(() {
            _galleryItems.add({'image': fileUrl, 'span': '', 'alt': ''});
          });
        }
      }

      if (mounted) {
        setState(() {
          _isUploadingPhoto = false;
        });
        _saveGallery(showMessage: false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploadingPhoto = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro no upload: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    }
  }

  void _removePhoto(int index) {
    setState(() {
      _galleryItems.removeAt(index);
    });
    _saveGallery(showMessage: false);
  }

  void _addAchievement() {
    final valueController = TextEditingController();
    final labelController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF161616),
        title: const Text(
          'Nova Conquista',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: valueController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: _inputDecoration('Valor Destaque (ex: 10+, 500)'),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Valor é obrigatório'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: labelController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration:
                    _inputDecoration('Legenda (ex: Campeonatos, Alunos)'),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Legenda é obrigatória'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => context.pop(),
            child: const Text('Cancelar',
                style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                setState(() {
                  _achievements.add({
                    'value': valueController.text.trim(),
                    'label': labelController.text.trim(),
                  });
                });
                context.pop();
                _saveGallery(showMessage: false);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF00F0FF),
            ),
            child: const Text(
              'Adicionar',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _removeAchievement(int index) {
    setState(() {
      _achievements.removeAt(index);
    });
    _saveGallery(showMessage: false);
  }

  Future<void> _saveGallery({bool showMessage = true}) async {
    setState(() {
      _isSaving = true;
    });

    final scaffoldMessenger = ScaffoldMessenger.of(context);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final galleryPayload = {
        'title': _galleryTitle,
        'subtitle': _gallerySubtitle,
        'showAchievements': _showAchievements,
        'achievements': _achievements,
        'items': _galleryItems,
      };

      await client.mutation('cts:updateGallery', {
        'token': token,
        'gallery': galleryPayload,
      });

      if (mounted) {
        setState(() {
          _isSaving = false;
        });
        if (showMessage) {
          scaffoldMessenger.showSnackBar(const SnackBar(content: Text('Resultados salvos com sucesso!')));
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
        scaffoldMessenger.showSnackBar(
          SnackBar(
            content: Text(
              'Erro ao salvar: ${e.toString().replaceAll('Exception: ', '')}',
            ),
          ),
        );
      }
    }
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white54, fontSize: 12),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.02),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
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
              decoration: const BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(
                    color: Color(0xFF1F2937),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          'Galeria e Conquistas',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          if (_isSaving)
            const Padding(
              padding: EdgeInsets.only(right: 16.0),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                  ),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.refresh, color: Colors.white70),
              onPressed: _loadData,
            ),
        ],
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: _isLoading
              ? const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00F0FF)),
                  ),
                )
              : _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                  : SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SwitchListTile(
                            value: _showAchievements,
                            title: const Text(
                              'Exibir Conquistas no Site',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: const Text(
                              'Destaques numéricos como número de alunos ou medalhas',
                              style: TextStyle(color: Colors.white30, fontSize: 11),
                            ),
                            onChanged: (val) {
                              setState(() => _showAchievements = val);
                              _saveGallery(showMessage: false);
                            },
                            activeThumbColor: const Color(0xFF00F0FF),
                            activeTrackColor: const Color(0xFF00F0FF).withValues(alpha: 0.3),
                            inactiveThumbColor: Colors.white30,
                            inactiveTrackColor: Colors.white10,
                            contentPadding: EdgeInsets.zero,
                          ),
                          const SizedBox(height: 12),
                          if (_showAchievements) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'CONQUISTAS CADASTRADAS',
                                  style: TextStyle(
                                    color: Colors.white54,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.add_circle_outline,
                                    color: Color(0xFF00F0FF),
                                    size: 20,
                                  ),
                                  onPressed: _addAchievement,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            if (_achievements.isEmpty)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(vertical: 24),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.03),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.08),
                                      ),
                                    ),
                                    child: const Center(
                                      child: Text(
                                        'Nenhuma conquista cadastrada. Adicione uma.',
                                        style: TextStyle(color: Colors.white38, fontSize: 12),
                                      ),
                                    ),
                                  ),
                                ),
                              )
                            else
                              ListView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _achievements.length,
                                itemBuilder: (context, index) {
                                  final ach = _achievements[index];
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(16),
                                      child: BackdropFilter(
                                        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(alpha: 0.03),
                                            borderRadius: BorderRadius.circular(16),
                                            border: Border.all(
                                              color: Colors.white.withValues(alpha: 0.08),
                                            ),
                                          ),
                                          child: Material(color: Colors.transparent, child: ListTile(
                                            title: Text(
                                              ach['value'] ?? '',
                                              style: const TextStyle(
                                                color: Color(0xFF00F0FF),
                                                fontWeight: FontWeight.bold,
                                                fontSize: 15,
                                              ),
                                            ),
                                            subtitle: Text(
                                              ach['label'] ?? '',
                                              style: const TextStyle(
                                                color: Colors.white70,
                                                fontSize: 12,
                                              ),
                                            ),
                                            trailing: IconButton(
                                              icon: const Icon(
                                                Icons.remove_circle_outline,
                                                color: Colors.redAccent,
                                                size: 20,
                                              ),
                                              onPressed: () => _removeAchievement(index),
                                            ),
                                          )),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            const SizedBox(height: 28),
                          ],
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'GALERIA DE IMAGENS',
                                style: TextStyle(
                                  color: Colors.white54,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.add_photo_alternate_outlined,
                                  color: Color(0xFF00F0FF),
                                  size: 20,
                                ),
                                onPressed: _isUploadingPhoto ? null : _pickAndUploadPhoto,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (_isUploadingPhoto) ...[
                            const LinearProgressIndicator(
                              color: Color(0xFF00F0FF),
                              backgroundColor: Colors.white10,
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (_galleryItems.isEmpty)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 40),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.03),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.08),
                                    ),
                                  ),
                                  child: const Column(
                                    children: [
                                      Icon(
                                        Icons.photo_library_outlined,
                                        color: Colors.white30,
                                        size: 36,
                                      ),
                                      SizedBox(height: 12),
                                      Text(
                                        'Nenhuma foto na galeria',
                                        style: TextStyle(color: Colors.white38, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          else
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                              ),
                              itemCount: _galleryItems.length,
                              itemBuilder: (context, index) {
                                final imageUrl = _galleryItems[index]['image']!;
                                return Stack(
                                  children: [
                                    Positioned.fill(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: Image.network(
                                          imageUrl,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: 4,
                                      right: 4,
                                      child: GestureDetector(
                                        onTap: () => _removePhoto(index),
                                        child: Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: const BoxDecoration(
                                            color: Colors.black54,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const Icon(
                                            Icons.delete,
                                            color: Colors.redAccent,
                                            size: 14,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          const SizedBox(height: 40),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }
}
