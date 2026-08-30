import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/auth/auth_service.dart';
import '../../../../core/auth/auth_provider.dart';
import '../../../../core/auth/fga_permissions.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/widgets/holographic_loader.dart';
import '../../domain/tracking_provider.dart';

/// Widget Gate que intercepta a navegação no flavor Tracker (Sentinela GPS)
/// se o cliente não possuir nenhum rastreador configurado/instalado em sua conta.
/// Exibe uma tela de espera criativa e imersiva ("Em Manutenção/Aguardando Ativação")
/// e impede a livre navegação pelo dashboard.
class TrackerSetupGate extends ConsumerWidget {
  final Widget child;

  const TrackerSetupGate({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);

    if (config.flavor != Flavor.tracker) {
      return child;
    }

    return _PrimaryTrackerSync(child: _buildGateContent(ref, child));
  }

  Widget _buildGateContent(WidgetRef ref, Widget child) {
    final currentUser = ref.watch(currentUserProvider);
    final email = currentUser?.email;

    final isAdmin = email != null && getPermissions(email).hasFullAdmin;
    if (isAdmin) {
      return child;
    }

    final asyncTrackers = ref.watch(installedTrackingStreamProvider);
    final cachedTrackers = asyncTrackers.valueOrNull;

    if (cachedTrackers != null && cachedTrackers.isNotEmpty) {
      return child;
    }

    return asyncTrackers.when(
      loading: () => const Scaffold(
        backgroundColor: Colors.transparent,
        body: HolographicLoader(
          text: 'VERIFICANDO DISPOSITIVOS...',
          icon: Icons.satellite_alt_rounded,
        ),
      ),
      error: (err, stack) {
        debugPrint('[TrackerSetupGate] Erro ao carregar rastreadores: $err');
        return child;
      },
      data: (trackers) {
        if (trackers.isNotEmpty) {
          return child;
        }

        return const _PendingSetupScreen();
      },
    );
  }
}

class _PrimaryTrackerSync extends ConsumerStatefulWidget {
  final Widget child;

  const _PrimaryTrackerSync({required this.child});

  @override
  ConsumerState<_PrimaryTrackerSync> createState() => _PrimaryTrackerSyncState();
}

class _PrimaryTrackerSyncState extends ConsumerState<_PrimaryTrackerSync> {
  String? _lastTrackerIdsKey;
  bool _syncScheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncPrimaryTracker());
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<TrackerModel>>>(
      installedTrackingStreamProvider,
      (_, next) => _syncPrimaryTracker(next.valueOrNull),
    );
    return widget.child;
  }

  void _syncPrimaryTracker([List<TrackerModel>? trackers]) {
    final list = trackers ?? ref.read(installedTrackingStreamProvider).valueOrNull ?? [];
    if (list.isEmpty) return;

    final idsKey = list.map((t) => t.id).join(',');
    if (idsKey == _lastTrackerIdsKey || _syncScheduled) return;
    _lastTrackerIdsKey = idsKey;
    _syncScheduled = true;

    Future.microtask(() {
      _syncScheduled = false;
      if (!mounted) return;
      unawaited(applyPrimaryTrackerSelection(
        trackers: list,
        selectedId: ref.read(selectedTrackerIdProvider),
        onSelect: (id) => ref.read(selectedTrackerIdProvider.notifier).state = id,
        resolvePrimaryId: () => readPrimaryTrackerIdCore(
          userEmail: ref.read(currentUserProvider)?.email,
          fetchUserContext: () => ref.read(userContextProvider.future),
        ),
      ));
    });
  }
}

/// Tela de Onboarding/Manutenção quando nenhum rastreador está associado à conta.
class _PendingSetupScreen extends ConsumerStatefulWidget {
  const _PendingSetupScreen();

  @override
  ConsumerState<_PendingSetupScreen> createState() => _PendingSetupScreenState();
}

class _PendingSetupScreenState extends ConsumerState<_PendingSetupScreen> {
  bool _isLoggingOut = false;

  Future<void> _handleLogout() async {
    if (_isLoggingOut) return;
    setState(() => _isLoggingOut = true);
    try {
      await ref.read(authStateProvider.notifier).logout();
    } catch (e) {
      debugPrint('Erro ao deslogar: $e');
    } finally {
      if (mounted) setState(() => _isLoggingOut = false);
    }
  }

