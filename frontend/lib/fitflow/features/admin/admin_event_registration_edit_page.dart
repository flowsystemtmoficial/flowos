import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import 'package:flow_os/core/utils/clipboard_image.dart';
import 'package:flow_os/core/widgets/flow_app_bar_title.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/config/client_config.dart';
import '../../core/widgets/animated_background.dart';
import 'utils/event_registration_options.dart';

class AdminEventRegistrationEditPage extends ConsumerStatefulWidget {
  final String eventId;
  final Map<String, dynamic> registration;

  const AdminEventRegistrationEditPage({
    super.key,
    required this.eventId,
    required this.registration,
  });

  @override
  ConsumerState<AdminEventRegistrationEditPage> createState() =>
      _AdminEventRegistrationEditPageState();
}

class _AdminEventRegistrationEditPageState extends ConsumerState<AdminEventRegistrationEditPage> {
  late String _status;
  late TextEditingController _academyController;
  late TextEditingController _weightController;
  late TextEditingController _notesController;
  late TextEditingController _birthDateController;
  String _belt = '';
  String _modality = '';
  bool _isSaving = false;
  bool _isLoadingLots = true;

  List<dynamic> _priceLots = [];
  String? _selectedLotId;
  String? _initialLotId;

  String? _currentAvatarUrl;
  String? _newImageStorageId;
  bool _isUploading = false;

  static const _editRegistrationStatuses = [
    'pending',
    'paid',
    'confirmed',
    'cancelled',
    'checked_in',
    'waitlist',
  ];

  Color get _primary => ClientConfig.primaryColor;

  @override
  void initState() {
    super.initState();
    final reg = widget.registration;
    final rawStatus = reg['status'] as String? ?? 'pending';
    _status = _editRegistrationStatuses.contains(rawStatus) ? rawStatus : 'pending';
    _academyController = TextEditingController(text: reg['academy'] ?? '');
    _weightController = TextEditingController(text: reg['weight'] ?? '');
    _notesController = TextEditingController(text: reg['notes'] ?? '');
    _belt = (reg['belt'] as String? ?? '').trim();
    _modality = (reg['modality'] as String? ?? '').trim();

    final student = reg['student'] as Map<String, dynamic>?;
    _currentAvatarUrl = student?['avatarUrl']?.toString();
    _birthDateController = TextEditingController(
      text: _formatBirthDateForDisplay(student?['birthDate']),
    );

    final priceLot = reg['priceLot'] as Map<String, dynamic>?;
    _initialLotId = reg['priceLotId'] as String? ?? priceLot?['_id'] as String?;
    _selectedLotId = _initialLotId;

    _loadPriceLots();
  }

