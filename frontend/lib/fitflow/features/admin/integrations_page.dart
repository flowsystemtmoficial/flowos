import 'dart:ui';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/widgets/animated_background.dart';
import '../../core/auth/auth_provider.dart';
import 'package:go_router/go_router.dart';

class IntegrationsPage extends ConsumerStatefulWidget {
  const IntegrationsPage({super.key});

  @override
  ConsumerState<IntegrationsPage> createState() => _IntegrationsPageState();
}

class _IntegrationsPageState extends ConsumerState<IntegrationsPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  bool _isLoading = true;
  String? _error;

  bool _isMpConfigured = false;
  bool _isPixConfigured = false;
  bool _isVzapsConfigured = false;

  late final AnimationController _contentAnimationController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _contentAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _loadSummary();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _contentAnimationController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadSummary(isBackground: true);
    }
  }

  Future<void> _loadSummary({bool isBackground = false}) async {
    if (!isBackground) {
      setState(() => _isLoading = true);
    }
    _error = null;

    try {
      final authProvider = ref.read(authNotifierProvider.notifier);
      final token = await authProvider.authService.getToken();
      final client = authProvider.authService.client;

      if (token == null) throw Exception('Token não encontrado.');

      // Mp Status
      final mpStatus = await client.query('cts:getMercadoPagoStatus', {'token': token});
      _isMpConfigured = mpStatus?['configured'] ?? false;

      // Pix Status
      final staticPix = await client.query('cts:getStaticPixConfig', {'token': token});
      _isPixConfigured = staticPix != null && (staticPix['pixKey']?.isNotEmpty ?? false);

      // VZaps Status
      final vzapsConfig = await client.query('cts:getVzapsConfig', {'token': token});
      _isVzapsConfigured = vzapsConfig?['vzapsEnabled'] ?? false;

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

  Widget _buildIntegrationCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required String status,
    required Color statusColor,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
          child: Material(
            color: Colors.white.withValues(alpha: 0.03),
            child: InkWell(
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.08),
                    width: 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(icon, color: statusColor, size: 28),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: statusColor.withValues(alpha: 0.2),
                              width: 1,
                            ),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Icon(
                          Icons.arrow_forward_ios,
                          color: Colors.white.withValues(alpha: 0.2),
                          size: 14,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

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
          'Integrações',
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
                        child: _buildIntegrationCard(
                          title: 'Mercado Pago',
                          subtitle: 'Pix Dinâmico e Baixa Automática',
                          icon: Icons.payments_outlined,
                          status: _isMpConfigured ? 'ATIVO' : 'PENDENTE',
                          statusColor: _isMpConfigured ? Colors.greenAccent : Colors.orangeAccent,
                          onTap: () => context.push('/admin/perfil/integracoes/mercado-pago').then((_) => _loadSummary()),
                        ),
                      ),

                      _buildAnimatedWidget(
                        delay: 200,
                        child: _buildIntegrationCard(
                          title: 'Pix Manual',
                          subtitle: 'Transferência direta via Chave Pix',
                          icon: Icons.qr_code_scanner,
                          status: _isPixConfigured ? 'CONFIGURADO' : 'PENDENTE',
                          statusColor: _isPixConfigured ? Colors.greenAccent : Colors.orangeAccent,
                          onTap: () => context.push('/admin/perfil/integracoes/pix').then((_) => _loadSummary()),
                        ),
                      ),

                      _buildAnimatedWidget(
                        delay: 300,
                        child: _buildIntegrationCard(
                          title: 'WhatsApp (VZaps)',
                          subtitle: 'Notificações e Cobranças Automáticas',
                          icon: Icons.phone_android,
                          status: _isVzapsConfigured ? 'CONECTADO' : 'PENDENTE',
                          statusColor: _isVzapsConfigured ? Colors.greenAccent : Colors.orangeAccent,
                          onTap: () => context.push('/admin/perfil/integracoes/vzaps').then((_) => _loadSummary()),
                        ),
                      ),

                      const SizedBox(height: 24),
                      _buildAnimatedWidget(
                        delay: 400,
                        child: const Text(
                          'Selecione uma integração para configurar os detalhes, testar a conexão ou remover as credenciais salvas.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white38,
                            fontSize: 12,
                            height: 1.5,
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