  Future<void> _launchWhatsApp() async {
    // Número padrão do Assis / Suporte do Sentinela
    const phone = '+55 85 9256-1795';
    final uri = Uri.parse(
      'https://wa.me/${phone.replaceAll(RegExp(r'[^0-9]'), '')}',
    );

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Não foi possível abrir o WhatsApp de suporte.'),
            backgroundColor: Colors.red.withValues(alpha: 0.8),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 480),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Logo / Cabeçalho
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.security_rounded,
                        color: Color(0xFF00F0FF),
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'SENTINELA GPS',
                        style: GoogleFonts.orbitron(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 3.0,
                          shadows: [
                            const Shadow(
                              color: Color(0xFF00F0FF),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 48),

                  // Radar Animado de Busca de Sinal
                  const _RadarPing(color: Color(0xFF00F0FF)),
                  const SizedBox(height: 36),

                  // Status de Conexão
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00F0FF).withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(50),
                      border: Border.all(
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 8,
                          height: 8,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: Color(0xFF00F0FF),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'AGUARDANDO ATIVAÇÃO DE SINAL',
                          style: GoogleFonts.inter(
                            color: const Color(0xFF00F0FF),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Título principal
                  Text(
                    'Dispositivo Pendente',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Card Glassmorphic com Explicação
                  ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF16161C).withValues(alpha: 0.75),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.07),
                            width: 1.0,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Olá!',
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Identificamos que a sua conta foi criada com sucesso, porém ainda não há nenhum rastreador Sentinela GPS configurado ou vinculado ao seu veículo.',
                              style: GoogleFonts.inter(
                                color: Colors.white.withValues(alpha: 0.6),
                                fontSize: 13.5,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Se a instalação física do aparelho já foi feita ou está agendada, o sinal de satélite aparecerá automaticamente aqui em breve. Fique tranquilo.',
                              style: GoogleFonts.inter(
                                color: Colors.white.withValues(alpha: 0.6),
                                fontSize: 13.5,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),

                  // Botões de Ação
                  Column(
                    children: [
                      // Botão de Suporte
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _launchWhatsApp,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF25D366),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.chat_bubble_rounded, size: 20),
                              const SizedBox(width: 10),
                              Text(
                                'FALAR COM O SUPORTE',
                                style: GoogleFonts.inter(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13.5,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Botão de Sair
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: OutlinedButton(
                          onPressed: _isLoggingOut ? null : _handleLogout,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFEF4444),
                            side: BorderSide(
                              color: const Color(0xFFEF4444).withValues(alpha: 0.35),
                              width: 1.5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: _isLoggingOut
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFFEF4444),
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.logout_rounded, size: 20),
                                    const SizedBox(width: 10),
                                    Text(
                                      'SAIR DA CONTA',
                                      style: GoogleFonts.inter(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13.5,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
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
  }
}

/// Widget interno para desenho do sonar do radar.
class _RadarPing extends StatefulWidget {
  final Color color;

  const _RadarPing({this.color = const Color(0xFF00F0FF)});

  @override
  State<_RadarPing> createState() => _RadarPingState();
}

class _RadarPingState extends State<_RadarPing> with TickerProviderStateMixin {
  late AnimationController _sweepController;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _sweepController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _sweepController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_sweepController, _pulseController]),
      builder: (context, child) {
        return Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: const Size(180, 180),
              painter: _RadarPainter(
                angle: _sweepController.value * 2 * 3.141592653589793,
                pulse: _pulseController.value,
                color: widget.color,
              ),
            ),
            // Ícone central brilhando
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF0B0C10),
                border: Border.all(
                  color: widget.color.withValues(alpha: 0.5),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: widget.color.withValues(alpha: 0.3),
                    blurRadius: 12,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: Icon(
                Icons.satellite_alt_rounded,
                color: widget.color,
                size: 24,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// CustomPainter para desenhar as linhas de grade e o varrido circular.
class _RadarPainter extends CustomPainter {
  final double angle;
  final double pulse;
  final Color color;

  _RadarPainter({required this.angle, required this.pulse, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Linhas de grade estáticas
    final gridPaint = Paint()
      ..color = color.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawCircle(center, radius * 0.35, gridPaint);
    canvas.drawCircle(center, radius * 0.7, gridPaint);
    canvas.drawCircle(center, radius, gridPaint);

    canvas.drawLine(Offset(center.dx - radius, center.dy), Offset(center.dx + radius, center.dy), gridPaint);
    canvas.drawLine(Offset(center.dx, center.dy - radius), Offset(center.dx, center.dy + radius), gridPaint);

    // Pulso circular expandindo
    final pulsePaint = Paint()
      ..color = color.withValues(alpha: (1.0 - pulse) * 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawCircle(center, radius * pulse, pulsePaint);

    // Varrido gradiente em leque (Sweep)
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        center: Alignment.center,
        colors: [
          color.withValues(alpha: 0.0),
          color.withValues(alpha: 0.22),
          color.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.5, 1.0],
        transform: GradientRotation(angle),
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, radius, sweepPaint);
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) {
    return oldDelegate.angle != angle || oldDelegate.pulse != pulse || oldDelegate.color != color;
  }
}
