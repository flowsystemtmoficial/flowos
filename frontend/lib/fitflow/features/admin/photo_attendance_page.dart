import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/services/face_recognition_service.dart';
import 'package:go_router/go_router.dart';

class PhotoAttendancePage extends ConsumerStatefulWidget {
  final Map<String, dynamic> category;

  const PhotoAttendancePage({super.key, required this.category});

  @override
  ConsumerState<PhotoAttendancePage> createState() => _PhotoAttendancePageState();
}

class _PhotoAttendancePageState extends ConsumerState<PhotoAttendancePage> {
  late final FaceRecognitionEngine _engine;
  final ImagePicker _picker = ImagePicker();

  bool _isInitLoading = true;
  bool _isProcessing = false;
  String? _error;
  String _statusMessage = '';

  List<dynamic> _classStudents = []; // All students enrolled in this category
  List<dynamic> _recognitionStudents = []; // All CT students with face descriptors
  Map<String, dynamic> _biometricDatabase = {}; // Maps studentId -> faceDescriptors

  XFile? _selectedImage;
  Set<String> _presentStudentIds = {}; // Final set of checked student IDs

  @override
  void initState() {
    super.initState();
    _engine = FaceRecognitionEngine();
    _fetchData();
  }

  @override
  void dispose() {
    _engine.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
    setState(() {
      _isInitLoading = true;
      _error = null;
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      final categoryId = widget.category['_id'];

      // 1. Fetch class students
      final classStuds = await client.query('students:listByCategory', {
        'token': token,
        'categoryId': categoryId,
      });

      // 2. Fetch all students with Face IDs in the CT
      final recognitionStuds = await client.query('attendance_admin:getStudentsForPhotoRecognition', {
        'token': token,
      });

      final Map<String, dynamic> bioDb = {};
      if (recognitionStuds != null) {
        for (var s in recognitionStuds) {
          bioDb[s['_id']] = s['faceDescriptors'];
        }
      }

      setState(() {
        _classStudents = classStuds ?? [];
        _recognitionStudents = recognitionStuds ?? [];
        _biometricDatabase = bioDb;
        _isInitLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isInitLoading = false;
      });
    }
  }

  Future<void> _pickAndProcessImage(ImageSource source) async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: source,
        maxWidth: 2400,
        maxHeight: 2400,
        imageQuality: 85,
      );

      if (photo == null) return;

      setState(() {
        _selectedImage = photo;
        _isProcessing = true;
        _statusMessage = 'Detectando e comparando rostos na foto...';
      });

      // Read image and encode to base64
      final bytes = await photo.readAsBytes();
      final base64Image = base64Encode(bytes);

      // Filter recognition students to only those enrolled in this specific class
      final classStudentIds = Set<String>.from(_classStudents.map((s) => s['_id'].toString()));
      final List<Map<String, dynamic>> targetStudents = [];

      for (var s in _recognitionStudents) {
        final id = s['_id'].toString();
        if (classStudentIds.contains(id)) {
          targetStudents.add({
            '_id': id,
            'faceDescriptors': s['faceDescriptors'],
          });
        }
      }

      if (targetStudents.isEmpty) {
        throw Exception('Nenhum aluno desta turma possui biometria cadastrada. Use a chamada manual.');
      }

      // Run match in WebView
      final matchedIds = await _engine.matchAttendanceFromPhoto(base64Image, targetStudents);

