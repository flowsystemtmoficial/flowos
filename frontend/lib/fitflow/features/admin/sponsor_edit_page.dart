import 'dart:convert';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/theme/org_brand_colors.dart';
import '../../../core/utils/email_validator.dart';
import 'package:go_router/go_router.dart';

/// Tela dedicada para criação e edição de patrocinadores.
class SponsorEditPage extends ConsumerStatefulWidget {
  /// Se `null`, cria um novo patrocinador. Caso contrário, edita o existente.
  final Map<String, dynamic>? sponsor;

  const SponsorEditPage({super.key, this.sponsor});

  @override
  ConsumerState<SponsorEditPage> createState() => _SponsorEditPageState();
}

class _SponsorEditPageState extends ConsumerState<SponsorEditPage> {
  final _formKey = GlobalKey<FormState>();

  bool _isSaving = false;
  bool _isUploadingLogo = false;
  bool _isUploadingTvLogo = false;

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _websiteController = TextEditingController();

  String? _logoStorageId;
  String? _logoUrl;
  String? _tvLogoStorageId;
  String? _tvLogoUrl;

  bool _showOnSite = true;
  bool _showOnTv = true;
  bool _showOnFightCard = true;

  bool get _isEditing => widget.sponsor != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      final s = widget.sponsor!;
      _nameController.text = s['name'] ?? '';
      _emailController.text = s['email'] ?? '';
      _phoneController.text = s['phone'] ?? '';
      _websiteController.text = s['website'] ?? '';
      _logoStorageId = s['logoStorageId'];
      _logoUrl = s['logoUrl'];
      _tvLogoStorageId = s['tvLogoStorageId'];
      _tvLogoUrl = s['tvLogoUrl'];
      _showOnSite = s['showOnSite'] as bool? ?? true;
      _showOnTv = s['showOnTv'] as bool? ?? true;
      _showOnFightCard = s['showOnFightCard'] as bool? ?? true;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _websiteController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadLogo() async {
    final authProvider = ref.read(authNotifierProvider.notifier);
    final picker = ImagePicker();
    final XFile? file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 600,
      maxHeight: 600,
    );
    if (file == null) return;

    setState(() => _isUploadingLogo = true);

