import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/auth/auth_service.dart';
import '../../../../core/network/convex_client.dart';
import '../../../../core/utils/url_helper.dart';

const _colorPresets = [
  '#00F0FF',
  '#FF5722',
  '#8B5CF6',
  '#10B981',
  '#EC4899',
  '#3B82F6',
  '#EAB308',
  '#EF4444',
];

Future<bool> showFitflowOrgEditSheet(
  BuildContext context,
  WidgetRef ref, {
  required Map<String, dynamic> org,
  Color themeColor = const Color(0xFF00F0FF),
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _FitflowOrgEditSheet(
      org: org,
      themeColor: themeColor,
    ),
  );
  return result == true;
}

class _FitflowOrgEditSheet extends ConsumerStatefulWidget {
  final Map<String, dynamic> org;
  final Color themeColor;

  const _FitflowOrgEditSheet({
    required this.org,
    required this.themeColor,
  });

  @override
  ConsumerState<_FitflowOrgEditSheet> createState() => _FitflowOrgEditSheetState();
}

class _FitflowOrgEditSheetState extends ConsumerState<_FitflowOrgEditSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _slugCtrl;
  late final TextEditingController _ownerCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _primaryCtrl;
  late final TextEditingController _secondaryCtrl;
  late final TextEditingController _logoCtrl;
  late final TextEditingController _loginVideoCtrl;
  late final TextEditingController _appNameCtrl;
  late final TextEditingController _packageIdCtrl;
  late String _businessType;
  bool _isSaving = false;
  bool _isUploadingLogo = false;
  bool _isUploadingVideo = false;
  bool _showAdvanced = false;

  String get _orgId =>
      widget.org['id']?.toString() ?? widget.org['_id']?.toString() ?? '';

  @override
  void initState() {
    super.initState();
    final org = widget.org;
    final slug = org['slug']?.toString() ?? '';
    _nameCtrl = TextEditingController(text: org['name']?.toString() ?? '');
    _slugCtrl = TextEditingController(text: slug);
    _ownerCtrl = TextEditingController(text: org['ownerName']?.toString() ?? '');
    _phoneCtrl = TextEditingController(text: org['phone']?.toString() ?? '');
    _primaryCtrl = TextEditingController(text: org['primaryColor']?.toString() ?? '#00F0FF');
    _secondaryCtrl = TextEditingController(text: org['secondaryColor']?.toString() ?? '#0B0C10');
    _logoCtrl = TextEditingController(text: org['logoUrl']?.toString() ?? '');
    _loginVideoCtrl = TextEditingController(text: org['loginVideoUrl']?.toString() ?? '');
    _appNameCtrl = TextEditingController(text: org['appName']?.toString() ?? org['name']?.toString() ?? '');
    _packageIdCtrl = TextEditingController(
      text: org['packageId']?.toString() ?? 'com.fightflow.${slug}_app',
    );
    _businessType = org['businessType']?.toString() ?? 'academia';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _slugCtrl.dispose();
    _ownerCtrl.dispose();
    _phoneCtrl.dispose();
    _primaryCtrl.dispose();
    _secondaryCtrl.dispose();
    _logoCtrl.dispose();
    _loginVideoCtrl.dispose();
    _appNameCtrl.dispose();
    _packageIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadLogo() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 1200,
      imageQuality: 88,
    );
    if (image == null) return;

    setState(() => _isUploadingLogo = true);
    try {
      final bytes = await image.readAsBytes();
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final uploadedUrl = await ref.read(authServiceProvider).uploadFile(
            token: token,
            fileBytes: bytes,
            filename: image.name,
          );
      if (!mounted) return;
      setState(() {
        _logoCtrl.text = uploadedUrl;
        _isUploadingLogo = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingLogo = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro no upload: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _pickAndUploadLoginVideo() async {
    final video = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (video == null) return;

    setState(() => _isUploadingVideo = true);
    try {
      final bytes = await video.readAsBytes();
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_jwt_token') ?? '';
      final uploadedUrl = await ref.read(authServiceProvider).uploadFile(
            token: token,
            fileBytes: bytes,
            filename: video.name,
          );
      if (!mounted) return;
      setState(() {
        _loginVideoCtrl.text = uploadedUrl;
        _isUploadingVideo = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingVideo = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro no upload do vídeo: $e'), backgroundColor: Colors.redAccent),
      );
    }
  }

  Future<void> _save() async {
    if (_orgId.isEmpty) return;
    if (_nameCtrl.text.trim().isEmpty || _slugCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nome e slug são obrigatórios.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final convex = ref.read(convexClientProvider);
      await convex.mutation('organizations:updateBranding', {
        'organizationId': _orgId,
        'name': _nameCtrl.text.trim(),
        'slug': _slugCtrl.text.trim().toLowerCase(),
        'ownerName': _ownerCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'businessType': _businessType,
        'primaryColor': _normalizeHex(_primaryCtrl.text),
        'secondaryColor': _normalizeHex(_secondaryCtrl.text),
        'logoUrl': _logoCtrl.text.trim(),
        'appName': _appNameCtrl.text.trim(),
        'packageId': _packageIdCtrl.text.trim(),
        'versionName': widget.org['versionName']?.toString() ?? '1.0.0',
        'versionCode': widget.org['versionCode'] ?? 1,
        'serverUrl': 'http://167.172.136.42:4000',
        'loginVideoUrl': _loginVideoCtrl.text.trim(),
      });
      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Organização atualizada.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro: $e'), backgroundColor: Colors.redAccent),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String _normalizeHex(String raw) {
    final clean = raw.trim().replaceAll('#', '');
    return clean.isEmpty ? '#00F0FF' : '#$clean';
  }

  Color _parseHex(String hex) {
    try {
      final clean = hex.replaceAll('#', '').trim();
      if (clean.length == 6) return Color(int.parse('FF$clean', radix: 16));
      if (clean.length == 8) return Color(int.parse(clean, radix: 16));
    } catch (_) {}
    return Colors.transparent;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final logoPreview = _logoCtrl.text.trim();

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.92,
        ),
        decoration: const BoxDecoration(
          color: Color(0xFF12121A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: Colors.white12)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
              child: Row(
                children: [
                  Icon(Icons.edit_rounded, color: widget.themeColor),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Editar organização',
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: Colors.white54),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _field('Nome do CT', _nameCtrl),
                    _field('Slug', _slugCtrl),
                    _field('Responsável', _ownerCtrl),
                    _field('WhatsApp', _phoneCtrl, keyboard: TextInputType.phone),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      value: _businessType,
                      dropdownColor: const Color(0xFF1F2833),
                      style: const TextStyle(color: Colors.white),
                      decoration: _inputDeco('Segmento'),
                      items: const [
                        DropdownMenuItem(value: 'academia', child: Text('Academia')),
                        DropdownMenuItem(value: 'martial_arts', child: Text('Artes marciais')),
                      ],
                      onChanged: (v) => setState(() => _businessType = v ?? 'academia'),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'BRANDING',
                      style: GoogleFonts.orbitron(
                        color: widget.themeColor,
                        fontSize: 10,
                        letterSpacing: 1.6,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildLogoPicker(logoPreview),
                    const SizedBox(height: 12),
                    _buildLoginVideoPicker(),
                    const SizedBox(height: 12),
                    _colorRow('Cor primária', _primaryCtrl),
                    const SizedBox(height: 12),
                    _colorRow('Cor secundária', _secondaryCtrl),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () => setState(() => _showAdvanced = !_showAdvanced),
                      child: Row(
                        children: [
                          Icon(
                            _showAdvanced ? Icons.expand_less : Icons.expand_more,
                            color: Colors.white54,
                            size: 20,
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'White label avançado',
                            style: TextStyle(color: Colors.white54, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    if (_showAdvanced) ...[
                      const SizedBox(height: 12),
                      _field('Nome do app', _appNameCtrl),
                      _field('Package ID', _packageIdCtrl),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isSaving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: widget.themeColor,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Salvar alterações', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoPicker(String logoPreview) {
    final previewUrl = logoPreview.isNotEmpty ? normalizeUrl(logoPreview) : '';
    return GestureDetector(
      onTap: _isUploadingLogo ? null : _pickAndUploadLogo,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFF0B0C10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: widget.themeColor.withValues(alpha: 0.35)),
              ),
              clipBehavior: Clip.antiAlias,
              child: _isUploadingLogo
                  ? Center(
                      child: CircularProgressIndicator(
                        color: widget.themeColor,
                        strokeWidth: 2,
                      ),
                    )
                  : previewUrl.isNotEmpty
                      ? Image.network(previewUrl, fit: BoxFit.contain)
                      : Icon(Icons.add_photo_alternate_outlined, color: widget.themeColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Logotipo', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                  Text(
                    previewUrl.isNotEmpty ? 'Toque para trocar' : 'Toque para enviar',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                  if (previewUrl.isNotEmpty)
                    TextButton(
                      onPressed: () => setState(() => _logoCtrl.clear()),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Remover', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoginVideoPicker() {
    final videoUrl = _loginVideoCtrl.text.trim();
    final hasVideo = videoUrl.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: const Color(0xFF0B0C10),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: widget.themeColor.withValues(alpha: 0.35)),
                ),
                alignment: Alignment.center,
                child: _isUploadingVideo
                    ? CircularProgressIndicator(color: widget.themeColor, strokeWidth: 2)
                    : Icon(
                        hasVideo ? Icons.movie_rounded : Icons.video_library_outlined,
                        color: widget.themeColor,
                        size: 28,
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Vídeo da tela de login',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      hasVideo ? 'MP4 enviado — toque abaixo para trocar' : 'Envie o vídeo de fundo do login',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              onPressed: _isUploadingVideo ? null : _pickAndUploadLoginVideo,
              style: OutlinedButton.styleFrom(
                foregroundColor: widget.themeColor,
                side: BorderSide(color: widget.themeColor.withValues(alpha: 0.45)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: _isUploadingVideo
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: widget.themeColor),
                    )
                  : const Icon(Icons.cloud_upload_rounded, size: 18),
              label: Text(_isUploadingVideo ? 'Enviando vídeo...' : 'Fazer upload do vídeo (MP4)'),
            ),
          ),
          if (hasVideo) ...[
            const SizedBox(height: 8),
            Text(
              videoUrl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white38, fontSize: 11),
            ),
            TextButton(
              onPressed: () => setState(() => _loginVideoCtrl.clear()),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Remover vídeo', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _colorRow(String label, TextEditingController controller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(child: _field('', controller, onChanged: (_) => setState(() {}))),
            const SizedBox(width: 10),
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _parseHex(controller.text),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white24),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 28,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _colorPresets.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (context, index) {
              final hex = _colorPresets[index];
              final selected = controller.text.toLowerCase().contains(hex.toLowerCase().replaceAll('#', ''));
              return GestureDetector(
                onTap: () => setState(() => controller.text = hex),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: _parseHex(hex),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? Colors.white : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    TextInputType keyboard = TextInputType.text,
    void Function(String)? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboard,
        onChanged: onChanged,
        style: const TextStyle(color: Colors.white, fontSize: 14),
        decoration: _inputDeco(label),
      ),
    );
  }

  InputDecoration _inputDeco(String label) {
    return InputDecoration(
      labelText: label.isEmpty ? null : label,
      labelStyle: const TextStyle(color: Colors.white54, fontSize: 12),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.04),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: widget.themeColor.withValues(alpha: 0.5)),
      ),
    );
  }
}