  Future<void> _loadPriceLots() async {
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final lots = await client.query('events:listPriceLots', {
        'token': token,
        'eventId': widget.eventId,
      });

      if (!mounted) return;
      setState(() {
        _priceLots = lots as List<dynamic>? ?? [];
        _isLoadingLots = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingLots = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao carregar lotes: ${e.toString().replaceAll('Exception: ', '')}'),
          backgroundColor: Colors.red.shade900,
        ),
      );
    }
  }

  String _formatCents(num cents) => 'R\$ ${(cents / 100).toStringAsFixed(2)}';

  @override
  void dispose() {
    _academyController.dispose();
    _weightController.dispose();
    _notesController.dispose();
    _birthDateController.dispose();
    super.dispose();
  }

  String _formatBirthDateForDisplay(dynamic raw) {
    if (raw == null) return '';
    final text = raw.toString().trim();
    if (text.isEmpty) return '';
    final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
    if (iso != null) {
      return '${iso.group(3)}/${iso.group(2)}/${iso.group(1)}';
    }
    return text;
  }

  String? _birthDateForApi() {
    final text = _birthDateController.text.trim();
    if (text.isEmpty) return null;

    final br = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(text);
    if (br != null) {
      final day = int.parse(br.group(1)!);
      final month = int.parse(br.group(2)!);
      final year = int.parse(br.group(3)!);
      return '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';
    }

    final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
    if (iso != null) {
      return '${iso.group(1)}-${iso.group(2)}-${iso.group(3)}';
    }

    return null;
  }

  Future<void> _selectBirthDate() async {
    DateTime initial = DateTime.now().subtract(const Duration(days: 365 * 18));
    final current = _birthDateForApi();
    if (current != null) {
      final parts = current.split('-');
      if (parts.length == 3) {
        initial = DateTime(
          int.parse(parts[0]),
          int.parse(parts[1]),
          int.parse(parts[2]),
        );
      }
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1920),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.dark(
              primary: _primary,
              onPrimary: Colors.white,
              surface: const Color(0xFF1A1A1A),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _birthDateController.text =
            '${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}';
      });
    }
  }

  Future<void> _copyProfilePhoto() async {
    final url = _currentAvatarUrl;
    final messenger = ScaffoldMessenger.of(context);
    if (url == null || url.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Este inscrito não tem foto de perfil.')),
      );
      return;
    }

    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        throw Exception('Falha ao baixar a foto.');
      }
      final png = await _toPngBytes(response.bodyBytes);
      final copied = await copyImageBytesToClipboard(png);
      if (!mounted) return;
      if (copied) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Foto copiada. Cole onde quiser (Ctrl+V).')),
        );
        return;
      }
      await Clipboard.setData(ClipboardData(text: url));
      messenger.showSnackBar(
        const SnackBar(content: Text('Não deu para copiar a imagem. Link da foto copiado.')),
      );
    } catch (e) {
      await Clipboard.setData(ClipboardData(text: url));
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Não copiou a imagem. Link copiado. $e')),
      );
    }
  }

  Future<Uint8List> _toPngBytes(Uint8List bytes) async {
    final codec = await instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    try {
      final data = await image.toByteData(format: ImageByteFormat.png);
      if (data == null) return bytes;
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  Future<void> _onAvatarTap() async {
    if (_isSaving || _isUploading) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            const ListTile(
              title: Text(
                'Foto de perfil',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
            if (_currentAvatarUrl != null && _currentAvatarUrl!.isNotEmpty)
              ListTile(
                leading: Icon(Icons.copy, color: _primary),
                title: const Text('Copiar foto', style: TextStyle(color: Colors.white)),
                onTap: () => Navigator.of(context).pop('copy'),
              ),
            ListTile(
              leading: Icon(Icons.photo_library_outlined, color: _primary),
              title: const Text('Escolher da Galeria', style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.of(context).pop('gallery'),
            ),
            ListTile(
              leading: Icon(Icons.camera_alt_outlined, color: _primary),
              title: const Text('Tirar Foto', style: TextStyle(color: Colors.white)),
              onTap: () => Navigator.of(context).pop('camera'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (action == 'copy') {
      await _copyProfilePhoto();
      return;
    }
    if (action == 'gallery') {
      await _pickAndUploadImage(ImageSource.gallery);
    } else if (action == 'camera') {
      await _pickAndUploadImage(ImageSource.camera);
    }
  }

  Future<void> _pickAndUploadImage(ImageSource source) async {
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    final image = await ImagePicker().pickImage(
      source: source,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (image == null) return;

    setState(() => _isUploading = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final postUrl = await client.mutation('auth:generateUploadUrl', {'token': token});
      final bytes = await image.readAsBytes();
      final uploadResponse = await http.post(
        Uri.parse(postUrl),
        headers: {'Content-Type': 'image/jpeg'},
        body: bytes,
      );

      if (uploadResponse.statusCode != 200) {
        throw Exception('Erro ao enviar imagem ao servidor.');
      }

      final responseData = jsonDecode(uploadResponse.body);
      final storageId = responseData['storageId'];
      final baseUrl = postUrl.replaceAll('/api/convex_upload', '');

      setState(() {
        _newImageStorageId = storageId;
        _currentAvatarUrl = '$baseUrl/uploads/$storageId';
        _isUploading = false;
      });
    } catch (e) {
      setState(() => _isUploading = false);
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text('Erro ao fazer upload da foto: $e'),
          backgroundColor: Colors.red.shade900,
        ),
      );
    }
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final updateArgs = <String, dynamic>{
        'token': token,
        'registrationId': widget.registration['_id'],
        'status': _status,
        'belt': _belt,
        'academy': _academyController.text.trim(),
        'weight': _weightController.text.trim(),
        'modality': _modality,
        'notes': _notesController.text.trim(),
      };

      if (_newImageStorageId != null) {
        updateArgs['imageStorageId'] = _newImageStorageId;
      }

      final birthDate = _birthDateForApi();
      if (birthDate != null) {
        updateArgs['birthDate'] = birthDate;
      } else if (_birthDateController.text.trim().isEmpty) {
        updateArgs['birthDate'] = '';
      }

      await client.mutation('events:updateRegistrationByAdmin', updateArgs);

      if (_selectedLotId != _initialLotId) {
        await client.mutation('events:assignRegistrationLot', {
          'token': token,
          'registrationId': widget.registration['_id'],
          if (_selectedLotId != null) 'priceLotId': _selectedLotId,
        });
      }

      if (!mounted) return;
      context.pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: Colors.red.shade900,
        ),
      );
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Excluir Inscrição',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Tem certeza que deseja excluir esta inscrição? Esta ação não pode ser desfeita.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Excluir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isSaving = true);
    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      await client.mutation('events:deleteRegistrationByAdmin', {
        'token': token,
        'registrationId': widget.registration['_id'],
      });

      if (!mounted) return;
      context.pop('deleted');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll('Exception: ', '')),
          backgroundColor: Colors.red.shade900,
        ),
      );
    }
  }

  Widget _buildSelectField({
    required String label,
    required List<String> options,
    required String value,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value.isEmpty ? null : value,
      dropdownColor: const Color(0xFF2A2A2A),
      style: const TextStyle(color: Colors.white, fontSize: 14),
      hint: Text('Selecione', style: TextStyle(color: Colors.white38, fontSize: 13)),
      decoration: InputDecoration(
        labelText: label.toUpperCase(),
        labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      items: options
          .map((option) => DropdownMenuItem(
                value: option,
                child: Text(option, overflow: TextOverflow.ellipsis),
              ))
          .toList(),
      onChanged: _isSaving ? null : onChanged,
    );
  }

  Widget _buildModalitiesSelector() {
    const defaultChips = ['GI', 'NO-GI', 'ABSOLUTO', 'KIDS', 'MASTER'];
    final currentList = _modality
        .split(RegExp(r'[+,/]'))
        .map((s) => s.trim().toUpperCase())
        .where((s) => s.isNotEmpty)
        .toSet();

    final allChips = {...defaultChips, ...currentList}.toList();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'MODALIDADES (SELEÇÃO MÚLTIPLA)',
                style: TextStyle(
                  color: Colors.white38,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              if (currentList.isNotEmpty)
                Text(
                  currentList.join(' + '),
                  style: TextStyle(
                    color: _primary,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: allChips.map((mod) {
              final isSelected = currentList.contains(mod);
              return FilterChip(
                label: Text(
                  mod,
                  style: TextStyle(
                    color: isSelected ? Colors.black : Colors.white70,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    fontSize: 12,
                  ),
                ),
                selected: isSelected,
                selectedColor: _primary,
                backgroundColor: Colors.white.withValues(alpha: 0.06),
                checkmarkColor: Colors.black,
                showCheckmark: true,
                onSelected: _isSaving
                    ? null
                    : (selected) {
                        setState(() {
                          final updated = Set<String>.from(currentList);
                          if (selected) {
                            updated.add(mod);
                          } else {
                            updated.remove(mod);
                          }
                          final ordered = defaultChips.where(updated.contains).toList();
                          for (final extra in updated) {
                            if (!ordered.contains(extra)) ordered.add(extra);
                          }
                          _modality = ordered.join(' + ');
                        });
                      },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller, {int maxLines = 1}) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        labelText: label.toUpperCase(),
        labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: const TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final student = widget.registration['student'] as Map<String, dynamic>?;
    final studentName = student?['name']?.toString() ?? 'Inscrito';
    final studentEmail = student?['email']?.toString() ?? '';
    final studentPhone = student?['phone']?.toString() ?? '';
    final studentWhatsapp = student?['whatsapp']?.toString() ?? '';
    final contact = studentPhone.isNotEmpty
        ? studentPhone
        : (studentWhatsapp.isNotEmpty ? studentWhatsapp : '');

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        flexibleSpace: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.transparent,
                border: Border(
                  bottom: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
                ),
              ),
            ),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: _isSaving ? null : () => context.pop(),
        ),
        title: FlowAppBarTitle(
          title: 'Editar Inscrição',
          icon: Icons.edit_note_outlined,
          gradientColors: [_primary, _primary.withValues(alpha: 0.7)],
        ),
        actions: [
          IconButton(
            onPressed: _isSaving ? null : _delete,
            tooltip: 'Excluir inscrição',
            icon: Icon(Icons.delete_outline, color: Colors.red.shade400),
          ),
        ],
      ),
      body: AnimatedBackground(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + kToolbarHeight + 16, 20, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                ),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _isSaving || _isUploading ? null : _onAvatarTap,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CircleAvatar(
                            radius: 44,
                            backgroundColor: Colors.grey.shade900,
                            backgroundImage: _currentAvatarUrl != null && _currentAvatarUrl!.isNotEmpty
                                ? NetworkImage(_currentAvatarUrl!)
                                : null,
                            child: _currentAvatarUrl == null || _currentAvatarUrl!.isEmpty
                                ? const Icon(Icons.person, size: 44, color: Colors.white24)
                                : null,
                          ),
                          if (_isUploading)
                            Container(
                              width: 88,
                              height: 88,
                              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                              child: const Center(
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                  ),
                                ),
                              ),
                            )
                          else
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(color: _primary, shape: BoxShape.circle),
                                child: const Icon(Icons.camera_alt, size: 14, color: Colors.white),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_currentAvatarUrl != null && _currentAvatarUrl!.isNotEmpty)
                      TextButton.icon(
                        onPressed: _isSaving || _isUploading ? null : _copyProfilePhoto,
                        icon: Icon(Icons.copy, size: 16, color: _primary),
                        label: Text('Copiar foto', style: TextStyle(color: _primary, fontWeight: FontWeight.w600)),
                      ),
                    Text(
                      studentName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    _buildInfoRow('E-mail', studentEmail),
                    _buildInfoRow('Contato', contact),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              DropdownButtonFormField<String>(
                value: _status,
                dropdownColor: const Color(0xFF2A2A2A),
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'STATUS DA INSCRIÇÃO',
                  labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.05),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                items: const [
                  DropdownMenuItem(value: 'pending', child: Text('Aguardando Pagamento')),
                  DropdownMenuItem(value: 'paid', child: Text('Pago')),
                  DropdownMenuItem(value: 'confirmed', child: Text('Confirmado')),
                  DropdownMenuItem(value: 'cancelled', child: Text('Cancelado')),
                  DropdownMenuItem(value: 'checked_in', child: Text('Check-in Realizado')),
                  DropdownMenuItem(value: 'waitlist', child: Text('Lista de Espera')),
                ],
                onChanged: _isSaving ? null : (val) {
                  if (val != null) setState(() => _status = val);
                },
              ),
              const SizedBox(height: 14),
              if (_isLoadingLots)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  alignment: Alignment.center,
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(_primary)),
                  ),
                )
              else if (_priceLots.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.orange.withValues(alpha: 0.2)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.orangeAccent, size: 18),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Nenhum lote cadastrado neste evento.',
                          style: TextStyle(color: Colors.orangeAccent, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                )
              else
                DropdownButtonFormField<String?>(
                  value: _selectedLotId,
                  dropdownColor: const Color(0xFF2A2A2A),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: InputDecoration(
                    labelText: 'LOTE DE PREÇO',
                    labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.05),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    prefixIcon: Icon(Icons.local_offer_outlined, color: _primary.withValues(alpha: 0.8), size: 18),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Sem lote', style: TextStyle(color: Colors.white54)),
                    ),
                    ..._priceLots.map((lot) {
                      final id = lot['_id'] as String;
                      final price = _formatCents((lot['priceCents'] as num?) ?? 0);
                      return DropdownMenuItem<String?>(
                        value: id,
                        child: Text('${lot['name']} — $price', overflow: TextOverflow.ellipsis),
                      );
                    }),
                  ],
                  onChanged: _isSaving
                      ? null
                      : (val) => setState(() => _selectedLotId = val),
                ),
              const SizedBox(height: 14),
              TextField(
                controller: _birthDateController,
                readOnly: true,
                onTap: _isSaving ? null : _selectBirthDate,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'DATA DE NASCIMENTO',
                  labelStyle: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.05),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  suffixIcon: Icon(Icons.calendar_today_outlined, color: _primary.withValues(alpha: 0.8), size: 18),
                ),
              ),
              const SizedBox(height: 14),
              _buildTextField('Academia', _academyController),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _buildSelectField(
                      label: 'Faixa / Graduação',
                      options: eventRegistrationSelectOptions(eventRegistrationBelts, _belt),
                      value: _belt,
                      onChanged: (val) => setState(() => _belt = val ?? ''),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: _buildTextField('Peso (kg)', _weightController)),
                ],
              ),
              const SizedBox(height: 14),
              _buildModalitiesSelector(),
              const SizedBox(height: 14),
              _buildTextField('Observações / Anotações', _notesController, maxLines: 3),
              const SizedBox(height: 28),
              ElevatedButton(
                onPressed: _isSaving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Text('Salvar alterações', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