    try {
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final postUrl = await client.mutation(
        'auth:generateUploadUrl',
        {'token': token},
      );

      final bytes = await file.readAsBytes();
      final uploadResponse = await http.post(
        Uri.parse(postUrl),
        headers: {'Content-Type': 'image/jpeg'},
        body: bytes,
      );

      if (uploadResponse.statusCode != 200) {
        throw Exception('Erro ao enviar imagem.');
      }

      final responseData = jsonDecode(uploadResponse.body);
      final storageId = responseData['storageId'] as String;
      final fileUrl = await client.query(
        'files:getUrl',
        {'storageId': storageId},
        true,
      );

      if (mounted) {
        setState(() {
          _logoStorageId = storageId;
          _logoUrl = fileUrl;
          _isUploadingLogo = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Logotipo enviado com sucesso!')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingLogo = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Erro no upload: ${e.toString().replaceAll('Exception: ', '')}',
            ),
          ),
        );
      }
    }
  }

  Future<void> _pickAndUploadTvLogo() async {
    final authProvider = ref.read(authNotifierProvider.notifier);
    final picker = ImagePicker();
    final XFile? file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1200,
      maxHeight: 675,
    );
    if (file == null) return;

    setState(() => _isUploadingTvLogo = true);

    try {
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final postUrl = await client.mutation(
        'auth:generateUploadUrl',
        {'token': token},
      );

      final bytes = await file.readAsBytes();
      final uploadResponse = await http.post(
        Uri.parse(postUrl),
        headers: {'Content-Type': 'image/jpeg'},
        body: bytes,
      );

      if (uploadResponse.statusCode != 200) {
        throw Exception('Erro ao enviar imagem.');
      }

      final responseData = jsonDecode(uploadResponse.body);
      final storageId = responseData['storageId'] as String;
      final fileUrl = await client.query(
        'files:getUrl',
        {'storageId': storageId},
        true,
      );

      if (mounted) {
        setState(() {
          _tvLogoStorageId = storageId;
          _tvLogoUrl = fileUrl;
          _isUploadingTvLogo = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Imagem do telão enviada com sucesso!')),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingTvLogo = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Erro no upload: ${e.toString().replaceAll('Exception: ', '')}',
            ),
          ),
        );
      }
    }
  }

  void _clearTvLogo() {
    setState(() {
      _tvLogoStorageId = null;
      _tvLogoUrl = null;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (_logoStorageId == null && (_logoUrl == null || _logoUrl!.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, faça upload do logotipo do patrocinador.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;
      if (token == null) throw Exception('Sessão expirada.');

      final payload = <String, dynamic>{
        'token': token,
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'phone': _phoneController.text.trim(),
        'website': _websiteController.text.trim(),
        'showOnSite': _showOnSite,
        'showOnTv': _showOnTv,
        'showOnFightCard': _showOnFightCard,
      };

      if (_logoStorageId != null) {
        payload['logoStorageId'] = _logoStorageId;
      }

      if (_isEditing) {
        payload['tvLogoStorageId'] = _tvLogoStorageId;
        await client.mutation('sponsors:update', {
          ...payload,
          'id': widget.sponsor!['_id'],
        });
      } else {
        if (_tvLogoStorageId != null) {
          payload['tvLogoStorageId'] = _tvLogoStorageId;
        }
        await client.mutation('sponsors:create', payload);
      }

      context.pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Erro ao salvar: ${e.toString().replaceAll('Exception: ', '')}',
            ),
          ),
        );
      }
    }
  }

  InputDecoration _inputDecoration(
    String label, {
    IconData? icon,
    required Color primary,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white54, fontSize: 13),
      prefixIcon:
          icon != null ? Icon(icon, color: Colors.white30, size: 20) : null,
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.04),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(authNotifierProvider);
    final brand = OrgBrandColors.fromRef(ref);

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
                    color: brand.secondary.withValues(alpha: 0.25),
                    width: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: Text(
          _isEditing ? 'Editar Patrocinador' : 'Novo Patrocinador',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          if (!_isSaving)
            TextButton(
              onPressed: _isUploadingLogo ? null : _save,
              child: Text(
                'Salvar',
                style: TextStyle(
                  color: brand.primary,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation(brand.primary),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                // ─── Logo ─────────────────────────────────────────────
                const _SectionHeader(
                  icon: Icons.image_outlined,
                  label: 'LOGOTIPO E IMAGEM DO TELÃO',
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Logo Principal
                    Expanded(
                      child: Column(
                        children: [
                          const Text(
                            'Logo Principal *',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            '(Quadrado)',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 9,
                            ),
                          ),
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: _isUploadingLogo ? null : _pickAndUploadLogo,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 100,
                              height: 100,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.04),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: _logoUrl != null
                                      ? brand.primary.withValues(alpha: 0.5)
                                      : Colors.white.withValues(alpha: 0.08),
                                  width: _logoUrl != null ? 1.5 : 1,
                                ),
                                image: _logoUrl != null
                                    ? DecorationImage(
                                      image: NetworkImage(_logoUrl!),
                                      fit: BoxFit.contain,
                                    )
                                    : null,
                              ),
                              child: _isUploadingLogo
                                  ? Center(
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation(
                                        brand.primary,
                                      ),
                                    ),
                                  )
                                  : _logoUrl == null
                                  ? Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: brand.primary.withValues(alpha: 0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.add_photo_alternate_outlined,
                                          color: brand.primary,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'Enviar logo',
                                        style: TextStyle(
                                          color: Colors.white38,
                                          fontSize: 9,
                                        ),
                                      ),
                                    ],
                                  )
                                  : Align(
                                    alignment: Alignment.bottomRight,
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: const BoxDecoration(
                                          color: Color(0xFF1A1A1A),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.edit_outlined,
                                          color: Colors.white54,
                                          size: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Imagem da TV (Telão)
                    Expanded(
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Para Telão / TV',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (_tvLogoUrl != null) ...[
                                const SizedBox(width: 4),
                                GestureDetector(
                                  onTap: _clearTvLogo,
                                  child: const Icon(
                                    Icons.cancel,
                                    color: Colors.redAccent,
                                    size: 14,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            '(Opcional - Horizontal 16:9)',
                            style: TextStyle(
                              color: Colors.white38,
                              fontSize: 9,
                            ),
                          ),
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap:
                                _isUploadingTvLogo ? null : _pickAndUploadTvLogo,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 140,
                              height: 78, // Aspect ratio ~16:9
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.04),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: _tvLogoUrl != null
                                      ? brand.primary.withValues(alpha: 0.5)
                                      : Colors.white.withValues(alpha: 0.08),
                                  width: _tvLogoUrl != null ? 1.5 : 1,
                                ),
                                image: _tvLogoUrl != null
                                    ? DecorationImage(
                                      image: NetworkImage(_tvLogoUrl!),
                                      fit: BoxFit.contain,
                                    )
                                    : null,
                              ),
                              child: _isUploadingTvLogo
                                  ? Center(
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation(
                                        brand.primary,
                                      ),
                                    ),
                                  )
                                  : _tvLogoUrl == null
                                  ? Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: BoxDecoration(
                                          color: brand.primary.withValues(alpha: 0.1),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.tv_outlined,
                                          color: brand.primary,
                                          size: 18,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      const Text(
                                        'Enviar TV logo',
                                        style: TextStyle(
                                          color: Colors.white38,
                                          fontSize: 9,
                                        ),
                                      ),
                                    ],
                                  )
                                  : Align(
                                    alignment: Alignment.bottomRight,
                                    child: Padding(
                                      padding: const EdgeInsets.all(4),
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: const BoxDecoration(
                                          color: Color(0xFF1A1A1A),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.edit_outlined,
                                          color: Colors.white54,
                                          size: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Center(
                  child: Text(
                    'Se nenhuma imagem de TV for enviada, o telão usará o logotipo principal.',
                    style: TextStyle(color: Colors.white38, fontSize: 10),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 24),

                // ─── Dados da empresa ─────────────────────────────────
                const _SectionHeader(
                  icon: Icons.business_outlined,
                  label: 'DADOS DA EMPRESA',
                ),
                const SizedBox(height: 12),
                _GlassCard(
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _nameController,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                        decoration: _inputDecoration(
                          'Nome da Empresa *',
                          primary: brand.primary,
                          icon: Icons.storefront_outlined,
                        ),
                        validator:
                            (v) =>
                                v == null || v.trim().isEmpty
                                    ? 'Nome é obrigatório'
                                    : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _websiteController,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                        keyboardType: TextInputType.url,
                        decoration: _inputDecoration(
                          'Website (opcional)',
                          primary: brand.primary,
                          icon: Icons.language_outlined,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _phoneController,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                        keyboardType: TextInputType.phone,
                        decoration: _inputDecoration(
                          'Telefone (opcional)',
                          primary: brand.primary,
                          icon: Icons.phone_outlined,
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _emailController,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                        keyboardType: TextInputType.emailAddress,
                        decoration: _inputDecoration(
                          'E-mail (opcional)',
                          primary: brand.primary,
                          icon: Icons.email_outlined,
                        ),
                        validator: (v) => validateEmail(v, required: false),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // ─── Visibilidade ─────────────────────────────────────
                const _SectionHeader(
                  icon: Icons.visibility_outlined,
                  label: 'ONDE EXIBIR',
                ),
                const SizedBox(height: 12),
                _GlassCard(
                  child: Column(
                    children: [
                      _VisibilityTile(
                        icon: Icons.language,
                        label: 'Exibir no Site',
                        subtitle: 'Portal público da academia',
                        value: _showOnSite,
                        onChanged: (v) => setState(() => _showOnSite = v),
                      ),
                      Divider(
                        color: Colors.white.withValues(alpha: 0.06),
                        height: 1,
                      ),
                      _VisibilityTile(
                        icon: Icons.tv,
                        label: 'Exibir no Telão (TV)',
                        subtitle: 'Projeção em eventos ao vivo',
                        value: _showOnTv,
                        onChanged: (v) => setState(() => _showOnTv = v),
                      ),
                      Divider(
                        color: Colors.white.withValues(alpha: 0.06),
                        height: 1,
                      ),
                      _VisibilityTile(
                        icon: Icons.card_membership,
                        label: 'Exibir no Fight Card',
                        subtitle: 'Card de lutas da academia',
                        value: _showOnFightCard,
                        onChanged:
                            (v) => setState(() => _showOnFightCard = v),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                // ─── Botão Salvar ─────────────────────────────────────
                SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: (_isSaving || _isUploadingLogo) ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: brand.primary,
                      foregroundColor: brand.onPrimary,
                      disabledBackgroundColor: brand.primary.withValues(alpha: 0.4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child:
                        _isSaving
                            ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: brand.onPrimary,
                              ),
                            )
                            : Text(
                              _isEditing
                                  ? 'Salvar Alterações'
                                  : 'Cadastrar Patrocinador',
                              style: TextStyle(
                                color: brand.onPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                letterSpacing: 0.3,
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

// ─── Widgets auxiliares ────────────────────────────────────────────────────

class _SectionHeader extends ConsumerWidget {
  final IconData icon;
  final String label;

  const _SectionHeader({required this.icon, required this.label});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brand = OrgBrandColors.fromRef(ref);
    return Row(
      children: [
        Icon(icon, color: brand.primary, size: 16),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }
}

class _GlassCard extends ConsumerWidget {
  final Widget child;

  const _GlassCard({required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF09090B),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _VisibilityTile extends ConsumerWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _VisibilityTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brand = OrgBrandColors.fromRef(ref);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color:
                  value
                      ? brand.primary.withValues(alpha: 0.1)
                      : Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              color: value ? brand.primary : Colors.white24,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: value ? Colors.white : Colors.white54,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(color: Colors.white38, fontSize: 10),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: brand.primary,
            activeTrackColor: brand.primary.withValues(alpha: 0.3),
            inactiveThumbColor: Colors.white30,
            inactiveTrackColor: Colors.white10,
          ),
        ],
      ),
    );
  }
}