      setState(() {
        _presentStudentIds = Set<String>.from(matchedIds);
        _isProcessing = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${matchedIds.length} alunos reconhecidos automaticamente!'),
            backgroundColor: Colors.greenAccent.shade700,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });

      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: const Color(0xFF16162A),
            title: const Text('Erro na Análise', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            content: Text(
              e.toString().replaceAll('Exception: ', ''),
              style: const TextStyle(color: Colors.white70),
            ),
            actions: [
              TextButton(
                onPressed: () => context.pop(),
                child: const Text('OK', style: TextStyle(color: Color(0xFFFF6D00))),
              ),
            ],
          ),
        );
      }
    }
  }

  Future<void> _submitAttendance() async {
    setState(() {
      _isProcessing = true;
      _statusMessage = 'Registrando presença da chamada...';
    });

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('attendance_admin:registerAttendanceFromPhoto', {
        'token': token,
        'studentIds': _presentStudentIds.toList(),
      });

      setState(() {
        _isProcessing = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Chamada registrada com sucesso!'),
            backgroundColor: Colors.greenAccent.shade700,
          ),
        );
        context.pop();
      }
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao registrar presença: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final catName = widget.category['name'] ?? 'Turma';
    final catTime = widget.category['time'] ?? 'Sem Horário';

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F1E),
      appBar: AppBar(
        backgroundColor: const Color(0xFF16162A),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(catName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            Text('Chamada por Foto • $catTime', style: const TextStyle(color: Colors.white54, fontSize: 11)),
          ],
        ),
        elevation: 0,
      ),
      body: Stack(
        children: [
          // Invisible WebView
          SizedBox(
            width: 1,
            height: 1,
            child: WebViewWidget(controller: _engine.controller),
          ),

          _isInitLoading
              ? const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
                  ),
                )
              : _error != null
                  ? Center(child: Text(_error!, style: const TextStyle(color: Colors.redAccent)))
                  : _buildMainContent(),

          // Processing Overlay
          if (_isProcessing)
            Container(
              color: Colors.black.withValues(alpha: 0.85),
              child: Center(
                child: Card(
                  color: const Color(0xFF16162A),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                  ),
                  margin: const EdgeInsets.symmetric(horizontal: 40),
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          _statusMessage,
                          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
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

  Widget _buildMainContent() {
    if (_selectedImage == null) {
      return _buildUploadStep();
    } else {
      return _buildAttendanceListStep();
    }
  }

  Widget _buildUploadStep() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: const Color(0xFF16162A),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.face_retouching_natural,
                  size: 80,
                  color: Color(0xFFFF6D00),
                ),
                SizedBox(height: 24),
                Text(
                  'Como funciona?',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 12),
                Text(
                  'Tire uma foto de grupo dos alunos presentes na aula. O sistema irá detectar os rostos e comparar com o cadastro de cada um automaticamente.',
                  style: TextStyle(color: Colors.white54, fontSize: 13, height: 1.5),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 48),
          ValueListenableBuilder<bool>(
            valueListenable: _engine.isModelLoaded,
            builder: (context, loaded, child) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6D00),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: loaded ? () => _pickAndProcessImage(ImageSource.camera) : null,
                    icon: const Icon(Icons.camera_alt, color: Colors.white),
                    label: Text(
                      loaded ? 'Tirar Foto da Turma' : 'Carregando Modelos AI...',
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: loaded ? () => _pickAndProcessImage(ImageSource.gallery) : null,
                    icon: const Icon(Icons.photo_library, color: Colors.white70),
                    label: const Text(
                      'Escolher da Galeria',
                      style: TextStyle(color: Colors.white70, fontSize: 15, fontWeight: FontWeight.bold),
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

  Widget _buildAttendanceListStep() {
    return Column(
      children: [
        // Small image preview banner
        Container(
          height: 120,
          width: double.infinity,
          decoration: BoxDecoration(
            image: DecorationImage(
              image: kIsWeb
                  ? NetworkImage(_selectedImage!.path)
                  : FileImage(File(_selectedImage!.path)) as ImageProvider,
              fit: BoxFit.cover,
            ),
          ),
          child: Container(
            color: Colors.black.withValues(alpha: 0.5),
            alignment: Alignment.bottomRight,
            padding: const EdgeInsets.all(12),
            child: TextButton.icon(
              style: TextButton.styleFrom(backgroundColor: Colors.black54),
              onPressed: () {
                setState(() {
                  _selectedImage = null;
                  _presentStudentIds.clear();
                });
              },
              icon: const Icon(Icons.refresh, color: Colors.white, size: 16),
              label: const Text('Substituir Foto', style: TextStyle(color: Colors.white, fontSize: 12)),
            ),
          ),
        ),

        // List Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          color: const Color(0xFF16162A),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Alunos na Turma (${_classStudents.length})',
                style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
              ),
              Text(
                '${_presentStudentIds.length} selecionados',
                style: const TextStyle(color: Color(0xFFFF6D00), fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),

        // Students List
        Expanded(
          child: ListView.builder(
            itemCount: _classStudents.length,
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemBuilder: (context, index) {
              final student = _classStudents[index];
              final studentId = student['_id'].toString();
              final name = student['name'] ?? 'Aluno';
              final hasBio = _biometricDatabase.containsKey(studentId);
              final isDetected = _presentStudentIds.contains(studentId);

              return Card(
                color: const Color(0xFF16162A),
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: isDetected ? Colors.greenAccent.withValues(alpha: 0.2) : Colors.transparent,
                  ),
                ),
                child: CheckboxListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  activeColor: const Color(0xFFFF6D00),
                  checkColor: Colors.white,
                  secondary: CircleAvatar(
                    backgroundColor: const Color(0xFFFF6D00).withValues(alpha: 0.1),
                    child: student['avatarUrl'] != null && student['avatarUrl'].toString().isNotEmpty
                        ? ClipOval(
                            child: Image.network(
                              student['avatarUrl'].toString(),
                              width: double.infinity,
                              height: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) => const Icon(Icons.person, color: Color(0xFFFF6D00)),
                            ),
                          )
                        : const Icon(Icons.person, color: Color(0xFFFF6D00)),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                      if (isDetected)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.greenAccent.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'RECONHECIDO',
                            style: TextStyle(color: Colors.greenAccent, fontSize: 8, fontWeight: FontWeight.bold),
                          ),
                        ),
                    ],
                  ),
                  subtitle: Text(
                    hasBio ? 'Biometria cadastrada' : 'Sem cadastro facial',
                    style: TextStyle(color: hasBio ? Colors.white38 : Colors.redAccent.withValues(alpha: 0.7), fontSize: 11),
                  ),
                  value: isDetected,
                  onChanged: (checked) {
                    setState(() {
                      if (checked == true) {
                        _presentStudentIds.add(studentId);
                      } else {
                        _presentStudentIds.remove(studentId);
                      }
                    });
                  },
                ),
              );
            },
          ),
        ),

        // Confirm Button
        Padding(
          padding: const EdgeInsets.all(20.0),
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF6D00),
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _presentStudentIds.isEmpty ? null : _submitAttendance,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check_circle_outline, color: Colors.white),
                const SizedBox(width: 8),
                Text(
                  'Confirmar Presença (${_presentStudentIds.length})',
                  style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
