import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import '../../../core/auth/auth_service.dart';
import '../../../core/widgets/flow_command_center_header.dart';
import '../../../core/widgets/glass_container.dart';
import '../../../core/theme/flow_theme.dart';
import '../domain/tracking_provider.dart';
import 'map_screen.dart';

class GuardianTestCommandCenterScreen extends ConsumerStatefulWidget {
  const GuardianTestCommandCenterScreen({super.key});

  @override
  ConsumerState<GuardianTestCommandCenterScreen> createState() => _GuardianTestCommandCenterScreenState();
}

class _GuardianTestCommandCenterScreenState extends ConsumerState<GuardianTestCommandCenterScreen> {
  bool _isPlayingHistory = false;
  int _currentPointIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final selectedId = ref.read(selectedTrackerIdProvider);
      if (selectedId == null) {
        final prefs = await SharedPreferences.getInstance();
        var email = ref.read(currentUserProvider)?.email ?? '';
        if (email.isEmpty) {
          email = prefs.getString('auth_user_email') ?? '';
        }
        final savedMainId = prefs.getString('tracker_${email}_main_tracker_id');
        if (savedMainId != null) {
          ref.read(selectedTrackerIdProvider.notifier).state = savedMainId;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Escuta os trackers reais
    final trackersAsync = ref.watch(installedTrackingStreamProvider);
    final selectedId = ref.watch(selectedTrackerIdProvider);

    // Obtém o histórico se o modo de reprodução estiver ativo
    final historyAsync = _isPlayingHistory 
        ? ref.watch(vehicleHistoryProvider) 
        : const AsyncValue<List<HistoryPoint>>.data([]);

    // Providers de controle de data
    final period = ref.watch(historyPeriodProvider);
    final customDate = ref.watch(customHistoryDateProvider);

    // Determina a string descritiva do período ativo
    String periodLabel = 'Hoje';
    if (period == HistoryPeriod.yesterday) {
      periodLabel = 'Ontem';
    } else if (period == HistoryPeriod.custom && customDate != null) {
      periodLabel = DateFormat('dd/MM/yyyy').format(customDate);
    }

    List<TrackerModel>? overrideTrackers;
    Set<Polyline>? customPolylines;
    LatLng? centerPosition;

    final trackers = trackersAsync.valueOrNull ?? [];
    final activeTracker = trackers.isNotEmpty
        ? (selectedId == null
            ? trackers.first
            : trackers.firstWhere((t) => t.id == selectedId, orElse: () => trackers.first))
        : null;

    final rawPoints = historyAsync.valueOrNull ?? [];
    final List<HistoryPoint> points = [];
    for (final p in rawPoints) {
      if (points.isEmpty) {
        points.add(p);
      } else {
        final last = points.last;
        final latDiff = (p.latitude - last.latitude).abs();
        final lngDiff = (p.longitude - last.longitude).abs();
        // Filtro inteligente: de-duplica pontos se a coordenada geográfica mudou menos que ~1.5 metros (0.000015),
        // independente da velocidade registrada. Isso remove logs redundantes com coordenadas idênticas.
        final isRedundant = latDiff < 0.000015 && lngDiff < 0.000015;
        if (!isRedundant) {
          points.add(p);
        }
      }
    }

    // Lógica para injetar o histórico no mapa se estiver ativo e houver pontos
    if (_isPlayingHistory && activeTracker != null && points.isNotEmpty) {
      // Ajusta o índice caso esteja fora dos limites
      if (_currentPointIndex >= points.length) {
        _currentPointIndex = points.length - 1;
      } else if (_currentPointIndex < 0) {
        _currentPointIndex = 0;
      }

      final currentPoint = points[_currentPointIndex];

      // Cria um TrackerModel simulado na posição do ponto do histórico
      final simulatedTracker = activeTracker.copyWith(
        latitude: currentPoint.latitude,
        longitude: currentPoint.longitude,
        speed: currentPoint.speed,
        ignition: currentPoint.speed > 2.0, // Simula ignição ativa se estiver se movendo
        status: 'online',
      );

      overrideTrackers = [simulatedTracker];
      centerPosition = LatLng(currentPoint.latitude, currentPoint.longitude);

      // Traça a rota no mapa
      customPolylines = {
        Polyline(
          polylineId: const PolylineId('history_playback_route'),
          points: points.map((p) => LatLng(p.latitude, p.longitude)).toList(),
          color: const Color(0xFF00F0FF),
          width: 4,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
          jointType: JointType.round,
        ),
      };
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // Mapa principal (MapScreen) com propriedades customizadas se o histórico estiver ativo
          Positioned.fill(
            child: MapScreen(
              isGlobalMap: false,
              hideBackButton: false,
              overrideTrackers: overrideTrackers,
              customPolylines: customPolylines,
              centerPosition: centerPosition,
              headerOverlay: Container(
                decoration: BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: const FlowCommandCenterHeader(
                  title: 'Sentinela GPS',
                  glowColor: Color(0xFF00F0FF),
                ),
              ),
            ),
          ),

          // Botão flutuante para ATIVAR o Histórico (disponível quando não estiver reproduzindo)
          if (!_isPlayingHistory && activeTracker != null)
            Positioned(
              right: 16,
              top: MediaQuery.of(context).padding.top + 120, // Alinhado abaixo do cabeçalho
              child: GlassContainer(
                borderRadius: BorderRadius.circular(18),
                blurSigma: 10,
                mobileWebBgColor: FlowTheme.surface,
                nativeBgColor: FlowTheme.surface.withValues(alpha: 0.65),
                border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.3)),
                child: FloatingActionButton(
                  heroTag: 'test_activate_history',
                  backgroundColor: Colors.transparent,
                  foregroundColor: const Color(0xFF00F0FF),
                  elevation: 0,
                  mini: true,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  onPressed: () {
                    setState(() {
                      _isPlayingHistory = true;
                      _currentPointIndex = 0;
                    });
                    // Força a atualização do histórico para o veículo selecionado
                    ref.invalidate(vehicleHistoryProvider);
                  },
                  child: const Icon(Icons.history_rounded),
                ),
              ),
            ),

          // Painel de Controle de Playback (flutuando acima do card de telemetria)
          if (_isPlayingHistory && activeTracker != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 230, // Posicionado logo acima do card de telemetria do MapScreen
              child: GlassContainer(
                borderRadius: BorderRadius.circular(20),
                blurSigma: 15,
                mobileWebBgColor: const Color(0xFF16161C).withValues(alpha: 0.95),
                nativeBgColor: const Color(0xFF16161C).withValues(alpha: 0.75),
                border: Border.all(
                  color: const Color(0xFF00F0FF).withValues(alpha: 0.25),
                  width: 1.2,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Cabeçalho do Painel: Contém o indicador e o Seletor de Período
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFF00F0FF).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: const Color(0xFF00F0FF).withValues(alpha: 0.3)),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.play_arrow_rounded, color: Color(0xFF00F0FF), size: 14),
                                  SizedBox(width: 4),
                                  Text(
                                    'HISTÓRICO',
                                    style: TextStyle(
                                      color: Color(0xFF00F0FF),
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            // Seletor de Data de Outros Dias (PopupMenuButton)
                            _buildPeriodMenu(context, period, customDate, periodLabel),
                          ],
                        ),
                        // Fechar Painel de Playback
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                          onPressed: () => setState(() => _isPlayingHistory = false),
                        ),
                      ],
                    ),

                    // Lógica assíncrona dos pontos com base no período selecionado
                    historyAsync.when(
                      data: (_) {
                        final pointsList = points;
                        if (pointsList.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 12.0, bottom: 4.0),
                            child: Row(
                              children: [
                                const Icon(Icons.info_outline, color: Colors.orangeAccent, size: 18),
                                const SizedBox(width: 8),
                                Text(
                                  'Nenhum histórico encontrado neste período.',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.6), 
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        final currentPoint = pointsList[_currentPointIndex];
                        final dateStr = DateFormat('HH:mm:ss').format(
                          DateTime.fromMillisecondsSinceEpoch(currentPoint.timestamp),
                        );

                        return Padding(
                          padding: const EdgeInsets.only(top: 12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Divider(color: Colors.white.withValues(alpha: 0.08), height: 1),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          dateStr,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Ponto ${_currentPointIndex + 1} de ${pointsList.length}',
                                          style: TextStyle(
                                            color: Colors.white.withValues(alpha: 0.5),
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Botão Anterior
                                  IconButton(
                                    icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF00F0FF), size: 18),
                                    onPressed: _currentPointIndex > 0
                                        ? () => setState(() => _currentPointIndex--)
                                        : null,
                                  ),
                                  // Botão Próximo
                                  IconButton(
                                    icon: const Icon(Icons.arrow_forward_ios_rounded, color: Color(0xFF00F0FF), size: 18),
                                    onPressed: _currentPointIndex < pointsList.length - 1
                                        ? () => setState(() => _currentPointIndex++)
                                        : null,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                      loading: () => const Padding(
                        padding: EdgeInsets.only(top: 16.0, bottom: 8.0),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF00F0FF)),
                            ),
                            SizedBox(width: 12),
                            Text(
                              'Buscando posições na base...',
                              style: TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      error: (err, _) => const Padding(
                        padding: EdgeInsets.only(top: 12.0, bottom: 4.0),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
                            SizedBox(width: 8),
                            Text(
                              'Erro ao carregar dados de rota.',
                              style: TextStyle(color: Colors.redAccent, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // Widget para renderizar o menu de seleção de data (Hoje, Ontem e Calendário)
  Widget _buildPeriodMenu(
    BuildContext context, 
    HistoryPeriod activePeriod, 
    DateTime? activeCustomDate, 
    String label,
  ) {
    return PopupMenuButton<HistoryPeriod>(
      offset: const Offset(0, 35),
      color: const Color(0xFF1E222B),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12), 
        side: const BorderSide(color: Colors.white10),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.calendar_today_rounded, size: 12, color: Color(0xFF00F0FF)),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
            ),
            const Icon(Icons.arrow_drop_down_rounded, size: 18, color: Colors.white60),
          ],
        ),
      ),
      onSelected: (HistoryPeriod value) async {
        if (value == HistoryPeriod.custom) {
          final picked = await showDatePicker(
            context: context,
            initialDate: activeCustomDate ?? DateTime.now(),
            firstDate: DateTime.now().subtract(const Duration(days: 90)), // Limite de 90 dias de logs
            lastDate: DateTime.now(),
            builder: (context, child) {
              return Theme(
                data: Theme.of(context).copyWith(
                  colorScheme: const ColorScheme.dark(
                    primary: Color(0xFF00F0FF),
                    onPrimary: Colors.black,
                    surface: Color(0xFF1E222B),
                    onSurface: Colors.white,
                  ),
                  dialogBackgroundColor: const Color(0xFF16161C),
                ),
                child: child!,
              );
            },
          );
          if (picked != null) {
            ref.read(customHistoryDateProvider.notifier).state = picked;
            ref.read(historyPeriodProvider.notifier).state = HistoryPeriod.custom;
            setState(() {
              _currentPointIndex = 0; // Reinicia a reprodução
            });
            ref.invalidate(vehicleHistoryProvider);
          }
        } else {
          ref.read(historyPeriodProvider.notifier).state = value;
          setState(() {
            _currentPointIndex = 0; // Reinicia a reprodução
          });
          ref.invalidate(vehicleHistoryProvider);
        }
      },
      itemBuilder: (BuildContext context) => <PopupMenuEntry<HistoryPeriod>>[
        const PopupMenuItem<HistoryPeriod>(
          value: HistoryPeriod.today,
          child: Row(
            children: [
              Icon(Icons.today_rounded, size: 16, color: Colors.white70),
              SizedBox(width: 8),
              Text('Hoje', style: TextStyle(color: Colors.white, fontSize: 13)),
            ],
          ),
        ),
        const PopupMenuItem<HistoryPeriod>(
          value: HistoryPeriod.yesterday,
          child: Row(
            children: [
              Icon(Icons.history_rounded, size: 16, color: Colors.white70),
              SizedBox(width: 8),
              Text('Ontem', style: TextStyle(color: Colors.white, fontSize: 13)),
            ],
          ),
        ),
        const PopupMenuItem<HistoryPeriod>(
          value: HistoryPeriod.custom,
          child: Row(
            children: [
              Icon(Icons.calendar_month_rounded, size: 16, color: Colors.white70),
              SizedBox(width: 8),
              Text('Calendário...', style: TextStyle(color: Colors.white, fontSize: 13)),
            ],
          ),
        ),
      ],
    );
  }
}
