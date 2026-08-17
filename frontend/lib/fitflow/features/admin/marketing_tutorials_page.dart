import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import 'package:go_router/go_router.dart';

class MarketingTutorialsPage extends ConsumerStatefulWidget {
  const MarketingTutorialsPage({super.key});

  @override
  ConsumerState<MarketingTutorialsPage> createState() => _MarketingTutorialsPageState();
}

class _MarketingTutorialsPageState extends ConsumerState<MarketingTutorialsPage> {
  bool _isLoading = true;
  String? _error;
  List<dynamic> _tutorials = [];

  @override
  void initState() {
    super.initState();
    _loadTutorials();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _loadTutorials() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final list = await client.query('tutorials:listAdmin', {'token': token});
      
      if (mounted) {
        setState(() {
          _tutorials = list as List<dynamic>? ?? [];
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

  Future<void> _toggleActive(Map<String, dynamic> tutorial) async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final currentActive = tutorial['active'] as bool? ?? false;
      
      await client.mutation('tutorials:upsert', {
        'token': token,
        'id': tutorial['_id'],
        'title': tutorial['title'],
        'description': tutorial['description'],
        'sourceType': tutorial['sourceType'],
        'youtubeInput': tutorial['youtubeVideoId'] ?? tutorial['youtubeInput'],
        'videoStorageId': tutorial['videoStorageId'],
        'sortOrder': tutorial['sortOrder'],
        'active': !currentActive,
      });

      await _loadTutorials();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao atualizar status: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    }
  }

  Future<void> _deleteTutorial(String id) async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('tutorials:remove', {
        'token': token,
        'id': id,
      });

      await _loadTutorials();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tutorial removido.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao deletar: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    }
  }

  void _showTutorialForm([Map<String, dynamic>? tutorial]) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => TutorialFormDialog(
        tutorial: tutorial,
        onSaved: () {
          _loadTutorials();
        },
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
        title: const Text('Tutoriais de Autoatendimento', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: AnimatedBackground(
        child: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation(Color(0xFFFF6D00))))
              : _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                  : _tutorials.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.video_library_outlined, size: 48, color: Colors.white24),
                              const SizedBox(height: 16),
                              const Text('Nenhum tutorial cadastrado', style: TextStyle(color: Colors.white38, fontSize: 14)),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: () => _showTutorialForm(),
                                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6D00)),
                                child: const Text('Cadastrar Primeiro', style: TextStyle(color: Colors.white)),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
                          itemCount: _tutorials.length,
                          itemBuilder: (context, index) {
                            final t = _tutorials[index];
                            final isYoutube = t['sourceType'] == 'youtube';
                            final isActive = t['active'] as bool? ?? false;
                            
                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(24),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(sigmaX: 12.0, sigmaY: 12.0),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.03),
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.08),
                                        width: 1.0,
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(16.0),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 48,
                                            height: 48,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: (isYoutube ? Colors.redAccent : Colors.purpleAccent).withValues(alpha: 0.3),
                                                width: 2.0,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: (isYoutube ? Colors.redAccent : Colors.purpleAccent).withValues(alpha: 0.15),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ],
                                            ),
                                            child: CircleAvatar(
                                              backgroundColor: (isYoutube ? Colors.redAccent : Colors.purpleAccent).withValues(alpha: 0.1),
                                              child: Icon(
                                                isYoutube ? Icons.play_arrow_rounded : Icons.cloud_upload_outlined,
                                                color: isYoutube ? Colors.redAccent : Colors.purpleAccent,
                                                size: 22,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 16),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                  t['title'] ?? 'Tutorial',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14,
                                                  ),
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                                const SizedBox(height: 4),
                                                Text(
                                                  t['description'] ?? (isYoutube ? 'Vídeo do YouTube' : 'Vídeo próprio'),
                                                  style: const TextStyle(
                                                    color: Colors.white54,
                                                    fontSize: 11,
                                                  ),
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Transform.scale(
                                                scale: 0.8,
                                                child: Switch(
                                                  value: isActive,
                                                  onChanged: (_) => _toggleActive(t),
                                                  activeThumbColor: const Color(0xFFFF6D00),
                                                  activeTrackColor: const Color(0xFFFF6D00).withValues(alpha: 0.3),
                                                  inactiveThumbColor: Colors.white30,
                                                  inactiveTrackColor: Colors.white10,
                                                ),
                                              ),
                                              IconButton(
                                                icon: const Icon(Icons.edit_rounded, color: Colors.white54, size: 20),
                                                onPressed: () => _showTutorialForm(t),
                                                padding: EdgeInsets.zero,
                                                constraints: const BoxConstraints(),
                                              ),
                                              const SizedBox(width: 8),
                                              IconButton(
                                                icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                                                onPressed: () {
                                                  showDialog(
                                                    context: context,
                                                    builder: (context) => AlertDialog(
                                                      backgroundColor: const Color(0xFF161616),
                                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                                      title: const Text('Excluir Tutorial', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                                                      content: const Text('Tem certeza que deseja excluir este tutorial?', style: TextStyle(color: Colors.white70, fontSize: 13)),
                                                      actions: [
                                                        TextButton(
                                                          onPressed: () => context.pop(),
                                                          child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
                                                        ),
                                                        ElevatedButton(
                                                          onPressed: () {
                                                            context.pop();
                                                            _deleteTutorial(t['_id']);
                                                          },
                                                          style: ElevatedButton.styleFrom(
                                                            backgroundColor: Colors.redAccent,
                                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                                          ),
                                                          child: const Text('Excluir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                                        ),
                                                      ],
                                                    ),
                                                  );
                                                },
                                                padding: EdgeInsets.zero,
                                                constraints: const BoxConstraints(),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
        ),
      ),
    );
  }

}

