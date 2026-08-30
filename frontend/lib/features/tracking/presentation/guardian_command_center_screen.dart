import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../core/auth/auth_service.dart';
import 'widgets/guardian_vehicle_carousel.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/widgets/billing_gate.dart';
import '../../../core/widgets/touch_scale_effect.dart';
import '../../../core/widgets/status_pulse_led.dart';
import '../../../core/widgets/holographic_loader.dart';
import '../../../core/widgets/flow_command_center_header.dart';
import '../domain/tracking_provider.dart';
import '../data/tracking_sse_service.dart';
import '../../../core/utils/url_helper.dart';

final hasRedirectedToMapOnLoginProvider = StateProvider<bool>((ref) {
  ref.watch(authStateProvider);
  return false;
});

class GuardianCommandCenterScreen extends ConsumerStatefulWidget {
  const GuardianCommandCenterScreen({super.key});

  @override
  ConsumerState<GuardianCommandCenterScreen> createState() => _GuardianCommandCenterScreenState();
}

class _GuardianCommandCenterScreenState extends ConsumerState<GuardianCommandCenterScreen> {
  bool _isLoading = true;
  bool _imagesLoaded = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 350), () {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_imagesLoaded) {
      _preloadAssets();
    }
  }

  Future<void> _preloadAssets() async {
    try {
      await Future.wait([
        precacheImage(const AssetImage('assets/capas/guardian/cover_map.jpg'), context),
        precacheImage(const AssetImage('assets/capas/guardian/cover_history.jpg'), context),
        precacheImage(const AssetImage('assets/capas/guardian/cover_commands.jpg'), context),
        precacheImage(const NetworkImage('https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&w=150&q=80'), context),
      ]);
    } catch (e) {
      // Ignora erro caso o usuário esteja sem internet para os avatares
    }
    
    if (mounted) {
      setState(() {
        _imagesLoaded = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(settingsProvider);
    final hasRedirected = ref.watch(hasRedirectedToMapOnLoginProvider);

    if (settingsAsync.value?.openMapOnLogin == true && !hasRedirected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(hasRedirectedToMapOnLoginProvider.notifier).state = true;
          context.go('/map');
        }
      });
    }

    if (_isLoading || !_imagesLoaded) {
      return const Scaffold(
        backgroundColor: Colors.transparent,
        body: HolographicLoader(
          text: 'INICIALIZANDO SENTINELA GPS...',
          icon: Icons.settings_remote,
        ),
      );
    }

    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;

    double padding = 20.0;
    if (screenWidth >= 900) {
      padding = 40.0;
    } else if (screenWidth >= 600) {
      padding = 30.0;
    }

    final bool isWeb = screenWidth >= 900;
    final int crossAxisCount = isWeb ? 2 : 1;
    final double cardHeight = isWeb ? 220.0 : 160.0;

    final double gridWidth = screenWidth - (padding * 2);
    final double totalSpacing = (crossAxisCount - 1) * 16.0;
    final double cellWidth = (gridWidth - totalSpacing) / crossAxisCount;
    final double childAspectRatio = cellWidth / cardHeight;

    final selectedId = ref.watch(selectedTrackerIdProvider);
    final trackers = ref.watch(mergedTrackingStreamProvider).valueOrNull ?? [];
    final activeTracker = pickActiveTracker(trackers, selectedId);
    final lat = activeTracker?.latitude ?? 0.0;
    final lng = activeTracker?.longitude ?? 0.0;
    final mapPreviewUrl = buildVehicleStaticMapUrl(
      latitude: lat,
      longitude: lng,
      mapType: 'satellite',
      zoom: 17,
      height: 640,
    );
    final mapSubtitle = lat != 0.0 && lng != 0.0
        ? ref.watch(geocodeProvider((latitude: lat, longitude: lng))).maybeWhen(
            data: (address) => address,
            orElse: () => 'Rastreamento em tempo real',
          )
        : 'Sem sinal GPS';

    final latestTrip = ref.watch(latestVehicleTripProvider).valueOrNull;
    final historyPreviewUrl = latestTrip != null
        ? buildTripStaticMapUrl(
            latestTrip,
            mapType: 'satellite',
            height: 640,
            pathColor: '0xa855f7',
          )
        : '';
    final historySubtitle = latestTrip != null
        ? '${latestTrip.distance.toStringAsFixed(1)} km · ${DateFormat('dd/MM, HH:mm').format(DateTime.fromMillisecondsSinceEpoch(latestTrip.startTime))}'
        : 'Relatórios de rotas e posições';

    CommandModel? lastCommand;
    if (activeTracker?.vehicleId != null) {
      final commands = ref.watch(vehicleCommandsProvider(activeTracker!.vehicleId!)).valueOrNull;
      if (commands != null && commands.isNotEmpty) {
        lastCommand = commands.first;
      }
    }

    final isBlocked = activeTracker?.isBlocked ?? false;
    final commandsSubtitle = activeTracker == null
        ? 'Envio de comandos, bloqueios e áreas seguras'
        : lastCommand != null
            ? '${isBlocked ? 'Motor bloqueado' : 'Motor liberado'} · ${lastCommand.label}'
            : isBlocked
                ? 'Motor bloqueado · Toque para gerenciar'
                : 'Motor liberado · Pronto para comandos';

    final modules = [
      _ModuleItem(
        title: 'Mapa',
        subtitle: mapSubtitle,
        eyebrow: 'MONITORAMENTO',
        route: '/map',
        isPush: true,
        glowColor: const Color(0xFF00F0FF), // Cyan Neon
        coverPath: 'assets/capas/guardian/cover_map.jpg',
        liveMapUrl: mapPreviewUrl.isNotEmpty ? mapPreviewUrl : null,
      ),
      _ModuleItem(
        title: 'Histórico',
        subtitle: historySubtitle,
        eyebrow: 'REGISTROS',
        route: '/history',
        isPush: true,
        glowColor: const Color(0xFFA855F7), // Roxo Neon
        coverPath: 'assets/capas/guardian/cover_history.jpg',
        liveMapUrl: historyPreviewUrl.isNotEmpty ? historyPreviewUrl : null,
      ),
      _ModuleItem(
        title: 'Comandos',
        subtitle: commandsSubtitle,
        eyebrow: 'CONTROLE REMOTO',
        route: '/commands',
        isPush: true,
        glowColor: isBlocked ? const Color(0xFFEF4444) : const Color(0xFF10B981),
        coverPath: 'assets/capas/guardian/cover_commands.jpg',
        liveCover: activeTracker != null
            ? _CommandsModuleCover(
                isBlocked: isBlocked,
                ignition: activeTracker.ignition,
                lastCommand: lastCommand,
              )
            : null,
      ),
    ];

    return BillingGate(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              const SliverToBoxAdapter(
                child: FlowCommandCenterHeader(
                  title: 'Sentinela GPS',
                  glowColor: Color(0xFF00F0FF),
                ),
              ),
              
              // Seção de Telemetria Principal
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(padding, 24, padding, 0),
                  child: const GuardianVehicleCarousel(),
                ),
              ),

              SliverPadding(
                padding: EdgeInsets.only(
                  left: padding,
                  right: padding,
                  top: 30.0,
                  bottom: 40.0,
                ),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: crossAxisCount,
                    crossAxisSpacing: 16.0,
                    mainAxisSpacing: 16.0,
                    childAspectRatio: childAspectRatio,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final mod = modules[index];
                      return TouchScaleEffect(
                        onTap: () {
                          if (mod.isPush) {
                            context.push(mod.route);
                          } else {
                            context.go(mod.route);
                          }
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: mod.glowColor.withValues(alpha: 0.06),
                                blurRadius: 16,
                                spreadRadius: 0.5,
                              ),
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.3),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            clipBehavior: Clip.antiAlias,
                            child: Stack(
                              fit: StackFit.expand,
                              clipBehavior: Clip.hardEdge,
                              children: [
                                if (mod.liveCover != null)
                                  mod.liveCover!
                                else if (mod.liveMapUrl != null)
                                  Image.network(
                                    normalizeUrl(mod.liveMapUrl!),
                                    fit: BoxFit.cover,
                                    alignment: Alignment.center,
                                    width: double.infinity,
                                    height: double.infinity,
                                    errorBuilder: (_, __, ___) => Image.asset(
                                      mod.coverPath,
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      height: double.infinity,
                                    ),
                                    loadingBuilder: (context, child, progress) {
                                      if (progress == null) return child;
                                      return Container(
                                        color: const Color(0xFF0D1117),
                                        alignment: Alignment.center,
                                        child: SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: mod.glowColor.withValues(alpha: 0.7),
                                          ),
                                        ),
                                      );
                                    },
                                  )
                                else
                                  Container(
                                    color: const Color(0xFF16161C).withValues(alpha: 0.92),
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: FractionallySizedBox(
                                        widthFactor: 0.65,
                                        heightFactor: 1,
                                        child: ShaderMask(
                                          shaderCallback: (rect) {
                                            return LinearGradient(
                                              begin: Alignment.centerRight,
                                              end: Alignment.centerLeft,
                                              colors: [
                                                Colors.black.withValues(alpha: 0.35),
                                                Colors.transparent,
                                              ],
                                            ).createShader(rect);
                                          },
                                          blendMode: BlendMode.dstIn,
                                          child: Image.asset(
                                            mod.coverPath,
                                            fit: BoxFit.cover,
                                            width: double.infinity,
                                            height: double.infinity,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                if (mod.liveMapUrl != null || mod.liveCover != null)
                                  DecoratedBox(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.centerLeft,
                                        end: Alignment.centerRight,
                                        colors: mod.liveCover != null
                                            ? [
                                                Colors.black.withValues(alpha: 0.88),
                                                Colors.black.withValues(alpha: 0.5),
                                                Colors.black.withValues(alpha: 0.08),
                                              ]
                                            : [
                                                Colors.black.withValues(alpha: 0.82),
                                                Colors.black.withValues(alpha: 0.45),
                                                Colors.black.withValues(alpha: 0.12),
                                              ],
                                        stops: const [0.0, 0.42, 0.88],
                                      ),
                                    ),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 20.0),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              mod.eyebrow,
                                              style: GoogleFonts.inter(
                                                color: mod.glowColor,
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 1.5,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Text(
                                              mod.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.inter(
                                                color: Colors.white,
                                                fontSize: isWeb ? 22 : 20,
                                                fontWeight: FontWeight.bold,
                                                letterSpacing: -0.2,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              mod.subtitle,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: GoogleFonts.inter(
                                                color: Colors.white.withValues(alpha: 0.65),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w400,
                                                height: 1.3,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: mod.glowColor.withValues(alpha: 0.1),
                                          border: Border.all(
                                            color: mod.glowColor.withValues(alpha: 0.2),
                                            width: 1,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.chevron_right_rounded,
                                          color: mod.glowColor,
                                          size: 20,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Positioned(
                                  top: 16,
                                  right: 16,
                                  child: StatusPulseLed(
                                    color: mod.glowColor,
                                    size: 5,
                                  ),
                                ),
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(24),
                                        border: Border.all(
                                          color: mod.glowColor.withValues(alpha: 0.28),
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                    childCount: modules.length,
                  ),
                ),
              ),
            ],
          ),
      ),  // Scaffold
    );  // BillingGate
  }
}

