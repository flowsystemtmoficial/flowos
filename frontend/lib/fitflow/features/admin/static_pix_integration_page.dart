import 'dart:ui';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/widgets/animated_background.dart';
import 'package:go_router/go_router.dart';

class StaticPixIntegrationPage extends ConsumerStatefulWidget {
  const StaticPixIntegrationPage({super.key});

  @override
  ConsumerState<StaticPixIntegrationPage> createState() => _StaticPixIntegrationPageState();
}

class _StaticPixIntegrationPageState extends ConsumerState<StaticPixIntegrationPage>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  String? _error;

  final _pixKeyController = TextEditingController();
  final _pixRecipientNameController = TextEditingController();
  final _pixRecipientCpfController = TextEditingController();
  final _pixBankController = TextEditingController();
  final _pixIdentifierController = TextEditingController();
  final _pixCityController = TextEditingController();
  final _pixCopiaEColaController = TextEditingController();

  late final AnimationController _contentAnimationController;

  @override
  void initState() {
    super.initState();

    _contentAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _loadConfigs();
  }

  @override
  void dispose() {
    _pixKeyController.dispose();
    _pixRecipientNameController.dispose();
    _pixRecipientCpfController.dispose();
    _pixBankController.dispose();
    _pixIdentifierController.dispose();
    _pixCityController.dispose();
    _pixCopiaEColaController.dispose();
    _contentAnimationController.dispose();
    super.dispose();
  }

  Future<void> _loadConfigs() async {
    setState(() => _isLoading = true);
    _error = null;

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      final staticPix = await client.query('cts:getStaticPixConfig', {
        'token': token,
      });

      if (staticPix != null) {
        _pixKeyController.text = staticPix['pixKey'] ?? '';
        _pixRecipientNameController.text = staticPix['pixRecipientName'] ?? '';
        _pixRecipientCpfController.text = staticPix['pixRecipientCpf'] ?? '';
        _pixBankController.text = staticPix['pixBank'] ?? '';
        _pixIdentifierController.text = staticPix['pixIdentifier'] ?? '';
        _pixCityController.text = staticPix['pixCity'] ?? '';
        _pixCopiaEColaController.text = staticPix['pixCopiaECola'] ?? '';
      }

      if (mounted) {
        setState(() => _isLoading = false);
        await _contentAnimationController.forward();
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

  Future<void> _saveStaticPix() async {
    setState(() => _isLoading = true);

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      await client.mutation('cts:updateStaticPixConfig', {
        'token': token,
        'pixKey': _pixKeyController.text.trim().isEmpty ? null : _pixKeyController.text.trim(),
        'pixRecipientName': _pixRecipientNameController.text.trim().isEmpty ? null : _pixRecipientNameController.text.trim(),
        'pixRecipientCpf': _pixRecipientCpfController.text.trim().isEmpty ? null : _pixRecipientCpfController.text.trim(),
        'pixBank': _pixBankController.text.trim().isEmpty ? null : _pixBankController.text.trim(),
        'pixIdentifier': _pixIdentifierController.text.trim().isEmpty ? null : _pixIdentifierController.text.trim(),
        'pixCity': _pixCityController.text.trim().isEmpty ? null : _pixCityController.text.trim(),
        'pixCopiaECola': _pixCopiaEColaController.text.trim().isEmpty ? null : _pixCopiaEColaController.text.trim(),
      });

      await _loadConfigs();
      _showSnackBar('Configurações de PIX Estático salvas!', Colors.greenAccent.shade700);
    } catch (e) {
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  void _showSnackBar(String text, Color bgColor) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildAnimatedWidget({required int delay, required Widget child}) {
    final animation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _contentAnimationController,
        curve: Interval(
          (delay / 1000).clamp(0.0, 1.0),
          ((delay + 400) / 1000).clamp(0.0, 1.0),
          curve: Curves.easeOutCubic,
        ),
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, widget) {
        return Opacity(
          opacity: animation.value,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - animation.value)),
            child: widget,
          ),
        );
      },
      child: child,
    );
  }

  Widget _buildGlassContainer({required Widget child, EdgeInsetsGeometry? padding}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.08),
              width: 1.0,
            ),
          ),
          child: child,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      prefixIcon: Icon(icon, color: Colors.white54, size: 20),
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white54, fontSize: 14),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.02),
      contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFFFF6D00), width: 1.5),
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
        title: const Text(
          'Pix Manual',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
      ),
      body: AnimatedBackground(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6D00)),
                ),
              )
            : SafeArea(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 40.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null)
                        _buildAnimatedWidget(
                          delay: 0,
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            margin: const EdgeInsets.only(bottom: 24),
                            decoration: BoxDecoration(
                              color: Colors.redAccent.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.redAccent.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              _error!,
                              style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                            ),
                          ),
                        ),

                      _buildAnimatedWidget(
                        delay: 100,
                        child: _buildGlassContainer(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Forma de Pix tradicional. O aluno realiza a transferência manual e precisa enviar o comprovante para que o administrador realize a baixa manualmente.',
                                style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                              ),
                              const SizedBox(height: 24),
                              TextFormField(
                                controller: _pixKeyController,
                                style: const TextStyle(color: Colors.white, fontSize: 15),
                                decoration: _inputDecoration(
                                  'Chave Pix (E-mail, Telefone, CNPJ ou Aleatória)',
                                  Icons.qr_code_scanner,
                                ),
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _pixRecipientNameController,
                                style: const TextStyle(color: Colors.white, fontSize: 15),
                                decoration: _inputDecoration(
                                  'Nome do Beneficiário',
                                  Icons.person_outline,
                                ),
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _pixRecipientCpfController,
                                style: const TextStyle(color: Colors.white, fontSize: 15),
                                decoration: _inputDecoration(
                                  'CPF ou CNPJ do Beneficiário',
                                  Icons.assignment_ind_outlined,
                                ),
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _pixBankController,
                                style: const TextStyle(color: Colors.white, fontSize: 15),
                                decoration: _inputDecoration(
                                  'Banco / Instituição',
                                  Icons.account_balance_outlined,
                                ),
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _pixCityController,
                                style: const TextStyle(color: Colors.white, fontSize: 15),
                                decoration: _inputDecoration(
                                  'Cidade do Recebedor',
                                  Icons.location_city_outlined,
                                ),
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _pixIdentifierController,
                                style: const TextStyle(color: Colors.white, fontSize: 15),
                                decoration: _inputDecoration(
                                  'Identificador Opcional (Ex: FFCT)',
                                  Icons.label_outline,
                                ),
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _pixCopiaEColaController,
                                maxLines: 3,
                                style: const TextStyle(color: Colors.white, fontSize: 13),
                                decoration: _inputDecoration(
                                  'Código Copia e Cola Estático (Opcional)',
                                  Icons.content_paste,
                                ),
                              ),
                              const SizedBox(height: 24),
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFFFF6D00), Color(0xFFFF3D00)],
                                  ),
                                ),
                                child: ElevatedButton(
                                  onPressed: _saveStaticPix,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    padding: const EdgeInsets.symmetric(vertical: 16),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: const Text(
                                    'Salvar Configurações Pix Estático',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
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
}