class TutorialFormDialog extends ConsumerStatefulWidget {
  final Map<String, dynamic>? tutorial;
  final VoidCallback onSaved;

  const TutorialFormDialog({super.key, this.tutorial, required this.onSaved});

  @override
  ConsumerState<TutorialFormDialog> createState() => _TutorialFormDialogState();
}

class _TutorialFormDialogState extends ConsumerState<TutorialFormDialog> {
  final _formKey = GlobalKey<FormState>();
  
  bool _isSaving = false;
  bool _isUploadingVideo = false;
  String _sourceType = 'youtube';
  
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _youtubeInputController = TextEditingController();
  final _sortOrderController = TextEditingController();
  
  String? _videoStorageId;
  bool _active = true;

  @override
  void initState() {
    super.initState();
    if (widget.tutorial != null) {
      final t = widget.tutorial!;
      _titleController.text = t['title'] ?? '';
      _descriptionController.text = t['description'] ?? '';
      _sourceType = t['sourceType'] ?? 'youtube';
      _youtubeInputController.text = t['youtubeVideoId'] ?? '';
      _videoStorageId = t['videoStorageId'];
      _active = t['active'] as bool? ?? true;
      _sortOrderController.text = t['sortOrder']?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _youtubeInputController.dispose();
    _sortOrderController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadVideo() async {
    final authProvider = ref.read(authNotifierProvider.notifier);
    final picker = ImagePicker();
    final XFile? file = await picker.pickVideo(source: ImageSource.gallery);
    if (file == null) return;

    setState(() {
      _isUploadingVideo = true;
    });

    try {
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      // 1. Generate upload URL
      final postUrl = await client.mutation('auth:generateUploadUrl', {'token': token});

      // 2. Upload video bytes
      final bytes = await file.readAsBytes();
      final uploadResponse = await http.post(
        Uri.parse(postUrl),
        headers: {
          'Content-Type': 'video/mp4',
        },
        body: bytes,
      );

      if (uploadResponse.statusCode != 200) {
        throw Exception('Erro ao enviar vídeo.');
      }

      final responseData = jsonDecode(uploadResponse.body);
      final storageId = responseData['storageId'] as String;

      if (mounted) {
        setState(() {
          _videoStorageId = storageId;
          _isUploadingVideo = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vídeo enviado com sucesso!')));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploadingVideo = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro no upload: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    
    if (_sourceType == 'upload' && _videoStorageId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor, faça upload de um arquivo de vídeo.')),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    final navigator = Navigator.of(context);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('tutorials:upsert', {
        'token': token,
        'id': widget.tutorial?['_id'],
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'sourceType': _sourceType,
        'youtubeInput': _sourceType == 'youtube' ? _youtubeInputController.text.trim() : null,
        'videoStorageId': _sourceType == 'upload' ? _videoStorageId : null,
        'sortOrder': _sortOrderController.text.isNotEmpty ? int.tryParse(_sortOrderController.text) : null,
        'active': _active,
      });

      widget.onSaved();
      context.pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar: ${e.toString().replaceAll('Exception: ', '')}')),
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
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFFF6D00), width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF161616),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        widget.tutorial == null ? 'Novo Tutorial' : 'Editar Tutorial',
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titleController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: _inputDecoration('Título'),
                validator: (value) => value == null || value.trim().isEmpty ? 'Título é obrigatório' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: _inputDecoration('Descrição (opcional)'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _sortOrderController,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                keyboardType: TextInputType.number,
                decoration: _inputDecoration('Ordem de Exibição (opcional)'),
              ),
              const SizedBox(height: 16),
              
              // Source selection
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('YouTube')),
                      selected: _sourceType == 'youtube',
                      selectedColor: const Color(0xFFFF6D00).withValues(alpha: 0.2),
                      backgroundColor: Colors.white.withValues(alpha: 0.02),
                      labelStyle: TextStyle(color: _sourceType == 'youtube' ? const Color(0xFFFF6D00) : Colors.white54, fontSize: 12, fontWeight: FontWeight.bold),
                      onSelected: (val) {
                        if (val) setState(() => _sourceType = 'youtube');
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Upload')),
                      selected: _sourceType == 'upload',
                      selectedColor: const Color(0xFFFF6D00).withValues(alpha: 0.2),
                      backgroundColor: Colors.white.withValues(alpha: 0.02),
                      labelStyle: TextStyle(color: _sourceType == 'upload' ? const Color(0xFFFF6D00) : Colors.white54, fontSize: 12, fontWeight: FontWeight.bold),
                      onSelected: (val) {
                        if (val) setState(() => _sourceType = 'upload');
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (_sourceType == 'youtube')
                TextFormField(
                  controller: _youtubeInputController,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: _inputDecoration('URL ou ID do vídeo do YouTube'),
                  validator: (value) {
                    if (_sourceType == 'youtube' && (value == null || value.trim().isEmpty)) {
                      return 'Informe o link ou ID do YouTube';
                    }
                    return null;
                  },
                )
              else
                InkWell(
                  onTap: _isUploadingVideo ? null : _pickAndUploadVideo,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.02),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _videoStorageId != null ? Icons.check_circle : Icons.video_call,
                          color: _videoStorageId != null ? Colors.greenAccent : const Color(0xFFFF6D00),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _isUploadingVideo
                                ? 'Enviando...'
                                : _videoStorageId != null
                                    ? 'Vídeo selecionado'
                                    : 'Selecionar arquivo de vídeo',
                            style: const TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              
              const SizedBox(height: 12),
              
              // Active Switch
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Ativo no Autoatendimento', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  Switch(
                    value: _active,
                    onChanged: (val) => setState(() => _active = val),
                    activeThumbColor: const Color(0xFFFF6D00),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => context.pop(),
          child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
        ),
        ElevatedButton(
          onPressed: _isSaving || _isUploadingVideo ? null : _save,
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6D00)),
          child: _isSaving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Salvar', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}
