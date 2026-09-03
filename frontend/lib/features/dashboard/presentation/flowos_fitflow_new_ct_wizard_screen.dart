import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/theme/flow_background.dart';
import '../../../core/utils/url_helper.dart';
import '../../../core/widgets/flow_app_bar_title.dart';

class FlowOSFitflowNewCtWizardScreen extends ConsumerStatefulWidget {
  final String productId;
  final Map<String, dynamic>? productData;

  const FlowOSFitflowNewCtWizardScreen({
    super.key,
    required this.productId,
    this.productData,
  });

  @override
  ConsumerState<FlowOSFitflowNewCtWizardScreen> createState() =>
      _FlowOSFitflowNewCtWizardScreenState();
}

class _FlowOSFitflowNewCtWizardScreenState
    extends ConsumerState<FlowOSFitflowNewCtWizardScreen> {
  final _pageController = PageController();
  int _step = 0;
  bool _isSubmitting = false;
  String? _error;

  Map<String, dynamic>? _result;
  Map<String, dynamic> _checklistState = {};
  List<dynamic> _checklistItems = [];

  final _nameCtrl = TextEditingController();
  final _slugCtrl = TextEditingController();
  final _ownerCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  String _businessType = 'academia';

  String _contractType = 'partnership';
  final _setupCtrl = TextEditingController(text: '100.00');
  final _monthlyCtrl = TextEditingController(text: '129.90');
  final _billingDayCtrl = TextEditingController(text: '10');
  final _notesCtrl = TextEditingController();

  final _adminNameCtrl = TextEditingController();
  final _adminEmailCtrl = TextEditingController();
  final _adminUserCtrl = TextEditingController();
  final _adminPassCtrl = TextEditingController();

  final _appNameCtrl = TextEditingController();
  final _primaryColorCtrl = TextEditingController(text: '00F0FF');
  final _secondaryColorCtrl = TextEditingController(text: '0B0C10');
  final _logoUrlCtrl = TextEditingController();
  final _packageIdCtrl = TextEditingController();
  bool _skipBranding = false;
  bool _isUploadingLogo = false;

  static const _colorPresets = [
    '#00F0FF',
    '#D4AF37',
    '#FF5722',
    '#8B5CF6',
    '#10B981',
    '#EC4899',
    '#3B82F6',
    '#EAB308',
    '#EF4444',
    '#0B0C10',
    '#FFFFFF',
  ];

  Color get _themeColor =>
      widget.productData?['color'] as Color? ?? const Color(0xFF00F0FF);

  static const _steps = [
    'CT',
    'Contrato',
    'Admin',
    'Branding',
    'Revisão',
    'Checklist',
  ];

  @override
  void dispose() {
    _pageController.dispose();
    _nameCtrl.dispose();
    _slugCtrl.dispose();
    _ownerCtrl.dispose();
    _phoneCtrl.dispose();
    _setupCtrl.dispose();
    _monthlyCtrl.dispose();
    _billingDayCtrl.dispose();
    _notesCtrl.dispose();
    _adminNameCtrl.dispose();
    _adminEmailCtrl.dispose();
    _adminUserCtrl.dispose();
    _adminPassCtrl.dispose();
    _appNameCtrl.dispose();
    _primaryColorCtrl.dispose();
    _secondaryColorCtrl.dispose();
    _logoUrlCtrl.dispose();
    _packageIdCtrl.dispose();
    super.dispose();
  }

  void _autoSlug() {
    if (_slugCtrl.text.trim().isNotEmpty) return;
    final raw = _nameCtrl.text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '');
    if (raw.isNotEmpty) _slugCtrl.text = raw;
  }

  void _syncBrandingDefaults() {
    if (_appNameCtrl.text.trim().isEmpty) {
      _appNameCtrl.text = _nameCtrl.text.trim();
    }
    if (_packageIdCtrl.text.trim().isEmpty && _slugCtrl.text.trim().isNotEmpty) {
      _packageIdCtrl.text = 'com.fightflow.${_slugCtrl.text.trim()}_app';
    }
  }

  bool _validateStep(int step) {
    switch (step) {
      case 0:
        if (_nameCtrl.text.trim().isEmpty || _slugCtrl.text.trim().isEmpty) {
          _error = 'Nome e slug do CT são obrigatórios.';
          return false;
        }
        return true;
      case 1:
        return true;
      case 2:
        if (_adminEmailCtrl.text.trim().isEmpty ||
            _adminPassCtrl.text.trim().length < 6) {
          _error = 'E-mail e senha do admin (mín. 6 caracteres) são obrigatórios.';
          return false;
        }
        return true;
      case 3:
        return true;
      default:
        return true;
    }
  }

  void _next() {
    if (!_validateStep(_step)) {
      setState(() {});
      return;
    }
    setState(() => _error = null);
    if (_step == 0) {
      _autoSlug();
      _syncBrandingDefaults();
    }
    if (_step < _steps.length - 2) {
      setState(() => _step++);
      _pageController.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _back() {
    if (_step == 0) {
      context.pop();
      return;
    }
    setState(() => _step--);
    _pageController.previousPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  int _moneyToCents(String raw) {
    final normalized = raw.replaceAll(',', '.');
    final value = double.tryParse(normalized) ?? 0;
    return (value * 100).round();
  }

  Future<void> _submit() async {
    if (!_validateStep(2)) {
      setState(() {});
      return;
    }
    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final convex = ref.read(convexClientProvider);
      final branding = _skipBranding
          ? null
          : {
              if (_appNameCtrl.text.trim().isNotEmpty) 'appName': _appNameCtrl.text.trim(),
              if (_primaryColorCtrl.text.trim().isNotEmpty)
                'primaryColor': '#${_primaryColorCtrl.text.trim().replaceAll('#', '')}',
              if (_secondaryColorCtrl.text.trim().isNotEmpty)
                'secondaryColor': '#${_secondaryColorCtrl.text.trim().replaceAll('#', '')}',
              if (_logoUrlCtrl.text.trim().isNotEmpty) 'logoUrl': _logoUrlCtrl.text.trim(),
              if (_packageIdCtrl.text.trim().isNotEmpty) 'packageId': _packageIdCtrl.text.trim(),
              'versionName': '1.0.0',
              'versionCode': 1,
              'serverUrl': 'http://167.172.136.42:4000',
            };

      final result = await convex.mutation('organizations:onboardCt', {
        'name': _nameCtrl.text.trim(),
        'slug': _slugCtrl.text.trim().toLowerCase(),
        'businessType': _businessType,
        'ownerName': _ownerCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'contractType': _contractType,
        if (_contractType != 'partnership') ...{
          'setupFeeCents': _moneyToCents(_setupCtrl.text),
          'contractedMonthlyCents': _moneyToCents(_monthlyCtrl.text),
          'billingDay': int.tryParse(_billingDayCtrl.text.trim()) ?? 10,
        },
        if (_notesCtrl.text.trim().isNotEmpty) 'lifecycleNotes': _notesCtrl.text.trim(),
        'adminName': _adminNameCtrl.text.trim().isEmpty
            ? _ownerCtrl.text.trim()
            : _adminNameCtrl.text.trim(),
        'adminEmail': _adminEmailCtrl.text.trim(),
        'adminUsername': _adminUserCtrl.text.trim(),
        'adminPassword': _adminPassCtrl.text,
        if (branding != null) 'branding': branding,
      });

      if (!mounted) return;
      final map = Map<String, dynamic>.from(result as Map);
      setState(() {
        _result = map;
        _checklistItems = List<dynamic>.from(map['checklist'] ?? []);
        _checklistState = Map<String, dynamic>.from(map['checklistState'] ?? {});
        _step = _steps.length - 1;
        _isSubmitting = false;
      });
      _pageController.animateToPage(
        _steps.length - 1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isSubmitting = false;
      });
    }
  }

  Future<void> _toggleChecklistItem(String itemId, bool value) async {
    final orgId = _result?['organizationId']?.toString();
    if (orgId == null) return;
    setState(() => _checklistState[itemId] = value);
    try {
      final convex = ref.read(convexClientProvider);
      final res = await convex.mutation('organizations:updateOnboardingChecklist', {
        'organizationId': orgId,
        'itemId': itemId,
        'done': value,
      });
      if (!mounted) return;
      setState(() {
        _checklistState = Map<String, dynamic>.from(
          (res as Map?)?['checklistState'] as Map? ?? _checklistState,
        );
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return FlowBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: IconThemeData(color: _themeColor),
          title: FlowAppBarTitle(
            title: 'Novo CT FitFlow',
            icon: Icons.rocket_launch_rounded,
            gradientColors: [_themeColor, _themeColor.withValues(alpha: 0.7)],
          ),
        ),
        body: Column(
          children: [
            _buildStepHeader(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
              ),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _stepCt(),
                  _stepContract(),
                  _stepAdmin(),
                  _stepBranding(),
                  _stepReview(),
                  _stepChecklist(),
                ],
              ),
            ),
            _buildNavBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildStepHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: List.generate(_steps.length, (i) {
          final active = i == _step;
          final done = i < _step;
          return Expanded(
            child: Container(
              margin: EdgeInsets.only(right: i < _steps.length - 1 ? 6 : 0),
              height: 4,
              decoration: BoxDecoration(
                color: done || active
                    ? _themeColor
                    : Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildNavBar() {
    final isReview = _step == _steps.length - 2;
    final isChecklist = _step == _steps.length - 1;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            if (!isChecklist)
              TextButton(onPressed: _back, child: const Text('Voltar')),
            const Spacer(),
            if (isChecklist)
              FilledButton(
                onPressed: () {
                  final orgId = _result?['organizationId']?.toString();
                  if (orgId != null) {
                    context.pushReplacement(
                      '/admin/products/${widget.productId}/cts/$orgId',
                      extra: widget.productData,
                    );
                  } else {
                    context.pop(true);
                  }
                },
                style: FilledButton.styleFrom(backgroundColor: _themeColor),
                child: const Text('Abrir CT'),
              )
            else if (isReview)
              FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                style: FilledButton.styleFrom(backgroundColor: _themeColor),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Criar CT'),
              )
            else
              FilledButton(
                onPressed: _next,
                style: FilledButton.styleFrom(backgroundColor: _themeColor),
                child: const Text('Continuar'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _card({required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF16161C).withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: ListView(children: children),
    );
  }

  Widget _field(String label, TextEditingController ctrl,
      {TextInputType keyboard = TextInputType.text, int maxLines = 1, VoidCallback? onChanged}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: ctrl,
        keyboardType: keyboard,
        maxLines: maxLines,
        onChanged: onChanged != null ? (_) => onChanged() : null,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: const TextStyle(color: Colors.white54),
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.04),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }

  Color _parseHexColor(String hexString) {
    try {
      final cleanHex = hexString.replaceAll('#', '').trim();
      if (cleanHex.length == 6) {
        return Color(int.parse('FF$cleanHex', radix: 16));
      } else if (cleanHex.length == 8) {
        return Color(int.parse(cleanHex, radix: 16));
      }
    } catch (_) {}
    return Colors.transparent;
  }

  Widget _buildColorPicker({
    required String label,
    required TextEditingController controller,
    required VoidCallback onChanged,
  }) {
    final normalized = controller.text.trim().toLowerCase().replaceAll('#', '');
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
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
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: '#00F0FF',
                    hintStyle: const TextStyle(color: Colors.white24),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.04),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onChanged: (_) => onChanged(),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _parseHexColor(controller.text),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: _parseHexColor(controller.text).withValues(alpha: 0.35),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _colorPresets.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final preset = _colorPresets[idx];
                final presetNorm = preset.replaceAll('#', '').toLowerCase();
                final selected = normalized == presetNorm;
                return GestureDetector(
                  onTap: () {
                    controller.text = preset.replaceAll('#', '');
                    onChanged();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: _parseHexColor(preset),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? Colors.white : Colors.white.withValues(alpha: 0.15),
                        width: selected ? 2.5 : 1,
                      ),
                    ),
                    child: selected
                        ? const Icon(Icons.check, color: Colors.white, size: 16)
                        : null,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAndUploadLogo() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(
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
        _logoUrlCtrl.text = uploadedUrl;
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

  Widget _buildLogoUpload() {
    final logoUrl = _logoUrlCtrl.text.trim();
    final previewUrl = logoUrl.isNotEmpty ? normalizeUrl(logoUrl) : '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Logotipo do CT',
            style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: _isUploadingLogo ? null : _pickAndUploadLogo,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
              child: Column(
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B0C10),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _themeColor.withValues(alpha: 0.35)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _isUploadingLogo
                        ? Center(child: CircularProgressIndicator(color: _themeColor, strokeWidth: 2))
                        : previewUrl.isNotEmpty
                            ? Image.network(
                                previewUrl,
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) => Icon(
                                  Icons.broken_image_outlined,
                                  color: Colors.white.withValues(alpha: 0.3),
                                  size: 36,
                                ),
                              )
                            : Icon(
                                Icons.add_photo_alternate_outlined,
                                color: _themeColor.withValues(alpha: 0.7),
                                size: 40,
                              ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    previewUrl.isNotEmpty ? 'Toque para trocar o logo' : 'Toque para enviar o logo',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton.icon(
              onPressed: _isUploadingLogo ? null : _pickAndUploadLogo,
              style: OutlinedButton.styleFrom(
                foregroundColor: _themeColor,
                side: BorderSide(color: _themeColor.withValues(alpha: 0.45)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: _isUploadingLogo
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: _themeColor),
                    )
                  : const Icon(Icons.cloud_upload_rounded, size: 18),
              label: Text(_isUploadingLogo ? 'Enviando...' : 'Fazer upload do logo'),
            ),
          ),
          if (previewUrl.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    logoUrl,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white38, fontSize: 11),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _logoUrlCtrl.clear()),
                  child: const Text('Remover', style: TextStyle(color: Colors.redAccent)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _stepCt() {
    return _card(children: [
      Text('1. Dados do CT', style: GoogleFonts.inter(color: _themeColor, fontWeight: FontWeight.bold, fontSize: 18)),
      const SizedBox(height: 8),
      const Text('Ex.: CT Fênix — slug ctfenix', style: TextStyle(color: Colors.white54, fontSize: 13)),
      const SizedBox(height: 16),
      _field('Nome do CT', _nameCtrl),
      _field('Slug (URL/APK)', _slugCtrl),
      _field('Responsável / Dono', _ownerCtrl),
      _field('WhatsApp', _phoneCtrl, keyboard: TextInputType.phone),
      DropdownButtonFormField<String>(
        value: _businessType,
        dropdownColor: const Color(0xFF1F2833),
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: 'Segmento',
          labelStyle: const TextStyle(color: Colors.white54),
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.04),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        items: const [
          DropdownMenuItem(value: 'academia', child: Text('Academia')),
          DropdownMenuItem(value: 'martial_arts', child: Text('Artes marciais')),
        ],
        onChanged: (v) => setState(() => _businessType = v ?? 'academia'),
      ),
    ]);
  }

  Widget _stepContract() {
    return _card(children: [
      Text('2. Contrato FGA', style: GoogleFonts.inter(color: _themeColor, fontWeight: FontWeight.bold, fontSize: 18)),
      const SizedBox(height: 12),
      _contractChip('partnership', 'Parceria FGA', 'Sem adesão nem mensalidade (ex.: John, Fênix/SAM)'),
      _contractChip('commercial_pilot', 'Comercial — Piloto', 'Adesão + mensalidade; ciclo piloto'),
      _contractChip('commercial_active', 'Comercial — Ativo', 'Adesão + mensalidade; ciclo ativo'),
      if (_contractType != 'partnership') ...[
        const SizedBox(height: 16),
        _field('Adesão (R\$)', _setupCtrl, keyboard: const TextInputType.numberWithOptions(decimal: true)),
        _field('Mensalidade (R\$)', _monthlyCtrl, keyboard: const TextInputType.numberWithOptions(decimal: true)),
        _field('Dia de vencimento', _billingDayCtrl, keyboard: TextInputType.number),
      ],
      _field('Notas do contrato', _notesCtrl, maxLines: 2),
    ]);
  }

  Widget _contractChip(String value, String title, String subtitle) {
    final selected = _contractType == value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        onTap: () => setState(() => _contractType = value),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? _themeColor : Colors.white.withValues(alpha: 0.08),
            ),
            color: selected ? _themeColor.withValues(alpha: 0.1) : Colors.transparent,
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? _themeColor : Colors.white38,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                    Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepAdmin() {
    return _card(children: [
      Text('3. Administrador do CT', style: GoogleFonts.inter(color: _themeColor, fontWeight: FontWeight.bold, fontSize: 18)),
      const SizedBox(height: 8),
      const Text('Cria login fitflow_admin — alunos entram por outro fluxo.', style: TextStyle(color: Colors.white54, fontSize: 13)),
      const SizedBox(height: 16),
      _field('Nome do admin', _adminNameCtrl),
      _field('E-mail', _adminEmailCtrl, keyboard: TextInputType.emailAddress),
      _field('Username', _adminUserCtrl),
      _field('Senha inicial', _adminPassCtrl),
    ]);
  }

  Widget _stepBranding() {
    return _card(children: [
      Text('4. Branding (opcional)', style: GoogleFonts.inter(color: _themeColor, fontWeight: FontWeight.bold, fontSize: 18)),
      SwitchListTile(
        title: const Text('Pular branding por agora', style: TextStyle(color: Colors.white)),
        subtitle: const Text('Pode configurar depois na engrenagem ou aba Branding', style: TextStyle(color: Colors.white54, fontSize: 12)),
        value: _skipBranding,
        activeColor: _themeColor,
        onChanged: (v) => setState(() => _skipBranding = v),
      ),
      if (!_skipBranding) ...[
        _field('Nome do app', _appNameCtrl),
        _buildColorPicker(
          label: 'Cor primária',
          controller: _primaryColorCtrl,
          onChanged: () => setState(() {}),
        ),
        _buildColorPicker(
          label: 'Cor secundária',
          controller: _secondaryColorCtrl,
          onChanged: () => setState(() {}),
        ),
        _buildLogoUpload(),
        _field('Package ID', _packageIdCtrl),
      ],
    ]);
  }

  Widget _stepReview() {
    return _card(children: [
      Text('5. Revisão', style: GoogleFonts.inter(color: _themeColor, fontWeight: FontWeight.bold, fontSize: 18)),
      const SizedBox(height: 12),
      _reviewRow('CT', '${_nameCtrl.text} (${_slugCtrl.text})'),
      _reviewRow('Contrato', _contractType),
      _reviewRow('Admin', _adminEmailCtrl.text),
      _reviewRow('Branding', _skipBranding ? 'Pular' : 'Configurar agora'),
      const SizedBox(height: 16),
      const Text(
        'Ao confirmar: org + contrato + admin + checklist inicial serão criados automaticamente.',
        style: TextStyle(color: Colors.white54, fontSize: 13),
      ),
    ]);
  }

  Widget _reviewRow(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 90, child: Text(k, style: const TextStyle(color: Colors.white54))),
          Expanded(child: Text(v, style: const TextStyle(color: Colors.white))),
        ],
      ),
    );
  }

  Widget _stepChecklist() {
    final slug = _result?['slug']?.toString() ?? _slugCtrl.text;

    return _card(children: [
      Row(
        children: [
          Icon(Icons.check_circle, color: _themeColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'CT $slug criado!',
              style: GoogleFonts.inter(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text('Código CT: ${_result?['ctCode'] ?? '—'}', style: const TextStyle(color: Colors.white70)),
      const SizedBox(height: 20),
      Text('Checklist operacional', style: GoogleFonts.inter(color: _themeColor, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      ..._checklistItems.map((raw) {
        final item = Map<String, dynamic>.from(raw as Map);
        final id = item['id']?.toString() ?? '';
        final label = item['label']?.toString() ?? id;
        final automated = item['automated'] == true;
        final done = _checklistState[id] == true;
        return CheckboxListTile(
          value: done,
          onChanged: automated ? null : (v) => _toggleChecklistItem(id, v ?? false),
          activeColor: _themeColor,
          title: Text(label, style: const TextStyle(color: Colors.white, fontSize: 13)),
          subtitle: automated
              ? const Text('Automático', style: TextStyle(color: Colors.greenAccent, fontSize: 11))
              : null,
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
        );
      }),
    ]);
  }
}
