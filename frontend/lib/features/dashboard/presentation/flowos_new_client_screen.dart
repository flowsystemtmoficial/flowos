import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import '../../../core/auth/auth_service.dart';
import '../../../core/network/convex_client.dart';
import '../../../core/widgets/flow_header.dart';

// ─── Apps disponíveis para cadastro ─────────────────────────────────────────
enum ClientApp { guardian, grillflow }

extension ClientAppExt on ClientApp {
  String get label {
    switch (this) {
      case ClientApp.guardian:
        return 'Sentinela GPS';
      case ClientApp.grillflow:
        return 'GrillFlow';
    }
  }

  IconData get icon {
    switch (this) {
      case ClientApp.guardian:
        return Icons.gps_fixed;
      case ClientApp.grillflow:
        return Icons.local_fire_department;
    }
  }

  Color get color {
    switch (this) {
      case ClientApp.guardian:
        return const Color(0xFF007788);
      case ClientApp.grillflow:
        return const Color(0xFFFF4500);
    }
  }
}

class FlowOSNewClientScreen extends ConsumerStatefulWidget {
  const FlowOSNewClientScreen({super.key});

  @override
  ConsumerState<FlowOSNewClientScreen> createState() => _FlowOSNewClientScreenState();
}

class _FlowOSNewClientScreenState extends ConsumerState<FlowOSNewClientScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  // Campos comuns
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  // Campos exclusivos Guardian
  final _documentController = TextEditingController();
  final _notesController = TextEditingController();

  // Campos exclusivos GrillFlow
  final _orgSlugController = TextEditingController();

  ClientApp _selectedApp = ClientApp.guardian;
  bool _isSaving = false;
  bool _obscurePassword = true;
  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;

  // Variáveis para validação e sugestão de username
  bool _isCheckingUsername = false;
  bool? _isUsernameAvailable;
  List<String> _usernameSuggestions = [];
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeInOut);
    _animController.forward();

    // Listener para sugerir nome de usuário ao digitar o nome completo
    _nameController.addListener(_onNameChanged);
  }

  @override
  void dispose() {
    _nameController.removeListener(_onNameChanged);
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _documentController.dispose();
    _notesController.dispose();
    _orgSlugController.dispose();
    _animController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  void _onAppSelected(ClientApp app) {
    if (_selectedApp == app) return;
    setState(() => _selectedApp = app);
    _animController.forward(from: 0);
  }

  void _onNameChanged() {
    final name = _nameController.text.trim();
    if (name.isNotEmpty && _usernameController.text.isEmpty) {
      final suggested = _generateSlug(name).replaceAll('-', '.');
      _usernameController.text = suggested;
      _onUsernameChanged(suggested);
    }
  }

  void _onUsernameChanged(String value) {
    if (_debounceTimer?.isActive ?? false) _debounceTimer?.cancel();
    
    final cleanValue = value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');
    if (cleanValue.isEmpty) {
      setState(() {
        _isUsernameAvailable = null;
        _usernameSuggestions = [];
      });
      return;
    }

    _debounceTimer = Timer(const Duration(milliseconds: 600), () async {
      setState(() => _isCheckingUsername = true);
      try {
        final result = await ref.read(authServiceProvider).checkUsername(cleanValue);
        setState(() {
          _isUsernameAvailable = result['available'] == true;
          _usernameSuggestions = result['suggestions'] != null
              ? List<String>.from(result['suggestions'])
              : [];
        });
      } catch (_) {
        setState(() => _isUsernameAvailable = null);
      } finally {
        setState(() => _isCheckingUsername = false);
      }
    });
  }

  String _generateSlug(String name) {
    return name
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'[^a-z0-9\s-]'), '')
        .replaceAll(RegExp(r'\s+'), '-')
        .replaceAll(RegExp(r'-+'), '-');
  }

  Future<void> _saveGuardianClient() async {
    final email    = _emailController.text.trim();
    final password = _passwordController.text.trim();

    // 1. Cria usuário no sistema de auth próprio
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_jwt_token') ?? '';
    await ref.read(authServiceProvider).createUser(
      token: token,
      email: email,
      password: password,
      role: 'tracker_user',
      username: _usernameController.text.trim().toLowerCase(),
    );

    // 2. Registra o cliente no banco Guardian
    final convex = ref.read(convexClientProvider);
    await convex.mutation('gt_clients:create', {
      'name': _nameController.text.trim(),
      'email': email,
      'phone': _phoneController.text.trim(),
      'document': _documentController.text.trim(),
      'notes': _notesController.text.trim(),
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cliente Guardian cadastrado com sucesso!'),
          backgroundColor: Color(0xFF007788),
        ),
      );
      context.pop();
    }
  }

  Future<void> _saveGrillflowClient() async {
    final email    = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final name     = _nameController.text.trim();

    // 1. Gera o slug do restaurante
    final orgSlug = _orgSlugController.text.trim().isNotEmpty
        ? _orgSlugController.text.trim()
        : _generateSlug(name);

    // 2. Cria usuário no sistema de auth próprio como grill_admin
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_jwt_token') ?? '';
    await ref.read(authServiceProvider).createUser(
      token: token,
      email: email,
      password: password,
      role: 'grill_admin',
      username: _usernameController.text.trim().toLowerCase(),
      organizationSlug: orgSlug,
    );

    final convex = ref.read(convexClientProvider);

    // 3. Cria a organização (restaurante)
    await convex.mutation('grill:createOrganization', {
      'name': name,
      'slug': orgSlug,
    });

    // 4. Cria o usuário GrillFlow como 'owner'
    await convex.mutation('grill:createUser', {
      'email': email,
      'organizationSlug': orgSlug,
      'role': 'owner',
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cliente GrillFlow cadastrado com sucesso!'),
          backgroundColor: Color(0xFFFF4500),
        ),
      );
      context.pop();
    }
  }

  Future<void> _saveClient() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      if (_selectedApp == ClientApp.guardian) {
        await _saveGuardianClient();
      } else {
        await _saveGrillflowClient();
      }
    } catch (e) {
      if (mounted) {
        String errorMsg = e is AuthException ? e.message : e.toString();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $errorMsg'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _selectedApp.color;

    return Scaffold(
      backgroundColor: const Color(0xFF0B0C10),
      appBar: FlowHeader(
        title: 'CADASTRAR CLIENTE',
        icon: Icons.person_add,
        automaticallyImplyLeading: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Seletor de App ──────────────────────────────────────────
                const Text(
                  'SELECIONE O APP DO CLIENTE',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: ClientApp.values.map((app) {
                    final selected = _selectedApp == app;
                    final isFirst = app == ClientApp.values.first;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: isFirst ? 8 : 0),
                        child: GestureDetector(
                          onTap: () => _onAppSelected(app),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
                            decoration: BoxDecoration(
                              color: selected ? app.color.withValues(alpha: 0.12) : const Color(0xFF1F2833),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected ? app.color : Colors.white.withValues(alpha: 0.07),
                                width: selected ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  app.icon,
                                  color: selected ? app.color : Colors.white30,
                                  size: 30,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  app.label,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: selected ? app.color : Colors.white38,
                                    fontSize: 13,
                                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 28),

                // ── Label formulário ────────────────────────────────────────
                const Text(
                  'DADOS DO NOVO CLIENTE',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 12),

                // ── Card do formulário com fade ao trocar de app ────────────
                FadeTransition(
                  opacity: _fadeAnim,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F2833),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.15),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        // Campos comuns
                        _buildTextField(
                          controller: _nameController,
                          label: _selectedApp == ClientApp.grillflow
                              ? 'Nome do Responsável / Restaurante'
                              : 'Nome Completo',
                          icon: Icons.person,
                          accentColor: accent,
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _usernameController,
                          style: const TextStyle(color: Colors.white, fontSize: 15),
                          onChanged: _onUsernameChanged,
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return 'Campo obrigatório';
                            if (_isUsernameAvailable == false) return 'Nome de usuário indisponível';
                            return null;
                          },
                          decoration: _inputDecoration(
                            label: 'Nome de Usuário (Username)',
                            icon: Icons.alternate_email,
                            accentColor: accent,
                            helperText: _isUsernameAvailable == true 
                                ? 'Disponível!' 
                                : null,
                            suffix: _isCheckingUsername
                                ? const Padding(
                                    padding: EdgeInsets.all(12.0),
                                    child: SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 1.5),
                                    ),
                                  )
                                : (_isUsernameAvailable != null
                                    ? Icon(
                                        _isUsernameAvailable! ? Icons.check_circle : Icons.error,
                                        color: _isUsernameAvailable! ? Colors.green : Colors.redAccent,
                                      )
                                    : null),
                          ),
                        ),
                        if (_isUsernameAvailable == false && _usernameSuggestions.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                const Text(
                                  'Sugestões: ',
                                  style: TextStyle(color: Colors.white54, fontSize: 13, height: 1.8),
                                ),
                                ..._usernameSuggestions.map((suggestion) {
                                  return ActionChip(
                                    label: Text(
                                      suggestion,
                                      style: TextStyle(color: accent, fontWeight: FontWeight.bold),
                                    ),
                                    backgroundColor: accent.withValues(alpha: 0.08),
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    side: BorderSide(color: accent.withValues(alpha: 0.3)),
                                    onPressed: () {
                                      setState(() {
                                        _usernameController.text = suggestion;
                                        _isUsernameAvailable = true;
                                        _usernameSuggestions = [];
                                      });
                                    },
                                  );
                                }),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: _phoneController,
                          label: 'Telefone / WhatsApp',
                          icon: Icons.phone,
                          keyboardType: TextInputType.phone,
                          accentColor: accent,
                          validator: (v) => (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null,
                        ),
                        const SizedBox(height: 16),
                        _buildTextField(
                          controller: _emailController,
                          label: 'E-mail de Acesso',
                          icon: Icons.email,
                          keyboardType: TextInputType.emailAddress,
                          accentColor: accent,
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return 'Campo obrigatório';
                            if (!v.contains('@')) return 'E-mail inválido';
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),

                        // Campo Senha
                        TextFormField(
                          controller: _passwordController,
                          obscureText: _obscurePassword,
                          style: const TextStyle(color: Colors.white, fontSize: 15),
                          validator: (v) {
                            if (v == null || v.isEmpty) return 'Defina uma senha de acesso';
                            if (v.length < 6) return 'Mínimo 6 caracteres';
                            return null;
                          },
                          decoration: _inputDecoration(
                            label: 'Senha de Acesso do Cliente',
                            icon: Icons.lock,
                            accentColor: accent,
                            suffix: IconButton(
                              icon: Icon(
                                _obscurePassword ? Icons.visibility_off : Icons.visibility,
                                color: Colors.white38,
                              ),
                              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                            ),
                          ),
                        ),

                        // ── Campos extras Guardian ─────────────────────────
                        if (_selectedApp == ClientApp.guardian) ...[
                          const SizedBox(height: 16),
                          _buildTextField(
                            controller: _documentController,
                            label: 'CPF ou CNPJ',
                            icon: Icons.badge_outlined,
                            keyboardType: TextInputType.number,
                            accentColor: accent,
                            validator: (v) => (v == null || v.trim().isEmpty) ? 'Campo obrigatório' : null,
                          ),
                          const SizedBox(height: 16),
                          _buildTextField(
                            controller: _notesController,
                            label: 'Observações (Opcional)',
                            icon: Icons.note_alt_outlined,
                            accentColor: accent,
                            maxLines: 3,
                          ),
                        ],

                        // ── Campos extras GrillFlow ────────────────────────
                        if (_selectedApp == ClientApp.grillflow) ...[
                          // Apenas Nome completo, Telefone, Email, Senha de Acesso
                          // (O Slug será gerado automaticamente a partir do nome)
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 32),

                // ── Botão Salvar ────────────────────────────────────────────
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _saveClient,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      disabledBackgroundColor: accent.withValues(alpha: 0.3),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 4,
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(_selectedApp.icon, color: Colors.white, size: 20),
                              const SizedBox(width: 10),
                              Text(
                                'CADASTRAR NO ${_selectedApp.label.toUpperCase()}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.1,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required Color accentColor,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    String? helperText,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: _inputDecoration(
        label: label,
        icon: icon,
        accentColor: accentColor,
        helperText: helperText,
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    required Color accentColor,
    Widget? suffix,
    String? helperText,
  }) {
    return InputDecoration(
      labelText: label,
      helperText: helperText,
      helperStyle: const TextStyle(color: Colors.white38, fontSize: 11),
      labelStyle: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 14),
      prefixIcon: Icon(icon, color: Colors.white.withValues(alpha: 0.4), size: 20),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFF0B0C10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.05)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: accentColor, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    );
  }
}