class _ModuleItem {
  final String title;
  final String subtitle;
  final String eyebrow;
  final String route;
  final bool isPush;
  final Color glowColor;
  final String coverPath;
  final String? liveMapUrl;
  final Widget? liveCover;

  _ModuleItem({
    required this.title,
    required this.subtitle,
    required this.eyebrow,
    required this.route,
    this.isPush = false,
    required this.glowColor,
    required this.coverPath,
    this.liveMapUrl,
    this.liveCover,
  });
}

class _CommandsModuleCover extends StatelessWidget {
  final bool isBlocked;
  final bool ignition;
  final CommandModel? lastCommand;

  const _CommandsModuleCover({
    required this.isBlocked,
    required this.ignition,
    this.lastCommand,
  });

  Color _statusColor(String status) {
    switch (status) {
      case 'confirmed':
        return const Color(0xFF10B981);
      case 'failed':
        return const Color(0xFFEF4444);
      case 'pending':
        return const Color(0xFFF59E0B);
      default:
        return Colors.white38;
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'confirmed':
        return 'OK';
      case 'failed':
        return 'Falhou';
      case 'pending':
        return 'Enviando';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = isBlocked ? const Color(0xFFEF4444) : const Color(0xFF10B981);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isBlocked
              ? [
                  const Color(0xFF0D1117),
                  accent.withValues(alpha: 0.18),
                  const Color(0xFF16161C),
                ]
              : [
                  accent.withValues(alpha: 0.08),
                  accent.withValues(alpha: 0.24),
                  const Color(0xFF0D1117),
                ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -30,
            top: -10,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    accent.withValues(alpha: 0.28),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 24,
            top: 0,
            bottom: 0,
            child: Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 78,
                    height: 78,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: accent.withValues(alpha: 0.35), width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.2),
                          blurRadius: 18,
                          spreadRadius: 1,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent.withValues(alpha: 0.14),
                      border: Border.all(color: accent.withValues(alpha: 0.4)),
                    ),
                    child: Icon(
                      isBlocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                      color: accent,
                      size: 28,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _StatusChip(
                  label: isBlocked ? 'BLOQUEADO' : 'LIBERADO',
                  color: accent,
                  icon: isBlocked ? Icons.lock : Icons.lock_open,
                ),
                const SizedBox(height: 6),
                _StatusChip(
                  label: ignition ? 'IGNIÇÃO ON' : 'IGNIÇÃO OFF',
                  color: ignition ? const Color(0xFF00F0FF) : Colors.white38,
                  icon: Icons.key_rounded,
                ),
                if (lastCommand != null) ...[
                  const SizedBox(height: 6),
                  _StatusChip(
                    label: _statusLabel(lastCommand!.status),
                    color: _statusColor(lastCommand!.status),
                    icon: Icons.settings_remote,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData icon;

  const _StatusChip({
    required this.label,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.jetBrainsMono(
              color: color,
              fontSize: 8,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

